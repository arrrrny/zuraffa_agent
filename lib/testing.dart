/// Deterministic, offline testing surface for zuraffa_agent.
///
/// Import `package:zuraffa_agent/testing.dart` in tests to drive a pi agent
/// loop with scripted responses and injected faults, with no network access,
/// no provider credentials, and no wall-clock dependence.
library;

export 'src/testing/mock_pi_provider.dart';
export 'src/testing/mock_scenario_policy.dart';
export 'src/testing/xray_test_client.dart';
