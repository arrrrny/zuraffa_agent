// dart format width=80
part of 'agent_reaction_intent.dart';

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

class AgentContextThreshold
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible {
  AgentContextThreshold({
    required this.sessionId,
    required this.inputTokens,
    required this.contextBudget,
    this.targetTokens,
  });

  final String sessionId;

  final int inputTokens;

  final int contextBudget;

  final int? targetTokens;

  static const ZorphyIntentDescriptor<AgentContextThreshold> descriptor =
      _AgentContextThresholdDescriptor._();

  static ZorphyBoundaryResult<AgentContextThreshold> fromWire(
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
      return BoundaryErr<AgentContextThreshold>(
        targetType: 'AgentContextThreshold',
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
    if (tag != 'agent_context_threshold') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'agent_context_threshold',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'sessionId',
          'inputTokens',
          'contextBudget',
          'targetTokens',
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
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    final Object? raw_inputTokens = rawMap['inputTokens'];
    final int? _inputTokens = _boundaryAs<int>(
      raw_inputTokens,
      '/inputTokens',
      violations,
    );
    final Object? raw_contextBudget = rawMap['contextBudget'];
    final int? _contextBudget = _boundaryAs<int>(
      raw_contextBudget,
      '/contextBudget',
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
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentContextThreshold>(
        targetType: 'AgentContextThreshold',
        violations: violations,
      );
    }
    return BoundaryOk<AgentContextThreshold>(
      AgentContextThreshold(
        sessionId: _sessionId!,
        inputTokens: _inputTokens!,
        contextBudget: _contextBudget!,
        targetTokens: _targetTokens,
      ),
    );
  }

  String get intentName => r'agent_context_threshold';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'agent_context_threshold',
      'sessionId': this.sessionId,
      'inputTokens': this.inputTokens,
      'contextBudget': this.contextBudget,
      'targetTokens': (() {
        final _targetTokens = this.targetTokens;
        return _targetTokens == null ? null : _targetTokens;
      })(),
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'sessionId': this.sessionId,
    'inputTokens': this.inputTokens,
    'contextBudget': this.contextBudget,
    'targetTokens': (() {
      final _targetTokens = this.targetTokens;
      return _targetTokens == null ? null : _targetTokens;
    })(),
  });
}

class AgentUiPatch
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible {
  AgentUiPatch({required this.sessionId, required this.contractIds});

  final String sessionId;

  final List<String> contractIds;

  static const ZorphyIntentDescriptor<AgentUiPatch> descriptor =
      _AgentUiPatchDescriptor._();

  static ZorphyBoundaryResult<AgentUiPatch> fromWire(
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
      return BoundaryErr<AgentUiPatch>(
        targetType: 'AgentUiPatch',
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
    if (tag != 'agent_ui_patch') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'agent_ui_patch',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{'sessionId', 'contractIds', 'kind'}.contains(key)) {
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
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    final Object? raw_contractIds = rawMap['contractIds'];
    List<String>? _contractIds;
    final list_contractIds = _boundaryList(
      raw_contractIds,
      '/contractIds',
      violations,
    );
    if (list_contractIds != null) {
      final decoded_contractIds = <String>[];
      for (var i = 0; i < list_contractIds.length; i++) {
        final path_contractIds = '/contractIds' + '[$i]';
        final element_contractIds = _boundaryAs<String>(
          list_contractIds[i],
          path_contractIds,
          violations,
        );
        if (element_contractIds != null) {
          decoded_contractIds.add(element_contractIds);
        }
      }
      _contractIds = decoded_contractIds;
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentUiPatch>(
        targetType: 'AgentUiPatch',
        violations: violations,
      );
    }
    return BoundaryOk<AgentUiPatch>(
      AgentUiPatch(sessionId: _sessionId!, contractIds: _contractIds!),
    );
  }

  String get intentName => r'agent_ui_patch';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'agent_ui_patch',
      'sessionId': this.sessionId,
      'contractIds': this.contractIds,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'sessionId': this.sessionId,
    'contractIds': this.contractIds,
  });
}

class CaptureDomSnapshotIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible {
  CaptureDomSnapshotIntent({
    required this.sessionId,
    required this.contractIds,
    this.reason,
  });

  final String sessionId;

  final List<String> contractIds;

  final String? reason;

  static const ZorphyIntentDescriptor<CaptureDomSnapshotIntent> descriptor =
      _CaptureDomSnapshotIntentDescriptor._();

  static ZorphyBoundaryResult<CaptureDomSnapshotIntent> fromWire(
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
      return BoundaryErr<CaptureDomSnapshotIntent>(
        targetType: 'CaptureDomSnapshotIntent',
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
    if (tag != 'capture_dom_snapshot_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'capture_dom_snapshot_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'sessionId',
          'contractIds',
          'reason',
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
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    final Object? raw_contractIds = rawMap['contractIds'];
    List<String>? _contractIds;
    final list_contractIds = _boundaryList(
      raw_contractIds,
      '/contractIds',
      violations,
    );
    if (list_contractIds != null) {
      final decoded_contractIds = <String>[];
      for (var i = 0; i < list_contractIds.length; i++) {
        final path_contractIds = '/contractIds' + '[$i]';
        final element_contractIds = _boundaryAs<String>(
          list_contractIds[i],
          path_contractIds,
          violations,
        );
        if (element_contractIds != null) {
          decoded_contractIds.add(element_contractIds);
        }
      }
      _contractIds = decoded_contractIds;
    }
    final Object? raw_reason = rawMap['reason'];
    String? _reason;
    if (raw_reason != null) {
      _reason = _boundaryAs<String>(raw_reason, '/reason', violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<CaptureDomSnapshotIntent>(
        targetType: 'CaptureDomSnapshotIntent',
        violations: violations,
      );
    }
    return BoundaryOk<CaptureDomSnapshotIntent>(
      CaptureDomSnapshotIntent(
        sessionId: _sessionId!,
        contractIds: _contractIds!,
        reason: _reason,
      ),
    );
  }

  String get intentName => r'capture_dom_snapshot';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'capture_dom_snapshot_intent',
      'sessionId': this.sessionId,
      'contractIds': this.contractIds,
      'reason': (() {
        final _reason = this.reason;
        return _reason == null ? null : _reason;
      })(),
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'sessionId': this.sessionId,
    'contractIds': this.contractIds,
    'reason': (() {
      final _reason = this.reason;
      return _reason == null ? null : _reason;
    })(),
  });
}

class _AgentContextThresholdDescriptor
    implements ZorphyIntentDescriptor<AgentContextThreshold> {
  const _AgentContextThresholdDescriptor._();

  String get intentName => r'agent_context_threshold';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<AgentContextThreshold> fromWire(
    Map<String, Object?> raw,
  ) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<AgentContextThreshold> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return AgentContextThreshold.fromWire(raw);
  }
}

class _AgentUiPatchDescriptor implements ZorphyIntentDescriptor<AgentUiPatch> {
  const _AgentUiPatchDescriptor._();

  String get intentName => r'agent_ui_patch';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<AgentUiPatch> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<AgentUiPatch> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return AgentUiPatch.fromWire(raw);
  }
}

class _CaptureDomSnapshotIntentDescriptor
    implements ZorphyIntentDescriptor<CaptureDomSnapshotIntent> {
  const _CaptureDomSnapshotIntentDescriptor._();

  String get intentName => r'capture_dom_snapshot';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<CaptureDomSnapshotIntent> fromWire(
    Map<String, Object?> raw,
  ) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<CaptureDomSnapshotIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return CaptureDomSnapshotIntent.fromWire(raw);
  }
}

class AgentContextThresholdMockData {
  AgentContextThresholdMockData._();

  static AgentContextThreshold single({int seed = 0, int depth = 0}) {
    return AgentContextThreshold(
      sessionId: 'sessionid-${seed}',
      inputTokens: seed % 97 + 28,
      contextBudget: seed % 97 + 636,
      targetTokens: seed % 97 + 955,
    );
  }

  static AgentContextThreshold? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentContextThreshold> list({int count = 10}) {
    return List<AgentContextThreshold>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentContextThresholdWireFixtures {
  AgentContextThresholdWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentContextThresholdMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('inputTokens'));
    maps.add(Map<String, Object?>.of(base)..['inputTokens'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('contextBudget'));
    maps.add(Map<String, Object?>.of(base)..['contextBudget'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['targetTokens'] = 'not-an-int');
    return maps;
  }
}

class AgentUiPatchMockData {
  AgentUiPatchMockData._();

  static AgentUiPatch single({int seed = 0, int depth = 0}) {
    return AgentUiPatch(
      sessionId: 'sessionid-${seed}',
      contractIds: ['contractids-${seed}'],
    );
  }

  static AgentUiPatch? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentUiPatch> list({int count = 10}) {
    return List<AgentUiPatch>.generate(count, (index) => single(seed: index));
  }
}

class AgentUiPatchWireFixtures {
  AgentUiPatchWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentUiPatchMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('contractIds'));
    maps.add(Map<String, Object?>.of(base)..['contractIds'] = 'not-a-list');
    return maps;
  }
}

class CaptureDomSnapshotIntentMockData {
  CaptureDomSnapshotIntentMockData._();

  static CaptureDomSnapshotIntent single({int seed = 0, int depth = 0}) {
    return CaptureDomSnapshotIntent(
      sessionId: 'sessionid-${seed}',
      contractIds: ['contractids-${seed}'],
      reason: 'reason-${seed}',
    );
  }

  static CaptureDomSnapshotIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CaptureDomSnapshotIntent> list({int count = 10}) {
    return List<CaptureDomSnapshotIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CaptureDomSnapshotIntentWireFixtures {
  CaptureDomSnapshotIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CaptureDomSnapshotIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('contractIds'));
    maps.add(Map<String, Object?>.of(base)..['contractIds'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..['reason'] = 12345);
    return maps;
  }
}
