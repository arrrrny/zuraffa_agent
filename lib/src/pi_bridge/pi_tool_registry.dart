/// The host-contributed tool catalog `AgentRuntimeConfig.toolNames` resolves
/// against (issue #312).
///
/// pi owns the tool loop, but it has no catalog of *this* package's tools: a
/// host mounts [PiWireTool]s on a [PiToolRegistry], names the ones a runtime
/// should carry in `AgentRuntimeConfig.toolNames`, and
/// `DefaultPiRuntimeAdapter` installs exactly those into pi's
/// `Conversation`. A name with no tool is an open-time
/// [UnknownPiToolException], never a silently tool-less agent.
library;

import 'pi_tool_wire_bridge.dart';

/// A `toolNames` entry that [PiToolRegistry] cannot resolve.
///
/// Failing loudly is the contract (issue #312): a configured tool that
/// silently disappears produces an agent that cannot do what it was
/// configured for, with no diagnostic.
final class UnknownPiToolException implements Exception {
  /// Creates the error for [unknown] names against the [known] catalog.
  const UnknownPiToolException({required this.unknown, required this.known});

  /// The names that did not resolve, in configuration order, without
  /// duplicates.
  final List<String> unknown;

  /// Every name the registry could resolve, sorted.
  final List<String> known;

  @override
  String toString() =>
      'UnknownPiToolException: unknown tool name(s): '
      '${unknown.join(', ')}; known tools: '
      '${known.isEmpty ? '(none)' : known.join(', ')}';
}

/// The tool catalog one runtime resolves its configured tool names against.
///
/// It is a plain name -> [PiWireTool] index: the tools themselves keep their
/// decode/approve/execute behavior on [PiToolWireBridge], and this registry
/// only decides which of them a runtime installs.
final class PiToolRegistry {
  /// Creates a registry over [tools], keyed by [PiWireTool.name].
  ///
  /// A duplicate name is rejected: two tools answering to one name would make
  /// resolution depend on list order.
  PiToolRegistry([Iterable<PiWireTool> tools = const []])
    : _byName = _index(tools);

  /// The empty registry: every configured name is unknown.
  static final PiToolRegistry empty = PiToolRegistry();

  static Map<String, PiWireTool> _index(Iterable<PiWireTool> tools) {
    final byName = <String, PiWireTool>{};
    for (final tool in tools) {
      if (byName.containsKey(tool.name)) {
        throw ArgumentError.value(
          tool.name,
          'tools',
          'duplicate tool name; one registry entry per name',
        );
      }
      byName[tool.name] = tool;
    }
    return Map.unmodifiable(byName);
  }

  final Map<String, PiWireTool> _byName;

  /// Every resolvable tool name, sorted.
  List<String> get names => _byName.keys.toList()..sort();

  /// Whether [name] resolves to a tool.
  bool contains(String name) => _byName.containsKey(name);

  /// Resolves [toolNames] to their tools, in configuration order.
  ///
  /// A name listed twice yields its tool once. When any name is unknown the
  /// whole resolution fails with [UnknownPiToolException] naming every
  /// unknown name and the known catalog.
  List<PiWireTool> resolve(Iterable<String> toolNames) {
    final resolved = <PiWireTool>[];
    final seen = <String>{};
    final unknown = <String>[];
    for (final name in toolNames) {
      final tool = _byName[name];
      if (tool == null) {
        if (!unknown.contains(name)) unknown.add(name);
        continue;
      }
      if (seen.add(name)) resolved.add(tool);
    }
    if (unknown.isNotEmpty) {
      throw UnknownPiToolException(unknown: unknown, known: names);
    }
    return resolved;
  }
}
