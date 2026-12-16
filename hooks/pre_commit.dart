// Pre-commit: keep the staged Dart files formatted and the tree analyzable.
//
// Registered with `dart run hooksman register` (hooks/_ is the managed shim
// directory and is gitignored). HOOKSMAN=0 skips it.
import 'package:hooksman/hooksman.dart';

Hook main() => PreCommitHook(
  tasks: [
    ShellTask(
      name: 'Format and analyze the staged Dart files',
      include: [Glob('**.dart')],
      exclude: [Glob('**.zorphy.dart'), Glob('**.g.dart')],
      commands: (filePaths) => [
        'dart format --output=none --set-exit-if-changed ${filePaths.join(' ')}',
        'dart analyze --fatal-infos',
      ],
    ),
  ],
);
