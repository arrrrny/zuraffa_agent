// Agent supervisor + WAL proofs (ZAG-012, issue #216).
//
// The agent isolate's turns run under the durable kernel's ZfaSupervisor +
// ZfaWalJournal: every side effect is journaled before it runs, a committed
// receipt is never replayed, a replaySafe=false record is the crash fence, and
// the supervisor's crash counter halts the run at its restart limit.
@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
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
  ZfaContext? context,
  Future<void> Function(Object input)? runTurn,
}) => AgentSupervisorRunner(
  worker: _worker(),
  store: store,
  sessionId: _sessionId,
  journalStorage: journalStorage ?? InMemoryJournalStorage(),
  restartLimit: restartLimit,
  compactionThreshold: compactionThreshold,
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
      decodeIntent: _decodeSteer,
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
          decodeIntent: _decodeSteer,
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
          decodeIntent: _decodeSteer,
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
}
