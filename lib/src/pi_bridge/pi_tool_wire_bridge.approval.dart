// The approval gate of the zero-trust tool wire: the pending ask-user
// decisions, their parked completers, and the policy promotion.
part of 'pi_tool_wire_bridge.dart';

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

extension _PiToolWireApproval on PiToolWireBridge {
  /// Resolves the ask-user gate for [toolCallId] as approved.
  ///
  /// With [rememberForSession] the tool behind the gate is promoted to
  /// auto-approval for the rest of the session, so later calls skip the gate.
  /// Returns the promoted tool name, or `null` when nothing was promoted.
  String? _approve(String toolCallId, {bool rememberForSession = false}) {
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
  String? _reject(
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
        ApprovalAborted() => const _Rejected('approval aborted'),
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
    } on Object catch (_) {
      // Intentionally ignored: see the dartdoc.
    }
  }
}
