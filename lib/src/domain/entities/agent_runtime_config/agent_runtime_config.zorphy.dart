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
    this.baseUrl,
    this.contextWindow,
    this.supportsVision,
    this.supportsThinking,
    this.supportsTools,
  }) : toolNames = List<String>.unmodifiable(toolNames);

  final String modelProvider;

  final String modelId;

  final String? systemPrompt;

  final String? thinkingLevel;

  final List<String> toolNames;

  final ZfaMarketContext? market;

  final String? baseUrl;

  final int? contextWindow;

  final bool? supportsVision;

  final bool? supportsThinking;

  final bool? supportsTools;

  static const AgentRuntimeConfigLenses lenses = AgentRuntimeConfigLenses();

  static const ZorphyValueDescriptor<AgentRuntimeConfig> descriptor =
      _AgentRuntimeConfigDescriptor._();

  static const String modelProviderPointer = '/modelProvider';

  static const String modelIdPointer = '/modelId';

  static const String systemPromptPointer = '/systemPrompt';

  static const String thinkingLevelPointer = '/thinkingLevel';

  static const String toolNamesPointer = '/toolNames';

  static const String marketPointer = '/market';

  static const String baseUrlPointer = '/baseUrl';

  static const String contextWindowPointer = '/contextWindow';

  static const String supportsVisionPointer = '/supportsVision';

  static const String supportsThinkingPointer = '/supportsThinking';

  static const String supportsToolsPointer = '/supportsTools';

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
        this.market == other.market &&
        this.baseUrl == other.baseUrl &&
        this.contextWindow == other.contextWindow &&
        this.supportsVision == other.supportsVision &&
        this.supportsThinking == other.supportsThinking &&
        this.supportsTools == other.supportsTools;
  }

  @override
  int get hashCode => Object.hashAll([
    modelProvider,
    modelId,
    systemPrompt,
    thinkingLevel,
    ZorphyCollections.hash(toolNames),
    market,
    baseUrl,
    contextWindow,
    supportsVision,
    supportsThinking,
    supportsTools,
  ]);

  @override
  String toString() =>
      'AgentRuntimeConfig(modelProvider: ${modelProvider}, modelId: ${modelId}, systemPrompt: ${systemPrompt}, thinkingLevel: ${thinkingLevel}, toolNames: ${toolNames}, market: ${market}, baseUrl: ${baseUrl}, contextWindow: ${contextWindow}, supportsVision: ${supportsVision}, supportsThinking: ${supportsThinking}, supportsTools: ${supportsTools})';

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
          'baseUrl',
          'contextWindow',
          'supportsVision',
          'supportsThinking',
          'supportsTools',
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
    final Object? raw_baseUrl = rawMap['baseUrl'];
    String? _baseUrl;
    if (raw_baseUrl != null) {
      _baseUrl = _boundaryAs<String>(raw_baseUrl, baseUrlPointer, violations);
    }
    final Object? raw_contextWindow = rawMap['contextWindow'];
    int? _contextWindow;
    if (raw_contextWindow != null) {
      _contextWindow = _boundaryAs<int>(
        raw_contextWindow,
        contextWindowPointer,
        violations,
      );
    }
    final Object? raw_supportsVision = rawMap['supportsVision'];
    bool? _supportsVision;
    if (raw_supportsVision != null) {
      _supportsVision = _boundaryAs<bool>(
        raw_supportsVision,
        supportsVisionPointer,
        violations,
      );
    }
    final Object? raw_supportsThinking = rawMap['supportsThinking'];
    bool? _supportsThinking;
    if (raw_supportsThinking != null) {
      _supportsThinking = _boundaryAs<bool>(
        raw_supportsThinking,
        supportsThinkingPointer,
        violations,
      );
    }
    final Object? raw_supportsTools = rawMap['supportsTools'];
    bool? _supportsTools;
    if (raw_supportsTools != null) {
      _supportsTools = _boundaryAs<bool>(
        raw_supportsTools,
        supportsToolsPointer,
        violations,
      );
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
        baseUrl: _baseUrl,
        contextWindow: _contextWindow,
        supportsVision: _supportsVision,
        supportsThinking: _supportsThinking,
        supportsTools: _supportsTools,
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
    final _baseUrl = this.baseUrl;
    if (_baseUrl != null) {
      map['baseUrl'] = _baseUrl;
    }
    final _contextWindow = this.contextWindow;
    if (_contextWindow != null) {
      map['contextWindow'] = _contextWindow;
    }
    final _supportsVision = this.supportsVision;
    if (_supportsVision != null) {
      map['supportsVision'] = _supportsVision;
    }
    final _supportsThinking = this.supportsThinking;
    if (_supportsThinking != null) {
      map['supportsThinking'] = _supportsThinking;
    }
    final _supportsTools = this.supportsTools;
    if (_supportsTools != null) {
      map['supportsTools'] = _supportsTools;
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
      baseUrlPointer => ZorphyLens<AgentRuntimeConfig, Object?>(
        path: baseUrlPointer,
        get: (root) => root.baseUrl,
        set: (root, value) => root.copyWith(baseUrl: value as String?),
      ),
      contextWindowPointer => ZorphyLens<AgentRuntimeConfig, Object?>(
        path: contextWindowPointer,
        get: (root) => root.contextWindow,
        set: (root, value) => root.copyWith(contextWindow: value as int?),
      ),
      supportsVisionPointer => ZorphyLens<AgentRuntimeConfig, Object?>(
        path: supportsVisionPointer,
        get: (root) => root.supportsVision,
        set: (root, value) => root.copyWith(supportsVision: value as bool?),
      ),
      supportsThinkingPointer => ZorphyLens<AgentRuntimeConfig, Object?>(
        path: supportsThinkingPointer,
        get: (root) => root.supportsThinking,
        set: (root, value) => root.copyWith(supportsThinking: value as bool?),
      ),
      supportsToolsPointer => ZorphyLens<AgentRuntimeConfig, Object?>(
        path: supportsToolsPointer,
        get: (root) => root.supportsTools,
        set: (root, value) => root.copyWith(supportsTools: value as bool?),
      ),
      _ => null,
    };
  }
}

abstract interface class AgentRuntimeConfigCopyWith {
  AgentRuntimeConfig call({
    String? modelProvider,
    String? modelId,
    Object? systemPrompt = _sentinel,
    Object? thinkingLevel = _sentinel,
    List<String>? toolNames,
    Object? market = _sentinel,
    Object? baseUrl = _sentinel,
    Object? contextWindow = _sentinel,
    Object? supportsVision = _sentinel,
    Object? supportsThinking = _sentinel,
    Object? supportsTools = _sentinel,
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
    Object? baseUrl = _sentinel,
    Object? contextWindow = _sentinel,
    Object? supportsVision = _sentinel,
    Object? supportsThinking = _sentinel,
    Object? supportsTools = _sentinel,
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
      baseUrl: _zorphyCopyWithIdentical(baseUrl, _sentinel)
          ? _value.baseUrl
          : baseUrl as String?,
      contextWindow: _zorphyCopyWithIdentical(contextWindow, _sentinel)
          ? _value.contextWindow
          : contextWindow as int?,
      supportsVision: _zorphyCopyWithIdentical(supportsVision, _sentinel)
          ? _value.supportsVision
          : supportsVision as bool?,
      supportsThinking: _zorphyCopyWithIdentical(supportsThinking, _sentinel)
          ? _value.supportsThinking
          : supportsThinking as bool?,
      supportsTools: _zorphyCopyWithIdentical(supportsTools, _sentinel)
          ? _value.supportsTools
          : supportsTools as bool?,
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
      baseUrl: 'baseurl-${seed}',
      contextWindow: seed % 97 + 895,
      supportsVision: seed.isEven,
      supportsThinking: seed.isEven,
      supportsTools: (seed + 271) % 2 == 0,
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

class AgentRuntimeConfigWireFixtures {
  AgentRuntimeConfigWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AgentRuntimeConfigMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('modelProvider'));
    maps.add(Map<String, Object?>.of(base)..['modelProvider'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('modelId'));
    maps.add(Map<String, Object?>.of(base)..['modelId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['systemPrompt'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['thinkingLevel'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('toolNames'));
    maps.add(Map<String, Object?>.of(base)..['toolNames'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..['baseUrl'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['contextWindow'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['supportsVision'] = 'not-a-bool');
    maps.add(
      Map<String, Object?>.of(base)..['supportsThinking'] = 'not-a-bool',
    );
    maps.add(Map<String, Object?>.of(base)..['supportsTools'] = 'not-a-bool');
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

  ZorphyLens<AgentRuntimeConfig, String?> get baseUrl =>
      const ZorphyLens<AgentRuntimeConfig, String?>(
        path: AgentRuntimeConfig.baseUrlPointer,
        get: _getBaseUrl,
        set: _setBaseUrl,
      );

  static String? _getBaseUrl(AgentRuntimeConfig root) => root.baseUrl;

  static AgentRuntimeConfig _setBaseUrl(
    AgentRuntimeConfig root,
    String? value,
  ) => root.copyWith(baseUrl: value);

  ZorphyLens<AgentRuntimeConfig, int?> get contextWindow =>
      const ZorphyLens<AgentRuntimeConfig, int?>(
        path: AgentRuntimeConfig.contextWindowPointer,
        get: _getContextWindow,
        set: _setContextWindow,
      );

  static int? _getContextWindow(AgentRuntimeConfig root) => root.contextWindow;

  static AgentRuntimeConfig _setContextWindow(
    AgentRuntimeConfig root,
    int? value,
  ) => root.copyWith(contextWindow: value);

  ZorphyLens<AgentRuntimeConfig, bool?> get supportsVision =>
      const ZorphyLens<AgentRuntimeConfig, bool?>(
        path: AgentRuntimeConfig.supportsVisionPointer,
        get: _getSupportsVision,
        set: _setSupportsVision,
      );

  static bool? _getSupportsVision(AgentRuntimeConfig root) =>
      root.supportsVision;

  static AgentRuntimeConfig _setSupportsVision(
    AgentRuntimeConfig root,
    bool? value,
  ) => root.copyWith(supportsVision: value);

  ZorphyLens<AgentRuntimeConfig, bool?> get supportsThinking =>
      const ZorphyLens<AgentRuntimeConfig, bool?>(
        path: AgentRuntimeConfig.supportsThinkingPointer,
        get: _getSupportsThinking,
        set: _setSupportsThinking,
      );

  static bool? _getSupportsThinking(AgentRuntimeConfig root) =>
      root.supportsThinking;

  static AgentRuntimeConfig _setSupportsThinking(
    AgentRuntimeConfig root,
    bool? value,
  ) => root.copyWith(supportsThinking: value);

  ZorphyLens<AgentRuntimeConfig, bool?> get supportsTools =>
      const ZorphyLens<AgentRuntimeConfig, bool?>(
        path: AgentRuntimeConfig.supportsToolsPointer,
        get: _getSupportsTools,
        set: _setSupportsTools,
      );

  static bool? _getSupportsTools(AgentRuntimeConfig root) => root.supportsTools;

  static AgentRuntimeConfig _setSupportsTools(
    AgentRuntimeConfig root,
    bool? value,
  ) => root.copyWith(supportsTools: value);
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

  static const ZorphyField<AgentRuntimeConfig, String?> baseUrl =
      ZorphyField<AgentRuntimeConfig, String?>(
        name: 'baseUrl',
        jsonKey: 'baseUrl',
        pointer: AgentRuntimeConfig.baseUrlPointer,
        get: _getBaseUrl,
        set: _setBaseUrl,
      );

  static const ZorphyField<AgentRuntimeConfig, int?> contextWindow =
      ZorphyField<AgentRuntimeConfig, int?>(
        name: 'contextWindow',
        jsonKey: 'contextWindow',
        pointer: AgentRuntimeConfig.contextWindowPointer,
        get: _getContextWindow,
        set: _setContextWindow,
      );

  static const ZorphyField<AgentRuntimeConfig, bool?> supportsVision =
      ZorphyField<AgentRuntimeConfig, bool?>(
        name: 'supportsVision',
        jsonKey: 'supportsVision',
        pointer: AgentRuntimeConfig.supportsVisionPointer,
        get: _getSupportsVision,
        set: _setSupportsVision,
      );

  static const ZorphyField<AgentRuntimeConfig, bool?> supportsThinking =
      ZorphyField<AgentRuntimeConfig, bool?>(
        name: 'supportsThinking',
        jsonKey: 'supportsThinking',
        pointer: AgentRuntimeConfig.supportsThinkingPointer,
        get: _getSupportsThinking,
        set: _setSupportsThinking,
      );

  static const ZorphyField<AgentRuntimeConfig, bool?> supportsTools =
      ZorphyField<AgentRuntimeConfig, bool?>(
        name: 'supportsTools',
        jsonKey: 'supportsTools',
        pointer: AgentRuntimeConfig.supportsToolsPointer,
        get: _getSupportsTools,
        set: _setSupportsTools,
      );

  static final List<ZorphyField<AgentRuntimeConfig, Object?>> all =
      List.unmodifiable([
        modelProvider.asObject,
        modelId.asObject,
        systemPrompt.asObject,
        thinkingLevel.asObject,
        toolNames.asObject,
        market.asObject,
        baseUrl.asObject,
        contextWindow.asObject,
        supportsVision.asObject,
        supportsThinking.asObject,
        supportsTools.asObject,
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

  static String? _getBaseUrl(AgentRuntimeConfig root) => root.baseUrl;

  static AgentRuntimeConfig _setBaseUrl(
    AgentRuntimeConfig root,
    String? value,
  ) => root.copyWith(baseUrl: value);

  static int? _getContextWindow(AgentRuntimeConfig root) => root.contextWindow;

  static AgentRuntimeConfig _setContextWindow(
    AgentRuntimeConfig root,
    int? value,
  ) => root.copyWith(contextWindow: value);

  static bool? _getSupportsVision(AgentRuntimeConfig root) =>
      root.supportsVision;

  static AgentRuntimeConfig _setSupportsVision(
    AgentRuntimeConfig root,
    bool? value,
  ) => root.copyWith(supportsVision: value);

  static bool? _getSupportsThinking(AgentRuntimeConfig root) =>
      root.supportsThinking;

  static AgentRuntimeConfig _setSupportsThinking(
    AgentRuntimeConfig root,
    bool? value,
  ) => root.copyWith(supportsThinking: value);

  static bool? _getSupportsTools(AgentRuntimeConfig root) => root.supportsTools;

  static AgentRuntimeConfig _setSupportsTools(
    AgentRuntimeConfig root,
    bool? value,
  ) => root.copyWith(supportsTools: value);
}

/// The reflection-free value descriptor for [AgentRuntimeConfig] (arrrrny/zorphy#1167).
final class _AgentRuntimeConfigDescriptor
    implements ZorphyValueDescriptor<AgentRuntimeConfig> {
  const _AgentRuntimeConfigDescriptor._();

  static final List<ZorphyDescriptorField<AgentRuntimeConfig, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
      'modelProvider',
      (entity) => entity.modelProvider,
      (entity, value) => entity.copyWith(modelProvider: value as String),
    )),
    (ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
      'modelId',
      (entity) => entity.modelId,
      (entity, value) => entity.copyWith(modelId: value as String),
    )),
    (ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
      'systemPrompt',
      (entity) => entity.systemPrompt,
      (entity, value) => entity.copyWith(systemPrompt: value as String?),
    )),
    (ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
      'thinkingLevel',
      (entity) => entity.thinkingLevel,
      (entity, value) => entity.copyWith(thinkingLevel: value as String?),
    )),
    (ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
      'toolNames',
      (entity) => entity.toolNames,
      (entity, value) => entity.copyWith(toolNames: value as List<String>),
    )),
    (ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
      'market',
      (entity) => entity.market,
      (entity, value) => entity.copyWith(market: value as ZfaMarketContext?),
    )),
    (ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
      'baseUrl',
      (entity) => entity.baseUrl,
      (entity, value) => entity.copyWith(baseUrl: value as String?),
    )),
    (ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
      'contextWindow',
      (entity) => entity.contextWindow,
      (entity, value) => entity.copyWith(contextWindow: value as int?),
    )),
    (ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
      'supportsVision',
      (entity) => entity.supportsVision,
      (entity, value) => entity.copyWith(supportsVision: value as bool?),
    )),
    (ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
      'supportsThinking',
      (entity) => entity.supportsThinking,
      (entity, value) => entity.copyWith(supportsThinking: value as bool?),
    )),
    (ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
      'supportsTools',
      (entity) => entity.supportsTools,
      (entity, value) => entity.copyWith(supportsTools: value as bool?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    AgentRuntimeConfig.modelProviderPointer,
    AgentRuntimeConfig.modelIdPointer,
    AgentRuntimeConfig.systemPromptPointer,
    AgentRuntimeConfig.thinkingLevelPointer,
    AgentRuntimeConfig.toolNamesPointer,
    AgentRuntimeConfig.marketPointer,
    AgentRuntimeConfig.baseUrlPointer,
    AgentRuntimeConfig.contextWindowPointer,
    AgentRuntimeConfig.supportsVisionPointer,
    AgentRuntimeConfig.supportsThinkingPointer,
    AgentRuntimeConfig.supportsToolsPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AgentRuntimeConfig.modelProviderPointer,
    AgentRuntimeConfig.modelIdPointer,
    AgentRuntimeConfig.systemPromptPointer,
    AgentRuntimeConfig.thinkingLevelPointer,
    AgentRuntimeConfig.toolNamesPointer,
    AgentRuntimeConfig.marketPointer,
    AgentRuntimeConfig.baseUrlPointer,
    AgentRuntimeConfig.contextWindowPointer,
    AgentRuntimeConfig.supportsVisionPointer,
    AgentRuntimeConfig.supportsThinkingPointer,
    AgentRuntimeConfig.supportsToolsPointer,
  ];

  String get typeName {
    return 'AgentRuntimeConfig';
  }

  List<ZorphyDescriptorField<AgentRuntimeConfig, Object?>> get fields {
    return [
      ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
        'modelProvider',
        (entity) => entity.modelProvider,
        (entity, value) => entity.copyWith(modelProvider: value as String),
      ),
      ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
        'modelId',
        (entity) => entity.modelId,
        (entity, value) => entity.copyWith(modelId: value as String),
      ),
      ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
        'systemPrompt',
        (entity) => entity.systemPrompt,
        (entity, value) => entity.copyWith(systemPrompt: value as String?),
      ),
      ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
        'thinkingLevel',
        (entity) => entity.thinkingLevel,
        (entity, value) => entity.copyWith(thinkingLevel: value as String?),
      ),
      ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
        'toolNames',
        (entity) => entity.toolNames,
        (entity, value) => entity.copyWith(toolNames: value as List<String>),
      ),
      ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
        'market',
        (entity) => entity.market,
        (entity, value) => entity.copyWith(market: value as ZfaMarketContext?),
      ),
      ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
        'baseUrl',
        (entity) => entity.baseUrl,
        (entity, value) => entity.copyWith(baseUrl: value as String?),
      ),
      ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
        'contextWindow',
        (entity) => entity.contextWindow,
        (entity, value) => entity.copyWith(contextWindow: value as int?),
      ),
      ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
        'supportsVision',
        (entity) => entity.supportsVision,
        (entity, value) => entity.copyWith(supportsVision: value as bool?),
      ),
      ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
        'supportsThinking',
        (entity) => entity.supportsThinking,
        (entity, value) => entity.copyWith(supportsThinking: value as bool?),
      ),
      ZorphyDescriptorField<AgentRuntimeConfig, Object?>(
        'supportsTools',
        (entity) => entity.supportsTools,
        (entity, value) => entity.copyWith(supportsTools: value as bool?),
      ),
    ];
  }

  Map<String, Object?> toWire(AgentRuntimeConfig entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AgentRuntimeConfig> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AgentRuntimeConfig.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<AgentRuntimeConfig, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<AgentRuntimeConfig, Object?>?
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
