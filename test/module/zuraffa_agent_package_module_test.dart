// The package module a consuming app activates: its descriptor registration
// must cover every Zorphy entity the package ships (issue #331).
import 'package:test/test.dart';
import 'package:zuraffa/zuraffa.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

const List<String> _entityTypeNames = <String>[
  'AgentSessionDocument',
  'AgentTurnRecord',
  'ToolExecutionRecord',
  'AgentArtifactDescriptor',
  'AgentAuditRecord',
  'GovernancePolicy',
  'AgentEvaluationReport',
];

void main() {
  const module = ZuraffaAgentPackageModule();

  test('the module registers all 7 Zorphy entity descriptors', () {
    final registry = ZfaTypeRegistry();
    module.registerDescriptors(registry);

    expect(registry.typeNames, containsAll(_entityTypeNames));
  });

  test(
    'a bootstrap over the module persists and reads all 7 entities',
    () async {
      final bootstrap = (await ZuraffaBootstrap.run(
        descriptors: const <ZorphyEntityDescriptor>[],
        modules: const <ZfaModule>[module],
        persistence: const InMemoryPersistenceDescriptor(),
      )).valueOrNull;
      expect(bootstrap, isNotNull, reason: 'ZuraffaBootstrap.run failed');
      addTearDown(bootstrap!.dispose);

      final store = bootstrap.container.requireStore();
      expect(
        bootstrap.container.registry.typeNames,
        containsAll(_entityTypeNames),
      );

      void roundTrip<T extends ZorphyEntityBase<Object?>>(
        ZorphyEntityDescriptor<T> descriptor,
        T entity,
      ) {
        store.upsert(descriptor, entity);
        final key = descriptor.zfaPrincipalKeyOf(entity);
        expect(
          store.read(descriptor, key),
          isNotNull,
          reason: '${descriptor.typeName} read back',
        );
        expect(
          store.readAll(descriptor),
          hasLength(1),
          reason: '${descriptor.typeName} listed',
        );
      }

      roundTrip(
        AgentSessionDocument.descriptor,
        AgentSessionDocumentMockData.single(),
      );
      roundTrip(AgentTurnRecord.descriptor, AgentTurnRecordMockData.single());
      roundTrip(
        ToolExecutionRecord.descriptor,
        ToolExecutionRecordMockData.single(),
      );
      roundTrip(
        AgentArtifactDescriptor.descriptor,
        AgentArtifactDescriptorMockData.single(),
      );
      roundTrip(AgentAuditRecord.descriptor, AgentAuditRecordMockData.single());
      roundTrip(GovernancePolicy.descriptor, GovernancePolicyMockData.single());
      roundTrip(
        AgentEvaluationReport.descriptor,
        AgentEvaluationReportMockData.single(),
      );
    },
  );
}
