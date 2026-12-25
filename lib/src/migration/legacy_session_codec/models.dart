// The data contracts of the legacy session codec: the schema constants,
// the parsed file, the schema error, and the mapping result.
part of '../legacy_session_codec.dart';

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
