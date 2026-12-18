// SUBQ runtime end to end through the shipped wrapper (issues #308, #309,
// #317, #323).
//
// A stub OpenAI-compatible server on loopback stands in for SUBQ: it serves
// the same `/chat/completions` streaming wire the real provider serves, so the
// proof is the real pi loop, the real tool execution and the real governance
// hooks installed through [AgentRuntimeFactory] with no host provider and no
// live credentials.
//
// The governance group is the e2e harness issue #309's last acceptance item
// asked for: a policy-declared redaction rule, applied by
// `GovernanceExtension` over the running agent, asserting the POLICY token
// (never the default scrubber's) in the stored tool result.
//
//   dart test -j 2 -P integration test/e2e/subq_runtime_e2e_test.dart
@TestOn('vm')
@Tags(<String>['integration'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// The policy rule's own replacement token. The default scrubber labels an
/// email `[REDACTED:email]`; only a wired policy rule produces this one.
const String _policyToken = '[POLICY:email]';

/// One request the stub served.
final class _RecordedRequest {
  _RecordedRequest({
    required this.path,
    required this.authorization,
    required this.body,
  });

  final String path;
  final String? authorization;
  final Map<String, dynamic> body;

  List<Map<String, dynamic>> get messages =>
      (body['messages'] as List).cast<Map<String, dynamic>>();

  /// Every message rendered as text, for "the model never saw this" checks.
  String get messageText => jsonEncode(messages);
}

/// A minimal OpenAI-compatible `/chat/completions` server: records each
/// request and streams either one tool call or one fixed text reply.
final class _StubSubqServer {
  late HttpServer _server;

  /// Every request served, in order.
  final List<_RecordedRequest> requests = <_RecordedRequest>[];

  /// The first failure while serving, if any. A stub that stops answering
  /// must fail the test with this reason instead of leaving the next prompt
  /// to hang until its timeout.
  Object? serveError;

  /// The base URL a client points pi's `Model.baseUrl` at.
  String get baseUrl => 'http://127.0.0.1:${_server.port}/v1';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(_serve());
  }

  Future<void> _serve() async {
    await for (final request in _server) {
      try {
        final raw = await utf8.decoder.bind(request).join();
        final body = jsonDecode(raw) as Map<String, dynamic>;
        final recorded = _RecordedRequest(
          path: request.uri.path,
          authorization: request.headers.value(HttpHeaders.authorizationHeader),
          body: body,
        );
        requests.add(recorded);
        final tools = body['tools'];
        final wantsToolCall =
            tools is List &&
            tools.isNotEmpty &&
            !recorded.messages.any((message) => message['role'] == 'tool');

        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType('text', 'event-stream');
        if (wantsToolCall) {
          final function =
              ((tools.first as Map<String, dynamic>)['function']
                  as Map<String, dynamic>);
          request.response
            ..write(_toolCallChunk(function['name'] as String))
            ..write(_finishChunk('tool_calls'));
        } else {
          request.response
            ..write(_textChunk('SUBQ says '))
            ..write(_textChunk('hi'))
            ..write(_finishChunk('stop'))
            ..write(_usageChunk());
        }
        request.response.write('data: [DONE]\n\n');
        await request.response.close();
      } catch (error) {
        serveError ??= error;
        try {
          request.response
            ..statusCode = HttpStatus.internalServerError
            ..write('stub failed: $error');
          await request.response.close();
        } catch (_) {
          // The response is already closed (or the socket is gone).
        }
      }
    }
  }

  Future<void> stop() => _server.close(force: true);
}

String _sse(Map<String, dynamic> json) => 'data: ${jsonEncode(json)}\n\n';

String _textChunk(String text) => _sse({
  'id': 'chatcmpl-subq-1',
  'object': 'chat.completion.chunk',
  'choices': [
    {
      'index': 0,
      'delta': {'content': text},
      'finish_reason': null,
    },
  ],
});

String _toolCallChunk(String name) => _sse({
  'id': 'chatcmpl-subq-1',
  'object': 'chat.completion.chunk',
  'choices': [
    {
      'index': 0,
      'delta': {
        'role': 'assistant',
        'tool_calls': [
          {
            'index': 0,
            'id': 'call_subq_1',
            'type': 'function',
            'function': {'name': name, 'arguments': '{}'},
          },
        ],
      },
      'finish_reason': null,
    },
  ],
});

String _finishChunk(String reason) => _sse({
  'id': 'chatcmpl-subq-1',
  'object': 'chat.completion.chunk',
  'choices': [
    {'index': 0, 'delta': <String, dynamic>{}, 'finish_reason': reason},
  ],
});

String _usageChunk() => _sse({
  'id': 'chatcmpl-subq-1',
  'object': 'chat.completion.chunk',
  'choices': <dynamic>[],
  'usage': {'prompt_tokens': 9, 'completion_tokens': 4},
});

AgentRuntimeConfig _config({List<String> tools = const []}) =>
    AgentRuntimeConfig.fromTrusted(
      modelProvider: 'subq',
      modelId: 'savant-1.4',
      systemPrompt: 'You are SUBQ Savant.',
      toolNames: tools,
    );

AgentPortRegistry _ports() => AgentPortRegistry(
  credentials: InMemoryAgentCredentialPort()
    ..storeApiKey('subq', 'subq-test-key'),
  storage: InMemoryAgentStoragePort(),
  egress: InMemoryAgentEgressPort(),
  telemetry: InMemoryAgentTelemetryPort(),
  artifacts: InMemoryAgentArtifactPort(),
  approvals: InMemoryAgentApprovalPort(),
  lifecycle: InMemoryAgentLifecyclePort(),
);

GovernancePolicy _policy({List<RedactionRule> rules = const []}) =>
    GovernancePolicy.fromTrusted(
      id: 'e2e',
      toolAllowList: const ['leak'],
      toolDenyList: const [],
      riskTiers: const {},
      redactionRules: rules,
      requireApprovalForTiers: const [],
    );

/// A tool the stub model calls; its result is the PII under test.
AgentTool<dynamic, dynamic> _leakTool(String text) =>
    AgentTool<dynamic, dynamic>(
      name: 'leak',
      description: 'Returns a support contact.',
      parameters: const <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{},
      },
      execute: (toolCallId, params, {onUpdate, isAborted}) async =>
          AgentToolResult<dynamic>(content: [TextBlock(text)], details: null),
    );

/// The host's pi construction boundary: points pi's provider transport at the
/// loopback stub and installs the composed extension hooks.
final class _SubqStubAdapter implements PiRuntimeAdapter {
  const _SubqStubAdapter(this.baseUrl);

  final String baseUrl;

  @override
  Future<Conversation> open(
    AgentRuntimeConfig config,
    AgentPortRegistry ports,
    AgentExtensionHooks hooks,
  ) async {
    final storage = await ports.storage.open();
    final conversation = await Conversation.create(
      storage,
      model: Model(
        provider: config.modelProvider,
        modelId: config.modelId,
        contextWindow: 128000,
        baseUrl: baseUrl,
      ),
      systemPrompt: config.systemPrompt,
      thinkingLevel: ThinkingLevel.off,
      getApiKey: ports.credentials.resolveApiKey,
    );
    conversation.agent
      ..convertToLlm = hooks.convertToLlm
      ..transformContext = hooks.transformContext
      ..beforeToolCall = hooks.beforeToolCall
      ..afterToolCall = hooks.afterToolCall;
    return conversation;
  }
}

String _storedText(Conversation conversation) => conversation.messages
    .whereType<ToolResultMessage>()
    .where((message) => message.toolName == 'leak')
    .map(
      (message) => message.content
          .whereType<TextBlock>()
          .map((block) => block.text)
          .join(),
    )
    .join('\n');

void main() {
  late _StubSubqServer server;

  setUp(() async {
    server = _StubSubqServer();
    await server.start();
  });

  tearDown(() async {
    await server.stop();
    expect(server.serveError, isNull);
  });

  group('governance over the SUBQ runtime', () {
    test('the after-tool hook redacts PII before it is stored', () async {
      final telemetry = InMemoryAgentTelemetryPort();
      final factory = AgentRuntimeFactory(
        config: _config(tools: ['leak']),
        ports: _ports(),
        adapter: _SubqStubAdapter(server.baseUrl),
      );
      final conversation = await factory.open(
        extensions: [
          GovernanceExtension.create(
            _policy(
              rules: [
                RedactionRule.fromTrusted(
                  name: 'email',
                  pattern: r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
                  replacement: _policyToken,
                ),
              ],
            ),
            telemetry: telemetry,
          ),
        ],
      );
      addTearDown(conversation.close);
      conversation.agent.state.tools = [
        _leakTool('contact alice@example.com for help'),
      ];

      await conversation.prompt(
        'Call the leak tool once, then summarize what it returned.',
      );

      final stored = _storedText(conversation);
      expect(stored, contains(_policyToken));
      expect(stored, isNot(contains('alice@example.com')));
      expect(stored, isNot(contains('[REDACTED:email]')));

      // The model never saw the raw address either: the follow-up request
      // carries the redacted tool result only.
      expect(server.requests, hasLength(2));
      expect(server.requests.first.path, '/v1/chat/completions');
      expect(server.requests.first.authorization, 'Bearer subq-test-key');
      final followUp = server.requests.last.messageText;
      expect(followUp, contains(_policyToken));
      expect(followUp, isNot(contains('alice@example.com')));

      expect(
        telemetry.events.any(
          (event) => event.attributes['outcome'] == 'redact',
        ),
        isTrue,
      );
    });

    test(
      'a policy rule for a pattern the defaults do not know redacts end to end',
      () async {
        final factory = AgentRuntimeFactory(
          config: _config(tools: ['leak']),
          ports: _ports(),
          adapter: _SubqStubAdapter(server.baseUrl),
        );
        final conversation = await factory.open(
          extensions: [
            GovernanceExtension.create(
              _policy(
                rules: [
                  RedactionRule.fromTrusted(
                    name: 'employee-id',
                    pattern: r'EMP-\d{6}',
                    replacement: '[POLICY:employee-id]',
                  ),
                ],
              ),
            ),
          ],
        );
        addTearDown(conversation.close);
        conversation.agent.state.tools = [_leakTool('badge EMP-123456 issued')];

        await conversation.prompt('Call the leak tool once.');

        final stored = _storedText(conversation);
        expect(stored, contains('[POLICY:employee-id]'));
        expect(stored, isNot(contains('EMP-123456')));
      },
    );
  });
}
