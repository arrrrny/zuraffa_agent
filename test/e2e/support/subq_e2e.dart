/// Shared harness for the real-provider e2e lane.
///
/// Resolves the SUBQ credentials (environment first, then the local
/// kimi-code config), builds pi agents pointed at the real
/// OpenAI-compatible endpoint, and records the events one turn emits so
/// tests can assert on streaming, tool calls, usage and stop reasons.
///
/// Nothing here hardcodes a secret: the key is read at run time and only
/// ever lives in memory.
library;

import 'dart:async';
import 'dart:io';

import 'package:pi/pi.dart';

/// The real-provider configuration one e2e run uses.
class SubqE2eConfig {
  /// Creates a configuration.
  const SubqE2eConfig({
    required this.baseUrl,
    required this.apiKey,
    required this.modelId,
    required this.contextWindow,
  });

  /// The OpenAI-compatible endpoint (e.g. `https://api.subq.ai/v1`).
  final String baseUrl;

  /// The provider API key.
  final String apiKey;

  /// The model id (e.g. `subq-savant-1.4`).
  final String modelId;

  /// The model's context window in tokens.
  final int contextWindow;

  /// The provider name pi reports to `getApiKey`.
  String get provider => 'SUBQ';

  /// A copy with individual fields replaced (used for failure-path tests).
  SubqE2eConfig copyWith({
    String? baseUrl,
    String? apiKey,
    String? modelId,
    int? contextWindow,
  }) => SubqE2eConfig(
    baseUrl: baseUrl ?? this.baseUrl,
    apiKey: apiKey ?? this.apiKey,
    modelId: modelId ?? this.modelId,
    contextWindow: contextWindow ?? this.contextWindow,
  );

  /// The pi model descriptor for this configuration.
  Model get model => Model(
    provider: provider,
    modelId: modelId,
    contextWindow: contextWindow,
    supportsVision: true,
    supportsThinking: true,
    baseUrl: baseUrl,
  );

  /// A fresh pi agent wired to the real endpoint.
  Agent newAgent({
    String? systemPrompt,
    ThinkingLevel? thinkingLevel,
    List<AgentTool<dynamic, dynamic>>? tools,
    Future<BeforeToolCallResult?> Function(
      BeforeToolCallContext, {
      bool Function()? isAborted,
    })?
    beforeToolCall,
    Future<AfterToolCallResult?> Function(
      AfterToolCallContext, {
      bool Function()? isAborted,
    })?
    afterToolCall,
    Future<List<AgentMessage>> Function(
      List<AgentMessage>, {
      bool Function()? isAborted,
    })?
    transformContext,
  }) => Agent(
    model: model,
    systemPrompt: systemPrompt,
    thinkingLevel: thinkingLevel,
    tools: tools,
    getApiKey: (_) async => apiKey,
    beforeToolCall: beforeToolCall,
    afterToolCall: afterToolCall,
    transformContext: transformContext,
  );
}

/// Resolves the SUBQ configuration, or `null` when no key is available.
///
/// Environment variables win: `SUBQ_API_KEY`, `SUBQ_BASE_URL`,
/// `SUBQ_MODEL`, `SUBQ_CONTEXT_WINDOW`. Otherwise the values come from
/// `~/.kimi-code/config.toml` (the `[providers.SUBQ]` section, its active
/// key, and the default model's metadata).
SubqE2eConfig? resolveSubqE2eConfig() {
  final env = Platform.environment;
  var baseUrl = env['SUBQ_BASE_URL'];
  var apiKey = env['SUBQ_API_KEY'];
  var modelId = env['SUBQ_MODEL'];
  var contextWindow = int.tryParse(env['SUBQ_CONTEXT_WINDOW'] ?? '');

  if (baseUrl == null || apiKey == null || modelId == null) {
    final file = _kimiConfigFile();
    final sections = file != null && file.existsSync()
        ? _readTomlSections(file.readAsStringSync())
        : const <String, Map<String, String>>{};
    final top = sections[''] ?? const <String, String>{};
    final subq = sections['providers.SUBQ'] ?? const <String, String>{};

    baseUrl ??= subq['base_url'];
    final defaultModel = top['default_model'];
    modelId ??= defaultModel?.split('/').last;
    final activeKeyId = subq['active_api_key_id'];
    if (activeKeyId != null) {
      apiKey ??= sections['providers.SUBQ.api_keys.$activeKeyId']?['key'];
    }
    apiKey ??= subq['api_key'];
    final resolvedModel = modelId ?? 'subq-savant-1.4';
    contextWindow ??= int.tryParse(
      sections['models.SUBQ/$resolvedModel']?['max_context_size'] ?? '',
    );
    if (apiKey == null && subq.isNotEmpty) {
      // A SUBQ section exists but no key could be read from it: fail loudly
      // instead of skipping the whole lane as if no credentials were set.
      throw StateError(
        'SUBQ is configured in ${file!.path} but no API key could be read '
        'from it (active_api_key_id='
        '${subq['active_api_key_id'] ?? 'unset'}); set SUBQ_API_KEY or fix '
        'the config shape the e2e reader expects.',
      );
    }
  }

  if (baseUrl == null || apiKey == null) return null;
  return SubqE2eConfig(
    baseUrl: baseUrl,
    apiKey: apiKey,
    modelId: modelId ?? 'subq-savant-1.4',
    contextWindow: contextWindow ?? 128000,
  );
}

File? _kimiConfigFile() {
  final home =
      Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
  if (home == null) return null;
  return File('$home/.kimi-code/config.toml');
}

/// A deliberately small TOML reader: sections, `key = value` pairs, quoted
/// keys, single- or double-quoted strings and trailing comments are all the
/// kimi config needs here.
///
/// Section names are normalized by dropping their quote characters, so
/// `[models."SUBQ/x"]` reads as `models.SUBQ/x` and
/// `[providers.SUBQ.api_keys."key1"]` as `providers.SUBQ.api_keys.key1`.
Map<String, Map<String, String>> _readTomlSections(String toml) {
  final sections = <String, Map<String, String>>{};
  var current = '';
  for (final rawLine in toml.split('\n')) {
    final line = _stripComment(rawLine).trim();
    if (line.isEmpty) continue;
    if (line.startsWith('[') && line.endsWith(']')) {
      current = _unquoteSegments(line.substring(1, line.length - 1).trim());
      continue;
    }
    final equals = line.indexOf('=');
    if (equals < 0) continue;
    final key = _unquote(line.substring(0, equals).trim());
    final value = _unquote(line.substring(equals + 1).trim());
    sections.putIfAbsent(current, () => <String, String>{})[key] = value;
  }
  return sections;
}

/// Drops a `#` comment that is not inside a quoted string.
String _stripComment(String line) {
  String? quote;
  for (var i = 0; i < line.length; i++) {
    final char = line[i];
    if (quote != null) {
      if (char == quote) quote = null;
    } else if (char == '"' || char == "'") {
      quote = char;
    } else if (char == '#') {
      return line.substring(0, i);
    }
  }
  return line;
}

/// Removes the surrounding quotes of a value or key, if present.
String _unquote(String value) {
  final quoted =
      value.length >= 2 &&
      ((value.startsWith('"') && value.endsWith('"')) ||
          (value.startsWith("'") && value.endsWith("'")));
  return quoted ? value.substring(1, value.length - 1) : value;
}

/// Removes the quote characters of each dotted segment of a section name,
/// keeping dots that live inside quotes: `models."SUBQ/x"` -> `models.SUBQ/x`.
String _unquoteSegments(String section) {
  final out = StringBuffer();
  String? quote;
  for (var i = 0; i < section.length; i++) {
    final char = section[i];
    if (quote != null) {
      if (char == quote) {
        quote = null;
      } else {
        out.write(char);
      }
    } else if (char == '"' || char == "'") {
      quote = char;
    } else {
      out.write(char);
    }
  }
  return out.toString();
}

/// Everything one real turn emitted, kept for assertions.
class TurnRecorder {
  /// Every event, in order.
  final List<AgentEvent> events = [];

  /// The accumulated assistant text after each streaming update.
  final List<String> textUpdates = [];

  /// Tool executions that started.
  final List<ToolExecutionStart> toolStarts = [];

  /// Tool executions that finished.
  final List<ToolExecutionEnd> toolEnds = [];

  /// Records one event; pass to [Agent.subscribe].
  void record(AgentEvent event) {
    events.add(event);
    switch (event) {
      case MessageUpdate(message: final message):
        if (message is AssistantMessage && message.text.isNotEmpty) {
          textUpdates.add(message.text);
        }
      case ToolExecutionStart():
        toolStarts.add(event);
      case ToolExecutionEnd():
        toolEnds.add(event);
      default:
        break;
    }
  }

  /// Attaches this recorder to [agent] and returns the unsubscribe function.
  void Function() attach(Agent agent) => agent.subscribe(record);

  /// Every completed assistant message.
  List<AssistantMessage> get assistantMessages => events
      .whereType<MessageEnd>()
      .map((event) => event.message)
      .whereType<AssistantMessage>()
      .toList();

  /// The last completed assistant message, if any.
  AssistantMessage? get lastAssistant {
    final messages = assistantMessages;
    return messages.isEmpty ? null : messages.last;
  }

  /// The last assistant message's joined text.
  String get finalText => lastAssistant?.text ?? '';

  /// The last assistant message's stop reason.
  StopReason? get stopReason => lastAssistant?.stopReason;

  /// The last assistant message's usage.
  Usage? get usage => lastAssistant?.usage;

  /// The final terminal event, if the run ended.
  AgentEnd? get agentEnd {
    final ends = events.whereType<AgentEnd>();
    return ends.isEmpty ? null : ends.last;
  }

  /// Whether a tool-result message reached the transcript.
  bool get hasToolResult =>
      agentEnd?.messages.any((message) => message is ToolResultMessage) ??
      false;
}

/// Runs one prompt on [agent] and returns the recorded turn.
Future<TurnRecorder> runTurn(Agent agent, String prompt) async {
  final recorder = TurnRecorder();
  final unsubscribe = recorder.attach(agent);
  try {
    await agent.prompt(prompt);
  } finally {
    unsubscribe();
  }
  return recorder;
}

/// A tool whose execution is a plain Dart callback returning text.
AgentTool<dynamic, dynamic> e2eTool(
  String name, {
  required String description,
  required Map<String, dynamic> parameters,
  required Future<String> Function(Map<String, dynamic> args) run,
}) => AgentTool<dynamic, dynamic>(
  name: name,
  description: description,
  parameters: parameters,
  execute: (toolCallId, params, {onUpdate, isAborted}) async {
    final text = await run(params);
    return AgentToolResult<dynamic>(
      content: <ContentBlock>[TextBlock(text)],
      details: null,
    );
  },
);

/// Waits until [condition] holds, failing after [timeout].
Future<void> waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 30),
  String reason = 'condition never became true',
}) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed > timeout) {
      throw TimeoutException(reason, timeout);
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}
