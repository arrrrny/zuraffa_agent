/// zuraffa_agent — a thin, zfa-native Zuraffa wrapper around pi (issue #204).
///
/// The package opens a pi runtime from injected host configuration, installs
/// Zuraffa capability extensions through one seam composed into pi's real
/// `AgentOptions` hooks, and returns pi's own conversations (and, once pi#12
/// lands, submissions, watches, tasks, and outcomes). pi owns every agent loop,
/// provider call, transcript, compaction, and durable scheduler; this package
/// carries none of them.
///
/// Hosts compose the package through explicit dependency injection
/// ([AgentPortRegistry] + [AgentRuntimeConfig] -> [ZuraffaAgent] /
/// [AgentRuntimeFactory]), or register it additively via [ZuraffaAgentPackageModule].
library;

// Runtime module + DI registrar (the ZfaModule seam, FR-007).
export 'src/di/zuraffa_agent_package_registrar.dart';
export 'src/module/zuraffa_agent_package_module.dart';

// Runtime facade + factory (FR-003).
export 'src/runtime/agent_runtime_factory.dart';
// Market propagation onto the turn context (issue #279).
export 'src/runtime/market_context.dart';
export 'src/runtime/agent_reactions.dart';
export 'src/runtime/zuraffa_agent.dart';

// Agent isolate split: pi's loop in a background isolate, patches over
// IsolateZfaLink (ZAG-011, issue #215).
export 'src/runtime/agent_isolate_host.dart';
export 'src/runtime/agent_isolate_worker.dart';
// Durability: the isolate's turns under the kernel WAL + supervisor
// (ZAG-012, issue #216).
export 'src/runtime/agent_supervisor_runner.dart';
// App-lifecycle vocabulary forwarded into the suspend/resume checkpoint
// (issue #279), mirroring Flutter's AppLifecycleState names.
export 'src/runtime/app_lifecycle.dart';
// CLI + background daemon: authenticated, versioned SocketZfaLink attach
// (ZAG-015, issue #221).
export 'src/runtime/agent_daemon_server.dart';

// Configuration + host-injection ports (FR-006).
export 'src/config/agent_port_registry.dart';
export 'src/ports/agent_approval_port.dart';
export 'src/ports/agent_artifact_port.dart';
export 'src/ports/agent_credential_port.dart';
export 'src/ports/agent_egress_port.dart';
export 'src/ports/agent_lifecycle_port.dart';
export 'src/ports/agent_storage_port.dart';
export 'src/ports/agent_telemetry_port.dart';

// Extension-installation seam (FR-009).
export 'src/extensions/agent_extension_hooks.dart';
export 'src/extensions/extension_bootstrap.dart';
export 'src/extensions/zuraffa_extension.dart';

// pi construction boundary (FR-005).
export 'src/pi_bridge/pi_runtime_adapter.dart';
export 'src/pi_bridge/pi_session_sync.dart';

// Tool wire boundary: fromWire validation, approval policy, context
// propagation (#210, ZAG-006).
export 'src/pi_bridge/builtin_pi_usecase_tools.dart';
export 'src/pi_bridge/pi_tool_wire_bridge.dart';
// Tool catalog AgentRuntimeConfig.toolNames resolves against (issue #312).
export 'src/pi_bridge/pi_tool_registry.dart';

// pi event -> Zuraffa projection bridge (issue #213, ZAG-005).
export 'src/pi_bridge/pi_event_patch_projector.dart';
// ZfaContext <-> pi bridge: cancellation, deadline and cost accounting
// (ZAG-004, issue #212).
export 'src/pi_bridge/pi_context_adapter.dart';

// Zorphy-generated data entities (constitution IX).
export 'src/domain/entities/agent_artifact_descriptor/agent_artifact_descriptor.dart';
export 'src/domain/entities/agent_runtime_config/agent_runtime_config.dart';

// Agent domain projections (issue #208).
export 'src/domain/entities/agent_session_document/agent_session_document.dart';
export 'src/domain/entities/agent_turn_record/agent_turn_record.dart';
export 'src/domain/entities/tool_execution_record/tool_execution_record.dart';
export 'src/domain/policies/agent_policies.dart';
export 'src/domain/policies/compaction_policy.dart';

// Session maintenance use cases: compaction, branching, skills (ZAG-010,
// issue #219).
export 'src/domain/usecases/session_maintenance_usecases.dart';

// Agent command intents (issue #209).
export 'src/domain/intents/agent_reaction_intent.dart';
export 'src/domain/intents/agent_session_intent.dart';
export 'src/domain/intents/agent_turn_intent.dart';
export 'src/domain/intents/context_maintenance_intent.dart';
export 'src/domain/intents/tool_approval_intent.dart';

// The zorphy surface a generated `@ZorphyState` part names (patch-wire and
// boundary symbols). zuraffa_core is the Layer-1/2 kernel and re-exports only
// its own surface (issue #278), so generated state libraries import this
// package surface instead of carrying a hand-written shim library
// (arrrrny/zuraffa_codegen#643).
export 'package:zorphy_annotation/zorphy_annotation.dart'
    show
        BoundaryErr,
        BoundaryOk,
        PatchValue,
        ZorphyBoundaryResult,
        ZorphyBoundedWireEncodable,
        ZorphyIntentBase,
        ZorphyLens,
        ZorphyPatch,
        ZorphyPatchWire,
        ZorphyState,
        ZorphyStateBase,
        ZorphyWireMode;

// Turn-driving use cases (issue #214, ZAG-008).
export 'src/domain/usecases/prompt_and_steer_usecases.dart';
// Tool-approval use cases over the generated intents (issue #218, ZAG-009).
export 'src/domain/usecases/tool_approval_usecases.dart';
// Session resume as zfa-generated ZfaUseCase / ZfaDurableUseCase archetypes
// (issue #279).
export 'src/domain/usecases/resume_session.dart';
export 'src/domain/usecases/resume_session_durable.dart';
// One pi turn as the kernel's stream archetype (issue #279).
export 'src/domain/usecases/stream_agent_events_usecase.dart';

// Governance entities + value objects (issue #205, constitution IX).
export 'src/governance/entities/agent_audit_record.dart';
export 'src/governance/entities/agent_evaluation_report.dart';
export 'src/governance/entities/governance_policy.dart';
export 'src/governance/entities/redaction_rule.dart';
export 'src/governance/entities/risk_tier.dart';

// Governance policy resolution (issue #205, FR-001/FR-002).
export 'src/governance/policy_resolver.dart';

// Governance extension over pi (issue #205, FR-001/FR-002/FR-003).
export 'src/governance/governance_extension.dart';

// Observability utilities (issue #205, FR-005).
export 'src/observability/audit_recorder.dart';
export 'src/observability/agent_xray.dart';
export 'src/observability/agent_xray_extensions.dart';
export 'src/observability/secret_scrubber.dart';

// LLM/provider resilience: failure normalization + guarded failover
// (issue #279).
export 'src/resilience/llm_resilience.dart';
// Progressive backoff for 429/transient provider responses (issue #314).
export 'src/resilience/provider_backoff.dart';

// Approval gate (issue #205, FR-004, pi#12-gated).
export 'src/approvals/approval_gate.dart';

// Artifact routing (issue #205, FR-007).
export 'src/artifacts/artifact_router.dart';

// MCP delegation to pi-mcp (issue #205, FR-006).
export 'src/mcp/mcp_adapter.dart';

// Eval/cassette delegation to pi-evals (issue #205, FR-007).
export 'src/eval/eval_adapter.dart';

// v7 -> v1 data migration (issue #223): legacy JSONL sessions become pi trees
// and ZfaStore projections. No v7 code or type is imported.
export 'src/migration/legacy_session_codec.dart';
export 'src/migration/legacy_session_migrator.dart';

// pi's own types the wrapper hands back — re-exported so hosts need not depend
// on pi directly (FR-005: the package declares pi and re-exports its types).
export 'package:pi/pi.dart';
