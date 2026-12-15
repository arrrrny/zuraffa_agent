/// Intent-driven resolution of ask-user tool-approval gates (issue #218,
/// ZAG-009).
///
/// [PiToolWireBridge] parks an ask-user call until someone resolves it with
/// [PiToolWireBridge.approve] or [PiToolWireBridge.reject]. These use cases
/// are that someone, shaped as Zuraffa use cases over the generated
/// [ApproveToolIntent] / [RejectToolIntent], so a `zuraffa_ui` approval card
/// or a CLI prompt dispatches one intent instead of touching the bridge
/// directly.
///
/// With `rememberForSession` the decision is promoted to a session rule on
/// the bridge: a later call of the same tool skips the gate after an
/// approval, or is denied outright after a rejection.
///
/// The upstream pi port stays untouched: every type here is the wrapper's own
/// Zuraffa/Zorphy integration, and pi only sees the tool result the bridge
/// already produced.
library;

import 'package:zuraffa_core/zuraffa_core.dart'
    show AppFailure, Result, ZfaContext;

import '../../pi_bridge/pi_tool_wire_bridge.dart';
import '../intents/tool_approval_intent.dart';
import 'agent_usecase.dart';

/// Resolves a pending ask-user gate on [bridge] as approved.
///
/// The use case answers `true` when a parked gate was resolved and `false`
/// when [ApproveToolIntent.toolCallId] names no pending call (a stale or
/// duplicated click is a no-op, never a crash).
final class ApproveToolUseCase extends AgentUseCase<ApproveToolIntent, bool> {
  /// Creates the use case over [bridge].
  ///
  /// [rememberForSession] promotes the approved tool to auto-approval for the
  /// rest of the session.
  ApproveToolUseCase({required this.bridge, this.rememberForSession = false});

  /// The bridge whose pending approval gates this use case resolves.
  final PiToolWireBridge bridge;

  /// Whether an approval also becomes a session-wide auto-approval rule.
  final bool rememberForSession;

  @override
  Future<Result<bool, AppFailure>> execute(
    ApproveToolIntent intent,
    ZfaContext ctx,
  ) async {
    if (!bridge.pendingApprovals.contains(intent.toolCallId)) {
      return Result<bool, AppFailure>.ok(false);
    }
    bridge.approve(intent.toolCallId, rememberForSession: rememberForSession);
    return Result<bool, AppFailure>.ok(true);
  }
}

/// Resolves a pending ask-user gate on [bridge] as rejected.
///
/// The use case answers `true` when a parked gate was resolved and `false`
/// when [RejectToolIntent.toolCallId] names no pending call.
final class RejectToolUseCase extends AgentUseCase<RejectToolIntent, bool> {
  /// Creates the use case over [bridge].
  ///
  /// [rememberForSession] promotes the rejected tool to a session denial
  /// carrying the intent's reason.
  RejectToolUseCase({required this.bridge, this.rememberForSession = false});

  /// The bridge whose pending approval gates this use case resolves.
  final PiToolWireBridge bridge;

  /// Whether a rejection also becomes a session-wide denial rule.
  final bool rememberForSession;

  @override
  Future<Result<bool, AppFailure>> execute(
    RejectToolIntent intent,
    ZfaContext ctx,
  ) async {
    if (!bridge.pendingApprovals.contains(intent.toolCallId)) {
      return Result<bool, AppFailure>.ok(false);
    }
    bridge.reject(
      intent.toolCallId,
      reason: intent.reason,
      rememberForSession: rememberForSession,
    );
    return Result<bool, AppFailure>.ok(true);
  }
}
