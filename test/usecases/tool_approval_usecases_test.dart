// Tool approval use cases (issue #218, ZAG-009).
//
// ApproveToolUseCase / RejectToolUseCase are the intent-driven entry points
// that resolve a pending `ToolApprovalAsk` gate parked on PiToolWireBridge,
// so a zuraffa_ui approval card (or a CLI prompt) can resume or reject a
// `bash` / `write` / `browser_click` call without touching the bridge
// directly. With `rememberForSession` the decision is promoted to a rule:
// later calls of the same tool skip the gate (approve) or are denied
// outright (reject).
import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa/zuraffa.dart' show AppFailure, Result, ZfaContext;
import 'package:zuraffa_agent/zuraffa_agent.dart';

final class _CommandIntent implements ZorphyIntentBase {
  const _CommandIntent(this.command);

  final String command;
}

String _text(AgentToolResult<PiToolWireDetails> result) =>
    result.content.whereType<TextBlock>().map((block) => block.text).join('\n');

void main() {
  late List<String> executed;

  PiWireTool bashTool() => PiWireTool(
    name: 'bash',
    description: 'Run a shell command.',
    parameters: const {
      'type': 'object',
      'properties': {
        'command': {'type': 'string'},
      },
      'required': ['command'],
    },
    decode: (raw) => BoundaryOk(_CommandIntent(raw['command']! as String)),
    execute: (decoded, arguments, ctx) async {
      final command = (decoded as _CommandIntent).command;
      executed.add(command);
      return Result<Object?, AppFailure>.ok('ran $command');
    },
    approval: ToolApprovalAsk.fromTrusted(toolNames: ['bash']),
  );

  PiToolWireBridge bridge() =>
      PiToolWireBridge(tools: [bashTool()], sessionId: 'session-1');

  Future<AgentToolResult<PiToolWireDetails>> start(
    PiToolWireBridge b,
    String toolCallId,
  ) async {
    final pending = b.invoke(
      name: 'bash',
      toolCallId: toolCallId,
      arguments: const {'command': 'ls'},
      context: ZfaContext.root(),
    );
    await Future<void>.delayed(Duration.zero);
    return pending;
  }

  setUp(() {
    executed = [];
  });

  group('ApproveToolUseCase', () {
    test('resolves a pending ask-user gate into execution', () async {
      final b = bridge();
      final pending = start(b, 'call-1');
      expect(b.pendingApprovals, {'call-1'});

      final outcome = await ApproveToolUseCase(bridge: b)
          .call(ApproveToolIntent(toolCallId: 'call-1'), ZfaContext.root());
      final result = await pending;

      expect(outcome.valueOrNull, isTrue);
      expect(result.details.isError, isFalse);
      expect(result.details.approved, isTrue);
      expect(executed, ['ls']);
      expect(b.pendingApprovals, isEmpty);
    });

    test('an intent for no pending gate resolves nothing', () async {
      final b = bridge();

      final outcome = await ApproveToolUseCase(bridge: b)
          .call(ApproveToolIntent(toolCallId: 'missing'), ZfaContext.root());

      expect(outcome.valueOrNull, isFalse);
      expect(b.pendingApprovals, isEmpty);
      expect(executed, isEmpty);
    });

    test(
      're-submitting an id after it was resolved resolves nothing',
      () async {
        final b = bridge();
        final pending = start(b, 'call-9');
        await ApproveToolUseCase(bridge: b)
            .call(ApproveToolIntent(toolCallId: 'call-9'), ZfaContext.root());
        await pending;

        final outcome = await ApproveToolUseCase(bridge: b)
            .call(ApproveToolIntent(toolCallId: 'call-9'), ZfaContext.root());

        expect(outcome.valueOrNull, isFalse);
        expect(executed, ['ls']);
      },
    );

    test('rememberForSession promotes the tool to auto-approval', () async {
      final b = bridge();
      final pending = start(b, 'call-2');

      await ApproveToolUseCase(
        bridge: b,
        rememberForSession: true,
      ).call(ApproveToolIntent(toolCallId: 'call-2'), ZfaContext.root());
      await pending;

      expect(b.tools.single.approval, isA<ToolApprovalAuto>());

      // The promoted rule applies to the next call: no gate is parked.
      final second = await b.invoke(
        name: 'bash',
        toolCallId: 'call-3',
        arguments: const {'command': 'pwd'},
        context: ZfaContext.root(),
      );

      expect(second.details.isError, isFalse);
      expect(b.pendingApprovals, isEmpty);
      expect(executed, ['ls', 'pwd']);
    });

    test('without rememberForSession the next call asks again', () async {
      final b = bridge();
      final pending = start(b, 'call-4');
      await ApproveToolUseCase(bridge: b)
          .call(ApproveToolIntent(toolCallId: 'call-4'), ZfaContext.root());
      await pending;

      expect(b.tools.single.approval, isA<ToolApprovalAsk>());

      final second = start(b, 'call-5');
      expect(b.pendingApprovals, {'call-5'});
      b.reject('call-5', reason: 'stop');
      await second;
    });
  });

  group('RejectToolUseCase', () {
    test('rejects a pending gate without executing', () async {
      final b = bridge();
      final pending = start(b, 'call-6');

      final outcome = await RejectToolUseCase(bridge: b).call(
        RejectToolIntent(toolCallId: 'call-6', reason: 'not now'),
        ZfaContext.root(),
      );
      final result = await pending;

      expect(outcome.valueOrNull, isTrue);
      expect(result.details.isError, isTrue);
      expect(result.details.approved, isFalse);
      expect(_text(result), contains('not now'));
      expect(executed, isEmpty);
      expect(b.pendingApprovals, isEmpty);
    });

    test('an intent for no pending gate resolves nothing', () async {
      final b = bridge();

      final outcome = await RejectToolUseCase(bridge: b).call(
        RejectToolIntent(toolCallId: 'missing', reason: 'stale'),
        ZfaContext.root(),
      );

      expect(outcome.valueOrNull, isFalse);
      expect(executed, isEmpty);
    });

    test('without rememberForSession the next call asks again', () async {
      final b = bridge();
      final pending = start(b, 'call-10');
      await RejectToolUseCase(bridge: b).call(
        RejectToolIntent(toolCallId: 'call-10', reason: 'not now'),
        ZfaContext.root(),
      );
      await pending;

      expect(b.tools.single.approval, isA<ToolApprovalAsk>());

      final second = start(b, 'call-11');
      expect(b.pendingApprovals, {'call-11'});
      b.reject('call-11', reason: 'stop');
      await second;
    });

    test('rememberForSession promotes the tool to session denial', () async {
      final b = bridge();
      final pending = start(b, 'call-7');

      await RejectToolUseCase(bridge: b, rememberForSession: true).call(
        RejectToolIntent(toolCallId: 'call-7', reason: 'never in this session'),
        ZfaContext.root(),
      );
      await pending;

      expect(b.tools.single.approval, isA<ToolApprovalDeny>());

      // The promoted rule applies to the next call: denied before any gate.
      final second = await b.invoke(
        name: 'bash',
        toolCallId: 'call-8',
        arguments: const {'command': 'rm -rf'},
        context: ZfaContext.root(),
      );

      expect(second.details.isError, isTrue);
      expect(_text(second), contains('denied'));
      expect(_text(second), contains('never in this session'));
      expect(b.pendingApprovals, isEmpty);
      expect(executed, isEmpty);
    });
  });
}
