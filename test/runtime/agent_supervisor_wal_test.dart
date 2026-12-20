// Agent supervisor + WAL proofs (ZAG-012, issue #216).
//
// The agent isolate's turns run under the durable kernel's ZfaSupervisor +
// ZfaWalJournal: every side effect is journaled before it runs, a committed
// receipt is never replayed, a replaySafe=false record is the crash fence, and
// the supervisor's crash counter halts the run at its restart limit.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart' show ZfaVirtualClock;
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

const _sessionId = 's1';

ZfaStore _sessionStore({int crashCount = 0}) {
  final store = ZfaStore(
    registry: ZfaTypeRegistry([AgentSessionDocument.descriptor]),
  );
  store.upsert(
    AgentSessionDocument.descriptor,
    AgentSessionDocument.fromTrusted(
      sessionId: _sessionId,
      workingDirectory: '/work',
      modelId: 'test-model',
      providerId: 'test-provider',
      runPhase: const AgentRunPhaseIdle(),
      turnCount: 0,
      inputTokens: 0,
      outputTokens: 0,
      cacheReadTokens: 0,
      totalCostUsd: 0,
      supervisorCrashCount: crashCount,
    ),
  );
  return store;
}

AgentIsolateWorker _worker() => AgentIsolateWorker(
  agent: Agent(streamFn: (context, config) => const Stream<AgentEvent>.empty()),
  store: ZfaStore(
    registry: ZfaTypeRegistry([
      AgentSessionDocument.descriptor,
      ToolExecutionRecord.descriptor,
    ]),
  ),
  sessionId: _sessionId,
  workingDirectory: '/work',
  modelId: 'test-model',
  providerId: 'test-provider',
);

AgentSupervisorRunner _runner(
  ZfaStore store, {
  ZfaJournalStorage? journalStorage,
  int restartLimit = 5,
  int compactionThreshold = 64,
  int retryAttempts = 1,
  ZfaFlightRecorder? flightRecorder,
  ZfaContext? context,
  Future<void> Function(Object input)? runTurn,
}) => AgentSupervisorRunner(
  worker: _worker(),
  store: store,
  sessionId: _sessionId,
  journalStorage: journalStorage ?? InMemoryJournalStorage(),
  restartLimit: restartLimit,
  compactionThreshold: compactionThreshold,
  retryAttempts: retryAttempts,
  flightRecorder: flightRecorder,
  context: context,
  runTurn: runTurn,
);

int _crashCount(ZfaStore store) => store
    .read(AgentSessionDocument.descriptor, _sessionId)!
    .supervisorCrashCount;

Map<String, Object?> _steerPayload() => SteerAgentIntent(
  sessionId: _sessionId,
  turnIndex: 1,
  instruction: 'keep going',
).toWire();

ZorphyIntentBase _decodeSteer(Map<String, Object?> wire) =>
    SteerAgentIntent.fromWire(wire).getOrThrow();

ZorphyIntentBase _decodeAbort(Map<String, Object?> wire) =>
    AbortTurnIntent.fromWire(wire).getOrThrow();

/// An intent that nominally declares its replay contract.
///
/// Since zuraffa_core#154 the kernel reads replay safety from
/// [ZfaReplayDeclaringIntent], never from a side flag or from a bare
/// `replaySafe` getter, so a generated intent that does not implement the
/// interface is journaled as the crash fence even when its archetype says
/// `replaySafe: true`. This wrapper is the declaring form the replay proofs
/// exercise.
final class _ReplayDeclaring implements ZfaReplayDeclaringIntent {
  const _ReplayDeclaring(this.intent);

  final ZorphyIntentBase intent;

  @override
  bool get replaySafe => true;

  @override
  String toString() => intent.toString();
}

ZorphyIntentBase _decodeSteerDeclaringReplay(Map<String, Object?> wire) =>
    _ReplayDeclaring(SteerAgentIntent.fromWire(wire).getOrThrow());

/// A storage whose commit silently does nothing: the record stays pending, so
/// the receipt read back is not committed.
final class _LyingCommitStorage implements ZfaJournalStorage {
  final InMemoryJournalStorage _inner = InMemoryJournalStorage();

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);

  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) async {}

  @override
  Future<List<ZfaWalRecord>> readUncommitted() => _inner.readUncommitted();

  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();

  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);

  @override
  Future<int> maxSequence() => _inner.maxSequence();
}

/// A file-backed [ZfaJournalSegment], the shape a host persists
/// `.zfa/runs/{runId}/wal.jsonl` with.
final class _FileJournalSegment implements ZfaJournalSegment {
  _FileJournalSegment(this.file);

  final File file;

  @override
  Future<List<int>> readBytes() async =>
      file.existsSync() ? file.readAsBytes() : const <int>[];

  @override
  Future<void> writeBytes(List<int> bytes) async {
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsBytes(bytes, flush: true);
    await temporary.rename(file.path);
  }

  @override
  Future<void> appendBytes(List<int> bytes) async {
    await file.writeAsBytes(bytes, mode: FileMode.append);
  }

  @override
  Future<void> fsync() async {}

  @override
  Future<void> close() async {}
}

/// A segment that records the durability calls a lifecycle checkpoint makes
/// and counts whole-segment reads: for [JsonlJournalStorage] every
/// [readBytes] is one full decode of the WAL, which is the cost the runner's
/// check paths must keep to a minimum.
final class _CountingSegment implements ZfaJournalSegment {
  final InMemoryJournalSegment _inner = InMemoryJournalSegment();
  int fsyncs = 0;
  int reads = 0;

  @override
  Future<List<int>> readBytes() {
    reads++;
    return _inner.readBytes();
  }

  @override
  Future<void> writeBytes(List<int> bytes) => _inner.writeBytes(bytes);

  @override
  Future<void> appendBytes(List<int> bytes) => _inner.appendBytes(bytes);

  @override
  Future<void> fsync() async {
    fsyncs++;
  }

  @override
  Future<void> close() => _inner.close();
}

/// A durable segment whose fsync fails: the storage-layer raw error the
/// background seam must normalize instead of letting it escape.
final class _BrokenFsyncSegment implements ZfaJournalSegment {
  final InMemoryJournalSegment _inner = InMemoryJournalSegment();

  @override
  Future<List<int>> readBytes() => _inner.readBytes();

  @override
  Future<void> writeBytes(List<int> bytes) => _inner.writeBytes(bytes);

  @override
  Future<void> appendBytes(List<int> bytes) => _inner.appendBytes(bytes);

  @override
  Future<void> fsync() async =>
      throw const FileSystemException('fsync failed: no space left');

  @override
  Future<void> close() => _inner.close();
}

void main() {
  test('writes the WAL record before the side effect runs', () async {
    final journal = InMemoryJournalStorage();
    List<ZfaWalRecord> atEffectTime = const [];
    final runner = _runner(
      _sessionStore(),
      journalStorage: journal,
      runTurn: (input) async {
        atEffectTime = await journal.readUncommitted();
      },
    );

    await runner.run('hello');

    expect(atEffectTime, hasLength(1));
    expect(atEffectTime.single.status, ZfaWalStatus.pending);
    expect(atEffectTime.single.intentName, 'prompt_agent');
    // prompt_agent declares replaySafe: false in its archetype.
    expect(atEffectTime.single.replaySafe, isFalse);
    // The receipt commits after the effect, so nothing is left pending.
    expect(await journal.readUncommitted(), isEmpty);
  });

  test('a committed receipt is exactly-once: it is never replayed', () async {
    var calls = 0;
    final runner = _runner(
      _sessionStore(),
      runTurn: (input) async {
        calls++;
      },
    );

    await runner.run('hello');
    final replayed = await runner.recover();

    expect(calls, 1);
    expect(replayed, 0);
  });

  test(
    'a replaySafe=false crash surfaces InterruptedFailure, unreplayed',
    () async {
      var calls = 0;
      final store = _sessionStore();
      final runner = _runner(
        store,
        runTurn: (input) async {
          calls++;
          throw AppFailure.unexpected(message: 'worker crashed');
        },
      );

      await expectLater(
        runner.run('hello'),
        throwsA(isA<InterruptedFailure>()),
      );

      expect(calls, 1, reason: 'an unsafe intent is the crash fence');
      expect(_crashCount(store), 1, reason: 'no committed receipt to reset on');
    },
  );

  test('a replaySafe=true crash is replayed to a committed receipt', () async {
    var calls = 0;
    final store = _sessionStore();
    final runner = _runner(store);

    await runner.supervise(
      intentName: 'steer_agent',
      wirePayload: _steerPayload(),
      decodeIntent: _decodeSteerDeclaringReplay,
      sideEffect: (intent) async {
        calls++;
        if (calls == 1) {
          throw AppFailure.unexpected(message: 'crashed once');
        }
      },
    );

    expect(calls, 2, reason: 'the safe record replayed once');
    expect(_crashCount(store), 0, reason: 'reset after the committed receipt');
  });

  test(
    'a fresh runner replays a pending safe record once it is bound',
    () async {
      final storage = InMemoryJournalStorage();
      final store = _sessionStore();
      var calls = 0;
      final first = _runner(store, journalStorage: storage);
      // The effect crashes on every attempt, so the record stays pending after
      // the in-run recovery sweep fails too.
      await expectLater(
        first.supervise(
          intentName: 'steer_agent',
          wirePayload: _steerPayload(),
          decodeIntent: _decodeSteerDeclaringReplay,
          sideEffect: (intent) async {
            calls++;
            throw AppFailure.unexpected(message: 'always crashes');
          },
        ),
        throwsA(isA<UnexpectedFailure>()),
      );
      expect(calls, 2, reason: 'initial run + one recovery replay');
      expect(await storage.readUncommitted(), hasLength(1));

      final reopened = _runner(store, journalStorage: storage);
      expect(
        reopened.bind(
          intentName: 'steer_agent',
          decodeIntent: _decodeSteerDeclaringReplay,
          sideEffect: (intent) async {
            calls++;
          },
        ),
        isTrue,
      );
      expect(await reopened.recover(), 1);
      expect(calls, 3);
      expect(await storage.readUncommitted(), isEmpty);
      expect(_crashCount(store), 0);
    },
  );

  test('a second bind for the same intent is refused', () async {
    final runner = _runner(_sessionStore());
    expect(
      runner.bind(
        intentName: 'steer_agent',
        decodeIntent: _decodeSteer,
        sideEffect: (intent) async {},
      ),
      isTrue,
    );
    expect(
      runner.bind(
        intentName: 'steer_agent',
        decodeIntent: _decodeSteer,
        sideEffect: (intent) async {},
      ),
      isFalse,
    );
  });

  test('overlapping supervised turns keep their own effects', () async {
    final runner = _runner(_sessionStore());
    final log = <String>[];
    final steer = runner.supervise(
      intentName: 'steer_agent',
      wirePayload: _steerPayload(),
      decodeIntent: _decodeSteer,
      sideEffect: (intent) async {
        log.add('steer');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        log.add('steer:done');
      },
    );
    final abort = runner.supervise(
      intentName: 'abort_turn',
      wirePayload: AbortTurnIntent(
        sessionId: _sessionId,
        turnIndex: 1,
      ).toWire(),
      decodeIntent: _decodeAbort,
      sideEffect: (intent) async {
        log.add('abort');
      },
    );

    await Future.wait([steer, abort]);

    expect(log, ['steer', 'steer:done', 'abort']);
  });

  test('the default turn body runs the worker prompt', () async {
    final runner = _runner(_sessionStore());

    await runner.run('hello');

    final records = await runner.journal.readAll();
    expect(records.single.intentName, 'prompt_agent');
    expect(records.single.status, ZfaWalStatus.committed);
  });

  test('a cancelled turn is not counted as a crash', () async {
    final store = _sessionStore();
    final token = CancellationToken()..cancel('user abort');
    final runner = _runner(
      store,
      context: ZfaContext.root(cancellation: token),
    );

    await expectLater(runner.run('hello'), throwsA(isA<CancelledFailure>()));

    expect(_crashCount(store), 0);
    expect(runner.crashCount, 0);
  });

  test('crashCount resets only after a verified committed receipt', () async {
    final lying = _LyingCommitStorage();
    final unverified = _sessionStore(crashCount: 3);
    await _runner(
      unverified,
      journalStorage: lying,
      runTurn: (input) async {},
    ).run('hello');
    expect(_crashCount(unverified), 3);
    expect(await lying.readUncommitted(), hasLength(1));

    final verified = _sessionStore(crashCount: 3);
    await _runner(verified, runTurn: (input) async {}).run('hello');
    expect(_crashCount(verified), 0);
  });

  test('halts with policyDenied at restartLimit consecutive crashes', () async {
    final store = _sessionStore();
    final runner = _runner(
      store,
      runTurn: (input) async {
        throw AppFailure.unexpected(message: 'boom');
      },
    );

    for (var crash = 1; crash <= 4; crash++) {
      await expectLater(
        runner.run('turn $crash'),
        throwsA(isA<InterruptedFailure>()),
      );
      expect(_crashCount(store), crash);
    }
    await expectLater(
      runner.run('turn 5'),
      throwsA(
        isA<PolicyDeniedFailure>().having(
          (failure) => failure.code,
          'code',
          'restartLimit',
        ),
      ),
    );
    expect(_crashCount(store), 5);
  });

  test(
    'the journal is compacted once the committed threshold is reached',
    () async {
      final storage = InMemoryJournalStorage();
      final runner = _runner(
        _sessionStore(),
        journalStorage: storage,
        compactionThreshold: 2,
      );

      await runner.run('one');
      await runner.run('two');
      expect(await storage.readAll(), isEmpty);

      await runner.run('three');
      final records = await storage.readAll();
      expect(records.single.sequence, 3);
      expect(records.single.status, ZfaWalStatus.committed);
    },
  );

  test('a JSONL segment keeps the WAL across a runner restart', () async {
    final segment = InMemoryJournalSegment();
    final store = _sessionStore();
    var calls = 0;
    final crashing = _runner(
      store,
      journalStorage: JsonlJournalStorage(segment),
      runTurn: (input) async {
        calls++;
        throw AppFailure.unexpected(message: 'crash');
      },
    );
    await expectLater(
      crashing.run('hello'),
      throwsA(isA<InterruptedFailure>()),
    );

    // A fresh runner over the same segment sees the pending record.
    final reopened = _runner(
      store,
      journalStorage: JsonlJournalStorage(segment),
      runTurn: (input) async {
        calls++;
      },
    );
    await expectLater(reopened.recover(), throwsA(isA<InterruptedFailure>()));
    expect(calls, 1);
  });

  test('a file-backed JSONL segment keeps the WAL across a restart', () async {
    final directory = Directory.systemTemp.createTempSync('zfa-wal-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/wal.jsonl');
    final store = _sessionStore();
    var calls = 0;
    final crashing = _runner(
      store,
      journalStorage: JsonlJournalStorage(_FileJournalSegment(file)),
      runTurn: (input) async {
        calls++;
        throw AppFailure.unexpected(message: 'crash');
      },
    );
    await expectLater(
      crashing.run('hello'),
      throwsA(isA<InterruptedFailure>()),
    );
    expect(file.existsSync(), isTrue);

    final reopened = _runner(
      store,
      journalStorage: JsonlJournalStorage(_FileJournalSegment(file)),
      runTurn: (input) async {
        calls++;
      },
    );
    await expectLater(reopened.recover(), throwsA(isA<InterruptedFailure>()));
    expect(calls, 1);
  });

  group('lifecycle checkpoint', () {
    test('backgrounding flushes the WAL and holds new turns', () async {
      final storage = _CountingSegment();
      final runner = _runner(
        _sessionStore(),
        journalStorage: JsonlJournalStorage(storage),
      );

      await runner.run('hello');
      expect(storage.fsyncs, 0);

      await runner.handleAppLifecycleState(ZfaAppLifecycleState.paused);
      expect(storage.fsyncs, 1);
      expect(runner.isSuspended, isTrue);

      await expectLater(runner.run('later'), throwsA(isA<CancelledFailure>()));

      await runner.handleAppLifecycleState(ZfaAppLifecycleState.resumed);
      expect(runner.isSuspended, isFalse);
      await runner.run('again');
    });

    test('every non-foreground state checkpoints', () async {
      for (final state in [
        ZfaAppLifecycleState.inactive,
        ZfaAppLifecycleState.hidden,
        ZfaAppLifecycleState.paused,
        ZfaAppLifecycleState.detached,
      ]) {
        final storage = _CountingSegment();
        final runner = _runner(
          _sessionStore(),
          journalStorage: JsonlJournalStorage(storage),
        );
        await runner.handleAppLifecycleState(state);
        expect(runner.isSuspended, isTrue, reason: state.name);
        expect(storage.fsyncs, 1, reason: state.name);
        await runner.handleAppLifecycleState(ZfaAppLifecycleState.resumed);
        expect(runner.isSuspended, isFalse, reason: state.name);
      }
    });

    test('backgrounding waits for the active turn to settle', () async {
      final storage = _CountingSegment();
      final started = Completer<void>();
      final turn = Completer<void>();
      final runner = _runner(
        _sessionStore(),
        journalStorage: JsonlJournalStorage(storage),
        runTurn: (input) async {
          started.complete();
          await turn.future;
        },
      );

      final run = runner.run('hello');
      await started.future;

      var suspended = false;
      final suspend = runner.suspendForLifecycle().then((_) {
        suspended = true;
      });
      await Future<void>.delayed(Duration.zero);
      expect(suspended, isFalse);
      expect(storage.fsyncs, 0);

      turn.complete();
      await run;
      await suspend;
      expect(suspended, isTrue);
      expect(storage.fsyncs, 1);
    });

    test('resuming replays pending work only through recover', () async {
      final segment = InMemoryJournalSegment();
      final store = _sessionStore();
      var calls = 0;
      final runner = _runner(
        store,
        journalStorage: JsonlJournalStorage(segment),
        runTurn: (input) async {
          calls++;
          throw AppFailure.unexpected(message: 'crash');
        },
      );
      await expectLater(
        runner.run('hello'),
        throwsA(isA<InterruptedFailure>()),
      );
      await runner.suspendForLifecycle();

      final reopened = _runner(
        store,
        journalStorage: JsonlJournalStorage(segment),
        runTurn: (input) async => calls++,
      );
      await reopened.suspendForLifecycle();
      await expectLater(reopened.recover(), throwsA(isA<CancelledFailure>()));
      expect(calls, 1, reason: 'nothing replays while suspended');

      reopened.resumeLifecycle();
      await expectLater(reopened.recover(), throwsA(isA<InterruptedFailure>()));
      expect(calls, 1);
    });
  });

  group('kernel middleware', () {
    test('a retryable side-effect failure is retried', () async {
      var calls = 0;
      final runner = _runner(
        _sessionStore(),
        retryAttempts: 2,
        runTurn: (input) async {
          calls++;
          if (calls == 1) throw AppFailure.network(message: 'blip');
        },
      );
      await runner.run('hello');
      expect(calls, 2, reason: 'one retry inside the middleware stack');
      expect(runner.crashCount, 0, reason: 'the retry committed the record');
    });

    test('a non-retryable failure is not retried', () async {
      var calls = 0;
      final runner = _runner(
        _sessionStore(),
        retryAttempts: 3,
        runTurn: (input) async {
          calls++;
          throw AppFailure.unexpected(message: 'local verdict');
        },
      );
      await expectLater(
        runner.run('hello'),
        throwsA(isA<InterruptedFailure>()),
      );
      expect(calls, 1);
    });

    test('records the intent and the failure on the flight recorder', () async {
      final clock = ZfaVirtualClock(11);
      final recorder = ZfaFlightRecorder(
        clock: clock,
        maxEntries: 32,
        maxBytes: 1 << 16,
      );
      final runner = _runner(
        _sessionStore(),
        flightRecorder: recorder,
        runTurn: (input) async {
          throw AppFailure.unexpected(message: 'boom');
        },
      );
      await expectLater(
        runner.run('hello'),
        throwsA(isA<InterruptedFailure>()),
      );
      final kinds = recorder.records.map((record) => record.kind).toList();
      expect(kinds, contains(ZfaFlightRecordKind.intent));
      expect(kinds, contains(ZfaFlightRecordKind.failure));
    });
  });

  group('background run outcomes', () {
    test('projects every ending onto ZfaBackgroundRunOutcome', () {
      expect(
        AgentSupervisorRunner.projectRunOutcome(null),
        ZfaBackgroundRunOutcome.completed,
      );
      expect(
        AgentSupervisorRunner.projectRunOutcome(
          AppFailure.cancelled(message: 'lifecycle'),
        ),
        ZfaBackgroundRunOutcome.checkpointedForForeground,
      );
      expect(
        AgentSupervisorRunner.projectRunOutcome(
          AppFailure.unauthenticated(message: 'session expired'),
        ),
        ZfaBackgroundRunOutcome.requiresUserAuth,
      );
      expect(
        AgentSupervisorRunner.projectRunOutcome(
          AppFailure.network(message: 'blip'),
        ),
        ZfaBackgroundRunOutcome.failedRetryable,
      );
    });

    test('a completed turn projects completed', () async {
      final runner = _runner(_sessionStore());
      expect(
        await runner.runForBackground('hello'),
        ZfaBackgroundRunOutcome.completed,
      );
    });

    test('auth parks never charge the restart budget', () async {
      final segment = _CountingSegment();
      final store = _sessionStore();
      final runner = _runner(
        store,
        journalStorage: JsonlJournalStorage(segment),
        restartLimit: 1,
        runTurn: (input) async {
          throw AppFailure.unauthenticated(message: 'session expired');
        },
      );

      for (var turn = 0; turn < 3; turn++) {
        expect(
          await runner.runForBackground('turn $turn'),
          ZfaBackgroundRunOutcome.requiresUserAuth,
          reason: 'turn $turn',
        );
        expect(runner.crashCount, 0, reason: 'turn $turn');
        expect(_crashCount(store), 0, reason: 'turn $turn');
      }
      expect(segment.fsyncs, 3, reason: 'each park checkpoints the WAL');
    });

    test(
      'a lifecycle park projects checkpointedForForeground, no charge',
      () async {
        final store = _sessionStore();
        final runner = _runner(store, restartLimit: 1);
        await runner.suspendForLifecycle();

        expect(
          await runner.runForBackground('parked'),
          ZfaBackgroundRunOutcome.checkpointedForForeground,
        );
        expect(runner.crashCount, 0);
        expect(_crashCount(store), 0);
      },
    );

    test(
      'a park survives a supervisor recovery without charging the budget',
      () async {
        final storage = InMemoryJournalStorage();
        final store = _sessionStore();
        final parked = _runner(
          store,
          journalStorage: storage,
          restartLimit: 1,
          runTurn: (input) async {
            throw AppFailure.unauthenticated(message: 'session expired');
          },
        );
        expect(
          await parked.runForBackground('turn'),
          ZfaBackgroundRunOutcome.requiresUserAuth,
        );

        final reopened = _runner(store, journalStorage: storage);
        await expectLater(
          reopened.recover(),
          throwsA(isA<InterruptedFailure>()),
        );
        expect(reopened.crashCount, 0);
        expect(_crashCount(store), 0);
      },
    );

    test('a retryable failure still charges the restart budget', () async {
      final store = _sessionStore();
      final runner = _runner(
        store,
        restartLimit: 1,
        runTurn: (input) async {
          throw AppFailure.network(message: 'blip');
        },
      );

      expect(
        await runner.runForBackground('turn'),
        ZfaBackgroundRunOutcome.failedRetryable,
      );
      expect(runner.crashCount, 1);
    });

    test(
      'a raw storage error projects an outcome instead of escaping',
      () async {
        final runner = _runner(
          _sessionStore(),
          journalStorage: JsonlJournalStorage(_BrokenFsyncSegment()),
          runTurn: (input) async {
            throw AppFailure.unauthenticated(message: 'session expired');
          },
        );

        expect(
          await runner.runForBackground('turn'),
          ZfaBackgroundRunOutcome.failedRetryable,
        );
      },
    );

    test('a cancelled turn checkpoints the WAL before rethrowing', () async {
      final segment = _CountingSegment();
      final token = CancellationToken()..cancel('user abort');
      final runner = _runner(
        _sessionStore(),
        journalStorage: JsonlJournalStorage(segment),
        context: ZfaContext.root(cancellation: token),
      );

      await expectLater(runner.run('hello'), throwsA(isA<CancelledFailure>()));
      expect(segment.fsyncs, 1, reason: 'the park flushes the checkpoint');
    });
  });

  group('crash and restart integrity', () {
    test('a failure recovery cannot commit is rethrown', () async {
      final runner = _runner(_sessionStore());

      await expectLater(
        runner.supervise(
          intentName: 'steer_agent',
          wirePayload: const <String, Object?>{'broken': true},
          decodeIntent: (wire) =>
              throw AppFailure.unexpected(message: 'cannot rehydrate'),
          sideEffect: (intent) async {},
        ),
        throwsA(
          isA<UnexpectedFailure>().having(
            (failure) => failure.message,
            'message',
            contains('cannot rehydrate'),
          ),
        ),
      );
      expect(runner.crashCount, 1);
    });

    test('an UnauthenticatedFailure is not retried', () async {
      var calls = 0;
      final runner = _runner(
        _sessionStore(),
        retryAttempts: 3,
        runTurn: (input) async {
          calls++;
          // A provider mapper may classify an expired credential as retryable;
          // the park outcome must still win.
          throw UnauthenticatedFailure.fromTrusted(
            message: 'session expired',
            isRetryable: true,
          );
        },
      );

      await expectLater(
        runner.run('hello'),
        throwsA(isA<UnauthenticatedFailure>()),
      );
      expect(calls, 1, reason: 'a park outcome consumes no retry');
    });

    test('a runner resumes its turn index from the persisted count', () async {
      final storage = InMemoryJournalStorage();
      final store = _sessionStore();
      store.patch(
        AgentSessionDocument.descriptor,
        _sessionId,
        AgentSessionDocumentPatch().withTurnCount(3),
      );

      await _runner(store, journalStorage: storage).run('hello');

      final records = await storage.readAll();
      expect(records.single.wirePayload['turnIndex'], 4);
    });

    test('a restarted runner does not reuse a pending turn index', () async {
      final storage = InMemoryJournalStorage();
      final store = _sessionStore();
      final crashing = _runner(
        store,
        journalStorage: storage,
        runTurn: (input) async {
          throw AppFailure.unexpected(message: 'crash');
        },
      );

      await expectLater(
        crashing.run('hello'),
        throwsA(isA<InterruptedFailure>()),
      );
      final pending = await storage.readUncommitted();
      expect(pending.single.wirePayload['turnIndex'], 1);

      await _runner(store, journalStorage: storage).run('again');

      final committed = (await storage.readAll()).where(
        (record) => record.status == ZfaWalStatus.committed,
      );
      expect(
        committed.single.wirePayload['turnIndex'],
        2,
        reason: 'the pending turn 1 is not reused',
      );
    });

    test('one WAL decode per check on the durable storage', () async {
      Future<int> readsFor(int compactionThreshold) async {
        final segment = _CountingSegment();
        final store = _sessionStore(crashCount: 2);
        final runner = _runner(
          store,
          journalStorage: JsonlJournalStorage(segment),
          compactionThreshold: compactionThreshold,
        );

        await runner.run('one');
        await runner.run('two');

        expect(
          _crashCount(store),
          0,
          reason: 'the receipt read back committed',
        );
        return segment.reads;
      }

      final compacting = await readsFor(2);
      final notCompacting = await readsFor(1000);
      expect(
        compacting - notCompacting,
        2,
        reason:
            'compaction pays one bound decode plus the rewrite decode; '
            'reading the bound twice (pending set + max sequence) would be 3',
      );
    });

    test('a recovered crash avoids a full-WAL scan', () async {
      final segment = _CountingSegment();
      final runner = _runner(
        _sessionStore(),
        journalStorage: JsonlJournalStorage(segment),
      );
      var calls = 0;

      await runner.supervise(
        intentName: 'steer_agent',
        wirePayload: _steerPayload(),
        decodeIntent: _decodeSteerDeclaringReplay,
        sideEffect: (intent) async {
          calls++;
          if (calls == 1) {
            throw AppFailure.unexpected(message: 'crashed once');
          }
        },
      );

      expect(calls, 2, reason: 'the safe record replayed once');
      expect(
        segment.reads,
        lessThanOrEqualTo(6),
        reason:
            'one decode per pending-set read on the durable storage: '
            'the append allocation, the crash sweep, the replay commit and '
            'the receipt check; a whole-WAL read per check would exceed it',
      );
    });
  });
}
