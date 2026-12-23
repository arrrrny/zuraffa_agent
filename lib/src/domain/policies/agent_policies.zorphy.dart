// dart format width=80
part of 'agent_policies.dart';

// ignore_for_file: type=lint
sealed class ToolApprovalPolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const ToolApprovalPolicy();

  static const String toolNamesPointer = '/toolNames';

  static const String reasonPointer = '/reason';

  static ZorphyBoundaryResult<ToolApprovalPolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['policy'];
    if (tag is String) {
      switch (tag) {
        case 'tool_approval_auto':
          return ToolApprovalAuto.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ToolApprovalPolicy>>(
            (value) => BoundaryOk<ToolApprovalPolicy>(value),
            (error) => BoundaryErr<ToolApprovalPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'tool_approval_ask':
          return ToolApprovalAsk.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ToolApprovalPolicy>>(
            (value) => BoundaryOk<ToolApprovalPolicy>(value),
            (error) => BoundaryErr<ToolApprovalPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'tool_approval_deny':
          return ToolApprovalDeny.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ToolApprovalPolicy>>(
            (value) => BoundaryOk<ToolApprovalPolicy>(value),
            (error) => BoundaryErr<ToolApprovalPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<ToolApprovalPolicy>(
      targetType: 'ToolApprovalPolicy',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/policy',
          expected: 'String (one of: tool_approval_auto, tool_approval_ask, tool_approval_deny)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64});
  static ZorphyBoundaryResult<ToolApprovalPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return ToolApprovalPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ToolApprovalPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ToolApprovalPolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      toolNamesPointer => ZorphyLens<ToolApprovalPolicy, Object?>(
        path: toolNamesPointer,
        get: (root) => switch (root) {
          ToolApprovalAsk _node => _node.toolNames,
          _ => null,
        },
        set: (root, value) => switch (root) {
          ToolApprovalAsk _node => _node.copyWith(
            toolNames: value as List<String>,
          ),
          _ => root,
        },
      ),
      reasonPointer => ZorphyLens<ToolApprovalPolicy, Object?>(
        path: reasonPointer,
        get: (root) => switch (root) {
          ToolApprovalDeny _node => _node.reason,
          _ => null,
        },
        set: (root, value) => switch (root) {
          ToolApprovalDeny _node => _node.copyWith(reason: value as String),
          _ => root,
        },
      ),
      _ => null,
    };
  }
}

final class ToolApprovalAuto extends ToolApprovalPolicy
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const ToolApprovalAuto.fromTrusted();

  const ToolApprovalAuto();

  static const ZorphyValueDescriptor<ToolApprovalAuto> descriptor =
      _ToolApprovalAutoDescriptor._();

  ToolApprovalAutoCopyWith get copyWith => _ToolApprovalAutoCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ToolApprovalAuto;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'ToolApprovalAuto';

  static ZorphyBoundaryResult<ToolApprovalAuto> fromWire(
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
      return BoundaryErr<ToolApprovalAuto>(
        targetType: 'ToolApprovalAuto',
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
      return BoundaryErr<ToolApprovalAuto>(
        targetType: 'ToolApprovalAuto',
        violations: violations,
      );
    }
    return BoundaryOk<ToolApprovalAuto>(ToolApprovalAuto.fromTrusted());
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ToolApprovalAuto',
      );
    }
    final map = <String, Object?>{'policy': 'tool_approval_auto'};
    return map;
  }

  static ZorphyBoundaryResult<ToolApprovalAuto> fromJson(
    Map<String, dynamic> json,
  ) {
    return ToolApprovalAuto.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ToolApprovalAuto].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ToolApprovalAuto, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      _ => null,
    };
  }
}

abstract interface class ToolApprovalAutoCopyWith {
  ToolApprovalAuto call();
}

final class _ToolApprovalAutoCopyWith implements ToolApprovalAutoCopyWith {
  const _ToolApprovalAutoCopyWith(this._value);

  final ToolApprovalAuto _value;

  @override
  ToolApprovalAuto call() {
    _value;
    return ToolApprovalAuto.fromTrusted();
  }
}

final class ToolApprovalAsk extends ToolApprovalPolicy
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  ToolApprovalAsk.fromTrusted({required List<String> toolNames})
    : toolNames = List<String>.unmodifiable(toolNames);

  final List<String> toolNames;

  static const ToolApprovalAskLenses lenses = ToolApprovalAskLenses();

  static const ZorphyValueDescriptor<ToolApprovalAsk> descriptor =
      _ToolApprovalAskDescriptor._();

  static const String toolNamesPointer = '/toolNames';

  ToolApprovalAskCopyWith get copyWith => _ToolApprovalAskCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ToolApprovalAsk &&
        ZorphyCollections.equals(this.toolNames, other.toolNames);
  }

  @override
  int get hashCode => Object.hashAll([ZorphyCollections.hash(toolNames)]);

  @override
  String toString() => 'ToolApprovalAsk(toolNames: ${toolNames})';

  static ZorphyBoundaryResult<ToolApprovalAsk> fromWire(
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
      return BoundaryErr<ToolApprovalAsk>(
        targetType: 'ToolApprovalAsk',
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
        if (!<String>{'toolNames', 'policy'}.contains(key)) {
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
    final Object? raw_toolNames = rawMap['toolNames'];
    List<String>? _toolNames;
    final list_toolNames = _boundaryList(
      raw_toolNames,
      toolNamesPointer,
      violations,
    );
    if (list_toolNames != null) {
      final decoded_toolNames = <String>[];
      for (var i = 0; i < list_toolNames.length; i++) {
        final path_toolNames = toolNamesPointer + '[$i]';
        final element_toolNames = _boundaryAs<String>(
          list_toolNames[i],
          path_toolNames,
          violations,
        );
        if (element_toolNames != null) {
          decoded_toolNames.add(element_toolNames);
        }
      }
      _toolNames = decoded_toolNames;
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ToolApprovalAsk>(
        targetType: 'ToolApprovalAsk',
        violations: violations,
      );
    }
    return BoundaryOk<ToolApprovalAsk>(
      ToolApprovalAsk.fromTrusted(toolNames: _toolNames!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ToolApprovalAsk',
      );
    }
    final map = <String, Object?>{'policy': 'tool_approval_ask'};
    map['toolNames'] = this.toolNames;
    return map;
  }

  static ZorphyBoundaryResult<ToolApprovalAsk> fromJson(
    Map<String, dynamic> json,
  ) {
    return ToolApprovalAsk.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ToolApprovalAsk].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ToolApprovalAsk, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      toolNamesPointer => ZorphyLens<ToolApprovalAsk, Object?>(
        path: toolNamesPointer,
        get: (root) => root.toolNames,
        set: (root, value) => root.copyWith(toolNames: value as List<String>),
      ),
      _ => null,
    };
  }
}

abstract interface class ToolApprovalAskCopyWith {
  ToolApprovalAsk call({List<String>? toolNames});
}

final class _ToolApprovalAskCopyWith implements ToolApprovalAskCopyWith {
  const _ToolApprovalAskCopyWith(this._value);

  final ToolApprovalAsk _value;

  @override
  ToolApprovalAsk call({Object? toolNames}) {
    _value;
    return ToolApprovalAsk.fromTrusted(
      toolNames: toolNames == null
          ? _value.toolNames
          : toolNames as List<String>,
    );
  }
}

final class ToolApprovalDeny extends ToolApprovalPolicy
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const ToolApprovalDeny.fromTrusted({required this.reason});

  final String reason;

  static const ToolApprovalDenyLenses lenses = ToolApprovalDenyLenses();

  static const ZorphyValueDescriptor<ToolApprovalDeny> descriptor =
      _ToolApprovalDenyDescriptor._();

  static const String reasonPointer = '/reason';

  ToolApprovalDenyCopyWith get copyWith => _ToolApprovalDenyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ToolApprovalDeny && this.reason == other.reason;
  }

  @override
  int get hashCode => Object.hashAll([reason]);

  @override
  String toString() => 'ToolApprovalDeny(reason: ${reason})';

  static ZorphyBoundaryResult<ToolApprovalDeny> fromWire(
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
      return BoundaryErr<ToolApprovalDeny>(
        targetType: 'ToolApprovalDeny',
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
      return BoundaryErr<ToolApprovalDeny>(
        targetType: 'ToolApprovalDeny',
        violations: violations,
      );
    }
    return BoundaryOk<ToolApprovalDeny>(
      ToolApprovalDeny.fromTrusted(reason: _reason!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ToolApprovalDeny',
      );
    }
    final map = <String, Object?>{'policy': 'tool_approval_deny'};
    map['reason'] = this.reason;
    return map;
  }

  static ZorphyBoundaryResult<ToolApprovalDeny> fromJson(
    Map<String, dynamic> json,
  ) {
    return ToolApprovalDeny.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ToolApprovalDeny].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ToolApprovalDeny, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      reasonPointer => ZorphyLens<ToolApprovalDeny, Object?>(
        path: reasonPointer,
        get: (root) => root.reason,
        set: (root, value) => root.copyWith(reason: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class ToolApprovalDenyCopyWith {
  ToolApprovalDeny call({String? reason});
}

final class _ToolApprovalDenyCopyWith implements ToolApprovalDenyCopyWith {
  const _ToolApprovalDenyCopyWith(this._value);

  final ToolApprovalDeny _value;

  @override
  ToolApprovalDeny call({Object? reason}) {
    _value;
    return ToolApprovalDeny.fromTrusted(
      reason: reason == null ? _value.reason : reason as String,
    );
  }
}

class ToolApprovalPolicyMockData {
  ToolApprovalPolicyMockData._();

  static ToolApprovalPolicy single({int seed = 0, int depth = 0}) {
    return switch (seed % 3) {
      0 => ToolApprovalAutoMockData.single(seed: seed, depth: depth),
      1 => ToolApprovalAskMockData.single(seed: seed, depth: depth),
      2 => ToolApprovalDenyMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static ToolApprovalPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ToolApprovalPolicy> list({int count = 10}) {
    return List<ToolApprovalPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ToolApprovalAutoMockData {
  ToolApprovalAutoMockData._();

  static ToolApprovalAuto single({int seed = 0, int depth = 0}) {
    return const ToolApprovalAuto();
  }

  static ToolApprovalAuto? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ToolApprovalAuto> list({int count = 10}) {
    return List<ToolApprovalAuto>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ToolApprovalAskMockData {
  ToolApprovalAskMockData._();

  static ToolApprovalAsk single({int seed = 0, int depth = 0}) {
    return ToolApprovalAsk.fromTrusted(toolNames: ['toolnames-${seed}']);
  }

  static ToolApprovalAsk? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ToolApprovalAsk> list({int count = 10}) {
    return List<ToolApprovalAsk>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ToolApprovalDenyMockData {
  ToolApprovalDenyMockData._();

  static ToolApprovalDeny single({int seed = 0, int depth = 0}) {
    return ToolApprovalDeny.fromTrusted(reason: 'reason-${seed}');
  }

  static ToolApprovalDeny? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ToolApprovalDeny> list({int count = 10}) {
    return List<ToolApprovalDeny>.generate(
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

List<Object?>? _boundaryList(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is List<Object?>) {
    return value;
  }
  if (value is List) {
    return List<Object?>.of(value);
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'List<Object?>',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [ToolApprovalAsk] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ToolApprovalAsk.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ToolApprovalAskLenses {
  const ToolApprovalAskLenses();

  ZorphyLens<ToolApprovalAsk, List<String>> get toolNames =>
      const ZorphyLens<ToolApprovalAsk, List<String>>(
        path: ToolApprovalAsk.toolNamesPointer,
        get: _getToolNames,
        set: _setToolNames,
      );

  static List<String> _getToolNames(ToolApprovalAsk root) => root.toolNames;

  static ToolApprovalAsk _setToolNames(
    ToolApprovalAsk root,
    List<String> value,
  ) => root.copyWith(toolNames: value);
}

/// Typed lenses over [ToolApprovalDeny] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ToolApprovalDeny.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ToolApprovalDenyLenses {
  const ToolApprovalDenyLenses();

  ZorphyLens<ToolApprovalDeny, String> get reason =>
      const ZorphyLens<ToolApprovalDeny, String>(
        path: ToolApprovalDeny.reasonPointer,
        get: _getReason,
        set: _setReason,
      );

  static String _getReason(ToolApprovalDeny root) => root.reason;

  static ToolApprovalDeny _setReason(ToolApprovalDeny root, String value) =>
      root.copyWith(reason: value);
}

/// Typed field descriptors over [ToolApprovalAsk] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ToolApprovalAskFields.all`.
abstract final class ToolApprovalAskFields {
  static const ZorphyField<ToolApprovalAsk, List<String>> toolNames =
      ZorphyField<ToolApprovalAsk, List<String>>(
        name: 'toolNames',
        jsonKey: 'toolNames',
        pointer: ToolApprovalAsk.toolNamesPointer,
        get: _getToolNames,
        set: _setToolNames,
      );

  static final List<ZorphyField<ToolApprovalAsk, Object?>> all =
      List.unmodifiable([toolNames.asObject]);

  static List<String> _getToolNames(ToolApprovalAsk root) => root.toolNames;

  static ToolApprovalAsk _setToolNames(
    ToolApprovalAsk root,
    List<String> value,
  ) => root.copyWith(toolNames: value);
}

/// Typed field descriptors over [ToolApprovalDeny] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ToolApprovalDenyFields.all`.
abstract final class ToolApprovalDenyFields {
  static const ZorphyField<ToolApprovalDeny, String> reason =
      ZorphyField<ToolApprovalDeny, String>(
        name: 'reason',
        jsonKey: 'reason',
        pointer: ToolApprovalDeny.reasonPointer,
        get: _getReason,
        set: _setReason,
      );

  static final List<ZorphyField<ToolApprovalDeny, Object?>> all =
      List.unmodifiable([reason.asObject]);

  static String _getReason(ToolApprovalDeny root) => root.reason;

  static ToolApprovalDeny _setReason(ToolApprovalDeny root, String value) =>
      root.copyWith(reason: value);
}

/// The reflection-free value descriptor for [ToolApprovalAuto] (arrrrny/zorphy#1167).
final class _ToolApprovalAutoDescriptor
    implements ZorphyValueDescriptor<ToolApprovalAuto> {
  const _ToolApprovalAutoDescriptor._();

  String get typeName {
    return 'ToolApprovalAuto';
  }

  List<Field<ToolApprovalAuto, Object?>> get fields {
    return [];
  }

  Map<String, Object?> toWire(ToolApprovalAuto entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ToolApprovalAuto> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ToolApprovalAuto.fromWire(raw, mode: mode);
  }

  Field<ToolApprovalAuto, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}

/// The reflection-free value descriptor for [ToolApprovalAsk] (arrrrny/zorphy#1167).
final class _ToolApprovalAskDescriptor
    implements ZorphyValueDescriptor<ToolApprovalAsk> {
  const _ToolApprovalAskDescriptor._();

  String get typeName {
    return 'ToolApprovalAsk';
  }

  List<Field<ToolApprovalAsk, Object?>> get fields {
    return [
      Field<ToolApprovalAsk, Object?>(
        'toolNames',
        (entity) => entity.toolNames,
        (entity, value) => entity.copyWith(toolNames: value as List<String>),
      ),
    ];
  }

  Map<String, Object?> toWire(ToolApprovalAsk entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ToolApprovalAsk> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ToolApprovalAsk.fromWire(raw, mode: mode);
  }

  Field<ToolApprovalAsk, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}

/// The reflection-free value descriptor for [ToolApprovalDeny] (arrrrny/zorphy#1167).
final class _ToolApprovalDenyDescriptor
    implements ZorphyValueDescriptor<ToolApprovalDeny> {
  const _ToolApprovalDenyDescriptor._();

  String get typeName {
    return 'ToolApprovalDeny';
  }

  List<Field<ToolApprovalDeny, Object?>> get fields {
    return [
      Field<ToolApprovalDeny, Object?>(
        'reason',
        (entity) => entity.reason,
        (entity, value) => entity.copyWith(reason: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(ToolApprovalDeny entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ToolApprovalDeny> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ToolApprovalDeny.fromWire(raw, mode: mode);
  }

  Field<ToolApprovalDeny, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}

extension ToolApprovalPolicyWhenE on ToolApprovalPolicy {
  T when<T>({
    required T Function(ToolApprovalAuto) toolApprovalAuto,
    required T Function(ToolApprovalAsk) toolApprovalAsk,
    required T Function(ToolApprovalDeny) toolApprovalDeny,
  }) {
    return switch (this) {
      ToolApprovalAuto value => toolApprovalAuto(value),
      ToolApprovalAsk value => toolApprovalAsk(value),
      ToolApprovalDeny value => toolApprovalDeny(value),
    };
  }

  T maybeWhen<T>({
    T Function(ToolApprovalAuto)? toolApprovalAuto,
    T Function(ToolApprovalAsk)? toolApprovalAsk,
    T Function(ToolApprovalDeny)? toolApprovalDeny,
    required T Function() orElse,
  }) {
    final self = this;
    if (self is ToolApprovalAuto) {
      final callback = toolApprovalAuto;
      return callback == null ? orElse() : callback(self);
    }
    if (self is ToolApprovalAsk) {
      final callback = toolApprovalAsk;
      return callback == null ? orElse() : callback(self);
    }
    if (self is ToolApprovalDeny) {
      final callback = toolApprovalDeny;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}

extension ToolApprovalAutoMorphing on ToolApprovalAuto {
  ToolApprovalAsk changeToToolApprovalAsk({required List<String> toolNames}) {
    return ToolApprovalAsk.fromTrusted(toolNames: toolNames);
  }

  ToolApprovalDeny changeToToolApprovalDeny({required String reason}) {
    return ToolApprovalDeny.fromTrusted(reason: reason);
  }
}

extension ToolApprovalAskMorphing on ToolApprovalAsk {
  ToolApprovalAuto changeToToolApprovalAuto() {
    return ToolApprovalAuto.fromTrusted();
  }

  ToolApprovalDeny changeToToolApprovalDeny({required String reason}) {
    return ToolApprovalDeny.fromTrusted(reason: reason);
  }
}

extension ToolApprovalDenyMorphing on ToolApprovalDeny {
  ToolApprovalAuto changeToToolApprovalAuto() {
    return ToolApprovalAuto.fromTrusted();
  }

  ToolApprovalAsk changeToToolApprovalAsk({required List<String> toolNames}) {
    return ToolApprovalAsk.fromTrusted(toolNames: toolNames);
  }
}

final class ToolApprovalPolicyWireCodecs {
  ToolApprovalPolicyWireCodecs._();

  static final ZorphyWireCodecTable<ToolApprovalPolicy> table =
      ZorphyWireCodecTable<ToolApprovalPolicy>(
        <ZorphyWireCodecEntry<ToolApprovalPolicy>>[
          ZorphyWireCodecEntry<ToolApprovalPolicy>(
            typeName: 'tool_approval_auto',
            matches: (Object? value) => value is ToolApprovalAuto,
            encode: (ToolApprovalPolicy value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                ToolApprovalAuto.fromWire(wire).valueOrNull,
          ),
          ZorphyWireCodecEntry<ToolApprovalPolicy>(
            typeName: 'tool_approval_ask',
            matches: (Object? value) => value is ToolApprovalAsk,
            encode: (ToolApprovalPolicy value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                ToolApprovalAsk.fromWire(wire).valueOrNull,
          ),
          ZorphyWireCodecEntry<ToolApprovalPolicy>(
            typeName: 'tool_approval_deny',
            matches: (Object? value) => value is ToolApprovalDeny,
            encode: (ToolApprovalPolicy value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                ToolApprovalDeny.fromWire(wire).valueOrNull,
          ),
        ],
      );
}
