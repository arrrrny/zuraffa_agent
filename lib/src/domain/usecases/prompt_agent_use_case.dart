/// Library forwarder for [PromptAgentUseCase].
///
/// The use case is defined with its siblings in `prompt_and_steer_usecases.dart`. The generated
/// `AgentSessionDocumentController` imports each intent's use case from
/// `domain/usecases/<snake_case_class>.dart` (zuraffa_codegen's fixed VPC
/// layout), so this file gives that import a canonical target without
/// duplicating the implementation.
library;

export 'prompt_and_steer_usecases.dart' show PromptAgentUseCase;
