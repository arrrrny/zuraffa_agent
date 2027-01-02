// dart format width=80
part of 'agent_turn_record.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

typedef AgentTurnRecordKey = ({String sessionId, int turnIndex});

final class AgentTurnRecord
    implements
        ZorphyEntityBase<AgentTurnRecordKey>,
        ZorphyBoundedWireEncodable {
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

  static const ZorphyCompositeKeyDescriptor<AgentTurnRecord, AgentTurnRecordKey>
  descriptor = _AgentTurnRecordDescriptor._();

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

  Map<String, Object?> get principalKey => <String, Object?>{
    'sessionId': sessionId,
    'turnIndex': turnIndex,
  };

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
    Object? stopReason = _sentinel,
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

final class AgentTurnRecordPatch implements ZorphyPatch<AgentTurnRecord> {
  AgentTurnRecordPatch({
    PatchValue<String> sessionId = const PatchValue.unchanged(),
    PatchValue<int> turnIndex = const PatchValue.unchanged(),
    PatchValue<String> modelId = const PatchValue.unchanged(),
    PatchValue<int> inputTokens = const PatchValue.unchanged(),
    PatchValue<int> outputTokens = const PatchValue.unchanged(),
    PatchValue<String?> stopReason = const PatchValue.unchanged(),
  }) : sessionId = sessionId,
       turnIndex = turnIndex,
       modelId = modelId,
       inputTokens = inputTokens,
       outputTokens = outputTokens,
       stopReason = stopReason;

  final PatchValue<String> sessionId;

  final PatchValue<int> turnIndex;

  final PatchValue<String> modelId;

  final PatchValue<int> inputTokens;

  final PatchValue<int> outputTokens;

  final PatchValue<String?> stopReason;

  AgentTurnRecordPatch withSessionId(String value) {
    return AgentTurnRecordPatch(
      sessionId: PatchValue.set(value),
      turnIndex: this.turnIndex,
      modelId: this.modelId,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      stopReason: this.stopReason,
    );
  }

  AgentTurnRecordPatch withTurnIndex(int value) {
    return AgentTurnRecordPatch(
      sessionId: this.sessionId,
      turnIndex: PatchValue.set(value),
      modelId: this.modelId,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      stopReason: this.stopReason,
    );
  }

  AgentTurnRecordPatch withModelId(String value) {
    return AgentTurnRecordPatch(
      sessionId: this.sessionId,
      turnIndex: this.turnIndex,
      modelId: PatchValue.set(value),
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      stopReason: this.stopReason,
    );
  }

  AgentTurnRecordPatch withInputTokens(int value) {
    return AgentTurnRecordPatch(
      sessionId: this.sessionId,
      turnIndex: this.turnIndex,
      modelId: this.modelId,
      inputTokens: PatchValue.set(value),
      outputTokens: this.outputTokens,
      stopReason: this.stopReason,
    );
  }

  AgentTurnRecordPatch withOutputTokens(int value) {
    return AgentTurnRecordPatch(
      sessionId: this.sessionId,
      turnIndex: this.turnIndex,
      modelId: this.modelId,
      inputTokens: this.inputTokens,
      outputTokens: PatchValue.set(value),
      stopReason: this.stopReason,
    );
  }

  AgentTurnRecordPatch withStopReason(String? value) {
    return AgentTurnRecordPatch(
      sessionId: this.sessionId,
      turnIndex: this.turnIndex,
      modelId: this.modelId,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      stopReason: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return sessionId.isUnchanged &&
        turnIndex.isUnchanged &&
        modelId.isUnchanged &&
        inputTokens.isUnchanged &&
        outputTokens.isUnchanged &&
        stopReason.isUnchanged;
  }

  @override
  bool get isNotEmpty {
    return !isEmpty;
  }

  @override
  Set<String> get changedPaths {
    final paths = <String>{};
    for (final pointer in this.sessionId.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentTurnRecord.sessionIdPointer
            : '${AgentTurnRecord.sessionIdPointer}$pointer',
      );
    }
    for (final pointer in this.turnIndex.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentTurnRecord.turnIndexPointer
            : '${AgentTurnRecord.turnIndexPointer}$pointer',
      );
    }
    for (final pointer in this.modelId.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentTurnRecord.modelIdPointer
            : '${AgentTurnRecord.modelIdPointer}$pointer',
      );
    }
    for (final pointer in this.inputTokens.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentTurnRecord.inputTokensPointer
            : '${AgentTurnRecord.inputTokensPointer}$pointer',
      );
    }
    for (final pointer in this.outputTokens.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentTurnRecord.outputTokensPointer
            : '${AgentTurnRecord.outputTokensPointer}$pointer',
      );
    }
    for (final pointer in this.stopReason.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentTurnRecord.stopReasonPointer
            : '${AgentTurnRecord.stopReasonPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  AgentTurnRecord apply(covariant AgentTurnRecord target) {
    if (isEmpty) return target;
    return target.copyWith(
      sessionId: this.sessionId.isUnchanged
          ? target.sessionId
          : this.sessionId.valueOrNull,
      turnIndex: this.turnIndex.isUnchanged
          ? target.turnIndex
          : this.turnIndex.valueOrNull,
      modelId: this.modelId.isUnchanged
          ? target.modelId
          : this.modelId.valueOrNull,
      inputTokens: this.inputTokens.isUnchanged
          ? target.inputTokens
          : this.inputTokens.valueOrNull,
      outputTokens: this.outputTokens.isUnchanged
          ? target.outputTokens
          : this.outputTokens.valueOrNull,
      stopReason: this.stopReason.isUnchanged
          ? target.stopReason
          : this.stopReason.valueOrNull,
    );
  }

  @override
  AgentTurnRecordPatch compose(ZorphyPatch<AgentTurnRecord> next) {
    if (next.isEmpty) return this;
    if (next is! AgentTurnRecordPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'AgentTurnRecordPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return AgentTurnRecordPatch(
      sessionId: next.sessionId.isUnchanged ? this.sessionId : next.sessionId,
      turnIndex: next.turnIndex.isUnchanged ? this.turnIndex : next.turnIndex,
      modelId: next.modelId.isUnchanged ? this.modelId : next.modelId,
      inputTokens: next.inputTokens.isUnchanged
          ? this.inputTokens
          : next.inputTokens,
      outputTokens: next.outputTokens.isUnchanged
          ? this.outputTokens
          : next.outputTokens,
      stopReason: next.stopReason.isUnchanged
          ? this.stopReason
          : next.stopReason,
    );
  }

  @override
  AgentTurnRecordPatch invert(AgentTurnRecord before) {
    return AgentTurnRecordPatch(
      sessionId: this.sessionId.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.sessionId),
      turnIndex: this.turnIndex.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.turnIndex),
      modelId: this.modelId.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.modelId),
      inputTokens: this.inputTokens.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.inputTokens),
      outputTokens: this.outputTokens.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.outputTokens),
      stopReason: this.stopReason.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.stopReason),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.sessionId.isSet) wire['sessionId'] = this.sessionId.valueOrNull;
    if (this.turnIndex.isSet) wire['turnIndex'] = this.turnIndex.valueOrNull;
    if (this.modelId.isSet) wire['modelId'] = this.modelId.valueOrNull;
    if (this.inputTokens.isSet)
      wire['inputTokens'] = this.inputTokens.valueOrNull;
    if (this.outputTokens.isSet)
      wire['outputTokens'] = this.outputTokens.valueOrNull;
    if (this.stopReason.isSet) wire['stopReason'] = this.stopReason.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'AgentTurnRecord',
      'patchKind': 'AgentTurnRecord',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static AgentTurnRecordPatch diff(
    AgentTurnRecord previous,
    AgentTurnRecord next,
  ) {
    if (identical(previous, next)) return AgentTurnRecordPatch();
    final patch_sessionId = previous.sessionId != next.sessionId
        ? PatchValue<String>.set(next.sessionId)
        : const PatchValue<String>.unchanged();
    final patch_turnIndex = previous.turnIndex != next.turnIndex
        ? PatchValue<int>.set(next.turnIndex)
        : const PatchValue<int>.unchanged();
    final patch_modelId = previous.modelId != next.modelId
        ? PatchValue<String>.set(next.modelId)
        : const PatchValue<String>.unchanged();
    final patch_inputTokens = previous.inputTokens != next.inputTokens
        ? PatchValue<int>.set(next.inputTokens)
        : const PatchValue<int>.unchanged();
    final patch_outputTokens = previous.outputTokens != next.outputTokens
        ? PatchValue<int>.set(next.outputTokens)
        : const PatchValue<int>.unchanged();
    final patch_stopReason = previous.stopReason != next.stopReason
        ? PatchValue<String?>.set(next.stopReason)
        : const PatchValue<String?>.unchanged();
    return AgentTurnRecordPatch(
      sessionId: patch_sessionId,
      turnIndex: patch_turnIndex,
      modelId: patch_modelId,
      inputTokens: patch_inputTokens,
      outputTokens: patch_outputTokens,
      stopReason: patch_stopReason,
    );
  }

  static ZorphyBoundaryResult<AgentTurnRecordPatch> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    final ops = ZorphyPatchWire.opsOf(raw, '', violations);
    final prefix = ZorphyPatchWire.opsPathOf(raw);
    PatchValue<String>? sessionIdValue;
    if (ops != null && ops.containsKey('sessionId')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['sessionId'],
        '$prefix/sessionId',
        violations,
      );
      sessionIdValue = (() {
        final sessionIdDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/sessionId',
          violations,
        );
        return sessionIdDecoded == null
            ? null
            : PatchValue<String>.set(sessionIdDecoded);
      })();
    }
    PatchValue<int>? turnIndexValue;
    if (ops != null && ops.containsKey('turnIndex')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['turnIndex'],
        '$prefix/turnIndex',
        violations,
      );
      turnIndexValue = (() {
        final turnIndexDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/turnIndex',
          violations,
        );
        return turnIndexDecoded == null
            ? null
            : PatchValue<int>.set(turnIndexDecoded);
      })();
    }
    PatchValue<String>? modelIdValue;
    if (ops != null && ops.containsKey('modelId')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['modelId'],
        '$prefix/modelId',
        violations,
      );
      modelIdValue = (() {
        final modelIdDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/modelId',
          violations,
        );
        return modelIdDecoded == null
            ? null
            : PatchValue<String>.set(modelIdDecoded);
      })();
    }
    PatchValue<int>? inputTokensValue;
    if (ops != null && ops.containsKey('inputTokens')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['inputTokens'],
        '$prefix/inputTokens',
        violations,
      );
      inputTokensValue = (() {
        final inputTokensDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/inputTokens',
          violations,
        );
        return inputTokensDecoded == null
            ? null
            : PatchValue<int>.set(inputTokensDecoded);
      })();
    }
    PatchValue<int>? outputTokensValue;
    if (ops != null && ops.containsKey('outputTokens')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['outputTokens'],
        '$prefix/outputTokens',
        violations,
      );
      outputTokensValue = (() {
        final outputTokensDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/outputTokens',
          violations,
        );
        return outputTokensDecoded == null
            ? null
            : PatchValue<int>.set(outputTokensDecoded);
      })();
    }
    PatchValue<String?>? stopReasonValue;
    if (ops != null && ops.containsKey('stopReason')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['stopReason'],
        '$prefix/stopReason',
        violations,
      );
      stopReasonValue = (() {
        if (rawValue == null) return PatchValue<String?>.set(null);
        final stopReasonDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/stopReason',
          violations,
        );
        return stopReasonDecoded == null
            ? null
            : PatchValue<String?>.set(stopReasonDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentTurnRecordPatch>(
        targetType: 'AgentTurnRecordPatch',
        violations: violations,
      );
    }
    return BoundaryOk<AgentTurnRecordPatch>(
      AgentTurnRecordPatch(
        sessionId: sessionIdValue ?? const PatchValue<String>.unchanged(),
        turnIndex: turnIndexValue ?? const PatchValue<int>.unchanged(),
        modelId: modelIdValue ?? const PatchValue<String>.unchanged(),
        inputTokens: inputTokensValue ?? const PatchValue<int>.unchanged(),
        outputTokens: outputTokensValue ?? const PatchValue<int>.unchanged(),
        stopReason: stopReasonValue ?? const PatchValue<String?>.unchanged(),
      ),
    );
  }
}

class AgentTurnRecordMockData {
  AgentTurnRecordMockData._();

  static AgentTurnRecord single({
    int seed = 0,
    int depth = 0,
    AgentTurnRecordKey? key,
  }) {
    return AgentTurnRecord.fromTrusted(
      sessionId: key != null ? key.sessionId : 'sessionid-${seed}',
      turnIndex: key != null ? key.turnIndex : seed % 97 + 781,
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

  static AgentTurnRecordPatch samplePatch() {
    var patch = AgentTurnRecordPatch();
    patch = patch.withSessionId('sessionid-${0}');
    patch = patch.withTurnIndex(0 % 97 + 781);
    patch = patch.withModelId('modelid-${0}');
    patch = patch.withInputTokens(0 % 97 + 28);
    patch = patch.withOutputTokens(0 % 97 + 907);
    patch = patch.withStopReason('stopreason-${0}');
    return patch;
  }
}

class AgentTurnRecordWireFixtures {
  AgentTurnRecordWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentTurnRecordMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base)..['turnIndex'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('modelId'));
    maps.add(Map<String, Object?>.of(base)..['modelId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('inputTokens'));
    maps.add(Map<String, Object?>.of(base)..['inputTokens'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('outputTokens'));
    maps.add(Map<String, Object?>.of(base)..['outputTokens'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['stopReason'] = 12345);
    return maps;
  }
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

  static const AgentTurnRecordKeyField key = AgentTurnRecordKeyField();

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

/// The composite principal-key field of [AgentTurnRecord]
/// (zorphy#997).
final class AgentTurnRecordKeyField {
  const AgentTurnRecordKeyField();

  ZorphyFilter<AgentTurnRecord> equals({
    required String sessionId,
    required int turnIndex,
  }) {
    return ZorphyAnd<AgentTurnRecord>(<ZorphyFilter<AgentTurnRecord>>[
      AgentTurnRecordFields.sessionId.equals(sessionId),
      AgentTurnRecordFields.turnIndex.equals(turnIndex),
    ]);
  }

  ZorphyFilter<AgentTurnRecord> isIn(Iterable<AgentTurnRecordKey> keys) {
    return ZorphyOr<AgentTurnRecord>([
      for (final key in keys)
        equals(sessionId: key.sessionId, turnIndex: key.turnIndex),
    ]);
  }

  ZorphyKeySort<AgentTurnRecord> asc({bool nullsFirst = false}) {
    return ZorphyKeySort<AgentTurnRecord>(
      components: [
        AgentTurnRecordFields.sessionId.asObject,
        AgentTurnRecordFields.turnIndex.asObject,
      ],
      nullsFirst: nullsFirst,
    );
  }

  ZorphyKeySort<AgentTurnRecord> desc({bool nullsFirst = false}) {
    return ZorphyKeySort<AgentTurnRecord>(
      components: [
        AgentTurnRecordFields.sessionId.asObject,
        AgentTurnRecordFields.turnIndex.asObject,
      ],
      descending: true,
      nullsFirst: nullsFirst,
    );
  }
}

/// The reflection-free descriptor for [AgentTurnRecord] (issue #251).
final class _AgentTurnRecordDescriptor
    implements
        ZorphyCompositeKeyDescriptor<AgentTurnRecord, AgentTurnRecordKey>,
        ZorphyPatchWireDecodable<AgentTurnRecord>,
        ZorphyKeyMapDigestible<AgentTurnRecord>,
        ZorphyCompositeKeyDigestible<AgentTurnRecord, AgentTurnRecordKey> {
  const _AgentTurnRecordDescriptor._();

  static final List<ZorphyDescriptorField<AgentTurnRecord, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentTurnRecord, Object?>(
      'sessionId',
      (entity) => entity.sessionId,
      (entity, value) => entity.copyWith(sessionId: value as String),
    )),
    (ZorphyDescriptorField<AgentTurnRecord, Object?>(
      'turnIndex',
      (entity) => entity.turnIndex,
      (entity, value) => entity.copyWith(turnIndex: value as int),
    )),
    (ZorphyDescriptorField<AgentTurnRecord, Object?>(
      'modelId',
      (entity) => entity.modelId,
      (entity, value) => entity.copyWith(modelId: value as String),
    )),
    (ZorphyDescriptorField<AgentTurnRecord, Object?>(
      'inputTokens',
      (entity) => entity.inputTokens,
      (entity, value) => entity.copyWith(inputTokens: value as int),
    )),
    (ZorphyDescriptorField<AgentTurnRecord, Object?>(
      'outputTokens',
      (entity) => entity.outputTokens,
      (entity, value) => entity.copyWith(outputTokens: value as int),
    )),
    (ZorphyDescriptorField<AgentTurnRecord, Object?>(
      'stopReason',
      (entity) => entity.stopReason,
      (entity, value) => entity.copyWith(stopReason: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentTurnRecord.sessionIdPointer,
    AgentTurnRecord.turnIndexPointer,
    AgentTurnRecord.modelIdPointer,
    AgentTurnRecord.inputTokensPointer,
    AgentTurnRecord.outputTokensPointer,
    AgentTurnRecord.stopReasonPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentTurnRecord.sessionIdPointer,
    AgentTurnRecord.turnIndexPointer,
    AgentTurnRecord.modelIdPointer,
    AgentTurnRecord.inputTokensPointer,
    AgentTurnRecord.outputTokensPointer,
    AgentTurnRecord.stopReasonPointer,
  ];

  String get typeName {
    return 'AgentTurnRecord';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<ZorphyDescriptorField<AgentTurnRecord, Object?>> get principalKeyFields {
    return [
      ZorphyDescriptorField<AgentTurnRecord, Object?>(
        'sessionId',
        (entity) => entity.sessionId,
        (entity, value) => entity.copyWith(sessionId: value as String),
      ),
      ZorphyDescriptorField<AgentTurnRecord, Object?>(
        'turnIndex',
        (entity) => entity.turnIndex,
        (entity, value) => entity.copyWith(turnIndex: value as int),
      ),
    ];
  }

  Map<String, Object?> encodeKey(AgentTurnRecord entity) {
    return <String, Object?>{
      'sessionId': entity.sessionId,
      'turnIndex': entity.turnIndex,
    };
  }

  ZorphyBoundaryResult<void> validateKey(AgentTurnRecord entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'AgentTurnRecord',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(AgentTurnRecord entity) {
    return _keySegment('sessionId', entity.sessionId) +
        _keySegment('turnIndex', entity.turnIndex);
  }

  static String _keySegment(String field, Object? value) {
    final text = value == null ? '' : value.toString();
    final tag = value == null ? '~' : '=';
    return '${field.length}:$field^@$tag${text.length}:$text|';
  }

  String keyDigestOf(AgentTurnRecordKey key) {
    return _keySegment('sessionId', key.sessionId) +
        _keySegment('turnIndex', key.turnIndex);
  }

  Object? keyComponent(AgentTurnRecord entity, String field) {
    switch (field) {
      case 'sessionId':
        return entity.sessionId;
      case 'turnIndex':
        return entity.turnIndex;
    }
    return null;
  }

  ZorphyBoundaryResult<AgentTurnRecordKey> decodeKey(Map<String, Object?> key) {
    final violations = <FieldViolation>[];
    final c0 = key['sessionId'];
    if (c0 is! String) {
      violations.add(
        FieldViolation(
          path: AgentTurnRecord.sessionIdPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    final c1 = key['turnIndex'];
    if (c1 is! int) {
      violations.add(
        FieldViolation(
          path: AgentTurnRecord.turnIndexPointer,
          expected: 'int',
          actual: c1 == null ? 'null' : c1.runtimeType.toString(),
          code: c1 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'AgentTurnRecord',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk((sessionId: c0 as String, turnIndex: c1 as int));
  }

  List<ZorphyDescriptorField<AgentTurnRecord, Object?>> get fields {
    return [
      ZorphyDescriptorField<AgentTurnRecord, Object?>(
        'sessionId',
        (entity) => entity.sessionId,
        (entity, value) => entity.copyWith(sessionId: value as String),
      ),
      ZorphyDescriptorField<AgentTurnRecord, Object?>(
        'turnIndex',
        (entity) => entity.turnIndex,
        (entity, value) => entity.copyWith(turnIndex: value as int),
      ),
      ZorphyDescriptorField<AgentTurnRecord, Object?>(
        'modelId',
        (entity) => entity.modelId,
        (entity, value) => entity.copyWith(modelId: value as String),
      ),
      ZorphyDescriptorField<AgentTurnRecord, Object?>(
        'inputTokens',
        (entity) => entity.inputTokens,
        (entity, value) => entity.copyWith(inputTokens: value as int),
      ),
      ZorphyDescriptorField<AgentTurnRecord, Object?>(
        'outputTokens',
        (entity) => entity.outputTokens,
        (entity, value) => entity.copyWith(outputTokens: value as int),
      ),
      ZorphyDescriptorField<AgentTurnRecord, Object?>(
        'stopReason',
        (entity) => entity.stopReason,
        (entity, value) => entity.copyWith(stopReason: value as String?),
      ),
    ];
  }

  List<ZorphyIndex<AgentTurnRecord>> get indexes {
    return const <ZorphyIndex<AgentTurnRecord>>[];
  }

  ZorphyPatch<AgentTurnRecord> diff(
    AgentTurnRecord previous,
    AgentTurnRecord next,
  ) {
    return AgentTurnRecordPatch.diff(previous, next);
  }

  AgentTurnRecord applyPatch(
    AgentTurnRecord entity,
    ZorphyPatch<AgentTurnRecord> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(AgentTurnRecord entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentTurnRecord> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentTurnRecord.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<AgentTurnRecord>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return AgentTurnRecordPatch.fromWire(raw)
        .fold<ZorphyBoundaryResult<ZorphyPatch<AgentTurnRecord>>>(
          (value) => BoundaryOk<ZorphyPatch<AgentTurnRecord>>(value),
          (error) => BoundaryErr<ZorphyPatch<AgentTurnRecord>>(
            targetType: error.targetType,
            violations: error.violations,
          ),
        );
  }

  ZorphyBoundaryResult<String> keyDigestFromMap(Map<String, Object?> key) {
    final decoded = decodeKey(key);
    return decoded.fold<ZorphyBoundaryResult<String>>(
      (value) => BoundaryOk<String>(
        _keySegment('sessionId', value.sessionId) +
            _keySegment('turnIndex', value.turnIndex),
      ),
      (error) => BoundaryErr<String>(
        targetType: error.targetType,
        violations: error.violations,
      ),
    );
  }

  ZorphyDescriptorField<AgentTurnRecord, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  Set<String> conflictingPaths(
    ZorphyPatch<AgentTurnRecord> a,
    ZorphyPatch<AgentTurnRecord> b,
  ) {
    return a.conflictingPaths(b);
  }

  ZorphyPatch<AgentTurnRecord> composePatches(
    ZorphyPatch<AgentTurnRecord> base,
    ZorphyPatch<AgentTurnRecord> next,
  ) {
    return base.compose(next);
  }

  static ZorphyDescriptorField<AgentTurnRecord, Object?>? _descriptorByPointer(
    String pointer,
  ) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}
