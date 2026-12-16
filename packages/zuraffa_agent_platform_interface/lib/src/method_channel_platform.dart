// The MethodChannel bridge: wire contract is pinned by spec 115 FR-005.
//
// channel: dev.zuraffa/agent_platform
// methods: getAgentHome, secureRead {key}, secureWrite {key, value},
//          secureDelete {key}; null reads mean "absent".
//
// Every call runs under the kernel's ZfaPlatformCallGuard (zuraffa_core#362):
// the caller's ZfaContext bounds it, and errors leave as typed AppFailures.

import 'package:flutter/services.dart';
import 'package:zuraffa_core/runtime.dart';

import 'zuraffa_agent_platform.dart';

/// MethodChannel implementation of [ZuraffaAgentPlatformPort].
///
/// `base`: each OS package extends it and only adds its registration, so the
/// channel contract is written once.
base class ZuraffaAgentMethodChannelPlatform
    implements ZuraffaAgentPlatformPort {
  /// The pinned channel name (spec 115 FR-005).
  static const String channelName = 'dev.zuraffa/agent_platform';

  static const ZfaPlatformCallGuard _guard = ZfaPlatformCallGuard();

  /// The channel — injectable for tests.
  final MethodChannel channel;

  /// Creates the platform over [channelName].
  ZuraffaAgentMethodChannelPlatform()
    : channel = const MethodChannel(channelName);

  /// Test-only constructor with a custom channel.
  ZuraffaAgentMethodChannelPlatform.forChannel(this.channel);

  @override
  Future<Result<String?, AppFailure>> getAgentHome(ZfaContext context) =>
      _guard.run(
        () => channel.invokeMethod<String>('getAgentHome'),
        context: context,
      );

  @override
  Future<Result<String?, AppFailure>> secureRead(
    String key,
    ZfaContext context,
  ) {
    validateSecureStoreKey(key);
    return _guard.run(
      () => channel.invokeMethod<String>('secureRead', <String, Object>{
        'key': key,
      }),
      context: context,
    );
  }

  @override
  Future<Result<void, AppFailure>> secureWrite(
    String key,
    String value,
    ZfaContext context,
  ) {
    validateSecureStoreKey(key);
    return _guard.run(
      () => channel.invokeMethod<void>('secureWrite', <String, Object>{
        'key': key,
        'value': value,
      }),
      context: context,
    );
  }

  @override
  Future<Result<void, AppFailure>> secureDelete(
    String key,
    ZfaContext context,
  ) {
    validateSecureStoreKey(key);
    return _guard.run(
      () => channel.invokeMethod<void>('secureDelete', <String, Object>{
        'key': key,
      }),
      context: context,
    );
  }

  /// The channel owns no resources beyond the engine's messenger.
  @override
  Future<void> dispose() async {}
}
