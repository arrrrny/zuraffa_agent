import 'package:flutter/services.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

/// The Android port: the shared MethodChannel implementation registered in
/// the kernel's [ZfaPlatformPortRegistry].
final class ZuraffaAgentAndroid extends ZuraffaAgentMethodChannelPlatform {
  /// Creates the Android port over the pinned platform channel.
  ZuraffaAgentAndroid() : super(_invokeMethod);

  static const MethodChannel _channel = MethodChannel(
    ZuraffaAgentMethodChannelPlatform.channelName,
  );

  static Future<T?> _invokeMethod<T>(String method, [Object? arguments]) =>
      _channel.invokeMethod<T>(method, arguments);

  /// The Dart plugin registration the Flutter tool invokes
  /// (`dartPluginClass` in pubspec.yaml).
  static void registerWith() {
    zuraffaAgentPlatformRegistry.register(ZuraffaAgentAndroid());
  }
}
