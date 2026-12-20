@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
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
  PiProjectorCancel manualScheduler(Duration delay, void Function() onFrame) {
    frames.add(onFrame);
    return () => frames.remove(onFrame);
  }

  void runFrame() {
    final pending = List<void Function()>.of(frames);
    frames.clear();
    for (final frame in pending) {
      frame();
    }
  }

  PiEventPatchProjector projector({
    PiCostEstimator? costEstimator,
    String sessionId = 's1',
    void Function(String toolCallId)? onToolChanged,
  }) => PiEventPatchProjector(
    store: store,
    sessionId: sessionId,
    workingDirectory: '/work',
    modelId: 'test-model',
    providerId: 'test-provider',
    frameBudget: Duration.zero,
    scheduler: manualScheduler,
    costEstimator: costEstimator,
    onToolChanged: onToolChanged,
  );

  AgentSessionDocument document() =>
      store.read(AgentSessionDocument.descriptor, 's1')!;

  List<ToolExecutionRecord> tools() =>
      store.readAll(ToolExecutionRecord.descriptor);

  AssistantMessage assistant(
    List<dynamic> content, {
    Usage? usage,
    String? id,
  }) => AssistantMessage(id: id, content: content, usage: usage);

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

  test('the tool-changed hook reports every written tool call id', () {
    final changed = <String>[];
    final subject = projector(onToolChanged: changed.add);

    subject.project(
      ToolExecutionStart(toolCallId: 't1', toolName: 'lookup', args: {}),
    );
    runFrame();
    expect(changed, <String>['t1']);

    subject.project(
      ToolExecutionUpdate(
        toolCallId: 't1',
        toolName: 'lookup',
        args: {},
        partialResult: 'half',
      ),
    );
    runFrame();
    expect(changed, <String>['t1', 't1']);

    subject.project(
      ToolExecutionStart(toolCallId: 't2', toolName: 'boom', args: {}),
    );
    subject.project(
      ToolExecutionEnd(
        toolCallId: 't2',
        toolName: 'boom',
        args: {},
        result: 'done',
        isError: false,
      ),
    );
    expect(changed.toSet(), <String>{'t1', 't2'});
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
        message: assistant(
          [TextBlock('hi')],
          usage: Usage(inputTokens: 10, outputTokens: 5),
          id: 'msg-replay',
        ),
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

  test('tool executions are scoped to the projector session', () {
    final sessionA = projector(sessionId: 'sessA');
    final sessionB = projector(sessionId: 'sessB');

    sessionA.project(
      ToolExecutionStart(toolCallId: 'ta', toolName: 'a', args: {}),
    );
    sessionB.project(
      ToolExecutionStart(toolCallId: 'tb', toolName: 'b', args: {}),
    );
    runFrame();

    expect(sessionA.toolExecutions.value.map((r) => r.toolCallId), ['ta']);
    expect(sessionB.toolExecutions.value.map((r) => r.toolCallId), ['tb']);
    expect(tools().map((r) => r.toolCallId).toSet(), {'ta', 'tb'});
  });

  test('identical turn ends without a provider id are both committed', () {
    final subject = projector();
    final message = assistant([
      TextBlock('same'),
    ], usage: Usage(inputTokens: 10, outputTokens: 5));

    subject.project(TurnEnd(message: message, toolResults: []));
    subject.project(TurnEnd(message: message, toolResults: []));

    final doc = document();
    expect(doc.turnCount, 2);
    expect(doc.inputTokens, 20);
    expect(doc.outputTokens, 10);
  });

  test('a non-assistant turn end is always committed', () {
    final subject = projector();

    subject.project(TurnEnd(message: UserMessage.text('one'), toolResults: []));
    subject.project(TurnEnd(message: UserMessage.text('two'), toolResults: []));

    expect(document().turnCount, 2);
  });

  test('the committed-turn memory is a bounded rolling window', () {
    final subject = projector();
    for (var i = 0; i < 40; i++) {
      subject.project(
        TurnEnd(
          message: assistant([TextBlock('t$i')], id: 'id-$i'),
          toolResults: [],
        ),
      );
    }
    expect(document().turnCount, 40);

    // The oldest fingerprint fell out of the window and reads as new.
    subject.project(
      TurnEnd(
        message: assistant([TextBlock('t0')], id: 'id-0'),
        toolResults: [],
      ),
    );
    expect(document().turnCount, 41);

    // The newest is still remembered: its replay is ignored.
    subject.project(
      TurnEnd(
        message: assistant([TextBlock('t39')], id: 'id-39'),
        toolResults: [],
      ),
    );
    expect(document().turnCount, 41);
  });

  test('a replayed tool start never resets a completed record', () {
    final subject = projector();
    subject.project(
      ToolExecutionStart(toolCallId: 'tr', toolName: 'x', args: {}),
    );
    subject.project(
      ToolExecutionUpdate(
        toolCallId: 'tr',
        toolName: 'x',
        args: {},
        partialResult: 'half',
      ),
    );
    subject.project(
      ToolExecutionEnd(
        toolCallId: 'tr',
        toolName: 'x',
        args: {},
        result: 'final',
        isError: true,
      ),
    );
    expect(tools().single.output, 'final');

    subject.project(
      ToolExecutionStart(toolCallId: 'tr', toolName: 'x', args: {}),
    );
    runFrame();

    final record = tools().single;
    expect(record.output, 'final');
    expect(record.isError, isTrue);
  });

  test('dispose drops the pending frame instead of firing it later', () {
    final subject = projector();
    subject.project(MessageUpdate(message: assistant([TextBlock('never')])));
    expect(frames, hasLength(1));

    subject.dispose();

    expect(frames, isEmpty, reason: 'the scheduled frame is cancelled');
    subject.project(MessageUpdate(message: assistant([TextBlock('after')])));
    runFrame();
    expect(
      document().runPhase,
      isA<AgentRunPhaseStreaming>().having(
        (phase) => phase.streamingText,
        'streamingText',
        'never',
      ),
    );
  });

  test('seeding an existing session reconciles the constructor metadata', () {
    store.upsert(
      AgentSessionDocument.descriptor,
      AgentSessionDocument.fromTrusted(
        sessionId: 's1',
        workingDirectory: '/old',
        modelId: 'old-model',
        providerId: 'old-provider',
        runPhase: const AgentRunPhaseIdle(),
        turnCount: 3,
        inputTokens: 7,
        outputTokens: 2,
        cacheReadTokens: 1,
        totalCostUsd: 0.5,
        supervisorCrashCount: 0,
      ),
    );

    final subject = projector();

    final doc = document();
    expect(doc.modelId, 'test-model');
    expect(doc.providerId, 'test-provider');
    expect(doc.workingDirectory, '/work');
    expect(doc.turnCount, 3, reason: 'accumulated counters are preserved');
    expect(doc.inputTokens, 7);
    expect(subject.session.value!.modelId, 'test-model');
  });

  test('tool rows sort by turn index, then by tool call id', () {
    ToolExecutionRecord row(String id, int turn) =>
        ToolExecutionRecord.fromTrusted(
          sessionId: 's1',
          toolCallId: id,
          toolName: id,
          arguments: const <String, Object?>{},
          isError: false,
          turnIndex: turn,
        );
    // Inserted out of order: the same turn with two ids (the tie branch of the
    // comparator) plus a later turn (the by-turn branch).
    store.upsert(ToolExecutionRecord.descriptor, row('z', 1));
    store.upsert(ToolExecutionRecord.descriptor, row('a', 2));
    store.upsert(ToolExecutionRecord.descriptor, row('m', 1));

    final subject = projector();
    subject.project(
      ToolExecutionStart(
        toolCallId: 'b',
        toolName: 'lookup',
        args: const {'q': 'x'},
      ),
    );
    runFrame();

    expect(
      subject.toolExecutions.value
          .map((record) => '${record.turnIndex}/${record.toolCallId}')
          .toList(),
      ['1/b', '1/m', '1/z', '2/a'],
    );
  });
}
