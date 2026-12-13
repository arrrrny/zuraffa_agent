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
import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa/zuraffa.dart' show AppFailure, Result, ZfaContext;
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
      execute: (intent, raw, ctx) async {
        executed.add(intent);
        contexts.add(ctx);
        return outcome?.call(intent) ??
            Result<Object?, AppFailure>.ok('navigated to ${intent.url}');
      },
    );
  }

  PiToolWireBridge bridge({
    List<PiWireTool> tools = const [],
    ToolApprovalPolicy approval = const ToolApprovalAuto(),
  }) {
    return PiToolWireBridge(
      tools: tools,
      sessionId: 'session-1',
      turnIndex: 3,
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
  });
}
