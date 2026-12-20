// Shared harness for the dynamic agent workspace test suites.
//
// `agent_workspace_contract_test.dart` and `agent_workspace_visual_test.dart`
// drive the committed `agent_workspace_screen.json` through the same store,
// binding resolver, intent codecs and recording controller. Keeping that
// stack in one place stops the two suites from drifting as the document
// evolves.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_ui/src/binding/zfa_item_scope.dart';
import 'package:zuraffa_ui/zfa.dart';

import 'package:zuraffa_agent_workspace/agent_workspace_test_support.dart';

/// The zuraffa_agent checkout root, found by walking up from the cwd.
///
/// `flutter test` may be launched from this package or from the repo root, so
/// the document path must not bake in one of them: the first ancestor whose
/// `pubspec.yaml` names `zuraffa_agent` is the root.
Directory checkoutRoot() {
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

String get screenPath =>
    '${checkoutRoot().path}/lib/src/presentation/dynamic_ui/agent_workspace_screen.json';

Map<String, Object?> readScreen() =>
    jsonDecode(File(screenPath).readAsStringSync()) as Map<String, Object?>;

UiScreenDocument parseScreen(Map<String, Object?> wire) {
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

ZorphyBoundaryResult<ZorphyIntentBase> decodeIntent(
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
final class RecordingController
    extends ZfaController<Object, ZorphyIntentBase, Object> {
  RecordingController() : _state = ZfaSignal<Object>(Object(), Object());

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

/// The device profile a workspace is rendered on.
final class HostProfile {
  const HostProfile(this.name, this.size, this.devicePixelRatio);

  final String name;
  final Size size;
  final double devicePixelRatio;

  static const desktop = HostProfile('desktop', Size(1280, 800), 1);
  static const mobile = HostProfile('mobile', Size(390, 844), 3);

  @override
  String toString() =>
      '$name ${size.width.toInt()}x${size.height.toInt()}'
      '@${devicePixelRatio}x';
}

/// Drives the chat leaf's streaming text through the bound store document.
///
/// The leaf binds `store:AgentSessionDocument/{id}/runPhase/streamingText`,
/// so one token is a document patch, not a separate domain signal. Keeping
/// the `.value =` shape lets the visual matrix stay written in tokens.
final class StreamingTextDriver {
  StreamingTextDriver(this._harness);

  final WorkspaceHarness _harness;
  String _value = '';

  String get value => _value;

  set value(String next) {
    _value = next;
    _harness.document = _harness.document.copyWith(
      runPhase: _harness.document.runPhase.copyWith(streamingText: next),
    );
    _harness.store.upsert(AgentSessionDocument.descriptor, _harness.document);
  }
}

/// One rendered workspace: store, bindings, signals, controller, dispatcher.
final class WorkspaceHarness {
  WorkspaceHarness({Map<String, Object?> item = const <String, Object?>{}})
    : _item = Map<String, Object?>.unmodifiable(item) {
    _owner = Object();
    store = ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        AgentSessionDocument.descriptor,
      ]),
    );
    document = AgentSessionDocument.fromTrusted(
      id: '{id}',
      totalCostUsd: 1.25,
      runPhase: AgentRunPhase.fromTrusted(id: 'run', streamingText: ''),
    );
    store.upsert(AgentSessionDocument.descriptor, document);
    domainState = ZfaDomainState();
    streaming = StreamingTextDriver(this);
    resolver =
        ZfaBindingResolver(
          owner: _owner,
          store: store,
          domainState: domainState,
        )..registerType(
          AgentSessionDocument.descriptor,
          // The generated switch-table, so nested pointers such as
          // `/runPhase/streamingText` resolve exactly as they do in the app.
          resolvePath: AgentSessionDocument.resolvePath,
        );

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

    controller = RecordingController();
    actions = UiActionDispatcher(
      codecs: ZfaIntentCodecRegistry()
        ..register('agent.prompt', decodeIntent)
        ..register('agent.tool.approve', decodeIntent)
        ..register('agent.tool.reject', decodeIntent),
      controller: controller,
    );
  }

  Map<String, Object?> _item;
  late final Object _owner;
  late final ZfaStore store;
  late final ZfaDomainState domainState;
  late final StreamingTextDriver streaming;
  late final ZfaBindingResolver resolver;
  late final ZfaSignal<Map<String, Object?>> promptState;
  late final ZfaUiStateBinder uiState;
  late final RecordingController controller;
  late final UiActionDispatcher actions;
  late AgentSessionDocument document;

  List<AgentIntent> get dispatched => controller.dispatched;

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
      item: _item,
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
    HostProfile host = HostProfile.desktop,
    TextDirection textDirection = TextDirection.ltr,
    TextScaler textScaler = TextScaler.noScaling,
    Size? logicalSize,
    Map<String, Object?>? item,
    MediaQueryData? mediaQuery,
  }) async {
    if (item != null) {
      _item = Map<String, Object?>.unmodifiable(item);
    }
    final size = logicalSize ?? host.size;
    tester.view.physicalSize = size * host.devicePixelRatio;
    tester.view.devicePixelRatio = host.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      Directionality(
        textDirection: textDirection,
        child: MediaQuery(
          data:
              mediaQuery ??
              MediaQueryData(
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

/// The committed document, parsed once per suite.
late final Map<String, Object?> wire;
late final UiScreenDocument screen;

/// Reads and parses the committed document (call from `setUpAll`).
void loadScreen() {
  wire = readScreen();
  screen = parseScreen(wire);
}
