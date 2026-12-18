// Test support: a loopback OpenAI-compatible endpoint that scripts a
// transient failure before recovering. Used to drive pi's REAL streaming
// client through the retry wrapper (issue #314).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A loopback `/chat/completions` server that answers the first request with a
/// 429 and every later one with a one-text SSE turn.
class ScriptedProviderServer {
  ScriptedProviderServer._(this._server, this._text);

  /// Binds an ephemeral loopback port and starts serving.
  static Future<ScriptedProviderServer> start({
    String text = 'hello from pi',
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final scripted = ScriptedProviderServer._(server, text);
    server.listen(scripted._handle);
    return scripted;
  }

  final HttpServer _server;
  final String _text;
  final List<int> _statuses = <int>[];
  final Completer<void> _served = Completer<void>();

  /// The HTTP status of every request served, in order.
  List<int> get statuses => List<int>.unmodifiable(_statuses);

  /// The OpenAI-compatible base URL pi's [Model.baseUrl] points at.
  String get baseUrl => 'http://127.0.0.1:${_server.port}/v1';

  /// Completes once the recovering (second) response was served.
  Future<void> get served => _served.future;

  /// Stops listening.
  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    await request.drain<void>();
    final first = _statuses.isEmpty;
    _statuses.add(first ? 429 : 200);
    if (first) {
      request.response
        ..statusCode = 429
        ..headers.contentType = ContentType.json
        ..write('{"error":{"message":"rate limited"}}');
      await request.response.close();
      return;
    }
    request.response
      ..statusCode = 200
      ..headers.contentType = ContentType('text', 'event-stream')
      ..write(
        'data: ${jsonEncode(<String, Object?>{
          'id': 'chat-1',
          'choices': [
            {
              'delta': {'content': _text},
              'finish_reason': null,
            },
          ],
        })}\n\n'
        'data: ${jsonEncode(<String, Object?>{
          'id': 'chat-1',
          'choices': [
            {'delta': <String, Object?>{}, 'finish_reason': 'stop'},
          ],
          'usage': {'prompt_tokens': 3, 'completion_tokens': 2},
        })}\n\n'
        'data: [DONE]\n\n',
      );
    await request.response.close();
    if (!_served.isCompleted) _served.complete();
  }
}
