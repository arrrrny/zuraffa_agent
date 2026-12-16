// Certified fake and the shared conformance checks for the
// zuraffa_agent platform contract (spec 115 US2/US3), so every OS
// implementation is exercised the same way.

library;

import 'src/zuraffa_agent_platform.dart';

/// In-memory [ZuraffaAgentPlatform]: fixed home, map-backed secure store and
/// a call log for assertions.
final class FakeZuraffaAgentPlatform extends ZuraffaAgentPlatform {
  /// Creates the fake.
  FakeZuraffaAgentPlatform({this.home = '/support'});

  /// The home reported by [getAgentHome].
  final String? home;

  /// The backing secure store.
  final Map<String, String> store = {};

  /// Every observed call: `getAgentHome` / `secureRead:key` /
  /// `secureWrite:key` / `secureDelete:key`.
  final List<String> calls = [];

  @override
  Future<String?> getAgentHome() async {
    calls.add('getAgentHome');
    return home;
  }

  @override
  Future<String?> secureRead(String key) async {
    calls.add('secureRead:$key');
    return store[key];
  }

  @override
  Future<void> secureWrite(String key, String value) async {
    calls.add('secureWrite:$key');
    store[key] = value;
  }

  @override
  Future<void> secureDelete(String key) async {
    calls.add('secureDelete:$key');
    store.remove(key);
  }
}

/// Runs the checks every [ZuraffaAgentPlatform] implementation must pass.
///
/// A host-less implementation (the fake) proves the contract itself; an OS
/// implementation with a live host also proves the channel round-trip. Throws
/// [StateError] naming the broken expectation.
Future<void> runZuraffaAgentPlatformConformance(
  ZuraffaAgentPlatform platform,
) async {
  final home = await platform.getAgentHome();
  if (home != null && home.trim().isEmpty) {
    throw StateError('getAgentHome returned an empty path');
  }
  await platform.secureWrite('conformance', 'value');
  final read = await platform.secureRead('conformance');
  if (read != 'value') {
    throw StateError('secure store round-trip returned $read');
  }
  await platform.secureDelete('conformance');
  final deleted = await platform.secureRead('conformance');
  if (deleted != null) {
    throw StateError('secureDelete left $deleted behind');
  }
  // The port lifecycle is idempotent by contract.
  await platform.dispose();
  await platform.dispose();
}
