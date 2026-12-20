/// The Zuraffa governance extension over pi (FR-001, FR-002, FR-003,
/// contracts/governance-hooks.md).
///
/// [GovernanceExtension.create] turns a [GovernancePolicy] plus the host's
/// telemetry/artifact/approval ports into a [ZuraffaExtension] whose hooks ride
/// pi's real surfaces:
///
///  - `beforeToolCall` — default-deny, deny-list, risk tier, approval gate
///    (denial happens BEFORE execution, SC-001/SC-003).
///  - `afterToolCall` — PII scrubbing, fail-closed sanitizer, oversized-result
///    artifact routing (the model never sees unredacted or oversized bytes,
///    SC-002/SC-007).
///  - `transformContext` — the provider-request egress seam: scrubs the
///    outgoing messages, and a scrubber failure throws so no egress is sent
///    (FR-001, SC-002).
///
/// It ships no second policy engine, approval dispatcher, or provider
/// transport: pi owns execution, this only supplies hook bodies (FR-001).
library;

import 'dart:convert';

import 'package:pi/pi.dart';

import '../approvals/approval_gate.dart';
import '../artifacts/artifact_router.dart';
import '../extensions/zuraffa_extension.dart';
import '../governance/entities/governance_policy.dart';
import '../governance/policy_resolver.dart';
import '../observability/audit_recorder.dart';
import '../observability/secret_scrubber.dart';
import '../ports/agent_approval_port.dart';
import '../ports/agent_artifact_port.dart';
import '../ports/agent_telemetry_port.dart';

/// Builds the governance [ZuraffaExtension] from a policy and host ports.
class GovernanceExtension {
  const GovernanceExtension();

  /// The fail-closed message substituted for content that cannot be scrubbed.
  static const String _failClosedText =
      'tool result withheld: governance redaction failed';

  /// Creates the governance extension for [policy].
  ///
  /// [telemetry] receives audit rows; [artifacts] stores oversized results;
  /// [approvals] presents high-tier approvals. Any may be omitted — a missing
  /// artifact/approval port yields the typed fail-closed path rather than a
  /// silent pass. [scrubber] defaults to [SecretScrubber.defaults] carrying
  /// the merged policy's redaction rules (a policy rule wins over a default
  /// one matching the same text, #309).
  static ZuraffaExtension create(
    GovernancePolicy policy, {
    AgentTelemetryPort? telemetry,
    AgentArtifactPort? artifacts,
    AgentApprovalPort? approvals,
    SecretScrubber? scrubber,
    PolicyResolver resolver = const PolicyResolver(),
  }) {
    final merged = resolver.merge([policy]);
    final effectiveScrubber =
        scrubber ?? SecretScrubber.defaults(policyRules: merged.redactionRules);
    final audit = telemetry == null
        ? null
        : AuditRecorder(telemetry: telemetry);
    final router = ArtifactRouter(
      port: artifacts,
      threshold: resolver.oversizedThreshold(merged),
    );
    final gate = ApprovalGate(port: approvals);

    Future<BeforeToolCallResult?> beforeToolCall(
      BeforeToolCallContext ctx, {
      bool Function()? isAborted,
    }) async {
      final tool = ctx.toolName;
      if (resolver.isDenied(merged, tool)) {
        audit?.recordOutcome(phase: 'tool-call', outcome: 'deny');
        return BeforeToolCallResult(
          block: const TextBlock('tool denied by governance policy'),
          reason: 'tool "$tool" denied by governance policy',
        );
      }
      if (resolver.requiresApproval(merged, tool)) {
        final outcome = await gate.request(
          ApprovalRequest(
            toolName: tool,
            tier: resolver.tierOf(merged, tool),
            deadline: const Duration(minutes: 5),
            args: ctx.args,
          ),
          isAborted: isAborted,
        );
        return _approvalResult(audit, tool, outcome);
      }
      audit?.recordOutcome(phase: 'tool-call', outcome: 'allow');
      return null;
    }

    Future<AfterToolCallResult?> afterToolCall(
      AfterToolCallContext ctx, {
      bool Function()? isAborted,
    }) async {
      final original = ctx.result.content;
      final List<ContentBlock> scrubbed;
      try {
        scrubbed = _scrubBlocks(effectiveScrubber, original);
      } on SecretScrubberError {
        audit?.recordOutcome(
          phase: 'tool-call',
          outcome: 'failClosed',
          error: 'redaction failed',
        );
        return const AfterToolCallResult(
          content: [TextBlock(_failClosedText)],
          isError: true,
          terminate: true,
        );
      }
      final changed = !_sameContent(original, scrubbed);

      final byteSize = _byteSize(scrubbed);
      if (byteSize > router.threshold) {
        final routing = await router.route(ctx.toolName, _bytes(scrubbed));
        switch (routing) {
          case InlineArtifact():
            // The routed bytes fit inline: hand back the scrubbed blocks
            // themselves so a binary or mixed payload is never forced
            // through utf8.decode (#337).
            return AfterToolCallResult(
              content: scrubbed,
              details: ctx.result.details,
              terminate: ctx.result.terminate,
            );
          case ArtifactRefOutcome(:final ref):
            audit?.recordOutcome(
              phase: 'artifact-route',
              outcome: 'artifactRef',
              redacted: changed,
            );
            return AfterToolCallResult(
              content: [TextBlock(ref.summary)],
              details: ref,
              terminate: ctx.result.terminate,
            );
          case MissingArtifactPortOutcome():
            audit?.recordOutcome(
              phase: 'artifact-route',
              outcome: 'missingArtifactPort',
            );
            return const AfterToolCallResult(
              content: [
                TextBlock('oversized result withheld: no artifact port'),
              ],
              isError: true,
              terminate: true,
            );
        }
      }

      audit?.recordOutcome(
        phase: 'tool-call',
        outcome: changed ? 'redact' : 'allow',
        redacted: changed,
      );
      return AfterToolCallResult(
        content: scrubbed,
        details: ctx.result.details,
        terminate: ctx.result.terminate,
      );
    }

    Future<List<AgentMessage>> transformContext(
      List<AgentMessage> messages, {
      bool Function()? isAborted,
    }) async {
      final out = <AgentMessage>[];
      var changed = false;
      for (final message in messages) {
        try {
          out.add(
            _scrubMessage(
              effectiveScrubber,
              message,
              onChanged: () => changed = true,
            ),
          );
        } on SecretScrubberError {
          audit?.recordOutcome(
            phase: 'provider-request',
            outcome: 'failClosed',
            error: 'egress sanitization failed',
          );
          rethrow; // fail closed: no egress request is sent (SC-002).
        }
      }
      audit?.recordOutcome(
        phase: 'provider-request',
        outcome: changed ? 'redact' : 'allow',
        redacted: changed,
      );
      return out;
    }

    return ZuraffaExtension(
      id: 'zuraffa-governance',
      beforeToolCall: beforeToolCall,
      afterToolCall: afterToolCall,
      transformContext: transformContext,
    );
  }

  static BeforeToolCallResult? _approvalResult(
    AuditRecorder? audit,
    String tool,
    ApprovalOutcome outcome,
  ) {
    switch (outcome) {
      case ApprovalGranted():
        audit?.recordOutcome(phase: 'approval', outcome: 'approvalGranted');
        return null;
      case ApprovalDenied():
        audit?.recordOutcome(phase: 'approval', outcome: 'approvalDenied');
        return BeforeToolCallResult(
          block: const TextBlock('tool denied: approval denied'),
          reason: 'tool "$tool" denied: approval denied',
        );
      case ApprovalExpired():
        audit?.recordOutcome(phase: 'approval', outcome: 'approvalExpired');
        return BeforeToolCallResult(
          block: const TextBlock('tool denied: approval expired'),
          reason: 'tool "$tool" denied: approval expired',
        );
      case ApprovalAborted():
        audit?.recordOutcome(phase: 'approval', outcome: 'approvalAborted');
        return BeforeToolCallResult(
          block: const TextBlock('tool denied: aborted'),
          reason: 'tool "$tool" denied: aborted',
        );
      case MissingApprovalPort():
        audit?.recordOutcome(
          phase: 'approval',
          outcome: 'missingApprovalPort',
          error: 'missingApprovalPort',
        );
        return BeforeToolCallResult(
          block: const TextBlock('tool denied: no approval port'),
          reason: 'tool "$tool" denied: missing approval port',
        );
      case DurableUnavailable():
        audit?.recordOutcome(phase: 'approval', outcome: 'durableUnavailable');
        return BeforeToolCallResult(
          block: const TextBlock('tool denied: durable approvals unavailable'),
          reason: 'tool "$tool" denied: durable approvals unavailable (pi#12)',
        );
    }
  }

  static List<ContentBlock> _scrubBlocks(
    SecretScrubber scrubber,
    List<ContentBlock> blocks, {
    void Function()? onChanged,
  }) {
    final out = <ContentBlock>[];
    for (final block in blocks) {
      switch (block) {
        case TextBlock(:final text):
          final scrubbed = scrubber.scrub(text);
          if (scrubbed != text) onChanged?.call();
          out.add(TextBlock(scrubbed));
        case ImageBlock():
          out.add(block);
      }
    }
    return out;
  }

  static AgentMessage _scrubMessage(
    SecretScrubber scrubber,
    AgentMessage m, {
    void Function()? onChanged,
  }) {
    switch (m) {
      case UserMessage(:final content):
        return UserMessage(
          content: _scrubBlocks(scrubber, content, onChanged: onChanged),
        );
      case ToolResultMessage(
        :final toolCallId,
        :final toolName,
        :final content,
        :final isError,
      ):
        return ToolResultMessage(
          toolCallId: toolCallId,
          toolName: toolName,
          content: _scrubBlocks(scrubber, content, onChanged: onChanged),
          isError: isError,
        );
      case AssistantMessage(
        :final id,
        :final content,
        :final stopReason,
        :final usage,
      ):
        final scrubbed = <Object?>[
          for (final block in content)
            _scrubAssistantBlock(scrubber, block, onChanged: onChanged),
        ];
        return AssistantMessage(
          id: id,
          content: scrubbed,
          stopReason: stopReason,
          usage: usage,
        );
      case CustomMessage(:final type, :final data, :final display):
        final scrubbedDisplay = _scrubText(
          scrubber,
          display,
          onChanged: onChanged,
        );
        return CustomMessage(
          type: type,
          // `data` keys are application-defined, so they are scrubbed too;
          // tool-argument keys are parameter names and stay untouched.
          data: _scrubMap(
            scrubber,
            data,
            onChanged: onChanged,
            scrubKeys: true,
          ),
          display: scrubbedDisplay,
        );
    }
  }

  /// Scrubs one element of [AssistantMessage.content]: the text of a
  /// [TextBlock] or [ThinkingBlock], every string leaf of a [ToolCallBlock]'s
  /// arguments, and anything else untouched (#337).
  static Object? _scrubAssistantBlock(
    SecretScrubber scrubber,
    Object? block, {
    void Function()? onChanged,
  }) {
    switch (block) {
      case TextBlock(:final text):
        return TextBlock(_scrubText(scrubber, text, onChanged: onChanged));
      case ThinkingBlock(:final text):
        return ThinkingBlock(_scrubText(scrubber, text, onChanged: onChanged));
      case ToolCallBlock(:final id, :final name, :final arguments):
        return ToolCallBlock(
          id: id,
          name: name,
          arguments: _scrubMap(scrubber, arguments, onChanged: onChanged),
        );
      default:
        return block;
    }
  }

  static String _scrubText(
    SecretScrubber scrubber,
    String text, {
    void Function()? onChanged,
  }) {
    final scrubbed = scrubber.scrub(text);
    if (scrubbed != text) onChanged?.call();
    return scrubbed;
  }

  /// Scrubs a map's string leaves (and its keys when [scrubKeys] is set,
  /// #337): the application-defined keys of `CustomMessage.data` are scrubbed,
  /// while `ToolCallBlock.arguments` keys are tool parameter names and pass
  /// through. Returns [map] itself when nothing changed, so a caller keeps its
  /// original runtime types.
  static Map<String, dynamic> _scrubMap(
    SecretScrubber scrubber,
    Map<String, dynamic> map, {
    void Function()? onChanged,
    bool scrubKeys = false,
  }) {
    var changed = false;
    void markChanged() {
      changed = true;
      onChanged?.call();
    }

    final scrubbed = <String, dynamic>{};
    for (final entry in map.entries) {
      final key = scrubKeys
          ? _scrubText(scrubber, entry.key, onChanged: markChanged)
          : entry.key;
      scrubbed[key] = _scrubValue(
        scrubber,
        entry.value,
        onChanged: markChanged,
        scrubKeys: scrubKeys,
      );
    }
    return changed ? scrubbed : map;
  }

  /// Recursively scrubs the string leaves of [value] (maps and lists
  /// included); non-string scalars pass through untouched (#337).
  ///
  /// A map or list is rebuilt only when one of its leaves actually changed:
  /// returning the original instance otherwise keeps the caller's runtime
  /// types (`Map<String, int>`, `List<String>`, …) intact, so a downstream
  /// cast never throws `_TypeError` on an untouched payload.
  static Object? _scrubValue(
    SecretScrubber scrubber,
    Object? value, {
    void Function()? onChanged,
    bool scrubKeys = false,
  }) {
    var changed = false;
    void markChanged() {
      changed = true;
      onChanged?.call();
    }

    switch (value) {
      case String text:
        return _scrubText(scrubber, text, onChanged: onChanged);
      case Map<Object?, Object?> map:
        final scrubbed = <String, dynamic>{};
        for (final entry in map.entries) {
          final rawKey = '${entry.key}';
          final key = scrubKeys
              ? _scrubText(scrubber, rawKey, onChanged: markChanged)
              : rawKey;
          scrubbed[key] = _scrubValue(
            scrubber,
            entry.value,
            onChanged: markChanged,
            scrubKeys: scrubKeys,
          );
        }
        return changed ? scrubbed : value;
      case List<Object?> list:
        final scrubbed = <Object?>[
          for (final item in list)
            _scrubValue(
              scrubber,
              item,
              onChanged: markChanged,
              scrubKeys: scrubKeys,
            ),
        ];
        return changed ? scrubbed : value;
      default:
        return value;
    }
  }

  static bool _sameContent(List<ContentBlock> a, List<ContentBlock> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x is TextBlock && y is TextBlock) {
        if (x.text != y.text) return false;
      } else if (x is! ImageBlock || y is! ImageBlock) {
        return false;
      }
    }
    return true;
  }

  static int _byteSize(List<ContentBlock> blocks) => blocks.fold<int>(
    0,
    (sum, b) => switch (b) {
      TextBlock(:final text) => sum + utf8.encode(text).length,
      ImageBlock(:final base64Data) => sum + base64Data.length,
    },
  );

  /// The raw bytes a host persists for an oversized result. Mirrors
  /// [_byteSize]'s block handling: text is its UTF-8 encoding, an image is its
  /// decoded base64 — never the `TextBlock(...)` debug representation, so a
  /// resolved artifact round-trips to the original content.
  static List<int> _bytes(List<ContentBlock> blocks) => blocks
      .expand<int>(
        (b) => switch (b) {
          TextBlock(:final text) => utf8.encode(text),
          ImageBlock(:final base64Data) => _decodeBase64(base64Data),
        },
      )
      .toList();

  /// Decodes base64 image data, keeping the raw text bytes when the payload
  /// is malformed: a bad image must never crash the after-tool hook (#337).
  static List<int> _decodeBase64(String data) {
    try {
      return base64.decode(data);
    } on FormatException {
      return utf8.encode(data);
    }
  }
}
