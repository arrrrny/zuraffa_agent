// dart format width=80
part of 'agent_domain_state.zfa.dart';

// ignore_for_file: type=lint
final class AgentSessionDocumentDomainState
    implements ZorphyStateBase, ZorphyBoundedWireEncodable {
  const AgentSessionDocumentDomainState.fromTrusted({
    required this.featureState,
    required this.runPhase,
  });

  final ZfaFeatureState<AgentSessionDocument> featureState;

  final AgentRunPhase runPhase;

  static const AgentSessionDocumentDomainStateLenses lenses =
      AgentSessionDocumentDomainStateLenses();

  static const String featureStatePointer = '/featureState';

  static const String runPhasePointer = '/runPhase';

  AgentSessionDocumentDomainStateCopyWith get copyWith =>
      _AgentSessionDocumentDomainStateCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentSessionDocumentDomainState &&
        this.featureState == other.featureState &&
        this.runPhase == other.runPhase;
  }

  @override
  int get hashCode => Object.hashAll([featureState, runPhase]);

  @override
  String toString() =>
      'AgentSessionDocumentDomainState(featureState: ${featureState}, runPhase: ${runPhase})';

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
        if (!<String>{'featureState', 'runPhase'}.contains(key)) {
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
      return BoundaryErr<AgentSessionDocumentDomainState>(
        targetType: 'AgentSessionDocumentDomainState',
        violations: violations,
      );
    }
    return BoundaryOk<AgentSessionDocumentDomainState>(
      AgentSessionDocumentDomainState.fromTrusted(
        featureState: _featureState!,
        runPhase: _runPhase!,
      ),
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
    map['runPhase'] = this.runPhase.toWire(
      depth: depth + 1,
      maxDepth: maxDepth,
    );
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
    final separator = pointer.indexOf('/', 1);
    if (separator > 0) {
      final remainder = pointer.substring(separator);
      if (pointer.startsWith('/runPhase/')) {
        final nested = AgentRunPhase.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<AgentSessionDocumentDomainState, AgentRunPhase>(
          path: runPhasePointer,
          get: (root) => root.runPhase,
          set: (root, value) => root.copyWith(runPhase: value),
        ).then(nested);
      }
    }
    return switch (pointer) {
      featureStatePointer =>
        ZorphyLens<AgentSessionDocumentDomainState, Object?>(
          path: featureStatePointer,
          get: (root) => root.featureState,
          set: (root, value) => root.copyWith(
            featureState: value as ZfaFeatureState<AgentSessionDocument>,
          ),
        ),
      runPhasePointer => ZorphyLens<AgentSessionDocumentDomainState, Object?>(
        path: runPhasePointer,
        get: (root) => root.runPhase,
        set: (root, value) => root.copyWith(runPhase: value as AgentRunPhase),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentSessionDocumentDomainStateCopyWith {
  AgentSessionDocumentDomainState call({
    ZfaFeatureState<AgentSessionDocument>? featureState,
    AgentRunPhase? runPhase,
  });
}

final class _AgentSessionDocumentDomainStateCopyWith
    implements AgentSessionDocumentDomainStateCopyWith {
  const _AgentSessionDocumentDomainStateCopyWith(this._value);

  final AgentSessionDocumentDomainState _value;

  @override
  AgentSessionDocumentDomainState call({
    Object? featureState,
    Object? runPhase,
  }) {
    _value;
    return AgentSessionDocumentDomainState.fromTrusted(
      featureState: featureState == null
          ? _value.featureState
          : featureState as ZfaFeatureState<AgentSessionDocument>,
      runPhase: runPhase == null ? _value.runPhase : runPhase as AgentRunPhase,
    );
  }
}

final class AgentSessionDocumentDomainStatePatch
    implements ZorphyPatch<AgentSessionDocumentDomainState> {
  AgentSessionDocumentDomainStatePatch({
    PatchValue<ZfaFeatureState<AgentSessionDocument>> featureState =
        const PatchValue.unchanged(),
    PatchValue<AgentRunPhase> runPhase = const PatchValue.unchanged(),
  }) : featureState = featureState,
       runPhase = runPhase;

  final PatchValue<ZfaFeatureState<AgentSessionDocument>> featureState;

  final PatchValue<AgentRunPhase> runPhase;

  AgentSessionDocumentDomainStatePatch withFeatureState(
    ZfaFeatureState<AgentSessionDocument> value,
  ) {
    return AgentSessionDocumentDomainStatePatch(
      featureState: PatchValue.set(value),
      runPhase: this.runPhase,
    );
  }

  AgentSessionDocumentDomainStatePatch withRunPhase(AgentRunPhase value) {
    return AgentSessionDocumentDomainStatePatch(
      featureState: this.featureState,
      runPhase: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return featureState.isUnchanged && runPhase.isUnchanged;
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
    for (final pointer in this.runPhase.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocumentDomainState.runPhasePointer
            : '${AgentSessionDocumentDomainState.runPhasePointer}$pointer',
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
      runPhase: this.runPhase.isUnchanged
          ? target.runPhase
          : this.runPhase.valueOrNull,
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
      runPhase: next.runPhase.isUnchanged ? this.runPhase : next.runPhase,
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
      runPhase: this.runPhase.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.runPhase),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.featureState.isSet)
      wire['featureState'] = this.featureState.valueOrNull;
    if (this.runPhase.isSet)
      wire['runPhase'] = this.runPhase.valueOrNull?.toWire();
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
    final patch_runPhase = previous.runPhase != next.runPhase
        ? PatchValue<AgentRunPhase>.set(next.runPhase)
        : const PatchValue<AgentRunPhase>.unchanged();
    return AgentSessionDocumentDomainStatePatch(
      featureState: patch_featureState,
      runPhase: patch_runPhase,
    );
  }

  static ZorphyBoundaryResult<AgentSessionDocumentDomainStatePatch> fromWire(
    Map<String, Object?> raw,
  ) {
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
        runPhase: runPhaseValue ?? const PatchValue<AgentRunPhase>.unchanged(),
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

  ZorphyLens<AgentSessionDocumentDomainState, AgentRunPhase> get runPhase =>
      const ZorphyLens<AgentSessionDocumentDomainState, AgentRunPhase>(
        path: AgentSessionDocumentDomainState.runPhasePointer,
        get: _getRunPhase,
        set: _setRunPhase,
      );

  static AgentRunPhase _getRunPhase(AgentSessionDocumentDomainState root) =>
      root.runPhase;

  static AgentSessionDocumentDomainState _setRunPhase(
    AgentSessionDocumentDomainState root,
    AgentRunPhase value,
  ) => root.copyWith(runPhase: value);
}
