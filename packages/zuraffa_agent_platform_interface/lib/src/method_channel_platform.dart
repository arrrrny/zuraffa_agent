// The MethodChannel bridge: wire contract is pinned by spec 115 FR-005.
//
// channel: dev.zuraffa/agent_platform
// methods: getAgentHome, secureRead {key}, secureWrite {key, value},
//          secureDelete {key}; null reads mean "absent".
//
// Every call runs under the kernel's ZfaPlatformCallGuard (zuraffa_core#362):
// the caller's ZfaContext bounds it, and errors leave as typed AppFailures.
//
// This package is the Flutter-free contract (federated-plugin profile): the
// channel itself is injected as [ZfaAgentChannelInvoke], and the OS
// implementation packages - which are Flutter plugins - pass their
// MethodChannel through it.

import 'package:zuraffa_core/runtime.dart';

import 'zuraffa_agent_platform.dart';

/// The transport a MethodChannel-backed host supplies: Flutter's
/// `MethodChannel.invokeMethod`, or a recorded fake in tests.
typedef ZfaAgentChannelInvoke = Future<T?> Function<T>(
  String method, [
  Object? arguments,
]);

/// MethodChannel implementation of [ZuraffaAgentPlatformPort].
///
/// `base`: each OS package extends it and only adds its registration and its
/// [MethodChannel] transport, so the channel contract is written once.
base class ZuraffaAgentMethodChannelPlatform
    implements ZuraffaAgentPlatformPort {
  /// Creates the platform over the host's channel transport.
  const ZuraffaAgentMethodChannelPlatform(this.invokeMethod);

  /// The pinned channel name (spec 115 FR-005).
  static const String channelName = 'dev.zuraffa/agent_platform';

  static const ZfaPlatformCallGuard _guard = ZfaPlatformCallGuard();

  /// The channel transport every call runs through.
  final ZfaAgentChannelInvoke invokeMethod;

  @override
  Future<Result<String?, AppFailure>> getAgentHome(ZfaContext context) =>
      _guard.run(() => invokeMethod<String>('getAgentHome'), context: context);

  @override
  Future<Result<String?, AppFailure>> secureRead(
    String key,
    ZfaContext context,
  ) {
    validateSecureStoreKey(key);
    return _guard.run(
      () => invokeMethod<String>('secureRead', <String, Object>{'key': key}),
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
      () => invokeMethod<void>('secureWrite', <String, Object>{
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
      () => invokeMethod<void>('secureDelete', <String, Object>{'key': key}),
      context: context,
    );
  }

  /// The channel owns no resources beyond the host's messenger.
  @override
  Future<void> dispose() async {}
}
