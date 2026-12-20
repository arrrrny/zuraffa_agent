import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/src/presentation/agent/agent_controller.zfa.dart';
import 'package:zuraffa_agent/src/presentation/agent/agent_ui_state.zfa.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

void main() {
  group('AgentSessionDocumentController', () {
    late ZfaStore store;

    setUp(() {
      store = ZfaStore(
        registry: ZfaTypeRegistry([
          AgentSessionDocument.descriptor,
          ToolExecutionRecord.descriptor,
        ]),
      );
    });

    tearDown(() => store.dispose());

    AgentSessionDocumentUiState uiState() =>
        AgentSessionDocumentUiState.fromTrusted(
          activeSlice: AsyncSlice<AgentSessionDocument>.idle(),
          approvalSlice: AsyncSlice<void>.idle(),
          submitSlice: AsyncSlice<void>.idle(),
        );

    Agent agent(LoopStreamFn loop) => Agent(
      model: const Model(
        provider: 'test-provider',
        modelId: 'test-model',
        contextWindow: 1000,
      ),
      loopStreamFn: loop,
    );

    LoopStreamFn replying(String text) =>
        ({
          required context,
          required config,
          required apiKey,
          required abortSignal,
        }) async* {
          yield MessageEnd(
            message: AssistantMessage(id: 'm1', content: [TextBlock(text)]),
          );
        };

    AgentSessionDocumentController controller({LoopStreamFn? loop}) {
      final bridge = PiToolWireBridge(sessionId: 's1');
      return AgentSessionDocumentController(
        uiState(),
        PromptAgentUseCase(
          store: store,
          agent: agent(loop ?? replying('Hello')),
          workingDirectory: '/work',
        ),
        ApproveToolUseCase(bridge: bridge),
        RejectToolUseCase(bridge: bridge),
      );
    }

    // The generated controller and state pair are excluded from static
    // analysis (upstream lint infos, arrrrny/zuraffa_codegen#643), so these
    // tests are what keeps them compiling and pins their dispatch behavior.
    test('compiles against the agent domain use cases', () {
      expect(AgentSessionDocumentController.new, isA<Function>());
    });

    test('the generated UiState carries the active and approval slices', () {
      final ui = uiState();
      expect(ui.activeSlice, isA<AsyncSlice<AgentSessionDocument>>());
      expect(ui.approvalSlice, isA<AsyncSlice<void>>());
      expect(ui.submitSlice, isA<AsyncSlice<void>>());
      expect(ui.editDraft, isNull);
    });

    test('dispatch(prompt) moves activeSlice from loading to ready', () async {
      final subject = controller();
      final pending = subject.dispatch(
        PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0),
        ZfaContext.root(),
      );

      expect(
        subject.state.value.activeSlice,
        isA<AsyncSliceLoading<AgentSessionDocument>>(),
      );

      final result = await pending;
      expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
      final slice = subject.state.value.activeSlice;
      expect(slice, isA<AsyncSliceReady<AgentSessionDocument>>());
      expect(
        (slice as AsyncSliceReady<AgentSessionDocument>).data.sessionId,
        's1',
      );
    });

    test('a cancelled prompt settles activeSlice failed', () async {
      final subject = controller();
      final cancellation = CancellationToken()..cancel();

      final result = await subject.dispatch(
        PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0),
        ZfaContext.root(cancellation: cancellation),
      );

      expect(result.isErr, isTrue);
      expect(
        subject.state.value.activeSlice,
        isA<AsyncSliceFailed<AgentSessionDocument>>(),
      );
    });

    test(
      'an out-of-order completion cannot overwrite a newer slice state',
      () async {
        final firstStarted = Completer<void>();
        final releaseFirst = Completer<void>();
        var calls = 0;

        LoopStreamFn gatedLoop() =>
            ({
              required context,
              required config,
              required apiKey,
              required abortSignal,
            }) async* {
              calls += 1;
              if (calls == 1) {
                firstStarted.complete();
                await releaseFirst.future;
              }
              yield MessageEnd(
                message: AssistantMessage(
                  id: 'm$calls',
                  content: [TextBlock('reply $calls')],
                ),
              );
            };

        final subject = controller(loop: gatedLoop());
        final older = subject.dispatch(
          PromptAgentIntent(prompt: 'older', sessionId: 's1', turnIndex: 0),
          ZfaContext.root(),
        );
        // The first turn owns the agent from here on.
        await firstStarted.future;

        // The agent refuses a second concurrent turn: that failure is the
        // newer dispatch's slice state, written while the older one is still
        // in flight.
        final newer = await subject.dispatch(
          PromptAgentIntent(prompt: 'newer', sessionId: 's2', turnIndex: 0),
          ZfaContext.root(),
        );
        expect(newer.isErr, isTrue);
        expect(
          subject.state.value.activeSlice,
          isA<AsyncSliceFailed<AgentSessionDocument>>(),
        );

        releaseFirst.complete();
        final olderResult = await older;
        expect(olderResult.isOk, isTrue, reason: '${olderResult.errorOrNull}');

        // The older dispatch resumed last: its completion is stale, so the
        // per-slice generation guard must drop it instead of overwriting the
        // newer state.
        expect(
          subject.state.value.activeSlice,
          isA<AsyncSliceFailed<AgentSessionDocument>>(),
          reason: 'the stale completion overwrote the newer slice state',
        );
      },
    );

    test(
      'dispatch(approve) settles approvalSlice with a void outcome',
      () async {
        final subject = controller();
        final pending = subject.dispatch(
          ApproveToolIntent(toolCallId: 'missing'),
          ZfaContext.root(),
        );

        expect(
          subject.state.value.approvalSlice,
          isA<AsyncSliceLoading<void>>(),
        );

        final result = await pending;
        expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
        // The approval slice is `void`: the controller normalizes the use
        // case outcome to a null success value.
        expect(result.valueOrNull, isNull);
        expect(subject.state.value.approvalSlice, isA<AsyncSliceReady<void>>());
      },
    );

    test(
      'dispatch(reject) settles approvalSlice with a void outcome',
      () async {
        final subject = controller();
        final pending = subject.dispatch(
          RejectToolIntent(toolCallId: 'missing', reason: 'not wanted'),
          ZfaContext.root(),
        );

        expect(
          subject.state.value.approvalSlice,
          isA<AsyncSliceLoading<void>>(),
        );

        final result = await pending;
        expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
        expect(result.valueOrNull, isNull);
        expect(subject.state.value.approvalSlice, isA<AsyncSliceReady<void>>());
      },
    );

    test(
      'after dispose, dispatch is policy-denied and patchUiState no-ops',
      () async {
        final subject = controller();
        subject.dispose();

        final result = await subject.dispatch(
          PromptAgentIntent(prompt: 'hi', sessionId: 's1', turnIndex: 0),
          ZfaContext.root(),
        );
        expect(result.isErr, isTrue);
        expect(result.errorOrNull?.code, 'controller.disposed');

        // The disposed signal throws on access; the guard must no-op instead.
        expect(() => subject.patchUiState((ui) => ui), returnsNormally);
      },
    );

    test('dispose releases the state signal subscribers', () async {
      final detector = ZfaSignalLeakDetector();
      // The controller stays reachable for the whole test: it is the
      // reachability anchor, so a retained subscriber proves the signal
      // kept it, not that the test dropped it too late.
      final subject = controller();
      _subscribeAndForget(detector, subject.state);

      subject.dispose();

      var collected = false;
      final report = await detector.verify(() async {
        collected = await _forceGc();
      });
      // A GC hiccup is inconclusive, not a leak: check it before asserting,
      // or the retained assertion turns the skip into a red test.
      if (!collected) {
        markTestSkipped('GC did not run — inconclusive, not a leak');
        return;
      }
      expect(subject.state.isOwnerAlive, isTrue);
      expect(report.watchedCount, 1);
      expect(report.retained, isEmpty);
    });
  });
}

/// Subscribes a throwaway effect to [signal] and registers it with
/// [detector], then returns: neither the effect nor its owner is strongly
/// referenced from the caller afterwards, so only the signal's subscriber set
/// can keep it alive.
void _subscribeAndForget(
  ZfaSignalLeakDetector detector,
  ZfaSignal<AgentSessionDocumentUiState> signal,
) {
  final owner = Object();
  final effect = ZfaEffect(owner, () {
    signal.value;
  });
  detector.watch(effect);
}

/// Real collection pressure: allocate until a probe weak reference clears,
/// yielding between rounds. Returns whether a collection was observed.
Future<bool> _forceGc() async {
  final probe = WeakReference<Object>(Object());
  for (var round = 0; round < 200 && probe.target != null; round++) {
    final sink = <Object>[];
    for (var i = 0; i < 2000; i++) {
      sink.add(Object());
    }
    sink.length;
    await Future<void>.delayed(Duration.zero);
  }
  return probe.target == null;
}
