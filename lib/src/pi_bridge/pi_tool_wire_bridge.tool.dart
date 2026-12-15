// The tool contract of the zero-trust tool wire: one LLM tool call's
// validated shape and its decode/execute boundary.
part of 'pi_tool_wire_bridge.dart';

/// One validated tool call, as the bridge saw it.
final class PiToolWireDetails {
  /// Creates the result details.
  const PiToolWireDetails({
    required this.toolName,
    required this.toolCallId,
    required this.isError,
    this.approved,
    this.record,
  });

  /// The tool the model called.
  final String toolName;

  /// The pi tool-call id this result answers.
  final String toolCallId;

  /// Whether the call ended in an error (validation, policy, or execution).
  final bool isError;

  /// The approval outcome for an ask-user call; `null` when no gate was shown.
  final bool? approved;

  /// The execution record written for the call, when one was written.
  final ToolExecutionRecord? record;
}

/// The bridge-validated argument map of one tool call.
///
/// The map is unmodifiable and holds only the fields the tool's schema
/// declares (undeclared keys are rejected before decode). It exists for the
/// neutral-tool seam, whose contract takes a map; a use-case executor never
/// receives it.
final class ToolCallArguments {
  ToolCallArguments._(Map<String, Object?> values)
    : values = Map.unmodifiable(values);

  /// The validated arguments, read-only.
  final Map<String, Object?> values;
}

/// One tool the bridge can run.
final class PiWireTool {
  /// Creates a tool from its decode boundary and executor.
  const PiWireTool({
    required this.name,
    required this.description,
    required this.parameters,
    required this.decode,
    required this.execute,
    this.approval = const ToolApprovalAuto(),
    this.riskTier = RiskTier.low,
  });

  /// A copy of this tool carrying [approval] as its approval policy.
  ///
  /// Lives beside the constructor so a field added to [PiWireTool] is either
  /// copied here too or noticed by the analyzer.
  PiWireTool withApproval(ToolApprovalPolicy approval) => PiWireTool(
    name: name,
    description: description,
    parameters: parameters,
    decode: decode,
    execute: execute,
    approval: approval,
    riskTier: riskTier,
  );

  /// Mounts a Zuraffa [ZfaUseCase]-shaped tool behind its generated intent.
  ///
  /// [execute] receives the DECODED intent and the child context; the raw
  /// LLM argument map never reaches a use-case executor.
  static PiWireTool useCase<T extends ZorphyIntentBase>({
    required String name,
    required String description,
    required Map<String, Object?> parameters,
    required ZorphyIntentDescriptor<T> intent,
    required Future<Result<Object?, AppFailure>> Function(
      T intent,
      ZfaContext ctx,
    )
    execute,
    ToolApprovalPolicy approval = const ToolApprovalAuto(),
    RiskTier riskTier = RiskTier.low,
  }) {
    return PiWireTool(
      name: name,
      description: description,
      parameters: parameters,
      decode: intent.fromWire,
      execute: (decoded, _, ctx) => execute(decoded as T, ctx),
      approval: approval,
      riskTier: riskTier,
    );
  }

  /// Mounts a neutral tool that validates and executes itself.
  ///
  /// This is the browser-tool-pack seam: a `ZuraffaMountableTool` exposes
  /// `name`, `description`, `inputSchema`, `intent` and
  /// `invoke(arguments, ctx)`, so a host mounts it with
  /// `PiWireTool.mountable(name: t.name, ..., intent: t.intent, invoke: t.invoke)`
  /// while this wrapper stays free of any browser import (FR-012). [invoke]
  /// receives an unmodifiable copy of the argument map AFTER the bridge's
  /// `fromWire` check and its undeclared-key rejection, so it never sees an
  /// extra LLM-supplied field.
  static PiWireTool mountable<T extends ZorphyIntentBase>({
    required String name,
    required String description,
    required Map<String, Object?> parameters,
    required ZorphyIntentDescriptor<T> intent,
    required Future<Result<Object?, AppFailure>> Function(
      Map<String, Object?> raw,
      ZfaContext ctx,
    )
    invoke,
    ToolApprovalPolicy approval = const ToolApprovalAuto(),
    RiskTier riskTier = RiskTier.low,
  }) {
    return PiWireTool(
      name: name,
      description: description,
      parameters: parameters,
      decode: intent.fromWire,
      execute: (decoded, arguments, ctx) => invoke(arguments.values, ctx),
      approval: approval,
      riskTier: riskTier,
    );
  }

  /// The name the LLM calls.
  final String name;

  /// The one-line description advertised to the LLM.
  final String description;

  /// The JSON Schema of the tool's arguments.
  final Map<String, Object?> parameters;

  /// The trust boundary: raw LLM JSON in, typed intent or violations out.
  final ZorphyBoundaryResult<ZorphyIntentBase> Function(
    Map<String, Object?> raw,
  )
  decode;

  /// Runs the decoded intent under the child context.
  ///
  /// `arguments` is the bridge-validated argument wrapper (undeclared keys
  /// were rejected before decode); it exists only for the neutral-tool seam,
  /// which takes a map by contract. A use-case executor receives the decoded
  /// intent alone.
  final Future<Result<Object?, AppFailure>> Function(
    ZorphyIntentBase decoded,
    ToolCallArguments arguments,
    ZfaContext ctx,
  )
  execute;

  /// The approval gate applied to this tool ([ToolApprovalPolicy]).
  final ToolApprovalPolicy approval;

  /// The governance risk tier of this tool.
  final RiskTier riskTier;
}
