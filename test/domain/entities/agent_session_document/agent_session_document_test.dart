import 'package:test/test.dart';
import 'package:zuraffa_agent/src/domain/entities/agent_session_document/agent_session_document.dart';

void main() {
  group('AgentSessionDocument', () {
    test('descriptor carries the principal key', () {
      final baseline = AgentSessionDocumentMockData.single();
      expect(
        AgentSessionDocument.descriptor.principalKeyFields.single.name,
        'sessionId',
      );
      expect(baseline.principalKey, baseline.sessionId);
      expect(AgentSessionDocument.descriptor.encodeKey(baseline), {
        'sessionId': baseline.sessionId,
      });
      expect(
        AgentSessionDocument.descriptor.validateKey(baseline).isOk,
        isTrue,
      );
      expect(
        AgentSessionDocument.descriptor.keyDigest(baseline),
        AgentSessionDocument.descriptor.keyDigest(
          AgentSessionDocumentMockData.single(),
        ),
      );
      expect(
        AgentSessionDocument.descriptor.keyComponent(baseline, 'sessionId'),
        baseline.sessionId,
      );
    });
    test('a patch applies field by field', () {
      final baseline = AgentSessionDocumentMockData.single();
      final patch = AgentSessionDocumentMockData.samplePatch();
      final applied = patch.apply(baseline);
      expect(AgentSessionDocumentPatch().isEmpty, isTrue);
      expect(
        AgentSessionDocumentPatch.diff(baseline, applied).apply(baseline),
        applied,
      );
      final decoded = AgentSessionDocumentPatch.fromWire(
        patch.toEnvelope(principalKey: baseline.principalKey),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull!.apply(baseline), applied);
    });
    test('a lens gets and sets one field', () {
      final baseline = AgentSessionDocumentMockData.single();
      final other = AgentSessionDocumentMockData.single(seed: 1);
      final lens = AgentSessionDocument.lenses.supervisorCrashCount;
      expect(lens.path, '/supervisorCrashCount');
      expect(lens.get(baseline), baseline.supervisorCrashCount);
      final updated = lens.set(baseline, other.supervisorCrashCount);
      expect(
        updated,
        baseline.copyWith(supervisorCrashCount: other.supervisorCrashCount),
      );
      expect(
        AgentSessionDocumentFields.supervisorCrashCount.pointer,
        '/supervisorCrashCount',
      );
      expect(
        AgentSessionDocument.resolvePath('/supervisorCrashCount'),
        isNotNull,
      );
    });
    test('fromWire(toWire()) round-trips', () {
      final baseline = AgentSessionDocumentMockData.single();
      final wire = baseline.toWire();
      final decoded = AgentSessionDocument.fromWire(wire);
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, baseline);
      expect(
        AgentSessionDocument.descriptor.fromWire(wire).valueOrNull,
        baseline,
      );
    });
    test('fromWire rejects a corrupt map', () {
      final wire = AgentSessionDocumentMockData.single().toWire();
      wire.remove('sessionId');
      expect(AgentSessionDocument.fromWire(wire).isOk, isFalse);
    });
  });
}
