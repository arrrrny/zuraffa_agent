// The platform contract of the zuraffa_agent federated plugin.
//
// The contract is a token-verified PlatformInterface (plugin_platform_
// interface) and a kernel ZfaPlatformPort (zuraffa_core#362): OS
// implementations extend it, the Flutter plugin registrant endorses one per
// host, and a resettable ZfaPlatformPortRegistry owns the live instance so
// tests and profile switches never inherit the previous port's state.
//
// channel: dev.zuraffa/agent_platform
// methods: getAgentHome, secureRead {key}, secureWrite {key, value},
//          secureDelete {key}; null reads mean "absent".

library;

import 'package:flutter/services.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// The typed failure every platform rejection crosses the boundary as.
///
/// Raw channel errors never escape: [ZuraffaAgentPlatformFailureMapper]
/// classifies them with the kernel's deterministic taxonomy first.
final class ZuraffaAgentPlatformFailure implements Exception {
  /// Creates the failure.
  const ZuraffaAgentPlatformFailure({
    required this.code,
    required this.message,
    this.key,
    this.operation,
    this.cause,
    this.classified,
    this.stackTrace,
  });

  /// The stable failure code (`PlatformException.code` when the OS supplied
  /// one, otherwise the kernel classification's code).
  final String code;

  /// Human-readable detail.
  final String message;

  /// The secure-store key the rejected call addressed, when any.
  final String? key;

  /// The operation that was attempted (`read`, `write`, `delete`,
  /// `getAgentHome`, …).
  final String? operation;

  /// The raw error that was mapped.
  final Object? cause;

  /// The kernel's classification of [cause] (zuraffa_core#362), when the
  /// taxonomy produced one.
  final AppFailure? classified;

  /// The stack trace of the rejected channel call, when the caller supplied
  /// one: the frame that actually failed, not the mapper's throw site.
  final StackTrace? stackTrace;

  @override
  String toString() {
    final target = key == null ? '' : ' [key: $key]';
    final op = operation == null ? '' : ' ($operation)';
    return 'ZuraffaAgentPlatformFailure($code)$target$op: $message';
  }
}

/// Maps raw platform/channel errors onto [ZuraffaAgentPlatformFailure].
abstract final class ZuraffaAgentPlatformFailureMapper {
  /// Classifies [error] through the kernel's [ZfaPlatformFailureMapper] and
  /// wraps it, preserving the addressed [key] and [operation].
  static ZuraffaAgentPlatformFailure map(
    Object error,
    StackTrace stackTrace, {
    String? key,
    String? operation,
  }) {
    final classified = const ZfaPlatformFailureMapper()
        .map<void>(error)
        .errorOrNull;
    if (error is PlatformException) {
      return ZuraffaAgentPlatformFailure(
        code: error.code,
        message: error.message ?? error.code,
        key: key,
        operation: operation,
        cause: error,
        classified: classified,
        stackTrace: stackTrace,
      );
    }
    return ZuraffaAgentPlatformFailure(
      code: classified?.code ?? 'platform',
      message: classified?.message ?? '$error',
      key: key,
      operation: operation,
      cause: error,
      classified: classified,
      stackTrace: stackTrace,
    );
  }
}

/// Validation for secure-store keys, applied before any channel call.
abstract final class SecureStoreKey {
  /// Returns [key] trimmed, or throws [ArgumentError] when it is empty or
  /// carries a NUL byte.
  static String validate(String key) {
    final trimmed = key.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(key, 'key', 'must not be empty');
    }
    if (trimmed.contains('\u0000')) {
      throw ArgumentError.value(key, 'key', 'must not contain NUL');
    }
    return trimmed;
  }
}

/// The platform contract of the zuraffa_agent federated plugin.
///
/// A host resolves the agent home and its secure store through this port;
/// the OS packages ([ZuraffaAgentAndroid] and friends) bind the concrete
/// implementation, and the default is the method-channel bridge.
abstract class ZuraffaAgentPlatform extends PlatformInterface
    implements ZfaPlatformPort {
  /// Creates the contract.
  ZuraffaAgentPlatform() : super(token: _token);

  /// The token proving an implementation extends this contract.
  static final Object _token = Object();

  /// The resettable slot the live port is held in (zuraffa_core#362).
  static final ZfaPlatformPortRegistry<ZuraffaAgentPlatform> _registry =
      ZfaPlatformPortRegistry<ZuraffaAgentPlatform>(
        ZuraffaAgentMethodChannelPlatform.new,
      );

  /// The registry hosts (and tests) use to replace or reset the port.
  static ZfaPlatformPortRegistry<ZuraffaAgentPlatform> get registry =>
      _registry;

  /// The active implementation, created on first read.
  static ZuraffaAgentPlatform get instance => _registry.port;

  /// Installs [instance] as the active port.
  ///
  /// Throws an [AssertionError] unless [instance] extends this contract.
  static set instance(ZuraffaAgentPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _registry.register(instance);
  }

  /// The canonical agent home directory on this host.
  Future<String?> getAgentHome();

  /// Reads [key] from the host secure store; `null` means absent.
  Future<String?> secureRead(String key);

  /// Writes [value] under [key] in the host secure store.
  Future<void> secureWrite(String key, String value);

  /// Deletes [key] from the host secure store.
  Future<void> secureDelete(String key);

  /// Releases the port's resources (idempotent, never throws).
  @override
  Future<void> dispose() async {}
}

/// The method-channel implementation of [ZuraffaAgentPlatform].
///
/// `base`: the OS packages extend it to bind their platform's native
/// plugin, so it may be extended but never implemented from outside.
base class ZuraffaAgentMethodChannelPlatform extends ZuraffaAgentPlatform {
  /// The pinned channel name (spec 115 FR-005).
  static const String channelName = 'dev.zuraffa/agent_platform';

  /// The channel this implementation talks over.
  final MethodChannel channel;

  /// Creates the bridge over the pinned channel.
  ZuraffaAgentMethodChannelPlatform()
    : channel = const MethodChannel(channelName);

  /// Test-only constructor with a custom channel.
  ZuraffaAgentMethodChannelPlatform.forChannel(this.channel);

  @override
  Future<String?> getAgentHome() async {
    try {
      return await channel.invokeMethod<String>('getAgentHome');
    } on Object catch (error, stackTrace) {
      throw ZuraffaAgentPlatformFailureMapper.map(
        error,
        stackTrace,
        operation: 'getAgentHome',
      );
    }
  }

  @override
  Future<String?> secureRead(String key) async {
    final validated = SecureStoreKey.validate(key);
    try {
      return await channel.invokeMethod<String>('secureRead', <String, Object>{
        'key': validated,
      });
    } on Object catch (error, stackTrace) {
      throw ZuraffaAgentPlatformFailureMapper.map(
        error,
        stackTrace,
        key: validated,
        operation: 'read',
      );
    }
  }

  @override
  Future<void> secureWrite(String key, String value) async {
    final validated = SecureStoreKey.validate(key);
    try {
      await channel.invokeMethod<void>('secureWrite', <String, Object>{
        'key': validated,
        'value': value,
      });
    } on Object catch (error, stackTrace) {
      throw ZuraffaAgentPlatformFailureMapper.map(
        error,
        stackTrace,
        key: validated,
        operation: 'write',
      );
    }
  }

  @override
  Future<void> secureDelete(String key) async {
    final validated = SecureStoreKey.validate(key);
    try {
      await channel.invokeMethod<void>('secureDelete', <String, Object>{
        'key': validated,
      });
    } on Object catch (error, stackTrace) {
      throw ZuraffaAgentPlatformFailureMapper.map(
        error,
        stackTrace,
        key: validated,
        operation: 'delete',
      );
    }
  }
}
