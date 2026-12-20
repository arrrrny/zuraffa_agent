/// The host half of the agent isolate split (ZAG-011, issue #215).
///
/// [AgentIsolateHost] lives in the main (UI/CLI) isolate. It owns the
/// read/projection [ZfaStore], spawns the worker isolate that hosts pi's
/// [Agent], dispatches commands over the control port, and applies the
/// `ZorphyPatch` frames the worker broadcasts over two [IsolateZfaLink]s.
///
/// Cancellation is the host's `ZfaContext`: cancelling
/// [ZfaContext.cancellation] sends the worker pi's own abort, and an elapsed
/// [ZfaContext.deadline] does the same on its timer. The worker isolate never
/// outlives the host: [close] sends the shutdown command and waits for the
/// worker to release its links.
library;

import 'dart:async';
import 'dart:isolate';

import 'package:pi/pi.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/entities/tool_execution_record/tool_execution_record.dart';
import '../observability/agent_xray.dart';
import 'agent_isolate_worker.dart';
import 'app_lifecycle.dart';

/// Starts a worker isolate running [entryPoint] with [bootstrap].
///
/// Returns the spawned [Isolate] when one was created (so the host can watch
/// it for exit and errors), or `null` when the deployment runs the worker
/// in-process. The default is [Isolate.spawn].
typedef AgentIsolateSpawner = Future<Isolate?> Function(
  void Function(AgentIsolateBootstrap) entryPoint,
  AgentIsolateBootstrap bootstrap,
);

Future<Isolate?> _spawnIsolate(
  void Function(AgentIsolateBootstrap) entryPoint,
  AgentIsolateBootstrap bootstrap,
) =>
    // Paused until the host has registered its exit/error listeners: an
    // isolate that exits first never delivers its exit event, and the
    // handshake would await a worker that is already gone.
    Isolate.spawn(entryPoint, bootstrap, paused: true);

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
    await host._connect(entryPoint, spawner);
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

  Future<void> _connect(
    void Function(AgentIsolateBootstrap) entryPoint,
    AgentIsolateSpawner spawner,
  ) async {
    // The host seeds the same document the worker's projector starts from, so
    // the first diff patch has an identical baseline on both replicas.
    _seedSession();

    final control = ReceivePort();
    final sessionIn = ReceivePort();
    final toolIn = ReceivePort();
    _control = control;
    _sessionIn = sessionIn;
    _toolIn = toolIn;

    try {
      _controlSub = control.cast<AgentIsolateEvent>().listen(
        _onControlEvent,
        onDone: _onControlDone,
      );

      final isolate = await spawner(
        entryPoint,
        AgentIsolateBootstrap(
          control: control.sendPort,
          sessionPatches: sessionIn.sendPort,
          toolPatches: toolIn.sendPort,
        ),
      );
      _isolate = isolate;

      if (isolate != null) {
        final exitPort = ReceivePort();
        final errorPort = ReceivePort();
        _exitPort = exitPort;
        _errorPort = errorPort;
        isolate.addOnExitListener(exitPort.sendPort);
        isolate.addErrorListener(errorPort.sendPort);
        _exitSub = exitPort.listen(
          (_) => _onWorkerGone('worker isolate exited'),
        );
        _errorSub = errorPort.listen(
          (Object? message) => _onWorkerGone('$message'),
        );
        // The default spawner starts the worker paused so it cannot exit
        // between spawn and the listeners above; let it run now.
        final pauseCapability = isolate.pauseCapability;
        if (pauseCapability != null) isolate.resume(pauseCapability);
      }

      // A worker that never reaches its listening state (a spawn that stalls,
      // an entry point that throws before wiring) would await forever.
      final ready = await _ready.future.timeout(
        handshakeTimeout,
        onTimeout: () => throw AppFailure.unexpected(
          message:
              'worker handshake timed out after '
              '${handshakeTimeout.inMilliseconds}ms',
        ),
      );
      if (_closed) {
        throw AppFailure.cancelled(message: 'host closed before ready');
      }
      _commandsOut = ready.commands;
      // An abort requested before the handshake had no port to reach; replay
      // it now so pi's own abort is not lost.
      if (_abortRequested) {
        _commandsOut!.send(AgentAbortCommand(_abortReason));
      }
      _sessionLink = IsolateZfaLink<AgentSessionDocument>(
        outgoing: ready.sessionPatches,
        incoming: sessionIn,
        decoder: decodeAgentSessionPatch,
      );
      _toolLink = IsolateZfaLink<ToolExecutionRecord>(
        outgoing: ready.toolPatches,
        incoming: toolIn,
        decoder: decodeToolExecutionPatch,
      );
      _sessionSub = _sessionLink!.patches.listen(
        (patch) {
          _applySessionPatch(patch);
          _acknowledgePatch();
        },
        // A malformed frame or decoder failure arrives as an error on the
        // link; without a handler it becomes an unhandled async error and the
        // active run never settles.
        onError: (Object error, StackTrace stackTrace) {
          _failRun(AppFailure.from(error, stackTrace));
        },
      );
      _toolSub = _toolLink!.patches.listen(
        (patch) {
          _applyToolPatch(patch);
          _acknowledgePatch();
        },
        onError: (Object error, StackTrace stackTrace) {
          _failRun(AppFailure.from(error, stackTrace));
        },
      );

      _watchContext();
    } on Object {
      // A worker spawned for this attempt can never hand over now (it timed
      // out, or died, or the spawner threw): kill it so a failed connect does
      // not leak a live background isolate.
      _isolate?.kill(priority: Isolate.immediate);
      _isolate = null;
      if (!_ready.isCompleted) {
        // Nothing awaits the handshake once it timed out; complete it so a
        // late exit/error event is not surfaced as an unhandled async error.
        _ready.future.ignore();
        _ready.completeError(
          AppFailure.cancelled(message: 'host closed before ready'),
        );
      }
      // A throwing spawner or a worker that exits before the handshake must
      // not leak the ports and subscriptions this attempt opened.
      await _teardown();
      rethrow;
    }
  }

  void _watchContext() {
    final cancellation = context.cancellation;
    if (cancellation.isCancelled) {
      abort(reason: cancellation.reason);
    } else {
      // onCancel cannot be withdrawn, so the registration must not strongly
      // capture this host: a short-lived run sharing a session/root context
      // would otherwise be pinned in memory until the parent cancels. The
      // closure holds only a weak reference, so a collected host is simply
      // skipped when cancellation finally arrives.
      _watchCancellation(context, WeakReference<AgentIsolateHost>(this));
    }
    final deadline = context.deadline;
    if (deadline != null) {
      final remaining = deadline.difference(context.clock.now);
      _deadlineTimer = Timer(
        remaining.isNegative ? Duration.zero : remaining,
        () => abort(reason: 'deadline exceeded'),
      );
    }
  }

  /// Registers the cancellation abort holding only a weak host reference.
  ///
  /// Kept out of [_watchContext] on purpose: a closure shares its enclosing
  /// function's context, and that context also holds `this` for the deadline
  /// timer closure. Here the context holds only [weakHost].
  static void _watchCancellation(
    ZfaContext context,
    WeakReference<AgentIsolateHost> weakHost,
  ) {
    unawaited(
      context.cancellation.onCancel.then((_) {
        final host = weakHost.target;
        if (host == null || host._closed) return;
        host.abort(reason: host.context.cancellation.reason);
      }),
    );
  }

  void _onControlEvent(AgentIsolateEvent event) {
    switch (event) {
      case final AgentIsolateReady ready:
        if (!_ready.isCompleted) _ready.complete(ready);
      case AgentRunStarted():
        break;
      case AgentRunCompleted():
        _settleRun();
      case AgentRunFailed(:final message):
        _failRun(AppFailure.unexpected(message: message));
      case AgentRunAborted():
        _settleRun();
      case AgentCommandFailed():
        // A command-level error (steer/follow-up/abort) is not a run outcome:
        // the run keeps executing and settles through its own terminal event.
        break;
      case AgentWorkerStopped():
        if (!_stopped.isCompleted) _stopped.complete();
    }
  }

  void _onControlDone() {
    _workerGone = true;
    if (!_ready.isCompleted) {
      _ready.completeError(
        AppFailure.unexpected(message: 'worker isolate ended before ready'),
      );
    }
    if (!_stopped.isCompleted) _stopped.complete();
    _failRun(AppFailure.unexpected(message: 'worker isolate ended'));
  }

  void _onWorkerGone(String message) {
    _workerGone = true;
    // The control port belongs to the host, so its done event never fires for
    // a dead isolate: a worker that dies before the handshake must fail spawn
    // here instead of leaving it awaiting _ready forever.
    if (!_ready.isCompleted) {
      _ready.completeError(AppFailure.unexpected(message: message));
    }
    if (!_stopped.isCompleted) _stopped.complete();
    _failRun(AppFailure.unexpected(message: message));
  }

  void _settleRun() {
    final run = _activeRun;
    _activeRun = null;
    if (run != null && !run.isCompleted) {
      if (_abortRequested) {
        run.completeError(
          AppFailure.cancelled(
            message: _abortReason?.toString() ?? 'Operation cancelled',
          ),
        );
      } else {
        run.complete();
      }
    }
  }

  void _failRun(AppFailure failure) {
    final run = _activeRun;
    _activeRun = null;
    if (run != null && !run.isCompleted) run.completeError(failure);
  }

  /// Credits one applied frame back so the worker can send the next.
  void _acknowledgePatch() {
    if (_closed) return;
    _commandsOut?.send(const AgentPatchAck());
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
