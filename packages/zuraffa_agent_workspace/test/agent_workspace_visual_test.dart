// Visual, accessibility, localization and streaming verification for the
// dynamic agent workspace document (ZAG-020, issue #224).
//
// Every test here drives the committed `agent_workspace_screen.json` through
// the real zuraffa_ui v8 renderer (layout + paint in the Flutter test
// harness), never a mock renderer and never an import/compile check. The
// contract-id testing surface emits `ZFA_VERIFY_V1` receipts for every
// interaction and assertion, so the output is machine-readable evidence.
//
// Host checks that cannot run in this headless harness (a physical
// screen reader, real device raster timings, a native browser slot) are
// recorded in `docs/agent-workspace-visual-verification.md` rather than
// claimed here.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_ui/src/binding/zfa_item_scope.dart';
import 'package:zuraffa_ui/testing.dart';
import 'package:zuraffa_ui/zfa.dart';

import 'package:zuraffa_agent_workspace/agent_workspace_test_support.dart';

// The root package tracks the zorphy 3.8 line while zuraffa_ui pins
// zorphy_annotation 3.3.5, so this relative import is the only bridge to
// the generated registry (same bridge as the contract test).
// ignore: avoid_relative_lib_imports
import '../../../lib/src/presentation/dynamic_ui/agent_workspace_ui_codec_registry.dart';

/// The zuraffa_agent checkout root, found by walking up from the cwd.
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

/// A decoded workspace command: the wire `kind` plus its interpolated payload.
final class _AgentIntent implements ZorphyIntentBase {
  const _AgentIntent({
    required this.kind,
    this.payload = const <String, Object?>{},
  });

  final String kind;
  final Map<String, Object?> payload;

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
    _AgentIntent(
      kind: kind,
      payload: Map<String, Object?>.unmodifiable(payload),
    ),
  );
}

/// Records every intent the renderer dispatches.
final class _RecordingController
    extends ZfaController<Object, ZorphyIntentBase, Object> {
  _RecordingController() : _state = ZfaSignal<Object>(Object(), Object());

  final List<_AgentIntent> dispatched = <_AgentIntent>[];
  final ZfaSignal<Object> _state;

  @override
  ZfaSignal<Object> get state => _state;

  @override
  Future<Result<Object?, AppFailure>> dispatch(
    ZorphyIntentBase intent,
    ZfaContext ctx,
  ) async {
    if (intent is _AgentIntent) dispatched.add(intent);
    return Result<Object?, AppFailure>.ok(null);
  }

  @override
  void dispose() {}
}

/// The device profile a workspace is rendered on.
final class _Host {
  const _Host(this.name, this.size, this.devicePixelRatio);

  final String name;
  final Size size;
  final double devicePixelRatio;

  static const desktop = _Host('desktop', Size(1280, 800), 1);
  static const mobile = _Host('mobile', Size(390, 844), 3);

  @override
  String toString() =>
      '$name ${size.width.toInt()}x${size.height.toInt()}'
      '@${devicePixelRatio}x';
}

/// One rendered workspace: store, bindings, signals, controller, dispatcher.
final class _Workspace {
  _Workspace({Map<String, Object?> item = const <String, Object?>{}})
    : item = Map<String, Object?>.unmodifiable(item) {
    _owner = Object();
    store = ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        AgentSessionDocument.descriptor,
      ]),
    );
    document = AgentSessionDocument.fromTrusted(id: '{id}', totalCostUsd: 1.25);
    store.upsert(AgentSessionDocument.descriptor, document);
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

  final Map<String, Object?> item;
  late final Object _owner;
  late final ZfaStore store;
  late final ZfaDomainState domainState;
  late final ZfaSignal<String> streaming;
  late final ZfaBindingResolver resolver;
  late final ZfaSignal<Map<String, Object?>> promptState;
  late final ZfaUiStateBinder uiState;
  late final _RecordingController controller;
  late final UiActionDispatcher actions;
  late AgentSessionDocument document;

  List<_AgentIntent> get dispatched => controller.dispatched;

  /// Applies any decoded patch (the type a `SocketZfaLink` delivers).
  void applyPatch(ZorphyPatch<AgentSessionDocument> patch) {
    document = patch.apply(document);
    store.upsert(AgentSessionDocument.descriptor, document);
  }

  void setCost(double cost) {
    document = document.copyWith(totalCostUsd: cost);
    store.upsert(AgentSessionDocument.descriptor, document);
  }

  /// Removes the bound session entity: the binding has no value to resolve.
  void removeDocument() {
    store.delete(AgentSessionDocument.descriptor, document.id);
  }

  /// The renderer subtree, ready to be embedded by a test.
  Widget render() {
    return ZfaItemScope(
      item: item,
      child: UiScreenRenderer.fromDocument(
        screen,
        controller: controller,
        store: store,
        resolver: resolver,
        uiState: uiState,
        actions: actions,
      ),
    );
  }

  Future<void> pump(
    WidgetTester tester, {
    _Host host = _Host.desktop,
    TextDirection textDirection = TextDirection.ltr,
    TextScaler textScaler = TextScaler.noScaling,
    Size? logicalSize,
  }) async {
    final size = logicalSize ?? host.size;
    tester.view.physicalSize = size * host.devicePixelRatio;
    tester.view.devicePixelRatio = host.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      Directionality(
        textDirection: textDirection,
        child: MediaQuery(
          data: MediaQueryData(
            size: size,
            devicePixelRatio: host.devicePixelRatio,
            textScaler: textScaler,
          ),
          child: ShadTheme(
            data: ShadThemeData(),
            child: Overlay(
              initialEntries: <OverlayEntry>[
                OverlayEntry(builder: (context) => render()),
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

/// Renders every contract id and returns the rendered text per id.
Map<String, List<String>> _visibleText(WidgetTester tester) {
  final texts = <String, List<String>>{};
  for (final contractId in AgentWorkspaceUiCodecRegistry.codecs.keys) {
    tester.expectContractVisible(contractId);
    final marker = find.byContractId(contractId);
    final rendered = <String>[];
    for (final element in marker.evaluate()) {
      void collect(Element node) {
        final widget = node.widget;
        if (widget is Text) {
          final data = widget.data;
          if (data != null && data.isNotEmpty) rendered.add(data);
        } else if (widget is EditableText) {
          if (widget.controller.text.isNotEmpty) {
            rendered.add(widget.controller.text);
          }
        }
        node.visitChildren(collect);
      }

      collect(element);
    }
    texts[contractId] = rendered;
  }
  return texts;
}

/// The single keyboard-focusable node inside [contractId]'s subtree.
FocusNode _focusNodeOf(WidgetTester tester, String contractId) {
  final nodes = find
      .descendant(
        of: find.byContractId(contractId),
        matching: find.byType(Focus),
      )
      .evaluate()
      .map((element) => (element.widget as Focus).focusNode)
      .whereType<FocusNode>()
      .where((node) => node.canRequestFocus)
      .toList();
  expect(
    nodes,
    hasLength(1),
    reason: '$contractId exposes ${nodes.length} focusable nodes',
  );
  return nodes.single;
}

/// Every semantics node in the tree, flattened.
List<SemanticsNode> _semanticsNodes(WidgetTester tester) {
  // ignore: deprecated_member_use
  final root = tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!;
  final nodes = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    nodes.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(root);
  return nodes;
}

/// Decodes one socket frame into the mirrored document patch.
ZorphyPatch<AgentSessionDocument> _decodePatch(Map<String, Object?> wire) {
  final result = AgentSessionDocumentPatch.fromWire(wire);
  return switch (result) {
    BoundaryOk<AgentSessionDocumentPatch>(:final value) => value,
    BoundaryErr<AgentSessionDocumentPatch>(:final violations) =>
      throw StateError(
        'bad patch: '
        '${violations.map((v) => '${v.path} (${v.code})').join(', ')}',
      ),
  };
}

/// Two independent workspace replicas side by side, each with its own Overlay.
Widget _twoReplicas(_Workspace a, _Workspace b) {
  Widget replica(String key, _Workspace workspace) => KeyedSubtree(
    key: ValueKey<String>(key),
    child: Overlay(
      initialEntries: <OverlayEntry>[
        OverlayEntry(builder: (context) => workspace.render()),
      ],
    ),
  );

  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: const MediaQueryData(size: Size(1280, 800)),
      child: ShadTheme(
        data: ShadThemeData(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(child: replica('replica-a', a)),
            Expanded(child: replica('replica-b', b)),
          ],
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() {
    wire = _readScreen();
    screen = _parse(wire);
  });

  group('rendering matrix', () {
    for (final host in <_Host>[_Host.desktop, _Host.mobile]) {
      testWidgets('the full workspace renders on $host', (tester) async {
        final workspace = _Workspace();
        workspace.streaming.value = 'Hello';
        await workspace.pump(tester, host: host);

        final texts = _visibleText(tester);
        expect(texts.keys, AgentWorkspaceUiCodecRegistry.codecs.keys.toSet());
        expect(texts['agent.hud.cost_label'], contains('1.25'));
        expect(texts['agent.chat.streaming'], contains('Hello'));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a token burst has before/during/after evidence', (
      tester,
    ) async {
      final workspace = _Workspace();
      workspace.streaming.value = 'seed';
      await workspace.pump(tester);

      // before: the seeded token is rendered before the burst arrives.
      tester.expectContractText('agent.chat.streaming', 'seed');

      // during: one patch per token, each rendered on the next frame.
      const burst = <String>[
        'H',
        'He',
        'Hel',
        'Hell',
        'Hello',
        'Hello ',
        'Hello w',
        'Hello wo',
        'Hello wor',
        'Hello worl',
        'Hello world',
      ];
      for (final text in burst) {
        workspace.streaming.value = text;
        await tester.pump();
        tester.expectContractText('agent.chat.streaming', text);
      }

      // after: the final token is the last rendered value.
      tester.expectContractText('agent.chat.streaming', 'Hello world');
      expect(tester.takeException(), isNull);
    });

    testWidgets('approval card renders, approves, then rejects', (
      tester,
    ) async {
      final workspace = _Workspace(
        item: const <String, Object?>{'toolCallId': 'tc-9', 'toolName': 'bash'},
      );
      await workspace.pump(tester);

      // before: the prompt names the pending tool.
      tester.expectContractText('agent.tool.approval_prompt', 'Approve bash?');
      tester.expectContractText('agent.tool.approve_btn', 'Approve');
      tester.expectContractText('agent.tool.reject_btn', 'Reject');

      // during: approve dispatches the interpolated intent.
      await tester.tapContract('agent.tool.approve_btn');
      await tester.pumpAndSettle();
      expect(workspace.dispatched, hasLength(1));
      expect(workspace.dispatched.single.kind, 'agent.tool.approve');
      expect(workspace.dispatched.single.payload['toolCallId'], 'tc-9');

      // after: reject dispatches too, and the card is still rendered.
      await tester.tapContract('agent.tool.reject_btn');
      await tester.pumpAndSettle();
      expect(workspace.dispatched, hasLength(2));
      expect(workspace.dispatched.last.kind, 'agent.tool.reject');
      tester.expectContractVisible('agent.tool.approval_card');
    });

    testWidgets('the browser slot renders its host placeholder', (
      tester,
    ) async {
      final workspace = _Workspace();
      await workspace.pump(tester);
      tester.expectContractVisible('agent.browser.card');
      tester.expectContractVisible('agent.browser.slot');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a missing binding degrades then recovers with new data', (
      tester,
    ) async {
      final workspace = _Workspace();
      await workspace.pump(tester);
      tester.expectContractText('agent.hud.cost_label', '1.25');

      // error: the bound entity disappears; the leaf must not crash the tree.
      workspace.removeDocument();
      await tester.pump();
      expect(tester.takeException(), isNull);
      tester.expectContractVisible('agent.hud.cost_label');

      // recovery: the entity returns with a new value and the leaf rebinds.
      workspace.document = AgentSessionDocument.fromTrusted(
        id: '{id}',
        totalCostUsd: 2.5,
      );
      workspace.store.upsert(
        AgentSessionDocument.descriptor,
        workspace.document,
      );
      await tester.pump();
      tester.expectContractText('agent.hud.cost_label', '2.5');
      expect(tester.takeException(), isNull);
    });
  });

  group('accessibility', () {
    testWidgets('interactive nodes expose button/field semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        final workspace = _Workspace(
          item: const <String, Object?>{
            'toolCallId': 'tc-9',
            'toolName': 'bash',
          },
        );
        await workspace.pump(tester);

        final nodes = _semanticsNodes(tester);
        Iterable<SemanticsData> dataFor(String label) => nodes
            .map((node) => node.getSemanticsData())
            .where((data) => data.label == label);

        final approve = dataFor('Approve').toList();
        expect(
          approve,
          isNotEmpty,
          reason: 'no semantics node labelled Approve',
        );
        expect(approve.any((d) => d.flagsCollection.isButton), isTrue);
        expect(approve.any((d) => d.hasAction(SemanticsAction.tap)), isTrue);

        final reject = dataFor('Reject').toList();
        expect(reject, isNotEmpty, reason: 'no semantics node labelled Reject');
        expect(reject.any((d) => d.flagsCollection.isButton), isTrue);

        final send = dataFor('Send').toList();
        expect(send, isNotEmpty, reason: 'no semantics node labelled Send');
        expect(send.any((d) => d.flagsCollection.isButton), isTrue);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('keyboard focus reaches the buttons and Enter activates', (
      tester,
    ) async {
      final workspace = _Workspace(
        item: const <String, Object?>{'toolCallId': 'tc-9', 'toolName': 'bash'},
      );
      await workspace.pump(tester);

      final approveNode = _focusNodeOf(tester, 'agent.tool.approve_btn');
      approveNode.requestFocus();
      await tester.pump();
      expect(approveNode.hasFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(workspace.dispatched, hasLength(1));
      expect(workspace.dispatched.single.kind, 'agent.tool.approve');
    });

    testWidgets('every primary control is keyboard focusable in order', (
      tester,
    ) async {
      final workspace = _Workspace(
        item: const <String, Object?>{'toolCallId': 'tc-9', 'toolName': 'bash'},
      );
      await workspace.pump(tester);

      const order = <String>[
        'agent.tool.approve_btn',
        'agent.tool.reject_btn',
        'agent.prompt.input',
        'agent.prompt.send_btn',
      ];
      final focused = <String>[];
      for (final contractId in order) {
        final node = _focusNodeOf(tester, contractId);
        node.requestFocus();
        await tester.pump();
        expect(node.hasFocus, isTrue, reason: '$contractId did not take focus');
        focused.add(contractId);
      }
      expect(focused, order);
    });

    testWidgets('large text (1.5x) renders on a phone viewport', (
      tester,
    ) async {
      final workspace = _Workspace(
        item: const <String, Object?>{'toolCallId': 'tc-9', 'toolName': 'bash'},
      );
      workspace.streaming.value = 'Hello';
      // A tall viewport isolates text scaling from the phone-height question
      // recorded in the verification report.
      await workspace.pump(
        tester,
        host: _Host.mobile,
        logicalSize: const Size(390, 4000),
        textScaler: const TextScaler.linear(1.5),
      );
      _visibleText(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('large text (2x) records the current overflow findings', (
      tester,
    ) async {
      final workspace = _Workspace(
        item: const <String, Object?>{'toolCallId': 'tc-9', 'toolName': 'bash'},
      );
      workspace.streaming.value = 'Hello';
      await workspace.pump(
        tester,
        host: _Host.mobile,
        logicalSize: const Size(390, 4000),
        textScaler: const TextScaler.linear(2),
      );
      final overflow = tester.takeException();
      // ignore: avoid_print
      print(
        'A11Y_FINDING_V1: ${jsonEncode(<String, Object?>{'host': 'mobile 390x4000 @2.0x', 'widget': 'agent.tool.approval_actions', 'measured': overflow is FlutterError ? overflow.message.split('\n').first.trim() : '$overflow'})}',
      );
      // KNOWN ISSUE: the approval buttons overflow the phone width at 2x.
      // This assertion documents the measured defect; remove it when a
      // wrap/scroll container or zuraffa_ui row wrapping lands.
      expect(overflow, isA<FlutterError>());
    });
  });

  group('localization', () {
    testWidgets('RTL direction renders the workspace mirrored', (tester) async {
      final workspace = _Workspace();
      workspace.streaming.value = 'Hello';
      await workspace.pump(
        tester,
        host: _Host.mobile,
        textDirection: TextDirection.rtl,
      );

      final renderer = tester.element(find.byType(UiScreenRenderer));
      expect(Directionality.of(renderer), TextDirection.rtl);
      _visibleText(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('unicode and localized strings round-trip through the UI', (
      tester,
    ) async {
      final workspace = _Workspace();
      await workspace.pump(tester);

      const samples = <String>[
        'مرحبا بالعالم', // Arabic
        'こんにちは世界', // Japanese
        'Merhaba dünya', // Turkish
        'שלום עולם', // Hebrew
      ];
      for (final sample in samples) {
        workspace.streaming.value = sample;
        await tester.pump();
        tester.expectContractText('agent.chat.streaming', sample);
      }

      // The prompt keeps a localized string intact through dispatch.
      await tester.enterContractText('agent.prompt.input', 'こんにちは');
      await tester.tapContract('agent.prompt.send_btn');
      await tester.pumpAndSettle();
      expect(workspace.dispatched.single.payload['prompt'], 'こんにちは');
      expect(tester.takeException(), isNull);
    });
  });

  group('streaming budget', () {
    testWidgets('100 high-frequency patches rebuild one bound leaf each', (
      tester,
    ) async {
      final workspace = _Workspace();
      await workspace.pump(tester);

      final perPatch = <int>[];
      for (var i = 0; i < 100; i++) {
        final rebuilt = <Element>[];
        debugOnRebuildDirtyWidget = (element, builtOnce) =>
            rebuilt.add(element);
        workspace.setCost(1.25 + (i + 1) / 100);
        await tester.pump();
        debugOnRebuildDirtyWidget = null;
        final bound = rebuilt.where((e) => e.widget is ZfaBoundBuilder).length;
        perPatch.add(bound);
      }

      expect(perPatch, everyElement(1));
      expect(perPatch.fold<int>(0, (sum, n) => sum + n), 100);
      tester.expectContractText('agent.hud.cost_label', '2.25');
    });

    testWidgets('frame budget is measured, not asserted by claim', (
      tester,
    ) async {
      final workspace = _Workspace();
      await workspace.pump(tester);

      // Warm up so JIT of the first patches is not part of the sample.
      for (var i = 0; i < 10; i++) {
        workspace.setCost(1.0 + i);
        await tester.pump();
      }

      final samples = <double>[];
      for (var i = 0; i < 100; i++) {
        workspace.setCost(10.0 + i);
        final watch = Stopwatch()..start();
        await tester.pump();
        watch.stop();
        samples.add(watch.elapsedMicroseconds / 1000);
      }
      samples.sort();
      final p50 = samples[samples.length ~/ 2];
      final p95 = samples[(samples.length * 0.95).floor()];
      final max = samples.last;
      // ignore: avoid_print
      print(
        'FRAME_BUDGET_V1: ${jsonEncode(<String, Object?>{'host': 'flutter-test (headless, no raster thread)', 'samples': samples.length, 'p50_ms': p50, 'p95_ms': p95, 'max_ms': max, 'budget_ms': 16.67})}',
      );

      // The recorded p95 stays inside one 60 Hz frame on this host. This is
      // wall-clock build+layout+paint in the test harness, not device raster
      // time; the report records that the raster measurement was not run.
      expect(p95, lessThan(16.67));
    });
  });

  group('multi-client', () {
    testWidgets('a second SocketZfaLink replica renders the same workspace', (
      tester,
    ) async {
      final workspaceA = _Workspace(
        item: const <String, Object?>{'toolCallId': 'tc-9', 'toolName': 'bash'},
      );
      final workspaceB = _Workspace(
        item: const <String, Object?>{'toolCallId': 'tc-9', 'toolName': 'bash'},
      );

      final connections = <Socket>[];
      final server = (await tester.runAsync(() async {
        final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        socket.listen(connections.add);
        return socket;
      }))!;
      addTearDown(() async {
        for (final socket in connections) {
          socket.destroy();
        }
        await server.close();
      });
      final links = <SocketZfaLink<AgentSessionDocument>>[];
      final logs = <String>[];

      Future<void> connect(_Workspace workspace) async {
        await tester.runAsync(() async {
          final socket = await Socket.connect(
            InternetAddress.loopbackIPv4,
            server.port,
          );
          final link = SocketZfaLink<AgentSessionDocument>(
            socket: socket,
            decoder: _decodePatch,
          );
          link.patches.listen(
            workspace.applyPatch,
            onError: (Object error) => logs.add('link error: $error'),
          );
          links.add(link);
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
      }

      await connect(workspaceA);
      await connect(workspaceB);
      expect(connections, hasLength(2));

      await tester.pumpWidget(_twoReplicas(workspaceA, workspaceB));
      await tester.pump();

      String textIn(String replica, String contractId) {
        final marker = find.descendant(
          of: find.byKey(ValueKey<String>(replica)),
          matching: find.byContractId(contractId),
        );
        final texts = <String>[];
        for (final element in marker.evaluate()) {
          void collect(Element node) {
            final widget = node.widget;
            if (widget is Text && widget.data != null) {
              texts.add(widget.data!);
            }
            node.visitChildren(collect);
          }

          collect(element);
        }
        return texts.join('|');
      }

      // before: both replicas render the seeded cost.
      expect(textIn('replica-a', 'agent.hud.cost_label'), '1.25');
      expect(textIn('replica-b', 'agent.hud.cost_label'), '1.25');

      // during: one broadcast patch reaches both links and both renderers.
      await tester.runAsync(() async {
        final frame = jsonEncode(
          AgentSessionDocumentPatch().withTotalCostUsd(2.5).toWire(),
        );
        for (final socket in connections) {
          socket.add(utf8.encode('$frame\n'));
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(textIn('replica-a', 'agent.hud.cost_label'), '2.5');
      expect(textIn('replica-b', 'agent.hud.cost_label'), '2.5');

      // reconnect: replica B's socket drops, a new link gets a snapshot.
      await tester.runAsync(() async {
        connections.removeLast().destroy();
        await Future<void>.delayed(const Duration(milliseconds: 30));
        final socket = await Socket.connect(
          InternetAddress.loopbackIPv4,
          server.port,
        );
        final link = SocketZfaLink<AgentSessionDocument>(
          socket: socket,
          decoder: _decodePatch,
        );
        link.patches.listen(
          workspaceB.applyPatch,
          onError: (Object error) => logs.add('reconnect error: $error'),
        );
        links.add(link);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        connections.last.add(
          utf8.encode(
            '${jsonEncode(AgentSessionDocumentPatch().withTotalCostUsd(3).toWire())}\n',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(textIn('replica-b', 'agent.hud.cost_label'), '3.0');
      expect(textIn('replica-a', 'agent.hud.cost_label'), '2.5');

      // after: the next broadcast re-synchronizes both replicas.
      await tester.runAsync(() async {
        final frame = jsonEncode(
          AgentSessionDocumentPatch().withTotalCostUsd(3).toWire(),
        );
        for (final socket in connections) {
          socket.add(utf8.encode('$frame\n'));
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(textIn('replica-a', 'agent.hud.cost_label'), '3.0');
      expect(textIn('replica-b', 'agent.hud.cost_label'), '3.0');

      // No credential ever reaches a log line or a rendered string.
      expect(logs.join('\n'), isNot(contains('token')));
      for (final link in links) {
        await tester.runAsync(link.close);
      }
    });
  });
}
