// The certified test surface of the zuraffa_agent platform contract: an
// in-memory port and the ZfaPlatformConformanceSuite subject every OS
// implementation can reuse (spec 115, zuraffa_core#362).

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

import 'src/platform_errors.dart';
import 'zuraffa_agent_platform_interface.dart';

/// In-memory [ZuraffaAgentPlatformPort]: a fixed home, a map-backed secure
/// store, a call log and an observable [dispose].
final class AgentPlatformFake implements ZuraffaAgentPlatformPort {
  /// Creates the fake; [home] is what [getAgentHome] reports.
  AgentPlatformFake({this.home = '/support'});

  /// The home reported by [getAgentHome].
  final String? home;

  /// The backing secure store.
  final Map<String, String> store = {};

  /// Every observed call: 'getAgentHome' / 'secureRead:key' /
  /// 'secureWrite:key' / 'secureDelete:key'.
  final List<String> calls = [];

  /// Whether [dispose] ran.
  bool disposed = false;

  @override
  Future<Result<String?, AppFailure>> getAgentHome(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Result.err(abort);
    calls.add('getAgentHome');
    return Result.ok(home);
  }

  @override
  Future<Result<String?, AppFailure>> secureRead(
    String key,
    ZfaContext context,
  ) async {
    final abort = context.abortFailure;
    if (abort != null) return Result.err(abort);
    calls.add('secureRead:$key');
    return Result.ok(store[key]);
  }

  @override
  Future<Result<void, AppFailure>> secureWrite(
    String key,
    String value,
    ZfaContext context,
  ) async {
    final abort = context.abortFailure;
    if (abort != null) return Result.err(abort);
    calls.add('secureWrite:$key');
    store[key] = value;
    return const Result.ok(null);
  }

  @override
  Future<Result<void, AppFailure>> secureDelete(
    String key,
    ZfaContext context,
  ) async {
    final abort = context.abortFailure;
    if (abort != null) return Result.err(abort);
    calls.add('secureDelete:$key');
    store.remove(key);
    return const Result.ok(null);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

/// The conformance subject for the platform contract: drives a registered
/// port, a live and a cancelled context, the two platform error shapes, and a
/// module whose [ZfaModule.stop] releases the registry.
final class ZuraffaAgentPlatformConformanceSubject
    implements ZfaPlatformConformanceSubject {
  /// Creates the subject over [platform] (an [AgentPlatformFake] by default).
  ZuraffaAgentPlatformConformanceSubject({ZuraffaAgentPlatformPort? platform})
    : _platform = platform ?? AgentPlatformFake();

  final ZuraffaAgentPlatformPort _platform;
  final _ConformanceModule _module = const _ConformanceModule();

  @override
  String get name => 'zuraffa_agent_platform_interface';

  @override
  ZfaModule get module => _module;

  @override
  ZfaContext liveContext() => ZfaContext.root();

  @override
  ZfaContext cancelledContext() {
    final token = CancellationToken()..cancel();
    return ZfaContext.root(cancellation: token);
  }

  @override
  Future<Result<Object?, AppFailure>> invoke(ZfaContext context) =>
      _platform.getAgentHome(context);

  @override
  Map<Object, String> get platformErrors => <Object, String>{
    const PlatformException(code: 'secureStoreFailure'):
        zfaPlatformChannelErrorCode,
    const MissingPluginException('no implementation'):
        zfaPlatformMissingPluginCode,
    const PlatformError(code: 'secureStoreFailure'):
        zfaPlatformChannelErrorCode,
    const MissingPluginError('no implementation'): zfaPlatformMissingPluginCode,
  };

  @override
  ZfaPlatformPort? registerWith() {
    zuraffaAgentPlatformRegistry.register(_platform);
    return zuraffaAgentPlatform;
  }

  @override
  int get liveResourceCount => 0;
}

/// Releases the registry on stop; idempotent, like every module teardown.
final class _ConformanceModule extends ZfaModule {
  const _ConformanceModule();

  @override
  String get id => 'zuraffa_agent_platform_conformance';

  @override
  Future<void> stop() => zuraffaAgentPlatformRegistry.resetForTesting();
}
