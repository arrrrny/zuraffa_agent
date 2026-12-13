import 'package:test/test.dart';
import 'package:zuraffa_agent/src/domain/entities/agent_turn_record/agent_turn_record.dart';

void main() {
  group('AgentTurnRecord', () {
    test('fromWire(toWire()) round-trips', () {
      final baseline = AgentTurnRecordMockData.single();
      final wire = baseline.toWire();
      final decoded = AgentTurnRecord.fromWire(wire);
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, baseline);
    });
    test('a lens gets and sets one field', () {
      final baseline = AgentTurnRecordMockData.single();
      final other = AgentTurnRecordMockData.single(seed: 1);
      final lens = AgentTurnRecord.lenses.turnIndex;
      expect(lens.path, '/turnIndex');
      expect(lens.get(baseline), baseline.turnIndex);
      final updated = lens.set(baseline, other.turnIndex);
      expect(updated, baseline.copyWith(turnIndex: other.turnIndex));
      expect(AgentTurnRecord.turnIndexPointer, '/turnIndex');
    });
    test('fromWire rejects a corrupt map', () {
      final wire = AgentTurnRecordMockData.single().toWire();
      wire.remove('sessionId');
      expect(AgentTurnRecord.fromWire(wire).isOk, isFalse);
    });
  });
}
