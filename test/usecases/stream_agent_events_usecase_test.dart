// StreamAgentEventsUseCase proofs (issue #279).
//
// The stream archetype yields pi's own events for one turn, closes when the
// turn ends, and turns a cancellation into one typed stream error.
@TestOn('vm')
library;

import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

PromptAgentIntent _intent() =>
    PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0);

AssistantMessage _assistant(String text) => AssistantMessage(
  content: [TextBlock(text)],
  stopReason: StopReason.endTurn,
);

Agent _agent(LoopStreamFn loop) => Agent(
  model: const Model(provider: 'test', modelId: 'tiny', contextWindow: 1000),
  loopStreamFn: loop,
);

void main() {
  test('streams a turn\'s events and closes when it ends', () async {
    final agent = _agent(({
      required context,
      required config,
      required apiKey,
      required abortSignal,
    }) async* {
      yield MessageEnd(message: _assistant('first'));
      yield MessageEnd(message: _assistant('second'));
    });

    final events = await StreamAgentEventsUseCase(agent: agent)
        .call(_intent(), ZfaContext.root())
        .toList();

    expect(events.whereType<MessageEnd>(), hasLength(2));
    expect(events.last, isA<AgentEnd>());
  });

  test('a cancelled context ends the stream with one typed error', () async {
    final token = CancellationToken();
    final agent = _agent(({
      required context,
      required config,
      required apiKey,
      required abortSignal,
    }) async* {
      yield MessageEnd(message: _assistant('first'));
      await Future<void>.delayed(Duration.zero);
      yield MessageEnd(message: _assistant('second'));
    });

    final errors = <Object>[];
    final done = Completer<void>();
    StreamAgentEventsUseCase(agent: agent)
        .call(_intent(), ZfaContext.root(cancellation: token))
        .listen(
          (event) => token.cancel('operator stop'),
          onError: errors.add,
          onDone: done.complete,
        );

    await done.future;
    expect(errors, hasLength(1));
    expect(errors.single, isA<CancelledFailure>());
  });

  test(
    'a refused prompt is forwarded as one stream error and closes',
    () async {
      final gate = Completer<void>();
      final agent = _agent(({
        required context,
        required config,
        required apiKey,
        required abortSignal,
      }) async* {
        await gate.future;
        yield MessageEnd(message: _assistant('held turn'));
      });

      // Hold the agent in a run so the use case's own prompt is refused.
      final running = agent.prompt('hold');
      await Future<void>.delayed(Duration.zero);

      final errors = <Object>[];
      final done = Completer<void>();
      StreamAgentEventsUseCase(agent: agent)
          .call(_intent(), ZfaContext.root())
          .listen((_) {}, onError: errors.add, onDone: done.complete);

      await done.future;
      expect(errors.single, isA<UnexpectedFailure>());

      gate.complete();
      await running;
    },
  );
}
