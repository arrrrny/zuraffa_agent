// Tool governance hook tests (FR-001, FR-002, FR-003, SC-001..SC-003,
// contracts/governance-hooks.md).
//
// Governance rides pi's real hook types: beforeTool denies before execution
// (default-deny), afterTool redacts PII / fails closed / routes oversized
// results, and the provider-request seam (transformContext) scrubs egress.
import 'dart:convert';

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

// Built by concatenation so the key shape never sits contiguously in source
// (GitHub push protection flags the literal fixture).
final awsKey =
    'AK'
    'IA'
    'ABCDEFGHIJKLMNOP';

GovernancePolicy _policy({
  List<String> allow = const [],
  List<String> deny = const [],
  Map<String, RiskTier> tiers = const {},
  List<RiskTier> approval = const [],
  int? threshold,
  List<RedactionRule> rules = const [],
}) => GovernancePolicy.fromTrusted(
  id: 'p',
  toolAllowList: allow,
  toolDenyList: deny,
  riskTiers: tiers,
  redactionRules: rules,
  requireApprovalForTiers: approval,
  oversizedResultThreshold: threshold,
);

BeforeToolCallContext _before(
  String tool, [
  Map<String, dynamic> args = const {},
]) => BeforeToolCallContext(
  toolCallId: 'c1',
  toolName: tool,
  args: args,
  overrideArgs: (_) {},
);

AfterToolCallContext _after(String tool, AgentToolResult<dynamic> result) =>
    AfterToolCallContext(
      toolCallId: 'c1',
      toolName: tool,
      args: const {},
      result: result,
    );

AgentToolResult<dynamic> _result(List<ContentBlock> content) =>
    AgentToolResult<dynamic>(content: content, details: null);

void main() {
  group('beforeTool governance', () {
    test('a denied tool is blocked before execution (SC-001)', () async {
      final telemetry = InMemoryAgentTelemetryPort();
      final ext = GovernanceExtension.create(
        _policy(allow: ['ok'], deny: ['rm']),
        telemetry: telemetry,
      );
      final result = await ext.beforeToolCall!(_before('rm'));
      expect(result, isNotNull);
      expect(result!.reason, contains('denied'));
      expect(
        telemetry.events.any((e) => e.attributes['outcome'] == 'deny'),
        isTrue,
      );
    });

    test('default-deny blocks an unregistered tool (SC-003)', () async {
      final ext = GovernanceExtension.create(_policy(allow: ['ok']));
      final result = await ext.beforeToolCall!(_before('unknown'));
      expect(result, isNotNull);
      expect(result!.reason, contains('denied'));
    });

    test('an allow-listed tool passes (returns null)', () async {
      final ext = GovernanceExtension.create(_policy(allow: ['ok']));
      final result = await ext.beforeToolCall!(_before('ok'));
      expect(result, isNull);
    });

    test('a high-tier tool gates through the approval port (SC-004)', () async {
      final approvals = InMemoryAgentApprovalPort();
      final ext = GovernanceExtension.create(
        _policy(
          allow: ['deploy'],
          tiers: {'deploy': RiskTier.high},
          approval: [RiskTier.high],
        ),
        telemetry: InMemoryAgentTelemetryPort(),
        approvals: approvals,
      );
      final granted = await ext.beforeToolCall!(_before('deploy'));
      expect(granted, isNull);
      expect(approvals.requests, hasLength(1));

      final deniedApprovals = InMemoryAgentApprovalPort(
        decision: ApprovalDecision.denied,
      );
      final ext2 = GovernanceExtension.create(
        _policy(
          allow: ['deploy'],
          tiers: {'deploy': RiskTier.high},
          approval: [RiskTier.high],
        ),
        approvals: deniedApprovals,
      );
      final denied = await ext2.beforeToolCall!(_before('deploy'));
      expect(denied, isNotNull);
      expect(denied!.reason, contains('approval'));
    });

    test('an abort during the approval wait ends it (#337)', () async {
      final ext = GovernanceExtension.create(
        _policy(
          allow: ['deploy'],
          tiers: {'deploy': RiskTier.high},
          approval: [RiskTier.high],
        ),
        approvals: _SlowApprovalPort(const Duration(seconds: 2)),
      );
      var aborted = false;
      Future<void>.delayed(const Duration(milliseconds: 10), () {
        aborted = true;
      });
      final result = await ext.beforeToolCall!(
        _before('deploy'),
        isAborted: () => aborted,
      );
      expect(result, isNotNull);
      expect(result!.reason, contains('abort'));
    });

    test('an already-aborted call never reaches the port', () async {
      final approvals = InMemoryAgentApprovalPort();
      final ext = GovernanceExtension.create(
        _policy(
          allow: ['deploy'],
          tiers: {'deploy': RiskTier.high},
          approval: [RiskTier.high],
        ),
        approvals: approvals,
      );
      final result = await ext.beforeToolCall!(
        _before('deploy'),
        isAborted: () => true,
      );
      expect(result, isNotNull);
      expect(approvals.requests, isEmpty);
    });
  });

  group('afterTool governance', () {
    test(
      'a PII-bearing result is redacted before the model (SC-001)',
      () async {
        final telemetry = InMemoryAgentTelemetryPort();
        final ext = GovernanceExtension.create(
          _policy(
            allow: ['t'],
            rules: [
              RedactionRule.fromTrusted(
                name: 'email',
                pattern: r'\S+@\S+\.\S+',
                replacement: '[REDACTED:email]',
              ),
            ],
          ),
          telemetry: telemetry,
        );
        final out = await ext.afterToolCall!(
          _after('t', _result([const TextBlock('mail a@b.com now')])),
        );
        expect(out, isNotNull);
        final text = (out!.content!.single as TextBlock).text;
        expect(text, isNot(contains('a@b.com')));
        expect(text, contains('[REDACTED:email]'));
      },
    );

    test(
      'a sanitizer failure fails closed with no unredacted content (SC-002)',
      () async {
        final telemetry = InMemoryAgentTelemetryPort();
        final ext = GovernanceExtension.create(
          _policy(allow: ['t']),
          telemetry: telemetry,
          scrubber: _ThrowingScrubber(),
        );
        final out = await ext.afterToolCall!(
          _after('t', _result([TextBlock('secret $awsKey')])),
        );
        expect(out, isNotNull);
        expect(out!.isError, isTrue);
        final text = (out.content!.single as TextBlock).text;
        expect(text, isNot(contains(awsKey)));
        expect(
          telemetry.events.any((e) => e.attributes['outcome'] == 'failClosed'),
          isTrue,
        );
      },
    );

    test('a policy rule keeps its own replacement token (#309)', () async {
      final ext = GovernanceExtension.create(
        _policy(
          allow: ['t'],
          rules: [
            RedactionRule.fromTrusted(
              name: 'email',
              pattern: r'\S+@\S+\.\S+',
              replacement: '[redacted-email]',
            ),
          ],
        ),
      );
      final out = await ext.afterToolCall!(
        _after('t', _result([const TextBlock('mail a@b.com now')])),
      );
      final text = (out!.content!.single as TextBlock).text;
      expect(text, contains('[redacted-email]'));
      expect(text, isNot(contains('[REDACTED:email]')));
    });

    test(
      'a policy rule for a pattern the defaults do not know redacts (#309)',
      () async {
        final ext = GovernanceExtension.create(
          _policy(
            allow: ['t'],
            rules: [
              RedactionRule.fromTrusted(
                name: 'employee-id',
                pattern: r'EMP-\d{6}',
                replacement: '[redacted-employee-id]',
              ),
            ],
          ),
        );
        final out = await ext.afterToolCall!(
          _after('t', _result([const TextBlock('badge EMP-123456 issued')])),
        );
        final text = (out!.content!.single as TextBlock).text;
        expect(text, contains('[redacted-employee-id]'));
        expect(text, isNot(contains('EMP-123456')));
      },
    );

    test(
      'a policy rule wins over a default rule matching the same text (#309)',
      () async {
        final ext = GovernanceExtension.create(
          _policy(
            allow: ['t'],
            rules: [
              RedactionRule.fromTrusted(
                name: 'corporate-email',
                pattern: r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
                replacement: '[POLICY:email]',
              ),
            ],
          ),
        );
        final out = await ext.afterToolCall!(
          _after('t', _result([const TextBlock('mail a@b.com now')])),
        );
        final text = (out!.content!.single as TextBlock).text;
        expect(text, contains('[POLICY:email]'));
        expect(text, isNot(contains('[REDACTED:email]')));
      },
    );

    test('an oversized result is stored and referenced (SC-007)', () async {
      final artifacts = InMemoryAgentArtifactPort();
      final ext = GovernanceExtension.create(
        _policy(allow: ['t'], threshold: 4),
        artifacts: artifacts,
      );
      final out = await ext.afterToolCall!(
        _after('t', _result([const TextBlock('123456')])),
      );
      expect(out, isNotNull);
      final text = (out!.content!.single as TextBlock).text;
      expect(text, contains('oversized'));
      expect(text, isNot(contains('123456')));
    });

    test('a stored oversized artifact round-trips to the raw text', () async {
      final artifacts = InMemoryAgentArtifactPort();
      final ext = GovernanceExtension.create(
        _policy(allow: ['t'], threshold: 4),
        artifacts: artifacts,
      );
      const raw = 'the original tool output';
      final out = await ext.afterToolCall!(
        _after('t', _result([const TextBlock(raw)])),
      );
      final ref = out!.details as AgentArtifactRef;
      final stored = await artifacts.resolve(ref.id);
      expect(utf8.decode(stored!), raw);
      expect(stored, isNot(contains('TextBlock')));
    });

    test('details and terminate survive a redacted result (#337)', () async {
      final ext = GovernanceExtension.create(_policy(allow: ['t']));
      final details = {'k': 'v'};
      final out = await ext.afterToolCall!(
        AfterToolCallContext(
          toolCallId: 'c1',
          toolName: 't',
          args: const {},
          result: AgentToolResult<dynamic>(
            content: [const TextBlock('plain')],
            details: details,
            terminate: true,
          ),
        ),
      );
      expect(out!.details, same(details));
      expect(out.terminate, isTrue);
      // AgentToolResult (pi 0.2.0) carries no isError; leaving it null lets
      // pi keep the executed result's own flag.
      expect(out.isError, isNull);
    });

    test('malformed image base64 does not throw (#337)', () async {
      final ext = GovernanceExtension.create(
        _policy(allow: ['t'], threshold: 1),
      );
      final out = await ext.afterToolCall!(
        _after(
          't',
          _result([
            const ImageBlock(base64Data: '!!!', mediaType: 'image/png'),
          ]),
        ),
      );
      expect(out, isNotNull);
    });

    test(
      'mixed text/image inline routing does not utf8-throw (#337)',
      () async {
        final artifacts = InMemoryAgentArtifactPort();
        final ext = GovernanceExtension.create(
          _policy(allow: ['t'], threshold: 5),
          artifacts: artifacts,
        );
        final out = await ext.afterToolCall!(
          _after(
            't',
            _result([
              const TextBlock('ok'),
              ImageBlock(
                base64Data: base64Encode([0xff, 0xfe, 0xfd]),
                mediaType: 'image/png',
              ),
            ]),
          ),
        );
        // _byteSize = 2 + 4 = 6 > 5; routed bytes = 2 + 3 = 5 <= 5 -> inline.
        expect(out!.content, hasLength(2));
        expect(out.content![0], isA<TextBlock>());
        expect(out.content![1], isA<ImageBlock>());
      },
    );
  });

  group('provider-request egress sanitization', () {
    test(
      'transformContext scrubs secret text before egress (FR-001)',
      () async {
        final ext = GovernanceExtension.create(
          _policy(allow: ['t']),
          scrubber: SecretScrubber.defaults(),
        );
        final out = await ext.transformContext!([
          UserMessage.text('key $awsKey'),
        ]);
        final text =
            ((out.single as UserMessage).content.single as TextBlock).text;
        expect(text, isNot(contains(awsKey)));
        expect(text, contains('[REDACTED:aws-access-key-id]'));
      },
    );

    test('transformContext applies a policy redaction rule (#309)', () async {
      final ext = GovernanceExtension.create(
        _policy(
          allow: ['t'],
          rules: [
            RedactionRule.fromTrusted(
              name: 'employee-id',
              pattern: r'EMP-\d{6}',
              replacement: '[redacted-employee-id]',
            ),
          ],
        ),
      );
      final out = await ext.transformContext!([
        UserMessage.text('badge EMP-123456'),
      ]);
      final text =
          ((out.single as UserMessage).content.single as TextBlock).text;
      expect(text, contains('[redacted-employee-id]'));
      expect(text, isNot(contains('EMP-123456')));
    });

    test(
      'a scrubber failure throws (no egress) and records failClosed',
      () async {
        final telemetry = InMemoryAgentTelemetryPort();
        final ext = GovernanceExtension.create(
          _policy(allow: ['t']),
          telemetry: telemetry,
          scrubber: _ThrowingScrubber(),
        );
        expect(
          () => ext.transformContext!([UserMessage.text('x')]),
          throwsA(isA<SecretScrubberError>()),
        );
        expect(
          telemetry.events.any((e) => e.attributes['outcome'] == 'failClosed'),
          isTrue,
        );
      },
    );

    test(
      'a transform with no scrubbed message records allow, not redact',
      () async {
        final telemetry = InMemoryAgentTelemetryPort();
        final ext = GovernanceExtension.create(
          _policy(allow: ['t']),
          telemetry: telemetry,
          scrubber: SecretScrubber.defaults(),
        );
        await ext.transformContext!([UserMessage.text('ordinary text')]);
        final outcomes = telemetry.events
            .where((e) => e.attributes['phase'] == 'provider-request')
            .map((e) => e.attributes['outcome'])
            .toList();
        expect(outcomes, ['allow']);
        expect(telemetry.events.single.attributes['redacted'], isFalse);
      },
    );

    test(
      'a transform that redacts a message records redact with redacted=true',
      () async {
        final telemetry = InMemoryAgentTelemetryPort();
        final ext = GovernanceExtension.create(
          _policy(allow: ['t']),
          telemetry: telemetry,
          scrubber: SecretScrubber.defaults(),
        );
        await ext.transformContext!([UserMessage.text('key $awsKey')]);
        expect(
          telemetry.events.any(
            (e) =>
                e.attributes['phase'] == 'provider-request' &&
                e.attributes['outcome'] == 'redact' &&
                e.attributes['redacted'] == true,
          ),
          isTrue,
        );
      },
    );
  });

  group('message-variant egress scrubbing (#337)', () {
    test('ThinkingBlock text is redacted', () async {
      final telemetry = InMemoryAgentTelemetryPort();
      final ext = GovernanceExtension.create(
        _policy(allow: ['t']),
        telemetry: telemetry,
      );
      final out = await ext.transformContext!([
        AssistantMessage(content: [ThinkingBlock('key $awsKey')]),
      ]);
      final thinking =
          (out.single as AssistantMessage).content.single as ThinkingBlock;
      expect(thinking.text, isNot(contains(awsKey)));
      expect(thinking.text, contains('[REDACTED:aws-access-key-id]'));
      expect(
        telemetry.events.any(
          (e) =>
              e.attributes['phase'] == 'provider-request' &&
              e.attributes['outcome'] == 'redact',
        ),
        isTrue,
      );
    });

    test('ToolCallBlock arguments are redacted recursively', () async {
      final ext = GovernanceExtension.create(_policy(allow: ['t']));
      final out = await ext.transformContext!([
        AssistantMessage(
          content: [
            ToolCallBlock(
              id: 'call-1',
              name: 't',
              arguments: {
                'query': 'key $awsKey',
                'nested': {
                  'list': ['plain', 'token $awsKey'],
                },
                'count': 3,
              },
            ),
          ],
        ),
      ]);
      final call =
          (out.single as AssistantMessage).content.single as ToolCallBlock;
      expect(call.id, 'call-1');
      expect(call.name, 't');
      expect(call.arguments['query'], isNot(contains(awsKey)));
      final nested = call.arguments['nested'] as Map;
      final list = nested['list'] as List;
      expect(list[0], 'plain');
      expect(list[1], isNot(contains(awsKey)));
      expect(call.arguments['count'], 3);
    });

    test('CustomMessage display and data leaves are redacted', () async {
      final ext = GovernanceExtension.create(_policy(allow: ['t']));
      final out = await ext.transformContext!([
        CustomMessage(
          type: 'note',
          display: 'key $awsKey',
          data: {
            'note': 'key $awsKey',
            'nested': {'deep': 'key $awsKey', 'count': 3},
            'count': 7,
            'flags': [true, 'key $awsKey'],
          },
        ),
      ]);
      final custom = out.single as CustomMessage;
      expect(custom.type, 'note');
      expect(custom.display, isNot(contains(awsKey)));
      expect(custom.data['note'], isNot(contains(awsKey)));
      expect((custom.data['nested'] as Map)['deep'], isNot(contains(awsKey)));
      // A rebuilt map keeps its non-string leaves typed.
      expect((custom.data['nested'] as Map)['count'], 3);
      expect(custom.data['count'], 7);
      expect((custom.data['flags'] as List)[0], true);
      expect((custom.data['flags'] as List)[1], isNot(contains(awsKey)));
    });

    test('untouched payloads keep their instances and runtime types', () async {
      final ext = GovernanceExtension.create(_policy(allow: ['t']));
      final typedMap = <String, int>{'n': 1};
      final typedList = <String>['a', 'b'];
      final data = <String, dynamic>{
        'typedMap': typedMap,
        'typedList': typedList,
        'nested': <String, dynamic>{
          'inner': <int>[1, 2],
        },
      };
      final options = <String, num>{'x': 1};
      final paths = <String>['p'];
      final arguments = <String, dynamic>{'options': options, 'paths': paths};
      final out = await ext.transformContext!([
        CustomMessage(type: 'note', display: 'plain', data: data),
        AssistantMessage(
          content: [ToolCallBlock(id: 'c', name: 't', arguments: arguments)],
        ),
      ]);

      final custom = out[0] as CustomMessage;
      expect(identical(custom.data, data), isTrue);
      expect(identical(custom.data['typedMap'], typedMap), isTrue);
      expect(identical(custom.data['typedList'], typedList), isTrue);
      expect(custom.data['typedMap'], isA<Map<String, int>>());
      expect(custom.data['typedList'], isA<List<String>>());
      expect((custom.data['nested'] as Map)['inner'], isA<List<int>>());

      final call = (out[1] as AssistantMessage).content.single as ToolCallBlock;
      expect(identical(call.arguments, arguments), isTrue);
      expect(identical(call.arguments['options'], options), isTrue);
      expect(identical(call.arguments['paths'], paths), isTrue);
      expect(
        () => call.arguments['options'] as Map<String, num>,
        returnsNormally,
      );
      expect(() => call.arguments['paths'] as List<String>, returnsNormally);
    });

    test(
      'CustomMessage data keys are redacted; tool argument keys are not',
      () async {
        final ext = GovernanceExtension.create(_policy(allow: ['t']));
        final out = await ext.transformContext!([
          CustomMessage(
            type: 'note',
            display: 'plain',
            data: {
              'key $awsKey': 'v',
              'nested': {'inner $awsKey': 'w'},
            },
          ),
          AssistantMessage(
            content: [
              ToolCallBlock(
                id: 'c',
                name: 't',
                arguments: {'param $awsKey': 'v'},
              ),
            ],
          ),
        ]);

        final custom = out[0] as CustomMessage;
        expect(custom.data.keys.join(), isNot(contains(awsKey)));
        expect(
          (custom.data['nested'] as Map).keys.join(),
          isNot(contains(awsKey)),
        );

        final call =
            (out[1] as AssistantMessage).content.single as ToolCallBlock;
        expect(call.arguments.keys.single, 'param $awsKey');
      },
    );
  });
}

/// A [SecretScrubber] whose [scrub] always throws, to exercise fail-closed.
class _ThrowingScrubber extends SecretScrubber {
  _ThrowingScrubber()
    : super(
        rules: [
          RedactionRule.fromTrusted(
            name: 'x',
            pattern: r'.*',
            replacement: 'y',
          ),
        ],
      );

  @override
  String scrub(String payload) =>
      throw const SecretScrubberError('forced failure');
}

/// An [AgentApprovalPort] that answers only after [delay].
class _SlowApprovalPort implements AgentApprovalPort {
  final Duration delay;
  _SlowApprovalPort(this.delay);

  @override
  Future<ApprovalDecision> request(AgentApprovalRequest request) =>
      Future.delayed(delay, () => ApprovalDecision.approved);
}
