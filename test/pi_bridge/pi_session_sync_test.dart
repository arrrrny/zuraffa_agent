@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// Behaviour of the pi JSONL tree -> ZfaStore projection (issue #211).
///
/// pi's [Session] over [JsonlSessionStorage] is the canonical transcript; the
/// [PiSessionSync] projection only reads it and rebuilds
/// [AgentSessionDocument] / [AgentTurnRecord] rows in a [ZfaStore].
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pi_session_sync_');
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test(
    'resume hydrates AgentSessionDocument from an existing JSONL file',
    () async {
      final path = '${dir.path}/session.jsonl';
      final opened = await _openSession(path);
      final session = opened.session;
      await session.appendMessage(UserMessage.text('hello'));
      await session.appendModelChange('openai', 'gpt-4o');
      await session.appendMessage(_assistant('hi', input: 10, output: 5));
      await session.appendMessage(UserMessage.text('more'));
      await session.appendMessage(
        _assistant('again', input: 7, output: 3, stop: StopReason.maxTokens),
      );
      final leaf = (await session.getBranch()).first.id;
      await opened.storage.close();

      final reopened = await _openSession(path);
      addTearDown(reopened.storage.close);
      final store = _store();
      final sync = _sync(reopened.session, store);

      final document = await sync.resume();

      expect(document.sessionId, 's1');
      expect(document.workingDirectory, '/tmp/work');
      expect(document.runPhase, isA<AgentRunPhaseIdle>());
      expect(document.activeLeafEntryId, leaf);
      expect(document.turnCount, 2);
      expect(document.inputTokens, 17);
      expect(document.outputTokens, 8);
      expect(document.modelId, 'gpt-4o');
      expect(document.providerId, 'openai');
      expect(store.read(AgentSessionDocument.descriptor, 's1'), document);

      final turns = store.readAll(AgentTurnRecord.descriptor);
      expect(turns.map((turn) => turn.turnIndex), [0, 1]);
      expect(turns.every((turn) => turn.sessionId == 's1'), isTrue);
      expect(turns.map((turn) => turn.modelId), ['gpt-4o', 'gpt-4o']);
      expect(turns.map((turn) => turn.inputTokens), [10, 7]);
      expect(turns.map((turn) => turn.stopReason), [null, 'maxTokens']);
    },
  );

  test(
    'an append patches activeLeafEntryId and turnCount in one change',
    () async {
      final opened = await _openSession('${dir.path}/session.jsonl');
      addTearDown(opened.storage.close);
      final store = _store();
      final sync = _sync(opened.session, store);

      final before = await sync.resume();
      final revisionBefore = store.revision;

      await opened.session.appendMessage(UserMessage.text('follow-up'));
      final leaf = (await opened.session.appendMessage(
        _assistant('answer', input: 4, output: 2),
      ));

      final after = await sync.sync();

      expect(after.activeLeafEntryId, leaf);
      expect(after.turnCount, before.turnCount + 1);
      expect(after.inputTokens, before.inputTokens + 4);
      expect(after.outputTokens, before.outputTokens + 2);
      expect(
        store.revision,
        revisionBefore + 1,
        reason: 'document + turns land as one store change',
      );
    },
  );

  test(
    'switching branches updates AgentTurnRecord query results reactively',
    () async {
      final opened = await _openSession('${dir.path}/session.jsonl');
      addTearDown(opened.storage.close);
      final session = opened.session;
      final store = _store();
      final sync = _sync(session, store);

      await session.appendMessage(UserMessage.text('q1'));
      final a1 = await session.appendMessage(
        _assistant('a1', input: 1, output: 2),
      );
      await session.appendModelChange('p1', 'm1');
      await session.appendMessage(UserMessage.text('q2'));
      final a2 = await session.appendMessage(
        _assistant('a2', input: 3, output: 4, stop: StopReason.maxTokens),
      );
      // Branch off a1: the historical a2 stays in the JSONL tree.
      await session.moveTo(a1);
      await session.appendMessage(UserMessage.text('q3'));
      final b1 = await session.appendMessage(
        _assistant('b1', input: 5, output: 6, stop: StopReason.toolUse),
      );

      await sync.sync();
      final watch = store.watchQuery(
        store
            .query(AgentTurnRecord.descriptor)
            .where(AgentTurnRecordFields.sessionId.equals('s1'))
            .orderBy(AgentTurnRecordFields.turnIndex.asc()),
      );
      addTearDown(watch.dispose);

      expect(watch.value.map((turn) => turn.turnIndex), [0, 1]);
      expect(watch.value.map((turn) => turn.stopReason), [null, 'toolUse']);
      expect(watch.value.map((turn) => turn.modelId), ['fallback', 'fallback']);

      final onA = await sync.switchBranch(a2);

      expect(onA.activeLeafEntryId, a2);
      expect(watch.value.map((turn) => turn.turnIndex), [0, 1]);
      expect(watch.value.map((turn) => turn.stopReason), [null, 'maxTokens']);
      expect(watch.value.map((turn) => turn.modelId), ['fallback', 'm1']);

      final onB = await sync.switchBranch(b1);

      expect(onB.activeLeafEntryId, b1);
      expect(watch.value.map((turn) => turn.turnIndex), [0, 1]);
      expect(watch.value.map((turn) => turn.stopReason), [null, 'toolUse']);
      expect(watch.value.map((turn) => turn.modelId), ['fallback', 'fallback']);
    },
  );

  test('a partially projected commit is recovered by the next sync', () async {
    final opened = await _openSession('${dir.path}/session.jsonl');
    addTearDown(opened.storage.close);
    final session = opened.session;
    final store = _store();
    final sync = _sync(session, store);

    await session.appendMessage(UserMessage.text('q1'));
    await session.appendMessage(_assistant('a1', input: 1, output: 2));
    await sync.resume();

    // Simulate a crash that left the projection half-written: one desired row
    // missing, one row that the canonical tree does not contain.
    store.delete(AgentTurnRecord.descriptor, const {
      'sessionId': 's1',
      'turnIndex': 0,
    });
    store.upsert(
      AgentTurnRecord.descriptor,
      const AgentTurnRecord.fromTrusted(
        sessionId: 's1',
        turnIndex: 99,
        modelId: 'ghost',
        inputTokens: 0,
        outputTokens: 0,
      ),
    );

    await sync.sync();

    final turns = store.readAll(AgentTurnRecord.descriptor);
    expect(turns.map((turn) => turn.turnIndex), [0]);
    expect(turns.single.modelId, 'fallback');
  });

  test('a reopened session rebuilds the same projection from JSONL', () async {
    final path = '${dir.path}/session.jsonl';
    final first = await _openSession(path);
    await first.session.appendMessage(UserMessage.text('q1'));
    await first.session.appendMessage(_assistant('a1', input: 2, output: 1));
    final store1 = _store();
    final document1 = await _sync(first.session, store1).resume();
    await first.storage.close();

    final reopened = await _openSession(path);
    addTearDown(reopened.storage.close);
    final store2 = _store();
    final document2 = await _sync(reopened.session, store2).resume();

    expect(document2, document1);
    expect(
      store2.readAll(AgentTurnRecord.descriptor),
      store1.readAll(AgentTurnRecord.descriptor),
    );
  });

  test('a second unchanged sync stages nothing', () async {
    final opened = await _openSession('${dir.path}/session.jsonl');
    addTearDown(opened.storage.close);
    final store = _store();
    final sync = _sync(opened.session, store);

    await opened.session.appendMessage(UserMessage.text('q1'));
    await opened.session.appendMessage(_assistant('a1', input: 1, output: 2));
    final first = await sync.resume();
    final revision = store.revision;

    final second = await sync.sync();

    expect(second, first);
    expect(store.revision, revision, reason: 'no document or turn changed');
  });

  test('a sync keeps the live runPhase of an existing document', () async {
    final opened = await _openSession('${dir.path}/session.jsonl');
    addTearDown(opened.storage.close);
    final store = _store();
    final sync = _sync(opened.session, store);
    await sync.resume();

    store.patch(
      AgentSessionDocument.descriptor,
      's1',
      AgentSessionDocumentPatch(
        runPhase: PatchValue.set(
          AgentRunPhaseThinking.fromTrusted(
            turnIndex: 0,
            streamingThought: 'mid-turn',
          ),
        ),
      ),
    );

    await opened.session.appendMessage(UserMessage.text('q1'));
    final document = await sync.sync();

    expect(document.runPhase, isA<AgentRunPhaseThinking>());
    expect(
      store.read(AgentSessionDocument.descriptor, 's1')!.runPhase,
      isA<AgentRunPhaseThinking>(),
    );
  });

  test("syncing one session leaves another session's rows untouched", () async {
    final openedA = await _openSession('${dir.path}/a.jsonl');
    final openedB = await _openSession('${dir.path}/b.jsonl');
    addTearDown(openedA.storage.close);
    addTearDown(openedB.storage.close);
    final store = _store();
    final syncA = _sync(openedA.session, store);
    final syncB = _sync(openedB.session, store, sessionId: 's2');

    await openedA.session.appendMessage(UserMessage.text('qa'));
    await openedA.session.appendMessage(_assistant('aa', input: 1, output: 1));
    await syncA.resume();

    await openedB.session.appendMessage(UserMessage.text('qb'));
    await openedB.session.appendMessage(_assistant('ab', input: 2, output: 2));
    await syncB.resume();

    final turnsA = store
        .query(AgentTurnRecord.descriptor)
        .where(AgentTurnRecordFields.sessionId.equals('s1'))
        .all();
    expect(turnsA.map((turn) => turn.turnIndex), [0]);
    expect(turnsA.single.inputTokens, 1);
    expect(store.read(AgentSessionDocument.descriptor, 's1'), isNotNull);
  });

  test('switchBranch(null) clears the projection to an empty branch', () async {
    final opened = await _openSession('${dir.path}/session.jsonl');
    addTearDown(opened.storage.close);
    final store = _store();
    final sync = _sync(opened.session, store);

    await opened.session.appendMessage(UserMessage.text('q1'));
    await opened.session.appendMessage(_assistant('a1', input: 1, output: 2));
    await sync.resume();
    expect(store.readAll(AgentTurnRecord.descriptor), hasLength(1));

    final emptied = await sync.switchBranch(null);

    expect(emptied.activeLeafEntryId, isNull);
    expect(emptied.turnCount, 0);
    expect(emptied.inputTokens, 0);
    expect(store.readAll(AgentTurnRecord.descriptor), isEmpty);
  });

  test(
    'projections survive a strict wire round-trip at their schema version',
    () async {
      final opened = await _openSession('${dir.path}/session.jsonl');
      addTearDown(opened.storage.close);
      final store = _store();
      final document = await _sync(opened.session, store).resume();

      final decodedDocument = AgentSessionDocument.descriptor.fromWire(
        AgentSessionDocument.descriptor.toWire(document),
        mode: ZorphyWireMode.strict,
      );
      expect(decodedDocument.isOk, isTrue, reason: '$decodedDocument');
      expect(decodedDocument.valueOrNull, document);

      final turn = AgentTurnRecord.fromTrusted(
        sessionId: 's1',
        turnIndex: 0,
        modelId: 'm',
        inputTokens: 1,
        outputTokens: 2,
        stopReason: 'endTurn',
      );
      final decodedTurn = AgentTurnRecord.descriptor.fromWire(
        AgentTurnRecord.descriptor.toWire(turn),
        mode: ZorphyWireMode.strict,
      );
      expect(decodedTurn.isOk, isTrue, reason: '$decodedTurn');
      expect(decodedTurn.valueOrNull, turn);
    },
  );
  test('resumeFor reports a cancelled context as a typed err', () async {
    final opened = await _openSession('${dir.path}/session.jsonl');
    addTearDown(opened.storage.close);
    await opened.session.appendMessage(UserMessage.text('hello'));
    final leaf = (await opened.session.getBranch()).first.id;
    final sync = _sync(opened.session, _store());
    final token = CancellationToken()..cancel('operator stop');

    final result = await sync.resumeFor(
      ResumeSessionIntent(sessionId: 's1', leafEntryId: leaf),
      ZfaContext.root(cancellation: token),
    );

    expect(result.isErr, isTrue);
    expect(result.errorOrNull, isA<CancelledFailure>());
  });

  test('resumeFor contains a projection failure as a typed err', () async {
    final opened = await _openSession('${dir.path}/session.jsonl');
    addTearDown(opened.storage.close);
    await opened.session.appendMessage(UserMessage.text('hello'));
    final leaf = (await opened.session.getBranch()).first.id;
    // An empty registry: the projection cannot write its rows.
    final sync = _sync(opened.session, ZfaStore(registry: ZfaTypeRegistry()));

    final result = await sync.resumeFor(
      ResumeSessionIntent(sessionId: 's1', leafEntryId: leaf),
      ZfaContext.root(),
    );

    expect(result.errorOrNull, isA<BoundaryViolationFailure>());
  });
}

Future<({Session session, JsonlSessionStorage storage})> _openSession(
  String path,
) async {
  final storage = JsonlSessionStorage(path);
  await storage.init();
  await storage.setMetadata(
    SessionInfo(
      id: 's1',
      name: 'sync-test',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ),
  );
  return (session: Session(storage), storage: storage);
}

ZfaStore _store() => ZfaStore(
  registry: ZfaTypeRegistry([
    AgentSessionDocument.descriptor,
    AgentTurnRecord.descriptor,
  ]),
);

PiSessionSync _sync(
  Session session,
  ZfaStore store, {
  String sessionId = 's1',
}) => PiSessionSync(
  session: session,
  store: store,
  sessionId: sessionId,
  workingDirectory: '/tmp/work',
  modelId: 'fallback',
  providerId: 'fallback-provider',
);

AssistantMessage _assistant(
  String text, {
  int input = 0,
  int output = 0,
  StopReason? stop,
}) => AssistantMessage(
  content: [TextBlock(text)],
  usage: Usage(inputTokens: input, outputTokens: output),
  stopReason: stop,
);
