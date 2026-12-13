@TestOn('vm')
library;

import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

/// The pi-facing seam lives under `lib/src/pi_bridge/` (issue #236, §5 of
/// issue #207: "all Zuraffa/Zorphy integration stays inside
/// `lib/src/pi_bridge/`").
///
/// The seam is the only file that constructs pi's runtime; keeping it under
/// `pi_bridge/` makes the Zuraffa<->pi boundary one directory. The parity suite
/// already lives at `test/pi_bridge/`.
void main() {
  late Directory packageRoot;

  setUpAll(() async {
    final selfUri = await Isolate.resolvePackageUri(
      Uri.parse('package:zuraffa_agent/zuraffa_agent.dart'),
    );
    expect(selfUri, isNotNull, reason: 'package:zuraffa_agent must resolve');
    packageRoot = File.fromUri(selfUri!).parent.parent;
  });

  test('the pi seam lives under lib/src/pi_bridge/', () {
    final seam = File(
      '${packageRoot.path}/lib/src/pi_bridge/pi_runtime_adapter.dart',
    );
    expect(seam.existsSync(), isTrue, reason: '${seam.path} must exist');
    expect(
      Directory('${packageRoot.path}/lib/src/pi').existsSync(),
      isFalse,
      reason: 'the pre-#236 seam directory must be gone',
    );
  });

  test('the public export points at the pi_bridge seam', () {
    final library = File('${packageRoot.path}/lib/zuraffa_agent.dart')
        .readAsStringSync();
    expect(
      library,
      contains("export 'src/pi_bridge/pi_runtime_adapter.dart';"),
    );
  });
}
