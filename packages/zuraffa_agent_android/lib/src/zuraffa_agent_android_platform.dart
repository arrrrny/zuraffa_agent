import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

/// The Android port: the shared MethodChannel implementation registered in
/// the kernel's [ZfaPlatformPortRegistry].
final class ZuraffaAgentAndroid extends ZuraffaAgentMethodChannelPlatform {
  /// Creates the Android port.
  ZuraffaAgentAndroid();

  /// The Dart plugin registration the Flutter tool invokes
  /// (`dartPluginClass` in pubspec.yaml).
  static void registerWith() {
    zuraffaAgentPlatformRegistry.register(ZuraffaAgentAndroid());
  }
}
