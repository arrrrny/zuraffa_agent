import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

/// The macOS port: the shared MethodChannel implementation registered in the
/// kernel's [ZfaPlatformPortRegistry].
final class ZuraffaAgentMacos extends ZuraffaAgentMethodChannelPlatform {
  /// Creates the macOS port.
  ZuraffaAgentMacos();

  /// The Dart plugin registration the Flutter tool invokes
  /// (`dartPluginClass` in pubspec.yaml).
  static void registerWith() {
    zuraffaAgentPlatformRegistry.register(ZuraffaAgentMacos());
  }
}
