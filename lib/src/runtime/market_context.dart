/// Market propagation helpers (issue #279).
///
/// [ZfaMarketContext] carries language, country, currency, time zone and text
/// direction as one decoupled value; these helpers move it from the host's
/// configuration onto the [ZfaContext] a turn runs in, so the pi bridge
/// ([PiContextAdapter]) sees the same market the host configured.
library;

import 'package:zuraffa_core/zuraffa_core.dart';

/// Market-aware views over [ZfaContext].
extension ZfaContextMarket on ZfaContext {
  /// This context carrying [market], or the same context when it already does.
  ///
  /// Every other dimension is preserved (trace/span identity, deadline,
  /// cancellation tree, ledger, metadata, clock, id source, principal): only
  /// the market is replaced, because it is a host decision per run, not a
  /// scope the context tree derives.
  ZfaContext withMarket(ZfaMarketContext market) {
    if (this.market == market) return this;
    return ZfaContext(
      traceId: traceId,
      spanId: spanId,
      deadline: deadline,
      cancellation: cancellation,
      budget: budget,
      costLedger: costLedger,
      metadata: metadata,
      market: market,
      clock: clock,
      ids: ids,
      principal: principal,
    );
  }

  /// The market's text-direction token (`rtl` / `ltr`), or `null` with no
  /// market.
  ///
  /// A platform-agnostic token: the Flutter layer maps it onto its own
  /// `TextDirection`, which this pure-Dart package cannot name.
  String? get textDirection {
    final market = this.market;
    return market == null ? null : (market.isRtl ? 'rtl' : 'ltr');
  }
}

/// The context one turn runs in: [ctx], carrying [market] when the host
/// supplied one and the context does not already name a market.
///
/// An explicit market on the context wins: a child scope that already pinned
/// its market is never overridden by the runtime default.
ZfaContext effectiveTurnContext(ZfaContext ctx, ZfaMarketContext? market) {
  if (market == null || ctx.market != null) return ctx;
  return ctx.withMarket(market);
}
