import 'package:test/test.dart';
import 'package:zuraffa_agent/src/domain/policies/compaction_policy.dart';

void main() {
  group('CompactionPolicy', () {
    test('disabled round-trips its discriminator tag', () {
      final wire = CompactionDisabledMockData.single().toWire();
      expect(wire['policy'], 'compaction_disabled');
      final decoded = CompactionPolicy.fromWire(wire);
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, isA<CompactionDisabled>());
    });
    test('threshold round-trips its payload', () {
      const policy = CompactionThreshold.fromTrusted(
        maxInputTokens: 120000,
        keepRecentTurns: 4,
      );
      final wire = policy.toWire();
      expect(wire['policy'], 'compaction_threshold');
      final decoded = CompactionPolicy.fromWire(wire);
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, policy);
    });
    test('summarize round-trips its payload', () {
      const policy = CompactionSummarize.fromTrusted(targetTokens: 8000);
      final wire = policy.toWire();
      expect(wire['policy'], 'compaction_summarize');
      final decoded = CompactionPolicy.fromWire(wire);
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, policy);
    });
    test('fromWire rejects an unknown discriminator', () {
      expect(CompactionPolicy.fromWire({'policy': 'nope'}).isOk, isFalse);
    });
  });
}
