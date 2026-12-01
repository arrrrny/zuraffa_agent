part of 'agent_artifact_descriptor.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class AgentArtifactDescriptor implements ZorphyEntityBase<String> {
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

  static const ZorphyEntityDescriptor<AgentArtifactDescriptor> descriptor =
      _AgentArtifactDescriptorDescriptor._();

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
      'AgentArtifactDescriptor(id: $id, kind: $kind, byteCount: $byteCount)';

  String get principalKey => id;

  static ZorphyBoundaryResult<AgentArtifactDescriptor> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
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
      for (final key in raw.keys) {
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
    final Object? raw_id = raw['id'];
    final String? _id = _boundaryAs<String>(raw_id, '/id', violations);
    final Object? raw_kind = raw['kind'];
    final String? _kind = _boundaryAs<String>(raw_kind, '/kind', violations);
    final Object? raw_byteCount = raw['byteCount'];
    final int? _byteCount = _boundaryAs<int>(
      raw_byteCount,
      '/byteCount',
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
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding AgentArtifactDescriptor',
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
      '/id' => ZorphyLens<AgentArtifactDescriptor, Object?>(
        path: '/id',
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      '/kind' => ZorphyLens<AgentArtifactDescriptor, Object?>(
        path: '/kind',
        get: (root) => root.kind,
        set: (root, value) => root.copyWith(kind: value as String),
      ),
      '/byteCount' => ZorphyLens<AgentArtifactDescriptor, Object?>(
        path: '/byteCount',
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
    var changes = AgentArtifactDescriptorPatch();
    if (previous.id != next.id) changes = changes.withId(next.id);
    if (previous.kind != next.kind) changes = changes.withKind(next.kind);
    if (previous.byteCount != next.byteCount)
      changes = changes.withByteCount(next.byteCount);
    return changes;
  }

  static ZorphyBoundaryResult<AgentArtifactDescriptorPatch> fromWire(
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

  static AgentArtifactDescriptor single({int seed = 0}) {
    return AgentArtifactDescriptor.fromTrusted(
      id: 'id-${seed}',
      kind: 'kind-${seed}',
      byteCount: seed % 97 + 567,
    );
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


/// Typed lenses over [AgentArtifactDescriptor] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentArtifactDescriptor.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentArtifactDescriptorLenses {
  const AgentArtifactDescriptorLenses();

  ZorphyLens<AgentArtifactDescriptor, String> get id =>
      const ZorphyLens<AgentArtifactDescriptor, String>(
        path: '/id',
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
        path: '/kind',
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
        path: '/byteCount',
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
        pointer: '/id',
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<AgentArtifactDescriptor, String> kind =
      ZorphyField<AgentArtifactDescriptor, String>(
        name: 'kind',
        jsonKey: 'kind',
        pointer: '/kind',
        get: _getKind,
        set: _setKind,
      );

  static const ZorphyField<AgentArtifactDescriptor, int> byteCount =
      ZorphyField<AgentArtifactDescriptor, int>(
        name: 'byteCount',
        jsonKey: 'byteCount',
        pointer: '/byteCount',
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
    implements ZorphyEntityDescriptor<AgentArtifactDescriptor> {
  const _AgentArtifactDescriptorDescriptor._();

  String get typeName {
    return 'AgentArtifactDescriptor';
  }

  Field<AgentArtifactDescriptor, Object?> get principalKeyField {
    return Field<AgentArtifactDescriptor, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    );
  }

  List<Field<AgentArtifactDescriptor, Object?>> get fields {
    return [
      Field<AgentArtifactDescriptor, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      Field<AgentArtifactDescriptor, Object?>(
        'kind',
        (entity) => entity.kind,
        (entity, value) => entity.copyWith(kind: value as String),
      ),
      Field<AgentArtifactDescriptor, Object?>(
        'byteCount',
        (entity) => entity.byteCount,
        (entity, value) => entity.copyWith(byteCount: value as int),
      ),
    ];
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
    Map<String, Object?> raw,
  ) {
    return AgentArtifactDescriptor.fromWire(raw);
  }

  Object principalKeyOf(AgentArtifactDescriptor entity) {
    return entity.id;
  }

  Field<AgentArtifactDescriptor, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  Set<String> conflictingPaths(
    ZorphyPatch<AgentArtifactDescriptor> a,
    ZorphyPatch<AgentArtifactDescriptor> b,
  ) {
    final mine = a.toWire().keys.toSet();
    final theirs = b.toWire().keys.toSet();
    return <String>{for (final key in mine.intersection(theirs)) '/$key'};
  }

  ZorphyPatch<AgentArtifactDescriptor> composePatches(
    ZorphyPatch<AgentArtifactDescriptor> base,
    ZorphyPatch<AgentArtifactDescriptor> next,
  ) {
    return base.compose(next);
  }
}
