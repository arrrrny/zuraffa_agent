// dart format width=80
part of 'agent_reaction_intent.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

String _boundaryDescribe(Object? value) {
  if (value == null) {
    return 'null';
  }
  final text = value.toString();
  final clipped = text.length > 60 ? '${text.substring(0, 60)}…' : text;
  return '${value.runtimeType} ("$clipped")';
}

T? _boundaryAs<T>(Object? value, String path, List<FieldViolation> violations) {
  if (value is T) {
    return value;
  }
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
  if (value is List<Object?>) {
    return value;
  }
  if (value is List) {
    return List<Object?>.of(value);
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'List<Object?>',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [AgentContextThreshold] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentContextThreshold.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentContextThresholdLenses {
  const AgentContextThresholdLenses();

  ZorphyLens<AgentContextThreshold, String> get sessionId =>
      const ZorphyLens<AgentContextThreshold, String>(
        path: AgentContextThreshold.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(AgentContextThreshold root) => root.sessionId;

  static AgentContextThreshold _setSessionId(
    AgentContextThreshold root,
    String value,
  ) => root.copyWith(sessionId: value);

  ZorphyLens<AgentContextThreshold, int> get inputTokens =>
      const ZorphyLens<AgentContextThreshold, int>(
        path: AgentContextThreshold.inputTokensPointer,
        get: _getInputTokens,
        set: _setInputTokens,
      );

  static int _getInputTokens(AgentContextThreshold root) => root.inputTokens;

  static AgentContextThreshold _setInputTokens(
    AgentContextThreshold root,
    int value,
  ) => root.copyWith(inputTokens: value);

  ZorphyLens<AgentContextThreshold, int> get contextBudget =>
      const ZorphyLens<AgentContextThreshold, int>(
        path: AgentContextThreshold.contextBudgetPointer,
        get: _getContextBudget,
        set: _setContextBudget,
      );

  static int _getContextBudget(AgentContextThreshold root) =>
      root.contextBudget;

  static AgentContextThreshold _setContextBudget(
    AgentContextThreshold root,
    int value,
  ) => root.copyWith(contextBudget: value);

  ZorphyLens<AgentContextThreshold, int?> get targetTokens =>
      const ZorphyLens<AgentContextThreshold, int?>(
        path: AgentContextThreshold.targetTokensPointer,
        get: _getTargetTokens,
        set: _setTargetTokens,
      );

  static int? _getTargetTokens(AgentContextThreshold root) => root.targetTokens;

  static AgentContextThreshold _setTargetTokens(
    AgentContextThreshold root,
    int? value,
  ) => root.copyWith(targetTokens: value);
}

/// Typed lenses over [AgentUiPatch] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentUiPatch.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentUiPatchLenses {
  const AgentUiPatchLenses();

  ZorphyLens<AgentUiPatch, String> get sessionId =>
      const ZorphyLens<AgentUiPatch, String>(
        path: AgentUiPatch.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(AgentUiPatch root) => root.sessionId;

  static AgentUiPatch _setSessionId(AgentUiPatch root, String value) =>
      root.copyWith(sessionId: value);

  ZorphyLens<AgentUiPatch, List<String>> get contractIds =>
      const ZorphyLens<AgentUiPatch, List<String>>(
        path: AgentUiPatch.contractIdsPointer,
        get: _getContractIds,
        set: _setContractIds,
      );

  static List<String> _getContractIds(AgentUiPatch root) => root.contractIds;

  static AgentUiPatch _setContractIds(AgentUiPatch root, List<String> value) =>
      root.copyWith(contractIds: value);
}

/// Typed lenses over [CaptureDomSnapshotIntent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `CaptureDomSnapshotIntent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class CaptureDomSnapshotIntentLenses {
  const CaptureDomSnapshotIntentLenses();

  ZorphyLens<CaptureDomSnapshotIntent, String> get sessionId =>
      const ZorphyLens<CaptureDomSnapshotIntent, String>(
        path: CaptureDomSnapshotIntent.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(CaptureDomSnapshotIntent root) => root.sessionId;

  static CaptureDomSnapshotIntent _setSessionId(
    CaptureDomSnapshotIntent root,
    String value,
  ) => root.copyWith(sessionId: value);

  ZorphyLens<CaptureDomSnapshotIntent, List<String>> get contractIds =>
      const ZorphyLens<CaptureDomSnapshotIntent, List<String>>(
        path: CaptureDomSnapshotIntent.contractIdsPointer,
        get: _getContractIds,
        set: _setContractIds,
      );

  static List<String> _getContractIds(CaptureDomSnapshotIntent root) =>
      root.contractIds;

  static CaptureDomSnapshotIntent _setContractIds(
    CaptureDomSnapshotIntent root,
    List<String> value,
  ) => root.copyWith(contractIds: value);

  ZorphyLens<CaptureDomSnapshotIntent, String?> get reason =>
      const ZorphyLens<CaptureDomSnapshotIntent, String?>(
        path: CaptureDomSnapshotIntent.reasonPointer,
        get: _getReason,
        set: _setReason,
      );

  static String? _getReason(CaptureDomSnapshotIntent root) => root.reason;

  static CaptureDomSnapshotIntent _setReason(
    CaptureDomSnapshotIntent root,
    String? value,
  ) => root.copyWith(reason: value);
}

final class AgentContextThreshold
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        ZfaReplayDeclaringIntent {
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

  static const AgentContextThresholdLenses lenses =
      AgentContextThresholdLenses();

  static const String sessionIdPointer = '/sessionId';

  static const String inputTokensPointer = '/inputTokens';

  static const String contextBudgetPointer = '/contextBudget';

  static const String targetTokensPointer = '/targetTokens';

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

  AgentContextThresholdCopyWith get copyWith =>
      _AgentContextThresholdCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is AgentContextThreshold &&
        this.sessionId == other.sessionId &&
        this.inputTokens == other.inputTokens &&
        this.contextBudget == other.contextBudget &&
        this.targetTokens == other.targetTokens;
  }

  @override
  int get hashCode =>
      Object.hashAll([sessionId, inputTokens, contextBudget, targetTokens]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentContextThreshold].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentContextThreshold, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      sessionIdPointer => ZorphyLens<AgentContextThreshold, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      inputTokensPointer => ZorphyLens<AgentContextThreshold, Object?>(
        path: inputTokensPointer,
        get: (root) => root.inputTokens,
        set: (root, value) => root.copyWith(inputTokens: value as int),
      ),
      contextBudgetPointer => ZorphyLens<AgentContextThreshold, Object?>(
        path: contextBudgetPointer,
        get: (root) => root.contextBudget,
        set: (root, value) => root.copyWith(contextBudget: value as int),
      ),
      targetTokensPointer => ZorphyLens<AgentContextThreshold, Object?>(
        path: targetTokensPointer,
        get: (root) => root.targetTokens,
        set: (root, value) => root.copyWith(targetTokens: value as int?),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentContextThresholdCopyWith {
  AgentContextThreshold call({
    String? sessionId,
    int? inputTokens,
    int? contextBudget,
    Object? targetTokens = _sentinel,
  });
}

final class _AgentContextThresholdCopyWith
    implements AgentContextThresholdCopyWith {
  const _AgentContextThresholdCopyWith(this._value);

  final AgentContextThreshold _value;

  @override
  AgentContextThreshold call({
    Object? sessionId,
    Object? inputTokens,
    Object? contextBudget,
    Object? targetTokens = _sentinel,
  }) {
    _value;
    return AgentContextThreshold(
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
      inputTokens: inputTokens == null
          ? _value.inputTokens
          : inputTokens as int,
      contextBudget: contextBudget == null
          ? _value.contextBudget
          : contextBudget as int,
      targetTokens: _zorphyCopyWithIdentical(targetTokens, _sentinel)
          ? _value.targetTokens
          : targetTokens as int?,
    );
  }
}

final class AgentUiPatch
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        ZfaReplayDeclaringIntent {
  AgentUiPatch({required this.sessionId, required List<String> contractIds})
    : contractIds = List<String>.unmodifiable(contractIds);

  final String sessionId;

  final List<String> contractIds;

  static const ZorphyIntentDescriptor<AgentUiPatch> descriptor =
      _AgentUiPatchDescriptor._();

  static const AgentUiPatchLenses lenses = AgentUiPatchLenses();

  static const String sessionIdPointer = '/sessionId';

  static const String contractIdsPointer = '/contractIds';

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

  AgentUiPatchCopyWith get copyWith => _AgentUiPatchCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is AgentUiPatch &&
        this.sessionId == other.sessionId &&
        ZorphyCollections.equals(this.contractIds, other.contractIds);
  }

  @override
  int get hashCode =>
      Object.hashAll([sessionId, ZorphyCollections.hash(contractIds)]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentUiPatch].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentUiPatch, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      sessionIdPointer => ZorphyLens<AgentUiPatch, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      contractIdsPointer => ZorphyLens<AgentUiPatch, Object?>(
        path: contractIdsPointer,
        get: (root) => root.contractIds,
        set: (root, value) => root.copyWith(contractIds: value as List<String>),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentUiPatchCopyWith {
  AgentUiPatch call({String? sessionId, List<String>? contractIds});
}

final class _AgentUiPatchCopyWith implements AgentUiPatchCopyWith {
  const _AgentUiPatchCopyWith(this._value);

  final AgentUiPatch _value;

  @override
  AgentUiPatch call({Object? sessionId, Object? contractIds}) {
    _value;
    return AgentUiPatch(
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
      contractIds: contractIds == null
          ? _value.contractIds
          : contractIds as List<String>,
    );
  }
}

final class CaptureDomSnapshotIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        ZfaReplayDeclaringIntent {
  CaptureDomSnapshotIntent({
    required this.sessionId,
    required List<String> contractIds,
    this.reason,
  }) : contractIds = List<String>.unmodifiable(contractIds);

  final String sessionId;

  final List<String> contractIds;

  final String? reason;

  static const ZorphyIntentDescriptor<CaptureDomSnapshotIntent> descriptor =
      _CaptureDomSnapshotIntentDescriptor._();

  static const CaptureDomSnapshotIntentLenses lenses =
      CaptureDomSnapshotIntentLenses();

  static const String sessionIdPointer = '/sessionId';

  static const String contractIdsPointer = '/contractIds';

  static const String reasonPointer = '/reason';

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

  CaptureDomSnapshotIntentCopyWith get copyWith =>
      _CaptureDomSnapshotIntentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is CaptureDomSnapshotIntent &&
        this.sessionId == other.sessionId &&
        ZorphyCollections.equals(this.contractIds, other.contractIds) &&
        this.reason == other.reason;
  }

  @override
  int get hashCode =>
      Object.hashAll([sessionId, ZorphyCollections.hash(contractIds), reason]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [CaptureDomSnapshotIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<CaptureDomSnapshotIntent, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      sessionIdPointer => ZorphyLens<CaptureDomSnapshotIntent, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      contractIdsPointer => ZorphyLens<CaptureDomSnapshotIntent, Object?>(
        path: contractIdsPointer,
        get: (root) => root.contractIds,
        set: (root, value) => root.copyWith(contractIds: value as List<String>),
      ),
      reasonPointer => ZorphyLens<CaptureDomSnapshotIntent, Object?>(
        path: reasonPointer,
        get: (root) => root.reason,
        set: (root, value) => root.copyWith(reason: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class CaptureDomSnapshotIntentCopyWith {
  CaptureDomSnapshotIntent call({
    String? sessionId,
    List<String>? contractIds,
    Object? reason = _sentinel,
  });
}

final class _CaptureDomSnapshotIntentCopyWith
    implements CaptureDomSnapshotIntentCopyWith {
  const _CaptureDomSnapshotIntentCopyWith(this._value);

  final CaptureDomSnapshotIntent _value;

  @override
  CaptureDomSnapshotIntent call({
    Object? sessionId,
    Object? contractIds,
    Object? reason = _sentinel,
  }) {
    _value;
    return CaptureDomSnapshotIntent(
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
      contractIds: contractIds == null
          ? _value.contractIds
          : contractIds as List<String>,
      reason: _zorphyCopyWithIdentical(reason, _sentinel)
          ? _value.reason
          : reason as String?,
    );
  }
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

bool _zorphyIntentIdentical(Object? a, Object? b) {
  return identical(a, b);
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

final class AgentContextThresholdWireCodecs {
  AgentContextThresholdWireCodecs._();

  static final ZorphyWireCodecTable<AgentContextThreshold> table =
      ZorphyWireCodecTable<AgentContextThreshold>(
        <ZorphyWireCodecEntry<AgentContextThreshold>>[
          ZorphyWireCodecEntry<AgentContextThreshold>(
            typeName: 'agent_context_threshold',
            matches: (Object? value) => value is AgentContextThreshold,
            encode: (AgentContextThreshold value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                AgentContextThreshold.fromWire(wire).valueOrNull,
            decodeResult:
                (
                  Map<String, Object?> wire, {
                  ZorphyWireMode? mode,
                  int? maxDepth,
                }) => AgentContextThreshold.fromWire(
                  wire,
                  mode: mode ?? ZorphyWireMode.tolerant,
                  maxDepth: maxDepth ?? 64,
                ),
          ),
        ],
      );
}

final class AgentUiPatchWireCodecs {
  AgentUiPatchWireCodecs._();

  static final ZorphyWireCodecTable<AgentUiPatch> table =
      ZorphyWireCodecTable<AgentUiPatch>(<ZorphyWireCodecEntry<AgentUiPatch>>[
        ZorphyWireCodecEntry<AgentUiPatch>(
          typeName: 'agent_ui_patch',
          matches: (Object? value) => value is AgentUiPatch,
          encode: (AgentUiPatch value) => value.toWire(),
          decode: (Map<String, Object?> wire) =>
              AgentUiPatch.fromWire(wire).valueOrNull,
          decodeResult:
              (
                Map<String, Object?> wire, {
                ZorphyWireMode? mode,
                int? maxDepth,
              }) => AgentUiPatch.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
        ),
      ]);
}

final class CaptureDomSnapshotIntentWireCodecs {
  CaptureDomSnapshotIntentWireCodecs._();

  static final ZorphyWireCodecTable<CaptureDomSnapshotIntent> table =
      ZorphyWireCodecTable<CaptureDomSnapshotIntent>(
        <ZorphyWireCodecEntry<CaptureDomSnapshotIntent>>[
          ZorphyWireCodecEntry<CaptureDomSnapshotIntent>(
            typeName: 'capture_dom_snapshot_intent',
            matches: (Object? value) => value is CaptureDomSnapshotIntent,
            encode: (CaptureDomSnapshotIntent value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                CaptureDomSnapshotIntent.fromWire(wire).valueOrNull,
            decodeResult:
                (
                  Map<String, Object?> wire, {
                  ZorphyWireMode? mode,
                  int? maxDepth,
                }) => CaptureDomSnapshotIntent.fromWire(
                  wire,
                  mode: mode ?? ZorphyWireMode.tolerant,
                  maxDepth: maxDepth ?? 64,
                ),
          ),
        ],
      );
}
