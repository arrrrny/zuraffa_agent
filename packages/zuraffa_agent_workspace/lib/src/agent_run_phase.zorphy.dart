// dart format width=80
part of 'agent_run_phase.dart';

// ignore_for_file: type=lint
final class AgentRunPhase
    implements ZorphyEntityBase<String>, ZorphyBoundedWireEncodable {
  const AgentRunPhase.fromTrusted({
    required this.id,
    required this.streamingText,
  });

  final String id;

  final String streamingText;

  static const AgentRunPhaseLenses lenses = AgentRunPhaseLenses();

  static const ZorphySingleKeyDescriptor<AgentRunPhase> descriptor =
      _AgentRunPhaseDescriptor._();

  static const String idPointer = '/id';

  static const String streamingTextPointer = '/streamingText';

  AgentRunPhaseCopyWith get copyWith => _AgentRunPhaseCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentRunPhase &&
        this.id == other.id &&
        this.streamingText == other.streamingText;
  }

  @override
  int get hashCode => Object.hashAll([id, streamingText]);

  @override
  String toString() =>
      'AgentRunPhase(id: ${id}, streamingText: ${streamingText})';

  String get principalKey => id;

  static ZorphyBoundaryResult<AgentRunPhase> fromWire(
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
      return BoundaryErr<AgentRunPhase>(
        targetType: 'AgentRunPhase',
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
        if (!<String>{'id', 'streamingText'}.contains(key)) {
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
    final Object? raw_streamingText = rawMap['streamingText'];
    final String? _streamingText = _boundaryAs<String>(
      raw_streamingText,
      streamingTextPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentRunPhase>(
        targetType: 'AgentRunPhase',
        violations: violations,
      );
    }
    return BoundaryOk<AgentRunPhase>(
      AgentRunPhase.fromTrusted(id: _id!, streamingText: _streamingText!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentRunPhase',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['streamingText'] = this.streamingText;
    return map;
  }

  static ZorphyBoundaryResult<AgentRunPhase> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentRunPhase.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentRunPhase].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentRunPhase, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      idPointer => ZorphyLens<AgentRunPhase, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      streamingTextPointer => ZorphyLens<AgentRunPhase, Object?>(
        path: streamingTextPointer,
        get: (root) => root.streamingText,
        set: (root, value) => root.copyWith(streamingText: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentRunPhaseCopyWith {
  AgentRunPhase call({String? id, String? streamingText});
}

final class _AgentRunPhaseCopyWith implements AgentRunPhaseCopyWith {
  const _AgentRunPhaseCopyWith(this._value);

  final AgentRunPhase _value;

  @override
  AgentRunPhase call({Object? id, Object? streamingText}) {
    _value;
    return AgentRunPhase.fromTrusted(
      id: id == null ? _value.id : id as String,
      streamingText: streamingText == null
          ? _value.streamingText
          : streamingText as String,
    );
  }
}

final class AgentRunPhasePatch implements ZorphyPatch<AgentRunPhase> {
  AgentRunPhasePatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<String> streamingText = const PatchValue.unchanged(),
  }) : id = id,
       streamingText = streamingText;

  final PatchValue<String> id;

  final PatchValue<String> streamingText;

  AgentRunPhasePatch withId(String value) {
    return AgentRunPhasePatch(
      id: PatchValue.set(value),
      streamingText: this.streamingText,
    );
  }

  AgentRunPhasePatch withStreamingText(String value) {
    return AgentRunPhasePatch(
      id: this.id,
      streamingText: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged && streamingText.isUnchanged;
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
            ? AgentRunPhase.idPointer
            : '${AgentRunPhase.idPointer}$pointer',
      );
    }
    for (final pointer in this.streamingText.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentRunPhase.streamingTextPointer
            : '${AgentRunPhase.streamingTextPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  AgentRunPhase apply(covariant AgentRunPhase target) {
    if (isEmpty) return target;
    return target.copyWith(
      id: this.id.isUnchanged ? target.id : this.id.valueOrNull,
      streamingText: this.streamingText.isUnchanged
          ? target.streamingText
          : this.streamingText.valueOrNull,
    );
  }

  @override
  AgentRunPhasePatch compose(ZorphyPatch<AgentRunPhase> next) {
    if (next.isEmpty) return this;
    if (next is! AgentRunPhasePatch) {
      throw ArgumentError.value(
        next,
        'next',
        'AgentRunPhasePatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return AgentRunPhasePatch(
      id: next.id.isUnchanged ? this.id : next.id,
      streamingText: next.streamingText.isUnchanged
          ? this.streamingText
          : next.streamingText,
    );
  }

  @override
  AgentRunPhasePatch invert(AgentRunPhase before) {
    return AgentRunPhasePatch(
      id: this.id.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.id),
      streamingText: this.streamingText.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.streamingText),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.id.isSet) wire['id'] = this.id.valueOrNull;
    if (this.streamingText.isSet)
      wire['streamingText'] = this.streamingText.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'AgentRunPhase',
      'patchKind': 'AgentRunPhase',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static AgentRunPhasePatch diff(AgentRunPhase previous, AgentRunPhase next) {
    if (identical(previous, next)) return AgentRunPhasePatch();
    final patch_id = previous.id != next.id
        ? PatchValue<String>.set(next.id)
        : const PatchValue<String>.unchanged();
    final patch_streamingText = previous.streamingText != next.streamingText
        ? PatchValue<String>.set(next.streamingText)
        : const PatchValue<String>.unchanged();
    return AgentRunPhasePatch(id: patch_id, streamingText: patch_streamingText);
  }

  static ZorphyBoundaryResult<AgentRunPhasePatch> fromWire(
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
    PatchValue<String>? streamingTextValue;
    if (ops != null && ops.containsKey('streamingText')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['streamingText'],
        '$prefix/streamingText',
        violations,
      );
      streamingTextValue = (() {
        final streamingTextDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/streamingText',
          violations,
        );
        return streamingTextDecoded == null
            ? null
            : PatchValue<String>.set(streamingTextDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentRunPhasePatch>(
        targetType: 'AgentRunPhasePatch',
        violations: violations,
      );
    }
    return BoundaryOk<AgentRunPhasePatch>(
      AgentRunPhasePatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        streamingText:
            streamingTextValue ?? const PatchValue<String>.unchanged(),
      ),
    );
  }
}

class AgentRunPhaseMockData {
  AgentRunPhaseMockData._();

  static AgentRunPhase single({int seed = 0, int depth = 0}) {
    return AgentRunPhase.fromTrusted(
      id: 'id-${seed}',
      streamingText: 'streamingtext-${seed}',
    );
  }

  static AgentRunPhase? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentRunPhase> list({int count = 10}) {
    return List<AgentRunPhase>.generate(count, (index) => single(seed: index));
  }

  static AgentRunPhasePatch samplePatch() {
    var patch = AgentRunPhasePatch();
    patch = patch.withId('id-${0}');
    patch = patch.withStreamingText('streamingtext-${0}');
    return patch;
  }
}

class AgentRunPhaseWireFixtures {
  AgentRunPhaseWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentRunPhaseMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('streamingText'));
    maps.add(Map<String, Object?>.of(base)..['streamingText'] = 12345);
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

/// Typed lenses over [AgentRunPhase] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentRunPhase.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentRunPhaseLenses {
  const AgentRunPhaseLenses();

  ZorphyLens<AgentRunPhase, String> get id =>
      const ZorphyLens<AgentRunPhase, String>(
        path: AgentRunPhase.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(AgentRunPhase root) => root.id;

  static AgentRunPhase _setId(AgentRunPhase root, String value) =>
      root.copyWith(id: value);

  ZorphyLens<AgentRunPhase, String> get streamingText =>
      const ZorphyLens<AgentRunPhase, String>(
        path: AgentRunPhase.streamingTextPointer,
        get: _getStreamingText,
        set: _setStreamingText,
      );

  static String _getStreamingText(AgentRunPhase root) => root.streamingText;

  static AgentRunPhase _setStreamingText(AgentRunPhase root, String value) =>
      root.copyWith(streamingText: value);
}

/// Typed field descriptors over [AgentRunPhase] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentRunPhaseFields.all`.
abstract final class AgentRunPhaseFields {
  static const ZorphyField<AgentRunPhase, String> id =
      ZorphyField<AgentRunPhase, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: AgentRunPhase.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<AgentRunPhase, String> streamingText =
      ZorphyField<AgentRunPhase, String>(
        name: 'streamingText',
        jsonKey: 'streamingText',
        pointer: AgentRunPhase.streamingTextPointer,
        get: _getStreamingText,
        set: _setStreamingText,
      );

  static final List<ZorphyField<AgentRunPhase, Object?>> all =
      List.unmodifiable([id.asObject, streamingText.asObject]);

  static String _getId(AgentRunPhase root) => root.id;

  static AgentRunPhase _setId(AgentRunPhase root, String value) =>
      root.copyWith(id: value);

  static String _getStreamingText(AgentRunPhase root) => root.streamingText;

  static AgentRunPhase _setStreamingText(AgentRunPhase root, String value) =>
      root.copyWith(streamingText: value);
}

/// The reflection-free descriptor for [AgentRunPhase] (issue #251).
final class _AgentRunPhaseDescriptor
    implements
        ZorphySingleKeyDescriptor<AgentRunPhase>,
        ZorphyPatchWireDecodable<AgentRunPhase>,
        ZorphyKeyMapDigestible<AgentRunPhase>,
        ZorphySingleKeyDigestible<AgentRunPhase> {
  const _AgentRunPhaseDescriptor._();

  String get typeName {
    return 'AgentRunPhase';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<Field<AgentRunPhase, Object?>> get principalKeyFields {
    return [
      Field<AgentRunPhase, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
    ];
  }

  Field<AgentRunPhase, Object?> get principalKeyField {
    return principalKeyFields.single;
  }

  Map<String, Object?> encodeKey(AgentRunPhase entity) {
    return <String, Object?>{'id': entity.id};
  }

  ZorphyBoundaryResult<void> validateKey(AgentRunPhase entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'AgentRunPhase',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(AgentRunPhase entity) {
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

  Object? keyComponent(AgentRunPhase entity, String field) {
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
          path: AgentRunPhase.idPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'AgentRunPhase',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk(c0 as String);
  }

  List<Field<AgentRunPhase, Object?>> get fields {
    return [
      Field<AgentRunPhase, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      Field<AgentRunPhase, Object?>(
        'streamingText',
        (entity) => entity.streamingText,
        (entity, value) => entity.copyWith(streamingText: value as String),
      ),
    ];
  }

  List<ZorphyIndex<AgentRunPhase>> get indexes {
    return const <ZorphyIndex<AgentRunPhase>>[];
  }

  ZorphyPatch<AgentRunPhase> diff(AgentRunPhase previous, AgentRunPhase next) {
    return AgentRunPhasePatch.diff(previous, next);
  }

  AgentRunPhase applyPatch(
    AgentRunPhase entity,
    ZorphyPatch<AgentRunPhase> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(AgentRunPhase entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentRunPhase> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentRunPhase.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<AgentRunPhase>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return AgentRunPhasePatch.fromWire(raw)
        .fold<ZorphyBoundaryResult<ZorphyPatch<AgentRunPhase>>>(
          (value) => BoundaryOk<ZorphyPatch<AgentRunPhase>>(value),
          (error) => BoundaryErr<ZorphyPatch<AgentRunPhase>>(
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

  Object principalKeyOf(AgentRunPhase entity) {
    return entity.id;
  }

  Field<AgentRunPhase, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  Set<String> conflictingPaths(
    ZorphyPatch<AgentRunPhase> a,
    ZorphyPatch<AgentRunPhase> b,
  ) {
    final mine = a.toWire().keys.toSet();
    final theirs = b.toWire().keys.toSet();
    return <String>{for (final key in mine.intersection(theirs)) '/$key'};
  }

  ZorphyPatch<AgentRunPhase> composePatches(
    ZorphyPatch<AgentRunPhase> base,
    ZorphyPatch<AgentRunPhase> next,
  ) {
    return base.compose(next);
  }
}
