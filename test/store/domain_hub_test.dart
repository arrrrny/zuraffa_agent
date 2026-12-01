// ZfaStore domain-hub tests (issue #231, upstream #2256).
//
// The agent answers a product / reviews / alternatives question from the same
// typed ZfaStore the UI observes, never from an ad-hoc repository, and a
// malformed model argument comes back as FieldViolation feedback instead of a
// crash. The session document is projected as ZorphyPatch deltas.
import 'package:test/test.dart';
import 'package:zuraffa/zuraffa.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

part 'domain_hub_test.zorphy.dart';

/// A product stored in the hub.
@ZorphyEntity(principalKey: #id)
abstract class $Product {
  String get id;
  String get name;
  double get price;
}

/// A review stored in the hub against a product key.
@ZorphyEntity(principalKey: #id)
abstract class $Review {
  String get id;
  String get productId;
  String get body;
}

ZfaTypeRegistry _registry() => ZfaTypeRegistry()
  ..register<Product>(Product.descriptor)
  ..register<Review>(Review.descriptor)
  ..register<AgentSessionDocument>(AgentSessionDocument.descriptor);

ZfaStore _store() => ZfaStore(registry: _registry());

void main() {
  group('ZfaAgentStoreHub', () {
    test('a product question resolves facts from the store', () {
      final store = _store()
        ..upsert(Product.fromTrusted(id: 'sku-1', name: 'Widget', price: 9.5));
      final hub = ZfaAgentStoreHub(store: store, registry: _registry());

      final result = hub.productLookup<Product>({'id': 'sku-1'});

      expect(result.ok, isTrue);
      expect(result.facts, hasLength(1));
      expect(result.facts.single.key, 'sku-1');
      expect(result.facts.single.attributes['name'], 'Widget');
    });

    test('an unknown product yields no facts and does not throw', () {
      final hub = ZfaAgentStoreHub(store: _store(), registry: _registry());
      final result = hub.productLookup<Product>({'id': 'nope'});
      expect(result.ok, isTrue);
      expect(result.facts, isEmpty);
    });

    test(
      'malformed arguments return FieldViolation feedback, never a crash',
      () {
        final hub = ZfaAgentStoreHub(store: _store(), registry: _registry());

        final result = hub.productLookup<Product>({'id': 42});

        expect(result.ok, isFalse);
        expect(result.feedback, contains('/id'));
        expect(result.feedback, contains('expected'));
      },
    );

    test('alternatives read through the store under a price bound', () {
      final store = _store()
        ..upsert(Product.fromTrusted(id: 'a', name: 'Cheap', price: 5))
        ..upsert(Product.fromTrusted(id: 'b', name: 'Dear', price: 500));
      final hub = ZfaAgentStoreHub(store: store, registry: _registry());

      final result = hub.alternativesLookup<Product>({'maxPrice': 100.0});

      expect(result.ok, isTrue);
      expect(result.facts.map((f) => f.key), ['a']);
    });

    test('a negative alternatives limit is rejected as field feedback', () {
      final hub = ZfaAgentStoreHub(store: _store(), registry: _registry());
      final result = hub.alternativesLookup<Product>({'limit': -1});
      expect(result.ok, isFalse);
      expect(result.feedback, contains('/limit'));
    });

    test('reviews resolve for the product key they belong to', () {
      final store = _store()
        ..upsert(
          Review.fromTrusted(id: 'r1', productId: 'sku-1', body: 'great'),
        );
      final hub = ZfaAgentStoreHub(store: store, registry: _registry());

      final result = hub.reviewsLookup<Review>({'id': 'r1'});

      expect(result.ok, isTrue);
      expect(result.facts.single.attributes['body'], 'great');
    });
  });

  group('AgentSessionProjection', () {
    test(
      'a message delta is observed as a patch that touches only messages',
      () {
        final store = _store()
          ..upsertSession(
            AgentSessionDocument.fromTrusted(
              id: 's1',
              status: AgentSessionStatus.idle,
            ),
          );

        final patch = AgentSessionProjector.messageDelta(
          's1',
          const AgentMessageDelta(
            role: AgentMessageRole.assistant,
            text: 'hi',
            turn: 0,
          ),
        );
        store.applyPatch<AgentSessionDocument>('s1', patch);

        final session = store.get<AgentSessionDocument>('s1')!.value;
        expect(session.messages, hasLength(1));
        expect(session.messages!.single.text, 'hi');
      },
    );

    test('a turn end patch marks the session idle and counts the turn', () {
      final store = _store()
        ..upsertSession(
          AgentSessionDocument.fromTrusted(
            id: 's2',
            status: AgentSessionStatus.running,
          ),
        );

      final patch = AgentSessionProjector.turnEnd('s2', 0);
      store.applyPatch<AgentSessionDocument>('s2', patch);

      final session = store.get<AgentSessionDocument>('s2')!.value;
      expect(session.status, AgentSessionStatus.idle);
      expect(session.turns, 1);
    });

    test(
      'rebuilding from a patch is deterministic (rebuild-count assertion)',
      () {
        final base = AgentSessionDocument.fromTrusted(
          id: 's3',
          status: AgentSessionStatus.idle,
        );
        final patch = AgentSessionProjector.project('s3', const [
          AgentMessageDelta(role: AgentMessageRole.user, text: 'q', turn: 0),
        ], base: base);

        final first = patch.apply(base);
        final second = patch.apply(base);

        expect(first.messages!.single.text, second.messages!.single.text);
        expect(first.messages, hasLength(1));
      },
    );
  });

  group('ZfaContext bridge', () {
    test('a cancelled context aborts the agent signal', () {
      final context = ZfaContext.root();
      context.cancellation.cancel();
      expect(AgentCancellationBridge.signal(context).aborted, isTrue);
    });

    test('an expired deadline aborts without cancelling the token', () {
      final context = ZfaContext.root(
        deadline: Deadline(DateTime.now().subtract(const Duration(seconds: 1))),
      );
      expect(AgentCancellationBridge.signal(context).aborted, isTrue);
      expect(context.cancellation.isCancelled, isFalse);
    });

    test('usage is recorded on the context cost ledger', () {
      final context = ZfaContext.root();
      AgentCostBridge.record(
        context: context,
        usage: const AgentUsage(inputTokens: 10, outputTokens: 5, cost: 0.25),
      );
      expect(context.cost.inputTokens, 10);
      expect(context.cost.outputTokens, 5);
    });
  });
}
