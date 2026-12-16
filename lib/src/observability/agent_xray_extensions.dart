/// The VM-service registration half of the agent X-Ray seam (issue #280).
///
/// The app-side `zfa_xray.dart` bridge owns `ext.zuraffa.*` for the store,
/// navigation and UI tree. This library registers the agent inspector's
/// methods under the same namespace ([agentXrayExtensionNamespace]) and
/// delegates each one to the attached [AgentXray].
///
/// ## Debug/profile only
///
/// [registerAgentXrayExtensions] returns immediately when
/// [AgentXray.enabled] is false. Because that flag is a compile-time
/// constant, a release build removes the registration body, the handler, the
/// extension-name literals and the retained state behind them entirely
/// (`ZFA020`) — the release guard test asserts exactly that against a real
/// AOT executable.
library;

import 'dart:convert';
import 'dart:developer' as developer;

import 'agent_xray.dart';

/// The VM-service namespace the agent inspector registers under.
const String agentXrayExtensionNamespace = 'ext.zuraffa.agent';

/// The `request` parameter the extension methods read.
///
/// A VM-service extension call carries a `Map<String, String>`; the client
/// sends one JSON object under this key (the in-process `XrayTestClient`
/// does exactly that). A call with no `request` key is treated as the request
/// itself, so a hand-typed `kind=sessions` also works.
const String agentXrayRequestParam = 'request';

/// Registers `ext.zuraffa.agent.*` on the current VM service.
///
/// Returns whether anything was registered: `false` in a release build,
/// and `false` when no inspector is attached (there is nothing to answer
/// with). Registration is idempotent at the VM level: re-registering a method
/// replaces its handler.
bool registerAgentXrayExtensions() {
  if (!AgentXray.enabled) return false;
  final xray = AgentXray.active;
  if (xray == null) return false;
  for (final method in _extensionMethods) {
    if (!_registered.add(method)) continue;
    developer.registerExtension(method, (name, params) async {
      final response = handleAgentXrayExtension(name, params);
      if (response == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.extensionError,
          jsonEncode(<String, Object?>{
            'error': 'Agent X-Ray is not attached.',
          }),
        );
      }
      return developer.ServiceExtensionResponse.result(response);
    });
  }
  return true;
}

final Set<String> _registered = <String>{};

const List<String> _extensionMethods = <String>[
  '$agentXrayExtensionNamespace.describe',
  '$agentXrayExtensionNamespace.query',
  '$agentXrayExtensionNamespace.stream.open',
  '$agentXrayExtensionNamespace.stream.poll',
  '$agentXrayExtensionNamespace.stream.cancel',
];

/// Answers one agent X-Ray extension call as a JSON string.
///
/// Returns `null` when no inspector is attached (the registrar turns that
/// into an `extensionError` response). Every method answers a JSON object; an
/// unknown method answers `{"error": "unknown method …"}` instead of throwing
/// across the service boundary.
String? handleAgentXrayExtension(String method, Map<String, String> params) {
  final xray = AgentXray.active;
  if (xray == null) return null;
  final request = _decodeRequest(params);
  final switchMethod = method.startsWith('$agentXrayExtensionNamespace.')
      ? method.substring(agentXrayExtensionNamespace.length + 1)
      : method;
  switch (switchMethod) {
    case 'describe':
      return jsonEncode(xray.describe());
    case 'query':
      return jsonEncode(
        xray.query(
          switch (request['kind']) {
            final String kind => kind,
            _ => 'all',
          },
          limit: switch (request['limit']) {
            final num limit => limit.toInt(),
            final String limit => int.tryParse(limit),
            _ => null,
          },
        ),
      );
    case 'stream.open':
      return jsonEncode(xray.openStream());
    case 'stream.poll':
      final streamId = request['streamId'];
      if (streamId is! String) {
        return jsonEncode(<String, Object?>{
          'error': 'stream.poll needs a string "streamId"',
        });
      }
      return jsonEncode(xray.pollStream(streamId));
    case 'stream.cancel':
      final streamId = request['streamId'];
      if (streamId is! String) {
        return jsonEncode(<String, Object?>{
          'error': 'stream.cancel needs a string "streamId"',
        });
      }
      return jsonEncode(<String, Object?>{
        'streamId': streamId,
        'cancelled': xray.cancelStream(streamId),
      });
    default:
      return jsonEncode(<String, Object?>{'error': 'unknown method $method'});
  }
}

Map<String, Object?> _decodeRequest(Map<String, String> params) {
  final raw = params[agentXrayRequestParam];
  if (raw == null) return Map<String, Object?>.from(params);
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, Object?>) return decoded;
    if (decoded is Map) return Map<String, Object?>.from(decoded);
  } on FormatException {
    // A malformed request is answered as the empty query, never a crash in
    // a diagnostic path.
  }
  return const <String, Object?>{};
}
