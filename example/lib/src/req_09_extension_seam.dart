/// REQ-09 — Single Extension Seam (`extensions`)
/// (EXAMPLE_PLAN.md §4, group `extensions`: 3 symbols).
library;

import 'package:zuraffa_agent/zuraffa_agent.dart';

import 'support.dart';

const req09Title = 'Single Extension Seam';

BeforeToolCallContext _beforeCall(String tool) => BeforeToolCallContext(
  toolCallId: 'call-$tool',
  toolName: tool,
  args: const {'command': 'ls'},
  overrideArgs: (_) {},
);

AfterToolCallContext _afterCall(String tool, String text) =>
    AfterToolCallContext(
      toolCallId: 'call-$tool',
      toolName: tool,
      args: const {},
      result: AgentToolResult<Object?>(
        content: [TextBlock(text)],
        details: PiToolWireDetails(
          toolName: tool,
          toolCallId: 'call-$tool',
          isError: false,
        ),
      ),
    );

Future<void> runReq09() async {
  const bootstrap = ExtensionBootstrap();

  // Zero extensions: an empty, all-null hook set.
  final none = bootstrap.compose(const []);
  check(none.isEmpty, 'no extensions, no hooks');
  check(none.beforeToolCall == null, 'beforeToolCall absent');
  check(none.afterToolCall == null, 'afterToolCall absent');
  check(none.transformContext == null, 'transformContext absent');
  check(none.convertToLlm == null, 'convertToLlm absent');
  check(AgentExtensionHooks.none.isEmpty, 'the none constant is empty');

  // Extensions compose deterministically in registration order, and a
  // non-null beforeToolCall result short-circuits the chain.
  final calls = <String>[];
  final first = ZuraffaExtension(
    id: 'first',
    beforeToolCall: (ctx, {isAborted}) async {
      calls.add('first');
      return null;
    },
    transformContext: (messages, {isAborted}) async {
      calls.add('transform:first');
      return messages;
    },
  );
  final second = ZuraffaExtension(
    id: 'second',
    beforeToolCall: (ctx, {isAborted}) async {
      calls.add('second');
      return const BeforeToolCallResult(reason: 'blocked by second');
    },
  );
  final third = ZuraffaExtension(
    id: 'third',
    beforeToolCall: (ctx, {isAborted}) async {
      calls.add('third');
      return null;
    },
  );

  final hooks = bootstrap.compose([first, second]);
  check(hooks.beforeToolCall != null, 'beforeToolCall composed');
  check(hooks.transformContext != null, 'transformContext composed');
  check(hooks.afterToolCall == null, 'no afterToolCall was offered');
  final blocked = await hooks.beforeToolCall!(_beforeCall('bash'));
  checkEquals('blocked by second', blocked?.reason, 'the block reason');

  // Battle-test probe: a blocking hook prevents every downstream hook.
  calls.clear();
  final withThird = bootstrap.compose([first, second, third]);
  await withThird.beforeToolCall!(_beforeCall('bash'));
  checkEquals(
    const ['first', 'second'],
    calls,
    'third never runs after a block',
  );

  // Order is registration order, not id order.
  calls.clear();
  await bootstrap.compose([third, first]).beforeToolCall!(_beforeCall('bash'));
  checkEquals(const ['third', 'first'], calls, 'registration order wins');

  // Duplicate ids: every extension still runs (nothing is silently dropped).
  calls.clear();
  final dupA = ZuraffaExtension(
    id: 'dup',
    beforeToolCall: (ctx, {isAborted}) async {
      calls.add('dup:a');
      return null;
    },
  );
  final dupB = ZuraffaExtension(
    id: 'dup',
    beforeToolCall: (ctx, {isAborted}) async {
      calls.add('dup:b');
      return null;
    },
  );
  await bootstrap.compose([dupA, dupB]).beforeToolCall!(_beforeCall('bash'));
  checkEquals(
    const ['dup:a', 'dup:b'],
    calls,
    'duplicate ids compose by order, none clobbered',
  );

  // transformContext chains: each hook sees the previous hook's output.
  calls.clear();
  final messages = [UserMessage.text('hello')];
  final transformed = await hooks.transformContext!(messages);
  check(identical(transformed, messages), 'a pass-through keeps the list');
  checkEquals(const ['transform:first'], calls, 'transform ran once');

  // convertToLlm: the first extension that offers one wins.
  final converter = ZuraffaExtension(
    id: 'converter',
    convertToLlm: (messages) async => [
      {'role': 'user', 'text': 'converted'},
    ],
  );
  final ignored = ZuraffaExtension(
    id: 'ignored',
    convertToLlm: (messages) async => [
      {'role': 'user', 'text': 'never'},
    ],
  );
  final converted = bootstrap.compose([converter, ignored]).convertToLlm!;
  checkEquals(
    'converted',
    (await converted(messages)).single['text'],
    'the first convertToLlm wins',
  );

  // afterToolCall: results accumulate and `terminate` stops the chain.
  final afterCalls = <String>[];
  final afterFirst = ZuraffaExtension(
    id: 'after:first',
    afterToolCall: (ctx, {isAborted}) async {
      afterCalls.add('after:first');
      return AfterToolCallResult(
        content: [TextBlock('${ctx.result.content}+a')],
      );
    },
  );
  final afterSecond = ZuraffaExtension(
    id: 'after:second',
    afterToolCall: (ctx, {isAborted}) async {
      afterCalls.add('after:second');
      return const AfterToolCallResult(
        content: [TextBlock('final')],
        terminate: true,
      );
    },
  );
  final afterThird = ZuraffaExtension(
    id: 'after:third',
    afterToolCall: (ctx, {isAborted}) async {
      afterCalls.add('after:third');
      return null;
    },
  );
  final after = bootstrap.compose([afterFirst, afterSecond, afterThird]);
  final afterResult = await after.afterToolCall!(_afterCall('read', 'raw'));
  checkEquals(
    const ['after:first', 'after:second'],
    afterCalls,
    'terminate stops the after-chain',
  );
  check(afterResult != null, 'a terminating result is returned');
  checkEquals(
    'final',
    (afterResult!.content!.single as TextBlock).text,
    'the terminating result is returned',
  );
}
