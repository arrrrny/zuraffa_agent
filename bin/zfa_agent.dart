/// `zrf` — the zuraffa_agent CLI and background daemon (ZAG-015).
///
/// One-shot/interactive runs:
///
///     zrf run --prompt "summarize the repo"
///
/// Headless daemon serving a live session to attached clients:
///
///     zrf serve --session s1 --port 0 --token "$ZFA_AGENT_DAEMON_TOKEN"
///     zrf attach --port 43121 --token "$ZFA_AGENT_DAEMON_TOKEN"
///
/// Exit codes follow the Zuraffa protocol: 0 success, 1 task/audit failure,
/// 2 usage, 3 drift (protocol mismatch), 4 session lock conflict.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:zuraffa_agent/zuraffa_agent.dart';

/// The package version reported by `zrf version`.
///
/// One source of truth (issue #310): the version is read from this package's
/// own `pubspec.yaml`, so a release can never leave the CLI reporting a stale
/// hand-copied constant.
Future<String> resolveZfaAgentVersion() async {
  try {
    final entrypoint = await Isolate.resolvePackageUri(
      Uri.parse('package:zuraffa_agent/zuraffa_agent.dart'),
    );
    if (entrypoint != null) {
      final version = await versionFromPubspec(
        File.fromUri(entrypoint.resolve('../pubspec.yaml')),
      );
      if (version != null) return version;
    }
    // `dart test` may run the CLI under a synthetic script path: the checkout
    // root is the working directory, and its pubspec is the same source.
    return await versionFromPubspec(File('pubspec.yaml')) ?? 'unknown';
  } on Object {
    // A version lookup must never take the CLI down: an unreadable pubspec
    // degrades to 'unknown' instead of an uncaught FileSystemException.
    return 'unknown';
  }
}

/// Matches a pubspec that belongs to this package.
final RegExp _pubspecNamePattern = RegExp(
  r'^name:\s*zuraffa_agent\s*$',
  multiLine: true,
);

/// Matches the `version:` line of a pubspec.
final RegExp _pubspecVersionPattern = RegExp(
  r'^version:\s*(\S+)\s*$',
  multiLine: true,
);

/// The `version:` [pubspec] declares, or null when it is missing or belongs
/// to another package (a stray pubspec in the working directory).
Future<String?> versionFromPubspec(File pubspec) async {
  if (!await pubspec.exists()) return null;
  final contents = await pubspec.readAsString();
  if (!_pubspecNamePattern.hasMatch(contents)) return null;
  return _pubspecVersionPattern.firstMatch(contents)?.group(1);
}

/// A usage error: the command could not run as invoked (exit code 2).
final class ZfaAgentUsageException implements Exception {
  /// Creates a usage error with [message].
  const ZfaAgentUsageException(this.message);

  /// What was wrong with the invocation.
  final String message;

  @override
  String toString() => message;
}

/// Everything the CLI needs to build an agent.
final class ZfaAgentLaunchOptions {
  /// Creates launch options.
  const ZfaAgentLaunchOptions({
    required this.sessionId,
    required this.workingDirectory,
  });

  /// The session identity the run/daemon serves.
  final String sessionId;

  /// The working directory stamped onto the session document.
  final String workingDirectory;
}

/// Builds the pi [Agent] a command runs.
typedef ZfaAgentFactory = Agent Function(ZfaAgentLaunchOptions options);

/// Injectable seams for the CLI (tests supply fake agents, sinks and signals).
final class ZfaAgentCliHost {
  /// Creates a host.
  const ZfaAgentCliHost({
    this.agentFactory,
    this.out,
    this.err,
    this.shutdownSignal,
    this.lockDirectory,
    this.log,
  });

  /// Builds the agent; defaults to the environment-configured pi agent.
  final ZfaAgentFactory? agentFactory;

  /// Receives normal output (defaults to stdout).
  final void Function(String text)? out;

  /// Receives error output (defaults to stderr).
  final void Function(String text)? err;

  /// Resolves on the operator's shutdown request (defaults to SIGINT/SIGTERM).
  final Future<void> Function()? shutdownSignal;

  /// Where the session lock files live.
  final String? lockDirectory;

  /// Receives daemon log lines.
  final void Function(String line)? log;
}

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

/// The `dart run bin/zfa_agent.dart` entrypoint.
Future<void> main(List<String> args) async {
  exitCode = await runZfaAgentCli(args);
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

Agent _buildAgent(ZfaAgentCliHost host, String sessionId) {
  final factory = host.agentFactory ?? _environmentAgent;
  return factory(
    ZfaAgentLaunchOptions(
      sessionId: sessionId,
      workingDirectory: Directory.current.path,
    ),
  );
}

/// Builds pi's agent from the host environment.
///
/// The wrapper owns no provider clients (pi does), so this is the one place
/// the CLI names pi's construction surface: the model descriptor comes from
/// [modelFromEnvironment], and the key from `ZFA_AGENT_API_KEY` or pi's
/// `<PROVIDER>_API_KEY`.
Agent _environmentAgent(ZfaAgentLaunchOptions options) {
  final environment = Platform.environment;
  return Agent(
    model: modelFromEnvironment(environment),
    systemPrompt: environment['ZFA_AGENT_SYSTEM_PROMPT'],
    // Progressive backoff for 429/transient provider responses (issue #314).
    loopStreamFn: retryingLoopStreamFn(inner: streamLLM),
    getApiKey: (provider) async =>
        environment['ZFA_AGENT_API_KEY'] ??
        environment['${provider.toUpperCase().replaceAll('-', '_')}_API_KEY'],
  );
}

/// The pi [Model] `zrf run`/`serve` build from the `ZFA_AGENT_*` environment
/// (#308), so any OpenAI-compatible provider is reachable through the shipped
/// CLI without a host adapter:
///
/// - `ZFA_AGENT_MODEL_PROVIDER` (default `openai`) and the required
///   `ZFA_AGENT_MODEL_ID`;
/// - `ZFA_AGENT_BASE_URL` — the provider's OpenAI-compatible endpoint; unset
///   (or empty) keeps pi's official OpenAI endpoint;
/// - `ZFA_AGENT_CONTEXT_WINDOW` (default 128000) — a positive integer;
/// - `ZFA_AGENT_SUPPORTS_VISION` / `ZFA_AGENT_SUPPORTS_THINKING` (default
///   false) / `ZFA_AGENT_SUPPORTS_TOOLS` (default true).
///
/// A context window that is not a positive integer, and a capability variable
/// set to anything but a boolean, are usage errors. Unset (or empty) keeps the
/// default.
Model modelFromEnvironment(Map<String, String> environment) {
  final modelId = environment['ZFA_AGENT_MODEL_ID'];
  if (modelId == null || modelId.isEmpty) {
    throw const ZfaAgentUsageException(
      'ZFA_AGENT_MODEL_ID is not set (or inject an agent factory)',
    );
  }
  final baseUrl = environment['ZFA_AGENT_BASE_URL'];
  return Model(
    provider: environment['ZFA_AGENT_MODEL_PROVIDER'] ?? 'openai',
    modelId: modelId,
    contextWindow: _contextWindowEnvironment(environment),
    supportsVision:
        _boolEnvironment(environment, 'ZFA_AGENT_SUPPORTS_VISION') ?? false,
    supportsThinking:
        _boolEnvironment(environment, 'ZFA_AGENT_SUPPORTS_THINKING') ?? false,
    supportsTools:
        _boolEnvironment(environment, 'ZFA_AGENT_SUPPORTS_TOOLS') ?? true,
    baseUrl: (baseUrl == null || baseUrl.isEmpty) ? null : baseUrl,
  );
}

int _contextWindowEnvironment(Map<String, String> environment) {
  final raw = environment['ZFA_AGENT_CONTEXT_WINDOW'];
  if (raw == null || raw.isEmpty) return 128000;
  final parsed = int.tryParse(raw);
  if (parsed == null || parsed < 1) {
    throw ZfaAgentUsageException(
      'ZFA_AGENT_CONTEXT_WINDOW expects a positive integer, got "$raw"',
    );
  }
  return parsed;
}

bool? _boolEnvironment(Map<String, String> environment, String name) {
  final raw = environment[name];
  if (raw == null || raw.isEmpty) return null;
  return switch (raw.toLowerCase()) {
    'true' || '1' => true,
    'false' || '0' => false,
    _ => throw ZfaAgentUsageException(
      '$name expects a boolean (true/false), got "$raw"',
    ),
  };
}

String _token(_ParsedArgs parsed) {
  final token =
      parsed.flags['token'] ?? Platform.environment['ZFA_AGENT_DAEMON_TOKEN'];
  if (token == null || token.isEmpty) {
    throw const ZfaAgentUsageException(
      'a daemon token is required: pass --token or set ZFA_AGENT_DAEMON_TOKEN',
    );
  }
  return token;
}

int? _intFlag(_ParsedArgs parsed, String name, {int? min, int? max}) {
  final raw = parsed.flags[name];
  if (raw == null) return null;
  final value = int.tryParse(raw);
  if (value == null) {
    throw ZfaAgentUsageException('--$name expects an integer, got "$raw"');
  }
  if (min != null && value < min) {
    throw ZfaAgentUsageException('--$name must be at least $min, got $value');
  }
  if (max != null && value > max) {
    throw ZfaAgentUsageException('--$name must be at most $max, got $value');
  }
  return value;
}

InternetAddress _addressFlag(_ParsedArgs parsed) {
  final raw = parsed.flags['host'] ?? '127.0.0.1';
  final address = InternetAddress.tryParse(raw);
  if (address == null) {
    throw ZfaAgentUsageException('--host expects an IP address, got "$raw"');
  }
  return address;
}

/// The signals a shutdown request can arrive on.
///
/// Windows delivers no `SIGTERM` — watching it throws a [SignalException] —
/// so the terminator is registered only where the platform carries it.
List<ProcessSignal> shutdownSignals({bool? isWindows}) => <ProcessSignal>[
  ProcessSignal.sigint,
  if (!(isWindows ?? Platform.isWindows)) ProcessSignal.sigterm,
];

Future<void> _defaultShutdownSignal({Future<void>? stop}) {
  final completer = Completer<void>();
  final subscriptions = <StreamSubscription<ProcessSignal>>[];
  for (final signal in shutdownSignals()) {
    subscriptions.add(
      signal.watch().listen((_) {
        if (!completer.isCompleted) completer.complete();
      }),
    );
  }
  Future<void> cancelSubscriptions() async {
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  }

  // Cancel once the signal fires, and also once the caller's work ends
  // first: an open watch subscription keeps the isolate alive after main
  // returns, so a completed turn must tear it down too.
  unawaited(completer.future.whenComplete(cancelSubscriptions));
  if (stop != null) {
    unawaited(stop.whenComplete(cancelSubscriptions));
  }
  return completer.future;
}

final class _ParsedArgs {
  _ParsedArgs(this.positional, this.flags);

  /// Flags every command accepts.
  static const Set<String> _globalFlags = <String>{'help', 'h', 'version'};

  /// Flags that carry no value: bare means true, `=true|false` is explicit.
  static const Set<String> _booleanFlags = <String>{
    'help',
    'h',
    'version',
    'allow-remote',
  };

  /// The flags each command understands (plus [_globalFlags]).
  static const Map<String, Set<String>> _commandFlags = <String, Set<String>>{
    'run': <String>{'prompt', 'session'},
    'serve': <String>{
      'session',
      'host',
      'allow-remote',
      'port',
      'token',
      'max-clients',
    },
    'attach': <String>{
      'port',
      'host',
      'token',
      'entity',
      'client-id',
      'protocol',
      'count',
    },
    'version': <String>{},
    'help': <String>{},
  };

  final List<String> positional;
  final Map<String, String> flags;

  /// The command this invocation names, or null when it names none.
  String? get command => positional.isEmpty ? null : positional.first;

  bool get help => flags['help'] == 'true' || flags['h'] == 'true';

  bool get version => flags['version'] == 'true';

  /// Rejects flags the command does not understand and malformed booleans.
  void validate() {
    final command = this.command;
    final allowed = <String>{..._globalFlags, ...?_commandFlags[command]};
    for (final name in flags.keys) {
      if (!allowed.contains(name)) {
        throw ZfaAgentUsageException(
          command == null
              ? 'unknown flag "--$name"'
              : 'unknown flag "--$name" for command "$command"',
        );
      }
      if (_booleanFlags.contains(name)) {
        final value = flags[name]!;
        if (value != 'true' && value != 'false') {
          throw ZfaAgentUsageException(
            '--$name expects true or false, got "$value"',
          );
        }
      }
    }
  }

  static _ParsedArgs parse(List<String> args) {
    final positional = <String>[];
    final flags = <String, String>{};
    for (var i = 0; i < args.length; i++) {
      final arg = args[i];
      if (arg == '--') {
        positional.addAll(args.skip(i + 1));
        break;
      }
      if (arg == '-h') {
        flags['help'] = 'true';
        continue;
      }
      if (!arg.startsWith('--')) {
        positional.add(arg);
        continue;
      }
      final equals = arg.indexOf('=');
      if (equals >= 0) {
        flags[arg.substring(2, equals)] = arg.substring(equals + 1);
        continue;
      }
      final name = arg.substring(2);
      if (_booleanFlags.contains(name)) {
        // `--flag true|false` is the space form of `--flag=true|false`;
        // without this the value would be silently dropped as a positional.
        final next = i + 1 < args.length ? args[i + 1] : '';
        if (next == 'true' || next == 'false') {
          flags[name] = next;
          i++;
        } else {
          flags[name] = 'true';
        }
        continue;
      }
      if (i + 1 >= args.length) {
        throw ZfaAgentUsageException('missing value for --$name');
      }
      flags[name] = args[++i];
    }
    return _ParsedArgs(positional, flags);
  }
}

String _usage(String version) =>
    '''
zrf $version

Usage: zrf <command> [options]

Commands:
  run     One-shot agent run.
          --prompt <text>   The prompt to run (required).
          --session <id>    Session identity (default: default).

  serve   Background daemon exposing the live session.
          --session <id>    Session identity (default: default).
          --host <ip>       Bind address (default: 127.0.0.1).
          --allow-remote[=true|false]
                            Permit a non-loopback --host (the token is
                            sent in cleartext without TLS).
          --port <n>        Bind port 0..65535 (default: 0, ephemeral).
          --token <t>       Daemon token (or ZFA_AGENT_DAEMON_TOKEN).
          --max-clients <n> Concurrent attach cap, at least 1 (default: 16).

  attach  Attach to a running daemon over SocketZfaLink.
          --port <n>        Daemon port 1..65535 (required).
          --host <ip>       Daemon address (default: 127.0.0.1).
          --token <t>       Daemon token (or ZFA_AGENT_DAEMON_TOKEN).
          --entity <e>      session | tool (default: session).
          --client-id <id>  Reconnect as an existing client.
          --protocol <n>    Override the protocol version (drift check).
          --count <n>       Detach after n patches, at least 1.

  version Print the CLI version.
  --version
          Print the CLI version (same as `version`).
  help    Print this help.

Exit codes: 0 success, 1 failure, 2 usage, 3 drift, 4 session lock,
130 cancelled (shutdown request).
''';
