// Contract tests for the dynamic agent workspace document.
//
// The root package is pure Dart while `zuraffa_ui` is Flutter-only, so this
// Flutter host is where the committed `agent_workspace_screen.json` is driven
// through the real v8 boundary parser, the contract-id testing surface and the
// renderer. The entity below mirrors only the fields the document binds to;
// the mirror stays local because the root package is pure Dart while
// `zuraffa_ui` is Flutter-only.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contract_id_test_surface.dart';

import 'package:zuraffa_ui/zfa.dart';

import 'package:zuraffa_agent_workspace/agent_workspace_test_support.dart';

// The root package is pure Dart while this host exists for the Flutter-only
// `zuraffa_ui` surface, so the mirror stays local. This relative import is the
// only bridge to the generated registry; the document path itself is resolved
// from the cwd (see checkoutRoot in the harness), not from this import.
// ignore: avoid_relative_lib_imports
import '../../../lib/src/presentation/dynamic_ui/agent_workspace_ui_codec_registry.dart';
import 'agent_workspace_test_harness.dart';

/// Every node of [node]'s subtree, slots included.
Iterable<UiNode> _walk(UiNode node) sync* {
  yield node;
  if (node is LayoutUiNode) {
    for (final child in node.children) {
      yield* _walk(child);
    }
    final slots = <UiNode?>[
      switch (node) {
        ZfaResponsiveScaffoldNode() => node.appBar,
        _ => null,
      },
      switch (node) {
        ZfaResponsiveScaffoldNode() => node.body,
        _ => null,
      },
      switch (node) {
        ZfaResponsiveScaffoldNode() => node.bottomBar,
        _ => null,
      },
      switch (node) {
        ZfaResponsiveScaffoldNode() => node.drawer,
        _ => null,
      },
      switch (node) {
        ZfaResponsiveScaffoldNode() => node.rail,
        _ => null,
      },
    ];
    for (final slot in slots) {
      if (slot != null && !node.children.contains(slot)) yield* _walk(slot);
    }
  }
}

void main() {
  setUpAll(loadScreen);

  group('agent workspace boundary', () {
    test('the committed document is a valid v8 UiScreenDocument', () {
      expect(screen.screenId, AgentWorkspaceUiCodecRegistry.screenId);
      expect(screen.schemaVersion, AgentWorkspaceUiCodecRegistry.schemaVersion);
      expect(screen.root.contractId, 'agent.workspace.root');
    });

    test('the codec registry is exactly the document contract ids', () {
      final wireNodes = <String, String>{};
      void walkWire(Object? node) {
        if (node is Map) {
          final contractId = node['contractId'];
          final nodeType = node['nodeType'];
          if (contractId is String && nodeType is String) {
            wireNodes[contractId] = nodeType;
          }
          for (final value in node.values) {
            walkWire(value);
          }
        } else if (node is List) {
          for (final value in node) {
            walkWire(value);
          }
        }
      }

      walkWire(wire['root']);
      expect(wireNodes, AgentWorkspaceUiCodecRegistry.codecs);

      final parsedIds = _walk(screen.root).map((node) => node.contractId);
      expect(
        parsedIds.toSet(),
        AgentWorkspaceUiCodecRegistry.codecs.keys.toSet(),
      );
      expect(parsedIds, hasLength(parsedIds.toSet().length));
    });

    test('every store pointer resolves through the mirrored entity', () {
      // `AgentSessionDocument` here mirrors only the fields the document
      // binds to; the real entity lives at
      // lib/src/domain/entities/agent_session_document/agent_session_document.dart.
      // Resolving each pointer through this descriptor is what ties the
      // mirror to what the document addresses, so a renamed field or
      // pointer cannot drift silently.
      final bindings = <String>[];
      void walk(Object? node) {
        if (node is Map) {
          final bind = node['bind'];
          if (bind is String && bind.startsWith('store:')) bindings.add(bind);
          for (final value in node.values) {
            walk(value);
          }
        } else if (node is List) {
          for (final value in node) {
            walk(value);
          }
        }
      }

      walk(wire['root']);
      expect(bindings, isNotEmpty);
      final pointerPattern = RegExp(r'^([A-Za-z0-9_]+)/\{[^}]+\}(/.*)$');
      for (final binding in bindings) {
        final match = pointerPattern.firstMatch(
          binding.substring('store:'.length),
        );
        expect(match, isNotNull, reason: 'unparsable store binding: $binding');
        expect(match!.group(1), 'AgentSessionDocument');
        final pointer = match.group(2)!;
        // The generated switch-table, not the flat `fieldByPath`: the
        // document addresses nested pointers (`/runPhase/streamingText`),
        // and this is the resolver the harness registers for the renderer.
        expect(
          AgentSessionDocument.resolvePath(pointer),
          isNotNull,
          reason: 'store binding "$binding" does not resolve on the mirror',
        );
      }
    });
  });

  group('agent workspace rendering', () {
    // The contract suite keeps its original fixed viewport: 480x4000 at 1x,
    // with the default (zero-size) MediaQuery.
    Future<void> pump(
      WidgetTester tester,
      WorkspaceHarness harness, {
      Map<String, Object?> item = const <String, Object?>{},
    }) => harness.pump(
      tester,
      logicalSize: const Size(480, 4000),
      mediaQuery: const MediaQueryData(),
      item: item,
    );

    testWidgets('every registered contract id renders', (tester) async {
      final harness = WorkspaceHarness();
      await pump(tester, harness);
      for (final contractId in AgentWorkspaceUiCodecRegistry.codecs.keys) {
        expect(
          find.byContractId(contractId),
          findsOneWidget,
          reason: 'contract id "$contractId" is not rendered',
        );
      }
    });

    testWidgets('one streaming token rebuilds exactly one bound leaf', (
      tester,
    ) async {
      final harness = WorkspaceHarness();
      await pump(tester, harness);

      final rebuilt = <Element>[];
      debugOnRebuildDirtyWidget = (element, builtOnce) => rebuilt.add(element);
      addTearDown(() => debugOnRebuildDirtyWidget = null);

      harness.streaming.value = 'first token';
      await tester.pump();
      debugOnRebuildDirtyWidget = null;

      final screenElement = tester.element(find.byType(UiScreenRenderer));
      bool withinScreen(Element element) {
        if (element == screenElement) return true;
        var inside = false;
        element.visitAncestorElements((ancestor) {
          if (ancestor == screenElement) {
            inside = true;
            return false;
          }
          return true;
        });
        return inside;
      }

      final bound = rebuilt
          .where(withinScreen)
          .where((element) => element.widget is ZfaBoundBuilder)
          .toList();
      expect(bound, hasLength(1), reason: 'rebuilt ${rebuilt.length} elements');
      expect(
        (bound.single.widget as ZfaBoundBuilder).binding,
        'store:AgentSessionDocument/{id}/runPhase/streamingText',
      );
    });

    testWidgets('the approval buttons dispatch approve and reject', (
      tester,
    ) async {
      final harness = WorkspaceHarness();
      await pump(
        tester,
        harness,
        item: const <String, Object?>{'toolCallId': 'tc-9', 'toolName': 'bash'},
      );

      await tester.tapContract('agent.tool.approve_btn');
      await tester.pumpAndSettle();
      expect(harness.dispatched, hasLength(1));
      expect(harness.dispatched.single.kind, 'agent.tool.approve');
      expect(harness.dispatched.single.payload['toolCallId'], 'tc-9');

      await tester.tapContract('agent.tool.reject_btn');
      await tester.pumpAndSettle();
      expect(harness.dispatched, hasLength(2));
      expect(harness.dispatched.last.kind, 'agent.tool.reject');
      expect(harness.dispatched.last.payload['toolCallId'], 'tc-9');
    });

    testWidgets('typing in the prompt drives the send intent', (tester) async {
      final harness = WorkspaceHarness();
      await pump(tester, harness);

      await tester.enterContractText('agent.prompt.input', 'ship it');
      await tester.tapContract('agent.prompt.send_btn');
      await tester.pumpAndSettle();

      expect(harness.dispatched, hasLength(1));
      expect(harness.dispatched.single.kind, 'agent.prompt');
      expect(harness.dispatched.single.payload['prompt'], 'ship it');
    });
  });
}
