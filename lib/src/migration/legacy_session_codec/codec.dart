// The legacy session codec: parses the retired v7 JSONL session format and
// projects it onto pi's canonical session tree.
part of '../legacy_session_codec.dart';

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
}
