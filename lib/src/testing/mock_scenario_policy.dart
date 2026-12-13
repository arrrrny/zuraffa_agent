import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'mock_scenario_policy.zorphy.dart';

@ZorphyUnion(discriminator: 'policy')
abstract class $MockScenarioPolicy {}

@ZorphyValue()
abstract class $NominalScenario implements $MockScenarioPolicy {}

@ZorphyValue()
abstract class $FailingScenario implements $MockScenarioPolicy {
  String get message;
}

@ZorphyValue()
abstract class $CorruptBoundaryScenario implements $MockScenarioPolicy {
  String get reason;
}

@ZorphyValue()
abstract class $CrashAfterScenario implements $MockScenarioPolicy {
  int get turns;
  bool get afterCommit;
}
