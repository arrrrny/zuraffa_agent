// ResumeSessionDurableUseCase proofs (issue #279).
//
// The zfa-generated durable use case drives the kernel task runner: one
// checkpointed `resume` phase, structural identity from the session id, and a
// completed task record after the projection followed the branch.
@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

const _sessionId = 's1';

Future<(PiSessionSync, String)> _sync() async {
  final conversation = await Conversation.create(
    InMemorySessionStorage(),
    model: const Model(provider: 'test', modelId: 'tiny', contextWindow: 100),
  );
  final store = ZfaStore(
    registry: ZfaTypeRegistry([
      AgentSessionDocument.descriptor,
      AgentTurnRecord.descriptor,
    ]),
  );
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
  await sync.resume();
  return (sync, a1);
}

void main() {
  group('ResumeSessionDurableUseCase', () {
    test('runs the resume phase as a checkpointed durable task', () async {
      final (sync, leaf) = await _sync();
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: 'test');
      final useCase = ResumeSessionDurableUseCase(runner, sync);
      final intent = ResumeSessionIntent(
        sessionId: _sessionId,
        leafEntryId: leaf,
      );

      final result = await useCase.call(intent, ZfaContext.root());

      expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
      expect(result.valueOrNull!.activeLeafEntryId, leaf);
      final taskId = useCase.buildTask(intent).taskId;
      final record = await storage.loadTask(taskId);
      expect(record?.status, ZfaTaskStatus.completed);
      expect(await storage.loadCheckpoints(taskId), isNotEmpty);
    });

    test(
      'identity is structural: the session id alone keys the task',
      () async {
        final (sync, leaf) = await _sync();
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: 'test',
        );
        final useCase = ResumeSessionDurableUseCase(runner, sync);
        final first = useCase.buildTask(
          ResumeSessionIntent(sessionId: _sessionId, leafEntryId: leaf),
        );
        final second = useCase.buildTask(
          ResumeSessionIntent(sessionId: _sessionId, leafEntryId: 'other'),
        );
        expect(first.taskId, second.taskId);
        expect(first.taskId, contains(_sessionId));
      },
    );
  });
}
