/// Migrates a retired zuraffa_agent v7 JSONL session into a pi session tree
/// and projects it into a [ZfaStore].
///
/// The legacy file is opened read-only and is never rewritten: after the
/// migration the pi tree is the single writer of the transcript and the store
/// is a rebuildable projection of it ([PiSessionSync]), so there is no
/// dual-writer window. The target is written to a sibling temp file and
/// renamed into place, which makes an interrupted run recoverable by simply
/// running it again.
library;

import 'dart:convert';
import 'dart:io';

import 'package:pi/pi.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../pi_bridge/pi_session_sync.dart';
import 'legacy_session_codec.dart';

/// What one migration run did.
class LegacySessionMigrationReport {
  /// Creates a report.
  const LegacySessionMigrationReport({
    required this.sourcePath,
    required this.targetPath,
    required this.sourceSchemaVersion,
    required this.targetSchemaVersion,
    required this.sourceEntryCount,
    required this.migratedEntryCount,
    required this.countsByLegacyType,
    this.activeLeafId,
    this.alreadyMigrated = false,
    this.tearLineNumber,
    this.tearReason,
  });

  /// The v7 JSONL file that was read.
  final String sourcePath;

  /// The pi JSONL tree that was written (or already valid).
  final String targetPath;

  /// Schema version read from the legacy header (1 when absent).
  final int sourceSchemaVersion;

  /// Projection contract version stamped into the pi tree.
  final int targetSchemaVersion;

  /// Entry lines read from the source (before id dedupe).
  final int sourceEntryCount;

  /// Entries written to the pi tree.
  final int migratedEntryCount;

  /// Legacy entry-type histogram.
  final Map<String, int> countsByLegacyType;

  /// Active leaf preserved from the source `_meta` line.
  final String? activeLeafId;

  /// True when the target already held this exact migration.
  final bool alreadyMigrated;

  /// Source torn-tail line, when the v7 file ended mid-write.
  final int? tearLineNumber;

  /// Why the source tail was torn.
  final String? tearReason;
}

/// Migrates legacy JSONL sessions into pi trees.
class LegacySessionMigrator {
  /// Creates a migrator from [sourcePath] to [targetPath].
  const LegacySessionMigrator({
    required this.sourcePath,
    required this.targetPath,
  });

  /// The v7 JSONL session to read.
  final String sourcePath;

  /// The pi JSONL tree to write.
  final String targetPath;

  /// Runs the migration.
  ///
  /// A second run over an already-complete target is a no-op
  /// ([LegacySessionMigrationReport.alreadyMigrated]). A target left behind by
  /// an interrupted run is detected (its provenance entry does not match the
  /// source, or its entry set is incomplete) and rewritten. [force] rewrites
  /// even a valid target.
  Future<LegacySessionMigrationReport> run({bool force = false}) async {
    final sourceFile = File(sourcePath);
    final sourceBytes = await sourceFile.readAsBytes();
    final fingerprint = _fingerprint(sourceBytes);
    final lines = const LineSplitter().convert(
      utf8.decode(sourceBytes, allowMalformed: true),
    );
    final parsed = LegacySessionCodec.parse(lines);

    final migratedAt = parsed.entries.isEmpty
        ? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)
        : parsed.entries
              .map((e) => DateTime.tryParse(e['timestamp'] as String? ?? ''))
              .whereType<DateTime>()
              .fold<DateTime>(
                DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
                (latest, stamp) => stamp.isAfter(latest) ? stamp : latest,
              );
    final mapping = LegacySessionCodec.map(
      parsed,
      sourceFingerprint: fingerprint,
      migratedAt: migratedAt,
    );
    final expectedIds = mapping.entries
        .map((entry) => entry.id)
        .toList(growable: false);

    if (!force && await _targetIsCurrent(expectedIds, fingerprint)) {
      return _report(parsed: parsed, mapping: mapping, alreadyMigrated: true);
    }

    final temp = File('$targetPath.migrating');
    // A stale temp file is the fingerprint of a crash mid-write: discard it.
    if (temp.existsSync()) await temp.delete();

    final storage = JsonlSessionStorage(temp.path);
    await storage.init();
    try {
      for (final entry in mapping.entries) {
        await storage.appendEntry(entry);
      }
      await storage.setLeafId(mapping.activeLeafId);
    } finally {
      await storage.close();
    }

    // Verify the staged tree before it becomes visible under the real name.
    final staged = JsonlSessionStorage(temp.path);
    await staged.init();
    final stagedIds = (await staged.loadEntries())
        .map((entry) => entry.id)
        .toList(growable: false);
    await staged.close();
    if (!_sameIds(stagedIds, expectedIds)) {
      await temp.delete();
      throw StateError(
        'staged pi tree is incomplete: expected ${expectedIds.length} '
        'entries, found ${stagedIds.length}',
      );
    }

    await temp.rename(targetPath);

    return _report(parsed: parsed, mapping: mapping, alreadyMigrated: false);
  }

  LegacySessionMigrationReport _report({
    required LegacySessionFile parsed,
    required LegacySessionMapping mapping,
    required bool alreadyMigrated,
  }) => LegacySessionMigrationReport(
    sourcePath: sourcePath,
    targetPath: targetPath,
    sourceSchemaVersion: parsed.schemaVersion,
    targetSchemaVersion: piSessionProjectionVersion,
    sourceEntryCount: parsed.entries.length,
    migratedEntryCount: mapping.entries.length,
    countsByLegacyType: Map.unmodifiable(mapping.countsByLegacyType),
    activeLeafId: mapping.activeLeafId,
    alreadyMigrated: alreadyMigrated,
    tearLineNumber: parsed.tearLineNumber,
    tearReason: parsed.tearReason,
  );

  Future<bool> _targetIsCurrent(
    List<String> expectedIds,
    String fingerprint,
  ) async {
    final target = File(targetPath);
    if (!target.existsSync()) return false;
    final storage = JsonlSessionStorage(targetPath);
    await storage.init();
    try {
      final entries = await storage.loadEntries();
      CustomEntry? marker;
      for (final entry in entries.whereType<CustomEntry>()) {
        if (entry.customType == migrationMarkerType) {
          marker = entry;
          break;
        }
      }
      if (marker == null || marker.data?['sourceFingerprint'] != fingerprint) {
        return false;
      }
      final ids = entries.map((entry) => entry.id).toList(growable: false);
      return _sameIds(ids, expectedIds);
    } finally {
      await storage.close();
    }
  }
}

/// Projects a migrated pi tree into [store] with [PiSessionSync].
///
/// The pi tree is the authority; the store rows are rebuilt from the preserved
/// active branch. Running it twice converges on the same rows.
Future<AgentSessionDocument> projectMigratedSession({
  required String piSessionPath,
  required ZfaStore store,
  required String sessionId,
  required String workingDirectory,
  String modelId = 'unknown',
  String providerId = 'unknown',
}) async {
  final storage = JsonlSessionStorage(piSessionPath);
  await storage.init();
  try {
    final session = Session(storage);
    final sync = PiSessionSync(
      session: session,
      store: store,
      sessionId: sessionId,
      workingDirectory: workingDirectory,
      modelId: modelId,
      providerId: providerId,
    );
    return await sync.resume();
  } finally {
    await storage.close();
  }
}

/// Deterministic 32-bit FNV-1a over [bytes], as 8 hex chars.
///
/// Identity for idempotency only (is this target the migration of this
/// source?) — not a security hash.
String _fingerprint(List<int> bytes) {
  var hash = 0x811c9dc5;
  for (final byte in bytes) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

bool _sameIds(List<String> actual, List<String> expected) {
  if (actual.length != expected.length) return false;
  for (var i = 0; i < actual.length; i++) {
    if (actual[i] != expected[i]) return false;
  }
  return true;
}
