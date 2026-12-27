// REQ-21 under package:test: `zci workspace all` runs `dart test -j 2` in
// every workspace package, so this runs the same checks the script runner
// executes (`dart run bin/zuraffa_agent_platform_interface_example.dart`).
import 'package:test/test.dart';
import 'package:zuraffa_agent_platform_interface_example/src/req_21_platform_interface.dart';

void main() {
  test('REQ-21: Platform Interface & Conformance Testing', () async {
    await runReq21();
  });
}
