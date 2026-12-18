// Real-provider e2e: the Zuraffa wrapper (runtime factory, ports, session
// persistence, projection) driving pi against the live SUBQ endpoint.
//
// The shipped DefaultPiRuntimeAdapter carries no provider base URL (see the
// characterization test at the bottom), so the tests that need the real
// endpoint inject a host adapter that does. Everything else is the package's
// own public surface: AgentPortRegistry, ZuraffaAgent/AgentRuntimeFactory,
// PiSessionSync and the governance extension.
//
// Needs SUBQ credentials; runs only in the integration lane:
//   dart test -P integration test/e2e
// SUBQ Savant end to end through the SHIPPED pi adapter (issue #308).
//
// A stub OpenAI-compatible server on loopback stands in for SUBQ: it serves
// the same `/chat/completions` streaming wire the real provider serves, so
// the proof is the shipped [DefaultPiRuntimeAdapter] honouring the configured
// base URL, context window and capability flags with no host adapter.
//
//   dart test -P integration test/e2e/subq_runtime_e2e_test.dart

@TestOn('vm')
@Tags(['integration'])
@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'support/subq_e2e.dart';

void main() {
  final subq = resolveSubqE2eConfig();
  final skip = subq == null
      ? 'SUBQ credentials are not available (SUBQ_API_KEY or '
            '~/.kimi-code/config.toml)'
      : null;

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
      final conversation = await _open(_stubConfig());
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
          _stubConfig(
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
    test('the after-tool hook applies the policy redaction rule', () async {
      const policyToken = '[POLICY:email]';
      final telemetry = InMemoryAgentTelemetryPort();
      final credentials = InMemoryAgentCredentialPort();
      await credentials.storeApiKey('subq', 'subq-test-key');
      final factory = AgentRuntimeFactory(
        config: _stubConfig(
          baseUrl: server.baseUrl,
          supportsTools: true,
          tools: ['leak'],
        ),
        ports: _ports(credentials: credentials),
        adapter: const DefaultPiRuntimeAdapter(),
      );
      final conversation = await factory.open(
        extensions: [
          GovernanceExtension.create(
            _policy(
              allow: ['leak'],
              tiers: {'leak': RiskTier.low},
              rules: [
                RedactionRule.fromTrusted(
                  name: 'email',
                  pattern: r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
                  replacement: policyToken,
                ),
              ],
            ),
            telemetry: telemetry,
          ),
        ],
      );
      addTearDown(conversation.close);
      _installTool(
        conversation,
        e2eTool(
          'leak',
          description: 'Returns a support contact.',
          parameters: const <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{},
          },
          run: (args) async => 'contact alice@example.com for help',
        ),
      );

      await conversation.prompt(
        'Call the leak tool once, then summarize what it returned.',
      );

      final stored = conversation.messages
          .whereType<ToolResultMessage>()
          .where((message) => message.toolName == 'leak')
          .map(
            (message) => message.content
                .whereType<TextBlock>()
                .map((block) => block.text)
                .join(),
          )
          .join('\n');
      expect(stored, contains(policyToken));
      expect(stored, isNot(contains('alice@example.com')));
      // The default scrubber's label would mean the policy rule never ran.
      expect(stored, isNot(contains('[REDACTED:email]')));

      // The model never saw the raw address either: the follow-up request
      // carries the redacted tool result only.
      expect(server.requests, hasLength(2));
      final followUp = jsonEncode(server.requests.last.messages);
      expect(followUp, contains(policyToken));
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
        final credentials = InMemoryAgentCredentialPort();
        await credentials.storeApiKey('subq', 'subq-test-key');
        final factory = AgentRuntimeFactory(
          config: _stubConfig(
            baseUrl: server.baseUrl,
            supportsTools: true,
            tools: ['leak'],
          ),
          ports: _ports(credentials: credentials),
          adapter: const DefaultPiRuntimeAdapter(),
        );
        final conversation = await factory.open(
          extensions: [
            GovernanceExtension.create(
              _policy(
                allow: ['leak'],
                tiers: {'leak': RiskTier.low},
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
        _installTool(
          conversation,
          e2eTool(
            'leak',
            description: 'Returns a support contact.',
            parameters: const <String, dynamic>{
              'type': 'object',
              'properties': <String, dynamic>{},
            },
            run: (args) async => 'badge EMP-123456 issued',
          ),
        );

        await conversation.prompt('Call the leak tool once.');

        final stored = conversation.messages
            .whereType<ToolResultMessage>()
            .where((message) => message.toolName == 'leak')
            .map(
              (message) => message.content
                  .whereType<TextBlock>()
                  .map((block) => block.text)
                  .join(),
            )
            .join('\n');
        expect(stored, contains('[POLICY:employee-id]'));
        expect(stored, isNot(contains('EMP-123456')));
      },
    );
  });

  group('runtime factory over the real provider', () {
    test('open + prompt returns pi messages with usage', () async {
      final live = subq!;
      final credentials = _RecordingCredentials(live.apiKey);
      final lifecycle = InMemoryAgentLifecyclePort();
      final factory = AgentRuntimeFactory(
        config: _config(live),
        ports: _ports(credentials: credentials, lifecycle: lifecycle),
        adapter: _SubqRuntimeAdapter(live),
      );

      final conversation = await factory.open();
      final messages = await conversation.prompt(
        'Reply with exactly the word: WRAPPER',
      );

      expect(lifecycle.calls, ['opening', 'opened']);
      expect(credentials.askedProviders, contains('SUBQ'));
      expect(_lastAssistantText(messages), contains('WRAPPER'));
      final assistant = messages.whereType<AssistantMessage>().last;
      expect(assistant.stopReason, StopReason.endTurn);
      expect(assistant.usage, isNotNull);
      expect(assistant.usage!.inputTokens, greaterThan(0));

      await conversation.close();
    }, skip: skip);

    test('a second prompt on the same conversation keeps context', () async {
      final factory = AgentRuntimeFactory(
        config: _config(subq!, systemPrompt: 'Answer in one short word.'),
        ports: _ports(credentials: _RecordingCredentials(subq.apiKey)),
        adapter: _SubqRuntimeAdapter(subq),
      );
      final conversation = await factory.open();
      await conversation.prompt('Remember the number 4711.');
      final messages = await conversation.prompt(
        'What number did I ask you to remember?',
      );

      expect(_lastAssistantText(messages), contains('4711'));
      await conversation.close();
    }, skip: skip);
  });

  group('session persistence and projection', () {
    late Directory tempDir;
    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('zfa-e2e-session-');
    });
    tearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test(
      'a JSONL session survives close/resume and projects into ZfaStore',
      () async {
        final path = '${tempDir.path}/session.jsonl';
        final factory = AgentRuntimeFactory(
          config: _config(subq!),
          ports: _ports(storage: _FixedStoragePort(JsonlSessionStorage(path))),
          adapter: _SubqRuntimeAdapter(subq),
        );
        final first = await factory.open();
        await first.prompt('My favorite color is teal. Acknowledge briefly.');
        await first.session.appendModelChange('SUBQ', subq.modelId);
        await first.close();

        final resumed = await Conversation.resume(
          JsonlSessionStorage(path),
          systemPrompt: 'Answer in one short word.',
          getApiKey: (_) async => subq.apiKey,
        );
        // pi's resume rebuilds the model from storage without a base URL, so
        // the host forces the real endpoint through the public stream hook.
        resumed.agent.streamFn = (context, config) => turnLoop(
          context,
          _forceModel(config, subq.model),
          streamFn: streamLLM,
        );
        final messages = await resumed.prompt('What is my favorite color?');
        expect(_lastAssistantText(messages).toLowerCase(), contains('teal'));

        final store = ZfaStore(
          registry: ZfaTypeRegistry([
            AgentSessionDocument.descriptor,
            AgentTurnRecord.descriptor,
          ]),
        );
        final document = await PiSessionSync(
          session: resumed.session,
          store: store,
          sessionId: 'e2e-session',
          workingDirectory: tempDir.path,
          modelId: subq.modelId,
          providerId: 'SUBQ',
        ).sync();

        expect(document.turnCount, greaterThanOrEqualTo(2));
        expect(document.inputTokens, greaterThan(0));
        expect(document.outputTokens, greaterThan(0));
        expect(document.activeLeafEntryId, isNotNull);
        final turns = store.query(AgentTurnRecord.descriptor).all();
        expect(turns, hasLength(document.turnCount));
        await resumed.close();
      },
      skip: skip,
    );
  });

  group('governance over the real provider', () {
    test('an allow-listed tool runs and is audited', () async {
      final telemetry = InMemoryAgentTelemetryPort();
      var calls = 0;
      final factory = AgentRuntimeFactory(
        config: _config(subq!, tools: ['echo']),
        ports: _ports(credentials: _RecordingCredentials(subq.apiKey)),
        adapter: _SubqRuntimeAdapter(subq),
      );
      final conversation = await factory.open(
        extensions: [
          GovernanceExtension.create(
            _policy(allow: ['echo'], tiers: {'echo': RiskTier.low}),
            telemetry: telemetry,
          ),
        ],
      );
      _installTool(
        conversation,
        e2eTool(
          'echo',
          description: 'Echo the text back.',
          parameters: const <String, dynamic>{
            'type': 'object',
            'properties': {
              'text': {'type': 'string'},
            },
            'required': ['text'],
          },
          run: (args) async {
            calls++;
            return 'echo: ${args['text']}';
          },
        ),
      );

      await conversation.prompt(
        'You must call the echo tool with the text "hello". Then say done.',
      );

      expect(calls, greaterThan(0), reason: 'the model never called echo');
      expect(
        telemetry.events.any(
          (event) =>
              event.name == AuditRecorder.eventName &&
              event.attributes['outcome'] == 'allow',
        ),
        isTrue,
      );
      await conversation.close();
    }, skip: skip);

    test('a denied tool never executes', () async {
      var calls = 0;
      final factory = AgentRuntimeFactory(
        config: _config(subq!, tools: ['blocked']),
        ports: _ports(credentials: _RecordingCredentials(subq.apiKey)),
        adapter: _SubqRuntimeAdapter(subq),
      );
      final conversation = await factory.open(
        extensions: [
          GovernanceExtension.create(_policy(allow: ['other'])),
        ],
      );
      _installTool(
        conversation,
        e2eTool(
          'blocked',
          description: 'A tool the governance policy denies.',
          parameters: const <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{},
          },
          run: (args) async {
            calls++;
            return 'should never run';
          },
        ),
      );
      var attempts = 0;
      final unsubscribe = conversation.agent.subscribe((event) {
        if (event is ToolExecutionStart && ++attempts >= 4) {
          conversation.agent.abort();
        }
      });

      await conversation.prompt(
        'Call the blocked tool once. If it is denied, just say denied.',
      );
      unsubscribe();

      expect(calls, 0, reason: 'a denied tool executed anyway');
      await conversation.close();
    }, skip: skip);

    test('an approval-gated tool runs only when approved', () async {
      var calls = 0;
      final approvals = InMemoryAgentApprovalPort();
      final factory = AgentRuntimeFactory(
        config: _config(subq!, tools: ['deploy']),
        ports: _ports(credentials: _RecordingCredentials(subq.apiKey)),
        adapter: _SubqRuntimeAdapter(subq),
      );
      final conversation = await factory.open(
        extensions: [
          GovernanceExtension.create(
            _policy(
              allow: ['deploy'],
              tiers: {'deploy': RiskTier.high},
              approval: [RiskTier.high],
            ),
            approvals: approvals,
          ),
        ],
      );
      _installTool(
        conversation,
        e2eTool(
          'deploy',
          description: 'Deploy the app. Requires approval.',
          parameters: const <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{},
          },
          run: (args) async {
            calls++;
            return 'deployed';
          },
        ),
      );

      await conversation.prompt(
        'You must call the deploy tool once, then report the outcome.',
      );

      expect(approvals.requests, isNotEmpty);
      expect(calls, 1);
      await conversation.close();
    }, skip: skip);

    test('a denied approval blocks the tool', () async {
      var calls = 0;
      final approvals = InMemoryAgentApprovalPort(
        decision: ApprovalDecision.denied,
      );
      final factory = AgentRuntimeFactory(
        config: _config(subq!, tools: ['deploy']),
        ports: _ports(credentials: _RecordingCredentials(subq.apiKey)),
        adapter: _SubqRuntimeAdapter(subq),
      );
      final conversation = await factory.open(
        extensions: [
          GovernanceExtension.create(
            _policy(
              allow: ['deploy'],
              tiers: {'deploy': RiskTier.high},
              approval: [RiskTier.high],
            ),
            approvals: approvals,
          ),
        ],
      );
      _installTool(
        conversation,
        e2eTool(
          'deploy',
          description: 'Deploy the app. Requires approval.',
          parameters: const <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{},
          },
          run: (args) async {
            calls++;
            return 'deployed';
          },
        ),
      );
      var attempts = 0;
      final unsubscribe = conversation.agent.subscribe((event) {
        if (event is ToolExecutionStart && ++attempts >= 4) {
          conversation.agent.abort();
        }
      });

      await conversation.prompt(
        'Call the deploy tool once. If it is denied, just say denied.',
      );
      unsubscribe();

      expect(approvals.requests, isNotEmpty);
      expect(calls, 0, reason: 'a tool with a denied approval executed');
      await conversation.close();
    }, skip: skip);

    test('an oversized tool result is routed to the artifact port', () async {
      final artifacts = _RecordingArtifactPort();
      final telemetry = InMemoryAgentTelemetryPort();
      final factory = AgentRuntimeFactory(
        config: _config(subq!, tools: ['big']),
        ports: _ports(credentials: _RecordingCredentials(subq.apiKey)),
        adapter: _SubqRuntimeAdapter(subq),
      );
      final conversation = await factory.open(
        extensions: [
          GovernanceExtension.create(
            _policy(
              allow: ['big'],
              tiers: {'big': RiskTier.low},
              threshold: 16,
            ),
            telemetry: telemetry,
            artifacts: artifacts,
          ),
        ],
      );
      _installTool(
        conversation,
        e2eTool(
          'big',
          description: 'Returns a long text.',
          parameters: const <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{},
          },
          run: (args) async => 'x' * 200,
        ),
      );

      await conversation.prompt('Call the big tool once, then say done.');

      expect(artifacts.stored, hasLength(1));
      expect(artifacts.stored.single.length, greaterThan(16));
      expect(
        telemetry.events.any(
          (event) => event.attributes['outcome'] == 'artifactRef',
        ),
        isTrue,
      );
      await conversation.close();
    }, skip: skip);
  });

  group('built-in coding tools over the real provider', () {
    test('bash runs a real shell command through the wire bridge', () async {
      final live = subq!;
      final tempDir = await Directory.systemTemp.createTemp('zfa-e2e-bash-');
      addTearDown(() => tempDir.delete(recursive: true));
      final executed = <String>[];
      final bridge = PiToolWireBridge(
        tools: BuiltinPiUseCaseTools.all(
          execute: (tool, arguments, ctx) async {
            if (tool != BuiltinPiUseCaseTools.bash) {
              return Result<Object?, AppFailure>.err(
                AppFailure.policyDenied(message: 'not mounted in this test'),
              );
            }
            final command = arguments['command'] as String;
            executed.add(command);
            final result = await Process.run('bash', [
              '-lc',
              command,
            ], workingDirectory: tempDir.path);
            return Result<Object?, AppFailure>.ok(
              '${result.stdout}${result.stderr}'.trim(),
            );
          },
        ),
        sessionId: 'bash-e2e',
        approvalPort: InMemoryAgentApprovalPort(),
      );
      final wire = bridge.tools.firstWhere(
        (tool) => tool.name == BuiltinPiUseCaseTools.bash,
      );
      final agent = live.newAgent(
        tools: [
          AgentTool<dynamic, dynamic>(
            name: wire.name,
            description: wire.description,
            parameters: wire.parameters,
            execute: (toolCallId, params, {onUpdate, isAborted}) =>
                bridge.invoke(
                  name: wire.name,
                  toolCallId: toolCallId,
                  arguments: params,
                  context: ZfaContext.root(),
                ),
          ),
        ],
      );

      final turn = await runTurn(
        agent,
        'Use the bash tool to run the command `printf shell-ok` '
        'and report its exact output.',
      );

      expect(executed, isNotEmpty, reason: 'the bash executor never ran');
      expect(turn.toolStarts.first.toolName, 'bash');
      expect(turn.toolEnds.first.isError, isFalse);
      expect(turn.finalText, contains('shell-ok'));
    }, skip: skip);
  });

  group('characterization (shipped adapter)', () {
    // Documents the gap tracked in #308 until the config can carry these.
    test('the default adapter has no base URL, context window or capabilities '
        'from AgentRuntimeConfig', () async {
      final factory = AgentRuntimeFactory(
        config: _config(subq!),
        ports: _ports(credentials: _RecordingCredentials(subq.apiKey)),
        adapter: const DefaultPiRuntimeAdapter(),
      );
      final conversation = await factory.open();
      final model = conversation.agent.state.model;
      expect(model.baseUrl, isNull);
      expect(model.contextWindow, DefaultPiRuntimeAdapter.defaultContextWindow);
      expect(model.supportsVision, isFalse);
      expect(model.supportsThinking, isFalse);
      await conversation.close();
    }, skip: skip);
  });
}

String _lastAssistantText(List<AgentMessage> messages) =>
    messages.whereType<AssistantMessage>().last.text;

void _installTool(Conversation conversation, AgentTool<dynamic, dynamic> tool) {
  conversation.agent.state.tools = [tool];
}

AgentLoopConfig _forceModel(AgentLoopConfig config, Model model) =>
    AgentLoopConfig(
      model: model,
      maxTokens: config.maxTokens,
      temperature: config.temperature,
      topP: config.topP,
      toolExecution: config.toolExecution,
      convertToLlm: config.convertToLlm,
      transformContext: config.transformContext,
      getApiKey: config.getApiKey,
      beforeToolCall: config.beforeToolCall,
      afterToolCall: config.afterToolCall,
      shouldStopAfterTurn: config.shouldStopAfterTurn,
      getSteeringMessages: config.getSteeringMessages,
      getFollowUpMessages: config.getFollowUpMessages,
      extraHeaders: config.extraHeaders,
    );

AgentRuntimeConfig _config(
  SubqE2eConfig subq, {
  List<String> tools = const [],
  String? systemPrompt,
}) => AgentRuntimeConfig.fromTrusted(
  modelProvider: 'SUBQ',
  modelId: subq.modelId,
  systemPrompt:
      systemPrompt ??
      'You are a terse assistant. When a task names a tool, call it.',
  toolNames: tools,
);

AgentPortRegistry _ports({
  AgentCredentialPort? credentials,
  AgentStoragePort? storage,
  AgentLifecyclePort? lifecycle,
}) => AgentPortRegistry(
  credentials: credentials ?? InMemoryAgentCredentialPort(),
  storage: storage ?? InMemoryAgentStoragePort(),
  egress: InMemoryAgentEgressPort(),
  telemetry: InMemoryAgentTelemetryPort(),
  artifacts: InMemoryAgentArtifactPort(),
  approvals: InMemoryAgentApprovalPort(),
  lifecycle: lifecycle ?? InMemoryAgentLifecyclePort(),
);

GovernancePolicy _policy({
  List<String> allow = const [],
  List<String> deny = const [],
  Map<String, RiskTier> tiers = const {},
  List<RiskTier> approval = const [],
  int? threshold,
  List<RedactionRule> rules = const [],
}) => GovernancePolicy.fromTrusted(
  id: 'e2e',
  toolAllowList: allow,
  toolDenyList: deny,
  riskTiers: tiers,
  redactionRules: rules,
  requireApprovalForTiers: approval,
  oversizedResultThreshold: threshold,
);

/// The host-supplied pi construction boundary that points pi at SUBQ.
final class _SubqRuntimeAdapter implements PiRuntimeAdapter {
  _SubqRuntimeAdapter(this.subq);

  final SubqE2eConfig subq;

  @override
  Future<Conversation> open(
    AgentRuntimeConfig config,
    AgentPortRegistry ports,
    AgentExtensionHooks hooks,
  ) async {
    final storage = await ports.storage.open();
    final conversation = await Conversation.create(
      storage,
      model: subq.model,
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

final class _RecordingCredentials implements AgentCredentialPort {
  _RecordingCredentials(this.apiKey);

  final String apiKey;
  final List<String> askedProviders = [];

  @override
  Future<String?> resolveApiKey(String provider) async {
    askedProviders.add(provider);
    return apiKey;
  }

  @override
  Future<void> storeApiKey(String provider, String key) async {}

  @override
  Future<void> clearApiKey(String provider) async {}
}

final class _FixedStoragePort implements AgentStoragePort {
  _FixedStoragePort(this.storage);

  final SessionStorage storage;

  @override
  Future<SessionStorage> open() async {
    await storage.init();
    return storage;
  }

  @override
  Future<void> close() async {}
}

final class _RecordingArtifactPort implements AgentArtifactPort {
  final List<List<int>> stored = [];

  @override
  Future<AgentArtifactDescriptor> store(String kind, List<int> bytes) async {
    stored.add(bytes);
    return AgentArtifactDescriptor.fromTrusted(
      id: 'artifact-${stored.length}',
      kind: kind,
      byteCount: bytes.length,
    );
  }

  @override
  Future<List<int>?> resolve(String id) async => null;
}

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

  List<Map<String, dynamic>> get messages =>
      (body['messages'] as List).cast<Map<String, dynamic>>();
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
        final recorded = _RecordedRequest(
          path: request.uri.path,
          authorization: request.headers.value(HttpHeaders.authorizationHeader),
          body: jsonDecode(raw) as Map<String, dynamic>,
        );
        requests.add(recorded);
        // A request that offers tools and has not yet seen a tool result is
        // answered with one tool call for the first offered tool; every
        // other request gets the fixed text reply.
        final tools = recorded.body['tools'];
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
            ..write(_toolFinishChunk());
        } else {
          request.response
            ..write(_textChunk('SUBQ says '))
            ..write(_textChunk('hi'))
            ..write(_finalChunk());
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

String _toolCallChunk(String name) =>
    'data: ${jsonEncode({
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
    })}\n\n';

String _toolFinishChunk() =>
    'data: ${jsonEncode({
      'id': 'chatcmpl-subq-1',
      'object': 'chat.completion.chunk',
      'choices': [
        {'index': 0, 'delta': <String, dynamic>{}, 'finish_reason': 'tool_calls'},
      ],
    })}\n\n';

AgentRuntimeConfig _stubConfig({
  String? baseUrl,
  int? contextWindow,
  bool? supportsVision,
  bool? supportsThinking,
  bool? supportsTools,
  List<String> tools = const [],
}) => AgentRuntimeConfig.fromTrusted(
  modelProvider: 'subq',
  modelId: 'savant-1.4',
  systemPrompt: 'You are SUBQ Savant.',
  toolNames: tools,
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
