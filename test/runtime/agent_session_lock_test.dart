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
}
