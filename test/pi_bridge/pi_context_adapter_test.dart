// PiContextAdapter proofs (ZAG-004, issue #212).
//
// One adapter bridges a ZfaContext (cancellation, deadline, cost ledger) to a
// pi run: a cancel or an elapsed deadline aborts pi, and pi usage is charged
// into the ledger exactly once per assistant message.
@TestOn('vm')
library;

import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

void main() {
  group('PiContextAdapter cancellation', () {
    test('cancelling the ZfaContext aborts pi immediately', () async {
      var aborts = 0;
      final context = ZfaContext.root();
      final adapter = PiContextAdapter(
        context: context,
        onAbort: () => aborts++,
      );

      expect(adapter.isAborted, isFalse);

      context.cancellation.cancel('operator stop');
      await _drainMicrotasks();

      expect(aborts, 1);
      expect(adapter.isAborted, isTrue);
    });

    test('an already-cancelled context aborts at construction', () async {
      var aborts = 0;
      final token = CancellationToken()..cancel('already stopped');
      final context = ZfaContext.root(cancellation: token);

      PiContextAdapter(context: context, onAbort: () => aborts++);

      expect(aborts, 1);
    });

    test('abort fires once however often it is signalled', () async {
      var aborts = 0;
      final context = ZfaContext.root();
      final adapter = PiContextAdapter(
        context: context,
        onAbort: () => aborts++,
      );

      context.cancellation.cancel();
      await _drainMicrotasks();
      adapter.abort();
      adapter.abort();

      expect(aborts, 1);
    });

    test(
      'dispose suppresses the adapter\'s reaction to cancellation',
      () async {
        var aborts = 0;
        final context = ZfaContext.root();
        PiContextAdapter(context: context, onAbort: () => aborts++).dispose();

        context.cancellation.cancel();
        await _drainMicrotasks();

        expect(aborts, 0);
      },
    );

    test('the deadline is scheduled and firing it aborts pi', () {
      var aborts = 0;
      final now = DateTime.utc(2026, 12, 13, 12);
      final scheduler = _FakeDeadlineScheduler();
      final context = ZfaContext.root(
        deadline: now.add(const Duration(seconds: 30)),
      );
      final adapter = PiContextAdapter(
        context: context,
        onAbort: () => aborts++,
        now: () => now,
        deadlineScheduler: scheduler,
      );

      expect(scheduler.delay, const Duration(seconds: 30));
      expect(scheduler.cancelled, isFalse);

      scheduler.fire();

      expect(aborts, 1);
      expect(adapter.isAborted, isTrue);

      adapter.dispose();
      expect(scheduler.cancelled, isTrue);
    });

    test('an elapsed deadline reads as aborted even before the timer runs', () {
      final clock = _PinnedClock(DateTime.utc(2026, 12, 13, 12));
      final scheduler = _FakeDeadlineScheduler();
      final context = ZfaContext.root(
        deadline: clock.now.add(const Duration(seconds: 5)),
        clock: clock,
      );
      final adapter = PiContextAdapter(
        context: context,
        now: () => clock.now,
        deadlineScheduler: scheduler,
      );

      expect(adapter.isExpired, isFalse);
      clock.advance(const Duration(seconds: 6));

      expect(adapter.isExpired, isTrue);
      expect(adapter.isAborted, isTrue);
      expect(adapter.checkpoint, throwsA(isA<ZfaContextAbortedException>()));
    });

    test('the default scheduler aborts when the deadline elapses', () async {
      var aborts = 0;
      final deadline = DateTime.now().toUtc().add(
        const Duration(milliseconds: 20),
      );
      PiContextAdapter(
        context: ZfaContext.root(deadline: deadline),
        onAbort: () => aborts++,
      );

      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(aborts, 1);
    });

    test(
      'checkpoint throws the context\'s typed abort once cancelled',
      () async {
        final context = ZfaContext.root();
        final adapter = PiContextAdapter(context: context);

        expect(adapter.checkpoint, returnsNormally);

        context.cancellation.cancel('operator stop');
        await _drainMicrotasks();

        expect(adapter.checkpoint, throwsA(isA<ZfaContextAbortedException>()));
      },
    );

    test('checkpoint throws the budget abort when a turn budget is spent', () {
      final adapter = PiContextAdapter(
        context: ZfaContext.root(),
        maxTokenBudget: 5,
      );

      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 6, outputTokens: 0),
      );

      expect(adapter.isAborted, isTrue);
      expect(
        adapter.checkpoint,
        throwsA(
          isA<ZfaContextAbortedException>().having(
            (e) => e.failure,
            'failure',
            isA<AppFailure>(),
          ),
        ),
      );
    });

    test('the adapter exposes pi\'s isAborted callback', () {
      final context = ZfaContext.root();
      final adapter = PiContextAdapter(context: context);
      final bool Function() isAborted = adapter.abortCheck;

      expect(isAborted(), isFalse);

      context.cancellation.cancel();

      expect(isAborted(), isTrue);
    });
  });

  group('PiContextAdapter usage accounting', () {
    test('charges input, output and cache tokens into the ledger', () {
      final ledger = _ledger();
      final adapter = _adapter(ledger: ledger);

      adapter.recordUsage(
        'msg-1',
        const Usage(
          inputTokens: 10,
          outputTokens: 5,
          cacheReadInputTokens: 3,
          cacheCreationInputTokens: 2,
        ),
      );

      expect(ledger.costSnapshot.spentTokens, 20);
    });

    test('a replayed message is charged exactly once', () {
      final ledger = _ledger();
      final adapter = _adapter(ledger: ledger);
      const usage = Usage(inputTokens: 10, outputTokens: 5);

      adapter.recordUsage('msg-1', usage);
      adapter.recordUsage('msg-1', usage);
      adapter.recordUsage('msg-1', usage);

      expect(ledger.costSnapshot.spentTokens, 15);
    });

    test('coalesced deltas charge only the increase', () {
      final ledger = _ledger();
      final adapter = _adapter(ledger: ledger);

      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 10, outputTokens: 5),
      );
      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 12, outputTokens: 6),
      );

      expect(ledger.costSnapshot.spentTokens, 18);
    });

    test('a lower replay never refunds the ledger', () {
      final ledger = _ledger();
      final adapter = _adapter(ledger: ledger);

      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 10, outputTokens: 5),
      );
      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 4, outputTokens: 1),
      );

      expect(ledger.costSnapshot.spentTokens, 15);
    });

    test('prices cache reads and cache writes at their own rates', () {
      final ledger = _ledger();
      final adapter = PiContextAdapter(
        context: ZfaContext.root(costLedger: ledger),
        cost: const PiUsageCost(
          inputUsdPerToken: 1,
          outputUsdPerToken: 2,
          cacheReadUsdPerToken: 0.5,
          cacheWriteUsdPerToken: 1.5,
        ),
      );

      adapter.recordUsage(
        'msg-1',
        const Usage(
          inputTokens: 10,
          outputTokens: 5,
          cacheReadInputTokens: 4,
          cacheCreationInputTokens: 2,
        ),
      );

      // 10*1 + 5*2 + 4*0.5 + 2*1.5
      expect(ledger.costSnapshot.spentUsd, 25.0);
    });

    test('an explicit cost snapshot overrides the pricing table', () {
      final ledger = _ledger();
      final adapter = _adapter(ledger: ledger);

      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 10, outputTokens: 5),
        usdCost: 0.25,
      );
      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 10, outputTokens: 5),
        usdCost: 0.25,
      );

      expect(ledger.costSnapshot.spentUsd, 0.25);
    });

    test('an aborted stream still charges the usage that arrived once', () {
      final ledger = _ledger();
      final adapter = PiContextAdapter(
        context: ZfaContext.root(costLedger: ledger),
        maxTokenBudget: 5,
      );

      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 6, outputTokens: 0),
      );
      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 6, outputTokens: 0),
      );

      expect(adapter.isAborted, isTrue);
      expect(ledger.costSnapshot.spentTokens, 6);
    });

    test('ledger exhaustion aborts pi and records the overrun once', () {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 5, maxUsd: 0, maxRequests: 0),
      );
      final adapter = _adapter(ledger: ledger);

      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 6, outputTokens: 0),
      );

      expect(adapter.isAborted, isTrue);
      expect(ledger.costSnapshot.spentTokens, 6);
    });

    test('charges one request per message id, never on replay', () {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 0, maxUsd: 0, maxRequests: 1),
      );
      final adapter = _adapter(ledger: ledger);

      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 1, outputTokens: 0),
      );
      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 2, outputTokens: 0),
      );

      expect(ledger.costSnapshot.spentRequests, 1);
      expect(adapter.isAborted, isTrue);
    });

    test('a per-turn USD budget aborts when it is spent', () {
      final adapter = PiContextAdapter(
        context: ZfaContext.root(),
        maxUsdBudget: 0.5,
      );

      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 10, outputTokens: 0),
        usdCost: 0.6,
      );

      expect(adapter.isAborted, isTrue);
      expect(adapter.turnUsd, 0.6);
    });

    test('beginTurn resets the per-turn budget window', () {
      final adapter = PiContextAdapter(
        context: ZfaContext.root(),
        maxTokenBudget: 10,
      );

      adapter.recordUsage(
        'msg-1',
        const Usage(inputTokens: 6, outputTokens: 0),
      );
      expect(adapter.isAborted, isFalse);

      adapter.beginTurn();

      adapter.recordUsage(
        'msg-2',
        const Usage(inputTokens: 6, outputTokens: 0),
      );
      expect(adapter.isAborted, isFalse);

      adapter.recordUsage(
        'msg-3',
        const Usage(inputTokens: 5, outputTokens: 0),
      );
      expect(adapter.isAborted, isTrue);
    });

    test('an assistant message is charged by its own id', () {
      final ledger = _ledger();
      final adapter = _adapter(ledger: ledger);
      const message = AssistantMessage(
        id: 'assistant-1',
        content: <dynamic>[],
        usage: Usage(inputTokens: 3, outputTokens: 2),
      );

      adapter.recordAssistantMessage(message);
      adapter.recordAssistantMessage(message);

      expect(ledger.costSnapshot.spentTokens, 5);
    });

    test('a message without usage charges nothing', () {
      final ledger = _ledger();
      final adapter = _adapter(ledger: ledger);

      adapter.recordAssistantMessage(
        const AssistantMessage(id: 'assistant-1', content: <dynamic>[]),
      );

      expect(ledger.costSnapshot.spentTokens, 0);
    });
  });

  group('PiContextAdapter telemetry identity', () {
    test('carries the context trace and span identity to pi', () {
      final context = ZfaContext.root(traceId: 'trace-1');
      final adapter = PiContextAdapter(context: context);

      expect(adapter.traceId, 'trace-1');
      expect(adapter.spanId, isNotEmpty);
      expect(adapter.spanId, isNot('trace-1'));
    });
  });

  group('PiContextAdapter exposure', () {
    test('bridges the context and its live counters', () {
      final context = ZfaContext.root();
      final adapter = PiContextAdapter(context: context, onAbort: () {});

      expect(adapter.context, same(context));
      expect(adapter.isCancelled, isFalse);
      expect(adapter.turnTokens, 0);
      expect(adapter.recordedTokens, 0);
      expect(adapter.recordedUsd, 0);

      context.cancellation.cancel('stop');
      expect(adapter.isCancelled, isTrue);
    });

    test('checkpoint names a deadline only the adapter clock reached', () {
      final realNow = DateTime.now();
      var now = realNow;
      final context = ZfaContext.root(
        deadline: realNow.add(const Duration(hours: 1)),
      );
      final adapter = PiContextAdapter(
        context: context,
        onAbort: () {},
        now: () => now,
        deadlineScheduler: _FakeDeadlineScheduler(),
      );

      // The context's own clock has not expired; the adapter's has.
      now = now.add(const Duration(hours: 2));
      expect(
        adapter.checkpoint,
        throwsA(
          isA<ZfaContextAbortedException>().having(
            (error) => error.message,
            'message',
            'Deadline exceeded',
          ),
        ),
      );
    });
  });

  group('PiContextAdapter retention and budget validation', () {
    test('the message snapshot map is bounded while totals keep counting', () {
      final adapter = PiContextAdapter(context: ZfaContext.root());
      for (var i = 0; i <= piContextMessageRetention; i++) {
        adapter.recordUsage(
          'msg-$i',
          const Usage(inputTokens: 1, outputTokens: 0),
        );
      }
      expect(adapter.recordedTokens, piContextMessageRetention + 1);

      // The oldest snapshot was evicted, so its replay is charged again: a
      // bounded map trades replay safety for a fixed footprint.
      adapter.recordUsage(
        'msg-0',
        const Usage(inputTokens: 1, outputTokens: 0),
      );
      expect(adapter.recordedTokens, piContextMessageRetention + 2);

      // The newest snapshot is still retained: its replay stays free.
      adapter.recordUsage(
        'msg-$piContextMessageRetention',
        const Usage(inputTokens: 1, outputTokens: 0),
      );
      expect(adapter.recordedTokens, piContextMessageRetention + 2);
    });

    test('a non-positive turn budget is rejected, never silently disabled', () {
      for (final budget in <int>[0, -1]) {
        expect(
          () => PiContextAdapter(
            context: ZfaContext.root(),
            maxTokenBudget: budget,
          ),
          throwsArgumentError,
          reason: 'maxTokenBudget: $budget',
        );
      }
      for (final budget in <double>[0, -0.5, double.nan]) {
        expect(
          () => PiContextAdapter(
            context: ZfaContext.root(),
            maxUsdBudget: budget,
          ),
          throwsArgumentError,
          reason: 'maxUsdBudget: $budget',
        );
      }
    });
  });
}

ZfaCostLedger _ledger() => ZfaCostLedger(limits: const CostBudget.unlimited());

PiContextAdapter _adapter({required ZfaCostLedger ledger}) =>
    PiContextAdapter(context: ZfaContext.root(costLedger: ledger));

Future<void> _drainMicrotasks() => Future<void>.delayed(Duration.zero);

class _PinnedClock implements ZfaClock {
  _PinnedClock(this._now);

  DateTime _now;

  @override
  DateTime get now => _now;

  @override
  int get nowMillis => _now.millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration by) async => advance(by);

  DateTime advance(Duration by) => _now = _now.add(by);
}

class _FakeDeadlineScheduler implements PiDeadlineScheduler {
  Duration? delay;
  void Function()? _onDeadline;
  bool cancelled = false;

  @override
  PiDeadlineHandle schedule(Duration delay, void Function() onDeadline) {
    this.delay = delay;
    _onDeadline = onDeadline;
    return _FakeDeadlineHandle(this);
  }

  void fire() => _onDeadline?.call();
}

class _FakeDeadlineHandle implements PiDeadlineHandle {
  _FakeDeadlineHandle(this._scheduler);

  final _FakeDeadlineScheduler _scheduler;

  @override
  void cancel() => _scheduler.cancelled = true;
}
