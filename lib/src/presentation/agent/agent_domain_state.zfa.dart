import 'package:zuraffa/zuraffa.dart';

import 'agent_intents.dart';

part 'agent_domain_state.zfa.zorphy.dart';

@ZorphyState()
abstract class $AgentSessionDocumentDomainState {
  ZfaFeatureState<AgentSessionDocument> get featureState;
  AsyncSlice<AgentSessionDocument>? sliceFor(String id) {
    return featureState.get(id);
  }

  void bindEntity(AgentSessionDocument entity) {
    featureState.put(
      entity,
      AsyncSlice<AgentSessionDocument>.ready(data: entity, isRefreshing: false),
    );
  }
}
