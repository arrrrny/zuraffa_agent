// The pi model/agent construction from the `ZFA_AGENT_*` environment, the
// shutdown-signal wiring, and the agent factory seams.
part of '../zfa_agent.dart';

/// Builds the pi [Agent] a command runs.
Agent _buildAgent(ZfaAgentCliHost host, String sessionId) {
  final factory = host.agentFactory ?? _environmentAgent;
  return factory(
    ZfaAgentLaunchOptions(
      sessionId: sessionId,
      workingDirectory: Directory.current.path,
    ),
  );
}

/// Builds pi's agent from the host environment.
///
/// The wrapper owns no provider clients (pi does), so this is the one place
/// the CLI names pi's construction surface: the model descriptor comes from
/// [modelFromEnvironment], and the key from `ZFA_AGENT_API_KEY` or pi's
/// `<PROVIDER>_API_KEY`.
Agent _environmentAgent(ZfaAgentLaunchOptions options) {
  final environment = Platform.environment;
  return Agent(
    model: modelFromEnvironment(environment),
    systemPrompt: environment['ZFA_AGENT_SYSTEM_PROMPT'],
    // Progressive backoff for 429/transient provider responses (issue #314).
    loopStreamFn: retryingLoopStreamFn(inner: streamLLM),
    getApiKey: (provider) async =>
        environment['ZFA_AGENT_API_KEY'] ??
        environment['${provider.toUpperCase().replaceAll('-', '_')}_API_KEY'],
  );
}

/// The pi [Model] `zrf run`/`serve` build from the `ZFA_AGENT_*` environment
/// (#308), so any OpenAI-compatible provider is reachable through the shipped
/// CLI without a host adapter:
///
/// - `ZFA_AGENT_MODEL_PROVIDER` (default `openai`) and the required
///   `ZFA_AGENT_MODEL_ID`;
/// - `ZFA_AGENT_BASE_URL` — the provider's OpenAI-compatible endpoint; unset
///   (or empty) keeps pi's official OpenAI endpoint;
/// - `ZFA_AGENT_CONTEXT_WINDOW` (default 128000) — a positive integer;
/// - `ZFA_AGENT_SUPPORTS_VISION` / `ZFA_AGENT_SUPPORTS_THINKING` (default
///   false) / `ZFA_AGENT_SUPPORTS_TOOLS` (default true).
///
/// A context window that is not a positive integer, and a capability variable
/// set to anything but a boolean, are usage errors. Unset (or empty) keeps the
/// default.
Model modelFromEnvironment(Map<String, String> environment) {
  final modelId = environment['ZFA_AGENT_MODEL_ID'];
  if (modelId == null || modelId.isEmpty) {
    throw const ZfaAgentUsageException(
      'ZFA_AGENT_MODEL_ID is not set (or inject an agent factory)',
    );
  }
  final baseUrl = environment['ZFA_AGENT_BASE_URL'];
  return Model(
    provider: environment['ZFA_AGENT_MODEL_PROVIDER'] ?? 'openai',
    modelId: modelId,
    contextWindow: _contextWindowEnvironment(environment),
    supportsVision:
        _boolEnvironment(environment, 'ZFA_AGENT_SUPPORTS_VISION') ?? false,
    supportsThinking:
        _boolEnvironment(environment, 'ZFA_AGENT_SUPPORTS_THINKING') ?? false,
    supportsTools:
        _boolEnvironment(environment, 'ZFA_AGENT_SUPPORTS_TOOLS') ?? true,
    baseUrl: (baseUrl == null || baseUrl.isEmpty) ? null : baseUrl,
  );
}

int _contextWindowEnvironment(Map<String, String> environment) {
  final raw = environment['ZFA_AGENT_CONTEXT_WINDOW'];
  if (raw == null || raw.isEmpty) return 128000;
  final parsed = int.tryParse(raw);
  if (parsed == null || parsed < 1) {
    throw ZfaAgentUsageException(
      'ZFA_AGENT_CONTEXT_WINDOW expects a positive integer, got "$raw"',
    );
  }
  return parsed;
}

bool? _boolEnvironment(Map<String, String> environment, String name) {
  final raw = environment[name];
  if (raw == null || raw.isEmpty) return null;
  return switch (raw.toLowerCase()) {
    'true' || '1' => true,
    'false' || '0' => false,
    _ => throw ZfaAgentUsageException(
      '$name expects a boolean (true/false), got "$raw"',
    ),
  };
}

/// The signals a shutdown request can arrive on.
///
/// Windows delivers no `SIGTERM` — watching it throws a [SignalException] —
/// so the terminator is registered only where the platform carries it.
List<ProcessSignal> shutdownSignals({bool? isWindows}) => <ProcessSignal>[
  ProcessSignal.sigint,
  if (!(isWindows ?? Platform.isWindows)) ProcessSignal.sigterm,
];

Future<void> _defaultShutdownSignal({Future<void>? stop}) {
  final completer = Completer<void>();
  final subscriptions = <StreamSubscription<ProcessSignal>>[];
  for (final signal in shutdownSignals()) {
    subscriptions.add(
      signal.watch().listen((_) {
        if (!completer.isCompleted) completer.complete();
      }),
    );
  }
  Future<void> cancelSubscriptions() async {
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  }

  // Cancel once the signal fires, and also once the caller's work ends
  // first: an open watch subscription keeps the isolate alive after main
  // returns, so a completed turn must tear it down too.
  unawaited(completer.future.whenComplete(cancelSubscriptions));
  if (stop != null) {
    unawaited(stop.whenComplete(cancelSubscriptions));
  }
  return completer.future;
}
