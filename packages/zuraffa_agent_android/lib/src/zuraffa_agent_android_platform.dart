// The Android platform port of the zuraffa_agent federated plugin
// (spec 115 FR-004). The native Kotlin plugin answers the
// dev.zuraffa/agent_platform channel; binding the Dart side is one call.
library;

import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

/// The Android implementation of [ZuraffaAgentPlatform].
final class ZuraffaAgentAndroid extends ZuraffaAgentMethodChannelPlatform {
  /// Called by the Flutter plugin registrant on Android.
  static void registerWith() {
    ZuraffaAgentPlatform.instance = ZuraffaAgentAndroid();
  }
}
