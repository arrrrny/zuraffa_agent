// The turn-replay ledger: a stable fingerprint per turn end and a bounded set
// of committed turns, so a replayed stream is dropped without double-counting
// tokens (issue #213).
part of '../pi_event_patch_projector.dart';

/// Deduplicates turn ends by a stable fingerprint, bounded to the recent tail.
class _TurnLedger {
  /// The maximum number of committed fingerprints kept; oldest pruned first.
  static const int _maxSize = 32;

  final Set<String> _committed = <String>{};

  /// A stable identity for one turn, or `null` when the turn end carries no
  /// trustworthy identity.
  ///
  /// A `turn_end` is the one accumulating projection, so replaying it would
  /// double-count tokens; message updates and tool patches are absolute and
  /// idempotent on their own. Only an assistant message with a provider id is
  /// deduplicated: without the id two genuinely distinct turns with identical
  /// text and usage are indistinguishable from a replay, and dropping one
  /// silently loses tokens and a turn count. Every other turn end (a null id,
  /// or a non-assistant message) is always committed.
  String? fingerprintOf(TurnEnd event) {
    final message = event.message;
    if (message is! AssistantMessage) return null;
    final id = message.id;
    if (id == null) return null;
    final buffer = StringBuffer()
      ..write(id)
      ..write('|')
      ..write(message.text);
    final usage = message.usage;
    if (usage != null) {
      buffer
        ..write('|')
        ..write(usage.inputTokens)
        ..write(':')
        ..write(usage.outputTokens)
        ..write(':')
        ..write(usage.cacheReadInputTokens);
    }
    for (final toolResult in event.toolResults) {
      buffer
        ..write('|')
        ..write(toolResult.toolCallId)
        ..write(':')
        ..write(toolResult.isError);
    }
    return buffer.toString();
  }

  /// Records [fingerprint] as committed, or answers `false` when it was
  /// already seen (a replay).
  bool commit(String fingerprint) {
    if (!_committed.add(fingerprint)) return false;
    while (_committed.length > _maxSize) {
      _committed.remove(_committed.first);
    }
    return true;
  }
}
