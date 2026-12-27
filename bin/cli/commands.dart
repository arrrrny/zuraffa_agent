// The CLI command handlers and the dispatcher: `run`, `serve`, `attach` and
// the streaming attach client, plus the exit-code dispatch in
// [runZfaAgentCli].
part of '../zfa_agent.dart';

/// Runs the CLI and returns its Zuraffa exit code.
Future<int> runZfaAgentCli(
  List<String> args, {
  ZfaAgentCliHost host = const ZfaAgentCliHost(),
}) async {
  final out = host.out ?? stdout.write;
  final err = host.err ?? stderr.write;
  final version = await resolveZfaAgentVersion();
  final usage = _usage(version);
  try {
    final parsed = _ParsedArgs.parse(args);
    parsed.validate();
    if (parsed.help) {
      out(usage);
      return ZfaAgentExitCodes.success;
    }
    if (parsed.version) {
      out('zrf $version\n');
      return ZfaAgentExitCodes.success;
    }
    final command = parsed.command;
    switch (command) {
      case null:
        out(usage);
        return ZfaAgentExitCodes.success;
      case 'version':
        out('zrf $version\n');
        return ZfaAgentExitCodes.success;
      case 'help':
        out(usage);
        return ZfaAgentExitCodes.success;
      case 'run':
        return await _runCommand(parsed, host, out, err);
      case 'serve':
        return await _serveCommand(parsed, host, out, err);
      case 'attach':
        return await _attachCommand(parsed, host, out, err);
      default:
        throw ZfaAgentUsageException('unknown command "$command"');
    }
  } on ZfaAgentUsageException catch (error) {
    err('${error.message}\n\n$usage');
    return ZfaAgentExitCodes.usage;
  } on AgentSessionLockException catch (error) {
    err('$error\n');
    return ZfaAgentExitCodes.sessionLock;
  } on Object catch (error, stackTrace) {
    err('$error\n$stackTrace\n');
    return ZfaAgentExitCodes.failure;
  }
}

Future<int> _runCommand(
  _ParsedArgs parsed,
  ZfaAgentCliHost host,
  void Function(String) out,
  void Function(String) err,
) async {
  final prompt = parsed.flags['prompt'];
  if (prompt == null || prompt.isEmpty) {
    throw const ZfaAgentUsageException('run requires --prompt <text>');
  }
  final sessionId = parsed.flags['session'] ?? 'default';
  final lock = await AgentSessionLock.acquire(
    sessionId,
    directory: host.lockDirectory,
  );
  try {
    final agent = _buildAgent(host, sessionId);
    // A shutdown request aborts the turn cooperatively: pi stops the run at
    // its next event boundary, prompt() returns, and the lock below is
    // released in order instead of by an abrupt process kill.
    final stopWatching = Completer<void>();
    final shutdown =
        (host.shutdownSignal ??
        () => _defaultShutdownSignal(stop: stopWatching.future))();
    var cancelled = false;
    unawaited(
      shutdown.then((_) {
        cancelled = true;
        agent.abort();
      }),
    );
    var lastText = '';
    final unsubscribe = agent.subscribe((event) {
      if (event is MessageUpdate) {
        final message = event.message;
        if (message is AssistantMessage) {
          final text = message.content
              .whereType<TextBlock>()
              .map((block) => block.text)
              .join();
          if (text.startsWith(lastText)) {
            out(text.substring(lastText.length));
          } else {
            out('\n$text');
          }
          lastText = text;
        }
      } else if (event is ToolExecutionStart) {
        out('\n[tool] ${event.toolName}\n');
      } else if (event is AgentEnd) {
        out('\n');
      }
    });
    try {
      await agent.prompt(prompt);
      // An aborted run did not complete: report the interrupted status so
      // automation can tell it from a finished turn.
      return cancelled
          ? ZfaAgentExitCodes.cancelled
          : ZfaAgentExitCodes.success;
    } finally {
      unsubscribe();
      if (!stopWatching.isCompleted) stopWatching.complete();
    }
  } finally {
    await lock.release();
  }
}

Future<int> _serveCommand(
  _ParsedArgs parsed,
  ZfaAgentCliHost host,
  void Function(String) out,
  void Function(String) err,
) async {
  final token = _token(parsed);
  final sessionId = parsed.flags['session'] ?? 'default';
  final port = _intFlag(parsed, 'port', min: 0, max: 65535) ?? 0;
  final maxClients = _intFlag(parsed, 'max-clients', min: 1) ?? 16;
  final address = _addressFlag(parsed);
  if (!address.isLoopback && parsed.flags['allow-remote'] != 'true') {
    throw ZfaAgentUsageException(
      'refusing to bind ${address.address}: the daemon token travels in '
      'cleartext; pass --allow-remote to expose the daemon anyway',
    );
  }
  if (!address.isLoopback) {
    err(
      'warning: binding ${address.address} without TLS: every attached client '
      'sends the daemon token in cleartext\n',
    );
  }
  final agent = _buildAgent(host, sessionId);
  final daemon = AgentDaemonServer(
    agent: agent,
    sessionId: sessionId,
    authToken: token,
    workingDirectory: Directory.current.path,
    address: address,
    port: port,
    modelId: Platform.environment['ZFA_AGENT_MODEL_ID'] ?? 'unknown',
    providerId: Platform.environment['ZFA_AGENT_MODEL_PROVIDER'] ?? 'openai',
    maxClients: maxClients,
    lockDirectory: host.lockDirectory,
    log: host.log,
  );
  await daemon.start();
  out(
    'listening on ${daemon.address.address}:${daemon.boundPort} '
    'session=$sessionId protocol=$agentDaemonProtocolVersion\n',
  );
  try {
    await (host.shutdownSignal ?? _defaultShutdownSignal)();
  } finally {
    await daemon.stop();
  }
  return ZfaAgentExitCodes.success;
}

Future<int> _attachCommand(
  _ParsedArgs parsed,
  ZfaAgentCliHost host,
  void Function(String) out,
  void Function(String) err,
) async {
  final token = _token(parsed);
  final port = _intFlag(parsed, 'port', min: 1, max: 65535);
  if (port == null) {
    throw const ZfaAgentUsageException('attach requires --port <n>');
  }
  final address = _addressFlag(parsed).address;
  final entity = parsed.flags['entity'] ?? 'session';
  final protocol = _intFlag(parsed, 'protocol') ?? agentDaemonProtocolVersion;
  final clientId = parsed.flags['client-id'];
  final stopAfter = _intFlag(parsed, 'count', min: 1);

  try {
    if (entity == 'tool') {
      final client = await AgentDaemonClient.attachTool(
        host: address,
        port: port,
        token: token,
        clientId: clientId,
        protocol: protocol,
      );
      return await _streamAttached(client, host, out, err, stopAfter);
    }
    if (entity != 'session') {
      throw ZfaAgentUsageException('unknown entity "$entity"');
    }
    final client = await AgentDaemonClient.attachSession(
      host: address,
      port: port,
      token: token,
      clientId: clientId,
      protocol: protocol,
    );
    return await _streamAttached(client, host, out, err, stopAfter);
  } on SocketException catch (error) {
    err('cannot reach the daemon: ${error.message}\n');
    return ZfaAgentExitCodes.failure;
  }
}

Future<int> _streamAttached<T>(
  AgentDaemonClient<T> client,
  ZfaAgentCliHost host,
  void Function(String) out,
  void Function(String) err,
  int? stopAfter,
) async {
  try {
    await client.ready;
  } on AgentDaemonException catch (error) {
    await client.close();
    if (error.code == 'protocol_mismatch') {
      err('$error\n');
      return ZfaAgentExitCodes.drift;
    }
    err('$error\n');
    return ZfaAgentExitCodes.failure;
  }
  out(
    'attached to ${client.serverId} '
    'protocol=${client.protocol} entity=${client.entity.name}\n',
  );
  var seen = 0;
  Object? streamError;
  final finished = Completer<void>();
  final subscription = client.patches.listen(
    (patch) {
      out('${json.encode(patch.toWire())}\n');
      seen++;
      if (stopAfter != null && seen >= stopAfter && !finished.isCompleted) {
        finished.complete();
      }
    },
    onDone: () {
      if (!finished.isCompleted) finished.complete();
    },
    onError: (Object error) {
      streamError = error;
      if (!finished.isCompleted) finished.complete();
    },
  );
  final stopWatching = Completer<void>();
  try {
    await Future.any(<Future<void>>[
      finished.future,
      (host.shutdownSignal ??
          () => _defaultShutdownSignal(stop: stopWatching.future))(),
    ]);
  } finally {
    if (!stopWatching.isCompleted) stopWatching.complete();
  }
  await subscription.cancel();
  await client.close();
  if (streamError != null) {
    err('$streamError\n');
    return ZfaAgentExitCodes.failure;
  }
  return ZfaAgentExitCodes.success;
}
