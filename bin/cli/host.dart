// The CLI's injectable seams and the launch options every command builds
// from; tests supply fake agents, sinks and signals through them.
part of '../zfa_agent.dart';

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
