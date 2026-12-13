@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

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
  });
}

AgentRuntimeConfig _config({String? thinkingLevel}) =>
    AgentRuntimeConfig.fromTrusted(
      modelProvider: 'scripted',
      modelId: 'scripted-model',
      systemPrompt: 'You are a test.',
      toolNames: const [],
      thinkingLevel: thinkingLevel,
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
