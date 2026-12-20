// The exclusive per-session lock the daemon and CLI take (ZAG-015).
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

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
///
/// The registry is keyed by the canonical lock-file path, so a second acquire
/// of the same path is refused while a lock in another directory is
/// independent. It is per-isolate state: Dart isolates share no memory and
/// the OS lock is per-process, so two isolates of one process are not
/// excluded here; a caller that spans isolates needs its own process-level
/// guard.
final class AgentSessionLock {
  AgentSessionLock._(this.sessionId, this._key, this._handle);

  /// Lock paths held by this process, so an in-process duplicate is refused
  /// where the OS lock would not notice it.
  static final Set<String> _held = <String>{};

  /// Characters a session id may not put in a lock filename.
  static final RegExp _unsafeFilenameChars = RegExp(r'[^A-Za-z0-9._-]');

  /// The locked session.
  final String sessionId;

  /// The canonical lock-file path this acquisition holds.
  final String _key;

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
    final dir =
        directory ??
        Platform.environment['ZFA_AGENT_LOCK_DIR'] ??
        '${Directory.systemTemp.path}${Platform.pathSeparator}zfa_agent_locks';
    final directoryHandle = Directory(dir);
    await directoryHandle.create(recursive: true);
    // Canonicalize before keying: the same directory spelled relative, with a
    // `.` segment or through a symlink must contend on one key, and two
    // different directories must not.
    final canonicalDir = await directoryHandle.resolveSymbolicLinks();
    final safe = sessionId.replaceAll(_unsafeFilenameChars, '_');
    final file = File(
      '$canonicalDir${Platform.pathSeparator}'
      '$safe-${_filenameHash(sessionId)}.lock',
    );
    final key = file.path;

    // Reserve the path synchronously: the OS lock is per-process, so two
    // concurrent acquires in this process would both pass a later check.
    if (!_held.add(key)) {
      throw AgentSessionLockException(sessionId);
    }
    try {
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
      return AgentSessionLock._(sessionId, key, handle);
    } on Object {
      _held.remove(key);
      rethrow;
    }
  }

  /// A stable, collision-resistant suffix for the lock filename.
  ///
  /// Sanitization alone is lossy (`a/b` and `a_b` both become `a_b`), so the
  /// digest of the original id keeps distinct ids on distinct lock files.
  static String _filenameHash(String sessionId) =>
      sha256.convert(utf8.encode(sessionId)).toString().substring(0, 16);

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
    try {
      await _handle.unlock();
    } on Object {
      // Already closed/unlocked by the OS.
    }
    try {
      await _handle.close();
    } finally {
      // Keep the guard until the OS handle is gone: POSIX `fcntl` locks are
      // per-process, so an acquire that slipped in after an earlier removal
      // would coalesce with this still-held lock, and this handle's unlock
      // would then release the lock for both.
      _held.remove(_key);
    }
    // The lock file itself is kept: deleting it races a concurrent acquirer.
  }
}
