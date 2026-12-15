// CLI codemod for legacy session DATA (issue #223).
//
//   dart run tool/migrate_v7_session.dart <legacy.jsonl> <pi-tree.jsonl> \
//       [--force] [--no-project] [--session-id <id>] [--working-directory <dir>]
//
// Migrates one retired zuraffa_agent v7 JSONL session into a pi session tree
// and (unless --no-project) projects it into an in-memory ZfaStore, printing
// the projection summary as JSON. Exit codes: 0 ok, 1 migration failed,
// 2 usage error, 3 unsupported source schema.
import 'dart:convert';
import 'dart:io';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

Future<void> main(List<String> argv) async {
  final positional = <String>[];
  var force = false;
  var project = true;
  String? sessionId;
  String? workingDirectory;

  for (var i = 0; i < argv.length; i++) {
    switch (argv[i]) {
      case '--force':
        force = true;
      case '--no-project':
        project = false;
      case '--session-id':
        if (i + 1 >= argv.length) {
          stderr.writeln('--session-id needs a value');
          exitCode = 2;
          return;
        }
        sessionId = argv[++i];
      case '--working-directory':
        if (i + 1 >= argv.length) {
          stderr.writeln('--working-directory needs a value');
          exitCode = 2;
          return;
        }
        workingDirectory = argv[++i];
      default:
        positional.add(argv[i]);
    }
  }

  if (positional.length != 2) {
    stderr.writeln(
      'usage: dart run tool/migrate_v7_session.dart <legacy.jsonl> '
      '<pi-tree.jsonl> [--force] [--no-project] [--session-id <id>] '
      '[--working-directory <dir>]',
    );
    exitCode = 2;
    return;
  }

  final source = positional[0];
  final target = positional[1];

  LegacySessionMigrationReport report;
  try {
    report = await LegacySessionMigrator(
      sourcePath: source,
      targetPath: target,
    ).run(force: force);
  } on LegacySessionSchemaException catch (error) {
    stderr.writeln(error);
    exitCode = 3;
    return;
  } on Object catch (error) {
    stderr.writeln('migration failed: $error');
    exitCode = 1;
    return;
  }

  var projection = <String, Object?>{};
  if (project) {
    final store = ZfaStore(
      registry: ZfaTypeRegistry([
        AgentSessionDocument.descriptor,
        AgentTurnRecord.descriptor,
      ]),
    );
    final document = await projectMigratedSession(
      piSessionPath: target,
      store: store,
      sessionId: sessionId ?? 'migrated-${File(source).uri.pathSegments.last}',
      workingDirectory: workingDirectory ?? Directory.current.path,
    );
    projection = <String, Object?>{
      'sessionId': document.sessionId,
      'activeLeafEntryId': document.activeLeafEntryId,
      'turnCount': document.turnCount,
      'inputTokens': document.inputTokens,
      'outputTokens': document.outputTokens,
      'cacheReadTokens': document.cacheReadTokens,
      'providerId': document.providerId,
      'modelId': document.modelId,
      'turns': store
          .readAll(AgentTurnRecord.descriptor)
          .map(
            (turn) => <String, Object?>{
              'turnIndex': turn.turnIndex,
              'inputTokens': turn.inputTokens,
              'outputTokens': turn.outputTokens,
              'stopReason': turn.stopReason,
            },
          )
          .toList(),
    };
  }

  print(
    const JsonEncoder.withIndent('  ').convert(<String, Object?>{
      'source': report.sourcePath,
      'target': report.targetPath,
      'sourceSchemaVersion': report.sourceSchemaVersion,
      'targetSchemaVersion': report.targetSchemaVersion,
      'sourceEntryCount': report.sourceEntryCount,
      'migratedEntryCount': report.migratedEntryCount,
      'activeLeafId': report.activeLeafId,
      'alreadyMigrated': report.alreadyMigrated,
      'tearLineNumber': report.tearLineNumber,
      'countsByLegacyType': report.countsByLegacyType,
      if (project) 'projection': projection,
    }),
  );
}
