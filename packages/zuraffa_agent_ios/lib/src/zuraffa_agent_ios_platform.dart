import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

/// The iOS port: the shared MethodChannel implementation registered in the
/// kernel's [ZfaPlatformPortRegistry].
final class ZuraffaAgentIos extends ZuraffaAgentMethodChannelPlatform {
  /// Creates the iOS port.
  ZuraffaAgentIos();

  /// The Dart plugin registration the Flutter tool invokes
  /// (`dartPluginClass` in pubspec.yaml).
  static void registerWith() {
    zuraffaAgentPlatformRegistry.register(ZuraffaAgentIos());
  }
}
