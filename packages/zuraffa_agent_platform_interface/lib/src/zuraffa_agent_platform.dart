/// The platform contract of the zuraffa_agent federated plugin.
///
/// The contract is a [ZfaPlatformPort]: the kernel (zuraffa_core#362) owns the
/// lifecycle and the typed registry, and this package owns only the agent
/// domain operations every OS implementation provides.
library;

import 'package:zuraffa_core/runtime.dart';

/// The host seam every OS implementation of zuraffa_agent provides.
///
/// Implementations answer the `dev.zuraffa/agent_platform` MethodChannel
/// (spec 115 FR-005) behind the kernel's [ZfaPlatformCallGuard], so a call is
/// bounded by its [ZfaContext] and every error leaves as a typed
/// [AppFailure] instead of a raw platform exception.
abstract interface class ZuraffaAgentPlatformPort implements ZfaPlatformPort {
  /// The canonical agent home directory on this host.
  Future<Result<String?, AppFailure>> getAgentHome(ZfaContext context);

  /// Reads [key] from the host secure store; `null` means absent.
  Future<Result<String?, AppFailure>> secureRead(
    String key,
    ZfaContext context,
  );

  /// Writes [value] under [key] in the host secure store.
  Future<Result<void, AppFailure>> secureWrite(
    String key,
    String value,
    ZfaContext context,
  );

  /// Removes [key] from the host secure store.
  Future<Result<void, AppFailure>> secureDelete(String key, ZfaContext context);
}

/// The one typed, resettable registry every OS implementation binds into.
///
/// It replaces the hand-rolled mutable binding the v7 packages carried: one
/// slot, a lazy default, and the [ZfaPlatformPortRegistry.resetForTesting]
/// hook that keeps platform state from leaking across tests and profiles.
final ZfaPlatformPortRegistry<ZuraffaAgentPlatformPort>
zuraffaAgentPlatformRegistry =
    ZfaPlatformPortRegistry<ZuraffaAgentPlatformPort>(
      UnimplementedZuraffaAgentPlatform.new,
    );

/// The registered platform port, created on first read.
ZuraffaAgentPlatformPort get zuraffaAgentPlatform =>
    zuraffaAgentPlatformRegistry.port;

/// Validates a secure-store key before any platform call (spec 115 FR-003).
///
/// Throws [ArgumentError] for an empty, whitespace-only, untrimmed or
/// NUL-carrying key; the channel is never reached for one.
void validateSecureStoreKey(String key) {
  if (key.trim().isEmpty || key != key.trim() || key.contains('\u0000')) {
    throw ArgumentError.value(
      key,
      'key',
      'a secure-store key must be non-empty, trimmed and NUL-free',
    );
  }
}

/// The port before any OS implementation registers.
///
/// It is the registry's lazy default: every operation names the missing
/// platform binding instead of silently succeeding.
final class UnimplementedZuraffaAgentPlatform
    implements ZuraffaAgentPlatformPort {
  /// Creates the unimplemented default.
  const UnimplementedZuraffaAgentPlatform();

  static UnimplementedError _missing(String operation) => UnimplementedError(
    'no zuraffa_agent platform is registered for $operation: add the OS '
    'package (zuraffa_agent_android, zuraffa_agent_ios or '
    'zuraffa_agent_macos) to the app',
  );

  @override
  Future<Result<String?, AppFailure>> getAgentHome(ZfaContext context) async =>
      throw _missing('getAgentHome');

  @override
  Future<Result<String?, AppFailure>> secureRead(
    String key,
    ZfaContext context,
  ) async => throw _missing('secureRead');

  @override
  Future<Result<void, AppFailure>> secureWrite(
    String key,
    String value,
    ZfaContext context,
  ) async => throw _missing('secureWrite');

  @override
  Future<Result<void, AppFailure>> secureDelete(
    String key,
    ZfaContext context,
  ) async => throw _missing('secureDelete');

  @override
  Future<void> dispose() async {}
}
