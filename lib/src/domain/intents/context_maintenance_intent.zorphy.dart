// dart format width=80
part of 'context_maintenance_intent.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
String _boundaryDescribe(Object? value) {
  if (value == null) return 'null';
  final text = value.toString();
  final clipped = text.length > 60 ? '${text.substring(0, 60)}…' : text;
  return '${value.runtimeType} ("$clipped")';
}

T? _boundaryAs<T>(Object? value, String path, List<FieldViolation> violations) {
  if (value is T) return value;
  violations.add(
    FieldViolation(
      path: path,
      expected: '$T',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

sealed class ContextMaintenanceIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible {
  ContextMaintenanceIntent({required this.sessionId});

  final String sessionId;

  static const ZorphyIntentDescriptor<ContextMaintenanceIntent> descriptor =
      _ContextMaintenanceIntentDescriptor._();

  static ZorphyBoundaryResult<ContextMaintenanceIntent> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['kind'];
    if (tag is String) {
      switch (tag) {
        case 'compact_session_intent':
          return CompactSessionIntent.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ContextMaintenanceIntent>>(
            (value) => BoundaryOk<ContextMaintenanceIntent>(value),
            (error) => BoundaryErr<ContextMaintenanceIntent>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<ContextMaintenanceIntent>(
      targetType: 'ContextMaintenanceIntent',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected: 'String (one of: compact_session_intent)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  String get intentName => r'context_maintenance';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'context_maintenance_intent',
      'sessionId': this.sessionId,
    };
  }

  String intentDigest() =>
      ZorphyIntentDigest.compute(intentName, {'sessionId': this.sessionId});
}

class CompactSessionIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        ContextMaintenanceIntent {
  CompactSessionIntent({
    required this.strategy,
    this.targetTokens,
    required this.sessionId,
  });

  final String strategy;

  final int? targetTokens;

  final String sessionId;

  static const ZorphyIntentDescriptor<CompactSessionIntent> descriptor =
      _CompactSessionIntentDescriptor._();

  static ZorphyBoundaryResult<CompactSessionIntent> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<CompactSessionIntent>(
        targetType: 'CompactSessionIntent',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'strategy',
          'targetTokens',
          'sessionId',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_strategy = rawMap['strategy'];
    final String? _strategy = _boundaryAs<String>(
      raw_strategy,
      '/strategy',
      violations,
    );
    final Object? raw_targetTokens = rawMap['targetTokens'];
    int? _targetTokens;
    if (raw_targetTokens != null) {
      _targetTokens = _boundaryAs<int>(
        raw_targetTokens,
        '/targetTokens',
        violations,
      );
    }
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<CompactSessionIntent>(
        targetType: 'CompactSessionIntent',
        violations: violations,
      );
    }
    return BoundaryOk<CompactSessionIntent>(
      CompactSessionIntent(
        strategy: _strategy!,
        targetTokens: _targetTokens,
        sessionId: _sessionId!,
      ),
    );
  }

  String get intentName => r'compact_session';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'compact_session_intent',
      'strategy': this.strategy,
      'targetTokens': (() {
        final _targetTokens = this.targetTokens;
        return _targetTokens == null ? null : _targetTokens;
      })(),
      'sessionId': this.sessionId,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'strategy': this.strategy,
    'targetTokens': (() {
      final _targetTokens = this.targetTokens;
      return _targetTokens == null ? null : _targetTokens;
    })(),
    'sessionId': this.sessionId,
  });
}

class _ContextMaintenanceIntentDescriptor
    implements ZorphyIntentDescriptor<ContextMaintenanceIntent> {
  const _ContextMaintenanceIntentDescriptor._();

  String get intentName => r'context_maintenance';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<ContextMaintenanceIntent> fromWire(
    Map<String, Object?> raw,
  ) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<ContextMaintenanceIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    final Object? tag = raw['kind'];
    return ContextMaintenanceIntent.fromWire(raw);
  }
}

class _CompactSessionIntentDescriptor
    implements ZorphyIntentDescriptor<CompactSessionIntent> {
  const _CompactSessionIntentDescriptor._();

  String get intentName => r'compact_session';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<CompactSessionIntent> fromWire(
    Map<String, Object?> raw,
  ) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<CompactSessionIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return CompactSessionIntent.fromWire(raw);
  }
}

class ContextMaintenanceIntentMockData {
  ContextMaintenanceIntentMockData._();

  static ContextMaintenanceIntent single({int seed = 0, int depth = 0}) {
    return switch (seed % 1) {
      0 => CompactSessionIntentMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static ContextMaintenanceIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ContextMaintenanceIntent> list({int count = 10}) {
    return List<ContextMaintenanceIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ContextMaintenanceIntentWireFixtures {
  ContextMaintenanceIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ContextMaintenanceIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(
      Map<String, Object?>.of(base)..remove('kind'),
    ); // missing discriminator
    maps.add(
      Map<String, Object?>.of(base)..['kind'] = '__unknown_discriminator__',
    ); // unknown discriminator
    maps.add(Map<String, Object?>.of(base)..remove('strategy'));
    maps.add(Map<String, Object?>.of(base)..['strategy'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['targetTokens'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    return maps;
  }
}

class CompactSessionIntentMockData {
  CompactSessionIntentMockData._();

  static CompactSessionIntent single({int seed = 0, int depth = 0}) {
    return CompactSessionIntent(
      strategy: 'strategy-${seed}',
      targetTokens: seed % 97 + 955,
      sessionId: 'sessionid-${seed}',
    );
  }

  static CompactSessionIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CompactSessionIntent> list({int count = 10}) {
    return List<CompactSessionIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CompactSessionIntentWireFixtures {
  CompactSessionIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CompactSessionIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('strategy'));
    maps.add(Map<String, Object?>.of(base)..['strategy'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['targetTokens'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    return maps;
  }
}
