import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

part 'tool_approval_intent.zorphy.dart';

/// Answers to a pending tool-approval request.
///
/// Approving releases a side effect, so it must never be replayed after a
/// crash; rejecting only prevents one and is idempotent.
@ZorphyIntent(replaySafe: false, name: 'tool_approval')
abstract class $ToolApprovalIntent {
  String get toolCallId;
}

@ZorphyIntent(replaySafe: false, name: 'approve_tool')
abstract class $ApproveToolIntent implements $ToolApprovalIntent {}

@ZorphyIntent(replaySafe: true, name: 'reject_tool')
abstract class $RejectToolIntent
    implements $ToolApprovalIntent, ZfaReplayDeclaringIntent {
  String get reason;
}
