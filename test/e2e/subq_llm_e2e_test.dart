// Real-provider e2e: the pi loop against the live SUBQ endpoint.
//
// These are capability tests, not load tests: each one drives a single small
// turn through the real OpenAI-compatible wire and asserts what came back.
// They need SUBQ credentials (environment or ~/.kimi-code/config.toml) and run
// only in the integration lane: dart test -P integration test/e2e
@Tags(['integration'])
@Timeout(Duration(minutes: 3))
library;

import 'dart:async';

import 'package:pi/pi.dart';
import 'package:test/test.dart';

import 'support/subq_e2e.dart';

void main() {
  final config = resolveSubqE2eConfig();
  final skip = config == null
      ? 'SUBQ credentials are not available (SUBQ_API_KEY or '
            '~/.kimi-code/config.toml)'
      : null;

  group('pi loop against the real provider', () {
    test(
      'a text turn answers, with usage and an endTurn stop reason',
      () async {
        final agent = config!.newAgent();
        final turn = await runTurn(agent, 'Reply with exactly the word: PONG');

        expect(turn.finalText, contains('PONG'));
        expect(turn.stopReason, StopReason.endTurn);
        expect(turn.usage, isNotNull, reason: 'the provider reported no usage');
        expect(turn.usage!.inputTokens, greaterThan(0));
        expect(turn.usage!.outputTokens, greaterThan(0));
        expect(turn.agentEnd, isNotNull);
      },
      skip: skip,
    );

    test(
      'a turn streams incremental updates before the final message',
      () async {
        final agent = config!.newAgent();
        final turn = await runTurn(
          agent,
          'Count from one to ten in words, one per line.',
        );

        expect(turn.textUpdates, isNotEmpty);
        expect(turn.finalText.trim(), isNotEmpty);
        // Every update is a prefix extension of the one before it.
        for (var i = 1; i < turn.textUpdates.length; i++) {
          expect(
            turn.textUpdates[i].startsWith(turn.textUpdates[i - 1]),
            isTrue,
            reason:
                'update $i did not extend update ${i - 1}: '
                '${turn.textUpdates[i - 1]} -> ${turn.textUpdates[i]}',
          );
        }
      },
      skip: skip,
    );

    test('the system prompt is honored', () async {
      final agent = config!.newAgent(
        systemPrompt:
            'The secret word is BANANA. When asked for the secret word, '
            'answer with it and nothing else.',
      );
      final turn = await runTurn(agent, 'What is the secret word?');

      expect(turn.finalText.toUpperCase(), contains('BANANA'));
    }, skip: skip);

    test('a second turn sees the first turn', () async {
      final agent = config!.newAgent();
      await runTurn(agent, 'My name is Zora. Acknowledge with one word.');
      final second = await runTurn(agent, 'What is my name? One word.');

      expect(second.finalText.toLowerCase(), contains('zora'));
    }, skip: skip);

    test('a tool call executes and its result reaches the model', () async {
      final calls = <Map<String, dynamic>>[];
      final agent = config!.newAgent(
        tools: [
          e2eTool(
            'add',
            description: 'Add two integers and return the sum as text.',
            parameters: const {
              'type': 'object',
              'properties': {
                'a': {'type': 'integer'},
                'b': {'type': 'integer'},
              },
              'required': ['a', 'b'],
            },
            run: (args) async {
              calls.add(args);
              final a = args['a'] as int;
              final b = args['b'] as int;
              return '${a + b}';
            },
          ),
        ],
      );
      final turn = await runTurn(
        agent,
        'Use the add tool to compute 17 + 25. Then report the number.',
      );

      expect(turn.toolStarts, isNotEmpty, reason: 'the model never called add');
      expect(turn.toolStarts.first.toolName, 'add');
      expect(calls, isNotEmpty);
      expect(turn.toolEnds, isNotEmpty);
      expect(turn.toolEnds.first.isError, isFalse);
      expect(turn.hasToolResult, isTrue);
      expect(turn.finalText, contains('42'));
    }, skip: skip);

    test(
      'a throwing tool is reported as an error and the turn recovers',
      () async {
        final agent = config!.newAgent(
          tools: [
            e2eTool(
              'explode',
              description: 'Always fails. Call it when asked to test failure.',
              parameters: const <String, dynamic>{
                'type': 'object',
                'properties': <String, dynamic>{},
              },
              run: (args) async => throw StateError('boom from the tool'),
            ),
          ],
        );
        final turn = await runTurn(
          agent,
          'Call the explode tool once, then tell me it failed.',
        );

        expect(turn.toolStarts, isNotEmpty);
        expect(turn.toolEnds, isNotEmpty);
        expect(turn.toolEnds.first.isError, isTrue);
        expect(turn.finalText.trim(), isNotEmpty);
      },
      skip: skip,
    );

    test('an abort cancels a running turn without hanging', () async {
      final agent = config!.newAgent();
      final firstUpdate = Completer<void>();
      final unsubscribe = agent.subscribe((event) {
        if (event is MessageUpdate && !firstUpdate.isCompleted) {
          firstUpdate.complete();
        }
      });
      final run = agent.prompt(
        'Write a very long essay about the history of the ocean.',
      );
      await firstUpdate.future.timeout(const Duration(seconds: 90));
      agent.abort();
      await run.timeout(const Duration(seconds: 60));
      unsubscribe();

      expect(agent.isRunning, isFalse);
    }, skip: skip);

    test('an invalid API key surfaces a refused turn, not a hang', () async {
      final agent = config!.copyWith(apiKey: 'sk-invalid-e2e').newAgent();
      final turn = await runTurn(agent, 'Say hi.');

      expect(turn.stopReason, StopReason.refused);
      expect(turn.finalText, contains('LLM error'));
      expect(turn.agentEnd, isNotNull);
    }, skip: skip);

    test('an unknown model surfaces the provider error', () async {
      final agent = config!.copyWith(modelId: 'no-such-model-e2e').newAgent();
      final turn = await runTurn(agent, 'Say hi.');

      expect(turn.stopReason, StopReason.refused);
      expect(turn.finalText, contains('LLM error'));
    }, skip: skip);
  });

  group('pi loop transport failures', () {
    test('an unreachable endpoint surfaces a refused turn', () async {
      final agent = SubqE2eConfig(
        baseUrl: 'http://127.0.0.1:1/v1',
        apiKey: 'unused',
        modelId: 'unused',
        contextWindow: 4096,
      ).newAgent();
      final turn = await runTurn(agent, 'Say hi.');

      expect(turn.stopReason, StopReason.refused);
      expect(turn.finalText, contains('LLM error'));
    });
  });
}
