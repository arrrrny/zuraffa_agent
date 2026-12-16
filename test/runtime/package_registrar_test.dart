// The package registrar is import-scoped registration (spec 025, FR-004/005).
import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  test('registerZuraffaAgentPackage runs against an empty registry', () {
    final registry = ZfaTypeRegistry();
    expect(() => registerZuraffaAgentPackage(registry), returnsNormally);
  });
}
