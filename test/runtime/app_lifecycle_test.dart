// The lifecycle vocabulary a host forwards into the runtime (issue #279).
import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

void main() {
  group('ZfaAppLifecycleState', () {
    test('only resumed is foreground', () {
      expect(ZfaAppLifecycleState.resumed.isForeground, isTrue);
      for (final state in ZfaAppLifecycleState.values) {
        if (state == ZfaAppLifecycleState.resumed) continue;
        expect(state.isForeground, isFalse, reason: state.name);
      }
    });

    test('tryParse answers null for a null value', () {
      expect(ZfaAppLifecycleState.tryParse(null), isNull);
    });

    test('tryParse takes a bare state name', () {
      expect(
        ZfaAppLifecycleState.tryParse('paused'),
        ZfaAppLifecycleState.paused,
      );
    });

    test('tryParse takes Flutter\'s dotted state name', () {
      expect(
        ZfaAppLifecycleState.tryParse('AppLifecycleState.hidden'),
        ZfaAppLifecycleState.hidden,
      );
    });

    test('tryParse answers null for an unknown state', () {
      expect(
        ZfaAppLifecycleState.tryParse('AppLifecycleState.demolished'),
        isNull,
      );
    });
  });
}
