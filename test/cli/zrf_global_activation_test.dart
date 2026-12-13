// `zrf` installed for real: one isolated pub cache, one global activation
// (ZAG-021, issue #228).
//
// These proofs install the package the way an operator does
// (`dart pub global activate`) into an isolated PUB_CACHE and then drive the
// INSTALLED executable: arguments, stdout/stderr, the exit-code protocol, and
// a second client attaching to the daemon. They are integration-tier because
// they resolve the package's dependencies and run real processes:
//
//   dart test -P integration test/cli/zrf_global_activation_test.dart
@TestOn('vm')
@Tags(<String>['integration'])
@Timeout(Duration(minutes: 8))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

const _token = 'zrf-e2e-daemon-token';

void _copyDirectory(Directory from, Directory to) {
  to.createSync(recursive: true);
  for (final entity in from.listSync(recursive: true)) {
    final relative = entity.path.substring(from.path.length + 1);
    final target = '${to.path}/$relative';
    if (entity is Directory) {
      Directory(target).createSync(recursive: true);
    } else if (entity is File) {
      File(target).parent.createSync(recursive: true);
      entity.copySync(target);
    }
  }
}

/// The process environment for the installed executable: isolated pub cache,
/// its bin directory first on PATH, and no inherited ZFA_AGENT_* overrides.
Map<String, String> _environment(String pubCache) {
  final environment = <String, String>{...Platform.environment}
    ..removeWhere((name, _) => name.startsWith('ZFA_AGENT_'))
    ..['PUB_CACHE'] = pubCache
    ..['PATH'] = '$pubCache/bin:${Platform.environment['PATH'] ?? ''}';
  return environment;
}

/// The deepest descendant of [root]: the installed `zrf` is
/// `sh -> dart pub global run -> dartvm`, and only the dartvm handles
/// SIGTERM (each wrapper just waits on its child and forwards its status).
Future<int> _leafPid(int root) async {
  final ps = await Process.run('ps', <String>['-axo', 'pid=,ppid=']);
  final children = <int, List<int>>{};
  for (final line in LineSplitter.split(ps.stdout as String)) {
    final fields = line.trim().split(RegExp(r'\s+'));
    if (fields.length != 2) continue;
    children
        .putIfAbsent(int.parse(fields[1]), () => <int>[])
        .add(int.parse(fields[0]));
  }
  var current = root;
  while (children[current]?.isNotEmpty ?? false) {
    current = children[current]!.first;
  }
  return current;
}

/// SIGTERM the real dartvm under a wrapper [process] and return the wrapper's
/// exit code: a clean shutdown answers 0.
Future<int> _terminateTree(Process process) async {
  final leaf = await _leafPid(process.pid);
  Process.killPid(leaf);
  try {
    return await process.exitCode.timeout(const Duration(seconds: 15));
  } on TimeoutException {
    // A signal that raced the daemon's handler installation is retried once.
    Process.killPid(leaf);
    return process.exitCode.timeout(const Duration(seconds: 60));
  }
}

/// Hard-stop a wrapper and the dartvm it spawned (failure cleanup).
Future<void> _killTree(Process process) async {
  Process.killPid(await _leafPid(process.pid), ProcessSignal.sigkill);
  process.kill(ProcessSignal.sigkill);
}

/// A running `zrf serve` wrapper with its drained output and bound port.
final class _Daemon {
  _Daemon(this.process, this.port, this.subscription);

  final Process process;
  final String port;
  final StreamSubscription<String> subscription;
}

Future<_Daemon> _startDaemon(
  String zrf,
  Map<String, String> environment,
  String session,
) async {
  final process = await Process.start(zrf, <String>[
    'serve',
    '--session',
    session,
    '--port',
    '0',
    '--token',
    _token,
  ], environment: environment);
  final stderrTail = StringBuffer();
  final stderrSubscription = process.stderr
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen(stderrTail.writeln);
  final listening = Completer<String>();
  final subscription = process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) {
        if (line.contains('listening on') && !listening.isCompleted) {
          listening.complete(line);
        }
      });
  final String line;
  try {
    line = await listening.future.timeout(const Duration(seconds: 60));
  } on TimeoutException {
    await subscription.cancel();
    await stderrSubscription.cancel();
    await _killTree(process);
    throw StateError(
      'zrf serve did not print "listening on" within 60s.\n'
      'stderr:\n$stderrTail',
    );
  }
  final port = RegExp(r'127\.0\.0\.1:(\d+)').firstMatch(line)!.group(1)!;
  return _Daemon(process, port, subscription);
}

void main() {
  late Directory workspace;
  late Directory pubCache;
  late String zrf;
  late Map<String, String> environment;
  late ProcessResult activation;

  Future<ProcessResult> runZrf(
    List<String> args, {
    Map<String, String>? overrides,
  }) async {
    final process = await Process.start(
      zrf,
      args,
      environment: <String, String>{...environment, ...?overrides},
    );
    final stdout = process.stdout.transform(utf8.decoder).join();
    final stderr = process.stderr.transform(utf8.decoder).join();
    final code = await process.exitCode.timeout(
      const Duration(seconds: 90),
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    return ProcessResult(process.pid, code, await stdout, await stderr);
  }

  setUpAll(() async {
    workspace = Directory.systemTemp.createTempSync('zrf-activation-');
    pubCache = Directory('${workspace.path}/pub-cache')..createSync();
    // Activate a COPY of the package: `pub global activate --source path`
    // resolves dependencies in the package directory and would rewrite THIS
    // checkout's .dart_tool to point at the throwaway cache.
    final package = Directory('${workspace.path}/package')..createSync();
    File('pubspec.yaml').copySync('${package.path}/pubspec.yaml');
    if (File('pubspec.lock').existsSync()) {
      File('pubspec.lock').copySync('${package.path}/pubspec.lock');
    }
    _copyDirectory(Directory('bin'), Directory('${package.path}/bin'));
    _copyDirectory(Directory('lib'), Directory('${package.path}/lib'));

    environment = _environment(pubCache.path);
    activation = await Process.run(
      Platform.resolvedExecutable,
      <String>['pub', 'global', 'activate', '--source', 'path', package.path],
      workingDirectory: package.path,
      environment: environment,
    );
    zrf = '${pubCache.path}/bin/zrf';
  });

  tearDownAll(() {
    if (workspace.existsSync()) workspace.deleteSync(recursive: true);
  });

  test('global activation installs zrf and no other executable', () {
    expect(
      activation.exitCode,
      0,
      reason: '${activation.stdout}\n${activation.stderr}',
    );
    expect(File(zrf).existsSync(), isTrue);
    expect(File('${pubCache.path}/bin/zfa_agent').existsSync(), isFalse);
    expect(
      Directory('${pubCache.path}/bin')
          .listSync()
          .map((entity) => entity.uri.pathSegments.last)
          .toList()
        ..sort(),
      <String>['zrf'],
    );
  });

  test('zrf --help prints usage on stdout and exits 0', () async {
    final result = await runZrf(<String>['--help']);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(result.stdout, contains('Usage: zrf'));
    expect(result.stderr, isEmpty);
  });

  test('zrf --version prints the version on stdout and exits 0', () async {
    final result = await runZrf(<String>['--version']);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(
      result.stdout,
      matches(RegExp(r'^zrf \d+\.\d+\.\d+\S*$', multiLine: true)),
    );
    expect(result.stderr, isEmpty);
  });

  test('an unknown command is a usage error: exit 2, stderr only', () async {
    final result = await runZrf(<String>['bogus']);
    expect(result.exitCode, 2);
    expect(result.stdout, isEmpty);
    expect(result.stderr, contains('unknown command "bogus"'));
    expect(result.stderr, contains('Usage: zrf'));
  });

  test('zrf run without --prompt is a usage error (exit 2)', () async {
    final result = await runZrf(<String>['run']);
    expect(result.exitCode, 2);
    expect(result.stderr, contains('run requires --prompt'));
  });

  test('zrf run --prompt reports a missing model as usage (exit 2)', () async {
    final result = await runZrf(<String>[
      'run',
      '--prompt',
      'hello',
      '--session',
      'zrf-e2e-run-$pid',
    ]);
    expect(result.exitCode, 2);
    expect(result.stderr, contains('ZFA_AGENT_MODEL_ID is not set'));
  });

  test('zrf serve authenticates attach clients', () async {
    final daemon = await _startDaemon(zrf, <String, String>{
      ...environment,
      'ZFA_AGENT_MODEL_ID': 'e2e-model',
      'ZFA_AGENT_MODEL_PROVIDER': 'e2e-provider',
    }, 'zrf-e2e-attach-$pid-${DateTime.now().microsecondsSinceEpoch}');
    addTearDown(() async {
      await _killTree(daemon.process);
      await daemon.subscription.cancel();
    });

    // Daemon authentication: a wrong token is refused, exit 1.
    final refused = await runZrf(<String>[
      'attach',
      '--port',
      daemon.port,
      '--token',
      'wrong-token',
      '--count',
      '1',
    ]);
    expect(refused.exitCode, 1, reason: '${refused.stdout}${refused.stderr}');

    // A second client attaches with the real token. An idle daemon sends no
    // patch, so the client stays connected until asked to stop: SIGTERM is
    // the clean-shutdown protocol, and the client exits 0.
    final attach = await Process.start(zrf, <String>[
      'attach',
      '--port',
      daemon.port,
      '--token',
      _token,
    ], environment: environment);
    addTearDown(() => _killTree(attach));
    unawaited(attach.stderr.drain<void>());
    final attached = Completer<void>();
    final attachOut = StringBuffer();
    final attachSubscription = attach.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          attachOut.writeln(line);
          if (line.contains('attached to') && !attached.isCompleted) {
            attached.complete();
          }
        });
    addTearDown(attachSubscription.cancel);
    await attached.future.timeout(const Duration(seconds: 60));
    expect(attachOut.toString(), contains('attached to'));
    expect(await _terminateTree(attach), 0);
  });

  test('zrf serve shuts down cleanly', () async {
    final daemon = await _startDaemon(zrf, <String, String>{
      ...environment,
      'ZFA_AGENT_MODEL_ID': 'e2e-model',
      'ZFA_AGENT_MODEL_PROVIDER': 'e2e-provider',
    }, 'zrf-e2e-shutdown-$pid-${DateTime.now().microsecondsSinceEpoch}');
    addTearDown(() async {
      await _killTree(daemon.process);
      await daemon.subscription.cancel();
    });

    // SIGTERM reaches the daemon, which releases the port, the lock and its
    // clients and exits 0.
    expect(await _terminateTree(daemon.process), 0);
  });
}
