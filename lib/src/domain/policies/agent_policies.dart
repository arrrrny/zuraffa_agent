import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'agent_policies.zorphy.dart';

@ZorphyUnion(discriminator: 'policy')
abstract class $ToolApprovalPolicy {}

@ZorphyValue()
abstract class $ToolApprovalAuto implements $ToolApprovalPolicy {}

@ZorphyValue()
abstract class $ToolApprovalAsk implements $ToolApprovalPolicy {
  List<String> get toolNames;
}

@ZorphyValue()
abstract class $ToolApprovalDeny implements $ToolApprovalPolicy {
  String get reason;
}
