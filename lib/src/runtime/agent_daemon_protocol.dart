// The daemon wire protocol vocabulary: version, client roles, error codes
// and the CLI exit-code protocol (ZAG-015, issue #221).
library;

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

  /// The command was interrupted by a shutdown request before it completed.
  ///
  /// The conventional interrupted status (128 + SIGINT), so automation can
  /// tell an aborted run from a completed one.
  static const int cancelled = 130;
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
