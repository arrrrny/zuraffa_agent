import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_agent/src/domain/intents/agent_session_intent.dart';
import 'package:zuraffa_agent/src/domain/intents/agent_turn_intent.dart';
import 'package:zuraffa_agent/src/domain/intents/context_maintenance_intent.dart';
import 'package:zuraffa_agent/src/domain/intents/tool_approval_intent.dart';

/// Replay safety is a per-variant contract: a variant that spends model
/// tokens or releases a side effect must never replay after a crash, while an
/// idempotent one may. These expectations restate the issue's classification
/// table on purpose, so a changed annotation fails here.
const _replaySafeByName = <String, bool>{
  'agent_session': false,
  'start_session': false,
  'resume_session': true,
  'branch_session': true,
  'agent_turn': false,
  'prompt_agent': false,
  'steer_agent': true,
  'follow_up_agent': false,
  'abort_turn': true,
  'tool_approval': false,
  'approve_tool': false,
  'reject_tool': true,
  'context_maintenance': true,
  'compact_session': true,
  'load_agent_skills': true,
};

void _expectDescriptor(
  ZorphyIntentDescriptor<ZorphyIntentBase> descriptor,
  String intentName,
) {
  expect(descriptor.intentName, intentName);
  expect(descriptor.replaySafe, _replaySafeByName[intentName]);
}

void _expectWireRoundTrip<T extends ZorphyIntentBase>(
  ZorphyBoundaryResult<T> Function(Map<String, Object?>) decode,
  T intent,
) {
  final wire = (intent as ZorphyBoundedWireEncodable).toWire();
  final decoded = decode(wire);
  expect(decoded.isOk, isTrue, reason: '${intent.runtimeType} should decode');
  final value = decoded.valueOrNull!;
  expect(value.runtimeType, intent.runtimeType);
  expect((value as ZorphyBoundedWireEncodable).toWire(), wire);
}

/// The generated `.zorphy.dart` parts are excluded from `dart analyze`, so the
/// boundary contract they implement is pinned here instead: a malformed wire
/// map must be refused with the offending JSON pointer, never silently coerced.
void _expectBoundaryRejection<T extends ZorphyIntentBase>(
  ZorphyBoundaryResult<T> Function(Map<String, Object?>, {ZorphyWireMode mode})
  decode,
  Map<String, Object?> wire, {
  required String reason,
  String? path,
  String? code,
}) {
  final result = decode(wire, mode: ZorphyWireMode.strict);
  expect(result.isOk, isFalse, reason: reason);
  final violations = (result as BoundaryErr<T>).violations;
  expect(violations, isNotEmpty, reason: reason);
  if (path != null) {
    expect(violations.map((v) => v.path), contains(path), reason: reason);
  }
  if (code != null) {
    expect(violations.map((v) => v.code), contains(code), reason: reason);
  }
}

void main() {
  group('AgentSessionIntent', () {
    final start = StartSessionIntent(
      sessionId: 'session-1',
      workingDirectory: '/workspace',
      modelId: 'model-1',
    );
    final resume = ResumeSessionIntent(
      sessionId: 'session-1',
      leafEntryId: 'entry-3',
    );
    final branch = BranchSessionIntent(
      sessionId: 'session-1',
      parentEntryId: 'entry-3',
    );

    test('descriptors carry the declared name and replay-safety decision', () {
      _expectDescriptor(AgentSessionIntent.descriptor, 'agent_session');
      _expectDescriptor(StartSessionIntent.descriptor, 'start_session');
      _expectDescriptor(ResumeSessionIntent.descriptor, 'resume_session');
      _expectDescriptor(BranchSessionIntent.descriptor, 'branch_session');
    });

    test('every variant round-trips through the root wire decoder', () {
      for (final intent in <AgentSessionIntent>[start, resume, branch]) {
        _expectWireRoundTrip(AgentSessionIntent.fromWire, intent);
      }
    });

    test('the discriminator tag is the snake_case class name', () {
      expect(start.toWire()['kind'], 'start_session_intent');
      expect(resume.toWire()['kind'], 'resume_session_intent');
      expect(branch.toWire()['kind'], 'branch_session_intent');
    });

    test('boundary rejects malformed wire input', () {
      final valid = start.toWire();
      _expectBoundaryRejection(
        AgentSessionIntent.fromWire,
        {...valid, 'unexpected': true},
        reason: 'strict mode must reject an unknown key',
        path: '/unexpected',
        code: 'unknown_field',
      );
      _expectBoundaryRejection(
        AgentSessionIntent.fromWire,
        {...valid, 'sessionId': 42},
        reason: 'a required String field must reject an int',
        path: '/sessionId',
      );
      _expectBoundaryRejection(
        AgentSessionIntent.fromWire,
        Map<String, Object?>.of(valid)..remove('sessionId'),
        reason: 'a missing required field must be rejected',
        path: '/sessionId',
      );
      _expectBoundaryRejection(
        AgentSessionIntent.fromWire,
        {...valid, 'schemaVersion': 2},
        reason: 'a future schemaVersion must be rejected',
        path: '/schemaVersion',
      );
    });

    test('intentDigest is deterministic and payload-sensitive', () {
      final same = StartSessionIntent(
        sessionId: 'session-1',
        workingDirectory: '/workspace',
        modelId: 'model-1',
      );
      final different = StartSessionIntent(
        sessionId: 'session-1',
        workingDirectory: '/workspace',
        modelId: 'model-2',
      );
      expect(start.intentDigest(), same.intentDigest());
      expect(start.intentDigest(), isNot(different.intentDigest()));
    });
  });

  group('AgentTurnIntent', () {
    final prompt = PromptAgentIntent(
      sessionId: 'session-1',
      turnIndex: 2,
      prompt: 'hello',
    );
    final steer = SteerAgentIntent(
      sessionId: 'session-1',
      turnIndex: 2,
      instruction: 'be brief',
    );
    final followUp = FollowUpAgentIntent(
      sessionId: 'session-1',
      turnIndex: 2,
      prompt: 'hello',
    );
    final abort = AbortTurnIntent(sessionId: 'session-1', turnIndex: 2);

    test('descriptors carry the declared name and replay-safety decision', () {
      _expectDescriptor(AgentTurnIntent.descriptor, 'agent_turn');
      _expectDescriptor(PromptAgentIntent.descriptor, 'prompt_agent');
      _expectDescriptor(SteerAgentIntent.descriptor, 'steer_agent');
      _expectDescriptor(FollowUpAgentIntent.descriptor, 'follow_up_agent');
      _expectDescriptor(AbortTurnIntent.descriptor, 'abort_turn');
    });

    test('every variant round-trips through the root wire decoder', () {
      for (final intent in <AgentTurnIntent>[prompt, steer, followUp, abort]) {
        _expectWireRoundTrip(AgentTurnIntent.fromWire, intent);
      }
    });

    test('boundary rejects malformed wire input', () {
      final valid = prompt.toWire();
      _expectBoundaryRejection(
        AgentTurnIntent.fromWire,
        {...valid, 'unexpected': true},
        reason: 'strict mode must reject an unknown key',
        path: '/unexpected',
        code: 'unknown_field',
      );
      _expectBoundaryRejection(
        AgentTurnIntent.fromWire,
        {...valid, 'turnIndex': 'two'},
        reason: 'a required int field must reject a String',
        path: '/turnIndex',
      );
      _expectBoundaryRejection(
        AgentTurnIntent.fromWire,
        Map<String, Object?>.of(valid)..remove('turnIndex'),
        reason: 'a missing required field must be rejected',
        path: '/turnIndex',
      );
      _expectBoundaryRejection(
        AgentTurnIntent.fromWire,
        {...valid, 'schemaVersion': 2},
        reason: 'a future schemaVersion must be rejected',
        path: '/schemaVersion',
      );
    });

    test('variants with identical payloads never share a digest', () {
      // Prompt and follow-up carry the exact same fields; only the declared
      // intent name separates them, and it must.
      expect(prompt.intentDigest(), isNot(followUp.intentDigest()));
    });
  });

  group('ToolApprovalIntent', () {
    final approve = ApproveToolIntent(toolCallId: 'call-7');
    final reject = RejectToolIntent(toolCallId: 'call-7', reason: 'unsafe');

    test('descriptors carry the declared name and replay-safety decision', () {
      _expectDescriptor(ToolApprovalIntent.descriptor, 'tool_approval');
      _expectDescriptor(ApproveToolIntent.descriptor, 'approve_tool');
      _expectDescriptor(RejectToolIntent.descriptor, 'reject_tool');
    });

    test('every variant round-trips through the root wire decoder', () {
      for (final intent in <ToolApprovalIntent>[approve, reject]) {
        _expectWireRoundTrip(ToolApprovalIntent.fromWire, intent);
      }
    });

    test('boundary rejects malformed wire input', () {
      final valid = approve.toWire();
      _expectBoundaryRejection(
        ToolApprovalIntent.fromWire,
        {...valid, 'unexpected': true},
        reason: 'strict mode must reject an unknown key',
        path: '/unexpected',
        code: 'unknown_field',
      );
      _expectBoundaryRejection(
        ToolApprovalIntent.fromWire,
        {...valid, 'toolCallId': 7},
        reason: 'a required String field must reject an int',
        path: '/toolCallId',
      );
      _expectBoundaryRejection(
        ToolApprovalIntent.fromWire,
        Map<String, Object?>.of(valid)..remove('toolCallId'),
        reason: 'a missing required field must be rejected',
        path: '/toolCallId',
      );
      _expectBoundaryRejection(
        ToolApprovalIntent.fromWire,
        {...valid, 'schemaVersion': 2},
        reason: 'a future schemaVersion must be rejected',
        path: '/schemaVersion',
      );
    });

    test('approval and rejection of one tool call never share a digest', () {
      expect(approve.intentDigest(), isNot(reject.intentDigest()));
    });
  });

  group('ContextMaintenanceIntent', () {
    final compact = CompactSessionIntent(
      sessionId: 'session-1',
      strategy: 'summarize',
      targetTokens: 4096,
    );
    final skills = LoadAgentSkillsIntent(
      sessionId: 'session-1',
      workingDirectory: '/workspace',
      skillDirectories: const ['/workspace/.agents/skills'],
    );

    test('descriptors carry the declared name and replay-safety decision', () {
      _expectDescriptor(
        ContextMaintenanceIntent.descriptor,
        'context_maintenance',
      );
      _expectDescriptor(CompactSessionIntent.descriptor, 'compact_session');
      _expectDescriptor(LoadAgentSkillsIntent.descriptor, 'load_agent_skills');
    });

    test('the variant round-trips through the root wire decoder', () {
      _expectWireRoundTrip(ContextMaintenanceIntent.fromWire, compact);
      _expectWireRoundTrip(ContextMaintenanceIntent.fromWire, skills);
    });

    test('an omitted optional field round-trips as an explicit null', () {
      final withoutTarget = CompactSessionIntent(
        sessionId: 'session-1',
        strategy: 'summarize',
      );
      expect(withoutTarget.toWire().containsKey('targetTokens'), isTrue);
      expect(withoutTarget.toWire()['targetTokens'], isNull);
      final decoded = ContextMaintenanceIntent.fromWire(withoutTarget.toWire());
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, isA<CompactSessionIntent>());
      expect(
        (decoded.valueOrNull! as CompactSessionIntent).targetTokens,
        isNull,
      );
    });

    test('boundary rejects malformed wire input', () {
      final valid = compact.toWire();
      _expectBoundaryRejection(
        ContextMaintenanceIntent.fromWire,
        {...valid, 'unexpected': true},
        reason: 'strict mode must reject an unknown key',
        path: '/unexpected',
        code: 'unknown_field',
      );
      _expectBoundaryRejection(
        ContextMaintenanceIntent.fromWire,
        {...valid, 'strategy': 7},
        reason: 'a required String field must reject an int',
        path: '/strategy',
      );
      _expectBoundaryRejection(
        ContextMaintenanceIntent.fromWire,
        Map<String, Object?>.of(valid)..remove('strategy'),
        reason: 'a missing required field must be rejected',
        path: '/strategy',
      );
      _expectBoundaryRejection(
        ContextMaintenanceIntent.fromWire,
        {...valid, 'schemaVersion': 2},
        reason: 'a future schemaVersion must be rejected',
        path: '/schemaVersion',
      );
    });

    test('nullable targetTokens does not change the digest contract', () {
      final withoutTarget = CompactSessionIntent(
        sessionId: 'session-1',
        strategy: 'summarize',
      );
      expect(compact.intentDigest(), isNot(withoutTarget.intentDigest()));
    });
  });

  test('fromWire rejects an unknown discriminator', () {
    expect(AgentSessionIntent.fromWire({'kind': 'nope'}).isOk, isFalse);
    expect(AgentTurnIntent.fromWire({'kind': 'nope'}).isOk, isFalse);
    expect(ToolApprovalIntent.fromWire({'kind': 'nope'}).isOk, isFalse);
    expect(ContextMaintenanceIntent.fromWire({'kind': 'nope'}).isOk, isFalse);
  });
}
