/// The entity and intent surface the generated agent presentation stack binds
/// to.
///
/// `zuraffa_codegen`'s VPC emitter imports an intent's command class from the
/// feature's entity library, and its state emitter imports only that library
/// plus `package:zuraffa/zuraffa.dart`. This repo keeps the intents in their
/// own libraries and the zuraffa facade re-exports only a subset of zorphy, so
/// this library re-exports what the emitted state and controller need. It is
/// passed to `zfa make` as the steps' `entityPath`.
library;

// Patch-wire symbols (`ZorphyPatchWire`, `PatchValue`, `BoundaryOk`,
// `BoundaryErr`) used by the generated state part.
export 'package:zorphy_annotation/zorphy_annotation.dart';

export '../../domain/entities/agent_session_document/agent_session_document.dart';
export '../../domain/intents/agent_turn_intent.dart' show PromptAgentIntent;
export '../../domain/intents/tool_approval_intent.dart'
    show ApproveToolIntent, RejectToolIntent;
