// The result rendering of the zero-trust tool wire: the model-visible text
// and the ToolExecutionRecord written for every call.
part of 'pi_tool_wire_bridge.dart';

extension _PiToolWireResults on PiToolWireBridge {
  String _violationText(
    String toolName,
    String targetType,
    List<FieldViolation> violations,
  ) {
    final buffer = StringBuffer()
      ..write('tool "$toolName" rejected the arguments for $targetType: ');
    if (violations.isEmpty) {
      buffer.write('the payload did not decode.');
    } else {
      buffer.write(
        violations
            .map(
              (violation) =>
                  '${violation.path} expected ${violation.expected} but got '
                  '${violation.actual}',
            )
            .join('; '),
      );
      buffer.write('.');
    }
    buffer.write(' The call did not run; correct the arguments and retry.');
    return buffer.toString();
  }

  /// Renders a use-case result for the model and the record.
  ///
  /// Structured values are JSON-encoded rather than Dart's debug notation, so
  /// a map reaches the model as valid JSON; a value JSON cannot encode falls
  /// back to its `toString`.
  String _stringify(Object? value) {
    if (value == null) return 'ok';
    if (value is String) return value;
    if (value is Map || value is List) {
      try {
        // dart:convert explicitly: `package:pi` also exports a lenient
        // `jsonEncode` that silently drops unsupported values, and the
        // fallback below depends on the strict encoder throwing.
        return JsonEncoder().convert(value);
      } on JsonUnsupportedObjectError {
        // Fall through to the debug representation.
      }
    }
    return '$value';
  }

  AgentToolResult<PiToolWireDetails> _success({
    required String toolName,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required String output,
    bool? approved,
  }) {
    final record = _record(
      toolName: toolName,
      toolCallId: toolCallId,
      arguments: arguments,
      output: output,
      isError: false,
    );
    return AgentToolResult<PiToolWireDetails>(
      content: [TextBlock(output)],
      details: PiToolWireDetails(
        toolName: toolName,
        toolCallId: toolCallId,
        isError: false,
        approved: approved,
        record: record,
      ),
    );
  }

  AgentToolResult<PiToolWireDetails> _error({
    required String toolName,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required String message,
    bool? approved,
  }) {
    final record = _record(
      toolName: toolName,
      toolCallId: toolCallId,
      arguments: arguments,
      output: message,
      isError: true,
    );
    return AgentToolResult<PiToolWireDetails>(
      content: [TextBlock(message)],
      details: PiToolWireDetails(
        toolName: toolName,
        toolCallId: toolCallId,
        isError: true,
        approved: approved,
        record: record,
      ),
    );
  }

  ToolExecutionRecord _record({
    required String toolName,
    required String toolCallId,
    required Map<String, Object?> arguments,
    required String output,
    required bool isError,
  }) {
    final record = ToolExecutionRecord.fromTrusted(
      sessionId: sessionId,
      toolCallId: toolCallId,
      toolName: toolName,
      arguments: arguments,
      output: output,
      isError: isError,
      turnIndex: turnIndex,
    );
    try {
      onToolExecution?.call(record);
    } on Object catch (_) {
      // A host record sink is a notification: its failure must never turn a
      // completed tool call into a crash.
    }
    return record;
  }
}
