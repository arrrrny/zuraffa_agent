import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'compaction_policy.zorphy.dart';

@ZorphyUnion(discriminator: 'policy')
abstract class $CompactionPolicy {}

@ZorphyValue()
abstract class $CompactionDisabled implements $CompactionPolicy {}

@ZorphyValue()
abstract class $CompactionThreshold implements $CompactionPolicy {
  int get maxInputTokens;
  int get keepRecentTurns;
}

@ZorphyValue()
abstract class $CompactionSummarize implements $CompactionPolicy {
  int get targetTokens;
}
