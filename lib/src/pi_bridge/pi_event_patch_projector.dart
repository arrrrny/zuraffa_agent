/// Projects pi's [AgentEvent] stream into Zuraffa's reactive domain
/// (issue #213, ZAG-005).
///
/// pi owns the agent runtime; `AgentSessionDocument` and
/// `ToolExecutionRecord` are Zuraffa-owned derived views of it
/// (`docs/agent-domain-projections.md`). This projector is the one place that
/// maps pi events onto those views, and it stays inside `lib/src/pi_bridge/`
/// so the upstream pi Dart port remains pure.
///
/// High-frequency token deltas arrive as one event per chunk, so the projector
/// never writes per event: it accumulates `ZorphyPatch`es and folds them with
/// `ZorphyPatch.compose()`, then writes the composed patch once per frame
/// ([PiEventPatchProjector.frameBudget]). Terminal events (`turn_end`,
/// `tool_execution_end`, `agent_end`) settle the pending frame first, so a
/// burst can never swallow a turn boundary or a tool's final result.
library;

import 'dart:async';
import 'dart:convert' as convert;

import 'package:pi/pi.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/entities/tool_execution_record/tool_execution_record.dart';

/// Cancels a scheduled frame that has not run yet.
typedef PiProjectorCancel = void Function();

/// Schedules one coalesced frame: [onFrame] runs [delay] after the call.
///
/// Returns a [PiProjectorCancel] so a frame the projector no longer needs (a
/// direct [PiEventPatchProjector.flush] or a dispose) is dropped instead of
/// firing later against a disposed projector. Injectable so a test can hold a
/// frame and observe the burst before it is written; the default is a
/// [Timer].
typedef PiProjectorScheduler = PiProjectorCancel Function(
  Duration delay,
  void Function() onFrame,
);

/// Estimates the USD cost of one pi [Usage].
///
/// pi's [Usage] carries token counts only, so USD is a host concern: the
/// projector commits whatever this estimator answers (zero by default).
typedef PiCostEstimator = double Function(Usage usage);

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

/// Streams pi [AgentEvent]s into a [ZfaStore] as coalesced `ZorphyPatch`es.
///
/// The store must have `AgentSessionDocument.descriptor` and
/// `ToolExecutionRecord.descriptor` registered. The constructor seeds the
/// session document under [sessionId] when the store holds none, and the
/// [session] / [toolExecutions] signals are the push-style view of what the
/// projector wrote.
///
/// The projection covers every pi [AgentEvent] variant: streamed assistant
/// content drives `runPhase`, tool lifecycle drives the tool record and the
/// phase, and `turn_end` commits the turn's token/cost totals. The phase
/// variants pi has no event for (`awaitingApproval`, `compacting`, `failed`)
/// stay unprojected: an approval decision comes from the before-tool-call
/// hook, not the event stream.
final class PiEventPatchProjector {
  /// Creates a projector writing under [sessionId] into [store].
  PiEventPatchProjector({
    required this._store,
    required this.sessionId,
    required this.workingDirectory,
    required this.modelId,
    required this.providerId,
    this.frameBudget = const Duration(milliseconds: 16),
    PiProjectorScheduler? scheduler,
    PiCostEstimator? costEstimator,
    this.onToolChanged,
  }) : _scheduler = scheduler ?? _timerScheduler,
       _costEstimator = costEstimator ?? _zeroCost {
    _seed();
    _session = ZfaSignal<AgentSessionDocument?>(this, _readSession());
    _tools = ZfaSignal<List<ToolExecutionRecord>>(this, _readTools());
  }

  /// The session identity every write is keyed by.
  final String sessionId;

  /// The working directory projected onto the session document at seed time.
  final String workingDirectory;

  /// The model identity projected onto the session document at seed time.
  final String modelId;

  /// The provider identity projected onto the session document at seed time.
  final String providerId;

  /// How long a burst may accumulate before its composed patch is written.
  final Duration frameBudget;

  /// Called with a tool call id every time that row is written to the store.
  ///
  /// The isolate worker keeps a dirty set from it, so a broadcast diffs only
  /// the rows that changed instead of reading, filtering and sorting the
  /// session's whole tool history on every frame.
  final void Function(String toolCallId)? onToolChanged;

  final ZfaStore _store;
  final PiProjectorScheduler _scheduler;
  final PiCostEstimator _costEstimator;

  late final ZfaSignal<AgentSessionDocument?> _session;
  late final ZfaSignal<List<ToolExecutionRecord>> _tools;

  AgentSessionDocumentPatch? _pendingSession;
  final Map<String, ToolExecutionRecord> _pendingToolStarts =
      <String, ToolExecutionRecord>{};
  final Map<String, ToolExecutionRecordPatch> _pendingToolPatches =
      <String, ToolExecutionRecordPatch>{};

  /// This session's tool rows, kept in step with the store by [flush].
  ///
  /// Seeded once from the store at construction; afterwards only the rows a
  /// frame wrote are read back, so the ordered view below never re-scans the
  /// session's whole tool history.
  final Map<String, ToolExecutionRecord> _toolRows =
      <String, ToolExecutionRecord>{};

  /// The most recently committed turn fingerprints, oldest first.
  ///
  /// Bounded: only a replay of the recent tail matters, so old entries are
  /// pruned rather than kept for the projector's whole life.
  final Set<String> _committedTurns = <String>{};
  static const int _maxCommittedTurns = 32;
  void Function()? _unsubscribe;
  bool _flushScheduled = false;
  int _frameGeneration = 0;
  PiProjectorCancel? _cancelFrame;
  bool _disposed = false;

  /// The reactive projection of the session document.
  ZfaSignal<AgentSessionDocument?> get session => _session;

  /// The reactive projection of the tool records, ordered by turn then id.
  ZfaSignal<List<ToolExecutionRecord>> get toolExecutions => _tools;

  /// Subscribes to [agent]'s event stream; the returned function detaches.
  void Function() attach(Agent agent) {
    final unsubscribe = agent.subscribe((event) async {
      project(event);
    });
    _unsubscribe = unsubscribe;
    return () {
      unsubscribe();
      if (identical(_unsubscribe, unsubscribe)) {
        _unsubscribe = null;
      }
    };
  }

  /// Projects one pi [AgentEvent] into the store.
  void project(AgentEvent event) {
    if (_disposed) return;
    switch (event) {
      case AgentStart():
        _enqueueSession(_phasePatch(_thinking('')));
      case AgentEnd():
        flush();
        _applySession(_phasePatch(const AgentRunPhaseIdle()));
      case TurnStart():
        _enqueueSession(_phasePatch(_thinking('')));
      case TurnEnd(:final message):
        _projectTurnEnd(event, message);
      case MessageStart(:final message):
        _projectMessage(message);
      case MessageUpdate(:final message):
        _projectMessage(message);
      case MessageEnd(:final message):
        _projectMessage(message);
      case ToolExecutionStart(:final toolCallId, :final toolName, :final args):
        _projectToolStart(toolCallId, toolName, args);
      case ToolExecutionUpdate(
        :final toolCallId,
        :final toolName,
        :final partialResult,
      ):
        _projectToolUpdate(toolCallId, toolName, partialResult);
      case ToolExecutionEnd(
        :final toolCallId,
        :final toolName,
        :final result,
        :final isError,
      ):
        _projectToolEnd(toolCallId, toolName, result, isError);
    }
  }

  /// Writes every coalesced patch to the store now.
  ///
  /// Called by the frame scheduler, and directly by terminal events so their
  /// writes are never left in a pending frame.
  void flush() {
    if (_disposed) return;
    // Invalidate and cancel any frame still in flight: its work is folded
    // into this flush, and a second timer must never be scheduled beside it.
    _frameGeneration++;
    _cancelFrame?.call();
    _cancelFrame = null;
    _flushScheduled = false;

    final sessionPatch = _pendingSession;
    _pendingSession = null;
    if (sessionPatch != null && sessionPatch.isNotEmpty) {
      _applySession(sessionPatch);
    }

    if (_pendingToolStarts.isEmpty && _pendingToolPatches.isEmpty) return;

    final starts = List<MapEntry<String, ToolExecutionRecord>>.of(
      _pendingToolStarts.entries,
    )..sort((a, b) => a.key.compareTo(b.key));
    _pendingToolStarts.clear();
    for (final entry in starts) {
      _store.upsert(ToolExecutionRecord.descriptor, entry.value);
      _toolRows[entry.key] = entry.value;
      onToolChanged?.call(entry.key);
    }

    final patches = List<MapEntry<String, ToolExecutionRecordPatch>>.of(
      _pendingToolPatches.entries,
    )..sort((a, b) => a.key.compareTo(b.key));
    _pendingToolPatches.clear();
    for (final entry in patches) {
      final key = _toolKey(sessionId, entry.key);
      _store.patch(ToolExecutionRecord.descriptor, key, entry.value);
      final row = _store.read(ToolExecutionRecord.descriptor, key);
      if (row == null) {
        _toolRows.remove(entry.key);
      } else {
        _toolRows[entry.key] = row;
      }
      onToolChanged?.call(entry.key);
    }
    _tools.value = _orderedTools();
  }

  /// Settles pending work, detaches from the agent, and stops projecting.
  void dispose() {
    if (_disposed) return;
    flush();
    _unsubscribe?.call();
    _unsubscribe = null;
    _disposed = true;
  }

  void _seed() {
    final existing = _readSession();
    if (existing == null) {
      _store.upsert(
        AgentSessionDocument.descriptor,
        AgentSessionDocument.fromTrusted(
          sessionId: sessionId,
          workingDirectory: workingDirectory,
          modelId: modelId,
          providerId: providerId,
          runPhase: const AgentRunPhaseIdle(),
          turnCount: 0,
          inputTokens: 0,
          outputTokens: 0,
          cacheReadTokens: 0,
          totalCostUsd: 0,
          supervisorCrashCount: 0,
        ),
      );
      return;
    }
    // A resumed session keeps its accumulated counters, but the constructor
    // metadata describes the run being projected now: reconcile it instead of
    // silently keeping the previous run's values.
    var patch = AgentSessionDocumentPatch();
    if (existing.workingDirectory != workingDirectory) {
      patch = patch.withWorkingDirectory(workingDirectory);
    }
    if (existing.modelId != modelId) {
      patch = patch.withModelId(modelId);
    }
    if (existing.providerId != providerId) {
      patch = patch.withProviderId(providerId);
    }
    if (patch.isNotEmpty) {
      _store.patch(AgentSessionDocument.descriptor, sessionId, patch);
    }
  }

  AgentSessionDocument? _readSession() =>
      _store.read(AgentSessionDocument.descriptor, sessionId);

  List<ToolExecutionRecord> _readTools() {
    // One store can serve several sessions: this projector's view is only the
    // rows keyed by its own sessionId, never a sibling session's tools.
    final records = _store
        .readAll(ToolExecutionRecord.descriptor)
        .where((record) => record.sessionId == sessionId);
    for (final record in records) {
      _toolRows[record.toolCallId] = record;
    }
    return _orderedTools();
  }

  /// The retained tool rows, ordered by turn then id.
  List<ToolExecutionRecord> _orderedTools() {
    final records = _toolRows.values.toList()
      ..sort((a, b) {
        final byTurn = a.turnIndex.compareTo(b.turnIndex);
        return byTurn != 0 ? byTurn : a.toolCallId.compareTo(b.toolCallId);
      });
    return List<ToolExecutionRecord>.unmodifiable(records);
  }

  /// The in-progress turn: every committed turn plus this one.
  int _turnIndex() => (_readSession()?.turnCount ?? 0) + 1;

  AgentRunPhase _thinking(String thought) => AgentRunPhaseThinking.fromTrusted(
    turnIndex: _turnIndex(),
    streamingThought: thought,
  );

  AgentRunPhase _streaming(String text) => AgentRunPhaseStreaming.fromTrusted(
    turnIndex: _turnIndex(),
    streamingText: text,
  );

  AgentRunPhase _executingTool(String toolCallId, String toolName) =>
      AgentRunPhaseExecutingTool.fromTrusted(
        toolCallId: toolCallId,
        toolName: toolName,
      );

  AgentSessionDocumentPatch _phasePatch(AgentRunPhase phase) =>
      AgentSessionDocumentPatch().withRunPhase(phase);

  void _projectMessage(AgentMessage message) {
    if (message is! AssistantMessage) return;
    final text = StringBuffer();
    final thought = StringBuffer();
    for (final block in message.content) {
      if (block is TextBlock) {
        text.write(block.text);
      } else if (block is ThinkingBlock) {
        thought.write(block.text);
      }
    }
    _enqueueSession(
      _phasePatch(
        text.isNotEmpty
            ? _streaming(text.toString())
            : _thinking(thought.toString()),
      ),
    );
  }

  void _projectToolStart(
    String toolCallId,
    String toolName,
    Map<String, Object?> args,
  ) {
    // A replayed start must never reset a record that already carries its
    // result: if the durable row exists (a completed tool, or one whose
    // update/end already landed), the store is the authority and the start is
    // a no-op. Only a genuinely new tool call is upserted.
    final existing = _store.read(
      ToolExecutionRecord.descriptor,
      _toolKey(sessionId, toolCallId),
    );
    if (existing == null) {
      _pendingToolStarts[toolCallId] = ToolExecutionRecord.fromTrusted(
        sessionId: sessionId,
        toolCallId: toolCallId,
        toolName: toolName,
        arguments: Map<String, Object?>.from(args),
        isError: false,
        turnIndex: _turnIndex(),
      );
    }
    _enqueueSession(_phasePatch(_executingTool(toolCallId, toolName)));
    _scheduleFlush();
  }

  void _projectToolUpdate(
    String toolCallId,
    String toolName,
    Object? partialResult,
  ) {
    _composeTool(
      toolCallId,
      ToolExecutionRecordPatch().withOutput(_renderToolValue(partialResult)),
    );
    _enqueueSession(_phasePatch(_executingTool(toolCallId, toolName)));
    _scheduleFlush();
  }

  void _projectToolEnd(
    String toolCallId,
    String toolName,
    Object? result,
    bool isError,
  ) {
    _composeTool(
      toolCallId,
      ToolExecutionRecordPatch()
          .withOutput(_renderToolValue(result))
          .withIsError(isError),
    );
    _enqueueSession(_phasePatch(_thinking('')));
    // Terminal: settle now so the final result can never sit in a frame.
    flush();
  }

  void _composeTool(String toolCallId, ToolExecutionRecordPatch patch) {
    final pending = _pendingToolPatches[toolCallId];
    _pendingToolPatches[toolCallId] = pending == null
        ? patch
        : pending.compose(patch);
  }

  void _projectTurnEnd(TurnEnd event, AgentMessage message) {
    // A turn boundary settles the frame first: the next turn's patches must
    // never compose onto this turn's.
    flush();
    final fingerprint = _turnFingerprint(event);
    if (fingerprint != null && !_commitTurnOnce(fingerprint)) return;
    final doc = _readSession();
    if (doc == null) return;
    final usage = message is AssistantMessage ? message.usage : null;
    _applySession(
      AgentSessionDocumentPatch()
          .withInputTokens(doc.inputTokens + (usage?.inputTokens ?? 0))
          .withOutputTokens(doc.outputTokens + (usage?.outputTokens ?? 0))
          .withCacheReadTokens(
            doc.cacheReadTokens + (usage?.cacheReadInputTokens ?? 0),
          )
          .withTotalCostUsd(
            doc.totalCostUsd + (usage == null ? 0 : _costEstimator(usage)),
          )
          .withTurnCount(doc.turnCount + 1)
          .withRunPhase(const AgentRunPhaseIdle()),
    );
  }

  /// A stable identity for one turn, used to ignore a replayed stream, or
  /// `null` when the turn end carries no trustworthy identity.
  ///
  /// A `turn_end` is the one accumulating projection, so replaying it would
  /// double-count tokens; message updates and tool patches are absolute and
  /// idempotent on their own. Only an assistant message with a provider id is
  /// deduplicated: without the id two genuinely distinct turns with identical
  /// text and usage are indistinguishable from a replay, and dropping one
  /// silently loses tokens and a turn count. Every other turn end (a null id,
  /// or a non-assistant message) is always committed.
  String? _turnFingerprint(TurnEnd event) {
    final message = event.message;
    if (message is! AssistantMessage) return null;
    final id = message.id;
    if (id == null) return null;
    final buffer = StringBuffer()
      ..write(id)
      ..write('|')
      ..write(message.text);
    final usage = message.usage;
    if (usage != null) {
      buffer
        ..write('|')
        ..write(usage.inputTokens)
        ..write(':')
        ..write(usage.outputTokens)
        ..write(':')
        ..write(usage.cacheReadInputTokens);
    }
    for (final toolResult in event.toolResults) {
      buffer
        ..write('|')
        ..write(toolResult.toolCallId)
        ..write(':')
        ..write(toolResult.isError);
    }
    return buffer.toString();
  }

  /// Records [fingerprint] as committed, or answers `false` when it was
  /// already seen (a replay).
  ///
  /// The set is bounded to [_maxCommittedTurns], oldest entry first, so a
  /// long-lived projector does not grow forever; a replay of the recent tail
  /// is what the dedup exists to catch.
  bool _commitTurnOnce(String fingerprint) {
    if (!_committedTurns.add(fingerprint)) return false;
    while (_committedTurns.length > _maxCommittedTurns) {
      _committedTurns.remove(_committedTurns.first);
    }
    return true;
  }

  void _enqueueSession(AgentSessionDocumentPatch patch) {
    if (patch.isEmpty) return;
    final pending = _pendingSession;
    _pendingSession = pending == null ? patch : pending.compose(patch);
    _scheduleFlush();
  }

  void _applySession(AgentSessionDocumentPatch patch) {
    final next = _store.patch(
      AgentSessionDocument.descriptor,
      sessionId,
      patch,
    );
    if (next != null) _session.value = next;
  }

  void _scheduleFlush() {
    if (_flushScheduled || _disposed) return;
    _flushScheduled = true;
    final generation = ++_frameGeneration;
    final cancel = _scheduler(frameBudget, () {
      if (_disposed || generation != _frameGeneration) return;
      _cancelFrame = null;
      _flushScheduled = false;
      flush();
    });
    // A synchronous scheduler already ran (and flushed) the frame: its
    // cancel handle is stale and must not replace the frame now in flight.
    if (generation == _frameGeneration && !_disposed) {
      _cancelFrame = cancel;
    } else {
      cancel();
    }
  }
}
