// dart format width=80
part of 'tool_execution_record.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

typedef ToolExecutionRecordKey = ({String sessionId, String toolCallId});

final class ToolExecutionRecord
    implements
        ZorphyEntityBase<ToolExecutionRecordKey>,
        ZorphyBoundedWireEncodable {
  ToolExecutionRecord.fromTrusted({
    required this.sessionId,
    required this.toolCallId,
    required this.toolName,
    required Map<String, Object?> arguments,
    this.output,
    required this.isError,
    required this.turnIndex,
  }) : arguments = Map<String, Object?>.unmodifiable(arguments);

  final String sessionId;

  final String toolCallId;

  final String toolName;

  final Map<String, Object?> arguments;

  final String? output;

  final bool isError;

  final int turnIndex;

  static const ToolExecutionRecordLenses lenses = ToolExecutionRecordLenses();

  static const ZorphyCompositeKeyDescriptor<
    ToolExecutionRecord,
    ToolExecutionRecordKey
  >
  descriptor = _ToolExecutionRecordDescriptor._();

  static const String sessionIdPointer = '/sessionId';

  static const String toolCallIdPointer = '/toolCallId';

  static const String toolNamePointer = '/toolName';

  static const String argumentsPointer = '/arguments';

  static const String outputPointer = '/output';

  static const String isErrorPointer = '/isError';

  static const String turnIndexPointer = '/turnIndex';

  ToolExecutionRecordCopyWith get copyWith =>
      _ToolExecutionRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ToolExecutionRecord &&
        this.sessionId == other.sessionId &&
        this.toolCallId == other.toolCallId &&
        this.toolName == other.toolName &&
        ZorphyCollections.equals(this.arguments, other.arguments) &&
        this.output == other.output &&
        this.isError == other.isError &&
        this.turnIndex == other.turnIndex;
  }

  @override
  int get hashCode => Object.hashAll([
    sessionId,
    toolCallId,
    toolName,
    ZorphyCollections.hash(arguments),
    output,
    isError,
    turnIndex,
  ]);

  @override
  String toString() =>
      'ToolExecutionRecord(sessionId: ${sessionId}, toolCallId: ${toolCallId}, toolName: ${toolName}, arguments: ${arguments}, output: ${output}, isError: ${isError}, turnIndex: ${turnIndex})';

  Map<String, Object?> get principalKey => <String, Object?>{
    'sessionId': sessionId,
    'toolCallId': toolCallId,
  };

  static ZorphyBoundaryResult<ToolExecutionRecord> fromWire(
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
      return BoundaryErr<ToolExecutionRecord>(
        targetType: 'ToolExecutionRecord',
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
          'toolCallId',
          'toolName',
          'arguments',
          'output',
          'isError',
          'turnIndex',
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
    final Object? raw_arguments = rawMap['arguments'];
    Map<String, Object?>? _arguments;
    final map_arguments = _boundaryObject(
      raw_arguments,
      argumentsPointer,
      violations,
    );
    if (map_arguments != null) {
      final decoded_arguments = <String, Object?>{};
      for (final entry in map_arguments.entries) {
        final path_arguments =
            argumentsPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
        if (map_arguments[entry.key] == null) {
          decoded_arguments[entry.key] = null;
        } else {
          final element_arguments = _boundaryAs<Object?>(
            map_arguments[entry.key],
            path_arguments,
            violations,
          );
          if (element_arguments != null) {
            decoded_arguments[entry.key] = element_arguments;
          }
        }
      }
      _arguments = decoded_arguments;
    }
    final Object? raw_output = rawMap['output'];
    String? _output;
    if (raw_output != null) {
      _output = _boundaryAs<String>(raw_output, outputPointer, violations);
    }
    final Object? raw_isError = rawMap['isError'];
    final bool? _isError = _boundaryAs<bool>(
      raw_isError,
      isErrorPointer,
      violations,
    );
    final Object? raw_turnIndex = rawMap['turnIndex'];
    final int? _turnIndex = _boundaryAs<int>(
      raw_turnIndex,
      turnIndexPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ToolExecutionRecord>(
        targetType: 'ToolExecutionRecord',
        violations: violations,
      );
    }
    return BoundaryOk<ToolExecutionRecord>(
      ToolExecutionRecord.fromTrusted(
        sessionId: _sessionId!,
        toolCallId: _toolCallId!,
        toolName: _toolName!,
        arguments: _arguments!,
        output: _output,
        isError: _isError!,
        turnIndex: _turnIndex!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ToolExecutionRecord',
      );
    }
    final map = <String, Object?>{};
    map['sessionId'] = this.sessionId;
    map['toolCallId'] = this.toolCallId;
    map['toolName'] = this.toolName;
    map['arguments'] = this.arguments;
    final _output = this.output;
    if (_output != null) {
      map['output'] = _output;
    }
    map['isError'] = this.isError;
    map['turnIndex'] = this.turnIndex;
    return map;
  }

  static ZorphyBoundaryResult<ToolExecutionRecord> fromJson(
    Map<String, dynamic> json,
  ) {
    return ToolExecutionRecord.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ToolExecutionRecord].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ToolExecutionRecord, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      sessionIdPointer => ZorphyLens<ToolExecutionRecord, Object?>(
        path: sessionIdPointer,
        get: (root) => root.sessionId,
        set: (root, value) => root.copyWith(sessionId: value as String),
      ),
      toolCallIdPointer => ZorphyLens<ToolExecutionRecord, Object?>(
        path: toolCallIdPointer,
        get: (root) => root.toolCallId,
        set: (root, value) => root.copyWith(toolCallId: value as String),
      ),
      toolNamePointer => ZorphyLens<ToolExecutionRecord, Object?>(
        path: toolNamePointer,
        get: (root) => root.toolName,
        set: (root, value) => root.copyWith(toolName: value as String),
      ),
      argumentsPointer => ZorphyLens<ToolExecutionRecord, Object?>(
        path: argumentsPointer,
        get: (root) => root.arguments,
        set: (root, value) =>
            root.copyWith(arguments: value as Map<String, Object?>),
      ),
      outputPointer => ZorphyLens<ToolExecutionRecord, Object?>(
        path: outputPointer,
        get: (root) => root.output,
        set: (root, value) => root.copyWith(output: value as String?),
      ),
      isErrorPointer => ZorphyLens<ToolExecutionRecord, Object?>(
        path: isErrorPointer,
        get: (root) => root.isError,
        set: (root, value) => root.copyWith(isError: value as bool),
      ),
      turnIndexPointer => ZorphyLens<ToolExecutionRecord, Object?>(
        path: turnIndexPointer,
        get: (root) => root.turnIndex,
        set: (root, value) => root.copyWith(turnIndex: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class ToolExecutionRecordCopyWith {
  ToolExecutionRecord call({
    String? sessionId,
    String? toolCallId,
    String? toolName,
    Map<String, Object?>? arguments,
    Object? output = _sentinel,
    bool? isError,
    int? turnIndex,
  });
}

final class _ToolExecutionRecordCopyWith
    implements ToolExecutionRecordCopyWith {
  const _ToolExecutionRecordCopyWith(this._value);

  final ToolExecutionRecord _value;

  @override
  ToolExecutionRecord call({
    Object? sessionId,
    Object? toolCallId,
    Object? toolName,
    Object? arguments,
    Object? output = _sentinel,
    Object? isError,
    Object? turnIndex,
  }) {
    _value;
    return ToolExecutionRecord.fromTrusted(
      sessionId: sessionId == null ? _value.sessionId : sessionId as String,
      toolCallId: toolCallId == null ? _value.toolCallId : toolCallId as String,
      toolName: toolName == null ? _value.toolName : toolName as String,
      arguments: arguments == null
          ? _value.arguments
          : arguments as Map<String, Object?>,
      output: _zorphyCopyWithIdentical(output, _sentinel)
          ? _value.output
          : output as String?,
      isError: isError == null ? _value.isError : isError as bool,
      turnIndex: turnIndex == null ? _value.turnIndex : turnIndex as int,
    );
  }
}

final class ToolExecutionRecordPatch
    implements ZorphyPatch<ToolExecutionRecord> {
  ToolExecutionRecordPatch({
    PatchValue<String> sessionId = const PatchValue.unchanged(),
    PatchValue<String> toolCallId = const PatchValue.unchanged(),
    PatchValue<String> toolName = const PatchValue.unchanged(),
    PatchValue<Map<String, Object?>> arguments = const PatchValue.unchanged(),
    PatchValue<String?> output = const PatchValue.unchanged(),
    PatchValue<bool> isError = const PatchValue.unchanged(),
    PatchValue<int> turnIndex = const PatchValue.unchanged(),
  }) : sessionId = sessionId,
       toolCallId = toolCallId,
       toolName = toolName,
       arguments = arguments,
       output = output,
       isError = isError,
       turnIndex = turnIndex;

  final PatchValue<String> sessionId;

  final PatchValue<String> toolCallId;

  final PatchValue<String> toolName;

  final PatchValue<Map<String, Object?>> arguments;

  final PatchValue<String?> output;

  final PatchValue<bool> isError;

  final PatchValue<int> turnIndex;

  ToolExecutionRecordPatch withSessionId(String value) {
    return ToolExecutionRecordPatch(
      sessionId: PatchValue.set(value),
      toolCallId: this.toolCallId,
      toolName: this.toolName,
      arguments: this.arguments,
      output: this.output,
      isError: this.isError,
      turnIndex: this.turnIndex,
    );
  }

  ToolExecutionRecordPatch withToolCallId(String value) {
    return ToolExecutionRecordPatch(
      sessionId: this.sessionId,
      toolCallId: PatchValue.set(value),
      toolName: this.toolName,
      arguments: this.arguments,
      output: this.output,
      isError: this.isError,
      turnIndex: this.turnIndex,
    );
  }

  ToolExecutionRecordPatch withToolName(String value) {
    return ToolExecutionRecordPatch(
      sessionId: this.sessionId,
      toolCallId: this.toolCallId,
      toolName: PatchValue.set(value),
      arguments: this.arguments,
      output: this.output,
      isError: this.isError,
      turnIndex: this.turnIndex,
    );
  }

  ToolExecutionRecordPatch withArguments(Map<String, Object?> value) {
    return ToolExecutionRecordPatch(
      sessionId: this.sessionId,
      toolCallId: this.toolCallId,
      toolName: this.toolName,
      arguments: PatchValue.set(value),
      output: this.output,
      isError: this.isError,
      turnIndex: this.turnIndex,
    );
  }

  ToolExecutionRecordPatch withOutput(String? value) {
    return ToolExecutionRecordPatch(
      sessionId: this.sessionId,
      toolCallId: this.toolCallId,
      toolName: this.toolName,
      arguments: this.arguments,
      output: PatchValue.set(value),
      isError: this.isError,
      turnIndex: this.turnIndex,
    );
  }

  ToolExecutionRecordPatch withIsError(bool value) {
    return ToolExecutionRecordPatch(
      sessionId: this.sessionId,
      toolCallId: this.toolCallId,
      toolName: this.toolName,
      arguments: this.arguments,
      output: this.output,
      isError: PatchValue.set(value),
      turnIndex: this.turnIndex,
    );
  }

  ToolExecutionRecordPatch withTurnIndex(int value) {
    return ToolExecutionRecordPatch(
      sessionId: this.sessionId,
      toolCallId: this.toolCallId,
      toolName: this.toolName,
      arguments: this.arguments,
      output: this.output,
      isError: this.isError,
      turnIndex: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return sessionId.isUnchanged &&
        toolCallId.isUnchanged &&
        toolName.isUnchanged &&
        arguments.isUnchanged &&
        output.isUnchanged &&
        isError.isUnchanged &&
        turnIndex.isUnchanged;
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
            ? ToolExecutionRecord.sessionIdPointer
            : '${ToolExecutionRecord.sessionIdPointer}$pointer',
      );
    }
    for (final pointer in this.toolCallId.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ToolExecutionRecord.toolCallIdPointer
            : '${ToolExecutionRecord.toolCallIdPointer}$pointer',
      );
    }
    for (final pointer in this.toolName.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ToolExecutionRecord.toolNamePointer
            : '${ToolExecutionRecord.toolNamePointer}$pointer',
      );
    }
    for (final pointer in this.arguments.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ToolExecutionRecord.argumentsPointer
            : '${ToolExecutionRecord.argumentsPointer}$pointer',
      );
    }
    for (final pointer in this.output.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ToolExecutionRecord.outputPointer
            : '${ToolExecutionRecord.outputPointer}$pointer',
      );
    }
    for (final pointer in this.isError.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ToolExecutionRecord.isErrorPointer
            : '${ToolExecutionRecord.isErrorPointer}$pointer',
      );
    }
    for (final pointer in this.turnIndex.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ToolExecutionRecord.turnIndexPointer
            : '${ToolExecutionRecord.turnIndexPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  ToolExecutionRecord apply(covariant ToolExecutionRecord target) {
    if (isEmpty) return target;
    return target.copyWith(
      sessionId: this.sessionId.isUnchanged
          ? target.sessionId
          : this.sessionId.valueOrNull,
      toolCallId: this.toolCallId.isUnchanged
          ? target.toolCallId
          : this.toolCallId.valueOrNull,
      toolName: this.toolName.isUnchanged
          ? target.toolName
          : this.toolName.valueOrNull,
      arguments: this.arguments.isUnchanged
          ? target.arguments
          : this.arguments.isDelta
          ? this.arguments.deltaOrNull!.apply(target.arguments)
          : this.arguments.valueOrNull,
      output: this.output.isUnchanged ? target.output : this.output.valueOrNull,
      isError: this.isError.isUnchanged
          ? target.isError
          : this.isError.valueOrNull,
      turnIndex: this.turnIndex.isUnchanged
          ? target.turnIndex
          : this.turnIndex.valueOrNull,
    );
  }

  @override
  ToolExecutionRecordPatch compose(ZorphyPatch<ToolExecutionRecord> next) {
    if (next.isEmpty) return this;
    if (next is! ToolExecutionRecordPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'ToolExecutionRecordPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return ToolExecutionRecordPatch(
      sessionId: next.sessionId.isUnchanged ? this.sessionId : next.sessionId,
      toolCallId: next.toolCallId.isUnchanged
          ? this.toolCallId
          : next.toolCallId,
      toolName: next.toolName.isUnchanged ? this.toolName : next.toolName,
      arguments: next.arguments.isUnchanged
          ? this.arguments
          : next.arguments.isSet
          ? next.arguments
          : this.arguments.isUnchanged
          ? next.arguments
          : this.arguments.isDelta
          ? PatchValue.delta(
              this.arguments.deltaOrNull!.compose(next.arguments.deltaOrNull!),
            )
          : PatchValue.set(
              next.arguments.deltaOrNull!.apply(this.arguments.valueOrNull!),
            ),
      output: next.output.isUnchanged ? this.output : next.output,
      isError: next.isError.isUnchanged ? this.isError : next.isError,
      turnIndex: next.turnIndex.isUnchanged ? this.turnIndex : next.turnIndex,
    );
  }

  @override
  ToolExecutionRecordPatch invert(ToolExecutionRecord before) {
    return ToolExecutionRecordPatch(
      sessionId: this.sessionId.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.sessionId),
      toolCallId: this.toolCallId.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.toolCallId),
      toolName: this.toolName.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.toolName),
      arguments: this.arguments.isUnchanged
          ? const PatchValue.unchanged()
          : this.arguments.isDelta
          ? PatchValue.delta(
              this.arguments.deltaOrNull!.invert(before.arguments),
            )
          : PatchValue.set(before.arguments),
      output: this.output.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.output),
      isError: this.isError.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.isError),
      turnIndex: this.turnIndex.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.turnIndex),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.sessionId.isSet) wire['sessionId'] = this.sessionId.valueOrNull;
    if (this.toolCallId.isSet) wire['toolCallId'] = this.toolCallId.valueOrNull;
    if (this.toolName.isSet) wire['toolName'] = this.toolName.valueOrNull;
    if (this.arguments.isSet)
      wire['arguments'] = this.arguments.valueOrNull?.map(
        (key, value) => MapEntry(key, value),
      );
    if (this.arguments.isDelta)
      wire['arguments'] =
          (this.arguments.deltaOrNull! as MapPatchDelta<String, Object?>)
              .mapEntries(key: (key) => key, value: (value) => value)
              .toWireSteps();
    if (this.output.isSet) wire['output'] = this.output.valueOrNull;
    if (this.isError.isSet) wire['isError'] = this.isError.valueOrNull;
    if (this.turnIndex.isSet) wire['turnIndex'] = this.turnIndex.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'ToolExecutionRecord',
      'patchKind': 'ToolExecutionRecord',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static ToolExecutionRecordPatch diff(
    ToolExecutionRecord previous,
    ToolExecutionRecord next,
  ) {
    if (identical(previous, next)) return ToolExecutionRecordPatch();
    final patch_sessionId = previous.sessionId != next.sessionId
        ? PatchValue<String>.set(next.sessionId)
        : const PatchValue<String>.unchanged();
    final patch_toolCallId = previous.toolCallId != next.toolCallId
        ? PatchValue<String>.set(next.toolCallId)
        : const PatchValue<String>.unchanged();
    final patch_toolName = previous.toolName != next.toolName
        ? PatchValue<String>.set(next.toolName)
        : const PatchValue<String>.unchanged();
    final patch_arguments =
        !zorphyCollectionEquals(previous.arguments, next.arguments)
        ? PatchValue<Map<String, Object?>>.delta(
            MapPatchDelta.diff(previous.arguments, next.arguments),
          )
        : const PatchValue<Map<String, Object?>>.unchanged();
    final patch_output = previous.output != next.output
        ? PatchValue<String?>.set(next.output)
        : const PatchValue<String?>.unchanged();
    final patch_isError = previous.isError != next.isError
        ? PatchValue<bool>.set(next.isError)
        : const PatchValue<bool>.unchanged();
    final patch_turnIndex = previous.turnIndex != next.turnIndex
        ? PatchValue<int>.set(next.turnIndex)
        : const PatchValue<int>.unchanged();
    return ToolExecutionRecordPatch(
      sessionId: patch_sessionId,
      toolCallId: patch_toolCallId,
      toolName: patch_toolName,
      arguments: patch_arguments,
      output: patch_output,
      isError: patch_isError,
      turnIndex: patch_turnIndex,
    );
  }

  static ZorphyBoundaryResult<ToolExecutionRecordPatch> fromWire(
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
    PatchValue<String>? toolCallIdValue;
    if (ops != null && ops.containsKey('toolCallId')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['toolCallId'],
        '$prefix/toolCallId',
        violations,
      );
      toolCallIdValue = (() {
        final toolCallIdDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/toolCallId',
          violations,
        );
        return toolCallIdDecoded == null
            ? null
            : PatchValue<String>.set(toolCallIdDecoded);
      })();
    }
    PatchValue<String>? toolNameValue;
    if (ops != null && ops.containsKey('toolName')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['toolName'],
        '$prefix/toolName',
        violations,
      );
      toolNameValue = (() {
        final toolNameDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/toolName',
          violations,
        );
        return toolNameDecoded == null
            ? null
            : PatchValue<String>.set(toolNameDecoded);
      })();
    }
    PatchValue<Map<String, Object?>>? argumentsValue;
    if (ops != null && ops.containsKey('arguments')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['arguments'],
        '$prefix/arguments',
        violations,
      );
      argumentsValue = (() {
        if (rawValue is Map) {
          final decoded = ZorphyPatchWire.mapValue<String, Object?>(
            rawValue,
            '$prefix/arguments',
            violations,
            decodeKey: (key, keyPath, violations) =>
                ZorphyPatchWire.as<String>(key, keyPath, violations),
            decodeValue: (entry, entryPath, violations) => (entry == null
                ? null
                : ZorphyPatchWire.as<Object>(entry, entryPath, violations)),
          );
          return decoded == null
              ? null
              : PatchValue<Map<String, Object?>>.set(decoded);
        }
        if (rawValue is List) {
          final decoded = ZorphyPatchWire.mapDelta<String, Object?>(
            rawValue,
            '$prefix/arguments',
            violations,
            decodeKey: (key, keyPath, violations) =>
                ZorphyPatchWire.as<String>(key, keyPath, violations),
            decodeValue: (entry, entryPath, violations) => (entry == null
                ? null
                : ZorphyPatchWire.as<Object>(entry, entryPath, violations)),
          );
          return decoded == null
              ? null
              : PatchValue<Map<String, Object?>>.delta(decoded);
        }
        violations.add(
          FieldViolation(
            path: '$prefix/arguments',
            expected: 'Map<Object?, Object?> or a map delta',
            actual: ZorphyPatchWire.describe(rawValue),
          ),
        );
        return null;
      })();
    }
    PatchValue<String?>? outputValue;
    if (ops != null && ops.containsKey('output')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['output'],
        '$prefix/output',
        violations,
      );
      outputValue = (() {
        if (rawValue == null) return PatchValue<String?>.set(null);
        final outputDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/output',
          violations,
        );
        return outputDecoded == null
            ? null
            : PatchValue<String?>.set(outputDecoded);
      })();
    }
    PatchValue<bool>? isErrorValue;
    if (ops != null && ops.containsKey('isError')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['isError'],
        '$prefix/isError',
        violations,
      );
      isErrorValue = (() {
        final isErrorDecoded = ZorphyPatchWire.as<bool>(
          rawValue,
          '$prefix/isError',
          violations,
        );
        return isErrorDecoded == null
            ? null
            : PatchValue<bool>.set(isErrorDecoded);
      })();
    }
    PatchValue<int>? turnIndexValue;
    if (ops != null && ops.containsKey('turnIndex')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['turnIndex'],
        '$prefix/turnIndex',
        violations,
      );
      turnIndexValue = (() {
        final turnIndexDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/turnIndex',
          violations,
        );
        return turnIndexDecoded == null
            ? null
            : PatchValue<int>.set(turnIndexDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ToolExecutionRecordPatch>(
        targetType: 'ToolExecutionRecordPatch',
        violations: violations,
      );
    }
    return BoundaryOk<ToolExecutionRecordPatch>(
      ToolExecutionRecordPatch(
        sessionId: sessionIdValue ?? const PatchValue<String>.unchanged(),
        toolCallId: toolCallIdValue ?? const PatchValue<String>.unchanged(),
        toolName: toolNameValue ?? const PatchValue<String>.unchanged(),
        arguments:
            argumentsValue ??
            const PatchValue<Map<String, Object?>>.unchanged(),
        output: outputValue ?? const PatchValue<String?>.unchanged(),
        isError: isErrorValue ?? const PatchValue<bool>.unchanged(),
        turnIndex: turnIndexValue ?? const PatchValue<int>.unchanged(),
      ),
    );
  }
}

class ToolExecutionRecordMockData {
  ToolExecutionRecordMockData._();

  static ToolExecutionRecord single({
    int seed = 0,
    int depth = 0,
    ToolExecutionRecordKey? key,
  }) {
    return ToolExecutionRecord.fromTrusted(
      sessionId: key != null ? key.sessionId : 'sessionid-${seed}',
      toolCallId: key != null ? key.toolCallId : 'toolcallid-${seed}',
      toolName: 'toolname-${seed}',
      arguments: {},
      output: 'output-${seed}',
      isError: seed.isEven,
      turnIndex: seed % 97 + 781,
    );
  }

  static ToolExecutionRecord? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ToolExecutionRecord> list({int count = 10}) {
    return List<ToolExecutionRecord>.generate(
      count,
      (index) => single(seed: index),
    );
  }

  static ToolExecutionRecordPatch samplePatch() {
    var patch = ToolExecutionRecordPatch();
    patch = patch.withSessionId('sessionid-${0}');
    patch = patch.withToolCallId('toolcallid-${0}');
    patch = patch.withToolName('toolname-${0}');
    patch = patch.withArguments({});
    patch = patch.withOutput('output-${0}');
    patch = patch.withIsError(0.isEven);
    patch = patch.withTurnIndex(0 % 97 + 781);
    return patch;
  }
}

class ToolExecutionRecordWireFixtures {
  ToolExecutionRecordWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ToolExecutionRecordMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('sessionId'));
    maps.add(Map<String, Object?>.of(base)..['sessionId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('toolCallId'));
    maps.add(Map<String, Object?>.of(base)..['toolCallId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('toolName'));
    maps.add(Map<String, Object?>.of(base)..['toolName'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('arguments'));
    maps.add(Map<String, Object?>.of(base)..['arguments'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..['output'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('isError'));
    maps.add(Map<String, Object?>.of(base)..['isError'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..remove('turnIndex'));
    maps.add(Map<String, Object?>.of(base)..['turnIndex'] = 'not-an-int');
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

/// Typed lenses over [ToolExecutionRecord] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ToolExecutionRecord.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ToolExecutionRecordLenses {
  const ToolExecutionRecordLenses();

  ZorphyLens<ToolExecutionRecord, String> get sessionId =>
      const ZorphyLens<ToolExecutionRecord, String>(
        path: ToolExecutionRecord.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static String _getSessionId(ToolExecutionRecord root) => root.sessionId;

  static ToolExecutionRecord _setSessionId(
    ToolExecutionRecord root,
    String value,
  ) => root.copyWith(sessionId: value);

  ZorphyLens<ToolExecutionRecord, String> get toolCallId =>
      const ZorphyLens<ToolExecutionRecord, String>(
        path: ToolExecutionRecord.toolCallIdPointer,
        get: _getToolCallId,
        set: _setToolCallId,
      );

  static String _getToolCallId(ToolExecutionRecord root) => root.toolCallId;

  static ToolExecutionRecord _setToolCallId(
    ToolExecutionRecord root,
    String value,
  ) => root.copyWith(toolCallId: value);

  ZorphyLens<ToolExecutionRecord, String> get toolName =>
      const ZorphyLens<ToolExecutionRecord, String>(
        path: ToolExecutionRecord.toolNamePointer,
        get: _getToolName,
        set: _setToolName,
      );

  static String _getToolName(ToolExecutionRecord root) => root.toolName;

  static ToolExecutionRecord _setToolName(
    ToolExecutionRecord root,
    String value,
  ) => root.copyWith(toolName: value);

  ZorphyLens<ToolExecutionRecord, Map<String, Object?>> get arguments =>
      const ZorphyLens<ToolExecutionRecord, Map<String, Object?>>(
        path: ToolExecutionRecord.argumentsPointer,
        get: _getArguments,
        set: _setArguments,
      );

  static Map<String, Object?> _getArguments(ToolExecutionRecord root) =>
      root.arguments;

  static ToolExecutionRecord _setArguments(
    ToolExecutionRecord root,
    Map<String, Object?> value,
  ) => root.copyWith(arguments: value);

  ZorphyLens<ToolExecutionRecord, String?> get output =>
      const ZorphyLens<ToolExecutionRecord, String?>(
        path: ToolExecutionRecord.outputPointer,
        get: _getOutput,
        set: _setOutput,
      );

  static String? _getOutput(ToolExecutionRecord root) => root.output;

  static ToolExecutionRecord _setOutput(
    ToolExecutionRecord root,
    String? value,
  ) => root.copyWith(output: value);

  ZorphyLens<ToolExecutionRecord, bool> get isError =>
      const ZorphyLens<ToolExecutionRecord, bool>(
        path: ToolExecutionRecord.isErrorPointer,
        get: _getIsError,
        set: _setIsError,
      );

  static bool _getIsError(ToolExecutionRecord root) => root.isError;

  static ToolExecutionRecord _setIsError(
    ToolExecutionRecord root,
    bool value,
  ) => root.copyWith(isError: value);

  ZorphyLens<ToolExecutionRecord, int> get turnIndex =>
      const ZorphyLens<ToolExecutionRecord, int>(
        path: ToolExecutionRecord.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static int _getTurnIndex(ToolExecutionRecord root) => root.turnIndex;

  static ToolExecutionRecord _setTurnIndex(
    ToolExecutionRecord root,
    int value,
  ) => root.copyWith(turnIndex: value);
}

/// Typed field descriptors over [ToolExecutionRecord] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ToolExecutionRecordFields.all`.
abstract final class ToolExecutionRecordFields {
  static const ZorphyField<ToolExecutionRecord, String> sessionId =
      ZorphyField<ToolExecutionRecord, String>(
        name: 'sessionId',
        jsonKey: 'sessionId',
        pointer: ToolExecutionRecord.sessionIdPointer,
        get: _getSessionId,
        set: _setSessionId,
      );

  static const ZorphyField<ToolExecutionRecord, String> toolCallId =
      ZorphyField<ToolExecutionRecord, String>(
        name: 'toolCallId',
        jsonKey: 'toolCallId',
        pointer: ToolExecutionRecord.toolCallIdPointer,
        get: _getToolCallId,
        set: _setToolCallId,
      );

  static const ZorphyField<ToolExecutionRecord, String> toolName =
      ZorphyField<ToolExecutionRecord, String>(
        name: 'toolName',
        jsonKey: 'toolName',
        pointer: ToolExecutionRecord.toolNamePointer,
        get: _getToolName,
        set: _setToolName,
      );

  static const ZorphyField<ToolExecutionRecord, Map<String, Object?>>
  arguments = ZorphyField<ToolExecutionRecord, Map<String, Object?>>(
    name: 'arguments',
    jsonKey: 'arguments',
    pointer: ToolExecutionRecord.argumentsPointer,
    get: _getArguments,
    set: _setArguments,
  );

  static const ZorphyField<ToolExecutionRecord, String?> output =
      ZorphyField<ToolExecutionRecord, String?>(
        name: 'output',
        jsonKey: 'output',
        pointer: ToolExecutionRecord.outputPointer,
        get: _getOutput,
        set: _setOutput,
      );

  static const ZorphyField<ToolExecutionRecord, bool> isError =
      ZorphyField<ToolExecutionRecord, bool>(
        name: 'isError',
        jsonKey: 'isError',
        pointer: ToolExecutionRecord.isErrorPointer,
        get: _getIsError,
        set: _setIsError,
      );

  static const ZorphyField<ToolExecutionRecord, int> turnIndex =
      ZorphyField<ToolExecutionRecord, int>(
        name: 'turnIndex',
        jsonKey: 'turnIndex',
        pointer: ToolExecutionRecord.turnIndexPointer,
        get: _getTurnIndex,
        set: _setTurnIndex,
      );

  static final List<ZorphyField<ToolExecutionRecord, Object?>> all =
      List.unmodifiable([
        sessionId.asObject,
        toolCallId.asObject,
        toolName.asObject,
        arguments.asObject,
        output.asObject,
        isError.asObject,
        turnIndex.asObject,
      ]);

  static const ToolExecutionRecordKeyField key = ToolExecutionRecordKeyField();

  static String _getSessionId(ToolExecutionRecord root) => root.sessionId;

  static ToolExecutionRecord _setSessionId(
    ToolExecutionRecord root,
    String value,
  ) => root.copyWith(sessionId: value);

  static String _getToolCallId(ToolExecutionRecord root) => root.toolCallId;

  static ToolExecutionRecord _setToolCallId(
    ToolExecutionRecord root,
    String value,
  ) => root.copyWith(toolCallId: value);

  static String _getToolName(ToolExecutionRecord root) => root.toolName;

  static ToolExecutionRecord _setToolName(
    ToolExecutionRecord root,
    String value,
  ) => root.copyWith(toolName: value);

  static Map<String, Object?> _getArguments(ToolExecutionRecord root) =>
      root.arguments;

  static ToolExecutionRecord _setArguments(
    ToolExecutionRecord root,
    Map<String, Object?> value,
  ) => root.copyWith(arguments: value);

  static String? _getOutput(ToolExecutionRecord root) => root.output;

  static ToolExecutionRecord _setOutput(
    ToolExecutionRecord root,
    String? value,
  ) => root.copyWith(output: value);

  static bool _getIsError(ToolExecutionRecord root) => root.isError;

  static ToolExecutionRecord _setIsError(
    ToolExecutionRecord root,
    bool value,
  ) => root.copyWith(isError: value);

  static int _getTurnIndex(ToolExecutionRecord root) => root.turnIndex;

  static ToolExecutionRecord _setTurnIndex(
    ToolExecutionRecord root,
    int value,
  ) => root.copyWith(turnIndex: value);
}

/// The composite principal-key field of [ToolExecutionRecord]
/// (zorphy#997).
final class ToolExecutionRecordKeyField {
  const ToolExecutionRecordKeyField();

  ZorphyFilter<ToolExecutionRecord> equals({
    required String sessionId,
    required String toolCallId,
  }) {
    return ZorphyAnd<ToolExecutionRecord>(<ZorphyFilter<ToolExecutionRecord>>[
      ToolExecutionRecordFields.sessionId.equals(sessionId),
      ToolExecutionRecordFields.toolCallId.equals(toolCallId),
    ]);
  }

  ZorphyFilter<ToolExecutionRecord> isIn(
    Iterable<ToolExecutionRecordKey> keys,
  ) {
    return ZorphyOr<ToolExecutionRecord>([
      for (final key in keys)
        equals(sessionId: key.sessionId, toolCallId: key.toolCallId),
    ]);
  }

  ZorphyKeySort<ToolExecutionRecord> asc({bool nullsFirst = false}) {
    return ZorphyKeySort<ToolExecutionRecord>(
      components: [
        ToolExecutionRecordFields.sessionId.asObject,
        ToolExecutionRecordFields.toolCallId.asObject,
      ],
      nullsFirst: nullsFirst,
    );
  }

  ZorphyKeySort<ToolExecutionRecord> desc({bool nullsFirst = false}) {
    return ZorphyKeySort<ToolExecutionRecord>(
      components: [
        ToolExecutionRecordFields.sessionId.asObject,
        ToolExecutionRecordFields.toolCallId.asObject,
      ],
      descending: true,
      nullsFirst: nullsFirst,
    );
  }
}

/// The reflection-free descriptor for [ToolExecutionRecord] (issue #251).
final class _ToolExecutionRecordDescriptor
    implements
        ZorphyCompositeKeyDescriptor<
          ToolExecutionRecord,
          ToolExecutionRecordKey
        >,
        ZorphyPatchWireDecodable<ToolExecutionRecord>,
        ZorphyKeyMapDigestible<ToolExecutionRecord>,
        ZorphyCompositeKeyDigestible<
          ToolExecutionRecord,
          ToolExecutionRecordKey
        > {
  const _ToolExecutionRecordDescriptor._();

  static final List<ZorphyDescriptorField<ToolExecutionRecord, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ToolExecutionRecord, Object?>(
      'sessionId',
      (entity) => entity.sessionId,
      (entity, value) => entity.copyWith(sessionId: value as String),
    )),
    (ZorphyDescriptorField<ToolExecutionRecord, Object?>(
      'toolCallId',
      (entity) => entity.toolCallId,
      (entity, value) => entity.copyWith(toolCallId: value as String),
    )),
    (ZorphyDescriptorField<ToolExecutionRecord, Object?>(
      'toolName',
      (entity) => entity.toolName,
      (entity, value) => entity.copyWith(toolName: value as String),
    )),
    (ZorphyDescriptorField<ToolExecutionRecord, Object?>(
      'arguments',
      (entity) => entity.arguments,
      (entity, value) =>
          entity.copyWith(arguments: value as Map<String, Object?>),
    )),
    (ZorphyDescriptorField<ToolExecutionRecord, Object?>(
      'output',
      (entity) => entity.output,
      (entity, value) => entity.copyWith(output: value as String?),
    )),
    (ZorphyDescriptorField<ToolExecutionRecord, Object?>(
      'isError',
      (entity) => entity.isError,
      (entity, value) => entity.copyWith(isError: value as bool),
    )),
    (ZorphyDescriptorField<ToolExecutionRecord, Object?>(
      'turnIndex',
      (entity) => entity.turnIndex,
      (entity, value) => entity.copyWith(turnIndex: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ToolExecutionRecord.sessionIdPointer,
    ToolExecutionRecord.toolCallIdPointer,
    ToolExecutionRecord.toolNamePointer,
    ToolExecutionRecord.argumentsPointer,
    ToolExecutionRecord.outputPointer,
    ToolExecutionRecord.isErrorPointer,
    ToolExecutionRecord.turnIndexPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ToolExecutionRecord.sessionIdPointer,
    ToolExecutionRecord.toolCallIdPointer,
    ToolExecutionRecord.toolNamePointer,
    ToolExecutionRecord.argumentsPointer,
    ToolExecutionRecord.outputPointer,
    ToolExecutionRecord.isErrorPointer,
    ToolExecutionRecord.turnIndexPointer,
  ];

  String get typeName {
    return 'ToolExecutionRecord';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<ZorphyDescriptorField<ToolExecutionRecord, Object?>>
  get principalKeyFields {
    return [
      ZorphyDescriptorField<ToolExecutionRecord, Object?>(
        'sessionId',
        (entity) => entity.sessionId,
        (entity, value) => entity.copyWith(sessionId: value as String),
      ),
      ZorphyDescriptorField<ToolExecutionRecord, Object?>(
        'toolCallId',
        (entity) => entity.toolCallId,
        (entity, value) => entity.copyWith(toolCallId: value as String),
      ),
    ];
  }

  Map<String, Object?> encodeKey(ToolExecutionRecord entity) {
    return <String, Object?>{
      'sessionId': entity.sessionId,
      'toolCallId': entity.toolCallId,
    };
  }

  ZorphyBoundaryResult<void> validateKey(ToolExecutionRecord entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'ToolExecutionRecord',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(ToolExecutionRecord entity) {
    return _keySegment('sessionId', entity.sessionId) +
        _keySegment('toolCallId', entity.toolCallId);
  }

  static String _keySegment(String field, Object? value) {
    final text = value == null ? '' : value.toString();
    final tag = value == null ? '~' : '=';
    return '${field.length}:$field^@$tag${text.length}:$text|';
  }

  String keyDigestOf(ToolExecutionRecordKey key) {
    return _keySegment('sessionId', key.sessionId) +
        _keySegment('toolCallId', key.toolCallId);
  }

  Object? keyComponent(ToolExecutionRecord entity, String field) {
    switch (field) {
      case 'sessionId':
        return entity.sessionId;
      case 'toolCallId':
        return entity.toolCallId;
    }
    return null;
  }

  ZorphyBoundaryResult<ToolExecutionRecordKey> decodeKey(
    Map<String, Object?> key,
  ) {
    final violations = <FieldViolation>[];
    final c0 = key['sessionId'];
    if (c0 is! String) {
      violations.add(
        FieldViolation(
          path: ToolExecutionRecord.sessionIdPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    final c1 = key['toolCallId'];
    if (c1 is! String) {
      violations.add(
        FieldViolation(
          path: ToolExecutionRecord.toolCallIdPointer,
          expected: 'String',
          actual: c1 == null ? 'null' : c1.runtimeType.toString(),
          code: c1 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'ToolExecutionRecord',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk((sessionId: c0 as String, toolCallId: c1 as String));
  }

  List<ZorphyDescriptorField<ToolExecutionRecord, Object?>> get fields {
    return [
      ZorphyDescriptorField<ToolExecutionRecord, Object?>(
        'sessionId',
        (entity) => entity.sessionId,
        (entity, value) => entity.copyWith(sessionId: value as String),
      ),
      ZorphyDescriptorField<ToolExecutionRecord, Object?>(
        'toolCallId',
        (entity) => entity.toolCallId,
        (entity, value) => entity.copyWith(toolCallId: value as String),
      ),
      ZorphyDescriptorField<ToolExecutionRecord, Object?>(
        'toolName',
        (entity) => entity.toolName,
        (entity, value) => entity.copyWith(toolName: value as String),
      ),
      ZorphyDescriptorField<ToolExecutionRecord, Object?>(
        'arguments',
        (entity) => entity.arguments,
        (entity, value) =>
            entity.copyWith(arguments: value as Map<String, Object?>),
      ),
      ZorphyDescriptorField<ToolExecutionRecord, Object?>(
        'output',
        (entity) => entity.output,
        (entity, value) => entity.copyWith(output: value as String?),
      ),
      ZorphyDescriptorField<ToolExecutionRecord, Object?>(
        'isError',
        (entity) => entity.isError,
        (entity, value) => entity.copyWith(isError: value as bool),
      ),
      ZorphyDescriptorField<ToolExecutionRecord, Object?>(
        'turnIndex',
        (entity) => entity.turnIndex,
        (entity, value) => entity.copyWith(turnIndex: value as int),
      ),
    ];
  }

  List<ZorphyIndex<ToolExecutionRecord>> get indexes {
    return const <ZorphyIndex<ToolExecutionRecord>>[];
  }

  ZorphyPatch<ToolExecutionRecord> diff(
    ToolExecutionRecord previous,
    ToolExecutionRecord next,
  ) {
    return ToolExecutionRecordPatch.diff(previous, next);
  }

  ToolExecutionRecord applyPatch(
    ToolExecutionRecord entity,
    ZorphyPatch<ToolExecutionRecord> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(ToolExecutionRecord entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ToolExecutionRecord> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ToolExecutionRecord.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<ToolExecutionRecord>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return ToolExecutionRecordPatch.fromWire(raw)
        .fold<ZorphyBoundaryResult<ZorphyPatch<ToolExecutionRecord>>>(
          (value) => BoundaryOk<ZorphyPatch<ToolExecutionRecord>>(value),
          (error) => BoundaryErr<ZorphyPatch<ToolExecutionRecord>>(
            targetType: error.targetType,
            violations: error.violations,
          ),
        );
  }

  ZorphyBoundaryResult<String> keyDigestFromMap(Map<String, Object?> key) {
    final decoded = decodeKey(key);
    return decoded.fold<ZorphyBoundaryResult<String>>(
      (value) => BoundaryOk<String>(
        _keySegment('sessionId', value.sessionId) +
            _keySegment('toolCallId', value.toolCallId),
      ),
      (error) => BoundaryErr<String>(
        targetType: error.targetType,
        violations: error.violations,
      ),
    );
  }

  ZorphyDescriptorField<ToolExecutionRecord, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  Set<String> conflictingPaths(
    ZorphyPatch<ToolExecutionRecord> a,
    ZorphyPatch<ToolExecutionRecord> b,
  ) {
    return a.conflictingPaths(b);
  }

  ZorphyPatch<ToolExecutionRecord> composePatches(
    ZorphyPatch<ToolExecutionRecord> base,
    ZorphyPatch<ToolExecutionRecord> next,
  ) {
    return base.compose(next);
  }

  static ZorphyDescriptorField<ToolExecutionRecord, Object?>?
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
