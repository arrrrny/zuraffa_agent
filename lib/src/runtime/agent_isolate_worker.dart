/// The worker half of the agent isolate split (ZAG-011, issue #215).
///
/// pi owns the agent loop, so the loop runs in a dedicated background isolate
/// ([AgentIsolateWorker]) while the main isolate keeps the read/projection
/// [ZfaStore] and the UI. The two halves talk over:
///
/// - a **control** port pair for commands (prompt / steer / follow-up / abort /
///   shutdown) and lifecycle events (ready / started / completed / failed /
///   aborted / stopped), and
/// - two [IsolateZfaLink]s that carry `ZorphyPatch` frames for
///   [AgentSessionDocument] and [ToolExecutionRecord].
///
/// The worker hosts pi's [Agent] and projects its [AgentEvent]s with
/// [PiEventPatchProjector] into a worker-local [ZfaStore]; after every
/// projection it diffs the resulting rows against what it last sent and
/// broadcasts only the change as a patch. The host replica applies the same
/// patches in order, so both sides converge without the entity ever crossing
/// the boundary.
library;

import 'dart:async';
import 'dart:isolate';

import 'package:pi/pi.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/entities/tool_execution_record/tool_execution_record.dart';
import '../observability/agent_xray.dart';
import '../pi_bridge/pi_event_patch_projector.dart';

part 'agent_isolate_worker/worker.dart';

/// A command the host isolate sends to [AgentIsolateWorker].
sealed class AgentIsolateCommand {
  const AgentIsolateCommand();
}

/// Runs one prompt turn in the worker's pi [Agent].
final class AgentPromptCommand extends AgentIsolateCommand {
  /// Creates a prompt command carrying the pi-supported [input].
  const AgentPromptCommand(this.input);

  /// The prompt input pi accepts (a `String`, content blocks, or messages).
  final Object input;
}

/// Queues a steering message for the running turn.
final class AgentSteerCommand extends AgentIsolateCommand {
  /// Creates a steer command.
  const AgentSteerCommand(this.message);

  /// The message pi injects during the next turn.
  final AgentMessage message;
}

/// Queues a follow-up message for after the running turn.
final class AgentFollowUpCommand extends AgentIsolateCommand {
  /// Creates a follow-up command.
  const AgentFollowUpCommand(this.message);

  /// The message pi injects after the current turn.
  final AgentMessage message;
}

/// Aborts the worker's pi run.
///
/// pi's abort is cooperative: it breaks the loop at the next event boundary,
/// which is also when in-flight tool execution stops.
final class AgentAbortCommand extends AgentIsolateCommand {
  /// Creates an abort command carrying the operator's [reason] when known.
  const AgentAbortCommand([this.reason]);

  /// Why the run was aborted (a cancelled `ZfaContext` reason, for example).
  final Object? reason;
}

/// Stops the worker: detaches from pi, closes the links, and releases ports.
final class AgentShutdownCommand extends AgentIsolateCommand {
  /// Creates a shutdown command.
  const AgentShutdownCommand();
}

/// Credits one applied patch back to the worker.
///
/// The worker keeps a bounded number of patch frames in flight; the host
/// acknowledges each frame after applying it, so a slow UI replica holds the
/// producer back instead of letting an unbounded queue grow between the
/// isolates.
final class AgentPatchAck extends AgentIsolateCommand {
  /// Creates a patch acknowledgement.
  const AgentPatchAck();
}

/// A lifecycle message [AgentIsolateWorker] sends to the host.
sealed class AgentIsolateEvent {
  const AgentIsolateEvent();
}

/// The worker is wired and listening; carries the host-bound ports.
///
/// The host builds its [IsolateZfaLink]s only after this handshake, because an
/// isolate cannot receive a `ReceivePort` from its parent: each side creates
/// its own ports and sends the matching `SendPort`s.
final class AgentIsolateReady extends AgentIsolateEvent {
  /// Creates the ready handshake.
  const AgentIsolateReady({
    required this.commands,
    required this.sessionPatches,
    required this.toolPatches,
  });

  /// Sends [AgentIsolateCommand]s to the worker.
  final SendPort commands;

  /// Receives [AgentSessionDocument] patch frames from the worker.
  final SendPort sessionPatches;

  /// Receives [ToolExecutionRecord] patch frames from the worker.
  final SendPort toolPatches;
}

/// A pi run started in the worker.
final class AgentRunStarted extends AgentIsolateEvent {
  /// Creates a run-started event.
  const AgentRunStarted();
}

/// The pi run finished normally and every pending patch was broadcast.
final class AgentRunCompleted extends AgentIsolateEvent {
  /// Creates a run-completed event.
  const AgentRunCompleted();
}

/// The pi run ended with an error.
final class AgentRunFailed extends AgentIsolateEvent {
  /// Creates a run-failed event.
  const AgentRunFailed(this.message);

  /// The failure text pi reported.
  final String message;
}

/// The pi run was aborted.
final class AgentRunAborted extends AgentIsolateEvent {
  /// Creates a run-aborted event carrying the abort [reason] when known.
  const AgentRunAborted({this.reason});

  /// Why the run was aborted.
  final Object? reason;
}

/// A worker command (steer / follow-up / abort) threw synchronously.
///
/// This is a command-level report, not a run outcome: the pi run keeps
/// executing and settles through its own terminal event ([AgentRunCompleted],
/// [AgentRunAborted] or [AgentRunFailed]).
final class AgentCommandFailed extends AgentIsolateEvent {
  /// Creates a command-failed report.
  const AgentCommandFailed(this.message);

  /// The error text the command threw.
  final String message;
}

/// The worker stopped and released its resources.
final class AgentWorkerStopped extends AgentIsolateEvent {
  /// Creates a worker-stopped event.
  const AgentWorkerStopped();
}

/// Everything a worker isolate needs to wire itself to its host.
///
/// It is deliberately plain data plus `SendPort`s so it can cross
/// `Isolate.spawn` unchanged.
final class AgentIsolateBootstrap {
  /// Creates a bootstrap.
  const AgentIsolateBootstrap({
    required this.control,
    required this.sessionPatches,
    required this.toolPatches,
    this.metadata = const <String, Object?>{},
  });

  /// Sends [AgentIsolateEvent]s back to the host.
  final SendPort control;

  /// Receives session patch frames sent by the host (the reverse direction of
  /// the session link; unused today but part of the symmetric transport).
  final SendPort sessionPatches;

  /// Receives tool patch frames sent by the host (the reverse direction of the
  /// tool link; unused today).
  final SendPort toolPatches;

  /// Host-defined extras (a session id, configuration keys, …).
  final Map<String, Object?> metadata;
}

/// Decodes a session patch frame received over the link.
AgentSessionDocumentPatch decodeAgentSessionPatch(Map<String, Object?> wire) =>
    AgentSessionDocumentPatch.fromWire(wire).getOrThrow();

/// Decodes a tool patch frame received over the link.
ToolExecutionRecordPatch decodeToolExecutionPatch(Map<String, Object?> wire) =>
    ToolExecutionRecordPatch.fromWire(wire).getOrThrow();
