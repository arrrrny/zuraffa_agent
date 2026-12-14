// Contract tests for the dynamic agent workspace document.
//
// The root package is pure Dart while `zuraffa_ui` is Flutter-only, so this
// Flutter host is where the committed `agent_workspace_screen.json` is driven
// through the real v8 boundary parser, the contract-id testing surface and the
// renderer. The entity below mirrors only the fields the document binds to;
// the root package cannot be imported here because `zuraffa_ui` pins
// `zorphy_annotation` 3.3.5 while the root package tracks the 3.8 line.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_ui/src/binding/zfa_item_scope.dart';
import 'package:zuraffa_ui/testing.dart';
import 'package:zuraffa_ui/zfa.dart';

import 'package:zuraffa_agent_workspace/agent_workspace_test_support.dart';

// The root package cannot be a package: dependency here: it tracks the
// zorphy 3.8 line while zuraffa_ui pins zorphy_annotation 3.3.5, so the two
// cannot resolve together. This relative import is the only bridge to the
// generated registry; the document path itself is resolved from the cwd
// (see _checkoutRoot), not from this import.
// ignore: avoid_relative_lib_imports
import '../../../lib/src/presentation/dynamic_ui/agent_workspace_ui_codec_registry.dart';

/// The zuraffa_agent checkout root, found by walking up from the cwd.
///
/// `flutter test` may be launched from this package or from the repo root,
/// so the document path must not bake in one of them: the first ancestor
/// whose `pubspec.yaml` names `zuraffa_agent` is the root.
Directory _checkoutRoot() {
  var dir = Directory.current.absolute;
  while (true) {
    final pubspec = File('${dir.path}/pubspec.yaml');
    if (pubspec.existsSync() &&
        RegExp(
          r'^name:\s*zuraffa_agent\s*$',
          multiLine: true,
        ).hasMatch(pubspec.readAsStringSync())) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError(
        'zuraffa_agent checkout root not found from ${Directory.current.path}',
      );
    }
    dir = parent;
  }
}

String get _screenPath =>
    '${_checkoutRoot().path}/lib/src/presentation/dynamic_ui/agent_workspace_screen.json';

Map<String, Object?> _readScreen() =>
    jsonDecode(File(_screenPath).readAsStringSync()) as Map<String, Object?>;

UiScreenDocument _parse(Map<String, Object?> wire) {
  final result = const UiScreenBoundaryParser().parse(wire);
  return switch (result) {
    BoundaryOk<UiScreenDocument>(:final value) => value,
    BoundaryErr<UiScreenDocument>(:final violations) => throw StateError(
      'workspace document rejected: '
      '${violations.map((v) => '${v.path} (${v.code})').join(', ')}',
    ),
  };
}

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

/// A decoded workspace command: the wire `kind` plus its interpolated payload.
final class AgentIntent implements ZorphyIntentBase {
  const AgentIntent({
    required this.kind,
    this.payload = const <String, Object?>{},
  });

  final String kind;
  final Map<String, Object?> payload;

  String intentDigest() {
    final keys = payload.keys.toList()..sort();
    return '$kind|${keys.map((key) => '$key=${payload[key]}').join('&')}';
  }

  @override
  String toString() => 'AgentIntent($kind, $payload)';
}

ZorphyBoundaryResult<ZorphyIntentBase> _decodeIntent(
  Map<String, Object?> payload,
) {
  final kind = payload['kind'];
  if (kind is! String || kind.isEmpty) {
    return BoundaryErr<ZorphyIntentBase>(
      targetType: 'AgentIntent',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected: 'non-empty String',
          actual: '$kind',
        ),
      ],
    );
  }
  return BoundaryOk<ZorphyIntentBase>(
    AgentIntent(
      kind: kind,
      payload: Map<String, Object?>.unmodifiable(payload),
    ),
  );
}

/// Records every intent the renderer dispatches.
final class _RecordingController
    extends ZfaController<Object, ZorphyIntentBase, Object> {
  _RecordingController() : _state = ZfaSignal<Object>(Object(), Object());

  final List<AgentIntent> dispatched = <AgentIntent>[];
  final ZfaSignal<Object> _state;

  @override
  ZfaSignal<Object> get state => _state;

  @override
  Future<Result<Object?, AppFailure>> dispatch(
    ZorphyIntentBase intent,
    ZfaContext ctx,
  ) async {
    if (intent is AgentIntent) dispatched.add(intent);
    return Result<Object?, AppFailure>.ok(null);
  }

  @override
  void dispose() {}
}

/// One rendered workspace: its store, bindings, controller and dispatcher.
final class _Harness {
  _Harness() {
    _owner = Object();
    store = ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        AgentSessionDocument.descriptor,
      ]),
    );
    store.upsert(
      AgentSessionDocument.descriptor,
      AgentSessionDocument.fromTrusted(id: '{id}', totalCostUsd: 1.25),
    );
    domainState = ZfaDomainState();
    streaming = ZfaSignal<String>(_owner, '');
    domainState.register('/runPhase/streamingText', streaming);
    resolver = ZfaBindingResolver(
      owner: _owner,
      store: store,
      domainState: domainState,
    )..registerType(AgentSessionDocument.descriptor);

    promptState = ZfaSignal<Map<String, Object?>>(_owner, <String, Object?>{
      'promptDraft': '',
    });
    uiState = ZfaUiStateBinder();
    uiState.register<Map<String, Object?>, String>(
      pointer: 'ui:/promptDraft',
      state: promptState,
      lens: ZorphyLens<Map<String, Object?>, String>(
        path: '/promptDraft',
        get: (root) => (root['promptDraft'] as String?) ?? '',
        set: (root, value) => <String, Object?>{...root, 'promptDraft': value},
      ),
      coercion: const ZfaStringCoercion(),
    );

    controller = _RecordingController();
    actions = UiActionDispatcher(
      codecs: ZfaIntentCodecRegistry()
        ..register('agent.prompt', _decodeIntent)
        ..register('agent.tool.approve', _decodeIntent)
        ..register('agent.tool.reject', _decodeIntent),
      controller: controller,
    );
  }

  late final Object _owner;
  late final ZfaStore store;
  late final ZfaDomainState domainState;
  late final ZfaSignal<String> streaming;
  late final ZfaBindingResolver resolver;
  late final ZfaSignal<Map<String, Object?>> promptState;
  late final ZfaUiStateBinder uiState;
  late final _RecordingController controller;
  late final UiActionDispatcher actions;

  List<AgentIntent> get dispatched => controller.dispatched;

  Future<void> pump(
    WidgetTester tester, {
    Map<String, Object?> item = const <String, Object?>{},
  }) async {
    tester.view.physicalSize = const Size(480, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: ShadTheme(
            data: ShadThemeData(),
            child: Overlay(
              initialEntries: <OverlayEntry>[
                OverlayEntry(
                  builder: (context) => ZfaItemScope(
                    item: item,
                    child: UiScreenRenderer.fromDocument(
                      screen,
                      controller: controller,
                      store: store,
                      resolver: resolver,
                      uiState: uiState,
                      actions: actions,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }
}

late final Map<String, Object?> wire;
late final UiScreenDocument screen;

void main() {
  setUpAll(() {
    wire = _readScreen();
    screen = _parse(wire);
  });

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
        expect(
          AgentSessionDocument.descriptor.fieldByPath(pointer),
          isNotNull,
          reason: 'store binding "$binding" does not resolve on the mirror',
        );
      }
    });
  });

  group('agent workspace rendering', () {
    testWidgets('every registered contract id renders', (tester) async {
      final harness = _Harness();
      await harness.pump(tester);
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
      final harness = _Harness();
      await harness.pump(tester);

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
        'domain:/runPhase/streamingText',
      );
    });

    testWidgets('the approval buttons dispatch approve and reject', (
      tester,
    ) async {
      final harness = _Harness();
      await harness.pump(
        tester,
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
      final harness = _Harness();
      await harness.pump(tester);

      await tester.enterContractText('agent.prompt.input', 'ship it');
      await tester.tapContract('agent.prompt.send_btn');
      await tester.pumpAndSettle();

      expect(harness.dispatched, hasLength(1));
      expect(harness.dispatched.single.kind, 'agent.prompt');
      expect(harness.dispatched.single.payload['prompt'], 'ship it');
    });
  });
}
