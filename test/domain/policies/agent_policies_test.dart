import 'package:test/test.dart';
import 'package:zuraffa_agent/src/domain/policies/agent_policies.dart';

void main() {
  group('ToolApprovalPolicy', () {
    test('auto round-trips its discriminator tag', () {
      final wire = ToolApprovalAutoMockData.single().toWire();
      expect(wire['policy'], 'tool_approval_auto');
      final decoded = ToolApprovalPolicy.fromWire(wire);
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, isA<ToolApprovalAuto>());
    });
    test('ask round-trips the toolNames payload', () {
      final policy = ToolApprovalAsk.fromTrusted(toolNames: ['read', 'edit']);
      final wire = policy.toWire();
      expect(wire['policy'], 'tool_approval_ask');
      final decoded = ToolApprovalPolicy.fromWire(wire);
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, policy);
      expect((decoded.valueOrNull! as ToolApprovalAsk).toolNames, [
        'read',
        'edit',
      ]);
    });
    test('deny round-trips the reason payload', () {
      const policy = ToolApprovalDeny.fromTrusted(reason: 'never');
      final wire = policy.toWire();
      expect(wire['policy'], 'tool_approval_deny');
      final decoded = ToolApprovalPolicy.fromWire(wire);
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, policy);
    });
    test('fromWire rejects an unknown discriminator', () {
      final decoded = ToolApprovalPolicy.fromWire({'policy': 'nope'});
      expect(decoded.isOk, isFalse);
    });
  });
}
