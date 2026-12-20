import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../../zuraffa_agent.dart';
import '../../domain/entities/agent_session_document/agent_session_document.dart';
import '../../domain/usecases/prompt_and_steer_usecases.dart';
import '../../domain/usecases/tool_approval_usecases.dart';
import 'agent_ui_state.zfa.dart';

final class AgentSessionDocumentController
    extends
        ZfaController<AgentSessionDocumentUiState, ZorphyIntentBase, Object> {
  AgentSessionDocumentController(
    AgentSessionDocumentUiState initialUi,
    this._promptAgentUseCase,
    this._approveToolUseCase,
    this._rejectToolUseCase,
  ) {
    _state = ZfaSignal<AgentSessionDocumentUiState>(this, initialUi);
  }

  late final ZfaSignal<AgentSessionDocumentUiState> _state;

  bool _disposed = false;

  final Map<String, int> _sliceGenerations = <String, int>{};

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
    if (_disposed) {
      return Future.value(
        Result<Object?, AppFailure>.err(
          AppFailure.policyDenied(
            message: 'The controller has been disposed',
            code: 'controller.disposed',
          ),
        ),
      );
    }
    return switch (intent) {
      final PromptAgentIntent typed => _runPromptAgent(typed, ctx),
      final ApproveToolIntent typed => _runApproveTool(typed, ctx),
      final RejectToolIntent typed => _runRejectTool(typed, ctx),
      _ => Future.value(
        Result<Object?, AppFailure>.err(
          AppFailure.unexpected(message: 'Unhandled intent $intent'),
        ),
      ),
    };
  }

  int _nextSliceGeneration(String slice) {
    final int next = (_sliceGenerations[slice] ?? 0) + 1;
    _sliceGenerations[slice] = next;
    return next;
  }

  void patchUiState(
    AgentSessionDocumentUiState Function(AgentSessionDocumentUiState) patch,
  ) {
    if (_disposed) return;
    _state.value = patch(_state.value);
  }

  void _patchSlice(
    String slice,
    int generation,
    AgentSessionDocumentUiState Function(AgentSessionDocumentUiState) patch,
  ) {
    if (_sliceGenerations[slice] != generation) return;
    patchUiState(patch);
  }

  @override
  void dispose() {
    _disposed = true;
    _state.dispose();
  }

  Future<Result<Object?, AppFailure>> _runPromptAgent(
    PromptAgentIntent intent,
    ZfaContext ctx,
  ) async {
    final int generation = _nextSliceGeneration('activeSlice');
    _patchSlice('activeSlice', generation, (ui) {
      return ui.copyWith(
        activeSlice: AsyncSlice<AgentSessionDocument>.loading(),
      );
    });
    try {
      final result = await _promptAgentUseCase.call(intent, ctx);
      _patchSlice('activeSlice', generation, (ui) {
        return ui.copyWith(
          activeSlice: result.fold(
            (value) => AsyncSliceReady<AgentSessionDocument>(data: value),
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
      _patchSlice('activeSlice', generation, (ui) {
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
    final int generation = _nextSliceGeneration('approvalSlice');
    _patchSlice('approvalSlice', generation, (ui) {
      return ui.copyWith(approvalSlice: AsyncSlice<void>.loading());
    });
    try {
      final result = await _approveToolUseCase.call(intent, ctx);
      _patchSlice('approvalSlice', generation, (ui) {
        return ui.copyWith(
          approvalSlice: result.fold(
            (value) => AsyncSliceReady<void>(data: null),
            (failure) => AsyncSlice<void>.failed(failure: failure),
          ),
        );
      });
      final normalized = result.fold(
        (value) => Result<Object?, AppFailure>.ok(null),
        (failure) => Result<Object?, AppFailure>.err(failure),
      );
      return normalized;
    } on Object catch (error, stackTrace) {
      final failure = AppFailure.from(error, stackTrace);
      _patchSlice('approvalSlice', generation, (ui) {
        return ui.copyWith(
          approvalSlice: AsyncSlice<void>.failed(failure: failure),
        );
      });
      return Result<Object?, AppFailure>.err(failure);
    }
  }

  Future<Result<Object?, AppFailure>> _runRejectTool(
    RejectToolIntent intent,
    ZfaContext ctx,
  ) async {
    final int generation = _nextSliceGeneration('approvalSlice');
    _patchSlice('approvalSlice', generation, (ui) {
      return ui.copyWith(approvalSlice: AsyncSlice<void>.loading());
    });
    try {
      final result = await _rejectToolUseCase.call(intent, ctx);
      _patchSlice('approvalSlice', generation, (ui) {
        return ui.copyWith(
          approvalSlice: result.fold(
            (value) => AsyncSliceReady<void>(data: null),
            (failure) => AsyncSlice<void>.failed(failure: failure),
          ),
        );
      });
      final normalized = result.fold(
        (value) => Result<Object?, AppFailure>.ok(null),
        (failure) => Result<Object?, AppFailure>.err(failure),
      );
      return normalized;
    } on Object catch (error, stackTrace) {
      final failure = AppFailure.from(error, stackTrace);
      _patchSlice('approvalSlice', generation, (ui) {
        return ui.copyWith(
          approvalSlice: AsyncSlice<void>.failed(failure: failure),
        );
      });
      return Result<Object?, AppFailure>.err(failure);
    }
  }
}
