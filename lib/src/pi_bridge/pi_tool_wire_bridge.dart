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
///     ask-user. An ask-user call parks in [PiToolWireBridge.pendingApprovals]
///     until [PiToolWireBridge.approve] or [PiToolWireBridge.reject] resolves
///     it, and the wait is cancellable through the [ZfaContext].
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

import 'package:pi/pi.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa/zuraffa.dart' show AppFailure, Result, ZfaContext;

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/policies/agent_policies.dart';
import '../domain/entities/tool_execution_record/tool_execution_record.dart';
import '../governance/entities/risk_tier.dart';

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

/// The decode boundary of one tool: a generated intent descriptor's contract.
abstract interface class PiWireIntent<T extends ZorphyIntentBase> {
  /// The intent's declared wire name.
  String get intentName;

  /// Whether replaying the decoded intent is side-effect-safe.
  bool get replaySafe;

  /// Decodes untrusted LLM JSON into the typed intent.
  ZorphyBoundaryResult<T> fromWire(Map<String, Object?> raw);
}

/// Adapts a generated [ZorphyIntentDescriptor] to [PiWireIntent].
final class ZorphyWireIntent<T extends ZorphyIntentBase>
    implements PiWireIntent<T> {
  /// Wraps [descriptor].
  const ZorphyWireIntent(this.descriptor);

  /// The generated descriptor this adapts.
  final ZorphyIntentDescriptor<T> descriptor;

  @override
  String get intentName => descriptor.intentName;

  @override
  bool get replaySafe => descriptor.replaySafe;

  @override
  ZorphyBoundaryResult<T> fromWire(Map<String, Object?> raw) =>
      descriptor.fromWire(raw);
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

  /// Mounts a Zuraffa [ZfaUseCase]-shaped tool behind its generated intent.
  ///
  /// [execute] receives the DECODED intent, the raw arguments (for
  /// observability only), and the child context.
  static PiWireTool useCase<T extends ZorphyIntentBase>({
    required String name,
    required String description,
    required Map<String, Object?> parameters,
    required ZorphyIntentDescriptor<T> intent,
    required Future<Result<Object?, AppFailure>> Function(
      T intent,
      Map<String, Object?> raw,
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
      execute: (decoded, raw, ctx) => execute(decoded as T, raw, ctx),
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
  /// receives the raw arguments after the bridge's own [fromWire] check.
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
    return PiWireTool.useCase<T>(
      name: name,
      description: description,
      parameters: parameters,
      intent: intent,
      execute: (decoded, raw, ctx) => invoke(raw, ctx),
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
  final Future<Result<Object?, AppFailure>> Function(
    ZorphyIntentBase decoded,
    Map<String, Object?> raw,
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
  /// [onRunPhase] receives the session-phase transitions the approval gate
  /// produces; [onToolExecution] receives one [ToolExecutionRecord] per call.
  PiToolWireBridge({
    Iterable<PiWireTool> tools = const [],
    this.sessionId = 'pi-session',
    this.turnIndex = 0,
    this.approvalDeadline = const Duration(minutes: 5),
    this.onRunPhase,
    this.onToolExecution,
  }) : _tools = {for (final tool in tools) tool.name: tool};

  /// The session id stamped on every [ToolExecutionRecord].
  final String sessionId;

  /// The turn index stamped on every [ToolExecutionRecord].
  final int turnIndex;

  /// How long an ask-user call waits before the gate denies.
  final Duration approvalDeadline;

  /// Receives the approval gate's session-phase transitions.
  final void Function(AgentRunPhase phase)? onRunPhase;

  /// Receives one execution record per call.
  final void Function(ToolExecutionRecord record)? onToolExecution;

  final Map<String, PiWireTool> _tools;
  final Map<String, Completer<_ApprovalDecision>> _pending = {};

  /// The tool-call ids currently parked on an ask-user gate.
  Set<String> get pendingApprovals => Set.unmodifiable(_pending.keys);

  /// The mounted tools.
  Iterable<PiWireTool> get tools => _tools.values;

  /// Mounts [tool], replacing a same-named entry.
  void mount(PiWireTool tool) {
    _tools[tool.name] = tool;
  }

  /// Resolves the ask-user gate for [toolCallId] as approved.
  void approve(String toolCallId) {
    final pending = _pending[toolCallId];
    if (pending != null && !pending.isCompleted) {
      pending.complete(const _Granted());
    }
  }

  /// Resolves the ask-user gate for [toolCallId] as rejected.
  void reject(String toolCallId, {String? reason}) {
    final pending = _pending[toolCallId];
    if (pending != null && !pending.isCompleted) {
      pending.complete(_Rejected(reason));
    }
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

    final decoded = tool.decode(arguments);
    switch (decoded) {
      case BoundaryErr<ZorphyIntentBase>(:final targetType, :final violations):
        return _error(
          toolName: name,
          toolCallId: toolCallId,
          arguments: arguments,
          message: _violationText(name, targetType, violations),
        );
      case BoundaryOk<ZorphyIntentBase>(:final value):
        return _gated(
          tool: tool,
          intent: value,
          toolCallId: toolCallId,
          arguments: arguments,
          context: context,
        );
    }
  }

  Future<AgentToolResult<PiToolWireDetails>> _gated({
    required PiWireTool tool,
    required ZorphyIntentBase intent,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required ZfaContext context,
  }) async {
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
        final approved = await _requestApproval(
          tool: tool,
          toolCallId: toolCallId,
          arguments: arguments,
          context: context,
        );
        if (approved != null) {
          return _error(
            toolName: tool.name,
            toolCallId: toolCallId,
            arguments: arguments,
            message: approved,
          );
        }
    }

    final child = context.child(
      metadata: {'tool': tool.name, 'toolCallId': toolCallId},
    );
    final Result<Object?, AppFailure> outcome = await tool.execute(
      intent,
      arguments,
      child,
    );
    return outcome.fold(
      (value) => _success(
        toolName: tool.name,
        toolCallId: toolCallId,
        arguments: arguments,
        output: value?.toString() ?? 'ok',
      ),
      (failure) => _error(
        toolName: tool.name,
        toolCallId: toolCallId,
        arguments: arguments,
        message: failure.message,
      ),
    );
  }

  /// Returns `null` when approved, or the denial message.
  Future<String?> _requestApproval({
    required PiWireTool tool,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required ZfaContext context,
  }) async {
    final pending = Completer<_ApprovalDecision>();
    _pending[toolCallId] = pending;
    onRunPhase?.call(
      AgentRunPhaseAwaitingApproval.fromTrusted(
        toolCallId: toolCallId,
        toolName: tool.name,
        args: arguments,
      ),
    );

    final _ApprovalDecision decision;
    try {
      decision = await Future.any<_ApprovalDecision>([
        pending.future,
        context.cancellation.onCancel.then(
          (_) => _Cancelled(context.cancellation.reason),
        ),
      ]).timeout(approvalDeadline, onTimeout: () => const _Expired());
    } finally {
      _pending.remove(toolCallId);
    }

    switch (decision) {
      case _Granted():
        onRunPhase?.call(
          AgentRunPhaseExecutingTool.fromTrusted(
            toolCallId: toolCallId,
            toolName: tool.name,
          ),
        );
        return null;
      case _Rejected(:final reason):
        onRunPhase?.call(const AgentRunPhaseIdle());
        return 'tool "${tool.name}" was rejected by the operator'
            '${reason == null ? '' : ': $reason'}.';
      case _Cancelled(:final reason):
        onRunPhase?.call(const AgentRunPhaseIdle());
        return 'tool "${tool.name}" was cancelled before execution'
            '${reason == null ? '' : ': $reason'}.';
      case _Expired():
        onRunPhase?.call(const AgentRunPhaseIdle());
        return 'tool "${tool.name}" was not approved within '
            '${approvalDeadline.inSeconds}s; the gate denies by default.';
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

  AgentToolResult<PiToolWireDetails> _success({
    required String toolName,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required String output,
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
        record: record,
      ),
    );
  }

  AgentToolResult<PiToolWireDetails> _error({
    required String toolName,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required String message,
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
    onToolExecution?.call(record);
    return record;
  }
}
