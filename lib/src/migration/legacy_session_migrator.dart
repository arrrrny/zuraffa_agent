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
import 'dart:math';

import 'package:crypto/crypto.dart';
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

/// Renames [file] to [newPath] — the migration's filesystem seam.
///
/// The default is [File.rename]. Windows refuses to rename onto an existing
/// file while POSIX replaces it, so tests inject a fake with Windows semantics
/// to exercise the move-aside/restore fallback on every host.
typedef SessionFileRename = Future<File> Function(File file, String newPath);

/// Migrates legacy JSONL sessions into pi trees.
class LegacySessionMigrator {
  /// Creates a migrator from [sourcePath] to [targetPath].
  ///
  /// [fileRename] is the filesystem rename, for tests that simulate a
  /// platform whose rename cannot replace an existing file.
  const LegacySessionMigrator({
    required this.sourcePath,
    required this.targetPath,
    this.fileRename = _systemRename,
  });

  /// The v7 JSONL session to read.
  final String sourcePath;

  /// The pi JSONL tree to write.
  final String targetPath;

  /// The filesystem rename; see [SessionFileRename]. Defaults to [File.rename].
  final SessionFileRename fileRename;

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

    await File(targetPath).parent.create(recursive: true);
    final temp = _stagedTempFile();
    // A stale temp file from the retired fixed-path staging is the
    // fingerprint of a crash mid-write: discard it.
    final legacyTemp = File('$targetPath.migrating');
    if (await legacyTemp.exists()) await legacyTemp.delete();

    try {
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
        throw StateError(
          'staged pi tree is incomplete: expected ${expectedIds.length} '
          'entries, found ${stagedIds.length}',
        );
      }

      await _replaceTarget(temp);
    } on Object {
      // The staging path is unique to this invocation, so nothing else can
      // own it: a failed or killed run must not leave it behind to accumulate.
      if (await temp.exists()) await temp.delete();
      rethrow;
    }

    return _report(parsed: parsed, mapping: mapping, alreadyMigrated: false);
  }

  /// A staging path unique to this invocation.
  ///
  /// Concurrent migrations of one target must never stage into the same
  /// file: they would interleave their entries and corrupt each other.
  File _stagedTempFile() => File(
    '$targetPath.migrating.$pid.${_stagedCounter++}.${_stagedRandom.nextInt(1 << 32)}',
  );

  /// Moves [staged] over the target, replacing an existing file.
  ///
  /// POSIX `rename` replaces the target atomically. Windows refuses to rename
  /// onto an existing file, so there the old target is moved aside first and
  /// restored if the swap fails.
  Future<void> _replaceTarget(File staged) async {
    final target = File(targetPath);
    try {
      await fileRename(staged, target.path);
      return;
    } on FileSystemException {
      if (!await target.exists()) rethrow;
    }
    final backup = File('${target.path}.replaced.$pid.${_stagedCounter++}');
    await fileRename(target, backup.path);
    try {
      await fileRename(staged, target.path);
    } on Object catch (error, stackTrace) {
      try {
        await fileRename(backup, target.path);
      } on Object catch (restoreError) {
        throw StateError(
          'failed to restore ${target.path} from ${backup.path}: '
          '$restoreError (original failure: $error)',
        );
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
    try {
      await backup.delete();
    } on FileSystemException {
      // The target is already the migrated tree; cleanup is best effort.
    }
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
    if (!await target.exists()) return false;
    final storage = JsonlSessionStorage(targetPath);
    try {
      await storage.init();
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
    } on Object {
      // A corrupt or truncated target is not current: rewrite it.
      return false;
    } finally {
      await storage.close();
    }
  }
}

/// Distinguishes staged temp files of concurrent migrations in one process.
int _stagedCounter = 0;

Future<File> _systemRename(File file, String newPath) => file.rename(newPath);

/// Distinguishes staged temp files across processes that reuse a pid.
final Random _stagedRandom = Random();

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

/// SHA-256 of [bytes], as 64 hex chars.
///
/// Identity for idempotency only (is this target the migration of this
/// source?) — not a security hash.
String _fingerprint(List<int> bytes) => sha256.convert(bytes).toString();

bool _sameIds(List<String> actual, List<String> expected) {
  if (actual.length != expected.length) return false;
  for (var i = 0; i < actual.length; i++) {
    if (actual[i] != expected[i]) return false;
  }
  return true;
}
