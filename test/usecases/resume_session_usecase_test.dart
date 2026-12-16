// ResumeSessionUseCase proofs (issue #279).
//
// The zfa-generated ZfaUseCase body folds PiSessionSync.resumeFor: the intent
// names the session and the branch leaf, the projection follows, and a
// mismatched session is a typed boundary violation rather than a silent move.
@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

const _sessionId = 's1';

ZfaStore _store() => ZfaStore(
  registry: ZfaTypeRegistry([
    AgentSessionDocument.descriptor,
    AgentTurnRecord.descriptor,
  ]),
);

Future<(ResumeSessionUseCase, ZfaStore, String)> _subject() async {
  final conversation = await Conversation.create(
    InMemorySessionStorage(),
    model: const Model(provider: 'test', modelId: 'tiny', contextWindow: 100),
  );
  final store = _store();
  final sync = PiSessionSync(
    session: conversation.session,
    store: store,
    sessionId: _sessionId,
    workingDirectory: '/tmp/work',
  );
  await conversation.session.appendMessage(UserMessage.text('q1'));
  final a1 = await conversation.session.appendMessage(
    AssistantMessage(
      content: [TextBlock('a1')],
      usage: const Usage(inputTokens: 5, outputTokens: 1),
      stopReason: StopReason.endTurn,
    ),
  );
  await conversation.session.appendMessage(UserMessage.text('q2'));
  await conversation.session.appendMessage(
    AssistantMessage(
      content: [TextBlock('a2')],
      usage: const Usage(inputTokens: 5, outputTokens: 1),
      stopReason: StopReason.endTurn,
    ),
  );
  await sync.resume();
  return (ResumeSessionUseCase(sync), store, a1);
}

void main() {
  group('ResumeSessionUseCase', () {
    test('extends the use archetype over its intent and output', () async {
      final (useCase, _, _) = await _subject();
      expect(
        useCase,
        isA<ZfaUseCase<ResumeSessionIntent, AgentSessionDocument>>(),
      );
    });

    test('moves the projection onto the resumed leaf', () async {
      final (useCase, store, leaf) = await _subject();
      final result = await useCase.call(
        ResumeSessionIntent(sessionId: _sessionId, leafEntryId: leaf),
        ZfaContext.root(),
      );
      expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
      expect(result.valueOrNull!.activeLeafEntryId, leaf);
      expect(
        store
            .read(AgentSessionDocument.descriptor, _sessionId)!
            .activeLeafEntryId,
        leaf,
      );
    });

    test('rejects an intent that names another session', () async {
      final (useCase, _, leaf) = await _subject();
      final result = await useCase.call(
        ResumeSessionIntent(sessionId: 'other', leafEntryId: leaf),
        ZfaContext.root(),
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<BoundaryViolationFailure>());
    });
  });
}
