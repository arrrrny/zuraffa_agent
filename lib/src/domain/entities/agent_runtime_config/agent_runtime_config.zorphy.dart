// dart format width=80
part of 'agent_runtime_config.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class AgentRuntimeConfig
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  AgentRuntimeConfig.fromTrusted({
    required this.modelProvider,
    required this.modelId,
    this.systemPrompt,
    this.thinkingLevel,
    required List<String> toolNames,
    this.market,
  }) : toolNames = List<String>.unmodifiable(toolNames);

  final String modelProvider;

  final String modelId;

  final String? systemPrompt;

  final String? thinkingLevel;

  final List<String> toolNames;

  final ZfaMarketContext? market;

  static const AgentRuntimeConfigLenses lenses = AgentRuntimeConfigLenses();

  static const String modelProviderPointer = '/modelProvider';

  static const String modelIdPointer = '/modelId';

  static const String systemPromptPointer = '/systemPrompt';

  static const String thinkingLevelPointer = '/thinkingLevel';

  static const String toolNamesPointer = '/toolNames';

  static const String marketPointer = '/market';

  AgentRuntimeConfigCopyWith get copyWith => _AgentRuntimeConfigCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AgentRuntimeConfig &&
        this.modelProvider == other.modelProvider &&
        this.modelId == other.modelId &&
        this.systemPrompt == other.systemPrompt &&
        this.thinkingLevel == other.thinkingLevel &&
        ZorphyCollections.equals(this.toolNames, other.toolNames) &&
        this.market == other.market;
  }

  @override
  int get hashCode => Object.hashAll([
    modelProvider,
    modelId,
    systemPrompt,
    thinkingLevel,
    ZorphyCollections.hash(toolNames),
    market,
  ]);

  @override
  String toString() =>
      'AgentRuntimeConfig(modelProvider: ${modelProvider}, modelId: ${modelId}, systemPrompt: ${systemPrompt}, thinkingLevel: ${thinkingLevel}, toolNames: ${toolNames}, market: ${market})';

  static ZorphyBoundaryResult<AgentRuntimeConfig> fromWire(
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
      return BoundaryErr<AgentRuntimeConfig>(
        targetType: 'AgentRuntimeConfig',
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
          'modelProvider',
          'modelId',
          'systemPrompt',
          'thinkingLevel',
          'toolNames',
          'market',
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
    final Object? raw_modelProvider = rawMap['modelProvider'];
    final String? _modelProvider = _boundaryAs<String>(
      raw_modelProvider,
      modelProviderPointer,
      violations,
    );
    final Object? raw_modelId = rawMap['modelId'];
    final String? _modelId = _boundaryAs<String>(
      raw_modelId,
      modelIdPointer,
      violations,
    );
    final Object? raw_systemPrompt = rawMap['systemPrompt'];
    String? _systemPrompt;
    if (raw_systemPrompt != null) {
      _systemPrompt = _boundaryAs<String>(
        raw_systemPrompt,
        systemPromptPointer,
        violations,
      );
    }
    final Object? raw_thinkingLevel = rawMap['thinkingLevel'];
    String? _thinkingLevel;
    if (raw_thinkingLevel != null) {
      _thinkingLevel = _boundaryAs<String>(
        raw_thinkingLevel,
        thinkingLevelPointer,
        violations,
      );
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
    final Object? raw_market = rawMap['market'];
    ZfaMarketContext? _market;
    if (raw_market != null) {
      final map_market = _boundaryObject(raw_market, marketPointer, violations);
      if (map_market != null) {
        ZfaMarketContext.fromWire(
          map_market,
          mode: mode,
          depth: depth + 1,
          maxDepth: maxDepth,
        ).fold(
          (value) {
            _market = value;
          },
          (error) => violations.addAll(
            _boundaryPrefix(error.violations, marketPointer),
          ),
        );
      }
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AgentRuntimeConfig>(
        targetType: 'AgentRuntimeConfig',
        violations: violations,
      );
    }
    return BoundaryOk<AgentRuntimeConfig>(
      AgentRuntimeConfig.fromTrusted(
        modelProvider: _modelProvider!,
        modelId: _modelId!,
        systemPrompt: _systemPrompt,
        thinkingLevel: _thinkingLevel,
        toolNames: _toolNames!,
        market: _market,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AgentRuntimeConfig',
      );
    }
    final map = <String, Object?>{};
    map['modelProvider'] = this.modelProvider;
    map['modelId'] = this.modelId;
    final _systemPrompt = this.systemPrompt;
    if (_systemPrompt != null) {
      map['systemPrompt'] = _systemPrompt;
    }
    final _thinkingLevel = this.thinkingLevel;
    if (_thinkingLevel != null) {
      map['thinkingLevel'] = _thinkingLevel;
    }
    map['toolNames'] = this.toolNames;
    final _market = this.market;
    if (_market != null) {
      map['market'] = _market.toWire(depth: depth + 1, maxDepth: maxDepth);
    }
    return map;
  }

  static ZorphyBoundaryResult<AgentRuntimeConfig> fromJson(
    Map<String, dynamic> json,
  ) {
    return AgentRuntimeConfig.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AgentRuntimeConfig].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AgentRuntimeConfig, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      modelProviderPointer => ZorphyLens<AgentRuntimeConfig, Object?>(
        path: modelProviderPointer,
        get: (root) => root.modelProvider,
        set: (root, value) => root.copyWith(modelProvider: value as String),
      ),
      modelIdPointer => ZorphyLens<AgentRuntimeConfig, Object?>(
        path: modelIdPointer,
        get: (root) => root.modelId,
        set: (root, value) => root.copyWith(modelId: value as String),
      ),
      systemPromptPointer => ZorphyLens<AgentRuntimeConfig, Object?>(
        path: systemPromptPointer,
        get: (root) => root.systemPrompt,
        set: (root, value) => root.copyWith(systemPrompt: value as String?),
      ),
      thinkingLevelPointer => ZorphyLens<AgentRuntimeConfig, Object?>(
        path: thinkingLevelPointer,
        get: (root) => root.thinkingLevel,
        set: (root, value) => root.copyWith(thinkingLevel: value as String?),
      ),
      toolNamesPointer => ZorphyLens<AgentRuntimeConfig, Object?>(
        path: toolNamesPointer,
        get: (root) => root.toolNames,
        set: (root, value) => root.copyWith(toolNames: value as List<String>),
      ),
      marketPointer => ZorphyLens<AgentRuntimeConfig, Object?>(
        path: marketPointer,
        get: (root) => root.market,
        set: (root, value) => root.copyWith(market: value as ZfaMarketContext?),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentRuntimeConfigCopyWith {
  AgentRuntimeConfig call({
    String? modelProvider,
    String? modelId,
    String? systemPrompt,
    String? thinkingLevel,
    List<String>? toolNames,
    ZfaMarketContext? market,
  });
}

final class _AgentRuntimeConfigCopyWith implements AgentRuntimeConfigCopyWith {
  const _AgentRuntimeConfigCopyWith(this._value);

  final AgentRuntimeConfig _value;

  @override
  AgentRuntimeConfig call({
    Object? modelProvider,
    Object? modelId,
    Object? systemPrompt = _sentinel,
    Object? thinkingLevel = _sentinel,
    Object? toolNames,
    Object? market = _sentinel,
  }) {
    _value;
    return AgentRuntimeConfig.fromTrusted(
      modelProvider: modelProvider == null
          ? _value.modelProvider
          : modelProvider as String,
      modelId: modelId == null ? _value.modelId : modelId as String,
      systemPrompt: _zorphyCopyWithIdentical(systemPrompt, _sentinel)
          ? _value.systemPrompt
          : systemPrompt as String?,
      thinkingLevel: _zorphyCopyWithIdentical(thinkingLevel, _sentinel)
          ? _value.thinkingLevel
          : thinkingLevel as String?,
      toolNames: toolNames == null
          ? _value.toolNames
          : toolNames as List<String>,
      market: _zorphyCopyWithIdentical(market, _sentinel)
          ? _value.market
          : market as ZfaMarketContext?,
    );
  }
}

class AgentRuntimeConfigMockData {
  AgentRuntimeConfigMockData._();

  static AgentRuntimeConfig single({int seed = 0, int depth = 0}) {
    return AgentRuntimeConfig.fromTrusted(
      modelProvider: 'modelprovider-${seed}',
      modelId: 'modelid-${seed}',
      systemPrompt: 'systemprompt-${seed}',
      thinkingLevel: 'thinkinglevel-${seed}',
      toolNames: ['toolnames-${seed}'],
    );
  }

  static AgentRuntimeConfig? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AgentRuntimeConfig> list({int count = 10}) {
    return List<AgentRuntimeConfig>.generate(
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

/// Typed lenses over [AgentRuntimeConfig] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `AgentRuntimeConfig.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class AgentRuntimeConfigLenses {
  const AgentRuntimeConfigLenses();

  ZorphyLens<AgentRuntimeConfig, String> get modelProvider =>
      const ZorphyLens<AgentRuntimeConfig, String>(
        path: AgentRuntimeConfig.modelProviderPointer,
        get: _getModelProvider,
        set: _setModelProvider,
      );

  static String _getModelProvider(AgentRuntimeConfig root) =>
      root.modelProvider;

  static AgentRuntimeConfig _setModelProvider(
    AgentRuntimeConfig root,
    String value,
  ) => root.copyWith(modelProvider: value);

  ZorphyLens<AgentRuntimeConfig, String> get modelId =>
      const ZorphyLens<AgentRuntimeConfig, String>(
        path: AgentRuntimeConfig.modelIdPointer,
        get: _getModelId,
        set: _setModelId,
      );

  static String _getModelId(AgentRuntimeConfig root) => root.modelId;

  static AgentRuntimeConfig _setModelId(
    AgentRuntimeConfig root,
    String value,
  ) => root.copyWith(modelId: value);

  ZorphyLens<AgentRuntimeConfig, String?> get systemPrompt =>
      const ZorphyLens<AgentRuntimeConfig, String?>(
        path: AgentRuntimeConfig.systemPromptPointer,
        get: _getSystemPrompt,
        set: _setSystemPrompt,
      );

  static String? _getSystemPrompt(AgentRuntimeConfig root) => root.systemPrompt;

  static AgentRuntimeConfig _setSystemPrompt(
    AgentRuntimeConfig root,
    String? value,
  ) => root.copyWith(systemPrompt: value);

  ZorphyLens<AgentRuntimeConfig, String?> get thinkingLevel =>
      const ZorphyLens<AgentRuntimeConfig, String?>(
        path: AgentRuntimeConfig.thinkingLevelPointer,
        get: _getThinkingLevel,
        set: _setThinkingLevel,
      );

  static String? _getThinkingLevel(AgentRuntimeConfig root) =>
      root.thinkingLevel;

  static AgentRuntimeConfig _setThinkingLevel(
    AgentRuntimeConfig root,
    String? value,
  ) => root.copyWith(thinkingLevel: value);

  ZorphyLens<AgentRuntimeConfig, List<String>> get toolNames =>
      const ZorphyLens<AgentRuntimeConfig, List<String>>(
        path: AgentRuntimeConfig.toolNamesPointer,
        get: _getToolNames,
        set: _setToolNames,
      );

  static List<String> _getToolNames(AgentRuntimeConfig root) => root.toolNames;

  static AgentRuntimeConfig _setToolNames(
    AgentRuntimeConfig root,
    List<String> value,
  ) => root.copyWith(toolNames: value);

  ZorphyLens<AgentRuntimeConfig, ZfaMarketContext?> get market =>
      const ZorphyLens<AgentRuntimeConfig, ZfaMarketContext?>(
        path: AgentRuntimeConfig.marketPointer,
        get: _getMarket,
        set: _setMarket,
      );

  static ZfaMarketContext? _getMarket(AgentRuntimeConfig root) => root.market;

  static AgentRuntimeConfig _setMarket(
    AgentRuntimeConfig root,
    ZfaMarketContext? value,
  ) => root.copyWith(market: value);
}

/// Typed field descriptors over [AgentRuntimeConfig] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `AgentRuntimeConfigFields.all`.
abstract final class AgentRuntimeConfigFields {
  static const ZorphyField<AgentRuntimeConfig, String> modelProvider =
      ZorphyField<AgentRuntimeConfig, String>(
        name: 'modelProvider',
        jsonKey: 'modelProvider',
        pointer: AgentRuntimeConfig.modelProviderPointer,
        get: _getModelProvider,
        set: _setModelProvider,
      );

  static const ZorphyField<AgentRuntimeConfig, String> modelId =
      ZorphyField<AgentRuntimeConfig, String>(
        name: 'modelId',
        jsonKey: 'modelId',
        pointer: AgentRuntimeConfig.modelIdPointer,
        get: _getModelId,
        set: _setModelId,
      );

  static const ZorphyField<AgentRuntimeConfig, String?> systemPrompt =
      ZorphyField<AgentRuntimeConfig, String?>(
        name: 'systemPrompt',
        jsonKey: 'systemPrompt',
        pointer: AgentRuntimeConfig.systemPromptPointer,
        get: _getSystemPrompt,
        set: _setSystemPrompt,
      );

  static const ZorphyField<AgentRuntimeConfig, String?> thinkingLevel =
      ZorphyField<AgentRuntimeConfig, String?>(
        name: 'thinkingLevel',
        jsonKey: 'thinkingLevel',
        pointer: AgentRuntimeConfig.thinkingLevelPointer,
        get: _getThinkingLevel,
        set: _setThinkingLevel,
      );

  static const ZorphyField<AgentRuntimeConfig, List<String>> toolNames =
      ZorphyField<AgentRuntimeConfig, List<String>>(
        name: 'toolNames',
        jsonKey: 'toolNames',
        pointer: AgentRuntimeConfig.toolNamesPointer,
        get: _getToolNames,
        set: _setToolNames,
      );

  static const ZorphyField<AgentRuntimeConfig, ZfaMarketContext?> market =
      ZorphyField<AgentRuntimeConfig, ZfaMarketContext?>(
        name: 'market',
        jsonKey: 'market',
        pointer: AgentRuntimeConfig.marketPointer,
        get: _getMarket,
        set: _setMarket,
      );

  static final List<ZorphyField<AgentRuntimeConfig, Object?>> all =
      List.unmodifiable([
        modelProvider.asObject,
        modelId.asObject,
        systemPrompt.asObject,
        thinkingLevel.asObject,
        toolNames.asObject,
        market.asObject,
      ]);

  static String _getModelProvider(AgentRuntimeConfig root) =>
      root.modelProvider;

  static AgentRuntimeConfig _setModelProvider(
    AgentRuntimeConfig root,
    String value,
  ) => root.copyWith(modelProvider: value);

  static String _getModelId(AgentRuntimeConfig root) => root.modelId;

  static AgentRuntimeConfig _setModelId(
    AgentRuntimeConfig root,
    String value,
  ) => root.copyWith(modelId: value);

  static String? _getSystemPrompt(AgentRuntimeConfig root) => root.systemPrompt;

  static AgentRuntimeConfig _setSystemPrompt(
    AgentRuntimeConfig root,
    String? value,
  ) => root.copyWith(systemPrompt: value);

  static String? _getThinkingLevel(AgentRuntimeConfig root) =>
      root.thinkingLevel;

  static AgentRuntimeConfig _setThinkingLevel(
    AgentRuntimeConfig root,
    String? value,
  ) => root.copyWith(thinkingLevel: value);

  static List<String> _getToolNames(AgentRuntimeConfig root) => root.toolNames;

  static AgentRuntimeConfig _setToolNames(
    AgentRuntimeConfig root,
    List<String> value,
  ) => root.copyWith(toolNames: value);

  static ZfaMarketContext? _getMarket(AgentRuntimeConfig root) => root.market;

  static AgentRuntimeConfig _setMarket(
    AgentRuntimeConfig root,
    ZfaMarketContext? value,
  ) => root.copyWith(market: value);
}
