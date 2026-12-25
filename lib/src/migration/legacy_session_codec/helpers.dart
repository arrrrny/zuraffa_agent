// Conversion helpers of the legacy session codec: entry/message/block
// projection and the small pure utilities the codec delegates to.
part of '../legacy_session_codec.dart';

SessionTreeEntry _toPiEntry(
  Map<String, Object?> raw, {
  required Map<String, Map<String, Object?>> turnByMessageId,
  required Map<int, List<Map<String, Object?>>> usageByTurnNumber,
  required Map<String, List<Map<String, Object?>>> usageByParentId,
}) {
  final id = raw['id'] as String;
  final parentId = raw['parentId'] as String? ?? '';
  final timestamp =
      DateTime.tryParse(raw['timestamp'] as String? ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);

  switch (_legacyType(raw)) {
    case 'message':
      final message = _map(raw['message']);
      final role = message['role'] as String? ?? 'user';
      final turn = turnByMessageId[id];
      final turnNumber = turn?['turnNumber'];
      // One usage record can be reachable twice: the turn it belongs to
      // lists this message, and the record is also parented to it. Sum it
      // once, keyed by the record id.
      final usages = <Map<String, Object?>>[];
      final seenUsageIds = <String>{};
      for (final usage in <Map<String, Object?>>[
        if (turnNumber is int) ...?usageByTurnNumber[turnNumber],
        ...?usageByParentId[id],
      ]) {
        final usageId = usage['id'];
        if (usageId is String && !seenUsageIds.add(usageId)) continue;
        usages.add(usage);
      }
      return MessageEntry(
        id: id,
        parentId: parentId,
        timestamp: timestamp,
        role: role == 'tool_result' ? 'toolResult' : role,
        message: _message(message, turn: turn, usages: usages),
      );
    case 'compaction':
      final record = _map(raw['record']);
      final summary = _map(raw['summary']);
      return CompactionEntry(
        id: id,
        parentId: parentId,
        timestamp: timestamp,
        summary: _compactionSummary(summary),
        firstKeptEntryId: record['firstKeptEntryId'] as String? ?? '',
        tokensBefore: record['tokensBefore'] as int? ?? 0,
      );
    case 'thinkingLevel':
    case 'thinking_level':
      final record = _map(raw['record']);
      final name =
          record['thinkingLevel'] as String? ??
          record['level'] as String? ??
          'off';
      return ThinkingLevelChangeEntry(
        id: id,
        parentId: parentId,
        timestamp: timestamp,
        level: ThinkingLevel.values.firstWhere(
          (level) => level.name == name,
          orElse: () => ThinkingLevel.off,
        ),
      );
    case 'modelChange':
    case 'model_change':
      final record = _map(raw['record']);
      return ModelChangeEntry(
        id: id,
        parentId: parentId,
        timestamp: timestamp,
        provider: record['provider'] as String? ?? 'unknown',
        modelId: record['modelId'] as String? ?? 'unknown',
      );
    case 'branchSummary':
    case 'branch_summary':
      final record = _map(raw['record']);
      return BranchSummaryEntry(
        id: id,
        parentId: parentId,
        timestamp: timestamp,
        summary: record['summary'] as String? ?? '',
      );
    case 'label':
      final record = _map(raw['record']);
      return LabelEntry(
        id: id,
        parentId: parentId,
        timestamp: timestamp,
        // v7 labels carried no target id: the labelled entry was the label
        // entry's own parent.
        targetId: record['parentId'] as String? ?? parentId,
        label: record['label'] as String?,
      );
    case 'custom':
      final record = _map(raw['record']);
      return CustomEntry(
        id: id,
        parentId: parentId,
        timestamp: timestamp,
        customType: record['customType'] as String? ?? 'legacy.custom',
        data: <String, Object?>{'payload': record['payload']},
      );
    case 'turn':
    case 'turnRecord':
      return CustomEntry(
        id: id,
        parentId: parentId,
        timestamp: timestamp,
        customType: 'legacy.turnRecord',
        data: _map(raw['record']),
      );
    case 'toolInvocation':
    case 'tool_invocation':
      return CustomEntry(
        id: id,
        parentId: parentId,
        timestamp: timestamp,
        customType: 'legacy.toolInvocation',
        data: <String, Object?>{
          'record': raw['record'],
          'arguments': raw['arguments'],
          'artifactRefs': raw['artifactRefs'],
        },
      );
    case 'usage':
    case 'usageLedger':
      return CustomEntry(
        id: id,
        parentId: parentId,
        timestamp: timestamp,
        customType: 'legacy.usage',
        data: _map(raw['record']),
      );
    default:
      return CustomEntry(
        id: id,
        parentId: parentId,
        timestamp: timestamp,
        customType: 'legacy.unknown',
        data: <String, Object?>{'legacyType': _legacyType(raw), 'raw': raw},
      );
  }
}

AgentMessage _message(
  Map<String, Object?> message, {
  required Map<String, Object?>? turn,
  required List<Map<String, Object?>> usages,
}) {
  final role = message['role'] as String? ?? 'user';
  switch (role) {
    case 'assistant':
      return AssistantMessage(
        content: _blocks(message['content'], rich: true),
        stopReason: _stopReason(turn?['stopReason'] as String?),
        usage: usages.isEmpty ? null : _usage(usages),
      );
    case 'toolResult':
    case 'tool_result':
      return ToolResultMessage(
        toolCallId: message['toolCallId'] as String? ?? '',
        toolName: message['toolName'] as String? ?? '',
        content: _blocks(
          message['content'],
          rich: false,
        ).whereType<ContentBlock>().toList(),
        isError: message['isError'] as bool? ?? false,
      );
    case 'custom':
      return CustomMessage(
        type: message['messageType'] as String? ?? 'legacy.custom',
        data: _map(message['payload']),
        display: jsonEncode(message['payload']),
      );
    case 'user':
    default:
      return UserMessage(
        content: _blocks(
          message['content'],
          rich: false,
        ).whereType<ContentBlock>().toList(),
      );
  }
}

List<Object?> _blocks(Object? rawContent, {required bool rich}) {
  final items = rawContent is String
      ? <Object?>[rawContent]
      : rawContent is List
      ? rawContent
      : const <Object?>[];
  final blocks = <Object?>[];
  for (final item in items) {
    if (item is String) {
      blocks.add(TextBlock(item));
      continue;
    }
    if (item is! Map) {
      blocks.add(TextBlock('$item'));
      continue;
    }
    final block = Map<String, Object?>.from(item);
    final type = block['_type'] as String? ?? block['type'] as String?;
    switch (type) {
      case 'text':
        blocks.add(TextBlock(block['text'] as String? ?? ''));
      case 'thinking':
        final text = block['text'] as String? ?? '';
        blocks.add(rich ? ThinkingBlock(text) : TextBlock(text));
      case 'toolCall':
      case 'tool_call':
        final call = ToolCallBlock(
          id: block['id'] as String? ?? '',
          name: block['name'] as String? ?? '',
          arguments: _map(block['arguments']),
        );
        blocks.add(rich ? call : TextBlock(jsonEncode(block)));
      case 'image':
        blocks.add(
          ImageBlock(
            base64Data:
                block['data'] as String? ??
                block['base64Data'] as String? ??
                '',
            mediaType:
                block['mimeType'] as String? ??
                block['mediaType'] as String? ??
                'application/octet-stream',
          ),
        );
      default:
        // pi has no audio/document block: keep a readable placeholder.
        blocks.add(
          TextBlock(
            '[legacy ${type ?? 'unknown'} content omitted: '
            '${block['mimeType'] ?? block['mediaType'] ?? ''}]',
          ),
        );
    }
  }
  return blocks;
}

Usage _usage(List<Map<String, Object?>> usages) {
  var input = 0;
  var output = 0;
  var cacheRead = 0;
  var cacheWrite = 0;
  for (final usage in usages) {
    input += usage['inputTokens'] as int? ?? 0;
    output += usage['outputTokens'] as int? ?? 0;
    cacheRead += usage['cacheReadTokens'] as int? ?? 0;
    cacheWrite += usage['cacheWriteTokens'] as int? ?? 0;
  }
  return Usage(
    inputTokens: input,
    outputTokens: output,
    cacheReadInputTokens: cacheRead,
    cacheCreationInputTokens: cacheWrite,
  );
}

StopReason? _stopReason(String? name) {
  if (name == null) return null;
  for (final reason in StopReason.values) {
    if (reason.name == name) return reason;
  }
  return switch (name) {
    'stop' || 'end' || 'completed' => StopReason.endTurn,
    'length' || 'max_tokens' => StopReason.maxTokens,
    'tool_calls' || 'tool_call' => StopReason.toolUse,
    'aborted' || 'cancelled' => StopReason.refused,
    _ => null,
  };
}

String _compactionSummary(Map<String, Object?> summary) {
  final buffer = <String>[];
  final planState = summary['planState'];
  if (planState is String && planState.isNotEmpty) {
    buffer.add('Plan state: $planState');
  }
  final decisions = _strings(summary['decisions']);
  if (decisions.isNotEmpty) {
    buffer.add('Decisions:\n${decisions.map((d) => '- $d').join('\n')}');
  }
  final toolNames = _strings(summary['toolNames']);
  if (toolNames.isNotEmpty) buffer.add('Tools: ${toolNames.join(', ')}');
  final keyResults = _strings(summary['keyResults']);
  if (keyResults.isNotEmpty) {
    buffer.add('Key results:\n${keyResults.map((r) => '- $r').join('\n')}');
  }
  return buffer.join('\n');
}

String _legacyType(Map<String, Object?> raw) =>
    raw['_type'] as String? ?? raw['type'] as String? ?? 'unknown';

Map<String, Object?> _map(Object? value) =>
    value is Map ? Map<String, Object?>.from(value) : <String, Object?>{};

List<String> _strings(Object? value) => value is List
    ? value.whereType<String>().toList(growable: false)
    : const <String>[];
