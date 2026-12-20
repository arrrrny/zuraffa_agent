// Regression fixture: a completed `zrf run` must let the process exit.
//
// The CLI's default shutdown watcher opens SIGINT/SIGTERM subscriptions; if
// they outlive the turn the isolate stays alive after main returns and the
// process never exits. This fixture runs a turn that completes immediately and
// returns from main, so the test around it observes the process exit itself.
//
// Run by zfa_agent_cli_test.dart through `dart run`; not a test file itself.

import 'dart:io';

import 'package:zuraffa_agent/zuraffa_agent.dart';

import '../../bin/zfa_agent.dart' as cli;

final class _InstantAgent extends Agent {
  _InstantAgent()
    : super(streamFn: (context, config) => const Stream<AgentEvent>.empty());

  @override
  Future<void> prompt(dynamic input) async {}
}

Future<void> main() async {
  final lockDirectory = Directory.systemTemp.createTempSync('zrf-run-exit-');
  try {
    exitCode = await cli.runZfaAgentCli(
      <String>['run', '--prompt', 'hello'],
      host: cli.ZfaAgentCliHost(
        agentFactory: (_) => _InstantAgent(),
        lockDirectory: lockDirectory.path,
        out: (_) {},
        err: (_) {},
      ),
    );
  } finally {
    lockDirectory.deleteSync(recursive: true);
  }
}
