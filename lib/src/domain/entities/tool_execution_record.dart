import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'tool_execution_record.zorphy.dart';

@ZorphyEntity(principalKey: [#sessionId, #toolCallId])
abstract class $ToolExecutionRecord {
  String get sessionId;
  String get toolCallId;
  String get toolName;
  Map<String, Object?> get arguments;
  String? get output;
  bool get isError;
  int get turnIndex;
}
