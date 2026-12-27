// The tool-call JSON classification seam: malformed tool-call arguments as a
// boundary violation.
part of '../llm_resilience.dart';

// ---------------------------------------------------------------------------
// Tool-call JSON classification
// ---------------------------------------------------------------------------

AppFailure? _classifyToolCallJson(Object error, StackTrace? stackTrace) {
  if (error is! FormatException) return null;
  final text = '${error.message} ${error.source ?? ''}'.toLowerCase();
  if (!text.contains('json')) return null;
  final toolish =
      text.contains('tool') ||
      text.contains('arguments') ||
      text.contains('function call');
  if (!toolish) return null;
  return AppFailure.boundaryViolation(
    message: 'Malformed tool-call JSON: ${error.message}',
    violations: [
      FieldViolation(
        path: '/toolCall/arguments',
        expected: 'valid JSON',
        actual: '${error.source ?? error.message}',
      ),
    ],
    code: 'tool_call_json',
  );
}
