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

/// An agent whose listener and run the test drives by hand: the prompt never
/// settles, and [emit] delivers an event exactly when the test asks for one.
final class _ControlledAgent extends Agent {
  _ControlledAgent()
    : super(
        model: const Model(
          provider: 'test',
          modelId: 'tiny',
          contextWindow: 1000,
        ),
      );

  AgentEventListener? _listener;
  final Completer<void> _prompt = Completer<void>();

  /// Whether the use case aborted this run.
  bool aborted = false;

  @override
  void Function() subscribe(
    AgentEventListener listener, {
    void Function()? onCancel,
  }) {
    _listener = listener;
    return () {};
  }

  @override
  Future<void> prompt(dynamic input) => _prompt.future;

  @override
  void abort() {
    aborted = true;
  }

  /// Delivers [event] to the subscribed listener, as pi's emit loop would.
  Future<void> emit(AgentEvent event) async => _listener!(event);
}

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

  test('cancelling the context aborts a stalled turn', () async {
    final token = CancellationToken();
    var abortObserved = false;
    final agent = _agent(({
      required context,
      required config,
      required apiKey,
      required abortSignal,
    }) async* {
      // A stalled provider stream: no event arrives until the abort signal
      // fires. Only a wired cancellation can complete this future.
      await abortSignal!.future;
      abortObserved = true;
    });

    final done = Completer<void>();
    // Listen on execute() directly: the kernel's call() already cancels the
    // upstream subscription, which reaches the controller's onCancel abort.
    // Bypassing it leaves only the new ctx.cancellation wiring able to abort,
    // so this test goes red when that wiring is removed.
    StreamAgentEventsUseCase(agent: agent)
        .execute(_intent(), ZfaContext.root(cancellation: token))
        .listen((_) {}, onError: (_) {}, onDone: done.complete);

    await Future<void>.delayed(Duration.zero);
    token.cancel('operator stop');

    await done.future.timeout(const Duration(seconds: 5));
    expect(
      abortObserved,
      isTrue,
      reason: 'the cancelled context must reach the stalled loop as an abort',
    );
  });

  test('an event arriving after the stream closed is dropped', () async {
    final agent = _ControlledAgent();
    final subscription = StreamAgentEventsUseCase(agent: agent)
        .call(_intent(), ZfaContext.root())
        .listen((_) {});
    await subscription.cancel();

    // pi can deliver one last event while the cancellation unwinds; adding it
    // to the closed controller would throw a StateError into pi's emit loop.
    await agent.emit(MessageEnd(message: _assistant('late')));
  });

  test('cancelling the context aborts the agent directly', () async {
    final token = CancellationToken();
    final agent = _ControlledAgent();
    // execute() directly, not call(): the kernel's upstream-subscription
    // cancel already aborts through onCancel, so only the direct
    // ctx.cancellation wiring is observable here.
    final subscription = StreamAgentEventsUseCase(agent: agent)
        .execute(_intent(), ZfaContext.root(cancellation: token))
        .listen((_) {}, onError: (_) {});

    token.cancel('operator stop');
    await Future<void>.delayed(Duration.zero);

    expect(agent.aborted, isTrue);
    await subscription.cancel();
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
