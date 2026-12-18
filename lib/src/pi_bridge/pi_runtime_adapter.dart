/// The only file that **constructs** pi's runtime (FR-005,
/// contracts/pi-runtime-adapter.md).
///
/// It builds pi's [Conversation] from the wrapper's config, ports, and composed
/// extension hooks, and absorbs construction/lifecycle drift in pi's API — a pi
/// signature change touches this adapter, not every host. It is **not** a type
/// boundary: the package returns and re-exports pi's own types; nothing here
/// aliases a pi type into a wrapper-owned one.
///
/// pi#12's durable surface (submissions, watches, tasks, outcomes, scheduler)
/// is absent from the published pi this builds against, so `open` returns
/// pi's [Conversation] and no durable verb is stubbed (FR-010).
library;

import 'package:pi/pi.dart';

import '../config/agent_port_registry.dart';
import '../domain/entities/agent_runtime_config/agent_runtime_config.dart';
import '../extensions/agent_extension_hooks.dart';
import '../resilience/provider_backoff.dart';

/// Builds and opens pi's runtime.
abstract class PiRuntimeAdapter {
  /// Opens pi's runtime and returns pi's own [Conversation].
  Future<Conversation> open(
    AgentRuntimeConfig config,
    AgentPortRegistry ports,
    AgentExtensionHooks hooks,
  );
}

/// The default [PiRuntimeAdapter], building a pi [Conversation] over the
/// injected storage and credentials and installing the composed hooks.
class DefaultPiRuntimeAdapter implements PiRuntimeAdapter {
  /// Context window (tokens) stamped onto the pi [Model] when the config
  /// carries none (#308): [AgentRuntimeConfig.contextWindow] is the source,
  /// and this is the fallback for a host that predates it.
  static const int defaultContextWindow = 128000;

  /// Creates the adapter.
  ///
  /// [backoffPolicy] is composed around pi's client: the default retries a
  /// transient provider response with progressive backoff, and
  /// [ProviderBackoffPolicy.none] disables the wrapper entirely (issue #314).
  /// [backoffDelay] overrides how a backoff is awaited; a test injects a
  /// recorder so no real time passes, a host leaves it null.
  const DefaultPiRuntimeAdapter({
    this.backoffPolicy = const ProviderBackoffPolicy(),
    this.backoffDelay,
  });

  /// The retry/backoff policy installed around pi's streaming client.
  final ProviderBackoffPolicy backoffPolicy;

  /// How a backoff is awaited, or null to sleep for real.
  final Future<void> Function(Duration delay)? backoffDelay;

  /// The pi stream function this adapter installs into the conversation.
  ///
  /// [retryingLoopStreamFn] around pi's [streamLLM] with [backoffPolicy];
  /// with [ProviderBackoffPolicy.none] it is [streamLLM] itself. Exposed so a
  /// host (and a test) can pin the composition without a network call.
  LoopStreamFn get loopStreamFn => retryingLoopStreamFn(
    inner: streamLLM,
    policy: backoffPolicy,
    delay: backoffDelay,
  );

  @override
  Future<Conversation> open(
    AgentRuntimeConfig config,
    AgentPortRegistry ports,
    AgentExtensionHooks hooks,
  ) async {
    final storage = await ports.storage.open();
    final conversation = await Conversation.create(
      storage,
      model: Model(
        provider: config.modelProvider,
        modelId: config.modelId,
        contextWindow: config.contextWindow ?? defaultContextWindow,
        supportsVision: config.supportsVision ?? false,
        supportsThinking: config.supportsThinking ?? false,
        supportsTools: config.supportsTools ?? true,
        baseUrl: config.baseUrl,
      ),
      systemPrompt: config.systemPrompt,
      thinkingLevel: _parseThinkingLevel(config.thinkingLevel),
      getApiKey: ports.credentials.resolveApiKey,
      loopStreamFn: loopStreamFn,
    );

    // Conversation.create exposes convertToLlm/beforeToolCall/afterToolCall but
    // not transformContext; the Agent setters cover all four uniformly, so the
    // composed seam is installed through one code path.
    conversation.agent
      ..convertToLlm = hooks.convertToLlm
      ..transformContext = hooks.transformContext
      ..beforeToolCall = hooks.beforeToolCall
      ..afterToolCall = hooks.afterToolCall;

    return conversation;
  }

  ThinkingLevel? _parseThinkingLevel(String? name) {
    if (name == null) return null;
    for (final level in ThinkingLevel.values) {
      if (level.name == name) return level;
    }
    throw ArgumentError.value(
      name,
      'thinkingLevel',
      'unknown pi ThinkingLevel',
    );
  }
}
