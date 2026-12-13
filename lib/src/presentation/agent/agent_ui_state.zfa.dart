import 'package:zuraffa/zuraffa.dart';

import 'agent_intents.dart';

part 'agent_ui_state.zfa.zorphy.dart';

@ZorphyState()
abstract class $AgentSessionDocumentUiState {
  ZorphyPatch<AgentSessionDocument>? get editDraft;
  AsyncSlice<AgentSessionDocument> get activeSlice;
  AsyncSlice<void> get submitSlice;
}
