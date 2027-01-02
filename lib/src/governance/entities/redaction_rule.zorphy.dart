// dart format width=80
part of 'redaction_rule.dart';

// ignore_for_file: type=lint
final class RedactionRule
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const RedactionRule.fromTrusted({
    required this.name,
    required this.pattern,
    required this.replacement,
  });

  final String name;

  final String pattern;

  final String replacement;

  static const RedactionRuleLenses lenses = RedactionRuleLenses();

  static const ZorphyValueDescriptor<RedactionRule> descriptor =
      _RedactionRuleDescriptor._();

  static const String namePointer = '/name';

  static const String patternPointer = '/pattern';

  static const String replacementPointer = '/replacement';

  RedactionRuleCopyWith get copyWith => _RedactionRuleCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RedactionRule &&
        this.name == other.name &&
        this.pattern == other.pattern &&
        this.replacement == other.replacement;
  }

  @override
  int get hashCode => Object.hashAll([name, pattern, replacement]);

  @override
  String toString() =>
      'RedactionRule(name: ${name}, pattern: ${pattern}, replacement: ${replacement})';

  static ZorphyBoundaryResult<RedactionRule> fromWire(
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
      return BoundaryErr<RedactionRule>(
        targetType: 'RedactionRule',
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
        if (!<String>{'name', 'pattern', 'replacement'}.contains(key)) {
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
    final Object? raw_name = rawMap['name'];
    final String? _name = _boundaryAs<String>(
      raw_name,
      namePointer,
      violations,
    );
    final Object? raw_pattern = rawMap['pattern'];
    final String? _pattern = _boundaryAs<String>(
      raw_pattern,
      patternPointer,
      violations,
    );
    final Object? raw_replacement = rawMap['replacement'];
    final String? _replacement = _boundaryAs<String>(
      raw_replacement,
      replacementPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<RedactionRule>(
        targetType: 'RedactionRule',
        violations: violations,
      );
    }
    return BoundaryOk<RedactionRule>(
      RedactionRule.fromTrusted(
        name: _name!,
        pattern: _pattern!,
        replacement: _replacement!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding RedactionRule',
      );
    }
    final map = <String, Object?>{};
    map['name'] = this.name;
    map['pattern'] = this.pattern;
    map['replacement'] = this.replacement;
    return map;
  }

  static ZorphyBoundaryResult<RedactionRule> fromJson(
    Map<String, dynamic> json,
  ) {
    return RedactionRule.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [RedactionRule].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<RedactionRule, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      namePointer => ZorphyLens<RedactionRule, Object?>(
        path: namePointer,
        get: (root) => root.name,
        set: (root, value) => root.copyWith(name: value as String),
      ),
      patternPointer => ZorphyLens<RedactionRule, Object?>(
        path: patternPointer,
        get: (root) => root.pattern,
        set: (root, value) => root.copyWith(pattern: value as String),
      ),
      replacementPointer => ZorphyLens<RedactionRule, Object?>(
        path: replacementPointer,
        get: (root) => root.replacement,
        set: (root, value) => root.copyWith(replacement: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class RedactionRuleCopyWith {
  RedactionRule call({String? name, String? pattern, String? replacement});
}

final class _RedactionRuleCopyWith implements RedactionRuleCopyWith {
  const _RedactionRuleCopyWith(this._value);

  final RedactionRule _value;

  @override
  RedactionRule call({Object? name, Object? pattern, Object? replacement}) {
    _value;
    return RedactionRule.fromTrusted(
      name: name == null ? _value.name : name as String,
      pattern: pattern == null ? _value.pattern : pattern as String,
      replacement: replacement == null
          ? _value.replacement
          : replacement as String,
    );
  }
}

class RedactionRuleMockData {
  RedactionRuleMockData._();

  static RedactionRule single({int seed = 0, int depth = 0}) {
    return RedactionRule.fromTrusted(
      name: 'name-${seed}',
      pattern: 'pattern-${seed}',
      replacement: 'replacement-${seed}',
    );
  }

  static RedactionRule? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<RedactionRule> list({int count = 10}) {
    return List<RedactionRule>.generate(count, (index) => single(seed: index));
  }
}

class RedactionRuleWireFixtures {
  RedactionRuleWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return RedactionRuleMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('name'));
    maps.add(Map<String, Object?>.of(base)..['name'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('pattern'));
    maps.add(Map<String, Object?>.of(base)..['pattern'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('replacement'));
    maps.add(Map<String, Object?>.of(base)..['replacement'] = 12345);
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

/// Typed lenses over [RedactionRule] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `RedactionRule.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class RedactionRuleLenses {
  const RedactionRuleLenses();

  ZorphyLens<RedactionRule, String> get name =>
      const ZorphyLens<RedactionRule, String>(
        path: RedactionRule.namePointer,
        get: _getName,
        set: _setName,
      );

  static String _getName(RedactionRule root) => root.name;

  static RedactionRule _setName(RedactionRule root, String value) =>
      root.copyWith(name: value);

  ZorphyLens<RedactionRule, String> get pattern =>
      const ZorphyLens<RedactionRule, String>(
        path: RedactionRule.patternPointer,
        get: _getPattern,
        set: _setPattern,
      );

  static String _getPattern(RedactionRule root) => root.pattern;

  static RedactionRule _setPattern(RedactionRule root, String value) =>
      root.copyWith(pattern: value);

  ZorphyLens<RedactionRule, String> get replacement =>
      const ZorphyLens<RedactionRule, String>(
        path: RedactionRule.replacementPointer,
        get: _getReplacement,
        set: _setReplacement,
      );

  static String _getReplacement(RedactionRule root) => root.replacement;

  static RedactionRule _setReplacement(RedactionRule root, String value) =>
      root.copyWith(replacement: value);
}

/// Typed field descriptors over [RedactionRule] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `RedactionRuleFields.all`.
abstract final class RedactionRuleFields {
  static const ZorphyField<RedactionRule, String> name =
      ZorphyField<RedactionRule, String>(
        name: 'name',
        jsonKey: 'name',
        pointer: RedactionRule.namePointer,
        get: _getName,
        set: _setName,
      );

  static const ZorphyField<RedactionRule, String> pattern =
      ZorphyField<RedactionRule, String>(
        name: 'pattern',
        jsonKey: 'pattern',
        pointer: RedactionRule.patternPointer,
        get: _getPattern,
        set: _setPattern,
      );

  static const ZorphyField<RedactionRule, String> replacement =
      ZorphyField<RedactionRule, String>(
        name: 'replacement',
        jsonKey: 'replacement',
        pointer: RedactionRule.replacementPointer,
        get: _getReplacement,
        set: _setReplacement,
      );

  static final List<ZorphyField<RedactionRule, Object?>> all =
      List.unmodifiable([
        name.asObject,
        pattern.asObject,
        replacement.asObject,
      ]);

  static String _getName(RedactionRule root) => root.name;

  static RedactionRule _setName(RedactionRule root, String value) =>
      root.copyWith(name: value);

  static String _getPattern(RedactionRule root) => root.pattern;

  static RedactionRule _setPattern(RedactionRule root, String value) =>
      root.copyWith(pattern: value);

  static String _getReplacement(RedactionRule root) => root.replacement;

  static RedactionRule _setReplacement(RedactionRule root, String value) =>
      root.copyWith(replacement: value);
}

/// The reflection-free value descriptor for [RedactionRule] (arrrrny/zorphy#1167).
final class _RedactionRuleDescriptor
    implements ZorphyValueDescriptor<RedactionRule> {
  const _RedactionRuleDescriptor._();

  static final List<ZorphyDescriptorField<RedactionRule, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<RedactionRule, Object?>(
      'name',
      (entity) => entity.name,
      (entity, value) => entity.copyWith(name: value as String),
    )),
    (ZorphyDescriptorField<RedactionRule, Object?>(
      'pattern',
      (entity) => entity.pattern,
      (entity, value) => entity.copyWith(pattern: value as String),
    )),
    (ZorphyDescriptorField<RedactionRule, Object?>(
      'replacement',
      (entity) => entity.replacement,
      (entity, value) => entity.copyWith(replacement: value as String),
    )),
  ];

  static final List<String> _descriptorPointers = [
    RedactionRule.namePointer,
    RedactionRule.patternPointer,
    RedactionRule.replacementPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    RedactionRule.namePointer,
    RedactionRule.patternPointer,
    RedactionRule.replacementPointer,
  ];

  String get typeName {
    return 'RedactionRule';
  }

  List<ZorphyDescriptorField<RedactionRule, Object?>> get fields {
    return [
      ZorphyDescriptorField<RedactionRule, Object?>(
        'name',
        (entity) => entity.name,
        (entity, value) => entity.copyWith(name: value as String),
      ),
      ZorphyDescriptorField<RedactionRule, Object?>(
        'pattern',
        (entity) => entity.pattern,
        (entity, value) => entity.copyWith(pattern: value as String),
      ),
      ZorphyDescriptorField<RedactionRule, Object?>(
        'replacement',
        (entity) => entity.replacement,
        (entity, value) => entity.copyWith(replacement: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(RedactionRule entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<RedactionRule> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return RedactionRule.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<RedactionRule, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<RedactionRule, Object?>? _descriptorByPointer(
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
