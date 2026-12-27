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

part 'cli/host.dart';
part 'cli/version.dart';
part 'cli/args.dart';
part 'cli/environment.dart';
part 'cli/commands.dart';
part 'cli/usage.dart';

/// The `dart run bin/zfa_agent.dart` entrypoint.
Future<void> main(List<String> args) async {
  exitCode = await runZfaAgentCli(args);
}
