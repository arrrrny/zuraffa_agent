@TestOn('vm')
library;

// Behaviour of the turn-driving use cases (ZAG-008, issue #214): prompting,
// mid-turn steering, follow-up queuing, aborting and cancellation run through
// the real pi turn loop and land in the ZfaStore projection.

import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

void main() {
  late ZfaStore store;

  setUp(() {
    store = ZfaStore(
      registry: ZfaTypeRegistry([
        AgentSessionDocument.descriptor,
        ToolExecutionRecord.descriptor,
      ]),
    );
  });

  tearDown(() => store.dispose());

  AgentSessionDocument document() =>
      store.read(AgentSessionDocument.descriptor, 's1')!;

  ZfaContext context({
    CancellationToken? cancellation,
    ZfaCostLedger? ledger,
    DateTime? deadline,
  }) => ZfaContext.root(
    cancellation: cancellation,
    costLedger: ledger,
    deadline: deadline,
  );

  Agent agent(LoopStreamFn loop) => Agent(
    model: const Model(
      provider: 'test-provider',
      modelId: 'test-model',
      contextWindow: 1000,
    ),
    loopStreamFn: loop,
  );

  AssistantMessage assistant(
    String text, {
    String? id,
    Usage? usage,
    StopReason stopReason = StopReason.endTurn,
  }) => AssistantMessage(
    id: id,
    content: [TextBlock(text)],
    usage: usage,
    stopReason: stopReason,
  );

  List<String> texts(AgentContext context) => [
    for (final message in context.messages)
      if (message is UserMessage)
        for (final block in message.content)
          if (block is TextBlock) block.text,
  ];

  test('the turn use cases extend the kernel use-case template', () {
    // `execute` is the kernel hook (it answers the raw document and takes the
    // context last); `call` is the template that wraps it in
    // Result<AgentSessionDocument, AppFailure>. The intermediate base carries
    // the kernel's `Zfa` prefix so that contract stays recognizable.
    final prompt = PromptAgentUseCase(store: store, agent: RecordingAgent());
    final steer = SteerAgentUseCase(store: store, agent: RecordingAgent());
    final followUp = FollowUpAgentUseCase(
      store: store,
      agent: RecordingAgent(),
    );
    final abort = AbortTurnUseCase(store: store, agent: RecordingAgent());

    expect(prompt, isA<ZfaTurnUseCase<PromptAgentIntent>>());
    expect(steer, isA<ZfaTurnUseCase<SteerAgentIntent>>());
    expect(followUp, isA<ZfaTurnUseCase<FollowUpAgentIntent>>());
    expect(abort, isA<ZfaTurnUseCase<AbortTurnIntent>>());
    expect(prompt, isA<ZfaUseCase<PromptAgentIntent, AgentSessionDocument>>());
  });

  test(
    'prompt runs the turn, projects it, and charges the cost ledger',
    () async {
      final ledger = ZfaCostLedger(limits: const CostBudget.unlimited());
      final subject = PromptAgentUseCase(
        store: store,
        agent: agent(({
          required context,
          required config,
          required apiKey,
          required abortSignal,
        }) async* {
          yield MessageEnd(
            message: assistant(
              'Hello',
              id: 'm1',
              usage: const Usage(inputTokens: 10, outputTokens: 5),
            ),
          );
        }),
        workingDirectory: '/work',
      );

      final result = await subject.call(
        PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0),
        context(ledger: ledger),
      );

      expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
      final projected = result.valueOrNull!;
      expect(projected.sessionId, 's1');
      expect(projected.workingDirectory, '/work');
      expect(projected.modelId, 'test-model');
      expect(projected.providerId, 'test-provider');
      expect(projected.turnCount, 1);
      expect(projected.inputTokens, 10);
      expect(projected.outputTokens, 5);
      expect(projected.runPhase, isA<AgentRunPhaseIdle>());
      expect(ledger.costSnapshot.spentTokens, 15);
      expect(ledger.costSnapshot.spentRequests, 1);
      expect(document(), equals(projected));
    },
  );

  test('a mid-turn steer reaches the next turn of the same run', () async {
    final toolStarted = Completer<void>();
    final toolGate = Completer<void>();
    final seen = <AgentContext>[];
    final subject = PromptAgentUseCase(
      store: store,
      agent: Agent(
        model: const Model(
          provider: 'test-provider',
          modelId: 'test-model',
          contextWindow: 1000,
        ),
        tools: [
          AgentTool<String, String>(
            name: 'noop',
            description: 'A no-op tool that holds the turn open.',
            parameters: const {
              'type': 'object',
              'properties': <String, dynamic>{},
            },
            execute: (toolCallId, params, {onUpdate, isAborted}) async {
              toolStarted.complete();
              await toolGate.future;
              return const AgentToolResult(
                content: [TextBlock('ok')],
                details: 'ok',
              );
            },
          ),
        ],
        loopStreamFn:
            ({
              required context,
              required config,
              required apiKey,
              required abortSignal,
            }) async* {
              seen.add(context);
              final index = seen.length;
              if (index == 1) {
                yield MessageEnd(
                  message: AssistantMessage(
                    id: 'a1',
                    content: [
                      const ToolCallBlock(
                        id: 't1',
                        name: 'noop',
                        arguments: <String, dynamic>{},
                      ),
                    ],
                    stopReason: StopReason.toolUse,
                  ),
                );
              } else {
                yield MessageEnd(message: assistant('answer $index'));
              }
            },
      ),
    );

    // pi only wires its steering drain when the queue is non-empty at run
    // start, so seed one nudge before the prompt; the redirect is the
    // genuinely mid-turn one.
    subject.agent.steer(UserMessage.text('first nudge'));
    final prompt = subject.call(
      PromptAgentIntent(prompt: 'go', sessionId: 's1', turnIndex: 0),
      context(),
    );
    await toolStarted.future;

    final steer = SteerAgentUseCase(store: store, agent: subject.agent);
    final steered = await steer.call(
      SteerAgentIntent(instruction: 'redirect', sessionId: 's1', turnIndex: 0),
      context(),
    );
    expect(steered.isOk, isTrue);

    toolGate.complete();
    final result = await prompt;
    expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
    expect(seen, hasLength(2));
    expect(texts(seen.first), contains('first nudge'));
    expect(
      texts(seen.last),
      contains('redirect'),
      reason: 'the mid-turn steer is injected on the following turn',
    );
    expect(document().turnCount, 2);
  });

  test('a follow-up is queued on the agent for after the turn', () async {
    store.upsert(
      AgentSessionDocument.descriptor,
      AgentSessionDocument.fromTrusted(
        sessionId: 's1',
        workingDirectory: '/work',
        modelId: 'test-model',
        providerId: 'test-provider',
        runPhase: const AgentRunPhaseIdle(),
        turnCount: 0,
        inputTokens: 0,
        outputTokens: 0,
        cacheReadTokens: 0,
        totalCostUsd: 0,
        supervisorCrashCount: 0,
      ),
    );
    final recording = RecordingAgent();

    final followUp = FollowUpAgentUseCase(store: store, agent: recording);
    final queued = await followUp.call(
      FollowUpAgentIntent(prompt: 'after', sessionId: 's1', turnIndex: 0),
      context(),
    );

    expect(queued.isOk, isTrue, reason: '${queued.errorOrNull}');
    expect(queued.valueOrNull!.sessionId, 's1');
    expect(recording.followedUp, hasLength(1));
    final message = recording.followedUp.single as UserMessage;
    expect((message.content.single as TextBlock).text, 'after');
  });

  test('abort ends the running turn and leaves the session idle', () async {
    final started = Completer<void>();
    var turns = 0;
    final subject = PromptAgentUseCase(
      store: store,
      agent: agent(({
        required context,
        required config,
        required apiKey,
        required abortSignal,
      }) async* {
        turns++;
        started.complete();
        if (abortSignal != null) await abortSignal.future;
        yield MessageEnd(message: assistant('never projected'));
      }),
    );

    final prompt = subject.call(
      PromptAgentIntent(prompt: 'go', sessionId: 's1', turnIndex: 0),
      context(),
    );
    await started.future;

    final abort = AbortTurnUseCase(store: store, agent: subject.agent);
    final aborted = await abort.call(
      AbortTurnIntent(sessionId: 's1', turnIndex: 0),
      context(),
    );
    expect(aborted.isOk, isTrue);

    final result = await prompt;
    expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
    expect(turns, 1);
    expect(document().runPhase, isA<AgentRunPhaseIdle>());
  });

  test('cancelling the context aborts the turn and answers Err', () async {
    final started = Completer<void>();
    final token = CancellationToken();
    final subject = PromptAgentUseCase(
      store: store,
      agent: agent(({
        required context,
        required config,
        required apiKey,
        required abortSignal,
      }) async* {
        started.complete();
        if (abortSignal != null) await abortSignal.future;
        yield MessageEnd(message: assistant('after abort'));
      }),
    );

    final prompt = subject.call(
      PromptAgentIntent(prompt: 'go', sessionId: 's1', turnIndex: 0),
      context(cancellation: token),
    );
    await started.future;
    token.cancel();

    final result = await prompt;
    expect(result.isErr, isTrue);
    expect(result.errorOrNull, isA<CancelledFailure>());
  });

  test('a cost table alone prices the projected USD total', () async {
    final subject = PromptAgentUseCase(
      store: store,
      agent: agent(({
        required context,
        required config,
        required apiKey,
        required abortSignal,
      }) async* {
        yield MessageEnd(
          message: assistant(
            'Hello',
            id: 'm1',
            usage: const Usage(inputTokens: 1000, outputTokens: 500),
          ),
        );
      }),
      cost: const PiUsageCost(
        inputUsdPerToken: 0.001,
        outputUsdPerToken: 0.002,
      ),
    );

    final result = await subject.call(
      PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0),
      context(),
    );

    expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
    expect(result.valueOrNull!.totalCostUsd, closeTo(2.0, 1e-9));
  });

  test('a turn command on an unprojected session mutates nothing', () async {
    final recording = RecordingAgent();

    final steer = await SteerAgentUseCase(store: store, agent: recording).call(
      SteerAgentIntent(
        instruction: 'redirect',
        sessionId: 'missing',
        turnIndex: 0,
      ),
      context(),
    );
    final followUp = await FollowUpAgentUseCase(store: store, agent: recording)
        .call(
          FollowUpAgentIntent(
            prompt: 'after',
            sessionId: 'missing',
            turnIndex: 0,
          ),
          context(),
        );
    final abort = await AbortTurnUseCase(
      store: store,
      agent: recording,
    ).call(AbortTurnIntent(sessionId: 'missing', turnIndex: 0), context());

    for (final result in <Result<AgentSessionDocument, AppFailure>>[
      steer,
      followUp,
      abort,
    ]) {
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<NotFoundFailure>());
    }
    expect(recording.steered, isEmpty);
    expect(recording.followedUp, isEmpty);
    expect(recording.aborts, 0);
  });

  test('a per-turn token budget aborts the turn and answers Err', () async {
    final subject = PromptAgentUseCase(
      store: store,
      agent: agent(({
        required context,
        required config,
        required apiKey,
        required abortSignal,
      }) async* {
        yield MessageEnd(
          message: assistant(
            'Hello',
            id: 'm1',
            usage: const Usage(inputTokens: 10, outputTokens: 5),
          ),
        );
      }),
      maxTokenBudget: 10,
    );

    final result = await subject.call(
      PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0),
      context(),
    );

    expect(result.isErr, isTrue);
    expect(result.errorOrNull, isA<PolicyDeniedFailure>());
  });

  test('a per-turn USD budget aborts the turn and answers Err', () async {
    final subject = PromptAgentUseCase(
      store: store,
      agent: agent(({
        required context,
        required config,
        required apiKey,
        required abortSignal,
      }) async* {
        yield MessageEnd(
          message: assistant(
            'Hello',
            id: 'm1',
            usage: const Usage(inputTokens: 10, outputTokens: 0),
          ),
        );
      }),
      cost: const PiUsageCost(inputUsdPerToken: 0.01),
      maxUsdBudget: 0.05,
    );

    final result = await subject.call(
      PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0),
      context(),
    );

    expect(result.isErr, isTrue);
    expect(result.errorOrNull, isA<PolicyDeniedFailure>());
  });

  test('an elapsed deadline aborts the turn and answers Err', () async {
    final subject = PromptAgentUseCase(
      store: store,
      agent: agent(({
        required context,
        required config,
        required apiKey,
        required abortSignal,
      }) async* {
        yield MessageEnd(message: assistant('Hello', id: 'm1'));
      }),
    );

    final result = await subject.call(
      PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0),
      context(deadline: DateTime.now().subtract(const Duration(seconds: 1))),
    );

    expect(result.isErr, isTrue);
    expect(result.errorOrNull, isA<TimeoutFailure>());
  });

  test('prompting an already-running agent answers a conflict', () async {
    final started = Completer<void>();
    final gate = Completer<void>();
    final subject = PromptAgentUseCase(
      store: store,
      agent: agent(({
        required context,
        required config,
        required apiKey,
        required abortSignal,
      }) async* {
        started.complete();
        await gate.future;
        yield MessageEnd(message: assistant('done'));
      }),
    );

    final first = subject.call(
      PromptAgentIntent(prompt: 'one', sessionId: 's1', turnIndex: 0),
      context(),
    );
    await started.future;
    final second = await subject.call(
      PromptAgentIntent(prompt: 'two', sessionId: 's1', turnIndex: 0),
      context(),
    );

    expect(second.isErr, isTrue);
    expect(second.errorOrNull, isA<ConflictFailure>());

    gate.complete();
    final result = await first;
    expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
  });
}

/// Records the queue calls the use cases make, without running a turn.
final class RecordingAgent extends Agent {
  RecordingAgent()
    : super(
        model: const Model(
          provider: 'test-provider',
          modelId: 'test-model',
          contextWindow: 1000,
        ),
      );

  final List<AgentMessage> steered = <AgentMessage>[];
  final List<AgentMessage> followedUp = <AgentMessage>[];
  int aborts = 0;

  @override
  void steer(AgentMessage message) => steered.add(message);

  @override
  void followUp(AgentMessage message) => followedUp.add(message);

  @override
  void abort() => aborts++;
}
