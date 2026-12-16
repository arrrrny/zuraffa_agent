// The contract-id testing helpers this suite drives.
//
// zuraffa_ui 8.0.0-dev.27 shipped them as `package:zuraffa_ui/testing.dart`;
// the v8 line removed that entrypoint while this workspace must ride a
// zorphy 3.9.x-compatible zuraffa_ui. This is the subset the two workspace
// suites use, re-expressed against the public `package:zuraffa_ui/zfa.dart`
// barrel: every helper addresses a rendered node by its stable `contractId`,
// never by its text, widget type or a property map.

import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_ui/zfa.dart';

/// Finds rendered nodes by their stable contract identity.
extension ContractIdFinders on CommonFinders {
  /// Finds the single node marked with [contractId].
  Finder byContractId(String contractId) => byWidgetPredicate(
    (widget) => widget is ZfaContractMarker && widget.contractId == contractId,
    description: 'contract id "$contractId"',
  );
}

/// Drives a rendered screen and asserts on it through contract ids.
extension ContractIdWidgetTester on WidgetTester {
  /// Taps the node marked with [contractId].
  Future<void> tapContract(String contractId) async {
    final finder = find.byContractId(contractId).hitTestable();
    try {
      await tap(finder);
      _emit(contractId, 'tap');
    } on Object catch (error) {
      _emit(contractId, 'tap', status: 'failed', detail: error.toString());
      rethrow;
    }
  }

  /// Enters [text] into the editable field marked with [contractId].
  Future<void> enterContractText(String contractId, String text) async {
    final finder = find.byContractId(contractId);
    try {
      await enterText(finder, text);
      _emit(contractId, 'enterText');
    } on Object catch (error) {
      _emit(
        contractId,
        'enterText',
        status: 'failed',
        detail: error.toString(),
      );
      rethrow;
    }
  }

  /// Asserts that the node marked with [contractId] renders [text].
  void expectContractText(String contractId, String text) {
    final marker = find.byContractId(contractId);
    try {
      expect(
        marker,
        findsOneWidget,
        reason: 'contract id "$contractId" is not rendered',
      );
      final rendered = _textsUnder(marker);
      expect(
        rendered,
        contains(text),
        reason: 'contract id "$contractId" renders $rendered, not "$text"',
      );
      _emit(contractId, 'expectText', detail: text);
    } on Object catch (error) {
      _emit(
        contractId,
        'expectText',
        status: 'failed',
        detail: error.toString(),
      );
      rethrow;
    }
  }

  /// Asserts that the node marked with [contractId] is rendered and visible.
  void expectContractVisible(String contractId) {
    final marker = find.byContractId(contractId);
    try {
      expect(
        marker,
        findsOneWidget,
        reason: 'contract id "$contractId" is not rendered',
      );
      final renderObject = marker.evaluate().single.renderObject;
      expect(
        renderObject,
        isA<RenderBox>(),
        reason: 'contract id "$contractId" has no render box',
      );
      final box = renderObject! as RenderBox;
      expect(
        box.hasSize && !box.size.isEmpty,
        isTrue,
        reason: 'contract id "$contractId" is rendered but has no size',
      );
      _emit(contractId, 'expectVisible');
    } on Object catch (error) {
      _emit(
        contractId,
        'expectVisible',
        status: 'failed',
        detail: error.toString(),
      );
      rethrow;
    }
  }

  List<String> _textsUnder(Finder marker) {
    final owner = marker.evaluate().single;

    // The nearest marker ancestor decides ownership: a text inside a nested
    // child contract belongs to that child, never to [owner].
    bool ownedByMarker(Element element) {
      var owned = false;
      element.visitAncestorElements((ancestor) {
        if (ancestor == owner) {
          owned = true;
          return false;
        }
        return ancestor.widget is! ZfaContractMarker;
      });
      return owned;
    }

    return <String>[
      for (final element
          in find
              .descendant(of: marker, matching: find.byType(Text))
              .evaluate())
        if (ownedByMarker(element))
          if (element.widget case final Text text)
            text.data ?? text.textSpan?.toPlainText() ?? '',
      for (final element
          in find
              .descendant(of: marker, matching: find.byType(EditableText))
              .evaluate())
        if (ownedByMarker(element))
          if (element.widget case final EditableText editable)
            editable.controller.text,
    ];
  }

  void _emit(
    String contractId,
    String role, {
    String status = 'passed',
    String? detail,
  }) {
    // ignore: avoid_print
    print(
      'ZFA_VERIFY_V1: ${jsonEncode(<String, Object?>{'schema': 'verify.v1', 'kind': 'ui_contract', 'contractId': contractId, 'role': role, 'status': status, 'detail': ?detail})}',
    );
  }
}
