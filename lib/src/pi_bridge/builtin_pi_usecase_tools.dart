/// pi's built-in coding tools (`read`, `write`, `edit`, `bash`) as validated
/// wire tools (issue #210, ZAG-006).
///
/// pi owns the tool implementations; this adapter owns only the trust
/// boundary in front of them. Each tool validates the LLM's JSON arguments
/// into a typed payload (a rejected payload is a [FieldViolation] error, never
/// a raw [Map] handed to the tool), then routes execution to the host-supplied
/// executor with a [ZfaContext].
library;

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart'
    show AppFailure, Result, ZfaContext;

import '../domain/policies/agent_policies.dart';
import '../governance/entities/risk_tier.dart';
import 'pi_tool_wire_bridge.dart';

/// The validated payload of one built-in pi tool call.
///
/// It is the decode boundary's value: a marker intent carrying only the
/// arguments the tool's schema accepted, so no raw LLM map ever reaches pi.
final class PiBuiltinIntent implements ZorphyIntentBase {
  /// Wraps validated [arguments].
  const PiBuiltinIntent(this.tool, this.arguments);

  /// The built-in tool name.
  final String tool;

  /// The validated arguments.
  final Map<String, Object?> arguments;
}

/// Executes one validated built-in tool call.
typedef PiBuiltinExecutor = Future<Result<Object?, AppFailure>> Function(
  String tool,
  Map<String, Object?> arguments,
  ZfaContext ctx,
);

/// The `read` / `write` / `edit` / `bash` catalog.
abstract final class BuiltinPiUseCaseTools {
  /// Reads a file.
  static const String read = 'read';

  /// Writes a file.
  static const String write = 'write';

  /// Edits a file.
  static const String edit = 'edit';

  /// Runs a shell command.
  static const String bash = 'bash';

  /// Mounts all four tools over [execute].
  static List<PiWireTool> all({required PiBuiltinExecutor execute}) {
    PiWireTool tool({
      required String name,
      required String description,
      required List<String> required,
      required Map<String, _FieldCheck> fields,
      RiskTier riskTier = RiskTier.low,
    }) {
      return PiWireTool(
        name: name,
        description: description,
        parameters: {
          'type': 'object',
          'properties': {
            for (final entry in fields.entries) entry.key: entry.value.schema,
          },
          'required': required,
          'additionalProperties': false,
        },
        approval: ToolApprovalAsk.fromTrusted(toolNames: [name]),
        decode: (raw) => _decode(name, raw, fields),
        execute: (decoded, _, ctx) {
          final intent = decoded as PiBuiltinIntent;
          return execute(intent.tool, intent.arguments, ctx);
        },
        riskTier: riskTier,
      );
    }

    return [
      tool(
        name: read,
        description: 'Read a file from the workspace.',
        required: const ['path'],
        fields: {
          'path': _FieldCheck(
            _stringSchema('The file path.'),
            nonEmpty: true,
            rejectNul: true,
          ),
          'offset': _FieldCheck(
            _integerSchema('The 1-based line to start at.'),
            optional: true,
            min: 1,
          ),
          'limit': _FieldCheck(
            _integerSchema('The maximum number of lines to read.'),
            optional: true,
            min: 1,
          ),
        },
      ),
      tool(
        name: write,
        description: 'Write content to a file.',
        required: const ['path', 'content'],
        riskTier: RiskTier.high,
        fields: {
          'path': _FieldCheck(
            _stringSchema('The file path.'),
            nonEmpty: true,
            rejectNul: true,
          ),
          'content': _FieldCheck(_stringSchema('The full file content.')),
        },
      ),
      tool(
        name: edit,
        description: 'Replace one string in a file.',
        required: const ['path', 'oldString', 'newString'],
        riskTier: RiskTier.high,
        fields: {
          'path': _FieldCheck(
            _stringSchema('The file path.'),
            nonEmpty: true,
            rejectNul: true,
          ),
          'oldString': _FieldCheck(_stringSchema('The text to replace.')),
          'newString': _FieldCheck(_stringSchema('The replacement.')),
        },
      ),
      tool(
        name: bash,
        description: 'Run a shell command in the workspace.',
        required: const ['command'],
        riskTier: RiskTier.critical,
        fields: {
          'command': _FieldCheck(
            _stringSchema('The command to run.'),
            nonEmpty: true,
            rejectNul: true,
          ),
          'timeout': _FieldCheck(
            _integerSchema('The timeout in seconds.'),
            optional: true,
            min: 1,
          ),
        },
      ),
    ];
  }

  static ZorphyBoundaryResult<PiBuiltinIntent> _decode(
    String tool,
    Map<String, Object?> raw,
    Map<String, _FieldCheck> fields,
  ) {
    final violations = <FieldViolation>[];
    final validated = <String, Object?>{};

    for (final entry in fields.entries) {
      final name = entry.key;
      final check = entry.value;
      final value = raw[name];
      if (value == null) {
        if (!check.optional) {
          violations.add(
            FieldViolation(
              path: '/$name',
              expected: check.expected,
              actual: 'null',
            ),
          );
        }
        continue;
      }
      if (!check.matches(value)) {
        violations.add(
          FieldViolation(
            path: '/$name',
            expected: check.expected,
            actual: '${value.runtimeType} ($value)',
          ),
        );
        continue;
      }
      validated[name] = value;
    }

    for (final key in raw.keys) {
      if (!fields.containsKey(key)) {
        violations.add(
          FieldViolation(
            path: '/$key',
            expected: 'a declared field',
            actual: 'unknown field',
            code: 'unknown_field',
          ),
        );
      }
    }

    if (violations.isNotEmpty) {
      return BoundaryErr<PiBuiltinIntent>(
        targetType: '$tool arguments',
        violations: violations,
      );
    }
    return BoundaryOk(PiBuiltinIntent(tool, Map.unmodifiable(validated)));
  }
}

Map<String, Object?> _stringSchema(String description) => {
  'type': 'string',
  'description': description,
};

Map<String, Object?> _integerSchema(String description) => {
  'type': 'integer',
  'description': description,
};

final class _FieldCheck {
  _FieldCheck(
    this.schema, {
    this.optional = false,
    this.min,
    this.nonEmpty = false,
    this.rejectNul = false,
  });

  final Map<String, Object?> schema;
  final bool optional;

  /// The inclusive lower bound of an integer field, or `null` for no bound.
  final int? min;

  /// Whether a string field must carry at least one character.
  final bool nonEmpty;

  /// Whether a string field must not contain a NUL byte.
  final bool rejectNul;

  String get expected {
    final type = switch (schema['type']) {
      'string' => 'String',
      'integer' => 'int',
      final other => '$other',
    };
    final constraints = [
      if (min != null) '>= $min',
      if (nonEmpty) 'non-empty',
      if (rejectNul) 'without NUL',
    ];
    return constraints.isEmpty ? type : '$type (${constraints.join(', ')})';
  }

  bool matches(Object value) => switch (schema['type']) {
    'string' =>
      value is String &&
          (!nonEmpty || value.isNotEmpty) &&
          (!rejectNul || !value.contains('\u0000')),
    'integer' => value is int && (min == null || value >= min!),
    _ => false,
  };
}
