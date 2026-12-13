import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'agent_turn_record.zorphy.dart';

@ZorphyEntity(principalKey: [#sessionId, #turnIndex])
abstract class $AgentTurnRecord {
  String get sessionId;
  int get turnIndex;
  String get modelId;
  int get inputTokens;
  int get outputTokens;
  String? get stopReason;
}
