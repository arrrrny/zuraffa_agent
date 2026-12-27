/// REQ-11 — MCP Adapter Seam (`mcp`)
/// (EXAMPLE_PLAN.md §4, group `mcp`: 6 symbols).
library;

import 'package:zuraffa_agent/zuraffa_agent.dart';

import 'support.dart';

const req11Title = 'MCP Adapter Seam';

/// A server-side delegate that flags unknown tools, as pi-mcp would.
final class _StrictDelegate implements McpDelegate {
  @override
  Future<List<McpTool>> listTools() async => const [];

  @override
  Future<McpCallResult> callTool(
    String name,
    Map<String, Object?> args,
  ) async => McpCallResult('unknown tool "$name"', isError: true);
}

/// A delegate whose own failure must surface unchanged.
final class _ThrowingDelegate implements McpDelegate {
  @override
  Future<List<McpTool>> listTools() async => const [];

  @override
  Future<McpCallResult> callTool(
    String name,
    Map<String, Object?> args,
  ) async => throw StateError('delegate exploded on "$name"');
}

List<Object?> _outcomes(InMemoryAgentTelemetryPort telemetry) => [
  for (final event in telemetry.events)
    if (event.name == 'mcp') event.attributes['outcome'],
];

Future<void> runReq11() async {
  final telemetry = InMemoryAgentTelemetryPort();
  final adapter = McpAdapter(
    delegate: InMemoryMcpDelegate(
      tools: const [McpTool('search', 'Web search'), McpTool('fetch')],
    ),
    telemetry: telemetry,
  );

  // Discovery lists the server's tools and taps telemetry.
  final tools = await adapter.listTools();
  checkEquals(
    const ['search', 'fetch'],
    tools.map((tool) => tool.name).toList(),
    'tools listed',
  );
  checkEquals('Web search', tools.first.description, 'description');
  checkEquals('', tools.last.description, 'description defaults to empty');
  checkEquals('listTools', _outcomes(telemetry).single, 'list tapped');

  // A call reaches the delegate and its result comes back typed.
  final result = await adapter.callTool('search', const {'q': 'zuraffa'});
  checkEquals('called search with {q: zuraffa}', result.output, 'output');
  check(!result.isError, 'a plain call is not an error');
  checkEquals(
    const ['listTools', 'callTool'],
    _outcomes(telemetry),
    'call tapped',
  );
  checkEquals('search', telemetry.events.last.attributes['tool'], 'tool name');

  // The governance prefix is a pure function.
  checkEquals(
    'mcp__github__search',
    McpAdapter.prefix('github', 'search'),
    'prefix',
  );

  // Value shapes.
  const failed = McpCallResult('boom', isError: true);
  check(failed.isError, 'McpCallResult.isError');
  checkEquals('boom', failed.output, 'McpCallResult.output');

  // No delegate: typed McpUnavailableException on both paths, tapped.
  final bare = McpAdapter(delegate: null, telemetry: telemetry);
  await expectThrows<McpUnavailableException>(
    bare.listTools,
    textContains: 'pi-mcp is unavailable',
    because: 'listTools without pi-mcp',
  );
  await expectThrows<McpUnavailableException>(
    () => bare.callTool('search', const {}),
    textContains: 'pi-mcp is unavailable',
    because: 'callTool without pi-mcp',
  );
  checkEquals(
    2,
    _outcomes(telemetry).where((outcome) => outcome == 'mcpUnavailable').length,
    'unavailable outcomes tapped',
  );

  // Unknown tools are the server's call (pi-mcp owns resolution): the
  // adapter passes the delegate's isError result and telemetry through.
  final strict = McpAdapter(delegate: _StrictDelegate(), telemetry: telemetry);
  final unknown = await strict.callTool('nope', const {});
  check(unknown.isError, 'the delegate flags an unknown tool');
  checkEquals(true, telemetry.events.last.attributes['isError'], 'tapped');

  // Battle-test probe: a delegate's own exception is never swallowed or
  // rewrapped; classification into AppFailure stays the caller's decision.
  final throwing = McpAdapter(
    delegate: _ThrowingDelegate(),
    telemetry: telemetry,
  );
  await expectThrows<StateError>(
    () => throwing.callTool('boom', const {}),
    textContains: 'delegate exploded',
    because: 'delegate errors propagate unchanged',
  );
}
