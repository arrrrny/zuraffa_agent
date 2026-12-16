// Pre-push: the unit lane plus the analyzer, capped at the fleet's shared-host
// concurrency (AGENTS.md). HOOKSMAN=0 skips it.
import 'package:hooksman/hooksman.dart';

Hook main() => PrePushHook(
  tasks: [
    ShellTask(
      name: 'Analyze and run the unit lane',
      include: [Glob('**.dart')],
      commands: (_) => ['dart analyze --fatal-infos', 'dart test -j 2'],
    ),
  ],
);
