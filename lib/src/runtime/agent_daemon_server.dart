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

import 'package:pi/pi.dart';
import 'package:zuraffa/zuraffa.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/entities/tool_execution_record/tool_execution_record.dart';
import '../pi_bridge/pi_event_patch_projector.dart';
import 'agent_isolate_worker.dart';

/// The daemon protocol version.
///
/// Bumped whenever a frame's shape or meaning changes; a client whose hello
/// carries another version is refused at the handshake instead of being let
/// into a protocol it does not speak.
const int agentDaemonProtocolVersion = 1;

/// The Zuraffa exit-code protocol the CLI follows (issue #221 §2).
abstract final class ZfaAgentExitCodes {
  /// The command ran and the task/audit succeeded.
  static const int success = 0;

  /// The task or an audit failed.
  static const int failure = 1;

  /// The command was invoked with invalid arguments.
  static const int usage = 2;

  /// Contract/manifest/protocol drift was detected.
  static const int drift = 3;

  /// The session is already owned by another process (or daemon).
  static const int sessionLock = 4;
}

/// The session is already locked by another daemon or CLI process.
final class AgentSessionLockException implements Exception {
  /// Creates a lock-conflict exception for [sessionId].
  const AgentSessionLockException(this.sessionId, {this.holder});

  /// The session that could not be locked.
  final String sessionId;

  /// The recorded holder (a pid line), when it could be read.
  final String? holder;

  @override
  String toString() =>
      'AgentSessionLockException: session "$sessionId" is already locked'
      '${holder == null ? '' : ' by $holder'}';
}

/// An exclusive per-session lock.
///
/// Two layers back one guarantee: a process-wide registry catches a second
/// acquisition in the same process (POSIX `fcntl` locks are per-process, so
/// the file lock alone would happily succeed there), and an exclusive
/// `RandomAccessFile.lock` catches a second process. The file records the
/// holder's pid for diagnostics.
final class AgentSessionLock {
  AgentSessionLock._(this.sessionId, this._handle);

  /// Session ids held by this process, so an in-process duplicate is refused
  /// where the OS lock would not notice it.
  static final Set<String> _held = <String>{};

  /// The locked session.
  final String sessionId;

  final RandomAccessFile _handle;
  bool _released = false;

  /// Acquires the exclusive lock for [sessionId].
  ///
  /// [directory] defaults to `$ZFA_AGENT_LOCK_DIR` or a `zfa_agent_locks`
  /// directory under the system temp directory. Throws
  /// [AgentSessionLockException] when the session is already locked.
  static Future<AgentSessionLock> acquire(
    String sessionId, {
    String? directory,
  }) async {
    // Reserve the id synchronously: the OS lock is per-process, so two
    // concurrent acquires in this process would both pass a later check.
    if (!_held.add(sessionId)) {
      throw AgentSessionLockException(sessionId);
    }
    try {
      final dir =
          directory ??
          Platform.environment['ZFA_AGENT_LOCK_DIR'] ??
          '${Directory.systemTemp.path}${Platform.pathSeparator}zfa_agent_locks';
      await Directory(dir).create(recursive: true);
      final safe = sessionId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final file = File('$dir${Platform.pathSeparator}$safe.lock');
      final handle = await file.open(mode: FileMode.append);
      try {
        await handle.lock();
      } on FileSystemException {
        await handle.close();
        throw AgentSessionLockException(
          sessionId,
          holder: await _readHolder(file),
        );
      }
      try {
        await handle.setPosition(0);
        await handle.truncate(0);
        await handle.writeString('pid=$pid\n');
        await handle.flush();
      } on Object {
        // The lock is held; a failed diagnostic write must not release it.
      }
      return AgentSessionLock._(sessionId, handle);
    } on Object {
      _held.remove(sessionId);
      rethrow;
    }
  }

  static Future<String?> _readHolder(File file) async {
    try {
      final line = (await file.readAsString()).trim();
      return line.isEmpty ? null : line;
    } on Object {
      return null;
    }
  }

  /// Releases the lock. Idempotent.
  Future<void> release() async {
    if (_released) return;
    _released = true;
    _held.remove(sessionId);
    try {
      await _handle.unlock();
    } on Object {
      // Already closed/unlocked by the OS.
    }
    await _handle.close();
    // The lock file itself is kept: deleting it races a concurrent acquirer.
  }
}

/// A daemon-level protocol or lifecycle failure.
final class AgentDaemonException implements Exception {
  /// Creates an exception carrying a machine-readable [code].
  const AgentDaemonException(this.code, [this.message]);

  /// The protocol error code (`unauthorized`, `protocol_mismatch`, ...).
  final String code;

  /// Human-readable detail.
  final String? message;

  @override
  String toString() =>
      'AgentDaemonException($code)${message == null ? '' : ': $message'}';
}

/// What a client connection subscribes to.
enum AgentDaemonEntity {
  /// Receives [AgentSessionDocumentPatch] frames.
  session,

  /// Receives [ToolExecutionRecordPatch] frames.
  tool,

  /// Receives no patches; commands only.
  control,
}

/// One attached client on the daemon.
final class _DaemonClient {
  _DaemonClient(this.socket, this.id);

  final Socket socket;
  String id;
  AgentDaemonEntity entity = AgentDaemonEntity.session;
  bool authenticated = false;
  bool closed = false;
  Timer? handshakeTimer;
  StreamSubscription<String>? subscription;
  Future<void> tail = Future<void>.value();

  /// Queues one JSON frame, preserving send order.
  void send(Map<String, Object?> frame) {
    if (closed) return;
    final line = '${jsonEncode(frame)}\n';
    tail = tail
        .then((_) async {
          if (closed) return;
          socket.add(utf8.encode(line));
          await socket.flush();
        })
        .catchError((Object _) {
          // A dead peer is handled by the socket's done event.
        });
  }

  Future<void> close() async {
    if (closed) return;
    closed = true;
    handshakeTimer?.cancel();
    handshakeTimer = null;
    await subscription?.cancel();
    subscription = null;
    try {
      await socket.flush();
    } on Object {
      // The peer is already gone.
    }
    socket.destroy();
    await tail;
  }
}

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
    this.lockDirectory,
    this.scheduler,
    int? patchWindow,
    this.log,
  }) : address = address ?? InternetAddress.loopbackIPv4,
       patchWindow = patchWindow ?? AgentIsolateWorker.defaultPatchWindow {
    if (authToken.isEmpty) {
      throw ArgumentError.value(authToken, 'authToken', 'must not be empty');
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
  final Completer<void> _ready = Completer<void>();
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
      _server!.listen(
        _onAccept,
        onError: (Object error) => _log('accept error: $error'),
      );
      _log(
        'daemon ${_shortId(_serverId)} listening on '
        '${address.address}:${_server!.port} session=$sessionId '
        'protocol=$agentDaemonProtocolVersion',
      );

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
      control.cast<AgentIsolateEvent>().listen(_onControl);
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
      await _ready.future;
    } on Object {
      await _abandonStart();
      rethrow;
    }
  }

  /// Releases everything a failed [start] already acquired: clients, the
  /// bound socket, the worker, the control ports and the session lock.
  Future<void> _abandonStart() async {
    _started = false;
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
        await client.tail;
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

  void _onAccept(Socket socket) {
    if (_stopping) {
      socket.destroy();
      return;
    }
    // The attach cap is checked again after the handshake, but a connection
    // that never authenticates still holds a socket, a timer and a client
    // entry for the whole handshake timeout: bound those too.
    final pending = _clients
        .where((client) => !client.authenticated && !client.closed)
        .length;
    if (pending >= maxClients) {
      _log(
        'rejecting connection: $pending handshakes pending (max $maxClients)',
      );
      socket.destroy();
      return;
    }
    final client = _DaemonClient(socket, _randomId());
    _clients.add(client);
    client.handshakeTimer = Timer(handshakeTimeout, () {
      if (!client.authenticated) {
        _log('client ${_shortId(client.id)} handshake timed out');
        _reject(client, 'handshake_timeout');
      }
    });
    client.subscription = socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) => _onLine(client, line),
          onDone: () => _onClientDone(client),
          onError: (Object _) => _onClientDone(client),
          cancelOnError: true,
        );
  }

  void _onLine(_DaemonClient client, String line) {
    if (client.closed) return;
    Map<String, Object?> frame;
    try {
      final decoded = jsonDecode(line);
      if (decoded is! Map) {
        throw const FormatException('frame is not an object');
      }
      frame = decoded.cast<String, Object?>();
    } on Object {
      _reject(client, 'invalid_frame');
      return;
    }
    if (!client.authenticated) {
      _onHello(client, frame);
      return;
    }
    _onCommand(client, frame);
  }

  void _onHello(_DaemonClient client, Map<String, Object?> frame) {
    if (frame['type'] != 'hello') {
      _reject(client, 'invalid_hello', detail: 'expected a hello frame');
      return;
    }
    final protocol = frame['protocol'];
    if (protocol != agentDaemonProtocolVersion) {
      _reject(
        client,
        'protocol_mismatch',
        detail: 'client=$protocol server=$agentDaemonProtocolVersion',
        extra: <String, Object?>{
          'serverProtocol': agentDaemonProtocolVersion,
          'clientProtocol': protocol,
        },
      );
      return;
    }
    final token = frame['token'];
    if (token is! String || !_constantTimeEquals(token, authToken)) {
      _reject(client, 'unauthorized');
      return;
    }
    final requestedId = frame['clientId'];
    final id = requestedId is String && requestedId.isNotEmpty
        ? requestedId
        : _randomId();
    final role = frame['role'];
    final entity = switch (role) {
      null || 'session' => AgentDaemonEntity.session,
      'tool' => AgentDaemonEntity.tool,
      'control' => AgentDaemonEntity.control,
      _ => null,
    };
    if (entity == null) {
      _reject(client, 'invalid_hello', detail: 'unknown role "$role"');
      return;
    }

    // A reconnecting client reuses its id: the newer connection wins so a
    // crashed client never blocks its own reconnect.
    final duplicate = _clients
        .where((other) => other != client && other.id == id)
        .toList();
    for (final old in duplicate) {
      _log('client ${_shortId(id)} reconnected; closing the old link');
      unawaited(old.close());
      _clients.remove(old);
    }
    if (clientCount >= maxClients) {
      _reject(client, 'too_many_clients');
      return;
    }

    client
      ..id = id
      ..entity = entity
      ..authenticated = true;
    client.handshakeTimer?.cancel();
    client.handshakeTimer = null;
    _log('client ${_shortId(id)} attached role=${entity.name}');
    client.send(<String, Object?>{
      'type': 'welcome',
      'protocol': agentDaemonProtocolVersion,
      'sessionId': sessionId,
      'serverId': _serverId,
      'clientId': id,
      'role': entity.name,
    });
    _sendSnapshot(client);
  }

  void _onCommand(_DaemonClient client, Map<String, Object?> frame) {
    switch (frame['type']) {
      case 'ping':
        client.send(<String, Object?>{'type': 'pong', 'id': frame['id']});
      case 'prompt':
        final input = frame['input'];
        if (input == null) {
          client.send(<String, Object?>{
            'type': 'error',
            'code': 'invalid_command',
            'detail': 'prompt requires input',
          });
          return;
        }
        unawaited(
          prompt(input).catchError((Object error) {
            _log('prompt failed: ${_scrub(error)}');
          }),
        );
      case 'steer':
        final text = frame['text'];
        if (text is String) steer(text);
      case 'follow_up':
        final text = frame['text'];
        if (text is String) followUp(text);
      case 'abort':
        abort(frame['reason']);
      case 'shutdown':
        // Shutdown is a daemon lifecycle action: only a control-role client
        // may ask for it.
        if (client.entity == AgentDaemonEntity.control) {
          unawaited(stop());
        } else {
          client.send(<String, Object?>{
            'type': 'error',
            'code': 'forbidden',
            'detail': 'shutdown requires the control role',
          });
        }
      default:
        client.send(<String, Object?>{
          'type': 'error',
          'code': 'unknown_command',
          'detail': 'unknown frame type "${frame['type']}"',
        });
    }
  }

  void _reject(
    _DaemonClient client,
    String code, {
    String? detail,
    Map<String, Object?> extra = const <String, Object?>{},
  }) {
    _log('client ${_shortId(client.id)} rejected: $code');
    client.send(<String, Object?>{
      'type': 'error',
      'code': code,
      'detail': ?detail,
      ...extra,
    });
    unawaited(client.tail.whenComplete(client.close));
  }

  void _onClientDone(_DaemonClient client) {
    client.closed = true;
    client.handshakeTimer?.cancel();
    _clients.remove(client);
  }

  void _sendSnapshot(_DaemonClient client) {
    final store = _store;
    if (store == null) return;
    switch (client.entity) {
      case AgentDaemonEntity.session:
        final current = store.read(AgentSessionDocument.descriptor, sessionId);
        if (current != null) {
          final snapshot = AgentSessionDocumentPatch.diff(
            _seedDocument(),
            current,
          );
          if (snapshot.isNotEmpty) client.send(snapshot.toWire());
        }
      case AgentDaemonEntity.tool:
        for (final record in store.readAll(ToolExecutionRecord.descriptor)) {
          if (record.sessionId != sessionId) continue;
          final snapshot = ToolExecutionRecordPatch.diff(
            _emptyTool(record.toolCallId),
            record,
          );
          if (snapshot.isNotEmpty) {
            client.send(
              snapshot
                  .compose(
                    ToolExecutionRecordPatch()
                        .withSessionId(sessionId)
                        .withToolCallId(record.toolCallId),
                  )
                  .toWire(),
            );
          }
        }
      case AgentDaemonEntity.control:
        break;
    }
  }

  void _onSessionFrame(Object? message) {
    if (message is! Map) return;
    final wire = message.cast<String, Object?>();
    final targets = _clients
        .where(
          (client) =>
              client.authenticated &&
              !client.closed &&
              client.entity == AgentDaemonEntity.session,
        )
        .toList();
    for (final client in targets) {
      client.send(wire);
    }
    _acknowledge(targets);
  }

  void _onToolFrame(Object? message) {
    if (message is! Map) return;
    final wire = message.cast<String, Object?>();
    final targets = _clients
        .where(
          (client) =>
              client.authenticated &&
              !client.closed &&
              client.entity == AgentDaemonEntity.tool,
        )
        .toList();
    for (final client in targets) {
      client.send(wire);
    }
    _acknowledge(targets);
  }

  /// Credits the worker once the attached clients' write queues have drained,
  /// so a slow client holds the producer back instead of growing a queue.
  void _acknowledge(List<_DaemonClient> targets) {
    final commands = _commands;
    if (commands == null) return;
    final tails = targets.map((client) => client.tail).toList();
    unawaited(() async {
      try {
        await Future.wait(tails);
      } on Object {
        // A dead client must not stop the credit from flowing.
      }
      if (!_stopping) commands.send(const AgentPatchAck());
    }());
  }

  void _onControl(AgentIsolateEvent event) {
    switch (event) {
      case final AgentIsolateReady ready:
        _commands = ready.commands;
        if (!_ready.isCompleted) _ready.complete();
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

/// Truncates an id for a log line without assuming a minimum length.
String _shortId(String id) => id.length <= 8 ? id : id.substring(0, 8);

/// Compares two strings without leaking their common prefix length.
bool _constantTimeEquals(String a, String b) {
  final left = utf8.encode(a);
  final right = utf8.encode(b);
  var diff = left.length ^ right.length;
  final length = left.length < right.length ? left.length : right.length;
  for (var i = 0; i < length; i++) {
    diff |= left[i] ^ right[i];
  }
  return diff == 0;
}

/// A client-side attach handle that reads patch frames through
/// [SocketZfaLink].
///
/// The daemon writes raw patch wire frames; [SocketZfaLink] decodes them with
/// the same `<Entity>Patch.fromWire` decoder the isolate split uses. The
/// `welcome`/`error` control frames share the socket, so the decoder wrapper
/// records them and yields an empty patch instead of failing the link.
final class AgentDaemonClient<T> {
  AgentDaemonClient._({
    required Socket socket,
    required this.entity,
    required ZfaPatchDecoder<T> decoder,
    required this.emptyPatch,
  }) : _socket = socket {
    _link = SocketZfaLink<T>(
      socket: socket,
      decoder: (wire) {
        final type = wire['type'];
        if (type == 'welcome') {
          _protocol = wire['protocol'] as int?;
          _serverId = wire['serverId'] as String?;
          if (!_welcome.isCompleted) _welcome.complete();
          return emptyPatch();
        }
        if (type == 'error') {
          final error = AgentDaemonException(
            wire['code'] as String? ?? 'error',
            wire['detail'] as String?,
          );
          _error = error;
          if (!_welcome.isCompleted) _welcome.completeError(error);
          return emptyPatch();
        }
        if (type == 'bye') {
          // The daemon is stopping: end the patch stream so an attached
          // consumer sees done instead of a silently dead socket.
          unawaited(_patches.close());
          return emptyPatch();
        }
        return decoder(wire);
      },
    );
    _subscription = _link.patches.listen(
      (patch) {
        if (patch.isEmpty) return;
        _patches.add(patch);
      },
      onError: (Object error, StackTrace stackTrace) {
        _patches.addError(error, stackTrace);
      },
    );
  }

  /// Connects to a daemon, performs the versioned hello and starts reading the
  /// [entity] patch stream over [SocketZfaLink].
  ///
  /// [clientId] lets a client reconnect as itself; [protocol] is overridable
  /// only so a test can prove the daemon refuses a mismatch.
  static Future<AgentDaemonClient<T>> connect<T>({
    required String host,
    required int port,
    required String token,
    required AgentDaemonEntity entity,
    required ZfaPatchDecoder<T> decoder,
    required ZorphyPatch<T> Function() emptyPatch,
    String? clientId,
    int protocol = agentDaemonProtocolVersion,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final socket = await Socket.connect(host, port, timeout: timeout);
    final client = AgentDaemonClient<T>._(
      socket: socket,
      entity: entity,
      decoder: decoder,
      emptyPatch: emptyPatch,
    );
    client._send(<String, Object?>{
      'type': 'hello',
      'protocol': protocol,
      'token': token,
      'clientId': ?clientId,
      'role': entity.name,
    });
    return client;
  }

  /// Convenience attach for the session patch stream.
  static Future<AgentDaemonClient<AgentSessionDocument>> attachSession({
    required String host,
    required int port,
    required String token,
    String? clientId,
    int protocol = agentDaemonProtocolVersion,
    Duration timeout = const Duration(seconds: 10),
  }) => connect<AgentSessionDocument>(
    host: host,
    port: port,
    token: token,
    entity: AgentDaemonEntity.session,
    decoder: decodeAgentSessionPatch,
    emptyPatch: AgentSessionDocumentPatch.new,
    clientId: clientId,
    protocol: protocol,
    timeout: timeout,
  );

  /// Convenience attach for the tool patch stream.
  static Future<AgentDaemonClient<ToolExecutionRecord>> attachTool({
    required String host,
    required int port,
    required String token,
    String? clientId,
    int protocol = agentDaemonProtocolVersion,
    Duration timeout = const Duration(seconds: 10),
  }) => connect<ToolExecutionRecord>(
    host: host,
    port: port,
    token: token,
    entity: AgentDaemonEntity.tool,
    decoder: decodeToolExecutionPatch,
    emptyPatch: ToolExecutionRecordPatch.new,
    clientId: clientId,
    protocol: protocol,
    timeout: timeout,
  );

  final Socket _socket;

  /// Builds an empty patch for control frames the link must not surface.
  final ZorphyPatch<T> Function() emptyPatch;
  final Completer<void> _welcome = Completer<void>();
  final StreamController<ZorphyPatch<T>> _patches =
      StreamController<ZorphyPatch<T>>();
  late final SocketZfaLink<T> _link;
  late final StreamSubscription<ZorphyPatch<T>> _subscription;
  AgentDaemonException? _error;
  int? _protocol;
  String? _serverId;

  /// What this client subscribed to.
  final AgentDaemonEntity entity;

  /// Completes once the daemon's welcome frame arrives.
  Future<void> get ready => _welcome.future;

  /// The negotiated protocol version (after [ready]).
  int? get protocol => _protocol;

  /// The daemon instance id (after [ready]).
  String? get serverId => _serverId;

  /// The error the daemon reported, when it refused the client.
  AgentDaemonException? get error => _error;

  /// The decoded non-empty patch stream.
  Stream<ZorphyPatch<T>> get patches => _patches.stream;

  /// Sends one control frame to the daemon.
  void _send(Map<String, Object?> frame) {
    _socket.add(utf8.encode('${jsonEncode(frame)}\n'));
  }

  /// Sends a prompt to the hosted agent.
  void prompt(Object input) =>
      _send(<String, Object?>{'type': 'prompt', 'input': input});

  /// Queues a steering message.
  void steer(String text) =>
      _send(<String, Object?>{'type': 'steer', 'text': text});

  /// Queues a follow-up message.
  void followUp(String text) =>
      _send(<String, Object?>{'type': 'follow_up', 'text': text});

  /// Aborts the running turn.
  void abort([Object? reason]) =>
      _send(<String, Object?>{'type': 'abort', 'reason': reason});

  /// Closes the link and the socket. Idempotent.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _link.close();
    await _subscription.cancel();
    _socket.destroy();
    // A single-subscription controller with no listener never drains its done
    // event, so awaiting this would hang a client that never read patches.
    unawaited(_patches.close());
  }

  bool _closed = false;
}
