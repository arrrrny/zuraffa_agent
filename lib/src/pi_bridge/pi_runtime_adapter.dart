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
import 'package:zuraffa_core/zuraffa_core.dart' show ZfaContext;

import '../config/agent_port_registry.dart';
import '../domain/entities/agent_runtime_config/agent_runtime_config.dart';
import '../extensions/agent_extension_hooks.dart';
import '../resilience/provider_backoff.dart';
import 'pi_tool_registry.dart';
import 'pi_tool_wire_bridge.dart';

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
  /// [toolRegistry] is the catalog [AgentRuntimeConfig.toolNames] resolves
  /// against; it defaults to [PiToolRegistry.empty], so a configured name
  /// fails the open loudly until the host mounts that tool.
  ///
  /// [toolContext] supplies the run context each installed tool call executes
  /// under; it defaults to a fresh [ZfaContext.root] per opened conversation.
  ///
  /// [backoff] is the progressive retry policy for 429/transient provider
  /// responses (issue #314); [ProviderBackoffPolicy.none] restores pi's
  /// no-retry behavior.
  const DefaultPiRuntimeAdapter({
    this.toolRegistry,
    this.toolContext,
    this.backoff = const ProviderBackoffPolicy(),
  });

  /// The tool catalog configured tool names resolve against.
  final PiToolRegistry? toolRegistry;

  /// The run context factory for installed tool calls.
  final ZfaContext Function()? toolContext;

  /// The retry policy composed around pi's provider call.
  final ProviderBackoffPolicy backoff;

  @override
  Future<Conversation> open(
    AgentRuntimeConfig config,
    AgentPortRegistry ports,
    AgentExtensionHooks hooks,
  ) async {
    // Resolve first: an unknown configured name fails before storage opens,
    // so a bad configuration leaves no half-opened runtime behind.
    final tools = (toolRegistry ?? PiToolRegistry.empty).resolve(
      config.toolNames,
    );
    final toolBridge = PiToolWireBridge(
      tools: tools,
      approvalPort: ports.approvals,
    );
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
      loopStreamFn: retryingLoopStreamFn(inner: streamLLM, policy: backoff),
      getApiKey: ports.credentials.resolveApiKey,
      tools: toolBridge.toPiTools(
        context: toolContext?.call() ?? ZfaContext.root(),
      ),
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
