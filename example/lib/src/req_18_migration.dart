/// REQ-18 — Legacy v7 → `pi` Tree Migration (`migration`)
/// (EXAMPLE_PLAN.md §4, group `migration`: 11 symbols).
library;

import 'dart:io';

import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'support.dart';

const req18Title = 'Legacy v7 -> pi Tree Migration';

Map<String, dynamic> _entry(
  String type,
  String id,
  String? parent, {
  Map<String, dynamic>? extra,
}) => {
  '_type': type,
  'id': id,
  'parentId': parent,
  'timestamp': '2026-11-01T10:00:00.000Z',
  ...?extra,
};

Map<String, dynamic> _user(String id, String? parent, String text) => _entry(
  'message',
  id,
  parent,
  extra: {
    'message': {
      'role': 'user',
      'content': [
        {'_type': 'text', 'text': text},
      ],
      'timestamp': '2026-11-01T10:00:00.000Z',
    },
  },
);

Map<String, dynamic> _assistant(String id, String parent, String text) =>
    _entry(
      'message',
      id,
      parent,
      extra: {
        'message': {
          'role': 'assistant',
          'content': [
            {'_type': 'text', 'text': text},
          ],
          'timestamp': '2026-11-01T10:00:00.000Z',
        },
      },
    );

Map<String, dynamic> _usage(
  String id,
  String parent, {
  required int turn,
  required int input,
  required int output,
}) => _entry(
  'usage',
  id,
  parent,
  extra: {
    'record': {
      'id': 'r_$id',
      'parentId': parent,
      'timestamp': '2026-11-01T10:00:00.000Z',
      'callId': 'call-$turn',
      'turnNumber': turn,
      'inputTokens': input,
      'outputTokens': output,
      'cacheReadTokens': 0,
      'cacheWriteTokens': 0,
    },
  },
);

Map<String, dynamic> _turn(
  String id,
  String parent, {
  required int turn,
  required List<String> messages,
  required String stop,
}) => _entry(
  'turn',
  id,
  parent,
  extra: {
    'record': {
      'id': 'r_$id',
      'parentId': parent,
      'timestamp': '2026-11-01T10:00:00.000Z',
      'turnNumber': turn,
      'messageEntryIds': messages,
      'toolInvocationEntryIds': <String>[],
      'stopReason': stop,
      'startedAt': '2026-11-01T10:00:00.000Z',
      'endedAt': '2026-11-01T10:00:01.000Z',
      'durationMs': 1000,
    },
  },
);

/// A faithful two-turn v7 session in the wire shape the v7 storage wrote.
List<String> _v7Session() => [
  jsonEncode({
    '_schema': {'schemaVersion': 3},
  }),
  jsonEncode({'_meta': true, 'activeLeafId': 'a2'}),
  jsonEncode(
    _entry(
      'modelChange',
      'm0',
      null,
      extra: {
        'record': {
          'id': 'r_m0',
          'parentId': null,
          'timestamp': '2026-11-01T10:00:00.000Z',
          'modelId': 'gpt-4o',
          'provider': 'openai',
        },
      },
    ),
  ),
  jsonEncode(_user('u1', 'm0', 'first question')),
  jsonEncode(_assistant('a1', 'u1', 'first answer')),
  jsonEncode(_usage('us1', 'a1', turn: 0, input: 10, output: 5)),
  jsonEncode(
    _turn('turn0', 'us1', turn: 0, messages: ['u1', 'a1'], stop: 'endTurn'),
  ),
  jsonEncode(_user('u2', 'turn0', 'second question')),
  jsonEncode(_assistant('a2', 'u2', 'second answer')),
  jsonEncode(_usage('us2', 'a2', turn: 1, input: 3, output: 4)),
  jsonEncode(
    _turn('turn1', 'us2', turn: 1, messages: ['u2', 'a2'], stop: 'endTurn'),
  ),
];

Future<void> runReq18() async {
  _constantsAndCodec();
  await _migratorAndProjection();
}

void _constantsAndCodec() {
  checkEquals(3, legacySessionSchemaVersion, 'legacy schema version');
  checkEquals(1, piSessionProjectionVersion, 'projection version');
  checkEquals('zuraffa.migration', migrationMarkerType, 'marker type');

  final parsed = LegacySessionCodec.parse(_v7Session());
  checkEquals(3, parsed.schemaVersion, 'schema read from the header');
  checkEquals('a2', parsed.activeLeafId, 'active leaf');
  checkEquals(9, parsed.entries.length, 'entries: model change + 2 turns');
  check(parsed.tearLineNumber == null && parsed.tearReason == null, 'no tear');

  // A file without a header is v1.
  final v1 = LegacySessionCodec.parse([jsonEncode(_user('u1', null, 'hi'))]);
  checkEquals(1, v1.schemaVersion, 'no header means v1');
  checkEquals(1, v1.entries.length, 'one entry');

  // Mapping stamps the marker and preserves the branch.
  final mapping = LegacySessionCodec.map(
    parsed,
    sourceFingerprint: 'deadbeef',
    migratedAt: DateTime.utc(2026, 11, 2),
  );
  checkEquals('a2', mapping.activeLeafId, 'mapping leaf');
  check(mapping.entries.isNotEmpty, 'mapping entries');
  checkEquals(migrationMarkerType, mapping.marker.customType, 'marker type');
  checkEquals(
    'deadbeef',
    mapping.marker.data?['sourceFingerprint'],
    'fingerprint',
  );
  checkEquals(2, mapping.countsByLegacyType['turn'], 'turn histogram');
  checkEquals(2, mapping.countsByLegacyType['usage'], 'usage histogram');
  checkEquals(0, mapping.duplicateEntryCount, 'no duplicates');
  checkEquals(0, mapping.orphanParentCount, 'no orphans');

  // Battle-test probes: torn tails are salvaged and reported; an entry
  // without identity is a tear; a newer schema is refused.
  final torn = LegacySessionCodec.parse([
    jsonEncode(_user('u1', null, 'hi')),
    '{"_type":"message","id":"u2"',
  ]);
  checkEquals(1, torn.entries.length, 'the torn line is dropped');
  checkEquals(2, torn.tearLineNumber, 'tear line');
  check(
    torn.tearReason!.contains('Malformed JSON'),
    'tear reason: ${torn.tearReason}',
  );

  final noIdentity = LegacySessionCodec.parse(['{"_type":"message"}']);
  checkEquals(1, noIdentity.tearLineNumber, 'identity-less entry is a tear');
  check(
    noIdentity.tearReason!.contains('no id/timestamp'),
    'identity tear reason',
  );

  final schema = expectThrowsSync<LegacySessionSchemaException>(
    () => LegacySessionCodec.parse([
      jsonEncode({
        ..._user('u1', null, 'hi'),
        'schemaVersion': legacySessionSchemaVersion + 1,
      }),
    ]),
    because: 'a newer schema',
  );
  checkEquals(legacySessionSchemaVersion + 1, schema.found, 'found version');
  checkEquals(
    legacySessionSchemaVersion,
    schema.supported,
    'supported version',
  );
  check('$schema'.isNotEmpty, 'exception text');
}

Future<void> _migratorAndProjection() async {
  await withTempDir('za_migration_', (dir) async {
    final source = File('${dir.path}/legacy.jsonl');
    await source.writeAsString('${_v7Session().join('\n')}\n');
    final target = '${dir.path}/pi.jsonl';

    // First run migrates; second run is a no-op.
    final migrator = LegacySessionMigrator(
      sourcePath: source.path,
      targetPath: target,
    );
    final first = await migrator.run();
    check(!first.alreadyMigrated, 'first run migrates');
    checkEquals(source.path, first.sourcePath, 'source path');
    checkEquals(target, first.targetPath, 'target path');
    checkEquals(3, first.sourceSchemaVersion, 'source schema');
    checkEquals(
      piSessionProjectionVersion,
      first.targetSchemaVersion,
      'target schema',
    );
    checkEquals(9, first.sourceEntryCount, 'entries read');
    check(
      first.migratedEntryCount >= first.sourceEntryCount,
      'entries written incl. marker',
    );
    checkEquals('a2', first.activeLeafId, 'leaf preserved');
    checkEquals(2, first.countsByLegacyType['turn'], 'histogram');
    check(first.tearLineNumber == null, 'no tear');
    check(await File(target).exists(), 'the pi tree exists');

    final second = await LegacySessionMigrator(
      sourcePath: source.path,
      targetPath: target,
    ).run();
    check(second.alreadyMigrated, 'second run is a no-op');
    checkEquals(
      first.migratedEntryCount,
      second.migratedEntryCount,
      'same count',
    );

    // The filesystem seam is injectable: a Windows-style rename that refuses
    // to replace still lands the file through the move-aside fallback.
    var renameCalls = 0;
    Future<File> windowsRename(File file, String newPath) async {
      renameCalls++;
      if (FileSystemEntity.typeSync(newPath) != FileSystemEntityType.notFound) {
        throw FileSystemException('exists', newPath);
      }
      return file.rename(newPath);
    }

    final forcedTarget = '${dir.path}/pi-forced.jsonl';
    await LegacySessionMigrator(
      sourcePath: source.path,
      targetPath: forcedTarget,
      fileRename: windowsRename,
    ).run();
    await LegacySessionMigrator(
      sourcePath: source.path,
      targetPath: forcedTarget,
      fileRename: windowsRename,
    ).run(force: true);
    check(renameCalls >= 2, 'the rename seam was exercised: $renameCalls');
    check(await File(forcedTarget).exists(), 'forced rewrite landed');

    // Projection into a ZfaStore converges across repeated runs.
    ZfaStore store() => ZfaStore(
      registry: ZfaTypeRegistry([
        AgentSessionDocument.descriptor,
        AgentTurnRecord.descriptor,
      ]),
    );
    final a = store();
    final b = store();
    try {
      final document = await projectMigratedSession(
        piSessionPath: target,
        store: a,
        sessionId: 'legacy-session',
        workingDirectory: '/work/legacy',
      );
      checkEquals('legacy-session', document.sessionId, 'session id');
      checkEquals('a2', document.activeLeafEntryId, 'leaf');
      checkEquals(2, document.turnCount, 'two turns on the active branch');
      checkEquals(13, document.inputTokens, 'input tokens summed: 10 + 3');
      checkEquals(9, document.outputTokens, 'output tokens summed: 5 + 4');
      final turns = a.readAll(AgentTurnRecord.descriptor);
      checkEquals(
        [0, 1],
        turns.map((turn) => turn.turnIndex).toList(),
        'turn rows',
      );
      checkEquals(
        ['endTurn', 'endTurn'],
        turns.map((turn) => turn.stopReason).toList(),
        'stop reasons',
      );

      final again = await projectMigratedSession(
        piSessionPath: target,
        store: b,
        sessionId: 'legacy-session',
        workingDirectory: '/work/legacy',
      );
      checkEquals(document, again, 'a second projection converges');
      checkEquals(
        turns,
        b.readAll(AgentTurnRecord.descriptor),
        'turn rows converge',
      );
    } finally {
      a.dispose();
      b.dispose();
    }
  });
}
