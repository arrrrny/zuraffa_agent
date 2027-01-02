// dart format width=80
part of 'compaction_policy.dart';

// ignore_for_file: type=lint
sealed class CompactionPolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const CompactionPolicy();

  static const ZorphyValueDescriptor<CompactionPolicy> descriptor =
      _CompactionPolicyDescriptor._();

  static const String maxInputTokensPointer = '/maxInputTokens';

  static const String keepRecentTurnsPointer = '/keepRecentTurns';

  static const String targetTokensPointer = '/targetTokens';

  static ZorphyBoundaryResult<CompactionPolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['policy'];
    if (tag is String) {
      switch (tag) {
        case 'compaction_disabled':
          return CompactionDisabled.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<CompactionPolicy>>(
            (value) => BoundaryOk<CompactionPolicy>(value),
            (error) => BoundaryErr<CompactionPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'compaction_threshold':
          return CompactionThreshold.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<CompactionPolicy>>(
            (value) => BoundaryOk<CompactionPolicy>(value),
            (error) => BoundaryErr<CompactionPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'compaction_summarize':
          return CompactionSummarize.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<CompactionPolicy>>(
            (value) => BoundaryOk<CompactionPolicy>(value),
            (error) => BoundaryErr<CompactionPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<CompactionPolicy>(
      targetType: 'CompactionPolicy',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/policy',
          expected: 'String (one of: compaction_disabled, compaction_threshold, compaction_summarize)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64});
  static ZorphyBoundaryResult<CompactionPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return CompactionPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [CompactionPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<CompactionPolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      maxInputTokensPointer => ZorphyLens<CompactionPolicy, Object?>(
        path: maxInputTokensPointer,
        get: (root) => switch (root) {
          CompactionThreshold _node => _node.maxInputTokens,
          _ => null,
        },
        set: (root, value) => switch (root) {
          CompactionThreshold _node => _node.copyWith(
            maxInputTokens: value as int,
          ),
          _ => root,
        },
      ),
      keepRecentTurnsPointer => ZorphyLens<CompactionPolicy, Object?>(
        path: keepRecentTurnsPointer,
        get: (root) => switch (root) {
          CompactionThreshold _node => _node.keepRecentTurns,
          _ => null,
        },
        set: (root, value) => switch (root) {
          CompactionThreshold _node => _node.copyWith(
            keepRecentTurns: value as int,
          ),
          _ => root,
        },
      ),
      targetTokensPointer => ZorphyLens<CompactionPolicy, Object?>(
        path: targetTokensPointer,
        get: (root) => switch (root) {
          CompactionSummarize _node => _node.targetTokens,
          _ => null,
        },
        set: (root, value) => switch (root) {
          CompactionSummarize _node => _node.copyWith(
            targetTokens: value as int,
          ),
          _ => root,
        },
      ),
      _ => null,
    };
  }
}

final class CompactionDisabled extends CompactionPolicy
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const CompactionDisabled.fromTrusted();

  const CompactionDisabled();

  static const ZorphyValueDescriptor<CompactionDisabled> descriptor =
      _CompactionDisabledDescriptor._();

  CompactionDisabledCopyWith get copyWith => _CompactionDisabledCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CompactionDisabled;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'CompactionDisabled';

  static ZorphyBoundaryResult<CompactionDisabled> fromWire(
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
      return BoundaryErr<CompactionDisabled>(
        targetType: 'CompactionDisabled',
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
      return BoundaryErr<CompactionDisabled>(
        targetType: 'CompactionDisabled',
        violations: violations,
      );
    }
    return BoundaryOk<CompactionDisabled>(CompactionDisabled.fromTrusted());
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding CompactionDisabled',
      );
    }
    final map = <String, Object?>{'policy': 'compaction_disabled'};
    return map;
  }

  static ZorphyBoundaryResult<CompactionDisabled> fromJson(
    Map<String, dynamic> json,
  ) {
    return CompactionDisabled.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [CompactionDisabled].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<CompactionDisabled, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      _ => null,
    };
  }
}

abstract interface class CompactionDisabledCopyWith {
  CompactionDisabled call();
}

final class _CompactionDisabledCopyWith implements CompactionDisabledCopyWith {
  const _CompactionDisabledCopyWith(this._value);

  final CompactionDisabled _value;

  @override
  CompactionDisabled call() {
    _value;
    return CompactionDisabled.fromTrusted();
  }
}

final class CompactionThreshold extends CompactionPolicy
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const CompactionThreshold.fromTrusted({
    required this.maxInputTokens,
    required this.keepRecentTurns,
  });

  final int maxInputTokens;

  final int keepRecentTurns;

  static const CompactionThresholdLenses lenses = CompactionThresholdLenses();

  static const ZorphyValueDescriptor<CompactionThreshold> descriptor =
      _CompactionThresholdDescriptor._();

  static const String maxInputTokensPointer = '/maxInputTokens';

  static const String keepRecentTurnsPointer = '/keepRecentTurns';

  CompactionThresholdCopyWith get copyWith =>
      _CompactionThresholdCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CompactionThreshold &&
        this.maxInputTokens == other.maxInputTokens &&
        this.keepRecentTurns == other.keepRecentTurns;
  }

  @override
  int get hashCode => Object.hashAll([maxInputTokens, keepRecentTurns]);

  @override
  String toString() =>
      'CompactionThreshold(maxInputTokens: ${maxInputTokens}, keepRecentTurns: ${keepRecentTurns})';

  static ZorphyBoundaryResult<CompactionThreshold> fromWire(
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
      return BoundaryErr<CompactionThreshold>(
        targetType: 'CompactionThreshold',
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
          'maxInputTokens',
          'keepRecentTurns',
          'policy',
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
    final Object? raw_maxInputTokens = rawMap['maxInputTokens'];
    final int? _maxInputTokens = _boundaryAs<int>(
      raw_maxInputTokens,
      maxInputTokensPointer,
      violations,
    );
    final Object? raw_keepRecentTurns = rawMap['keepRecentTurns'];
    final int? _keepRecentTurns = _boundaryAs<int>(
      raw_keepRecentTurns,
      keepRecentTurnsPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<CompactionThreshold>(
        targetType: 'CompactionThreshold',
        violations: violations,
      );
    }
    return BoundaryOk<CompactionThreshold>(
      CompactionThreshold.fromTrusted(
        maxInputTokens: _maxInputTokens!,
        keepRecentTurns: _keepRecentTurns!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding CompactionThreshold',
      );
    }
    final map = <String, Object?>{'policy': 'compaction_threshold'};
    map['maxInputTokens'] = this.maxInputTokens;
    map['keepRecentTurns'] = this.keepRecentTurns;
    return map;
  }

  static ZorphyBoundaryResult<CompactionThreshold> fromJson(
    Map<String, dynamic> json,
  ) {
    return CompactionThreshold.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [CompactionThreshold].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<CompactionThreshold, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      maxInputTokensPointer => ZorphyLens<CompactionThreshold, Object?>(
        path: maxInputTokensPointer,
        get: (root) => root.maxInputTokens,
        set: (root, value) => root.copyWith(maxInputTokens: value as int),
      ),
      keepRecentTurnsPointer => ZorphyLens<CompactionThreshold, Object?>(
        path: keepRecentTurnsPointer,
        get: (root) => root.keepRecentTurns,
        set: (root, value) => root.copyWith(keepRecentTurns: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class CompactionThresholdCopyWith {
  CompactionThreshold call({int? maxInputTokens, int? keepRecentTurns});
}

final class _CompactionThresholdCopyWith
    implements CompactionThresholdCopyWith {
  const _CompactionThresholdCopyWith(this._value);

  final CompactionThreshold _value;

  @override
  CompactionThreshold call({Object? maxInputTokens, Object? keepRecentTurns}) {
    _value;
    return CompactionThreshold.fromTrusted(
      maxInputTokens: maxInputTokens == null
          ? _value.maxInputTokens
          : maxInputTokens as int,
      keepRecentTurns: keepRecentTurns == null
          ? _value.keepRecentTurns
          : keepRecentTurns as int,
    );
  }
}

final class CompactionSummarize extends CompactionPolicy
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const CompactionSummarize.fromTrusted({required this.targetTokens});

  final int targetTokens;

  static const CompactionSummarizeLenses lenses = CompactionSummarizeLenses();

  static const ZorphyValueDescriptor<CompactionSummarize> descriptor =
      _CompactionSummarizeDescriptor._();

  static const String targetTokensPointer = '/targetTokens';

  CompactionSummarizeCopyWith get copyWith =>
      _CompactionSummarizeCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CompactionSummarize &&
        this.targetTokens == other.targetTokens;
  }

  @override
  int get hashCode => Object.hashAll([targetTokens]);

  @override
  String toString() => 'CompactionSummarize(targetTokens: ${targetTokens})';

  static ZorphyBoundaryResult<CompactionSummarize> fromWire(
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
      return BoundaryErr<CompactionSummarize>(
        targetType: 'CompactionSummarize',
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
        if (!<String>{'targetTokens', 'policy'}.contains(key)) {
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
    final Object? raw_targetTokens = rawMap['targetTokens'];
    final int? _targetTokens = _boundaryAs<int>(
      raw_targetTokens,
      targetTokensPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<CompactionSummarize>(
        targetType: 'CompactionSummarize',
        violations: violations,
      );
    }
    return BoundaryOk<CompactionSummarize>(
      CompactionSummarize.fromTrusted(targetTokens: _targetTokens!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding CompactionSummarize',
      );
    }
    final map = <String, Object?>{'policy': 'compaction_summarize'};
    map['targetTokens'] = this.targetTokens;
    return map;
  }

  static ZorphyBoundaryResult<CompactionSummarize> fromJson(
    Map<String, dynamic> json,
  ) {
    return CompactionSummarize.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [CompactionSummarize].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<CompactionSummarize, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      targetTokensPointer => ZorphyLens<CompactionSummarize, Object?>(
        path: targetTokensPointer,
        get: (root) => root.targetTokens,
        set: (root, value) => root.copyWith(targetTokens: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class CompactionSummarizeCopyWith {
  CompactionSummarize call({int? targetTokens});
}

final class _CompactionSummarizeCopyWith
    implements CompactionSummarizeCopyWith {
  const _CompactionSummarizeCopyWith(this._value);

  final CompactionSummarize _value;

  @override
  CompactionSummarize call({Object? targetTokens}) {
    _value;
    return CompactionSummarize.fromTrusted(
      targetTokens: targetTokens == null
          ? _value.targetTokens
          : targetTokens as int,
    );
  }
}

class CompactionPolicyMockData {
  CompactionPolicyMockData._();

  static CompactionPolicy single({int seed = 0, int depth = 0}) {
    return switch (seed % 3) {
      0 => CompactionDisabledMockData.single(seed: seed, depth: depth),
      1 => CompactionThresholdMockData.single(seed: seed, depth: depth),
      2 => CompactionSummarizeMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static CompactionPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CompactionPolicy> list({int count = 10}) {
    return List<CompactionPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CompactionPolicyWireFixtures {
  CompactionPolicyWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CompactionPolicyMockData.single(seed: seed).toWire();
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
    maps.add(Map<String, Object?>.of(base1)..remove('maxInputTokens'));
    maps.add(Map<String, Object?>.of(base1)..['maxInputTokens'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base1)..remove('keepRecentTurns'));
    maps.add(
      Map<String, Object?>.of(base1)..['keepRecentTurns'] = 'not-an-int',
    );
    final base2 = validMap(seed: 2);
    maps.add(Map<String, Object?>.of(base2)..remove('targetTokens'));
    maps.add(Map<String, Object?>.of(base2)..['targetTokens'] = 'not-an-int');
    return maps;
  }
}

class CompactionDisabledMockData {
  CompactionDisabledMockData._();

  static CompactionDisabled single({int seed = 0, int depth = 0}) {
    return const CompactionDisabled();
  }

  static CompactionDisabled? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CompactionDisabled> list({int count = 10}) {
    return List<CompactionDisabled>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CompactionDisabledWireFixtures {
  CompactionDisabledWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CompactionDisabledMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final maps = <Map<String, Object?>>[];
    return maps;
  }
}

class CompactionThresholdMockData {
  CompactionThresholdMockData._();

  static CompactionThreshold single({int seed = 0, int depth = 0}) {
    return CompactionThreshold.fromTrusted(
      maxInputTokens: seed % 97 + 352,
      keepRecentTurns: seed % 97 + 110,
    );
  }

  static CompactionThreshold? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CompactionThreshold> list({int count = 10}) {
    return List<CompactionThreshold>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CompactionThresholdWireFixtures {
  CompactionThresholdWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CompactionThresholdMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('maxInputTokens'));
    maps.add(Map<String, Object?>.of(base)..['maxInputTokens'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('keepRecentTurns'));
    maps.add(Map<String, Object?>.of(base)..['keepRecentTurns'] = 'not-an-int');
    return maps;
  }
}

class CompactionSummarizeMockData {
  CompactionSummarizeMockData._();

  static CompactionSummarize single({int seed = 0, int depth = 0}) {
    return CompactionSummarize.fromTrusted(targetTokens: seed % 97 + 955);
  }

  static CompactionSummarize? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CompactionSummarize> list({int count = 10}) {
    return List<CompactionSummarize>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CompactionSummarizeWireFixtures {
  CompactionSummarizeWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CompactionSummarizeMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('targetTokens'));
    maps.add(Map<String, Object?>.of(base)..['targetTokens'] = 'not-an-int');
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

/// Typed lenses over [CompactionThreshold] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `CompactionThreshold.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class CompactionThresholdLenses {
  const CompactionThresholdLenses();

  ZorphyLens<CompactionThreshold, int> get maxInputTokens =>
      const ZorphyLens<CompactionThreshold, int>(
        path: CompactionThreshold.maxInputTokensPointer,
        get: _getMaxInputTokens,
        set: _setMaxInputTokens,
      );

  static int _getMaxInputTokens(CompactionThreshold root) =>
      root.maxInputTokens;

  static CompactionThreshold _setMaxInputTokens(
    CompactionThreshold root,
    int value,
  ) => root.copyWith(maxInputTokens: value);

  ZorphyLens<CompactionThreshold, int> get keepRecentTurns =>
      const ZorphyLens<CompactionThreshold, int>(
        path: CompactionThreshold.keepRecentTurnsPointer,
        get: _getKeepRecentTurns,
        set: _setKeepRecentTurns,
      );

  static int _getKeepRecentTurns(CompactionThreshold root) =>
      root.keepRecentTurns;

  static CompactionThreshold _setKeepRecentTurns(
    CompactionThreshold root,
    int value,
  ) => root.copyWith(keepRecentTurns: value);
}

/// Typed lenses over [CompactionSummarize] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `CompactionSummarize.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class CompactionSummarizeLenses {
  const CompactionSummarizeLenses();

  ZorphyLens<CompactionSummarize, int> get targetTokens =>
      const ZorphyLens<CompactionSummarize, int>(
        path: CompactionSummarize.targetTokensPointer,
        get: _getTargetTokens,
        set: _setTargetTokens,
      );

  static int _getTargetTokens(CompactionSummarize root) => root.targetTokens;

  static CompactionSummarize _setTargetTokens(
    CompactionSummarize root,
    int value,
  ) => root.copyWith(targetTokens: value);
}

/// Typed field descriptors over [CompactionThreshold] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `CompactionThresholdFields.all`.
abstract final class CompactionThresholdFields {
  static const ZorphyField<CompactionThreshold, int> maxInputTokens =
      ZorphyField<CompactionThreshold, int>(
        name: 'maxInputTokens',
        jsonKey: 'maxInputTokens',
        pointer: CompactionThreshold.maxInputTokensPointer,
        get: _getMaxInputTokens,
        set: _setMaxInputTokens,
      );

  static const ZorphyField<CompactionThreshold, int> keepRecentTurns =
      ZorphyField<CompactionThreshold, int>(
        name: 'keepRecentTurns',
        jsonKey: 'keepRecentTurns',
        pointer: CompactionThreshold.keepRecentTurnsPointer,
        get: _getKeepRecentTurns,
        set: _setKeepRecentTurns,
      );

  static final List<ZorphyField<CompactionThreshold, Object?>> all =
      List.unmodifiable([maxInputTokens.asObject, keepRecentTurns.asObject]);

  static int _getMaxInputTokens(CompactionThreshold root) =>
      root.maxInputTokens;

  static CompactionThreshold _setMaxInputTokens(
    CompactionThreshold root,
    int value,
  ) => root.copyWith(maxInputTokens: value);

  static int _getKeepRecentTurns(CompactionThreshold root) =>
      root.keepRecentTurns;

  static CompactionThreshold _setKeepRecentTurns(
    CompactionThreshold root,
    int value,
  ) => root.copyWith(keepRecentTurns: value);
}

/// Typed field descriptors over [CompactionSummarize] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `CompactionSummarizeFields.all`.
abstract final class CompactionSummarizeFields {
  static const ZorphyField<CompactionSummarize, int> targetTokens =
      ZorphyField<CompactionSummarize, int>(
        name: 'targetTokens',
        jsonKey: 'targetTokens',
        pointer: CompactionSummarize.targetTokensPointer,
        get: _getTargetTokens,
        set: _setTargetTokens,
      );

  static final List<ZorphyField<CompactionSummarize, Object?>> all =
      List.unmodifiable([targetTokens.asObject]);

  static int _getTargetTokens(CompactionSummarize root) => root.targetTokens;

  static CompactionSummarize _setTargetTokens(
    CompactionSummarize root,
    int value,
  ) => root.copyWith(targetTokens: value);
}

/// The reflection-free value descriptor for [CompactionDisabled] (arrrrny/zorphy#1167).
final class _CompactionDisabledDescriptor
    implements ZorphyValueDescriptor<CompactionDisabled> {
  const _CompactionDisabledDescriptor._();

  static final List<ZorphyDescriptorField<CompactionDisabled, Object?>>
  _descriptorAllFields = [];

  static final List<String> _descriptorPointers = [];

  static final List<String> _descriptorWirePointers = [];

  String get typeName {
    return 'CompactionDisabled';
  }

  List<ZorphyDescriptorField<CompactionDisabled, Object?>> get fields {
    return [];
  }

  Map<String, Object?> toWire(CompactionDisabled entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<CompactionDisabled> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return CompactionDisabled.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<CompactionDisabled, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<CompactionDisabled, Object?>?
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

/// The reflection-free value descriptor for [CompactionThreshold] (arrrrny/zorphy#1167).
final class _CompactionThresholdDescriptor
    implements ZorphyValueDescriptor<CompactionThreshold> {
  const _CompactionThresholdDescriptor._();

  static final List<ZorphyDescriptorField<CompactionThreshold, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<CompactionThreshold, Object?>(
      'maxInputTokens',
      (entity) => entity.maxInputTokens,
      (entity, value) => entity.copyWith(maxInputTokens: value as int),
    )),
    (ZorphyDescriptorField<CompactionThreshold, Object?>(
      'keepRecentTurns',
      (entity) => entity.keepRecentTurns,
      (entity, value) => entity.copyWith(keepRecentTurns: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    CompactionThreshold.maxInputTokensPointer,
    CompactionThreshold.keepRecentTurnsPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    CompactionThreshold.maxInputTokensPointer,
    CompactionThreshold.keepRecentTurnsPointer,
  ];

  String get typeName {
    return 'CompactionThreshold';
  }

  List<ZorphyDescriptorField<CompactionThreshold, Object?>> get fields {
    return [
      ZorphyDescriptorField<CompactionThreshold, Object?>(
        'maxInputTokens',
        (entity) => entity.maxInputTokens,
        (entity, value) => entity.copyWith(maxInputTokens: value as int),
      ),
      ZorphyDescriptorField<CompactionThreshold, Object?>(
        'keepRecentTurns',
        (entity) => entity.keepRecentTurns,
        (entity, value) => entity.copyWith(keepRecentTurns: value as int),
      ),
    ];
  }

  Map<String, Object?> toWire(CompactionThreshold entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<CompactionThreshold> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return CompactionThreshold.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<CompactionThreshold, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<CompactionThreshold, Object?>?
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

/// The reflection-free value descriptor for [CompactionSummarize] (arrrrny/zorphy#1167).
final class _CompactionSummarizeDescriptor
    implements ZorphyValueDescriptor<CompactionSummarize> {
  const _CompactionSummarizeDescriptor._();

  static final List<ZorphyDescriptorField<CompactionSummarize, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<CompactionSummarize, Object?>(
      'targetTokens',
      (entity) => entity.targetTokens,
      (entity, value) => entity.copyWith(targetTokens: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    CompactionSummarize.targetTokensPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    CompactionSummarize.targetTokensPointer,
  ];

  String get typeName {
    return 'CompactionSummarize';
  }

  List<ZorphyDescriptorField<CompactionSummarize, Object?>> get fields {
    return [
      ZorphyDescriptorField<CompactionSummarize, Object?>(
        'targetTokens',
        (entity) => entity.targetTokens,
        (entity, value) => entity.copyWith(targetTokens: value as int),
      ),
    ];
  }

  Map<String, Object?> toWire(CompactionSummarize entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<CompactionSummarize> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return CompactionSummarize.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<CompactionSummarize, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<CompactionSummarize, Object?>?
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

/// The reflection-free value descriptor for [CompactionPolicy] (arrrrny/zorphy#1167).
final class _CompactionPolicyDescriptor
    implements ZorphyValueDescriptor<CompactionPolicy> {
  const _CompactionPolicyDescriptor._();

  static final List<ZorphyDescriptorField<CompactionPolicy, Object?>>
  _descriptorAllFields = [];

  static final List<String> _descriptorPointers = [];

  static final List<String> _descriptorWirePointers = [];

  String get typeName {
    return 'CompactionPolicy';
  }

  List<ZorphyDescriptorField<CompactionPolicy, Object?>> get fields {
    return [];
  }

  Map<String, Object?> toWire(CompactionPolicy entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<CompactionPolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return CompactionPolicy.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<CompactionPolicy, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<CompactionPolicy, Object?>? _descriptorByPointer(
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

extension CompactionPolicyWhenE on CompactionPolicy {
  T when<T>({
    required T Function(CompactionDisabled) compactionDisabled,
    required T Function(CompactionThreshold) compactionThreshold,
    required T Function(CompactionSummarize) compactionSummarize,
  }) {
    return switch (this) {
      CompactionDisabled value => compactionDisabled(value),
      CompactionThreshold value => compactionThreshold(value),
      CompactionSummarize value => compactionSummarize(value),
    };
  }

  T maybeWhen<T>({
    T Function(CompactionDisabled)? compactionDisabled,
    T Function(CompactionThreshold)? compactionThreshold,
    T Function(CompactionSummarize)? compactionSummarize,
    required T Function() orElse,
  }) {
    final self = this;
    if (self is CompactionDisabled) {
      final callback = compactionDisabled;
      return callback == null ? orElse() : callback(self);
    }
    if (self is CompactionThreshold) {
      final callback = compactionThreshold;
      return callback == null ? orElse() : callback(self);
    }
    if (self is CompactionSummarize) {
      final callback = compactionSummarize;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}

extension CompactionDisabledMorphing on CompactionDisabled {
  CompactionThreshold changeToCompactionThreshold({
    required int maxInputTokens,
    required int keepRecentTurns,
  }) {
    return CompactionThreshold.fromTrusted(
      maxInputTokens: maxInputTokens,
      keepRecentTurns: keepRecentTurns,
    );
  }

  CompactionSummarize changeToCompactionSummarize({required int targetTokens}) {
    return CompactionSummarize.fromTrusted(targetTokens: targetTokens);
  }
}

extension CompactionThresholdMorphing on CompactionThreshold {
  CompactionDisabled changeToCompactionDisabled() {
    return CompactionDisabled.fromTrusted();
  }

  CompactionSummarize changeToCompactionSummarize({required int targetTokens}) {
    return CompactionSummarize.fromTrusted(targetTokens: targetTokens);
  }
}

extension CompactionSummarizeMorphing on CompactionSummarize {
  CompactionDisabled changeToCompactionDisabled() {
    return CompactionDisabled.fromTrusted();
  }

  CompactionThreshold changeToCompactionThreshold({
    required int maxInputTokens,
    required int keepRecentTurns,
  }) {
    return CompactionThreshold.fromTrusted(
      maxInputTokens: maxInputTokens,
      keepRecentTurns: keepRecentTurns,
    );
  }
}

final class CompactionPolicyWireCodecs {
  CompactionPolicyWireCodecs._();

  static final ZorphyWireCodecTable<CompactionPolicy> table =
      ZorphyWireCodecTable<CompactionPolicy>(
        <ZorphyWireCodecEntry<CompactionPolicy>>[
          ZorphyWireCodecEntry<CompactionPolicy>(
            typeName: 'compaction_disabled',
            matches: (Object? value) => value is CompactionDisabled,
            encode: (CompactionPolicy value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                CompactionDisabled.fromWire(wire).valueOrNull,
            decodeResult:
                (
                  Map<String, Object?> wire, {
                  ZorphyWireMode? mode,
                  int? maxDepth,
                }) => CompactionDisabled.fromWire(
                  wire,
                  mode: mode ?? ZorphyWireMode.tolerant,
                  maxDepth: maxDepth ?? 64,
                ),
          ),
          ZorphyWireCodecEntry<CompactionPolicy>(
            typeName: 'compaction_threshold',
            matches: (Object? value) => value is CompactionThreshold,
            encode: (CompactionPolicy value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                CompactionThreshold.fromWire(wire).valueOrNull,
            decodeResult:
                (
                  Map<String, Object?> wire, {
                  ZorphyWireMode? mode,
                  int? maxDepth,
                }) => CompactionThreshold.fromWire(
                  wire,
                  mode: mode ?? ZorphyWireMode.tolerant,
                  maxDepth: maxDepth ?? 64,
                ),
          ),
          ZorphyWireCodecEntry<CompactionPolicy>(
            typeName: 'compaction_summarize',
            matches: (Object? value) => value is CompactionSummarize,
            encode: (CompactionPolicy value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                CompactionSummarize.fromWire(wire).valueOrNull,
            decodeResult:
                (
                  Map<String, Object?> wire, {
                  ZorphyWireMode? mode,
                  int? maxDepth,
                }) => CompactionSummarize.fromWire(
                  wire,
                  mode: mode ?? ZorphyWireMode.tolerant,
                  maxDepth: maxDepth ?? 64,
                ),
          ),
        ],
      );
}
