// The projector's stateless free helpers: the default timer scheduler, the
// zero-cost default, the composite tool key, and tool-value rendering.
part of '../pi_event_patch_projector.dart';

PiProjectorCancel _timerScheduler(Duration delay, void Function() onFrame) {
  final timer = Timer(delay, onFrame);
  return timer.cancel;
}

double _zeroCost(Usage usage) => 0.0;

/// The composite principal key of a [ToolExecutionRecord] in the shape
/// [ZfaStore] digests (the components map, never the typed record).
Map<String, Object?> _toolKey(String sessionId, String toolCallId) =>
    <String, Object?>{'sessionId': sessionId, 'toolCallId': toolCallId};

/// Renders a tool result for [ToolExecutionRecord.output].
String _renderToolValue(Object? value) {
  if (value == null) return '';
  if (value is String) return value;
  try {
    return convert.jsonEncode(value);
  } on Object {
    return value.toString();
  }
}
