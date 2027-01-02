// dart format width=80
part of 'agent_session_intent.dart';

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

/// Typed lenses over [StartSessionIntent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `StartSessionIntent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class StartSessionIntentLenses {
  const StartSessionIntentLenses();

  ZorphyLens<StartSessionIntent, String> get workingDirectory =>
      const ZorphyLens<StartSessionIntent, String>(
        path: StartSessionIntent.workingDirectoryPointer,
        get: _getWorkingDirectory,
        set: _setWorkingDirectory,
      );

  static String _getWorkingDirectory(StartSessionIntent root) =>
      root.workingDirectory;

  static StartSessionIntent _setWorkingDirectory(
    StartSessionIntent root,
    String value,
  ) => root.copyWith(workingDirectory: value);

  ZorphyLens<StartSessionIntent, String> get modelId =>
      const ZorphyLens<StartSessionIntent, String>(
        path: StartSessionIntent.modelIdPointer,
        get: _getModelId,
        set: _setModelId,
      );

  static String _getModelId(StartSessionIntent root) => root.modelId;

  static StartSessionIntent _setModelId(
    StartSessionIntent root,
    String value,
  ) => root.copyWith(modelId: value);

  ZorphyLens<StartSessionIntent, String> get sessionId =>
      const ZorphyLens<StartSessionIntent, String>(
        path: StartSessionIntent.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(StartSessionIntent root) => root.sessionId;

  static StartSessionIntent _setSessionId(
    StartSessionIntent root,
    String value,
  ) => root.copyWith(sessionId: value);
}

/// Typed lenses over [ResumeSessionIntent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ResumeSessionIntent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ResumeSessionIntentLenses {
  const ResumeSessionIntentLenses();

  ZorphyLens<ResumeSessionIntent, String> get leafEntryId =>
      const ZorphyLens<ResumeSessionIntent, String>(
        path: ResumeSessionIntent.leafEntryIdPointer,
        get: _getLeafEntryId,
        set: _setLeafEntryId,
      );

  static String _getLeafEntryId(ResumeSessionIntent root) => root.leafEntryId;

  static ResumeSessionIntent _setLeafEntryId(
    ResumeSessionIntent root,
    String value,
  ) => root.copyWith(leafEntryId: value);

  ZorphyLens<ResumeSessionIntent, String> get sessionId =>
      const ZorphyLens<ResumeSessionIntent, String>(
        path: ResumeSessionIntent.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(ResumeSessionIntent root) => root.sessionId;

  static ResumeSessionIntent _setSessionId(
    ResumeSessionIntent root,
    String value,
  ) => root.copyWith(sessionId: value);
}

/// Typed lenses over [BranchSessionIntent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `BranchSessionIntent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class BranchSessionIntentLenses {
  const BranchSessionIntentLenses();

  ZorphyLens<BranchSessionIntent, String> get parentEntryId =>
      const ZorphyLens<BranchSessionIntent, String>(
        path: BranchSessionIntent.parentEntryIdPointer,
        get: _getParentEntryId,
        set: _setParentEntryId,
      );

  static String _getParentEntryId(BranchSessionIntent root) =>
      root.parentEntryId;

  static BranchSessionIntent _setParentEntryId(
    BranchSessionIntent root,
    String value,
  ) => root.copyWith(parentEntryId: value);

  ZorphyLens<BranchSessionIntent, String> get sessionId =>
      const ZorphyLens<BranchSessionIntent, String>(
        path: BranchSessionIntent.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(BranchSessionIntent root) => root.sessionId;

  static BranchSessionIntent _setSessionId(
    BranchSessionIntent root,
    String value,
  ) => root.copyWith(sessionId: value);
}

sealed class AgentSessionIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible {
  AgentSessionIntent({required this.sessionId});

  final String sessionId;

  static const ZorphyIntentDescriptor<AgentSessionIntent> descriptor =
      _AgentSessionIntentDescriptor._();

  static const String sessionIdPointer = '/sessionId';

  static const String workingDirectoryPointer = '/workingDirectory';

  static const String modelIdPointer = '/modelId';

  static const String leafEntryIdPointer = '/leafEntryId';

  static const String parentEntryIdPointer = '/parentEntryId';

  static ZorphyBoundaryResult<AgentSessionIntent> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['kind'];
    if (tag is String) {
      switch (tag) {
        case 'start_session_intent':
          return StartSessionIntent.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentSessionIntent>>(
            (value) => BoundaryOk<AgentSessionIntent>(value),
            (error) => BoundaryErr<AgentSessionIntent>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'resume_session_intent':
          return ResumeSessionIntent.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentSessionIntent>>(
            (value) => BoundaryOk<AgentSessionIntent>(value),
            (error) => BoundaryErr<AgentSessionIntent>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'branch_session_intent':
          return BranchSessionIntent.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentSessionIntent>>(
            (value) => BoundaryOk<AgentSessionIntent>(value),
            (error) => BoundaryErr<AgentSessionIntent>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<AgentSessionIntent>(
      targetType: 'AgentSessionIntent',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected: 'String (one of: start_session_intent, resume_session_intent, branch_session_intent)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  String get intentName => r'agent_session';

  bool get replaySafe => false;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'agent_session_intent',
      'sessionId': this.sessionId,
    };
  }

  String intentDigest() =>
      ZorphyIntentDigest.compute(intentName, {'sessionId': this.sessionId});

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentSessionIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentSessionIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      sessionIdPointer => ZorphyLens<AgentSessionIntent, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => switch (root) {
          StartSessionIntent _node => _node.copyWith(
            sessionId: value as String,
          ),
          ResumeSessionIntent _node => _node.copyWith(
            sessionId: value as String,
          ),
          BranchSessionIntent _node => _node.copyWith(
            sessionId: value as String,
          ),
        },
      ),
      workingDirectoryPointer => ZorphyLens<AgentSessionIntent, Object?>(
        path: workingDirectoryPointer,
        get: (root) => switch (root) {
          StartSessionIntent _node => _node.workingDirectory,
          _ => null,
        },
        set: (root, value) => switch (root) {
          StartSessionIntent _node => _node.copyWith(
            workingDirectory: value as String,
          ),
          _ => root,
        },
      ),
      modelIdPointer => ZorphyLens<AgentSessionIntent, Object?>(
        path: modelIdPointer,
        get: (root) => switch (root) {
          StartSessionIntent _node => _node.modelId,
          _ => null,
        },
        set: (root, value) => switch (root) {
          StartSessionIntent _node => _node.copyWith(modelId: value as String),
          _ => root,
        },
      ),
      leafEntryIdPointer => ZorphyLens<AgentSessionIntent, Object?>(
        path: leafEntryIdPointer,
        get: (root) => switch (root) {
          ResumeSessionIntent _node => _node.leafEntryId,
          _ => null,
        },
        set: (root, value) => switch (root) {
          ResumeSessionIntent _node => _node.copyWith(
            leafEntryId: value as String,
          ),
          _ => root,
        },
      ),
      parentEntryIdPointer => ZorphyLens<AgentSessionIntent, Object?>(
        path: parentEntryIdPointer,
        get: (root) => switch (root) {
          BranchSessionIntent _node => _node.parentEntryId,
          _ => null,
        },
        set: (root, value) => switch (root) {
          BranchSessionIntent _node => _node.copyWith(
            parentEntryId: value as String,
          ),
          _ => root,
        },
      ),
      _ => null,
    };
  }
}

final class StartSessionIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        AgentSessionIntent {
  StartSessionIntent({
    required this.workingDirectory,
    required this.modelId,
    required this.sessionId,
  });

  final String workingDirectory;

  final String modelId;

  final String sessionId;

  static const ZorphyIntentDescriptor<StartSessionIntent> descriptor =
      _StartSessionIntentDescriptor._();

  static const StartSessionIntentLenses lenses = StartSessionIntentLenses();

  static const String workingDirectoryPointer = '/workingDirectory';

  static const String modelIdPointer = '/modelId';

  static const String sessionIdPointer = '/sessionId';

  static ZorphyBoundaryResult<StartSessionIntent> fromWire(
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
      return BoundaryErr<StartSessionIntent>(
        targetType: 'StartSessionIntent',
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
    if (tag != 'start_session_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'start_session_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'workingDirectory',
          'modelId',
          'sessionId',
          'kind',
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
    final Object? raw_workingDirectory = rawMap['workingDirectory'];
    final String? _workingDirectory = _boundaryAs<String>(
      raw_workingDirectory,
      '/workingDirectory',
      violations,
    );
    final Object? raw_modelId = rawMap['modelId'];
    final String? _modelId = _boundaryAs<String>(
      raw_modelId,
      '/modelId',
      violations,
    );
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<StartSessionIntent>(
        targetType: 'StartSessionIntent',
        violations: violations,
      );
    }
    return BoundaryOk<StartSessionIntent>(
      StartSessionIntent(
        workingDirectory: _workingDirectory!,
        modelId: _modelId!,
        sessionId: _sessionId!,
      ),
    );
  }

  String get intentName => r'start_session';

  bool get replaySafe => false;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'start_session_intent',
      'workingDirectory': this.workingDirectory,
      'modelId': this.modelId,
      'sessionId': this.sessionId,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'workingDirectory': this.workingDirectory,
    'modelId': this.modelId,
    'sessionId': this.sessionId,
  });

  StartSessionIntentCopyWith get copyWith => _StartSessionIntentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is StartSessionIntent &&
        this.workingDirectory == other.workingDirectory &&
        this.modelId == other.modelId &&
        this.sessionId == other.sessionId;
  }

  @override
  int get hashCode => Object.hashAll([workingDirectory, modelId, sessionId]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [StartSessionIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<StartSessionIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      workingDirectoryPointer => ZorphyLens<StartSessionIntent, Object?>(
        path: workingDirectoryPointer,
        get: (root) => root.workingDirectory,
        set: (root, value) => root.copyWith(workingDirectory: value as String),
      ),
      modelIdPointer => ZorphyLens<StartSessionIntent, Object?>(
        path: modelIdPointer,
        get: (root) => root.modelId,
        set: (root, value) => root.copyWith(modelId: value as String),
      ),
      sessionIdPointer => ZorphyLens<StartSessionIntent, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class StartSessionIntentCopyWith {
  StartSessionIntent call({
    String? workingDirectory,
    String? modelId,
    String? sessionId,
  });
}

final class _StartSessionIntentCopyWith implements StartSessionIntentCopyWith {
  const _StartSessionIntentCopyWith(this._value);

  final StartSessionIntent _value;

  @override
  StartSessionIntent call({
    Object? workingDirectory,
    Object? modelId,
    Object? sessionId,
  }) {
    _value;
    return StartSessionIntent(
      workingDirectory: workingDirectory == null
          ? _value.workingDirectory
          : workingDirectory as String,
      modelId: modelId == null ? _value.modelId : modelId as String,
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
    );
  }
}

final class ResumeSessionIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        AgentSessionIntent,
        ZfaReplayDeclaringIntent {
  ResumeSessionIntent({required this.leafEntryId, required this.sessionId});

  final String leafEntryId;

  final String sessionId;

  static const ZorphyIntentDescriptor<ResumeSessionIntent> descriptor =
      _ResumeSessionIntentDescriptor._();

  static const ResumeSessionIntentLenses lenses = ResumeSessionIntentLenses();

  static const String leafEntryIdPointer = '/leafEntryId';

  static const String sessionIdPointer = '/sessionId';

  static ZorphyBoundaryResult<ResumeSessionIntent> fromWire(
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
      return BoundaryErr<ResumeSessionIntent>(
        targetType: 'ResumeSessionIntent',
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
    if (tag != 'resume_session_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'resume_session_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{'leafEntryId', 'sessionId', 'kind'}.contains(key)) {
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
    final Object? raw_leafEntryId = rawMap['leafEntryId'];
    final String? _leafEntryId = _boundaryAs<String>(
      raw_leafEntryId,
      '/leafEntryId',
      violations,
    );
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ResumeSessionIntent>(
        targetType: 'ResumeSessionIntent',
        violations: violations,
      );
    }
    return BoundaryOk<ResumeSessionIntent>(
      ResumeSessionIntent(leafEntryId: _leafEntryId!, sessionId: _sessionId!),
    );
  }

  String get intentName => r'resume_session';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'resume_session_intent',
      'leafEntryId': this.leafEntryId,
      'sessionId': this.sessionId,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'leafEntryId': this.leafEntryId,
    'sessionId': this.sessionId,
  });

  ResumeSessionIntentCopyWith get copyWith =>
      _ResumeSessionIntentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is ResumeSessionIntent &&
        this.leafEntryId == other.leafEntryId &&
        this.sessionId == other.sessionId;
  }

  @override
  int get hashCode => Object.hashAll([leafEntryId, sessionId]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ResumeSessionIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ResumeSessionIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      leafEntryIdPointer => ZorphyLens<ResumeSessionIntent, Object?>(
        path: leafEntryIdPointer,
        get: (root) => root.leafEntryId,
        set: (root, value) => root.copyWith(leafEntryId: value as String),
      ),
      sessionIdPointer => ZorphyLens<ResumeSessionIntent, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class ResumeSessionIntentCopyWith {
  ResumeSessionIntent call({String? leafEntryId, String? sessionId});
}

final class _ResumeSessionIntentCopyWith
    implements ResumeSessionIntentCopyWith {
  const _ResumeSessionIntentCopyWith(this._value);

  final ResumeSessionIntent _value;

  @override
  ResumeSessionIntent call({Object? leafEntryId, Object? sessionId}) {
    _value;
    return ResumeSessionIntent(
      leafEntryId: leafEntryId == null
          ? _value.leafEntryId
          : leafEntryId as String,
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
    );
  }
}

final class BranchSessionIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        AgentSessionIntent,
        ZfaReplayDeclaringIntent {
  BranchSessionIntent({required this.parentEntryId, required this.sessionId});

  final String parentEntryId;

  final String sessionId;

  static const ZorphyIntentDescriptor<BranchSessionIntent> descriptor =
      _BranchSessionIntentDescriptor._();

  static const BranchSessionIntentLenses lenses = BranchSessionIntentLenses();

  static const String parentEntryIdPointer = '/parentEntryId';

  static const String sessionIdPointer = '/sessionId';

  static ZorphyBoundaryResult<BranchSessionIntent> fromWire(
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
      return BoundaryErr<BranchSessionIntent>(
        targetType: 'BranchSessionIntent',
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
    if (tag != 'branch_session_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'branch_session_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{'parentEntryId', 'sessionId', 'kind'}.contains(key)) {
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
    final Object? raw_parentEntryId = rawMap['parentEntryId'];
    final String? _parentEntryId = _boundaryAs<String>(
      raw_parentEntryId,
      '/parentEntryId',
      violations,
    );
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<BranchSessionIntent>(
        targetType: 'BranchSessionIntent',
        violations: violations,
      );
    }
    return BoundaryOk<BranchSessionIntent>(
      BranchSessionIntent(
        parentEntryId: _parentEntryId!,
        sessionId: _sessionId!,
      ),
    );
  }

  String get intentName => r'branch_session';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'branch_session_intent',
      'parentEntryId': this.parentEntryId,
      'sessionId': this.sessionId,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'parentEntryId': this.parentEntryId,
    'sessionId': this.sessionId,
  });

  BranchSessionIntentCopyWith get copyWith =>
      _BranchSessionIntentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is BranchSessionIntent &&
        this.parentEntryId == other.parentEntryId &&
        this.sessionId == other.sessionId;
  }

  @override
  int get hashCode => Object.hashAll([parentEntryId, sessionId]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [BranchSessionIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<BranchSessionIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      parentEntryIdPointer => ZorphyLens<BranchSessionIntent, Object?>(
        path: parentEntryIdPointer,
        get: (root) => root.parentEntryId,
        set: (root, value) => root.copyWith(parentEntryId: value as String),
      ),
      sessionIdPointer => ZorphyLens<BranchSessionIntent, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class BranchSessionIntentCopyWith {
  BranchSessionIntent call({String? parentEntryId, String? sessionId});
}

final class _BranchSessionIntentCopyWith
    implements BranchSessionIntentCopyWith {
  const _BranchSessionIntentCopyWith(this._value);

  final BranchSessionIntent _value;

  @override
  BranchSessionIntent call({Object? parentEntryId, Object? sessionId}) {
    _value;
    return BranchSessionIntent(
      parentEntryId: parentEntryId == null
          ? _value.parentEntryId
          : parentEntryId as String,
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
    );
  }
}

class _AgentSessionIntentDescriptor
    implements ZorphyIntentDescriptor<AgentSessionIntent> {
  const _AgentSessionIntentDescriptor._();

  String get intentName => r'agent_session';

  bool get replaySafe => false;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<AgentSessionIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<AgentSessionIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return AgentSessionIntent.fromWire(raw);
  }
}

class _StartSessionIntentDescriptor
    implements ZorphyIntentDescriptor<StartSessionIntent> {
  const _StartSessionIntentDescriptor._();

  String get intentName => r'start_session';

  bool get replaySafe => false;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<StartSessionIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<StartSessionIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return StartSessionIntent.fromWire(raw);
  }
}

class _ResumeSessionIntentDescriptor
    implements ZorphyIntentDescriptor<ResumeSessionIntent> {
  const _ResumeSessionIntentDescriptor._();

  String get intentName => r'resume_session';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<ResumeSessionIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<ResumeSessionIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return ResumeSessionIntent.fromWire(raw);
  }
}

class _BranchSessionIntentDescriptor
    implements ZorphyIntentDescriptor<BranchSessionIntent> {
  const _BranchSessionIntentDescriptor._();

  String get intentName => r'branch_session';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<BranchSessionIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<BranchSessionIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return BranchSessionIntent.fromWire(raw);
  }
}

bool _zorphyIntentIdentical(Object? a, Object? b) {
  return identical(a, b);
}

class AgentSessionIntentMockData {
  AgentSessionIntentMockData._();

  static AgentSessionIntent single({int seed = 0, int depth = 0}) {
    return switch (seed % 3) {
      0 => StartSessionIntentMockData.single(seed: seed, depth: depth),
      1 => ResumeSessionIntentMockData.single(seed: seed, depth: depth),
      2 => BranchSessionIntentMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static AgentSessionIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentSessionIntent> list({int count = 10}) {
    return List<AgentSessionIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentSessionIntentWireFixtures {
  AgentSessionIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentSessionIntentMockData.single(seed: seed).toWire();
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
    maps.add(Map<String, Object?>.of(base)..remove('workingDirectory'));
    maps.add(Map<String, Object?>.of(base)..['workingDirectory'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('modelId'));
    maps.add(Map<String, Object?>.of(base)..['modelId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    final base1 = validMap(seed: 1);
    maps.add(Map<String, Object?>.of(base1)..remove('leafEntryId'));
    maps.add(Map<String, Object?>.of(base1)..['leafEntryId'] = 12345);
    maps.add(Map<String, Object?>.of(base1)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base1)..['sessionId'] = 12345);
    final base2 = validMap(seed: 2);
    maps.add(Map<String, Object?>.of(base2)..remove('parentEntryId'));
    maps.add(Map<String, Object?>.of(base2)..['parentEntryId'] = 12345);
    maps.add(Map<String, Object?>.of(base2)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base2)..['sessionId'] = 12345);
    return maps;
  }
}

class StartSessionIntentMockData {
  StartSessionIntentMockData._();

  static StartSessionIntent single({int seed = 0, int depth = 0}) {
    return StartSessionIntent(
      workingDirectory: 'workingdirectory-${seed}',
      modelId: 'modelid-${seed}',
      sessionId: 'sessionid-${seed}',
    );
  }

  static StartSessionIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<StartSessionIntent> list({int count = 10}) {
    return List<StartSessionIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class StartSessionIntentWireFixtures {
  StartSessionIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return StartSessionIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('workingDirectory'));
    maps.add(Map<String, Object?>.of(base)..['workingDirectory'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('modelId'));
    maps.add(Map<String, Object?>.of(base)..['modelId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    return maps;
  }
}

class ResumeSessionIntentMockData {
  ResumeSessionIntentMockData._();

  static ResumeSessionIntent single({int seed = 0, int depth = 0}) {
    return ResumeSessionIntent(
      leafEntryId: 'leafentryid-${seed}',
      sessionId: 'sessionid-${seed}',
    );
  }

  static ResumeSessionIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ResumeSessionIntent> list({int count = 10}) {
    return List<ResumeSessionIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ResumeSessionIntentWireFixtures {
  ResumeSessionIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ResumeSessionIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('leafEntryId'));
    maps.add(Map<String, Object?>.of(base)..['leafEntryId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    return maps;
  }
}

class BranchSessionIntentMockData {
  BranchSessionIntentMockData._();

  static BranchSessionIntent single({int seed = 0, int depth = 0}) {
    return BranchSessionIntent(
      parentEntryId: 'parententryid-${seed}',
      sessionId: 'sessionid-${seed}',
    );
  }

  static BranchSessionIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<BranchSessionIntent> list({int count = 10}) {
    return List<BranchSessionIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class BranchSessionIntentWireFixtures {
  BranchSessionIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return BranchSessionIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('parentEntryId'));
    maps.add(Map<String, Object?>.of(base)..['parentEntryId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    return maps;
  }
}

final class AgentSessionIntentWireCodecs {
  AgentSessionIntentWireCodecs._();

  static final ZorphyWireCodecTable<AgentSessionIntent> table =
      ZorphyWireCodecTable<AgentSessionIntent>(
        <ZorphyWireCodecEntry<AgentSessionIntent>>[
          ZorphyWireCodecEntry<AgentSessionIntent>(
            typeName: 'start_session_intent',
            matches: (Object? value) => value is StartSessionIntent,
            encode: (AgentSessionIntent value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                StartSessionIntent.fromWire(wire).valueOrNull,
            decodeResult:
                (
                  Map<String, Object?> wire, {
                  ZorphyWireMode? mode,
                  int? maxDepth,
                }) => StartSessionIntent.fromWire(
                  wire,
                  mode: mode ?? ZorphyWireMode.tolerant,
                  maxDepth: maxDepth ?? 64,
                ),
          ),
          ZorphyWireCodecEntry<AgentSessionIntent>(
            typeName: 'resume_session_intent',
            matches: (Object? value) => value is ResumeSessionIntent,
            encode: (AgentSessionIntent value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                ResumeSessionIntent.fromWire(wire).valueOrNull,
            decodeResult:
                (
                  Map<String, Object?> wire, {
                  ZorphyWireMode? mode,
                  int? maxDepth,
                }) => ResumeSessionIntent.fromWire(
                  wire,
                  mode: mode ?? ZorphyWireMode.tolerant,
                  maxDepth: maxDepth ?? 64,
                ),
          ),
          ZorphyWireCodecEntry<AgentSessionIntent>(
            typeName: 'branch_session_intent',
            matches: (Object? value) => value is BranchSessionIntent,
            encode: (AgentSessionIntent value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                BranchSessionIntent.fromWire(wire).valueOrNull,
            decodeResult:
                (
                  Map<String, Object?> wire, {
                  ZorphyWireMode? mode,
                  int? maxDepth,
                }) => BranchSessionIntent.fromWire(
                  wire,
                  mode: mode ?? ZorphyWireMode.tolerant,
                  maxDepth: maxDepth ?? 64,
                ),
          ),
        ],
      );
}
