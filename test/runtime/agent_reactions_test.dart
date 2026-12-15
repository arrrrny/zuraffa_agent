// Default agent choreography proofs (ZAG-013, issue #217).
//
// The rules registered on a ZfaReactionBus are exercised through real bus
// runs: a context reading over the threshold must dispatch a compaction, one
// under it must not, a UI patch may request a browser snapshot, and the
// cascade-depth guard must halt a recursive choreography.
@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// Records every intent the bus dispatches and answers each hop with a
/// non-null output, so a registered rule can match and continue the chain.
final class _RecordingHandler {
  final List<Object?> intents = <Object?>[];
  final List<ZfaContext> contexts = <ZfaContext>[];

  Future<Result<Object?, AppFailure>> call(
    Object? intent,
    ZfaContext ctx,
  ) async {
    intents.add(intent);
    contexts.add(ctx);
    return Result<Object?, AppFailure>.ok('hop-${intents.length}');
  }

  /// The intents of [type] the chain dispatched.
  List<T> ofType<T>() => intents.whereType<T>().toList();
}

void main() {
  group('registerDefaultAgentReactions', () {
    test('registers the auto-compaction rule with a one-hop guard', () {
      final bus = ZfaReactionBus();

      registerDefaultAgentReactions(bus);

      expect(bus.reactions.map((reaction) => reaction.reactionId), <String>[
        'agent.context_threshold',
      ]);
      final reaction = bus.reactions.single;
      expect(reaction.maxDepth, 1, reason: 'one compaction per run');
    });

    test('registers browser inspection only when opted in', () {
      final bus = ZfaReactionBus();

      registerDefaultAgentReactions(bus, captureBrowserSnapshotOnUiPatch: true);

      expect(bus.reactions.map((reaction) => reaction.reactionId), <String>[
        'agent.context_threshold',
        'agent.ui_patch',
      ]);
      expect(bus.reactions.last.maxDepth, 1);
    });

    test('rejects a ratio outside (0, 1]', () {
      for (final ratio in <double>[
        0,
        -0.5,
        1.5,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => registerDefaultAgentReactions(
            ZfaReactionBus(),
            compactAtRatio: ratio,
          ),
          throwsArgumentError,
          reason: 'ratio $ratio is a wiring mistake',
        );
      }
    });
  });

  group('agent.context_threshold', () {
    test(
      'a reading over the threshold dispatches CompactSessionIntent',
      () async {
        final bus = ZfaReactionBus();
        registerDefaultAgentReactions(bus);
        final handler = _RecordingHandler();

        final result = await bus.run(
          AgentContextThreshold(
            sessionId: 'session-1',
            inputTokens: 851,
            contextBudget: 1000,
            targetTokens: 400,
          ),
          ZfaContext.root(),
          handler: handler.call,
        );

        final report = result.valueOrNull!;
        expect(report.hasFailure, isFalse);
        final compact = handler.ofType<CompactSessionIntent>().single;
        expect(compact.sessionId, 'session-1');
        expect(compact.strategy, 'auto_threshold');
        expect(compact.targetTokens, 400);
        expect(report.fired.map((hop) => hop.reactionId), <String?>[
          null,
          'agent.context_threshold',
        ]);
      },
    );

    test('exactly at the threshold does not compact (strict >)', () async {
      final bus = ZfaReactionBus();
      registerDefaultAgentReactions(bus);
      final handler = _RecordingHandler();

      await bus.run(
        AgentContextThreshold(
          sessionId: 'session-1',
          inputTokens: 850,
          contextBudget: 1000,
        ),
        ZfaContext.root(),
        handler: handler.call,
      );

      expect(handler.ofType<CompactSessionIntent>(), isEmpty);
    });

    test('a reading under the threshold does not compact', () async {
      final bus = ZfaReactionBus();
      registerDefaultAgentReactions(bus);
      final handler = _RecordingHandler();

      await bus.run(
        AgentContextThreshold(
          sessionId: 'session-1',
          inputTokens: 100,
          contextBudget: 1000,
        ),
        ZfaContext.root(),
        handler: handler.call,
      );

      expect(handler.ofType<CompactSessionIntent>(), isEmpty);
    });

    test('a non-positive budget never compacts', () async {
      final bus = ZfaReactionBus();
      registerDefaultAgentReactions(bus);
      final handler = _RecordingHandler();

      await bus.run(
        AgentContextThreshold(
          sessionId: 'session-1',
          inputTokens: 10,
          contextBudget: 0,
        ),
        ZfaContext.root(),
        handler: handler.call,
      );

      expect(handler.ofType<CompactSessionIntent>(), isEmpty);
    });

    test('a null hop output never matches the rule', () async {
      final bus = ZfaReactionBus();
      registerDefaultAgentReactions(bus);
      final dispatched = <Object?>[];

      await bus.run(
        AgentContextThreshold(
          sessionId: 'session-1',
          inputTokens: 900,
          contextBudget: 1000,
        ),
        ZfaContext.root(),
        // `ZfaReactionBus` matches `output is O`, and O is a non-nullable
        // Object: a null success output ends the chain, so the rule is
        // pinned to the non-null runner contract.
        handler: (intent, _) async {
          dispatched.add(intent);
          return Result<Object?, AppFailure>.ok(null);
        },
      );

      expect(dispatched.whereType<CompactSessionIntent>(), isEmpty);
    });

    test('the compaction hop keeps the trace and mints a fresh span', () async {
      final bus = ZfaReactionBus();
      registerDefaultAgentReactions(bus);
      final handler = _RecordingHandler();
      final root = ZfaContext.root();

      await bus.run(
        AgentContextThreshold(
          sessionId: 'session-1',
          inputTokens: 900,
          contextBudget: 1000,
        ),
        root,
        handler: handler.call,
      );

      expect(handler.contexts, hasLength(2));
      final thresholdHop = handler.contexts[0];
      final compactionHop = handler.contexts[1];
      expect(thresholdHop.traceId, root.traceId);
      expect(thresholdHop.spanId, root.spanId);
      expect(compactionHop.traceId, root.traceId, reason: 'same trace');
      expect(
        compactionHop.spanId,
        isNot(thresholdHop.spanId),
        reason: 'a derived hop mints a fresh span',
      );
      expect(compactionHop.metadata['reactionId'], 'agent.context_threshold');
    });

    test('a custom ratio widens the trigger', () async {
      final bus = ZfaReactionBus();
      registerDefaultAgentReactions(bus, compactAtRatio: 0.5);
      final handler = _RecordingHandler();

      await bus.run(
        AgentContextThreshold(
          sessionId: 'session-1',
          inputTokens: 501,
          contextBudget: 1000,
        ),
        ZfaContext.root(),
        handler: handler.call,
      );

      expect(handler.ofType<CompactSessionIntent>(), hasLength(1));
    });
  });

  group('agent.ui_patch', () {
    test(
      'a UI patch dispatches CaptureDomSnapshotIntent when enabled',
      () async {
        final bus = ZfaReactionBus();
        registerDefaultAgentReactions(
          bus,
          captureBrowserSnapshotOnUiPatch: true,
        );
        final handler = _RecordingHandler();

        final result = await bus.run(
          AgentUiPatch(
            sessionId: 'session-1',
            contractIds: const <String>['agent.prompt.input'],
          ),
          ZfaContext.root(),
          handler: handler.call,
        );

        expect(result.valueOrNull!.hasFailure, isFalse);
        final snapshot = handler.ofType<CaptureDomSnapshotIntent>().single;
        expect(snapshot.sessionId, 'session-1');
        expect(snapshot.contractIds, <String>['agent.prompt.input']);
        expect(snapshot.reason, 'agent.ui_patch');
      },
    );

    test('the default choreography leaves UI patches alone', () async {
      final bus = ZfaReactionBus();
      registerDefaultAgentReactions(bus);
      final handler = _RecordingHandler();

      await bus.run(
        AgentUiPatch(sessionId: 'session-1', contractIds: const <String>[]),
        ZfaContext.root(),
        handler: handler.call,
      );

      expect(handler.ofType<CaptureDomSnapshotIntent>(), isEmpty);
    });
  });

  group('cascadeDepth loop protection', () {
    test('a recursive refresh rule is halted at maxCascadeDepth', () async {
      final bus = ZfaReactionBus(maxCascadeDepth: 3);
      var attempt = 0;
      bus.onSuccess<AgentContextThreshold, String>(
        (event, _) => AgentContextThreshold(
          sessionId: event.sessionId,
          inputTokens: event.inputTokens + 1,
          contextBudget: event.contextBudget,
        ),
        reactionId: 'recursive',
        // A distinct key per attempt: the cycle guard must not be what stops
        // this chain, only the depth guard.
        retryKey: (event, _) => ++attempt,
      );

      final result = await bus.run(
        AgentContextThreshold(
          sessionId: 'session-1',
          inputTokens: 1,
          contextBudget: 100,
        ),
        ZfaContext.root(),
        handler: (intent, _) async => Result<Object?, AppFailure>.ok('attempt'),
      );

      final report = result.valueOrNull!;
      expect(report.hasFailure, isTrue);
      expect(report.failure!.code, 'reaction.cycleDepth');
      expect(attempt, 3, reason: 'three reaction firings are allowed');
      expect(report.fired, hasLength(4), reason: 'root + three fired hops');
    });

    test('the default rule cannot compact twice in one run', () async {
      final bus = ZfaReactionBus();
      registerDefaultAgentReactions(bus);
      final handler = _RecordingHandler();

      await bus.run(
        AgentContextThreshold(
          sessionId: 'session-1',
          inputTokens: 900,
          contextBudget: 1000,
        ),
        ZfaContext.root(),
        handler: handler.call,
      );

      expect(handler.ofType<CompactSessionIntent>(), hasLength(1));
    });
  });

  group('ZuraffaAgentPackageModule', () {
    test('contributes the default choreography to the bootstrap', () {
      final builder = ZfaBootstrapBuilder();

      const ZuraffaAgentPackageModule().configure(builder);

      expect(builder.reactionRegistrars, hasLength(1));
      final bus = ZfaReactionBus();
      builder.reactionRegistrars.single(bus);
      expect(bus.reactions.map((reaction) => reaction.reactionId), <String>[
        'agent.context_threshold',
      ]);
    });
  });
}
