// The tool-row index: this projector's retained [ToolExecutionRecord] rows,
// ordered by turn then id, seeded from the store and updated in step by
// [PiEventPatchProjector.flush] so the ordered view never re-scans the
// session's whole tool history.
part of '../pi_event_patch_projector.dart';

/// The projector's retained tool rows, ordered by turn then tool-call id.
class _ToolRowIndex {
  /// Seeds the index from every tool row of [sessionId] in [store] and
  /// returns the ordered view.
  List<ToolExecutionRecord> load(ZfaStore store, String sessionId) {
    // One store can serve several sessions: this projector's view is only the
    // rows keyed by its own sessionId, never a sibling session's tools.
    final records = store
        .readAll(ToolExecutionRecord.descriptor)
        .where((record) => record.sessionId == sessionId);
    for (final record in records) {
      _rows[record.toolCallId] = record;
    }
    return ordered();
  }

  /// Records [record] under its tool-call id.
  void remember(String toolCallId, ToolExecutionRecord record) =>
      _rows[toolCallId] = record;

  /// Forgets the row keyed by [toolCallId].
  void forget(String toolCallId) => _rows.remove(toolCallId);

  /// The retained rows, ordered by turn then id, as an unmodifiable list.
  List<ToolExecutionRecord> ordered() {
    final records = _rows.values.toList()
      ..sort((a, b) {
        final byTurn = a.turnIndex.compareTo(b.turnIndex);
        return byTurn != 0 ? byTurn : a.toolCallId.compareTo(b.toolCallId);
      });
    return List<ToolExecutionRecord>.unmodifiable(records);
  }

  final Map<String, ToolExecutionRecord> _rows =
      <String, ToolExecutionRecord>{};
}
