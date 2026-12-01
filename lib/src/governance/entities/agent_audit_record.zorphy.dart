part of 'agent_audit_record.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class AgentAuditRecord implements ZorphyEntityBase<String> {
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

  static const ZorphyEntityDescriptor<AgentAuditRecord> descriptor =
      _AgentAuditRecordDescriptor._();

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
      'AgentAuditRecord(id: $id, at: $at, phase: $phase, outcome: $outcome, redacted: $redacted, unredactedOptIn: $unredactedOptIn, error: $error)';

  String get principalKey => id;

  static ZorphyBoundaryResult<AgentAuditRecord> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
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
      for (final key in raw.keys) {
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
    final Object? raw_id = raw['id'];
    final String? _id = _boundaryAs<String>(raw_id, '/id', violations);
    final Object? raw_at = raw['at'];
    final DateTime? _at = _boundaryDateTime(raw_at, '/at', violations);
    final Object? raw_phase = raw['phase'];
    final String? _phase = _boundaryAs<String>(raw_phase, '/phase', violations);
    final Object? raw_outcome = raw['outcome'];
    final String? _outcome = _boundaryAs<String>(
      raw_outcome,
      '/outcome',
      violations,
    );
    final Object? raw_redacted = raw['redacted'];
    final bool? _redacted = _boundaryAs<bool>(
      raw_redacted,
      '/redacted',
      violations,
    );
    final Object? raw_unredactedOptIn = raw['unredactedOptIn'];
    final bool? _unredactedOptIn = _boundaryAs<bool>(
      raw_unredactedOptIn,
      '/unredactedOptIn',
      violations,
    );
    final Object? raw_error = raw['error'];
    String? _error;
    if (raw_error != null) {
      _error = _boundaryAs<String>(raw_error, '/error', violations);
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
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding AgentAuditRecord',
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
      '/id' => ZorphyLens<AgentAuditRecord, Object?>(
        path: '/id',
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      '/at' => ZorphyLens<AgentAuditRecord, Object?>(
        path: '/at',
        get: (root) => root.at,
        set: (root, value) => root.copyWith(at: value as DateTime),
      ),
      '/phase' => ZorphyLens<AgentAuditRecord, Object?>(
        path: '/phase',
        get: (root) => root.phase,
        set: (root, value) => root.copyWith(phase: value as String),
      ),
      '/outcome' => ZorphyLens<AgentAuditRecord, Object?>(
        path: '/outcome',
        get: (root) => root.outcome,
        set: (root, value) => root.copyWith(outcome: value as String),
      ),
      '/redacted' => ZorphyLens<AgentAuditRecord, Object?>(
        path: '/redacted',
        get: (root) => root.redacted,
        set: (root, value) => root.copyWith(redacted: value as bool),
      ),
      '/unredactedOptIn' => ZorphyLens<AgentAuditRecord, Object?>(
        path: '/unredactedOptIn',
        get: (root) => root.unredactedOptIn,
        set: (root, value) => root.copyWith(unredactedOptIn: value as bool),
      ),
      '/error' => ZorphyLens<AgentAuditRecord, Object?>(
        path: '/error',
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
    String? error,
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
    var changes = AgentAuditRecordPatch();
    if (previous.id != next.id) changes = changes.withId(next.id);
    if (previous.at != next.at) changes = changes.withAt(next.at);
    if (previous.phase != next.phase) changes = changes.withPhase(next.phase);
    if (previous.outcome != next.outcome)
      changes = changes.withOutcome(next.outcome);
    if (previous.redacted != next.redacted)
      changes = changes.withRedacted(next.redacted);
    if (previous.unredactedOptIn != next.unredactedOptIn)
      changes = changes.withUnredactedOptIn(next.unredactedOptIn);
    if (previous.error != next.error) changes = changes.withError(next.error);
    return changes;
  }

  static ZorphyBoundaryResult<AgentAuditRecordPatch> fromWire(
    Map<String, Object?> raw,
  ) {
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

  static AgentAuditRecord single({int seed = 0}) {
    return AgentAuditRecord.fromTrusted(
      id: 'id-${seed}',
      at: DateTime.utc(2026, 1, 1).add(Duration(hours: seed + 123)),
      phase: 'phase-${seed}',
      outcome: 'outcome-${seed}',
      redacted: (seed + 88) % 2 == 0,
      unredactedOptIn: (seed + 455) % 2 == 0,
      error: 'error-${seed}',
    );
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
    patch = patch.withRedacted((0 + 88) % 2 == 0);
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
  if (value == null) return 'null';
  final text = value.toString();
  final clipped = text.length > 60 ? '${text.substring(0, 60)}…' : text;
  return '${value.runtimeType} ("$clipped")';
}

T? _boundaryAs<T>(Object? value, String path, List<FieldViolation> violations) {
  if (value is T) return value;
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
  if (value is DateTime) return value;
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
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
        path: '/id',
        get: _getId,
        set: _setId,
      );

  static String _getId(AgentAuditRecord root) => root.id;

  static AgentAuditRecord _setId(AgentAuditRecord root, String value) =>
      root.copyWith(id: value);

  ZorphyLens<AgentAuditRecord, DateTime> get at =>
      const ZorphyLens<AgentAuditRecord, DateTime>(
        path: '/at',
        get: _getAt,
        set: _setAt,
      );

  static DateTime _getAt(AgentAuditRecord root) => root.at;

  static AgentAuditRecord _setAt(AgentAuditRecord root, DateTime value) =>
      root.copyWith(at: value);

  ZorphyLens<AgentAuditRecord, String> get phase =>
      const ZorphyLens<AgentAuditRecord, String>(
        path: '/phase',
        get: _getPhase,
        set: _setPhase,
      );

  static String _getPhase(AgentAuditRecord root) => root.phase;

  static AgentAuditRecord _setPhase(AgentAuditRecord root, String value) =>
      root.copyWith(phase: value);

  ZorphyLens<AgentAuditRecord, String> get outcome =>
      const ZorphyLens<AgentAuditRecord, String>(
        path: '/outcome',
        get: _getOutcome,
        set: _setOutcome,
      );

  static String _getOutcome(AgentAuditRecord root) => root.outcome;

  static AgentAuditRecord _setOutcome(AgentAuditRecord root, String value) =>
      root.copyWith(outcome: value);

  ZorphyLens<AgentAuditRecord, bool> get redacted =>
      const ZorphyLens<AgentAuditRecord, bool>(
        path: '/redacted',
        get: _getRedacted,
        set: _setRedacted,
      );

  static bool _getRedacted(AgentAuditRecord root) => root.redacted;

  static AgentAuditRecord _setRedacted(AgentAuditRecord root, bool value) =>
      root.copyWith(redacted: value);

  ZorphyLens<AgentAuditRecord, bool> get unredactedOptIn =>
      const ZorphyLens<AgentAuditRecord, bool>(
        path: '/unredactedOptIn',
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
        path: '/error',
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
        pointer: '/id',
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<AgentAuditRecord, DateTime> at =
      ZorphyField<AgentAuditRecord, DateTime>(
        name: 'at',
        jsonKey: 'at',
        pointer: '/at',
        get: _getAt,
        set: _setAt,
      );

  static const ZorphyField<AgentAuditRecord, String> phase =
      ZorphyField<AgentAuditRecord, String>(
        name: 'phase',
        jsonKey: 'phase',
        pointer: '/phase',
        get: _getPhase,
        set: _setPhase,
      );

  static const ZorphyField<AgentAuditRecord, String> outcome =
      ZorphyField<AgentAuditRecord, String>(
        name: 'outcome',
        jsonKey: 'outcome',
        pointer: '/outcome',
        get: _getOutcome,
        set: _setOutcome,
      );

  static const ZorphyField<AgentAuditRecord, bool> redacted =
      ZorphyField<AgentAuditRecord, bool>(
        name: 'redacted',
        jsonKey: 'redacted',
        pointer: '/redacted',
        get: _getRedacted,
        set: _setRedacted,
      );

  static const ZorphyField<AgentAuditRecord, bool> unredactedOptIn =
      ZorphyField<AgentAuditRecord, bool>(
        name: 'unredactedOptIn',
        jsonKey: 'unredactedOptIn',
        pointer: '/unredactedOptIn',
        get: _getUnredactedOptIn,
        set: _setUnredactedOptIn,
      );

  static const ZorphyField<AgentAuditRecord, String?> error =
      ZorphyField<AgentAuditRecord, String?>(
        name: 'error',
        jsonKey: 'error',
        pointer: '/error',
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
    implements ZorphyEntityDescriptor<AgentAuditRecord> {
  const _AgentAuditRecordDescriptor._();

  String get typeName {
    return 'AgentAuditRecord';
  }

  Field<AgentAuditRecord, Object?> get principalKeyField {
    return Field<AgentAuditRecord, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    );
  }

  List<Field<AgentAuditRecord, Object?>> get fields {
    return [
      Field<AgentAuditRecord, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      Field<AgentAuditRecord, Object?>(
        'at',
        (entity) => entity.at,
        (entity, value) => entity.copyWith(at: value as DateTime),
      ),
      Field<AgentAuditRecord, Object?>(
        'phase',
        (entity) => entity.phase,
        (entity, value) => entity.copyWith(phase: value as String),
      ),
      Field<AgentAuditRecord, Object?>(
        'outcome',
        (entity) => entity.outcome,
        (entity, value) => entity.copyWith(outcome: value as String),
      ),
      Field<AgentAuditRecord, Object?>(
        'redacted',
        (entity) => entity.redacted,
        (entity, value) => entity.copyWith(redacted: value as bool),
      ),
      Field<AgentAuditRecord, Object?>(
        'unredactedOptIn',
        (entity) => entity.unredactedOptIn,
        (entity, value) => entity.copyWith(unredactedOptIn: value as bool),
      ),
      Field<AgentAuditRecord, Object?>(
        'error',
        (entity) => entity.error,
        (entity, value) => entity.copyWith(error: value as String?),
      ),
    ];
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

  ZorphyBoundaryResult<AgentAuditRecord> fromWire(Map<String, Object?> raw) {
    return AgentAuditRecord.fromWire(raw);
  }

  Object principalKeyOf(AgentAuditRecord entity) {
    return entity.id;
  }

  Field<AgentAuditRecord, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  Set<String> conflictingPaths(
    ZorphyPatch<AgentAuditRecord> a,
    ZorphyPatch<AgentAuditRecord> b,
  ) {
    final mine = a.toWire().keys.toSet();
    final theirs = b.toWire().keys.toSet();
    return <String>{for (final key in mine.intersection(theirs)) '/$key'};
  }

  ZorphyPatch<AgentAuditRecord> composePatches(
    ZorphyPatch<AgentAuditRecord> base,
    ZorphyPatch<AgentAuditRecord> next,
  ) {
    return base.compose(next);
  }
}
