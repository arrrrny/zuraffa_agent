@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:zuraffa/zuraffa.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// Behaviour of [PiEventPatchProjector] (issue #213, ZAG-005): pi's
/// [AgentEvent] stream is projected into the Zuraffa reactive domain
/// (`AgentSessionDocument` and `ToolExecutionRecord`) as minimal
/// `ZorphyPatch` deltas, coalesced per frame with `ZorphyPatch.compose`.
void main() {
  late ZfaStore store;
  late List<void Function()> frames;

  /// The manual scheduler: a frame is recorded, never run implicitly, so a
  /// test decides exactly when a coalesced burst reaches the store.
  void manualScheduler(Duration delay, void Function() onFrame) {
    frames.add(onFrame);
  }

  void runFrame() {
    final pending = List<void Function()>.of(frames);
    frames.clear();
    for (final frame in pending) {
      frame();
    }
  }

  PiEventPatchProjector projector({PiCostEstimator? costEstimator}) =>
      PiEventPatchProjector(
        store: store,
        sessionId: 's1',
        workingDirectory: '/work',
        modelId: 'test-model',
        providerId: 'test-provider',
        frameBudget: Duration.zero,
        scheduler: manualScheduler,
        costEstimator: costEstimator,
      );

  AgentSessionDocument document() =>
      store.read(AgentSessionDocument.descriptor, 's1')!;

  List<ToolExecutionRecord> tools() =>
      store.readAll(ToolExecutionRecord.descriptor);

  AssistantMessage assistant(List<dynamic> content, {Usage? usage}) =>
      AssistantMessage(content: content, usage: usage);

  setUp(() {
    frames = <void Function()>[];
    store = ZfaStore(
      registry: ZfaTypeRegistry([
        AgentSessionDocument.descriptor,
        ToolExecutionRecord.descriptor,
      ]),
    );
  });

  tearDown(() => store.dispose());

  test('seeds the session document and its signal', () {
    final subject = projector();

    final doc = document();
    expect(doc.sessionId, 's1');
    expect(doc.workingDirectory, '/work');
    expect(doc.modelId, 'test-model');
    expect(doc.providerId, 'test-provider');
    expect(doc.runPhase, isA<AgentRunPhaseIdle>());
    expect(doc.turnCount, 0);
    expect(subject.session.value, equals(doc));
    expect(subject.toolExecutions.value, isEmpty);
  });

  test(
    'message updates stream thinking and text, one store write per frame',
    () {
      final subject = projector();
      var notifications = 0;
      store.onChange(() => notifications++);

      subject.project(
        MessageStart(message: assistant([ThinkingBlock('plan')])),
      );
      subject.project(
        MessageUpdate(message: assistant([ThinkingBlock('plan more')])),
      );
      expect(document().runPhase, isA<AgentRunPhaseIdle>());
      runFrame();

      expect(
        document().runPhase,
        isA<AgentRunPhaseThinking>().having(
          (phase) => phase.streamingThought,
          'streamingThought',
          'plan more',
        ),
      );
      expect(notifications, 1);

      subject.project(
        MessageUpdate(
          message: assistant([ThinkingBlock('plan more'), TextBlock('Hel')]),
        ),
      );
      subject.project(
        MessageUpdate(
          message: assistant([ThinkingBlock('plan more'), TextBlock('Hello')]),
        ),
      );
      runFrame();

      expect(
        document().runPhase,
        isA<AgentRunPhaseStreaming>().having(
          (phase) => phase.streamingText,
          'streamingText',
          'Hello',
        ),
      );
      expect(notifications, 2, reason: 'one notification per coalesced frame');

      final phases = subject.session.value!.runPhase;
      expect(phases, isA<AgentRunPhaseStreaming>());
    },
  );

  test('a full turn projects its phases in event order', () {
    final subject = projector();

    subject.project(AgentStart());
    runFrame();
    expect(document().runPhase, isA<AgentRunPhaseThinking>());

    subject.project(TurnStart());
    subject.project(MessageStart(message: assistant([ThinkingBlock('hmm')])));
    runFrame();
    expect(document().runPhase, isA<AgentRunPhaseThinking>());

    subject.project(MessageUpdate(message: assistant([TextBlock('Hello')])));
    runFrame();
    expect(document().runPhase, isA<AgentRunPhaseStreaming>());

    subject.project(
      ToolExecutionStart(toolCallId: 't5', toolName: 'search', args: {}),
    );
    runFrame();
    expect(document().runPhase, isA<AgentRunPhaseExecutingTool>());

    subject.project(
      ToolExecutionEnd(
        toolCallId: 't5',
        toolName: 'search',
        args: {},
        result: 'r',
        isError: false,
      ),
    );
    expect(document().runPhase, isA<AgentRunPhaseThinking>());

    subject.project(
      TurnEnd(
        message: assistant([
          TextBlock('Hello'),
        ], usage: Usage(inputTokens: 3, outputTokens: 1)),
        toolResults: [],
      ),
    );
    expect(document().runPhase, isA<AgentRunPhaseIdle>());
    expect(document().turnCount, 1);
  });

  test('tool lifecycle upserts then patches the ToolExecutionRecord', () {
    final subject = projector();

    subject.project(
      ToolExecutionStart(
        toolCallId: 't1',
        toolName: 'lookup',
        args: {'q': 'dart'},
      ),
    );
    expect(tools(), isEmpty, reason: 'the start is coalesced, not written yet');
    runFrame();

    var record = tools().single;
    expect(record.sessionId, 's1');
    expect(record.toolCallId, 't1');
    expect(record.toolName, 'lookup');
    expect(record.arguments, {'q': 'dart'});
    expect(record.output, isNull);
    expect(record.isError, isFalse);
    expect(record.turnIndex, 1);
    expect(document().runPhase, isA<AgentRunPhaseExecutingTool>());

    subject.project(
      ToolExecutionUpdate(
        toolCallId: 't1',
        toolName: 'lookup',
        args: {'q': 'dart'},
        partialResult: {'progress': 0.5},
      ),
    );
    runFrame();
    record = tools().single;
    expect(record.output, contains('progress'));

    subject.project(
      ToolExecutionEnd(
        toolCallId: 't1',
        toolName: 'lookup',
        args: {'q': 'dart'},
        result: 'final answer',
        isError: false,
      ),
    );
    // No runFrame: a terminal event flushes itself.
    record = tools().single;
    expect(record.output, 'final answer');
    expect(record.isError, isFalse);
    expect(subject.toolExecutions.value.single.output, 'final answer');
  });

  test('a tool terminal event is never lost inside a coalesced burst', () {
    final subject = projector();

    subject.project(
      ToolExecutionStart(toolCallId: 't2', toolName: 'boom', args: {}),
    );
    subject.project(
      ToolExecutionUpdate(
        toolCallId: 't2',
        toolName: 'boom',
        args: {},
        partialResult: 'half',
      ),
    );
    subject.project(
      ToolExecutionEnd(
        toolCallId: 't2',
        toolName: 'boom',
        args: {},
        result: 'exploded',
        isError: true,
      ),
    );

    final record = tools().single;
    expect(record.output, 'exploded');
    expect(record.isError, isTrue);
  });

  test('turn_end commits token and cost totals', () {
    final subject = projector(
      costEstimator: (usage) => usage.outputTokens * 0.25,
    );

    subject.project(
      TurnEnd(
        message: assistant(
          [TextBlock('done')],
          usage: Usage(
            inputTokens: 100,
            outputTokens: 40,
            cacheReadInputTokens: 7,
          ),
        ),
        toolResults: [],
      ),
    );

    var doc = document();
    expect(doc.inputTokens, 100);
    expect(doc.outputTokens, 40);
    expect(doc.cacheReadTokens, 7);
    expect(doc.totalCostUsd, 10.0);
    expect(doc.turnCount, 1);
    expect(doc.runPhase, isA<AgentRunPhaseIdle>());

    subject.project(
      TurnEnd(
        message: assistant([
          TextBlock('again'),
        ], usage: Usage(inputTokens: 50, outputTokens: 10)),
        toolResults: [],
      ),
    );

    doc = document();
    expect(doc.inputTokens, 150);
    expect(doc.outputTokens, 50);
    expect(doc.totalCostUsd, 12.5);
    expect(doc.turnCount, 2);
  });

  test('a replayed event stream is deduplicated', () {
    final subject = projector();
    final events = <AgentEvent>[
      TurnStart(),
      MessageUpdate(message: assistant([TextBlock('hi')])),
      ToolExecutionStart(toolCallId: 't3', toolName: 'x', args: {}),
      ToolExecutionUpdate(
        toolCallId: 't3',
        toolName: 'x',
        args: {},
        partialResult: 'partial',
      ),
      ToolExecutionEnd(
        toolCallId: 't3',
        toolName: 'x',
        args: {},
        result: 'result',
        isError: false,
      ),
      TurnEnd(
        message: assistant([
          TextBlock('hi'),
        ], usage: Usage(inputTokens: 10, outputTokens: 5)),
        toolResults: [],
      ),
      AgentEnd(messages: []),
    ];

    for (final event in events) {
      subject.project(event);
    }
    runFrame();
    final first = document();
    final firstTool = tools().single;

    for (final event in events) {
      subject.project(event);
    }
    runFrame();
    final second = document();

    expect(second.turnCount, first.turnCount);
    expect(second.inputTokens, first.inputTokens);
    expect(second.outputTokens, first.outputTokens);
    expect(second.totalCostUsd, first.totalCostUsd);
    final secondTool = tools().single;
    expect(secondTool.output, firstTool.output);
    expect(secondTool.isError, firstTool.isError);
  });

  test('coalescing never merges two turns', () {
    final subject = projector();

    subject.project(MessageUpdate(message: assistant([TextBlock('turn1')])));
    subject.project(
      TurnEnd(
        message: assistant([
          TextBlock('turn1'),
        ], usage: Usage(inputTokens: 5, outputTokens: 2)),
        toolResults: [],
      ),
    );

    // The turn boundary settled the pending frame and committed the turn,
    // without any scheduled frame running.
    var doc = document();
    expect(doc.turnCount, 1);
    expect(doc.inputTokens, 5);
    expect(doc.outputTokens, 2);

    subject.project(MessageUpdate(message: assistant([TextBlock('turn2')])));
    runFrame();

    doc = document();
    expect(
      doc.runPhase,
      isA<AgentRunPhaseStreaming>()
          .having((phase) => phase.turnIndex, 'turnIndex', 2)
          .having((phase) => phase.streamingText, 'streamingText', 'turn2'),
    );
    expect(doc.turnCount, 1);
  });

  test('attach subscribes to the agent and detach unsubscribes', () async {
    final subject = projector();
    final agent = Agent(
      streamFn: (context, config) async* {
        yield ToolExecutionStart(
          toolCallId: 't4',
          toolName: 'scripted',
          args: {'a': 1},
        );
        yield ToolExecutionEnd(
          toolCallId: 't4',
          toolName: 'scripted',
          args: {'a': 1},
          result: 'ok',
          isError: false,
        );
      },
    );

    final detach = subject.attach(agent);
    await agent.prompt('go');
    expect(tools().single.output, 'ok');

    detach();
    frames.clear();
    await agent.prompt('again');
    expect(frames, isEmpty, reason: 'no projection after detach');
    expect(tools().single.output, 'ok');
  });
}
