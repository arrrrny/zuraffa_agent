/// Reads the retired zuraffa_agent v7 JSONL session format and maps it onto
/// pi's canonical session tree.
///
/// This is a DATA migration: no v7 code is imported, no v7 type is
/// re-declared, and nothing here writes the legacy file. The legacy JSONL is
/// parsed as raw maps (the shape the v7 `JsonlSessionStorage` wrote) and each
/// entry is converted into a pi [SessionTreeEntry], preserving the tree's
/// ids and parent links so every branch survives.
library;

import 'dart:convert';

import 'package:pi/pi.dart';

/// Schema version of the legacy JSONL format this codec reads.
///
/// The v7 store declared `SessionSchema.currentVersion = 3`; a file without a
/// `_schema` header is the pre-versioning corpus and is v1 by definition.
const int legacySessionSchemaVersion = 3;

/// Schema version of the pi-tree projection this codec writes.
///
/// pi's JSONL carries no version header, so the migration records its own
/// contract version in a [migrationMarkerType] entry.
const int piSessionProjectionVersion = 1;

/// `customType` of the provenance entry written at the head of a migrated
/// pi tree. It carries the source schema version, the projection version and
/// the source fingerprint used for idempotency.
const String migrationMarkerType = 'zuraffa.migration';

/// A legacy JSONL file could not be read: its schema is newer than this codec.
class LegacySessionSchemaException implements Exception {
  /// Creates the exception for [found] against [supported].
  const LegacySessionSchemaException(this.found, this.supported);

  /// The schema version found in the file.
  final int found;

  /// The newest version this codec can read.
  final int supported;

  @override
  String toString() =>
      'legacy session schemaVersion $found is newer than the supported '
      'version $supported; upgrade zuraffa_agent to read it';
}

/// The parsed contents of one legacy JSONL session file.
class LegacySessionFile {
  /// Creates a parsed legacy file.
  const LegacySessionFile({
    required this.schemaVersion,
    required this.activeLeafId,
    required this.entries,
    this.tearLineNumber,
    this.tearReason,
  });

  /// Version from the file's `_schema` header (1 when there is no header).
  final int schemaVersion;

  /// Leaf stored in the file's `_meta` line, or null when the file has none.
  final String? activeLeafId;

  /// Raw entry maps, in file order, with header/meta lines removed.
  final List<Map<String, Object?>> entries;

  /// 1-based line the tear scan stopped at, when the tail was corrupt.
  final int? tearLineNumber;

  /// Why the tail was declared torn.
  final String? tearReason;
}

/// Parses and maps legacy JSONL sessions.
abstract final class LegacySessionCodec {
  /// Parses [lines] exactly as the v7 store did: a `_schema` header line is
  /// consumed, a `_meta` line carries the active leaf, blank lines are
  /// skipped, and the first undecodable/invalid entry line ends the scan as a
  /// torn tail (the entries before it are salvaged).
  static LegacySessionFile parse(List<String> lines) {
    int? headerVersion;
    String? activeLeafId;
    final entries = <Map<String, Object?>>[];
    int? tearLineNumber;
    String? tearReason;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      Map<String, Object?> json;
      try {
        json = Map<String, Object?>.from(jsonDecode(line) as Map);
      } on Object catch (error) {
        tearLineNumber = i + 1;
        tearReason = 'Malformed JSON at line ${i + 1}: $error';
        break;
      }

      if (json.containsKey('_schema')) {
        final schema = Map<String, Object?>.from(json['_schema'] as Map);
        headerVersion =
            schema['schemaVersion'] as int? ?? legacySessionSchemaVersion;
        if (headerVersion > legacySessionSchemaVersion) {
          throw LegacySessionSchemaException(
            headerVersion,
            legacySessionSchemaVersion,
          );
        }
        continue;
      }
      if (json.containsKey('_meta')) {
        activeLeafId = json['activeLeafId'] as String?;
        continue;
      }
      if (json.containsKey('_backup')) continue;

      final id = json['id'];
      final timestamp = json['timestamp'];
      if (id is! String || timestamp is! String) {
        tearLineNumber = i + 1;
        tearReason = 'Entry at line ${i + 1} has no id/timestamp';
        break;
      }
      final entryVersion = json['schemaVersion'] as int? ?? headerVersion ?? 1;
      if (entryVersion > legacySessionSchemaVersion) {
        throw LegacySessionSchemaException(
          entryVersion,
          legacySessionSchemaVersion,
        );
      }
      entries.add(json);
    }

    return LegacySessionFile(
      schemaVersion: headerVersion ?? 1,
      activeLeafId: activeLeafId,
      entries: entries,
      tearLineNumber: tearLineNumber,
      tearReason: tearReason,
    );
  }

  /// Maps [file] onto pi's session tree.
  ///
  /// [sourceFingerprint] identifies the source bytes and is stamped into the
  /// provenance entry, which is what makes a second run a no-op.
  /// [migratedAt] is passed in (not read from the clock) so the output is
  /// deterministic.
  static LegacySessionMapping map(
    LegacySessionFile file, {
    required String sourceFingerprint,
    required DateTime migratedAt,
  }) {
    // The v7 store kept entries in a Map keyed by id: a repeated id updated the
    // value in place. Mirror that (last value wins, first position kept).
    final deduped = <String, Map<String, Object?>>{};
    for (final entry in file.entries) {
      deduped[entry['id'] as String] = Map<String, Object?>.of(entry);
    }
    final duplicateEntryCount = file.entries.length - deduped.length;

    final byId = <String, Map<String, Object?>>{
      for (final entry in deduped.values) entry['id'] as String: entry,
    };

    // A parent that is not in the file cannot be walked by pi's branch scan;
    // the entry is re-rooted and reported instead of silently truncating the
    // branch at the missing node.
    var orphanParentCount = 0;
    for (final entry in deduped.values) {
      final parentId = entry['parentId'] as String?;
      if (parentId != null &&
          parentId.isNotEmpty &&
          !byId.containsKey(parentId)) {
        entry['parentId'] = null;
        orphanParentCount++;
      }
    }

    final turnByMessageId = <String, Map<String, Object?>>{};
    final usageByTurnNumber = <int, List<Map<String, Object?>>>{};
    final usageByParentId = <String, List<Map<String, Object?>>>{};
    for (final entry in deduped.values) {
      switch (_legacyType(entry)) {
        case 'turn':
        case 'turnRecord':
          final record = _map(entry['record']);
          for (final id in _strings(record['messageEntryIds'])) {
            turnByMessageId[id] = record;
          }
        case 'usage':
        case 'usageLedger':
          final record = _map(entry['record']);
          final turnNumber = record['turnNumber'];
          if (turnNumber is int) {
            (usageByTurnNumber[turnNumber] ??= []).add(record);
          }
          final parentId = entry['parentId'] as String?;
          if (parentId != null) {
            (usageByParentId[parentId] ??= []).add(record);
          }
      }
    }

    final counts = <String, int>{};
    final mapped = <String, SessionTreeEntry>{};
    for (final entry in deduped.values) {
      final legacyType = _legacyType(entry);
      counts[legacyType] = (counts[legacyType] ?? 0) + 1;
      mapped[entry['id'] as String] = _toPiEntry(
        entry,
        turnByMessageId: turnByMessageId,
        usageByTurnNumber: usageByTurnNumber,
        usageByParentId: usageByParentId,
      );
    }

    final marker = CustomEntry(
      id: 'zuraffa-migration-$sourceFingerprint',
      parentId: '',
      timestamp: migratedAt,
      customType: migrationMarkerType,
      data: <String, Object?>{
        'sourceSchemaVersion': file.schemaVersion,
        'targetRuntime': 'pi',
        'targetSchemaVersion': piSessionProjectionVersion,
        'sourceEntryCount': file.entries.length,
        'sourceFingerprint': sourceFingerprint,
        'activeLeafId': file.activeLeafId,
      },
    );

    // pi's JSONL storage has no durable leaf id: on reopen it defaults to the
    // LAST entry. Ordering the active branch last therefore preserves the
    // legacy active leaf across a reopen without a sidecar file.
    final activeLeaf =
        file.activeLeafId != null && mapped.containsKey(file.activeLeafId)
        ? file.activeLeafId
        : deduped.keys.isEmpty
        ? null
        : deduped.keys.last;
    // Leaf -> root, then reversed when written so the leaf is the last line.
    final activeBranch = <String>[];
    if (activeLeaf != null) {
      final seen = <String>{};
      String? current = activeLeaf;
      while (current != null && current.isNotEmpty && seen.add(current)) {
        activeBranch.add(current);
        current = mapped[current]?.parentId;
      }
    }

    final ordered = <SessionTreeEntry>[marker];
    final onActiveBranch = activeBranch.toSet();
    for (final id in deduped.keys) {
      if (!onActiveBranch.contains(id)) ordered.add(mapped[id]!);
    }
    for (final id in activeBranch.reversed) {
      ordered.add(mapped[id]!);
    }

    return LegacySessionMapping(
      entries: ordered,
      marker: marker,
      activeLeafId: activeLeaf,
      countsByLegacyType: counts,
      duplicateEntryCount: duplicateEntryCount,
      orphanParentCount: orphanParentCount,
    );
  }

  static SessionTreeEntry _toPiEntry(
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

  static AgentMessage _message(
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

  static List<Object?> _blocks(Object? rawContent, {required bool rich}) {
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

  static Usage _usage(List<Map<String, Object?>> usages) {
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

  static StopReason? _stopReason(String? name) {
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

  static String _compactionSummary(Map<String, Object?> summary) {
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

  static String _legacyType(Map<String, Object?> raw) =>
      raw['_type'] as String? ?? raw['type'] as String? ?? 'unknown';

  static Map<String, Object?> _map(Object? value) =>
      value is Map ? Map<String, Object?>.from(value) : <String, Object?>{};

  static List<String> _strings(Object? value) => value is List
      ? value.whereType<String>().toList(growable: false)
      : const <String>[];
}

/// The pi tree produced from one legacy file.
class LegacySessionMapping {
  /// Creates a mapping result.
  const LegacySessionMapping({
    required this.entries,
    required this.marker,
    required this.activeLeafId,
    required this.countsByLegacyType,
    required this.duplicateEntryCount,
    required this.orphanParentCount,
  });

  /// pi entries in write order: provenance entry first, active branch last.
  final List<SessionTreeEntry> entries;

  /// The provenance entry (`zuraffa.migration`).
  final CustomEntry marker;

  /// Legacy active leaf, or the last entry when the file carried no `_meta`.
  final String? activeLeafId;

  /// Legacy entry-type histogram, for the migration report.
  final Map<String, int> countsByLegacyType;

  /// Entries collapsed because the v7 store keyed them by id.
  final int duplicateEntryCount;

  /// Entries re-rooted because their parent was absent.
  final int orphanParentCount;
}
