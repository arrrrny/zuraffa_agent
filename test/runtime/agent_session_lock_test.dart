// The exclusive per-session lock the daemon and CLI take (ZAG-015).
@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_agent/src/runtime/agent_session_lock.dart';

void main() {
  test('a failed acquire releases the in-process reservation', () async {
    final blocker = File('${Directory.systemTemp.path}/zfa_not_a_dir_$pid')
      ..createSync();
    addTearDown(() {
      if (blocker.existsSync()) blocker.deleteSync();
    });

    final sessionId = 'failed-acquire-$pid';
    await expectLater(
      AgentSessionLock.acquire(sessionId, directory: '${blocker.path}/locks'),
      throwsA(isA<FileSystemException>()),
    );

    // The id was released, so the retry does not report a holder.
    final dir = Directory.systemTemp.createTempSync('zfa_locks_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final lock = await AgentSessionLock.acquire(sessionId, directory: dir.path);
    await lock.release();
  });

  test('colliding sanitized session ids map to distinct lock files', () async {
    final dir = Directory.systemTemp.createTempSync('zfa_locks_');
    addTearDown(() => dir.deleteSync(recursive: true));

    final slash = await AgentSessionLock.acquire('a/b', directory: dir.path);
    addTearDown(slash.release);
    final underscore = await AgentSessionLock.acquire(
      'a_b',
      directory: dir.path,
    );
    addTearDown(underscore.release);

    final lockFiles = dir
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.lock'))
        .toList();
    expect(
      lockFiles,
      hasLength(2),
      reason: 'a/b and a_b must not share one lock file',
    );
  });

  test('the same session id can be locked in a separate directory', () async {
    final first = Directory.systemTemp.createTempSync('zfa_locks_a_');
    final second = Directory.systemTemp.createTempSync('zfa_locks_b_');
    addTearDown(() => first.deleteSync(recursive: true));
    addTearDown(() => second.deleteSync(recursive: true));

    final sessionId = 'separate-dirs-$pid';
    final inFirst = await AgentSessionLock.acquire(
      sessionId,
      directory: first.path,
    );
    addTearDown(inFirst.release);

    // The in-process registry is keyed by the lock path: a lock in another
    // directory is a different lock, not a duplicate of this one.
    final inSecond = await AgentSessionLock.acquire(
      sessionId,
      directory: second.path,
    );
    await inSecond.release();
  });

  test('the same lock path spelled differently is still a duplicate', () async {
    final dir = Directory.systemTemp.createTempSync('zfa_locks_');
    addTearDown(() => dir.deleteSync(recursive: true));

    final sessionId = 'canonical-$pid';
    final lock = await AgentSessionLock.acquire(sessionId, directory: dir.path);
    addTearDown(lock.release);

    await expectLater(
      AgentSessionLock.acquire(
        sessionId,
        directory: '${dir.path}${Platform.pathSeparator}.',
      ),
      throwsA(isA<AgentSessionLockException>()),
    );
  });
}
