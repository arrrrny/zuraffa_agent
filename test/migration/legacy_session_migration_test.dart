@TestOn('vm')
library;

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// Data-only v7 -> v1 migration (issue #223): the retired JSONL session format
/// becomes a pi tree with every branch intact, then a ZfaStore projection.
///
/// The fixtures below are written in the exact v7 wire shape (the format the
/// v7 `JsonlSessionStorage` persisted): a `_schema` header, a `_meta` active
/// leaf line, entries discriminated by `_type`, and records nested under
/// `record`.
void main() {
  group('legacy schema versions', () {
    test('a file without a header is v1', () {
      final parsed = LegacySessionCodec.parse([
        jsonEncode(_userMessage('u1', null, 'hi')),
      ]);

      expect(parsed.schemaVersion, 1);
      expect(parsed.entries, hasLength(1));
    });

    test('the v3 header is read and consumed', () {
      final parsed = LegacySessionCodec.parse([
        _header(3),
        _meta('u1'),
        jsonEncode(_userMessage('u1', null, 'hi')),
      ]);

      expect(parsed.schemaVersion, 3);
      expect(parsed.activeLeafId, 'u1');
      expect(parsed.entries, hasLength(1));
    });

    test('a newer schema is refused, never downgraded', () {
      expect(
        () => LegacySessionCodec.parse([
          _header(4),
          jsonEncode(_userMessage('u1', null, 'hi')),
        ]),
        throwsA(isA<LegacySessionSchemaException>()),
      );
    });

    test('a torn tail is salvaged and reported', () {
      final parsed = LegacySessionCodec.parse([
        jsonEncode(_userMessage('u1', null, 'hi')),
        '{"_type":"message","id":"u2"',
      ]);

      expect(parsed.entries, hasLength(1));
      expect(parsed.tearLineNumber, 2);
      expect(parsed.tearReason, contains('Malformed JSON'));
    });
  });

  group('entry mapping', () {
    late LegacySessionMapping mapping;

    setUp(() {
      final parsed = LegacySessionCodec.parse(_representativeSession());
      mapping = LegacySessionCodec.map(
        parsed,
        sourceFingerprint: 'deadbeef',
        migratedAt: DateTime.utc(2026, 11, 2),
      );
    });

    test('every legacy entry survives with its id and parent link', () {
      final byId = {for (final entry in mapping.entries) entry.id: entry};

      expect(byId.keys, containsAll(_legacyIds));
      expect(byId['u2']!.parentId, 'turn0');
      expect(byId['u3']!.parentId, 'a1', reason: 'the branch point is kept');
      expect(byId['b1']!.parentId, 'u3');
      expect(byId['bs1']!.parentId, 'b1');
    });

    test('the active leaf is preserved and written last', () {
      expect(mapping.activeLeafId, 'b1');
      expect(
        mapping.entries.last.id,
        'b1',
        reason: 'pi defaults a reopened file leaf to its last entry',
      );
      expect(
        (mapping.entries.first as CustomEntry).customType,
        migrationMarkerType,
      );
    });

    test('assistant messages carry the legacy turn usage and stop reason', () {
      final a1 = mapping.entries.whereType<MessageEntry>().firstWhere(
        (entry) => entry.id == 'a1',
      );
      final message = a1.message as AssistantMessage;

      expect(message.stopReason, StopReason.toolUse);
      expect(message.usage?.inputTokens, 10);
      expect(message.usage?.outputTokens, 5);
      expect(message.usage?.cacheReadInputTokens, 2);
      expect(message.usage?.cacheCreationInputTokens, 1);
      expect(message.toolCalls.single.name, 'search');
      expect(message.text, 'looking');
    });

    test('a usage record linked by turn and parent is counted once', () {
      final a2 = mapping.entries.whereType<MessageEntry>().firstWhere(
        (entry) => entry.id == 'a2',
      );
      final message = a2.message as AssistantMessage;

      expect(message.usage?.inputTokens, 7);
      expect(message.usage?.outputTokens, 3);
    });

    test('tool results keep the call identity and error flag', () {
      final tr1 = mapping.entries.whereType<MessageEntry>().firstWhere(
        (entry) => entry.id == 'tr1',
      );
      final message = tr1.message as ToolResultMessage;

      expect(tr1.role, 'toolResult');
      expect(message.toolCallId, 'call-1');
      expect(message.toolName, 'search');
      expect(message.isError, isFalse);
      expect(message.content.single, isA<TextBlock>());
    });

    test('v7-only records are retained as pi custom entries', () {
      final byId = {for (final entry in mapping.entries) entry.id: entry};

      expect((byId['turn0']! as CustomEntry).customType, 'legacy.turnRecord');
      expect((byId['us1']! as CustomEntry).customType, 'legacy.usage');
      expect((byId['t1']! as CustomEntry).customType, 'legacy.toolInvocation');
      expect((byId['t1']! as CustomEntry).data!['arguments'], {'q': 'x'});
    });

    test('compaction, label, model change and branch summary map natively', () {
      final byId = {for (final entry in mapping.entries) entry.id: entry};

      final compaction = byId['c1']! as CompactionEntry;
      expect(compaction.firstKeptEntryId, 'u2');
      expect(compaction.tokensBefore, 100);
      expect(compaction.summary, contains('Plan state: revisit'));
      expect(compaction.summary, contains('- keep the branch'));

      final label = byId['l1']! as LabelEntry;
      expect(label.label, 'important');
      expect(label.targetId, 'c1');

      final modelChange = byId['m0']! as ModelChangeEntry;
      expect(modelChange.provider, 'openai');
      expect(modelChange.modelId, 'gpt-4o');

      final branchSummary = byId['bs1']! as BranchSummaryEntry;
      expect(branchSummary.summary, 'side branch done');
    });

    test('duplicate ids collapse like the v7 map store', () {
      final parsed = LegacySessionCodec.parse([
        jsonEncode(_userMessage('u1', null, 'first')),
        jsonEncode(_userMessage('u1', null, 'second')),
      ]);

      final mapped = LegacySessionCodec.map(
        parsed,
        sourceFingerprint: 'x',
        migratedAt: DateTime.utc(2026),
      );

      expect(mapped.duplicateEntryCount, 1);
      expect(
        mapped.entries.whereType<MessageEntry>().where((e) => e.id == 'u1'),
        hasLength(1),
      );
    });

    test('an orphan parent is re-rooted instead of truncating the branch', () {
      final parsed = LegacySessionCodec.parse([
        jsonEncode(_userMessage('u1', 'missing', 'hi')),
      ]);

      final mapped = LegacySessionCodec.map(
        parsed,
        sourceFingerprint: 'x',
        migratedAt: DateTime.utc(2026),
      );

      expect(mapped.orphanParentCount, 1);
      expect(mapped.entries.whereType<MessageEntry>().single.parentId, '');
    });

    test('thinking level, custom and unknown entries are preserved', () {
      final parsed = LegacySessionCodec.parse([
        jsonEncode(
          _entry(
            'thinkingLevel',
            'tl1',
            null,
            extra: {
              'record': {'thinkingLevel': 'medium'},
            },
          ),
        ),
        jsonEncode(
          _entry(
            'custom',
            'cu1',
            'tl1',
            extra: {
              'record': {'customType': 'app.checkpoint', 'payload': '{"n":1}'},
            },
          ),
        ),
        jsonEncode(_entry('somethingNew', 'x1', 'cu1')),
      ]);

      final mapped = LegacySessionCodec.map(
        parsed,
        sourceFingerprint: 'x',
        migratedAt: DateTime.utc(2026),
      );
      final byId = {for (final entry in mapped.entries) entry.id: entry};

      expect(
        (byId['tl1']! as ThinkingLevelChangeEntry).level,
        ThinkingLevel.medium,
      );
      expect((byId['cu1']! as CustomEntry).customType, 'app.checkpoint');
      expect((byId['x1']! as CustomEntry).customType, 'legacy.unknown');
      expect((byId['x1']! as CustomEntry).data!['legacyType'], 'somethingNew');
    });

    test('image blocks map, audio/document blocks degrade to text', () {
      final parsed = LegacySessionCodec.parse([
        jsonEncode(_userMessage('u1', null, 'ignored')),
        jsonEncode(
          _entry(
            'message',
            'm1',
            'u1',
            extra: {
              'message': {
                'role': 'user',
                'content': [
                  {'_type': 'image', 'data': 'AAAA', 'mimeType': 'image/png'},
                  {'_type': 'audio', 'data': 'BBBB', 'mimeType': 'audio/wav'},
                ],
              },
            },
          ),
        ),
      ]);

      final mapped = LegacySessionCodec.map(
        parsed,
        sourceFingerprint: 'x',
        migratedAt: DateTime.utc(2026),
      );
      final message =
          mapped.entries
                  .whereType<MessageEntry>()
                  .firstWhere((entry) => entry.id == 'm1')
                  .message
              as UserMessage;

      expect(message.content.first, isA<ImageBlock>());
      expect((message.content.first as ImageBlock).mediaType, 'image/png');
      expect(
        (message.content.last as TextBlock).text,
        contains('audio content omitted'),
      );
    });

    test('custom messages keep their type and payload', () {
      final parsed = LegacySessionCodec.parse([
        jsonEncode(
          _entry(
            'message',
            'cm1',
            null,
            extra: {
              'message': {
                'role': 'custom',
                'messageType': 'app.notice',
                'payload': {'level': 'warn'},
              },
            },
          ),
        ),
      ]);

      final mapped = LegacySessionCodec.map(
        parsed,
        sourceFingerprint: 'x',
        migratedAt: DateTime.utc(2026),
      );
      final message =
          mapped.entries.whereType<MessageEntry>().single.message
              as CustomMessage;

      expect(message.type, 'app.notice');
      expect(message.data, {'level': 'warn'});
    });
  });

  group('codec edge cases', () {
    LegacySessionMapping mapOf(List<String> lines) => LegacySessionCodec.map(
      LegacySessionCodec.parse(lines),
      sourceFingerprint: 'x',
      migratedAt: DateTime.utc(2026),
    );

    test('the schema exception names both versions', () {
      expect(
        const LegacySessionSchemaException(4, 3).toString(),
        contains('schemaVersion 4'),
      );
    });

    test('an entry without an id or timestamp is a torn tail', () {
      final parsed = LegacySessionCodec.parse(['{"_type":"message"}']);
      expect(parsed.tearLineNumber, 1);
      expect(parsed.tearReason, contains('no id/timestamp'));
    });

    test('an entry newer than the supported schema is refused', () {
      expect(
        () => LegacySessionCodec.parse([
          jsonEncode({
            ..._userMessage('u1', null, 'hi'),
            'schemaVersion': legacySessionSchemaVersion + 1,
          }),
        ]),
        throwsA(isA<LegacySessionSchemaException>()),
      );
    });

    test('an unparsable timestamp maps to the epoch', () {
      final mapping = mapOf([
        jsonEncode({
          ..._userMessage('u1', null, 'hi'),
          'timestamp': 'not-a-date',
        }),
      ]);
      expect(
        mapping.entries.last.timestamp,
        DateTime.fromMillisecondsSinceEpoch(0),
      );
    });

    test('a thinking-level entry falls back to level, then off', () {
      final mapping = mapOf([
        jsonEncode(
          _entry(
            'thinkingLevel',
            't1',
            null,
            extra: {
              'record': {'level': 'high'},
            },
          ),
        ),
        jsonEncode(
          _entry(
            'thinkingLevel',
            't2',
            't1',
            extra: {
              'record': {'level': 'nonsense'},
            },
          ),
        ),
      ]);
      final levels = mapping.entries
          .whereType<ThinkingLevelChangeEntry>()
          .map((entry) => entry.level)
          .toList();
      expect(levels, [ThinkingLevel.high, ThinkingLevel.off]);
    });

    test('exotic content items keep a readable placeholder', () {
      final mapping = mapOf([
        jsonEncode(
          _assistantMessage('a1', null, [
            {'_type': 'thinking', 'text': 'hmm'},
            {'_type': 'image', 'base64Data': 'AAA', 'mediaType': 'image/png'},
          ]),
        ),
        jsonEncode({
          ..._assistantMessage('a2', 'a1', []),
          'message': {
            'role': 'assistant',
            'content': [5],
            'timestamp': '2026-11-01T10:00:00.000Z',
          },
        }),
      ]);
      final byId = {
        for (final entry in mapping.entries.whereType<MessageEntry>())
          entry.id: entry.message,
      };
      final rich = byId['a1']! as AssistantMessage;
      expect(rich.content[0], isA<ThinkingBlock>());
      final image = rich.content[1] as ImageBlock;
      expect(image.base64Data, 'AAA');
      expect(image.mediaType, 'image/png');
      final placeholder = byId['a2']! as AssistantMessage;
      expect((placeholder.content.single as TextBlock).text, '5');
    });
  });

  group('file migration', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('legacy_migration_');
    });

    tearDown(() async {
      if (dir.existsSync()) await dir.delete(recursive: true);
    });

    Future<File> writeSource({List<String>? lines}) async {
      final file = File('${dir.path}/legacy.jsonl');
      await file.writeAsString(
        (lines ?? _representativeSession()).map((line) => '$line\n').join(),
      );
      return file;
    }

    test('writes a complete pi tree and never touches the source', () async {
      final source = await writeSource();
      final sourceBytes = await source.readAsBytes();
      final target = '${dir.path}/pi.jsonl';

      final report = await LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target,
      ).run();

      expect(report.alreadyMigrated, isFalse);
      expect(report.sourceSchemaVersion, 3);
      expect(report.targetSchemaVersion, piSessionProjectionVersion);
      expect(report.migratedEntryCount, _legacyIds.length + 1);
      expect(report.activeLeafId, 'b1');
      expect(
        await source.readAsBytes(),
        sourceBytes,
        reason: 'the legacy file is read-only',
      );

      final storage = JsonlSessionStorage(target);
      await storage.init();
      final ids = (await storage.loadEntries()).map((e) => e.id).toList();
      await storage.close();
      expect(ids.first, startsWith('zuraffa-migration-'));
      expect(ids.last, 'b1');
      expect(ids, containsAll(_legacyIds));
    });

    test('an empty source migrates to an empty tree', () async {
      final source = await writeSource(lines: const <String>[]);
      final target = '${dir.path}/pi.jsonl';

      final report = await LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target,
      ).run();

      expect(report.alreadyMigrated, isFalse);
      expect(File(target).existsSync(), isTrue);
    });

    test('a second run is an idempotent no-op', () async {
      final source = await writeSource();
      final target = '${dir.path}/pi.jsonl';
      final migrator = LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target,
      );

      await migrator.run();
      final firstBytes = await File(target).readAsBytes();
      final second = await migrator.run();

      expect(second.alreadyMigrated, isTrue);
      expect(await File(target).readAsBytes(), firstBytes);
    });

    test('force rewrites an already migrated target', () async {
      final source = await writeSource();
      final target = '${dir.path}/pi.jsonl';
      final migrator = LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target,
      );

      await migrator.run();
      final forced = await migrator.run(force: true);

      expect(forced.alreadyMigrated, isFalse);
      expect(forced.migratedEntryCount, _legacyIds.length + 1);
    });

    test('a target that lost its active leaf is rewritten', () async {
      final source = await writeSource();
      final target = File('${dir.path}/pi.jsonl');
      final migrator = LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target.path,
      );
      await migrator.run();

      // Same entry set, wrong leaf: swap the last two lines so the active
      // branch no longer ends at b1.
      final lines = await target.readAsLines();
      final reordered = [
        ...lines.sublist(0, lines.length - 2),
        lines.last,
        lines[lines.length - 2],
      ];
      await target.writeAsString('${reordered.join('\n')}\n');

      final report = await migrator.run();

      expect(report.alreadyMigrated, isFalse);
      final storage = JsonlSessionStorage(target.path);
      await storage.init();
      final entries = await storage.loadEntries();
      await storage.close();
      expect(entries.last.id, 'b1');
    });

    test('a truncated target is detected and rewritten', () async {
      final source = await writeSource();
      final target = File('${dir.path}/pi.jsonl');
      final migrator = LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target.path,
      );
      final first = await migrator.run();

      final lines = await target.readAsLines();
      await target.writeAsString('${lines.take(3).join('\n')}\n');

      final recovered = await migrator.run();

      expect(recovered.alreadyMigrated, isFalse);
      final storage = JsonlSessionStorage(target.path);
      await storage.init();
      final entries = await storage.loadEntries();
      await storage.close();
      expect(entries, hasLength(first.migratedEntryCount));
    });

    test('a stale temp file from a crash is discarded', () async {
      final source = await writeSource();
      final target = '${dir.path}/pi.jsonl';
      final temp = File('$target.migrating');
      await temp.writeAsString('{"id":"half-written"');

      final report = await LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target,
      ).run();

      expect(report.migratedEntryCount, _legacyIds.length + 1);
      expect(temp.existsSync(), isFalse);
      expect(File(target).existsSync(), isTrue);
    });

    test('a torn source tail still migrates the salvaged prefix', () async {
      final source = await writeSource(
        lines: [
          _header(3),
          jsonEncode(_userMessage('u1', null, 'hi')),
          '{"_type":"message","id":"u2"',
        ],
      );

      final report = await LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: '${dir.path}/pi.jsonl',
      ).run();

      expect(report.tearLineNumber, 3);
      expect(report.migratedEntryCount, 2); // marker + u1
    });

    test('a v1 header-less file migrates as schema v1', () async {
      final source = await writeSource(
        lines: [jsonEncode(_userMessage('u1', null, 'hi'))],
      );

      final report = await LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: '${dir.path}/pi.jsonl',
      ).run();

      expect(report.sourceSchemaVersion, 1);
      expect(report.activeLeafId, 'u1');
    });

    test('missing target parent directories are created', () async {
      final source = await writeSource();
      final target = '${dir.path}/nested/deeper/pi.jsonl';

      final report = await LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target,
      ).run();

      expect(report.alreadyMigrated, isFalse);
      expect(File(target).existsSync(), isTrue);
    });

    test('a corrupt target is replaced instead of thrown on', () async {
      final source = await writeSource();
      final target = File('${dir.path}/pi.jsonl');
      // Invalid UTF-8: the target cannot be decoded as a pi tree at all.
      await target.writeAsBytes([0xff, 0xfe, 0x00, 0x81, 0x82]);

      final report = await LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target.path,
      ).run();

      expect(report.alreadyMigrated, isFalse);
      final storage = JsonlSessionStorage(target.path);
      await storage.init();
      final ids = (await storage.loadEntries()).map((entry) => entry.id);
      await storage.close();
      expect(ids, containsAll(_legacyIds));
    });

    test('concurrent migrations do not corrupt the target', () async {
      final source = await writeSource();
      final target = '${dir.path}/pi.jsonl';
      final migrator = LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target,
      );

      await Future.wait([migrator.run(), migrator.run()]);

      final storage = JsonlSessionStorage(target);
      await storage.init();
      final ids = (await storage.loadEntries()).map((entry) => entry.id);
      await storage.close();
      expect(ids.first, startsWith('zuraffa-migration-'));
      expect(ids, containsAll(_legacyIds));
      final staged = dir.listSync().whereType<File>().where(
        (file) => file.path.contains('.migrating'),
      );
      expect(
        staged,
        isEmpty,
        reason: 'each run owns and removes its temp file',
      );
    });

    test('a failed run removes its unique staging file', () async {
      final source = await writeSource();
      // A directory at the target path makes the final rename fail after the
      // staged tree was written and verified.
      final target = Directory('${dir.path}/pi.jsonl')..createSync();

      await expectLater(
        LegacySessionMigrator(
          sourcePath: source.path,
          targetPath: target.path,
        ).run(),
        throwsA(isA<FileSystemException>()),
      );

      final staged = dir.listSync().whereType<File>().where(
        (file) => file.path.contains('.migrating'),
      );
      expect(
        staged,
        isEmpty,
        reason: 'a failed run owns and removes its temp file',
      );
    });

    test(
      'a Windows rename refusal replaces the target through move-aside',
      () async {
        final source = await writeSource();
        final target = File('${dir.path}/pi.jsonl');
        await target.writeAsString('stale target\n');
        final renames = <String>[];

        final report = await LegacySessionMigrator(
          sourcePath: source.path,
          targetPath: target.path,
          fileRename: (file, newPath) {
            renames.add('${file.path} -> $newPath');
            return _windowsRename(file, newPath);
          },
        ).run();

        expect(report.alreadyMigrated, isFalse);
        final storage = JsonlSessionStorage(target.path);
        await storage.init();
        final ids = (await storage.loadEntries()).map((entry) => entry.id);
        await storage.close();
        expect(ids, containsAll(_legacyIds));
        expect(
          renames,
          hasLength(3),
          reason:
              'refused replace, move the target aside, install the staged tree',
        );
        expect(renames[1], contains('.replaced.'));
        expect(
          dir.listSync().where((entity) => entity.path.contains('.replaced.')),
          isEmpty,
          reason: 'the backup is deleted once the swap succeeded',
        );
      },
    );

    test('a failed swap restores the target that was moved aside', () async {
      final source = await writeSource();
      final target = File('${dir.path}/pi.jsonl');
      const original = 'original target\n';
      await target.writeAsString(original);
      final renames = <String>[];

      await expectLater(
        LegacySessionMigrator(
          sourcePath: source.path,
          targetPath: target.path,
          fileRename: (file, newPath) {
            renames.add('${file.path} -> $newPath');
            // Windows semantics, plus the staged install always failing: the
            // window between move-aside and install (disk full, sharing
            // violation) must not lose the target.
            if (file.path.contains('.migrating')) {
              throw FileSystemException('swap refused', newPath);
            }
            return _windowsRename(file, newPath);
          },
        ).run(),
        throwsA(isA<FileSystemException>()),
      );

      expect(renames, hasLength(4));
      expect(renames[1], contains('.replaced.'));
      expect(renames[3], endsWith(' -> ${target.path}'));
      expect(await target.readAsString(), original);
      expect(
        dir.listSync().where(
          (entity) =>
              entity.path.contains('.replaced.') ||
              entity.path.contains('.migrating'),
        ),
        isEmpty,
      );
    });

    test('a failed restore names the stranded backup', () async {
      final source = await writeSource();
      final target = File('${dir.path}/pi.jsonl');
      await target.writeAsString('original target\n');

      await expectLater(
        LegacySessionMigrator(
          sourcePath: source.path,
          targetPath: target.path,
          fileRename: (file, newPath) {
            if (file.path.contains('.migrating')) {
              throw FileSystemException('swap refused', newPath);
            }
            if (file.path.contains('.replaced.')) {
              throw FileSystemException('restore refused', newPath);
            }
            return _windowsRename(file, newPath);
          },
        ).run(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('.replaced.'),
              contains('restore refused'),
              contains('swap refused'),
            ),
          ),
        ),
      );

      final stranded = dir.listSync().whereType<File>().where(
        (file) => file.path.contains('.replaced.'),
      );
      expect(stranded, hasLength(1));
      expect(target.existsSync(), isFalse);
    });

    test('the provenance fingerprint is a SHA-256 of the source', () async {
      final source = await writeSource();
      final target = '${dir.path}/pi.jsonl';
      await LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target,
      ).run();

      final storage = JsonlSessionStorage(target);
      await storage.init();
      final marker = (await storage.loadEntries())
          .whereType<CustomEntry>()
          .firstWhere((entry) => entry.customType == migrationMarkerType);
      await storage.close();

      final fingerprint = marker.data!['sourceFingerprint'] as String;
      expect(fingerprint, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(
        fingerprint,
        sha256.convert(await source.readAsBytes()).toString(),
      );
    });
  });

  group('ZfaStore projection', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('legacy_projection_');
    });

    tearDown(() async {
      if (dir.existsSync()) await dir.delete(recursive: true);
    });

    test('the active branch projects with the legacy usage totals', () async {
      final source = File('${dir.path}/legacy.jsonl');
      await source.writeAsString(
        _representativeSession().map((line) => '$line\n').join(),
      );
      final target = '${dir.path}/pi.jsonl';
      await LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target,
      ).run();

      final store = ZfaStore(
        registry: ZfaTypeRegistry([
          AgentSessionDocument.descriptor,
          AgentTurnRecord.descriptor,
        ]),
      );
      final document = await projectMigratedSession(
        piSessionPath: target,
        store: store,
        sessionId: 'legacy-session',
        workingDirectory: '/work/legacy',
      );

      expect(document.sessionId, 'legacy-session');
      expect(document.activeLeafEntryId, 'b1');
      expect(document.turnCount, 2, reason: 'a1 + b1 on the active branch');
      expect(document.inputTokens, 13, reason: '10 (turn 0) + 3 (turn 2)');
      expect(document.outputTokens, 9, reason: '5 (turn 0) + 4 (turn 2)');
      expect(document.cacheReadTokens, 3);
      expect(document.modelId, 'gpt-4o');
      expect(document.providerId, 'openai');

      final turns = store.readAll(AgentTurnRecord.descriptor);
      expect(turns.map((turn) => turn.turnIndex), [0, 1]);
      expect(turns.map((turn) => turn.stopReason), ['toolUse', 'endTurn']);
      expect(turns.map((turn) => turn.inputTokens), [10, 3]);
    });

    test('a second projection converges on the same rows', () async {
      final source = File('${dir.path}/legacy.jsonl');
      await source.writeAsString(
        _representativeSession().map((line) => '$line\n').join(),
      );
      final target = '${dir.path}/pi.jsonl';
      await LegacySessionMigrator(
        sourcePath: source.path,
        targetPath: target,
      ).run();

      Future<(AgentSessionDocument, List<AgentTurnRecord>)> project() async {
        final store = ZfaStore(
          registry: ZfaTypeRegistry([
            AgentSessionDocument.descriptor,
            AgentTurnRecord.descriptor,
          ]),
        );
        final document = await projectMigratedSession(
          piSessionPath: target,
          store: store,
          sessionId: 'legacy-session',
          workingDirectory: '/work/legacy',
        );
        return (document, store.readAll(AgentTurnRecord.descriptor));
      }

      final first = await project();
      final second = await project();

      expect(second.$1, first.$1);
      expect(second.$2, first.$2);
    });
  });
}

const _legacyIds = [
  'm0',
  'u1',
  'a1',
  't1',
  'tr1',
  'us1',
  'turn0',
  'u2',
  'a2',
  'us2',
  'turn1',
  'c1',
  'l1',
  'u3',
  'us3',
  'turn2',
  'b1',
  'bs1',
];

String _header(int version) => jsonEncode({
  '_schema': {'schemaVersion': version},
});

String _meta(String leaf) => jsonEncode({'_meta': true, 'activeLeafId': leaf});

/// Windows rename semantics: renaming onto an existing path is refused.
///
/// POSIX `rename` replaces the destination, which is why the move-aside
/// fallback never runs on Linux/macOS without this seam.
Future<File> _windowsRename(File file, String newPath) async {
  if (FileSystemEntity.typeSync(newPath) != FileSystemEntityType.notFound) {
    throw FileSystemException(
      'Cannot create a file when that file already exists',
      newPath,
    );
  }
  return file.rename(newPath);
}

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

Map<String, dynamic> _userMessage(String id, String? parent, String text) =>
    _entry(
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

Map<String, dynamic> _assistantMessage(
  String id,
  String? parent,
  List<Map<String, dynamic>> content,
) => _entry(
  'message',
  id,
  parent,
  extra: {
    'message': {
      'role': 'assistant',
      'content': content,
      'timestamp': '2026-11-01T10:00:00.000Z',
    },
  },
);

Map<String, dynamic> _usage(
  String id,
  String? parent, {
  required int turnNumber,
  required int input,
  required int output,
  required int cacheRead,
  required int cacheWrite,
}) => _entry(
  'usage',
  id,
  parent,
  extra: {
    'record': {
      'id': 'r_$id',
      'parentId': parent,
      'timestamp': '2026-11-01T10:00:00.000Z',
      'callId': 'call-$turnNumber',
      'turnNumber': turnNumber,
      'inputTokens': input,
      'outputTokens': output,
      'cacheReadTokens': cacheRead,
      'cacheWriteTokens': cacheWrite,
    },
  },
);

Map<String, dynamic> _turn(
  String id,
  String? parent, {
  required int turnNumber,
  required List<String> messageEntryIds,
  required String stopReason,
}) => _entry(
  'turn',
  id,
  parent,
  extra: {
    'record': {
      'id': 'r_$id',
      'parentId': parent,
      'timestamp': '2026-11-01T10:00:00.000Z',
      'turnNumber': turnNumber,
      'messageEntryIds': messageEntryIds,
      'toolInvocationEntryIds': <String>[],
      'stopReason': stopReason,
      'startedAt': '2026-11-01T10:00:00.000Z',
      'endedAt': '2026-11-01T10:00:01.000Z',
      'durationMs': 1000,
    },
  },
);

List<String> _representativeSession() => [
  _header(3),
  _meta('b1'),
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
  jsonEncode(_userMessage('u1', 'm0', 'hello')),
  jsonEncode(
    _assistantMessage('a1', 'u1', [
      {'_type': 'text', 'text': 'looking'},
      {
        '_type': 'toolCall',
        'id': 'call-1',
        'name': 'search',
        'arguments': {'q': 'x'},
      },
    ]),
  ),
  jsonEncode(
    _entry(
      'toolInvocation',
      't1',
      'a1',
      extra: {
        'record': {
          'id': 'r_t1',
          'parentId': 'a1',
          'timestamp': '2026-11-01T10:00:00.000Z',
          'toolCallId': 'call-1',
          'toolName': 'search',
          'isError': false,
        },
        'arguments': {'q': 'x'},
        'artifactRefs': <Map<String, dynamic>>[],
      },
    ),
  ),
  jsonEncode(
    _entry(
      'message',
      'tr1',
      't1',
      extra: {
        'message': {
          'role': 'toolResult',
          'toolCallId': 'call-1',
          'toolName': 'search',
          'content': '42',
          'isError': false,
          'artifactRefs': <Map<String, dynamic>>[],
          'timestamp': '2026-11-01T10:00:00.000Z',
        },
      },
    ),
  ),
  jsonEncode(
    _usage(
      'us1',
      'tr1',
      turnNumber: 0,
      input: 10,
      output: 5,
      cacheRead: 2,
      cacheWrite: 1,
    ),
  ),
  jsonEncode(
    _turn(
      'turn0',
      'us1',
      turnNumber: 0,
      messageEntryIds: ['a1'],
      stopReason: 'toolUse',
    ),
  ),
  jsonEncode(_userMessage('u2', 'turn0', 'more')),
  jsonEncode(
    _assistantMessage('a2', 'u2', [
      {'_type': 'text', 'text': 'answer'},
    ]),
  ),
  jsonEncode(
    _usage(
      'us2',
      'a2',
      turnNumber: 1,
      input: 7,
      output: 3,
      cacheRead: 0,
      cacheWrite: 0,
    ),
  ),
  jsonEncode(
    _turn(
      'turn1',
      'us2',
      turnNumber: 1,
      messageEntryIds: ['a2'],
      stopReason: 'endTurn',
    ),
  ),
  jsonEncode(
    _entry(
      'compaction',
      'c1',
      'turn1',
      extra: {
        'record': {
          'id': 'r_c1',
          'parentId': 'turn1',
          'timestamp': '2026-11-01T10:00:00.000Z',
          'firstKeptEntryId': 'u2',
          'tokensBefore': 100,
          'tokensAfter': 40,
        },
        'summary': {
          'decisions': ['keep the branch'],
          'toolNames': ['search'],
          'keyResults': ['found 42'],
          'planState': 'revisit',
        },
      },
    ),
  ),
  jsonEncode(
    _entry(
      'label',
      'l1',
      'c1',
      extra: {
        'record': {
          'id': 'r_l1',
          'parentId': 'c1',
          'timestamp': '2026-11-01T10:00:00.000Z',
          'label': 'important',
        },
      },
    ),
  ),
  jsonEncode(_userMessage('u3', 'a1', 'side question')),
  jsonEncode(
    _usage(
      'us3',
      'u3',
      turnNumber: 2,
      input: 3,
      output: 4,
      cacheRead: 1,
      cacheWrite: 0,
    ),
  ),
  jsonEncode(
    _turn(
      'turn2',
      'us3',
      turnNumber: 2,
      messageEntryIds: ['b1'],
      stopReason: 'endTurn',
    ),
  ),
  jsonEncode(
    _assistantMessage('b1', 'u3', [
      {'_type': 'text', 'text': 'side answer'},
    ]),
  ),
  jsonEncode(
    _entry(
      'branchSummary',
      'bs1',
      'b1',
      extra: {
        'record': {
          'id': 'r_bs1',
          'parentId': 'b1',
          'timestamp': '2026-11-01T10:00:00.000Z',
          'summary': 'side branch done',
        },
      },
    ),
  ),
];
