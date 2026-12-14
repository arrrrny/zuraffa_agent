// Drift check for the committed workspace document.
//
// `agent_workspace_spec.json` is the source `agent_workspace_screen.json` is
// generated from. The generator lives upstream (zuraffa_codegen), so this
// test pins the part that is checkable here: the committed screen must be
// exactly the spec's root plus the document envelope. A hand edit of either
// file that forgets the other fails here.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

const String _dir = 'lib/src/presentation/dynamic_ui';

Map<String, Object?> _read(String name) =>
    jsonDecode(File('$_dir/$name').readAsStringSync()) as Map<String, Object?>;

void main() {
  test('agent_workspace_screen.json matches its committed source spec', () {
    final spec = _read('agent_workspace_spec.json');
    final screen = _read('agent_workspace_screen.json');

    expect(screen['screenId'], spec['screenId']);
    expect(screen['title'], spec['title']);
    expect(screen['schemaVersion'], 8);
    expect(screen['initialLocalParams'], spec['initialLocalParams']);
    expect(
      screen['root'],
      spec['root'],
      reason:
          'the screen drifted from agent_workspace_spec.json — regenerate it '
          'from the spec instead of hand-editing either file',
    );
  });
}
