// dart format width=80
part of 'agent_session_document.dart';

// ignore_for_file: type=lint
final class AgentSessionDocument
    implements ZorphyEntityBase<String>, ZorphyBoundedWireEncodable {
  const AgentSessionDocument.fromTrusted({
    required this.id,
    required this.totalCostUsd,
    required this.runPhase,
  });

  final String id;

  final double totalCostUsd;

  final AgentRunPhase runPhase;

  static const AgentSessionDocumentLenses lenses = AgentSessionDocumentLenses();

  static const ZorphySingleKeyDescriptor<AgentSessionDocument> descriptor =
      _AgentSessionDocumentDescriptor._();

  static const String idPointer = '/id';

  static const String totalCostUsdPointer = '/totalCostUsd';

  static const String runPhasePointer = '/runPhase';

  AgentSessionDocumentCopyWith get copyWith =>
      _AgentSessionDocumentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentSessionDocument &&
        this.id == other.id &&
        this.totalCostUsd == other.totalCostUsd &&
        this.runPhase == other.runPhase;
  }

  @override
  int get hashCode => Object.hashAll([id, totalCostUsd, runPhase]);

  @override
  String toString() =>
      'AgentSessionDocument(id: ${id}, totalCostUsd: ${totalCostUsd}, runPhase: ${runPhase})';

  String get principalKey => id;

  static ZorphyBoundaryResult<AgentSessionDocument> fromWire(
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
      return BoundaryErr<AgentSessionDocument>(
        targetType: 'AgentSessionDocument',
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
        if (!<String>{'id', 'totalCostUsd', 'runPhase'}.contains(key)) {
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
    final Object? raw_totalCostUsd = rawMap['totalCostUsd'];
    final double? _totalCostUsd = _boundaryDouble(
      raw_totalCostUsd,
      totalCostUsdPointer,
      violations,
    );
    final Object? raw_runPhase = rawMap['runPhase'];
    AgentRunPhase? _runPhase;
    final map_runPhase = _boundaryObject(
      raw_runPhase,
      runPhasePointer,
      violations,
    );
    if (map_runPhase != null) {
      AgentRunPhase.fromWire(
        map_runPhase,
        mode: mode,
        depth: depth + 1,
        maxDepth: maxDepth,
      ).fold(
        (value) {
          _runPhase = value;
        },
        (error) => violations.addAll(
          _boundaryPrefix(error.violations, runPhasePointer),
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentSessionDocument>(
        targetType: 'AgentSessionDocument',
        violations: violations,
      );
    }
    return BoundaryOk<AgentSessionDocument>(
      AgentSessionDocument.fromTrusted(
        id: _id!,
        totalCostUsd: _totalCostUsd!,
        runPhase: _runPhase!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentSessionDocument',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['totalCostUsd'] = this.totalCostUsd;
    map['runPhase'] = this.runPhase.toWire(
      depth: depth + 1,
      maxDepth: maxDepth,
    );
    return map;
  }

  static ZorphyBoundaryResult<AgentSessionDocument> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentSessionDocument.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentSessionDocument].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentSessionDocument, Object?>? resolvePath(
    String pointer,
  ) {
    final separator = pointer.indexOf('/', 1);
    if (separator > 0) {
      final remainder = pointer.substring(separator);
      if (pointer.startsWith('/runPhase/')) {
        final nested = AgentRunPhase.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<AgentSessionDocument, AgentRunPhase>(
          path: runPhasePointer,
          get: (root) => root.runPhase,
          set: (root, value) => root.copyWith(runPhase: value),
        ).then(nested);
      }
    }
    return switch (pointer) {
      idPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      totalCostUsdPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: totalCostUsdPointer,
        get: (root) => root.totalCostUsd,
        set: (root, value) => root.copyWith(totalCostUsd: value as double),
      ),
      runPhasePointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: runPhasePointer,
        get: (root) => root.runPhase,
        set: (root, value) => root.copyWith(runPhase: value as AgentRunPhase),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentSessionDocumentCopyWith {
  AgentSessionDocument call({
    String? id,
    double? totalCostUsd,
    AgentRunPhase? runPhase,
  });
}

final class _AgentSessionDocumentCopyWith
    implements AgentSessionDocumentCopyWith {
  const _AgentSessionDocumentCopyWith(this._value);

  final AgentSessionDocument _value;

  @override
  AgentSessionDocument call({
    Object? id,
    Object? totalCostUsd,
    Object? runPhase,
  }) {
    _value;
    return AgentSessionDocument.fromTrusted(
      id: id == null ? _value.id : id as String,
      totalCostUsd: totalCostUsd == null
          ? _value.totalCostUsd
          : totalCostUsd as double,
      runPhase: runPhase == null ? _value.runPhase : runPhase as AgentRunPhase,
    );
  }
}

final class AgentSessionDocumentPatch
    implements ZorphyPatch<AgentSessionDocument> {
  AgentSessionDocumentPatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<double> totalCostUsd = const PatchValue.unchanged(),
    PatchValue<AgentRunPhase> runPhase = const PatchValue.unchanged(),
  }) : id = id,
       totalCostUsd = totalCostUsd,
       runPhase = runPhase;

  final PatchValue<String> id;

  final PatchValue<double> totalCostUsd;

  final PatchValue<AgentRunPhase> runPhase;

  AgentSessionDocumentPatch withId(String value) {
    return AgentSessionDocumentPatch(
      id: PatchValue.set(value),
      totalCostUsd: this.totalCostUsd,
      runPhase: this.runPhase,
    );
  }

  AgentSessionDocumentPatch withTotalCostUsd(double value) {
    return AgentSessionDocumentPatch(
      id: this.id,
      totalCostUsd: PatchValue.set(value),
      runPhase: this.runPhase,
    );
  }

  AgentSessionDocumentPatch withRunPhase(AgentRunPhase value) {
    return AgentSessionDocumentPatch(
      id: this.id,
      totalCostUsd: this.totalCostUsd,
      runPhase: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged && totalCostUsd.isUnchanged && runPhase.isUnchanged;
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
            ? AgentSessionDocument.idPointer
            : '${AgentSessionDocument.idPointer}$pointer',
      );
    }
    for (final pointer in this.totalCostUsd.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.totalCostUsdPointer
            : '${AgentSessionDocument.totalCostUsdPointer}$pointer',
      );
    }
    for (final pointer in this.runPhase.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.runPhasePointer
            : '${AgentSessionDocument.runPhasePointer}$pointer',
      );
    }
    return paths;
  }

  @override
  AgentSessionDocument apply(covariant AgentSessionDocument target) {
    if (isEmpty) return target;
    return target.copyWith(
      id: this.id.isUnchanged ? target.id : this.id.valueOrNull,
      totalCostUsd: this.totalCostUsd.isUnchanged
          ? target.totalCostUsd
          : this.totalCostUsd.valueOrNull,
      runPhase: this.runPhase.isUnchanged
          ? target.runPhase
          : this.runPhase.valueOrNull,
    );
  }

  @override
  AgentSessionDocumentPatch compose(ZorphyPatch<AgentSessionDocument> next) {
    if (next.isEmpty) return this;
    if (next is! AgentSessionDocumentPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'AgentSessionDocumentPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return AgentSessionDocumentPatch(
      id: next.id.isUnchanged ? this.id : next.id,
      totalCostUsd: next.totalCostUsd.isUnchanged
          ? this.totalCostUsd
          : next.totalCostUsd,
      runPhase: next.runPhase.isUnchanged ? this.runPhase : next.runPhase,
    );
  }

  @override
  AgentSessionDocumentPatch invert(AgentSessionDocument before) {
    return AgentSessionDocumentPatch(
      id: this.id.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.id),
      totalCostUsd: this.totalCostUsd.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.totalCostUsd),
      runPhase: this.runPhase.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.runPhase),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.id.isSet) wire['id'] = this.id.valueOrNull;
    if (this.totalCostUsd.isSet)
      wire['totalCostUsd'] = this.totalCostUsd.valueOrNull;
    if (this.runPhase.isSet)
      wire['runPhase'] = this.runPhase.valueOrNull?.toWire();
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'AgentSessionDocument',
      'patchKind': 'AgentSessionDocument',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static AgentSessionDocumentPatch diff(
    AgentSessionDocument previous,
    AgentSessionDocument next,
  ) {
    if (identical(previous, next)) return AgentSessionDocumentPatch();
    final patch_id = previous.id != next.id
        ? PatchValue<String>.set(next.id)
        : const PatchValue<String>.unchanged();
    final patch_totalCostUsd = previous.totalCostUsd != next.totalCostUsd
        ? PatchValue<double>.set(next.totalCostUsd)
        : const PatchValue<double>.unchanged();
    final patch_runPhase = previous.runPhase != next.runPhase
        ? PatchValue<AgentRunPhase>.set(next.runPhase)
        : const PatchValue<AgentRunPhase>.unchanged();
    return AgentSessionDocumentPatch(
      id: patch_id,
      totalCostUsd: patch_totalCostUsd,
      runPhase: patch_runPhase,
    );
  }

  static ZorphyBoundaryResult<AgentSessionDocumentPatch> fromWire(
    Map<String, Object?> raw,
  ) {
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
    PatchValue<double>? totalCostUsdValue;
    if (ops != null && ops.containsKey('totalCostUsd')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['totalCostUsd'],
        '$prefix/totalCostUsd',
        violations,
      );
      totalCostUsdValue = (() {
        final totalCostUsdDecoded = ZorphyPatchWire.asDouble(
          rawValue,
          '$prefix/totalCostUsd',
          violations,
        );
        return totalCostUsdDecoded == null
            ? null
            : PatchValue<double>.set(totalCostUsdDecoded);
      })();
    }
    PatchValue<AgentRunPhase>? runPhaseValue;
    if (ops != null && ops.containsKey('runPhase')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['runPhase'],
        '$prefix/runPhase',
        violations,
      );
      runPhaseValue = (() {
        final runPhaseDecoded = (() {
          final map = ZorphyPatchWire.asObject(
            rawValue,
            '$prefix/runPhase',
            violations,
          );
          return map == null
              ? null
              : AgentRunPhase.fromWire(map)
                    .fold<AgentRunPhase?>((decoded) => decoded, (error) {
                      violations.addAll(
                        ZorphyPatchWire.prefix(
                          error.violations,
                          '$prefix/runPhase',
                        ),
                      );
                      return null;
                    });
        })();
        return runPhaseDecoded == null
            ? null
            : PatchValue<AgentRunPhase>.set(runPhaseDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentSessionDocumentPatch>(
        targetType: 'AgentSessionDocumentPatch',
        violations: violations,
      );
    }
    return BoundaryOk<AgentSessionDocumentPatch>(
      AgentSessionDocumentPatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        totalCostUsd: totalCostUsdValue ?? const PatchValue<double>.unchanged(),
        runPhase: runPhaseValue ?? const PatchValue<AgentRunPhase>.unchanged(),
      ),
    );
  }
}

class AgentSessionDocumentMockData {
  AgentSessionDocumentMockData._();

  static AgentSessionDocument single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'AgentSessionDocumentMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return AgentSessionDocument.fromTrusted(
      id: 'id-${seed}',
      totalCostUsd: (seed % 97 + 317).toDouble() + 0.5,
      runPhase: AgentRunPhaseMockData.single(seed: seed, depth: depth + 1),
    );
  }

  static AgentSessionDocument? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentSessionDocument> list({int count = 10}) {
    return List<AgentSessionDocument>.generate(
      count,
      (index) => single(seed: index),
    );
  }

  static AgentSessionDocumentPatch samplePatch() {
    var patch = AgentSessionDocumentPatch();
    patch = patch.withId('id-${0}');
    patch = patch.withTotalCostUsd((0 % 97 + 317).toDouble() + 0.5);
    patch = patch.withRunPhase(AgentRunPhaseMockData.single(seed: 0, depth: 1));
    return patch;
  }
}

class AgentSessionDocumentWireFixtures {
  AgentSessionDocumentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentSessionDocumentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('totalCostUsd'));
    maps.add(Map<String, Object?>.of(base)..['totalCostUsd'] = 'not-a-number');
    maps.add(Map<String, Object?>.of(base)..remove('runPhase'));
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

List<FieldViolation> _boundaryPrefix(
  List<FieldViolation> violations,
  String path,
) {
  return violations
      .map(
        (violation) => FieldViolation(
          path: path + violation.path,
          expected: violation.expected,
          actual: violation.actual,
          code: violation.code,
        ),
      )
      .toList();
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

Map<String, Object?>? _boundaryObject(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is Map<String, Object?>) {
    return value;
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'Map<String, Object?>',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

double? _boundaryDouble(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'double',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [AgentSessionDocument] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentSessionDocument.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentSessionDocumentLenses {
  const AgentSessionDocumentLenses();

  ZorphyLens<AgentSessionDocument, String> get id =>
      const ZorphyLens<AgentSessionDocument, String>(
        path: AgentSessionDocument.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(AgentSessionDocument root) => root.id;

  static AgentSessionDocument _setId(AgentSessionDocument root, String value) =>
      root.copyWith(id: value);

  ZorphyLens<AgentSessionDocument, double> get totalCostUsd =>
      const ZorphyLens<AgentSessionDocument, double>(
        path: AgentSessionDocument.totalCostUsdPointer,
        get: _getTotalCostUsd,
        set: _setTotalCostUsd,
      );

  static double _getTotalCostUsd(AgentSessionDocument root) =>
      root.totalCostUsd;

  static AgentSessionDocument _setTotalCostUsd(
    AgentSessionDocument root,
    double value,
  ) => root.copyWith(totalCostUsd: value);

  ZorphyLens<AgentSessionDocument, AgentRunPhase> get runPhase =>
      const ZorphyLens<AgentSessionDocument, AgentRunPhase>(
        path: AgentSessionDocument.runPhasePointer,
        get: _getRunPhase,
        set: _setRunPhase,
      );

  static AgentRunPhase _getRunPhase(AgentSessionDocument root) => root.runPhase;

  static AgentSessionDocument _setRunPhase(
    AgentSessionDocument root,
    AgentRunPhase value,
  ) => root.copyWith(runPhase: value);
}

/// Typed field descriptors over [AgentSessionDocument] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentSessionDocumentFields.all`.
abstract final class AgentSessionDocumentFields {
  static const ZorphyField<AgentSessionDocument, String> id =
      ZorphyField<AgentSessionDocument, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: AgentSessionDocument.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<AgentSessionDocument, double> totalCostUsd =
      ZorphyField<AgentSessionDocument, double>(
        name: 'totalCostUsd',
        jsonKey: 'totalCostUsd',
        pointer: AgentSessionDocument.totalCostUsdPointer,
        get: _getTotalCostUsd,
        set: _setTotalCostUsd,
      );

  static const ZorphyField<AgentSessionDocument, AgentRunPhase> runPhase =
      ZorphyField<AgentSessionDocument, AgentRunPhase>(
        name: 'runPhase',
        jsonKey: 'runPhase',
        pointer: AgentSessionDocument.runPhasePointer,
        get: _getRunPhase,
        set: _setRunPhase,
      );

  static final List<ZorphyField<AgentSessionDocument, Object?>> all =
      List.unmodifiable([
        id.asObject,
        totalCostUsd.asObject,
        runPhase.asObject,
      ]);

  static String _getId(AgentSessionDocument root) => root.id;

  static AgentSessionDocument _setId(AgentSessionDocument root, String value) =>
      root.copyWith(id: value);

  static double _getTotalCostUsd(AgentSessionDocument root) =>
      root.totalCostUsd;

  static AgentSessionDocument _setTotalCostUsd(
    AgentSessionDocument root,
    double value,
  ) => root.copyWith(totalCostUsd: value);

  static AgentRunPhase _getRunPhase(AgentSessionDocument root) => root.runPhase;

  static AgentSessionDocument _setRunPhase(
    AgentSessionDocument root,
    AgentRunPhase value,
  ) => root.copyWith(runPhase: value);
}

/// The reflection-free descriptor for [AgentSessionDocument] (issue #251).
final class _AgentSessionDocumentDescriptor
    implements
        ZorphySingleKeyDescriptor<AgentSessionDocument>,
        ZorphyPatchWireDecodable<AgentSessionDocument>,
        ZorphyKeyMapDigestible<AgentSessionDocument>,
        ZorphySingleKeyDigestible<AgentSessionDocument> {
  const _AgentSessionDocumentDescriptor._();

  String get typeName {
    return 'AgentSessionDocument';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<Field<AgentSessionDocument, Object?>> get principalKeyFields {
    return [
      Field<AgentSessionDocument, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
    ];
  }

  Field<AgentSessionDocument, Object?> get principalKeyField {
    return principalKeyFields.single;
  }

  Map<String, Object?> encodeKey(AgentSessionDocument entity) {
    return <String, Object?>{'id': entity.id};
  }

  ZorphyBoundaryResult<void> validateKey(AgentSessionDocument entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'AgentSessionDocument',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(AgentSessionDocument entity) {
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

  Object? keyComponent(AgentSessionDocument entity, String field) {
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
          path: AgentSessionDocument.idPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'AgentSessionDocument',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk(c0 as String);
  }

  List<Field<AgentSessionDocument, Object?>> get fields {
    return [
      Field<AgentSessionDocument, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      Field<AgentSessionDocument, Object?>(
        'totalCostUsd',
        (entity) => entity.totalCostUsd,
        (entity, value) => entity.copyWith(totalCostUsd: value as double),
      ),
      Field<AgentSessionDocument, Object?>(
        'runPhase',
        (entity) => entity.runPhase,
        (entity, value) => entity.copyWith(runPhase: value as AgentRunPhase),
      ),
    ];
  }

  List<ZorphyIndex<AgentSessionDocument>> get indexes {
    return const <ZorphyIndex<AgentSessionDocument>>[];
  }

  ZorphyPatch<AgentSessionDocument> diff(
    AgentSessionDocument previous,
    AgentSessionDocument next,
  ) {
    return AgentSessionDocumentPatch.diff(previous, next);
  }

  AgentSessionDocument applyPatch(
    AgentSessionDocument entity,
    ZorphyPatch<AgentSessionDocument> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(AgentSessionDocument entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentSessionDocument> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentSessionDocument.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<AgentSessionDocument>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return AgentSessionDocumentPatch.fromWire(raw)
        .fold<ZorphyBoundaryResult<ZorphyPatch<AgentSessionDocument>>>(
          (value) => BoundaryOk<ZorphyPatch<AgentSessionDocument>>(value),
          (error) => BoundaryErr<ZorphyPatch<AgentSessionDocument>>(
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

  Object principalKeyOf(AgentSessionDocument entity) {
    return entity.id;
  }

  Field<AgentSessionDocument, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  Set<String> conflictingPaths(
    ZorphyPatch<AgentSessionDocument> a,
    ZorphyPatch<AgentSessionDocument> b,
  ) {
    final mine = a.toWire().keys.toSet();
    final theirs = b.toWire().keys.toSet();
    return <String>{for (final key in mine.intersection(theirs)) '/$key'};
  }

  ZorphyPatch<AgentSessionDocument> composePatches(
    ZorphyPatch<AgentSessionDocument> base,
    ZorphyPatch<AgentSessionDocument> next,
  ) {
    return base.compose(next);
  }
}
