@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// Behaviour of the session-maintenance use cases (ZAG-010, issue #219):
/// context compaction, session branching and agent skill discovery.
void main() {
  group('CompactSessionUseCase', () {
    late Conversation conversation;
    late ZfaStore store;
    late PiSessionSync sync;

    setUp(() async {
      conversation = await Conversation.create(
        InMemorySessionStorage(),
        model: const Model(
          provider: 'test',
          modelId: 'tiny',
          contextWindow: 100,
        ),
      );
      store = _store();
      sync = _sync(conversation.session, store);
      await conversation.session.appendMessage(UserMessage.text('q' * 200));
      await conversation.session.appendMessage(_assistant('a' * 200));
      await conversation.session.appendMessage(UserMessage.text('q' * 200));
      await conversation.session.appendMessage(_assistant('a' * 200));
      conversation.agent.state.messages =
          (await conversation.buildContext()).messages;
    });

    test('marks compacting, summarizes, then restores idle with the compacted '
        'token count', () async {
      final phases = <AgentRunPhase>[];
      final useCase = CompactSessionUseCase(
        conversation: conversation,
        store: store,
        sync: sync,
        settings: const CompactionSettings(keepRecentTokens: 1),
        summarize: (messages, model) async {
          phases.add(
            store.read(AgentSessionDocument.descriptor, 's1')!.runPhase,
          );
          return 'summary';
        },
      );

      final result = await useCase.call(
        CompactSessionIntent(sessionId: 's1', strategy: 'summarize'),
        ZfaContext.root(),
      );

      expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
      expect(phases.single, isA<AgentRunPhaseCompacting>());
      final document = result.valueOrNull!;
      expect(document.runPhase, isA<AgentRunPhaseIdle>());
      final estimate = document.contextTokens;
      expect(estimate, isNotNull);
      expect(
        estimate,
        lessThan(400),
        reason: 'the compacted context, not the whole projected branch',
      );
      // A branch sync owns the cumulative projection; it must not revert the
      // compactor's estimate.
      final resynced = await sync.sync();
      expect(resynced.contextTokens, estimate);
      expect(
        store.read(AgentSessionDocument.descriptor, 's1')!.runPhase,
        isA<AgentRunPhaseIdle>(),
      );
      final branch = await conversation.session.getBranch();
      expect(branch.whereType<CompactionEntry>(), hasLength(1));
    });

    test('meters the summarization request into the cost ledger', () async {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 100000, maxUsd: 1, maxRequests: 10),
      );
      final useCase = CompactSessionUseCase(
        conversation: conversation,
        store: store,
        sync: sync,
        settings: const CompactionSettings(keepRecentTokens: 1),
        summarize: (messages, model) async => 'summary',
      );

      final result = await useCase.call(
        CompactSessionIntent(sessionId: 's1', strategy: 'summarize'),
        ZfaContext.root(costLedger: ledger),
      );

      expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
      expect(ledger.costSnapshot.spentTokens, greaterThan(0));
      expect(ledger.costSnapshot.spentRequests, 1);
    });

    test('a cancelled context never compacts', () async {
      final cancellation = CancellationToken()..cancel();
      final useCase = CompactSessionUseCase(
        conversation: conversation,
        store: store,
        sync: sync,
        summarize: (messages, model) async => 'summary',
      );

      final result = await useCase.call(
        CompactSessionIntent(sessionId: 's1', strategy: 'summarize'),
        ZfaContext.root(cancellation: cancellation),
      );

      expect(result.isOk, isFalse);
      final branch = await conversation.session.getBranch();
      expect(branch.whereType<CompactionEntry>(), isEmpty);
    });

    test('a run that does not need compaction restores idle', () async {
      final roomy = await Conversation.create(
        InMemorySessionStorage(),
        model: const Model(
          provider: 'test',
          modelId: 'roomy',
          contextWindow: 1000000,
        ),
      );
      final roomyStore = _store();
      final roomySync = _sync(roomy.session, roomyStore);
      await roomy.session.appendMessage(UserMessage.text('hi'));
      await roomy.session.appendMessage(_assistant('hello'));
      roomy.agent.state.messages = (await roomy.buildContext()).messages;

      final useCase = CompactSessionUseCase(
        conversation: roomy,
        store: roomyStore,
        sync: roomySync,
      );

      final result = await useCase.call(
        CompactSessionIntent(sessionId: 's1', strategy: 'summarize'),
        ZfaContext.root(),
      );

      expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
      expect(result.valueOrNull!.runPhase, isA<AgentRunPhaseIdle>());
      expect(
        (await roomy.session.getBranch()).whereType<CompactionEntry>(),
        isEmpty,
      );
    });

    test(
      'compacts a durable session whose agent state was never hydrated',
      () async {
        final storage = InMemorySessionStorage();
        final writer = await Conversation.create(storage, model: _tinyModel);
        await writer.session.appendMessage(UserMessage.text('q' * 200));
        await writer.session.appendMessage(_assistant('a' * 200));
        await writer.session.appendMessage(UserMessage.text('q' * 200));
        await writer.session.appendMessage(_assistant('a' * 200));

        // A restarted process reopens the same tree with a fresh agent: its
        // live transcript is empty until something hydrates it.
        final reopened = await Conversation.create(storage, model: _tinyModel);
        expect(reopened.messages, isEmpty);
        final reopenedStore = _store();
        final useCase = CompactSessionUseCase(
          conversation: reopened,
          store: reopenedStore,
          sync: _sync(reopened.session, reopenedStore),
          settings: const CompactionSettings(keepRecentTokens: 1),
          summarize: (messages, model) async => 'summary',
        );

        final result = await useCase.call(
          CompactSessionIntent(sessionId: 's1', strategy: 'summarize'),
          ZfaContext.root(),
        );

        expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
        expect(
          (await reopened.session.getBranch()).whereType<CompactionEntry>(),
          hasLength(1),
        );
      },
    );

    test(
      'the targetTokens override replaces the configured keep window',
      () async {
        final useCase = CompactSessionUseCase(
          conversation: conversation,
          store: store,
          sync: sync,
          // Nothing is cut with a keep window this large...
          settings: const CompactionSettings(keepRecentTokens: 1000000),
          summarize: (messages, model) async => 'summary',
        );
        final first = await useCase.call(
          CompactSessionIntent(sessionId: 's1', strategy: 'summarize'),
          ZfaContext.root(),
        );
        expect(first.isOk, isTrue, reason: '${first.errorOrNull}');
        expect(
          (await conversation.session.getBranch()).whereType<CompactionEntry>(),
          isEmpty,
        );

        // ...but the intent's target wins over it.
        final second = await useCase.call(
          CompactSessionIntent(
            sessionId: 's1',
            strategy: 'summarize',
            targetTokens: 1,
          ),
          ZfaContext.root(),
        );
        expect(second.isOk, isTrue, reason: '${second.errorOrNull}');
        expect(
          (await conversation.session.getBranch()).whereType<CompactionEntry>(),
          hasLength(1),
        );
      },
    );

    test(
      'a throwing summarizer restores idle and surfaces the cause',
      () async {
        final useCase = CompactSessionUseCase(
          conversation: conversation,
          store: store,
          sync: sync,
          settings: const CompactionSettings(keepRecentTokens: 1),
          summarize: (messages, model) async =>
              throw StateError('summarizer down'),
        );

        await expectLater(
          useCase.call(
            CompactSessionIntent(sessionId: 's1', strategy: 'summarize'),
            ZfaContext.root(),
          ),
          throwsA(isA<StateError>()),
        );

        expect(
          store.read(AgentSessionDocument.descriptor, 's1')!.runPhase,
          isA<AgentRunPhaseIdle>(),
        );
      },
    );

    test('charges the summarized context once, as input only', () async {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 100000, maxUsd: 1, maxRequests: 10),
      );
      final useCase = CompactSessionUseCase(
        conversation: conversation,
        store: store,
        sync: sync,
        settings: const CompactionSettings(keepRecentTokens: 1),
        summarize: (messages, model) async => 'summary',
      );
      final expectedInput = estimateContextTokens(
        (await conversation.buildContext()).messages,
      );

      final result = await useCase.call(
        CompactSessionIntent(sessionId: 's1', strategy: 'summarize'),
        ZfaContext.root(costLedger: ledger),
      );

      expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
      // The input estimate once: the removed tokens are not billed again at
      // the output rate.
      expect(ledger.costSnapshot.spentTokens, expectedInput);
      expect(ledger.costSnapshot.spentRequests, 1);
    });

    test('rejects an intent that names another session', () async {
      final useCase = CompactSessionUseCase(
        conversation: conversation,
        store: store,
        sync: sync,
      );

      final result = await useCase.call(
        CompactSessionIntent(sessionId: 's2', strategy: 'summarize'),
        ZfaContext.root(),
      );

      expect(result.isOk, isFalse);
      expect(result.errorOrNull!.message, contains('does not name'));
    });

    test('rejects an unsupported strategy', () async {
      final useCase = CompactSessionUseCase(
        conversation: conversation,
        store: store,
        sync: sync,
      );

      final result = await useCase.call(
        CompactSessionIntent(sessionId: 's1', strategy: 'truncate'),
        ZfaContext.root(),
      );

      expect(result.isOk, isFalse);
      expect(result.errorOrNull!.message, contains('unsupported'));
    });
  });

  group('BranchSessionUseCase', () {
    test('moves the projection onto the requested tree node', () async {
      final conversation = await Conversation.create(
        InMemorySessionStorage(),
        model: const Model(
          provider: 'test',
          modelId: 'tiny',
          contextWindow: 100,
        ),
      );
      final store = _store();
      final sync = _sync(conversation.session, store);
      await conversation.session.appendMessage(UserMessage.text('q1'));
      final a1 = await conversation.session.appendMessage(_assistant('a1'));
      await conversation.session.appendMessage(UserMessage.text('q2'));
      await conversation.session.appendMessage(_assistant('a2'));
      await sync.resume();

      final result = await BranchSessionUseCase(sync: sync).call(
        BranchSessionIntent(sessionId: 's1', parentEntryId: a1),
        ZfaContext.root(),
      );

      expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
      expect(result.valueOrNull!.activeLeafEntryId, a1);
      expect(result.valueOrNull!.turnCount, 1);
      expect(
        store.read(AgentSessionDocument.descriptor, 's1')!.activeLeafEntryId,
        a1,
      );
    });
  });

  group('LoadAgentSkillsUseCase', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('agent_skills_');
    });

    tearDown(() async {
      if (dir.existsSync()) await dir.delete(recursive: true);
    });

    test('discovers AGENTS.md root-first and SKILL.md skills', () async {
      final root = Directory('${dir.path}/repo')..createSync();
      final nested = Directory('${root.path}/packages/app')
        ..createSync(recursive: true);
      File('${root.path}/AGENTS.md').writeAsStringSync('root rules');
      File('${nested.path}/AGENTS.md').writeAsStringSync('app rules');
      final skillsDir = Directory('${root.path}/.agents/skills')
        ..createSync(recursive: true);
      Directory('${skillsDir.path}/demo').createSync();
      File('${skillsDir.path}/demo/SKILL.md').writeAsStringSync(
        '---\nname: demo\ndescription: A demo skill\n'
        'invocation: demo <arg>\n---\nbody text\n',
      );
      File('${skillsDir.path}/broken.md')
          .writeAsStringSync('no frontmatter here');

      final result = await LoadAgentSkillsUseCase().call(
        LoadAgentSkillsIntent(
          sessionId: 's1',
          workingDirectory: nested.path,
          skillDirectories: [skillsDir.path],
        ),
        ZfaContext.root(),
      );

      expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
      final catalog = result.valueOrNull!;
      final ownInstructions = catalog.instructions
          .where((file) => file.path.startsWith(root.path))
          .toList();
      expect(ownInstructions.map((file) => file.content), [
        'root rules',
        'app rules',
      ]);
      expect(catalog.skills, hasLength(1));
      expect(catalog.skills.single.name, 'demo');
      expect(catalog.skills.single.invocation, 'demo <arg>');
    });

    test('an empty skill directory list scans the working directory', () async {
      final root = Directory('${dir.path}/repo')..createSync();
      File('${root.path}/SKILL.md')
          .writeAsStringSync('---\nname: local\ndescription: Local\n---\n');

      final result = await LoadAgentSkillsUseCase().call(
        LoadAgentSkillsIntent(
          sessionId: 's1',
          workingDirectory: root.path,
          skillDirectories: const [],
        ),
        ZfaContext.root(),
      );

      expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
      expect(result.valueOrNull!.skills.single.name, 'local');
    });
  });
}

ZfaStore _store() => ZfaStore(
  registry: ZfaTypeRegistry([
    AgentSessionDocument.descriptor,
    AgentTurnRecord.descriptor,
  ]),
);

const _tinyModel = Model(provider: 'test', modelId: 'tiny', contextWindow: 100);

PiSessionSync _sync(Session session, ZfaStore store) => PiSessionSync(
  session: session,
  store: store,
  sessionId: 's1',
  workingDirectory: '/tmp/work',
);

AssistantMessage _assistant(String text) => AssistantMessage(
  content: [TextBlock(text)],
  usage: const Usage(inputTokens: 50, outputTokens: 10),
  stopReason: StopReason.endTurn,
);
