// dart format width=80
part of 'agent_turn_intent.dart';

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

/// Typed lenses over [PromptAgentIntent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `PromptAgentIntent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class PromptAgentIntentLenses {
  const PromptAgentIntentLenses();

  ZorphyLens<PromptAgentIntent, String> get prompt =>
      const ZorphyLens<PromptAgentIntent, String>(
        path: PromptAgentIntent.promptPointer,
        get: _getPrompt,
        set: _setPrompt,
      );

  static String _getPrompt(PromptAgentIntent root) => root.prompt;

  static PromptAgentIntent _setPrompt(PromptAgentIntent root, String value) =>
      root.copyWith(prompt: value);

  ZorphyLens<PromptAgentIntent, String> get sessionId =>
      const ZorphyLens<PromptAgentIntent, String>(
        path: PromptAgentIntent.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(PromptAgentIntent root) => root.sessionId;

  static PromptAgentIntent _setSessionId(
    PromptAgentIntent root,
    String value,
  ) => root.copyWith(sessionId: value);

  ZorphyLens<PromptAgentIntent, int> get turnIndex =>
      const ZorphyLens<PromptAgentIntent, int>(
        path: PromptAgentIntent.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static int _getTurnIndex(PromptAgentIntent root) => root.turnIndex;

  static PromptAgentIntent _setTurnIndex(PromptAgentIntent root, int value) =>
      root.copyWith(turnIndex: value);
}

/// Typed lenses over [SteerAgentIntent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `SteerAgentIntent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class SteerAgentIntentLenses {
  const SteerAgentIntentLenses();

  ZorphyLens<SteerAgentIntent, String> get instruction =>
      const ZorphyLens<SteerAgentIntent, String>(
        path: SteerAgentIntent.instructionPointer,
        get: _getInstruction,
        set: _setInstruction,
      );

  static String _getInstruction(SteerAgentIntent root) => root.instruction;

  static SteerAgentIntent _setInstruction(
    SteerAgentIntent root,
    String value,
  ) => root.copyWith(instruction: value);

  ZorphyLens<SteerAgentIntent, String> get sessionId =>
      const ZorphyLens<SteerAgentIntent, String>(
        path: SteerAgentIntent.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(SteerAgentIntent root) => root.sessionId;

  static SteerAgentIntent _setSessionId(SteerAgentIntent root, String value) =>
      root.copyWith(sessionId: value);

  ZorphyLens<SteerAgentIntent, int> get turnIndex =>
      const ZorphyLens<SteerAgentIntent, int>(
        path: SteerAgentIntent.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static int _getTurnIndex(SteerAgentIntent root) => root.turnIndex;

  static SteerAgentIntent _setTurnIndex(SteerAgentIntent root, int value) =>
      root.copyWith(turnIndex: value);
}

/// Typed lenses over [FollowUpAgentIntent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `FollowUpAgentIntent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class FollowUpAgentIntentLenses {
  const FollowUpAgentIntentLenses();

  ZorphyLens<FollowUpAgentIntent, String> get prompt =>
      const ZorphyLens<FollowUpAgentIntent, String>(
        path: FollowUpAgentIntent.promptPointer,
        get: _getPrompt,
        set: _setPrompt,
      );

  static String _getPrompt(FollowUpAgentIntent root) => root.prompt;

  static FollowUpAgentIntent _setPrompt(
    FollowUpAgentIntent root,
    String value,
  ) => root.copyWith(prompt: value);

  ZorphyLens<FollowUpAgentIntent, String> get sessionId =>
      const ZorphyLens<FollowUpAgentIntent, String>(
        path: FollowUpAgentIntent.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(FollowUpAgentIntent root) => root.sessionId;

  static FollowUpAgentIntent _setSessionId(
    FollowUpAgentIntent root,
    String value,
  ) => root.copyWith(sessionId: value);

  ZorphyLens<FollowUpAgentIntent, int> get turnIndex =>
      const ZorphyLens<FollowUpAgentIntent, int>(
        path: FollowUpAgentIntent.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static int _getTurnIndex(FollowUpAgentIntent root) => root.turnIndex;

  static FollowUpAgentIntent _setTurnIndex(
    FollowUpAgentIntent root,
    int value,
  ) => root.copyWith(turnIndex: value);
}

/// Typed lenses over [AbortTurnIntent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AbortTurnIntent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AbortTurnIntentLenses {
  const AbortTurnIntentLenses();

  ZorphyLens<AbortTurnIntent, String> get sessionId =>
      const ZorphyLens<AbortTurnIntent, String>(
        path: AbortTurnIntent.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(AbortTurnIntent root) => root.sessionId;

  static AbortTurnIntent _setSessionId(AbortTurnIntent root, String value) =>
      root.copyWith(sessionId: value);

  ZorphyLens<AbortTurnIntent, int> get turnIndex =>
      const ZorphyLens<AbortTurnIntent, int>(
        path: AbortTurnIntent.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static int _getTurnIndex(AbortTurnIntent root) => root.turnIndex;

  static AbortTurnIntent _setTurnIndex(AbortTurnIntent root, int value) =>
      root.copyWith(turnIndex: value);
}

sealed class AgentTurnIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible {
  AgentTurnIntent({required this.sessionId, required this.turnIndex});

  final String sessionId;

  final int turnIndex;

  static const ZorphyIntentDescriptor<AgentTurnIntent> descriptor =
      _AgentTurnIntentDescriptor._();

  static const String sessionIdPointer = '/sessionId';

  static const String turnIndexPointer = '/turnIndex';

  static const String promptPointer = '/prompt';

  static const String instructionPointer = '/instruction';

  static ZorphyBoundaryResult<AgentTurnIntent> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['kind'];
    if (tag is String) {
      switch (tag) {
        case 'prompt_agent_intent':
          return PromptAgentIntent.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentTurnIntent>>(
            (value) => BoundaryOk<AgentTurnIntent>(value),
            (error) => BoundaryErr<AgentTurnIntent>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'steer_agent_intent':
          return SteerAgentIntent.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentTurnIntent>>(
            (value) => BoundaryOk<AgentTurnIntent>(value),
            (error) => BoundaryErr<AgentTurnIntent>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'follow_up_agent_intent':
          return FollowUpAgentIntent.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentTurnIntent>>(
            (value) => BoundaryOk<AgentTurnIntent>(value),
            (error) => BoundaryErr<AgentTurnIntent>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'abort_turn_intent':
          return AbortTurnIntent.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentTurnIntent>>(
            (value) => BoundaryOk<AgentTurnIntent>(value),
            (error) => BoundaryErr<AgentTurnIntent>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<AgentTurnIntent>(
      targetType: 'AgentTurnIntent',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected: 'String (one of: prompt_agent_intent, steer_agent_intent, follow_up_agent_intent, abort_turn_intent)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  String get intentName => r'agent_turn';

  bool get replaySafe => false;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'agent_turn_intent',
      'sessionId': this.sessionId,
      'turnIndex': this.turnIndex,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'sessionId': this.sessionId,
    'turnIndex': this.turnIndex,
  });

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentTurnIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentTurnIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      sessionIdPointer => ZorphyLens<AgentTurnIntent, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => switch (root) {
          PromptAgentIntent _node => _node.copyWith(sessionId: value as String),
          SteerAgentIntent _node => _node.copyWith(sessionId: value as String),
          FollowUpAgentIntent _node => _node.copyWith(
            sessionId: value as String,
          ),
          AbortTurnIntent _node => _node.copyWith(sessionId: value as String),
        },
      ),
      turnIndexPointer => ZorphyLens<AgentTurnIntent, Object?>(
        path: turnIndexPointer,
        get: (root) => root.turnIndex,
        set: (root, value) => switch (root) {
          PromptAgentIntent _node => _node.copyWith(turnIndex: value as int),
          SteerAgentIntent _node => _node.copyWith(turnIndex: value as int),
          FollowUpAgentIntent _node => _node.copyWith(turnIndex: value as int),
          AbortTurnIntent _node => _node.copyWith(turnIndex: value as int),
        },
      ),
      promptPointer => ZorphyLens<AgentTurnIntent, Object?>(
        path: promptPointer,
        get: (root) => switch (root) {
          PromptAgentIntent _node => _node.prompt,
          FollowUpAgentIntent _node => _node.prompt,
          _ => null,
        },
        set: (root, value) => switch (root) {
          PromptAgentIntent _node => _node.copyWith(prompt: value as String),
          FollowUpAgentIntent _node => _node.copyWith(prompt: value as String),
          _ => root,
        },
      ),
      instructionPointer => ZorphyLens<AgentTurnIntent, Object?>(
        path: instructionPointer,
        get: (root) => switch (root) {
          SteerAgentIntent _node => _node.instruction,
          _ => null,
        },
        set: (root, value) => switch (root) {
          SteerAgentIntent _node => _node.copyWith(
            instruction: value as String,
          ),
          _ => root,
        },
      ),
      _ => null,
    };
  }
}

final class PromptAgentIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        AgentTurnIntent {
  PromptAgentIntent({
    required this.prompt,
    required this.sessionId,
    required this.turnIndex,
  });

  final String prompt;

  final String sessionId;

  final int turnIndex;

  static const ZorphyIntentDescriptor<PromptAgentIntent> descriptor =
      _PromptAgentIntentDescriptor._();

  static const PromptAgentIntentLenses lenses = PromptAgentIntentLenses();

  static const String promptPointer = '/prompt';

  static const String sessionIdPointer = '/sessionId';

  static const String turnIndexPointer = '/turnIndex';

  static ZorphyBoundaryResult<PromptAgentIntent> fromWire(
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
      return BoundaryErr<PromptAgentIntent>(
        targetType: 'PromptAgentIntent',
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
    if (tag != 'prompt_agent_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'prompt_agent_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'prompt',
          'sessionId',
          'turnIndex',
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
    final Object? raw_prompt = rawMap['prompt'];
    final String? _prompt = _boundaryAs<String>(
      raw_prompt,
      '/prompt',
      violations,
    );
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    final Object? raw_turnIndex = rawMap['turnIndex'];
    final int? _turnIndex = _boundaryAs<int>(
      raw_turnIndex,
      '/turnIndex',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<PromptAgentIntent>(
        targetType: 'PromptAgentIntent',
        violations: violations,
      );
    }
    return BoundaryOk<PromptAgentIntent>(
      PromptAgentIntent(
        prompt: _prompt!,
        sessionId: _sessionId!,
        turnIndex: _turnIndex!,
      ),
    );
  }

  String get intentName => r'prompt_agent';

  bool get replaySafe => false;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'prompt_agent_intent',
      'prompt': this.prompt,
      'sessionId': this.sessionId,
      'turnIndex': this.turnIndex,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'prompt': this.prompt,
    'sessionId': this.sessionId,
    'turnIndex': this.turnIndex,
  });

  PromptAgentIntentCopyWith get copyWith => _PromptAgentIntentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is PromptAgentIntent &&
        this.prompt == other.prompt &&
        this.sessionId == other.sessionId &&
        this.turnIndex == other.turnIndex;
  }

  @override
  int get hashCode => Object.hashAll([prompt, sessionId, turnIndex]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [PromptAgentIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<PromptAgentIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      promptPointer => ZorphyLens<PromptAgentIntent, Object?>(
        path: promptPointer,
        get: (root) => root.prompt,
        set: (root, value) => root.copyWith(prompt: value as String),
      ),
      sessionIdPointer => ZorphyLens<PromptAgentIntent, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      turnIndexPointer => ZorphyLens<PromptAgentIntent, Object?>(
        path: turnIndexPointer,
        get: (root) => root.turnIndex,
        set: (root, value) => root.copyWith(turnIndex: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class PromptAgentIntentCopyWith {
  PromptAgentIntent call({String? prompt, String? sessionId, int? turnIndex});
}

final class _PromptAgentIntentCopyWith implements PromptAgentIntentCopyWith {
  const _PromptAgentIntentCopyWith(this._value);

  final PromptAgentIntent _value;

  @override
  PromptAgentIntent call({
    Object? prompt,
    Object? sessionId,
    Object? turnIndex,
  }) {
    _value;
    return PromptAgentIntent(
      prompt: prompt == null ? _value.prompt : prompt as String,
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
      turnIndex: turnIndex == null ? _value.turnIndex : turnIndex as int,
    );
  }
}

final class SteerAgentIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        AgentTurnIntent,
        ZfaReplayDeclaringIntent {
  SteerAgentIntent({
    required this.instruction,
    required this.sessionId,
    required this.turnIndex,
  });

  final String instruction;

  final String sessionId;

  final int turnIndex;

  static const ZorphyIntentDescriptor<SteerAgentIntent> descriptor =
      _SteerAgentIntentDescriptor._();

  static const SteerAgentIntentLenses lenses = SteerAgentIntentLenses();

  static const String instructionPointer = '/instruction';

  static const String sessionIdPointer = '/sessionId';

  static const String turnIndexPointer = '/turnIndex';

  static ZorphyBoundaryResult<SteerAgentIntent> fromWire(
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
      return BoundaryErr<SteerAgentIntent>(
        targetType: 'SteerAgentIntent',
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
    if (tag != 'steer_agent_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'steer_agent_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'instruction',
          'sessionId',
          'turnIndex',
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
    final Object? raw_instruction = rawMap['instruction'];
    final String? _instruction = _boundaryAs<String>(
      raw_instruction,
      '/instruction',
      violations,
    );
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    final Object? raw_turnIndex = rawMap['turnIndex'];
    final int? _turnIndex = _boundaryAs<int>(
      raw_turnIndex,
      '/turnIndex',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<SteerAgentIntent>(
        targetType: 'SteerAgentIntent',
        violations: violations,
      );
    }
    return BoundaryOk<SteerAgentIntent>(
      SteerAgentIntent(
        instruction: _instruction!,
        sessionId: _sessionId!,
        turnIndex: _turnIndex!,
      ),
    );
  }

  String get intentName => r'steer_agent';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'steer_agent_intent',
      'instruction': this.instruction,
      'sessionId': this.sessionId,
      'turnIndex': this.turnIndex,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'instruction': this.instruction,
    'sessionId': this.sessionId,
    'turnIndex': this.turnIndex,
  });

  SteerAgentIntentCopyWith get copyWith => _SteerAgentIntentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is SteerAgentIntent &&
        this.instruction == other.instruction &&
        this.sessionId == other.sessionId &&
        this.turnIndex == other.turnIndex;
  }

  @override
  int get hashCode => Object.hashAll([instruction, sessionId, turnIndex]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [SteerAgentIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<SteerAgentIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      instructionPointer => ZorphyLens<SteerAgentIntent, Object?>(
        path: instructionPointer,
        get: (root) => root.instruction,
        set: (root, value) => root.copyWith(instruction: value as String),
      ),
      sessionIdPointer => ZorphyLens<SteerAgentIntent, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      turnIndexPointer => ZorphyLens<SteerAgentIntent, Object?>(
        path: turnIndexPointer,
        get: (root) => root.turnIndex,
        set: (root, value) => root.copyWith(turnIndex: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class SteerAgentIntentCopyWith {
  SteerAgentIntent call({
    String? instruction,
    String? sessionId,
    int? turnIndex,
  });
}

final class _SteerAgentIntentCopyWith implements SteerAgentIntentCopyWith {
  const _SteerAgentIntentCopyWith(this._value);

  final SteerAgentIntent _value;

  @override
  SteerAgentIntent call({
    Object? instruction,
    Object? sessionId,
    Object? turnIndex,
  }) {
    _value;
    return SteerAgentIntent(
      instruction: instruction == null
          ? _value.instruction
          : instruction as String,
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
      turnIndex: turnIndex == null ? _value.turnIndex : turnIndex as int,
    );
  }
}

final class FollowUpAgentIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        AgentTurnIntent {
  FollowUpAgentIntent({
    required this.prompt,
    required this.sessionId,
    required this.turnIndex,
  });

  final String prompt;

  final String sessionId;

  final int turnIndex;

  static const ZorphyIntentDescriptor<FollowUpAgentIntent> descriptor =
      _FollowUpAgentIntentDescriptor._();

  static const FollowUpAgentIntentLenses lenses = FollowUpAgentIntentLenses();

  static const String promptPointer = '/prompt';

  static const String sessionIdPointer = '/sessionId';

  static const String turnIndexPointer = '/turnIndex';

  static ZorphyBoundaryResult<FollowUpAgentIntent> fromWire(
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
      return BoundaryErr<FollowUpAgentIntent>(
        targetType: 'FollowUpAgentIntent',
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
    if (tag != 'follow_up_agent_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'follow_up_agent_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'prompt',
          'sessionId',
          'turnIndex',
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
    final Object? raw_prompt = rawMap['prompt'];
    final String? _prompt = _boundaryAs<String>(
      raw_prompt,
      '/prompt',
      violations,
    );
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    final Object? raw_turnIndex = rawMap['turnIndex'];
    final int? _turnIndex = _boundaryAs<int>(
      raw_turnIndex,
      '/turnIndex',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<FollowUpAgentIntent>(
        targetType: 'FollowUpAgentIntent',
        violations: violations,
      );
    }
    return BoundaryOk<FollowUpAgentIntent>(
      FollowUpAgentIntent(
        prompt: _prompt!,
        sessionId: _sessionId!,
        turnIndex: _turnIndex!,
      ),
    );
  }

  String get intentName => r'follow_up_agent';

  bool get replaySafe => false;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'follow_up_agent_intent',
      'prompt': this.prompt,
      'sessionId': this.sessionId,
      'turnIndex': this.turnIndex,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'prompt': this.prompt,
    'sessionId': this.sessionId,
    'turnIndex': this.turnIndex,
  });

  FollowUpAgentIntentCopyWith get copyWith =>
      _FollowUpAgentIntentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is FollowUpAgentIntent &&
        this.prompt == other.prompt &&
        this.sessionId == other.sessionId &&
        this.turnIndex == other.turnIndex;
  }

  @override
  int get hashCode => Object.hashAll([prompt, sessionId, turnIndex]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [FollowUpAgentIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<FollowUpAgentIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      promptPointer => ZorphyLens<FollowUpAgentIntent, Object?>(
        path: promptPointer,
        get: (root) => root.prompt,
        set: (root, value) => root.copyWith(prompt: value as String),
      ),
      sessionIdPointer => ZorphyLens<FollowUpAgentIntent, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      turnIndexPointer => ZorphyLens<FollowUpAgentIntent, Object?>(
        path: turnIndexPointer,
        get: (root) => root.turnIndex,
        set: (root, value) => root.copyWith(turnIndex: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class FollowUpAgentIntentCopyWith {
  FollowUpAgentIntent call({String? prompt, String? sessionId, int? turnIndex});
}

final class _FollowUpAgentIntentCopyWith
    implements FollowUpAgentIntentCopyWith {
  const _FollowUpAgentIntentCopyWith(this._value);

  final FollowUpAgentIntent _value;

  @override
  FollowUpAgentIntent call({
    Object? prompt,
    Object? sessionId,
    Object? turnIndex,
  }) {
    _value;
    return FollowUpAgentIntent(
      prompt: prompt == null ? _value.prompt : prompt as String,
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
      turnIndex: turnIndex == null ? _value.turnIndex : turnIndex as int,
    );
  }
}

final class AbortTurnIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        AgentTurnIntent,
        ZfaReplayDeclaringIntent {
  AbortTurnIntent({required this.sessionId, required this.turnIndex});

  final String sessionId;

  final int turnIndex;

  static const ZorphyIntentDescriptor<AbortTurnIntent> descriptor =
      _AbortTurnIntentDescriptor._();

  static const AbortTurnIntentLenses lenses = AbortTurnIntentLenses();

  static const String sessionIdPointer = '/sessionId';

  static const String turnIndexPointer = '/turnIndex';

  static ZorphyBoundaryResult<AbortTurnIntent> fromWire(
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
      return BoundaryErr<AbortTurnIntent>(
        targetType: 'AbortTurnIntent',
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
    if (tag != 'abort_turn_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'abort_turn_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{'sessionId', 'turnIndex', 'kind'}.contains(key)) {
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
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      '/sessionId',
      violations,
    );
    final Object? raw_turnIndex = rawMap['turnIndex'];
    final int? _turnIndex = _boundaryAs<int>(
      raw_turnIndex,
      '/turnIndex',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<AbortTurnIntent>(
        targetType: 'AbortTurnIntent',
        violations: violations,
      );
    }
    return BoundaryOk<AbortTurnIntent>(
      AbortTurnIntent(sessionId: _sessionId!, turnIndex: _turnIndex!),
    );
  }

  String get intentName => r'abort_turn';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{
      'kind': 'abort_turn_intent',
      'sessionId': this.sessionId,
      'turnIndex': this.turnIndex,
    };
  }

  String intentDigest() => ZorphyIntentDigest.compute(intentName, {
    'sessionId': this.sessionId,
    'turnIndex': this.turnIndex,
  });

  AbortTurnIntentCopyWith get copyWith => _AbortTurnIntentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is AbortTurnIntent &&
        this.sessionId == other.sessionId &&
        this.turnIndex == other.turnIndex;
  }

  @override
  int get hashCode => Object.hashAll([sessionId, turnIndex]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AbortTurnIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AbortTurnIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      sessionIdPointer => ZorphyLens<AbortTurnIntent, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      turnIndexPointer => ZorphyLens<AbortTurnIntent, Object?>(
        path: turnIndexPointer,
        get: (root) => root.turnIndex,
        set: (root, value) => root.copyWith(turnIndex: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class AbortTurnIntentCopyWith {
  AbortTurnIntent call({String? sessionId, int? turnIndex});
}

final class _AbortTurnIntentCopyWith implements AbortTurnIntentCopyWith {
  const _AbortTurnIntentCopyWith(this._value);

  final AbortTurnIntent _value;

  @override
  AbortTurnIntent call({Object? sessionId, Object? turnIndex}) {
    _value;
    return AbortTurnIntent(
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
      turnIndex: turnIndex == null ? _value.turnIndex : turnIndex as int,
    );
  }
}

class _AgentTurnIntentDescriptor
    implements ZorphyIntentDescriptor<AgentTurnIntent> {
  const _AgentTurnIntentDescriptor._();

  String get intentName => r'agent_turn';

  bool get replaySafe => false;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<AgentTurnIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<AgentTurnIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return AgentTurnIntent.fromWire(raw);
  }
}

class _PromptAgentIntentDescriptor
    implements ZorphyIntentDescriptor<PromptAgentIntent> {
  const _PromptAgentIntentDescriptor._();

  String get intentName => r'prompt_agent';

  bool get replaySafe => false;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<PromptAgentIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<PromptAgentIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return PromptAgentIntent.fromWire(raw);
  }
}

class _SteerAgentIntentDescriptor
    implements ZorphyIntentDescriptor<SteerAgentIntent> {
  const _SteerAgentIntentDescriptor._();

  String get intentName => r'steer_agent';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<SteerAgentIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<SteerAgentIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return SteerAgentIntent.fromWire(raw);
  }
}

class _FollowUpAgentIntentDescriptor
    implements ZorphyIntentDescriptor<FollowUpAgentIntent> {
  const _FollowUpAgentIntentDescriptor._();

  String get intentName => r'follow_up_agent';

  bool get replaySafe => false;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<FollowUpAgentIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<FollowUpAgentIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return FollowUpAgentIntent.fromWire(raw);
  }
}

class _AbortTurnIntentDescriptor
    implements ZorphyIntentDescriptor<AbortTurnIntent> {
  const _AbortTurnIntentDescriptor._();

  String get intentName => r'abort_turn';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<AbortTurnIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<AbortTurnIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return AbortTurnIntent.fromWire(raw);
  }
}

bool _zorphyIntentIdentical(Object? a, Object? b) {
  return identical(a, b);
}

class AgentTurnIntentMockData {
  AgentTurnIntentMockData._();

  static AgentTurnIntent single({int seed = 0, int depth = 0}) {
    return switch (seed % 4) {
      0 => PromptAgentIntentMockData.single(seed: seed, depth: depth),
      1 => SteerAgentIntentMockData.single(seed: seed, depth: depth),
      2 => FollowUpAgentIntentMockData.single(seed: seed, depth: depth),
      3 => AbortTurnIntentMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static AgentTurnIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentTurnIntent> list({int count = 10}) {
    return List<AgentTurnIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentTurnIntentWireFixtures {
  AgentTurnIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentTurnIntentMockData.single(seed: seed).toWire();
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
    maps.add(Map<String, Object?>.of(base)..remove('prompt'));
    maps.add(Map<String, Object?>.of(base)..['prompt'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base)..['turnIndex'] = 'not-an-int');
    final base1 = validMap(seed: 1);
    maps.add(Map<String, Object?>.of(base1)..remove('instruction'));
    maps.add(Map<String, Object?>.of(base1)..['instruction'] = 12345);
    maps.add(Map<String, Object?>.of(base1)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base1)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base1)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base1)..['turnIndex'] = 'not-an-int');
    final base2 = validMap(seed: 2);
    maps.add(Map<String, Object?>.of(base2)..remove('prompt'));
    maps.add(Map<String, Object?>.of(base2)..['prompt'] = 12345);
    maps.add(Map<String, Object?>.of(base2)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base2)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base2)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base2)..['turnIndex'] = 'not-an-int');
    final base3 = validMap(seed: 3);
    maps.add(Map<String, Object?>.of(base3)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base3)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base3)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base3)..['turnIndex'] = 'not-an-int');
    return maps;
  }
}

class PromptAgentIntentMockData {
  PromptAgentIntentMockData._();

  static PromptAgentIntent single({int seed = 0, int depth = 0}) {
    return PromptAgentIntent(
      prompt: 'prompt-${seed}',
      sessionId: 'sessionid-${seed}',
      turnIndex: seed % 97 + 781,
    );
  }

  static PromptAgentIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<PromptAgentIntent> list({int count = 10}) {
    return List<PromptAgentIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class PromptAgentIntentWireFixtures {
  PromptAgentIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return PromptAgentIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('prompt'));
    maps.add(Map<String, Object?>.of(base)..['prompt'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base)..['turnIndex'] = 'not-an-int');
    return maps;
  }
}

class SteerAgentIntentMockData {
  SteerAgentIntentMockData._();

  static SteerAgentIntent single({int seed = 0, int depth = 0}) {
    return SteerAgentIntent(
      instruction: 'instruction-${seed}',
      sessionId: 'sessionid-${seed}',
      turnIndex: seed % 97 + 781,
    );
  }

  static SteerAgentIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<SteerAgentIntent> list({int count = 10}) {
    return List<SteerAgentIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class SteerAgentIntentWireFixtures {
  SteerAgentIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return SteerAgentIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('instruction'));
    maps.add(Map<String, Object?>.of(base)..['instruction'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base)..['turnIndex'] = 'not-an-int');
    return maps;
  }
}

class FollowUpAgentIntentMockData {
  FollowUpAgentIntentMockData._();

  static FollowUpAgentIntent single({int seed = 0, int depth = 0}) {
    return FollowUpAgentIntent(
      prompt: 'prompt-${seed}',
      sessionId: 'sessionid-${seed}',
      turnIndex: seed % 97 + 781,
    );
  }

  static FollowUpAgentIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<FollowUpAgentIntent> list({int count = 10}) {
    return List<FollowUpAgentIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class FollowUpAgentIntentWireFixtures {
  FollowUpAgentIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return FollowUpAgentIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('prompt'));
    maps.add(Map<String, Object?>.of(base)..['prompt'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base)..['turnIndex'] = 'not-an-int');
    return maps;
  }
}

class AbortTurnIntentMockData {
  AbortTurnIntentMockData._();

  static AbortTurnIntent single({int seed = 0, int depth = 0}) {
    return AbortTurnIntent(
      sessionId: 'sessionid-${seed}',
      turnIndex: seed % 97 + 781,
    );
  }

  static AbortTurnIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AbortTurnIntent> list({int count = 10}) {
    return List<AbortTurnIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AbortTurnIntentWireFixtures {
  AbortTurnIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AbortTurnIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base)..['turnIndex'] = 'not-an-int');
    return maps;
  }
}

final class AgentTurnIntentWireCodecs {
  AgentTurnIntentWireCodecs._();

  static final ZorphyWireCodecTable<AgentTurnIntent>
  table = ZorphyWireCodecTable<AgentTurnIntent>(<
    ZorphyWireCodecEntry<AgentTurnIntent>
  >[
    ZorphyWireCodecEntry<AgentTurnIntent>(
      typeName: 'prompt_agent_intent',
      matches: (Object? value) => value is PromptAgentIntent,
      encode: (AgentTurnIntent value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          PromptAgentIntent.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              PromptAgentIntent.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AgentTurnIntent>(
      typeName: 'steer_agent_intent',
      matches: (Object? value) => value is SteerAgentIntent,
      encode: (AgentTurnIntent value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          SteerAgentIntent.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              SteerAgentIntent.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AgentTurnIntent>(
      typeName: 'follow_up_agent_intent',
      matches: (Object? value) => value is FollowUpAgentIntent,
      encode: (AgentTurnIntent value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          FollowUpAgentIntent.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              FollowUpAgentIntent.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AgentTurnIntent>(
      typeName: 'abort_turn_intent',
      matches: (Object? value) => value is AbortTurnIntent,
      encode: (AgentTurnIntent value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          AbortTurnIntent.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              AbortTurnIntent.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
  ]);
}
