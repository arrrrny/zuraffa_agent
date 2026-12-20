/// Turn-driving use cases over one pi [Agent] (ZAG-008, issue #214).
///
/// pi owns the agent loop; these use cases are the Zuraffa-side entry points
/// for driving it:
///
/// - [PromptAgentUseCase] starts a turn: it binds a [PiContextAdapter] (so
///   cancellation, deadline and budget abort pi, and usage is charged into the
///   context's cost ledger) and a [PiEventPatchProjector] (so pi's events land
///   in the [ZfaStore] projection), runs `piAgent.prompt(...)`, and returns the
///   updated [AgentSessionDocument].
/// - [SteerAgentUseCase] injects a mid-turn redirection into pi's steering
///   queue; [FollowUpAgentUseCase] queues a post-turn task; [AbortTurnUseCase]
///   aborts the active run.
///
/// They extend the kernel's [ZfaUseCase], so each call is `(intent, ctx)`,
/// the cooperative cancellation checkpoint runs before the work, and the
/// operation body answers the raw value on the kernel's [Result] channel.
library;

import 'package:pi/pi.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../pi_bridge/pi_context_adapter.dart';
import '../../pi_bridge/pi_event_patch_projector.dart';
import '../../runtime/market_context.dart';
import '../entities/agent_session_document/agent_session_document.dart';
import '../intents/agent_turn_intent.dart';

/// The projected document for [sessionId].
///
/// Raises a typed [AppFailure.notFound] when the session was never projected:
/// a turn command has no document to report on otherwise.
AgentSessionDocument _readSession(ZfaStore store, String sessionId) {
  final document = store.read(AgentSessionDocument.descriptor, sessionId);
  if (document == null) {
    throw AppFailure.notFound(
      message: 'no agent session document for session "$sessionId"',
    );
  }
  return document;
}

/// The shared dependencies of the turn-driving use cases.
///
/// [store] holds the Zuraffa projection and [agent] is the pi runtime the
/// intent drives. A mixin (rather than a base class) keeps every concrete use
/// case a direct [ZfaUseCase] subclass, the shape the v8 boundary contract
/// proves: an `execute` override is the framework's own entry point only when
/// the `Zfa*` base is on the class itself.
base mixin TurnUseCase<I extends AgentTurnIntent>
    on ZfaUseCase<I, AgentSessionDocument> {
  /// The store holding the rebuildable [AgentSessionDocument] projection.
  ZfaStore get store;

  /// The pi agent this intent drives.
  Agent get agent;
}

/// Runs one prompt turn through pi and projects its events into [ZfaStore].
final class PromptAgentUseCase
    extends ZfaUseCase<PromptAgentIntent, AgentSessionDocument>
    with TurnUseCase<PromptAgentIntent> {
  /// Creates the prompt use case.
  ///
  /// [workingDirectory] is stamped onto a newly seeded session document;
  /// [modelId] / [providerId] default to the agent's own model identity.
  /// [cost] prices pi usage when a provider reports no USD cost, and
  /// [maxTokenBudget] / [maxUsdBudget] bound this turn independently of the
  /// ledger's limits. [frameBudget], [scheduler] and [costEstimator] are the
  /// projector's coalescing knobs.
  const PromptAgentUseCase({
    required this.store,
    required this.agent,
    this.workingDirectory = '',
    this.modelId,
    this.providerId,
    this.cost = const PiUsageCost(),
    this.maxTokenBudget,
    this.maxUsdBudget,
    this.market,
    this.frameBudget = const Duration(milliseconds: 16),
    this.scheduler,
    this.costEstimator,
  });

  @override
  final ZfaStore store;

  @override
  final Agent agent;

  /// Working directory stamped onto the session projection.
  final String workingDirectory;

  /// Model id for the projection; defaults to the agent's model.
  final String? modelId;

  /// Provider id for the projection; defaults to the agent's provider.
  final String? providerId;

  /// Per-token pricing for pi usage.
  final PiUsageCost cost;

  /// Per-turn token ceiling, or `null` for none.
  final int? maxTokenBudget;

  /// Per-turn USD ceiling, or `null` for none.
  final double? maxUsdBudget;

  /// The market the turn runs in (#279), or `null` to keep the context's own.
  ///
  /// Applied to the [ZfaContext] this use case bridges to pi
  /// ([effectiveTurnContext]), so the [PiContextAdapter] exposes the same
  /// language, country, currency and text direction the host configured.
  final ZfaMarketContext? market;

  /// How long the projector may coalesce a burst before writing it.
  final Duration frameBudget;

  /// The projector's frame scheduler, or `null` for a [Timer].
  final PiProjectorScheduler? scheduler;

  /// The projector's USD estimator, or `null` to price with [cost].
  final PiCostEstimator? costEstimator;

  @override
  Future<AgentSessionDocument> execute(
    PromptAgentIntent intent,
    ZfaContext ctx,
  ) async {
    final adapter = PiContextAdapter(
      context: effectiveTurnContext(ctx, market),
      onAbort: agent.abort,
      cost: cost,
      maxTokenBudget: maxTokenBudget,
      maxUsdBudget: maxUsdBudget,
    );
    final projector = PiEventPatchProjector(
      store: store,
      sessionId: intent.sessionId,
      workingDirectory: workingDirectory,
      modelId: modelId ?? agent.state.model.modelId,
      providerId: providerId ?? agent.state.model.provider,
      frameBudget: frameBudget,
      scheduler: scheduler,
      // The projector prices turns independently of the adapter's ledger, so
      // an unset estimator falls back to the same table instead of zero:
      // otherwise a host that supplies only [cost] projects `totalCostUsd`
      // as 0 while the ledger is charged.
      costEstimator: costEstimator ?? cost.of,
    );
    final detachProjection = projector.attach(agent);
    final detachUsage = agent.subscribe((event) {
      if (event is MessageEnd && event.message is AssistantMessage) {
        adapter.recordAssistantMessage(event.message as AssistantMessage);
      }
    });
    adapter.beginTurn();
    try {
      try {
        await agent.prompt(intent.prompt);
      } on StateError catch (error) {
        // pi refuses a prompt while another run is active; that is a conflict
        // between callers, not a crash, so it surfaces as a typed failure.
        throw AppFailure.conflict(message: error.message);
      }
      projector.flush();
      // A context aborted mid-turn raises its typed failure here, so a
      // cancelled or over-budget run never reports a successful turn.
      adapter.checkpoint();
      final error = agent.state.errorMessage;
      if (error != null && !adapter.isAborted) {
        throw AppFailure.unexpected(message: error);
      }
      return _readSession(store, intent.sessionId);
    } finally {
      detachUsage();
      detachProjection();
      projector.dispose();
      adapter.dispose();
    }
  }
}

/// Injects a mid-turn redirection into pi's steering queue.
final class SteerAgentUseCase
    extends ZfaUseCase<SteerAgentIntent, AgentSessionDocument>
    with TurnUseCase<SteerAgentIntent> {
  /// Creates the steer use case.
  const SteerAgentUseCase({required this.store, required this.agent});

  @override
  final ZfaStore store;

  @override
  final Agent agent;

  @override
  Future<AgentSessionDocument> execute(
    SteerAgentIntent intent,
    ZfaContext ctx,
  ) async {
    // Validate the session before mutating the agent: a missing document must
    // not leave a queued steering message behind for a retry to double.
    final session = _readSession(store, intent.sessionId);
    agent.steer(UserMessage.text(intent.instruction));
    return session;
  }
}

/// Queues a post-turn task into pi's follow-up queue.
final class FollowUpAgentUseCase
    extends ZfaUseCase<FollowUpAgentIntent, AgentSessionDocument>
    with TurnUseCase<FollowUpAgentIntent> {
  /// Creates the follow-up use case.
  const FollowUpAgentUseCase({required this.store, required this.agent});

  @override
  final ZfaStore store;

  @override
  final Agent agent;

  @override
  Future<AgentSessionDocument> execute(
    FollowUpAgentIntent intent,
    ZfaContext ctx,
  ) async {
    // Validate the session before mutating the agent: a missing document must
    // not leave a queued follow-up behind for a retry to double.
    final session = _readSession(store, intent.sessionId);
    agent.followUp(UserMessage.text(intent.prompt));
    return session;
  }
}

/// Aborts the active pi run.
final class AbortTurnUseCase
    extends ZfaUseCase<AbortTurnIntent, AgentSessionDocument>
    with TurnUseCase<AbortTurnIntent> {
  /// Creates the abort use case.
  const AbortTurnUseCase({required this.store, required this.agent});

  @override
  final ZfaStore store;

  @override
  final Agent agent;

  @override
  Future<AgentSessionDocument> execute(
    AbortTurnIntent intent,
    ZfaContext ctx,
  ) async {
    // Validate the session before aborting: a missing document must not end
    // the active run for a retry to then fail.
    final session = _readSession(store, intent.sessionId);
    agent.abort();
    return session;
  }
}
