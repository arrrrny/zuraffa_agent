// dart format width=80
part of 'tool_approval_intent.dart';

// ignore_for_file: type=lint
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

/// Typed lenses over [ApproveToolIntent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ApproveToolIntent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ApproveToolIntentLenses {
  const ApproveToolIntentLenses();

  ZorphyLens<ApproveToolIntent, String> get toolCallId =>
      const ZorphyLens<ApproveToolIntent, String>(
        path: ApproveToolIntent.toolCallIdPointer,
        get: _getToolCallId,
        set: _setToolCallId,
      );

  static String _getToolCallId(ApproveToolIntent root) => root.toolCallId;

  static ApproveToolIntent _setToolCallId(
    ApproveToolIntent root,
    String value,
  ) => root.copyWith(toolCallId: value);
}

/// Typed lenses over [RejectToolIntent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `RejectToolIntent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class RejectToolIntentLenses {
  const RejectToolIntentLenses();

  ZorphyLens<RejectToolIntent, String> get reason =>
      const ZorphyLens<RejectToolIntent, String>(
        path: RejectToolIntent.reasonPointer,
        get: _getReason,
        set: _setReason,
      );

  static String _getReason(RejectToolIntent root) => root.reason;

  static RejectToolIntent _setReason(RejectToolIntent root, String value) =>
      root.copyWith(reason: value);

  ZorphyLens<RejectToolIntent, String> get toolCallId =>
      const ZorphyLens<RejectToolIntent, String>(
        path: RejectToolIntent.toolCallIdPointer,
        get: _getToolCallId,
        set: _setToolCallId,
      );

  static String _getToolCallId(RejectToolIntent root) => root.toolCallId;

  static RejectToolIntent _setToolCallId(RejectToolIntent root, String value) =>
      root.copyWith(toolCallId: value);
}

sealed class ToolApprovalIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible {
  ToolApprovalIntent({required this.toolCallId});

  final String toolCallId;

  static const ZorphyIntentDescriptor<ToolApprovalIntent> descriptor =
      _ToolApprovalIntentDescriptor._();

  static const String toolCallIdPointer = '/toolCallId';

  static const String reasonPointer = '/reason';

  static ZorphyBoundaryResult<ToolApprovalIntent> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['kind'];
    if (tag is String) {
      switch (tag) {
        case 'approve_tool_intent':
          return ApproveToolIntent.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ToolApprovalIntent>>(
            (value) => BoundaryOk<ToolApprovalIntent>(value),
            (error) => BoundaryErr<ToolApprovalIntent>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'reject_tool_intent':
          return RejectToolIntent.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ToolApprovalIntent>>(
            (value) => BoundaryOk<ToolApprovalIntent>(value),
            (error) => BoundaryErr<ToolApprovalIntent>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<ToolApprovalIntent>(
      targetType: 'ToolApprovalIntent',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected: 'String (one of: approve_tool_intent, reject_tool_intent)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  String get intentName => r'tool_approval';

  bool get replaySafe => false;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'tool_approval_intent',
      'toolCallId': this.toolCallId,
    };
  }

  String intentDigest() =>
      ZorphyIntentDigest.compute(intentName, {'toolCallId': this.toolCallId});

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ToolApprovalIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ToolApprovalIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      toolCallIdPointer => ZorphyLens<ToolApprovalIntent, Object?>(
        path: toolCallIdPointer,
        get: (root) => root.toolCallId,
        set: (root, value) => switch (root) {
          ApproveToolIntent _node => _node.copyWith(
            toolCallId: value as String,
          ),
          RejectToolIntent _node => _node.copyWith(toolCallId: value as String),
        },
      ),
      reasonPointer => ZorphyLens<ToolApprovalIntent, Object?>(
        path: reasonPointer,
        get: (root) => switch (root) {
          RejectToolIntent _node => _node.reason,
          _ => null,
        },
        set: (root, value) => switch (root) {
          RejectToolIntent _node => _node.copyWith(reason: value as String),
          _ => root,
        },
      ),
      _ => null,
    };
  }
}

final class ApproveToolIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        ToolApprovalIntent {
  ApproveToolIntent({required this.toolCallId});

  final String toolCallId;

  static const ZorphyIntentDescriptor<ApproveToolIntent> descriptor =
      _ApproveToolIntentDescriptor._();

  static const ApproveToolIntentLenses lenses = ApproveToolIntentLenses();

  static const String toolCallIdPointer = '/toolCallId';

  static ZorphyBoundaryResult<ApproveToolIntent> fromWire(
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
      return BoundaryErr<ApproveToolIntent>(
        targetType: 'ApproveToolIntent',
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
    final Object? tag = rawMap['kind'];
    if (tag != 'approve_tool_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'approve_tool_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{'toolCallId', 'kind'}.contains(key)) {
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
    final Object? raw_toolCallId = rawMap['toolCallId'];
    final String? _toolCallId = _boundaryAs<String>(
      raw_toolCallId,
      '/toolCallId',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ApproveToolIntent>(
        targetType: 'ApproveToolIntent',
        violations: violations,
      );
    }
    return BoundaryOk<ApproveToolIntent>(
      ApproveToolIntent(toolCallId: _toolCallId!),
    );
  }

  String get intentName => r'approve_tool';

  bool get replaySafe => false;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'approve_tool_intent',
      'toolCallId': this.toolCallId,
    };
  }

  String intentDigest() =>
      ZorphyIntentDigest.compute(intentName, {'toolCallId': this.toolCallId});

  ApproveToolIntentCopyWith get copyWith => _ApproveToolIntentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is ApproveToolIntent && this.toolCallId == other.toolCallId;
  }

  @override
  int get hashCode => Object.hashAll([toolCallId]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ApproveToolIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ApproveToolIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      toolCallIdPointer => ZorphyLens<ApproveToolIntent, Object?>(
        path: toolCallIdPointer,
        get: (root) => root.toolCallId,
        set: (root, value) => root.copyWith(toolCallId: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class ApproveToolIntentCopyWith {
  ApproveToolIntent call({String? toolCallId});
}

final class _ApproveToolIntentCopyWith implements ApproveToolIntentCopyWith {
  const _ApproveToolIntentCopyWith(this._value);

  final ApproveToolIntent _value;

  @override
  ApproveToolIntent call({Object? toolCallId}) {
    _value;
    return ApproveToolIntent(
      toolCallId: toolCallId == null ? _value.toolCallId : toolCallId as String,
    );
  }
}

final class RejectToolIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        ToolApprovalIntent,
        ZfaReplayDeclaringIntent {
  RejectToolIntent({required this.reason, required this.toolCallId});

  final String reason;

  final String toolCallId;

  static const ZorphyIntentDescriptor<RejectToolIntent> descriptor =
      _RejectToolIntentDescriptor._();

  static const RejectToolIntentLenses lenses = RejectToolIntentLenses();

  static const String reasonPointer = '/reason';

  static const String toolCallIdPointer = '/toolCallId';

  static ZorphyBoundaryResult<RejectToolIntent> fromWire(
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
      return BoundaryErr<RejectToolIntent>(
        targetType: 'RejectToolIntent',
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
    final Object? tag = rawMap['kind'];
    if (tag != 'reject_tool_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'reject_tool_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{'reason', 'toolCallId', 'kind'}.contains(key)) {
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
      '/reason',
      violations,
    );
    final Object? raw_toolCallId = rawMap['toolCallId'];
    final String? _toolCallId = _boundaryAs<String>(
      raw_toolCallId,
      '/toolCallId',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<RejectToolIntent>(
        targetType: 'RejectToolIntent',
        violations: violations,
      );
    }
    return BoundaryOk<RejectToolIntent>(
      RejectToolIntent(reason: _reason!, toolCallId: _toolCallId!),
    );
  }

  String get intentName => r'reject_tool';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'reject_tool_intent',
      'reason': this.reason,
      'toolCallId': this.toolCallId,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'reason': this.reason,
    'toolCallId': this.toolCallId,
  });

  RejectToolIntentCopyWith get copyWith => _RejectToolIntentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is RejectToolIntent &&
        this.reason == other.reason &&
        this.toolCallId == other.toolCallId;
  }

  @override
  int get hashCode => Object.hashAll([reason, toolCallId]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [RejectToolIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<RejectToolIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      reasonPointer => ZorphyLens<RejectToolIntent, Object?>(
        path: reasonPointer,
        get: (root) => root.reason,
        set: (root, value) => root.copyWith(reason: value as String),
      ),
      toolCallIdPointer => ZorphyLens<RejectToolIntent, Object?>(
        path: toolCallIdPointer,
        get: (root) => root.toolCallId,
        set: (root, value) => root.copyWith(toolCallId: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class RejectToolIntentCopyWith {
  RejectToolIntent call({String? reason, String? toolCallId});
}

final class _RejectToolIntentCopyWith implements RejectToolIntentCopyWith {
  const _RejectToolIntentCopyWith(this._value);

  final RejectToolIntent _value;

  @override
  RejectToolIntent call({Object? reason, Object? toolCallId}) {
    _value;
    return RejectToolIntent(
      reason: reason == null ? _value.reason : reason as String,
      toolCallId: toolCallId == null ? _value.toolCallId : toolCallId as String,
    );
  }
}

class _ToolApprovalIntentDescriptor
    implements ZorphyIntentDescriptor<ToolApprovalIntent> {
  const _ToolApprovalIntentDescriptor._();

  String get intentName => r'tool_approval';

  bool get replaySafe => false;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<ToolApprovalIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<ToolApprovalIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return ToolApprovalIntent.fromWire(raw);
  }
}

class _ApproveToolIntentDescriptor
    implements ZorphyIntentDescriptor<ApproveToolIntent> {
  const _ApproveToolIntentDescriptor._();

  String get intentName => r'approve_tool';

  bool get replaySafe => false;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<ApproveToolIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<ApproveToolIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return ApproveToolIntent.fromWire(raw);
  }
}

class _RejectToolIntentDescriptor
    implements ZorphyIntentDescriptor<RejectToolIntent> {
  const _RejectToolIntentDescriptor._();

  String get intentName => r'reject_tool';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<RejectToolIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<RejectToolIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return RejectToolIntent.fromWire(raw);
  }
}

bool _zorphyIntentIdentical(Object? a, Object? b) {
  return identical(a, b);
}

class ToolApprovalIntentMockData {
  ToolApprovalIntentMockData._();

  static ToolApprovalIntent single({int seed = 0, int depth = 0}) {
    return switch (seed % 2) {
      0 => ApproveToolIntentMockData.single(seed: seed, depth: depth),
      1 => RejectToolIntentMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static ToolApprovalIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ToolApprovalIntent> list({int count = 10}) {
    return List<ToolApprovalIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ToolApprovalIntentWireFixtures {
  ToolApprovalIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ToolApprovalIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(
      Map<String, Object?>.of(base)..remove('kind'),
    ); // missing discriminator
    maps.add(
      Map<String, Object?>.of(base)..['kind'] = '__unknown_discriminator__',
    ); // unknown discriminator
    maps.add(Map<String, Object?>.of(base)..remove('toolCallId'));
    maps.add(Map<String, Object?>.of(base)..['toolCallId'] = 12345);
    final base1 = validMap(seed: 1);
    maps.add(Map<String, Object?>.of(base1)..remove('reason'));
    maps.add(Map<String, Object?>.of(base1)..['reason'] = 12345);
    maps.add(Map<String, Object?>.of(base1)..remove('toolCallId'));
    maps.add(Map<String, Object?>.of(base1)..['toolCallId'] = 12345);
    return maps;
  }
}

class ApproveToolIntentMockData {
  ApproveToolIntentMockData._();

  static ApproveToolIntent single({int seed = 0, int depth = 0}) {
    return ApproveToolIntent(toolCallId: 'toolcallid-${seed}');
  }

  static ApproveToolIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ApproveToolIntent> list({int count = 10}) {
    return List<ApproveToolIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ApproveToolIntentWireFixtures {
  ApproveToolIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ApproveToolIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('toolCallId'));
    maps.add(Map<String, Object?>.of(base)..['toolCallId'] = 12345);
    return maps;
  }
}

class RejectToolIntentMockData {
  RejectToolIntentMockData._();

  static RejectToolIntent single({int seed = 0, int depth = 0}) {
    return RejectToolIntent(
      reason: 'reason-${seed}',
      toolCallId: 'toolcallid-${seed}',
    );
  }

  static RejectToolIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<RejectToolIntent> list({int count = 10}) {
    return List<RejectToolIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class RejectToolIntentWireFixtures {
  RejectToolIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return RejectToolIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('reason'));
    maps.add(Map<String, Object?>.of(base)..['reason'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('toolCallId'));
    maps.add(Map<String, Object?>.of(base)..['toolCallId'] = 12345);
    return maps;
  }
}

final class ToolApprovalIntentWireCodecs {
  ToolApprovalIntentWireCodecs._();

  static final ZorphyWireCodecTable<ToolApprovalIntent> table =
      ZorphyWireCodecTable<ToolApprovalIntent>(
        <ZorphyWireCodecEntry<ToolApprovalIntent>>[
          ZorphyWireCodecEntry<ToolApprovalIntent>(
            typeName: 'approve_tool_intent',
            matches: (Object? value) => value is ApproveToolIntent,
            encode: (ToolApprovalIntent value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                ApproveToolIntent.fromWire(wire).valueOrNull,
            decodeResult:
                (
                  Map<String, Object?> wire, {
                  ZorphyWireMode? mode,
                  int? maxDepth,
                }) => ApproveToolIntent.fromWire(
                  wire,
                  mode: mode ?? ZorphyWireMode.tolerant,
                  maxDepth: maxDepth ?? 64,
                ),
          ),
          ZorphyWireCodecEntry<ToolApprovalIntent>(
            typeName: 'reject_tool_intent',
            matches: (Object? value) => value is RejectToolIntent,
            encode: (ToolApprovalIntent value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                RejectToolIntent.fromWire(wire).valueOrNull,
            decodeResult:
                (
                  Map<String, Object?> wire, {
                  ZorphyWireMode? mode,
                  int? maxDepth,
                }) => RejectToolIntent.fromWire(
                  wire,
                  mode: mode ?? ZorphyWireMode.tolerant,
                  maxDepth: maxDepth ?? 64,
                ),
          ),
        ],
      );
}
