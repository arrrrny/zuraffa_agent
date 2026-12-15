// The exclusive per-session lock the daemon and CLI take (ZAG-015).
library;

import 'dart:io';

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
