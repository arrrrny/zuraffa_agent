// SUBQ Savant end to end through the SHIPPED pi adapter (issue #308).
//
// A stub OpenAI-compatible server on loopback stands in for SUBQ: it serves
// the same `/chat/completions` streaming wire the real provider serves, so
// the proof is the shipped [DefaultPiRuntimeAdapter] honouring the configured
// base URL, context window and capability flags with no host adapter.
//
//   dart test -P integration test/e2e/subq_runtime_e2e_test.dart
@TestOn('vm')
@Tags(<String>['integration'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// SUBQ Savant 1.4's published descriptor: a 4,194,304-token context with
/// image, thinking and tool support.
const int _savantContextWindow = 4194304;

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
}

/// A minimal OpenAI-compatible `/chat/completions` server: records each
/// request and streams one fixed reply as SSE.
final class _StubOpenAiServer {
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
        requests.add(
          _RecordedRequest(
            path: request.uri.path,
            authorization: request.headers.value(
              HttpHeaders.authorizationHeader,
            ),
            body: jsonDecode(raw) as Map<String, dynamic>,
          ),
        );
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType('text', 'event-stream')
          ..write(_textChunk('SUBQ says '))
          ..write(_textChunk('hi'))
          ..write(_finalChunk())
          ..write('data: [DONE]\n\n');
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

String _textChunk(String text) =>
    'data: ${jsonEncode({
      'id': 'chatcmpl-subq-1',
      'object': 'chat.completion.chunk',
      'choices': [
        {
          'index': 0,
          'delta': {'content': text},
          'finish_reason': null,
        },
      ],
    })}\n\n';

String _finalChunk() =>
    'data: ${jsonEncode({
      'id': 'chatcmpl-subq-1',
      'object': 'chat.completion.chunk',
      'choices': [
        {'index': 0, 'delta': <String, dynamic>{}, 'finish_reason': 'stop'},
      ],
      'usage': {'prompt_tokens': 9, 'completion_tokens': 4},
    })}\n\n';

AgentRuntimeConfig _config({
  String? baseUrl,
  int? contextWindow,
  bool? supportsVision,
  bool? supportsThinking,
  bool? supportsTools,
}) => AgentRuntimeConfig.fromTrusted(
  modelProvider: 'subq',
  modelId: 'savant-1.4',
  systemPrompt: 'You are SUBQ Savant.',
  toolNames: const [],
  baseUrl: baseUrl,
  contextWindow: contextWindow,
  supportsVision: supportsVision,
  supportsThinking: supportsThinking,
  supportsTools: supportsTools,
);

/// Opens the shipped adapter over in-memory ports, with SUBQ's key stored.
Future<Conversation> _open(AgentRuntimeConfig config) async {
  final credentials = InMemoryAgentCredentialPort();
  await credentials.storeApiKey('subq', 'subq-test-key');
  final ports = AgentPortRegistry(
    credentials: credentials,
    storage: InMemoryAgentStoragePort(),
    egress: InMemoryAgentEgressPort(),
    telemetry: InMemoryAgentTelemetryPort(),
    artifacts: InMemoryAgentArtifactPort(),
    approvals: InMemoryAgentApprovalPort(),
    lifecycle: InMemoryAgentLifecyclePort(),
  );
  return const DefaultPiRuntimeAdapter().open(
    config,
    ports,
    AgentExtensionHooks.none,
  );
}

void main() {
  group('SUBQ Savant through the shipped adapter', () {
    late _StubOpenAiServer server;

    setUp(() async {
      server = _StubOpenAiServer();
      await server.start();
    });

    tearDown(() async {
      await server.stop();
      expect(server.serveError, isNull);
    });

    test('characterization: a bare config reports pi\'s defaults', () async {
      final conversation = await _open(_config());
      addTearDown(conversation.close);

      final model = conversation.agent.state.model;
      expect(model.baseUrl, isNull);
      expect(model.contextWindow, 128000);
      expect(model.supportsVision, isFalse);
      expect(model.supportsThinking, isFalse);
    });

    test(
      'a prompt reaches the configured OpenAI-compatible provider',
      () async {
        final conversation = await _open(
          _config(
            baseUrl: server.baseUrl,
            contextWindow: _savantContextWindow,
            supportsVision: true,
            supportsThinking: true,
            supportsTools: true,
          ),
        );
        addTearDown(conversation.close);

        final model = conversation.agent.state.model;
        expect(model.baseUrl, server.baseUrl);
        expect(model.contextWindow, _savantContextWindow);
        expect(model.supportsVision, isTrue);
        expect(model.supportsThinking, isTrue);

        await conversation.agent.prompt('What is in this screenshot?');

        expect(server.requests, hasLength(1));
        final request = server.requests.single;
        expect(request.path, '/v1/chat/completions');
        expect(request.authorization, 'Bearer subq-test-key');
        expect(request.body['model'], 'savant-1.4');

        final reply = conversation.agent.state.internalMessages
            .whereType<AssistantMessage>()
            .map(
              (message) => message.content
                  .whereType<TextBlock>()
                  .map((block) => block.text)
                  .join(),
            )
            .join();
        expect(reply, contains('SUBQ says hi'));
      },
    );
  });
}
