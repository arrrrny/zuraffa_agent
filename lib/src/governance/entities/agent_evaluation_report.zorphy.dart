// dart format width=80
part of 'agent_evaluation_report.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class AgentEvaluationReport
    implements ZorphyEntityBase<String>, ZorphyBoundedWireEncodable {
  const AgentEvaluationReport.fromTrusted({
    required this.id,
    required this.at,
    required this.suite,
    required this.caseName,
    required this.outcome,
    this.redactedTranscript,
  });

  final String id;

  final DateTime at;

  final String suite;

  final String caseName;

  final String outcome;

  final String? redactedTranscript;

  static const AgentEvaluationReportLenses lenses =
      AgentEvaluationReportLenses();

  static const ZorphySingleKeyDescriptor<AgentEvaluationReport> descriptor =
      _AgentEvaluationReportDescriptor._();

  static const String idPointer = '/id';

  static const String atPointer = '/at';

  static const String suitePointer = '/suite';

  static const String caseNamePointer = '/caseName';

  static const String outcomePointer = '/outcome';

  static const String redactedTranscriptPointer = '/redactedTranscript';

  AgentEvaluationReportCopyWith get copyWith =>
      _AgentEvaluationReportCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentEvaluationReport &&
        this.id == other.id &&
        this.at == other.at &&
        this.suite == other.suite &&
        this.caseName == other.caseName &&
        this.outcome == other.outcome &&
        this.redactedTranscript == other.redactedTranscript;
  }

  @override
  int get hashCode =>
      Object.hashAll([id, at, suite, caseName, outcome, redactedTranscript]);

  @override
  String toString() =>
      'AgentEvaluationReport(id: ${id}, at: ${at}, suite: ${suite}, caseName: ${caseName}, outcome: ${outcome}, redactedTranscript: ${redactedTranscript})';

  String get principalKey => id;

  static ZorphyBoundaryResult<AgentEvaluationReport> fromWire(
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
      return BoundaryErr<AgentEvaluationReport>(
        targetType: 'AgentEvaluationReport',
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
          'id',
          'at',
          'suite',
          'caseName',
          'outcome',
          'redactedTranscript',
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
    final Object? raw_id = rawMap['id'];
    final String? _id = _boundaryAs<String>(raw_id, idPointer, violations);
    final Object? raw_at = rawMap['at'];
    final DateTime? _at = _boundaryDateTime(raw_at, atPointer, violations);
    final Object? raw_suite = rawMap['suite'];
    final String? _suite = _boundaryAs<String>(
      raw_suite,
      suitePointer,
      violations,
    );
    final Object? raw_caseName = rawMap['caseName'];
    final String? _caseName = _boundaryAs<String>(
      raw_caseName,
      caseNamePointer,
      violations,
    );
    final Object? raw_outcome = rawMap['outcome'];
    final String? _outcome = _boundaryAs<String>(
      raw_outcome,
      outcomePointer,
      violations,
    );
    final Object? raw_redactedTranscript = rawMap['redactedTranscript'];
    String? _redactedTranscript;
    if (raw_redactedTranscript != null) {
      _redactedTranscript = _boundaryAs<String>(
        raw_redactedTranscript,
        redactedTranscriptPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentEvaluationReport>(
        targetType: 'AgentEvaluationReport',
        violations: violations,
      );
    }
    return BoundaryOk<AgentEvaluationReport>(
      AgentEvaluationReport.fromTrusted(
        id: _id!,
        at: _at!,
        suite: _suite!,
        caseName: _caseName!,
        outcome: _outcome!,
        redactedTranscript: _redactedTranscript,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentEvaluationReport',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['at'] = this.at.toIso8601String();
    map['suite'] = this.suite;
    map['caseName'] = this.caseName;
    map['outcome'] = this.outcome;
    final _redactedTranscript = this.redactedTranscript;
    if (_redactedTranscript != null) {
      map['redactedTranscript'] = _redactedTranscript;
    }
    return map;
  }

  static ZorphyBoundaryResult<AgentEvaluationReport> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentEvaluationReport.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentEvaluationReport].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentEvaluationReport, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      idPointer => ZorphyLens<AgentEvaluationReport, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      atPointer => ZorphyLens<AgentEvaluationReport, Object?>(
        path: atPointer,
        get: (root) => root.at,
        set: (root, value) => root.copyWith(at: value as DateTime),
      ),
      suitePointer => ZorphyLens<AgentEvaluationReport, Object?>(
        path: suitePointer,
        get: (root) => root.suite,
        set: (root, value) => root.copyWith(suite: value as String),
      ),
      caseNamePointer => ZorphyLens<AgentEvaluationReport, Object?>(
        path: caseNamePointer,
        get: (root) => root.caseName,
        set: (root, value) => root.copyWith(caseName: value as String),
      ),
      outcomePointer => ZorphyLens<AgentEvaluationReport, Object?>(
        path: outcomePointer,
        get: (root) => root.outcome,
        set: (root, value) => root.copyWith(outcome: value as String),
      ),
      redactedTranscriptPointer => ZorphyLens<AgentEvaluationReport, Object?>(
        path: redactedTranscriptPointer,
        get: (root) => root.redactedTranscript,
        set: (root, value) =>
            root.copyWith(redactedTranscript: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentEvaluationReportCopyWith {
  AgentEvaluationReport call({
    String? id,
    DateTime? at,
    String? suite,
    String? caseName,
    String? outcome,
    Object? redactedTranscript = _sentinel,
  });
}

final class _AgentEvaluationReportCopyWith
    implements AgentEvaluationReportCopyWith {
  const _AgentEvaluationReportCopyWith(this._value);

  final AgentEvaluationReport _value;

  @override
  AgentEvaluationReport call({
    Object? id,
    Object? at,
    Object? suite,
    Object? caseName,
    Object? outcome,
    Object? redactedTranscript = _sentinel,
  }) {
    _value;
    return AgentEvaluationReport.fromTrusted(
      id: id == null ? _value.id : id as String,
      at: at == null ? _value.at : at as DateTime,
      suite: suite == null ? _value.suite : suite as String,
      caseName: caseName == null ? _value.caseName : caseName as String,
      outcome: outcome == null ? _value.outcome : outcome as String,
      redactedTranscript:
          _zorphyCopyWithIdentical(redactedTranscript, _sentinel)
          ? _value.redactedTranscript
          : redactedTranscript as String?,
    );
  }
}

final class AgentEvaluationReportPatch
    implements ZorphyPatch<AgentEvaluationReport> {
  AgentEvaluationReportPatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<DateTime> at = const PatchValue.unchanged(),
    PatchValue<String> suite = const PatchValue.unchanged(),
    PatchValue<String> caseName = const PatchValue.unchanged(),
    PatchValue<String> outcome = const PatchValue.unchanged(),
    PatchValue<String?> redactedTranscript = const PatchValue.unchanged(),
  }) : id = id,
       at = at,
       suite = suite,
       caseName = caseName,
       outcome = outcome,
       redactedTranscript = redactedTranscript;

  final PatchValue<String> id;

  final PatchValue<DateTime> at;

  final PatchValue<String> suite;

  final PatchValue<String> caseName;

  final PatchValue<String> outcome;

  final PatchValue<String?> redactedTranscript;

  AgentEvaluationReportPatch withId(String value) {
    return AgentEvaluationReportPatch(
      id: PatchValue.set(value),
      at: this.at,
      suite: this.suite,
      caseName: this.caseName,
      outcome: this.outcome,
      redactedTranscript: this.redactedTranscript,
    );
  }

  AgentEvaluationReportPatch withAt(DateTime value) {
    return AgentEvaluationReportPatch(
      id: this.id,
      at: PatchValue.set(value),
      suite: this.suite,
      caseName: this.caseName,
      outcome: this.outcome,
      redactedTranscript: this.redactedTranscript,
    );
  }

  AgentEvaluationReportPatch withSuite(String value) {
    return AgentEvaluationReportPatch(
      id: this.id,
      at: this.at,
      suite: PatchValue.set(value),
      caseName: this.caseName,
      outcome: this.outcome,
      redactedTranscript: this.redactedTranscript,
    );
  }

  AgentEvaluationReportPatch withCaseName(String value) {
    return AgentEvaluationReportPatch(
      id: this.id,
      at: this.at,
      suite: this.suite,
      caseName: PatchValue.set(value),
      outcome: this.outcome,
      redactedTranscript: this.redactedTranscript,
    );
  }

  AgentEvaluationReportPatch withOutcome(String value) {
    return AgentEvaluationReportPatch(
      id: this.id,
      at: this.at,
      suite: this.suite,
      caseName: this.caseName,
      outcome: PatchValue.set(value),
      redactedTranscript: this.redactedTranscript,
    );
  }

  AgentEvaluationReportPatch withRedactedTranscript(String? value) {
    return AgentEvaluationReportPatch(
      id: this.id,
      at: this.at,
      suite: this.suite,
      caseName: this.caseName,
      outcome: this.outcome,
      redactedTranscript: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged &&
        at.isUnchanged &&
        suite.isUnchanged &&
        caseName.isUnchanged &&
        outcome.isUnchanged &&
        redactedTranscript.isUnchanged;
  }

  @override
  bool get isNotEmpty {
    return !isEmpty;
  }

  @override
  Set<String> get changedPaths {
    final paths = <String>{};
    for (final pointer in this.id.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentEvaluationReport.idPointer
            : '${AgentEvaluationReport.idPointer}$pointer',
      );
    }
    for (final pointer in this.at.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentEvaluationReport.atPointer
            : '${AgentEvaluationReport.atPointer}$pointer',
      );
    }
    for (final pointer in this.suite.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentEvaluationReport.suitePointer
            : '${AgentEvaluationReport.suitePointer}$pointer',
      );
    }
    for (final pointer in this.caseName.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentEvaluationReport.caseNamePointer
            : '${AgentEvaluationReport.caseNamePointer}$pointer',
      );
    }
    for (final pointer in this.outcome.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentEvaluationReport.outcomePointer
            : '${AgentEvaluationReport.outcomePointer}$pointer',
      );
    }
    for (final pointer in this.redactedTranscript.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentEvaluationReport.redactedTranscriptPointer
            : '${AgentEvaluationReport.redactedTranscriptPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  AgentEvaluationReport apply(covariant AgentEvaluationReport target) {
    if (isEmpty) return target;
    return target.copyWith(
      id: this.id.isUnchanged ? target.id : this.id.valueOrNull,
      at: this.at.isUnchanged ? target.at : this.at.valueOrNull,
      suite: this.suite.isUnchanged ? target.suite : this.suite.valueOrNull,
      caseName: this.caseName.isUnchanged
          ? target.caseName
          : this.caseName.valueOrNull,
      outcome: this.outcome.isUnchanged
          ? target.outcome
          : this.outcome.valueOrNull,
      redactedTranscript: this.redactedTranscript.isUnchanged
          ? target.redactedTranscript
          : this.redactedTranscript.valueOrNull,
    );
  }

  @override
  AgentEvaluationReportPatch compose(ZorphyPatch<AgentEvaluationReport> next) {
    if (next.isEmpty) return this;
    if (next is! AgentEvaluationReportPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'AgentEvaluationReportPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return AgentEvaluationReportPatch(
      id: next.id.isUnchanged ? this.id : next.id,
      at: next.at.isUnchanged ? this.at : next.at,
      suite: next.suite.isUnchanged ? this.suite : next.suite,
      caseName: next.caseName.isUnchanged ? this.caseName : next.caseName,
      outcome: next.outcome.isUnchanged ? this.outcome : next.outcome,
      redactedTranscript: next.redactedTranscript.isUnchanged
          ? this.redactedTranscript
          : next.redactedTranscript,
    );
  }

  @override
  AgentEvaluationReportPatch invert(AgentEvaluationReport before) {
    return AgentEvaluationReportPatch(
      id: this.id.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.id),
      at: this.at.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.at),
      suite: this.suite.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.suite),
      caseName: this.caseName.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.caseName),
      outcome: this.outcome.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.outcome),
      redactedTranscript: this.redactedTranscript.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.redactedTranscript),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.id.isSet) wire['id'] = this.id.valueOrNull;
    if (this.at.isSet) wire['at'] = this.at.valueOrNull?.toIso8601String();
    if (this.suite.isSet) wire['suite'] = this.suite.valueOrNull;
    if (this.caseName.isSet) wire['caseName'] = this.caseName.valueOrNull;
    if (this.outcome.isSet) wire['outcome'] = this.outcome.valueOrNull;
    if (this.redactedTranscript.isSet)
      wire['redactedTranscript'] = this.redactedTranscript.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'AgentEvaluationReport',
      'patchKind': 'AgentEvaluationReport',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static AgentEvaluationReportPatch diff(
    AgentEvaluationReport previous,
    AgentEvaluationReport next,
  ) {
    if (identical(previous, next)) return AgentEvaluationReportPatch();
    final patch_id = previous.id != next.id
        ? PatchValue<String>.set(next.id)
        : const PatchValue<String>.unchanged();
    final patch_at = previous.at != next.at
        ? PatchValue<DateTime>.set(next.at)
        : const PatchValue<DateTime>.unchanged();
    final patch_suite = previous.suite != next.suite
        ? PatchValue<String>.set(next.suite)
        : const PatchValue<String>.unchanged();
    final patch_caseName = previous.caseName != next.caseName
        ? PatchValue<String>.set(next.caseName)
        : const PatchValue<String>.unchanged();
    final patch_outcome = previous.outcome != next.outcome
        ? PatchValue<String>.set(next.outcome)
        : const PatchValue<String>.unchanged();
    final patch_redactedTranscript =
        previous.redactedTranscript != next.redactedTranscript
        ? PatchValue<String?>.set(next.redactedTranscript)
        : const PatchValue<String?>.unchanged();
    return AgentEvaluationReportPatch(
      id: patch_id,
      at: patch_at,
      suite: patch_suite,
      caseName: patch_caseName,
      outcome: patch_outcome,
      redactedTranscript: patch_redactedTranscript,
    );
  }

  static ZorphyBoundaryResult<AgentEvaluationReportPatch> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    final ops = ZorphyPatchWire.opsOf(raw, '', violations);
    final prefix = ZorphyPatchWire.opsPathOf(raw);
    PatchValue<String>? idValue;
    if (ops != null && ops.containsKey('id')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['id'],
        '$prefix/id',
        violations,
      );
      idValue = (() {
        final idDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/id',
          violations,
        );
        return idDecoded == null ? null : PatchValue<String>.set(idDecoded);
      })();
    }
    PatchValue<DateTime>? atValue;
    if (ops != null && ops.containsKey('at')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['at'],
        '$prefix/at',
        violations,
      );
      atValue = (() {
        final atDecoded = ZorphyPatchWire.asDateTime(
          rawValue,
          '$prefix/at',
          violations,
        );
        return atDecoded == null ? null : PatchValue<DateTime>.set(atDecoded);
      })();
    }
    PatchValue<String>? suiteValue;
    if (ops != null && ops.containsKey('suite')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['suite'],
        '$prefix/suite',
        violations,
      );
      suiteValue = (() {
        final suiteDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/suite',
          violations,
        );
        return suiteDecoded == null
            ? null
            : PatchValue<String>.set(suiteDecoded);
      })();
    }
    PatchValue<String>? caseNameValue;
    if (ops != null && ops.containsKey('caseName')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['caseName'],
        '$prefix/caseName',
        violations,
      );
      caseNameValue = (() {
        final caseNameDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/caseName',
          violations,
        );
        return caseNameDecoded == null
            ? null
            : PatchValue<String>.set(caseNameDecoded);
      })();
    }
    PatchValue<String>? outcomeValue;
    if (ops != null && ops.containsKey('outcome')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['outcome'],
        '$prefix/outcome',
        violations,
      );
      outcomeValue = (() {
        final outcomeDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/outcome',
          violations,
        );
        return outcomeDecoded == null
            ? null
            : PatchValue<String>.set(outcomeDecoded);
      })();
    }
    PatchValue<String?>? redactedTranscriptValue;
    if (ops != null && ops.containsKey('redactedTranscript')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['redactedTranscript'],
        '$prefix/redactedTranscript',
        violations,
      );
      redactedTranscriptValue = (() {
        if (rawValue == null) return PatchValue<String?>.set(null);
        final redactedTranscriptDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/redactedTranscript',
          violations,
        );
        return redactedTranscriptDecoded == null
            ? null
            : PatchValue<String?>.set(redactedTranscriptDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentEvaluationReportPatch>(
        targetType: 'AgentEvaluationReportPatch',
        violations: violations,
      );
    }
    return BoundaryOk<AgentEvaluationReportPatch>(
      AgentEvaluationReportPatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        at: atValue ?? const PatchValue<DateTime>.unchanged(),
        suite: suiteValue ?? const PatchValue<String>.unchanged(),
        caseName: caseNameValue ?? const PatchValue<String>.unchanged(),
        outcome: outcomeValue ?? const PatchValue<String>.unchanged(),
        redactedTranscript:
            redactedTranscriptValue ?? const PatchValue<String?>.unchanged(),
      ),
    );
  }
}

class AgentEvaluationReportMockData {
  AgentEvaluationReportMockData._();

  static AgentEvaluationReport single({int seed = 0, int depth = 0}) {
    return AgentEvaluationReport.fromTrusted(
      id: 'id-${seed}',
      at: DateTime.utc(2026, 1, 1).add(Duration(hours: seed + 123)),
      suite: 'suite-${seed}',
      caseName: 'casename-${seed}',
      outcome: 'outcome-${seed}',
      redactedTranscript: 'redactedtranscript-${seed}',
    );
  }

  static AgentEvaluationReport? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentEvaluationReport> list({int count = 10}) {
    return List<AgentEvaluationReport>.generate(
      count,
      (index) => single(seed: index),
    );
  }

  static AgentEvaluationReportPatch samplePatch() {
    var patch = AgentEvaluationReportPatch();
    patch = patch.withId('id-${0}');
    patch = patch.withAt(
      DateTime.utc(2026, 1, 1).add(Duration(hours: 0 + 123)),
    );
    patch = patch.withSuite('suite-${0}');
    patch = patch.withCaseName('casename-${0}');
    patch = patch.withOutcome('outcome-${0}');
    patch = patch.withRedactedTranscript('redactedtranscript-${0}');
    return patch;
  }
}

class AgentEvaluationReportWireFixtures {
  AgentEvaluationReportWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentEvaluationReportMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('at'));
    maps.add(Map<String, Object?>.of(base)..['at'] = 'not-a-datetime');
    maps.add(Map<String, Object?>.of(base)..remove('suite'));
    maps.add(Map<String, Object?>.of(base)..['suite'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('caseName'));
    maps.add(Map<String, Object?>.of(base)..['caseName'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('outcome'));
    maps.add(Map<String, Object?>.of(base)..['outcome'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['redactedTranscript'] = 12345);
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

DateTime? _boundaryDateTime(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) {
      return parsed;
    }
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'DateTime (ISO-8601 String)',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [AgentEvaluationReport] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentEvaluationReport.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentEvaluationReportLenses {
  const AgentEvaluationReportLenses();

  ZorphyLens<AgentEvaluationReport, String> get id =>
      const ZorphyLens<AgentEvaluationReport, String>(
        path: AgentEvaluationReport.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(AgentEvaluationReport root) => root.id;

  static AgentEvaluationReport _setId(
    AgentEvaluationReport root,
    String value,
  ) => root.copyWith(id: value);

  ZorphyLens<AgentEvaluationReport, DateTime> get at =>
      const ZorphyLens<AgentEvaluationReport, DateTime>(
        path: AgentEvaluationReport.atPointer,
        get: _getAt,
        set: _setAt,
      );

  static DateTime _getAt(AgentEvaluationReport root) => root.at;

  static AgentEvaluationReport _setAt(
    AgentEvaluationReport root,
    DateTime value,
  ) => root.copyWith(at: value);

  ZorphyLens<AgentEvaluationReport, String> get suite =>
      const ZorphyLens<AgentEvaluationReport, String>(
        path: AgentEvaluationReport.suitePointer,
        get: _getSuite,
        set: _setSuite,
      );

  static String _getSuite(AgentEvaluationReport root) => root.suite;

  static AgentEvaluationReport _setSuite(
    AgentEvaluationReport root,
    String value,
  ) => root.copyWith(suite: value);

  ZorphyLens<AgentEvaluationReport, String> get caseName =>
      const ZorphyLens<AgentEvaluationReport, String>(
        path: AgentEvaluationReport.caseNamePointer,
        get: _getCaseName,
        set: _setCaseName,
      );

  static String _getCaseName(AgentEvaluationReport root) => root.caseName;

  static AgentEvaluationReport _setCaseName(
    AgentEvaluationReport root,
    String value,
  ) => root.copyWith(caseName: value);

  ZorphyLens<AgentEvaluationReport, String> get outcome =>
      const ZorphyLens<AgentEvaluationReport, String>(
        path: AgentEvaluationReport.outcomePointer,
        get: _getOutcome,
        set: _setOutcome,
      );

  static String _getOutcome(AgentEvaluationReport root) => root.outcome;

  static AgentEvaluationReport _setOutcome(
    AgentEvaluationReport root,
    String value,
  ) => root.copyWith(outcome: value);

  ZorphyLens<AgentEvaluationReport, String?> get redactedTranscript =>
      const ZorphyLens<AgentEvaluationReport, String?>(
        path: AgentEvaluationReport.redactedTranscriptPointer,
        get: _getRedactedTranscript,
        set: _setRedactedTranscript,
      );

  static String? _getRedactedTranscript(AgentEvaluationReport root) =>
      root.redactedTranscript;

  static AgentEvaluationReport _setRedactedTranscript(
    AgentEvaluationReport root,
    String? value,
  ) => root.copyWith(redactedTranscript: value);
}

/// Typed field descriptors over [AgentEvaluationReport] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentEvaluationReportFields.all`.
abstract final class AgentEvaluationReportFields {
  static const ZorphyField<AgentEvaluationReport, String> id =
      ZorphyField<AgentEvaluationReport, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: AgentEvaluationReport.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<AgentEvaluationReport, DateTime> at =
      ZorphyField<AgentEvaluationReport, DateTime>(
        name: 'at',
        jsonKey: 'at',
        pointer: AgentEvaluationReport.atPointer,
        get: _getAt,
        set: _setAt,
      );

  static const ZorphyField<AgentEvaluationReport, String> suite =
      ZorphyField<AgentEvaluationReport, String>(
        name: 'suite',
        jsonKey: 'suite',
        pointer: AgentEvaluationReport.suitePointer,
        get: _getSuite,
        set: _setSuite,
      );

  static const ZorphyField<AgentEvaluationReport, String> caseName =
      ZorphyField<AgentEvaluationReport, String>(
        name: 'caseName',
        jsonKey: 'caseName',
        pointer: AgentEvaluationReport.caseNamePointer,
        get: _getCaseName,
        set: _setCaseName,
      );

  static const ZorphyField<AgentEvaluationReport, String> outcome =
      ZorphyField<AgentEvaluationReport, String>(
        name: 'outcome',
        jsonKey: 'outcome',
        pointer: AgentEvaluationReport.outcomePointer,
        get: _getOutcome,
        set: _setOutcome,
      );

  static const ZorphyField<AgentEvaluationReport, String?> redactedTranscript =
      ZorphyField<AgentEvaluationReport, String?>(
        name: 'redactedTranscript',
        jsonKey: 'redactedTranscript',
        pointer: AgentEvaluationReport.redactedTranscriptPointer,
        get: _getRedactedTranscript,
        set: _setRedactedTranscript,
      );

  static final List<ZorphyField<AgentEvaluationReport, Object?>> all =
      List.unmodifiable([
        id.asObject,
        at.asObject,
        suite.asObject,
        caseName.asObject,
        outcome.asObject,
        redactedTranscript.asObject,
      ]);

  static String _getId(AgentEvaluationReport root) => root.id;

  static AgentEvaluationReport _setId(
    AgentEvaluationReport root,
    String value,
  ) => root.copyWith(id: value);

  static DateTime _getAt(AgentEvaluationReport root) => root.at;

  static AgentEvaluationReport _setAt(
    AgentEvaluationReport root,
    DateTime value,
  ) => root.copyWith(at: value);

  static String _getSuite(AgentEvaluationReport root) => root.suite;

  static AgentEvaluationReport _setSuite(
    AgentEvaluationReport root,
    String value,
  ) => root.copyWith(suite: value);

  static String _getCaseName(AgentEvaluationReport root) => root.caseName;

  static AgentEvaluationReport _setCaseName(
    AgentEvaluationReport root,
    String value,
  ) => root.copyWith(caseName: value);

  static String _getOutcome(AgentEvaluationReport root) => root.outcome;

  static AgentEvaluationReport _setOutcome(
    AgentEvaluationReport root,
    String value,
  ) => root.copyWith(outcome: value);

  static String? _getRedactedTranscript(AgentEvaluationReport root) =>
      root.redactedTranscript;

  static AgentEvaluationReport _setRedactedTranscript(
    AgentEvaluationReport root,
    String? value,
  ) => root.copyWith(redactedTranscript: value);
}

/// The reflection-free descriptor for [AgentEvaluationReport] (issue #251).
final class _AgentEvaluationReportDescriptor
    implements
        ZorphySingleKeyDescriptor<AgentEvaluationReport>,
        ZorphyPatchWireDecodable<AgentEvaluationReport>,
        ZorphyKeyMapDigestible<AgentEvaluationReport>,
        ZorphySingleKeyDigestible<AgentEvaluationReport> {
  const _AgentEvaluationReportDescriptor._();

  static final List<ZorphyDescriptorField<AgentEvaluationReport, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentEvaluationReport, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    )),
    (ZorphyDescriptorField<AgentEvaluationReport, Object?>(
      'at',
      (entity) => entity.at,
      (entity, value) => entity.copyWith(at: value as DateTime),
    )),
    (ZorphyDescriptorField<AgentEvaluationReport, Object?>(
      'suite',
      (entity) => entity.suite,
      (entity, value) => entity.copyWith(suite: value as String),
    )),
    (ZorphyDescriptorField<AgentEvaluationReport, Object?>(
      'caseName',
      (entity) => entity.caseName,
      (entity, value) => entity.copyWith(caseName: value as String),
    )),
    (ZorphyDescriptorField<AgentEvaluationReport, Object?>(
      'outcome',
      (entity) => entity.outcome,
      (entity, value) => entity.copyWith(outcome: value as String),
    )),
    (ZorphyDescriptorField<AgentEvaluationReport, Object?>(
      'redactedTranscript',
      (entity) => entity.redactedTranscript,
      (entity, value) => entity.copyWith(redactedTranscript: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentEvaluationReport.idPointer,
    AgentEvaluationReport.atPointer,
    AgentEvaluationReport.suitePointer,
    AgentEvaluationReport.caseNamePointer,
    AgentEvaluationReport.outcomePointer,
    AgentEvaluationReport.redactedTranscriptPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentEvaluationReport.idPointer,
    AgentEvaluationReport.atPointer,
    AgentEvaluationReport.suitePointer,
    AgentEvaluationReport.caseNamePointer,
    AgentEvaluationReport.outcomePointer,
    AgentEvaluationReport.redactedTranscriptPointer,
  ];

  String get typeName {
    return 'AgentEvaluationReport';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<ZorphyDescriptorField<AgentEvaluationReport, Object?>>
  get principalKeyFields {
    return [
      ZorphyDescriptorField<AgentEvaluationReport, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
    ];
  }

  ZorphyDescriptorField<AgentEvaluationReport, Object?> get principalKeyField {
    return principalKeyFields.single;
  }

  Map<String, Object?> encodeKey(AgentEvaluationReport entity) {
    return <String, Object?>{'id': entity.id};
  }

  ZorphyBoundaryResult<void> validateKey(AgentEvaluationReport entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'AgentEvaluationReport',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(AgentEvaluationReport entity) {
    return _keySegment('id', entity.id);
  }

  static String _keySegment(String field, Object? value) {
    final text = value == null ? '' : value.toString();
    final tag = value == null ? '~' : '=';
    return '${field.length}:$field^@$tag${text.length}:$text|';
  }

  String keyDigestOf(Object key) {
    if (key is! String) {
      throw ArgumentError.value(key, 'id', 'expected String');
    }
    return _keySegment('id', key);
  }

  Object? keyComponent(AgentEvaluationReport entity, String field) {
    switch (field) {
      case 'id':
        return entity.id;
    }
    return null;
  }

  ZorphyBoundaryResult<String> decodeKey(Map<String, Object?> key) {
    final violations = <FieldViolation>[];
    final c0 = key['id'];
    if (c0 is! String) {
      violations.add(
        FieldViolation(
          path: AgentEvaluationReport.idPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'AgentEvaluationReport',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk(c0 as String);
  }

  List<ZorphyDescriptorField<AgentEvaluationReport, Object?>> get fields {
    return [
      ZorphyDescriptorField<AgentEvaluationReport, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      ZorphyDescriptorField<AgentEvaluationReport, Object?>(
        'at',
        (entity) => entity.at,
        (entity, value) => entity.copyWith(at: value as DateTime),
      ),
      ZorphyDescriptorField<AgentEvaluationReport, Object?>(
        'suite',
        (entity) => entity.suite,
        (entity, value) => entity.copyWith(suite: value as String),
      ),
      ZorphyDescriptorField<AgentEvaluationReport, Object?>(
        'caseName',
        (entity) => entity.caseName,
        (entity, value) => entity.copyWith(caseName: value as String),
      ),
      ZorphyDescriptorField<AgentEvaluationReport, Object?>(
        'outcome',
        (entity) => entity.outcome,
        (entity, value) => entity.copyWith(outcome: value as String),
      ),
      ZorphyDescriptorField<AgentEvaluationReport, Object?>(
        'redactedTranscript',
        (entity) => entity.redactedTranscript,
        (entity, value) =>
            entity.copyWith(redactedTranscript: value as String?),
      ),
    ];
  }

  List<ZorphyIndex<AgentEvaluationReport>> get indexes {
    return const <ZorphyIndex<AgentEvaluationReport>>[];
  }

  ZorphyPatch<AgentEvaluationReport> diff(
    AgentEvaluationReport previous,
    AgentEvaluationReport next,
  ) {
    return AgentEvaluationReportPatch.diff(previous, next);
  }

  AgentEvaluationReport applyPatch(
    AgentEvaluationReport entity,
    ZorphyPatch<AgentEvaluationReport> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(AgentEvaluationReport entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentEvaluationReport> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentEvaluationReport.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<AgentEvaluationReport>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return AgentEvaluationReportPatch.fromWire(raw)
        .fold<ZorphyBoundaryResult<ZorphyPatch<AgentEvaluationReport>>>(
          (value) => BoundaryOk<ZorphyPatch<AgentEvaluationReport>>(value),
          (error) => BoundaryErr<ZorphyPatch<AgentEvaluationReport>>(
            targetType: error.targetType,
            violations: error.violations,
          ),
        );
  }

  ZorphyBoundaryResult<String> keyDigestFromMap(Map<String, Object?> key) {
    final decoded = decodeKey(key);
    return decoded.fold<ZorphyBoundaryResult<String>>(
      (value) => BoundaryOk<String>(_keySegment('id', value)),
      (error) => BoundaryErr<String>(
        targetType: error.targetType,
        violations: error.violations,
      ),
    );
  }

  Object principalKeyOf(AgentEvaluationReport entity) {
    return entity.id;
  }

  ZorphyDescriptorField<AgentEvaluationReport, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  Set<String> conflictingPaths(
    ZorphyPatch<AgentEvaluationReport> a,
    ZorphyPatch<AgentEvaluationReport> b,
  ) {
    return a.conflictingPaths(b);
  }

  ZorphyPatch<AgentEvaluationReport> composePatches(
    ZorphyPatch<AgentEvaluationReport> base,
    ZorphyPatch<AgentEvaluationReport> next,
  ) {
    return base.compose(next);
  }

  static ZorphyDescriptorField<AgentEvaluationReport, Object?>?
  _descriptorByPointer(String pointer) {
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
