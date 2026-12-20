/// Offline determinism tests for [MockPiProvider] and [MockScenarioPolicy].
library;

import 'dart:async';

import 'package:pi/pi.dart';
import 'package:test/test.dart';
import 'package:zuraffa_agent/testing.dart';

AgentLoopConfig _config({
  bool Function(ShouldStopAfterTurnContext)? shouldStopAfterTurn,
  Future<List<AgentMessage>> Function()? getSteeringMessages,
}) => AgentLoopConfig(
  model: const Model(
    provider: 'mock',
    modelId: 'mock-model',
    contextWindow: 4096,
  ),
  convertToLlm: (messages) async => <Map<String, dynamic>>[],
  shouldStopAfterTurn: shouldStopAfterTurn,
  getSteeringMessages: getSteeringMessages,
);

AgentContext _context({
  List<AgentMessage> messages = const <AgentMessage>[],
  List<AgentTool<dynamic, dynamic>>? tools,
}) => AgentContext(systemPrompt: 'test', messages: messages, tools: tools);

AgentTool<dynamic, dynamic> _tool(
  String name, {
  Map<String, dynamic>? Function(Map<String, dynamic>)? prepare,
  required Future<String> Function(Map<String, dynamic> params) run,
}) => AgentTool<dynamic, dynamic>(
  name: name,
  description: '$name test tool',
  parameters: const <String, dynamic>{'type': 'object'},
  prepareArguments: prepare,
  execute: (toolCallId, params, {onUpdate, isAborted}) async {
    final text = await run(params);
    return AgentToolResult<dynamic>(
      content: <ContentBlock>[TextBlock(text)],
      details: null,
    );
  },
);

/// Short stable description of one event, for replay comparisons.
String _describe(AgentEvent event) => switch (event) {
  MessageStart(:final message) => 'start(${_messageOf(message)})',
  MessageUpdate(:final message) => 'update(${_messageOf(message)})',
  MessageEnd(:final message) => 'end(${_messageOf(message)})',
  TurnStart() => 'turn-start',
  TurnEnd(:final message, :final toolResults) =>
    'turn-end(${_messageOf(message)}, tools: ${toolResults.length})',
  ToolExecutionStart(:final toolName) => 'tool-start($toolName)',
  ToolExecutionEnd(:final toolName, :final isError) =>
    'tool-end($toolName, error: $isError)',
  AgentStart() => 'agent-start',
  AgentEnd(:final messages) => 'agent-end(${messages.length})',
  _ => event.runtimeType.toString(),
};

String _messageOf(AgentMessage message) {
  if (message is AssistantMessage) {
    final blocks = message.content
        .map((block) {
          if (block is TextBlock) return 'text:${block.text}';
          if (block is ThinkingBlock) return 'thinking:${block.text}';
          if (block is ToolCallBlock) {
            return 'tool:${block.name}(${block.arguments})';
          }
          return block.runtimeType.toString();
        })
        .join('|');
    return 'assistant[$blocks]${message.stopReason == null ? '' : ' ${message.stopReason!.name}'}';
  }
  if (message is ToolResultMessage) {
    return 'tool-result(${message.toolName}, error: ${message.isError})';
  }
  if (message is UserMessage) return 'user(${message.content.length})';
  return message.runtimeType.toString();
}

List<AssistantMessage> _committed(List<AgentEvent> events) =>
    <AssistantMessage>[
      for (final event in events)
        if (event is MessageEnd && event.message is AssistantMessage)
          event.message as AssistantMessage,
    ];

void main() {
  group('MockPiProvider nominal', () {
    test('streams thinking, text deltas, a tool call and usage', () async {
      final provider = MockPiProvider(
        turns: <MockTurn>[
          MockTurn(
            chunks: const <MockChunk>[
              MockThinking('plan'),
              MockText('Hel'),
              MockText('lo'),
              MockToolCall(name: 'echo', arguments: <String, dynamic>{'v': 1}),
            ],
            usage: const Usage(inputTokens: 10, outputTokens: 5),
          ),
        ],
      );

      final events = await provider
          .call(
            context: _context(),
            config: _config(),
            apiKey: 'test-key',
            abortSignal: null,
          )
          .toList();

      expect(events.first, isA<MessageStart>());
      expect(events.whereType<MessageUpdate>(), hasLength(4));
      final end = events.last as MessageEnd;
      final message = end.message as AssistantMessage;
      expect(message.text, 'Hello');
      expect(message.content.whereType<ThinkingBlock>().single.text, 'plan');
      expect(message.toolCalls.single.name, 'echo');
      expect(message.toolCalls.single.arguments, <String, dynamic>{'v': 1});
      expect(message.stopReason, StopReason.toolUse);
      expect(message.usage!.inputTokens, 10);
      expect(message.usage!.outputTokens, 5);
      expect(provider.totalUsage.inputTokens, 10);
      expect(provider.totalUsage.outputTokens, 5);
      expect(provider.requests.single.apiKeyProvided, isTrue);
      expect(provider.requests.single.modelId, 'mock-model');
    });

    test('drives a multi-turn tool-calling loop offline', () async {
      final provider = MockPiProvider(
        turns: <MockTurn>[
          MockTurn.toolCall(
            name: 'add',
            arguments: const <String, dynamic>{'a': 1, 'b': 2},
          ),
          MockTurn.text('done'),
        ],
      );
      final add = _tool(
        'add',
        run: (params) async => '${(params['a'] as int) + (params['b'] as int)}',
      );

      final events = await turnLoop(
        _context(tools: <AgentTool<dynamic, dynamic>>[add]),
        _config(),
        streamFn: provider.call,
      ).toList();

      expect(provider.callCount, 2);
      final toolEnd = events.whereType<ToolExecutionEnd>().single;
      expect(
        (toolEnd.result as AgentToolResult<dynamic>).content
            .whereType<TextBlock>()
            .single
            .text,
        '3',
      );
      final turnEnds = events.whereType<TurnEnd>().toList();
      expect(turnEnds, hasLength(2));
      expect(
        turnEnds.first.toolResults.single.content
            .whereType<TextBlock>()
            .map((b) => b.text)
            .join(),
        contains('3'),
      );
      expect((turnEnds.last.message as AssistantMessage).text, 'done');
      expect(provider.requests.last.toolNames, <String>['add']);
      expect(provider.requests.last.messages, isNotEmpty);
    });
  });

  group('MockScenarioPolicy', () {
    test('nominal is the default policy', () {
      final provider = MockPiProvider(turns: const <MockTurn>[]);
      expect(provider.policy, isA<NominalScenario>());
      expect(provider.policy, const NominalScenario());
    });

    test('failing answers like a provider error and stops', () async {
      final provider = MockPiProvider(
        policy: const FailingScenario.fromTrusted(message: 'gateway down'),
        turns: <MockTurn>[MockTurn.text('never served')],
      );

      final events = await turnLoop(
        _context(),
        _config(),
        streamFn: provider.call,
      ).toList();

      final end = events.whereType<MessageEnd>().single;
      final message = end.message as AssistantMessage;
      expect(message.stopReason, StopReason.refused);
      expect(message.text, 'LLM error: gateway down');
      expect(events.whereType<MessageUpdate>(), isEmpty);
      expect(provider.requests, hasLength(1));
    });

    test(
      'corruptBoundary rewrites tool-call arguments at the boundary',
      () async {
        final provider = MockPiProvider(
          policy: const CorruptBoundaryScenario.fromTrusted(
            reason: 'schema mismatch',
          ),
          turns: <MockTurn>[
            MockTurn.toolCall(
              name: 'strict',
              arguments: const <String, dynamic>{'a': 1},
            ),
          ],
        );
        final strict = _tool(
          'strict',
          prepare: (args) {
            if (args.containsKey('__corrupt_boundary__')) {
              // `raw` is the encoded payload on every corrupt path.
              expect(args['raw'], isA<String>());
              throw FormatException(
                'invalid arguments: ${args['__corrupt_boundary__']}',
              );
            }
            return args;
          },
          run: (params) async => 'ok',
        );

        final events = await turnLoop(
          _context(tools: <AgentTool<dynamic, dynamic>>[strict]),
          _config(),
          streamFn: provider.call,
        ).toList();

        final firstTurn = events.whereType<TurnEnd>().first;
        final result = firstTurn.toolResults.single;
        expect(result.isError, isTrue);
        expect(
          result.content.whereType<TextBlock>().map((b) => b.text).join(),
          contains('schema mismatch'),
        );
        // The loop survives the corrupt boundary and asks for another turn.
        expect(provider.callCount, 2);
      },
    );

    test(
      'corrupt tool-call chunk keeps the raw payload for assertions',
      () async {
        final provider = MockPiProvider(
          turns: <MockTurn>[
            MockTurn(
              chunks: const <MockChunk>[
                MockCorruptToolCall(
                  name: 'parse',
                  rawArguments: '{"a": ',
                  reason: 'unterminated json',
                ),
              ],
            ),
          ],
        );

        final events = await provider
            .call(
              context: _context(),
              config: _config(),
              apiKey: '',
              abortSignal: null,
            )
            .toList();
        final call = (events.last as MessageEnd).message as AssistantMessage;
        expect(
          call.toolCalls.single.arguments['__corrupt_boundary__'],
          'unterminated json',
        );
        expect(call.toolCalls.single.arguments['raw'], '{"a": ');
        expect(
          jsonEncode(call.toolCalls.single.arguments),
          contains('unterminated json'),
        );
      },
    );
  });

  group('timeout and cancellation', () {
    test('a gated turn can time out without hanging the harness', () async {
      final gate = Completer<void>();
      final provider = MockPiProvider(
        turns: <MockTurn>[MockTurn.gated(gate: gate)],
      );

      final timed = provider
          .call(
            context: _context(),
            config: _config(),
            apiKey: '',
            abortSignal: null,
          )
          .timeout(const Duration(milliseconds: 20))
          .toList();
      // Release the generator on a LATER timer deadline than the timeout.
      // Timers fire in deadline order even when the host stalls, so the
      // timeout is always observed first and the cancelled subscription can
      // then finish draining; a plain delay before completing the gate races
      // wall-clock scheduling instead.
      final release = Timer(const Duration(milliseconds: 200), gate.complete);
      await expectLater(timed, throwsA(isA<TimeoutException>()));
      release.cancel();
      expect(provider.callCount, 1);
    });

    test('completing the gate lets the same turn finish', () async {
      final gate = Completer<void>();
      final provider = MockPiProvider(
        turns: <MockTurn>[MockTurn.gated(gate: gate)],
      );

      final future = provider
          .call(
            context: _context(),
            config: _config(),
            apiKey: '',
            abortSignal: null,
          )
          .toList();
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      final events = await future;
      expect(events.whereType<MessageEnd>().single, isNotNull);
    });

    test('a plain turn streams while the abort signal is live', () async {
      // pi's Agent always passes a live abort completer: a turn with no gate
      // must stream instead of waiting for an abort that never comes.
      final abort = Completer<void>();
      final provider = MockPiProvider(turns: <MockTurn>[MockTurn.text('ok')]);

      final events = await turnLoop(
        _context(),
        _config(),
        streamFn: provider.call,
        abortSignal: abort,
      ).toList();

      final message = events.whereType<MessageEnd>().single.message;
      expect((message as AssistantMessage).text, 'ok');
    });

    test('an abort signal cancels a gated turn without an end event', () async {
      final abort = Completer<void>();
      final provider = MockPiProvider(turns: <MockTurn>[MockTurn.gated()]);
      final events = <AgentEvent>[];
      final done = Completer<void>();
      provider
          .call(
            context: _context(),
            config: _config(),
            apiKey: '',
            abortSignal: abort,
          )
          .listen(events.add, onDone: done.complete);
      await Future<void>.delayed(Duration.zero);
      abort.complete();
      await done.future;

      expect(events.whereType<MessageEnd>(), isEmpty);
      expect(events.whereType<MessageUpdate>(), isEmpty);
    });
  });

  group('crash and recovery', () {
    test('crashBeforeCommit leaves the turn uncommitted', () async {
      final provider = MockPiProvider(
        policy: const CrashAfterScenario.fromTrusted(
          turns: 1,
          afterCommit: false,
        ),
        turns: <MockTurn>[MockTurn.text('first'), MockTurn.text('second')],
      );

      final events = await turnLoop(
        _context(),
        _config(
          shouldStopAfterTurn: (_) => false,
          getSteeringMessages: () async => <AgentMessage>[
            UserMessage.text('continue'),
          ],
        ),
        streamFn: provider.call,
      ).toList();
      // pi's loop swallows a stream error; the observable contract is that
      // the crashing turn never committed its assistant message.
      expect(_committed(events).map((m) => m.text), <String>['first']);
      expect(provider.callCount, 2);
    });

    test('crashAfterCommit commits the crashing turn', () async {
      final provider = MockPiProvider(
        policy: const CrashAfterScenario.fromTrusted(
          turns: 1,
          afterCommit: true,
        ),
        turns: <MockTurn>[MockTurn.text('first'), MockTurn.text('second')],
      );

      final events = await turnLoop(
        _context(),
        _config(
          shouldStopAfterTurn: (_) => false,
          getSteeringMessages: () async => <AgentMessage>[
            UserMessage.text('continue'),
          ],
        ),
        streamFn: provider.call,
      ).toList();
      expect(_committed(events).map((m) => m.text), <String>[
        'first',
        'second',
      ]);
    });

    test('a direct consumer sees the crash as a stream error', () async {
      final provider = MockPiProvider(
        policy: const CrashAfterScenario.fromTrusted(
          turns: 0,
          afterCommit: false,
        ),
        turns: <MockTurn>[MockTurn.text('boom')],
      );
      await expectLater(
        provider
            .call(
              context: _context(),
              config: _config(),
              apiKey: '',
              abortSignal: null,
            )
            .toList(),
        throwsA(isA<MockPiCrash>()),
      );
    });

    test('aborted calls do not advance the crash threshold', () async {
      final abort = Completer<void>();
      final provider = MockPiProvider(
        policy: const CrashAfterScenario.fromTrusted(
          turns: 1,
          afterCommit: false,
        ),
        turns: <MockTurn>[
          MockTurn.gated(gate: Completer<void>()),
          MockTurn.text('ok'),
        ],
      );

      final aborted = <AgentEvent>[];
      final done = Completer<void>();
      provider
          .call(
            context: _context(),
            config: _config(),
            apiKey: '',
            abortSignal: abort,
          )
          .listen(aborted.add, onDone: done.complete);
      await Future<void>.delayed(Duration.zero);
      abort.complete();
      await done.future;
      expect(aborted.whereType<MessageEnd>(), isEmpty);

      // Zero turns committed so far: the next call must not crash.
      final events = await provider
          .call(
            context: _context(),
            config: _config(),
            apiKey: '',
            abortSignal: null,
          )
          .toList();
      final message = events.whereType<MessageEnd>().single.message;
      expect((message as AssistantMessage).text, 'ok');
    });

    test('a crashed run resumes from its committed messages', () async {
      final crashing = MockPiProvider(
        policy: const CrashAfterScenario.fromTrusted(
          turns: 1,
          afterCommit: true,
        ),
        turns: <MockTurn>[MockTurn.text('first'), MockTurn.text('second')],
      );
      final events = await turnLoop(
        _context(),
        _config(
          shouldStopAfterTurn: (_) => false,
          getSteeringMessages: () async => <AgentMessage>[
            UserMessage.text('continue'),
          ],
        ),
        streamFn: crashing.call,
      ).toList();
      final committed = _committed(events);
      expect(committed, hasLength(2));

      final recovery = MockPiProvider(
        turns: <MockTurn>[MockTurn.text('recovered')],
      );
      final recoveryEvents = await turnLoop(
        _context(messages: <AgentMessage>[...committed]),
        _config(),
        streamFn: recovery.call,
      ).toList();

      expect(
        (recoveryEvents.whereType<TurnEnd>().last.message as AssistantMessage)
            .text,
        'recovered',
      );
      expect(recovery.requests.single.messages, hasLength(committed.length));
    });
  });

  group('cost and replay', () {
    test('usage aggregates across turns', () async {
      final provider = MockPiProvider(
        turns: <MockTurn>[
          MockTurn.text(
            'a',
            usage: const Usage(inputTokens: 10, outputTokens: 5),
          ),
          MockTurn.text(
            'b',
            usage: const Usage(inputTokens: 3, outputTokens: 2),
          ),
        ],
      );
      for (var i = 0; i < 2; i++) {
        await provider
            .call(
              context: _context(),
              config: _config(),
              apiKey: '',
              abortSignal: null,
            )
            .drain<void>();
      }
      expect(provider.totalUsage.inputTokens, 13);
      expect(provider.totalUsage.outputTokens, 7);
    });

    test('the same script replays to the same event sequence', () async {
      final provider = MockPiProvider(
        turns: <MockTurn>[
          MockTurn.thinkingThenText('think', 'answer'),
          MockTurn.toolCall(
            name: 'echo',
            arguments: const <String, dynamic>{'k': 'v'},
          ),
        ],
      );

      Future<List<String>> run() async {
        final events = <AgentEvent>[];
        for (var i = 0; i < 2; i++) {
          events.addAll(
            await provider
                .call(
                  context: _context(),
                  config: _config(),
                  apiKey: '',
                  abortSignal: null,
                )
                .toList(),
          );
        }
        return events.map(_describe).toList();
      }

      final first = await run();
      provider.reset();
      final second = await run();
      expect(second, first);
      expect(first.length, greaterThan(4));
    });
  });

  group('MockPiProvider surface', () {
    test('exposes its pi callback shapes and remaining script', () async {
      final provider = MockPiProvider(turns: <MockTurn>[MockTurn.text('hi')]);

      expect(provider.remainingTurns, 1);
      expect(provider.loopStreamFn, isNotNull);

      final events = await provider.streamFn(_context(), _config()).toList();

      expect(events, isNotEmpty);
      expect(provider.remainingTurns, 0);
      expect(provider.requests.single.apiKeyProvided, isFalse);
      expect(const MockPiCrash('boom').toString(), 'MockPiCrash: boom');
    });
  });
}
