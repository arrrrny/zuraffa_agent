// Factory + facade tests (FR-003, SC-001): open returns pi's own Conversation,
// config is validated, the lifecycle port is driven, and a failed open surfaces
// the pi error as-is (no wrapper outcome type).
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

void main() {
  group('AgentRuntimeFactory', () {
    test('open returns a pi Conversation built over in-memory ports', () async {
      final lifecycle = InMemoryAgentLifecyclePort();
      final factory = AgentRuntimeFactory(
        config: _config(),
        ports: _ports(lifecycle),
      );
      final conversation = await factory.open();
      expect(conversation, isA<Conversation>());
      expect(lifecycle.calls, ['opening', 'opened']);
    });

    test('the ZuraffaAgent facade opens the same pi Conversation', () async {
      final agent = ZuraffaAgent(config: _config(), ports: _ports());
      final conversation = await agent.open();
      expect(conversation, isA<Conversation>());
    });

    test('an empty modelProvider is rejected at construction', () {
      expect(
        () => AgentRuntimeFactory(
          config: _config(provider: ''),
          ports: _ports(),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('an empty modelId is rejected at construction', () {
      expect(
        () => AgentRuntimeFactory(
          config: _config(modelId: ''),
          ports: _ports(),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('a failed open surfaces the error and closes the lifecycle', () async {
      final lifecycle = InMemoryAgentLifecyclePort();
      final factory = AgentRuntimeFactory(
        config: _config(),
        ports: _ports(lifecycle),
        adapter: const _ThrowingAdapter(),
      );
      await expectLater(factory.open(), throwsA(isA<StateError>()));
      expect(lifecycle.calls, ['opening', 'closed']);
    });
  });
  group('market propagation', () {
    final market = ZfaMarketContext.fromTrusted(
      languageTag: 'tr',
      countryCode: 'TR',
      currencyCode: 'TRY',
      timeZoneId: 'Europe/Istanbul',
      isRtl: false,
    );

    test('the market survives the entity wire form', () {
      final config = _config().copyWith(market: market);
      final decoded = AgentRuntimeConfig.fromWire(config.toWire()).getOrThrow();
      expect(decoded.market, market);
      expect(decoded.market?.currencyCode, 'TRY');
    });

    test('the model descriptor survives the entity wire form', () {
      final config = _config().copyWith(
        baseUrl: 'https://api.subq.ai/v1',
        contextWindow: 4194304,
        supportsVision: true,
        supportsThinking: true,
        supportsTools: false,
      );
      final decoded = AgentRuntimeConfig.fromWire(config.toWire()).getOrThrow();
      expect(decoded.baseUrl, 'https://api.subq.ai/v1');
      expect(decoded.contextWindow, 4194304);
      expect(decoded.supportsVision, isTrue);
      expect(decoded.supportsThinking, isTrue);
      expect(decoded.supportsTools, isFalse);
    });

    test('the factory derives the turn context from the config', () {
      final factory = AgentRuntimeFactory(
        config: _config().copyWith(market: market),
        ports: _ports(),
      );
      expect(factory.market, market);
      final ctx = ZfaContext.root();
      expect(factory.contextFor(ctx).market, market);
      expect(factory.contextFor(ctx).textDirection, 'ltr');
    });
  });

  group('pi bridge export', () {
    test('the pi construction seam is exported from src/pi_bridge/', () {
      // Issue #236: the public surface exposes the seam homed under
      // lib/src/pi_bridge/; constructing through the exported type keeps the
      // export path honest at compile time.
      const PiRuntimeAdapter adapter = DefaultPiRuntimeAdapter();
      expect(adapter, isA<PiRuntimeAdapter>());
    });
  });
}

AgentRuntimeConfig _config({String? provider, String? modelId}) =>
    AgentRuntimeConfig.fromTrusted(
      modelProvider: provider ?? 'scripted',
      modelId: modelId ?? 'scripted-model',
      systemPrompt: 'You are a test.',
      toolNames: const [],
    );

AgentPortRegistry _ports([AgentLifecyclePort? lifecycle]) => AgentPortRegistry(
  credentials: InMemoryAgentCredentialPort(),
  storage: InMemoryAgentStoragePort(),
  egress: InMemoryAgentEgressPort(),
  telemetry: InMemoryAgentTelemetryPort(),
  artifacts: InMemoryAgentArtifactPort(),
  approvals: InMemoryAgentApprovalPort(),
  lifecycle: lifecycle ?? InMemoryAgentLifecyclePort(),
);

class _ThrowingAdapter implements PiRuntimeAdapter {
  const _ThrowingAdapter();

  @override
  Future<Conversation> open(
    AgentRuntimeConfig config,
    AgentPortRegistry ports,
    AgentExtensionHooks hooks,
  ) async => throw StateError('pi construction failed');
}
