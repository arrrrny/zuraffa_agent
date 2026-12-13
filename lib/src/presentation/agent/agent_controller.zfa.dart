import 'package:zuraffa/zuraffa.dart';

import '../../domain/usecases/approve_tool_use_case.dart';
import '../../domain/usecases/prompt_agent_use_case.dart';
import '../../domain/usecases/reject_tool_use_case.dart';
import 'agent_intents.dart';
import 'agent_ui_state.zfa.dart';

final class AgentSessionDocumentController
    extends
        ZfaController<AgentSessionDocumentUiState, ZorphyIntentBase, Object> {
  AgentSessionDocumentController(
    AgentSessionDocumentUiState initialUi, {
    required PromptAgentUseCase promptAgentUseCase,
    required ApproveToolUseCase approveToolUseCase,
    required RejectToolUseCase rejectToolUseCase,
  }) : _promptAgentUseCase = promptAgentUseCase,
       _approveToolUseCase = approveToolUseCase,
       _rejectToolUseCase = rejectToolUseCase {
    _state = ZfaSignal<AgentSessionDocumentUiState>(this, initialUi);
  }

  late final ZfaSignal<AgentSessionDocumentUiState> _state;

  final PromptAgentUseCase _promptAgentUseCase;

  final ApproveToolUseCase _approveToolUseCase;

  final RejectToolUseCase _rejectToolUseCase;

  @override
  ZfaSignal<AgentSessionDocumentUiState> get state {
    return _state;
  }

  @override
  Future<Result<Object?, AppFailure>> dispatch(
    ZorphyIntentBase intent,
    ZfaContext ctx,
  ) {
    return switch (intent) {
      PromptAgentIntent() => _runPromptAgent(intent, ctx),
      ApproveToolIntent() => _runApproveTool(intent, ctx),
      RejectToolIntent() => _runRejectTool(intent, ctx),
      _ => Future.value(
        Result<Object?, AppFailure>.err(
          AppFailure.unexpected(message: 'Unhandled intent $intent'),
        ),
      ),
    };
  }

  void patchUiState(
    AgentSessionDocumentUiState Function(AgentSessionDocumentUiState) patch,
  ) {
    _state.value = patch(_state.value);
  }

  @override
  void dispose() {}
  Future<Result<Object?, AppFailure>> _runPromptAgent(
    PromptAgentIntent intent,
    ZfaContext ctx,
  ) async {
    patchUiState((ui) {
      return ui.copyWith(
        activeSlice: AsyncSlice<AgentSessionDocument>.loading(),
      );
    });
    try {
      final result = await _promptAgentUseCase.call(intent, ctx);
      patchUiState((ui) {
        return ui.copyWith(
          activeSlice: result.fold(
            (value) => AsyncSlice<AgentSessionDocument>.ready(
              data: value,
              isRefreshing: false,
            ),
            (failure) =>
                AsyncSlice<AgentSessionDocument>.failed(failure: failure),
          ),
        );
      });
      final normalized = result.fold(
        (value) => Result<Object?, AppFailure>.ok(value),
        (failure) => Result<Object?, AppFailure>.err(failure),
      );
      return normalized;
    } on Object catch (error, stackTrace) {
      final failure = AppFailure.from(error, stackTrace);
      patchUiState((ui) {
        return ui.copyWith(
          activeSlice: AsyncSlice<AgentSessionDocument>.failed(
            failure: failure,
          ),
        );
      });
      return Result<Object?, AppFailure>.err(failure);
    }
  }

  Future<Result<Object?, AppFailure>> _runApproveTool(
    ApproveToolIntent intent,
    ZfaContext ctx,
  ) async {
    patchUiState((ui) {
      return ui.copyWith(submitSlice: AsyncSlice<void>.loading());
    });
    try {
      final result = await _approveToolUseCase.call(intent, ctx);
      patchUiState((ui) {
        return ui.copyWith(
          submitSlice: result.fold(
            (value) => AsyncSlice<void>.ready(data: value, isRefreshing: false),
            (failure) => AsyncSlice<void>.failed(failure: failure),
          ),
        );
      });
      final normalized = result.fold(
        (value) => Result<Object?, AppFailure>.ok(value),
        (failure) => Result<Object?, AppFailure>.err(failure),
      );
      return normalized;
    } on Object catch (error, stackTrace) {
      final failure = AppFailure.from(error, stackTrace);
      patchUiState((ui) {
        return ui.copyWith(
          submitSlice: AsyncSlice<void>.failed(failure: failure),
        );
      });
      return Result<Object?, AppFailure>.err(failure);
    }
  }

  Future<Result<Object?, AppFailure>> _runRejectTool(
    RejectToolIntent intent,
    ZfaContext ctx,
  ) async {
    patchUiState((ui) {
      return ui.copyWith(submitSlice: AsyncSlice<void>.loading());
    });
    try {
      final result = await _rejectToolUseCase.call(intent, ctx);
      patchUiState((ui) {
        return ui.copyWith(
          submitSlice: result.fold(
            (value) => AsyncSlice<void>.ready(data: value, isRefreshing: false),
            (failure) => AsyncSlice<void>.failed(failure: failure),
          ),
        );
      });
      final normalized = result.fold(
        (value) => Result<Object?, AppFailure>.ok(value),
        (failure) => Result<Object?, AppFailure>.err(failure),
      );
      return normalized;
    } on Object catch (error, stackTrace) {
      final failure = AppFailure.from(error, stackTrace);
      patchUiState((ui) {
        return ui.copyWith(
          submitSlice: AsyncSlice<void>.failed(failure: failure),
        );
      });
      return Result<Object?, AppFailure>.err(failure);
    }
  }
}
