/// The connection side of [AgentIsolateHost]: spawning the worker, wiring its
/// ports and links, watching the host context, and tearing it all down.
part of '../agent_isolate_host.dart';

/// Connects [host] to a worker isolate running [entryPoint].
///
/// Seeds the session row, opens the control/session/tool ports, spawns (or
/// injects) the worker, wires its exit and error listeners, waits for the
/// ready handshake, builds the two patch links and their subscriptions, and
/// starts watching the host context. On any failure the spawned isolate is
/// killed and the attempt's ports and subscriptions are released before the
/// error is rethrown, so a failed connect never leaks a live worker.
Future<void> _connect(
  AgentIsolateHost host,
  void Function(AgentIsolateBootstrap) entryPoint,
  AgentIsolateSpawner spawner,
) async {
  // The host seeds the same document the worker's projector starts from, so
  // the first diff patch has an identical baseline on both replicas.
  host._seedSession();

  final control = ReceivePort();
  final sessionIn = ReceivePort();
  final toolIn = ReceivePort();
  host._control = control;
  host._sessionIn = sessionIn;
  host._toolIn = toolIn;

  try {
    host._controlSub = control.cast<AgentIsolateEvent>().listen(
      (event) => _onControlEvent(host, event),
      onDone: () => _onControlDone(host),
    );

    final isolate = await spawner(
      entryPoint,
      AgentIsolateBootstrap(
        control: control.sendPort,
        sessionPatches: sessionIn.sendPort,
        toolPatches: toolIn.sendPort,
      ),
    );
    host._isolate = isolate;

    if (isolate != null) {
      final exitPort = ReceivePort();
      final errorPort = ReceivePort();
      host._exitPort = exitPort;
      host._errorPort = errorPort;
      isolate.addOnExitListener(exitPort.sendPort);
      isolate.addErrorListener(errorPort.sendPort);
      host._exitSub = exitPort.listen(
        (_) => _onWorkerGone(host, 'worker isolate exited'),
      );
      host._errorSub = errorPort.listen(
        (Object? message) => _onWorkerGone(host, '$message'),
      );
      // The default spawner starts the worker paused so it cannot exit
      // between spawn and the listeners above; let it run now.
      final pauseCapability = isolate.pauseCapability;
      if (pauseCapability != null) isolate.resume(pauseCapability);
    }

    // A worker that never reaches its listening state (a spawn that stalls,
    // an entry point that throws before wiring) would await forever.
    final ready = await host._ready.future.timeout(
      host.handshakeTimeout,
      onTimeout: () => throw AppFailure.unexpected(
        message:
            'worker handshake timed out after '
            '${host.handshakeTimeout.inMilliseconds}ms',
      ),
    );
    if (host._closed) {
      throw AppFailure.cancelled(message: 'host closed before ready');
    }
    host._commandsOut = ready.commands;
    // An abort requested before the handshake had no port to reach; replay
    // it now so pi's own abort is not lost.
    if (host._abortRequested) {
      host._commandsOut!.send(AgentAbortCommand(host._abortReason));
    }
    host._sessionLink = IsolateZfaLink<AgentSessionDocument>(
      outgoing: ready.sessionPatches,
      incoming: sessionIn,
      decoder: decodeAgentSessionPatch,
    );
    host._toolLink = IsolateZfaLink<ToolExecutionRecord>(
      outgoing: ready.toolPatches,
      incoming: toolIn,
      decoder: decodeToolExecutionPatch,
    );
    host._sessionSub = host._sessionLink!.patches.listen(
      (patch) {
        host._applySessionPatch(patch);
        _acknowledgePatch(host);
      },
      // A malformed frame or decoder failure arrives as an error on the
      // link; without a handler it becomes an unhandled async error and the
      // active run never settles.
      onError: (Object error, StackTrace stackTrace) {
        _failRun(host, AppFailure.from(error, stackTrace));
      },
    );
    host._toolSub = host._toolLink!.patches.listen(
      (patch) {
        host._applyToolPatch(patch);
        _acknowledgePatch(host);
      },
      onError: (Object error, StackTrace stackTrace) {
        _failRun(host, AppFailure.from(error, stackTrace));
      },
    );

    _watchContext(host);
  } on Object {
    // A worker spawned for this attempt can never hand over now (it timed
    // out, or died, or the spawner threw): kill it so a failed connect does
    // not leak a live background isolate.
    host._isolate?.kill(priority: Isolate.immediate);
    host._isolate = null;
    if (!host._ready.isCompleted) {
      // Nothing awaits the handshake once it timed out; complete it so a
      // late exit/error event is not surfaced as an unhandled async error.
      host._ready.future.ignore();
      host._ready.completeError(
        AppFailure.cancelled(message: 'host closed before ready'),
      );
    }
    // A throwing spawner or a worker that exits before the handshake must
    // not leak the ports and subscriptions this attempt opened.
    await host._teardown();
    rethrow;
  }
}

/// Wires [host]'s cancellation and deadline to the worker's abort.
///
/// A cancelled context aborts immediately; a deadline arms a timer that
/// aborts when it fires. The cancellation registration holds only a weak
/// host reference so a short-lived run sharing a session/root context is not
/// pinned in memory until the parent cancels.
void _watchContext(AgentIsolateHost host) {
  final cancellation = host.context.cancellation;
  if (cancellation.isCancelled) {
    host.abort(reason: cancellation.reason);
  } else {
    _watchCancellation(host.context, WeakReference<AgentIsolateHost>(host));
  }
  final deadline = host.context.deadline;
  if (deadline != null) {
    final remaining = deadline.difference(host.context.clock.now);
    host._deadlineTimer = Timer(
      remaining.isNegative ? Duration.zero : remaining,
      () => host.abort(reason: 'deadline exceeded'),
    );
  }
}

/// Registers the cancellation abort holding only a weak host reference.
///
/// Kept out of [_watchContext] on purpose: a closure shares its enclosing
/// function's context, and that context also holds `host` for the deadline
/// timer closure. Here the context holds only [weakHost].
void _watchCancellation(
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

/// Dispatches one control event from the worker to the host's run state.
void _onControlEvent(AgentIsolateHost host, AgentIsolateEvent event) {
  switch (event) {
    case final AgentIsolateReady ready:
      if (!host._ready.isCompleted) host._ready.complete(ready);
    case AgentRunStarted():
      break;
    case AgentRunCompleted():
      _settleRun(host);
    case AgentRunFailed(:final message):
      _failRun(host, AppFailure.unexpected(message: message));
    case AgentRunAborted():
      _settleRun(host);
    case AgentCommandFailed():
      // A command-level error (steer/follow-up/abort) is not a run outcome:
      // the run keeps executing and settles through its own terminal event.
      break;
    case AgentWorkerStopped():
      if (!host._stopped.isCompleted) host._stopped.complete();
  }
}

/// Fails the pending handshake and the active run when the control port closes.
void _onControlDone(AgentIsolateHost host) {
  host._workerGone = true;
  if (!host._ready.isCompleted) {
    host._ready.completeError(
      AppFailure.unexpected(message: 'worker isolate ended before ready'),
    );
  }
  if (!host._stopped.isCompleted) host._stopped.complete();
  _failRun(host, AppFailure.unexpected(message: 'worker isolate ended'));
}

/// Fails the pending handshake and the active run when the worker isolate dies.
void _onWorkerGone(AgentIsolateHost host, String message) {
  host._workerGone = true;
  // The control port belongs to the host, so its done event never fires for
  // a dead isolate: a worker that dies before the handshake must fail spawn
  // here instead of leaving it awaiting _ready forever.
  if (!host._ready.isCompleted) {
    host._ready.completeError(AppFailure.unexpected(message: message));
  }
  if (!host._stopped.isCompleted) host._stopped.complete();
  _failRun(host, AppFailure.unexpected(message: message));
}

/// Settles the active run as complete, or failed when an abort was requested.
void _settleRun(AgentIsolateHost host) {
  final run = host._activeRun;
  host._activeRun = null;
  if (run != null && !run.isCompleted) {
    if (host._abortRequested) {
      run.completeError(
        AppFailure.cancelled(
          message: host._abortReason?.toString() ?? 'Operation cancelled',
        ),
      );
    } else {
      run.complete();
    }
  }
}

/// Fails the active run with [failure].
void _failRun(AgentIsolateHost host, AppFailure failure) {
  final run = host._activeRun;
  host._activeRun = null;
  if (run != null && !run.isCompleted) run.completeError(failure);
}

/// Credits one applied frame back so the worker can send the next.
void _acknowledgePatch(AgentIsolateHost host) {
  if (host._closed) return;
  host._commandsOut?.send(const AgentPatchAck());
}
