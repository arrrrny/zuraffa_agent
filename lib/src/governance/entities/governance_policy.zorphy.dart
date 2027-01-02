// dart format width=80
part of 'governance_policy.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class GovernancePolicy
    implements ZorphyEntityBase<String>, ZorphyBoundedWireEncodable {
  GovernancePolicy.fromTrusted({
    required this.id,
    required List<String> toolAllowList,
    required List<String> toolDenyList,
    required Map<String, RiskTier> riskTiers,
    required List<RedactionRule> redactionRules,
    required List<RiskTier> requireApprovalForTiers,
    this.oversizedResultThreshold,
  }) : toolAllowList = List<String>.unmodifiable(toolAllowList),
       toolDenyList = List<String>.unmodifiable(toolDenyList),
       riskTiers = Map<String, RiskTier>.unmodifiable(riskTiers),
       redactionRules = List<RedactionRule>.unmodifiable(redactionRules),
       requireApprovalForTiers = List<RiskTier>.unmodifiable(
         requireApprovalForTiers,
       );

  final String id;

  final List<String> toolAllowList;

  final List<String> toolDenyList;

  final Map<String, RiskTier> riskTiers;

  final List<RedactionRule> redactionRules;

  final List<RiskTier> requireApprovalForTiers;

  final int? oversizedResultThreshold;

  static const GovernancePolicyLenses lenses = GovernancePolicyLenses();

  static const ZorphySingleKeyDescriptor<GovernancePolicy> descriptor =
      _GovernancePolicyDescriptor._();

  static const String idPointer = '/id';

  static const String toolAllowListPointer = '/toolAllowList';

  static const String toolDenyListPointer = '/toolDenyList';

  static const String riskTiersPointer = '/riskTiers';

  static const String redactionRulesPointer = '/redactionRules';

  static const String requireApprovalForTiersPointer =
      '/requireApprovalForTiers';

  static const String oversizedResultThresholdPointer =
      '/oversizedResultThreshold';

  GovernancePolicyCopyWith get copyWith => _GovernancePolicyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GovernancePolicy &&
        this.id == other.id &&
        ZorphyCollections.equals(this.toolAllowList, other.toolAllowList) &&
        ZorphyCollections.equals(this.toolDenyList, other.toolDenyList) &&
        ZorphyCollections.equals(this.riskTiers, other.riskTiers) &&
        ZorphyCollections.equals(this.redactionRules, other.redactionRules) &&
        ZorphyCollections.equals(
          this.requireApprovalForTiers,
          other.requireApprovalForTiers,
        ) &&
        this.oversizedResultThreshold == other.oversizedResultThreshold;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    ZorphyCollections.hash(toolAllowList),
    ZorphyCollections.hash(toolDenyList),
    ZorphyCollections.hash(riskTiers),
    ZorphyCollections.hash(redactionRules),
    ZorphyCollections.hash(requireApprovalForTiers),
    oversizedResultThreshold,
  ]);

  @override
  String toString() =>
      'GovernancePolicy(id: ${id}, toolAllowList: ${toolAllowList}, toolDenyList: ${toolDenyList}, riskTiers: ${riskTiers}, redactionRules: ${redactionRules}, requireApprovalForTiers: ${requireApprovalForTiers}, oversizedResultThreshold: ${oversizedResultThreshold})';

  String get principalKey => id;

  static ZorphyBoundaryResult<GovernancePolicy> fromWire(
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
      return BoundaryErr<GovernancePolicy>(
        targetType: 'GovernancePolicy',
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
          'toolAllowList',
          'toolDenyList',
          'riskTiers',
          'redactionRules',
          'requireApprovalForTiers',
          'oversizedResultThreshold',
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
    final Object? raw_toolAllowList = rawMap['toolAllowList'];
    List<String>? _toolAllowList;
    final list_toolAllowList = _boundaryList(
      raw_toolAllowList,
      toolAllowListPointer,
      violations,
    );
    if (list_toolAllowList != null) {
      final decoded_toolAllowList = <String>[];
      for (var i = 0; i < list_toolAllowList.length; i++) {
        final path_toolAllowList = toolAllowListPointer + '[$i]';
        final element_toolAllowList = _boundaryAs<String>(
          list_toolAllowList[i],
          path_toolAllowList,
          violations,
        );
        if (element_toolAllowList != null) {
          decoded_toolAllowList.add(element_toolAllowList);
        }
      }
      _toolAllowList = decoded_toolAllowList;
    }
    final Object? raw_toolDenyList = rawMap['toolDenyList'];
    List<String>? _toolDenyList;
    final list_toolDenyList = _boundaryList(
      raw_toolDenyList,
      toolDenyListPointer,
      violations,
    );
    if (list_toolDenyList != null) {
      final decoded_toolDenyList = <String>[];
      for (var i = 0; i < list_toolDenyList.length; i++) {
        final path_toolDenyList = toolDenyListPointer + '[$i]';
        final element_toolDenyList = _boundaryAs<String>(
          list_toolDenyList[i],
          path_toolDenyList,
          violations,
        );
        if (element_toolDenyList != null) {
          decoded_toolDenyList.add(element_toolDenyList);
        }
      }
      _toolDenyList = decoded_toolDenyList;
    }
    final Object? raw_riskTiers = rawMap['riskTiers'];
    Map<String, RiskTier>? _riskTiers;
    final map_riskTiers = _boundaryObject(
      raw_riskTiers,
      riskTiersPointer,
      violations,
    );
    if (map_riskTiers != null) {
      final decoded_riskTiers = <String, RiskTier>{};
      for (final entry in map_riskTiers.entries) {
        final path_riskTiers =
            riskTiersPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
        final element_riskTiers = ZorphyPatchWire.enumByName<RiskTier>(
          RiskTier.values,
          map_riskTiers[entry.key],
          path_riskTiers,
          violations,
          mode: mode,
        );
        if (element_riskTiers != null) {
          decoded_riskTiers[entry.key] = element_riskTiers;
        }
      }
      _riskTiers = decoded_riskTiers;
    }
    final Object? raw_redactionRules = rawMap['redactionRules'];
    List<RedactionRule>? _redactionRules;
    final list_redactionRules = _boundaryList(
      raw_redactionRules,
      redactionRulesPointer,
      violations,
    );
    if (list_redactionRules != null) {
      final decoded_redactionRules = <RedactionRule>[];
      for (var i = 0; i < list_redactionRules.length; i++) {
        final path_redactionRules = redactionRulesPointer + '[$i]';
        final element_redactionRules = _boundaryObject(
          list_redactionRules[i],
          path_redactionRules,
          violations,
        );
        if (element_redactionRules != null) {
          RedactionRule.fromWire(
            element_redactionRules,
            mode: mode,
            depth: depth + 1,
            maxDepth: maxDepth,
          ).fold(
            (value) => decoded_redactionRules.add(value),
            (error) => violations.addAll(
              _boundaryPrefix(error.violations, path_redactionRules),
            ),
          );
        }
      }
      _redactionRules = decoded_redactionRules;
    }
    final Object? raw_requireApprovalForTiers =
        rawMap['requireApprovalForTiers'];
    List<RiskTier>? _requireApprovalForTiers;
    final list_requireApprovalForTiers = _boundaryList(
      raw_requireApprovalForTiers,
      requireApprovalForTiersPointer,
      violations,
    );
    if (list_requireApprovalForTiers != null) {
      final decoded_requireApprovalForTiers = <RiskTier>[];
      for (var i = 0; i < list_requireApprovalForTiers.length; i++) {
        final path_requireApprovalForTiers =
            requireApprovalForTiersPointer + '[$i]';
        final element_requireApprovalForTiers =
            ZorphyPatchWire.enumByName<RiskTier>(
              RiskTier.values,
              list_requireApprovalForTiers[i],
              path_requireApprovalForTiers,
              violations,
              mode: mode,
            );
        if (element_requireApprovalForTiers != null) {
          decoded_requireApprovalForTiers.add(element_requireApprovalForTiers);
        }
      }
      _requireApprovalForTiers = decoded_requireApprovalForTiers;
    }
    final Object? raw_oversizedResultThreshold =
        rawMap['oversizedResultThreshold'];
    int? _oversizedResultThreshold;
    if (raw_oversizedResultThreshold != null) {
      _oversizedResultThreshold = _boundaryAs<int>(
        raw_oversizedResultThreshold,
        oversizedResultThresholdPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<GovernancePolicy>(
        targetType: 'GovernancePolicy',
        violations: violations,
      );
    }
    return BoundaryOk<GovernancePolicy>(
      GovernancePolicy.fromTrusted(
        id: _id!,
        toolAllowList: _toolAllowList!,
        toolDenyList: _toolDenyList!,
        riskTiers: _riskTiers!,
        redactionRules: _redactionRules!,
        requireApprovalForTiers: _requireApprovalForTiers!,
        oversizedResultThreshold: _oversizedResultThreshold,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding GovernancePolicy',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['toolAllowList'] = this.toolAllowList;
    map['toolDenyList'] = this.toolDenyList;
    map['riskTiers'] = this.riskTiers.map(
      (key, e) => MapEntry(key, EnumName(e).name),
    );
    map['redactionRules'] = this.redactionRules
        .map((e) => e.toWire(depth: depth + 1, maxDepth: maxDepth))
        .toList();
    map['requireApprovalForTiers'] = this.requireApprovalForTiers
        .map((e) => EnumName(e).name)
        .toList();
    final _oversizedResultThreshold = this.oversizedResultThreshold;
    if (_oversizedResultThreshold != null) {
      map['oversizedResultThreshold'] = _oversizedResultThreshold;
    }
    return map;
  }

  static ZorphyBoundaryResult<GovernancePolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return GovernancePolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [GovernancePolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<GovernancePolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      idPointer => ZorphyLens<GovernancePolicy, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      toolAllowListPointer => ZorphyLens<GovernancePolicy, Object?>(
        path: toolAllowListPointer,
        get: (root) => root.toolAllowList,
        set: (root, value) =>
            root.copyWith(toolAllowList: value as List<String>),
      ),
      toolDenyListPointer => ZorphyLens<GovernancePolicy, Object?>(
        path: toolDenyListPointer,
        get: (root) => root.toolDenyList,
        set: (root, value) =>
            root.copyWith(toolDenyList: value as List<String>),
      ),
      riskTiersPointer => ZorphyLens<GovernancePolicy, Object?>(
        path: riskTiersPointer,
        get: (root) => root.riskTiers,
        set: (root, value) =>
            root.copyWith(riskTiers: value as Map<String, RiskTier>),
      ),
      redactionRulesPointer => ZorphyLens<GovernancePolicy, Object?>(
        path: redactionRulesPointer,
        get: (root) => root.redactionRules,
        set: (root, value) =>
            root.copyWith(redactionRules: value as List<RedactionRule>),
      ),
      requireApprovalForTiersPointer => ZorphyLens<GovernancePolicy, Object?>(
        path: requireApprovalForTiersPointer,
        get: (root) => root.requireApprovalForTiers,
        set: (root, value) =>
            root.copyWith(requireApprovalForTiers: value as List<RiskTier>),
      ),
      oversizedResultThresholdPointer => ZorphyLens<GovernancePolicy, Object?>(
        path: oversizedResultThresholdPointer,
        get: (root) => root.oversizedResultThreshold,
        set: (root, value) =>
            root.copyWith(oversizedResultThreshold: value as int?),
      ),
      _ => null,
    };
  }
}

abstract interface class GovernancePolicyCopyWith {
  GovernancePolicy call({
    String? id,
    List<String>? toolAllowList,
    List<String>? toolDenyList,
    Map<String, RiskTier>? riskTiers,
    List<RedactionRule>? redactionRules,
    List<RiskTier>? requireApprovalForTiers,
    Object? oversizedResultThreshold = _sentinel,
  });
}

final class _GovernancePolicyCopyWith implements GovernancePolicyCopyWith {
  const _GovernancePolicyCopyWith(this._value);

  final GovernancePolicy _value;

  @override
  GovernancePolicy call({
    Object? id,
    Object? toolAllowList,
    Object? toolDenyList,
    Object? riskTiers,
    Object? redactionRules,
    Object? requireApprovalForTiers,
    Object? oversizedResultThreshold = _sentinel,
  }) {
    _value;
    return GovernancePolicy.fromTrusted(
      id: id == null ? _value.id : id as String,
      toolAllowList: toolAllowList == null
          ? _value.toolAllowList
          : toolAllowList as List<String>,
      toolDenyList: toolDenyList == null
          ? _value.toolDenyList
          : toolDenyList as List<String>,
      riskTiers: riskTiers == null
          ? _value.riskTiers
          : riskTiers as Map<String, RiskTier>,
      redactionRules: redactionRules == null
          ? _value.redactionRules
          : redactionRules as List<RedactionRule>,
      requireApprovalForTiers: requireApprovalForTiers == null
          ? _value.requireApprovalForTiers
          : requireApprovalForTiers as List<RiskTier>,
      oversizedResultThreshold:
          _zorphyCopyWithIdentical(oversizedResultThreshold, _sentinel)
          ? _value.oversizedResultThreshold
          : oversizedResultThreshold as int?,
    );
  }
}

final class GovernancePolicyPatch implements ZorphyPatch<GovernancePolicy> {
  GovernancePolicyPatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<List<String>> toolAllowList = const PatchValue.unchanged(),
    PatchValue<List<String>> toolDenyList = const PatchValue.unchanged(),
    PatchValue<Map<String, RiskTier>> riskTiers = const PatchValue.unchanged(),
    PatchValue<List<RedactionRule>> redactionRules =
        const PatchValue.unchanged(),
    PatchValue<List<RiskTier>> requireApprovalForTiers =
        const PatchValue.unchanged(),
    PatchValue<int?> oversizedResultThreshold = const PatchValue.unchanged(),
  }) : id = id,
       toolAllowList = toolAllowList,
       toolDenyList = toolDenyList,
       riskTiers = riskTiers,
       redactionRules = redactionRules,
       requireApprovalForTiers = requireApprovalForTiers,
       oversizedResultThreshold = oversizedResultThreshold;

  final PatchValue<String> id;

  final PatchValue<List<String>> toolAllowList;

  final PatchValue<List<String>> toolDenyList;

  final PatchValue<Map<String, RiskTier>> riskTiers;

  final PatchValue<List<RedactionRule>> redactionRules;

  final PatchValue<List<RiskTier>> requireApprovalForTiers;

  final PatchValue<int?> oversizedResultThreshold;

  GovernancePolicyPatch withId(String value) {
    return GovernancePolicyPatch(
      id: PatchValue.set(value),
      toolAllowList: this.toolAllowList,
      toolDenyList: this.toolDenyList,
      riskTiers: this.riskTiers,
      redactionRules: this.redactionRules,
      requireApprovalForTiers: this.requireApprovalForTiers,
      oversizedResultThreshold: this.oversizedResultThreshold,
    );
  }

  GovernancePolicyPatch withToolAllowList(List<String> value) {
    return GovernancePolicyPatch(
      id: this.id,
      toolAllowList: PatchValue.set(value),
      toolDenyList: this.toolDenyList,
      riskTiers: this.riskTiers,
      redactionRules: this.redactionRules,
      requireApprovalForTiers: this.requireApprovalForTiers,
      oversizedResultThreshold: this.oversizedResultThreshold,
    );
  }

  GovernancePolicyPatch withToolDenyList(List<String> value) {
    return GovernancePolicyPatch(
      id: this.id,
      toolAllowList: this.toolAllowList,
      toolDenyList: PatchValue.set(value),
      riskTiers: this.riskTiers,
      redactionRules: this.redactionRules,
      requireApprovalForTiers: this.requireApprovalForTiers,
      oversizedResultThreshold: this.oversizedResultThreshold,
    );
  }

  GovernancePolicyPatch withRiskTiers(Map<String, RiskTier> value) {
    return GovernancePolicyPatch(
      id: this.id,
      toolAllowList: this.toolAllowList,
      toolDenyList: this.toolDenyList,
      riskTiers: PatchValue.set(value),
      redactionRules: this.redactionRules,
      requireApprovalForTiers: this.requireApprovalForTiers,
      oversizedResultThreshold: this.oversizedResultThreshold,
    );
  }

  GovernancePolicyPatch withRedactionRules(List<RedactionRule> value) {
    return GovernancePolicyPatch(
      id: this.id,
      toolAllowList: this.toolAllowList,
      toolDenyList: this.toolDenyList,
      riskTiers: this.riskTiers,
      redactionRules: PatchValue.set(value),
      requireApprovalForTiers: this.requireApprovalForTiers,
      oversizedResultThreshold: this.oversizedResultThreshold,
    );
  }

  GovernancePolicyPatch withRequireApprovalForTiers(List<RiskTier> value) {
    return GovernancePolicyPatch(
      id: this.id,
      toolAllowList: this.toolAllowList,
      toolDenyList: this.toolDenyList,
      riskTiers: this.riskTiers,
      redactionRules: this.redactionRules,
      requireApprovalForTiers: PatchValue.set(value),
      oversizedResultThreshold: this.oversizedResultThreshold,
    );
  }

  GovernancePolicyPatch withOversizedResultThreshold(int? value) {
    return GovernancePolicyPatch(
      id: this.id,
      toolAllowList: this.toolAllowList,
      toolDenyList: this.toolDenyList,
      riskTiers: this.riskTiers,
      redactionRules: this.redactionRules,
      requireApprovalForTiers: this.requireApprovalForTiers,
      oversizedResultThreshold: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged &&
        toolAllowList.isUnchanged &&
        toolDenyList.isUnchanged &&
        riskTiers.isUnchanged &&
        redactionRules.isUnchanged &&
        requireApprovalForTiers.isUnchanged &&
        oversizedResultThreshold.isUnchanged;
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
            ? GovernancePolicy.idPointer
            : '${GovernancePolicy.idPointer}$pointer',
      );
    }
    for (final pointer in this.toolAllowList.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? GovernancePolicy.toolAllowListPointer
            : '${GovernancePolicy.toolAllowListPointer}$pointer',
      );
    }
    for (final pointer in this.toolDenyList.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? GovernancePolicy.toolDenyListPointer
            : '${GovernancePolicy.toolDenyListPointer}$pointer',
      );
    }
    for (final pointer in this.riskTiers.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? GovernancePolicy.riskTiersPointer
            : '${GovernancePolicy.riskTiersPointer}$pointer',
      );
    }
    for (final pointer in this.redactionRules.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? GovernancePolicy.redactionRulesPointer
            : '${GovernancePolicy.redactionRulesPointer}$pointer',
      );
    }
    for (final pointer in this.requireApprovalForTiers.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? GovernancePolicy.requireApprovalForTiersPointer
            : '${GovernancePolicy.requireApprovalForTiersPointer}$pointer',
      );
    }
    for (final pointer in this.oversizedResultThreshold.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? GovernancePolicy.oversizedResultThresholdPointer
            : '${GovernancePolicy.oversizedResultThresholdPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  GovernancePolicy apply(covariant GovernancePolicy target) {
    if (isEmpty) return target;
    return target.copyWith(
      id: this.id.isUnchanged ? target.id : this.id.valueOrNull,
      toolAllowList: this.toolAllowList.isUnchanged
          ? target.toolAllowList
          : this.toolAllowList.valueOrNull,
      toolDenyList: this.toolDenyList.isUnchanged
          ? target.toolDenyList
          : this.toolDenyList.valueOrNull,
      riskTiers: this.riskTiers.isUnchanged
          ? target.riskTiers
          : this.riskTiers.isDelta
          ? this.riskTiers.deltaOrNull!.apply(target.riskTiers)
          : this.riskTiers.valueOrNull,
      redactionRules: this.redactionRules.isUnchanged
          ? target.redactionRules
          : this.redactionRules.valueOrNull,
      requireApprovalForTiers: this.requireApprovalForTiers.isUnchanged
          ? target.requireApprovalForTiers
          : this.requireApprovalForTiers.valueOrNull,
      oversizedResultThreshold: this.oversizedResultThreshold.isUnchanged
          ? target.oversizedResultThreshold
          : this.oversizedResultThreshold.valueOrNull,
    );
  }

  @override
  GovernancePolicyPatch compose(ZorphyPatch<GovernancePolicy> next) {
    if (next.isEmpty) return this;
    if (next is! GovernancePolicyPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'GovernancePolicyPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return GovernancePolicyPatch(
      id: next.id.isUnchanged ? this.id : next.id,
      toolAllowList: next.toolAllowList.isUnchanged
          ? this.toolAllowList
          : next.toolAllowList,
      toolDenyList: next.toolDenyList.isUnchanged
          ? this.toolDenyList
          : next.toolDenyList,
      riskTiers: next.riskTiers.isUnchanged
          ? this.riskTiers
          : next.riskTiers.isSet
          ? next.riskTiers
          : this.riskTiers.isUnchanged
          ? next.riskTiers
          : this.riskTiers.isDelta
          ? PatchValue.delta(
              this.riskTiers.deltaOrNull!.compose(next.riskTiers.deltaOrNull!),
            )
          : PatchValue.set(
              next.riskTiers.deltaOrNull!.apply(this.riskTiers.valueOrNull!),
            ),
      redactionRules: next.redactionRules.isUnchanged
          ? this.redactionRules
          : next.redactionRules,
      requireApprovalForTiers: next.requireApprovalForTiers.isUnchanged
          ? this.requireApprovalForTiers
          : next.requireApprovalForTiers,
      oversizedResultThreshold: next.oversizedResultThreshold.isUnchanged
          ? this.oversizedResultThreshold
          : next.oversizedResultThreshold,
    );
  }

  @override
  GovernancePolicyPatch invert(GovernancePolicy before) {
    return GovernancePolicyPatch(
      id: this.id.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.id),
      toolAllowList: this.toolAllowList.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.toolAllowList),
      toolDenyList: this.toolDenyList.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.toolDenyList),
      riskTiers: this.riskTiers.isUnchanged
          ? const PatchValue.unchanged()
          : this.riskTiers.isDelta
          ? PatchValue.delta(
              this.riskTiers.deltaOrNull!.invert(before.riskTiers),
            )
          : PatchValue.set(before.riskTiers),
      redactionRules: this.redactionRules.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.redactionRules),
      requireApprovalForTiers: this.requireApprovalForTiers.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.requireApprovalForTiers),
      oversizedResultThreshold: this.oversizedResultThreshold.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.oversizedResultThreshold),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.id.isSet) wire['id'] = this.id.valueOrNull;
    if (this.toolAllowList.isSet)
      wire['toolAllowList'] = this.toolAllowList.valueOrNull
          ?.map((element) => element)
          .toList();
    if (this.toolDenyList.isSet)
      wire['toolDenyList'] = this.toolDenyList.valueOrNull
          ?.map((element) => element)
          .toList();
    if (this.riskTiers.isSet)
      wire['riskTiers'] = this.riskTiers.valueOrNull?.map(
        (key, value) => MapEntry(key, EnumName(value).name),
      );
    if (this.riskTiers.isDelta)
      wire['riskTiers'] =
          (this.riskTiers.deltaOrNull! as MapPatchDelta<String, RiskTier>)
              .mapEntries(
                key: (key) => key,
                value: (value) => EnumName(value).name,
              )
              .toWireSteps();
    if (this.redactionRules.isSet)
      wire['redactionRules'] = this.redactionRules.valueOrNull
          ?.map((element) => element.toWire())
          .toList();
    if (this.requireApprovalForTiers.isSet)
      wire['requireApprovalForTiers'] = this.requireApprovalForTiers.valueOrNull
          ?.map((element) => EnumName(element).name)
          .toList();
    if (this.oversizedResultThreshold.isSet)
      wire['oversizedResultThreshold'] =
          this.oversizedResultThreshold.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'GovernancePolicy',
      'patchKind': 'GovernancePolicy',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static GovernancePolicyPatch diff(
    GovernancePolicy previous,
    GovernancePolicy next,
  ) {
    if (identical(previous, next)) return GovernancePolicyPatch();
    final patch_id = previous.id != next.id
        ? PatchValue<String>.set(next.id)
        : const PatchValue<String>.unchanged();
    final patch_toolAllowList =
        !zorphyCollectionEquals(previous.toolAllowList, next.toolAllowList)
        ? PatchValue<List<String>>.set(next.toolAllowList)
        : const PatchValue<List<String>>.unchanged();
    final patch_toolDenyList =
        !zorphyCollectionEquals(previous.toolDenyList, next.toolDenyList)
        ? PatchValue<List<String>>.set(next.toolDenyList)
        : const PatchValue<List<String>>.unchanged();
    final patch_riskTiers =
        !zorphyCollectionEquals(previous.riskTiers, next.riskTiers)
        ? PatchValue<Map<String, RiskTier>>.delta(
            MapPatchDelta.diff(previous.riskTiers, next.riskTiers),
          )
        : const PatchValue<Map<String, RiskTier>>.unchanged();
    final patch_redactionRules =
        !zorphyCollectionEquals(previous.redactionRules, next.redactionRules)
        ? PatchValue<List<RedactionRule>>.set(next.redactionRules)
        : const PatchValue<List<RedactionRule>>.unchanged();
    final patch_requireApprovalForTiers =
        !zorphyCollectionEquals(
          previous.requireApprovalForTiers,
          next.requireApprovalForTiers,
        )
        ? PatchValue<List<RiskTier>>.set(next.requireApprovalForTiers)
        : const PatchValue<List<RiskTier>>.unchanged();
    final patch_oversizedResultThreshold =
        previous.oversizedResultThreshold != next.oversizedResultThreshold
        ? PatchValue<int?>.set(next.oversizedResultThreshold)
        : const PatchValue<int?>.unchanged();
    return GovernancePolicyPatch(
      id: patch_id,
      toolAllowList: patch_toolAllowList,
      toolDenyList: patch_toolDenyList,
      riskTiers: patch_riskTiers,
      redactionRules: patch_redactionRules,
      requireApprovalForTiers: patch_requireApprovalForTiers,
      oversizedResultThreshold: patch_oversizedResultThreshold,
    );
  }

  static ZorphyBoundaryResult<GovernancePolicyPatch> fromWire(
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
    PatchValue<List<String>>? toolAllowListValue;
    if (ops != null && ops.containsKey('toolAllowList')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['toolAllowList'],
        '$prefix/toolAllowList',
        violations,
      );
      toolAllowListValue = (() {
        final toolAllowListDecoded = ZorphyPatchWire.listValue<String>(
          rawValue,
          '$prefix/toolAllowList',
          violations,
          (element, elementPath, violations) =>
              ZorphyPatchWire.as<String>(element, elementPath, violations),
        );
        return toolAllowListDecoded == null
            ? null
            : PatchValue<List<String>>.set(toolAllowListDecoded);
      })();
    }
    PatchValue<List<String>>? toolDenyListValue;
    if (ops != null && ops.containsKey('toolDenyList')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['toolDenyList'],
        '$prefix/toolDenyList',
        violations,
      );
      toolDenyListValue = (() {
        final toolDenyListDecoded = ZorphyPatchWire.listValue<String>(
          rawValue,
          '$prefix/toolDenyList',
          violations,
          (element, elementPath, violations) =>
              ZorphyPatchWire.as<String>(element, elementPath, violations),
        );
        return toolDenyListDecoded == null
            ? null
            : PatchValue<List<String>>.set(toolDenyListDecoded);
      })();
    }
    PatchValue<Map<String, RiskTier>>? riskTiersValue;
    if (ops != null && ops.containsKey('riskTiers')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['riskTiers'],
        '$prefix/riskTiers',
        violations,
      );
      riskTiersValue = (() {
        if (rawValue is Map) {
          final decoded = ZorphyPatchWire.mapValue<String, RiskTier>(
            rawValue,
            '$prefix/riskTiers',
            violations,
            decodeKey: (key, keyPath, violations) =>
                ZorphyPatchWire.as<String>(key, keyPath, violations),
            decodeValue: (entry, entryPath, violations) =>
                ZorphyPatchWire.enumByName<RiskTier>(
                  RiskTier.values,
                  entry,
                  entryPath,
                  violations,
                  mode: mode,
                ),
          );
          return decoded == null
              ? null
              : PatchValue<Map<String, RiskTier>>.set(decoded);
        }
        if (rawValue is List) {
          final decoded = ZorphyPatchWire.mapDelta<String, RiskTier>(
            rawValue,
            '$prefix/riskTiers',
            violations,
            decodeKey: (key, keyPath, violations) =>
                ZorphyPatchWire.as<String>(key, keyPath, violations),
            decodeValue: (entry, entryPath, violations) =>
                ZorphyPatchWire.enumByName<RiskTier>(
                  RiskTier.values,
                  entry,
                  entryPath,
                  violations,
                  mode: mode,
                ),
          );
          return decoded == null
              ? null
              : PatchValue<Map<String, RiskTier>>.delta(decoded);
        }
        violations.add(
          FieldViolation(
            path: '$prefix/riskTiers',
            expected: 'Map<Object?, Object?> or a map delta',
            actual: ZorphyPatchWire.describe(rawValue),
          ),
        );
        return null;
      })();
    }
    PatchValue<List<RedactionRule>>? redactionRulesValue;
    if (ops != null && ops.containsKey('redactionRules')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['redactionRules'],
        '$prefix/redactionRules',
        violations,
      );
      redactionRulesValue = (() {
        final redactionRulesDecoded = ZorphyPatchWire.listValue<RedactionRule>(
          rawValue,
          '$prefix/redactionRules',
          violations,
          (element, elementPath, violations) => (() {
            final map = ZorphyPatchWire.asObject(
              element,
              elementPath,
              violations,
            );
            return map == null
                ? null
                : RedactionRule.fromWire(
                    map,
                    mode: mode,
                    maxDepth: maxDepth,
                    depth: (depth) + 1,
                  ).fold<RedactionRule?>((decoded) => decoded, (error) {
                    violations.addAll(
                      ZorphyPatchWire.prefix(error.violations, elementPath),
                    );
                    return null;
                  });
          })(),
        );
        return redactionRulesDecoded == null
            ? null
            : PatchValue<List<RedactionRule>>.set(redactionRulesDecoded);
      })();
    }
    PatchValue<List<RiskTier>>? requireApprovalForTiersValue;
    if (ops != null && ops.containsKey('requireApprovalForTiers')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['requireApprovalForTiers'],
        '$prefix/requireApprovalForTiers',
        violations,
      );
      requireApprovalForTiersValue = (() {
        final requireApprovalForTiersDecoded =
            ZorphyPatchWire.listValue<RiskTier>(
              rawValue,
              '$prefix/requireApprovalForTiers',
              violations,
              (element, elementPath, violations) =>
                  ZorphyPatchWire.enumByName<RiskTier>(
                    RiskTier.values,
                    element,
                    elementPath,
                    violations,
                    mode: mode,
                  ),
            );
        return requireApprovalForTiersDecoded == null
            ? null
            : PatchValue<List<RiskTier>>.set(requireApprovalForTiersDecoded);
      })();
    }
    PatchValue<int?>? oversizedResultThresholdValue;
    if (ops != null && ops.containsKey('oversizedResultThreshold')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['oversizedResultThreshold'],
        '$prefix/oversizedResultThreshold',
        violations,
      );
      oversizedResultThresholdValue = (() {
        if (rawValue == null) return PatchValue<int?>.set(null);
        final oversizedResultThresholdDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/oversizedResultThreshold',
          violations,
        );
        return oversizedResultThresholdDecoded == null
            ? null
            : PatchValue<int?>.set(oversizedResultThresholdDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<GovernancePolicyPatch>(
        targetType: 'GovernancePolicyPatch',
        violations: violations,
      );
    }
    return BoundaryOk<GovernancePolicyPatch>(
      GovernancePolicyPatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        toolAllowList:
            toolAllowListValue ?? const PatchValue<List<String>>.unchanged(),
        toolDenyList:
            toolDenyListValue ?? const PatchValue<List<String>>.unchanged(),
        riskTiers:
            riskTiersValue ??
            const PatchValue<Map<String, RiskTier>>.unchanged(),
        redactionRules:
            redactionRulesValue ??
            const PatchValue<List<RedactionRule>>.unchanged(),
        requireApprovalForTiers:
            requireApprovalForTiersValue ??
            const PatchValue<List<RiskTier>>.unchanged(),
        oversizedResultThreshold:
            oversizedResultThresholdValue ?? const PatchValue<int?>.unchanged(),
      ),
    );
  }
}

class GovernancePolicyMockData {
  GovernancePolicyMockData._();

  static GovernancePolicy single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'GovernancePolicyMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return GovernancePolicy.fromTrusted(
      id: 'id-${seed}',
      toolAllowList: ['toolallowlist-${seed}'],
      toolDenyList: ['tooldenylist-${seed}'],
      riskTiers: {
        'risktiers-${seed}': RiskTier.values[seed % RiskTier.values.length],
      },
      redactionRules: [
        ?RedactionRuleMockData.maybeSingle(seed: seed, depth: depth + 1),
      ],
      requireApprovalForTiers: [RiskTier.values[seed % RiskTier.values.length]],
      oversizedResultThreshold: seed % 97 + 7,
    );
  }

  static GovernancePolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<GovernancePolicy> list({int count = 10}) {
    return List<GovernancePolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }

  static GovernancePolicyPatch samplePatch() {
    var patch = GovernancePolicyPatch();
    patch = patch.withId('id-${0}');
    patch = patch.withToolAllowList(['toolallowlist-${0}']);
    patch = patch.withToolDenyList(['tooldenylist-${0}']);
    patch = patch.withRiskTiers({
      'risktiers-${0}': RiskTier.values[0 % RiskTier.values.length],
    });
    patch = patch.withRedactionRules([
      ?RedactionRuleMockData.maybeSingle(seed: 0, depth: 1),
    ]);
    patch = patch.withRequireApprovalForTiers([
      RiskTier.values[0 % RiskTier.values.length],
    ]);
    patch = patch.withOversizedResultThreshold(0 % 97 + 7);
    return patch;
  }
}

class GovernancePolicyWireFixtures {
  GovernancePolicyWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return GovernancePolicyMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('toolAllowList'));
    maps.add(Map<String, Object?>.of(base)..['toolAllowList'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..remove('toolDenyList'));
    maps.add(Map<String, Object?>.of(base)..['toolDenyList'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..remove('riskTiers'));
    maps.add(Map<String, Object?>.of(base)..['riskTiers'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..remove('redactionRules'));
    maps.add(Map<String, Object?>.of(base)..['redactionRules'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..remove('requireApprovalForTiers'));
    maps.add(
      Map<String, Object?>.of(base)..['requireApprovalForTiers'] = 'not-a-list',
    );
    maps.add(
      Map<String, Object?>.of(base)
        ..['oversizedResultThreshold'] = 'not-an-int',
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

/// Typed lenses over [GovernancePolicy] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `GovernancePolicy.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class GovernancePolicyLenses {
  const GovernancePolicyLenses();

  ZorphyLens<GovernancePolicy, String> get id =>
      const ZorphyLens<GovernancePolicy, String>(
        path: GovernancePolicy.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(GovernancePolicy root) => root.id;

  static GovernancePolicy _setId(GovernancePolicy root, String value) =>
      root.copyWith(id: value);

  ZorphyLens<GovernancePolicy, List<String>> get toolAllowList =>
      const ZorphyLens<GovernancePolicy, List<String>>(
        path: GovernancePolicy.toolAllowListPointer,
        get: _getToolAllowList,
        set: _setToolAllowList,
      );

  static List<String> _getToolAllowList(GovernancePolicy root) =>
      root.toolAllowList;

  static GovernancePolicy _setToolAllowList(
    GovernancePolicy root,
    List<String> value,
  ) => root.copyWith(toolAllowList: value);

  ZorphyLens<GovernancePolicy, List<String>> get toolDenyList =>
      const ZorphyLens<GovernancePolicy, List<String>>(
        path: GovernancePolicy.toolDenyListPointer,
        get: _getToolDenyList,
        set: _setToolDenyList,
      );

  static List<String> _getToolDenyList(GovernancePolicy root) =>
      root.toolDenyList;

  static GovernancePolicy _setToolDenyList(
    GovernancePolicy root,
    List<String> value,
  ) => root.copyWith(toolDenyList: value);

  ZorphyLens<GovernancePolicy, Map<String, RiskTier>> get riskTiers =>
      const ZorphyLens<GovernancePolicy, Map<String, RiskTier>>(
        path: GovernancePolicy.riskTiersPointer,
        get: _getRiskTiers,
        set: _setRiskTiers,
      );

  static Map<String, RiskTier> _getRiskTiers(GovernancePolicy root) =>
      root.riskTiers;

  static GovernancePolicy _setRiskTiers(
    GovernancePolicy root,
    Map<String, RiskTier> value,
  ) => root.copyWith(riskTiers: value);

  ZorphyLens<GovernancePolicy, List<RedactionRule>> get redactionRules =>
      const ZorphyLens<GovernancePolicy, List<RedactionRule>>(
        path: GovernancePolicy.redactionRulesPointer,
        get: _getRedactionRules,
        set: _setRedactionRules,
      );

  static List<RedactionRule> _getRedactionRules(GovernancePolicy root) =>
      root.redactionRules;

  static GovernancePolicy _setRedactionRules(
    GovernancePolicy root,
    List<RedactionRule> value,
  ) => root.copyWith(redactionRules: value);

  ZorphyLens<GovernancePolicy, List<RiskTier>> get requireApprovalForTiers =>
      const ZorphyLens<GovernancePolicy, List<RiskTier>>(
        path: GovernancePolicy.requireApprovalForTiersPointer,
        get: _getRequireApprovalForTiers,
        set: _setRequireApprovalForTiers,
      );

  static List<RiskTier> _getRequireApprovalForTiers(GovernancePolicy root) =>
      root.requireApprovalForTiers;

  static GovernancePolicy _setRequireApprovalForTiers(
    GovernancePolicy root,
    List<RiskTier> value,
  ) => root.copyWith(requireApprovalForTiers: value);

  ZorphyLens<GovernancePolicy, int?> get oversizedResultThreshold =>
      const ZorphyLens<GovernancePolicy, int?>(
        path: GovernancePolicy.oversizedResultThresholdPointer,
        get: _getOversizedResultThreshold,
        set: _setOversizedResultThreshold,
      );

  static int? _getOversizedResultThreshold(GovernancePolicy root) =>
      root.oversizedResultThreshold;

  static GovernancePolicy _setOversizedResultThreshold(
    GovernancePolicy root,
    int? value,
  ) => root.copyWith(oversizedResultThreshold: value);
}

/// Typed field descriptors over [GovernancePolicy] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `GovernancePolicyFields.all`.
abstract final class GovernancePolicyFields {
  static const ZorphyField<GovernancePolicy, String> id =
      ZorphyField<GovernancePolicy, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: GovernancePolicy.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<GovernancePolicy, List<String>> toolAllowList =
      ZorphyField<GovernancePolicy, List<String>>(
        name: 'toolAllowList',
        jsonKey: 'toolAllowList',
        pointer: GovernancePolicy.toolAllowListPointer,
        get: _getToolAllowList,
        set: _setToolAllowList,
      );

  static const ZorphyField<GovernancePolicy, List<String>> toolDenyList =
      ZorphyField<GovernancePolicy, List<String>>(
        name: 'toolDenyList',
        jsonKey: 'toolDenyList',
        pointer: GovernancePolicy.toolDenyListPointer,
        get: _getToolDenyList,
        set: _setToolDenyList,
      );

  static const ZorphyField<GovernancePolicy, Map<String, RiskTier>> riskTiers =
      ZorphyField<GovernancePolicy, Map<String, RiskTier>>(
        name: 'riskTiers',
        jsonKey: 'riskTiers',
        pointer: GovernancePolicy.riskTiersPointer,
        get: _getRiskTiers,
        set: _setRiskTiers,
      );

  static const ZorphyField<GovernancePolicy, List<RedactionRule>>
  redactionRules = ZorphyField<GovernancePolicy, List<RedactionRule>>(
    name: 'redactionRules',
    jsonKey: 'redactionRules',
    pointer: GovernancePolicy.redactionRulesPointer,
    get: _getRedactionRules,
    set: _setRedactionRules,
  );

  static const ZorphyField<GovernancePolicy, List<RiskTier>>
  requireApprovalForTiers = ZorphyField<GovernancePolicy, List<RiskTier>>(
    name: 'requireApprovalForTiers',
    jsonKey: 'requireApprovalForTiers',
    pointer: GovernancePolicy.requireApprovalForTiersPointer,
    get: _getRequireApprovalForTiers,
    set: _setRequireApprovalForTiers,
  );

  static const ZorphyField<GovernancePolicy, int?> oversizedResultThreshold =
      ZorphyField<GovernancePolicy, int?>(
        name: 'oversizedResultThreshold',
        jsonKey: 'oversizedResultThreshold',
        pointer: GovernancePolicy.oversizedResultThresholdPointer,
        get: _getOversizedResultThreshold,
        set: _setOversizedResultThreshold,
      );

  static final List<ZorphyField<GovernancePolicy, Object?>> all =
      List.unmodifiable([
        id.asObject,
        toolAllowList.asObject,
        toolDenyList.asObject,
        riskTiers.asObject,
        redactionRules.asObject,
        requireApprovalForTiers.asObject,
        oversizedResultThreshold.asObject,
      ]);

  static String _getId(GovernancePolicy root) => root.id;

  static GovernancePolicy _setId(GovernancePolicy root, String value) =>
      root.copyWith(id: value);

  static List<String> _getToolAllowList(GovernancePolicy root) =>
      root.toolAllowList;

  static GovernancePolicy _setToolAllowList(
    GovernancePolicy root,
    List<String> value,
  ) => root.copyWith(toolAllowList: value);

  static List<String> _getToolDenyList(GovernancePolicy root) =>
      root.toolDenyList;

  static GovernancePolicy _setToolDenyList(
    GovernancePolicy root,
    List<String> value,
  ) => root.copyWith(toolDenyList: value);

  static Map<String, RiskTier> _getRiskTiers(GovernancePolicy root) =>
      root.riskTiers;

  static GovernancePolicy _setRiskTiers(
    GovernancePolicy root,
    Map<String, RiskTier> value,
  ) => root.copyWith(riskTiers: value);

  static List<RedactionRule> _getRedactionRules(GovernancePolicy root) =>
      root.redactionRules;

  static GovernancePolicy _setRedactionRules(
    GovernancePolicy root,
    List<RedactionRule> value,
  ) => root.copyWith(redactionRules: value);

  static List<RiskTier> _getRequireApprovalForTiers(GovernancePolicy root) =>
      root.requireApprovalForTiers;

  static GovernancePolicy _setRequireApprovalForTiers(
    GovernancePolicy root,
    List<RiskTier> value,
  ) => root.copyWith(requireApprovalForTiers: value);

  static int? _getOversizedResultThreshold(GovernancePolicy root) =>
      root.oversizedResultThreshold;

  static GovernancePolicy _setOversizedResultThreshold(
    GovernancePolicy root,
    int? value,
  ) => root.copyWith(oversizedResultThreshold: value);
}

/// The reflection-free descriptor for [GovernancePolicy] (issue #251).
final class _GovernancePolicyDescriptor
    implements
        ZorphySingleKeyDescriptor<GovernancePolicy>,
        ZorphyPatchWireDecodable<GovernancePolicy>,
        ZorphyKeyMapDigestible<GovernancePolicy>,
        ZorphySingleKeyDigestible<GovernancePolicy> {
  const _GovernancePolicyDescriptor._();

  static final List<ZorphyDescriptorField<GovernancePolicy, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<GovernancePolicy, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    )),
    (ZorphyDescriptorField<GovernancePolicy, Object?>(
      'toolAllowList',
      (entity) => entity.toolAllowList,
      (entity, value) => entity.copyWith(toolAllowList: value as List<String>),
    )),
    (ZorphyDescriptorField<GovernancePolicy, Object?>(
      'toolDenyList',
      (entity) => entity.toolDenyList,
      (entity, value) => entity.copyWith(toolDenyList: value as List<String>),
    )),
    (ZorphyDescriptorField<GovernancePolicy, Object?>(
      'riskTiers',
      (entity) => entity.riskTiers,
      (entity, value) =>
          entity.copyWith(riskTiers: value as Map<String, RiskTier>),
    )),
    (ZorphyDescriptorField<GovernancePolicy, Object?>(
      'redactionRules',
      (entity) => entity.redactionRules,
      (entity, value) =>
          entity.copyWith(redactionRules: value as List<RedactionRule>),
    )),
    (ZorphyDescriptorField<GovernancePolicy, Object?>(
      'requireApprovalForTiers',
      (entity) => entity.requireApprovalForTiers,
      (entity, value) =>
          entity.copyWith(requireApprovalForTiers: value as List<RiskTier>),
    )),
    (ZorphyDescriptorField<GovernancePolicy, Object?>(
      'oversizedResultThreshold',
      (entity) => entity.oversizedResultThreshold,
      (entity, value) =>
          entity.copyWith(oversizedResultThreshold: value as int?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    GovernancePolicy.idPointer,
    GovernancePolicy.toolAllowListPointer,
    GovernancePolicy.toolDenyListPointer,
    GovernancePolicy.riskTiersPointer,
    GovernancePolicy.redactionRulesPointer,
    GovernancePolicy.requireApprovalForTiersPointer,
    GovernancePolicy.oversizedResultThresholdPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    GovernancePolicy.idPointer,
    GovernancePolicy.toolAllowListPointer,
    GovernancePolicy.toolDenyListPointer,
    GovernancePolicy.riskTiersPointer,
    GovernancePolicy.redactionRulesPointer,
    GovernancePolicy.requireApprovalForTiersPointer,
    GovernancePolicy.oversizedResultThresholdPointer,
  ];

  String get typeName {
    return 'GovernancePolicy';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<ZorphyDescriptorField<GovernancePolicy, Object?>>
  get principalKeyFields {
    return [
      ZorphyDescriptorField<GovernancePolicy, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
    ];
  }

  ZorphyDescriptorField<GovernancePolicy, Object?> get principalKeyField {
    return principalKeyFields.single;
  }

  Map<String, Object?> encodeKey(GovernancePolicy entity) {
    return <String, Object?>{'id': entity.id};
  }

  ZorphyBoundaryResult<void> validateKey(GovernancePolicy entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'GovernancePolicy',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(GovernancePolicy entity) {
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

  Object? keyComponent(GovernancePolicy entity, String field) {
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
          path: GovernancePolicy.idPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'GovernancePolicy',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk(c0 as String);
  }

  List<ZorphyDescriptorField<GovernancePolicy, Object?>> get fields {
    return [
      ZorphyDescriptorField<GovernancePolicy, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      ZorphyDescriptorField<GovernancePolicy, Object?>(
        'toolAllowList',
        (entity) => entity.toolAllowList,
        (entity, value) =>
            entity.copyWith(toolAllowList: value as List<String>),
      ),
      ZorphyDescriptorField<GovernancePolicy, Object?>(
        'toolDenyList',
        (entity) => entity.toolDenyList,
        (entity, value) => entity.copyWith(toolDenyList: value as List<String>),
      ),
      ZorphyDescriptorField<GovernancePolicy, Object?>(
        'riskTiers',
        (entity) => entity.riskTiers,
        (entity, value) =>
            entity.copyWith(riskTiers: value as Map<String, RiskTier>),
      ),
      ZorphyDescriptorField<GovernancePolicy, Object?>(
        'redactionRules',
        (entity) => entity.redactionRules,
        (entity, value) =>
            entity.copyWith(redactionRules: value as List<RedactionRule>),
      ),
      ZorphyDescriptorField<GovernancePolicy, Object?>(
        'requireApprovalForTiers',
        (entity) => entity.requireApprovalForTiers,
        (entity, value) =>
            entity.copyWith(requireApprovalForTiers: value as List<RiskTier>),
      ),
      ZorphyDescriptorField<GovernancePolicy, Object?>(
        'oversizedResultThreshold',
        (entity) => entity.oversizedResultThreshold,
        (entity, value) =>
            entity.copyWith(oversizedResultThreshold: value as int?),
      ),
    ];
  }

  List<ZorphyIndex<GovernancePolicy>> get indexes {
    return const <ZorphyIndex<GovernancePolicy>>[];
  }

  ZorphyPatch<GovernancePolicy> diff(
    GovernancePolicy previous,
    GovernancePolicy next,
  ) {
    return GovernancePolicyPatch.diff(previous, next);
  }

  GovernancePolicy applyPatch(
    GovernancePolicy entity,
    ZorphyPatch<GovernancePolicy> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(GovernancePolicy entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<GovernancePolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return GovernancePolicy.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<GovernancePolicy>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return GovernancePolicyPatch.fromWire(raw)
        .fold<ZorphyBoundaryResult<ZorphyPatch<GovernancePolicy>>>(
          (value) => BoundaryOk<ZorphyPatch<GovernancePolicy>>(value),
          (error) => BoundaryErr<ZorphyPatch<GovernancePolicy>>(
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

  Object principalKeyOf(GovernancePolicy entity) {
    return entity.id;
  }

  ZorphyDescriptorField<GovernancePolicy, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  Set<String> conflictingPaths(
    ZorphyPatch<GovernancePolicy> a,
    ZorphyPatch<GovernancePolicy> b,
  ) {
    return a.conflictingPaths(b);
  }

  ZorphyPatch<GovernancePolicy> composePatches(
    ZorphyPatch<GovernancePolicy> base,
    ZorphyPatch<GovernancePolicy> next,
  ) {
    return base.compose(next);
  }

  static ZorphyDescriptorField<GovernancePolicy, Object?>? _descriptorByPointer(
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
