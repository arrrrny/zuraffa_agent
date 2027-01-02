// dart format width=80
part of 'mock_scenario_policy.dart';

// ignore_for_file: type=lint
sealed class MockScenarioPolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const MockScenarioPolicy();

  static const ZorphyValueDescriptor<MockScenarioPolicy> descriptor =
      _MockScenarioPolicyDescriptor._();

  static const String messagePointer = '/message';

  static const String reasonPointer = '/reason';

  static const String turnsPointer = '/turns';

  static const String afterCommitPointer = '/afterCommit';

  static ZorphyBoundaryResult<MockScenarioPolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['policy'];
    if (tag is String) {
      switch (tag) {
        case 'nominal_scenario':
          return NominalScenario.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<MockScenarioPolicy>>(
            (value) => BoundaryOk<MockScenarioPolicy>(value),
            (error) => BoundaryErr<MockScenarioPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'failing_scenario':
          return FailingScenario.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<MockScenarioPolicy>>(
            (value) => BoundaryOk<MockScenarioPolicy>(value),
            (error) => BoundaryErr<MockScenarioPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'corrupt_boundary_scenario':
          return CorruptBoundaryScenario.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<MockScenarioPolicy>>(
            (value) => BoundaryOk<MockScenarioPolicy>(value),
            (error) => BoundaryErr<MockScenarioPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'crash_after_scenario':
          return CrashAfterScenario.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<MockScenarioPolicy>>(
            (value) => BoundaryOk<MockScenarioPolicy>(value),
            (error) => BoundaryErr<MockScenarioPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<MockScenarioPolicy>(
      targetType: 'MockScenarioPolicy',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/policy',
          expected: 'String (one of: nominal_scenario, failing_scenario, corrupt_boundary_scenario, crash_after_scenario)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64});
  static ZorphyBoundaryResult<MockScenarioPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return MockScenarioPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [MockScenarioPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<MockScenarioPolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<MockScenarioPolicy, Object?>(
        path: messagePointer,
        get: (root) => switch (root) {
          FailingScenario _node => _node.message,
          _ => null,
        },
        set: (root, value) => switch (root) {
          FailingScenario _node => _node.copyWith(message: value as String),
          _ => root,
        },
      ),
      reasonPointer => ZorphyLens<MockScenarioPolicy, Object?>(
        path: reasonPointer,
        get: (root) => switch (root) {
          CorruptBoundaryScenario _node => _node.reason,
          _ => null,
        },
        set: (root, value) => switch (root) {
          CorruptBoundaryScenario _node => _node.copyWith(
            reason: value as String,
          ),
          _ => root,
        },
      ),
      turnsPointer => ZorphyLens<MockScenarioPolicy, Object?>(
        path: turnsPointer,
        get: (root) => switch (root) {
          CrashAfterScenario _node => _node.turns,
          _ => null,
        },
        set: (root, value) => switch (root) {
          CrashAfterScenario _node => _node.copyWith(turns: value as int),
          _ => root,
        },
      ),
      afterCommitPointer => ZorphyLens<MockScenarioPolicy, Object?>(
        path: afterCommitPointer,
        get: (root) => switch (root) {
          CrashAfterScenario _node => _node.afterCommit,
          _ => null,
        },
        set: (root, value) => switch (root) {
          CrashAfterScenario _node => _node.copyWith(
            afterCommit: value as bool,
          ),
          _ => root,
        },
      ),
      _ => null,
    };
  }
}

final class NominalScenario extends MockScenarioPolicy
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const NominalScenario.fromTrusted();

  const NominalScenario();

  static const ZorphyValueDescriptor<NominalScenario> descriptor =
      _NominalScenarioDescriptor._();

  NominalScenarioCopyWith get copyWith => _NominalScenarioCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NominalScenario;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'NominalScenario';

  static ZorphyBoundaryResult<NominalScenario> fromWire(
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
      return BoundaryErr<NominalScenario>(
        targetType: 'NominalScenario',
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
        if (!<String>{'policy'}.contains(key)) {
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
    if (violations.isNotEmpty) {
      return BoundaryErr<NominalScenario>(
        targetType: 'NominalScenario',
        violations: violations,
      );
    }
    return BoundaryOk<NominalScenario>(NominalScenario.fromTrusted());
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding NominalScenario',
      );
    }
    final map = <String, Object?>{'policy': 'nominal_scenario'};
    return map;
  }

  static ZorphyBoundaryResult<NominalScenario> fromJson(
    Map<String, dynamic> json,
  ) {
    return NominalScenario.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [NominalScenario].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<NominalScenario, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      _ => null,
    };
  }
}

abstract interface class NominalScenarioCopyWith {
  NominalScenario call();
}

final class _NominalScenarioCopyWith implements NominalScenarioCopyWith {
  const _NominalScenarioCopyWith(this._value);

  final NominalScenario _value;

  @override
  NominalScenario call() {
    _value;
    return NominalScenario.fromTrusted();
  }
}

final class FailingScenario extends MockScenarioPolicy
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const FailingScenario.fromTrusted({required this.message});

  final String message;

  static const FailingScenarioLenses lenses = FailingScenarioLenses();

  static const ZorphyValueDescriptor<FailingScenario> descriptor =
      _FailingScenarioDescriptor._();

  static const String messagePointer = '/message';

  FailingScenarioCopyWith get copyWith => _FailingScenarioCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FailingScenario && this.message == other.message;
  }

  @override
  int get hashCode => Object.hashAll([message]);

  @override
  String toString() => 'FailingScenario(message: ${message})';

  static ZorphyBoundaryResult<FailingScenario> fromWire(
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
      return BoundaryErr<FailingScenario>(
        targetType: 'FailingScenario',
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
        if (!<String>{'message', 'policy'}.contains(key)) {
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
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<FailingScenario>(
        targetType: 'FailingScenario',
        violations: violations,
      );
    }
    return BoundaryOk<FailingScenario>(
      FailingScenario.fromTrusted(message: _message!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding FailingScenario',
      );
    }
    final map = <String, Object?>{'policy': 'failing_scenario'};
    map['message'] = this.message;
    return map;
  }

  static ZorphyBoundaryResult<FailingScenario> fromJson(
    Map<String, dynamic> json,
  ) {
    return FailingScenario.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [FailingScenario].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<FailingScenario, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<FailingScenario, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class FailingScenarioCopyWith {
  FailingScenario call({String? message});
}

final class _FailingScenarioCopyWith implements FailingScenarioCopyWith {
  const _FailingScenarioCopyWith(this._value);

  final FailingScenario _value;

  @override
  FailingScenario call({Object? message}) {
    _value;
    return FailingScenario.fromTrusted(
      message: message == null ? _value.message : message as String,
    );
  }
}

final class CorruptBoundaryScenario extends MockScenarioPolicy
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const CorruptBoundaryScenario.fromTrusted({required this.reason});

  final String reason;

  static const CorruptBoundaryScenarioLenses lenses =
      CorruptBoundaryScenarioLenses();

  static const ZorphyValueDescriptor<CorruptBoundaryScenario> descriptor =
      _CorruptBoundaryScenarioDescriptor._();

  static const String reasonPointer = '/reason';

  CorruptBoundaryScenarioCopyWith get copyWith =>
      _CorruptBoundaryScenarioCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CorruptBoundaryScenario && this.reason == other.reason;
  }

  @override
  int get hashCode => Object.hashAll([reason]);

  @override
  String toString() => 'CorruptBoundaryScenario(reason: ${reason})';

  static ZorphyBoundaryResult<CorruptBoundaryScenario> fromWire(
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
      return BoundaryErr<CorruptBoundaryScenario>(
        targetType: 'CorruptBoundaryScenario',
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
        if (!<String>{'reason', 'policy'}.contains(key)) {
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
    final Object? raw_reason = rawMap['reason'];
    final String? _reason = _boundaryAs<String>(
      raw_reason,
      reasonPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<CorruptBoundaryScenario>(
        targetType: 'CorruptBoundaryScenario',
        violations: violations,
      );
    }
    return BoundaryOk<CorruptBoundaryScenario>(
      CorruptBoundaryScenario.fromTrusted(reason: _reason!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding CorruptBoundaryScenario',
      );
    }
    final map = <String, Object?>{'policy': 'corrupt_boundary_scenario'};
    map['reason'] = this.reason;
    return map;
  }

  static ZorphyBoundaryResult<CorruptBoundaryScenario> fromJson(
    Map<String, dynamic> json,
  ) {
    return CorruptBoundaryScenario.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [CorruptBoundaryScenario].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<CorruptBoundaryScenario, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      reasonPointer => ZorphyLens<CorruptBoundaryScenario, Object?>(
        path: reasonPointer,
        get: (root) => root.reason,
        set: (root, value) => root.copyWith(reason: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class CorruptBoundaryScenarioCopyWith {
  CorruptBoundaryScenario call({String? reason});
}

final class _CorruptBoundaryScenarioCopyWith
    implements CorruptBoundaryScenarioCopyWith {
  const _CorruptBoundaryScenarioCopyWith(this._value);

  final CorruptBoundaryScenario _value;

  @override
  CorruptBoundaryScenario call({Object? reason}) {
    _value;
    return CorruptBoundaryScenario.fromTrusted(
      reason: reason == null ? _value.reason : reason as String,
    );
  }
}

final class CrashAfterScenario extends MockScenarioPolicy
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const CrashAfterScenario.fromTrusted({
    required this.turns,
    required this.afterCommit,
  });

  final int turns;

  final bool afterCommit;

  static const CrashAfterScenarioLenses lenses = CrashAfterScenarioLenses();

  static const ZorphyValueDescriptor<CrashAfterScenario> descriptor =
      _CrashAfterScenarioDescriptor._();

  static const String turnsPointer = '/turns';

  static const String afterCommitPointer = '/afterCommit';

  CrashAfterScenarioCopyWith get copyWith => _CrashAfterScenarioCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CrashAfterScenario &&
        this.turns == other.turns &&
        this.afterCommit == other.afterCommit;
  }

  @override
  int get hashCode => Object.hashAll([turns, afterCommit]);

  @override
  String toString() =>
      'CrashAfterScenario(turns: ${turns}, afterCommit: ${afterCommit})';

  static ZorphyBoundaryResult<CrashAfterScenario> fromWire(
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
      return BoundaryErr<CrashAfterScenario>(
        targetType: 'CrashAfterScenario',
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
        if (!<String>{'turns', 'afterCommit', 'policy'}.contains(key)) {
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
    final Object? raw_turns = rawMap['turns'];
    final int? _turns = _boundaryAs<int>(raw_turns, turnsPointer, violations);
    final Object? raw_afterCommit = rawMap['afterCommit'];
    final bool? _afterCommit = _boundaryAs<bool>(
      raw_afterCommit,
      afterCommitPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<CrashAfterScenario>(
        targetType: 'CrashAfterScenario',
        violations: violations,
      );
    }
    return BoundaryOk<CrashAfterScenario>(
      CrashAfterScenario.fromTrusted(
        turns: _turns!,
        afterCommit: _afterCommit!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding CrashAfterScenario',
      );
    }
    final map = <String, Object?>{'policy': 'crash_after_scenario'};
    map['turns'] = this.turns;
    map['afterCommit'] = this.afterCommit;
    return map;
  }

  static ZorphyBoundaryResult<CrashAfterScenario> fromJson(
    Map<String, dynamic> json,
  ) {
    return CrashAfterScenario.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [CrashAfterScenario].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<CrashAfterScenario, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      turnsPointer => ZorphyLens<CrashAfterScenario, Object?>(
        path: turnsPointer,
        get: (root) => root.turns,
        set: (root, value) => root.copyWith(turns: value as int),
      ),
      afterCommitPointer => ZorphyLens<CrashAfterScenario, Object?>(
        path: afterCommitPointer,
        get: (root) => root.afterCommit,
        set: (root, value) => root.copyWith(afterCommit: value as bool),
      ),
      _ => null,
    };
  }
}

abstract interface class CrashAfterScenarioCopyWith {
  CrashAfterScenario call({int? turns, bool? afterCommit});
}

final class _CrashAfterScenarioCopyWith implements CrashAfterScenarioCopyWith {
  const _CrashAfterScenarioCopyWith(this._value);

  final CrashAfterScenario _value;

  @override
  CrashAfterScenario call({Object? turns, Object? afterCommit}) {
    _value;
    return CrashAfterScenario.fromTrusted(
      turns: turns == null ? _value.turns : turns as int,
      afterCommit: afterCommit == null
          ? _value.afterCommit
          : afterCommit as bool,
    );
  }
}

class MockScenarioPolicyMockData {
  MockScenarioPolicyMockData._();

  static MockScenarioPolicy single({int seed = 0, int depth = 0}) {
    return switch (seed % 4) {
      0 => NominalScenarioMockData.single(seed: seed, depth: depth),
      1 => FailingScenarioMockData.single(seed: seed, depth: depth),
      2 => CorruptBoundaryScenarioMockData.single(seed: seed, depth: depth),
      3 => CrashAfterScenarioMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static MockScenarioPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<MockScenarioPolicy> list({int count = 10}) {
    return List<MockScenarioPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class MockScenarioPolicyWireFixtures {
  MockScenarioPolicyWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return MockScenarioPolicyMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(
      Map<String, Object?>.of(base)..remove('policy'),
    ); // missing discriminator
    maps.add(
      Map<String, Object?>.of(base)..['policy'] = '__unknown_discriminator__',
    ); // unknown discriminator
    final base1 = validMap(seed: 1);
    maps.add(Map<String, Object?>.of(base1)..remove('message'));
    maps.add(Map<String, Object?>.of(base1)..['message'] = 12345);
    final base2 = validMap(seed: 2);
    maps.add(Map<String, Object?>.of(base2)..remove('reason'));
    maps.add(Map<String, Object?>.of(base2)..['reason'] = 12345);
    final base3 = validMap(seed: 3);
    maps.add(Map<String, Object?>.of(base3)..remove('turns'));
    maps.add(Map<String, Object?>.of(base3)..['turns'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base3)..remove('afterCommit'));
    maps.add(Map<String, Object?>.of(base3)..['afterCommit'] = 'not-a-bool');
    return maps;
  }
}

class NominalScenarioMockData {
  NominalScenarioMockData._();

  static NominalScenario single({int seed = 0, int depth = 0}) {
    return const NominalScenario();
  }

  static NominalScenario? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<NominalScenario> list({int count = 10}) {
    return List<NominalScenario>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class NominalScenarioWireFixtures {
  NominalScenarioWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return NominalScenarioMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final maps = <Map<String, Object?>>[];
    return maps;
  }
}

class FailingScenarioMockData {
  FailingScenarioMockData._();

  static FailingScenario single({int seed = 0, int depth = 0}) {
    return FailingScenario.fromTrusted(message: 'message-${seed}');
  }

  static FailingScenario? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<FailingScenario> list({int count = 10}) {
    return List<FailingScenario>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class FailingScenarioWireFixtures {
  FailingScenarioWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return FailingScenarioMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    return maps;
  }
}

class CorruptBoundaryScenarioMockData {
  CorruptBoundaryScenarioMockData._();

  static CorruptBoundaryScenario single({int seed = 0, int depth = 0}) {
    return CorruptBoundaryScenario.fromTrusted(reason: 'reason-${seed}');
  }

  static CorruptBoundaryScenario? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CorruptBoundaryScenario> list({int count = 10}) {
    return List<CorruptBoundaryScenario>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CorruptBoundaryScenarioWireFixtures {
  CorruptBoundaryScenarioWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CorruptBoundaryScenarioMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('reason'));
    maps.add(Map<String, Object?>.of(base)..['reason'] = 12345);
    return maps;
  }
}

class CrashAfterScenarioMockData {
  CrashAfterScenarioMockData._();

  static CrashAfterScenario single({int seed = 0, int depth = 0}) {
    return CrashAfterScenario.fromTrusted(
      turns: seed % 97 + 62,
      afterCommit: (seed + 427) % 2 == 0,
    );
  }

  static CrashAfterScenario? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CrashAfterScenario> list({int count = 10}) {
    return List<CrashAfterScenario>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CrashAfterScenarioWireFixtures {
  CrashAfterScenarioWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CrashAfterScenarioMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('turns'));
    maps.add(Map<String, Object?>.of(base)..['turns'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('afterCommit'));
    maps.add(Map<String, Object?>.of(base)..['afterCommit'] = 'not-a-bool');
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

/// Typed lenses over [FailingScenario] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `FailingScenario.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class FailingScenarioLenses {
  const FailingScenarioLenses();

  ZorphyLens<FailingScenario, String> get message =>
      const ZorphyLens<FailingScenario, String>(
        path: FailingScenario.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(FailingScenario root) => root.message;

  static FailingScenario _setMessage(FailingScenario root, String value) =>
      root.copyWith(message: value);
}

/// Typed lenses over [CorruptBoundaryScenario] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `CorruptBoundaryScenario.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class CorruptBoundaryScenarioLenses {
  const CorruptBoundaryScenarioLenses();

  ZorphyLens<CorruptBoundaryScenario, String> get reason =>
      const ZorphyLens<CorruptBoundaryScenario, String>(
        path: CorruptBoundaryScenario.reasonPointer,
        get: _getReason,
        set: _setReason,
      );

  static String _getReason(CorruptBoundaryScenario root) => root.reason;

  static CorruptBoundaryScenario _setReason(
    CorruptBoundaryScenario root,
    String value,
  ) => root.copyWith(reason: value);
}

/// Typed lenses over [CrashAfterScenario] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `CrashAfterScenario.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class CrashAfterScenarioLenses {
  const CrashAfterScenarioLenses();

  ZorphyLens<CrashAfterScenario, int> get turns =>
      const ZorphyLens<CrashAfterScenario, int>(
        path: CrashAfterScenario.turnsPointer,
        get: _getTurns,
        set: _setTurns,
      );

  static int _getTurns(CrashAfterScenario root) => root.turns;

  static CrashAfterScenario _setTurns(CrashAfterScenario root, int value) =>
      root.copyWith(turns: value);

  ZorphyLens<CrashAfterScenario, bool> get afterCommit =>
      const ZorphyLens<CrashAfterScenario, bool>(
        path: CrashAfterScenario.afterCommitPointer,
        get: _getAfterCommit,
        set: _setAfterCommit,
      );

  static bool _getAfterCommit(CrashAfterScenario root) => root.afterCommit;

  static CrashAfterScenario _setAfterCommit(
    CrashAfterScenario root,
    bool value,
  ) => root.copyWith(afterCommit: value);
}

/// Typed field descriptors over [FailingScenario] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `FailingScenarioFields.all`.
abstract final class FailingScenarioFields {
  static const ZorphyField<FailingScenario, String> message =
      ZorphyField<FailingScenario, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: FailingScenario.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static final List<ZorphyField<FailingScenario, Object?>> all =
      List.unmodifiable([message.asObject]);

  static String _getMessage(FailingScenario root) => root.message;

  static FailingScenario _setMessage(FailingScenario root, String value) =>
      root.copyWith(message: value);
}

/// Typed field descriptors over [CorruptBoundaryScenario] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `CorruptBoundaryScenarioFields.all`.
abstract final class CorruptBoundaryScenarioFields {
  static const ZorphyField<CorruptBoundaryScenario, String> reason =
      ZorphyField<CorruptBoundaryScenario, String>(
        name: 'reason',
        jsonKey: 'reason',
        pointer: CorruptBoundaryScenario.reasonPointer,
        get: _getReason,
        set: _setReason,
      );

  static final List<ZorphyField<CorruptBoundaryScenario, Object?>> all =
      List.unmodifiable([reason.asObject]);

  static String _getReason(CorruptBoundaryScenario root) => root.reason;

  static CorruptBoundaryScenario _setReason(
    CorruptBoundaryScenario root,
    String value,
  ) => root.copyWith(reason: value);
}

/// Typed field descriptors over [CrashAfterScenario] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `CrashAfterScenarioFields.all`.
abstract final class CrashAfterScenarioFields {
  static const ZorphyField<CrashAfterScenario, int> turns =
      ZorphyField<CrashAfterScenario, int>(
        name: 'turns',
        jsonKey: 'turns',
        pointer: CrashAfterScenario.turnsPointer,
        get: _getTurns,
        set: _setTurns,
      );

  static const ZorphyField<CrashAfterScenario, bool> afterCommit =
      ZorphyField<CrashAfterScenario, bool>(
        name: 'afterCommit',
        jsonKey: 'afterCommit',
        pointer: CrashAfterScenario.afterCommitPointer,
        get: _getAfterCommit,
        set: _setAfterCommit,
      );

  static final List<ZorphyField<CrashAfterScenario, Object?>> all =
      List.unmodifiable([turns.asObject, afterCommit.asObject]);

  static int _getTurns(CrashAfterScenario root) => root.turns;

  static CrashAfterScenario _setTurns(CrashAfterScenario root, int value) =>
      root.copyWith(turns: value);

  static bool _getAfterCommit(CrashAfterScenario root) => root.afterCommit;

  static CrashAfterScenario _setAfterCommit(
    CrashAfterScenario root,
    bool value,
  ) => root.copyWith(afterCommit: value);
}

/// The reflection-free value descriptor for [NominalScenario] (arrrrny/zorphy#1167).
final class _NominalScenarioDescriptor
    implements ZorphyValueDescriptor<NominalScenario> {
  const _NominalScenarioDescriptor._();

  static final List<ZorphyDescriptorField<NominalScenario, Object?>>
  _descriptorAllFields = [];

  static final List<String> _descriptorPointers = [];

  static final List<String> _descriptorWirePointers = [];

  String get typeName {
    return 'NominalScenario';
  }

  List<ZorphyDescriptorField<NominalScenario, Object?>> get fields {
    return [];
  }

  Map<String, Object?> toWire(NominalScenario entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<NominalScenario> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return NominalScenario.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<NominalScenario, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<NominalScenario, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [FailingScenario] (arrrrny/zorphy#1167).
final class _FailingScenarioDescriptor
    implements ZorphyValueDescriptor<FailingScenario> {
  const _FailingScenarioDescriptor._();

  static final List<ZorphyDescriptorField<FailingScenario, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<FailingScenario, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
  ];

  static final List<String> _descriptorPointers = [
    FailingScenario.messagePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    FailingScenario.messagePointer,
  ];

  String get typeName {
    return 'FailingScenario';
  }

  List<ZorphyDescriptorField<FailingScenario, Object?>> get fields {
    return [
      ZorphyDescriptorField<FailingScenario, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(FailingScenario entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<FailingScenario> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return FailingScenario.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<FailingScenario, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<FailingScenario, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [CorruptBoundaryScenario] (arrrrny/zorphy#1167).
final class _CorruptBoundaryScenarioDescriptor
    implements ZorphyValueDescriptor<CorruptBoundaryScenario> {
  const _CorruptBoundaryScenarioDescriptor._();

  static final List<ZorphyDescriptorField<CorruptBoundaryScenario, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<CorruptBoundaryScenario, Object?>(
      'reason',
      (entity) => entity.reason,
      (entity, value) => entity.copyWith(reason: value as String),
    )),
  ];

  static final List<String> _descriptorPointers = [
    CorruptBoundaryScenario.reasonPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    CorruptBoundaryScenario.reasonPointer,
  ];

  String get typeName {
    return 'CorruptBoundaryScenario';
  }

  List<ZorphyDescriptorField<CorruptBoundaryScenario, Object?>> get fields {
    return [
      ZorphyDescriptorField<CorruptBoundaryScenario, Object?>(
        'reason',
        (entity) => entity.reason,
        (entity, value) => entity.copyWith(reason: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(CorruptBoundaryScenario entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<CorruptBoundaryScenario> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return CorruptBoundaryScenario.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<CorruptBoundaryScenario, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<CorruptBoundaryScenario, Object?>?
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

/// The reflection-free value descriptor for [CrashAfterScenario] (arrrrny/zorphy#1167).
final class _CrashAfterScenarioDescriptor
    implements ZorphyValueDescriptor<CrashAfterScenario> {
  const _CrashAfterScenarioDescriptor._();

  static final List<ZorphyDescriptorField<CrashAfterScenario, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<CrashAfterScenario, Object?>(
      'turns',
      (entity) => entity.turns,
      (entity, value) => entity.copyWith(turns: value as int),
    )),
    (ZorphyDescriptorField<CrashAfterScenario, Object?>(
      'afterCommit',
      (entity) => entity.afterCommit,
      (entity, value) => entity.copyWith(afterCommit: value as bool),
    )),
  ];

  static final List<String> _descriptorPointers = [
    CrashAfterScenario.turnsPointer,
    CrashAfterScenario.afterCommitPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    CrashAfterScenario.turnsPointer,
    CrashAfterScenario.afterCommitPointer,
  ];

  String get typeName {
    return 'CrashAfterScenario';
  }

  List<ZorphyDescriptorField<CrashAfterScenario, Object?>> get fields {
    return [
      ZorphyDescriptorField<CrashAfterScenario, Object?>(
        'turns',
        (entity) => entity.turns,
        (entity, value) => entity.copyWith(turns: value as int),
      ),
      ZorphyDescriptorField<CrashAfterScenario, Object?>(
        'afterCommit',
        (entity) => entity.afterCommit,
        (entity, value) => entity.copyWith(afterCommit: value as bool),
      ),
    ];
  }

  Map<String, Object?> toWire(CrashAfterScenario entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<CrashAfterScenario> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return CrashAfterScenario.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<CrashAfterScenario, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<CrashAfterScenario, Object?>?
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

/// The reflection-free value descriptor for [MockScenarioPolicy] (arrrrny/zorphy#1167).
final class _MockScenarioPolicyDescriptor
    implements ZorphyValueDescriptor<MockScenarioPolicy> {
  const _MockScenarioPolicyDescriptor._();

  static final List<ZorphyDescriptorField<MockScenarioPolicy, Object?>>
  _descriptorAllFields = [];

  static final List<String> _descriptorPointers = [];

  static final List<String> _descriptorWirePointers = [];

  String get typeName {
    return 'MockScenarioPolicy';
  }

  List<ZorphyDescriptorField<MockScenarioPolicy, Object?>> get fields {
    return [];
  }

  Map<String, Object?> toWire(MockScenarioPolicy entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<MockScenarioPolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return MockScenarioPolicy.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<MockScenarioPolicy, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<MockScenarioPolicy, Object?>?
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

extension MockScenarioPolicyWhenE on MockScenarioPolicy {
  T when<T>({
    required T Function(NominalScenario) nominalScenario,
    required T Function(FailingScenario) failingScenario,
    required T Function(CorruptBoundaryScenario) corruptBoundaryScenario,
    required T Function(CrashAfterScenario) crashAfterScenario,
  }) {
    return switch (this) {
      NominalScenario value => nominalScenario(value),
      FailingScenario value => failingScenario(value),
      CorruptBoundaryScenario value => corruptBoundaryScenario(value),
      CrashAfterScenario value => crashAfterScenario(value),
    };
  }

  T maybeWhen<T>({
    T Function(NominalScenario)? nominalScenario,
    T Function(FailingScenario)? failingScenario,
    T Function(CorruptBoundaryScenario)? corruptBoundaryScenario,
    T Function(CrashAfterScenario)? crashAfterScenario,
    required T Function() orElse,
  }) {
    final self = this;
    if (self is NominalScenario) {
      final callback = nominalScenario;
      return callback == null ? orElse() : callback(self);
    }
    if (self is FailingScenario) {
      final callback = failingScenario;
      return callback == null ? orElse() : callback(self);
    }
    if (self is CorruptBoundaryScenario) {
      final callback = corruptBoundaryScenario;
      return callback == null ? orElse() : callback(self);
    }
    if (self is CrashAfterScenario) {
      final callback = crashAfterScenario;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}

extension NominalScenarioMorphing on NominalScenario {
  FailingScenario changeToFailingScenario({required String message}) {
    return FailingScenario.fromTrusted(message: message);
  }

  CorruptBoundaryScenario changeToCorruptBoundaryScenario({
    required String reason,
  }) {
    return CorruptBoundaryScenario.fromTrusted(reason: reason);
  }

  CrashAfterScenario changeToCrashAfterScenario({
    required int turns,
    required bool afterCommit,
  }) {
    return CrashAfterScenario.fromTrusted(
      turns: turns,
      afterCommit: afterCommit,
    );
  }
}

extension FailingScenarioMorphing on FailingScenario {
  NominalScenario changeToNominalScenario() {
    return NominalScenario.fromTrusted();
  }

  CorruptBoundaryScenario changeToCorruptBoundaryScenario({
    required String reason,
  }) {
    return CorruptBoundaryScenario.fromTrusted(reason: reason);
  }

  CrashAfterScenario changeToCrashAfterScenario({
    required int turns,
    required bool afterCommit,
  }) {
    return CrashAfterScenario.fromTrusted(
      turns: turns,
      afterCommit: afterCommit,
    );
  }
}

extension CorruptBoundaryScenarioMorphing on CorruptBoundaryScenario {
  NominalScenario changeToNominalScenario() {
    return NominalScenario.fromTrusted();
  }

  FailingScenario changeToFailingScenario({required String message}) {
    return FailingScenario.fromTrusted(message: message);
  }

  CrashAfterScenario changeToCrashAfterScenario({
    required int turns,
    required bool afterCommit,
  }) {
    return CrashAfterScenario.fromTrusted(
      turns: turns,
      afterCommit: afterCommit,
    );
  }
}

extension CrashAfterScenarioMorphing on CrashAfterScenario {
  NominalScenario changeToNominalScenario() {
    return NominalScenario.fromTrusted();
  }

  FailingScenario changeToFailingScenario({required String message}) {
    return FailingScenario.fromTrusted(message: message);
  }

  CorruptBoundaryScenario changeToCorruptBoundaryScenario({
    required String reason,
  }) {
    return CorruptBoundaryScenario.fromTrusted(reason: reason);
  }
}

final class MockScenarioPolicyWireCodecs {
  MockScenarioPolicyWireCodecs._();

  static final ZorphyWireCodecTable<MockScenarioPolicy>
  table = ZorphyWireCodecTable<MockScenarioPolicy>(<
    ZorphyWireCodecEntry<MockScenarioPolicy>
  >[
    ZorphyWireCodecEntry<MockScenarioPolicy>(
      typeName: 'nominal_scenario',
      matches: (Object? value) => value is NominalScenario,
      encode: (MockScenarioPolicy value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          NominalScenario.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              NominalScenario.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<MockScenarioPolicy>(
      typeName: 'failing_scenario',
      matches: (Object? value) => value is FailingScenario,
      encode: (MockScenarioPolicy value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          FailingScenario.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              FailingScenario.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<MockScenarioPolicy>(
      typeName: 'corrupt_boundary_scenario',
      matches: (Object? value) => value is CorruptBoundaryScenario,
      encode: (MockScenarioPolicy value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          CorruptBoundaryScenario.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              CorruptBoundaryScenario.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<MockScenarioPolicy>(
      typeName: 'crash_after_scenario',
      matches: (Object? value) => value is CrashAfterScenario,
      encode: (MockScenarioPolicy value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          CrashAfterScenario.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              CrashAfterScenario.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
  ]);
}
