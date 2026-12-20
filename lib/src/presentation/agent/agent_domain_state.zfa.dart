import 'package:zuraffa_core/zuraffa_core.dart';

import '../../../zuraffa_agent.dart';

part 'agent_domain_state.zfa.zorphy.dart';

@ZorphyState()
abstract class $AgentSessionDocumentDomainState {
  ZfaFeatureState<AgentSessionDocument> get featureState;

  /// The session's live run phase; `AgentRunPhaseStreaming` carries the
  /// `streamingText` the workspace binds (`domain:/runPhase/streamingText`).
  AgentRunPhase get runPhase;
  AsyncSlice<AgentSessionDocument>? sliceFor(String id) {
    return featureState.get(id);
  }

  void bindEntity(AgentSessionDocument entity) {
    featureState.put(
      entity,
      AsyncSliceReady<AgentSessionDocument>(data: entity),
    );
  }
}
