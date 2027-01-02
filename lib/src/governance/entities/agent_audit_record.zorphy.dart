// dart format width=80
part of 'agent_audit_record.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class AgentAuditRecord
    implements ZorphyEntityBase<String>, ZorphyBoundedWireEncodable {
  const AgentAuditRecord.fromTrusted({
    required this.id,
    required this.at,
    required this.phase,
    required this.outcome,
    required this.redacted,
    required this.unredactedOptIn,
    this.error,
  });

  final String id;

  final DateTime at;

  final String phase;

  final String outcome;

  final bool redacted;

  final bool unredactedOptIn;

  final String? error;

  static const AgentAuditRecordLenses lenses = AgentAuditRecordLenses();

  static const ZorphySingleKeyDescriptor<AgentAuditRecord> descriptor =
      _AgentAuditRecordDescriptor._();

  static const String idPointer = '/id';

  static const String atPointer = '/at';

  static const String phasePointer = '/phase';

  static const String outcomePointer = '/outcome';

  static const String redactedPointer = '/redacted';

  static const String unredactedOptInPointer = '/unredactedOptIn';

  static const String errorPointer = '/error';

  AgentAuditRecordCopyWith get copyWith => _AgentAuditRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentAuditRecord &&
        this.id == other.id &&
        this.at == other.at &&
        this.phase == other.phase &&
        this.outcome == other.outcome &&
        this.redacted == other.redacted &&
        this.unredactedOptIn == other.unredactedOptIn &&
        this.error == other.error;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    at,
    phase,
    outcome,
    redacted,
    unredactedOptIn,
    error,
  ]);

  @override
  String toString() =>
      'AgentAuditRecord(id: ${id}, at: ${at}, phase: ${phase}, outcome: ${outcome}, redacted: ${redacted}, unredactedOptIn: ${unredactedOptIn}, error: ${error})';

  String get principalKey => id;

  static ZorphyBoundaryResult<AgentAuditRecord> fromWire(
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
      return BoundaryErr<AgentAuditRecord>(
        targetType: 'AgentAuditRecord',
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
          'id',
          'at',
          'phase',
          'outcome',
          'redacted',
          'unredactedOptIn',
          'error',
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
    final Object? raw_id = rawMap['id'];
    final String? _id = _boundaryAs<String>(raw_id, idPointer, violations);
    final Object? raw_at = rawMap['at'];
    final DateTime? _at = _boundaryDateTime(raw_at, atPointer, violations);
    final Object? raw_phase = rawMap['phase'];
    final String? _phase = _boundaryAs<String>(
      raw_phase,
      phasePointer,
      violations,
    );
    final Object? raw_outcome = rawMap['outcome'];
    final String? _outcome = _boundaryAs<String>(
      raw_outcome,
      outcomePointer,
      violations,
    );
    final Object? raw_redacted = rawMap['redacted'];
    final bool? _redacted = _boundaryAs<bool>(
      raw_redacted,
      redactedPointer,
      violations,
    );
    final Object? raw_unredactedOptIn = rawMap['unredactedOptIn'];
    final bool? _unredactedOptIn = _boundaryAs<bool>(
      raw_unredactedOptIn,
      unredactedOptInPointer,
      violations,
    );
    final Object? raw_error = rawMap['error'];
    String? _error;
    if (raw_error != null) {
      _error = _boundaryAs<String>(raw_error, errorPointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentAuditRecord>(
        targetType: 'AgentAuditRecord',
        violations: violations,
      );
    }
    return BoundaryOk<AgentAuditRecord>(
      AgentAuditRecord.fromTrusted(
        id: _id!,
        at: _at!,
        phase: _phase!,
        outcome: _outcome!,
        redacted: _redacted!,
        unredactedOptIn: _unredactedOptIn!,
        error: _error,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentAuditRecord',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['at'] = this.at.toIso8601String();
    map['phase'] = this.phase;
    map['outcome'] = this.outcome;
    map['redacted'] = this.redacted;
    map['unredactedOptIn'] = this.unredactedOptIn;
    final _error = this.error;
    if (_error != null) {
      map['error'] = _error;
    }
    return map;
  }

  static ZorphyBoundaryResult<AgentAuditRecord> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentAuditRecord.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentAuditRecord].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentAuditRecord, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      idPointer => ZorphyLens<AgentAuditRecord, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      atPointer => ZorphyLens<AgentAuditRecord, Object?>(
        path: atPointer,
        get: (root) => root.at,
        set: (root, value) => root.copyWith(at: value as DateTime),
      ),
      phasePointer => ZorphyLens<AgentAuditRecord, Object?>(
        path: phasePointer,
        get: (root) => root.phase,
        set: (root, value) => root.copyWith(phase: value as String),
      ),
      outcomePointer => ZorphyLens<AgentAuditRecord, Object?>(
        path: outcomePointer,
        get: (root) => root.outcome,
        set: (root, value) => root.copyWith(outcome: value as String),
      ),
      redactedPointer => ZorphyLens<AgentAuditRecord, Object?>(
        path: redactedPointer,
        get: (root) => root.redacted,
        set: (root, value) => root.copyWith(redacted: value as bool),
      ),
      unredactedOptInPointer => ZorphyLens<AgentAuditRecord, Object?>(
        path: unredactedOptInPointer,
        get: (root) => root.unredactedOptIn,
        set: (root, value) => root.copyWith(unredactedOptIn: value as bool),
      ),
      errorPointer => ZorphyLens<AgentAuditRecord, Object?>(
        path: errorPointer,
        get: (root) => root.error,
        set: (root, value) => root.copyWith(error: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentAuditRecordCopyWith {
  AgentAuditRecord call({
    String? id,
    DateTime? at,
    String? phase,
    String? outcome,
    bool? redacted,
    bool? unredactedOptIn,
    Object? error = _sentinel,
  });
}

final class _AgentAuditRecordCopyWith implements AgentAuditRecordCopyWith {
  const _AgentAuditRecordCopyWith(this._value);

  final AgentAuditRecord _value;

  @override
  AgentAuditRecord call({
    Object? id,
    Object? at,
    Object? phase,
    Object? outcome,
    Object? redacted,
    Object? unredactedOptIn,
    Object? error = _sentinel,
  }) {
    _value;
    return AgentAuditRecord.fromTrusted(
      id: id == null ? _value.id : id as String,
      at: at == null ? _value.at : at as DateTime,
      phase: phase == null ? _value.phase : phase as String,
      outcome: outcome == null ? _value.outcome : outcome as String,
      redacted: redacted == null ? _value.redacted : redacted as bool,
      unredactedOptIn: unredactedOptIn == null
          ? _value.unredactedOptIn
          : unredactedOptIn as bool,
      error: _zorphyCopyWithIdentical(error, _sentinel)
          ? _value.error
          : error as String?,
    );
  }
}

final class AgentAuditRecordPatch implements ZorphyPatch<AgentAuditRecord> {
  AgentAuditRecordPatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<DateTime> at = const PatchValue.unchanged(),
    PatchValue<String> phase = const PatchValue.unchanged(),
    PatchValue<String> outcome = const PatchValue.unchanged(),
    PatchValue<bool> redacted = const PatchValue.unchanged(),
    PatchValue<bool> unredactedOptIn = const PatchValue.unchanged(),
    PatchValue<String?> error = const PatchValue.unchanged(),
  }) : id = id,
       at = at,
       phase = phase,
       outcome = outcome,
       redacted = redacted,
       unredactedOptIn = unredactedOptIn,
       error = error;

  final PatchValue<String> id;

  final PatchValue<DateTime> at;

  final PatchValue<String> phase;

  final PatchValue<String> outcome;

  final PatchValue<bool> redacted;

  final PatchValue<bool> unredactedOptIn;

  final PatchValue<String?> error;

  AgentAuditRecordPatch withId(String value) {
    return AgentAuditRecordPatch(
      id: PatchValue.set(value),
      at: this.at,
      phase: this.phase,
      outcome: this.outcome,
      redacted: this.redacted,
      unredactedOptIn: this.unredactedOptIn,
      error: this.error,
    );
  }

  AgentAuditRecordPatch withAt(DateTime value) {
    return AgentAuditRecordPatch(
      id: this.id,
      at: PatchValue.set(value),
      phase: this.phase,
      outcome: this.outcome,
      redacted: this.redacted,
      unredactedOptIn: this.unredactedOptIn,
      error: this.error,
    );
  }

  AgentAuditRecordPatch withPhase(String value) {
    return AgentAuditRecordPatch(
      id: this.id,
      at: this.at,
      phase: PatchValue.set(value),
      outcome: this.outcome,
      redacted: this.redacted,
      unredactedOptIn: this.unredactedOptIn,
      error: this.error,
    );
  }

  AgentAuditRecordPatch withOutcome(String value) {
    return AgentAuditRecordPatch(
      id: this.id,
      at: this.at,
      phase: this.phase,
      outcome: PatchValue.set(value),
      redacted: this.redacted,
      unredactedOptIn: this.unredactedOptIn,
      error: this.error,
    );
  }

  AgentAuditRecordPatch withRedacted(bool value) {
    return AgentAuditRecordPatch(
      id: this.id,
      at: this.at,
      phase: this.phase,
      outcome: this.outcome,
      redacted: PatchValue.set(value),
      unredactedOptIn: this.unredactedOptIn,
      error: this.error,
    );
  }

  AgentAuditRecordPatch withUnredactedOptIn(bool value) {
    return AgentAuditRecordPatch(
      id: this.id,
      at: this.at,
      phase: this.phase,
      outcome: this.outcome,
      redacted: this.redacted,
      unredactedOptIn: PatchValue.set(value),
      error: this.error,
    );
  }

  AgentAuditRecordPatch withError(String? value) {
    return AgentAuditRecordPatch(
      id: this.id,
      at: this.at,
      phase: this.phase,
      outcome: this.outcome,
      redacted: this.redacted,
      unredactedOptIn: this.unredactedOptIn,
      error: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged &&
        at.isUnchanged &&
        phase.isUnchanged &&
        outcome.isUnchanged &&
        redacted.isUnchanged &&
        unredactedOptIn.isUnchanged &&
        error.isUnchanged;
  }

  @override
  bool get isNotEmpty {
    return !isEmpty;
  }

  @override
  Set<String> get changedPaths {
    final paths = <String>{};
    for (final pointer in this.id.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentAuditRecord.idPointer
            : '${AgentAuditRecord.idPointer}$pointer',
      );
    }
    for (final pointer in this.at.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentAuditRecord.atPointer
            : '${AgentAuditRecord.atPointer}$pointer',
      );
    }
    for (final pointer in this.phase.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentAuditRecord.phasePointer
            : '${AgentAuditRecord.phasePointer}$pointer',
      );
    }
    for (final pointer in this.outcome.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentAuditRecord.outcomePointer
            : '${AgentAuditRecord.outcomePointer}$pointer',
      );
    }
    for (final pointer in this.redacted.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentAuditRecord.redactedPointer
            : '${AgentAuditRecord.redactedPointer}$pointer',
      );
    }
    for (final pointer in this.unredactedOptIn.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentAuditRecord.unredactedOptInPointer
            : '${AgentAuditRecord.unredactedOptInPointer}$pointer',
      );
    }
    for (final pointer in this.error.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentAuditRecord.errorPointer
            : '${AgentAuditRecord.errorPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  AgentAuditRecord apply(covariant AgentAuditRecord target) {
    if (isEmpty) return target;
    return target.copyWith(
      id: this.id.isUnchanged ? target.id : this.id.valueOrNull,
      at: this.at.isUnchanged ? target.at : this.at.valueOrNull,
      phase: this.phase.isUnchanged ? target.phase : this.phase.valueOrNull,
      outcome: this.outcome.isUnchanged
          ? target.outcome
          : this.outcome.valueOrNull,
      redacted: this.redacted.isUnchanged
          ? target.redacted
          : this.redacted.valueOrNull,
      unredactedOptIn: this.unredactedOptIn.isUnchanged
          ? target.unredactedOptIn
          : this.unredactedOptIn.valueOrNull,
      error: this.error.isUnchanged ? target.error : this.error.valueOrNull,
    );
  }

  @override
  AgentAuditRecordPatch compose(ZorphyPatch<AgentAuditRecord> next) {
    if (next.isEmpty) return this;
    if (next is! AgentAuditRecordPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'AgentAuditRecordPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return AgentAuditRecordPatch(
      id: next.id.isUnchanged ? this.id : next.id,
      at: next.at.isUnchanged ? this.at : next.at,
      phase: next.phase.isUnchanged ? this.phase : next.phase,
      outcome: next.outcome.isUnchanged ? this.outcome : next.outcome,
      redacted: next.redacted.isUnchanged ? this.redacted : next.redacted,
      unredactedOptIn: next.unredactedOptIn.isUnchanged
          ? this.unredactedOptIn
          : next.unredactedOptIn,
      error: next.error.isUnchanged ? this.error : next.error,
    );
  }

  @override
  AgentAuditRecordPatch invert(AgentAuditRecord before) {
    return AgentAuditRecordPatch(
      id: this.id.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.id),
      at: this.at.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.at),
      phase: this.phase.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.phase),
      outcome: this.outcome.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.outcome),
      redacted: this.redacted.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.redacted),
      unredactedOptIn: this.unredactedOptIn.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.unredactedOptIn),
      error: this.error.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.error),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.id.isSet) wire['id'] = this.id.valueOrNull;
    if (this.at.isSet) wire['at'] = this.at.valueOrNull?.toIso8601String();
    if (this.phase.isSet) wire['phase'] = this.phase.valueOrNull;
    if (this.outcome.isSet) wire['outcome'] = this.outcome.valueOrNull;
    if (this.redacted.isSet) wire['redacted'] = this.redacted.valueOrNull;
    if (this.unredactedOptIn.isSet)
      wire['unredactedOptIn'] = this.unredactedOptIn.valueOrNull;
    if (this.error.isSet) wire['error'] = this.error.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'AgentAuditRecord',
      'patchKind': 'AgentAuditRecord',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static AgentAuditRecordPatch diff(
    AgentAuditRecord previous,
    AgentAuditRecord next,
  ) {
    if (identical(previous, next)) return AgentAuditRecordPatch();
    final patch_id = previous.id != next.id
        ? PatchValue<String>.set(next.id)
        : const PatchValue<String>.unchanged();
    final patch_at = previous.at != next.at
        ? PatchValue<DateTime>.set(next.at)
        : const PatchValue<DateTime>.unchanged();
    final patch_phase = previous.phase != next.phase
        ? PatchValue<String>.set(next.phase)
        : const PatchValue<String>.unchanged();
    final patch_outcome = previous.outcome != next.outcome
        ? PatchValue<String>.set(next.outcome)
        : const PatchValue<String>.unchanged();
    final patch_redacted = previous.redacted != next.redacted
        ? PatchValue<bool>.set(next.redacted)
        : const PatchValue<bool>.unchanged();
    final patch_unredactedOptIn =
        previous.unredactedOptIn != next.unredactedOptIn
        ? PatchValue<bool>.set(next.unredactedOptIn)
        : const PatchValue<bool>.unchanged();
    final patch_error = previous.error != next.error
        ? PatchValue<String?>.set(next.error)
        : const PatchValue<String?>.unchanged();
    return AgentAuditRecordPatch(
      id: patch_id,
      at: patch_at,
      phase: patch_phase,
      outcome: patch_outcome,
      redacted: patch_redacted,
      unredactedOptIn: patch_unredactedOptIn,
      error: patch_error,
    );
  }

  static ZorphyBoundaryResult<AgentAuditRecordPatch> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    final ops = ZorphyPatchWire.opsOf(raw, '', violations);
    final prefix = ZorphyPatchWire.opsPathOf(raw);
    PatchValue<String>? idValue;
    if (ops != null && ops.containsKey('id')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['id'],
        '$prefix/id',
        violations,
      );
      idValue = (() {
        final idDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/id',
          violations,
        );
        return idDecoded == null ? null : PatchValue<String>.set(idDecoded);
      })();
    }
    PatchValue<DateTime>? atValue;
    if (ops != null && ops.containsKey('at')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['at'],
        '$prefix/at',
        violations,
      );
      atValue = (() {
        final atDecoded = ZorphyPatchWire.asDateTime(
          rawValue,
          '$prefix/at',
          violations,
        );
        return atDecoded == null ? null : PatchValue<DateTime>.set(atDecoded);
      })();
    }
    PatchValue<String>? phaseValue;
    if (ops != null && ops.containsKey('phase')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['phase'],
        '$prefix/phase',
        violations,
      );
      phaseValue = (() {
        final phaseDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/phase',
          violations,
        );
        return phaseDecoded == null
            ? null
            : PatchValue<String>.set(phaseDecoded);
      })();
    }
    PatchValue<String>? outcomeValue;
    if (ops != null && ops.containsKey('outcome')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['outcome'],
        '$prefix/outcome',
        violations,
      );
      outcomeValue = (() {
        final outcomeDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/outcome',
          violations,
        );
        return outcomeDecoded == null
            ? null
            : PatchValue<String>.set(outcomeDecoded);
      })();
    }
    PatchValue<bool>? redactedValue;
    if (ops != null && ops.containsKey('redacted')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['redacted'],
        '$prefix/redacted',
        violations,
      );
      redactedValue = (() {
        final redactedDecoded = ZorphyPatchWire.as<bool>(
          rawValue,
          '$prefix/redacted',
          violations,
        );
        return redactedDecoded == null
            ? null
            : PatchValue<bool>.set(redactedDecoded);
      })();
    }
    PatchValue<bool>? unredactedOptInValue;
    if (ops != null && ops.containsKey('unredactedOptIn')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['unredactedOptIn'],
        '$prefix/unredactedOptIn',
        violations,
      );
      unredactedOptInValue = (() {
        final unredactedOptInDecoded = ZorphyPatchWire.as<bool>(
          rawValue,
          '$prefix/unredactedOptIn',
          violations,
        );
        return unredactedOptInDecoded == null
            ? null
            : PatchValue<bool>.set(unredactedOptInDecoded);
      })();
    }
    PatchValue<String?>? errorValue;
    if (ops != null && ops.containsKey('error')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['error'],
        '$prefix/error',
        violations,
      );
      errorValue = (() {
        if (rawValue == null) return PatchValue<String?>.set(null);
        final errorDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/error',
          violations,
        );
        return errorDecoded == null
            ? null
            : PatchValue<String?>.set(errorDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentAuditRecordPatch>(
        targetType: 'AgentAuditRecordPatch',
        violations: violations,
      );
    }
    return BoundaryOk<AgentAuditRecordPatch>(
      AgentAuditRecordPatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        at: atValue ?? const PatchValue<DateTime>.unchanged(),
        phase: phaseValue ?? const PatchValue<String>.unchanged(),
        outcome: outcomeValue ?? const PatchValue<String>.unchanged(),
        redacted: redactedValue ?? const PatchValue<bool>.unchanged(),
        unredactedOptIn:
            unredactedOptInValue ?? const PatchValue<bool>.unchanged(),
        error: errorValue ?? const PatchValue<String?>.unchanged(),
      ),
    );
  }
}

class AgentAuditRecordMockData {
  AgentAuditRecordMockData._();

  static AgentAuditRecord single({int seed = 0, int depth = 0}) {
    return AgentAuditRecord.fromTrusted(
      id: 'id-${seed}',
      at: DateTime.utc(2026, 1, 1).add(Duration(hours: seed + 123)),
      phase: 'phase-${seed}',
      outcome: 'outcome-${seed}',
      redacted: seed.isEven,
      unredactedOptIn: (seed + 455) % 2 == 0,
      error: 'error-${seed}',
    );
  }

  static AgentAuditRecord? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentAuditRecord> list({int count = 10}) {
    return List<AgentAuditRecord>.generate(
      count,
      (index) => single(seed: index),
    );
  }

  static AgentAuditRecordPatch samplePatch() {
    var patch = AgentAuditRecordPatch();
    patch = patch.withId('id-${0}');
    patch = patch.withAt(
      DateTime.utc(2026, 1, 1).add(Duration(hours: 0 + 123)),
    );
    patch = patch.withPhase('phase-${0}');
    patch = patch.withOutcome('outcome-${0}');
    patch = patch.withRedacted(0.isEven);
    patch = patch.withUnredactedOptIn((0 + 455) % 2 == 0);
    patch = patch.withError('error-${0}');
    return patch;
  }
}

class AgentAuditRecordWireFixtures {
  AgentAuditRecordWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentAuditRecordMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('at'));
    maps.add(Map<String, Object?>.of(base)..['at'] = 'not-a-datetime');
    maps.add(Map<String, Object?>.of(base)..remove('phase'));
    maps.add(Map<String, Object?>.of(base)..['phase'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('outcome'));
    maps.add(Map<String, Object?>.of(base)..['outcome'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('redacted'));
    maps.add(Map<String, Object?>.of(base)..['redacted'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..remove('unredactedOptIn'));
    maps.add(Map<String, Object?>.of(base)..['unredactedOptIn'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['error'] = 12345);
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

DateTime? _boundaryDateTime(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) {
      return parsed;
    }
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'DateTime (ISO-8601 String)',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [AgentAuditRecord] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentAuditRecord.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentAuditRecordLenses {
  const AgentAuditRecordLenses();

  ZorphyLens<AgentAuditRecord, String> get id =>
      const ZorphyLens<AgentAuditRecord, String>(
        path: AgentAuditRecord.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(AgentAuditRecord root) => root.id;

  static AgentAuditRecord _setId(AgentAuditRecord root, String value) =>
      root.copyWith(id: value);

  ZorphyLens<AgentAuditRecord, DateTime> get at =>
      const ZorphyLens<AgentAuditRecord, DateTime>(
        path: AgentAuditRecord.atPointer,
        get: _getAt,
        set: _setAt,
      );

  static DateTime _getAt(AgentAuditRecord root) => root.at;

  static AgentAuditRecord _setAt(AgentAuditRecord root, DateTime value) =>
      root.copyWith(at: value);

  ZorphyLens<AgentAuditRecord, String> get phase =>
      const ZorphyLens<AgentAuditRecord, String>(
        path: AgentAuditRecord.phasePointer,
        get: _getPhase,
        set: _setPhase,
      );

  static String _getPhase(AgentAuditRecord root) => root.phase;

  static AgentAuditRecord _setPhase(AgentAuditRecord root, String value) =>
      root.copyWith(phase: value);

  ZorphyLens<AgentAuditRecord, String> get outcome =>
      const ZorphyLens<AgentAuditRecord, String>(
        path: AgentAuditRecord.outcomePointer,
        get: _getOutcome,
        set: _setOutcome,
      );

  static String _getOutcome(AgentAuditRecord root) => root.outcome;

  static AgentAuditRecord _setOutcome(AgentAuditRecord root, String value) =>
      root.copyWith(outcome: value);

  ZorphyLens<AgentAuditRecord, bool> get redacted =>
      const ZorphyLens<AgentAuditRecord, bool>(
        path: AgentAuditRecord.redactedPointer,
        get: _getRedacted,
        set: _setRedacted,
      );

  static bool _getRedacted(AgentAuditRecord root) => root.redacted;

  static AgentAuditRecord _setRedacted(AgentAuditRecord root, bool value) =>
      root.copyWith(redacted: value);

  ZorphyLens<AgentAuditRecord, bool> get unredactedOptIn =>
      const ZorphyLens<AgentAuditRecord, bool>(
        path: AgentAuditRecord.unredactedOptInPointer,
        get: _getUnredactedOptIn,
        set: _setUnredactedOptIn,
      );

  static bool _getUnredactedOptIn(AgentAuditRecord root) =>
      root.unredactedOptIn;

  static AgentAuditRecord _setUnredactedOptIn(
    AgentAuditRecord root,
    bool value,
  ) => root.copyWith(unredactedOptIn: value);

  ZorphyLens<AgentAuditRecord, String?> get error =>
      const ZorphyLens<AgentAuditRecord, String?>(
        path: AgentAuditRecord.errorPointer,
        get: _getError,
        set: _setError,
      );

  static String? _getError(AgentAuditRecord root) => root.error;

  static AgentAuditRecord _setError(AgentAuditRecord root, String? value) =>
      root.copyWith(error: value);
}

/// Typed field descriptors over [AgentAuditRecord] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentAuditRecordFields.all`.
abstract final class AgentAuditRecordFields {
  static const ZorphyField<AgentAuditRecord, String> id =
      ZorphyField<AgentAuditRecord, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: AgentAuditRecord.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<AgentAuditRecord, DateTime> at =
      ZorphyField<AgentAuditRecord, DateTime>(
        name: 'at',
        jsonKey: 'at',
        pointer: AgentAuditRecord.atPointer,
        get: _getAt,
        set: _setAt,
      );

  static const ZorphyField<AgentAuditRecord, String> phase =
      ZorphyField<AgentAuditRecord, String>(
        name: 'phase',
        jsonKey: 'phase',
        pointer: AgentAuditRecord.phasePointer,
        get: _getPhase,
        set: _setPhase,
      );

  static const ZorphyField<AgentAuditRecord, String> outcome =
      ZorphyField<AgentAuditRecord, String>(
        name: 'outcome',
        jsonKey: 'outcome',
        pointer: AgentAuditRecord.outcomePointer,
        get: _getOutcome,
        set: _setOutcome,
      );

  static const ZorphyField<AgentAuditRecord, bool> redacted =
      ZorphyField<AgentAuditRecord, bool>(
        name: 'redacted',
        jsonKey: 'redacted',
        pointer: AgentAuditRecord.redactedPointer,
        get: _getRedacted,
        set: _setRedacted,
      );

  static const ZorphyField<AgentAuditRecord, bool> unredactedOptIn =
      ZorphyField<AgentAuditRecord, bool>(
        name: 'unredactedOptIn',
        jsonKey: 'unredactedOptIn',
        pointer: AgentAuditRecord.unredactedOptInPointer,
        get: _getUnredactedOptIn,
        set: _setUnredactedOptIn,
      );

  static const ZorphyField<AgentAuditRecord, String?> error =
      ZorphyField<AgentAuditRecord, String?>(
        name: 'error',
        jsonKey: 'error',
        pointer: AgentAuditRecord.errorPointer,
        get: _getError,
        set: _setError,
      );

  static final List<ZorphyField<AgentAuditRecord, Object?>> all =
      List.unmodifiable([
        id.asObject,
        at.asObject,
        phase.asObject,
        outcome.asObject,
        redacted.asObject,
        unredactedOptIn.asObject,
        error.asObject,
      ]);

  static String _getId(AgentAuditRecord root) => root.id;

  static AgentAuditRecord _setId(AgentAuditRecord root, String value) =>
      root.copyWith(id: value);

  static DateTime _getAt(AgentAuditRecord root) => root.at;

  static AgentAuditRecord _setAt(AgentAuditRecord root, DateTime value) =>
      root.copyWith(at: value);

  static String _getPhase(AgentAuditRecord root) => root.phase;

  static AgentAuditRecord _setPhase(AgentAuditRecord root, String value) =>
      root.copyWith(phase: value);

  static String _getOutcome(AgentAuditRecord root) => root.outcome;

  static AgentAuditRecord _setOutcome(AgentAuditRecord root, String value) =>
      root.copyWith(outcome: value);

  static bool _getRedacted(AgentAuditRecord root) => root.redacted;

  static AgentAuditRecord _setRedacted(AgentAuditRecord root, bool value) =>
      root.copyWith(redacted: value);

  static bool _getUnredactedOptIn(AgentAuditRecord root) =>
      root.unredactedOptIn;

  static AgentAuditRecord _setUnredactedOptIn(
    AgentAuditRecord root,
    bool value,
  ) => root.copyWith(unredactedOptIn: value);

  static String? _getError(AgentAuditRecord root) => root.error;

  static AgentAuditRecord _setError(AgentAuditRecord root, String? value) =>
      root.copyWith(error: value);
}

/// The reflection-free descriptor for [AgentAuditRecord] (issue #251).
final class _AgentAuditRecordDescriptor
    implements
        ZorphySingleKeyDescriptor<AgentAuditRecord>,
        ZorphyPatchWireDecodable<AgentAuditRecord>,
        ZorphyKeyMapDigestible<AgentAuditRecord>,
        ZorphySingleKeyDigestible<AgentAuditRecord> {
  const _AgentAuditRecordDescriptor._();

  static final List<ZorphyDescriptorField<AgentAuditRecord, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentAuditRecord, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    )),
    (ZorphyDescriptorField<AgentAuditRecord, Object?>(
      'at',
      (entity) => entity.at,
      (entity, value) => entity.copyWith(at: value as DateTime),
    )),
    (ZorphyDescriptorField<AgentAuditRecord, Object?>(
      'phase',
      (entity) => entity.phase,
      (entity, value) => entity.copyWith(phase: value as String),
    )),
    (ZorphyDescriptorField<AgentAuditRecord, Object?>(
      'outcome',
      (entity) => entity.outcome,
      (entity, value) => entity.copyWith(outcome: value as String),
    )),
    (ZorphyDescriptorField<AgentAuditRecord, Object?>(
      'redacted',
      (entity) => entity.redacted,
      (entity, value) => entity.copyWith(redacted: value as bool),
    )),
    (ZorphyDescriptorField<AgentAuditRecord, Object?>(
      'unredactedOptIn',
      (entity) => entity.unredactedOptIn,
      (entity, value) => entity.copyWith(unredactedOptIn: value as bool),
    )),
    (ZorphyDescriptorField<AgentAuditRecord, Object?>(
      'error',
      (entity) => entity.error,
      (entity, value) => entity.copyWith(error: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentAuditRecord.idPointer,
    AgentAuditRecord.atPointer,
    AgentAuditRecord.phasePointer,
    AgentAuditRecord.outcomePointer,
    AgentAuditRecord.redactedPointer,
    AgentAuditRecord.unredactedOptInPointer,
    AgentAuditRecord.errorPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentAuditRecord.idPointer,
    AgentAuditRecord.atPointer,
    AgentAuditRecord.phasePointer,
    AgentAuditRecord.outcomePointer,
    AgentAuditRecord.redactedPointer,
    AgentAuditRecord.unredactedOptInPointer,
    AgentAuditRecord.errorPointer,
  ];

  String get typeName {
    return 'AgentAuditRecord';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<ZorphyDescriptorField<AgentAuditRecord, Object?>>
  get principalKeyFields {
    return [
      ZorphyDescriptorField<AgentAuditRecord, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
    ];
  }

  ZorphyDescriptorField<AgentAuditRecord, Object?> get principalKeyField {
    return principalKeyFields.single;
  }

  Map<String, Object?> encodeKey(AgentAuditRecord entity) {
    return <String, Object?>{'id': entity.id};
  }

  ZorphyBoundaryResult<void> validateKey(AgentAuditRecord entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'AgentAuditRecord',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(AgentAuditRecord entity) {
    return _keySegment('id', entity.id);
  }

  static String _keySegment(String field, Object? value) {
    final text = value == null ? '' : value.toString();
    final tag = value == null ? '~' : '=';
    return '${field.length}:$field^@$tag${text.length}:$text|';
  }

  String keyDigestOf(Object key) {
    if (key is! String) {
      throw ArgumentError.value(key, 'id', 'expected String');
    }
    return _keySegment('id', key);
  }

  Object? keyComponent(AgentAuditRecord entity, String field) {
    switch (field) {
      case 'id':
        return entity.id;
    }
    return null;
  }

  ZorphyBoundaryResult<String> decodeKey(Map<String, Object?> key) {
    final violations = <FieldViolation>[];
    final c0 = key['id'];
    if (c0 is! String) {
      violations.add(
        FieldViolation(
          path: AgentAuditRecord.idPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'AgentAuditRecord',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk(c0 as String);
  }

  List<ZorphyDescriptorField<AgentAuditRecord, Object?>> get fields {
    return [
      ZorphyDescriptorField<AgentAuditRecord, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      ZorphyDescriptorField<AgentAuditRecord, Object?>(
        'at',
        (entity) => entity.at,
        (entity, value) => entity.copyWith(at: value as DateTime),
      ),
      ZorphyDescriptorField<AgentAuditRecord, Object?>(
        'phase',
        (entity) => entity.phase,
        (entity, value) => entity.copyWith(phase: value as String),
      ),
      ZorphyDescriptorField<AgentAuditRecord, Object?>(
        'outcome',
        (entity) => entity.outcome,
        (entity, value) => entity.copyWith(outcome: value as String),
      ),
      ZorphyDescriptorField<AgentAuditRecord, Object?>(
        'redacted',
        (entity) => entity.redacted,
        (entity, value) => entity.copyWith(redacted: value as bool),
      ),
      ZorphyDescriptorField<AgentAuditRecord, Object?>(
        'unredactedOptIn',
        (entity) => entity.unredactedOptIn,
        (entity, value) => entity.copyWith(unredactedOptIn: value as bool),
      ),
      ZorphyDescriptorField<AgentAuditRecord, Object?>(
        'error',
        (entity) => entity.error,
        (entity, value) => entity.copyWith(error: value as String?),
      ),
    ];
  }

  List<ZorphyIndex<AgentAuditRecord>> get indexes {
    return const <ZorphyIndex<AgentAuditRecord>>[];
  }

  ZorphyPatch<AgentAuditRecord> diff(
    AgentAuditRecord previous,
    AgentAuditRecord next,
  ) {
    return AgentAuditRecordPatch.diff(previous, next);
  }

  AgentAuditRecord applyPatch(
    AgentAuditRecord entity,
    ZorphyPatch<AgentAuditRecord> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(AgentAuditRecord entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentAuditRecord> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentAuditRecord.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<AgentAuditRecord>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return AgentAuditRecordPatch.fromWire(raw)
        .fold<ZorphyBoundaryResult<ZorphyPatch<AgentAuditRecord>>>(
          (value) => BoundaryOk<ZorphyPatch<AgentAuditRecord>>(value),
          (error) => BoundaryErr<ZorphyPatch<AgentAuditRecord>>(
            targetType: error.targetType,
            violations: error.violations,
          ),
        );
  }

  ZorphyBoundaryResult<String> keyDigestFromMap(Map<String, Object?> key) {
    final decoded = decodeKey(key);
    return decoded.fold<ZorphyBoundaryResult<String>>(
      (value) => BoundaryOk<String>(_keySegment('id', value)),
      (error) => BoundaryErr<String>(
        targetType: error.targetType,
        violations: error.violations,
      ),
    );
  }

  Object principalKeyOf(AgentAuditRecord entity) {
    return entity.id;
  }

  ZorphyDescriptorField<AgentAuditRecord, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  Set<String> conflictingPaths(
    ZorphyPatch<AgentAuditRecord> a,
    ZorphyPatch<AgentAuditRecord> b,
  ) {
    return a.conflictingPaths(b);
  }

  ZorphyPatch<AgentAuditRecord> composePatches(
    ZorphyPatch<AgentAuditRecord> base,
    ZorphyPatch<AgentAuditRecord> next,
  ) {
    return base.compose(next);
  }

  static ZorphyDescriptorField<AgentAuditRecord, Object?>? _descriptorByPointer(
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
