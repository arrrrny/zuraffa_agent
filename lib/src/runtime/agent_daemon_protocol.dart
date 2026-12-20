// The daemon wire protocol vocabulary: version, client roles, error codes
// and the CLI exit-code protocol (ZAG-015, issue #221).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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

/// A frame-level protocol error raised by [AgentDaemonLineSplitter].
final class AgentDaemonFrameException implements Exception {
  /// Creates a frame error carrying a machine-readable [code].
  const AgentDaemonFrameException(this.code, this.detail);

  /// `frame_too_large` or `invalid_utf8`.
  final String code;

  /// Human-readable detail.
  final String detail;

  @override
  String toString() => 'AgentDaemonFrameException($code): $detail';
}

/// Splits newline-delimited frames, refusing one longer than [maxBytes].
///
/// [LineSplitter] buffers until a newline arrives, so a peer that streams
/// forever without one grows the buffer without bound. This splitter counts
/// the pending line's bytes as they arrive and fails the moment the limit is
/// crossed, then stops reading. Complete lines are decoded strictly: invalid
/// UTF-8 is a protocol error too, never replacement text.
///
/// Shared by [AgentDaemonServer] and [AgentDaemonClient] so both ends of the
/// wire enforce the same frame bound.
final class AgentDaemonLineSplitter
    extends StreamTransformerBase<List<int>, String> {
  /// Creates a splitter that refuses a line longer than [maxBytes].
  const AgentDaemonLineSplitter(this.maxBytes);

  /// The largest accepted line, in bytes.
  final int maxBytes;

  @override
  Stream<String> bind(Stream<List<int>> stream) {
    late StreamController<String> controller;
    StreamSubscription<List<int>>? subscription;
    final pending = BytesBuilder();
    var pendingLength = 0;
    var failed = false;

    void fail(String code, String detail) {
      if (failed) return;
      failed = true;
      pending.clear();
      controller.addError(AgentDaemonFrameException(code, detail));
      unawaited(subscription?.cancel());
      unawaited(controller.close());
    }

    void addLine(List<int> bytes) {
      String line;
      try {
        line = utf8.decode(bytes);
      } on FormatException {
        fail('invalid_utf8', 'frame is not valid UTF-8');
        return;
      }
      controller.add(line);
    }

    void onData(List<int> chunk) {
      if (failed) return;
      var start = 0;
      for (var i = 0; i < chunk.length; i++) {
        if (chunk[i] != 0x0A) continue;
        final segment = chunk.sublist(start, i);
        if (pendingLength + segment.length > maxBytes) {
          fail('frame_too_large', 'frame exceeds $maxBytes bytes');
          return;
        }
        pending.add(segment);
        addLine(pending.takeBytes());
        pendingLength = 0;
        if (failed) return;
        start = i + 1;
      }
      if (start >= chunk.length) return;
      final rest = chunk.sublist(start);
      if (pendingLength + rest.length > maxBytes) {
        fail('frame_too_large', 'frame exceeds $maxBytes bytes');
        return;
      }
      pending.add(rest);
      pendingLength += rest.length;
    }

    controller = StreamController<String>(
      onListen: () {
        subscription = stream.listen(
          onData,
          onError: controller.addError,
          onDone: () {
            if (failed) return;
            if (pendingLength > 0) addLine(pending.takeBytes());
            if (!failed) unawaited(controller.close());
          },
        );
      },
      onPause: () => subscription?.pause(),
      onResume: () => subscription?.resume(),
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }
}
