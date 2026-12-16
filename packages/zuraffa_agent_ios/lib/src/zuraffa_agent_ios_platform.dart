// The iOS platform port of the zuraffa_agent federated plugin
// (spec 115 FR-004). The native Swift plugin answers the
// dev.zuraffa/agent_platform channel; binding the Dart side is one call.
library;

import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

/// The iOS implementation of [ZuraffaAgentPlatform].
final class ZuraffaAgentIos extends ZuraffaAgentMethodChannelPlatform {
  /// Called by the Flutter plugin registrant on iOS.
  static void registerWith() {
    ZuraffaAgentPlatform.instance = ZuraffaAgentIos();
  }
}
