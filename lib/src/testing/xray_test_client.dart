/// The in-process X-Ray test client (issue #280).
///
/// A test drives the agent, then asks the inspector what it holds through the
/// same `ext.zuraffa.agent.*` dispatch a live VM-service client would use:
/// [XrayTestClient] encodes the request exactly as the extension handler
/// decodes it, so a passing test proves the wire contract, not just the
/// internal getters.
///
/// ```dart
/// AgentXray.attach(sessionId: 'e2e');
/// final xray = XrayTestClient.inProcess();
/// // … drive the agent …
/// expect(xray.describe()['counts'], containsPair('tools', 1));
/// AgentXray.detach();
/// ```
///
/// The client is deliberately in-process: a headless Dart VM test has no VM
/// service to attach to, and the extension handlers are pure functions over
/// the inspector state. A live `XrayVmBridge` drives the same methods.
library;

import 'dart:convert';

import '../observability/agent_xray.dart';
import '../observability/agent_xray_extensions.dart';

/// Typed access to the attached [AgentXray] through the extension dispatch.
final class XrayTestClient {
  /// Creates a client over the process inspector.
  ///
  /// The inspector must be attached ([AgentXray.attach]) before a call; a
  /// call without one throws a [StateError], the same verdict the live
  /// extension answers with an `extensionError` response.
  XrayTestClient.inProcess();

  /// The inspector summary: counts, cost and abort state.
  Map<String, Object?> describe() => _request('describe', const {});

  /// The newest projected session documents.
  List<Map<String, Object?>> sessions({int? limit}) =>
      _rows('sessions', limit: limit);

  /// The newest projected tool executions.
  List<Map<String, Object?>> tools({int? limit}) =>
      _rows('tools', limit: limit);

  /// The approval prompts still waiting for an outcome.
  List<Map<String, Object?>> approvals() => _rows('approvals');

  /// The resolved approval prompts, oldest first (bounded).
  List<Map<String, Object?>> approvalHistory() => _rows('approvalHistory');

  /// The latest cost-ledger snapshot, or `null` when no spend was recorded.
  Map<String, Object?>? cost() {
    final rows = _rows('cost');
    return rows.isEmpty ? null : rows.single;
  }

  /// The latest abort record, or `null` when the run was not aborted.
  Map<String, Object?>? abort() {
    final rows = _rows('abort');
    return rows.isEmpty ? null : rows.single;
  }

  /// The buffered inspector events, oldest first (bounded).
  List<Map<String, Object?>> events({int? limit}) =>
      _rows('events', limit: limit);

  /// Every recorded row of every kind.
  List<Map<String, Object?>> all({int? limit}) => _rows('all', limit: limit);

  /// Opens an event stream and returns its id.
  String openStream() {
    final answer = _request('stream.open', const {});
    return answer['streamId']! as String;
  }

  /// Returns the events after the stream's cursor and advances it.
  List<Map<String, Object?>> pollStream(String streamId) {
    final answer = _request('stream.poll', <String, Object?>{
      'streamId': streamId,
    });
    final events = answer['events'];
    if (events is! List) return const <Map<String, Object?>>[];
    return events
        .whereType<Map<Object?, Object?>>()
        .map((event) => Map<String, Object?>.from(event))
        .toList();
  }

  /// Cancels [streamId]; returns whether it was open.
  bool cancelStream(String streamId) {
    final answer = _request('stream.cancel', <String, Object?>{
      'streamId': streamId,
    });
    return answer['cancelled'] == true;
  }

  List<Map<String, Object?>> _rows(String kind, {int? limit}) {
    final answer = _request('query', <String, Object?>{
      'kind': kind,
      'limit': ?limit,
    });
    final rows = answer['rows'];
    if (rows is! List) return const <Map<String, Object?>>[];
    return rows
        .whereType<Map<Object?, Object?>>()
        .map((row) => Map<String, Object?>.from(row))
        .toList();
  }

  Map<String, Object?> _request(String method, Map<String, Object?> request) {
    final response = handleAgentXrayExtension(
      '$agentXrayExtensionNamespace.$method',
      <String, String>{agentXrayRequestParam: jsonEncode(request)},
    );
    if (response == null) {
      throw StateError(
        'Agent X-Ray is not attached: call AgentXray.attach() first.',
      );
    }
    final decoded = jsonDecode(response);
    if (decoded is! Map<Object?, Object?>) {
      throw StateError('Agent X-Ray answered a non-object: $response');
    }
    return Map<String, Object?>.from(decoded);
  }
}
