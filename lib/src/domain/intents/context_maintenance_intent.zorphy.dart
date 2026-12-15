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

List<Object?>? _boundaryList(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.of(value);
  violations.add(
    FieldViolation(
      path: path,
      expected: 'List<Object?>',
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
        case 'load_agent_skills_intent':
          return LoadAgentSkillsIntent.fromWire(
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
          expected: 'String (one of: compact_session_intent, load_agent_skills_intent)',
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
    final Object? tag = rawMap['kind'];
    if (tag != 'compact_session_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'compact_session_intent',
          actual: _boundaryDescribe(tag),
        ),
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

class LoadAgentSkillsIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        ContextMaintenanceIntent {
  LoadAgentSkillsIntent({
    required this.workingDirectory,
    required this.skillDirectories,
    required this.sessionId,
  });

  final String workingDirectory;

  final List<String> skillDirectories;

  final String sessionId;

  static const ZorphyIntentDescriptor<LoadAgentSkillsIntent> descriptor =
      _LoadAgentSkillsIntentDescriptor._();

  static ZorphyBoundaryResult<LoadAgentSkillsIntent> fromWire(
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
      return BoundaryErr<LoadAgentSkillsIntent>(
        targetType: 'LoadAgentSkillsIntent',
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
    final Object? tag = rawMap['kind'];
    if (tag != 'load_agent_skills_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'load_agent_skills_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'workingDirectory',
          'skillDirectories',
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
    final Object? raw_workingDirectory = rawMap['workingDirectory'];
    final String? _workingDirectory = _boundaryAs<String>(
      raw_workingDirectory,
      '/workingDirectory',
      violations,
    );
    final Object? raw_skillDirectories = rawMap['skillDirectories'];
    List<String>? _skillDirectories;
    final list_skillDirectories = _boundaryList(
      raw_skillDirectories,
      '/skillDirectories',
      violations,
    );
    if (list_skillDirectories != null) {
      final decoded_skillDirectories = <String>[];
      for (var i = 0; i < list_skillDirectories.length; i++) {
        final path_skillDirectories = '/skillDirectories' + '[$i]';
        final element_skillDirectories = _boundaryAs<String>(
          list_skillDirectories[i],
          path_skillDirectories,
          violations,
        );
        if (element_skillDirectories != null) {
          decoded_skillDirectories.add(element_skillDirectories);
        }
      }
      _skillDirectories = decoded_skillDirectories;
    }
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<LoadAgentSkillsIntent>(
        targetType: 'LoadAgentSkillsIntent',
        violations: violations,
      );
    }
    return BoundaryOk<LoadAgentSkillsIntent>(
      LoadAgentSkillsIntent(
        workingDirectory: _workingDirectory!,
        skillDirectories: _skillDirectories!,
        sessionId: _sessionId!,
      ),
    );
  }

  String get intentName => r'load_agent_skills';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'load_agent_skills_intent',
      'workingDirectory': this.workingDirectory,
      'skillDirectories': this.skillDirectories,
      'sessionId': this.sessionId,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'workingDirectory': this.workingDirectory,
    'skillDirectories': this.skillDirectories,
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

class _LoadAgentSkillsIntentDescriptor
    implements ZorphyIntentDescriptor<LoadAgentSkillsIntent> {
  const _LoadAgentSkillsIntentDescriptor._();

  String get intentName => r'load_agent_skills';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<LoadAgentSkillsIntent> fromWire(
    Map<String, Object?> raw,
  ) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<LoadAgentSkillsIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return LoadAgentSkillsIntent.fromWire(raw);
  }
}

class ContextMaintenanceIntentMockData {
  ContextMaintenanceIntentMockData._();

  static ContextMaintenanceIntent single({int seed = 0, int depth = 0}) {
    return switch (seed % 2) {
      0 => CompactSessionIntentMockData.single(seed: seed, depth: depth),
      1 => LoadAgentSkillsIntentMockData.single(seed: seed, depth: depth),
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
    final base1 = validMap(seed: 1);
    maps.add(Map<String, Object?>.of(base1)..remove('workingDirectory'));
    maps.add(Map<String, Object?>.of(base1)..['workingDirectory'] = 12345);
    maps.add(Map<String, Object?>.of(base1)..remove('skillDirectories'));
    maps.add(
      Map<String, Object?>.of(base1)..['skillDirectories'] = 'not-a-list',
    );
    maps.add(Map<String, Object?>.of(base1)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base1)..['sessionId'] = 12345);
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

class LoadAgentSkillsIntentMockData {
  LoadAgentSkillsIntentMockData._();

  static LoadAgentSkillsIntent single({int seed = 0, int depth = 0}) {
    return LoadAgentSkillsIntent(
      workingDirectory: 'workingdirectory-${seed}',
      skillDirectories: ['skilldirectories-${seed}'],
      sessionId: 'sessionid-${seed}',
    );
  }

  static LoadAgentSkillsIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<LoadAgentSkillsIntent> list({int count = 10}) {
    return List<LoadAgentSkillsIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class LoadAgentSkillsIntentWireFixtures {
  LoadAgentSkillsIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return LoadAgentSkillsIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('workingDirectory'));
    maps.add(Map<String, Object?>.of(base)..['workingDirectory'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('skillDirectories'));
    maps.add(
      Map<String, Object?>.of(base)..['skillDirectories'] = 'not-a-list',
    );
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    return maps;
  }
}
