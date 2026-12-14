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
import 'package:zuraffa/zuraffa.dart' show AppFailure, Result, ZfaContext;

import '../approvals/approval_gate.dart';
import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/policies/agent_policies.dart';
import '../domain/entities/tool_execution_record/tool_execution_record.dart';
import '../governance/entities/risk_tier.dart';
import '../ports/agent_approval_port.dart';

/// One validated tool call, as the bridge saw it.
final class PiToolWireDetails {
  /// Creates the result details.
  const PiToolWireDetails({
    required this.toolName,
    required this.toolCallId,
    required this.isError,
    this.approved,
    this.record,
  });

  /// The tool the model called.
  final String toolName;

  /// The pi tool-call id this result answers.
  final String toolCallId;

  /// Whether the call ended in an error (validation, policy, or execution).
  final bool isError;

  /// The approval outcome for an ask-user call; `null` when no gate was shown.
  final bool? approved;

  /// The execution record written for the call, when one was written.
  final ToolExecutionRecord? record;
}

/// The bridge-validated argument map of one tool call.
///
/// The map is unmodifiable and holds only the fields the tool's schema
/// declares (undeclared keys are rejected before decode). It exists for the
/// neutral-tool seam, whose contract takes a map; a use-case executor never
/// receives it.
final class ToolCallArguments {
  ToolCallArguments._(Map<String, Object?> values)
    : values = Map.unmodifiable(values);

  /// The validated arguments, read-only.
  final Map<String, Object?> values;
}

/// One tool the bridge can run.
final class PiWireTool {
  /// Creates a tool from its decode boundary and executor.
  const PiWireTool({
    required this.name,
    required this.description,
    required this.parameters,
    required this.decode,
    required this.execute,
    this.approval = const ToolApprovalAuto(),
    this.riskTier = RiskTier.low,
  });

  /// A copy of this tool carrying [approval] as its approval policy.
  ///
  /// Lives beside the constructor so a field added to [PiWireTool] is either
  /// copied here too or noticed by the analyzer.
  PiWireTool withApproval(ToolApprovalPolicy approval) => PiWireTool(
    name: name,
    description: description,
    parameters: parameters,
    decode: decode,
    execute: execute,
    approval: approval,
    riskTier: riskTier,
  );

  /// Mounts a Zuraffa [ZfaUseCase]-shaped tool behind its generated intent.
  ///
  /// [execute] receives the DECODED intent and the child context; the raw
  /// LLM argument map never reaches a use-case executor.
  static PiWireTool useCase<T extends ZorphyIntentBase>({
    required String name,
    required String description,
    required Map<String, Object?> parameters,
    required ZorphyIntentDescriptor<T> intent,
    required Future<Result<Object?, AppFailure>> Function(
      T intent,
      ZfaContext ctx,
    )
    execute,
    ToolApprovalPolicy approval = const ToolApprovalAuto(),
    RiskTier riskTier = RiskTier.low,
  }) {
    return PiWireTool(
      name: name,
      description: description,
      parameters: parameters,
      decode: intent.fromWire,
      execute: (decoded, _, ctx) => execute(decoded as T, ctx),
      approval: approval,
      riskTier: riskTier,
    );
  }

  /// Mounts a neutral tool that validates and executes itself.
  ///
  /// This is the browser-tool-pack seam: a `ZuraffaMountableTool` exposes
  /// `name`, `description`, `inputSchema`, `intent` and
  /// `invoke(arguments, ctx)`, so a host mounts it with
  /// `PiWireTool.mountable(name: t.name, ..., intent: t.intent, invoke: t.invoke)`
  /// while this wrapper stays free of any browser import (FR-012). [invoke]
  /// receives an unmodifiable copy of the argument map AFTER the bridge's
  /// `fromWire` check and its undeclared-key rejection, so it never sees an
  /// extra LLM-supplied field.
  static PiWireTool mountable<T extends ZorphyIntentBase>({
    required String name,
    required String description,
    required Map<String, Object?> parameters,
    required ZorphyIntentDescriptor<T> intent,
    required Future<Result<Object?, AppFailure>> Function(
      Map<String, Object?> raw,
      ZfaContext ctx,
    )
    invoke,
    ToolApprovalPolicy approval = const ToolApprovalAuto(),
    RiskTier riskTier = RiskTier.low,
  }) {
    return PiWireTool(
      name: name,
      description: description,
      parameters: parameters,
      decode: intent.fromWire,
      execute: (decoded, arguments, ctx) => invoke(arguments.values, ctx),
      approval: approval,
      riskTier: riskTier,
    );
  }

  /// The name the LLM calls.
  final String name;

  /// The one-line description advertised to the LLM.
  final String description;

  /// The JSON Schema of the tool's arguments.
  final Map<String, Object?> parameters;

  /// The trust boundary: raw LLM JSON in, typed intent or violations out.
  final ZorphyBoundaryResult<ZorphyIntentBase> Function(
    Map<String, Object?> raw,
  )
  decode;

  /// Runs the decoded intent under the child context.
  ///
  /// `arguments` is the bridge-validated argument wrapper (undeclared keys
  /// were rejected before decode); it exists only for the neutral-tool seam,
  /// which takes a map by contract. A use-case executor receives the decoded
  /// intent alone.
  final Future<Result<Object?, AppFailure>> Function(
    ZorphyIntentBase decoded,
    ToolCallArguments arguments,
    ZfaContext ctx,
  )
  execute;

  /// The approval gate applied to this tool ([ToolApprovalPolicy]).
  final ToolApprovalPolicy approval;

  /// The governance risk tier of this tool.
  final RiskTier riskTier;
}

sealed class _ApprovalDecision {
  const _ApprovalDecision();
}

final class _Granted extends _ApprovalDecision {
  const _Granted();
}

final class _Rejected extends _ApprovalDecision {
  const _Rejected(this.reason);

  final String? reason;
}

final class _Cancelled extends _ApprovalDecision {
  const _Cancelled(this.reason);

  final Object? reason;
}

final class _Expired extends _ApprovalDecision {
  const _Expired();
}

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

  /// Resolves the ask-user gate for [toolCallId] as approved.
  ///
  /// With [rememberForSession] the tool behind the gate is promoted to
  /// auto-approval for the rest of the session, so later calls skip the gate.
  /// Returns the promoted tool name, or `null` when nothing was promoted.
  String? approve(String toolCallId, {bool rememberForSession = false}) {
    final pending = _pending[toolCallId];
    if (pending == null || pending.isCompleted) return null;
    final promoted = rememberForSession
        ? _promote(toolCallId, const ToolApprovalAuto())
        : null;
    pending.complete(const _Granted());
    return promoted;
  }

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
  }) {
    final pending = _pending[toolCallId];
    if (pending == null || pending.isCompleted) return null;
    final promoted = rememberForSession
        ? _promote(
            toolCallId,
            ToolApprovalDeny.fromTrusted(
              reason: reason ?? 'rejected for this session',
            ),
          )
        : null;
    pending.complete(_Rejected(reason));
    return promoted;
  }

  /// Remounts the tool parked behind [toolCallId] with [policy].
  ///
  /// The gate already in flight captured its tool, so the current call is
  /// unaffected; only later calls see the promoted policy.
  String? _promote(String toolCallId, ToolApprovalPolicy policy) {
    final tool = _pendingTools[toolCallId];
    if (tool == null) return null;
    // Promote the CURRENT catalog entry, not the gate-time snapshot: a
    // mount() while the gate was parked (a refreshed description or
    // executor) must survive the promotion.
    final current = _tools[tool.name] ?? tool;
    _tools[tool.name] = current.withApproval(policy);
    return tool.name;
  }

  /// Runs one tool call through validation, approval, and execution.
  Future<AgentToolResult<PiToolWireDetails>> invoke({
    required String name,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required ZfaContext context,
  }) async {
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
          );
      }
    } catch (error) {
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
    } catch (error) {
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

  /// Presents the ask-user gate and returns its outcome.
  ///
  /// [denial] is non-null when the call must not run; [approved] is the
  /// ask-user decision (`null` when no gate was shown).
  ///
  /// When the bridge has no [approvalPort], the gate parks a completer in
  /// [_pending] until [approve]/[reject], cancellation, or the deadline. Each
  /// wait registers one [ZfaContext.cancellation] `onCancel` future, which the
  /// token cannot withdraw (the same documented limitation as
  /// `PiContextAdapter`); the detached registry entry itself is always removed.
  Future<({bool? approved, String? denial})> _requestApproval({
    required PiWireTool tool,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required ZfaContext context,
  }) async {
    _notifyPhase(
      AgentRunPhaseAwaitingApproval.fromTrusted(
        toolCallId: toolCallId,
        toolName: tool.name,
        args: arguments,
      ),
    );

    final port = approvalPort;
    final _ApprovalDecision decision;
    if (port != null) {
      final outcome = await ApprovalGate(port: port).request(
        ApprovalRequest(
          toolName: tool.name,
          tier: tool.riskTier,
          deadline: approvalDeadline,
          args: arguments,
        ),
      );
      decision = switch (outcome) {
        ApprovalGranted() => const _Granted(),
        ApprovalDenied() => const _Rejected(null),
        ApprovalExpired() => const _Expired(),
        MissingApprovalPort() => const _Rejected('no approval port'),
        DurableUnavailable() => const _Rejected('durable approval unavailable'),
      };
    } else {
      final pending = Completer<_ApprovalDecision>();
      _pending[toolCallId] = pending;
      _pendingTools[toolCallId] = tool;
      try {
        decision = await Future.any<_ApprovalDecision>([
          pending.future,
          context.cancellation.onCancel.then(
            (_) => _Cancelled(context.cancellation.reason),
          ),
        ]).timeout(approvalDeadline, onTimeout: () => const _Expired());
      } finally {
        _pending.remove(toolCallId);
        _pendingTools.remove(toolCallId);
      }
    }

    switch (decision) {
      case _Granted():
        _notifyPhase(
          AgentRunPhaseExecutingTool.fromTrusted(
            toolCallId: toolCallId,
            toolName: tool.name,
          ),
        );
        return (approved: true, denial: null);
      case _Rejected(:final reason):
        _notifyPhase(const AgentRunPhaseIdle());
        return (
          approved: false,
          denial:
              'tool "${tool.name}" was rejected by the operator'
              '${reason == null ? '' : ': $reason'}.',
        );
      case _Cancelled(:final reason):
        _notifyPhase(const AgentRunPhaseIdle());
        return (
          approved: false,
          denial:
              'tool "${tool.name}" was cancelled before execution'
              '${reason == null ? '' : ': $reason'}.',
        );
      case _Expired():
        _notifyPhase(const AgentRunPhaseIdle());
        return (
          approved: false,
          denial:
              'tool "${tool.name}" was not approved within '
              '${approvalDeadline.inSeconds}s; the gate denies by default.',
        );
    }
  }

  /// Emits one session-phase transition.
  ///
  /// A host listener is a notification sink: its failure must never abort the
  /// tool call or leave a parked approval entry behind.
  void _notifyPhase(AgentRunPhase phase) {
    try {
      onRunPhase?.call(phase);
    } catch (_) {
      // Intentionally ignored: see the dartdoc.
    }
  }

  String _violationText(
    String toolName,
    String targetType,
    List<FieldViolation> violations,
  ) {
    final buffer = StringBuffer()
      ..write('tool "$toolName" rejected the arguments for $targetType: ');
    if (violations.isEmpty) {
      buffer.write('the payload did not decode.');
    } else {
      buffer.write(
        violations
            .map(
              (violation) =>
                  '${violation.path} expected ${violation.expected} but got '
                  '${violation.actual}',
            )
            .join('; '),
      );
      buffer.write('.');
    }
    buffer.write(' The call did not run; correct the arguments and retry.');
    return buffer.toString();
  }

  /// Renders a use-case result for the model and the record.
  ///
  /// Structured values are JSON-encoded rather than Dart's debug notation, so
  /// a map reaches the model as valid JSON; a value JSON cannot encode falls
  /// back to its `toString`.
  String _stringify(Object? value) {
    if (value == null) return 'ok';
    if (value is String) return value;
    if (value is Map || value is List) {
      try {
        return jsonEncode(value);
      } on JsonUnsupportedObjectError {
        // Fall through to the debug representation.
      }
    }
    return '$value';
  }

  AgentToolResult<PiToolWireDetails> _success({
    required String toolName,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required String output,
    bool? approved,
  }) {
    final record = _record(
      toolName: toolName,
      toolCallId: toolCallId,
      arguments: arguments,
      output: output,
      isError: false,
    );
    return AgentToolResult<PiToolWireDetails>(
      content: [TextBlock(output)],
      details: PiToolWireDetails(
        toolName: toolName,
        toolCallId: toolCallId,
        isError: false,
        approved: approved,
        record: record,
      ),
    );
  }

  AgentToolResult<PiToolWireDetails> _error({
    required String toolName,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required String message,
    bool? approved,
  }) {
    final record = _record(
      toolName: toolName,
      toolCallId: toolCallId,
      arguments: arguments,
      output: message,
      isError: true,
    );
    return AgentToolResult<PiToolWireDetails>(
      content: [TextBlock(message)],
      details: PiToolWireDetails(
        toolName: toolName,
        toolCallId: toolCallId,
        isError: true,
        approved: approved,
        record: record,
      ),
    );
  }

  ToolExecutionRecord _record({
    required String toolName,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required String output,
    required bool isError,
  }) {
    final record = ToolExecutionRecord.fromTrusted(
      sessionId: sessionId,
      toolCallId: toolCallId,
      toolName: toolName,
      arguments: arguments,
      output: output,
      isError: isError,
      turnIndex: turnIndex,
    );
    try {
      onToolExecution?.call(record);
    } catch (_) {
      // A host record sink is a notification: its failure must never turn a
      // completed tool call into a crash.
    }
    return record;
  }
}
