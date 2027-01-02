// dart format width=80
part of 'agent_domain_state.zfa.dart';

// ignore_for_file: type=lint
final class AgentSessionDocumentDomainState
    implements ZorphyStateBase, ZorphyBoundedWireEncodable {
  const AgentSessionDocumentDomainState.fromTrusted({
    required this.featureState,
  });

  final ZfaFeatureState<AgentSessionDocument> featureState;

  static const AgentSessionDocumentDomainStateLenses lenses =
      AgentSessionDocumentDomainStateLenses();

  static const String featureStatePointer = '/featureState';

  AgentSessionDocumentDomainStateCopyWith get copyWith =>
      _AgentSessionDocumentDomainStateCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentSessionDocumentDomainState &&
        this.featureState == other.featureState;
  }

  @override
  int get hashCode => Object.hashAll([featureState]);

  @override
  String toString() =>
      'AgentSessionDocumentDomainState(featureState: ${featureState})';

  static ZorphyBoundaryResult<AgentSessionDocumentDomainState> fromWire(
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
      return BoundaryErr<AgentSessionDocumentDomainState>(
        targetType: 'AgentSessionDocumentDomainState',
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
        if (!<String>{'featureState'}.contains(key)) {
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
    final Object? raw_featureState = rawMap['featureState'];
    final ZfaFeatureState<AgentSessionDocument>? _featureState =
        _boundaryAs<ZfaFeatureState<AgentSessionDocument>>(
          raw_featureState,
          featureStatePointer,
          violations,
        );
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentSessionDocumentDomainState>(
        targetType: 'AgentSessionDocumentDomainState',
        violations: violations,
      );
    }
    return BoundaryOk<AgentSessionDocumentDomainState>(
      AgentSessionDocumentDomainState.fromTrusted(featureState: _featureState!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentSessionDocumentDomainState',
      );
    }
    final map = <String, Object?>{};
    map['featureState'] = this.featureState;
    return map;
  }

  static ZorphyBoundaryResult<AgentSessionDocumentDomainState> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentSessionDocumentDomainState.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentSessionDocumentDomainState].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentSessionDocumentDomainState, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      featureStatePointer =>
        ZorphyLens<AgentSessionDocumentDomainState, Object?>(
          path: featureStatePointer,
          get: (root) => root.featureState,
          set: (root, value) => root.copyWith(
            featureState: value as ZfaFeatureState<AgentSessionDocument>,
          ),
        ),
      _ => null,
    };
  }
}

abstract interface class AgentSessionDocumentDomainStateCopyWith {
  AgentSessionDocumentDomainState call({
    ZfaFeatureState<AgentSessionDocument>? featureState,
  });
}

final class _AgentSessionDocumentDomainStateCopyWith
    implements AgentSessionDocumentDomainStateCopyWith {
  const _AgentSessionDocumentDomainStateCopyWith(this._value);

  final AgentSessionDocumentDomainState _value;

  @override
  AgentSessionDocumentDomainState call({Object? featureState}) {
    _value;
    return AgentSessionDocumentDomainState.fromTrusted(
      featureState: featureState == null
          ? _value.featureState
          : featureState as ZfaFeatureState<AgentSessionDocument>,
    );
  }
}

final class AgentSessionDocumentDomainStatePatch
    implements ZorphyPatch<AgentSessionDocumentDomainState> {
  AgentSessionDocumentDomainStatePatch({
    PatchValue<ZfaFeatureState<AgentSessionDocument>> featureState =
        const PatchValue.unchanged(),
  }) : featureState = featureState;

  final PatchValue<ZfaFeatureState<AgentSessionDocument>> featureState;

  AgentSessionDocumentDomainStatePatch withFeatureState(
    ZfaFeatureState<AgentSessionDocument> value,
  ) {
    return AgentSessionDocumentDomainStatePatch(
      featureState: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return featureState.isUnchanged;
  }

  @override
  bool get isNotEmpty {
    return !isEmpty;
  }

  @override
  Set<String> get changedPaths {
    final paths = <String>{};
    for (final pointer in this.featureState.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocumentDomainState.featureStatePointer
            : '${AgentSessionDocumentDomainState.featureStatePointer}$pointer',
      );
    }
    return paths;
  }

  @override
  AgentSessionDocumentDomainState apply(
    covariant AgentSessionDocumentDomainState target,
  ) {
    if (isEmpty) return target;
    return target.copyWith(
      featureState: this.featureState.isUnchanged
          ? target.featureState
          : this.featureState.valueOrNull,
    );
  }

  @override
  AgentSessionDocumentDomainStatePatch compose(
    ZorphyPatch<AgentSessionDocumentDomainState> next,
  ) {
    if (next.isEmpty) return this;
    if (next is! AgentSessionDocumentDomainStatePatch) {
      throw ArgumentError.value(
        next,
        'next',
        'AgentSessionDocumentDomainStatePatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return AgentSessionDocumentDomainStatePatch(
      featureState: next.featureState.isUnchanged
          ? this.featureState
          : next.featureState,
    );
  }

  @override
  AgentSessionDocumentDomainStatePatch invert(
    AgentSessionDocumentDomainState before,
  ) {
    return AgentSessionDocumentDomainStatePatch(
      featureState: this.featureState.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.featureState),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.featureState.isSet)
      wire['featureState'] = this.featureState.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'AgentSessionDocumentDomainState',
      'patchKind': 'AgentSessionDocumentDomainState',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static AgentSessionDocumentDomainStatePatch diff(
    AgentSessionDocumentDomainState previous,
    AgentSessionDocumentDomainState next,
  ) {
    if (identical(previous, next))
      return AgentSessionDocumentDomainStatePatch();
    final patch_featureState = previous.featureState != next.featureState
        ? PatchValue<ZfaFeatureState<AgentSessionDocument>>.set(
            next.featureState,
          )
        : const PatchValue<ZfaFeatureState<AgentSessionDocument>>.unchanged();
    return AgentSessionDocumentDomainStatePatch(
      featureState: patch_featureState,
    );
  }

  static ZorphyBoundaryResult<AgentSessionDocumentDomainStatePatch> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    final ops = ZorphyPatchWire.opsOf(raw, '', violations);
    final prefix = ZorphyPatchWire.opsPathOf(raw);
    PatchValue<ZfaFeatureState<AgentSessionDocument>>? featureStateValue;
    if (ops != null && ops.containsKey('featureState')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['featureState'],
        '$prefix/featureState',
        violations,
      );
      featureStateValue = (() {
        final featureStateDecoded =
            ZorphyPatchWire.as<ZfaFeatureState<AgentSessionDocument>>(
              rawValue,
              '$prefix/featureState',
              violations,
            );
        return featureStateDecoded == null
            ? null
            : PatchValue<ZfaFeatureState<AgentSessionDocument>>.set(
                featureStateDecoded,
              );
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentSessionDocumentDomainStatePatch>(
        targetType: 'AgentSessionDocumentDomainStatePatch',
        violations: violations,
      );
    }
    return BoundaryOk<AgentSessionDocumentDomainStatePatch>(
      AgentSessionDocumentDomainStatePatch(
        featureState:
            featureStateValue ??
            const PatchValue<ZfaFeatureState<AgentSessionDocument>>.unchanged(),
      ),
    );
  }
}

class AgentSessionDocumentDomainStateMockData {
  AgentSessionDocumentDomainStateMockData._();

  static AgentSessionDocumentDomainState single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'AgentSessionDocumentDomainStateMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    throw UnsupportedError(
      'AgentSessionDocumentDomainStateMockData has no seedable value: featureState is ZfaFeatureState<AgentSessionDocument>, which this emitter cannot seed',
    );
  }

  static AgentSessionDocumentDomainState? maybeSingle({
    int seed = 0,
    int depth = 0,
  }) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentSessionDocumentDomainState> list({int count = 10}) {
    return List<AgentSessionDocumentDomainState>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentSessionDocumentDomainStateWireFixtures {
  AgentSessionDocumentDomainStateWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentSessionDocumentDomainStateMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('featureState'));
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

/// Typed lenses over [AgentSessionDocumentDomainState] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentSessionDocumentDomainState.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentSessionDocumentDomainStateLenses {
  const AgentSessionDocumentDomainStateLenses();

  ZorphyLens<
    AgentSessionDocumentDomainState,
    ZfaFeatureState<AgentSessionDocument>
  >
  get featureState =>
      const ZorphyLens<
        AgentSessionDocumentDomainState,
        ZfaFeatureState<AgentSessionDocument>
      >(
        path: AgentSessionDocumentDomainState.featureStatePointer,
        get: _getFeatureState,
        set: _setFeatureState,
      );

  static ZfaFeatureState<AgentSessionDocument> _getFeatureState(
    AgentSessionDocumentDomainState root,
  ) => root.featureState;

  static AgentSessionDocumentDomainState _setFeatureState(
    AgentSessionDocumentDomainState root,
    ZfaFeatureState<AgentSessionDocument> value,
  ) => root.copyWith(featureState: value);
}
