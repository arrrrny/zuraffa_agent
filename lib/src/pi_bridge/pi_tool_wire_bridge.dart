/// The zero-trust tool wire between an LLM tool call and a Zuraffa use case
/// (issue #210, ZAG-006).
///
/// Every tool call passes three gates before a side effect can run:
///
///  1. **The wire boundary** — the LLM's JSON arguments are decoded through
///     the tool's [ZorphyIntentDescriptor] (`fromWire`), never handed to an
///     executor as a raw [Map]. A rejected payload comes back to the model as
///     a structured [FieldViolation] error (pi `isError`), so the next turn can
///     self-correct instead of crashing the loop.
///  2. **The approval policy** — [ToolApprovalPolicy] decides allow / deny /
///     ask-user. An ask-user call is presented through the host
///     [AgentApprovalPort] when one is wired, and otherwise parks in
///     [PiToolWireBridge.pendingApprovals] until
///     [PiToolWireBridge.approve] or [PiToolWireBridge.reject] resolves it;
///     either wait is cancellable through the [ZfaContext].
///  3. **The execution context** — the executor runs in a child
///     [ZfaContext] (same trace, fresh span, inherited cancellation/deadline/
///     budget), and every outcome is recorded as a [ToolExecutionRecord].
///
/// The bridge is deliberately neutral about the tool catalog: a Zuraffa use
/// case mounts through [PiWireTool.useCase], and any neutral mountable tool
/// (for example a `ZuraffaBrowserTool` from the browser tool pack, whose
/// `name`/`description`/`inputSchema`/`intent`/`invoke` shape matches) mounts
/// through [PiWireTool.mountable] without this wrapper importing a browser
/// package (FR-012).
library;

import 'dart:async';
import 'dart:convert';

import 'package:pi/pi.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart'
    show AppFailure, Result, ZfaContext;

import '../approvals/approval_gate.dart';
import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/policies/agent_policies.dart';
import '../domain/entities/tool_execution_record/tool_execution_record.dart';
import '../governance/entities/risk_tier.dart';
import '../ports/agent_approval_port.dart';

part 'pi_tool_wire_bridge.tool.dart';
part 'pi_tool_wire_bridge.approval.dart';
part 'pi_tool_wire_bridge.results.dart';

/// The bridge: a registry of [PiWireTool]s plus the approval and recording
/// seams.
final class PiToolWireBridge {
  /// Creates a bridge over [tools].
  ///
  /// [approvalPort] is the host's approval seam: when it is wired, every
  /// ask-user gate is presented through it instead of parking in
  /// [pendingApprovals]. [onRunPhase] receives the session-phase transitions
  /// the approval gate produces; [onToolExecution] receives one
  /// [ToolExecutionRecord] per call.
  PiToolWireBridge({
    Iterable<PiWireTool> tools = const [],
    this.sessionId = 'pi-session',
    this.turnIndex = 0,
    this.approvalDeadline = const Duration(minutes: 5),
    this.approvalPort,
    this.onRunPhase,
    this.onToolExecution,
  }) : _tools = {for (final tool in tools) tool.name: tool};

  /// The session id stamped on every [ToolExecutionRecord].
  final String sessionId;

  /// The turn index stamped on every [ToolExecutionRecord].
  final int turnIndex;

  /// How long an ask-user call waits before the gate denies.
  final Duration approvalDeadline;

  /// The host's approval presentation seam, when one is wired.
  final AgentApprovalPort? approvalPort;

  /// Receives the approval gate's session-phase transitions.
  final void Function(AgentRunPhase phase)? onRunPhase;

  /// Receives one execution record per call.
  final void Function(ToolExecutionRecord record)? onToolExecution;

  final Map<String, PiWireTool> _tools;
  final Map<String, Completer<_ApprovalDecision>> _pending = {};
  final Map<String, PiWireTool> _pendingTools = {};

  /// The tool-call ids currently parked on an ask-user gate.
  Set<String> get pendingApprovals => Set.unmodifiable(_pending.keys);

  /// The mounted tools.
  Iterable<PiWireTool> get tools => _tools.values;

  /// Mounts [tool], replacing a same-named entry.
  void mount(PiWireTool tool) {
    _tools[tool.name] = tool;
  }

  /// The mounted tools as pi [AgentTool]s, for
  /// `Conversation.create(tools: …)` (issue #312).
  ///
  /// Every call still crosses [invoke]: wire validation, the approval policy
  /// and a child [ZfaContext] before any side effect. [context] is the run
  /// context the calls execute under; a host that owns a live run context
  /// passes it so cancellation and deadlines reach the tools.
  List<AgentTool<dynamic, PiToolWireDetails>> toPiTools({
    required ZfaContext context,
  }) => [
    for (final tool in _tools.values)
      AgentTool<dynamic, PiToolWireDetails>(
        name: tool.name,
        description: tool.description,
        parameters: tool.parameters,
        execute: (toolCallId, arguments, {onUpdate, isAborted}) => invoke(
          name: tool.name,
          toolCallId: toolCallId,
          arguments: arguments,
          context: context,
          isAborted: isAborted,
        ),
      ),
  ];

  /// Runs one tool call through validation, approval, and execution.
  ///
  /// [isAborted] is pi's abort signal for the call, when the caller has one:
  /// it is checked before the call's side effects (before validation and
  /// again before execution), so an aborted call returns an error result
  /// instead of running.
  Future<AgentToolResult<PiToolWireDetails>> invoke({
    required String name,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required ZfaContext context,
    bool Function()? isAborted,
  }) async {
    if (isAborted?.call() ?? false) {
      return _error(
        toolName: name,
        toolCallId: toolCallId,
        arguments: arguments,
        message: 'tool "$name" was aborted before it ran.',
      );
    }

    final tool = _tools[name];
    if (tool == null) {
      // Default-deny: the catalog is closed, an unknown name never runs.
      return _error(
        toolName: name,
        toolCallId: toolCallId,
        arguments: arguments,
        message:
            'tool "$name" is not registered on this bridge; unknown tools are '
            'denied by default.',
      );
    }

    // fromWire decodes in the generated default (tolerant) mode, which
    // ignores unknown keys; reject them here so no LLM-supplied field the
    // intent did not declare can reach an executor.
    final undeclared = _undeclaredArguments(tool, arguments);
    if (undeclared.isNotEmpty) {
      return _error(
        toolName: name,
        toolCallId: toolCallId,
        arguments: arguments,
        message:
            'tool "$name" rejected undeclared argument(s): '
            '${undeclared.map((key) => '/$key').join(', ')}. The call did not '
            'run; correct the arguments and retry.',
      );
    }

    try {
      final decoded = tool.decode(arguments);
      switch (decoded) {
        case BoundaryErr<ZorphyIntentBase>(
          :final targetType,
          :final violations,
        ):
          return _error(
            toolName: name,
            toolCallId: toolCallId,
            arguments: arguments,
            message: _violationText(name, targetType, violations),
          );
        case BoundaryOk<ZorphyIntentBase>(:final value):
          return await _gated(
            tool: tool,
            intent: value,
            toolCallId: toolCallId,
            arguments: arguments,
            context: context,
            isAborted: isAborted,
          );
      }
    } on Object catch (error) {
      // A throwing decoder or host callback must never escape as a crash.
      return _error(
        toolName: name,
        toolCallId: toolCallId,
        arguments: arguments,
        message: 'tool "$name" failed unexpectedly: $error',
      );
    }
  }

  static List<String> _undeclaredArguments(
    PiWireTool tool,
    Map<String, Object?> arguments,
  ) {
    final properties = tool.parameters['properties'];
    if (properties is! Map) return const [];
    return arguments.keys.where((key) => !properties.containsKey(key)).toList()
      ..sort();
  }

  Future<AgentToolResult<PiToolWireDetails>> _gated({
    required PiWireTool tool,
    required ZorphyIntentBase intent,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required ZfaContext context,
    bool Function()? isAborted,
  }) async {
    bool? approved;
    switch (tool.approval) {
      case ToolApprovalAuto():
        break;
      case ToolApprovalDeny(:final reason):
        return _error(
          toolName: tool.name,
          toolCallId: toolCallId,
          arguments: arguments,
          message:
              'tool "${tool.name}" is denied by ToolApprovalPolicy: $reason.',
        );
      case ToolApprovalAsk(:final toolNames):
        if (toolNames.isNotEmpty && !toolNames.contains(tool.name)) break;
        final gate = await _requestApproval(
          tool: tool,
          toolCallId: toolCallId,
          arguments: arguments,
          context: context,
        );
        approved = gate.approved;
        final denial = gate.denial;
        if (denial != null) {
          return _error(
            toolName: tool.name,
            toolCallId: toolCallId,
            arguments: arguments,
            approved: approved,
            message: denial,
          );
        }
    }

    if (isAborted?.call() ?? false) {
      return _error(
        toolName: tool.name,
        toolCallId: toolCallId,
        arguments: arguments,
        approved: approved,
        message: 'tool "${tool.name}" was aborted before execution.',
      );
    }

    final child = context.child(
      metadata: {'tool': tool.name, 'toolCallId': toolCallId},
    );
    final Result<Object?, AppFailure> outcome;
    try {
      outcome = await tool.execute(
        intent,
        ToolCallArguments._(arguments),
        child,
      );
    } on Object catch (error) {
      return _error(
        toolName: tool.name,
        toolCallId: toolCallId,
        arguments: arguments,
        approved: approved,
        message: 'tool "${tool.name}" threw during execution: $error',
      );
    }
    return outcome.fold(
      (value) => _success(
        toolName: tool.name,
        toolCallId: toolCallId,
        arguments: arguments,
        approved: approved,
        output: _stringify(value),
      ),
      (failure) => _error(
        toolName: tool.name,
        toolCallId: toolCallId,
        arguments: arguments,
        approved: approved,
        message: failure.message,
      ),
    );
  }

  /// Resolves the ask-user gate for [toolCallId] as approved.
  ///
  /// With [rememberForSession] the tool behind the gate is promoted to
  /// auto-approval for the rest of the session, so later calls skip the gate.
  /// Returns the promoted tool name, or `null` when nothing was promoted.
  String? approve(String toolCallId, {bool rememberForSession = false}) =>
      _approve(toolCallId, rememberForSession: rememberForSession);

  /// Resolves the ask-user gate for [toolCallId] as rejected.
  ///
  /// With [rememberForSession] the tool behind the gate is promoted to a
  /// session denial carrying [reason], so later calls are denied without a
  /// gate. Returns the promoted tool name, or `null` when nothing was
  /// promoted.
  String? reject(
    String toolCallId, {
    String? reason,
    bool rememberForSession = false,
  }) => _reject(
    toolCallId,
    reason: reason,
    rememberForSession: rememberForSession,
  );
}
