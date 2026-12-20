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

/// Hosts pi's [Agent] in a background isolate and broadcasts projected
/// patches to the host replica.
///
/// One worker hosts one [Agent] and one session: the projection store is
/// worker-local ([ZfaStore]) and the patches it broadcasts are diffs against
/// the rows it last sent, so the host applies the same deltas in the same
/// order.
final class AgentIsolateWorker {
  /// Creates a worker over [agent], projecting into [store].
  ///
  /// [store] must have [AgentSessionDocument.descriptor] and
  /// [ToolExecutionRecord.descriptor] registered. [scheduler] is the
  /// projector's frame scheduler (the default is a real [Timer]); tests hold
  /// frames to observe a coalesced burst.
  AgentIsolateWorker({
    required this._agent,
    required this._store,
    required this.sessionId,
    required this.workingDirectory,
    required this.modelId,
    required this.providerId,
    this._scheduler,
    this.patchWindow = defaultPatchWindow,
  });

  /// The session identity every projected row is keyed by.
  final String sessionId;

  /// The working directory stamped onto the session document.
  final String workingDirectory;

  /// The model identity stamped onto the session document.
  final String modelId;

  /// The provider identity stamped onto the session document.
  final String providerId;

  /// The default bound on patch frames in flight to the host.
  static const int defaultPatchWindow = 32;

  /// How many patch frames may be unacknowledged before the worker waits.
  ///
  /// A frame is acknowledged by [AgentPatchAck] after the host applies it, so
  /// this is the end-to-end backpressure bound across the isolate boundary.
  final int patchWindow;

  final Agent _agent;
  final ZfaStore _store;
  final PiProjectorScheduler? _scheduler;

  late final PiEventPatchProjector _projector;
  IsolateZfaLink<AgentSessionDocument>? _sessionLink;
  IsolateZfaLink<ToolExecutionRecord>? _toolLink;
  ReceivePort? _commands;
  ReceivePort? _sessionIn;
  ReceivePort? _toolIn;
  StreamSubscription<AgentIsolateCommand>? _commandsSub;
  SendPort? _control;
  void Function()? _unsubscribe;

  AgentSessionDocument? _lastSession;
  final Map<String, ToolExecutionRecord> _lastTools =
      <String, ToolExecutionRecord>{};

  /// The tool call ids the projector wrote since the last broadcast.
  final Set<String> _dirtyToolIds = <String>{};
  int _toolRowsExamined = 0;

  /// How many tool rows the last broadcast read from the store.
  ///
  /// Diagnostic for the dirty-only contract: the broadcast reads one row per
  /// changed tool call id, so this stays bounded by the frame's changes and
  /// never grows with the session's tool history.
  int get lastBroadcastToolRowsRead => _toolRowsExamined;

  Future<void> _sessionTail = Future<void>.value();
  Future<void> _toolTail = Future<void>.value();
  Object? _tailFailure;
  int _inFlight = 0;
  final List<Completer<void>> _creditWaiters = <Completer<void>>[];
  bool _closing = false;
  Future<void>? _run;
  bool _abortRequested = false;
  Object? _abortReason;
  bool _stopped = false;

  /// The pi agent this worker hosts.
  Agent get agent => _agent;

  /// Whether a run is currently in flight.
  bool get isRunning => _run != null;

  /// Wires the worker to the host described by [bootstrap].
  ///
  /// Sends [AgentIsolateReady] with the worker's own ports and starts
  /// listening for commands. Idempotent: a second call is a no-op.
  void start(AgentIsolateBootstrap bootstrap) {
    if (_commands != null) return;
    _control = bootstrap.control;

    final sessionIn = ReceivePort();
    final toolIn = ReceivePort();
    final commands = ReceivePort();
    _commands = commands;
    _sessionIn = sessionIn;
    _toolIn = toolIn;

    _sessionLink = IsolateZfaLink<AgentSessionDocument>(
      outgoing: bootstrap.sessionPatches,
      incoming: sessionIn,
      decoder: decodeAgentSessionPatch,
    );
    _toolLink = IsolateZfaLink<ToolExecutionRecord>(
      outgoing: bootstrap.toolPatches,
      incoming: toolIn,
      decoder: decodeToolExecutionPatch,
    );

    // Rows already in the store have never been sent (the last-sent map starts
    // empty), so the first broadcast must still diff them. Seeding once at
    // start keeps that behaviour while every later frame reads only changes.
    _dirtyToolIds.addAll(
      _store
          .readAll(ToolExecutionRecord.descriptor)
          .where((record) => record.sessionId == sessionId)
          .map((record) => record.toolCallId),
    );
    _projector = PiEventPatchProjector(
      store: _store,
      sessionId: sessionId,
      workingDirectory: workingDirectory,
      modelId: modelId,
      providerId: providerId,
      scheduler: _frameScheduler,
      onToolChanged: _dirtyToolIds.add,
    );
    // A resumed session already has a row: diffing from it keeps the first
    // patch relative to what the host replica actually holds. Diffing from a
    // zeroed seed instead never clears fields the resumed row carries but the
    // fresh document leaves unset, so the two replicas diverge.
    //
    // This baseline is only as good as the store it reads: the daemon builds
    // its worker store fresh in AgentDaemonServer.start(), so a resumed row
    // that lives only on the client replica is not seen there and the first
    // patch still diffs from the seed. Hydrating the worker store is what
    // extends this fix to the daemon path.
    _lastSession =
        _store.read(AgentSessionDocument.descriptor, sessionId) ??
        _seedDocument();
    _unsubscribe = _agent.subscribe((event) {
      _projector.project(event);
      // Only a terminal event flushes synchronously; every other event's write
      // is coalesced into a frame, and the frame scheduler broadcasts after it.
      // Broadcasting per event would defeat that coalescing and re-sort the
      // whole tool table on every token.
      if (event is AgentEnd || event is TurnEnd || event is ToolExecutionEnd) {
        _broadcast();
      }
    });

    bootstrap.control.send(
      AgentIsolateReady(
        commands: commands.sendPort,
        sessionPatches: sessionIn.sendPort,
        toolPatches: toolIn.sendPort,
      ),
    );
    _commandsSub = commands.cast<AgentIsolateCommand>().listen(_onCommand);
  }

  /// Runs a prompt and completes when the pi run settles.
  Future<void> prompt(Object input) {
    _abortRequested = false;
    _abortReason = null;
    // A tail failure recorded between runs (a coalesced frame broadcast after
    // the previous run's terminal event) belongs to that run, not this one:
    // clearing it here keeps the next terminal event from blaming a healthy
    // run for an earlier send failure.
    _tailFailure = null;
    final run = _run = _prompt(input);
    return run.whenComplete(() {
      if (identical(_run, run)) _run = null;
    });
  }

  /// Queues a steering message on the running pi turn.
  void steer(AgentMessage message) => _agent.steer(message);

  /// Queues a follow-up message for after the running pi turn.
  void followUp(AgentMessage message) => _agent.followUp(message);

  /// Aborts the running pi run.
  ///
  /// pi owns the loop, so this is pi's own cooperative abort: the loop breaks
  /// at its next event boundary and any in-flight tool execution stops.
  void abort([Object? reason]) {
    _abortRequested = true;
    _abortReason = reason;
    AgentXray.noteAbort(reason);
    _agent.abort();
  }

  /// Stops the worker and releases every resource it holds.
  Future<void> stop() async {
    if (_stopped) return;
    _agent.abort();
    _unsubscribe?.call();
    _unsubscribe = null;
    if (_commands != null) {
      _projector.dispose();
      _broadcast();
    }
    _closing = true;
    _stopped = true;
    _releaseCredit();
    // A rejected tail must not skip the port cleanup below: every frame is
    // already settled or abandoned at this point, so their errors have
    // nothing left to report and are drained silently.
    await _drainTailsIgnoringErrors();
    await _commandsSub?.cancel();
    _commandsSub = null;
    _commands?.close();
    _commands = null;
    await _sessionLink?.close();
    _sessionLink = null;
    await _toolLink?.close();
    _toolLink = null;
    // The links only cancel their incoming subscription; the ports keep this
    // isolate alive until they are closed.
    _sessionIn?.close();
    _sessionIn = null;
    _toolIn?.close();
    _toolIn = null;
    _control?.send(const AgentWorkerStopped());
  }

  Future<void> _prompt(Object input) async {
    _control?.send(const AgentRunStarted());
    try {
      await _agent.prompt(input);
      _broadcast();
      // The terminal event must not overtake the frames broadcast just above:
      // each send is queued asynchronously and may wait for credit, so drain
      // both tails before telling the host the run settled.
      await _sessionTail;
      await _toolTail;
      final tailFailure = _tailFailure;
      _tailFailure = null;
      if (tailFailure != null) {
        _control?.send(AgentRunFailed(tailFailure.toString()));
      } else if (_abortRequested) {
        _control?.send(AgentRunAborted(reason: _abortReason));
      } else {
        _control?.send(const AgentRunCompleted());
      }
    } on Object catch (error) {
      _broadcast();
      // A tail that already failed (the error being reported) must not throw
      // again here and swallow the terminal event.
      await _drainTailsIgnoringErrors();
      // This run's failure is the error above; a patch lost on the way out is
      // part of it, not a second failure to report on the next run.
      _tailFailure = null;
      _control?.send(AgentRunFailed(error.toString()));
    }
  }

  void _onCommand(AgentIsolateCommand command) {
    switch (command) {
      case AgentPromptCommand(:final input):
        // One run at a time: the host serializes prompts, and a second prompt
        // while one is in flight is a host bug, reported rather than crashing
        // the isolate.
        if (_run != null) {
          _control?.send(const AgentRunFailed('a pi run is already active'));
          return;
        }
        unawaited(prompt(input));
      case AgentSteerCommand(:final message):
        _guard(() => steer(message));
      case AgentFollowUpCommand(:final message):
        _guard(() => followUp(message));
      case AgentAbortCommand(:final reason):
        _guard(() => abort(reason));
      case AgentPatchAck():
        _acknowledge();
      case AgentShutdownCommand():
        unawaited(stop());
    }
  }

  /// Runs [action], reporting a synchronous throw to the host instead of
  /// letting it escape the command listener and become an uncaught error in
  /// the worker isolate.
  ///
  /// The report is [AgentCommandFailed], never [AgentRunFailed]: both the host
  /// and the daemon treat the latter as terminal for the active run, so a
  /// steer/follow-up/abort throw would complete the caller's prompt with a
  /// failure while pi keeps executing (and reject the next prompt with "a pi
  /// run is already active"). A command error is not a run outcome.
  void _guard(void Function() action) {
    try {
      action();
    } on Object catch (error) {
      _control?.send(AgentCommandFailed(error.toString()));
    }
  }

  AgentSessionDocument _seedDocument() => AgentSessionDocument.fromTrusted(
    sessionId: sessionId,
    workingDirectory: workingDirectory,
    modelId: modelId,
    providerId: providerId,
    runPhase: const AgentRunPhaseIdle(),
    turnCount: 0,
    inputTokens: 0,
    outputTokens: 0,
    cacheReadTokens: 0,
    totalCostUsd: 0,
    supervisorCrashCount: 0,
  );

  ToolExecutionRecord _emptyTool(String toolCallId) =>
      ToolExecutionRecord.fromTrusted(
        sessionId: sessionId,
        toolCallId: toolCallId,
        toolName: '',
        arguments: const <String, Object?>{},
        isError: false,
        turnIndex: 0,
      );

  PiProjectorCancel _frameScheduler(Duration delay, void Function() onFrame) {
    final schedule = _scheduler ?? _timerScheduler;
    return schedule(delay, () {
      onFrame();
      _broadcast();
    });
  }

  PiProjectorCancel _timerScheduler(Duration delay, void Function() onFrame) {
    final timer = Timer(delay, onFrame);
    return timer.cancel;
  }

  /// Diffs the projected rows against what was last sent and broadcasts the
  /// changes, in row-key order, over the two links.
  ///
  /// Idempotent: a call with nothing changed sends nothing. The patch queues
  /// preserve send order within each link and respect the link's backpressure
  /// gate, so a paused host replica holds the worker rather than dropping a
  /// frame.
  void _broadcast() {
    if (_stopped || _sessionLink == null) return;

    final session = _store.read(AgentSessionDocument.descriptor, sessionId);
    if (session != null) {
      final previous = _lastSession;
      final patch = previous == null
          ? AgentSessionDocumentPatch.diff(_seedDocument(), session)
          : AgentSessionDocumentPatch.diff(previous, session);
      if (patch.isNotEmpty) {
        _lastSession = session;
        _enqueueSession(patch);
      }
    }

    // Dirty-only: the projector reports every row it wrote, so this reads one
    // row per change instead of the session's whole tool table, sorted, per
    // frame. The ids are sorted so the patch order stays deterministic.
    final dirty = _dirtyToolIds.toList()..sort();
    _dirtyToolIds.clear();
    _toolRowsExamined = 0;
    for (final toolCallId in dirty) {
      _toolRowsExamined++;
      final tool = _store.read(
        ToolExecutionRecord.descriptor,
        <String, Object?>{'sessionId': sessionId, 'toolCallId': toolCallId},
      );
      if (tool == null) continue;
      final previous = _lastTools[toolCallId];
      final diff = previous == null
          ? ToolExecutionRecordPatch.diff(_emptyTool(toolCallId), tool)
          : ToolExecutionRecordPatch.diff(previous, tool);
      if (diff.isEmpty) continue;
      _lastTools[toolCallId] = tool;
      // The host resolves the row's composite key from the patch itself, so
      // every tool patch carries its principal key fields.
      _enqueueTool(
        diff.compose(
          ToolExecutionRecordPatch()
              .withSessionId(sessionId)
              .withToolCallId(toolCallId),
        ),
      );
    }
  }

  void _enqueueSession(AgentSessionDocumentPatch patch) {
    _sessionTail = _sessionTail.then((_) async {
      final reserved = await _acquireCredit();
      try {
        await _sessionLink!.send(patch);
      } on Object catch (error) {
        if (reserved) _rollbackCredit();
        // The tail itself must never carry the error: a rejected tail skips
        // every frame queued behind it forever. Keep the first failure for the
        // run's terminal event to report instead.
        _tailFailure ??= error;
      }
    });
  }

  void _enqueueTool(ToolExecutionRecordPatch patch) {
    _toolTail = _toolTail.then((_) async {
      final reserved = await _acquireCredit();
      try {
        await _toolLink!.send(patch);
      } on Object catch (error) {
        if (reserved) _rollbackCredit();
        _tailFailure ??= error;
      }
    });
  }

  Future<void> _drainTailsIgnoringErrors() async {
    try {
      await _sessionTail;
    } on Object {
      // The run's terminal event reports the failure.
    }
    try {
      await _toolTail;
    } on Object {
      // The run's terminal event reports the failure.
    }
  }

  /// Reserves one credit slot, waiting until fewer than [patchWindow] frames
  /// are unacknowledged.
  ///
  /// The slot is reserved here (synchronously, before the caller's send) so
  /// the two concurrent queues cannot both pass the check at
  /// `patchWindow - 1` and put `patchWindow + 1` frames in flight. Answers
  /// whether a slot was reserved; a closing worker reserves none.
  Future<bool> _acquireCredit() async {
    while (!_closing && _inFlight >= patchWindow) {
      final waiter = Completer<void>();
      _creditWaiters.add(waiter);
      await waiter.future;
    }
    if (_closing) return false;
    _inFlight++;
    return true;
  }

  /// Returns a reserved slot that was never used because its send failed.
  void _rollbackCredit() {
    if (_inFlight > 0) _inFlight--;
    if (_creditWaiters.isNotEmpty) _creditWaiters.removeAt(0).complete();
  }

  void _acknowledge() {
    if (_inFlight > 0) _inFlight--;
    if (_creditWaiters.isNotEmpty) _creditWaiters.removeAt(0).complete();
  }

  void _releaseCredit() {
    for (final waiter in _creditWaiters) {
      if (!waiter.isCompleted) waiter.complete();
    }
    _creditWaiters.clear();
  }
}
