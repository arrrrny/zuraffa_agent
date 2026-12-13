/// Deterministic, offline stand-in for pi's streaming LLM call.
///
/// [MockPiProvider] implements pi's `LoopStreamFn`: it scripts multi-turn
/// assistant responses (thinking blocks, text deltas, valid and corrupt
/// tool calls, token usage) and injects faults through a
/// [MockScenarioPolicy]. Nothing here touches the network, a credential, or
/// the clock, so an agent loop driven by it is reproducible byte for byte.
library;

import 'dart:async';

import 'package:pi/pi.dart';

import 'mock_scenario_policy.dart';

/// One streaming chunk a [MockTurn] emits.
sealed class MockChunk {
  /// Creates a chunk.
  const MockChunk();
}

/// A thinking/reasoning delta.
final class MockThinking extends MockChunk {
  /// Creates a thinking delta.
  const MockThinking(this.text);

  /// The delta text.
  final String text;
}

/// A text delta.
final class MockText extends MockChunk {
  /// Creates a text delta.
  const MockText(this.text);

  /// The delta text.
  final String text;
}

/// A well-formed tool call.
final class MockToolCall extends MockChunk {
  /// Creates a tool call.
  const MockToolCall({required this.name, required this.arguments, this.id});

  /// Tool name.
  final String name;

  /// Arguments as the model produced them.
  final Map<String, dynamic> arguments;

  /// Wire id; a deterministic id is generated when omitted.
  final String? id;
}

/// A corrupt tool call: [rawArguments] is not a JSON object the tool can use.
///
/// The emitted [ToolCallBlock] carries the raw string under a
/// `__corrupt_boundary__` marker instead of the declared argument schema, so
/// the consumer's boundary handling (validation, `prepareArguments`, wire
/// codec) is what has to cope with it.
final class MockCorruptToolCall extends MockChunk {
  /// Creates a corrupt tool call.
  const MockCorruptToolCall({
    required this.name,
    required this.rawArguments,
    this.id,
    this.reason = 'malformed tool-call arguments',
  });

  /// Tool name.
  final String name;

  /// The malformed argument payload, kept verbatim for assertions.
  final String rawArguments;

  /// Wire id; a deterministic id is generated when omitted.
  final String? id;

  /// Why the payload is corrupt.
  final String reason;
}

/// One scripted assistant turn.
///
/// A turn streams [chunks] in order inside one `MessageStart … MessageEnd`
/// envelope, then records [usage] and stops for [stopReason] (derived from
/// the chunks when omitted: `toolUse` when the turn carries a tool call,
/// `endTurn` otherwise).
class MockTurn {
  /// Creates a turn.
  const MockTurn({
    this.id,
    this.chunks = const <MockChunk>[],
    this.usage,
    this.stopReason,
    this.gate,
  });

  /// A turn that streams one text delta.
  factory MockTurn.text(String text, {Usage? usage, String? id}) =>
      MockTurn(id: id, chunks: <MockChunk>[MockText(text)], usage: usage);

  /// A turn that streams a thinking delta followed by a text delta.
  factory MockTurn.thinkingThenText(
    String thinking,
    String text, {
    Usage? usage,
    String? id,
  }) => MockTurn(
    id: id,
    chunks: <MockChunk>[MockThinking(thinking), MockText(text)],
    usage: usage,
  );

  /// A turn that streams one tool call.
  factory MockTurn.toolCall({
    required String name,
    required Map<String, dynamic> arguments,
    String? id,
    String? toolCallId,
    Usage? usage,
  }) => MockTurn(
    id: id,
    chunks: <MockChunk>[
      MockToolCall(name: name, arguments: arguments, id: toolCallId),
    ],
    usage: usage,
  );

  /// A turn that emits nothing until [gate] completes (or the caller aborts).
  ///
  /// With no gate and no abort signal the turn never completes, which is how
  /// a timeout scenario is scripted: the test applies `.timeout(...)`.
  factory MockTurn.gated({Completer<void>? gate, String? id}) =>
      MockTurn(id: id, gate: gate ?? Completer<void>());

  /// Optional message id.
  final String? id;

  /// The chunks streamed in order.
  final List<MockChunk> chunks;

  /// Token usage reported on `MessageEnd`.
  final Usage? usage;

  /// Explicit stop reason; derived from [chunks] when null.
  final StopReason? stopReason;

  /// When set, the turn waits for this gate (or the abort signal) first.
  final Completer<void>? gate;
}

/// One recorded request the provider served.
///
/// The API key itself is never stored: [apiKeyProvided] records only whether
/// the caller supplied one.
class MockRequest {
  /// Creates a request record.
  const MockRequest({
    required this.messages,
    required this.modelId,
    required this.provider,
    required this.toolNames,
    required this.apiKeyProvided,
  });

  /// The conversation pi handed to the model, copied at call time.
  final List<AgentMessage> messages;

  /// `config.model.modelId`.
  final String modelId;

  /// `config.model.provider`.
  final String provider;

  /// Names of the tools declared in the context.
  final List<String> toolNames;

  /// Whether an API key was supplied (never the key).
  final bool apiKeyProvided;
}

/// The error a [CrashAfterScenario] injects into the stream.
class MockPiCrash implements Exception {
  /// Creates a crash with [message].
  const MockPiCrash(this.message);

  /// What crashed and why.
  final String message;

  @override
  String toString() => 'MockPiCrash: $message';
}

/// Scripted pi stream function with deterministic fault injection.
///
/// Use it directly as pi's `LoopStreamFn` ([call]) or as `Agent(streamFn:)`
/// ([streamFn]). Each call consumes the next [MockTurn]; once the script is
/// exhausted a final empty `endTurn` turn is served so a tool loop terminates
/// instead of spinning.
///
/// The policy shapes every call:
///
/// - [NominalScenario] streams the script unchanged.
/// - [FailingScenario] answers like a provider error: one `MessageEnd` with
///   `LLM error: <message>` and `StopReason.refused`.
/// - [CorruptBoundaryScenario] rewrites every tool call's arguments into a
///   boundary-violating payload carrying the scenario's reason.
/// - [CrashAfterScenario] throws [MockPiCrash] after `turns` complete turns;
///   with `afterCommit` the crashing turn's `MessageEnd` is emitted first,
///   without it the stream dies mid-turn.
class MockPiProvider {
  /// Creates a provider over [turns] with an optional fault [policy].
  MockPiProvider({
    required List<MockTurn> turns,
    this.policy = const NominalScenario(),
  }) : _turns = List<MockTurn>.unmodifiable(turns);

  static const MockTurn _exhausted = MockTurn(id: 'mock-exhausted');

  final List<MockTurn> _turns;

  /// The fault policy applied to every call.
  final MockScenarioPolicy policy;
  final List<MockRequest> _requests = <MockRequest>[];
  int _cursor = 0;
  int _committedTurns = 0;
  int _inputTokens = 0;
  int _outputTokens = 0;

  /// Every request served so far, in order.
  List<MockRequest> get requests => List<MockRequest>.unmodifiable(_requests);

  /// How many calls have been served.
  int get callCount => _requests.length;

  /// Scripted turns not consumed yet.
  int get remainingTurns => _turns.length - _cursor;

  /// Summed usage reported across served turns.
  Usage get totalUsage =>
      Usage(inputTokens: _inputTokens, outputTokens: _outputTokens);

  /// Rewinds the script (and, by default, the recorded requests) so a test
  /// can replay the exact same run.
  void reset({bool clearRequests = true}) {
    _cursor = 0;
    _committedTurns = 0;
    _inputTokens = 0;
    _outputTokens = 0;
    if (clearRequests) _requests.clear();
  }

  /// This provider as pi's named-parameter stream function.
  LoopStreamFn get loopStreamFn => call;

  /// This provider as the positional `Agent(streamFn:)` callback.
  ///
  /// That callback shape carries no API key and no abort signal, so
  /// [MockRequest.apiKeyProvided] is always false and a gated turn cannot be
  /// aborted through it; use [call] (or [loopStreamFn]) when either matters.
  Stream<AgentEvent> Function(AgentContext, AgentLoopConfig) get streamFn =>
      (AgentContext context, AgentLoopConfig config) =>
          call(context: context, config: config, apiKey: '', abortSignal: null);

  /// Serves the next scripted turn, shaped by [policy].
  Stream<AgentEvent> call({
    required AgentContext context,
    required AgentLoopConfig config,
    required String apiKey,
    required Completer<void>? abortSignal,
  }) async* {
    final callIndex = _requests.length;
    _requests.add(
      MockRequest(
        messages: List<AgentMessage>.unmodifiable(context.messages),
        modelId: config.model.modelId,
        provider: config.model.provider,
        toolNames: <String>[
          for (final tool in context.tools ?? const <dynamic>[])
            (tool as AgentTool<dynamic, dynamic>).name,
        ],
        apiKeyProvided: apiKey.isNotEmpty,
      ),
    );
    final messageId = 'mock-$callIndex';

    // A provider-level failure: pi's own error shape, then stop.
    if (policy case FailingScenario(:final message)) {
      yield MessageStart(
        message: AssistantMessage(id: messageId, content: const <dynamic>[]),
      );
      yield MessageEnd(
        message: AssistantMessage(
          id: messageId,
          content: <dynamic>[TextBlock('LLM error: $message')],
          stopReason: StopReason.refused,
        ),
      );
      return;
    }

    final turn = _cursor < _turns.length ? _turns[_cursor++] : _exhausted;
    final currentPolicy = policy;
    final crashPolicy = currentPolicy is CrashAfterScenario
        ? currentPolicy
        : null;
    final crash = crashPolicy != null && _committedTurns >= crashPolicy.turns;
    final afterCommit = crash && crashPolicy.afterCommit;

    final content = <dynamic>[];
    yield MessageStart(
      message: AssistantMessage(
        id: turn.id ?? messageId,
        content: const <dynamic>[],
      ),
    );

    // A gated turn waits for its gate or the abort signal; a plain turn
    // streams right away (an abort is still honored between chunks below).
    final gate = turn.gate;
    if (gate != null) {
      await (abortSignal == null
          ? gate.future
          : Future.any(<Future<void>>[gate.future, abortSignal.future]));
    }
    if (abortSignal?.isCompleted ?? false) return;

    var chunkIndex = 0;
    for (final chunk in turn.chunks) {
      if (abortSignal?.isCompleted ?? false) return;
      content.add(_blockFor(chunk, messageId, chunkIndex++));
      yield MessageUpdate(
        message: AssistantMessage(
          id: turn.id ?? messageId,
          content: List<dynamic>.of(content),
        ),
      );
      if (crash && !afterCommit) {
        throw MockPiCrash(
          'crash after ${crashPolicy.turns} turns, before commit',
        );
      }
    }
    if (crash && !afterCommit) {
      throw const MockPiCrash('crash before commit: turn emitted no chunk');
    }

    final usage = turn.usage;
    if (usage != null) {
      _inputTokens += usage.inputTokens;
      _outputTokens += usage.outputTokens;
    }
    final stopReason =
        turn.stopReason ??
        (content.whereType<ToolCallBlock>().isNotEmpty
            ? StopReason.toolUse
            : StopReason.endTurn);
    yield MessageEnd(
      message: AssistantMessage(
        id: turn.id ?? messageId,
        content: List<dynamic>.of(content),
        stopReason: stopReason,
        usage: usage,
      ),
    );
    _committedTurns++;
    if (crash && afterCommit) {
      throw const MockPiCrash('crash after commit: MessageEnd was emitted');
    }
  }

  /// Turns [chunk] into the content block it streams.
  Object _blockFor(MockChunk chunk, String messageId, int chunkIndex) {
    final currentPolicy = policy;
    final corruptReason = currentPolicy is CorruptBoundaryScenario
        ? currentPolicy.reason
        : null;
    switch (chunk) {
      case MockThinking(:final text):
        return ThinkingBlock(text);
      case MockText(:final text):
        return TextBlock(text);
      case MockToolCall(:final name, :final arguments, :final id):
        return ToolCallBlock(
          id: id ?? '$messageId-tool-$chunkIndex',
          name: name,
          arguments: corruptReason != null
              ? <String, dynamic>{
                  '__corrupt_boundary__': corruptReason,
                  'raw': jsonEncode(arguments),
                }
              : arguments,
        );
      case MockCorruptToolCall(
        :final name,
        :final rawArguments,
        :final id,
        :final reason,
      ):
        return ToolCallBlock(
          id: id ?? '$messageId-tool-$chunkIndex',
          name: name,
          arguments: <String, dynamic>{
            '__corrupt_boundary__': reason,
            'raw': rawArguments,
          },
        );
    }
  }
}
