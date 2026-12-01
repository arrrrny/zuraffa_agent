/// The ZfaStore domain hub for `zuraffa_agent` (issue #231).
///
/// Issue #231 makes `ZfaStore` the single source of truth for agent facts:
/// a product Q&A answer, its reviews and its alternatives all resolve from the
/// same typed, normalized store the app UI observes, and the live session is
/// projected back into that store as `ZorphyPatch` deltas.
///
/// The heavy lifting lives in upstream `zuraffa` (issue #2256): this library
/// is the thin, agent-package facade over it, so a host wires the hub through
/// one import and one construction.
library;

import 'package:zorphy_annotation/zorphy.dart'
    show ZorphyEntityBase, ZorphyPatch;
import 'package:zuraffa/agent.dart'
    show
        AgentFact,
        AgentSessionDocument,
        AgentSessionEvent,
        AgentSessionProjector,
        AgentToolResult,
        AlternativesLookupTool,
        ProductLookupTool,
        ReviewsLookupTool;
import 'package:zuraffa/zuraffa.dart'
    show ZfaDocument, ZfaStore, ZfaTypeRegistry;

// Re-export exactly the upstream store surface this facade is built on, so a
// host wires the hub through one import (issue #231). A name-by-name `show` is
// required — not a bare `hide`: the rest of `package:zuraffa/agent.dart`
// collides with this package's own governance `RiskTier` and pi's
// `AgentState` / `AgentMessage` / `AgentToolResult`.
export 'package:zuraffa/agent.dart'
    show
        AgentCancellationBridge,
        AgentCostBridge,
        AgentFact,
        AgentMessageDelta,
        AgentMessageRole,
        AgentSessionDocument,
        AgentSessionEvent,
        AgentSessionProjector,
        AgentSessionStatus,
        AgentToolCall,
        AgentToolEnd,
        AgentToolStart,
        AgentTurnEnd,
        AgentUsage,
        ToolCallOutcome;

/// The outcome of one domain-hub tool call (issue #231).
///
/// A typed alias over upstream `zuraffa`'s `AgentToolResult`: the upstream
/// name collides with pi's own `AgentToolResult`, so this package re-exports
/// the alias instead of the raw name.
typedef StoreHubToolResult = AgentToolResult;

/// One fact a domain-hub tool resolved from the store (issue #231).
///
/// Re-exported under an alias for the same reason as [StoreHubToolResult].
typedef StoreFact = AgentFact;

/// A domain-hub facade over [ZfaStore] for the agent's product, review and
/// alternatives questions (issue #231).
///
/// Every lookup validates its model-supplied arguments through the intent's
/// generated `fromWire` boundary first, so a malformed argument bag returns
/// `FieldViolation` feedback the model can repair — never a thrown cast and
/// never a crashed agent loop.
///
/// ```dart
/// final hub = ZfaAgentStoreHub(store: store, registry: registry);
/// final answer = hub.productLookup<Product>({'id': 'sku-1'});
/// ```
final class ZfaAgentStoreHub {
  /// Creates a hub over [store] and the [registry] that resolves descriptors.
  ZfaAgentStoreHub({required this.store, required this.registry});

  /// The store every read goes through.
  final ZfaStore store;

  /// The registry that maps an entity type to its generated descriptor.
  final ZfaTypeRegistry registry;

  /// Resolves the [T] product stored under the `id` argument.
  StoreHubToolResult productLookup<T extends ZorphyEntityBase<Object?>>(
    Map<String, Object?> args,
  ) =>
      ProductLookupTool<T>(store: store, registry: registry).lookup(args: args);

  /// Resolves the [T] reviews held for the `id` argument.
  StoreHubToolResult reviewsLookup<T extends ZorphyEntityBase<Object?>>(
    Map<String, Object?> args,
  ) => ReviewsLookupTool<T>(
    store: store,
    registry: registry,
  ).reviews(args: args);

  /// Resolves the [T] alternatives under the `maxPrice` argument.
  StoreHubToolResult alternativesLookup<T extends ZorphyEntityBase<Object?>>(
    Map<String, Object?> args,
  ) => AlternativesLookupTool<T>(
    store: store,
    registry: registry,
  ).alternatives(args: args);
}

/// Projects a `pi`-style event batch into the session patch the store applies
/// (issue #231).
///
/// Kept as a thin facade so the agent package owns the seam it calls; the
/// fold itself is upstream `zuraffa`'s `AgentSessionProjector` (zuraffa#2256).
ZorphyPatch<AgentSessionDocument> projectSession(
  String sessionId,
  List<AgentSessionEvent> events, {
  AgentSessionDocument? base,
}) => AgentSessionProjector.project(sessionId, events, base: base);

/// Session persistence over the hub store (issue #231).
extension AgentSessionStore on ZfaStore {
  /// Upserts [session] into the store, returning the stored document.
  ///
  /// A named helper — rather than a bare `upsert` — keeps the call site
  /// explicit that a session is an entity of this store, not a parallel
  /// buffer.
  ZfaDocument<AgentSessionDocument> upsertSession(
    AgentSessionDocument session,
  ) => upsert<AgentSessionDocument>(session);
}
