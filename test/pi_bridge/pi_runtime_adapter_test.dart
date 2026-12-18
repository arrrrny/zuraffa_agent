@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

import '../support/scripted_provider_server.dart';

/// Behaviour of the pi construction seam now homed under
/// `lib/src/pi_bridge/` (issue #236): it builds pi's own [Conversation] from
/// the wrapper's config and ports, installs the composed hooks, and absorbs
/// pi's construction details.
void main() {
  group('DefaultPiRuntimeAdapter', () {
    test('open builds pi\'s own Conversation over in-memory ports', () async {
      const adapter = DefaultPiRuntimeAdapter();
      final conversation = await adapter.open(
        _config(),
        _ports(),
        AgentExtensionHooks.none,
      );
      addTearDown(conversation.close);

      expect(conversation, isA<Conversation>());
      expect(conversation.agent.state.model.provider, 'scripted');
      expect(conversation.agent.state.model.modelId, 'scripted-model');
      expect(
        conversation.agent.state.model.contextWindow,
        DefaultPiRuntimeAdapter.defaultContextWindow,
      );
      expect(conversation.agent.state.systemPrompt, 'You are a test.');
    });

    test('the configured model descriptor reaches pi\'s Model', () async {
      const adapter = DefaultPiRuntimeAdapter();
      final conversation = await adapter.open(
        _config(
          baseUrl: 'http://127.0.0.1:9/v1',
          contextWindow: 4194304,
          supportsVision: true,
          supportsThinking: true,
          supportsTools: false,
        ),
        _ports(),
        AgentExtensionHooks.none,
      );
      addTearDown(conversation.close);

      final model = conversation.agent.state.model;
      expect(model.baseUrl, 'http://127.0.0.1:9/v1');
      expect(model.contextWindow, 4194304);
      expect(model.supportsVision, isTrue);
      expect(model.supportsThinking, isTrue);
      expect(model.supportsTools, isFalse);
    });

    test('an unset model descriptor keeps pi\'s defaults', () async {
      const adapter = DefaultPiRuntimeAdapter();
      final conversation = await adapter.open(
        _config(),
        _ports(),
        AgentExtensionHooks.none,
      );
      addTearDown(conversation.close);

      final model = conversation.agent.state.model;
      expect(model.baseUrl, isNull);
      expect(model.contextWindow, DefaultPiRuntimeAdapter.defaultContextWindow);
      expect(model.supportsVision, isFalse);
      expect(model.supportsThinking, isFalse);
      expect(model.supportsTools, isTrue);
    });

    test('a known thinkingLevel maps onto pi\'s enum', () async {
      const adapter = DefaultPiRuntimeAdapter();
      final conversation = await adapter.open(
        _config(thinkingLevel: 'low'),
        _ports(),
        AgentExtensionHooks.none,
      );
      addTearDown(conversation.close);

      expect(conversation.agent.state.thinkingLevel, ThinkingLevel.low);
    });

    test('an unknown thinkingLevel is rejected', () {
      const adapter = DefaultPiRuntimeAdapter();
      expect(
        () => adapter.open(
          _config(thinkingLevel: 'nope'),
          _ports(),
          AgentExtensionHooks.none,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('the retry wrapper is composed around pi\'s client', () {
      const retrying = DefaultPiRuntimeAdapter();
      expect(identical(retrying.loopStreamFn, streamLLM), isFalse);
      expect(retrying.backoffPolicy.retries, isTrue);
    });

    test('ProviderBackoffPolicy.none disables the wrapper', () {
      const disabled = DefaultPiRuntimeAdapter(
        backoffPolicy: ProviderBackoffPolicy.none,
      );
      expect(identical(disabled.loopStreamFn, streamLLM), isTrue);
    });

    test('a transient 429 is retried with the injected delay', () async {
      final server = await ScriptedProviderServer.start();
      addTearDown(server.close);
      final delays = <Duration>[];
      final adapter = DefaultPiRuntimeAdapter(
        backoffDelay: (delay) async => delays.add(delay),
      );
      final events = await adapter
          .loopStreamFn(
            context: AgentContext(
              systemPrompt: '',
              messages: <AgentMessage>[UserMessage.text('hi')],
            ),
            config: AgentLoopConfig(
              model: Model(
                provider: 'openai',
                modelId: 'scripted',
                contextWindow: 1000,
                baseUrl: server.baseUrl,
              ),
              convertToLlm: (messages) async => <Map<String, dynamic>>[
                for (final message in messages)
                  if (message is UserMessage)
                    <String, dynamic>{'role': 'user', 'content': 'hi'},
              ],
            ),
            apiKey: 'test-key',
            abortSignal: null,
          )
          .toList();
      await server.served.timeout(const Duration(seconds: 10));

      expect(server.statuses, <int>[429, 200]);
      expect(delays, <Duration>[const Duration(milliseconds: 500)]);
      expect(
        (events.whereType<MessageEnd>().single.message as AssistantMessage)
            .text,
        'hello from pi',
      );
    });
  });
}

AgentRuntimeConfig _config({
  String? thinkingLevel,
  String? baseUrl,
  int? contextWindow,
  bool? supportsVision,
  bool? supportsThinking,
  bool? supportsTools,
}) => AgentRuntimeConfig.fromTrusted(
  modelProvider: 'scripted',
  modelId: 'scripted-model',
  systemPrompt: 'You are a test.',
  toolNames: const [],
  thinkingLevel: thinkingLevel,
  baseUrl: baseUrl,
  contextWindow: contextWindow,
  supportsVision: supportsVision,
  supportsThinking: supportsThinking,
  supportsTools: supportsTools,
);

AgentPortRegistry _ports() => AgentPortRegistry(
  credentials: InMemoryAgentCredentialPort(),
  storage: InMemoryAgentStoragePort(),
  egress: InMemoryAgentEgressPort(),
  telemetry: InMemoryAgentTelemetryPort(),
  artifacts: InMemoryAgentArtifactPort(),
  approvals: InMemoryAgentApprovalPort(),
  lifecycle: InMemoryAgentLifecyclePort(),
);
