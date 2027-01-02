// dart format width=80
part of 'agent_session_document.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

sealed class AgentRunPhase
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const AgentRunPhase();

  static const ZorphyValueDescriptor<AgentRunPhase> descriptor =
      _AgentRunPhaseDescriptor._();

  static const String turnIndexPointer = '/turnIndex';

  static const String streamingThoughtPointer = '/streamingThought';

  static const String streamingTextPointer = '/streamingText';

  static const String toolCallIdPointer = '/toolCallId';

  static const String toolNamePointer = '/toolName';

  static const String argsPointer = '/args';

  static const String failurePointer = '/failure';

  static ZorphyBoundaryResult<AgentRunPhase> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['phase'];
    if (tag is String) {
      switch (tag) {
        case 'agent_run_phase_idle':
          return AgentRunPhaseIdle.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentRunPhase>>(
            (value) => BoundaryOk<AgentRunPhase>(value),
            (error) => BoundaryErr<AgentRunPhase>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'agent_run_phase_thinking':
          return AgentRunPhaseThinking.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentRunPhase>>(
            (value) => BoundaryOk<AgentRunPhase>(value),
            (error) => BoundaryErr<AgentRunPhase>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'agent_run_phase_streaming':
          return AgentRunPhaseStreaming.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentRunPhase>>(
            (value) => BoundaryOk<AgentRunPhase>(value),
            (error) => BoundaryErr<AgentRunPhase>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'agent_run_phase_executing_tool':
          return AgentRunPhaseExecutingTool.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentRunPhase>>(
            (value) => BoundaryOk<AgentRunPhase>(value),
            (error) => BoundaryErr<AgentRunPhase>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'agent_run_phase_awaiting_approval':
          return AgentRunPhaseAwaitingApproval.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentRunPhase>>(
            (value) => BoundaryOk<AgentRunPhase>(value),
            (error) => BoundaryErr<AgentRunPhase>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'agent_run_phase_compacting':
          return AgentRunPhaseCompacting.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentRunPhase>>(
            (value) => BoundaryOk<AgentRunPhase>(value),
            (error) => BoundaryErr<AgentRunPhase>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'agent_run_phase_failed':
          return AgentRunPhaseFailed.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AgentRunPhase>>(
            (value) => BoundaryOk<AgentRunPhase>(value),
            (error) => BoundaryErr<AgentRunPhase>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<AgentRunPhase>(
      targetType: 'AgentRunPhase',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/phase',
          expected: 'String (one of: agent_run_phase_idle, agent_run_phase_thinking, agent_run_phase_streaming, agent_run_phase_executing_tool, agent_run_phase_awaiting_approval, agent_run_phase_compacting, agent_run_phase_failed)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64});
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
      turnIndexPointer => ZorphyLens<AgentRunPhase, Object?>(
        path: turnIndexPointer,
        get: (root) => switch (root) {
          AgentRunPhaseThinking _node => _node.turnIndex,
          AgentRunPhaseStreaming _node => _node.turnIndex,
          _ => null,
        },
        set: (root, value) => switch (root) {
          AgentRunPhaseThinking _node => _node.copyWith(
            turnIndex: value as int,
          ),
          AgentRunPhaseStreaming _node => _node.copyWith(
            turnIndex: value as int,
          ),
          _ => root,
        },
      ),
      streamingThoughtPointer => ZorphyLens<AgentRunPhase, Object?>(
        path: streamingThoughtPointer,
        get: (root) => switch (root) {
          AgentRunPhaseThinking _node => _node.streamingThought,
          _ => null,
        },
        set: (root, value) => switch (root) {
          AgentRunPhaseThinking _node => _node.copyWith(
            streamingThought: value as String,
          ),
          _ => root,
        },
      ),
      streamingTextPointer => ZorphyLens<AgentRunPhase, Object?>(
        path: streamingTextPointer,
        get: (root) => switch (root) {
          AgentRunPhaseStreaming _node => _node.streamingText,
          _ => null,
        },
        set: (root, value) => switch (root) {
          AgentRunPhaseStreaming _node => _node.copyWith(
            streamingText: value as String,
          ),
          _ => root,
        },
      ),
      toolCallIdPointer => ZorphyLens<AgentRunPhase, Object?>(
        path: toolCallIdPointer,
        get: (root) => switch (root) {
          AgentRunPhaseExecutingTool _node => _node.toolCallId,
          AgentRunPhaseAwaitingApproval _node => _node.toolCallId,
          _ => null,
        },
        set: (root, value) => switch (root) {
          AgentRunPhaseExecutingTool _node => _node.copyWith(
            toolCallId: value as String,
          ),
          AgentRunPhaseAwaitingApproval _node => _node.copyWith(
            toolCallId: value as String,
          ),
          _ => root,
        },
      ),
      toolNamePointer => ZorphyLens<AgentRunPhase, Object?>(
        path: toolNamePointer,
        get: (root) => switch (root) {
          AgentRunPhaseExecutingTool _node => _node.toolName,
          AgentRunPhaseAwaitingApproval _node => _node.toolName,
          _ => null,
        },
        set: (root, value) => switch (root) {
          AgentRunPhaseExecutingTool _node => _node.copyWith(
            toolName: value as String,
          ),
          AgentRunPhaseAwaitingApproval _node => _node.copyWith(
            toolName: value as String,
          ),
          _ => root,
        },
      ),
      argsPointer => ZorphyLens<AgentRunPhase, Object?>(
        path: argsPointer,
        get: (root) => switch (root) {
          AgentRunPhaseAwaitingApproval _node => _node.args,
          _ => null,
        },
        set: (root, value) => switch (root) {
          AgentRunPhaseAwaitingApproval _node => _node.copyWith(
            args: value as Map<String, Object?>,
          ),
          _ => root,
        },
      ),
      failurePointer => ZorphyLens<AgentRunPhase, Object?>(
        path: failurePointer,
        get: (root) => switch (root) {
          AgentRunPhaseFailed _node => _node.failure,
          _ => null,
        },
        set: (root, value) => switch (root) {
          AgentRunPhaseFailed _node => _node.copyWith(
            failure: value as AgentRunFailure,
          ),
          _ => root,
        },
      ),
      _ => null,
    };
  }
}

final class AgentRunPhaseIdle extends AgentRunPhase
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const AgentRunPhaseIdle.fromTrusted();

  const AgentRunPhaseIdle();

  static const ZorphyValueDescriptor<AgentRunPhaseIdle> descriptor =
      _AgentRunPhaseIdleDescriptor._();

  AgentRunPhaseIdleCopyWith get copyWith => _AgentRunPhaseIdleCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentRunPhaseIdle;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'AgentRunPhaseIdle';

  static ZorphyBoundaryResult<AgentRunPhaseIdle> fromWire(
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
      return BoundaryErr<AgentRunPhaseIdle>(
        targetType: 'AgentRunPhaseIdle',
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
        if (!<String>{'phase'}.contains(key)) {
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
      return BoundaryErr<AgentRunPhaseIdle>(
        targetType: 'AgentRunPhaseIdle',
        violations: violations,
      );
    }
    return BoundaryOk<AgentRunPhaseIdle>(AgentRunPhaseIdle.fromTrusted());
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentRunPhaseIdle',
      );
    }
    final map = <String, Object?>{'phase': 'agent_run_phase_idle'};
    return map;
  }

  static ZorphyBoundaryResult<AgentRunPhaseIdle> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentRunPhaseIdle.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentRunPhaseIdle].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentRunPhaseIdle, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      _ => null,
    };
  }
}

abstract interface class AgentRunPhaseIdleCopyWith {
  AgentRunPhaseIdle call();
}

final class _AgentRunPhaseIdleCopyWith implements AgentRunPhaseIdleCopyWith {
  const _AgentRunPhaseIdleCopyWith(this._value);

  final AgentRunPhaseIdle _value;

  @override
  AgentRunPhaseIdle call() {
    _value;
    return AgentRunPhaseIdle.fromTrusted();
  }
}

final class AgentRunPhaseThinking extends AgentRunPhase
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const AgentRunPhaseThinking.fromTrusted({
    required this.turnIndex,
    required this.streamingThought,
  });

  final int turnIndex;

  final String streamingThought;

  static const AgentRunPhaseThinkingLenses lenses =
      AgentRunPhaseThinkingLenses();

  static const ZorphyValueDescriptor<AgentRunPhaseThinking> descriptor =
      _AgentRunPhaseThinkingDescriptor._();

  static const String turnIndexPointer = '/turnIndex';

  static const String streamingThoughtPointer = '/streamingThought';

  AgentRunPhaseThinkingCopyWith get copyWith =>
      _AgentRunPhaseThinkingCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentRunPhaseThinking &&
        this.turnIndex == other.turnIndex &&
        this.streamingThought == other.streamingThought;
  }

  @override
  int get hashCode => Object.hashAll([turnIndex, streamingThought]);

  @override
  String toString() =>
      'AgentRunPhaseThinking(turnIndex: ${turnIndex}, streamingThought: ${streamingThought})';

  static ZorphyBoundaryResult<AgentRunPhaseThinking> fromWire(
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
      return BoundaryErr<AgentRunPhaseThinking>(
        targetType: 'AgentRunPhaseThinking',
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
        if (!<String>{'turnIndex', 'streamingThought', 'phase'}.contains(key)) {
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
    final Object? raw_turnIndex = rawMap['turnIndex'];
    final int? _turnIndex = _boundaryAs<int>(
      raw_turnIndex,
      turnIndexPointer,
      violations,
    );
    final Object? raw_streamingThought = rawMap['streamingThought'];
    final String? _streamingThought = _boundaryAs<String>(
      raw_streamingThought,
      streamingThoughtPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentRunPhaseThinking>(
        targetType: 'AgentRunPhaseThinking',
        violations: violations,
      );
    }
    return BoundaryOk<AgentRunPhaseThinking>(
      AgentRunPhaseThinking.fromTrusted(
        turnIndex: _turnIndex!,
        streamingThought: _streamingThought!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentRunPhaseThinking',
      );
    }
    final map = <String, Object?>{'phase': 'agent_run_phase_thinking'};
    map['turnIndex'] = this.turnIndex;
    map['streamingThought'] = this.streamingThought;
    return map;
  }

  static ZorphyBoundaryResult<AgentRunPhaseThinking> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentRunPhaseThinking.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentRunPhaseThinking].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentRunPhaseThinking, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      turnIndexPointer => ZorphyLens<AgentRunPhaseThinking, Object?>(
        path: turnIndexPointer,
        get: (root) => root.turnIndex,
        set: (root, value) => root.copyWith(turnIndex: value as int),
      ),
      streamingThoughtPointer => ZorphyLens<AgentRunPhaseThinking, Object?>(
        path: streamingThoughtPointer,
        get: (root) => root.streamingThought,
        set: (root, value) => root.copyWith(streamingThought: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentRunPhaseThinkingCopyWith {
  AgentRunPhaseThinking call({int? turnIndex, String? streamingThought});
}

final class _AgentRunPhaseThinkingCopyWith
    implements AgentRunPhaseThinkingCopyWith {
  const _AgentRunPhaseThinkingCopyWith(this._value);

  final AgentRunPhaseThinking _value;

  @override
  AgentRunPhaseThinking call({Object? turnIndex, Object? streamingThought}) {
    _value;
    return AgentRunPhaseThinking.fromTrusted(
      turnIndex: turnIndex == null ? _value.turnIndex : turnIndex as int,
      streamingThought: streamingThought == null
          ? _value.streamingThought
          : streamingThought as String,
    );
  }
}

final class AgentRunPhaseStreaming extends AgentRunPhase
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const AgentRunPhaseStreaming.fromTrusted({
    required this.turnIndex,
    required this.streamingText,
  });

  final int turnIndex;

  final String streamingText;

  static const AgentRunPhaseStreamingLenses lenses =
      AgentRunPhaseStreamingLenses();

  static const ZorphyValueDescriptor<AgentRunPhaseStreaming> descriptor =
      _AgentRunPhaseStreamingDescriptor._();

  static const String turnIndexPointer = '/turnIndex';

  static const String streamingTextPointer = '/streamingText';

  AgentRunPhaseStreamingCopyWith get copyWith =>
      _AgentRunPhaseStreamingCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentRunPhaseStreaming &&
        this.turnIndex == other.turnIndex &&
        this.streamingText == other.streamingText;
  }

  @override
  int get hashCode => Object.hashAll([turnIndex, streamingText]);

  @override
  String toString() =>
      'AgentRunPhaseStreaming(turnIndex: ${turnIndex}, streamingText: ${streamingText})';

  static ZorphyBoundaryResult<AgentRunPhaseStreaming> fromWire(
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
      return BoundaryErr<AgentRunPhaseStreaming>(
        targetType: 'AgentRunPhaseStreaming',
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
        if (!<String>{'turnIndex', 'streamingText', 'phase'}.contains(key)) {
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
    final Object? raw_turnIndex = rawMap['turnIndex'];
    final int? _turnIndex = _boundaryAs<int>(
      raw_turnIndex,
      turnIndexPointer,
      violations,
    );
    final Object? raw_streamingText = rawMap['streamingText'];
    final String? _streamingText = _boundaryAs<String>(
      raw_streamingText,
      streamingTextPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentRunPhaseStreaming>(
        targetType: 'AgentRunPhaseStreaming',
        violations: violations,
      );
    }
    return BoundaryOk<AgentRunPhaseStreaming>(
      AgentRunPhaseStreaming.fromTrusted(
        turnIndex: _turnIndex!,
        streamingText: _streamingText!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentRunPhaseStreaming',
      );
    }
    final map = <String, Object?>{'phase': 'agent_run_phase_streaming'};
    map['turnIndex'] = this.turnIndex;
    map['streamingText'] = this.streamingText;
    return map;
  }

  static ZorphyBoundaryResult<AgentRunPhaseStreaming> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentRunPhaseStreaming.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentRunPhaseStreaming].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentRunPhaseStreaming, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      turnIndexPointer => ZorphyLens<AgentRunPhaseStreaming, Object?>(
        path: turnIndexPointer,
        get: (root) => root.turnIndex,
        set: (root, value) => root.copyWith(turnIndex: value as int),
      ),
      streamingTextPointer => ZorphyLens<AgentRunPhaseStreaming, Object?>(
        path: streamingTextPointer,
        get: (root) => root.streamingText,
        set: (root, value) => root.copyWith(streamingText: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentRunPhaseStreamingCopyWith {
  AgentRunPhaseStreaming call({int? turnIndex, String? streamingText});
}

final class _AgentRunPhaseStreamingCopyWith
    implements AgentRunPhaseStreamingCopyWith {
  const _AgentRunPhaseStreamingCopyWith(this._value);

  final AgentRunPhaseStreaming _value;

  @override
  AgentRunPhaseStreaming call({Object? turnIndex, Object? streamingText}) {
    _value;
    return AgentRunPhaseStreaming.fromTrusted(
      turnIndex: turnIndex == null ? _value.turnIndex : turnIndex as int,
      streamingText: streamingText == null
          ? _value.streamingText
          : streamingText as String,
    );
  }
}

final class AgentRunPhaseExecutingTool extends AgentRunPhase
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const AgentRunPhaseExecutingTool.fromTrusted({
    required this.toolCallId,
    required this.toolName,
  });

  final String toolCallId;

  final String toolName;

  static const AgentRunPhaseExecutingToolLenses lenses =
      AgentRunPhaseExecutingToolLenses();

  static const ZorphyValueDescriptor<AgentRunPhaseExecutingTool> descriptor =
      _AgentRunPhaseExecutingToolDescriptor._();

  static const String toolCallIdPointer = '/toolCallId';

  static const String toolNamePointer = '/toolName';

  AgentRunPhaseExecutingToolCopyWith get copyWith =>
      _AgentRunPhaseExecutingToolCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentRunPhaseExecutingTool &&
        this.toolCallId == other.toolCallId &&
        this.toolName == other.toolName;
  }

  @override
  int get hashCode => Object.hashAll([toolCallId, toolName]);

  @override
  String toString() =>
      'AgentRunPhaseExecutingTool(toolCallId: ${toolCallId}, toolName: ${toolName})';

  static ZorphyBoundaryResult<AgentRunPhaseExecutingTool> fromWire(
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
      return BoundaryErr<AgentRunPhaseExecutingTool>(
        targetType: 'AgentRunPhaseExecutingTool',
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
        if (!<String>{'toolCallId', 'toolName', 'phase'}.contains(key)) {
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
      toolCallIdPointer,
      violations,
    );
    final Object? raw_toolName = rawMap['toolName'];
    final String? _toolName = _boundaryAs<String>(
      raw_toolName,
      toolNamePointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentRunPhaseExecutingTool>(
        targetType: 'AgentRunPhaseExecutingTool',
        violations: violations,
      );
    }
    return BoundaryOk<AgentRunPhaseExecutingTool>(
      AgentRunPhaseExecutingTool.fromTrusted(
        toolCallId: _toolCallId!,
        toolName: _toolName!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentRunPhaseExecutingTool',
      );
    }
    final map = <String, Object?>{'phase': 'agent_run_phase_executing_tool'};
    map['toolCallId'] = this.toolCallId;
    map['toolName'] = this.toolName;
    return map;
  }

  static ZorphyBoundaryResult<AgentRunPhaseExecutingTool> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentRunPhaseExecutingTool.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentRunPhaseExecutingTool].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentRunPhaseExecutingTool, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      toolCallIdPointer => ZorphyLens<AgentRunPhaseExecutingTool, Object?>(
        path: toolCallIdPointer,
        get: (root) => root.toolCallId,
        set: (root, value) => root.copyWith(toolCallId: value as String),
      ),
      toolNamePointer => ZorphyLens<AgentRunPhaseExecutingTool, Object?>(
        path: toolNamePointer,
        get: (root) => root.toolName,
        set: (root, value) => root.copyWith(toolName: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentRunPhaseExecutingToolCopyWith {
  AgentRunPhaseExecutingTool call({String? toolCallId, String? toolName});
}

final class _AgentRunPhaseExecutingToolCopyWith
    implements AgentRunPhaseExecutingToolCopyWith {
  const _AgentRunPhaseExecutingToolCopyWith(this._value);

  final AgentRunPhaseExecutingTool _value;

  @override
  AgentRunPhaseExecutingTool call({Object? toolCallId, Object? toolName}) {
    _value;
    return AgentRunPhaseExecutingTool.fromTrusted(
      toolCallId: toolCallId == null ? _value.toolCallId : toolCallId as String,
      toolName: toolName == null ? _value.toolName : toolName as String,
    );
  }
}

final class AgentRunPhaseAwaitingApproval extends AgentRunPhase
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  AgentRunPhaseAwaitingApproval.fromTrusted({
    required this.toolCallId,
    required this.toolName,
    required Map<String, Object?> args,
  }) : args = Map<String, Object?>.unmodifiable(args);

  final String toolCallId;

  final String toolName;

  final Map<String, Object?> args;

  static const AgentRunPhaseAwaitingApprovalLenses lenses =
      AgentRunPhaseAwaitingApprovalLenses();

  static const ZorphyValueDescriptor<AgentRunPhaseAwaitingApproval> descriptor =
      _AgentRunPhaseAwaitingApprovalDescriptor._();

  static const String toolCallIdPointer = '/toolCallId';

  static const String toolNamePointer = '/toolName';

  static const String argsPointer = '/args';

  AgentRunPhaseAwaitingApprovalCopyWith get copyWith =>
      _AgentRunPhaseAwaitingApprovalCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentRunPhaseAwaitingApproval &&
        this.toolCallId == other.toolCallId &&
        this.toolName == other.toolName &&
        ZorphyCollections.equals(this.args, other.args);
  }

  @override
  int get hashCode =>
      Object.hashAll([toolCallId, toolName, ZorphyCollections.hash(args)]);

  @override
  String toString() =>
      'AgentRunPhaseAwaitingApproval(toolCallId: ${toolCallId}, toolName: ${toolName}, args: ${args})';

  static ZorphyBoundaryResult<AgentRunPhaseAwaitingApproval> fromWire(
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
      return BoundaryErr<AgentRunPhaseAwaitingApproval>(
        targetType: 'AgentRunPhaseAwaitingApproval',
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
          'toolCallId',
          'toolName',
          'args',
          'phase',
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
    final Object? raw_toolCallId = rawMap['toolCallId'];
    final String? _toolCallId = _boundaryAs<String>(
      raw_toolCallId,
      toolCallIdPointer,
      violations,
    );
    final Object? raw_toolName = rawMap['toolName'];
    final String? _toolName = _boundaryAs<String>(
      raw_toolName,
      toolNamePointer,
      violations,
    );
    final Object? raw_args = rawMap['args'];
    Map<String, Object?>? _args;
    final map_args = _boundaryObject(raw_args, argsPointer, violations);
    if (map_args != null) {
      final decoded_args = <String, Object?>{};
      for (final entry in map_args.entries) {
        final path_args =
            argsPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
        if (map_args[entry.key] == null) {
          decoded_args[entry.key] = null;
        } else {
          final element_args = _boundaryAs<Object?>(
            map_args[entry.key],
            path_args,
            violations,
          );
          if (element_args != null) {
            decoded_args[entry.key] = element_args;
          }
        }
      }
      _args = decoded_args;
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentRunPhaseAwaitingApproval>(
        targetType: 'AgentRunPhaseAwaitingApproval',
        violations: violations,
      );
    }
    return BoundaryOk<AgentRunPhaseAwaitingApproval>(
      AgentRunPhaseAwaitingApproval.fromTrusted(
        toolCallId: _toolCallId!,
        toolName: _toolName!,
        args: _args!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentRunPhaseAwaitingApproval',
      );
    }
    final map = <String, Object?>{'phase': 'agent_run_phase_awaiting_approval'};
    map['toolCallId'] = this.toolCallId;
    map['toolName'] = this.toolName;
    map['args'] = this.args;
    return map;
  }

  static ZorphyBoundaryResult<AgentRunPhaseAwaitingApproval> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentRunPhaseAwaitingApproval.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentRunPhaseAwaitingApproval].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentRunPhaseAwaitingApproval, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      toolCallIdPointer => ZorphyLens<AgentRunPhaseAwaitingApproval, Object?>(
        path: toolCallIdPointer,
        get: (root) => root.toolCallId,
        set: (root, value) => root.copyWith(toolCallId: value as String),
      ),
      toolNamePointer => ZorphyLens<AgentRunPhaseAwaitingApproval, Object?>(
        path: toolNamePointer,
        get: (root) => root.toolName,
        set: (root, value) => root.copyWith(toolName: value as String),
      ),
      argsPointer => ZorphyLens<AgentRunPhaseAwaitingApproval, Object?>(
        path: argsPointer,
        get: (root) => root.args,
        set: (root, value) =>
            root.copyWith(args: value as Map<String, Object?>),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentRunPhaseAwaitingApprovalCopyWith {
  AgentRunPhaseAwaitingApproval call({
    String? toolCallId,
    String? toolName,
    Map<String, Object?>? args,
  });
}

final class _AgentRunPhaseAwaitingApprovalCopyWith
    implements AgentRunPhaseAwaitingApprovalCopyWith {
  const _AgentRunPhaseAwaitingApprovalCopyWith(this._value);

  final AgentRunPhaseAwaitingApproval _value;

  @override
  AgentRunPhaseAwaitingApproval call({
    Object? toolCallId,
    Object? toolName,
    Object? args,
  }) {
    _value;
    return AgentRunPhaseAwaitingApproval.fromTrusted(
      toolCallId: toolCallId == null ? _value.toolCallId : toolCallId as String,
      toolName: toolName == null ? _value.toolName : toolName as String,
      args: args == null ? _value.args : args as Map<String, Object?>,
    );
  }
}

final class AgentRunPhaseCompacting extends AgentRunPhase
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const AgentRunPhaseCompacting.fromTrusted();

  const AgentRunPhaseCompacting();

  static const ZorphyValueDescriptor<AgentRunPhaseCompacting> descriptor =
      _AgentRunPhaseCompactingDescriptor._();

  AgentRunPhaseCompactingCopyWith get copyWith =>
      _AgentRunPhaseCompactingCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentRunPhaseCompacting;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'AgentRunPhaseCompacting';

  static ZorphyBoundaryResult<AgentRunPhaseCompacting> fromWire(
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
      return BoundaryErr<AgentRunPhaseCompacting>(
        targetType: 'AgentRunPhaseCompacting',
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
        if (!<String>{'phase'}.contains(key)) {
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
      return BoundaryErr<AgentRunPhaseCompacting>(
        targetType: 'AgentRunPhaseCompacting',
        violations: violations,
      );
    }
    return BoundaryOk<AgentRunPhaseCompacting>(
      AgentRunPhaseCompacting.fromTrusted(),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentRunPhaseCompacting',
      );
    }
    final map = <String, Object?>{'phase': 'agent_run_phase_compacting'};
    return map;
  }

  static ZorphyBoundaryResult<AgentRunPhaseCompacting> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentRunPhaseCompacting.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentRunPhaseCompacting].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentRunPhaseCompacting, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      _ => null,
    };
  }
}

abstract interface class AgentRunPhaseCompactingCopyWith {
  AgentRunPhaseCompacting call();
}

final class _AgentRunPhaseCompactingCopyWith
    implements AgentRunPhaseCompactingCopyWith {
  const _AgentRunPhaseCompactingCopyWith(this._value);

  final AgentRunPhaseCompacting _value;

  @override
  AgentRunPhaseCompacting call() {
    _value;
    return AgentRunPhaseCompacting.fromTrusted();
  }
}

final class AgentRunPhaseFailed extends AgentRunPhase
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const AgentRunPhaseFailed.fromTrusted({required this.failure});

  final AgentRunFailure failure;

  static const AgentRunPhaseFailedLenses lenses = AgentRunPhaseFailedLenses();

  static const ZorphyValueDescriptor<AgentRunPhaseFailed> descriptor =
      _AgentRunPhaseFailedDescriptor._();

  static const String failurePointer = '/failure';

  AgentRunPhaseFailedCopyWith get copyWith =>
      _AgentRunPhaseFailedCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentRunPhaseFailed && this.failure == other.failure;
  }

  @override
  int get hashCode => Object.hashAll([failure]);

  @override
  String toString() => 'AgentRunPhaseFailed(failure: ${failure})';

  static ZorphyBoundaryResult<AgentRunPhaseFailed> fromWire(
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
      return BoundaryErr<AgentRunPhaseFailed>(
        targetType: 'AgentRunPhaseFailed',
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
        if (!<String>{'failure', 'phase'}.contains(key)) {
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
    final Object? raw_failure = rawMap['failure'];
    AgentRunFailure? _failure;
    final map_failure = _boundaryObject(
      raw_failure,
      failurePointer,
      violations,
    );
    if (map_failure != null) {
      AgentRunFailure.fromWire(
        map_failure,
        mode: mode,
        depth: depth + 1,
        maxDepth: maxDepth,
      ).fold(
        (value) {
          _failure = value;
        },
        (error) => violations.addAll(
          _boundaryPrefix(error.violations, failurePointer),
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentRunPhaseFailed>(
        targetType: 'AgentRunPhaseFailed',
        violations: violations,
      );
    }
    return BoundaryOk<AgentRunPhaseFailed>(
      AgentRunPhaseFailed.fromTrusted(failure: _failure!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentRunPhaseFailed',
      );
    }
    final map = <String, Object?>{'phase': 'agent_run_phase_failed'};
    map['failure'] = this.failure.toWire(depth: depth + 1, maxDepth: maxDepth);
    return map;
  }

  static ZorphyBoundaryResult<AgentRunPhaseFailed> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentRunPhaseFailed.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentRunPhaseFailed].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentRunPhaseFailed, Object?>? resolvePath(String pointer) {
    final separator = pointer.indexOf('/', 1);
    if (separator > 0) {
      final remainder = pointer.substring(separator);
      if (pointer.startsWith('/failure/')) {
        final nested = AgentRunFailure.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<AgentRunPhaseFailed, AgentRunFailure>(
          path: failurePointer,
          get: (root) => root.failure,
          set: (root, value) => root.copyWith(failure: value),
        ).then(nested);
      }
    }
    return switch (pointer) {
      failurePointer => ZorphyLens<AgentRunPhaseFailed, Object?>(
        path: failurePointer,
        get: (root) => root.failure,
        set: (root, value) => root.copyWith(failure: value as AgentRunFailure),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentRunPhaseFailedCopyWith {
  AgentRunPhaseFailed call({AgentRunFailure? failure});
}

final class _AgentRunPhaseFailedCopyWith
    implements AgentRunPhaseFailedCopyWith {
  const _AgentRunPhaseFailedCopyWith(this._value);

  final AgentRunPhaseFailed _value;

  @override
  AgentRunPhaseFailed call({Object? failure}) {
    _value;
    return AgentRunPhaseFailed.fromTrusted(
      failure: failure == null ? _value.failure : failure as AgentRunFailure,
    );
  }
}

class AgentRunPhaseMockData {
  AgentRunPhaseMockData._();

  static AgentRunPhase single({int seed = 0, int depth = 0}) {
    return switch (seed % 7) {
      0 => AgentRunPhaseIdleMockData.single(seed: seed, depth: depth),
      1 => AgentRunPhaseThinkingMockData.single(seed: seed, depth: depth),
      2 => AgentRunPhaseStreamingMockData.single(seed: seed, depth: depth),
      3 => AgentRunPhaseExecutingToolMockData.single(seed: seed, depth: depth),
      4 => AgentRunPhaseAwaitingApprovalMockData.single(
        seed: seed,
        depth: depth,
      ),
      5 => AgentRunPhaseCompactingMockData.single(seed: seed, depth: depth),
      6 => AgentRunPhaseFailedMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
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
}

class AgentRunPhaseWireFixtures {
  AgentRunPhaseWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentRunPhaseMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(
      Map<String, Object?>.of(base)..remove('phase'),
    ); // missing discriminator
    maps.add(
      Map<String, Object?>.of(base)..['phase'] = '__unknown_discriminator__',
    ); // unknown discriminator
    final base1 = validMap(seed: 1);
    maps.add(Map<String, Object?>.of(base1)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base1)..['turnIndex'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base1)..remove('streamingThought'));
    maps.add(Map<String, Object?>.of(base1)..['streamingThought'] = 12345);
    final base2 = validMap(seed: 2);
    maps.add(Map<String, Object?>.of(base2)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base2)..['turnIndex'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base2)..remove('streamingText'));
    maps.add(Map<String, Object?>.of(base2)..['streamingText'] = 12345);
    final base3 = validMap(seed: 3);
    maps.add(Map<String, Object?>.of(base3)..remove('toolCallId'));
    maps.add(Map<String, Object?>.of(base3)..['toolCallId'] = 12345);
    maps.add(Map<String, Object?>.of(base3)..remove('toolName'));
    maps.add(Map<String, Object?>.of(base3)..['toolName'] = 12345);
    final base4 = validMap(seed: 4);
    maps.add(Map<String, Object?>.of(base4)..remove('toolCallId'));
    maps.add(Map<String, Object?>.of(base4)..['toolCallId'] = 12345);
    maps.add(Map<String, Object?>.of(base4)..remove('toolName'));
    maps.add(Map<String, Object?>.of(base4)..['toolName'] = 12345);
    maps.add(Map<String, Object?>.of(base4)..remove('args'));
    maps.add(Map<String, Object?>.of(base4)..['args'] = 'not-a-map');
    final base6 = validMap(seed: 6);
    maps.add(Map<String, Object?>.of(base6)..remove('failure'));
    return maps;
  }
}

class AgentRunPhaseIdleMockData {
  AgentRunPhaseIdleMockData._();

  static AgentRunPhaseIdle single({int seed = 0, int depth = 0}) {
    return const AgentRunPhaseIdle();
  }

  static AgentRunPhaseIdle? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentRunPhaseIdle> list({int count = 10}) {
    return List<AgentRunPhaseIdle>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentRunPhaseIdleWireFixtures {
  AgentRunPhaseIdleWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentRunPhaseIdleMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final maps = <Map<String, Object?>>[];
    return maps;
  }
}

class AgentRunPhaseThinkingMockData {
  AgentRunPhaseThinkingMockData._();

  static AgentRunPhaseThinking single({int seed = 0, int depth = 0}) {
    return AgentRunPhaseThinking.fromTrusted(
      turnIndex: seed % 97 + 781,
      streamingThought: 'streamingthought-${seed}',
    );
  }

  static AgentRunPhaseThinking? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentRunPhaseThinking> list({int count = 10}) {
    return List<AgentRunPhaseThinking>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentRunPhaseThinkingWireFixtures {
  AgentRunPhaseThinkingWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentRunPhaseThinkingMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base)..['turnIndex'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('streamingThought'));
    maps.add(Map<String, Object?>.of(base)..['streamingThought'] = 12345);
    return maps;
  }
}

class AgentRunPhaseStreamingMockData {
  AgentRunPhaseStreamingMockData._();

  static AgentRunPhaseStreaming single({int seed = 0, int depth = 0}) {
    return AgentRunPhaseStreaming.fromTrusted(
      turnIndex: seed % 97 + 781,
      streamingText: 'streamingtext-${seed}',
    );
  }

  static AgentRunPhaseStreaming? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentRunPhaseStreaming> list({int count = 10}) {
    return List<AgentRunPhaseStreaming>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentRunPhaseStreamingWireFixtures {
  AgentRunPhaseStreamingWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentRunPhaseStreamingMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base)..['turnIndex'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('streamingText'));
    maps.add(Map<String, Object?>.of(base)..['streamingText'] = 12345);
    return maps;
  }
}

class AgentRunPhaseExecutingToolMockData {
  AgentRunPhaseExecutingToolMockData._();

  static AgentRunPhaseExecutingTool single({int seed = 0, int depth = 0}) {
    return AgentRunPhaseExecutingTool.fromTrusted(
      toolCallId: 'toolcallid-${seed}',
      toolName: 'toolname-${seed}',
    );
  }

  static AgentRunPhaseExecutingTool? maybeSingle({
    int seed = 0,
    int depth = 0,
  }) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentRunPhaseExecutingTool> list({int count = 10}) {
    return List<AgentRunPhaseExecutingTool>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentRunPhaseExecutingToolWireFixtures {
  AgentRunPhaseExecutingToolWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentRunPhaseExecutingToolMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('toolCallId'));
    maps.add(Map<String, Object?>.of(base)..['toolCallId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('toolName'));
    maps.add(Map<String, Object?>.of(base)..['toolName'] = 12345);
    return maps;
  }
}

class AgentRunPhaseAwaitingApprovalMockData {
  AgentRunPhaseAwaitingApprovalMockData._();

  static AgentRunPhaseAwaitingApproval single({int seed = 0, int depth = 0}) {
    return AgentRunPhaseAwaitingApproval.fromTrusted(
      toolCallId: 'toolcallid-${seed}',
      toolName: 'toolname-${seed}',
      args: {},
    );
  }

  static AgentRunPhaseAwaitingApproval? maybeSingle({
    int seed = 0,
    int depth = 0,
  }) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentRunPhaseAwaitingApproval> list({int count = 10}) {
    return List<AgentRunPhaseAwaitingApproval>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentRunPhaseAwaitingApprovalWireFixtures {
  AgentRunPhaseAwaitingApprovalWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentRunPhaseAwaitingApprovalMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('toolCallId'));
    maps.add(Map<String, Object?>.of(base)..['toolCallId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('toolName'));
    maps.add(Map<String, Object?>.of(base)..['toolName'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('args'));
    maps.add(Map<String, Object?>.of(base)..['args'] = 'not-a-map');
    return maps;
  }
}

class AgentRunPhaseCompactingMockData {
  AgentRunPhaseCompactingMockData._();

  static AgentRunPhaseCompacting single({int seed = 0, int depth = 0}) {
    return const AgentRunPhaseCompacting();
  }

  static AgentRunPhaseCompacting? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentRunPhaseCompacting> list({int count = 10}) {
    return List<AgentRunPhaseCompacting>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentRunPhaseCompactingWireFixtures {
  AgentRunPhaseCompactingWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentRunPhaseCompactingMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final maps = <Map<String, Object?>>[];
    return maps;
  }
}

class AgentRunPhaseFailedMockData {
  AgentRunPhaseFailedMockData._();

  static AgentRunPhaseFailed single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'AgentRunPhaseFailedMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return AgentRunPhaseFailed.fromTrusted(
      failure: AgentRunFailureMockData.single(seed: seed, depth: depth + 1),
    );
  }

  static AgentRunPhaseFailed? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentRunPhaseFailed> list({int count = 10}) {
    return List<AgentRunPhaseFailed>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentRunPhaseFailedWireFixtures {
  AgentRunPhaseFailedWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentRunPhaseFailedMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('failure'));
    return maps;
  }
}

final class AgentRunFailure
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const AgentRunFailure.fromTrusted({
    required this.message,
    this.code,
    required this.isRetryable,
  });

  final String message;

  final String? code;

  final bool isRetryable;

  static const AgentRunFailureLenses lenses = AgentRunFailureLenses();

  static const ZorphyValueDescriptor<AgentRunFailure> descriptor =
      _AgentRunFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String codePointer = '/code';

  static const String isRetryablePointer = '/isRetryable';

  AgentRunFailureCopyWith get copyWith => _AgentRunFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentRunFailure &&
        this.message == other.message &&
        this.code == other.code &&
        this.isRetryable == other.isRetryable;
  }

  @override
  int get hashCode => Object.hashAll([message, code, isRetryable]);

  @override
  String toString() =>
      'AgentRunFailure(message: ${message}, code: ${code}, isRetryable: ${isRetryable})';

  static ZorphyBoundaryResult<AgentRunFailure> fromWire(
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
      return BoundaryErr<AgentRunFailure>(
        targetType: 'AgentRunFailure',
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
        if (!<String>{'message', 'code', 'isRetryable'}.contains(key)) {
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
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      isRetryablePointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentRunFailure>(
        targetType: 'AgentRunFailure',
        violations: violations,
      );
    }
    return BoundaryOk<AgentRunFailure>(
      AgentRunFailure.fromTrusted(
        message: _message!,
        code: _code,
        isRetryable: _isRetryable!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentRunFailure',
      );
    }
    final map = <String, Object?>{};
    map['message'] = this.message;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    map['isRetryable'] = this.isRetryable;
    return map;
  }

  static ZorphyBoundaryResult<AgentRunFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentRunFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentRunFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentRunFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<AgentRunFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      codePointer => ZorphyLens<AgentRunFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      isRetryablePointer => ZorphyLens<AgentRunFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentRunFailureCopyWith {
  AgentRunFailure call({
    String? message,
    Object? code = _sentinel,
    bool? isRetryable,
  });
}

final class _AgentRunFailureCopyWith implements AgentRunFailureCopyWith {
  const _AgentRunFailureCopyWith(this._value);

  final AgentRunFailure _value;

  @override
  AgentRunFailure call({
    Object? message,
    Object? code = _sentinel,
    Object? isRetryable,
  }) {
    _value;
    return AgentRunFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
    );
  }
}

class AgentRunFailureMockData {
  AgentRunFailureMockData._();

  static AgentRunFailure single({int seed = 0, int depth = 0}) {
    return AgentRunFailure.fromTrusted(
      message: 'message-${seed}',
      code: 'code-${seed}',
      isRetryable: seed.isEven,
    );
  }

  static AgentRunFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentRunFailure> list({int count = 10}) {
    return List<AgentRunFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentRunFailureWireFixtures {
  AgentRunFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentRunFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('isRetryable'));
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    return maps;
  }
}

final class AgentSessionDocument
    implements ZorphyEntityBase<String>, ZorphyBoundedWireEncodable {
  const AgentSessionDocument.fromTrusted({
    required this.sessionId,
    required this.workingDirectory,
    required this.modelId,
    required this.providerId,
    required this.runPhase,
    this.activeLeafEntryId,
    required this.turnCount,
    required this.inputTokens,
    required this.outputTokens,
    required this.cacheReadTokens,
    this.contextTokens,
    required this.totalCostUsd,
    required this.supervisorCrashCount,
  });

  final String sessionId;

  final String workingDirectory;

  final String modelId;

  final String providerId;

  final AgentRunPhase runPhase;

  final String? activeLeafEntryId;

  final int turnCount;

  final int inputTokens;

  final int outputTokens;

  final int cacheReadTokens;

  final int? contextTokens;

  final double totalCostUsd;

  final int supervisorCrashCount;

  static const AgentSessionDocumentLenses lenses = AgentSessionDocumentLenses();

  static const ZorphySingleKeyDescriptor<AgentSessionDocument> descriptor =
      _AgentSessionDocumentDescriptor._();

  static const String sessionIdPointer = '/sessionId';

  static const String workingDirectoryPointer = '/workingDirectory';

  static const String modelIdPointer = '/modelId';

  static const String providerIdPointer = '/providerId';

  static const String runPhasePointer = '/runPhase';

  static const String activeLeafEntryIdPointer = '/activeLeafEntryId';

  static const String turnCountPointer = '/turnCount';

  static const String inputTokensPointer = '/inputTokens';

  static const String outputTokensPointer = '/outputTokens';

  static const String cacheReadTokensPointer = '/cacheReadTokens';

  static const String contextTokensPointer = '/contextTokens';

  static const String totalCostUsdPointer = '/totalCostUsd';

  static const String supervisorCrashCountPointer = '/supervisorCrashCount';

  AgentSessionDocumentCopyWith get copyWith =>
      _AgentSessionDocumentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentSessionDocument &&
        this.sessionId == other.sessionId &&
        this.workingDirectory == other.workingDirectory &&
        this.modelId == other.modelId &&
        this.providerId == other.providerId &&
        this.runPhase == other.runPhase &&
        this.activeLeafEntryId == other.activeLeafEntryId &&
        this.turnCount == other.turnCount &&
        this.inputTokens == other.inputTokens &&
        this.outputTokens == other.outputTokens &&
        this.cacheReadTokens == other.cacheReadTokens &&
        this.contextTokens == other.contextTokens &&
        this.totalCostUsd == other.totalCostUsd &&
        this.supervisorCrashCount == other.supervisorCrashCount;
  }

  @override
  int get hashCode => Object.hashAll([
    sessionId,
    workingDirectory,
    modelId,
    providerId,
    runPhase,
    activeLeafEntryId,
    turnCount,
    inputTokens,
    outputTokens,
    cacheReadTokens,
    contextTokens,
    totalCostUsd,
    supervisorCrashCount,
  ]);

  @override
  String toString() =>
      'AgentSessionDocument(sessionId: ${sessionId}, workingDirectory: ${workingDirectory}, modelId: ${modelId}, providerId: ${providerId}, runPhase: ${runPhase}, activeLeafEntryId: ${activeLeafEntryId}, turnCount: ${turnCount}, inputTokens: ${inputTokens}, outputTokens: ${outputTokens}, cacheReadTokens: ${cacheReadTokens}, contextTokens: ${contextTokens}, totalCostUsd: ${totalCostUsd}, supervisorCrashCount: ${supervisorCrashCount})';

  String get principalKey => sessionId;

  static ZorphyBoundaryResult<AgentSessionDocument> fromWire(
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
      return BoundaryErr<AgentSessionDocument>(
        targetType: 'AgentSessionDocument',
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
          'sessionId',
          'workingDirectory',
          'modelId',
          'providerId',
          'runPhase',
          'activeLeafEntryId',
          'turnCount',
          'inputTokens',
          'outputTokens',
          'cacheReadTokens',
          'contextTokens',
          'totalCostUsd',
          'supervisorCrashCount',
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
    final Object? raw_sessionId = rawMap['sessionId'];
    final String? _sessionId = _boundaryAs<String>(
      raw_sessionId,
      sessionIdPointer,
      violations,
    );
    final Object? raw_workingDirectory = rawMap['workingDirectory'];
    final String? _workingDirectory = _boundaryAs<String>(
      raw_workingDirectory,
      workingDirectoryPointer,
      violations,
    );
    final Object? raw_modelId = rawMap['modelId'];
    final String? _modelId = _boundaryAs<String>(
      raw_modelId,
      modelIdPointer,
      violations,
    );
    final Object? raw_providerId = rawMap['providerId'];
    final String? _providerId = _boundaryAs<String>(
      raw_providerId,
      providerIdPointer,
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
    final Object? raw_activeLeafEntryId = rawMap['activeLeafEntryId'];
    String? _activeLeafEntryId;
    if (raw_activeLeafEntryId != null) {
      _activeLeafEntryId = _boundaryAs<String>(
        raw_activeLeafEntryId,
        activeLeafEntryIdPointer,
        violations,
      );
    }
    final Object? raw_turnCount = rawMap['turnCount'];
    final int? _turnCount = _boundaryAs<int>(
      raw_turnCount,
      turnCountPointer,
      violations,
    );
    final Object? raw_inputTokens = rawMap['inputTokens'];
    final int? _inputTokens = _boundaryAs<int>(
      raw_inputTokens,
      inputTokensPointer,
      violations,
    );
    final Object? raw_outputTokens = rawMap['outputTokens'];
    final int? _outputTokens = _boundaryAs<int>(
      raw_outputTokens,
      outputTokensPointer,
      violations,
    );
    final Object? raw_cacheReadTokens = rawMap['cacheReadTokens'];
    final int? _cacheReadTokens = _boundaryAs<int>(
      raw_cacheReadTokens,
      cacheReadTokensPointer,
      violations,
    );
    final Object? raw_contextTokens = rawMap['contextTokens'];
    int? _contextTokens;
    if (raw_contextTokens != null) {
      _contextTokens = _boundaryAs<int>(
        raw_contextTokens,
        contextTokensPointer,
        violations,
      );
    }
    final Object? raw_totalCostUsd = rawMap['totalCostUsd'];
    final double? _totalCostUsd = _boundaryDouble(
      raw_totalCostUsd,
      totalCostUsdPointer,
      violations,
    );
    final Object? raw_supervisorCrashCount = rawMap['supervisorCrashCount'];
    final int? _supervisorCrashCount = _boundaryAs<int>(
      raw_supervisorCrashCount,
      supervisorCrashCountPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentSessionDocument>(
        targetType: 'AgentSessionDocument',
        violations: violations,
      );
    }
    return BoundaryOk<AgentSessionDocument>(
      AgentSessionDocument.fromTrusted(
        sessionId: _sessionId!,
        workingDirectory: _workingDirectory!,
        modelId: _modelId!,
        providerId: _providerId!,
        runPhase: _runPhase!,
        activeLeafEntryId: _activeLeafEntryId,
        turnCount: _turnCount!,
        inputTokens: _inputTokens!,
        outputTokens: _outputTokens!,
        cacheReadTokens: _cacheReadTokens!,
        contextTokens: _contextTokens,
        totalCostUsd: _totalCostUsd!,
        supervisorCrashCount: _supervisorCrashCount!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentSessionDocument',
      );
    }
    final map = <String, Object?>{};
    map['sessionId'] = this.sessionId;
    map['workingDirectory'] = this.workingDirectory;
    map['modelId'] = this.modelId;
    map['providerId'] = this.providerId;
    map['runPhase'] = this.runPhase.toWire(
      depth: depth + 1,
      maxDepth: maxDepth,
    );
    final _activeLeafEntryId = this.activeLeafEntryId;
    if (_activeLeafEntryId != null) {
      map['activeLeafEntryId'] = _activeLeafEntryId;
    }
    map['turnCount'] = this.turnCount;
    map['inputTokens'] = this.inputTokens;
    map['outputTokens'] = this.outputTokens;
    map['cacheReadTokens'] = this.cacheReadTokens;
    final _contextTokens = this.contextTokens;
    if (_contextTokens != null) {
      map['contextTokens'] = _contextTokens;
    }
    map['totalCostUsd'] = this.totalCostUsd;
    map['supervisorCrashCount'] = this.supervisorCrashCount;
    return map;
  }

  static ZorphyBoundaryResult<AgentSessionDocument> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentSessionDocument.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentSessionDocument].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentSessionDocument, Object?>? resolvePath(
    String pointer,
  ) {
    final separator = pointer.indexOf('/', 1);
    if (separator > 0) {
      final remainder = pointer.substring(separator);
      if (pointer.startsWith('/runPhase/')) {
        final nested = AgentRunPhase.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<AgentSessionDocument, AgentRunPhase>(
          path: runPhasePointer,
          get: (root) => root.runPhase,
          set: (root, value) => root.copyWith(runPhase: value),
        ).then(nested);
      }
    }
    return switch (pointer) {
      sessionIdPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      workingDirectoryPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: workingDirectoryPointer,
        get: (root) => root.workingDirectory,
        set: (root, value) => root.copyWith(workingDirectory: value as String),
      ),
      modelIdPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: modelIdPointer,
        get: (root) => root.modelId,
        set: (root, value) => root.copyWith(modelId: value as String),
      ),
      providerIdPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: providerIdPointer,
        get: (root) => root.providerId,
        set: (root, value) => root.copyWith(providerId: value as String),
      ),
      runPhasePointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: runPhasePointer,
        get: (root) => root.runPhase,
        set: (root, value) => root.copyWith(runPhase: value as AgentRunPhase),
      ),
      activeLeafEntryIdPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: activeLeafEntryIdPointer,
        get: (root) => root.activeLeafEntryId,
        set: (root, value) =>
            root.copyWith(activeLeafEntryId: value as String?),
      ),
      turnCountPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: turnCountPointer,
        get: (root) => root.turnCount,
        set: (root, value) => root.copyWith(turnCount: value as int),
      ),
      inputTokensPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: inputTokensPointer,
        get: (root) => root.inputTokens,
        set: (root, value) => root.copyWith(inputTokens: value as int),
      ),
      outputTokensPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: outputTokensPointer,
        get: (root) => root.outputTokens,
        set: (root, value) => root.copyWith(outputTokens: value as int),
      ),
      cacheReadTokensPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: cacheReadTokensPointer,
        get: (root) => root.cacheReadTokens,
        set: (root, value) => root.copyWith(cacheReadTokens: value as int),
      ),
      contextTokensPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: contextTokensPointer,
        get: (root) => root.contextTokens,
        set: (root, value) => root.copyWith(contextTokens: value as int?),
      ),
      totalCostUsdPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: totalCostUsdPointer,
        get: (root) => root.totalCostUsd,
        set: (root, value) => root.copyWith(totalCostUsd: value as double),
      ),
      supervisorCrashCountPointer => ZorphyLens<AgentSessionDocument, Object?>(
        path: supervisorCrashCountPointer,
        get: (root) => root.supervisorCrashCount,
        set: (root, value) => root.copyWith(supervisorCrashCount: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentSessionDocumentCopyWith {
  AgentSessionDocument call({
    String? sessionId,
    String? workingDirectory,
    String? modelId,
    String? providerId,
    AgentRunPhase? runPhase,
    Object? activeLeafEntryId = _sentinel,
    int? turnCount,
    int? inputTokens,
    int? outputTokens,
    int? cacheReadTokens,
    Object? contextTokens = _sentinel,
    double? totalCostUsd,
    int? supervisorCrashCount,
  });
}

final class _AgentSessionDocumentCopyWith
    implements AgentSessionDocumentCopyWith {
  const _AgentSessionDocumentCopyWith(this._value);

  final AgentSessionDocument _value;

  @override
  AgentSessionDocument call({
    Object? sessionId,
    Object? workingDirectory,
    Object? modelId,
    Object? providerId,
    Object? runPhase,
    Object? activeLeafEntryId = _sentinel,
    Object? turnCount,
    Object? inputTokens,
    Object? outputTokens,
    Object? cacheReadTokens,
    Object? contextTokens = _sentinel,
    Object? totalCostUsd,
    Object? supervisorCrashCount,
  }) {
    _value;
    return AgentSessionDocument.fromTrusted(
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
      workingDirectory: workingDirectory == null
          ? _value.workingDirectory
          : workingDirectory as String,
      modelId: modelId == null ? _value.modelId : modelId as String,
      providerId: providerId == null ? _value.providerId : providerId as String,
      runPhase: runPhase == null ? _value.runPhase : runPhase as AgentRunPhase,
      activeLeafEntryId: _zorphyCopyWithIdentical(activeLeafEntryId, _sentinel)
          ? _value.activeLeafEntryId
          : activeLeafEntryId as String?,
      turnCount: turnCount == null ? _value.turnCount : turnCount as int,
      inputTokens: inputTokens == null
          ? _value.inputTokens
          : inputTokens as int,
      outputTokens: outputTokens == null
          ? _value.outputTokens
          : outputTokens as int,
      cacheReadTokens: cacheReadTokens == null
          ? _value.cacheReadTokens
          : cacheReadTokens as int,
      contextTokens: _zorphyCopyWithIdentical(contextTokens, _sentinel)
          ? _value.contextTokens
          : contextTokens as int?,
      totalCostUsd: totalCostUsd == null
          ? _value.totalCostUsd
          : totalCostUsd as double,
      supervisorCrashCount: supervisorCrashCount == null
          ? _value.supervisorCrashCount
          : supervisorCrashCount as int,
    );
  }
}

final class AgentSessionDocumentPatch
    implements ZorphyPatch<AgentSessionDocument> {
  AgentSessionDocumentPatch({
    PatchValue<String> sessionId = const PatchValue.unchanged(),
    PatchValue<String> workingDirectory = const PatchValue.unchanged(),
    PatchValue<String> modelId = const PatchValue.unchanged(),
    PatchValue<String> providerId = const PatchValue.unchanged(),
    PatchValue<AgentRunPhase> runPhase = const PatchValue.unchanged(),
    PatchValue<String?> activeLeafEntryId = const PatchValue.unchanged(),
    PatchValue<int> turnCount = const PatchValue.unchanged(),
    PatchValue<int> inputTokens = const PatchValue.unchanged(),
    PatchValue<int> outputTokens = const PatchValue.unchanged(),
    PatchValue<int> cacheReadTokens = const PatchValue.unchanged(),
    PatchValue<int?> contextTokens = const PatchValue.unchanged(),
    PatchValue<double> totalCostUsd = const PatchValue.unchanged(),
    PatchValue<int> supervisorCrashCount = const PatchValue.unchanged(),
  }) : sessionId = sessionId,
       workingDirectory = workingDirectory,
       modelId = modelId,
       providerId = providerId,
       runPhase = runPhase,
       activeLeafEntryId = activeLeafEntryId,
       turnCount = turnCount,
       inputTokens = inputTokens,
       outputTokens = outputTokens,
       cacheReadTokens = cacheReadTokens,
       contextTokens = contextTokens,
       totalCostUsd = totalCostUsd,
       supervisorCrashCount = supervisorCrashCount;

  final PatchValue<String> sessionId;

  final PatchValue<String> workingDirectory;

  final PatchValue<String> modelId;

  final PatchValue<String> providerId;

  final PatchValue<AgentRunPhase> runPhase;

  final PatchValue<String?> activeLeafEntryId;

  final PatchValue<int> turnCount;

  final PatchValue<int> inputTokens;

  final PatchValue<int> outputTokens;

  final PatchValue<int> cacheReadTokens;

  final PatchValue<int?> contextTokens;

  final PatchValue<double> totalCostUsd;

  final PatchValue<int> supervisorCrashCount;

  AgentSessionDocumentPatch withSessionId(String value) {
    return AgentSessionDocumentPatch(
      sessionId: PatchValue.set(value),
      workingDirectory: this.workingDirectory,
      modelId: this.modelId,
      providerId: this.providerId,
      runPhase: this.runPhase,
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: this.turnCount,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: this.contextTokens,
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withWorkingDirectory(String value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: PatchValue.set(value),
      modelId: this.modelId,
      providerId: this.providerId,
      runPhase: this.runPhase,
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: this.turnCount,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: this.contextTokens,
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withModelId(String value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: this.workingDirectory,
      modelId: PatchValue.set(value),
      providerId: this.providerId,
      runPhase: this.runPhase,
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: this.turnCount,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: this.contextTokens,
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withProviderId(String value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: this.workingDirectory,
      modelId: this.modelId,
      providerId: PatchValue.set(value),
      runPhase: this.runPhase,
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: this.turnCount,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: this.contextTokens,
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withRunPhase(AgentRunPhase value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: this.workingDirectory,
      modelId: this.modelId,
      providerId: this.providerId,
      runPhase: PatchValue.set(value),
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: this.turnCount,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: this.contextTokens,
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withActiveLeafEntryId(String? value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: this.workingDirectory,
      modelId: this.modelId,
      providerId: this.providerId,
      runPhase: this.runPhase,
      activeLeafEntryId: PatchValue.set(value),
      turnCount: this.turnCount,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: this.contextTokens,
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withTurnCount(int value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: this.workingDirectory,
      modelId: this.modelId,
      providerId: this.providerId,
      runPhase: this.runPhase,
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: PatchValue.set(value),
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: this.contextTokens,
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withInputTokens(int value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: this.workingDirectory,
      modelId: this.modelId,
      providerId: this.providerId,
      runPhase: this.runPhase,
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: this.turnCount,
      inputTokens: PatchValue.set(value),
      outputTokens: this.outputTokens,
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: this.contextTokens,
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withOutputTokens(int value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: this.workingDirectory,
      modelId: this.modelId,
      providerId: this.providerId,
      runPhase: this.runPhase,
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: this.turnCount,
      inputTokens: this.inputTokens,
      outputTokens: PatchValue.set(value),
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: this.contextTokens,
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withCacheReadTokens(int value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: this.workingDirectory,
      modelId: this.modelId,
      providerId: this.providerId,
      runPhase: this.runPhase,
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: this.turnCount,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      cacheReadTokens: PatchValue.set(value),
      contextTokens: this.contextTokens,
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withContextTokens(int? value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: this.workingDirectory,
      modelId: this.modelId,
      providerId: this.providerId,
      runPhase: this.runPhase,
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: this.turnCount,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: PatchValue.set(value),
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withTotalCostUsd(double value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: this.workingDirectory,
      modelId: this.modelId,
      providerId: this.providerId,
      runPhase: this.runPhase,
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: this.turnCount,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: this.contextTokens,
      totalCostUsd: PatchValue.set(value),
      supervisorCrashCount: this.supervisorCrashCount,
    );
  }

  AgentSessionDocumentPatch withSupervisorCrashCount(int value) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId,
      workingDirectory: this.workingDirectory,
      modelId: this.modelId,
      providerId: this.providerId,
      runPhase: this.runPhase,
      activeLeafEntryId: this.activeLeafEntryId,
      turnCount: this.turnCount,
      inputTokens: this.inputTokens,
      outputTokens: this.outputTokens,
      cacheReadTokens: this.cacheReadTokens,
      contextTokens: this.contextTokens,
      totalCostUsd: this.totalCostUsd,
      supervisorCrashCount: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return sessionId.isUnchanged &&
        workingDirectory.isUnchanged &&
        modelId.isUnchanged &&
        providerId.isUnchanged &&
        runPhase.isUnchanged &&
        activeLeafEntryId.isUnchanged &&
        turnCount.isUnchanged &&
        inputTokens.isUnchanged &&
        outputTokens.isUnchanged &&
        cacheReadTokens.isUnchanged &&
        contextTokens.isUnchanged &&
        totalCostUsd.isUnchanged &&
        supervisorCrashCount.isUnchanged;
  }

  @override
  bool get isNotEmpty {
    return !isEmpty;
  }

  @override
  Set<String> get changedPaths {
    final paths = <String>{};
    for (final pointer in this.sessionId.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.sessionIdPointer
            : '${AgentSessionDocument.sessionIdPointer}$pointer',
      );
    }
    for (final pointer in this.workingDirectory.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.workingDirectoryPointer
            : '${AgentSessionDocument.workingDirectoryPointer}$pointer',
      );
    }
    for (final pointer in this.modelId.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.modelIdPointer
            : '${AgentSessionDocument.modelIdPointer}$pointer',
      );
    }
    for (final pointer in this.providerId.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.providerIdPointer
            : '${AgentSessionDocument.providerIdPointer}$pointer',
      );
    }
    for (final pointer in this.runPhase.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.runPhasePointer
            : '${AgentSessionDocument.runPhasePointer}$pointer',
      );
    }
    for (final pointer in this.activeLeafEntryId.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.activeLeafEntryIdPointer
            : '${AgentSessionDocument.activeLeafEntryIdPointer}$pointer',
      );
    }
    for (final pointer in this.turnCount.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.turnCountPointer
            : '${AgentSessionDocument.turnCountPointer}$pointer',
      );
    }
    for (final pointer in this.inputTokens.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.inputTokensPointer
            : '${AgentSessionDocument.inputTokensPointer}$pointer',
      );
    }
    for (final pointer in this.outputTokens.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.outputTokensPointer
            : '${AgentSessionDocument.outputTokensPointer}$pointer',
      );
    }
    for (final pointer in this.cacheReadTokens.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.cacheReadTokensPointer
            : '${AgentSessionDocument.cacheReadTokensPointer}$pointer',
      );
    }
    for (final pointer in this.contextTokens.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.contextTokensPointer
            : '${AgentSessionDocument.contextTokensPointer}$pointer',
      );
    }
    for (final pointer in this.totalCostUsd.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.totalCostUsdPointer
            : '${AgentSessionDocument.totalCostUsdPointer}$pointer',
      );
    }
    for (final pointer in this.supervisorCrashCount.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocument.supervisorCrashCountPointer
            : '${AgentSessionDocument.supervisorCrashCountPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  AgentSessionDocument apply(covariant AgentSessionDocument target) {
    if (isEmpty) return target;
    return target.copyWith(
      sessionId: this.sessionId.isUnchanged
          ? target.sessionId
          : this.sessionId.valueOrNull,
      workingDirectory: this.workingDirectory.isUnchanged
          ? target.workingDirectory
          : this.workingDirectory.valueOrNull,
      modelId: this.modelId.isUnchanged
          ? target.modelId
          : this.modelId.valueOrNull,
      providerId: this.providerId.isUnchanged
          ? target.providerId
          : this.providerId.valueOrNull,
      runPhase: this.runPhase.isUnchanged
          ? target.runPhase
          : this.runPhase.valueOrNull,
      activeLeafEntryId: this.activeLeafEntryId.isUnchanged
          ? target.activeLeafEntryId
          : this.activeLeafEntryId.valueOrNull,
      turnCount: this.turnCount.isUnchanged
          ? target.turnCount
          : this.turnCount.valueOrNull,
      inputTokens: this.inputTokens.isUnchanged
          ? target.inputTokens
          : this.inputTokens.valueOrNull,
      outputTokens: this.outputTokens.isUnchanged
          ? target.outputTokens
          : this.outputTokens.valueOrNull,
      cacheReadTokens: this.cacheReadTokens.isUnchanged
          ? target.cacheReadTokens
          : this.cacheReadTokens.valueOrNull,
      contextTokens: this.contextTokens.isUnchanged
          ? target.contextTokens
          : this.contextTokens.valueOrNull,
      totalCostUsd: this.totalCostUsd.isUnchanged
          ? target.totalCostUsd
          : this.totalCostUsd.valueOrNull,
      supervisorCrashCount: this.supervisorCrashCount.isUnchanged
          ? target.supervisorCrashCount
          : this.supervisorCrashCount.valueOrNull,
    );
  }

  @override
  AgentSessionDocumentPatch compose(ZorphyPatch<AgentSessionDocument> next) {
    if (next.isEmpty) return this;
    if (next is! AgentSessionDocumentPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'AgentSessionDocumentPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return AgentSessionDocumentPatch(
      sessionId: next.sessionId.isUnchanged ? this.sessionId : next.sessionId,
      workingDirectory: next.workingDirectory.isUnchanged
          ? this.workingDirectory
          : next.workingDirectory,
      modelId: next.modelId.isUnchanged ? this.modelId : next.modelId,
      providerId: next.providerId.isUnchanged
          ? this.providerId
          : next.providerId,
      runPhase: next.runPhase.isUnchanged ? this.runPhase : next.runPhase,
      activeLeafEntryId: next.activeLeafEntryId.isUnchanged
          ? this.activeLeafEntryId
          : next.activeLeafEntryId,
      turnCount: next.turnCount.isUnchanged ? this.turnCount : next.turnCount,
      inputTokens: next.inputTokens.isUnchanged
          ? this.inputTokens
          : next.inputTokens,
      outputTokens: next.outputTokens.isUnchanged
          ? this.outputTokens
          : next.outputTokens,
      cacheReadTokens: next.cacheReadTokens.isUnchanged
          ? this.cacheReadTokens
          : next.cacheReadTokens,
      contextTokens: next.contextTokens.isUnchanged
          ? this.contextTokens
          : next.contextTokens,
      totalCostUsd: next.totalCostUsd.isUnchanged
          ? this.totalCostUsd
          : next.totalCostUsd,
      supervisorCrashCount: next.supervisorCrashCount.isUnchanged
          ? this.supervisorCrashCount
          : next.supervisorCrashCount,
    );
  }

  @override
  AgentSessionDocumentPatch invert(AgentSessionDocument before) {
    return AgentSessionDocumentPatch(
      sessionId: this.sessionId.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.sessionId),
      workingDirectory: this.workingDirectory.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.workingDirectory),
      modelId: this.modelId.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.modelId),
      providerId: this.providerId.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.providerId),
      runPhase: this.runPhase.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.runPhase),
      activeLeafEntryId: this.activeLeafEntryId.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.activeLeafEntryId),
      turnCount: this.turnCount.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.turnCount),
      inputTokens: this.inputTokens.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.inputTokens),
      outputTokens: this.outputTokens.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.outputTokens),
      cacheReadTokens: this.cacheReadTokens.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.cacheReadTokens),
      contextTokens: this.contextTokens.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.contextTokens),
      totalCostUsd: this.totalCostUsd.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.totalCostUsd),
      supervisorCrashCount: this.supervisorCrashCount.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.supervisorCrashCount),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.sessionId.isSet) wire['sessionId'] = this.sessionId.valueOrNull;
    if (this.workingDirectory.isSet)
      wire['workingDirectory'] = this.workingDirectory.valueOrNull;
    if (this.modelId.isSet) wire['modelId'] = this.modelId.valueOrNull;
    if (this.providerId.isSet) wire['providerId'] = this.providerId.valueOrNull;
    if (this.runPhase.isSet)
      wire['runPhase'] = this.runPhase.valueOrNull?.toWire();
    if (this.activeLeafEntryId.isSet)
      wire['activeLeafEntryId'] = this.activeLeafEntryId.valueOrNull;
    if (this.turnCount.isSet) wire['turnCount'] = this.turnCount.valueOrNull;
    if (this.inputTokens.isSet)
      wire['inputTokens'] = this.inputTokens.valueOrNull;
    if (this.outputTokens.isSet)
      wire['outputTokens'] = this.outputTokens.valueOrNull;
    if (this.cacheReadTokens.isSet)
      wire['cacheReadTokens'] = this.cacheReadTokens.valueOrNull;
    if (this.contextTokens.isSet)
      wire['contextTokens'] = this.contextTokens.valueOrNull;
    if (this.totalCostUsd.isSet)
      wire['totalCostUsd'] = this.totalCostUsd.valueOrNull;
    if (this.supervisorCrashCount.isSet)
      wire['supervisorCrashCount'] = this.supervisorCrashCount.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'AgentSessionDocument',
      'patchKind': 'AgentSessionDocument',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static AgentSessionDocumentPatch diff(
    AgentSessionDocument previous,
    AgentSessionDocument next,
  ) {
    if (identical(previous, next)) return AgentSessionDocumentPatch();
    final patch_sessionId = previous.sessionId != next.sessionId
        ? PatchValue<String>.set(next.sessionId)
        : const PatchValue<String>.unchanged();
    final patch_workingDirectory =
        previous.workingDirectory != next.workingDirectory
        ? PatchValue<String>.set(next.workingDirectory)
        : const PatchValue<String>.unchanged();
    final patch_modelId = previous.modelId != next.modelId
        ? PatchValue<String>.set(next.modelId)
        : const PatchValue<String>.unchanged();
    final patch_providerId = previous.providerId != next.providerId
        ? PatchValue<String>.set(next.providerId)
        : const PatchValue<String>.unchanged();
    final patch_runPhase = previous.runPhase != next.runPhase
        ? PatchValue<AgentRunPhase>.set(next.runPhase)
        : const PatchValue<AgentRunPhase>.unchanged();
    final patch_activeLeafEntryId =
        previous.activeLeafEntryId != next.activeLeafEntryId
        ? PatchValue<String?>.set(next.activeLeafEntryId)
        : const PatchValue<String?>.unchanged();
    final patch_turnCount = previous.turnCount != next.turnCount
        ? PatchValue<int>.set(next.turnCount)
        : const PatchValue<int>.unchanged();
    final patch_inputTokens = previous.inputTokens != next.inputTokens
        ? PatchValue<int>.set(next.inputTokens)
        : const PatchValue<int>.unchanged();
    final patch_outputTokens = previous.outputTokens != next.outputTokens
        ? PatchValue<int>.set(next.outputTokens)
        : const PatchValue<int>.unchanged();
    final patch_cacheReadTokens =
        previous.cacheReadTokens != next.cacheReadTokens
        ? PatchValue<int>.set(next.cacheReadTokens)
        : const PatchValue<int>.unchanged();
    final patch_contextTokens = previous.contextTokens != next.contextTokens
        ? PatchValue<int?>.set(next.contextTokens)
        : const PatchValue<int?>.unchanged();
    final patch_totalCostUsd = previous.totalCostUsd != next.totalCostUsd
        ? PatchValue<double>.set(next.totalCostUsd)
        : const PatchValue<double>.unchanged();
    final patch_supervisorCrashCount =
        previous.supervisorCrashCount != next.supervisorCrashCount
        ? PatchValue<int>.set(next.supervisorCrashCount)
        : const PatchValue<int>.unchanged();
    return AgentSessionDocumentPatch(
      sessionId: patch_sessionId,
      workingDirectory: patch_workingDirectory,
      modelId: patch_modelId,
      providerId: patch_providerId,
      runPhase: patch_runPhase,
      activeLeafEntryId: patch_activeLeafEntryId,
      turnCount: patch_turnCount,
      inputTokens: patch_inputTokens,
      outputTokens: patch_outputTokens,
      cacheReadTokens: patch_cacheReadTokens,
      contextTokens: patch_contextTokens,
      totalCostUsd: patch_totalCostUsd,
      supervisorCrashCount: patch_supervisorCrashCount,
    );
  }

  static ZorphyBoundaryResult<AgentSessionDocumentPatch> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    final ops = ZorphyPatchWire.opsOf(raw, '', violations);
    final prefix = ZorphyPatchWire.opsPathOf(raw);
    PatchValue<String>? sessionIdValue;
    if (ops != null && ops.containsKey('sessionId')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['sessionId'],
        '$prefix/sessionId',
        violations,
      );
      sessionIdValue = (() {
        final sessionIdDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/sessionId',
          violations,
        );
        return sessionIdDecoded == null
            ? null
            : PatchValue<String>.set(sessionIdDecoded);
      })();
    }
    PatchValue<String>? workingDirectoryValue;
    if (ops != null && ops.containsKey('workingDirectory')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['workingDirectory'],
        '$prefix/workingDirectory',
        violations,
      );
      workingDirectoryValue = (() {
        final workingDirectoryDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/workingDirectory',
          violations,
        );
        return workingDirectoryDecoded == null
            ? null
            : PatchValue<String>.set(workingDirectoryDecoded);
      })();
    }
    PatchValue<String>? modelIdValue;
    if (ops != null && ops.containsKey('modelId')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['modelId'],
        '$prefix/modelId',
        violations,
      );
      modelIdValue = (() {
        final modelIdDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/modelId',
          violations,
        );
        return modelIdDecoded == null
            ? null
            : PatchValue<String>.set(modelIdDecoded);
      })();
    }
    PatchValue<String>? providerIdValue;
    if (ops != null && ops.containsKey('providerId')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['providerId'],
        '$prefix/providerId',
        violations,
      );
      providerIdValue = (() {
        final providerIdDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/providerId',
          violations,
        );
        return providerIdDecoded == null
            ? null
            : PatchValue<String>.set(providerIdDecoded);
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
              : AgentRunPhase.fromWire(
                  map,
                  mode: mode,
                  maxDepth: maxDepth,
                  depth: (depth) + 1,
                ).fold<AgentRunPhase?>((decoded) => decoded, (error) {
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
    PatchValue<String?>? activeLeafEntryIdValue;
    if (ops != null && ops.containsKey('activeLeafEntryId')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['activeLeafEntryId'],
        '$prefix/activeLeafEntryId',
        violations,
      );
      activeLeafEntryIdValue = (() {
        if (rawValue == null) return PatchValue<String?>.set(null);
        final activeLeafEntryIdDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/activeLeafEntryId',
          violations,
        );
        return activeLeafEntryIdDecoded == null
            ? null
            : PatchValue<String?>.set(activeLeafEntryIdDecoded);
      })();
    }
    PatchValue<int>? turnCountValue;
    if (ops != null && ops.containsKey('turnCount')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['turnCount'],
        '$prefix/turnCount',
        violations,
      );
      turnCountValue = (() {
        final turnCountDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/turnCount',
          violations,
        );
        return turnCountDecoded == null
            ? null
            : PatchValue<int>.set(turnCountDecoded);
      })();
    }
    PatchValue<int>? inputTokensValue;
    if (ops != null && ops.containsKey('inputTokens')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['inputTokens'],
        '$prefix/inputTokens',
        violations,
      );
      inputTokensValue = (() {
        final inputTokensDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/inputTokens',
          violations,
        );
        return inputTokensDecoded == null
            ? null
            : PatchValue<int>.set(inputTokensDecoded);
      })();
    }
    PatchValue<int>? outputTokensValue;
    if (ops != null && ops.containsKey('outputTokens')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['outputTokens'],
        '$prefix/outputTokens',
        violations,
      );
      outputTokensValue = (() {
        final outputTokensDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/outputTokens',
          violations,
        );
        return outputTokensDecoded == null
            ? null
            : PatchValue<int>.set(outputTokensDecoded);
      })();
    }
    PatchValue<int>? cacheReadTokensValue;
    if (ops != null && ops.containsKey('cacheReadTokens')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['cacheReadTokens'],
        '$prefix/cacheReadTokens',
        violations,
      );
      cacheReadTokensValue = (() {
        final cacheReadTokensDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/cacheReadTokens',
          violations,
        );
        return cacheReadTokensDecoded == null
            ? null
            : PatchValue<int>.set(cacheReadTokensDecoded);
      })();
    }
    PatchValue<int?>? contextTokensValue;
    if (ops != null && ops.containsKey('contextTokens')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['contextTokens'],
        '$prefix/contextTokens',
        violations,
      );
      contextTokensValue = (() {
        if (rawValue == null) return PatchValue<int?>.set(null);
        final contextTokensDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/contextTokens',
          violations,
        );
        return contextTokensDecoded == null
            ? null
            : PatchValue<int?>.set(contextTokensDecoded);
      })();
    }
    PatchValue<double>? totalCostUsdValue;
    if (ops != null && ops.containsKey('totalCostUsd')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['totalCostUsd'],
        '$prefix/totalCostUsd',
        violations,
      );
      totalCostUsdValue = (() {
        final totalCostUsdDecoded = ZorphyPatchWire.asDouble(
          rawValue,
          '$prefix/totalCostUsd',
          violations,
        );
        return totalCostUsdDecoded == null
            ? null
            : PatchValue<double>.set(totalCostUsdDecoded);
      })();
    }
    PatchValue<int>? supervisorCrashCountValue;
    if (ops != null && ops.containsKey('supervisorCrashCount')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['supervisorCrashCount'],
        '$prefix/supervisorCrashCount',
        violations,
      );
      supervisorCrashCountValue = (() {
        final supervisorCrashCountDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/supervisorCrashCount',
          violations,
        );
        return supervisorCrashCountDecoded == null
            ? null
            : PatchValue<int>.set(supervisorCrashCountDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentSessionDocumentPatch>(
        targetType: 'AgentSessionDocumentPatch',
        violations: violations,
      );
    }
    return BoundaryOk<AgentSessionDocumentPatch>(
      AgentSessionDocumentPatch(
        sessionId: sessionIdValue ?? const PatchValue<String>.unchanged(),
        workingDirectory:
            workingDirectoryValue ?? const PatchValue<String>.unchanged(),
        modelId: modelIdValue ?? const PatchValue<String>.unchanged(),
        providerId: providerIdValue ?? const PatchValue<String>.unchanged(),
        runPhase: runPhaseValue ?? const PatchValue<AgentRunPhase>.unchanged(),
        activeLeafEntryId:
            activeLeafEntryIdValue ?? const PatchValue<String?>.unchanged(),
        turnCount: turnCountValue ?? const PatchValue<int>.unchanged(),
        inputTokens: inputTokensValue ?? const PatchValue<int>.unchanged(),
        outputTokens: outputTokensValue ?? const PatchValue<int>.unchanged(),
        cacheReadTokens:
            cacheReadTokensValue ?? const PatchValue<int>.unchanged(),
        contextTokens: contextTokensValue ?? const PatchValue<int?>.unchanged(),
        totalCostUsd: totalCostUsdValue ?? const PatchValue<double>.unchanged(),
        supervisorCrashCount:
            supervisorCrashCountValue ?? const PatchValue<int>.unchanged(),
      ),
    );
  }
}

class AgentSessionDocumentMockData {
  AgentSessionDocumentMockData._();

  static AgentSessionDocument single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'AgentSessionDocumentMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return AgentSessionDocument.fromTrusted(
      sessionId: 'sessionid-${seed}',
      workingDirectory: 'workingdirectory-${seed}',
      modelId: 'modelid-${seed}',
      providerId: 'providerid-${seed}',
      runPhase: AgentRunPhaseMockData.single(seed: seed, depth: depth + 1),
      activeLeafEntryId: 'activeleafentryid-${seed}',
      turnCount: seed % 97 + 58,
      inputTokens: seed % 97 + 28,
      outputTokens: seed % 97 + 907,
      cacheReadTokens: seed % 97 + 938,
      contextTokens: seed % 97 + 121,
      totalCostUsd: (seed % 97 + 317).toDouble() + 0.5,
      supervisorCrashCount: seed % 97 + 80,
    );
  }

  static AgentSessionDocument? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentSessionDocument> list({int count = 10}) {
    return List<AgentSessionDocument>.generate(
      count,
      (index) => single(seed: index),
    );
  }

  static AgentSessionDocumentPatch samplePatch() {
    var patch = AgentSessionDocumentPatch();
    patch = patch.withSessionId('sessionid-${0}');
    patch = patch.withWorkingDirectory('workingdirectory-${0}');
    patch = patch.withModelId('modelid-${0}');
    patch = patch.withProviderId('providerid-${0}');
    patch = patch.withRunPhase(AgentRunPhaseMockData.single(seed: 0, depth: 1));
    patch = patch.withActiveLeafEntryId('activeleafentryid-${0}');
    patch = patch.withTurnCount(0 % 97 + 58);
    patch = patch.withInputTokens(0 % 97 + 28);
    patch = patch.withOutputTokens(0 % 97 + 907);
    patch = patch.withCacheReadTokens(0 % 97 + 938);
    patch = patch.withContextTokens(0 % 97 + 121);
    patch = patch.withTotalCostUsd((0 % 97 + 317).toDouble() + 0.5);
    patch = patch.withSupervisorCrashCount(0 % 97 + 80);
    return patch;
  }
}

class AgentSessionDocumentWireFixtures {
  AgentSessionDocumentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentSessionDocumentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('workingDirectory'));
    maps.add(Map<String, Object?>.of(base)..['workingDirectory'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('modelId'));
    maps.add(Map<String, Object?>.of(base)..['modelId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('providerId'));
    maps.add(Map<String, Object?>.of(base)..['providerId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('runPhase'));
    maps.add(Map<String, Object?>.of(base)..['activeLeafEntryId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('turnCount'));
    maps.add(Map<String, Object?>.of(base)..['turnCount'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('inputTokens'));
    maps.add(Map<String, Object?>.of(base)..['inputTokens'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('outputTokens'));
    maps.add(Map<String, Object?>.of(base)..['outputTokens'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('cacheReadTokens'));
    maps.add(Map<String, Object?>.of(base)..['cacheReadTokens'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['contextTokens'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('totalCostUsd'));
    maps.add(Map<String, Object?>.of(base)..['totalCostUsd'] = 'not-a-number');
    maps.add(Map<String, Object?>.of(base)..remove('supervisorCrashCount'));
    maps.add(
      Map<String, Object?>.of(base)..['supervisorCrashCount'] = 'not-an-int',
    );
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

double? _boundaryDouble(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'double',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [AgentRunPhaseThinking] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentRunPhaseThinking.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentRunPhaseThinkingLenses {
  const AgentRunPhaseThinkingLenses();

  ZorphyLens<AgentRunPhaseThinking, int> get turnIndex =>
      const ZorphyLens<AgentRunPhaseThinking, int>(
        path: AgentRunPhaseThinking.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static int _getTurnIndex(AgentRunPhaseThinking root) => root.turnIndex;

  static AgentRunPhaseThinking _setTurnIndex(
    AgentRunPhaseThinking root,
    int value,
  ) => root.copyWith(turnIndex: value);

  ZorphyLens<AgentRunPhaseThinking, String> get streamingThought =>
      const ZorphyLens<AgentRunPhaseThinking, String>(
        path: AgentRunPhaseThinking.streamingThoughtPointer,
        get: _getStreamingThought,
        set: _setStreamingThought,
      );

  static String _getStreamingThought(AgentRunPhaseThinking root) =>
      root.streamingThought;

  static AgentRunPhaseThinking _setStreamingThought(
    AgentRunPhaseThinking root,
    String value,
  ) => root.copyWith(streamingThought: value);
}

/// Typed lenses over [AgentRunPhaseStreaming] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentRunPhaseStreaming.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentRunPhaseStreamingLenses {
  const AgentRunPhaseStreamingLenses();

  ZorphyLens<AgentRunPhaseStreaming, int> get turnIndex =>
      const ZorphyLens<AgentRunPhaseStreaming, int>(
        path: AgentRunPhaseStreaming.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static int _getTurnIndex(AgentRunPhaseStreaming root) => root.turnIndex;

  static AgentRunPhaseStreaming _setTurnIndex(
    AgentRunPhaseStreaming root,
    int value,
  ) => root.copyWith(turnIndex: value);

  ZorphyLens<AgentRunPhaseStreaming, String> get streamingText =>
      const ZorphyLens<AgentRunPhaseStreaming, String>(
        path: AgentRunPhaseStreaming.streamingTextPointer,
        get: _getStreamingText,
        set: _setStreamingText,
      );

  static String _getStreamingText(AgentRunPhaseStreaming root) =>
      root.streamingText;

  static AgentRunPhaseStreaming _setStreamingText(
    AgentRunPhaseStreaming root,
    String value,
  ) => root.copyWith(streamingText: value);
}

/// Typed lenses over [AgentRunPhaseExecutingTool] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentRunPhaseExecutingTool.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentRunPhaseExecutingToolLenses {
  const AgentRunPhaseExecutingToolLenses();

  ZorphyLens<AgentRunPhaseExecutingTool, String> get toolCallId =>
      const ZorphyLens<AgentRunPhaseExecutingTool, String>(
        path: AgentRunPhaseExecutingTool.toolCallIdPointer,
        get: _getToolCallId,
        set: _setToolCallId,
      );

  static String _getToolCallId(AgentRunPhaseExecutingTool root) =>
      root.toolCallId;

  static AgentRunPhaseExecutingTool _setToolCallId(
    AgentRunPhaseExecutingTool root,
    String value,
  ) => root.copyWith(toolCallId: value);

  ZorphyLens<AgentRunPhaseExecutingTool, String> get toolName =>
      const ZorphyLens<AgentRunPhaseExecutingTool, String>(
        path: AgentRunPhaseExecutingTool.toolNamePointer,
        get: _getToolName,
        set: _setToolName,
      );

  static String _getToolName(AgentRunPhaseExecutingTool root) => root.toolName;

  static AgentRunPhaseExecutingTool _setToolName(
    AgentRunPhaseExecutingTool root,
    String value,
  ) => root.copyWith(toolName: value);
}

/// Typed lenses over [AgentRunPhaseAwaitingApproval] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentRunPhaseAwaitingApproval.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentRunPhaseAwaitingApprovalLenses {
  const AgentRunPhaseAwaitingApprovalLenses();

  ZorphyLens<AgentRunPhaseAwaitingApproval, String> get toolCallId =>
      const ZorphyLens<AgentRunPhaseAwaitingApproval, String>(
        path: AgentRunPhaseAwaitingApproval.toolCallIdPointer,
        get: _getToolCallId,
        set: _setToolCallId,
      );

  static String _getToolCallId(AgentRunPhaseAwaitingApproval root) =>
      root.toolCallId;

  static AgentRunPhaseAwaitingApproval _setToolCallId(
    AgentRunPhaseAwaitingApproval root,
    String value,
  ) => root.copyWith(toolCallId: value);

  ZorphyLens<AgentRunPhaseAwaitingApproval, String> get toolName =>
      const ZorphyLens<AgentRunPhaseAwaitingApproval, String>(
        path: AgentRunPhaseAwaitingApproval.toolNamePointer,
        get: _getToolName,
        set: _setToolName,
      );

  static String _getToolName(AgentRunPhaseAwaitingApproval root) =>
      root.toolName;

  static AgentRunPhaseAwaitingApproval _setToolName(
    AgentRunPhaseAwaitingApproval root,
    String value,
  ) => root.copyWith(toolName: value);

  ZorphyLens<AgentRunPhaseAwaitingApproval, Map<String, Object?>> get args =>
      const ZorphyLens<AgentRunPhaseAwaitingApproval, Map<String, Object?>>(
        path: AgentRunPhaseAwaitingApproval.argsPointer,
        get: _getArgs,
        set: _setArgs,
      );

  static Map<String, Object?> _getArgs(AgentRunPhaseAwaitingApproval root) =>
      root.args;

  static AgentRunPhaseAwaitingApproval _setArgs(
    AgentRunPhaseAwaitingApproval root,
    Map<String, Object?> value,
  ) => root.copyWith(args: value);
}

/// Typed lenses over [AgentRunPhaseFailed] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentRunPhaseFailed.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentRunPhaseFailedLenses {
  const AgentRunPhaseFailedLenses();

  ZorphyLens<AgentRunPhaseFailed, AgentRunFailure> get failure =>
      const ZorphyLens<AgentRunPhaseFailed, AgentRunFailure>(
        path: AgentRunPhaseFailed.failurePointer,
        get: _getFailure,
        set: _setFailure,
      );

  static AgentRunFailure _getFailure(AgentRunPhaseFailed root) => root.failure;

  static AgentRunPhaseFailed _setFailure(
    AgentRunPhaseFailed root,
    AgentRunFailure value,
  ) => root.copyWith(failure: value);
}

/// Typed lenses over [AgentRunFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentRunFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentRunFailureLenses {
  const AgentRunFailureLenses();

  ZorphyLens<AgentRunFailure, String> get message =>
      const ZorphyLens<AgentRunFailure, String>(
        path: AgentRunFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(AgentRunFailure root) => root.message;

  static AgentRunFailure _setMessage(AgentRunFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<AgentRunFailure, String?> get code =>
      const ZorphyLens<AgentRunFailure, String?>(
        path: AgentRunFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(AgentRunFailure root) => root.code;

  static AgentRunFailure _setCode(AgentRunFailure root, String? value) =>
      root.copyWith(code: value);

  ZorphyLens<AgentRunFailure, bool> get isRetryable =>
      const ZorphyLens<AgentRunFailure, bool>(
        path: AgentRunFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(AgentRunFailure root) => root.isRetryable;

  static AgentRunFailure _setIsRetryable(AgentRunFailure root, bool value) =>
      root.copyWith(isRetryable: value);
}

/// Typed lenses over [AgentSessionDocument] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentSessionDocument.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentSessionDocumentLenses {
  const AgentSessionDocumentLenses();

  ZorphyLens<AgentSessionDocument, String> get sessionId =>
      const ZorphyLens<AgentSessionDocument, String>(
        path: AgentSessionDocument.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(AgentSessionDocument root) => root.sessionId;

  static AgentSessionDocument _setSessionId(
    AgentSessionDocument root,
    String value,
  ) => root.copyWith(sessionId: value);

  ZorphyLens<AgentSessionDocument, String> get workingDirectory =>
      const ZorphyLens<AgentSessionDocument, String>(
        path: AgentSessionDocument.workingDirectoryPointer,
        get: _getWorkingDirectory,
        set: _setWorkingDirectory,
      );

  static String _getWorkingDirectory(AgentSessionDocument root) =>
      root.workingDirectory;

  static AgentSessionDocument _setWorkingDirectory(
    AgentSessionDocument root,
    String value,
  ) => root.copyWith(workingDirectory: value);

  ZorphyLens<AgentSessionDocument, String> get modelId =>
      const ZorphyLens<AgentSessionDocument, String>(
        path: AgentSessionDocument.modelIdPointer,
        get: _getModelId,
        set: _setModelId,
      );

  static String _getModelId(AgentSessionDocument root) => root.modelId;

  static AgentSessionDocument _setModelId(
    AgentSessionDocument root,
    String value,
  ) => root.copyWith(modelId: value);

  ZorphyLens<AgentSessionDocument, String> get providerId =>
      const ZorphyLens<AgentSessionDocument, String>(
        path: AgentSessionDocument.providerIdPointer,
        get: _getProviderId,
        set: _setProviderId,
      );

  static String _getProviderId(AgentSessionDocument root) => root.providerId;

  static AgentSessionDocument _setProviderId(
    AgentSessionDocument root,
    String value,
  ) => root.copyWith(providerId: value);

  ZorphyLens<AgentSessionDocument, AgentRunPhase> get runPhase =>
      const ZorphyLens<AgentSessionDocument, AgentRunPhase>(
        path: AgentSessionDocument.runPhasePointer,
        get: _getRunPhase,
        set: _setRunPhase,
      );

  static AgentRunPhase _getRunPhase(AgentSessionDocument root) => root.runPhase;

  static AgentSessionDocument _setRunPhase(
    AgentSessionDocument root,
    AgentRunPhase value,
  ) => root.copyWith(runPhase: value);

  ZorphyLens<AgentSessionDocument, String?> get activeLeafEntryId =>
      const ZorphyLens<AgentSessionDocument, String?>(
        path: AgentSessionDocument.activeLeafEntryIdPointer,
        get: _getActiveLeafEntryId,
        set: _setActiveLeafEntryId,
      );

  static String? _getActiveLeafEntryId(AgentSessionDocument root) =>
      root.activeLeafEntryId;

  static AgentSessionDocument _setActiveLeafEntryId(
    AgentSessionDocument root,
    String? value,
  ) => root.copyWith(activeLeafEntryId: value);

  ZorphyLens<AgentSessionDocument, int> get turnCount =>
      const ZorphyLens<AgentSessionDocument, int>(
        path: AgentSessionDocument.turnCountPointer,
        get: _getTurnCount,
        set: _setTurnCount,
      );

  static int _getTurnCount(AgentSessionDocument root) => root.turnCount;

  static AgentSessionDocument _setTurnCount(
    AgentSessionDocument root,
    int value,
  ) => root.copyWith(turnCount: value);

  ZorphyLens<AgentSessionDocument, int> get inputTokens =>
      const ZorphyLens<AgentSessionDocument, int>(
        path: AgentSessionDocument.inputTokensPointer,
        get: _getInputTokens,
        set: _setInputTokens,
      );

  static int _getInputTokens(AgentSessionDocument root) => root.inputTokens;

  static AgentSessionDocument _setInputTokens(
    AgentSessionDocument root,
    int value,
  ) => root.copyWith(inputTokens: value);

  ZorphyLens<AgentSessionDocument, int> get outputTokens =>
      const ZorphyLens<AgentSessionDocument, int>(
        path: AgentSessionDocument.outputTokensPointer,
        get: _getOutputTokens,
        set: _setOutputTokens,
      );

  static int _getOutputTokens(AgentSessionDocument root) => root.outputTokens;

  static AgentSessionDocument _setOutputTokens(
    AgentSessionDocument root,
    int value,
  ) => root.copyWith(outputTokens: value);

  ZorphyLens<AgentSessionDocument, int> get cacheReadTokens =>
      const ZorphyLens<AgentSessionDocument, int>(
        path: AgentSessionDocument.cacheReadTokensPointer,
        get: _getCacheReadTokens,
        set: _setCacheReadTokens,
      );

  static int _getCacheReadTokens(AgentSessionDocument root) =>
      root.cacheReadTokens;

  static AgentSessionDocument _setCacheReadTokens(
    AgentSessionDocument root,
    int value,
  ) => root.copyWith(cacheReadTokens: value);

  ZorphyLens<AgentSessionDocument, int?> get contextTokens =>
      const ZorphyLens<AgentSessionDocument, int?>(
        path: AgentSessionDocument.contextTokensPointer,
        get: _getContextTokens,
        set: _setContextTokens,
      );

  static int? _getContextTokens(AgentSessionDocument root) =>
      root.contextTokens;

  static AgentSessionDocument _setContextTokens(
    AgentSessionDocument root,
    int? value,
  ) => root.copyWith(contextTokens: value);

  ZorphyLens<AgentSessionDocument, double> get totalCostUsd =>
      const ZorphyLens<AgentSessionDocument, double>(
        path: AgentSessionDocument.totalCostUsdPointer,
        get: _getTotalCostUsd,
        set: _setTotalCostUsd,
      );

  static double _getTotalCostUsd(AgentSessionDocument root) =>
      root.totalCostUsd;

  static AgentSessionDocument _setTotalCostUsd(
    AgentSessionDocument root,
    double value,
  ) => root.copyWith(totalCostUsd: value);

  ZorphyLens<AgentSessionDocument, int> get supervisorCrashCount =>
      const ZorphyLens<AgentSessionDocument, int>(
        path: AgentSessionDocument.supervisorCrashCountPointer,
        get: _getSupervisorCrashCount,
        set: _setSupervisorCrashCount,
      );

  static int _getSupervisorCrashCount(AgentSessionDocument root) =>
      root.supervisorCrashCount;

  static AgentSessionDocument _setSupervisorCrashCount(
    AgentSessionDocument root,
    int value,
  ) => root.copyWith(supervisorCrashCount: value);
}

/// Typed field descriptors over [AgentRunPhaseThinking] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentRunPhaseThinkingFields.all`.
abstract final class AgentRunPhaseThinkingFields {
  static const ZorphyField<AgentRunPhaseThinking, int> turnIndex =
      ZorphyField<AgentRunPhaseThinking, int>(
        name: 'turnIndex',
        jsonKey: 'turnIndex',
        pointer: AgentRunPhaseThinking.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static const ZorphyField<AgentRunPhaseThinking, String> streamingThought =
      ZorphyField<AgentRunPhaseThinking, String>(
        name: 'streamingThought',
        jsonKey: 'streamingThought',
        pointer: AgentRunPhaseThinking.streamingThoughtPointer,
        get: _getStreamingThought,
        set: _setStreamingThought,
      );

  static final List<ZorphyField<AgentRunPhaseThinking, Object?>> all =
      List.unmodifiable([turnIndex.asObject, streamingThought.asObject]);

  static int _getTurnIndex(AgentRunPhaseThinking root) => root.turnIndex;

  static AgentRunPhaseThinking _setTurnIndex(
    AgentRunPhaseThinking root,
    int value,
  ) => root.copyWith(turnIndex: value);

  static String _getStreamingThought(AgentRunPhaseThinking root) =>
      root.streamingThought;

  static AgentRunPhaseThinking _setStreamingThought(
    AgentRunPhaseThinking root,
    String value,
  ) => root.copyWith(streamingThought: value);
}

/// Typed field descriptors over [AgentRunPhaseStreaming] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentRunPhaseStreamingFields.all`.
abstract final class AgentRunPhaseStreamingFields {
  static const ZorphyField<AgentRunPhaseStreaming, int> turnIndex =
      ZorphyField<AgentRunPhaseStreaming, int>(
        name: 'turnIndex',
        jsonKey: 'turnIndex',
        pointer: AgentRunPhaseStreaming.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static const ZorphyField<AgentRunPhaseStreaming, String> streamingText =
      ZorphyField<AgentRunPhaseStreaming, String>(
        name: 'streamingText',
        jsonKey: 'streamingText',
        pointer: AgentRunPhaseStreaming.streamingTextPointer,
        get: _getStreamingText,
        set: _setStreamingText,
      );

  static final List<ZorphyField<AgentRunPhaseStreaming, Object?>> all =
      List.unmodifiable([turnIndex.asObject, streamingText.asObject]);

  static int _getTurnIndex(AgentRunPhaseStreaming root) => root.turnIndex;

  static AgentRunPhaseStreaming _setTurnIndex(
    AgentRunPhaseStreaming root,
    int value,
  ) => root.copyWith(turnIndex: value);

  static String _getStreamingText(AgentRunPhaseStreaming root) =>
      root.streamingText;

  static AgentRunPhaseStreaming _setStreamingText(
    AgentRunPhaseStreaming root,
    String value,
  ) => root.copyWith(streamingText: value);
}

/// Typed field descriptors over [AgentRunPhaseExecutingTool] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentRunPhaseExecutingToolFields.all`.
abstract final class AgentRunPhaseExecutingToolFields {
  static const ZorphyField<AgentRunPhaseExecutingTool, String> toolCallId =
      ZorphyField<AgentRunPhaseExecutingTool, String>(
        name: 'toolCallId',
        jsonKey: 'toolCallId',
        pointer: AgentRunPhaseExecutingTool.toolCallIdPointer,
        get: _getToolCallId,
        set: _setToolCallId,
      );

  static const ZorphyField<AgentRunPhaseExecutingTool, String> toolName =
      ZorphyField<AgentRunPhaseExecutingTool, String>(
        name: 'toolName',
        jsonKey: 'toolName',
        pointer: AgentRunPhaseExecutingTool.toolNamePointer,
        get: _getToolName,
        set: _setToolName,
      );

  static final List<ZorphyField<AgentRunPhaseExecutingTool, Object?>> all =
      List.unmodifiable([toolCallId.asObject, toolName.asObject]);

  static String _getToolCallId(AgentRunPhaseExecutingTool root) =>
      root.toolCallId;

  static AgentRunPhaseExecutingTool _setToolCallId(
    AgentRunPhaseExecutingTool root,
    String value,
  ) => root.copyWith(toolCallId: value);

  static String _getToolName(AgentRunPhaseExecutingTool root) => root.toolName;

  static AgentRunPhaseExecutingTool _setToolName(
    AgentRunPhaseExecutingTool root,
    String value,
  ) => root.copyWith(toolName: value);
}

/// Typed field descriptors over [AgentRunPhaseAwaitingApproval] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentRunPhaseAwaitingApprovalFields.all`.
abstract final class AgentRunPhaseAwaitingApprovalFields {
  static const ZorphyField<AgentRunPhaseAwaitingApproval, String> toolCallId =
      ZorphyField<AgentRunPhaseAwaitingApproval, String>(
        name: 'toolCallId',
        jsonKey: 'toolCallId',
        pointer: AgentRunPhaseAwaitingApproval.toolCallIdPointer,
        get: _getToolCallId,
        set: _setToolCallId,
      );

  static const ZorphyField<AgentRunPhaseAwaitingApproval, String> toolName =
      ZorphyField<AgentRunPhaseAwaitingApproval, String>(
        name: 'toolName',
        jsonKey: 'toolName',
        pointer: AgentRunPhaseAwaitingApproval.toolNamePointer,
        get: _getToolName,
        set: _setToolName,
      );

  static const ZorphyField<AgentRunPhaseAwaitingApproval, Map<String, Object?>>
  args = ZorphyField<AgentRunPhaseAwaitingApproval, Map<String, Object?>>(
    name: 'args',
    jsonKey: 'args',
    pointer: AgentRunPhaseAwaitingApproval.argsPointer,
    get: _getArgs,
    set: _setArgs,
  );

  static final List<ZorphyField<AgentRunPhaseAwaitingApproval, Object?>> all =
      List.unmodifiable([
        toolCallId.asObject,
        toolName.asObject,
        args.asObject,
      ]);

  static String _getToolCallId(AgentRunPhaseAwaitingApproval root) =>
      root.toolCallId;

  static AgentRunPhaseAwaitingApproval _setToolCallId(
    AgentRunPhaseAwaitingApproval root,
    String value,
  ) => root.copyWith(toolCallId: value);

  static String _getToolName(AgentRunPhaseAwaitingApproval root) =>
      root.toolName;

  static AgentRunPhaseAwaitingApproval _setToolName(
    AgentRunPhaseAwaitingApproval root,
    String value,
  ) => root.copyWith(toolName: value);

  static Map<String, Object?> _getArgs(AgentRunPhaseAwaitingApproval root) =>
      root.args;

  static AgentRunPhaseAwaitingApproval _setArgs(
    AgentRunPhaseAwaitingApproval root,
    Map<String, Object?> value,
  ) => root.copyWith(args: value);
}

/// Typed field descriptors over [AgentRunPhaseFailed] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentRunPhaseFailedFields.all`.
abstract final class AgentRunPhaseFailedFields {
  static const ZorphyField<AgentRunPhaseFailed, AgentRunFailure> failure =
      ZorphyField<AgentRunPhaseFailed, AgentRunFailure>(
        name: 'failure',
        jsonKey: 'failure',
        pointer: AgentRunPhaseFailed.failurePointer,
        get: _getFailure,
        set: _setFailure,
      );

  static final List<ZorphyField<AgentRunPhaseFailed, Object?>> all =
      List.unmodifiable([failure.asObject]);

  static AgentRunFailure _getFailure(AgentRunPhaseFailed root) => root.failure;

  static AgentRunPhaseFailed _setFailure(
    AgentRunPhaseFailed root,
    AgentRunFailure value,
  ) => root.copyWith(failure: value);
}

/// Typed field descriptors over [AgentRunFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentRunFailureFields.all`.
abstract final class AgentRunFailureFields {
  static const ZorphyField<AgentRunFailure, String> message =
      ZorphyField<AgentRunFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: AgentRunFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<AgentRunFailure, String?> code =
      ZorphyField<AgentRunFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: AgentRunFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static const ZorphyField<AgentRunFailure, bool> isRetryable =
      ZorphyField<AgentRunFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: AgentRunFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static final List<ZorphyField<AgentRunFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        code.asObject,
        isRetryable.asObject,
      ]);

  static String _getMessage(AgentRunFailure root) => root.message;

  static AgentRunFailure _setMessage(AgentRunFailure root, String value) =>
      root.copyWith(message: value);

  static String? _getCode(AgentRunFailure root) => root.code;

  static AgentRunFailure _setCode(AgentRunFailure root, String? value) =>
      root.copyWith(code: value);

  static bool _getIsRetryable(AgentRunFailure root) => root.isRetryable;

  static AgentRunFailure _setIsRetryable(AgentRunFailure root, bool value) =>
      root.copyWith(isRetryable: value);
}

/// Typed field descriptors over [AgentSessionDocument] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentSessionDocumentFields.all`.
abstract final class AgentSessionDocumentFields {
  static const ZorphyField<AgentSessionDocument, String> sessionId =
      ZorphyField<AgentSessionDocument, String>(
        name: 'sessionId',
        jsonKey: 'sessionId',
        pointer: AgentSessionDocument.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static const ZorphyField<AgentSessionDocument, String> workingDirectory =
      ZorphyField<AgentSessionDocument, String>(
        name: 'workingDirectory',
        jsonKey: 'workingDirectory',
        pointer: AgentSessionDocument.workingDirectoryPointer,
        get: _getWorkingDirectory,
        set: _setWorkingDirectory,
      );

  static const ZorphyField<AgentSessionDocument, String> modelId =
      ZorphyField<AgentSessionDocument, String>(
        name: 'modelId',
        jsonKey: 'modelId',
        pointer: AgentSessionDocument.modelIdPointer,
        get: _getModelId,
        set: _setModelId,
      );

  static const ZorphyField<AgentSessionDocument, String> providerId =
      ZorphyField<AgentSessionDocument, String>(
        name: 'providerId',
        jsonKey: 'providerId',
        pointer: AgentSessionDocument.providerIdPointer,
        get: _getProviderId,
        set: _setProviderId,
      );

  static const ZorphyField<AgentSessionDocument, AgentRunPhase> runPhase =
      ZorphyField<AgentSessionDocument, AgentRunPhase>(
        name: 'runPhase',
        jsonKey: 'runPhase',
        pointer: AgentSessionDocument.runPhasePointer,
        get: _getRunPhase,
        set: _setRunPhase,
      );

  static const ZorphyField<AgentSessionDocument, String?> activeLeafEntryId =
      ZorphyField<AgentSessionDocument, String?>(
        name: 'activeLeafEntryId',
        jsonKey: 'activeLeafEntryId',
        pointer: AgentSessionDocument.activeLeafEntryIdPointer,
        get: _getActiveLeafEntryId,
        set: _setActiveLeafEntryId,
      );

  static const ZorphyField<AgentSessionDocument, int> turnCount =
      ZorphyField<AgentSessionDocument, int>(
        name: 'turnCount',
        jsonKey: 'turnCount',
        pointer: AgentSessionDocument.turnCountPointer,
        get: _getTurnCount,
        set: _setTurnCount,
      );

  static const ZorphyField<AgentSessionDocument, int> inputTokens =
      ZorphyField<AgentSessionDocument, int>(
        name: 'inputTokens',
        jsonKey: 'inputTokens',
        pointer: AgentSessionDocument.inputTokensPointer,
        get: _getInputTokens,
        set: _setInputTokens,
      );

  static const ZorphyField<AgentSessionDocument, int> outputTokens =
      ZorphyField<AgentSessionDocument, int>(
        name: 'outputTokens',
        jsonKey: 'outputTokens',
        pointer: AgentSessionDocument.outputTokensPointer,
        get: _getOutputTokens,
        set: _setOutputTokens,
      );

  static const ZorphyField<AgentSessionDocument, int> cacheReadTokens =
      ZorphyField<AgentSessionDocument, int>(
        name: 'cacheReadTokens',
        jsonKey: 'cacheReadTokens',
        pointer: AgentSessionDocument.cacheReadTokensPointer,
        get: _getCacheReadTokens,
        set: _setCacheReadTokens,
      );

  static const ZorphyField<AgentSessionDocument, int?> contextTokens =
      ZorphyField<AgentSessionDocument, int?>(
        name: 'contextTokens',
        jsonKey: 'contextTokens',
        pointer: AgentSessionDocument.contextTokensPointer,
        get: _getContextTokens,
        set: _setContextTokens,
      );

  static const ZorphyField<AgentSessionDocument, double> totalCostUsd =
      ZorphyField<AgentSessionDocument, double>(
        name: 'totalCostUsd',
        jsonKey: 'totalCostUsd',
        pointer: AgentSessionDocument.totalCostUsdPointer,
        get: _getTotalCostUsd,
        set: _setTotalCostUsd,
      );

  static const ZorphyField<AgentSessionDocument, int> supervisorCrashCount =
      ZorphyField<AgentSessionDocument, int>(
        name: 'supervisorCrashCount',
        jsonKey: 'supervisorCrashCount',
        pointer: AgentSessionDocument.supervisorCrashCountPointer,
        get: _getSupervisorCrashCount,
        set: _setSupervisorCrashCount,
      );

  static final List<ZorphyField<AgentSessionDocument, Object?>> all =
      List.unmodifiable([
        sessionId.asObject,
        workingDirectory.asObject,
        modelId.asObject,
        providerId.asObject,
        runPhase.asObject,
        activeLeafEntryId.asObject,
        turnCount.asObject,
        inputTokens.asObject,
        outputTokens.asObject,
        cacheReadTokens.asObject,
        contextTokens.asObject,
        totalCostUsd.asObject,
        supervisorCrashCount.asObject,
      ]);

  static String _getSessionId(AgentSessionDocument root) => root.sessionId;

  static AgentSessionDocument _setSessionId(
    AgentSessionDocument root,
    String value,
  ) => root.copyWith(sessionId: value);

  static String _getWorkingDirectory(AgentSessionDocument root) =>
      root.workingDirectory;

  static AgentSessionDocument _setWorkingDirectory(
    AgentSessionDocument root,
    String value,
  ) => root.copyWith(workingDirectory: value);

  static String _getModelId(AgentSessionDocument root) => root.modelId;

  static AgentSessionDocument _setModelId(
    AgentSessionDocument root,
    String value,
  ) => root.copyWith(modelId: value);

  static String _getProviderId(AgentSessionDocument root) => root.providerId;

  static AgentSessionDocument _setProviderId(
    AgentSessionDocument root,
    String value,
  ) => root.copyWith(providerId: value);

  static AgentRunPhase _getRunPhase(AgentSessionDocument root) => root.runPhase;

  static AgentSessionDocument _setRunPhase(
    AgentSessionDocument root,
    AgentRunPhase value,
  ) => root.copyWith(runPhase: value);

  static String? _getActiveLeafEntryId(AgentSessionDocument root) =>
      root.activeLeafEntryId;

  static AgentSessionDocument _setActiveLeafEntryId(
    AgentSessionDocument root,
    String? value,
  ) => root.copyWith(activeLeafEntryId: value);

  static int _getTurnCount(AgentSessionDocument root) => root.turnCount;

  static AgentSessionDocument _setTurnCount(
    AgentSessionDocument root,
    int value,
  ) => root.copyWith(turnCount: value);

  static int _getInputTokens(AgentSessionDocument root) => root.inputTokens;

  static AgentSessionDocument _setInputTokens(
    AgentSessionDocument root,
    int value,
  ) => root.copyWith(inputTokens: value);

  static int _getOutputTokens(AgentSessionDocument root) => root.outputTokens;

  static AgentSessionDocument _setOutputTokens(
    AgentSessionDocument root,
    int value,
  ) => root.copyWith(outputTokens: value);

  static int _getCacheReadTokens(AgentSessionDocument root) =>
      root.cacheReadTokens;

  static AgentSessionDocument _setCacheReadTokens(
    AgentSessionDocument root,
    int value,
  ) => root.copyWith(cacheReadTokens: value);

  static int? _getContextTokens(AgentSessionDocument root) =>
      root.contextTokens;

  static AgentSessionDocument _setContextTokens(
    AgentSessionDocument root,
    int? value,
  ) => root.copyWith(contextTokens: value);

  static double _getTotalCostUsd(AgentSessionDocument root) =>
      root.totalCostUsd;

  static AgentSessionDocument _setTotalCostUsd(
    AgentSessionDocument root,
    double value,
  ) => root.copyWith(totalCostUsd: value);

  static int _getSupervisorCrashCount(AgentSessionDocument root) =>
      root.supervisorCrashCount;

  static AgentSessionDocument _setSupervisorCrashCount(
    AgentSessionDocument root,
    int value,
  ) => root.copyWith(supervisorCrashCount: value);
}

/// The reflection-free value descriptor for [AgentRunPhaseIdle] (arrrrny/zorphy#1167).
final class _AgentRunPhaseIdleDescriptor
    implements ZorphyValueDescriptor<AgentRunPhaseIdle> {
  const _AgentRunPhaseIdleDescriptor._();

  static final List<ZorphyDescriptorField<AgentRunPhaseIdle, Object?>>
  _descriptorAllFields = [];

  static final List<String> _descriptorPointers = [];

  static final List<String> _descriptorWirePointers = [];

  String get typeName {
    return 'AgentRunPhaseIdle';
  }

  List<ZorphyDescriptorField<AgentRunPhaseIdle, Object?>> get fields {
    return [];
  }

  Map<String, Object?> toWire(AgentRunPhaseIdle entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentRunPhaseIdle> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentRunPhaseIdle.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<AgentRunPhaseIdle, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<AgentRunPhaseIdle, Object?>?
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

/// The reflection-free value descriptor for [AgentRunPhaseThinking] (arrrrny/zorphy#1167).
final class _AgentRunPhaseThinkingDescriptor
    implements ZorphyValueDescriptor<AgentRunPhaseThinking> {
  const _AgentRunPhaseThinkingDescriptor._();

  static final List<ZorphyDescriptorField<AgentRunPhaseThinking, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentRunPhaseThinking, Object?>(
      'turnIndex',
      (entity) => entity.turnIndex,
      (entity, value) => entity.copyWith(turnIndex: value as int),
    )),
    (ZorphyDescriptorField<AgentRunPhaseThinking, Object?>(
      'streamingThought',
      (entity) => entity.streamingThought,
      (entity, value) => entity.copyWith(streamingThought: value as String),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentRunPhaseThinking.turnIndexPointer,
    AgentRunPhaseThinking.streamingThoughtPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentRunPhaseThinking.turnIndexPointer,
    AgentRunPhaseThinking.streamingThoughtPointer,
  ];

  String get typeName {
    return 'AgentRunPhaseThinking';
  }

  List<ZorphyDescriptorField<AgentRunPhaseThinking, Object?>> get fields {
    return [
      ZorphyDescriptorField<AgentRunPhaseThinking, Object?>(
        'turnIndex',
        (entity) => entity.turnIndex,
        (entity, value) => entity.copyWith(turnIndex: value as int),
      ),
      ZorphyDescriptorField<AgentRunPhaseThinking, Object?>(
        'streamingThought',
        (entity) => entity.streamingThought,
        (entity, value) => entity.copyWith(streamingThought: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(AgentRunPhaseThinking entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentRunPhaseThinking> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentRunPhaseThinking.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<AgentRunPhaseThinking, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<AgentRunPhaseThinking, Object?>?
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

/// The reflection-free value descriptor for [AgentRunPhaseStreaming] (arrrrny/zorphy#1167).
final class _AgentRunPhaseStreamingDescriptor
    implements ZorphyValueDescriptor<AgentRunPhaseStreaming> {
  const _AgentRunPhaseStreamingDescriptor._();

  static final List<ZorphyDescriptorField<AgentRunPhaseStreaming, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentRunPhaseStreaming, Object?>(
      'turnIndex',
      (entity) => entity.turnIndex,
      (entity, value) => entity.copyWith(turnIndex: value as int),
    )),
    (ZorphyDescriptorField<AgentRunPhaseStreaming, Object?>(
      'streamingText',
      (entity) => entity.streamingText,
      (entity, value) => entity.copyWith(streamingText: value as String),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentRunPhaseStreaming.turnIndexPointer,
    AgentRunPhaseStreaming.streamingTextPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentRunPhaseStreaming.turnIndexPointer,
    AgentRunPhaseStreaming.streamingTextPointer,
  ];

  String get typeName {
    return 'AgentRunPhaseStreaming';
  }

  List<ZorphyDescriptorField<AgentRunPhaseStreaming, Object?>> get fields {
    return [
      ZorphyDescriptorField<AgentRunPhaseStreaming, Object?>(
        'turnIndex',
        (entity) => entity.turnIndex,
        (entity, value) => entity.copyWith(turnIndex: value as int),
      ),
      ZorphyDescriptorField<AgentRunPhaseStreaming, Object?>(
        'streamingText',
        (entity) => entity.streamingText,
        (entity, value) => entity.copyWith(streamingText: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(AgentRunPhaseStreaming entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentRunPhaseStreaming> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentRunPhaseStreaming.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<AgentRunPhaseStreaming, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<AgentRunPhaseStreaming, Object?>?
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

/// The reflection-free value descriptor for [AgentRunPhaseExecutingTool] (arrrrny/zorphy#1167).
final class _AgentRunPhaseExecutingToolDescriptor
    implements ZorphyValueDescriptor<AgentRunPhaseExecutingTool> {
  const _AgentRunPhaseExecutingToolDescriptor._();

  static final List<ZorphyDescriptorField<AgentRunPhaseExecutingTool, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentRunPhaseExecutingTool, Object?>(
      'toolCallId',
      (entity) => entity.toolCallId,
      (entity, value) => entity.copyWith(toolCallId: value as String),
    )),
    (ZorphyDescriptorField<AgentRunPhaseExecutingTool, Object?>(
      'toolName',
      (entity) => entity.toolName,
      (entity, value) => entity.copyWith(toolName: value as String),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentRunPhaseExecutingTool.toolCallIdPointer,
    AgentRunPhaseExecutingTool.toolNamePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentRunPhaseExecutingTool.toolCallIdPointer,
    AgentRunPhaseExecutingTool.toolNamePointer,
  ];

  String get typeName {
    return 'AgentRunPhaseExecutingTool';
  }

  List<ZorphyDescriptorField<AgentRunPhaseExecutingTool, Object?>> get fields {
    return [
      ZorphyDescriptorField<AgentRunPhaseExecutingTool, Object?>(
        'toolCallId',
        (entity) => entity.toolCallId,
        (entity, value) => entity.copyWith(toolCallId: value as String),
      ),
      ZorphyDescriptorField<AgentRunPhaseExecutingTool, Object?>(
        'toolName',
        (entity) => entity.toolName,
        (entity, value) => entity.copyWith(toolName: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(AgentRunPhaseExecutingTool entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentRunPhaseExecutingTool> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentRunPhaseExecutingTool.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<AgentRunPhaseExecutingTool, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<AgentRunPhaseExecutingTool, Object?>?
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

/// The reflection-free value descriptor for [AgentRunPhaseAwaitingApproval] (arrrrny/zorphy#1167).
final class _AgentRunPhaseAwaitingApprovalDescriptor
    implements ZorphyValueDescriptor<AgentRunPhaseAwaitingApproval> {
  const _AgentRunPhaseAwaitingApprovalDescriptor._();

  static final List<
    ZorphyDescriptorField<AgentRunPhaseAwaitingApproval, Object?>
  >
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentRunPhaseAwaitingApproval, Object?>(
      'toolCallId',
      (entity) => entity.toolCallId,
      (entity, value) => entity.copyWith(toolCallId: value as String),
    )),
    (ZorphyDescriptorField<AgentRunPhaseAwaitingApproval, Object?>(
      'toolName',
      (entity) => entity.toolName,
      (entity, value) => entity.copyWith(toolName: value as String),
    )),
    (ZorphyDescriptorField<AgentRunPhaseAwaitingApproval, Object?>(
      'args',
      (entity) => entity.args,
      (entity, value) => entity.copyWith(args: value as Map<String, Object?>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentRunPhaseAwaitingApproval.toolCallIdPointer,
    AgentRunPhaseAwaitingApproval.toolNamePointer,
    AgentRunPhaseAwaitingApproval.argsPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentRunPhaseAwaitingApproval.toolCallIdPointer,
    AgentRunPhaseAwaitingApproval.toolNamePointer,
    AgentRunPhaseAwaitingApproval.argsPointer,
  ];

  String get typeName {
    return 'AgentRunPhaseAwaitingApproval';
  }

  List<ZorphyDescriptorField<AgentRunPhaseAwaitingApproval, Object?>>
  get fields {
    return [
      ZorphyDescriptorField<AgentRunPhaseAwaitingApproval, Object?>(
        'toolCallId',
        (entity) => entity.toolCallId,
        (entity, value) => entity.copyWith(toolCallId: value as String),
      ),
      ZorphyDescriptorField<AgentRunPhaseAwaitingApproval, Object?>(
        'toolName',
        (entity) => entity.toolName,
        (entity, value) => entity.copyWith(toolName: value as String),
      ),
      ZorphyDescriptorField<AgentRunPhaseAwaitingApproval, Object?>(
        'args',
        (entity) => entity.args,
        (entity, value) => entity.copyWith(args: value as Map<String, Object?>),
      ),
    ];
  }

  Map<String, Object?> toWire(AgentRunPhaseAwaitingApproval entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentRunPhaseAwaitingApproval> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentRunPhaseAwaitingApproval.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<AgentRunPhaseAwaitingApproval, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<AgentRunPhaseAwaitingApproval, Object?>?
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

/// The reflection-free value descriptor for [AgentRunPhaseCompacting] (arrrrny/zorphy#1167).
final class _AgentRunPhaseCompactingDescriptor
    implements ZorphyValueDescriptor<AgentRunPhaseCompacting> {
  const _AgentRunPhaseCompactingDescriptor._();

  static final List<ZorphyDescriptorField<AgentRunPhaseCompacting, Object?>>
  _descriptorAllFields = [];

  static final List<String> _descriptorPointers = [];

  static final List<String> _descriptorWirePointers = [];

  String get typeName {
    return 'AgentRunPhaseCompacting';
  }

  List<ZorphyDescriptorField<AgentRunPhaseCompacting, Object?>> get fields {
    return [];
  }

  Map<String, Object?> toWire(AgentRunPhaseCompacting entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentRunPhaseCompacting> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentRunPhaseCompacting.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<AgentRunPhaseCompacting, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<AgentRunPhaseCompacting, Object?>?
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

/// The reflection-free value descriptor for [AgentRunPhaseFailed] (arrrrny/zorphy#1167).
final class _AgentRunPhaseFailedDescriptor
    implements ZorphyValueDescriptor<AgentRunPhaseFailed> {
  const _AgentRunPhaseFailedDescriptor._();

  static final List<ZorphyDescriptorField<AgentRunPhaseFailed, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentRunPhaseFailed, Object?>(
      'failure',
      (entity) => entity.failure,
      (entity, value) => entity.copyWith(failure: value as AgentRunFailure),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentRunPhaseFailed.failurePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentRunPhaseFailed.failurePointer,
  ];

  String get typeName {
    return 'AgentRunPhaseFailed';
  }

  List<ZorphyDescriptorField<AgentRunPhaseFailed, Object?>> get fields {
    return [
      ZorphyDescriptorField<AgentRunPhaseFailed, Object?>(
        'failure',
        (entity) => entity.failure,
        (entity, value) => entity.copyWith(failure: value as AgentRunFailure),
      ),
    ];
  }

  Map<String, Object?> toWire(AgentRunPhaseFailed entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentRunPhaseFailed> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentRunPhaseFailed.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<AgentRunPhaseFailed, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<AgentRunPhaseFailed, Object?>?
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

/// The reflection-free value descriptor for [AgentRunPhase] (arrrrny/zorphy#1167).
final class _AgentRunPhaseDescriptor
    implements ZorphyValueDescriptor<AgentRunPhase> {
  const _AgentRunPhaseDescriptor._();

  static final List<ZorphyDescriptorField<AgentRunPhase, Object?>>
  _descriptorAllFields = [];

  static final List<String> _descriptorPointers = [];

  static final List<String> _descriptorWirePointers = [];

  String get typeName {
    return 'AgentRunPhase';
  }

  List<ZorphyDescriptorField<AgentRunPhase, Object?>> get fields {
    return [];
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

  ZorphyDescriptorField<AgentRunPhase, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<AgentRunPhase, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [AgentRunFailure] (arrrrny/zorphy#1167).
final class _AgentRunFailureDescriptor
    implements ZorphyValueDescriptor<AgentRunFailure> {
  const _AgentRunFailureDescriptor._();

  static final List<ZorphyDescriptorField<AgentRunFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentRunFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<AgentRunFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
    (ZorphyDescriptorField<AgentRunFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentRunFailure.messagePointer,
    AgentRunFailure.codePointer,
    AgentRunFailure.isRetryablePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentRunFailure.messagePointer,
    AgentRunFailure.codePointer,
    AgentRunFailure.isRetryablePointer,
  ];

  String get typeName {
    return 'AgentRunFailure';
  }

  List<ZorphyDescriptorField<AgentRunFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<AgentRunFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<AgentRunFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
      ZorphyDescriptorField<AgentRunFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
    ];
  }

  Map<String, Object?> toWire(AgentRunFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentRunFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentRunFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<AgentRunFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<AgentRunFailure, Object?>? _descriptorByPointer(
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

/// The reflection-free descriptor for [AgentSessionDocument] (issue #251).
final class _AgentSessionDocumentDescriptor
    implements
        ZorphySingleKeyDescriptor<AgentSessionDocument>,
        ZorphyPatchWireDecodable<AgentSessionDocument>,
        ZorphyKeyMapDigestible<AgentSessionDocument>,
        ZorphySingleKeyDigestible<AgentSessionDocument> {
  const _AgentSessionDocumentDescriptor._();

  static final List<ZorphyDescriptorField<AgentSessionDocument, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'sessionId',
      (entity) => entity.sessionId,
      (entity, value) => entity.copyWith(sessionId: value as String),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'workingDirectory',
      (entity) => entity.workingDirectory,
      (entity, value) => entity.copyWith(workingDirectory: value as String),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'modelId',
      (entity) => entity.modelId,
      (entity, value) => entity.copyWith(modelId: value as String),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'providerId',
      (entity) => entity.providerId,
      (entity, value) => entity.copyWith(providerId: value as String),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'runPhase',
      (entity) => entity.runPhase,
      (entity, value) => entity.copyWith(runPhase: value as AgentRunPhase),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'activeLeafEntryId',
      (entity) => entity.activeLeafEntryId,
      (entity, value) => entity.copyWith(activeLeafEntryId: value as String?),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'turnCount',
      (entity) => entity.turnCount,
      (entity, value) => entity.copyWith(turnCount: value as int),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'inputTokens',
      (entity) => entity.inputTokens,
      (entity, value) => entity.copyWith(inputTokens: value as int),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'outputTokens',
      (entity) => entity.outputTokens,
      (entity, value) => entity.copyWith(outputTokens: value as int),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'cacheReadTokens',
      (entity) => entity.cacheReadTokens,
      (entity, value) => entity.copyWith(cacheReadTokens: value as int),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'contextTokens',
      (entity) => entity.contextTokens,
      (entity, value) => entity.copyWith(contextTokens: value as int?),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'totalCostUsd',
      (entity) => entity.totalCostUsd,
      (entity, value) => entity.copyWith(totalCostUsd: value as double),
    )),
    (ZorphyDescriptorField<AgentSessionDocument, Object?>(
      'supervisorCrashCount',
      (entity) => entity.supervisorCrashCount,
      (entity, value) => entity.copyWith(supervisorCrashCount: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentSessionDocument.sessionIdPointer,
    AgentSessionDocument.workingDirectoryPointer,
    AgentSessionDocument.modelIdPointer,
    AgentSessionDocument.providerIdPointer,
    AgentSessionDocument.runPhasePointer,
    AgentSessionDocument.activeLeafEntryIdPointer,
    AgentSessionDocument.turnCountPointer,
    AgentSessionDocument.inputTokensPointer,
    AgentSessionDocument.outputTokensPointer,
    AgentSessionDocument.cacheReadTokensPointer,
    AgentSessionDocument.contextTokensPointer,
    AgentSessionDocument.totalCostUsdPointer,
    AgentSessionDocument.supervisorCrashCountPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentSessionDocument.sessionIdPointer,
    AgentSessionDocument.workingDirectoryPointer,
    AgentSessionDocument.modelIdPointer,
    AgentSessionDocument.providerIdPointer,
    AgentSessionDocument.runPhasePointer,
    AgentSessionDocument.activeLeafEntryIdPointer,
    AgentSessionDocument.turnCountPointer,
    AgentSessionDocument.inputTokensPointer,
    AgentSessionDocument.outputTokensPointer,
    AgentSessionDocument.cacheReadTokensPointer,
    AgentSessionDocument.contextTokensPointer,
    AgentSessionDocument.totalCostUsdPointer,
    AgentSessionDocument.supervisorCrashCountPointer,
  ];

  String get typeName {
    return 'AgentSessionDocument';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<ZorphyDescriptorField<AgentSessionDocument, Object?>>
  get principalKeyFields {
    return [
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'sessionId',
        (entity) => entity.sessionId,
        (entity, value) => entity.copyWith(sessionId: value as String),
      ),
    ];
  }

  ZorphyDescriptorField<AgentSessionDocument, Object?> get principalKeyField {
    return principalKeyFields.single;
  }

  Map<String, Object?> encodeKey(AgentSessionDocument entity) {
    return <String, Object?>{'sessionId': entity.sessionId};
  }

  ZorphyBoundaryResult<void> validateKey(AgentSessionDocument entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'AgentSessionDocument',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(AgentSessionDocument entity) {
    return _keySegment('sessionId', entity.sessionId);
  }

  static String _keySegment(String field, Object? value) {
    final text = value == null ? '' : value.toString();
    final tag = value == null ? '~' : '=';
    return '${field.length}:$field^@$tag${text.length}:$text|';
  }

  String keyDigestOf(Object key) {
    if (key is! String) {
      throw ArgumentError.value(key, 'sessionId', 'expected String');
    }
    return _keySegment('sessionId', key);
  }

  Object? keyComponent(AgentSessionDocument entity, String field) {
    switch (field) {
      case 'sessionId':
        return entity.sessionId;
    }
    return null;
  }

  ZorphyBoundaryResult<String> decodeKey(Map<String, Object?> key) {
    final violations = <FieldViolation>[];
    final c0 = key['sessionId'];
    if (c0 is! String) {
      violations.add(
        FieldViolation(
          path: AgentSessionDocument.sessionIdPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'AgentSessionDocument',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk(c0 as String);
  }

  List<ZorphyDescriptorField<AgentSessionDocument, Object?>> get fields {
    return [
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'sessionId',
        (entity) => entity.sessionId,
        (entity, value) => entity.copyWith(sessionId: value as String),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'workingDirectory',
        (entity) => entity.workingDirectory,
        (entity, value) => entity.copyWith(workingDirectory: value as String),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'modelId',
        (entity) => entity.modelId,
        (entity, value) => entity.copyWith(modelId: value as String),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'providerId',
        (entity) => entity.providerId,
        (entity, value) => entity.copyWith(providerId: value as String),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'runPhase',
        (entity) => entity.runPhase,
        (entity, value) => entity.copyWith(runPhase: value as AgentRunPhase),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'activeLeafEntryId',
        (entity) => entity.activeLeafEntryId,
        (entity, value) => entity.copyWith(activeLeafEntryId: value as String?),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'turnCount',
        (entity) => entity.turnCount,
        (entity, value) => entity.copyWith(turnCount: value as int),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'inputTokens',
        (entity) => entity.inputTokens,
        (entity, value) => entity.copyWith(inputTokens: value as int),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'outputTokens',
        (entity) => entity.outputTokens,
        (entity, value) => entity.copyWith(outputTokens: value as int),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'cacheReadTokens',
        (entity) => entity.cacheReadTokens,
        (entity, value) => entity.copyWith(cacheReadTokens: value as int),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'contextTokens',
        (entity) => entity.contextTokens,
        (entity, value) => entity.copyWith(contextTokens: value as int?),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'totalCostUsd',
        (entity) => entity.totalCostUsd,
        (entity, value) => entity.copyWith(totalCostUsd: value as double),
      ),
      ZorphyDescriptorField<AgentSessionDocument, Object?>(
        'supervisorCrashCount',
        (entity) => entity.supervisorCrashCount,
        (entity, value) => entity.copyWith(supervisorCrashCount: value as int),
      ),
    ];
  }

  List<ZorphyIndex<AgentSessionDocument>> get indexes {
    return const <ZorphyIndex<AgentSessionDocument>>[];
  }

  ZorphyPatch<AgentSessionDocument> diff(
    AgentSessionDocument previous,
    AgentSessionDocument next,
  ) {
    return AgentSessionDocumentPatch.diff(previous, next);
  }

  AgentSessionDocument applyPatch(
    AgentSessionDocument entity,
    ZorphyPatch<AgentSessionDocument> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(AgentSessionDocument entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentSessionDocument> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentSessionDocument.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<AgentSessionDocument>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return AgentSessionDocumentPatch.fromWire(raw)
        .fold<ZorphyBoundaryResult<ZorphyPatch<AgentSessionDocument>>>(
          (value) => BoundaryOk<ZorphyPatch<AgentSessionDocument>>(value),
          (error) => BoundaryErr<ZorphyPatch<AgentSessionDocument>>(
            targetType: error.targetType,
            violations: error.violations,
          ),
        );
  }

  ZorphyBoundaryResult<String> keyDigestFromMap(Map<String, Object?> key) {
    final decoded = decodeKey(key);
    return decoded.fold<ZorphyBoundaryResult<String>>(
      (value) => BoundaryOk<String>(_keySegment('sessionId', value)),
      (error) => BoundaryErr<String>(
        targetType: error.targetType,
        violations: error.violations,
      ),
    );
  }

  Object principalKeyOf(AgentSessionDocument entity) {
    return entity.sessionId;
  }

  ZorphyDescriptorField<AgentSessionDocument, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  Set<String> conflictingPaths(
    ZorphyPatch<AgentSessionDocument> a,
    ZorphyPatch<AgentSessionDocument> b,
  ) {
    return a.conflictingPaths(b);
  }

  ZorphyPatch<AgentSessionDocument> composePatches(
    ZorphyPatch<AgentSessionDocument> base,
    ZorphyPatch<AgentSessionDocument> next,
  ) {
    return base.compose(next);
  }

  static ZorphyDescriptorField<AgentSessionDocument, Object?>?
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

extension AgentRunPhaseWhenE on AgentRunPhase {
  T when<T>({
    required T Function(AgentRunPhaseIdle) agentRunPhaseIdle,
    required T Function(AgentRunPhaseThinking) agentRunPhaseThinking,
    required T Function(AgentRunPhaseStreaming) agentRunPhaseStreaming,
    required T Function(AgentRunPhaseExecutingTool) agentRunPhaseExecutingTool,
    required T Function(AgentRunPhaseAwaitingApproval)
    agentRunPhaseAwaitingApproval,
    required T Function(AgentRunPhaseCompacting) agentRunPhaseCompacting,
    required T Function(AgentRunPhaseFailed) agentRunPhaseFailed,
  }) {
    return switch (this) {
      AgentRunPhaseIdle value => agentRunPhaseIdle(value),
      AgentRunPhaseThinking value => agentRunPhaseThinking(value),
      AgentRunPhaseStreaming value => agentRunPhaseStreaming(value),
      AgentRunPhaseExecutingTool value => agentRunPhaseExecutingTool(value),
      AgentRunPhaseAwaitingApproval value => agentRunPhaseAwaitingApproval(
        value,
      ),
      AgentRunPhaseCompacting value => agentRunPhaseCompacting(value),
      AgentRunPhaseFailed value => agentRunPhaseFailed(value),
    };
  }

  T maybeWhen<T>({
    T Function(AgentRunPhaseIdle)? agentRunPhaseIdle,
    T Function(AgentRunPhaseThinking)? agentRunPhaseThinking,
    T Function(AgentRunPhaseStreaming)? agentRunPhaseStreaming,
    T Function(AgentRunPhaseExecutingTool)? agentRunPhaseExecutingTool,
    T Function(AgentRunPhaseAwaitingApproval)? agentRunPhaseAwaitingApproval,
    T Function(AgentRunPhaseCompacting)? agentRunPhaseCompacting,
    T Function(AgentRunPhaseFailed)? agentRunPhaseFailed,
    required T Function() orElse,
  }) {
    final self = this;
    if (self is AgentRunPhaseIdle) {
      final callback = agentRunPhaseIdle;
      return callback == null ? orElse() : callback(self);
    }
    if (self is AgentRunPhaseThinking) {
      final callback = agentRunPhaseThinking;
      return callback == null ? orElse() : callback(self);
    }
    if (self is AgentRunPhaseStreaming) {
      final callback = agentRunPhaseStreaming;
      return callback == null ? orElse() : callback(self);
    }
    if (self is AgentRunPhaseExecutingTool) {
      final callback = agentRunPhaseExecutingTool;
      return callback == null ? orElse() : callback(self);
    }
    if (self is AgentRunPhaseAwaitingApproval) {
      final callback = agentRunPhaseAwaitingApproval;
      return callback == null ? orElse() : callback(self);
    }
    if (self is AgentRunPhaseCompacting) {
      final callback = agentRunPhaseCompacting;
      return callback == null ? orElse() : callback(self);
    }
    if (self is AgentRunPhaseFailed) {
      final callback = agentRunPhaseFailed;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}

extension AgentRunPhaseIdleMorphing on AgentRunPhaseIdle {
  AgentRunPhaseThinking changeToAgentRunPhaseThinking({
    required int turnIndex,
    required String streamingThought,
  }) {
    return AgentRunPhaseThinking.fromTrusted(
      turnIndex: turnIndex,
      streamingThought: streamingThought,
    );
  }

  AgentRunPhaseStreaming changeToAgentRunPhaseStreaming({
    required int turnIndex,
    required String streamingText,
  }) {
    return AgentRunPhaseStreaming.fromTrusted(
      turnIndex: turnIndex,
      streamingText: streamingText,
    );
  }

  AgentRunPhaseExecutingTool changeToAgentRunPhaseExecutingTool({
    required String toolCallId,
    required String toolName,
  }) {
    return AgentRunPhaseExecutingTool.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
    );
  }

  AgentRunPhaseAwaitingApproval changeToAgentRunPhaseAwaitingApproval({
    required String toolCallId,
    required String toolName,
    required Map<String, Object?> args,
  }) {
    return AgentRunPhaseAwaitingApproval.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
      args: args,
    );
  }

  AgentRunPhaseCompacting changeToAgentRunPhaseCompacting() {
    return AgentRunPhaseCompacting.fromTrusted();
  }

  AgentRunPhaseFailed changeToAgentRunPhaseFailed({
    required AgentRunFailure failure,
  }) {
    return AgentRunPhaseFailed.fromTrusted(failure: failure);
  }
}

extension AgentRunPhaseThinkingMorphing on AgentRunPhaseThinking {
  AgentRunPhaseIdle changeToAgentRunPhaseIdle() {
    return AgentRunPhaseIdle.fromTrusted();
  }

  AgentRunPhaseStreaming changeToAgentRunPhaseStreaming({
    required String streamingText,
  }) {
    return AgentRunPhaseStreaming.fromTrusted(
      turnIndex: turnIndex,
      streamingText: streamingText,
    );
  }

  AgentRunPhaseExecutingTool changeToAgentRunPhaseExecutingTool({
    required String toolCallId,
    required String toolName,
  }) {
    return AgentRunPhaseExecutingTool.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
    );
  }

  AgentRunPhaseAwaitingApproval changeToAgentRunPhaseAwaitingApproval({
    required String toolCallId,
    required String toolName,
    required Map<String, Object?> args,
  }) {
    return AgentRunPhaseAwaitingApproval.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
      args: args,
    );
  }

  AgentRunPhaseCompacting changeToAgentRunPhaseCompacting() {
    return AgentRunPhaseCompacting.fromTrusted();
  }

  AgentRunPhaseFailed changeToAgentRunPhaseFailed({
    required AgentRunFailure failure,
  }) {
    return AgentRunPhaseFailed.fromTrusted(failure: failure);
  }
}

extension AgentRunPhaseStreamingMorphing on AgentRunPhaseStreaming {
  AgentRunPhaseIdle changeToAgentRunPhaseIdle() {
    return AgentRunPhaseIdle.fromTrusted();
  }

  AgentRunPhaseThinking changeToAgentRunPhaseThinking({
    required String streamingThought,
  }) {
    return AgentRunPhaseThinking.fromTrusted(
      turnIndex: turnIndex,
      streamingThought: streamingThought,
    );
  }

  AgentRunPhaseExecutingTool changeToAgentRunPhaseExecutingTool({
    required String toolCallId,
    required String toolName,
  }) {
    return AgentRunPhaseExecutingTool.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
    );
  }

  AgentRunPhaseAwaitingApproval changeToAgentRunPhaseAwaitingApproval({
    required String toolCallId,
    required String toolName,
    required Map<String, Object?> args,
  }) {
    return AgentRunPhaseAwaitingApproval.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
      args: args,
    );
  }

  AgentRunPhaseCompacting changeToAgentRunPhaseCompacting() {
    return AgentRunPhaseCompacting.fromTrusted();
  }

  AgentRunPhaseFailed changeToAgentRunPhaseFailed({
    required AgentRunFailure failure,
  }) {
    return AgentRunPhaseFailed.fromTrusted(failure: failure);
  }
}

extension AgentRunPhaseExecutingToolMorphing on AgentRunPhaseExecutingTool {
  AgentRunPhaseIdle changeToAgentRunPhaseIdle() {
    return AgentRunPhaseIdle.fromTrusted();
  }

  AgentRunPhaseThinking changeToAgentRunPhaseThinking({
    required int turnIndex,
    required String streamingThought,
  }) {
    return AgentRunPhaseThinking.fromTrusted(
      turnIndex: turnIndex,
      streamingThought: streamingThought,
    );
  }

  AgentRunPhaseStreaming changeToAgentRunPhaseStreaming({
    required int turnIndex,
    required String streamingText,
  }) {
    return AgentRunPhaseStreaming.fromTrusted(
      turnIndex: turnIndex,
      streamingText: streamingText,
    );
  }

  AgentRunPhaseAwaitingApproval changeToAgentRunPhaseAwaitingApproval({
    required Map<String, Object?> args,
  }) {
    return AgentRunPhaseAwaitingApproval.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
      args: args,
    );
  }

  AgentRunPhaseCompacting changeToAgentRunPhaseCompacting() {
    return AgentRunPhaseCompacting.fromTrusted();
  }

  AgentRunPhaseFailed changeToAgentRunPhaseFailed({
    required AgentRunFailure failure,
  }) {
    return AgentRunPhaseFailed.fromTrusted(failure: failure);
  }
}

extension AgentRunPhaseAwaitingApprovalMorphing
    on AgentRunPhaseAwaitingApproval {
  AgentRunPhaseIdle changeToAgentRunPhaseIdle() {
    return AgentRunPhaseIdle.fromTrusted();
  }

  AgentRunPhaseThinking changeToAgentRunPhaseThinking({
    required int turnIndex,
    required String streamingThought,
  }) {
    return AgentRunPhaseThinking.fromTrusted(
      turnIndex: turnIndex,
      streamingThought: streamingThought,
    );
  }

  AgentRunPhaseStreaming changeToAgentRunPhaseStreaming({
    required int turnIndex,
    required String streamingText,
  }) {
    return AgentRunPhaseStreaming.fromTrusted(
      turnIndex: turnIndex,
      streamingText: streamingText,
    );
  }

  AgentRunPhaseExecutingTool changeToAgentRunPhaseExecutingTool() {
    return AgentRunPhaseExecutingTool.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
    );
  }

  AgentRunPhaseCompacting changeToAgentRunPhaseCompacting() {
    return AgentRunPhaseCompacting.fromTrusted();
  }

  AgentRunPhaseFailed changeToAgentRunPhaseFailed({
    required AgentRunFailure failure,
  }) {
    return AgentRunPhaseFailed.fromTrusted(failure: failure);
  }
}

extension AgentRunPhaseCompactingMorphing on AgentRunPhaseCompacting {
  AgentRunPhaseIdle changeToAgentRunPhaseIdle() {
    return AgentRunPhaseIdle.fromTrusted();
  }

  AgentRunPhaseThinking changeToAgentRunPhaseThinking({
    required int turnIndex,
    required String streamingThought,
  }) {
    return AgentRunPhaseThinking.fromTrusted(
      turnIndex: turnIndex,
      streamingThought: streamingThought,
    );
  }

  AgentRunPhaseStreaming changeToAgentRunPhaseStreaming({
    required int turnIndex,
    required String streamingText,
  }) {
    return AgentRunPhaseStreaming.fromTrusted(
      turnIndex: turnIndex,
      streamingText: streamingText,
    );
  }

  AgentRunPhaseExecutingTool changeToAgentRunPhaseExecutingTool({
    required String toolCallId,
    required String toolName,
  }) {
    return AgentRunPhaseExecutingTool.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
    );
  }

  AgentRunPhaseAwaitingApproval changeToAgentRunPhaseAwaitingApproval({
    required String toolCallId,
    required String toolName,
    required Map<String, Object?> args,
  }) {
    return AgentRunPhaseAwaitingApproval.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
      args: args,
    );
  }

  AgentRunPhaseFailed changeToAgentRunPhaseFailed({
    required AgentRunFailure failure,
  }) {
    return AgentRunPhaseFailed.fromTrusted(failure: failure);
  }
}

extension AgentRunPhaseFailedMorphing on AgentRunPhaseFailed {
  AgentRunPhaseIdle changeToAgentRunPhaseIdle() {
    return AgentRunPhaseIdle.fromTrusted();
  }

  AgentRunPhaseThinking changeToAgentRunPhaseThinking({
    required int turnIndex,
    required String streamingThought,
  }) {
    return AgentRunPhaseThinking.fromTrusted(
      turnIndex: turnIndex,
      streamingThought: streamingThought,
    );
  }

  AgentRunPhaseStreaming changeToAgentRunPhaseStreaming({
    required int turnIndex,
    required String streamingText,
  }) {
    return AgentRunPhaseStreaming.fromTrusted(
      turnIndex: turnIndex,
      streamingText: streamingText,
    );
  }

  AgentRunPhaseExecutingTool changeToAgentRunPhaseExecutingTool({
    required String toolCallId,
    required String toolName,
  }) {
    return AgentRunPhaseExecutingTool.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
    );
  }

  AgentRunPhaseAwaitingApproval changeToAgentRunPhaseAwaitingApproval({
    required String toolCallId,
    required String toolName,
    required Map<String, Object?> args,
  }) {
    return AgentRunPhaseAwaitingApproval.fromTrusted(
      toolCallId: toolCallId,
      toolName: toolName,
      args: args,
    );
  }

  AgentRunPhaseCompacting changeToAgentRunPhaseCompacting() {
    return AgentRunPhaseCompacting.fromTrusted();
  }
}

final class AgentRunPhaseWireCodecs {
  AgentRunPhaseWireCodecs._();

  static final ZorphyWireCodecTable<AgentRunPhase>
  table = ZorphyWireCodecTable<AgentRunPhase>(<
    ZorphyWireCodecEntry<AgentRunPhase>
  >[
    ZorphyWireCodecEntry<AgentRunPhase>(
      typeName: 'agent_run_phase_idle',
      matches: (Object? value) => value is AgentRunPhaseIdle,
      encode: (AgentRunPhase value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          AgentRunPhaseIdle.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              AgentRunPhaseIdle.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AgentRunPhase>(
      typeName: 'agent_run_phase_thinking',
      matches: (Object? value) => value is AgentRunPhaseThinking,
      encode: (AgentRunPhase value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          AgentRunPhaseThinking.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              AgentRunPhaseThinking.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AgentRunPhase>(
      typeName: 'agent_run_phase_streaming',
      matches: (Object? value) => value is AgentRunPhaseStreaming,
      encode: (AgentRunPhase value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          AgentRunPhaseStreaming.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              AgentRunPhaseStreaming.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AgentRunPhase>(
      typeName: 'agent_run_phase_executing_tool',
      matches: (Object? value) => value is AgentRunPhaseExecutingTool,
      encode: (AgentRunPhase value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          AgentRunPhaseExecutingTool.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              AgentRunPhaseExecutingTool.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AgentRunPhase>(
      typeName: 'agent_run_phase_awaiting_approval',
      matches: (Object? value) => value is AgentRunPhaseAwaitingApproval,
      encode: (AgentRunPhase value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          AgentRunPhaseAwaitingApproval.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              AgentRunPhaseAwaitingApproval.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AgentRunPhase>(
      typeName: 'agent_run_phase_compacting',
      matches: (Object? value) => value is AgentRunPhaseCompacting,
      encode: (AgentRunPhase value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          AgentRunPhaseCompacting.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              AgentRunPhaseCompacting.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AgentRunPhase>(
      typeName: 'agent_run_phase_failed',
      matches: (Object? value) => value is AgentRunPhaseFailed,
      encode: (AgentRunPhase value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          AgentRunPhaseFailed.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              AgentRunPhaseFailed.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
  ]);
}
