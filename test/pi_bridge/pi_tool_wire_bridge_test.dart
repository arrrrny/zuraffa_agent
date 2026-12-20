// PiToolWireBridge tests (issue #210, ZAG-006).
//
// The bridge is the trust boundary between an LLM's JSON tool arguments and a
// Zuraffa use case: every call crosses the intent's fromWire decode, the
// approval policy, and a child ZfaContext before any side effect runs. These
// tests pin the four contracts the issue names:
//
//  * malformed LLM JSON -> a structured FieldViolation tool error (isError),
//    with no executor call;
//  * an unknown tool is denied by default;
//  * ToolApprovalPolicy.askUser pauses until approve/reject resolves it, and
//    the pause is cancellable through the ZfaContext;
//  * a successful call propagates a child context and records the execution.
import 'dart:async';

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart'
    show AppFailure, Result, ZfaContext;
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// A stand-in for a generated `@ZorphyIntent` leaf.
class _NavigateIntent implements ZorphyIntentBase {
  const _NavigateIntent(this.url);

  final String url;
}

/// The descriptor a generated intent would carry: name, replay decision and
/// the fromWire trust boundary.
class _NavigateDescriptor implements ZorphyIntentDescriptor<_NavigateIntent> {
  const _NavigateDescriptor();

  @override
  String get intentName => 'NavigateUrlIntent';

  @override
  bool get replaySafe => true;

  @override
  String get discriminator => 'kind';

  @override
  ZorphyBoundaryResult<_NavigateIntent> fromWire(Map<String, Object?> raw) {
    final url = raw['url'];
    if (url is! String || url.isEmpty) {
      return BoundaryErr<_NavigateIntent>(
        targetType: 'NavigateUrlIntent',
        violations: [
          FieldViolation(
            path: '/url',
            expected: 'non-empty String',
            actual: '$url',
          ),
        ],
      );
    }
    return BoundaryOk(_NavigateIntent(url));
  }

  @override
  ZorphyBoundaryResult<_NavigateIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) => fromWire(raw);
}

String _text(AgentToolResult<PiToolWireDetails> result) =>
    result.content.whereType<TextBlock>().map((block) => block.text).join('\n');

void main() {
  late List<_NavigateIntent> executed;
  late List<ZfaContext> contexts;
  late List<AgentRunPhase> phases;
  late List<ToolExecutionRecord> records;

  PiWireTool navigateTool({
    ToolApprovalPolicy approval = const ToolApprovalAuto(),
    Result<Object?, AppFailure> Function(_NavigateIntent intent)? outcome,
  }) {
    return PiWireTool.useCase<_NavigateIntent>(
      name: 'browser_navigate',
      description: 'Navigate the active tab to a URL.',
      parameters: const {
        'type': 'object',
        'properties': {
          'url': {'type': 'string'},
        },
        'required': ['url'],
      },
      intent: const _NavigateDescriptor(),
      approval: approval,
      execute: (intent, ctx) async {
        executed.add(intent);
        contexts.add(ctx);
        return outcome?.call(intent) ??
            Result<Object?, AppFailure>.ok('navigated to ${intent.url}');
      },
    );
  }

  PiToolWireBridge bridge({
    List<PiWireTool> tools = const [],
    Duration approvalDeadline = const Duration(minutes: 5),
    AgentApprovalPort? approvalPort,
  }) {
    return PiToolWireBridge(
      tools: tools,
      sessionId: 'session-1',
      turnIndex: 3,
      approvalDeadline: approvalDeadline,
      approvalPort: approvalPort,
      onRunPhase: phases.add,
      onToolExecution: records.add,
    );
  }

  setUp(() {
    executed = [];
    contexts = [];
    phases = [];
    records = [];
  });

  group('fromWire validation', () {
    test(
      'malformed arguments become a structured FieldViolation error',
      () async {
        final b = bridge(tools: [navigateTool()]);

        final result = await b.invoke(
          name: 'browser_navigate',
          toolCallId: 'call-1',
          arguments: const {'url': 42},
          context: ZfaContext.root(),
        );

        expect(result.details.isError, isTrue);
        final text = _text(result);
        expect(text, contains('/url'));
        expect(text, contains('non-empty String'));
        expect(text, contains('42'));
        expect(executed, isEmpty, reason: 'no side effect before validation');
        expect(records.single.isError, isTrue);
        expect(records.single.arguments, {'url': 42});
      },
    );

    test('valid arguments cross the boundary and execute', () async {
      final b = bridge(tools: [navigateTool()]);
      final ctx = ZfaContext.root(traceId: 'trace-210');

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-2',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ctx,
      );

      expect(result.details.isError, isFalse);
      expect(_text(result), 'navigated to https://zuraffa.com');
      expect(executed.single.url, 'https://zuraffa.com');
      expect(contexts.single.traceId, 'trace-210');
      expect(
        contexts.single.spanId,
        isNot('trace-210'),
        reason: 'execution runs in a child span',
      );
      expect(records.single.isError, isFalse);
      expect(records.single.toolName, 'browser_navigate');
    });

    test('an undeclared argument never reaches the executor', () async {
      final b = bridge(tools: [navigateTool()]);

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-14',
        arguments: const {'url': 'https://zuraffa.com', 'injected': true},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isTrue);
      expect(_text(result), contains('injected'));
      expect(executed, isEmpty, reason: 'no side effect for an extra field');
    });
  });

  group('abort signal', () {
    test('toPiTools threads pi\'s isAborted into the call', () async {
      final b = bridge(tools: [navigateTool()]);
      final piTool = b.toPiTools(context: ZfaContext.root()).single;

      // The mounted tool is typed at the wire, never `dynamic` (ZFA011).
      expect(piTool, isA<AgentTool<Object?, PiToolWireDetails>>());

      final result = await piTool.execute('call-aborted', const {
        'url': 'https://zuraffa.com',
      }, isAborted: () => true);

      expect(result.details.isError, isTrue);
      expect(_text(result), contains('aborted'));
      expect(executed, isEmpty);
    });

    test('an aborted invoke returns an error without executing', () async {
      final b = bridge(tools: [navigateTool()]);

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-aborted-direct',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
        isAborted: () => true,
      );

      expect(result.details.isError, isTrue);
      expect(executed, isEmpty);
    });

    test('isAborted is re-checked before execution', () async {
      var aborted = false;
      final b = bridge(
        tools: [
          navigateTool(
            approval: ToolApprovalAsk.fromTrusted(
              toolNames: ['browser_navigate'],
            ),
          ),
        ],
        approvalPort: _AbortOnRequestApprovalPort(() => aborted = true),
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-abort-mid',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
        isAborted: () => aborted,
      );

      expect(result.details.isError, isTrue);
      expect(_text(result), contains('aborted before execution'));
      expect(executed, isEmpty);
    });
  });

  group('default deny', () {
    test('an unknown tool never executes', () async {
      final b = bridge(tools: [navigateTool()]);

      final result = await b.invoke(
        name: 'browser_teleport',
        toolCallId: 'call-3',
        arguments: const {},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isTrue);
      expect(_text(result), contains('browser_teleport'));
      expect(_text(result), contains('not registered'));
      expect(executed, isEmpty);
    });

    test('an explicit deny policy blocks the tool', () async {
      final b = bridge(
        tools: [
          navigateTool(
            approval: ToolApprovalDeny.fromTrusted(reason: 'not allowed'),
          ),
        ],
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-4',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isTrue);
      expect(_text(result), contains('denied'));
      expect(executed, isEmpty);
    });
  });

  group('ToolApprovalPolicy.askUser', () {
    test('pauses, then approves into execution', () async {
      final b = bridge(
        tools: [
          navigateTool(
            approval: ToolApprovalAsk.fromTrusted(
              toolNames: ['browser_navigate'],
            ),
          ),
        ],
      );

      final pending = b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-5',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );
      await Future<void>.delayed(Duration.zero);

      expect(b.pendingApprovals, {'call-5'});
      expect(phases.whereType<AgentRunPhaseAwaitingApproval>(), isNotEmpty);
      expect(phases.whereType<AgentRunPhaseAwaitingApproval>().single.args, {
        'url': 'https://zuraffa.com',
      });
      expect(executed, isEmpty, reason: 'nothing runs while paused');

      b.approve('call-5');
      final result = await pending;

      expect(result.details.isError, isFalse);
      expect(result.details.approved, isTrue);
      expect(executed.single.url, 'https://zuraffa.com');
      expect(b.pendingApprovals, isEmpty);
    });

    test('rejects without executing', () async {
      final b = bridge(
        tools: [
          navigateTool(
            approval: ToolApprovalAsk.fromTrusted(
              toolNames: ['browser_navigate'],
            ),
          ),
        ],
      );

      final pending = b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-6',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );
      await Future<void>.delayed(Duration.zero);

      b.reject('call-6', reason: 'not in this tab');
      final result = await pending;

      expect(result.details.isError, isTrue);
      expect(result.details.approved, isFalse);
      expect(_text(result), contains('rejected'));
      expect(_text(result), contains('not in this tab'));
      expect(executed, isEmpty);
    });

    test('the pause is cancellable through the ZfaContext', () async {
      final b = bridge(
        tools: [
          navigateTool(
            approval: ToolApprovalAsk.fromTrusted(
              toolNames: ['browser_navigate'],
            ),
          ),
        ],
      );
      final ctx = ZfaContext.root();

      final pending = b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-7',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ctx,
      );
      await Future<void>.delayed(Duration.zero);

      ctx.cancellation.cancel('operator cancelled');
      final result = await pending;

      expect(result.details.isError, isTrue);
      expect(executed, isEmpty);
      expect(b.pendingApprovals, isEmpty);
    });

    test('an unanswered gate expires at the deadline', () async {
      final b = bridge(
        approvalDeadline: Duration.zero,
        tools: [
          navigateTool(
            approval: ToolApprovalAsk.fromTrusted(
              toolNames: ['browser_navigate'],
            ),
          ),
        ],
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-15',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isTrue);
      expect(result.details.approved, isFalse);
      expect(_text(result), contains('not approved within'));
      expect(executed, isEmpty);
      expect(b.pendingApprovals, isEmpty);
    });

    test('approve and reject on an unknown id are no-ops', () {
      final b = bridge();

      b.approve('missing');
      b.reject('missing', reason: 'nothing parked');

      expect(b.pendingApprovals, isEmpty);
    });

    test('a wired AgentApprovalPort presents the gate', () async {
      final port = InMemoryAgentApprovalPort();
      final b = bridge(
        approvalPort: port,
        tools: [
          navigateTool(
            approval: ToolApprovalAsk.fromTrusted(
              toolNames: ['browser_navigate'],
            ),
          ),
        ],
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-16',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );

      expect(port.requests.single.id, startsWith('browser_navigate#'));
      expect(port.requests.single.prompt, contains('low-tier'));
      expect(result.details.isError, isFalse);
      expect(result.details.approved, isTrue);
      expect(executed.single.url, 'https://zuraffa.com');
      expect(b.pendingApprovals, isEmpty);
    });

    test('a wired port that denies rejects without executing', () async {
      final port = InMemoryAgentApprovalPort(decision: ApprovalDecision.denied);
      final b = bridge(
        approvalPort: port,
        tools: [
          navigateTool(
            approval: ToolApprovalAsk.fromTrusted(
              toolNames: ['browser_navigate'],
            ),
          ),
        ],
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-17',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isTrue);
      expect(result.details.approved, isFalse);
      expect(_text(result), contains('rejected by the operator'));
      expect(executed, isEmpty);
    });

    test('a wired port that never answers expires the gate', () async {
      final b = bridge(
        approvalPort: _SilentApprovalPort(),
        approvalDeadline: const Duration(milliseconds: 5),
        tools: [
          navigateTool(
            approval: ToolApprovalAsk.fromTrusted(
              toolNames: ['browser_navigate'],
            ),
          ),
        ],
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-18',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isTrue);
      expect(result.details.approved, isFalse);
      expect(_text(result), contains('not approved within'));
      expect(executed, isEmpty);
    });
  });

  group('BuiltinPiUseCaseTools', () {
    test('a missing required field is a structured violation', () async {
      final calls = <Map<String, Object?>>[];
      final b = PiToolWireBridge(
        tools: BuiltinPiUseCaseTools.all(
          execute: (tool, arguments, ctx) async {
            calls.add(arguments);
            return Result<Object?, AppFailure>.ok('done');
          },
        ),
      );

      final result = await b.invoke(
        name: 'read',
        toolCallId: 'call-9',
        arguments: const {'limit': 10},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isTrue);
      expect(_text(result), contains('/path'));
      expect(_text(result), contains('String'));
      expect(calls, isEmpty);
    });

    test('an undeclared field is rejected, not forwarded', () async {
      final calls = <Map<String, Object?>>[];
      final b = PiToolWireBridge(
        tools: BuiltinPiUseCaseTools.all(
          execute: (tool, arguments, ctx) async {
            calls.add(arguments);
            return Result<Object?, AppFailure>.ok('done');
          },
        ),
      );

      final result = await b.invoke(
        name: 'bash',
        toolCallId: 'call-10',
        arguments: const {'command': 'ls', 'rm': '-rf'},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isTrue);
      expect(_text(result), contains('/rm'));
      expect(calls, isEmpty);
    });

    test('valid arguments reach the host executor', () async {
      final calls = <(String, Map<String, Object?>)>[];
      final b = PiToolWireBridge(
        tools: BuiltinPiUseCaseTools.all(
          execute: (tool, arguments, ctx) async {
            calls.add((tool, arguments));
            return Result<Object?, AppFailure>.ok('file contents');
          },
        ),
      );

      final pending = b.invoke(
        name: 'read',
        toolCallId: 'call-11',
        arguments: const {'path': 'lib/main.dart', 'limit': 5},
        context: ZfaContext.root(),
      );
      await Future<void>.delayed(Duration.zero);
      b.approve('call-11');
      final result = await pending;

      expect(result.details.isError, isFalse);
      expect(_text(result), 'file contents');
      expect(calls.single.$1, 'read');
      expect(calls.single.$2, {'path': 'lib/main.dart', 'limit': 5});
    });

    test('non-positive bounds are rejected before the executor', () async {
      final calls = <Map<String, Object?>>[];
      final b = PiToolWireBridge(
        tools: BuiltinPiUseCaseTools.all(
          execute: (tool, arguments, ctx) async {
            calls.add(arguments);
            return Result<Object?, AppFailure>.ok('done');
          },
        ),
      );

      const cases = <(String, Map<String, Object?>, String)>[
        ('read', {'path': 'lib/main.dart', 'offset': 0}, '/offset'),
        ('read', {'path': 'lib/main.dart', 'offset': -1}, '/offset'),
        ('read', {'path': 'lib/main.dart', 'limit': 0}, '/limit'),
        ('read', {'path': 'lib/main.dart', 'limit': -1}, '/limit'),
        ('bash', {'command': 'ls', 'timeout': 0}, '/timeout'),
        ('bash', {'command': 'ls', 'timeout': -5}, '/timeout'),
      ];

      for (final (index, (tool, arguments, field)) in cases.indexed) {
        final id = 'call-bounds-$index';
        final pending = b.invoke(
          name: tool,
          toolCallId: id,
          arguments: arguments,
          context: ZfaContext.root(),
        );
        // Pre-fix the invalid payload passes decode and parks on approval;
        // approving lets it reach the executor, which the assertions catch.
        await Future<void>.delayed(Duration.zero);
        b.approve(id);
        final result = await pending;

        expect(result.details.isError, isTrue, reason: '$arguments');
        expect(_text(result), contains(field), reason: '$arguments');
      }
      expect(calls, isEmpty);
    });

    test('empty path and command are rejected', () async {
      final calls = <Map<String, Object?>>[];
      final b = PiToolWireBridge(
        tools: BuiltinPiUseCaseTools.all(
          execute: (tool, arguments, ctx) async {
            calls.add(arguments);
            return Result<Object?, AppFailure>.ok('done');
          },
        ),
      );

      const cases = <(String, Map<String, Object?>, String)>[
        ('read', {'path': ''}, '/path'),
        ('bash', {'command': ''}, '/command'),
      ];

      for (final (index, (tool, arguments, field)) in cases.indexed) {
        final id = 'call-empty-$index';
        final pending = b.invoke(
          name: tool,
          toolCallId: id,
          arguments: arguments,
          context: ZfaContext.root(),
        );
        await Future<void>.delayed(Duration.zero);
        b.approve(id);
        final result = await pending;

        expect(result.details.isError, isTrue, reason: '$arguments');
        expect(_text(result), contains(field), reason: '$arguments');
      }
      expect(calls, isEmpty);
    });

    test('NUL bytes in path and command are rejected', () async {
      final calls = <Map<String, Object?>>[];
      final b = PiToolWireBridge(
        tools: BuiltinPiUseCaseTools.all(
          execute: (tool, arguments, ctx) async {
            calls.add(arguments);
            return Result<Object?, AppFailure>.ok('done');
          },
        ),
      );

      const cases = <(String, Map<String, Object?>, String)>[
        ('read', {'path': 'lib/\u0000main.dart'}, '/path'),
        ('bash', {'command': 'ls\u0000rm'}, '/command'),
      ];

      for (final (index, (tool, arguments, field)) in cases.indexed) {
        final id = 'call-nul-$index';
        final pending = b.invoke(
          name: tool,
          toolCallId: id,
          arguments: arguments,
          context: ZfaContext.root(),
        );
        await Future<void>.delayed(Duration.zero);
        b.approve(id);
        final result = await pending;

        expect(result.details.isError, isTrue, reason: '$arguments');
        expect(_text(result), contains(field), reason: '$arguments');
      }
      expect(calls, isEmpty);
    });

    test('the catalog mounts side-effecting tools at their risk tier', () {
      final tools = {
        for (final tool in BuiltinPiUseCaseTools.all(
          execute: (tool, arguments, ctx) async =>
              Result<Object?, AppFailure>.ok('done'),
        ))
          tool.name: tool,
      };

      expect(tools['read']!.riskTier, RiskTier.low);
      expect(tools['write']!.riskTier, RiskTier.high);
      expect(tools['edit']!.riskTier, RiskTier.high);
      expect(tools['bash']!.riskTier, RiskTier.critical);
    });
  });

  group('neutral tool mount (browser tool pack seam)', () {
    test(
      'a pack-shaped tool mounts and receives validated arguments',
      () async {
        final invocations = <Map<String, Object?>>[];
        final b = bridge(
          tools: [
            PiWireTool.mountable<_NavigateIntent>(
              name: 'browser_navigate',
              description: 'Navigate the active tab to a URL.',
              parameters: const {
                'type': 'object',
                'properties': {
                  'url': {'type': 'string'},
                },
              },
              intent: const _NavigateDescriptor(),
              invoke: (raw, ctx) async {
                invocations.add(raw);
                return Result<Object?, AppFailure>.ok('mounted');
              },
            ),
          ],
        );

        final result = await b.invoke(
          name: 'browser_navigate',
          toolCallId: 'call-12',
          arguments: const {'url': 'https://zuraffa.com'},
          context: ZfaContext.root(),
        );

        expect(result.details.isError, isFalse);
        expect(_text(result), 'mounted');
        expect(invocations.single, {'url': 'https://zuraffa.com'});
      },
    );

    test('mount replaces a same-named tool', () async {
      final b = bridge(tools: [navigateTool()]);
      var replaced = false;
      b.mount(
        PiWireTool.useCase<_NavigateIntent>(
          name: 'browser_navigate',
          description: 'Replacement.',
          parameters: const {'type': 'object'},
          intent: const _NavigateDescriptor(),
          execute: (intent, ctx) async {
            replaced = true;
            return Result<Object?, AppFailure>.ok('replaced');
          },
        ),
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-17',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );

      expect(b.tools.length, 1);
      expect(replaced, isTrue);
      expect(executed, isEmpty, reason: 'the original tool was replaced');
      expect(_text(result), 'replaced');
    });

    test('the mounted tool still cannot bypass fromWire', () async {
      final invocations = <Map<String, Object?>>[];
      final b = bridge(
        tools: [
          PiWireTool.mountable<_NavigateIntent>(
            name: 'browser_navigate',
            description: 'Navigate the active tab to a URL.',
            parameters: const {'type': 'object'},
            intent: const _NavigateDescriptor(),
            invoke: (raw, ctx) async {
              invocations.add(raw);
              return Result<Object?, AppFailure>.ok('mounted');
            },
          ),
        ],
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-13',
        arguments: const {'url': ''},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isTrue);
      expect(invocations, isEmpty);
    });
  });

  group('execution result', () {
    test('a typed failure is surfaced as an error result', () async {
      final b = bridge(
        tools: [
          navigateTool(
            outcome: (_) => Result<Object?, AppFailure>.err(
              AppFailure.notFound(message: 'tab disappeared'),
            ),
          ),
        ],
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-8',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isTrue);
      expect(_text(result), contains('tab disappeared'));
      expect(records.single.isError, isTrue);
      expect(records.single.output, contains('tab disappeared'));
    });

    test('a structured result is JSON-encoded for the model', () async {
      final b = bridge(
        tools: [
          navigateTool(
            outcome: (_) => Result<Object?, AppFailure>.ok({
              'url': 'https://zuraffa.com',
              'ok': true,
            }),
          ),
        ],
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-19',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );

      expect(_text(result), '{"url":"https://zuraffa.com","ok":true}');
      expect(records.single.output, '{"url":"https://zuraffa.com","ok":true}');
    });

    test(
      'a throwing executor becomes an error result, never a crash',
      () async {
        final b = bridge(
          tools: [
            PiWireTool.useCase<_NavigateIntent>(
              name: 'browser_navigate',
              description: 'Throws.',
              parameters: const {'type': 'object'},
              intent: const _NavigateDescriptor(),
              execute: (intent, ctx) async => throw StateError('boom'),
            ),
          ],
        );

        final result = await b.invoke(
          name: 'browser_navigate',
          toolCallId: 'call-18',
          arguments: const {'url': 'https://zuraffa.com'},
          context: ZfaContext.root(),
        );

        expect(result.details.isError, isTrue);
        expect(_text(result), contains('boom'));
        expect(records.single.isError, isTrue);
      },
    );
  });

  group('result rendering', () {
    PiWireTool descriptorTool(ZorphyIntentDescriptor<_NavigateIntent> intent) =>
        PiWireTool.useCase<_NavigateIntent>(
          name: 'browser_navigate',
          description: 'Navigate the active tab to a URL.',
          parameters: const {
            'type': 'object',
            'properties': {
              'url': {'type': 'string'},
            },
            'required': ['url'],
          },
          intent: intent,
          execute: (intent, ctx) async {
            executed.add(intent);
            return Result<Object?, AppFailure>.ok('navigated to ${intent.url}');
          },
        );

    test(
      'a decode refusal without violations says the payload did not decode',
      () async {
        final b = bridge(
          tools: [descriptorTool(const _EmptyViolationsDescriptor())],
        );

        final result = await b.invoke(
          name: 'browser_navigate',
          toolCallId: 'call-20',
          arguments: const {'url': 'https://zuraffa.com'},
          context: ZfaContext.root(),
        );

        expect(result.details.isError, isTrue);
        expect(_text(result), contains('the payload did not decode'));
        expect(executed, isEmpty);
      },
    );

    test('a throwing decoder becomes an error result, never a crash', () async {
      final b = bridge(tools: [descriptorTool(const _ThrowingDescriptor())]);

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-21',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isTrue);
      expect(_text(result), contains('failed unexpectedly'));
      expect(_text(result), contains('decoder blew up'));
      expect(executed, isEmpty);
    });

    test('a scalar result is rendered by its toString', () async {
      final b = bridge(
        tools: [
          navigateTool(outcome: (_) => Result<Object?, AppFailure>.ok(42)),
        ],
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-22',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isFalse);
      expect(_text(result), '42');
    });

    test('a map JSON cannot encode falls back to its toString', () async {
      final unencodable = <String, Object?>{
        's': <int>{1, 2},
      };
      final b = bridge(
        tools: [navigateTool(outcome: (_) => Result.ok(unencodable))],
      );

      final result = await b.invoke(
        name: 'browser_navigate',
        toolCallId: 'call-23',
        arguments: const {'url': 'https://zuraffa.com'},
        context: ZfaContext.root(),
      );

      expect(result.details.isError, isFalse);
      expect(_text(result), unencodable.toString());
    });
  });
}

/// An approval port that presents nothing: the gate must expire it.
final class _SilentApprovalPort implements AgentApprovalPort {
  @override
  Future<ApprovalDecision> request(AgentApprovalRequest request) =>
      Completer<ApprovalDecision>().future;
}

/// Approves every request, flipping [onRequest] first: lets a test abort the
/// call from inside the approval gate.
final class _AbortOnRequestApprovalPort implements AgentApprovalPort {
  _AbortOnRequestApprovalPort(this.onRequest);

  final void Function() onRequest;

  @override
  Future<ApprovalDecision> request(AgentApprovalRequest request) async {
    onRequest();
    return ApprovalDecision.approved;
  }
}

/// A descriptor whose decode refuses without naming a field violation.
final class _EmptyViolationsDescriptor
    implements ZorphyIntentDescriptor<_NavigateIntent> {
  const _EmptyViolationsDescriptor();

  @override
  String get intentName => 'NavigateUrlIntent';

  @override
  bool get replaySafe => true;

  @override
  String get discriminator => 'kind';

  @override
  ZorphyBoundaryResult<_NavigateIntent> fromWire(Map<String, Object?> raw) =>
      const BoundaryErr<_NavigateIntent>(
        targetType: 'NavigateUrlIntent',
        violations: [],
      );

  @override
  ZorphyBoundaryResult<_NavigateIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) => fromWire(raw);
}

/// A descriptor whose decode throws: the bridge must contain it.
final class _ThrowingDescriptor
    implements ZorphyIntentDescriptor<_NavigateIntent> {
  const _ThrowingDescriptor();

  @override
  String get intentName => 'NavigateUrlIntent';

  @override
  bool get replaySafe => true;

  @override
  String get discriminator => 'kind';

  @override
  ZorphyBoundaryResult<_NavigateIntent> fromWire(Map<String, Object?> raw) =>
      throw StateError('decoder blew up');

  @override
  ZorphyBoundaryResult<_NavigateIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) => fromWire(raw);
}
