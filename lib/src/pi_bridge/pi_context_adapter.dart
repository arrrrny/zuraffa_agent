/// The bridge from a [ZfaContext] to one pi run (ZAG-004, issue #212).
///
/// pi owns the agent loop; this adapter contributes only the Zuraffa v8
/// integration, and it stays inside `lib/src/pi_bridge/` so the pi port itself
/// remains pure:
///
/// - **cancellation**: the adapter observes [ZfaContext.cancellation] and
///   fires the host's abort sink the moment it is cancelled. In the pi Dart
///   port there is no `AbortController`; the equivalent pair is
///   `Agent.abort()` plus the `isAborted` callbacks pi passes to its hooks, so
///   a host wires `onAbort: agent.abort` and hands
///   [PiContextAdapter.abortCheck] to pi as its `isAborted` function. Aborting
///   the agent ends active HTTP SSE streams and lets running `bash` child
///   processes observe the abort.
/// - **deadline**: [ZfaContext.deadline] is scheduled at construction and
///   aborts pi when it elapses; [isExpired] and [isAborted] also read it
///   directly, so an elapsed deadline is enforced even between timer ticks.
///   [checkpoint] is the cooperative boundary: it raises the context's typed
///   [ZfaContextAbortedException] through `throwIfCancelled()`.
/// - **cost**: pi [Usage] is recorded into [ZfaContext.costLedger]
///   ([ZfaCostLedger]) exactly once per assistant message. pi's `Usage`
///   carries token counts only (no `cost.total` in the Dart port), so
///   [PiUsageCost] prices them, and an explicit `usdCost` from a provider that
///   does report a cost overrides that table.
///
/// Accounting is exactly-once: a message id's usage is treated as a
/// cumulative snapshot, and only the increase over what was already recorded
/// for that id is charged. A replayed event, a retried stream and a
/// coalesced delta therefore never double-charge, while the final snapshot
/// still records everything that arrived before an abort. Spend is recorded
/// before a budget is enforced, so an overrun is reported, never dropped.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:pi/pi.dart' show AssistantMessage, Usage;
import 'package:zuraffa_core/zuraffa_core.dart'
    show
        AppFailure,
        ZfaContext,
        ZfaContextAbortedException,
        ZfaCostLedger,
        ZfaMarketContext;

import '../runtime/market_context.dart';
import '../observability/agent_xray.dart';

/// How many message snapshots [PiContextAdapter] retains for exactly-once
/// accounting.
///
/// Bounded on purpose: the map exists to recognise a replayed or coalesced
/// snapshot of the recent stream, and an unbounded one grows with every
/// message a long session ever saw. The newest ids win; the cumulative
/// counters ([PiContextAdapter.recordedTokens], [PiContextAdapter.recordedUsd])
/// are scalars and are never evicted. A replay of an id older than this window
/// is charged again, which is the accepted cost of a fixed footprint.
const int piContextMessageRetention = 1024;

/// Per-token USD rates that price pi [Usage].
///
/// pi's Dart port reports token counts only, so a host that wants a monetary
/// ledger supplies its model's rates here. Cache reads and cache writes are
/// priced separately because providers bill them at different rates than
/// fresh input. A zero rate (the default) contributes nothing.
class PiUsageCost {
  /// Creates a pricing table. Every rate defaults to zero (no monetary cost).
  const PiUsageCost({
    this.inputUsdPerToken = 0,
    this.outputUsdPerToken = 0,
    this.cacheReadUsdPerToken = 0,
    this.cacheWriteUsdPerToken = 0,
  });

  /// USD per fresh input token.
  final double inputUsdPerToken;

  /// USD per output token.
  final double outputUsdPerToken;

  /// USD per token read from the provider's prompt cache.
  final double cacheReadUsdPerToken;

  /// USD per token written to the provider's prompt cache.
  final double cacheWriteUsdPerToken;

  /// The USD cost of [usage] under these rates.
  double of(Usage usage) =>
      usage.inputTokens * inputUsdPerToken +
      usage.outputTokens * outputUsdPerToken +
      (usage.cacheReadInputTokens ?? 0) * cacheReadUsdPerToken +
      (usage.cacheCreationInputTokens ?? 0) * cacheWriteUsdPerToken;
}

/// A scheduled deadline abort that can be withdrawn.
abstract interface class PiDeadlineHandle {
  /// Withdraws the scheduled abort.
  void cancel();
}

/// Schedules the deadline abort.
///
/// Injectable so a proof can fire the deadline deterministically instead of
/// waiting on wall-clock time.
abstract interface class PiDeadlineScheduler {
  /// Schedules [onDeadline] after [delay] and returns its handle.
  PiDeadlineHandle schedule(Duration delay, void Function() onDeadline);
}

/// The production [PiDeadlineScheduler]: one [Timer].
class TimerPiDeadlineScheduler implements PiDeadlineScheduler {
  /// Creates the timer-backed scheduler.
  const TimerPiDeadlineScheduler();

  @override
  PiDeadlineHandle schedule(Duration delay, void Function() onDeadline) =>
      _TimerDeadlineHandle(Timer(delay, onDeadline));
}

class _TimerDeadlineHandle implements PiDeadlineHandle {
  _TimerDeadlineHandle(this._timer);

  final Timer _timer;

  @override
  void cancel() => _timer.cancel();
}

/// Bridges one [ZfaContext] to one pi run: cancellation and deadline abort
/// pi, and pi usage is charged into the context's [ZfaCostLedger].
class PiContextAdapter {
  /// Binds to [context].
  ///
  /// [onAbort] is the abort sink (typically `agent.abort`). [cost] prices
  /// usage when no explicit USD cost is supplied. [maxTokenBudget] and
  /// [maxUsdBudget] bound one turn independently of the ledger's own limits;
  /// [beginTurn] opens the next window. Both must be positive when supplied
  /// ([ArgumentError] otherwise): a zero, negative or NaN bound would
  /// otherwise silently disable enforcement. [now] is the clock deadline
  /// checks
  /// read (defaults to the context's [ZfaContext.clock]), and
  /// [deadlineScheduler] schedules the deadline abort.
  PiContextAdapter({
    required ZfaContext context,
    void Function()? onAbort,
    PiUsageCost cost = const PiUsageCost(),
    int? maxTokenBudget,
    double? maxUsdBudget,
    DateTime Function()? now,
    PiDeadlineScheduler deadlineScheduler = const TimerPiDeadlineScheduler(),
  }) {
    if (maxTokenBudget != null && maxTokenBudget <= 0) {
      throw ArgumentError.value(
        maxTokenBudget,
        'maxTokenBudget',
        'must be positive: a non-positive budget cannot be enforced',
      );
    }
    if (maxUsdBudget != null && (maxUsdBudget.isNaN || maxUsdBudget <= 0)) {
      throw ArgumentError.value(
        maxUsdBudget,
        'maxUsdBudget',
        'must be positive: a non-positive budget cannot be enforced',
      );
    }
    _context = context;
    _onAbort = onAbort;
    _cost = cost;
    _maxTokenBudget = maxTokenBudget;
    _maxUsdBudget = maxUsdBudget;
    _now = now ?? (() => _context.clock.now);
    _deadlineScheduler = deadlineScheduler;

    if (_context.cancellation.isCancelled) {
      abort();
    } else {
      // onCancel cannot be withdrawn from the token; register weakly so a
      // short-lived adapter sharing a session/root context is not pinned in
      // memory (with its messages and ledger) until the parent cancels.
      //
      // The registration lives in a static helper on purpose: a closure
      // shares the enclosing function's context, and this constructor's
      // context also holds `this` for the deadline timer closure below. The
      // helper's context holds only the weak reference.
      _watchCancellation(_context, WeakReference<PiContextAdapter>(this));
    }

    final deadline = _context.deadline;
    if (deadline != null && !_aborted) {
      final remaining = deadline.difference(_now());
      _deadlineHandle = _deadlineScheduler.schedule(
        remaining.isNegative ? Duration.zero : remaining,
        () {
          if (!_disposed) _abort(_context.abortFailure);
        },
      );
    }
  }

  late final ZfaContext _context;
  late final void Function()? _onAbort;
  late final PiUsageCost _cost;
  late final int? _maxTokenBudget;
  late final double? _maxUsdBudget;
  late final DateTime Function() _now;
  late final PiDeadlineScheduler _deadlineScheduler;

  PiDeadlineHandle? _deadlineHandle;
  bool _aborted = false;
  bool _disposed = false;
  AppFailure? _abortFailure;
  int _turnTokens = 0;
  double _turnUsd = 0;
  int _recordedTokens = 0;
  double _recordedUsd = 0;
  int _anonymous = 0;
  final Map<String, _MessageSpend> _messages = <String, _MessageSpend>{};

  /// The context this adapter bridges.
  ZfaContext get context => _context;

  /// The trace identity pi telemetry is stamped with.
  String get traceId => _context.traceId;

  /// The span identity pi telemetry is stamped with.
  String get spanId => _context.spanId;

  /// The market this run operates in (#279), or `null` when the host supplied
  /// none.
  ///
  /// Language, country, currency, time zone and text direction arrive as one
  /// decoupled [ZfaMarketContext]; a merchant or support agent reads them from
  /// here instead of inferring currency from the reply language.
  ZfaMarketContext? get market => _context.market;

  /// The market's BCP-47 translation language tag (`tr`, `zh-Hant`).
  String? get languageTag => market?.languageTag;

  /// The market's ISO-3166-1 alpha-2 country code (`TR`, `US`).
  String? get countryCode => market?.countryCode;

  /// The market's ISO-4217 currency code (`TRY`, `USD`, `JPY`).
  String? get currencyCode => market?.currencyCode;

  /// Whether the market's script is written right-to-left.
  bool get isRtl => market?.isRtl ?? false;

  /// The market's text-direction token (`rtl` / `ltr`), or `null` with no
  /// market.
  String? get textDirection => _context.textDirection;

  /// Whether the context's cancellation token was cancelled.
  bool get isCancelled => _context.cancellation.isCancelled;

  /// Whether the context's deadline has elapsed at [now].
  bool get isExpired => _context.isExpired(_now());

  /// Whether pi must stop: an abort was signalled, or the context is done
  /// (cancelled, expired, or out of budget).
  ///
  /// Every deadline read goes through the adapter's clock, so an injected
  /// clock and the scheduled abort agree; [ZfaContext.isDone] is deliberately
  /// not used because it reads the context's own clock instead.
  bool get isAborted =>
      _aborted ||
      _context.cancellation.isCancelled ||
      _context.isExpired(_now()) ||
      _context.budget.isExhausted;

  /// pi's `isAborted` callback shape, so a host can hand it to pi's hooks.
  bool Function() get abortCheck =>
      () => isAborted;

  /// Tokens charged in the current turn window.
  int get turnTokens => _turnTokens;

  /// USD charged in the current turn window.
  double get turnUsd => _turnUsd;

  /// Tokens charged over the adapter's lifetime.
  int get recordedTokens => _recordedTokens;

  /// USD charged over the adapter's lifetime.
  double get recordedUsd => _recordedUsd;

  /// Aborts the pi run. Idempotent: the abort sink fires once.
  void abort() => _abort(_context.abortFailure);

  /// The cooperative checkpoint: enforces cancellation, deadline and budget
  /// on the adapter's clock.
  ///
  /// Raises the context's typed [ZfaContextAbortedException]; an abort the
  /// context does not know about (a per-turn budget, or a deadline only the
  /// injected clock has reached) raises one wrapping the recorded
  /// [AppFailure] instead.
  void checkpoint() {
    if (isAborted) {
      abort();
      _context.throwIfCancelled();
    }
    if (_aborted) {
      throw ZfaContextAbortedException(
        _abortFailure ??
            (_context.isExpired(_now())
                ? AppFailure.timeout(message: 'Deadline exceeded')
                : AppFailure.cancelled(message: 'pi run aborted')),
      );
    }
  }

  /// Opens a fresh per-turn budget window.
  ///
  /// Recorded message totals stay, so replays across turns remain idempotent;
  /// only the turn counters reset.
  void beginTurn() {
    _turnTokens = 0;
    _turnUsd = 0;
  }

  /// Charges [usage] for [messageId].
  ///
  /// [usage] is the message's cumulative snapshot: only the increase over the
  /// last snapshot recorded for [messageId] is charged, so replayed events and
  /// coalesced deltas never double-charge. Each message id also charges one
  /// request on its first snapshot, so the ledger's request ceiling is
  /// enforced while replays stay free. [usdCost], when supplied, is that
  /// snapshot's cumulative USD cost and overrides [PiUsageCost]; otherwise the
  /// pricing table prices the tokens.
  ///
  /// The spend is recorded before any budget is enforced. Exhausting the
  /// ledger or a per-turn budget aborts pi.
  void recordUsage(String messageId, Usage usage, {double? usdCost}) {
    if (_disposed) return;

    final tokens = _billableTokens(usage);
    final usd = usdCost ?? _cost.of(usage);
    final previous = _messages[messageId];
    final deltaTokens = math.max(0, tokens - (previous?.tokens ?? 0));
    final deltaUsd = math.max(0.0, usd - (previous?.usd ?? 0.0));
    final requests = previous == null ? 1 : 0;
    // Re-insert so the just-written id is the newest, then evict the oldest
    // beyond the retention window: bounded memory, unchanged totals.
    _messages
      ..remove(messageId)
      ..[messageId] = _MessageSpend(
        tokens: math.max(tokens, previous?.tokens ?? 0),
        usd: math.max(usd, previous?.usd ?? 0.0),
      );
    while (_messages.length > piContextMessageRetention) {
      _messages.remove(_messages.keys.first);
    }
    if (deltaTokens == 0 && deltaUsd == 0 && requests == 0) return;

    _turnTokens += deltaTokens;
    _turnUsd += deltaUsd;
    _recordedTokens += deltaTokens;
    _recordedUsd += deltaUsd;

    final ledger = _context.costLedger;
    if (ledger != null) {
      final failure = ledger
          .recordCost(tokens: deltaTokens, usd: deltaUsd, requests: requests)
          .errorOrNull;
      AgentXray.noteCost(ledger);
      if (failure != null) _abort(failure);
    }

    if (_overTurnBudget()) {
      _abort(
        AppFailure.policyDenied(
          message:
              'pi turn budget exhausted: '
              'tokens: $_turnTokens/${_maxTokenBudget ?? '∞'}, '
              'usd: $_turnUsd/${_maxUsdBudget ?? '∞'}',
        ),
      );
    }
  }

  /// Charges an [AssistantMessage]'s usage under its own id.
  ///
  /// A message pi did not stamp with an id has no exactly-once key, so it is
  /// charged under a fresh key each call; hosts that need replay safety wire
  /// [recordUsage] with their own stable id instead.
  void recordAssistantMessage(AssistantMessage message, {double? usdCost}) {
    final usage = message.usage;
    if (usage == null) return;
    final id = message.id;
    recordUsage(id ?? 'anonymous-${_anonymous++}', usage, usdCost: usdCost);
  }

  /// Suppresses the adapter's reaction to the context and withdraws the
  /// deadline abort.
  ///
  /// A cancellation after this point no longer aborts pi, and no further
  /// usage is charged. The token keeps the adapter's callback registered until
  /// it is cancelled; from here on that callback is a no-op.
  void dispose() {
    _disposed = true;
    _deadlineHandle?.cancel();
    _deadlineHandle = null;
  }

  /// Registers the cancellation abort holding only a weak adapter reference.
  ///
  /// Kept out of the constructor so the closure's context never shares the
  /// constructor's `this` capture (see the call site).
  static void _watchCancellation(
    ZfaContext context,
    WeakReference<PiContextAdapter> weakAdapter,
  ) {
    unawaited(
      context.cancellation.onCancel.then((_) {
        final adapter = weakAdapter.target;
        if (adapter != null && !adapter._disposed) adapter.abort();
      }),
    );
  }

  void _abort(AppFailure? failure) {
    if (_aborted) return;
    _aborted = true;
    _abortFailure = failure;
    _deadlineHandle?.cancel();
    AgentXray.noteAbort(failure);
    _onAbort?.call();
  }

  bool _overTurnBudget() {
    final maxTokens = _maxTokenBudget;
    final maxUsd = _maxUsdBudget;
    // The constructor rejects non-positive budgets, so a supplied bound is
    // always enforced.
    return (maxTokens != null && _turnTokens >= maxTokens) ||
        (maxUsd != null && _turnUsd >= maxUsd);
  }

  /// Every token the provider can bill: fresh input, output, cache reads and
  /// cache writes.
  static int _billableTokens(Usage usage) =>
      usage.inputTokens +
      usage.outputTokens +
      (usage.cacheReadInputTokens ?? 0) +
      (usage.cacheCreationInputTokens ?? 0);
}

/// The highest cumulative snapshot recorded for one message id.
class _MessageSpend {
  const _MessageSpend({required this.tokens, required this.usd});

  final int tokens;
  final double usd;
}
