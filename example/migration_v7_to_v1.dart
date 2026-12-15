// v7 -> v1 migration example (issue #223).
//
// The v7 runtime is retired: pi owns the agent loop, provider calls,
// transcript and compaction, and zuraffa_agent is the thin Zuraffa wrapper.
// There is no code-level v7 compatibility path (the redesign is breaking by
// design) and this example does not import v7. What it migrates is DATA: a
// legacy JSONL session becomes a pi tree, and the tree is projected into a
// ZfaStore.
//
//   dart run example/migration_v7_to_v1.dart <legacy.jsonl> <pi-tree.jsonl>
import 'dart:io';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'usage: dart run example/migration_v7_to_v1.dart '
      '<legacy.jsonl> <pi-tree.jsonl>',
    );
    exitCode = 64;
    return;
  }

  final source = args[0];
  final target = args[1];

  // 1. Legacy JSONL -> pi tree. Idempotent: a second run is a no-op, and an
  // interrupted run is recovered by running it again.
  final report = await LegacySessionMigrator(
    sourcePath: source,
    targetPath: target,
  ).run();

  stdout.writeln(
    'migrated ${report.migratedEntryCount} entries '
    '(schema v${report.sourceSchemaVersion} -> pi projection '
    'v${report.targetSchemaVersion}, active leaf ${report.activeLeafId})'
    '${report.alreadyMigrated ? ' [already migrated]' : ''}',
  );
  if (report.tearLineNumber != null) {
    stdout.writeln(
      'source tail was torn at line ${report.tearLineNumber}: '
      '${report.tearReason}',
    );
  }

  // 2. pi tree -> ZfaStore projection. The tree stays canonical; the store is
  // rebuildable, so projecting twice converges on the same rows.
  final store = ZfaStore(
    registry: ZfaTypeRegistry([
      AgentSessionDocument.descriptor,
      AgentTurnRecord.descriptor,
    ]),
  );
  final document = await projectMigratedSession(
    piSessionPath: target,
    store: store,
    sessionId: 'migrated-${File(source).uri.pathSegments.last}',
    workingDirectory: Directory.current.path,
  );

  stdout.writeln(
    'projected session ${document.sessionId}: '
    '${document.turnCount} turns, '
    '${document.inputTokens} in / ${document.outputTokens} out tokens, '
    'model ${document.providerId}/${document.modelId}',
  );
}
