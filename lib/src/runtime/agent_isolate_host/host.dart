/// The host side of the agent isolate split (ZAG-011, issue #215): the
/// [AgentIsolateHost] class that owns the main-isolate store and drives the
/// worker isolate.
part of '../agent_isolate_host.dart';

/// Drives the worker isolate from the main isolate.
final class AgentIsolateHost {
  AgentIsolateHost._({
    required this.store,
    required this.context,
    required this.sessionId,
    required this.workingDirectory,
    required this.modelId,
    required this.providerId,
    required this.shutdownTimeout,
    required this.handshakeTimeout,
  });

  /// The UI isolate's projection store the worker's patches are applied to.
  final ZfaStore store;

  /// The execution context whose cancellation and deadline abort the worker.
  final ZfaContext context;

  /// The session identity every projected row is keyed by.
  final String sessionId;

  /// The working directory stamped onto the seeded session document.
  final String workingDirectory;

  /// The model identity stamped onto the seeded session document.
  final String modelId;

  /// The provider identity stamped onto the seeded session document.
  final String providerId;

  /// How long [close] waits for the worker to report stopped before it kills
  /// the isolate. Bounds a close() against a worker stuck inside a pi turn.
  final Duration shutdownTimeout;

  /// How long [_connect] waits for the worker's ready handshake before it
  /// abandons and kills the spawn. Bounds a worker that never starts listening.
  final Duration handshakeTimeout;

  ReceivePort? _control;
  ReceivePort? _sessionIn;
  ReceivePort? _toolIn;
  SendPort? _commandsOut;
  IsolateZfaLink<AgentSessionDocument>? _sessionLink;
  IsolateZfaLink<ToolExecutionRecord>? _toolLink;
  StreamSubscription<ZorphyPatch<AgentSessionDocument>>? _sessionSub;
  StreamSubscription<ZorphyPatch<ToolExecutionRecord>>? _toolSub;
  StreamSubscription<AgentIsolateEvent>? _controlSub;
  ReceivePort? _exitPort;
  ReceivePort? _errorPort;
  StreamSubscription<Object?>? _exitSub;
  StreamSubscription<Object?>? _errorSub;
  Isolate? _isolate;

  final Completer<AgentIsolateReady> _ready = Completer<AgentIsolateReady>();
  final Completer<void> _stopped = Completer<void>();
  Completer<void>? _activeRun;
  Future<void> _tail = Future<void>.value();
  Timer? _deadlineTimer;
  bool _closed = false;
  bool _suspended = false;
  bool _workerGone = false;
  bool _abortRequested = false;
  Object? _abortReason;

  /// Spawns a worker isolate and returns the connected host.
  ///
  /// [entryPoint] is the top-level function the worker isolate runs: it builds
  /// the pi [Agent] (which cannot cross an isolate boundary) and starts an
  /// [AgentIsolateWorker] with the bootstrap it receives. [spawner] is
  /// injectable so a test can run both halves in one isolate.
  ///
  /// The host seeds [store] with the session document the worker's projector
  /// starts from, so the first broadcast patch applies to the same baseline on
  /// both sides. The store must have [AgentSessionDocument.descriptor] and
  /// [ToolExecutionRecord.descriptor] registered.
  static Future<AgentIsolateHost> spawn({
    required ZfaStore store,
    required ZfaContext context,
    required String sessionId,
    required String workingDirectory,
    required String modelId,
    required String providerId,
    required void Function(AgentIsolateBootstrap) entryPoint,
    AgentIsolateSpawner spawner = _spawnIsolate,
    Duration shutdownTimeout = const Duration(seconds: 30),
    Duration handshakeTimeout = const Duration(seconds: 30),
  }) async {
    final host = AgentIsolateHost._(
      store: store,
      context: context,
      sessionId: sessionId,
      workingDirectory: workingDirectory,
      modelId: modelId,
      providerId: providerId,
      shutdownTimeout: shutdownTimeout,
      handshakeTimeout: handshakeTimeout,
    );
    await _connect(host, entryPoint, spawner);
    return host;
  }

  /// Sends one prompt to the worker and completes when that pi run settles.
  ///
  /// Prompts are serialized: a second prompt waits for the first run to
  /// finish, because pi refuses to start a run while one is active.
  Future<void> prompt(Object input) {
    final next = _tail.then((_) async {
      // A prompt queued behind the active run when close() ran would
      // otherwise send on a dead port and await a run nothing can settle.
      if (_closed) {
        throw AppFailure.cancelled(message: 'host closed');
      }
      if (_suspended) {
        throw AppFailure.cancelled(message: 'host suspended by app lifecycle');
      }
      if (_workerGone) {
        throw AppFailure.unexpected(message: 'worker isolate is gone');
      }
      // A prompt on an already-cancelled or expired context has no run left
      // to start: fail it now instead of dispatching work nothing will settle.
      final cancellation = context.cancellation;
      if (cancellation.isCancelled) {
        throw AppFailure.cancelled(
          message: cancellation.reason?.toString() ?? 'Operation cancelled',
        );
      }
      final deadline = context.deadline;
      if (deadline != null && !context.clock.now.isBefore(deadline)) {
        throw AppFailure.timeout(message: 'deadline exceeded');
      }
      _abortRequested = false;
      _abortReason = null;
      final run = Completer<void>();
      _activeRun = run;
      _commandsOut!.send(AgentPromptCommand(input));
      await run.future;
    });
    _tail = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  /// Queues a steering message for the worker's running pi turn.
  void steer(AgentMessage message) {
    _throwIfUnavailable();
    _commandsOut!.send(AgentSteerCommand(message));
  }

  /// Queues a follow-up message for after the worker's running pi turn.
  void followUp(AgentMessage message) {
    _throwIfUnavailable();
    _commandsOut!.send(AgentFollowUpCommand(message));
  }

  /// Whether a lifecycle suspend is holding new prompts.
  bool get isSuspended => _suspended;

  /// Handles one app-lifecycle transition (issue #279).
  ///
  /// The hook a Flutter host forwards `AppLifecycleListener`'s
  /// `onStateChange` to; backgrounding aborts the active pi turn and waits for
  /// it to settle, foregrounding lets the next prompt through.
  Future<void> handleAppLifecycleState(ZfaAppLifecycleState state) async {
    if (state.isForeground) {
      resumeLifecycle();
      return;
    }
    await suspendForLifecycle();
  }

  /// Suspends prompts and aborts the active pi turn cooperatively.
  ///
  /// The abort is the worker's own (pi's `Agent.abort`), so active HTTP/SSE
  /// streams end and running tools observe it; this waits for the run's
  /// settle event before returning. Idempotent.
  Future<void> suspendForLifecycle() async {
    if (_suspended || _closed) return;
    _suspended = true;
    abort(reason: 'app lifecycle suspended');
    await _tail;
  }

  /// Resumes after [suspendForLifecycle]; queued work is not re-driven.
  void resumeLifecycle() {
    _suspended = false;
  }

  /// Aborts the worker's pi run.
  ///
  /// This is the same abort [ZfaContext.cancellation] triggers; it is exposed
  /// for a UI that wants an explicit stop button.
  void abort({Object? reason}) {
    if (_closed) return;
    _abortRequested = true;
    _abortReason = reason;
    AgentXray.noteAbort(reason);
    _commandsOut?.send(AgentAbortCommand(reason));
  }

  /// Shuts the worker down and releases every port and subscription.
  ///
  /// Bounded: a worker that never reports stopped (a pi turn stuck inside the
  /// isolate) is killed after [shutdownTimeout] instead of hanging the caller
  /// forever, and a close() issued before the handshake completes unwinds the
  /// pending spawn instead of waiting on a worker that never started.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _deadlineTimer?.cancel();
    _deadlineTimer = null;
    _commandsOut?.send(const AgentShutdownCommand());
    _failRun(
      this,
      AppFailure.cancelled(message: _abortReason?.toString() ?? 'host closed'),
    );
    if (!_ready.isCompleted) {
      // No worker ever handed over: fail the pending handshake so a _connect
      // still awaiting it unwinds. The ignore() keeps the error from being
      // reported as unhandled when nothing is awaiting it.
      _ready.future.ignore();
      _ready.completeError(
        AppFailure.cancelled(message: 'host closed before ready'),
      );
      if (!_stopped.isCompleted) _stopped.complete();
    }
    try {
      // The worker closes its links before it reports stopped, so waiting for
      // the event guarantees no patch is lost on the way out. A dead isolate
      // also completes it through the control port's done event.
      await _stopped.future.timeout(shutdownTimeout);
    } on TimeoutException {
      // The worker never answered the shutdown: kill it hard and stop
      // waiting. The teardown below releases its ports either way.
      _isolate?.kill(priority: Isolate.immediate);
    }
    await _teardown();
  }

  /// Releases every port and subscription the host opened.
  ///
  /// Idempotent: each field is cleared as it is released, so the close() path
  /// and a failed [_connect] cannot double-release, and a port is always
  /// closed exactly once.
  Future<void> _teardown() async {
    await _exitSub?.cancel();
    _exitSub = null;
    await _errorSub?.cancel();
    _errorSub = null;
    await _sessionSub?.cancel();
    _sessionSub = null;
    await _toolSub?.cancel();
    _toolSub = null;
    await _controlSub?.cancel();
    _controlSub = null;
    await _sessionLink?.close();
    _sessionLink = null;
    await _toolLink?.close();
    _toolLink = null;
    // The links only cancel their incoming subscription; the ports themselves
    // belong to this isolate and keep it alive until they are closed.
    _sessionIn?.close();
    _sessionIn = null;
    _toolIn?.close();
    _toolIn = null;
    _control?.close();
    _control = null;
    _exitPort?.close();
    _exitPort = null;
    _errorPort?.close();
    _errorPort = null;
  }

  void _applySessionPatch(ZorphyPatch<AgentSessionDocument> patch) {
    if (patch is! AgentSessionDocumentPatch || patch.isEmpty) return;
    final existing = store.read(AgentSessionDocument.descriptor, sessionId);
    if (existing == null) {
      // The row was removed behind the host: reconstruct the seed baseline so
      // the frame is applied instead of silently acknowledged and lost.
      final row = patch.apply(_seedDocument());
      store.upsert(AgentSessionDocument.descriptor, row);
      AgentXray.noteSession(row);
      return;
    }
    store.patch(AgentSessionDocument.descriptor, sessionId, patch);
    final row = store.read(AgentSessionDocument.descriptor, sessionId);
    if (row != null) AgentXray.noteSession(row);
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

  /// Seeds the session row the worker projects against.
  ///
  /// A fresh session gets the zeroed document. A resumed one keeps its
  /// accumulated counters (turn count, tokens, cost) and only its run metadata
  /// is reconciled, mirroring `PiEventPatchProjector`'s seed: a full upsert
  /// here would silently drop state no later patch restores.
  void _seedSession() {
    final existing = store.read(AgentSessionDocument.descriptor, sessionId);
    if (existing == null) {
      store.upsert(AgentSessionDocument.descriptor, _seedDocument());
      return;
    }
    var patch = AgentSessionDocumentPatch();
    if (existing.workingDirectory != workingDirectory) {
      patch = patch.withWorkingDirectory(workingDirectory);
    }
    if (existing.modelId != modelId) {
      patch = patch.withModelId(modelId);
    }
    if (existing.providerId != providerId) {
      patch = patch.withProviderId(providerId);
    }
    if (patch.isNotEmpty) {
      store.patch(AgentSessionDocument.descriptor, sessionId, patch);
    }
  }

  void _applyToolPatch(ZorphyPatch<ToolExecutionRecord> raw) {
    if (raw is! ToolExecutionRecordPatch || raw.isEmpty) return;
    final session = raw.sessionId.valueOrNull;
    final toolCallId = raw.toolCallId.valueOrNull;
    if (session == null || toolCallId == null) return;
    final key = <String, Object?>{
      'sessionId': session,
      'toolCallId': toolCallId,
    };
    final existing = store.read(ToolExecutionRecord.descriptor, key);
    if (existing == null) {
      // The worker diffs a new tool record from the canonical empty record;
      // the host reconstructs the same baseline so the first patch creates
      // the row.
      final base = ToolExecutionRecord.fromTrusted(
        sessionId: session,
        toolCallId: toolCallId,
        toolName: '',
        arguments: const <String, Object?>{},
        isError: false,
        turnIndex: 0,
      );
      store.upsert(ToolExecutionRecord.descriptor, raw.apply(base));
      final row = store.read(ToolExecutionRecord.descriptor, key);
      if (row != null) AgentXray.noteTool(row);
      return;
    }
    store.patch(ToolExecutionRecord.descriptor, key, raw);
    final row = store.read(ToolExecutionRecord.descriptor, key);
    if (row != null) AgentXray.noteTool(row);
  }

  void _throwIfClosed() {
    if (_closed) {
      throw StateError('AgentIsolateHost is closed');
    }
  }

  /// Rejects a command the host can no longer deliver: closed, or the worker
  /// isolate died and its command port is dead.
  void _throwIfUnavailable() {
    _throwIfClosed();
    if (_workerGone) {
      throw AppFailure.unexpected(message: 'worker isolate is gone');
    }
  }
}
