/// REQ-06 — Turn, Approval, Resume & Stream Use Cases
/// (EXAMPLE_PLAN.md §4, `domain` part 4: 11 symbols).
library;

import 'dart:async';

import 'package:zuraffa_agent/testing.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'support.dart';

const req06Title = 'Turn, Approval, Resume & Stream Use Cases';

const _model = Model(provider: 'test', modelId: 'mock', contextWindow: 4096);

ZfaStore _store() => ZfaStore(
  registry: ZfaTypeRegistry([
    AgentSessionDocument.descriptor,
    AgentTurnRecord.descriptor,
    ToolExecutionRecord.descriptor,
  ]),
);

/// The decoded form of a `bash` call: its command string.
final class _Command implements ZorphyIntentBase {
  const _Command(this.command);

  final String command;
}

/// A `bash` tool gated behind `ToolApprovalAsk`, recording what ran.
class _GatedBash {
  final executed = <String>[];

  PiWireTool tool() => PiWireTool(
    name: 'bash',
    description: 'Run a shell command.',
    parameters: const {
      'type': 'object',
      'properties': {
        'command': {'type': 'string'},
      },
      'required': ['command'],
    },
    decode: (raw) =>
        BoundaryOk<ZorphyIntentBase>(_Command(raw['command']! as String)),
    execute: (decoded, arguments, ctx) async {
      final command = (decoded as _Command).command;
      executed.add(command);
      return Result<Object?, AppFailure>.ok('ran $command');
    },
    approval: ToolApprovalAsk.fromTrusted(toolNames: const ['bash']),
  );
}

Future<void> runReq06() async {
  await _turnUseCases();
  await _streamUseCase();
  await _approvalUseCases();
  await _resumeUseCases();
}

Future<void> _turnUseCases() async {
  final store = _store();
  try {
    final provider = MockPiProvider(
      turns: [
        MockTurn.thinkingThenText('Let me look', 'Hello from the mock'),
        MockTurn.text('Second answer'),
      ],
    );
    // pi's `turnLoop` adapts the mock's named-parameter LoopStreamFn (which
    // carries apiKey and abortSignal) onto Agent's positional `streamFn`.
    final agent = Agent(
      model: _model,
      streamFn: (context, config) =>
          turnLoop(context, config, streamFn: provider.call),
    );

    // Prompt runs the turn through pi and projects it into the store.
    final prompted =
        await PromptAgentUseCase(
          store: store,
          agent: agent,
          workingDirectory: '/work',
        ).call(
          PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0),
          ZfaContext.root(),
        );
    check(prompted.isOk, 'PromptAgentUseCase: ${prompted.errorOrNull}');
    final document = prompted.valueOrNull!;
    checkEquals(1, document.turnCount, 'one turn projected');
    checkEquals('/work', document.workingDirectory, 'working directory');
    checkEquals('mock', document.modelId, 'model id');
    check(document.runPhase is AgentRunPhaseIdle, 'idle after the turn');
    final request = provider.requests.single;
    checkEquals('hi', _userTexts(request).single, 'the prompt reached pi');
    checkEquals('mock', request.modelId, 'request model id');
    checkEquals(false, request.apiKeyProvided, 'no key was supplied');

    // Steer queues a mid-turn instruction; the next request carries it.
    final steered = await SteerAgentUseCase(store: store, agent: agent).call(
      SteerAgentIntent(sessionId: 's1', turnIndex: 0, instruction: 'focus'),
      ZfaContext.root(),
    );
    check(steered.isOk, 'SteerAgentUseCase: ${steered.errorOrNull}');
    check(identical(steered.valueOrNull, document), 'steer keeps the session');

    // Follow-up queues a message on pi for after the current turn. pi only
    // drains its follow-up queue under explicit continuation
    // (`shouldStopAfterTurn`), and a plain `Agent` stops after each turn, so
    // the queued message is observed on the agent itself.
    final followed = await FollowUpAgentUseCase(store: store, agent: agent)
        .call(
          FollowUpAgentIntent(
            sessionId: 's1',
            turnIndex: 0,
            prompt: 'and now?',
          ),
          ZfaContext.root(),
        );
    check(followed.isOk, 'FollowUpAgentUseCase: ${followed.errorOrNull}');
    check(agent.hasQueuedMessages(), 'the follow-up is queued on pi');

    // A second prompt drains the steer into the model's next request.
    final second =
        await PromptAgentUseCase(
          store: store,
          agent: agent,
          workingDirectory: '/work',
        ).call(
          PromptAgentIntent(prompt: 'continue', sessionId: 's1', turnIndex: 1),
          ZfaContext.root(),
        );
    check(second.isOk, 'second prompt: ${second.errorOrNull}');
    checkEquals(2, second.valueOrNull!.turnCount, 'two turns projected');
    final secondTexts = _userTexts(provider.requests[1]);
    check(
      secondTexts.any((text) => text.contains('focus')),
      'the steer instruction reached the model: $secondTexts',
    );

    // Abort is idempotent on an idle agent and keeps the document.
    final aborted = await AbortTurnUseCase(
      store: store,
      agent: agent,
    ).call(AbortTurnIntent(sessionId: 's1', turnIndex: 1), ZfaContext.root());
    check(aborted.isOk, 'AbortTurnUseCase: ${aborted.errorOrNull}');
    checkEquals(2, aborted.valueOrNull!.turnCount, 'abort keeps the turns');

    // An intent for an unknown session fails with a typed not-found.
    final missing = await AbortTurnUseCase(
      store: store,
      agent: agent,
    ).call(AbortTurnIntent(sessionId: 'nope', turnIndex: 0), ZfaContext.root());
    check(!missing.isOk, 'an unknown session is rejected');
    check(missing.errorOrNull is AppFailure, 'typed AppFailure');
  } finally {
    store.dispose();
  }
}

List<String> _userTexts(MockRequest request) => [
  for (final message in request.messages)
    if (message is UserMessage)
      for (final block in message.content)
        if (block is TextBlock) block.text,
];

Future<void> _streamUseCase() async {
  // Ordered events for one turn, closed when the turn ends.
  final agent = Agent(
    model: _model,
    loopStreamFn:
        ({
          required context,
          required config,
          required apiKey,
          required abortSignal,
        }) async* {
          yield MessageEnd(message: _assistant('first'));
          await Future<void>.delayed(Duration.zero);
          yield MessageEnd(message: _assistant('second'));
        },
  );
  final events = await StreamAgentEventsUseCase(agent: agent)
      .call(
        PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0),
        ZfaContext.root(),
      )
      .toList();
  checkEquals(2, events.whereType<MessageEnd>().length, 'two message ends');
  check(events.last is AgentEnd, 'the stream ends with AgentEnd');
  final starts = events.indexWhere((event) => event is AgentStart);
  final firstEnd = events.indexWhere((event) => event is MessageEnd);
  check(
    starts >= 0 && starts < firstEnd,
    'AgentStart precedes the first MessageEnd',
  );

  // A cancelled context closes the stream with exactly one typed error.
  final token = CancellationToken();
  final cancelAgent = Agent(
    model: _model,
    loopStreamFn:
        ({
          required context,
          required config,
          required apiKey,
          required abortSignal,
        }) async* {
          yield MessageEnd(message: _assistant('first'));
          await Future<void>.delayed(Duration.zero);
          yield MessageEnd(message: _assistant('second'));
        },
  );
  final errors = <Object>[];
  final done = Completer<void>();
  StreamAgentEventsUseCase(agent: cancelAgent)
      .call(
        PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0),
        ZfaContext.root(cancellation: token),
      )
      .listen(
        (event) => token.cancel('operator stop'),
        onError: errors.add,
        onDone: done.complete,
      );
  await done.future.timeout(const Duration(seconds: 5));
  checkEquals(1, errors.length, 'exactly one stream error on cancel');
  check(errors.single is CancelledFailure, 'the error is a CancelledFailure');
}

AssistantMessage _assistant(String text) => AssistantMessage(
  content: [TextBlock(text)],
  stopReason: StopReason.endTurn,
);

Future<void> _approvalUseCases() async {
  final bash = _GatedBash();
  final bridge = PiToolWireBridge(tools: [bash.tool()], sessionId: 's1');

  // Approve resolves a pending ask-user gate into execution.
  final pending = bridge.invoke(
    name: 'bash',
    toolCallId: 'call-1',
    arguments: const {'command': 'ls'},
    context: ZfaContext.root(),
  );
  await Future<void>.delayed(Duration.zero);
  checkEquals({'call-1'}, bridge.pendingApprovals, 'the gate is pending');
  final approved = await ApproveToolUseCase(bridge: bridge)
      .call(ApproveToolIntent(toolCallId: 'call-1'), ZfaContext.root());
  checkEquals(true, approved.valueOrNull, 'approve resolves the gate');
  final result = await pending;
  check(!result.details.isError, 'the approved call succeeded');
  check(result.details.approved == true, 'the details record approval');
  checkEquals(['ls'], bash.executed, 'the tool ran');

  // Reject resolves the gate without running the tool.
  final pendingReject = bridge.invoke(
    name: 'bash',
    toolCallId: 'call-2',
    arguments: const {'command': 'rm -rf /'},
    context: ZfaContext.root(),
  );
  await Future<void>.delayed(Duration.zero);
  final rejected = await RejectToolUseCase(bridge: bridge).call(
    RejectToolIntent(toolCallId: 'call-2', reason: 'destructive'),
    ZfaContext.root(),
  );
  checkEquals(true, rejected.valueOrNull, 'reject resolves the gate');
  final rejectedResult = await pendingReject;
  check(rejectedResult.details.isError, 'the rejected call errored');
  checkEquals(['ls'], bash.executed, 'a rejected call never runs');
  check(bridge.pendingApprovals.isEmpty, 'no gate is left pending');

  // An intent naming no pending gate resolves nothing.
  final noGate = await ApproveToolUseCase(bridge: bridge)
      .call(ApproveToolIntent(toolCallId: 'missing'), ZfaContext.root());
  checkEquals(false, noGate.valueOrNull, 'no pending gate, nothing resolved');
}

Future<void> _resumeUseCases() async {
  final conversation = await Conversation.create(
    InMemorySessionStorage(),
    model: _model,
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
    sessionId: 's1',
    workingDirectory: '/work',
    modelId: 'mock',
    providerId: 'test',
  );
  try {
    await conversation.session.appendMessage(UserMessage.text('q1'));
    final a1 = await conversation.session.appendMessage(_assistant('a1'));
    await conversation.session.appendMessage(UserMessage.text('q2'));
    final a2 = await conversation.session.appendMessage(_assistant('a2'));
    await sync.resume();

    // Plain resume follows the leaf.
    final resumed = await ResumeSessionUseCase(sync).call(
      ResumeSessionIntent(sessionId: 's1', leafEntryId: a1),
      ZfaContext.root(),
    );
    check(resumed.isOk, 'ResumeSessionUseCase: ${resumed.errorOrNull}');
    checkEquals(a1, resumed.valueOrNull!.activeLeafEntryId, 'resume leaf');
    checkEquals(1, resumed.valueOrNull!.turnCount, 'one turn on that branch');

    // Another session's id is a typed boundary violation, not a throw.
    final wrong = await ResumeSessionUseCase(sync).call(
      ResumeSessionIntent(sessionId: 'other', leafEntryId: a1),
      ZfaContext.root(),
    );
    check(!wrong.isOk, 'a foreign session id is rejected');
    check(wrong.errorOrNull is AppFailure, 'typed AppFailure for the mismatch');

    // Durable resume runs as a checkpointed task and lands a completed record.
    final storage = InMemoryTaskStorage();
    final runner = ZfaTaskRunner(storage: storage, ownerId: 'example');
    final durable = ResumeSessionDurableUseCase(runner, sync);
    final registry = ZfaTaskRegistry();
    registerResumeSessionDurableDurableTask(registry, durable);
    // Battle-test probe: registering the task name again is harmless.
    registerResumeSessionDurableDurableTask(registry, durable);

    final intent = ResumeSessionIntent(sessionId: 's1', leafEntryId: a2);
    final durableResult = await durable.call(intent, ZfaContext.root());
    check(durableResult.isOk, 'durable resume: ${durableResult.errorOrNull}');
    checkEquals(
      a2,
      durableResult.valueOrNull!.activeLeafEntryId,
      'the durable resume followed the leaf',
    );
    final taskId = durable.buildTask(intent).taskId;
    final record = await storage.loadTask(taskId);
    checkEquals(ZfaTaskStatus.completed, record?.status, 'task completed');
    check(
      (await storage.loadCheckpoints(taskId)).isNotEmpty,
      'the resume phase checkpointed',
    );
    // Structural identity: the same leaf is the same task, another is not.
    checkEquals(
      taskId,
      durable
          .buildTask(ResumeSessionIntent(sessionId: 's1', leafEntryId: a2))
          .taskId,
      'identity is structural',
    );
    check(
      durable
              .buildTask(ResumeSessionIntent(sessionId: 's1', leafEntryId: a1))
              .taskId !=
          taskId,
      'another leaf is another task',
    );
  } finally {
    store.dispose();
  }
}
