// PiToolRegistry tests (issue #312).
//
// `AgentRuntimeConfig.toolNames` used to be inert: nothing validated it and
// nothing installed the named tools into pi. The registry is the catalog those
// names resolve against, and the adapter installs the resolved tools into
// pi's Conversation. These tests pin the contract:
//
//  * an unknown name fails loudly (UnknownPiToolException with the catalog);
//  * a configured tool reaches pi's tool list exactly once;
//  * the model can actually call a configured tool, and its result returns to
//    the model on the next turn.
@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_agent/testing.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart'
    show AppFailure, Result, ZfaContext;

/// A stand-in for a generated `@ZorphyIntent` leaf.
final class _EchoIntent implements ZorphyIntentBase {
  const _EchoIntent(this.text);

  final String text;
}

/// The descriptor a generated intent would carry.
final class _EchoDescriptor implements ZorphyIntentDescriptor<_EchoIntent> {
  const _EchoDescriptor();

  @override
  String get intentName => 'EchoIntent';

  @override
  bool get replaySafe => true;

  @override
  String get discriminator => 'kind';

  @override
  ZorphyBoundaryResult<_EchoIntent> fromWire(Map<String, Object?> raw) {
    final text = raw['text'];
    if (text is! String || text.isEmpty) {
      return BoundaryErr<_EchoIntent>(
        targetType: 'EchoIntent',
        violations: [
          FieldViolation(
            path: '/text',
            expected: 'non-empty String',
            actual: '$text',
          ),
        ],
      );
    }
    return BoundaryOk(_EchoIntent(text));
  }

  @override
  ZorphyBoundaryResult<_EchoIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) => fromWire(raw);
}

/// One echo tool; [executed] records every call's text.
PiWireTool _echoTool(
  List<String> executed, {
  ToolApprovalPolicy approval = const ToolApprovalAuto(),
}) => PiWireTool.useCase<_EchoIntent>(
  name: 'echo',
  description: 'Echo text back.',
  parameters: const {
    'type': 'object',
    'properties': {
      'text': {'type': 'string'},
    },
    'required': ['text'],
  },
  intent: const _EchoDescriptor(),
  approval: approval,
  execute: (intent, ctx) async {
    executed.add(intent.text);
    return Result<Object?, AppFailure>.ok('echoed: ${intent.text}');
  },
);

/// A same-shaped second tool, so "exactly the configured ones" is meaningful.
PiWireTool _otherTool() => PiWireTool(
  name: 'other',
  description: 'Does nothing.',
  parameters: const {'type': 'object'},
  decode: (raw) => const BoundaryOk(_EchoIntent('other')),
  execute: (decoded, arguments, ctx) async =>
      Result<Object?, AppFailure>.ok('other'),
);

AgentRuntimeConfig _config({List<String> toolNames = const []}) =>
    AgentRuntimeConfig.fromTrusted(
      modelProvider: 'scripted',
      modelId: 'scripted-model',
      systemPrompt: 'You are a test.',
      toolNames: toolNames,
    );

AgentPortRegistry _ports({
  AgentStoragePort? storage,
  AgentApprovalPort? approvals,
}) => AgentPortRegistry(
  credentials: InMemoryAgentCredentialPort(),
  storage: storage ?? InMemoryAgentStoragePort(),
  egress: InMemoryAgentEgressPort(),
  telemetry: InMemoryAgentTelemetryPort(),
  artifacts: InMemoryAgentArtifactPort(),
  approvals: approvals ?? InMemoryAgentApprovalPort(),
  lifecycle: InMemoryAgentLifecyclePort(),
);

/// An [AgentStoragePort] that records how often it was opened, so a test can
/// assert a failing resolve never touched storage.
final class _RecordingStoragePort implements AgentStoragePort {
  final InMemoryAgentStoragePort _inner = InMemoryAgentStoragePort();
  int openCount = 0;

  @override
  Future<SessionStorage> open() {
    openCount++;
    return _inner.open();
  }

  @override
  Future<void> close() => _inner.close();
}

void main() {
  group('PiToolRegistry', () {
    test('names and contains expose the catalog', () {
      final registry = PiToolRegistry([_echoTool([]), _otherTool()]);

      expect(registry.names, ['echo', 'other']);
      expect(registry.contains('echo'), isTrue);
      expect(registry.contains('search'), isFalse);
    });

    test('resolve keeps configuration order and drops duplicates', () {
      final registry = PiToolRegistry([_echoTool([]), _otherTool()]);

      expect(
        registry.resolve(['other', 'echo', 'other']).map((tool) => tool.name),
        ['other', 'echo'],
      );
    });

    test('an unknown name fails loudly with the whole catalog named', () {
      final registry = PiToolRegistry([_echoTool([])]);

      expect(
        () => registry.resolve(['search', 'echo', 'search', 'deploy']),
        throwsA(
          isA<UnknownPiToolException>()
              .having((error) => error.unknown, 'unknown', ['search', 'deploy'])
              .having((error) => error.known, 'known', ['echo'])
              .having(
                (error) => error.toString(),
                'toString',
                allOf(contains('search'), contains('deploy'), contains('echo')),
              ),
        ),
      );
    });

    test('a duplicate tool name is rejected at construction', () {
      expect(
        () => PiToolRegistry([_echoTool([]), _echoTool([])]),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('the empty registry resolves nothing and knows nothing', () {
      expect(PiToolRegistry.empty.names, isEmpty);
      expect(PiToolRegistry.empty.resolve(const []), isEmpty);
      expect(
        () => PiToolRegistry.empty.resolve(['echo']),
        throwsA(
          isA<UnknownPiToolException>().having(
            (error) => error.known,
            'known',
            isEmpty,
          ),
        ),
      );
    });
  });

  group('DefaultPiRuntimeAdapter tool installation', () {
    test('installs exactly the configured tools into pi', () async {
      final adapter = DefaultPiRuntimeAdapter(
        toolRegistry: PiToolRegistry([_echoTool([]), _otherTool()]),
      );
      final conversation = await adapter.open(
        _config(toolNames: ['echo']),
        _ports(),
        AgentExtensionHooks.none,
      );
      addTearDown(conversation.close);

      expect(
        conversation.agent.state.tools.map(
          (tool) => (tool as AgentTool<dynamic, dynamic>).name,
        ),
        ['echo'],
      );
    });

    test('no configured tools means no pi tools', () async {
      const adapter = DefaultPiRuntimeAdapter();
      final conversation = await adapter.open(
        _config(),
        _ports(),
        AgentExtensionHooks.none,
      );
      addTearDown(conversation.close);

      expect(conversation.agent.state.tools, isEmpty);
    });

    test('an unknown configured tool fails the open loudly', () async {
      const adapter = DefaultPiRuntimeAdapter();
      final storage = _RecordingStoragePort();

      await expectLater(
        adapter.open(
          _config(toolNames: ['search']),
          _ports(storage: storage),
          AgentExtensionHooks.none,
        ),
        throwsA(
          isA<UnknownPiToolException>().having(
            (error) => error.unknown,
            'unknown',
            ['search'],
          ),
        ),
      );
      expect(
        storage.openCount,
        0,
        reason: 'an unknown tool name must fail before storage opens',
      );
    });
  });

  group('end to end', () {
    test('the model calls a configured tool and reads its result', () async {
      final executed = <String>[];
      final provider = MockPiProvider(
        turns: <MockTurn>[
          MockTurn.toolCall(
            name: 'echo',
            arguments: const <String, Object?>{'text': 'hello'},
          ),
          MockTurn.text('done'),
        ],
      );
      final factory = AgentRuntimeFactory(
        config: _config(toolNames: ['echo']),
        ports: _ports(),
        adapter: DefaultPiRuntimeAdapter(
          toolRegistry: PiToolRegistry([_echoTool(executed)]),
        ),
      );
      final conversation = await factory.open();
      addTearDown(conversation.close);
      // Drive pi's real turn loop with the scripted provider: the tool list the
      // adapter installed is exactly what the model sees.
      conversation.agent.streamFn = (context, config) =>
          turnLoop(context, config, streamFn: provider.call);

      await conversation.prompt('say hello');

      expect(executed, ['hello']);
      expect(provider.requests.first.toolNames, ['echo']);
      final toolResults = provider.requests[1].messages
          .whereType<ToolResultMessage>()
          .where((message) => message.toolName == 'echo')
          .toList();
      expect(toolResults, hasLength(1));
      expect(toolResults.single.isError, isFalse);
      expect(
        toolResults.single.content.whereType<TextBlock>().map((b) => b.text),
        ['echoed: hello'],
      );
      expect(
        conversation.messages
            .whereType<AssistantMessage>()
            .last
            .content
            .whereType<TextBlock>()
            .map((block) => block.text),
        contains('done'),
      );
    });

    test('an ask-policy tool is granted through the adapter port', () async {
      final executed = <String>[];
      final approvals = InMemoryAgentApprovalPort();
      final provider = MockPiProvider(
        turns: <MockTurn>[
          MockTurn.toolCall(
            name: 'echo',
            arguments: const <String, Object?>{'text': 'gated'},
          ),
          MockTurn.text('done'),
        ],
      );
      final factory = AgentRuntimeFactory(
        config: _config(toolNames: ['echo']),
        ports: _ports(approvals: approvals),
        adapter: DefaultPiRuntimeAdapter(
          toolRegistry: PiToolRegistry([
            _echoTool(
              executed,
              approval: ToolApprovalAsk.fromTrusted(toolNames: ['echo']),
            ),
          ]),
        ),
      );
      final conversation = await factory.open();
      addTearDown(conversation.close);
      conversation.agent.streamFn = (context, config) =>
          turnLoop(context, config, streamFn: provider.call);

      await conversation.prompt('say gated');

      expect(approvals.requests, hasLength(1));
      expect(approvals.requests.single.id, startsWith('echo#'));
      expect(executed, ['gated']);
    });

    test('a tool call under a live context runs in a child span', () async {
      final contexts = <ZfaContext>[];
      final provider = MockPiProvider(
        turns: <MockTurn>[
          MockTurn.toolCall(
            name: 'echo',
            arguments: const <String, Object?>{'text': 'ctx'},
          ),
          MockTurn.text('done'),
        ],
      );
      final root = ZfaContext.root();
      final tool = PiWireTool.useCase<_EchoIntent>(
        name: 'echo',
        description: 'Echo text back.',
        parameters: const {'type': 'object'},
        intent: const _EchoDescriptor(),
        execute: (intent, ctx) async {
          contexts.add(ctx);
          return Result<Object?, AppFailure>.ok('echoed: ${intent.text}');
        },
      );
      final factory = AgentRuntimeFactory(
        config: _config(toolNames: ['echo']),
        ports: _ports(),
        adapter: DefaultPiRuntimeAdapter(
          toolRegistry: PiToolRegistry([tool]),
          toolContext: () => root,
        ),
      );
      final conversation = await factory.open();
      addTearDown(conversation.close);
      conversation.agent.streamFn = (context, config) =>
          turnLoop(context, config, streamFn: provider.call);

      await conversation.prompt('say ctx');

      expect(contexts, hasLength(1));
      expect(contexts.single.traceId, root.traceId);
      expect(contexts.single.spanId, isNot(root.spanId));
    });
  });
}
