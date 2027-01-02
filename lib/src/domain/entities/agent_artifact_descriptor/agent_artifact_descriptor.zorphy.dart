// dart format width=80
part of 'agent_artifact_descriptor.dart';

// ignore_for_file: type=lint
final class AgentArtifactDescriptor
    implements ZorphyEntityBase<String>, ZorphyBoundedWireEncodable {
  const AgentArtifactDescriptor.fromTrusted({
    required this.id,
    required this.kind,
    required this.byteCount,
  });

  final String id;

  final String kind;

  final int byteCount;

  static const AgentArtifactDescriptorLenses lenses =
      AgentArtifactDescriptorLenses();

  static const ZorphySingleKeyDescriptor<AgentArtifactDescriptor> descriptor =
      _AgentArtifactDescriptorDescriptor._();

  static const String idPointer = '/id';

  static const String kindPointer = '/kind';

  static const String byteCountPointer = '/byteCount';

  AgentArtifactDescriptorCopyWith get copyWith =>
      _AgentArtifactDescriptorCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentArtifactDescriptor &&
        this.id == other.id &&
        this.kind == other.kind &&
        this.byteCount == other.byteCount;
  }

  @override
  int get hashCode => Object.hashAll([id, kind, byteCount]);

  @override
  String toString() =>
      'AgentArtifactDescriptor(id: ${id}, kind: ${kind}, byteCount: ${byteCount})';

  String get principalKey => id;

  static ZorphyBoundaryResult<AgentArtifactDescriptor> fromWire(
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
      return BoundaryErr<AgentArtifactDescriptor>(
        targetType: 'AgentArtifactDescriptor',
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
        if (!<String>{'id', 'kind', 'byteCount'}.contains(key)) {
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
    final Object? raw_kind = rawMap['kind'];
    final String? _kind = _boundaryAs<String>(
      raw_kind,
      kindPointer,
      violations,
    );
    final Object? raw_byteCount = rawMap['byteCount'];
    final int? _byteCount = _boundaryAs<int>(
      raw_byteCount,
      byteCountPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentArtifactDescriptor>(
        targetType: 'AgentArtifactDescriptor',
        violations: violations,
      );
    }
    return BoundaryOk<AgentArtifactDescriptor>(
      AgentArtifactDescriptor.fromTrusted(
        id: _id!,
        kind: _kind!,
        byteCount: _byteCount!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentArtifactDescriptor',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['kind'] = this.kind;
    map['byteCount'] = this.byteCount;
    return map;
  }

  static ZorphyBoundaryResult<AgentArtifactDescriptor> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentArtifactDescriptor.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentArtifactDescriptor].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentArtifactDescriptor, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      idPointer => ZorphyLens<AgentArtifactDescriptor, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      kindPointer => ZorphyLens<AgentArtifactDescriptor, Object?>(
        path: kindPointer,
        get: (root) => root.kind,
        set: (root, value) => root.copyWith(kind: value as String),
      ),
      byteCountPointer => ZorphyLens<AgentArtifactDescriptor, Object?>(
        path: byteCountPointer,
        get: (root) => root.byteCount,
        set: (root, value) => root.copyWith(byteCount: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentArtifactDescriptorCopyWith {
  AgentArtifactDescriptor call({String? id, String? kind, int? byteCount});
}

final class _AgentArtifactDescriptorCopyWith
    implements AgentArtifactDescriptorCopyWith {
  const _AgentArtifactDescriptorCopyWith(this._value);

  final AgentArtifactDescriptor _value;

  @override
  AgentArtifactDescriptor call({Object? id, Object? kind, Object? byteCount}) {
    _value;
    return AgentArtifactDescriptor.fromTrusted(
      id: id == null ? _value.id : id as String,
      kind: kind == null ? _value.kind : kind as String,
      byteCount: byteCount == null ? _value.byteCount : byteCount as int,
    );
  }
}

final class AgentArtifactDescriptorPatch
    implements ZorphyPatch<AgentArtifactDescriptor> {
  AgentArtifactDescriptorPatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<String> kind = const PatchValue.unchanged(),
    PatchValue<int> byteCount = const PatchValue.unchanged(),
  }) : id = id,
       kind = kind,
       byteCount = byteCount;

  final PatchValue<String> id;

  final PatchValue<String> kind;

  final PatchValue<int> byteCount;

  AgentArtifactDescriptorPatch withId(String value) {
    return AgentArtifactDescriptorPatch(
      id: PatchValue.set(value),
      kind: this.kind,
      byteCount: this.byteCount,
    );
  }

  AgentArtifactDescriptorPatch withKind(String value) {
    return AgentArtifactDescriptorPatch(
      id: this.id,
      kind: PatchValue.set(value),
      byteCount: this.byteCount,
    );
  }

  AgentArtifactDescriptorPatch withByteCount(int value) {
    return AgentArtifactDescriptorPatch(
      id: this.id,
      kind: this.kind,
      byteCount: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged && kind.isUnchanged && byteCount.isUnchanged;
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
            ? AgentArtifactDescriptor.idPointer
            : '${AgentArtifactDescriptor.idPointer}$pointer',
      );
    }
    for (final pointer in this.kind.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentArtifactDescriptor.kindPointer
            : '${AgentArtifactDescriptor.kindPointer}$pointer',
      );
    }
    for (final pointer in this.byteCount.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentArtifactDescriptor.byteCountPointer
            : '${AgentArtifactDescriptor.byteCountPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  AgentArtifactDescriptor apply(covariant AgentArtifactDescriptor target) {
    if (isEmpty) return target;
    return target.copyWith(
      id: this.id.isUnchanged ? target.id : this.id.valueOrNull,
      kind: this.kind.isUnchanged ? target.kind : this.kind.valueOrNull,
      byteCount: this.byteCount.isUnchanged
          ? target.byteCount
          : this.byteCount.valueOrNull,
    );
  }

  @override
  AgentArtifactDescriptorPatch compose(
    ZorphyPatch<AgentArtifactDescriptor> next,
  ) {
    if (next.isEmpty) return this;
    if (next is! AgentArtifactDescriptorPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'AgentArtifactDescriptorPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return AgentArtifactDescriptorPatch(
      id: next.id.isUnchanged ? this.id : next.id,
      kind: next.kind.isUnchanged ? this.kind : next.kind,
      byteCount: next.byteCount.isUnchanged ? this.byteCount : next.byteCount,
    );
  }

  @override
  AgentArtifactDescriptorPatch invert(AgentArtifactDescriptor before) {
    return AgentArtifactDescriptorPatch(
      id: this.id.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.id),
      kind: this.kind.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.kind),
      byteCount: this.byteCount.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.byteCount),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.id.isSet) wire['id'] = this.id.valueOrNull;
    if (this.kind.isSet) wire['kind'] = this.kind.valueOrNull;
    if (this.byteCount.isSet) wire['byteCount'] = this.byteCount.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'AgentArtifactDescriptor',
      'patchKind': 'AgentArtifactDescriptor',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static AgentArtifactDescriptorPatch diff(
    AgentArtifactDescriptor previous,
    AgentArtifactDescriptor next,
  ) {
    if (identical(previous, next)) return AgentArtifactDescriptorPatch();
    final patch_id = previous.id != next.id
        ? PatchValue<String>.set(next.id)
        : const PatchValue<String>.unchanged();
    final patch_kind = previous.kind != next.kind
        ? PatchValue<String>.set(next.kind)
        : const PatchValue<String>.unchanged();
    final patch_byteCount = previous.byteCount != next.byteCount
        ? PatchValue<int>.set(next.byteCount)
        : const PatchValue<int>.unchanged();
    return AgentArtifactDescriptorPatch(
      id: patch_id,
      kind: patch_kind,
      byteCount: patch_byteCount,
    );
  }

  static ZorphyBoundaryResult<AgentArtifactDescriptorPatch> fromWire(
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
    PatchValue<String>? kindValue;
    if (ops != null && ops.containsKey('kind')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['kind'],
        '$prefix/kind',
        violations,
      );
      kindValue = (() {
        final kindDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/kind',
          violations,
        );
        return kindDecoded == null ? null : PatchValue<String>.set(kindDecoded);
      })();
    }
    PatchValue<int>? byteCountValue;
    if (ops != null && ops.containsKey('byteCount')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['byteCount'],
        '$prefix/byteCount',
        violations,
      );
      byteCountValue = (() {
        final byteCountDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/byteCount',
          violations,
        );
        return byteCountDecoded == null
            ? null
            : PatchValue<int>.set(byteCountDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentArtifactDescriptorPatch>(
        targetType: 'AgentArtifactDescriptorPatch',
        violations: violations,
      );
    }
    return BoundaryOk<AgentArtifactDescriptorPatch>(
      AgentArtifactDescriptorPatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        kind: kindValue ?? const PatchValue<String>.unchanged(),
        byteCount: byteCountValue ?? const PatchValue<int>.unchanged(),
      ),
    );
  }
}

class AgentArtifactDescriptorMockData {
  AgentArtifactDescriptorMockData._();

  static AgentArtifactDescriptor single({int seed = 0, int depth = 0}) {
    return AgentArtifactDescriptor.fromTrusted(
      id: 'id-${seed}',
      kind: 'kind-${seed}',
      byteCount: seed % 97 + 567,
    );
  }

  static AgentArtifactDescriptor? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentArtifactDescriptor> list({int count = 10}) {
    return List<AgentArtifactDescriptor>.generate(
      count,
      (index) => single(seed: index),
    );
  }

  static AgentArtifactDescriptorPatch samplePatch() {
    var patch = AgentArtifactDescriptorPatch();
    patch = patch.withId('id-${0}');
    patch = patch.withKind('kind-${0}');
    patch = patch.withByteCount(0 % 97 + 567);
    return patch;
  }
}

class AgentArtifactDescriptorWireFixtures {
  AgentArtifactDescriptorWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentArtifactDescriptorMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('kind'));
    maps.add(Map<String, Object?>.of(base)..['kind'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('byteCount'));
    maps.add(Map<String, Object?>.of(base)..['byteCount'] = 'not-an-int');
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

/// Typed lenses over [AgentArtifactDescriptor] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentArtifactDescriptor.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentArtifactDescriptorLenses {
  const AgentArtifactDescriptorLenses();

  ZorphyLens<AgentArtifactDescriptor, String> get id =>
      const ZorphyLens<AgentArtifactDescriptor, String>(
        path: AgentArtifactDescriptor.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(AgentArtifactDescriptor root) => root.id;

  static AgentArtifactDescriptor _setId(
    AgentArtifactDescriptor root,
    String value,
  ) => root.copyWith(id: value);

  ZorphyLens<AgentArtifactDescriptor, String> get kind =>
      const ZorphyLens<AgentArtifactDescriptor, String>(
        path: AgentArtifactDescriptor.kindPointer,
        get: _getKind,
        set: _setKind,
      );

  static String _getKind(AgentArtifactDescriptor root) => root.kind;

  static AgentArtifactDescriptor _setKind(
    AgentArtifactDescriptor root,
    String value,
  ) => root.copyWith(kind: value);

  ZorphyLens<AgentArtifactDescriptor, int> get byteCount =>
      const ZorphyLens<AgentArtifactDescriptor, int>(
        path: AgentArtifactDescriptor.byteCountPointer,
        get: _getByteCount,
        set: _setByteCount,
      );

  static int _getByteCount(AgentArtifactDescriptor root) => root.byteCount;

  static AgentArtifactDescriptor _setByteCount(
    AgentArtifactDescriptor root,
    int value,
  ) => root.copyWith(byteCount: value);
}

/// Typed field descriptors over [AgentArtifactDescriptor] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentArtifactDescriptorFields.all`.
abstract final class AgentArtifactDescriptorFields {
  static const ZorphyField<AgentArtifactDescriptor, String> id =
      ZorphyField<AgentArtifactDescriptor, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: AgentArtifactDescriptor.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<AgentArtifactDescriptor, String> kind =
      ZorphyField<AgentArtifactDescriptor, String>(
        name: 'kind',
        jsonKey: 'kind',
        pointer: AgentArtifactDescriptor.kindPointer,
        get: _getKind,
        set: _setKind,
      );

  static const ZorphyField<AgentArtifactDescriptor, int> byteCount =
      ZorphyField<AgentArtifactDescriptor, int>(
        name: 'byteCount',
        jsonKey: 'byteCount',
        pointer: AgentArtifactDescriptor.byteCountPointer,
        get: _getByteCount,
        set: _setByteCount,
      );

  static final List<ZorphyField<AgentArtifactDescriptor, Object?>> all =
      List.unmodifiable([id.asObject, kind.asObject, byteCount.asObject]);

  static String _getId(AgentArtifactDescriptor root) => root.id;

  static AgentArtifactDescriptor _setId(
    AgentArtifactDescriptor root,
    String value,
  ) => root.copyWith(id: value);

  static String _getKind(AgentArtifactDescriptor root) => root.kind;

  static AgentArtifactDescriptor _setKind(
    AgentArtifactDescriptor root,
    String value,
  ) => root.copyWith(kind: value);

  static int _getByteCount(AgentArtifactDescriptor root) => root.byteCount;

  static AgentArtifactDescriptor _setByteCount(
    AgentArtifactDescriptor root,
    int value,
  ) => root.copyWith(byteCount: value);
}

/// The reflection-free descriptor for [AgentArtifactDescriptor] (issue #251).
final class _AgentArtifactDescriptorDescriptor
    implements
        ZorphySingleKeyDescriptor<AgentArtifactDescriptor>,
        ZorphyPatchWireDecodable<AgentArtifactDescriptor>,
        ZorphyKeyMapDigestible<AgentArtifactDescriptor>,
        ZorphySingleKeyDigestible<AgentArtifactDescriptor> {
  const _AgentArtifactDescriptorDescriptor._();

  static final List<ZorphyDescriptorField<AgentArtifactDescriptor, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentArtifactDescriptor, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    )),
    (ZorphyDescriptorField<AgentArtifactDescriptor, Object?>(
      'kind',
      (entity) => entity.kind,
      (entity, value) => entity.copyWith(kind: value as String),
    )),
    (ZorphyDescriptorField<AgentArtifactDescriptor, Object?>(
      'byteCount',
      (entity) => entity.byteCount,
      (entity, value) => entity.copyWith(byteCount: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentArtifactDescriptor.idPointer,
    AgentArtifactDescriptor.kindPointer,
    AgentArtifactDescriptor.byteCountPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentArtifactDescriptor.idPointer,
    AgentArtifactDescriptor.kindPointer,
    AgentArtifactDescriptor.byteCountPointer,
  ];

  String get typeName {
    return 'AgentArtifactDescriptor';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<ZorphyDescriptorField<AgentArtifactDescriptor, Object?>>
  get principalKeyFields {
    return [
      ZorphyDescriptorField<AgentArtifactDescriptor, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
    ];
  }

  ZorphyDescriptorField<AgentArtifactDescriptor, Object?>
  get principalKeyField {
    return principalKeyFields.single;
  }

  Map<String, Object?> encodeKey(AgentArtifactDescriptor entity) {
    return <String, Object?>{'id': entity.id};
  }

  ZorphyBoundaryResult<void> validateKey(AgentArtifactDescriptor entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'AgentArtifactDescriptor',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(AgentArtifactDescriptor entity) {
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

  Object? keyComponent(AgentArtifactDescriptor entity, String field) {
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
          path: AgentArtifactDescriptor.idPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'AgentArtifactDescriptor',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk(c0 as String);
  }

  List<ZorphyDescriptorField<AgentArtifactDescriptor, Object?>> get fields {
    return [
      ZorphyDescriptorField<AgentArtifactDescriptor, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      ZorphyDescriptorField<AgentArtifactDescriptor, Object?>(
        'kind',
        (entity) => entity.kind,
        (entity, value) => entity.copyWith(kind: value as String),
      ),
      ZorphyDescriptorField<AgentArtifactDescriptor, Object?>(
        'byteCount',
        (entity) => entity.byteCount,
        (entity, value) => entity.copyWith(byteCount: value as int),
      ),
    ];
  }

  List<ZorphyIndex<AgentArtifactDescriptor>> get indexes {
    return const <ZorphyIndex<AgentArtifactDescriptor>>[];
  }

  ZorphyPatch<AgentArtifactDescriptor> diff(
    AgentArtifactDescriptor previous,
    AgentArtifactDescriptor next,
  ) {
    return AgentArtifactDescriptorPatch.diff(previous, next);
  }

  AgentArtifactDescriptor applyPatch(
    AgentArtifactDescriptor entity,
    ZorphyPatch<AgentArtifactDescriptor> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(AgentArtifactDescriptor entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentArtifactDescriptor> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentArtifactDescriptor.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<AgentArtifactDescriptor>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return AgentArtifactDescriptorPatch.fromWire(raw)
        .fold<ZorphyBoundaryResult<ZorphyPatch<AgentArtifactDescriptor>>>(
          (value) => BoundaryOk<ZorphyPatch<AgentArtifactDescriptor>>(value),
          (error) => BoundaryErr<ZorphyPatch<AgentArtifactDescriptor>>(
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

  Object principalKeyOf(AgentArtifactDescriptor entity) {
    return entity.id;
  }

  ZorphyDescriptorField<AgentArtifactDescriptor, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  Set<String> conflictingPaths(
    ZorphyPatch<AgentArtifactDescriptor> a,
    ZorphyPatch<AgentArtifactDescriptor> b,
  ) {
    return a.conflictingPaths(b);
  }

  ZorphyPatch<AgentArtifactDescriptor> composePatches(
    ZorphyPatch<AgentArtifactDescriptor> base,
    ZorphyPatch<AgentArtifactDescriptor> next,
  ) {
    return base.compose(next);
  }

  static ZorphyDescriptorField<AgentArtifactDescriptor, Object?>?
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
