@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:pi/pi.dart';
import 'package:test/test.dart';
import 'package:zuraffa_browser_core/testing.dart';

/// 1:1 parity checks for the Dart port of TypeScript `pi` (issue #207).
///
/// The port ships as one `pi` package whose libraries mirror the upstream
/// split: `pi_ai` (providers, streaming events, usage), `pi_agent_core`
/// (`Agent`, steering/follow-up queues, tools), and `pi_coding_agent`
/// (tree-structured sessions, compaction, skills, the execution environment
/// behind the built-in read/write/edit/bash tools).
void main() {
  group('pi_ai', () {
    test('Model carries provider, model id, context window and endpoint', () {
      const model = Model(
        provider: 'openrouter',
        modelId: 'anthropic/claude-sonnet-4',
        contextWindow: 200000,
        baseUrl: 'https://openrouter.ai/api/v1',
        supportsVision: true,
        supportsThinking: true,
      );

      expect(model.provider, 'openrouter');
      expect(model.modelId, 'anthropic/claude-sonnet-4');
      expect(model.contextWindow, 200000);
      expect(model.baseUrl, 'https://openrouter.ai/api/v1');
      expect(model.supportsVision, isTrue);
      expect(model.supportsThinking, isTrue);
      expect(model.supportsTools, isTrue);
    });

    test('an OpenAI-compatible endpoint is selected by Model.baseUrl', () {
      // Every OpenAI-compatible provider (OpenAI, Mistral, OpenRouter, Gemini's
      // compat endpoint, custom servers) is one client keyed by baseUrl.
      const defaultEndpoint = Model(
        provider: 'openai',
        modelId: 'gpt-4o',
        contextWindow: 128000,
      );
      const customEndpoint = Model(
        provider: 'mistral',
        modelId: 'mistral-large-latest',
        contextWindow: 128000,
        baseUrl: 'https://api.mistral.ai/v1',
      );

      expect(defaultEndpoint.baseUrl, isNull);
      expect(customEndpoint.baseUrl, 'https://api.mistral.ai/v1');
      expect(customEndpoint.provider, isNot(defaultEndpoint.provider));
    });

    test('Usage accounts input, output and cache tokens', () {
      const usage = Usage(
        inputTokens: 120,
        outputTokens: 45,
        cacheCreationInputTokens: 20,
        cacheReadInputTokens: 80,
      );

      expect(usage.inputTokens, 120);
      expect(usage.outputTokens, 45);
      expect(usage.cacheCreationInputTokens, 20);
      expect(usage.cacheReadInputTokens, 80);
    });

    test(
      'the unified assistant stream carries text, thinking and tool deltas',
      () {
        final update = MessageUpdate(
          message: AssistantMessage(
            content: <dynamic>[
              const TextBlock('Hel'),
              const ThinkingBlock('planning'),
              const ToolCallBlock(
                id: 'call-1',
                name: 'read',
                arguments: <String, dynamic>{'path': 'a.txt'},
              ),
            ],
          ),
        );
        final streamed = update.message as AssistantMessage;

        expect(streamed.text, 'Hel');
        expect(
          streamed.content.whereType<ThinkingBlock>().single.text,
          'planning',
        );
        expect(streamed.toolCalls.single.name, 'read');
        expect(streamed.toolCalls.single.arguments['path'], 'a.txt');

        final end = MessageEnd(
          message: AssistantMessage(
            content: <dynamic>[const TextBlock('done')],
            stopReason: StopReason.endTurn,
            usage: const Usage(inputTokens: 10, outputTokens: 5),
          ),
        );
        final finalMessage = end.message as AssistantMessage;

        expect(finalMessage.stopReason, StopReason.endTurn);
        expect(finalMessage.usage!.inputTokens, 10);
        expect(finalMessage.usage!.outputTokens, 5);
      },
    );

    test('the SSE parser frames data payloads from a byte stream', () async {
      final bytes = utf8.encode(
        ': keep-alive\n'
        'event: message_start\n'
        'data: {"type":"message_start"}\n'
        '\n'
        'data: [DONE]\n'
        '\n',
      );

      final events = await parseSSE(Stream.value(bytes)).toList();

      expect(events, hasLength(2));
      expect(events.first['event'], 'message_start');
      expect(events.first['data'], '{"type":"message_start"}');
      expect(events.last['data'], '[DONE]');
    });
  });

  group('pi_agent_core', () {
    test('Agent exposes its state from the injected model and prompt', () {
      final agent = Agent(
        model: const Model(
          provider: 'scripted',
          modelId: 'scripted-model',
          contextWindow: 32000,
        ),
        systemPrompt: 'You are a parity test.',
        messages: <AgentMessage>[UserMessage.text('hello')],
      );

      expect(agent.state.model.provider, 'scripted');
      expect(agent.state.systemPrompt, 'You are a parity test.');
      expect(agent.state.messages, hasLength(1));
      expect(agent.state.messages.single, isA<UserMessage>());
      expect(agent.isRunning, isFalse);
    });

    test('steeringQueue and followUpQueue hold and drain queued turns', () {
      final agent = Agent(
        model: const Model(
          provider: 'scripted',
          modelId: 'scripted-model',
          contextWindow: 32000,
        ),
      );

      expect(agent.hasQueuedMessages(), isFalse);

      agent.steer(UserMessage.text('redirect'));
      expect(agent.hasQueuedMessages(), isTrue);

      agent.followUp(UserMessage.text('next turn'));
      expect(agent.hasQueuedMessages(), isTrue);

      agent.clearSteeringQueue();
      expect(agent.hasQueuedMessages(), isTrue);

      agent.clearFollowUpQueue();
      expect(agent.hasQueuedMessages(), isFalse);

      agent.steer(UserMessage.text('a'));
      agent.followUp(UserMessage.text('b'));
      agent.clearAllQueues();
      expect(agent.hasQueuedMessages(), isFalse);
    });

    test('AgentTool renders its API format and validates parameters', () {
      final tool = AgentTool<Map<String, dynamic>, String>(
        name: 'read',
        description: 'Read a file',
        parameters: const <String, dynamic>{
          'type': 'object',
          'properties': <String, dynamic>{
            'path': <String, dynamic>{'type': 'string'},
          },
          'required': <String>['path'],
        },
        execute: (callId, params, {onUpdate, isAborted}) async =>
            AgentToolResult<String>(
              content: <ContentBlock>[const TextBlock('contents')],
              details: 'ok',
            ),
      );

      expect(tool.toApiFormat(), <String, dynamic>{
        'type': 'function',
        'function': <String, dynamic>{
          'name': 'read',
          'description': 'Read a file',
          'parameters': tool.parameters,
        },
      });

      expect(validateParameters(tool.parameters, {'path': 'a.txt'}), isNull);
      expect(
        validateParameters(tool.parameters, <String, dynamic>{}),
        isNotEmpty,
      );
    });
  });

  group('pi_coding_agent', () {
    test('Session is a tree: append, branch and rebuild context', () async {
      final session = Session(InMemorySessionStorage());

      final firstId = await session.appendMessage(UserMessage.text('first'));
      final secondId = await session.appendMessage(UserMessage.text('second'));

      expect((await session.getBranch()).map((e) => e.id), [secondId, firstId]);

      await session.moveTo(firstId);
      expect((await session.getBranch()).map((e) => e.id), [firstId]);

      final context = await session.buildContext();
      expect(context.messages, hasLength(1));
      expect(
        (context.messages.single as UserMessage).content.single,
        isA<TextBlock>(),
      );
    });

    test('Session compaction keeps the summary and the kept tail', () async {
      final session = Session(InMemorySessionStorage());

      await session.appendMessage(UserMessage.text('old'));
      final keptId = await session.appendMessage(UserMessage.text('new'));
      await session.appendCompaction('summary of the old turn', keptId, 1000);

      final context = await session.buildContext();

      expect(context.messages.first, isA<CustomMessage>());
      expect(
        (context.messages.first as CustomMessage).display,
        'summary of the old turn',
      );
      expect(context.messages, hasLength(2));
    });

    test(
      'JsonlSessionStorage round-trips the session tree through disk',
      () async {
        final dir = await Directory.systemTemp.createTemp('pi-parity-207-');
        addTearDown(() => dir.delete(recursive: true));
        final path = '${dir.path}/session.jsonl';

        final writer = JsonlSessionStorage(path);
        await writer.init();
        final session = Session(writer);
        final id = await session.appendMessage(UserMessage.text('persisted'));

        final reader = JsonlSessionStorage(path);
        await reader.init();
        final entries = await reader.loadEntries();

        expect(entries, hasLength(1));
        expect(entries.single.id, id);
        expect((entries.single as MessageEntry).message, isA<UserMessage>());
      },
    );

    test(
      'loadSkills reads SKILL.md frontmatter and formats the prompt block',
      () async {
        final dir = await Directory.systemTemp.createTemp('pi-parity-207-');
        addTearDown(() => dir.delete(recursive: true));
        final skillDir = Directory('${dir.path}/demo')..createSync();
        File('${skillDir.path}/SKILL.md').writeAsStringSync(
          '---\n'
          'name: demo\n'
          'description: A demo skill\n'
          'invocation: demo <arg>\n'
          '---\n'
          'Do the demo.\n',
        );

        final skills = await loadSkills([dir.path]);

        expect(skills, hasLength(1));
        expect(skills.single.name, 'demo');
        expect(skills.single.description, 'A demo skill');
        expect(skills.single.invocation, 'demo <arg>');
        expect(
          formatSkillsForSystemPrompt(skills),
          contains('<name>demo</name>'),
        );
      },
    );

    test('ExecutionEnv backs read/write/edit/bash with real IO', () async {
      final dir = await Directory.systemTemp.createTemp('pi-parity-207-');
      addTearDown(() => dir.delete(recursive: true));
      final env = LocalExecutionEnv();
      final path = '${dir.path}/note.txt';

      await env.writeFile(path, 'hello parity');
      expect(await env.fileExists(path), isTrue);
      expect(await env.readFile(path), 'hello parity');

      final shell = await env.exec(
        '${Platform.isWindows ? 'type' : 'cat'} note.txt',
        workingDirectory: dir.path,
      );
      expect(shell.exitCode, 0);
      expect(shell.stdout.trim(), 'hello parity');

      final listing = await env.listDirectory(dir.path);
      expect(listing, contains(path));

      await env.removeFile(path);
      expect(await env.fileExists(path), isFalse);
    });
  });

  group('purity', () {
    test('the upstream pi port imports no Zuraffa or Zorphy package', () async {
      final libUri = await Isolate.resolvePackageUri(
        Uri.parse('package:pi/pi.dart'),
      );
      expect(libUri, isNotNull, reason: 'package:pi must resolve');
      var packageRoot = File.fromUri(libUri!).parent;
      while (!await File('${packageRoot.path}/pubspec.yaml').exists() &&
          packageRoot.parent.path != packageRoot.path) {
        packageRoot = packageRoot.parent;
      }
      final libDir = Directory('${packageRoot.path}/lib');

      final offenders = <String>[];
      await for (final entity in libDir.list(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = await entity.readAsString();
        for (final forbidden in const [
          'package:zuraffa',
          'package:zorphy',
          'package:zuraffa_agent',
        ]) {
          if (source.contains(forbidden)) {
            offenders.add('${entity.path}: $forbidden');
          }
        }
      }
      expect(offenders, isEmpty);

      final pubspec = await File('${packageRoot.path}/pubspec.yaml')
          .readAsString();
      expect(pubspec, isNot(contains('zuraffa')));
      expect(pubspec, isNot(contains('zorphy')));
    });
  });

  group('workspace wiring', () {
    test(
      'zuraffa_agent resolves pi, Zuraffa v8 and Zorphy v3 from hosted',
      () async {
        final selfUri = await Isolate.resolvePackageUri(
          Uri.parse('package:zuraffa_agent/zuraffa_agent.dart'),
        );
        expect(selfUri, isNotNull, reason: 'package:zuraffa_agent resolves');
        final pubspec = await File(
          '${File.fromUri(selfUri!).parent.parent.path}/pubspec.yaml',
        ).readAsString();

        expect(
          pubspec,
          contains(RegExp(r'^\s+pi:\s+\^0\.2\.0', multiLine: true)),
        );
        expect(
          pubspec,
          contains(RegExp(r'^\s+zuraffa:\s+\^8\.0\.0', multiLine: true)),
        );
        expect(
          pubspec,
          contains(RegExp(r'^\s+zorphy:\s+\^3\.', multiLine: true)),
        );
        expect(pubspec, isNot(contains('dependency_overrides:')));
      },
    );

    test('zuraffa_browser_core is wired and its testing driver is usable', () {
      // Importing package:zuraffa_browser_core/testing.dart does not resolve
      // unless the dev dependency is wired, and MockBrowserDriver is the
      // package's pure-Dart mock engine (no WebView, no platform channel).
      final driver = MockBrowserDriver();
      expect(driver.engineId, 'mock');
      expect(driver.profileId, 'mock-profile');
    });
  });
}
