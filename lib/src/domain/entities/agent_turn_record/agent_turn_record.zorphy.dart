// dart format width=80
part of 'agent_turn_record.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class AgentTurnRecord
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const AgentTurnRecord.fromTrusted({
    required this.sessionId,
    required this.turnIndex,
    required this.modelId,
    required this.inputTokens,
    required this.outputTokens,
    this.stopReason,
  });

  final String sessionId;

  final int turnIndex;

  final String modelId;

  final int inputTokens;

  final int outputTokens;

  final String? stopReason;

  static const AgentTurnRecordLenses lenses = AgentTurnRecordLenses();

  static const String sessionIdPointer = '/sessionId';

  static const String turnIndexPointer = '/turnIndex';

  static const String modelIdPointer = '/modelId';

  static const String inputTokensPointer = '/inputTokens';

  static const String outputTokensPointer = '/outputTokens';

  static const String stopReasonPointer = '/stopReason';

  AgentTurnRecordCopyWith get copyWith => _AgentTurnRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentTurnRecord &&
        this.sessionId == other.sessionId &&
        this.turnIndex == other.turnIndex &&
        this.modelId == other.modelId &&
        this.inputTokens == other.inputTokens &&
        this.outputTokens == other.outputTokens &&
        this.stopReason == other.stopReason;
  }

  @override
  int get hashCode => Object.hashAll([
    sessionId,
    turnIndex,
    modelId,
    inputTokens,
    outputTokens,
    stopReason,
  ]);

  @override
  String toString() =>
      'AgentTurnRecord(sessionId: ${sessionId}, turnIndex: ${turnIndex}, modelId: ${modelId}, inputTokens: ${inputTokens}, outputTokens: ${outputTokens}, stopReason: ${stopReason})';

  static ZorphyBoundaryResult<AgentTurnRecord> fromWire(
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
      return BoundaryErr<AgentTurnRecord>(
        targetType: 'AgentTurnRecord',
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
          'sessionId',
          'turnIndex',
          'modelId',
          'inputTokens',
          'outputTokens',
          'stopReason',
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
      sessionIdPointer,
      violations,
    );
    final Object? raw_turnIndex = rawMap['turnIndex'];
    final int? _turnIndex = _boundaryAs<int>(
      raw_turnIndex,
      turnIndexPointer,
      violations,
    );
    final Object? raw_modelId = rawMap['modelId'];
    final String? _modelId = _boundaryAs<String>(
      raw_modelId,
      modelIdPointer,
      violations,
    );
    final Object? raw_inputTokens = rawMap['inputTokens'];
    final int? _inputTokens = _boundaryAs<int>(
      raw_inputTokens,
      inputTokensPointer,
      violations,
    );
    final Object? raw_outputTokens = rawMap['outputTokens'];
    final int? _outputTokens = _boundaryAs<int>(
      raw_outputTokens,
      outputTokensPointer,
      violations,
    );
    final Object? raw_stopReason = rawMap['stopReason'];
    String? _stopReason;
    if (raw_stopReason != null) {
      _stopReason = _boundaryAs<String>(
        raw_stopReason,
        stopReasonPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentTurnRecord>(
        targetType: 'AgentTurnRecord',
        violations: violations,
      );
    }
    return BoundaryOk<AgentTurnRecord>(
      AgentTurnRecord.fromTrusted(
        sessionId: _sessionId!,
        turnIndex: _turnIndex!,
        modelId: _modelId!,
        inputTokens: _inputTokens!,
        outputTokens: _outputTokens!,
        stopReason: _stopReason,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentTurnRecord',
      );
    }
    final map = <String, Object?>{};
    map['sessionId'] = this.sessionId;
    map['turnIndex'] = this.turnIndex;
    map['modelId'] = this.modelId;
    map['inputTokens'] = this.inputTokens;
    map['outputTokens'] = this.outputTokens;
    final _stopReason = this.stopReason;
    if (_stopReason != null) {
      map['stopReason'] = _stopReason;
    }
    return map;
  }

  static ZorphyBoundaryResult<AgentTurnRecord> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentTurnRecord.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentTurnRecord].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentTurnRecord, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      sessionIdPointer => ZorphyLens<AgentTurnRecord, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      turnIndexPointer => ZorphyLens<AgentTurnRecord, Object?>(
        path: turnIndexPointer,
        get: (root) => root.turnIndex,
        set: (root, value) => root.copyWith(turnIndex: value as int),
      ),
      modelIdPointer => ZorphyLens<AgentTurnRecord, Object?>(
        path: modelIdPointer,
        get: (root) => root.modelId,
        set: (root, value) => root.copyWith(modelId: value as String),
      ),
      inputTokensPointer => ZorphyLens<AgentTurnRecord, Object?>(
        path: inputTokensPointer,
        get: (root) => root.inputTokens,
        set: (root, value) => root.copyWith(inputTokens: value as int),
      ),
      outputTokensPointer => ZorphyLens<AgentTurnRecord, Object?>(
        path: outputTokensPointer,
        get: (root) => root.outputTokens,
        set: (root, value) => root.copyWith(outputTokens: value as int),
      ),
      stopReasonPointer => ZorphyLens<AgentTurnRecord, Object?>(
        path: stopReasonPointer,
        get: (root) => root.stopReason,
        set: (root, value) => root.copyWith(stopReason: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentTurnRecordCopyWith {
  AgentTurnRecord call({
    String? sessionId,
    int? turnIndex,
    String? modelId,
    int? inputTokens,
    int? outputTokens,
    String? stopReason,
  });
}

final class _AgentTurnRecordCopyWith implements AgentTurnRecordCopyWith {
  const _AgentTurnRecordCopyWith(this._value);

  final AgentTurnRecord _value;

  @override
  AgentTurnRecord call({
    Object? sessionId,
    Object? turnIndex,
    Object? modelId,
    Object? inputTokens,
    Object? outputTokens,
    Object? stopReason = _sentinel,
  }) {
    _value;
    return AgentTurnRecord.fromTrusted(
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
      turnIndex: turnIndex == null ? _value.turnIndex : turnIndex as int,
      modelId: modelId == null ? _value.modelId : modelId as String,
      inputTokens: inputTokens == null
          ? _value.inputTokens
          : inputTokens as int,
      outputTokens: outputTokens == null
          ? _value.outputTokens
          : outputTokens as int,
      stopReason: _zorphyCopyWithIdentical(stopReason, _sentinel)
          ? _value.stopReason
          : stopReason as String?,
    );
  }
}

class AgentTurnRecordMockData {
  AgentTurnRecordMockData._();

  static AgentTurnRecord single({int seed = 0, int depth = 0}) {
    return AgentTurnRecord.fromTrusted(
      sessionId: 'sessionid-${seed}',
      turnIndex: seed % 97 + 781,
      modelId: 'modelid-${seed}',
      inputTokens: seed % 97 + 28,
      outputTokens: seed % 97 + 907,
      stopReason: 'stopreason-${seed}',
    );
  }

  static AgentTurnRecord? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentTurnRecord> list({int count = 10}) {
    return List<AgentTurnRecord>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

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

/// Typed lenses over [AgentTurnRecord] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentTurnRecord.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentTurnRecordLenses {
  const AgentTurnRecordLenses();

  ZorphyLens<AgentTurnRecord, String> get sessionId =>
      const ZorphyLens<AgentTurnRecord, String>(
        path: AgentTurnRecord.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(AgentTurnRecord root) => root.sessionId;

  static AgentTurnRecord _setSessionId(AgentTurnRecord root, String value) =>
      root.copyWith(sessionId: value);

  ZorphyLens<AgentTurnRecord, int> get turnIndex =>
      const ZorphyLens<AgentTurnRecord, int>(
        path: AgentTurnRecord.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static int _getTurnIndex(AgentTurnRecord root) => root.turnIndex;

  static AgentTurnRecord _setTurnIndex(AgentTurnRecord root, int value) =>
      root.copyWith(turnIndex: value);

  ZorphyLens<AgentTurnRecord, String> get modelId =>
      const ZorphyLens<AgentTurnRecord, String>(
        path: AgentTurnRecord.modelIdPointer,
        get: _getModelId,
        set: _setModelId,
      );

  static String _getModelId(AgentTurnRecord root) => root.modelId;

  static AgentTurnRecord _setModelId(AgentTurnRecord root, String value) =>
      root.copyWith(modelId: value);

  ZorphyLens<AgentTurnRecord, int> get inputTokens =>
      const ZorphyLens<AgentTurnRecord, int>(
        path: AgentTurnRecord.inputTokensPointer,
        get: _getInputTokens,
        set: _setInputTokens,
      );

  static int _getInputTokens(AgentTurnRecord root) => root.inputTokens;

  static AgentTurnRecord _setInputTokens(AgentTurnRecord root, int value) =>
      root.copyWith(inputTokens: value);

  ZorphyLens<AgentTurnRecord, int> get outputTokens =>
      const ZorphyLens<AgentTurnRecord, int>(
        path: AgentTurnRecord.outputTokensPointer,
        get: _getOutputTokens,
        set: _setOutputTokens,
      );

  static int _getOutputTokens(AgentTurnRecord root) => root.outputTokens;

  static AgentTurnRecord _setOutputTokens(AgentTurnRecord root, int value) =>
      root.copyWith(outputTokens: value);

  ZorphyLens<AgentTurnRecord, String?> get stopReason =>
      const ZorphyLens<AgentTurnRecord, String?>(
        path: AgentTurnRecord.stopReasonPointer,
        get: _getStopReason,
        set: _setStopReason,
      );

  static String? _getStopReason(AgentTurnRecord root) => root.stopReason;

  static AgentTurnRecord _setStopReason(AgentTurnRecord root, String? value) =>
      root.copyWith(stopReason: value);
}

/// Typed field descriptors over [AgentTurnRecord] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentTurnRecordFields.all`.
abstract final class AgentTurnRecordFields {
  static const ZorphyField<AgentTurnRecord, String> sessionId =
      ZorphyField<AgentTurnRecord, String>(
        name: 'sessionId',
        jsonKey: 'sessionId',
        pointer: AgentTurnRecord.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static const ZorphyField<AgentTurnRecord, int> turnIndex =
      ZorphyField<AgentTurnRecord, int>(
        name: 'turnIndex',
        jsonKey: 'turnIndex',
        pointer: AgentTurnRecord.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static const ZorphyField<AgentTurnRecord, String> modelId =
      ZorphyField<AgentTurnRecord, String>(
        name: 'modelId',
        jsonKey: 'modelId',
        pointer: AgentTurnRecord.modelIdPointer,
        get: _getModelId,
        set: _setModelId,
      );

  static const ZorphyField<AgentTurnRecord, int> inputTokens =
      ZorphyField<AgentTurnRecord, int>(
        name: 'inputTokens',
        jsonKey: 'inputTokens',
        pointer: AgentTurnRecord.inputTokensPointer,
        get: _getInputTokens,
        set: _setInputTokens,
      );

  static const ZorphyField<AgentTurnRecord, int> outputTokens =
      ZorphyField<AgentTurnRecord, int>(
        name: 'outputTokens',
        jsonKey: 'outputTokens',
        pointer: AgentTurnRecord.outputTokensPointer,
        get: _getOutputTokens,
        set: _setOutputTokens,
      );

  static const ZorphyField<AgentTurnRecord, String?> stopReason =
      ZorphyField<AgentTurnRecord, String?>(
        name: 'stopReason',
        jsonKey: 'stopReason',
        pointer: AgentTurnRecord.stopReasonPointer,
        get: _getStopReason,
        set: _setStopReason,
      );

  static final List<ZorphyField<AgentTurnRecord, Object?>> all =
      List.unmodifiable([
        sessionId.asObject,
        turnIndex.asObject,
        modelId.asObject,
        inputTokens.asObject,
        outputTokens.asObject,
        stopReason.asObject,
      ]);

  static String _getSessionId(AgentTurnRecord root) => root.sessionId;

  static AgentTurnRecord _setSessionId(AgentTurnRecord root, String value) =>
      root.copyWith(sessionId: value);

  static int _getTurnIndex(AgentTurnRecord root) => root.turnIndex;

  static AgentTurnRecord _setTurnIndex(AgentTurnRecord root, int value) =>
      root.copyWith(turnIndex: value);

  static String _getModelId(AgentTurnRecord root) => root.modelId;

  static AgentTurnRecord _setModelId(AgentTurnRecord root, String value) =>
      root.copyWith(modelId: value);

  static int _getInputTokens(AgentTurnRecord root) => root.inputTokens;

  static AgentTurnRecord _setInputTokens(AgentTurnRecord root, int value) =>
      root.copyWith(inputTokens: value);

  static int _getOutputTokens(AgentTurnRecord root) => root.outputTokens;

  static AgentTurnRecord _setOutputTokens(AgentTurnRecord root, int value) =>
      root.copyWith(outputTokens: value);

  static String? _getStopReason(AgentTurnRecord root) => root.stopReason;

  static AgentTurnRecord _setStopReason(AgentTurnRecord root, String? value) =>
      root.copyWith(stopReason: value);
}
