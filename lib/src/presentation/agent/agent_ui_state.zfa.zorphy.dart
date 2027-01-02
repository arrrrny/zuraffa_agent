// dart format width=80
part of 'agent_ui_state.zfa.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class AgentSessionDocumentUiState
    implements ZorphyStateBase, ZorphyBoundedWireEncodable {
  const AgentSessionDocumentUiState.fromTrusted({
    this.editDraft,
    required this.activeSlice,
    required this.approvalSlice,
    required this.submitSlice,
  });

  final ZorphyPatch<AgentSessionDocument>? editDraft;

  final AsyncSlice<AgentSessionDocument> activeSlice;

  final AsyncSlice<void> approvalSlice;

  final AsyncSlice<void> submitSlice;

  static const AgentSessionDocumentUiStateLenses lenses =
      AgentSessionDocumentUiStateLenses();

  static const String editDraftPointer = '/editDraft';

  static const String activeSlicePointer = '/activeSlice';

  static const String approvalSlicePointer = '/approvalSlice';

  static const String submitSlicePointer = '/submitSlice';

  AgentSessionDocumentUiStateCopyWith get copyWith =>
      _AgentSessionDocumentUiStateCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentSessionDocumentUiState &&
        this.editDraft == other.editDraft &&
        this.activeSlice == other.activeSlice &&
        this.approvalSlice == other.approvalSlice &&
        this.submitSlice == other.submitSlice;
  }

  @override
  int get hashCode =>
      Object.hashAll([editDraft, activeSlice, approvalSlice, submitSlice]);

  @override
  String toString() =>
      'AgentSessionDocumentUiState(editDraft: ${editDraft}, activeSlice: ${activeSlice}, approvalSlice: ${approvalSlice}, submitSlice: ${submitSlice})';

  static ZorphyBoundaryResult<AgentSessionDocumentUiState> fromWire(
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
      return BoundaryErr<AgentSessionDocumentUiState>(
        targetType: 'AgentSessionDocumentUiState',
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
          'editDraft',
          'activeSlice',
          'approvalSlice',
          'submitSlice',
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
    final Object? raw_editDraft = rawMap['editDraft'];
    ZorphyPatch<AgentSessionDocument>? _editDraft;
    if (raw_editDraft != null) {
      final map_editDraft = _boundaryObject(
        raw_editDraft,
        editDraftPointer,
        violations,
      );
      if (map_editDraft != null) {
        AgentSessionDocumentPatch.fromWire(map_editDraft).fold(
          (value) {
            _editDraft = value;
          },
          (error) => violations.addAll(
            _boundaryPrefix(error.violations, editDraftPointer),
          ),
        );
      }
    }
    final Object? raw_activeSlice = rawMap['activeSlice'];
    final AsyncSlice<AgentSessionDocument>? _activeSlice =
        _boundaryAs<AsyncSlice<AgentSessionDocument>>(
          raw_activeSlice,
          activeSlicePointer,
          violations,
        );
    final Object? raw_approvalSlice = rawMap['approvalSlice'];
    final AsyncSlice<void>? _approvalSlice = _boundaryAs<AsyncSlice<void>>(
      raw_approvalSlice,
      approvalSlicePointer,
      violations,
    );
    final Object? raw_submitSlice = rawMap['submitSlice'];
    final AsyncSlice<void>? _submitSlice = _boundaryAs<AsyncSlice<void>>(
      raw_submitSlice,
      submitSlicePointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentSessionDocumentUiState>(
        targetType: 'AgentSessionDocumentUiState',
        violations: violations,
      );
    }
    return BoundaryOk<AgentSessionDocumentUiState>(
      AgentSessionDocumentUiState.fromTrusted(
        editDraft: _editDraft,
        activeSlice: _activeSlice!,
        approvalSlice: _approvalSlice!,
        submitSlice: _submitSlice!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentSessionDocumentUiState',
      );
    }
    final map = <String, Object?>{};
    final _editDraft = this.editDraft;
    if (_editDraft != null) {
      map['editDraft'] = _editDraft.toWire();
    }
    map['activeSlice'] = this.activeSlice;
    map['approvalSlice'] = this.approvalSlice;
    map['submitSlice'] = this.submitSlice;
    return map;
  }

  static ZorphyBoundaryResult<AgentSessionDocumentUiState> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentSessionDocumentUiState.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentSessionDocumentUiState].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentSessionDocumentUiState, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      editDraftPointer => ZorphyLens<AgentSessionDocumentUiState, Object?>(
        path: editDraftPointer,
        get: (root) => root.editDraft,
        set: (root, value) => root.copyWith(
          editDraft: value as ZorphyPatch<AgentSessionDocument>?,
        ),
      ),
      activeSlicePointer => ZorphyLens<AgentSessionDocumentUiState, Object?>(
        path: activeSlicePointer,
        get: (root) => root.activeSlice,
        set: (root, value) => root.copyWith(
          activeSlice: value as AsyncSlice<AgentSessionDocument>,
        ),
      ),
      approvalSlicePointer => ZorphyLens<AgentSessionDocumentUiState, Object?>(
        path: approvalSlicePointer,
        get: (root) => root.approvalSlice,
        set: (root, value) =>
            root.copyWith(approvalSlice: value as AsyncSlice<void>),
      ),
      submitSlicePointer => ZorphyLens<AgentSessionDocumentUiState, Object?>(
        path: submitSlicePointer,
        get: (root) => root.submitSlice,
        set: (root, value) =>
            root.copyWith(submitSlice: value as AsyncSlice<void>),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentSessionDocumentUiStateCopyWith {
  AgentSessionDocumentUiState call({
    Object? editDraft = _sentinel,
    AsyncSlice<AgentSessionDocument>? activeSlice,
    AsyncSlice<void>? approvalSlice,
    AsyncSlice<void>? submitSlice,
  });
}

final class _AgentSessionDocumentUiStateCopyWith
    implements AgentSessionDocumentUiStateCopyWith {
  const _AgentSessionDocumentUiStateCopyWith(this._value);

  final AgentSessionDocumentUiState _value;

  @override
  AgentSessionDocumentUiState call({
    Object? editDraft = _sentinel,
    Object? activeSlice,
    Object? approvalSlice,
    Object? submitSlice,
  }) {
    _value;
    return AgentSessionDocumentUiState.fromTrusted(
      editDraft: _zorphyCopyWithIdentical(editDraft, _sentinel)
          ? _value.editDraft
          : editDraft as ZorphyPatch<AgentSessionDocument>?,
      activeSlice: activeSlice == null
          ? _value.activeSlice
          : activeSlice as AsyncSlice<AgentSessionDocument>,
      approvalSlice: approvalSlice == null
          ? _value.approvalSlice
          : approvalSlice as AsyncSlice<void>,
      submitSlice: submitSlice == null
          ? _value.submitSlice
          : submitSlice as AsyncSlice<void>,
    );
  }
}

final class AgentSessionDocumentUiStatePatch
    implements ZorphyPatch<AgentSessionDocumentUiState> {
  AgentSessionDocumentUiStatePatch({
    PatchValue<ZorphyPatch<AgentSessionDocument>?> editDraft =
        const PatchValue.unchanged(),
    PatchValue<AsyncSlice<AgentSessionDocument>> activeSlice =
        const PatchValue.unchanged(),
    PatchValue<AsyncSlice<void>> approvalSlice = const PatchValue.unchanged(),
    PatchValue<AsyncSlice<void>> submitSlice = const PatchValue.unchanged(),
  }) : editDraft = editDraft,
       activeSlice = activeSlice,
       approvalSlice = approvalSlice,
       submitSlice = submitSlice;

  final PatchValue<ZorphyPatch<AgentSessionDocument>?> editDraft;

  final PatchValue<AsyncSlice<AgentSessionDocument>> activeSlice;

  final PatchValue<AsyncSlice<void>> approvalSlice;

  final PatchValue<AsyncSlice<void>> submitSlice;

  AgentSessionDocumentUiStatePatch withEditDraft(
    ZorphyPatch<AgentSessionDocument>? value,
  ) {
    return AgentSessionDocumentUiStatePatch(
      editDraft: PatchValue.set(value),
      activeSlice: this.activeSlice,
      approvalSlice: this.approvalSlice,
      submitSlice: this.submitSlice,
    );
  }

  AgentSessionDocumentUiStatePatch withActiveSlice(
    AsyncSlice<AgentSessionDocument> value,
  ) {
    return AgentSessionDocumentUiStatePatch(
      editDraft: this.editDraft,
      activeSlice: PatchValue.set(value),
      approvalSlice: this.approvalSlice,
      submitSlice: this.submitSlice,
    );
  }

  AgentSessionDocumentUiStatePatch withApprovalSlice(AsyncSlice<void> value) {
    return AgentSessionDocumentUiStatePatch(
      editDraft: this.editDraft,
      activeSlice: this.activeSlice,
      approvalSlice: PatchValue.set(value),
      submitSlice: this.submitSlice,
    );
  }

  AgentSessionDocumentUiStatePatch withSubmitSlice(AsyncSlice<void> value) {
    return AgentSessionDocumentUiStatePatch(
      editDraft: this.editDraft,
      activeSlice: this.activeSlice,
      approvalSlice: this.approvalSlice,
      submitSlice: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return editDraft.isUnchanged &&
        activeSlice.isUnchanged &&
        approvalSlice.isUnchanged &&
        submitSlice.isUnchanged;
  }

  @override
  bool get isNotEmpty {
    return !isEmpty;
  }

  @override
  Set<String> get changedPaths {
    final paths = <String>{};
    for (final pointer in this.editDraft.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocumentUiState.editDraftPointer
            : '${AgentSessionDocumentUiState.editDraftPointer}$pointer',
      );
    }
    for (final pointer in this.activeSlice.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocumentUiState.activeSlicePointer
            : '${AgentSessionDocumentUiState.activeSlicePointer}$pointer',
      );
    }
    for (final pointer in this.approvalSlice.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocumentUiState.approvalSlicePointer
            : '${AgentSessionDocumentUiState.approvalSlicePointer}$pointer',
      );
    }
    for (final pointer in this.submitSlice.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? AgentSessionDocumentUiState.submitSlicePointer
            : '${AgentSessionDocumentUiState.submitSlicePointer}$pointer',
      );
    }
    return paths;
  }

  @override
  AgentSessionDocumentUiState apply(
    covariant AgentSessionDocumentUiState target,
  ) {
    if (isEmpty) return target;
    return target.copyWith(
      editDraft: this.editDraft.isUnchanged
          ? target.editDraft
          : this.editDraft.valueOrNull,
      activeSlice: this.activeSlice.isUnchanged
          ? target.activeSlice
          : this.activeSlice.valueOrNull,
      approvalSlice: this.approvalSlice.isUnchanged
          ? target.approvalSlice
          : this.approvalSlice.valueOrNull,
      submitSlice: this.submitSlice.isUnchanged
          ? target.submitSlice
          : this.submitSlice.valueOrNull,
    );
  }

  @override
  AgentSessionDocumentUiStatePatch compose(
    ZorphyPatch<AgentSessionDocumentUiState> next,
  ) {
    if (next.isEmpty) return this;
    if (next is! AgentSessionDocumentUiStatePatch) {
      throw ArgumentError.value(
        next,
        'next',
        'AgentSessionDocumentUiStatePatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return AgentSessionDocumentUiStatePatch(
      editDraft: next.editDraft.isUnchanged ? this.editDraft : next.editDraft,
      activeSlice: next.activeSlice.isUnchanged
          ? this.activeSlice
          : next.activeSlice,
      approvalSlice: next.approvalSlice.isUnchanged
          ? this.approvalSlice
          : next.approvalSlice,
      submitSlice: next.submitSlice.isUnchanged
          ? this.submitSlice
          : next.submitSlice,
    );
  }

  @override
  AgentSessionDocumentUiStatePatch invert(AgentSessionDocumentUiState before) {
    return AgentSessionDocumentUiStatePatch(
      editDraft: this.editDraft.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.editDraft),
      activeSlice: this.activeSlice.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.activeSlice),
      approvalSlice: this.approvalSlice.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.approvalSlice),
      submitSlice: this.submitSlice.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.submitSlice),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.editDraft.isSet) wire['editDraft'] = this.editDraft.valueOrNull;
    if (this.activeSlice.isSet)
      wire['activeSlice'] = this.activeSlice.valueOrNull;
    if (this.approvalSlice.isSet)
      wire['approvalSlice'] = this.approvalSlice.valueOrNull;
    if (this.submitSlice.isSet)
      wire['submitSlice'] = this.submitSlice.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'AgentSessionDocumentUiState',
      'patchKind': 'AgentSessionDocumentUiState',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static AgentSessionDocumentUiStatePatch diff(
    AgentSessionDocumentUiState previous,
    AgentSessionDocumentUiState next,
  ) {
    if (identical(previous, next)) return AgentSessionDocumentUiStatePatch();
    final patch_editDraft = previous.editDraft != next.editDraft
        ? PatchValue<ZorphyPatch<AgentSessionDocument>?>.set(next.editDraft)
        : const PatchValue<ZorphyPatch<AgentSessionDocument>?>.unchanged();
    final patch_activeSlice = previous.activeSlice != next.activeSlice
        ? PatchValue<AsyncSlice<AgentSessionDocument>>.set(next.activeSlice)
        : const PatchValue<AsyncSlice<AgentSessionDocument>>.unchanged();
    final patch_approvalSlice = previous.approvalSlice != next.approvalSlice
        ? PatchValue<AsyncSlice<void>>.set(next.approvalSlice)
        : const PatchValue<AsyncSlice<void>>.unchanged();
    final patch_submitSlice = previous.submitSlice != next.submitSlice
        ? PatchValue<AsyncSlice<void>>.set(next.submitSlice)
        : const PatchValue<AsyncSlice<void>>.unchanged();
    return AgentSessionDocumentUiStatePatch(
      editDraft: patch_editDraft,
      activeSlice: patch_activeSlice,
      approvalSlice: patch_approvalSlice,
      submitSlice: patch_submitSlice,
    );
  }

  static ZorphyBoundaryResult<AgentSessionDocumentUiStatePatch> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    final ops = ZorphyPatchWire.opsOf(raw, '', violations);
    final prefix = ZorphyPatchWire.opsPathOf(raw);
    PatchValue<ZorphyPatch<AgentSessionDocument>?>? editDraftValue;
    if (ops != null && ops.containsKey('editDraft')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['editDraft'],
        '$prefix/editDraft',
        violations,
      );
      editDraftValue = (() {
        if (rawValue == null)
          return PatchValue<ZorphyPatch<AgentSessionDocument>?>.set(null);
        final editDraftDecoded =
            ZorphyPatchWire.as<ZorphyPatch<AgentSessionDocument>>(
              rawValue,
              '$prefix/editDraft',
              violations,
            );
        return editDraftDecoded == null
            ? null
            : PatchValue<ZorphyPatch<AgentSessionDocument>?>.set(
                editDraftDecoded,
              );
      })();
    }
    PatchValue<AsyncSlice<AgentSessionDocument>>? activeSliceValue;
    if (ops != null && ops.containsKey('activeSlice')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['activeSlice'],
        '$prefix/activeSlice',
        violations,
      );
      activeSliceValue = (() {
        final activeSliceDecoded =
            ZorphyPatchWire.as<AsyncSlice<AgentSessionDocument>>(
              rawValue,
              '$prefix/activeSlice',
              violations,
            );
        return activeSliceDecoded == null
            ? null
            : PatchValue<AsyncSlice<AgentSessionDocument>>.set(
                activeSliceDecoded,
              );
      })();
    }
    PatchValue<AsyncSlice<void>>? approvalSliceValue;
    if (ops != null && ops.containsKey('approvalSlice')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['approvalSlice'],
        '$prefix/approvalSlice',
        violations,
      );
      approvalSliceValue = (() {
        final approvalSliceDecoded = ZorphyPatchWire.as<AsyncSlice<void>>(
          rawValue,
          '$prefix/approvalSlice',
          violations,
        );
        return approvalSliceDecoded == null
            ? null
            : PatchValue<AsyncSlice<void>>.set(approvalSliceDecoded);
      })();
    }
    PatchValue<AsyncSlice<void>>? submitSliceValue;
    if (ops != null && ops.containsKey('submitSlice')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['submitSlice'],
        '$prefix/submitSlice',
        violations,
      );
      submitSliceValue = (() {
        final submitSliceDecoded = ZorphyPatchWire.as<AsyncSlice<void>>(
          rawValue,
          '$prefix/submitSlice',
          violations,
        );
        return submitSliceDecoded == null
            ? null
            : PatchValue<AsyncSlice<void>>.set(submitSliceDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentSessionDocumentUiStatePatch>(
        targetType: 'AgentSessionDocumentUiStatePatch',
        violations: violations,
      );
    }
    return BoundaryOk<AgentSessionDocumentUiStatePatch>(
      AgentSessionDocumentUiStatePatch(
        editDraft:
            editDraftValue ??
            const PatchValue<ZorphyPatch<AgentSessionDocument>?>.unchanged(),
        activeSlice:
            activeSliceValue ??
            const PatchValue<AsyncSlice<AgentSessionDocument>>.unchanged(),
        approvalSlice:
            approvalSliceValue ??
            const PatchValue<AsyncSlice<void>>.unchanged(),
        submitSlice:
            submitSliceValue ?? const PatchValue<AsyncSlice<void>>.unchanged(),
      ),
    );
  }
}

class AgentSessionDocumentUiStateMockData {
  AgentSessionDocumentUiStateMockData._();

  static AgentSessionDocumentUiState single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'AgentSessionDocumentUiStateMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    throw UnsupportedError(
      'AgentSessionDocumentUiStateMockData has no seedable value: activeSlice is AsyncSlice<AgentSessionDocument>, which this emitter cannot seed',
    );
  }

  static AgentSessionDocumentUiState? maybeSingle({
    int seed = 0,
    int depth = 0,
  }) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentSessionDocumentUiState> list({int count = 10}) {
    return List<AgentSessionDocumentUiState>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class AgentSessionDocumentUiStateWireFixtures {
  AgentSessionDocumentUiStateWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentSessionDocumentUiStateMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('activeSlice'));
    maps.add(Map<String, Object?>.of(base)..remove('approvalSlice'));
    maps.add(Map<String, Object?>.of(base)..remove('submitSlice'));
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

/// Typed lenses over [AgentSessionDocumentUiState] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentSessionDocumentUiState.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentSessionDocumentUiStateLenses {
  const AgentSessionDocumentUiStateLenses();

  ZorphyLens<AgentSessionDocumentUiState, ZorphyPatch<AgentSessionDocument>?>
  get editDraft =>
      const ZorphyLens<
        AgentSessionDocumentUiState,
        ZorphyPatch<AgentSessionDocument>?
      >(
        path: AgentSessionDocumentUiState.editDraftPointer,
        get: _getEditDraft,
        set: _setEditDraft,
      );

  static ZorphyPatch<AgentSessionDocument>? _getEditDraft(
    AgentSessionDocumentUiState root,
  ) => root.editDraft;

  static AgentSessionDocumentUiState _setEditDraft(
    AgentSessionDocumentUiState root,
    ZorphyPatch<AgentSessionDocument>? value,
  ) => root.copyWith(editDraft: value);

  ZorphyLens<AgentSessionDocumentUiState, AsyncSlice<AgentSessionDocument>>
  get activeSlice =>
      const ZorphyLens<
        AgentSessionDocumentUiState,
        AsyncSlice<AgentSessionDocument>
      >(
        path: AgentSessionDocumentUiState.activeSlicePointer,
        get: _getActiveSlice,
        set: _setActiveSlice,
      );

  static AsyncSlice<AgentSessionDocument> _getActiveSlice(
    AgentSessionDocumentUiState root,
  ) => root.activeSlice;

  static AgentSessionDocumentUiState _setActiveSlice(
    AgentSessionDocumentUiState root,
    AsyncSlice<AgentSessionDocument> value,
  ) => root.copyWith(activeSlice: value);

  ZorphyLens<AgentSessionDocumentUiState, AsyncSlice<void>> get approvalSlice =>
      const ZorphyLens<AgentSessionDocumentUiState, AsyncSlice<void>>(
        path: AgentSessionDocumentUiState.approvalSlicePointer,
        get: _getApprovalSlice,
        set: _setApprovalSlice,
      );

  static AsyncSlice<void> _getApprovalSlice(AgentSessionDocumentUiState root) =>
      root.approvalSlice;

  static AgentSessionDocumentUiState _setApprovalSlice(
    AgentSessionDocumentUiState root,
    AsyncSlice<void> value,
  ) => root.copyWith(approvalSlice: value);

  ZorphyLens<AgentSessionDocumentUiState, AsyncSlice<void>> get submitSlice =>
      const ZorphyLens<AgentSessionDocumentUiState, AsyncSlice<void>>(
        path: AgentSessionDocumentUiState.submitSlicePointer,
        get: _getSubmitSlice,
        set: _setSubmitSlice,
      );

  static AsyncSlice<void> _getSubmitSlice(AgentSessionDocumentUiState root) =>
      root.submitSlice;

  static AgentSessionDocumentUiState _setSubmitSlice(
    AgentSessionDocumentUiState root,
    AsyncSlice<void> value,
  ) => root.copyWith(submitSlice: value);
}
