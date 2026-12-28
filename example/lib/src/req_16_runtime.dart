/// REQ-16 — Core Runtime, `ZuraffaAgent` & Isolate Protocol (`runtime` 1/2)
/// (EXAMPLE_PLAN.md §4, `runtime` part 1: 29 symbols).
library;

import 'dart:async';
import 'dart:isolate';

import 'package:zuraffa_agent/testing.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'req_02_ports.dart';
import 'support.dart';

const req16Title = 'Core Runtime, ZuraffaAgent & Isolate Protocol';

const _model = Model(provider: 'test', modelId: 'mock', contextWindow: 1000);

ZfaStore _store() => ZfaStore(
  registry: ZfaTypeRegistry([
    AgentSessionDocument.descriptor,
    ToolExecutionRecord.descriptor,
  ]),
);

AgentRuntimeConfig _config({
  String provider = 'test',
  ZfaMarketContext? market,
}) => AgentRuntimeConfig.fromTrusted(
  modelProvider: provider,
  modelId: 'mock',
  toolNames: const [],
  contextWindow: 1000,
  market: market,
);

/// Drives the worker entry point on the calling isolate, as a spawned
/// isolate would, so the host's protocol is exercised without a second VM.
Future<Isolate?> _inProcessSpawner(
  void Function(AgentIsolateBootstrap) entryPoint,
  AgentIsolateBootstrap bootstrap,
) async {
  entryPoint(bootstrap);
  return null;
}

/// A top-level worker entry point for a real spawned isolate.
void _realWorkerEntry(AgentIsolateBootstrap bootstrap) {
  final worker = AgentIsolateWorker(
    agent: Agent(
      model: _model,
      loopStreamFn:
          ({
            required context,
            required config,
            required apiKey,
            required abortSignal,
          }) async* {
            yield MessageEnd(
              message: AssistantMessage(
                content: const [TextBlock('from the isolate')],
                usage: const Usage(inputTokens: 7, outputTokens: 3),
                stopReason: StopReason.endTurn,
              ),
            );
          },
    ),
    store: _store(),
    sessionId: 'real',
    workingDirectory: '/work',
    modelId: 'mock',
    providerId: 'test',
  );
  worker.start(bootstrap);
}

Future<void> runReq16() async {
  await _factoryAndAgent();
  await _isolateProtocol();
  await _isolateHostInProcess();
  await _isolateHostSpawned();
  await _supervisor();
}

Future<void> _factoryAndAgent() async {
  checkEquals(0.85, kAgentCompactionThresholdRatio, 'compaction ratio');
  final market = ZfaMarketContext(
    languageTag: 'tr-TR',
    countryCode: 'TR',
    currencyCode: 'TRY',
    timeZoneId: 'Europe/Istanbul',
    isRtl: false,
  );
  final ports = HostPorts.inMemory();
  final factory = AgentRuntimeFactory(
    config: _config(market: market),
    ports: ports.registry,
  );
  check(identical(factory.market, market), 'factory exposes the market');

  // The market propagates onto a bare turn context and yields to one that
  // already carries a market.
  final effective = effectiveTurnContext(ZfaContext.root(), market);
  check(identical(effective.market, market), 'effectiveTurnContext attaches');
  final bare = ZfaContext.root();
  check(
    identical(effectiveTurnContext(bare, null), bare),
    'no market, same ctx',
  );
  final own = ZfaContext.root(
    market: ZfaMarketContext(
      languageTag: 'en',
      countryCode: 'US',
      currencyCode: 'USD',
      timeZoneId: 'UTC',
      isRtl: false,
    ),
  );
  check(
    identical(effectiveTurnContext(own, market), own),
    'an existing market wins',
  );
  check(identical(factory.contextFor(bare).market, market), 'contextFor');
  checkEquals('ltr', own.textDirection, 'ZfaContextMarket.textDirection');

  // The factory drives the lifecycle port around the open.
  final conversation = await factory.open();
  try {
    checkEquals('mock', conversation.agent.state.model.modelId, 'opened');
    checkEquals(
      const ['opening', 'opened'],
      ports.lifecycle.calls,
      'lifecycle around open',
    );
  } finally {
    await conversation.close();
  }

  // The facade opens through the same factory.
  final facadePorts = HostPorts.inMemory();
  final viaFacade = await ZuraffaAgent(
    config: _config(),
    ports: facadePorts.registry,
  ).open();
  await viaFacade.close();
  checkEquals(
    const ['opening', 'opened'],
    facadePorts.lifecycle.calls,
    'ZuraffaAgent.open drives the lifecycle',
  );

  // Invalid configuration is refused at construction.
  expectThrowsSync<ArgumentError>(
    () => AgentRuntimeFactory(
      config: _config(provider: ''),
      ports: ports.registry,
    ),
    textContains: 'modelProvider',
    because: 'empty provider',
  );
  final emptyId = AgentRuntimeConfig.fromTrusted(
    modelProvider: 'test',
    modelId: '',
    toolNames: const [],
  );
  expectThrowsSync<ArgumentError>(
    () => AgentRuntimeFactory(config: emptyId, ports: ports.registry),
    textContains: 'modelId',
    because: 'empty model id',
  );

  // Default reactions register onto a reaction bus without a runtime.
  final bus = ZfaReactionBus();
  registerDefaultAgentReactions(bus);
  registerDefaultAgentReactions(
    bus,
    compactAtRatio: 0.5,
    captureBrowserSnapshotOnUiPatch: true,
  );
}

Future<void> _isolateProtocol() async {
  // Every command is a command.
  final commands = <AgentIsolateCommand>[
    AgentPromptCommand('hi'),
    AgentSteerCommand(UserMessage.text('go')),
    AgentFollowUpCommand(UserMessage.text('more')),
    AgentAbortCommand('why'),
    const AgentShutdownCommand(),
    const AgentPatchAck(),
  ];
  checkEquals(
    const [
      'AgentPromptCommand',
      'AgentSteerCommand',
      'AgentFollowUpCommand',
      'AgentAbortCommand',
      'AgentShutdownCommand',
      'AgentPatchAck',
    ],
    commands.map((command) => command.runtimeType.toString()).toList(),
    'command subtypes',
  );
  checkEquals(
    'hi',
    (commands.first as AgentPromptCommand).input,
    'prompt input',
  );
  checkEquals(
    'go',
    (((commands[1] as AgentSteerCommand).message as UserMessage).content.single
            as TextBlock)
        .text,
    'steer message',
  );
  checkEquals('why', (commands[3] as AgentAbortCommand).reason, 'abort reason');

  // Every event is an event; readiness carries three ports.
  final control = ReceivePort();
  final sessionPatches = ReceivePort();
  final toolPatches = ReceivePort();
  try {
    final events = <AgentIsolateEvent>[
      AgentIsolateReady(
        commands: control.sendPort,
        sessionPatches: sessionPatches.sendPort,
        toolPatches: toolPatches.sendPort,
      ),
      const AgentRunStarted(),
      const AgentRunCompleted(),
      AgentRunFailed('boom'),
      const AgentRunAborted(reason: 'stop'),
      AgentCommandFailed('bad'),
      const AgentWorkerStopped(),
    ];
    checkEquals(
      const [
        'AgentIsolateReady',
        'AgentRunStarted',
        'AgentRunCompleted',
        'AgentRunFailed',
        'AgentRunAborted',
        'AgentCommandFailed',
        'AgentWorkerStopped',
      ],
      events.map((event) => event.runtimeType.toString()).toList(),
      'event subtypes',
    );
    final ready = events.first as AgentIsolateReady;
    check(identical(ready.commands, control.sendPort), 'ready.commands');
    check(
      identical(ready.sessionPatches, sessionPatches.sendPort),
      'ready.sessionPatches',
    );
    check(
      identical(ready.toolPatches, toolPatches.sendPort),
      'ready.toolPatches',
    );
    checkEquals(
      'boom',
      (events[3] as AgentRunFailed).message,
      'failure message',
    );
    checkEquals('stop', (events[4] as AgentRunAborted).reason, 'abort reason');
    checkEquals(
      'bad',
      (events[5] as AgentCommandFailed).message,
      'command failure',
    );

    final bootstrap = AgentIsolateBootstrap(
      control: control.sendPort,
      sessionPatches: sessionPatches.sendPort,
      toolPatches: toolPatches.sendPort,
      metadata: const {'sessionId': 's1'},
    );
    check(identical(bootstrap.control, control.sendPort), 'bootstrap.control');
    checkEquals('s1', bootstrap.metadata['sessionId'], 'bootstrap metadata');

    // Patch decoders round-trip a real patch and refuse malformed wires.
    final sessionWire = AgentSessionDocumentPatch()
        .withTurnCount(3)
        .withInputTokens(10)
        .toWire();
    final sessionPatch = decodeAgentSessionPatch(sessionWire);
    checkEquals(3, sessionPatch.turnCount.valueOrNull, 'session patch decoded');
    final toolWire = ToolExecutionRecordPatch().withOutput('done').toWire();
    checkEquals(
      'done',
      decodeToolExecutionPatch(toolWire).output.valueOrNull,
      'tool patch decoded',
    );
    expectThrowsSync<StateError>(
      () => decodeAgentSessionPatch(const {'turnCount': 'not-an-int'}),
      because: 'malformed session patch',
    );
    expectThrowsSync<StateError>(
      () => decodeToolExecutionPatch(const {'isError': 'maybe'}),
      because: 'malformed tool patch',
    );
  } finally {
    control.close();
    sessionPatches.close();
    toolPatches.close();
  }
}

Future<void> _isolateHostInProcess() async {
  final provider = MockPiProvider(
    turns: [
      MockTurn.text(
        'hello from the worker',
        usage: const Usage(inputTokens: 7, outputTokens: 3),
      ),
    ],
  );
  final frames = <void Function()>[];
  final workerStore = _store();
  final uiStore = _store();
  final worker = AgentIsolateWorker(
    agent: Agent(
      model: _model,
      streamFn: (context, config) =>
          turnLoop(context, config, streamFn: provider.call),
    ),
    store: workerStore,
    sessionId: 's1',
    workingDirectory: '/work',
    modelId: 'mock',
    providerId: 'test',
    scheduler: (delay, onFrame) {
      frames.add(onFrame);
      return () => frames.remove(onFrame);
    },
  );
  final host = await AgentIsolateHost.spawn(
    store: uiStore,
    context: ZfaContext.root(),
    sessionId: 's1',
    workingDirectory: '/work',
    modelId: 'mock',
    providerId: 'test',
    entryPoint: worker.start,
    spawner: _inProcessSpawner,
  );
  check(!host.isSuspended, 'fresh host is live');
  check(!worker.isRunning, 'idle before the first prompt');
  try {
    await host.prompt('hi');
    // Drain the hand-driven frames so the UI store settles.
    for (var i = 0; i < 10 && frames.isNotEmpty; i++) {
      final pending = frames.toList();
      frames.clear();
      for (final frame in pending) {
        frame();
      }
    }
    final document = uiStore.read(AgentSessionDocument.descriptor, 's1');
    check(document != null, 'the UI store holds the session');
    checkEquals(1, document!.turnCount, 'one turn projected through the link');
    checkEquals(
      10,
      document.inputTokens + document.outputTokens,
      'tokens projected',
    );
    check(document.runPhase is AgentRunPhaseIdle, 'idle after the turn');
    checkEquals(1, provider.callCount, 'one provider call');
    check(!worker.isRunning, 'worker idle again');

    // Lifecycle: a non-foreground state suspends; resumed brings it back.
    for (final state in ZfaAppLifecycleState.values.where(
      (s) => !s.isForeground,
    )) {
      await host.handleAppLifecycleState(state);
      check(host.isSuspended, 'suspended on ${state.name}');
    }
    await host.handleAppLifecycleState(ZfaAppLifecycleState.resumed);
    check(!host.isSuspended, 'resumed');
    await host.suspendForLifecycle();
    check(host.isSuspended, 'explicit suspend');
    host.resumeLifecycle();
    check(!host.isSuspended, 'explicit resume');
    host.abort();
  } finally {
    await host.close().timeout(const Duration(seconds: 5));
  }
  workerStore.dispose();
  uiStore.dispose();
  // After close, a prompt is refused asynchronously with a typed failure and
  // a steer synchronously with a StateError.
  await expectThrows<AppFailure>(
    () => host.prompt('late'),
    textContains: 'host closed',
    because: 'prompt after close',
  );
  expectThrowsSync<StateError>(
    () => host.steer(UserMessage.text('late')),
    textContains: 'closed',
    because: 'steer after close',
  );
}

Future<void> _isolateHostSpawned() async {
  // Battle-test probe: a real isolate is torn down on close without hanging.
  final uiStore = _store();
  final host = await AgentIsolateHost.spawn(
    store: uiStore,
    context: ZfaContext.root(),
    sessionId: 'real',
    workingDirectory: '/work',
    modelId: 'mock',
    providerId: 'test',
    entryPoint: _realWorkerEntry,
  );
  try {
    await host.prompt('hi').timeout(const Duration(seconds: 20));
    final document = uiStore.read(AgentSessionDocument.descriptor, 'real');
    check(document != null, 'the spawned isolate projected its turn');
    checkEquals(1, document!.turnCount, 'one turn from the real isolate');
    checkEquals(10, document.inputTokens + document.outputTokens, 'usage');
  } finally {
    await host.close().timeout(const Duration(seconds: 10));
  }
  uiStore.dispose();
}

Future<void> _supervisor() async {
  final store = _store();
  final worker = AgentIsolateWorker(
    agent: Agent(
      model: _model,
      loopStreamFn:
          ({
            required context,
            required config,
            required apiKey,
            required abortSignal,
          }) async* {
            yield MessageEnd(
              message: AssistantMessage(
                content: const [TextBlock('ok')],
                stopReason: StopReason.endTurn,
              ),
            );
          },
    ),
    store: store,
    sessionId: 's1',
    workingDirectory: '/work',
    modelId: 'mock',
    providerId: 'test',
  );
  final runner = AgentSupervisorRunner(
    worker: worker,
    store: store,
    sessionId: 's1',
    journalStorage: InMemoryJournalStorage(),
  );
  try {
    check(identical(runner.worker, worker), 'runner.worker');
    checkEquals(0, runner.crashCount, 'no crashes yet');
    check(!runner.isSuspended, 'not suspended');
    await runner.checkpoint();
    check(runner.journal.toString().isNotEmpty, 'journal present');

    // Every lifecycle value is handled gracefully.
    for (final state in ZfaAppLifecycleState.values) {
      await runner.handleAppLifecycleState(state);
      checkEquals(
        !state.isForeground,
        runner.isSuspended,
        'suspended on ${state.name}',
      );
    }
    await runner.handleAppLifecycleState(ZfaAppLifecycleState.resumed);
    check(!runner.isSuspended, 'resumed again');

    // Outcome projection for the OS background-run vocabulary.
    checkEquals(
      ZfaBackgroundRunOutcome.completed,
      AgentSupervisorRunner.projectRunOutcome(null),
      'null -> completed',
    );
    checkEquals(
      ZfaBackgroundRunOutcome.checkpointedForForeground,
      AgentSupervisorRunner.projectRunOutcome(
        AppFailure.cancelled(message: 'x'),
      ),
      'cancelled -> checkpointed',
    );
    checkEquals(
      ZfaBackgroundRunOutcome.requiresUserAuth,
      AgentSupervisorRunner.projectRunOutcome(
        AppFailure.unauthenticated(message: 'x'),
      ),
      'unauthenticated -> requiresUserAuth',
    );
    checkEquals(
      ZfaBackgroundRunOutcome.failedRetryable,
      AgentSupervisorRunner.projectRunOutcome(
        AppFailure.unexpected(message: 'x'),
      ),
      'other -> failedRetryable',
    );

    // The lifecycle vocabulary itself.
    checkEquals(
      const ['resumed', 'inactive', 'hidden', 'paused', 'detached'],
      ZfaAppLifecycleState.values.map((state) => state.name).toList(),
      'lifecycle values',
    );
    check(ZfaAppLifecycleState.resumed.isForeground, 'resumed is foreground');
    check(!ZfaAppLifecycleState.inactive.isForeground, 'inactive is not');
    checkEquals(
      ZfaAppLifecycleState.paused,
      ZfaAppLifecycleState.tryParse('paused'),
      'tryParse name',
    );
    checkEquals(
      ZfaAppLifecycleState.paused,
      ZfaAppLifecycleState.tryParse('ZfaAppLifecycleState.paused'),
      'tryParse qualified',
    );
    check(ZfaAppLifecycleState.tryParse('nope') == null, 'tryParse unknown');
    check(ZfaAppLifecycleState.tryParse(null) == null, 'tryParse null');
  } finally {
    store.dispose();
  }
}
