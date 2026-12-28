/// The requirement registry behind `bin/zuraffa_agent_example.dart`.
///
/// Kept in `lib/` so `dart test` can exercise the `EXAMPLE_ONLY` selection
/// (and one fast requirement) without launching the CLI; the script runner
/// stays a thin loop over [requirements].
library;

import 'package:zuraffa_agent_example/src/req_01_di_module.dart';
import 'package:zuraffa_agent_example/src/req_02_ports.dart';
import 'package:zuraffa_agent_example/src/req_03_domain_records.dart';
import 'package:zuraffa_agent_example/src/req_04_policies_maintenance.dart';
import 'package:zuraffa_agent_example/src/req_05_intents.dart';
import 'package:zuraffa_agent_example/src/req_06_use_cases.dart';
import 'package:zuraffa_agent_example/src/req_07_approval_gate.dart';
import 'package:zuraffa_agent_example/src/req_08_artifact_router.dart';
import 'package:zuraffa_agent_example/src/req_09_extension_seam.dart';
import 'package:zuraffa_agent_example/src/req_10_governance.dart';
import 'package:zuraffa_agent_example/src/req_11_mcp.dart';
import 'package:zuraffa_agent_example/src/req_12_eval.dart';
import 'package:zuraffa_agent_example/src/req_13_observability.dart';
import 'package:zuraffa_agent_example/src/req_14_pi_bridge.dart';
import 'package:zuraffa_agent_example/src/req_15_resilience.dart';
import 'package:zuraffa_agent_example/src/req_16_runtime.dart';
import 'package:zuraffa_agent_example/src/req_17_daemon.dart';
import 'package:zuraffa_agent_example/src/req_18_migration.dart';
import 'package:zuraffa_agent_example/src/req_19_testing_barrel.dart';
import 'package:zuraffa_agent_example/src/req_20_cli.dart';
import 'package:zuraffa_agent_example/src/support.dart';

/// One requirement check: its id, its EXAMPLE_PLAN.md title, and its body.
typedef Requirement = ({String id, String title, Future<void> Function() run});

/// Every requirement in EXAMPLE_PLAN.md order.
List<Requirement> requirements() => [
  (id: 'REQ-01', title: req01Title, run: runReq01),
  (id: 'REQ-02', title: req02Title, run: runReq02),
  (id: 'REQ-03', title: req03Title, run: runReq03),
  (id: 'REQ-04', title: req04Title, run: runReq04),
  (id: 'REQ-05', title: req05Title, run: runReq05),
  (id: 'REQ-06', title: req06Title, run: runReq06),
  (id: 'REQ-07', title: req07Title, run: runReq07),
  (id: 'REQ-08', title: req08Title, run: runReq08),
  (id: 'REQ-09', title: req09Title, run: runReq09),
  (id: 'REQ-10', title: req10Title, run: runReq10),
  (id: 'REQ-11', title: req11Title, run: runReq11),
  (id: 'REQ-12', title: req12Title, run: runReq12),
  (id: 'REQ-13', title: req13Title, run: runReq13),
  (id: 'REQ-14', title: req14Title, run: runReq14),
  (id: 'REQ-15', title: req15Title, run: runReq15),
  (id: 'REQ-16', title: req16Title, run: runReq16),
  (id: 'REQ-17', title: req17Title, run: runReq17),
  (id: 'REQ-18', title: req18Title, run: runReq18),
  (id: 'REQ-19', title: req19Title, run: runReq19),
  (id: 'REQ-20', title: req20Title, run: runReq20),
];

/// Parses the `EXAMPLE_ONLY` filter — comma-separated requirement ids — or
/// `null` when the variable is unset (run everything).
Set<String>? parseExampleOnly(String? raw) {
  if (raw == null) return null;
  return raw
      .split(',')
      .map((id) => id.trim())
      .where((id) => id.isNotEmpty)
      .toSet();
}

/// The requirements selected by [only] (`null` selects all), in plan order.
/// An explicit filter that matches nothing is a usage error, never a silent
/// green run.
List<Requirement> selectRequirements(List<Requirement> all, Set<String>? only) {
  final selected = all
      .where((r) => only == null || only.contains(r.id))
      .toList();
  check(selected.isNotEmpty, 'EXAMPLE_ONLY matched no requirement: $only');
  return selected;
}
