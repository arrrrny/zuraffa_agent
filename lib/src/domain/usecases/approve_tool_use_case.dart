/// Library forwarder for [ApproveToolUseCase].
///
/// The use case is defined with its siblings in `tool_approval_usecases.dart`. The generated
/// `AgentSessionDocumentController` imports each intent's use case from
/// `domain/usecases/<snake_case_class>.dart` (zuraffa_codegen's fixed VPC
/// layout), so this file gives that import a canonical target without
/// duplicating the implementation.
library;

export 'tool_approval_usecases.dart' show ApproveToolUseCase;
