import 'package:test/test.dart';
import 'package:zuraffa_agent/src/domain/entities/tool_execution_record/tool_execution_record.dart';

void main() {
  group('ToolExecutionRecord', () {
    test('descriptor carries the principal key', () {
      final baseline = ToolExecutionRecordMockData.single();
      expect(ToolExecutionRecord.descriptor.principalKeyFields.length, 2);
      expect(
        ToolExecutionRecord.descriptor.principalKeyFields.first.name,
        'sessionId',
      );
      expect(
        ToolExecutionRecord.descriptor.principalKeyFields.last.name,
        'toolCallId',
      );
      expect(ToolExecutionRecord.descriptor.encodeKey(baseline), {
        'sessionId': baseline.sessionId,
        'toolCallId': baseline.toolCallId,
      });
      expect(ToolExecutionRecord.descriptor.validateKey(baseline).isOk, isTrue);
      expect(
        ToolExecutionRecord.descriptor.keyDigest(baseline),
        ToolExecutionRecord.descriptor.keyDigest(
          ToolExecutionRecordMockData.single(),
        ),
      );
      expect(
        ToolExecutionRecord.descriptor.keyComponent(baseline, 'sessionId'),
        baseline.sessionId,
      );
    });
    test('a patch applies field by field', () {
      final baseline = ToolExecutionRecordMockData.single();
      final patch = ToolExecutionRecordMockData.samplePatch();
      final applied = patch.apply(baseline);
      expect(ToolExecutionRecordPatch().isEmpty, isTrue);
      expect(
        ToolExecutionRecordPatch.diff(baseline, applied).apply(baseline),
        applied,
      );
      final decoded = ToolExecutionRecordPatch.fromWire(
        patch.toEnvelope(principalKey: baseline.principalKey),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull!.apply(baseline), applied);
    });
    test('a lens gets and sets one field', () {
      final baseline = ToolExecutionRecordMockData.single();
      final other = ToolExecutionRecordMockData.single(seed: 1);
      final lens = ToolExecutionRecord.lenses.turnIndex;
      expect(lens.path, '/turnIndex');
      expect(lens.get(baseline), baseline.turnIndex);
      final updated = lens.set(baseline, other.turnIndex);
      expect(updated, baseline.copyWith(turnIndex: other.turnIndex));
      expect(ToolExecutionRecordFields.turnIndex.pointer, '/turnIndex');
      expect(ToolExecutionRecord.resolvePath('/turnIndex'), isNotNull);
    });
    test('fromWire(toWire()) round-trips', () {
      final baseline = ToolExecutionRecordMockData.single();
      final wire = baseline.toWire();
      final decoded = ToolExecutionRecord.fromWire(wire);
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, baseline);
      expect(
        ToolExecutionRecord.descriptor.fromWire(wire).valueOrNull,
        baseline,
      );
    });
    test('fromWire rejects a corrupt map', () {
      final wire = ToolExecutionRecordMockData.single().toWire();
      wire.remove('sessionId');
      expect(ToolExecutionRecord.fromWire(wire).isOk, isFalse);
    });
  });
}
