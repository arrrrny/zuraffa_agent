import 'package:test/test.dart';
import 'package:zuraffa/zuraffa.dart';
import 'package:zuraffa_agent/src/domain/entities/agent_session_document/agent_session_document.dart';
import 'package:zuraffa_agent/src/presentation/agent/agent_controller.zfa.dart';
import 'package:zuraffa_agent/src/presentation/agent/agent_ui_state.zfa.dart';

void main() {
  group('AgentSessionDocumentController', () {
    // The generated controller and state pair are excluded from static
    // analysis (upstream lint infos, arrrrny/zuraffa_codegen#643), so this
    // test is what keeps them compiling: resolving the constructor tear-off
    // type-checks the controller against its use-case dependencies, and the
    // state instance exercises the zorphy-generated part.
    test('compiles against the agent domain use cases', () {
      expect(AgentSessionDocumentController.new, isA<Function>());
    });

    test('the generated UiState carries the active and submit slices', () {
      final ui = AgentSessionDocumentUiState.fromTrusted(
        activeSlice: AsyncSlice<AgentSessionDocument>.idle(),
        submitSlice: AsyncSlice<void>.idle(),
      );
      expect(ui.activeSlice, isA<AsyncSlice<AgentSessionDocument>>());
      expect(ui.submitSlice, isA<AsyncSlice<void>>());
      expect(ui.editDraft, isNull);
    });
  });
}
