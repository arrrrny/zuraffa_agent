import 'package:zuraffa_core/zuraffa_core.dart';

import '../../../zuraffa_agent.dart';

part 'agent_ui_state.zfa.zorphy.dart';

@ZorphyState()
abstract class $AgentSessionDocumentUiState {
  ZorphyPatch<AgentSessionDocument>? get editDraft;
  AsyncSlice<AgentSessionDocument> get activeSlice;
  AsyncSlice<void> get approvalSlice;
  AsyncSlice<void> get submitSlice;
}
