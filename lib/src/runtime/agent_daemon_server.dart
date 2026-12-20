/// The background daemon that exposes a live agent session to external
/// clients (ZAG-015, issue #221).
///
/// One [AgentDaemonServer] owns one session: it hosts pi's [Agent] through an
/// [AgentIsolateWorker] (so the projection/backpressure machinery is the same
/// one the isolate split uses), applies the worker's projected
/// [AgentSessionDocument]/[ToolExecutionRecord] patches, and fans them out to
/// every attached client over the kernel's [SocketZfaLink] wire format
/// (newline-delimited JSON patch frames).
///
/// The control channel is authenticated and versioned:
///
/// - every connection starts with a `hello` frame carrying the daemon
///   [AgentDaemonServer.protocolVersion] and the daemon token;
/// - a missing/wrong token, an unknown protocol version, or a malformed hello
///   is answered with an `error` frame and the socket is closed;
/// - there is no unauthenticated control socket: a connection that has not
///   completed the handshake cannot prompt, abort, attach or shut anything
///   down.
///
/// Client -> server frames are JSON objects: `hello`, `prompt`, `steer`,
/// `follow_up`, `abort`, `ping`, `shutdown`. Server -> client frames for an
/// attached client are the raw patch wire maps the client's
/// `SocketZfaLink<T>` decodes; `welcome`/`error` control frames precede them.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:pi/pi.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/entities/tool_execution_record/tool_execution_record.dart';
import '../pi_bridge/pi_event_patch_projector.dart';
import 'agent_daemon_protocol.dart';
import 'agent_isolate_worker.dart';
import 'agent_session_lock.dart';

export 'agent_daemon_client.dart';
export 'agent_daemon_protocol.dart';
export 'agent_session_lock.dart';

part 'agent_daemon_server.connections.dart';
part 'agent_daemon_server.frames.dart';

/// Hosts one agent session and serves it to authenticated socket clients.
final class AgentDaemonServer {
  /// Creates a daemon over [agent].
  ///
  /// [authToken] is required and is never logged. [scheduler] and
  /// [patchWindow] are forwarded to the projection worker (tests inject a
  /// synchronous scheduler to observe frames deterministically).
  AgentDaemonServer({
    required this.agent,
    required this.sessionId,
    required this.authToken,
    this.workingDirectory = '.',
    this.modelId = 'unknown',
    this.providerId = 'unknown',
    InternetAddress? address,
    this.port = 0,
    this.maxClients = 16,
    this.handshakeTimeout = const Duration(seconds: 10),
    this.maxFrameBytes = 1 << 20,
    this.writeTimeout = const Duration(seconds: 10),
    this.lockDirectory,
    this.scheduler,
    int? patchWindow,
    this.log,
  }) : address = address ?? InternetAddress.loopbackIPv4,
       patchWindow = patchWindow ?? AgentIsolateWorker.defaultPatchWindow {
    if (authToken.isEmpty) {
      throw ArgumentError.value(authToken, 'authToken', 'must not be empty');
    }
    if (maxFrameBytes <= 0) {
      throw ArgumentError.value(
        maxFrameBytes,
        'maxFrameBytes',
        'must be positive',
      );
    }
    if (writeTimeout <= Duration.zero) {
      throw ArgumentError.value(
        writeTimeout,
        'writeTimeout',
        'must be positive',
      );
    }
  }

  /// The pi agent whose session this daemon hosts.
  final Agent agent;

  /// The session identity served to clients.
  final String sessionId;

  /// The bearer token every client must present in its hello frame.
  final String authToken;

  /// The working directory stamped onto the projected session document.
  final String workingDirectory;

  /// The model identity stamped onto the projected session document.
  final String modelId;

  /// The provider identity stamped onto the projected session document.
  final String providerId;

  /// The address the daemon binds (loopback by default).
  final InternetAddress address;

  /// The requested port; `0` asks the OS for an ephemeral one.
  final int port;

  /// The maximum number of concurrently attached clients.
  final int maxClients;

  /// How long a fresh connection has to complete the hello handshake.
  final Duration handshakeTimeout;

  /// The largest client->server frame (line) the daemon decodes.
  ///
  /// A peer that streams past this without a newline is refused with a
  /// `frame_too_large` error frame and disconnected, so one client can never
  /// grow the daemon's read buffer without bound.
  final int maxFrameBytes;

  /// How long one socket write (or close flush) may take before the client
  /// is evicted as a stalled consumer.
  final Duration writeTimeout;

  /// Where the session lock file lives (see [AgentSessionLock.acquire]).
  final String? lockDirectory;

  /// The projection frame scheduler (tests inject a synchronous one).
  final PiProjectorScheduler? scheduler;

  /// The worker's unacknowledged patch-frame window.
  final int patchWindow;

  /// Receives daemon log lines. Never receives the auth token.
  final void Function(String line)? log;

  final String _serverId = _randomId();
  final List<_DaemonClient> _clients = <_DaemonClient>[];
  Completer<void> _ready = Completer<void>();
  int _startAttempt = 0;
  final Completer<void> _done = Completer<void>();

  ServerSocket? _server;
  AgentSessionLock? _lock;
  AgentIsolateWorker? _worker;
  ReceivePort? _control;
  ReceivePort? _sessionIn;
  ReceivePort? _toolIn;
  SendPort? _commands;
  ZfaStore? _store;
  Future<void> _promptTail = Future<void>.value();
  Completer<void>? _activeRun;
  bool _started = false;
  bool _stopping = false;

  /// The bound port (valid after [start]).
  int get boundPort => _server?.port ?? port;

  /// The number of attached, authenticated clients.
  int get clientCount =>
      _clients.where((client) => client.authenticated && !client.closed).length;

  /// Completes when [stop] has released every resource.
  Future<void> get done => _done.future;

  /// Binds the socket, takes the session lock and starts the projection
  /// worker. Idempotent failures are surfaced: a locked session throws
  /// [AgentSessionLockException].
  Future<void> start() async {
    if (_started) throw StateError('AgentDaemonServer already started');
    _started = true;
    try {
      _lock = await AgentSessionLock.acquire(
        sessionId,
        directory: lockDirectory,
      );
      _server = await ServerSocket.bind(address, port);

      _store = ZfaStore(
        registry: ZfaTypeRegistry([
          AgentSessionDocument.descriptor,
          ToolExecutionRecord.descriptor,
        ]),
      );
      final control = ReceivePort();
      final sessionIn = ReceivePort();
      final toolIn = ReceivePort();
      _control = control;
      _sessionIn = sessionIn;
      _toolIn = toolIn;
      // Pin this attempt's identity and readiness gate: a late event from an
      // abandoned attempt's worker must never complete the retry's gate.
      final attempt = ++_startAttempt;
      final ready = _ready;
      control.cast<AgentIsolateEvent>().listen(
        (event) => _onControl(event, attempt: attempt, ready: ready),
      );
      sessionIn.listen(_onSessionFrame);
      toolIn.listen(_onToolFrame);

      final worker = AgentIsolateWorker(
        agent: agent,
        store: _store!,
        sessionId: sessionId,
        workingDirectory: workingDirectory,
        modelId: modelId,
        providerId: providerId,
        scheduler: scheduler,
        patchWindow: patchWindow,
      );
      _worker = worker;
      worker.start(
        AgentIsolateBootstrap(
          control: control.sendPort,
          sessionPatches: sessionIn.sendPort,
          toolPatches: toolIn.sendPort,
        ),
      );
      // Accept only once the store, the ports and the worker's command port
      // exist: a client that connects earlier would miss its snapshot or hit
      // a not-ready command path.
      await ready.future;
      _server!.listen(
        _onAccept,
        onError: (Object error) => _log('accept error: $error'),
      );
      _log(
        'daemon ${_shortId(_serverId)} listening on '
        '${address.address}:${_server!.port} session=$sessionId '
        'protocol=$agentDaemonProtocolVersion',
      );
    } on Object {
      await _abandonStart();
      rethrow;
    }
  }

  /// Releases everything a failed [start] already acquired: clients, the
  /// bound socket, the worker, the control ports and the session lock.
  ///
  /// The readiness completer is replaced too: a late ready event from the
  /// abandoned worker must not satisfy the next [start].
  Future<void> _abandonStart() async {
    _started = false;
    // Invalidate the abandoned attempt before the first await: its worker may
    // still deliver a late ready event while the rest of this method runs.
    _startAttempt++;
    _ready = Completer<void>();
    _commands = null;
    for (final client in List<_DaemonClient>.of(_clients)) {
      await client.close();
    }
    _clients.clear();
    await _server?.close();
    _server = null;
    final worker = _worker;
    _worker = null;
    if (worker != null) {
      try {
        await worker.stop();
      } on Object {
        // The worker is already failing; releasing the rest matters more.
      }
    }
    _control?.close();
    _control = null;
    _sessionIn?.close();
    _sessionIn = null;
    _toolIn?.close();
    _toolIn = null;
    await _lock?.release();
    _lock = null;
  }

  /// Runs one prompt turn, serialized behind any active run.
  ///
  /// Completes when pi's run settles; it fails with the run's failure.
  Future<void> prompt(Object input) {
    final next = _promptTail.then((_) => _runPrompt(input));
    _promptTail = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  /// Queues a steering message on the running turn.
  void steer(String text) {
    _requireCommands().send(AgentSteerCommand(UserMessage.text(text)));
  }

  /// Queues a follow-up message after the running turn.
  void followUp(String text) {
    _requireCommands().send(AgentFollowUpCommand(UserMessage.text(text)));
  }

  /// Aborts the running pi turn.
  void abort([Object? reason]) {
    _commands?.send(AgentAbortCommand(reason));
  }

  /// Stops the daemon: detaches every client, stops the worker, releases the
  /// session lock and completes [done]. Idempotent.
  Future<void> stop() async {
    if (_stopping) return _done.future;
    _stopping = true;
    _log('daemon stopping');
    for (final client in List<_DaemonClient>.of(_clients)) {
      // Tell an attached client the link is ending on purpose: the socket's
      // done event never reaches the patch stream behind SocketZfaLink, so
      // this frame is what lets `attach` exit instead of waiting for SIGINT.
      if (client.authenticated && !client.closed) {
        client.send(<String, Object?>{'type': 'bye'});
        await client.tail.timeout(writeTimeout, onTimeout: () {});
      }
      await client.close();
    }
    _clients.clear();
    await _server?.close();
    _server = null;
    _failRun(AppFailure.cancelled(message: 'daemon stopped'));
    final worker = _worker;
    _worker = null;
    if (worker != null) {
      await worker.stop();
    }
    _control?.close();
    _control = null;
    _sessionIn?.close();
    _sessionIn = null;
    _toolIn?.close();
    _toolIn = null;
    await _lock?.release();
    _lock = null;
    _log('daemon stopped');
    if (!_done.isCompleted) _done.complete();
    await _done.future;
  }

  void _onControl(
    AgentIsolateEvent event, {
    required int attempt,
    required Completer<void> ready,
  }) {
    // A late event from an abandoned attempt's worker is dropped: its command
    // port is dead, and completing this attempt's gate with it would hand the
    // retry a worker that no longer exists.
    if (attempt != _startAttempt) return;
    switch (event) {
      case final AgentIsolateReady readyEvent:
        _commands = readyEvent.commands;
        if (!ready.isCompleted) ready.complete();
      case AgentRunStarted():
        break;
      case AgentRunCompleted():
        _settleRun();
      case AgentRunFailed(:final message):
        _failRun(AppFailure.unexpected(message: message));
      case AgentRunAborted(:final reason):
        _failRun(
          AppFailure.cancelled(message: reason?.toString() ?? 'run aborted'),
        );
      case AgentCommandFailed(:final message):
        // Command-level only: the run keeps executing and settles itself.
        _log('command failed: $message');
      case AgentWorkerStopped():
        break;
    }
  }

  SendPort _requireCommands() {
    final commands = _commands;
    if (commands == null) {
      throw const AgentDaemonException('not_ready', 'daemon is not ready');
    }
    return commands;
  }

  Future<void> _runPrompt(Object input) async {
    if (_stopping) {
      throw AppFailure.cancelled(message: 'daemon stopped');
    }
    final run = Completer<void>();
    _activeRun = run;
    _requireCommands().send(AgentPromptCommand(input));
    await run.future;
  }

  void _settleRun() {
    final run = _activeRun;
    _activeRun = null;
    if (run != null && !run.isCompleted) run.complete();
  }

  void _failRun(AppFailure failure) {
    final run = _activeRun;
    _activeRun = null;
    if (run != null && !run.isCompleted) run.completeError(failure);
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

  /// Strips the token from anything that reaches the log, belt and braces.
  String _scrub(Object value) => value.toString().replaceAll(authToken, '***');

  void _log(String line) => log?.call(_scrub(line));

  static String _randomId() {
    final random = Random.secure();
    return List<String>.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}
