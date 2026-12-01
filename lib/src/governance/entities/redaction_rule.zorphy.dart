part of 'redaction_rule.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class RedactionRule implements ZorphyValueBase {
  const RedactionRule.fromTrusted({
    required this.name,
    required this.pattern,
    required this.replacement,
  });

  final String name;

  final String pattern;

  final String replacement;

  static const RedactionRuleLenses lenses = RedactionRuleLenses();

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
      'RedactionRule(name: $name, pattern: $pattern, replacement: $replacement)';

  static ZorphyBoundaryResult<RedactionRule> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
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
      for (final key in raw.keys) {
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
    final Object? raw_name = raw['name'];
    final String? _name = _boundaryAs<String>(raw_name, '/name', violations);
    final Object? raw_pattern = raw['pattern'];
    final String? _pattern = _boundaryAs<String>(
      raw_pattern,
      '/pattern',
      violations,
    );
    final Object? raw_replacement = raw['replacement'];
    final String? _replacement = _boundaryAs<String>(
      raw_replacement,
      '/replacement',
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
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding RedactionRule',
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
      '/name' => ZorphyLens<RedactionRule, Object?>(
        path: '/name',
        get: (root) => root.name,
        set: (root, value) => root.copyWith(name: value as String),
      ),
      '/pattern' => ZorphyLens<RedactionRule, Object?>(
        path: '/pattern',
        get: (root) => root.pattern,
        set: (root, value) => root.copyWith(pattern: value as String),
      ),
      '/replacement' => ZorphyLens<RedactionRule, Object?>(
        path: '/replacement',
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

  static RedactionRule single({int seed = 0}) {
    return RedactionRule.fromTrusted(
      name: 'name-${seed}',
      pattern: 'pattern-${seed}',
      replacement: 'replacement-${seed}',
    );
  }

  static List<RedactionRule> list({int count = 10}) {
    return List<RedactionRule>.generate(count, (index) => single(seed: index));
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


/// Typed lenses over [RedactionRule] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `RedactionRule.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class RedactionRuleLenses {
  const RedactionRuleLenses();

  ZorphyLens<RedactionRule, String> get name =>
      const ZorphyLens<RedactionRule, String>(
        path: '/name',
        get: _getName,
        set: _setName,
      );

  static String _getName(RedactionRule root) => root.name;

  static RedactionRule _setName(RedactionRule root, String value) =>
      root.copyWith(name: value);

  ZorphyLens<RedactionRule, String> get pattern =>
      const ZorphyLens<RedactionRule, String>(
        path: '/pattern',
        get: _getPattern,
        set: _setPattern,
      );

  static String _getPattern(RedactionRule root) => root.pattern;

  static RedactionRule _setPattern(RedactionRule root, String value) =>
      root.copyWith(pattern: value);

  ZorphyLens<RedactionRule, String> get replacement =>
      const ZorphyLens<RedactionRule, String>(
        path: '/replacement',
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
        pointer: '/name',
        get: _getName,
        set: _setName,
      );

  static const ZorphyField<RedactionRule, String> pattern =
      ZorphyField<RedactionRule, String>(
        name: 'pattern',
        jsonKey: 'pattern',
        pointer: '/pattern',
        get: _getPattern,
        set: _setPattern,
      );

  static const ZorphyField<RedactionRule, String> replacement =
      ZorphyField<RedactionRule, String>(
        name: 'replacement',
        jsonKey: 'replacement',
        pointer: '/replacement',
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
