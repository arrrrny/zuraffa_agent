// Market propagation proofs (issue #279).
//
// ZfaMarketContext travels from the host configuration onto the turn's
// ZfaContext, preserving every other context dimension, and the pi bridge
// exposes it to the agent.
@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart' show ZfaVirtualClock;
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

ZfaMarketContext _market({bool isRtl = false, String currency = 'USD'}) =>
    ZfaMarketContext.fromTrusted(
      languageTag: isRtl ? 'ar' : 'en',
      countryCode: isRtl ? 'EG' : 'US',
      currencyCode: currency,
      timeZoneId: 'UTC',
      isRtl: isRtl,
    );

void main() {
  group('ZfaContextMarket', () {
    test('withMarket keeps every other dimension', () {
      final metadata = <String, Object>{'tenant': 't1'};
      final token = CancellationToken();
      final clock = ZfaVirtualClock(7);
      final original = ZfaContext.root(
        cancellation: token,
        clock: clock,
        metadata: metadata,
      );
      final market = _market();
      final withMarket = original.withMarket(market);

      expect(withMarket.market, market);
      expect(withMarket.traceId, original.traceId);
      expect(withMarket.spanId, original.spanId);
      expect(withMarket.cancellation, same(token));
      expect(withMarket.clock, same(clock));
      expect(withMarket.metadata, same(metadata));
    });

    test('withMarket returns the same context when the market matches', () {
      final market = _market();
      final context = ZfaContext.root(market: market);
      expect(context.withMarket(market), same(context));
    });

    test('textDirection maps the market to a platform token', () {
      expect(ZfaContext.root(market: _market()).textDirection, 'ltr');
      expect(
        ZfaContext.root(market: _market(isRtl: true)).textDirection,
        'rtl',
      );
      expect(ZfaContext.root().textDirection, isNull);
    });
  });

  group('effectiveTurnContext', () {
    test('applies the configured market when the context has none', () {
      final market = _market(currency: 'TRY');
      final ctx = ZfaContext.root();
      expect(effectiveTurnContext(ctx, market).market, market);
    });

    test('keeps an explicit market on the context', () {
      final pinned = _market(isRtl: true);
      final ctx = ZfaContext.root(market: pinned);
      expect(
        effectiveTurnContext(ctx, _market(currency: 'EUR')).market,
        pinned,
      );
    });

    test('a null market leaves the context untouched', () {
      final ctx = ZfaContext.root();
      expect(effectiveTurnContext(ctx, null), same(ctx));
    });
  });

  group('PiContextAdapter market', () {
    test('exposes the context market to the pi run', () {
      final market = _market(isRtl: true, currency: 'EGP');
      final adapter = PiContextAdapter(
        context: ZfaContext.root(market: market),
      );
      expect(adapter.market, market);
      expect(adapter.languageTag, 'ar');
      expect(adapter.countryCode, 'EG');
      expect(adapter.currencyCode, 'EGP');
      expect(adapter.isRtl, isTrue);
      expect(adapter.textDirection, 'rtl');
      adapter.dispose();
    });

    test('answers nulls when the context has no market', () {
      final adapter = PiContextAdapter(context: ZfaContext.root());
      expect(adapter.market, isNull);
      expect(adapter.languageTag, isNull);
      expect(adapter.currencyCode, isNull);
      expect(adapter.isRtl, isFalse);
      expect(adapter.textDirection, isNull);
      adapter.dispose();
    });
  });
}
