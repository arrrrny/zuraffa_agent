// Full-stack end-to-end verification (ZAG-017, issue #225).
//
// One suite that drives the real stack together instead of checking imports:
//
//  * pi          — the agent loop (`turnLoop`) with a scripted provider,
//                  running a coding tool and a browser tool in one turn loop;
//  * zorphy v3   — a generated intent's `fromWire` trust boundary, reached
//                  through a corrupt LLM tool call;
//  * zuraffa v8  — the durable kernel: `ZfaStore`, the JSONL WAL journal and
//                  the `ZfaSupervisor`-backed `AgentSupervisorRunner`,
//                  including a simulated worker crash and restart;
//  * zuraffa_browser_core — the pure-Dart `MockBrowserDriver` engine: tab
//                  lifecycle, navigation, JS bridge and the raw-bridge
//                  boundary (a corrupted envelope is rejected, not trusted);
//  * zuraffa_ui  — the v8 boundary parser validating the live-progress
//                  document the run produces (the render half of the UI is a
//                  Flutter suite, run in packages/zuraffa_agent_workspace).
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa/zuraffa.dart';
import 'package:zuraffa_agent/testing.dart' hide MockScenarioPolicy;
import 'package:zuraffa_agent/zuraffa_agent.dart';
// zuraffa_browser_core publishes no public barrel beyond testing.dart, so the
// driver contract and its intents are only reachable through src.
// ignore: implementation_imports
import 'package:zuraffa_browser_core/src/domain/intents/tab_lifecycle_intent.dart';
// ignore: implementation_imports
import 'package:zuraffa_browser_core/src/platform/browser_engine_driver.dart';
import 'package:zuraffa_browser_core/testing.dart';
// zuraffa_ui is Flutter-only at the render layer; its boundary parser is the
// pure-Dart half of the same trust boundary, and it has no public library.
// ignore: implementation_imports
import 'package:zuraffa_ui/src/ast/ui_screen_document.dart';
// ignore: implementation_imports
import 'package:zuraffa_ui/src/boundary/ui_screen_boundary_parser.dart';

const _sessionId = 'e2e-session';

/// The zuraffa_agent checkout root, found by walking up from the cwd: the
/// verification workspace lives under it, and `flutter test` may be launched
/// from either directory.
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
      throw StateError('zuraffa_agent checkout root not found');
    }
    dir = parent;
  }
}

// ---------------------------------------------------------------------------
// zuraffa v8 durable-kernel fixtures
// ---------------------------------------------------------------------------

ZfaStore _sessionStore({int crashCount = 0}) {
  final store = ZfaStore(
    registry: ZfaTypeRegistry([AgentSessionDocument.descriptor]),
  );
  store.upsert(
    AgentSessionDocument.descriptor,
    AgentSessionDocument.fromTrusted(
      sessionId: _sessionId,
      workingDirectory: '/work',
      modelId: 'test-model',
      providerId: 'test-provider',
      runPhase: const AgentRunPhaseIdle(),
      turnCount: 0,
      inputTokens: 0,
      outputTokens: 0,
      cacheReadTokens: 0,
      totalCostUsd: 0,
      supervisorCrashCount: crashCount,
    ),
  );
  return store;
}

AgentIsolateWorker _worker() => AgentIsolateWorker(
  agent: Agent(streamFn: (context, config) => const Stream<AgentEvent>.empty()),
  store: ZfaStore(
    registry: ZfaTypeRegistry([
      AgentSessionDocument.descriptor,
      ToolExecutionRecord.descriptor,
    ]),
  ),
  sessionId: _sessionId,
  workingDirectory: '/work',
  modelId: 'test-model',
  providerId: 'test-provider',
);

AgentSupervisorRunner _runner(
  ZfaStore store, {
  required ZfaJournalStorage journalStorage,
  int restartLimit = 5,
  Future<void> Function(Object input)? runTurn,
}) => AgentSupervisorRunner(
  worker: _worker(),
  store: store,
  sessionId: _sessionId,
  journalStorage: journalStorage,
  restartLimit: restartLimit,
  runTurn: runTurn,
);

/// The host's file segment: `.zfa/runs/{runId}/wal.jsonl` is a whole-file
/// segment on disk, so a second process reopens the same journal bytes.
final class _FileJournalSegment implements ZfaJournalSegment {
  _FileJournalSegment(this.file);

  final File file;

  @override
  Future<List<int>> readBytes() async =>
      file.existsSync() ? file.readAsBytes() : const <int>[];

  @override
  Future<void> writeBytes(List<int> bytes) async {
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsBytes(bytes, flush: true);
    await temporary.rename(file.path);
  }

  @override
  Future<void> appendBytes(List<int> bytes) async {
    await file.writeAsBytes(bytes, mode: FileMode.append, flush: true);
  }

  @override
  Future<void> fsync() async {
    if (!file.existsSync()) return;
    final handle = await file.open(mode: FileMode.append);
    try {
      await handle.flush();
    } finally {
      await handle.close();
    }
  }

  @override
  Future<void> close() async {
    // No handle is kept open between calls: every operation opens and closes
    // its own, so there is nothing to release.
  }
}

JsonlJournalStorage _journal(File wal) =>
    JsonlJournalStorage(_FileJournalSegment(wal));

Map<String, Object?> _steerPayload() => SteerAgentIntent(
  sessionId: _sessionId,
  turnIndex: 1,
  instruction: 'keep going',
).toWire();

ZorphyIntentBase _decodeSteer(Map<String, Object?> wire) =>
    SteerAgentIntent.fromWire(wire).getOrThrow();

int _crashCount(ZfaStore store) => store
    .read(AgentSessionDocument.descriptor, _sessionId)!
    .supervisorCrashCount;

// ---------------------------------------------------------------------------
// pi agent-loop fixtures
// ---------------------------------------------------------------------------

AgentLoopConfig _config() => AgentLoopConfig(
  model: const Model(
    provider: 'mock',
    modelId: 'mock-model',
    contextWindow: 4096,
  ),
  convertToLlm: (messages) async => <Map<String, dynamic>>[],
);

AgentContext _context(List<AgentTool<dynamic, dynamic>> tools) =>
    AgentContext(systemPrompt: 'e2e', messages: const [], tools: tools);

AgentTool<dynamic, dynamic> _tool(
  String name, {
  required Map<String, Object?> parameters,
  required Future<String> Function(Map<String, dynamic>) run,
}) => AgentTool<dynamic, dynamic>(
  name: name,
  description: '$name e2e tool',
  parameters: parameters,
  execute: (toolCallId, params, {onUpdate, isAborted}) async {
    final text = await run(params);
    return AgentToolResult<dynamic>(
      content: <ContentBlock>[TextBlock(text)],
      details: null,
    );
  },
);

// ---------------------------------------------------------------------------

void main() {
  late Directory scratch;

  setUp(() async {
    // Every scratch path carries the issue number: four agents share /tmp.
    scratch = await Directory.systemTemp.createTemp('issue-225-e2e-');
  });

  tearDown(() async {
    if (scratch.existsSync()) await scratch.delete(recursive: true);
  });

  group('full stack: pi coding + zuraffa_browser_core workflow', () {
    test('one pi loop writes code and inspects a real mock page', () async {
      final source = File('${scratch.path}/main.dart');
      final driver = MockBrowserDriver();
      const url = 'https://example.test/';
      driver.registerRoute(
        url,
        title: 'Example Domain',
        html: '<h1>Example</h1>',
      );
      driver.registerJsHandler('document.title', 'Example Domain');

      String? inspectedTitle;
      final writeFile = _tool(
        'write_file',
        parameters: const <String, Object?>{
          'type': 'object',
          'properties': {
            'path': {'type': 'string'},
            'content': {'type': 'string'},
          },
        },
        run: (params) async {
          File(params['path'] as String)
              .writeAsStringSync(params['content'] as String);
          return 'wrote ${params['path']}';
        },
      );
      final inspectPage = _tool(
        'inspect_page',
        parameters: const <String, Object?>{
          'type': 'object',
          'properties': {
            'url': {'type': 'string'},
          },
        },
        run: (params) async {
          final tab = await driver.openTab(
            OpenTabIntent(url: params['url'] as String),
            ZfaContext.root(),
          );
          inspectedTitle = tab.title;
          final jsTitle = driver.evaluateJs(tab.tabId, 'document.title');
          expect(jsTitle, 'Example Domain');
          return 'title=$jsTitle url=${tab.url}';
        },
      );

      final provider = MockPiProvider(
        turns: <MockTurn>[
          MockTurn.toolCall(
            name: 'write_file',
            arguments: <String, dynamic>{
              'path': source.path,
              'content': 'void main() => print("e2e");',
            },
          ),
          MockTurn.toolCall(
            name: 'inspect_page',
            arguments: <String, dynamic>{'url': url},
          ),
          MockTurn.text('coding + browser workflow complete'),
        ],
      );

      final events = await turnLoop(
        _context(<AgentTool<dynamic, dynamic>>[writeFile, inspectPage]),
        _config(),
        streamFn: provider.call,
      ).toList();

      expect(source.readAsStringSync(), 'void main() => print("e2e");');
      expect(inspectedTitle, 'Example Domain');
      expect(driver.openCalls, 1);
      expect(
        events.whereType<ToolExecutionEnd>().map((event) => event.isError),
        everyElement(isFalse),
      );
      expect(provider.callCount, 3);
    });

    test('the raw bridge boundary rejects a corrupted envelope', () async {
      final driver = MockBrowserDriver(
        policy: const MockScenarioPolicy.corruptBridge(
          reason: 'scripted corruption',
        ),
      );
      const url = 'https://example.test/bridge';
      driver.registerRoute(url);
      final tab = await driver.openTab(
        OpenTabIntent(url: url),
        ZfaContext.root(),
      );

      final messages = driver
          .watchRawBridgeMessages(tab.tabId, ZfaContext.root())
          .take(1)
          .toList();
      driver.simulateJsBridgeMessage(
        tab.tabId,
        RawBridgeProtocol.encode(sequence: 1, channel: 'title', payload: {}),
      );
      final wire = (await messages).single;

      final decoded = RawBridgeProtocol.decode(wire);
      expect(decoded, isA<BoundaryErr<Map<String, Object?>>>());
      final violations =
          (decoded as BoundaryErr<Map<String, Object?>>).violations;
      expect(
        violations.map((violation) => violation.path),
        contains('/${RawBridgeProtocol.schemaVersionKey}'),
      );
    });
  });

  group('full stack: corrupt LLM tool call crosses zorphy fromWire', () {
    test('pi loop receives a structured error, no side effect runs', () async {
      final executed = <SteerAgentIntent>[];
      final records = <ToolExecutionRecord>[];
      final bridge = PiToolWireBridge(
        sessionId: _sessionId,
        onToolExecution: records.add,
        tools: <PiWireTool>[
          PiWireTool.useCase<SteerAgentIntent>(
            name: 'steer_agent',
            description: 'Steer the running agent.',
            parameters: const <String, Object?>{
              'type': 'object',
              'properties': {
                'instruction': {'type': 'string'},
                'sessionId': {'type': 'string'},
                'turnIndex': {'type': 'integer'},
              },
            },
            intent: SteerAgentIntent.descriptor,
            execute: (intent, ctx) async {
              executed.add(intent);
              return Result<Object?, AppFailure>.ok('steered');
            },
          ),
        ],
      );

      final steerTool = _tool(
        'steer_agent',
        parameters: const <String, Object?>{
          'type': 'object',
          'properties': {
            'instruction': {'type': 'string'},
            'sessionId': {'type': 'string'},
            'turnIndex': {'type': 'integer'},
          },
        },
        run: (params) async {
          final result = await bridge.invoke(
            name: 'steer_agent',
            toolCallId: 'call-corrupt',
            arguments: params,
            context: ZfaContext.root(),
          );
          return result.content.whereType<TextBlock>().single.text;
        },
      );

      final provider = MockPiProvider(
        turns: <MockTurn>[
          MockTurn.toolCall(
            name: 'steer_agent',
            arguments: <String, dynamic>{
              'instruction': 42,
              'sessionId': _sessionId,
              'turnIndex': 1,
            },
          ),
          MockTurn.text('recovered'),
        ],
      );

      final events = await turnLoop(
        _context(<AgentTool<dynamic, dynamic>>[steerTool]),
        _config(),
        streamFn: provider.call,
      ).toList();

      expect(executed, isEmpty, reason: 'fromWire rejects before the effect');
      expect(records.single.isError, isTrue);
      final toolEnd = events.whereType<ToolExecutionEnd>().single;
      final message = (toolEnd.result as AgentToolResult<dynamic>).content
          .whereType<TextBlock>()
          .single
          .text;
      expect(message, contains('/instruction'));
      expect(message, contains('expected String'));
      expect(message, contains('42'));
    });
  });

  group('full stack: WAL crash recovery under ZfaSupervisor', () {
    test('a committed turn is journaled and never replayed', () async {
      final wal = File('${scratch.path}/wal.jsonl');
      final storage = _journal(wal);
      final store = _sessionStore();
      var turns = 0;
      Future<void> runTurn(Object input) async {
        turns++;
        await turnLoop(
          _context(const <AgentTool<dynamic, dynamic>>[]),
          _config(),
          streamFn: MockPiProvider(
            turns: <MockTurn>[MockTurn.text('turn done')],
          ).call,
        ).drain<void>();
      }

      final runner = _runner(store, journalStorage: storage, runTurn: runTurn);

      await runner.run('do the work');

      expect(wal.existsSync(), isTrue);
      expect(wal.readAsLinesSync(), isNotEmpty);
      expect(await storage.readUncommitted(), isEmpty);
      expect(runner.crashCount, 0);

      // A fresh runner over the same journal bytes sees nothing to replay.
      final reopened = _runner(
        store,
        journalStorage: _journal(wal),
        runTurn: runTurn,
      );
      expect(await reopened.recover(), 0);
      expect(turns, 1, reason: 'the committed turn body did not run again');
    });

    test(
      'a worker crash leaves the WAL fence for the restarted process',
      () async {
        final wal = File('${scratch.path}/wal-crash.jsonl');
        final store = _sessionStore();
        final first = _runner(
          store,
          journalStorage: _journal(wal),
          runTurn: (input) async {
            throw AppFailure.unexpected(message: 'worker crashed');
          },
        );

        await expectLater(
          first.run('crash'),
          throwsA(isA<InterruptedFailure>()),
        );
        expect(_crashCount(store), 1);
        expect(await _journal(wal).readUncommitted(), hasLength(1));

        // The process restarts: a fresh runner over the same wal.jsonl bytes.
        final reopened = _runner(store, journalStorage: _journal(wal));
        await expectLater(
          reopened.recover(),
          throwsA(isA<InterruptedFailure>()),
          reason: 'prompt_agent is replaySafe: false — the crash fence',
        );
        expect(_crashCount(store), 1, reason: 'crash telemetry survives');
      },
    );

    test('a replay-safe intent is recovered across a restart', () async {
      final wal = File('${scratch.path}/wal-replay.jsonl');
      final store = _sessionStore();
      var calls = 0;

      final first = _runner(store, journalStorage: _journal(wal));
      await expectLater(
        first.supervise(
          intentName: 'steer_agent',
          wirePayload: _steerPayload(),
          decodeIntent: _decodeSteer,
          sideEffect: (intent) async {
            calls++;
            throw AppFailure.unexpected(message: 'always crashes');
          },
        ),
        throwsA(isA<UnexpectedFailure>()),
      );
      expect(calls, 2, reason: 'initial run + one in-run recovery replay');
      expect(await _journal(wal).readUncommitted(), hasLength(1));

      final reopened = _runner(store, journalStorage: _journal(wal));
      expect(
        reopened.bind(
          intentName: 'steer_agent',
          decodeIntent: _decodeSteer,
          sideEffect: (intent) async {
            calls++;
          },
        ),
        isTrue,
      );
      expect(await reopened.recover(), 1);
      expect(calls, 3);
      expect(await _journal(wal).readUncommitted(), isEmpty);
      expect(_crashCount(store), 0);
    });

    test('the supervisor halts at restartLimit consecutive crashes', () async {
      final store = _sessionStore();
      final runner = _runner(
        store,
        journalStorage: _journal(File('${scratch.path}/wal-limit.jsonl')),
        runTurn: (input) async {
          throw AppFailure.unexpected(message: 'boom');
        },
      );

      for (var crash = 1; crash <= 4; crash++) {
        await expectLater(
          runner.run('turn $crash'),
          throwsA(isA<InterruptedFailure>()),
        );
        expect(_crashCount(store), crash);
      }
      await expectLater(
        runner.run('turn 5'),
        throwsA(
          isA<PolicyDeniedFailure>().having(
            (failure) => failure.code,
            'code',
            'restartLimit',
          ),
        ),
      );
      expect(_crashCount(store), 5);
    });
  });

  group('full stack: zuraffa_ui live-progress document', () {
    Map<String, Object?> readWorkspace() => (jsonDecode(
      File(
        '${_checkoutRoot().path}/lib/src/presentation/dynamic_ui/'
        'agent_workspace_screen.json',
      ).readAsStringSync(),
    ) as Map<String, Object?>);

    Map<String, Object?> timeline(Map<String, Object?> wire) {
      final root = wire['root'] as Map<String, Object?>;
      final body = root['body'] as Map<String, Object?>;
      for (final child in body['children'] as List<Object?>) {
        final node = child as Map<String, Object?>;
        if (node['contractId'] == 'agent.tools.card') {
          for (final nested in node['children'] as List<Object?>) {
            final timeline = nested as Map<String, Object?>;
            if (timeline['contractId'] == 'agent.tools.timeline') {
              return timeline;
            }
          }
        }
      }
      throw StateError('agent.tools.timeline not found');
    }

    test('the committed workspace passes the v8 boundary parser', () {
      final result = const UiScreenBoundaryParser().parse(readWorkspace());

      expect(result, isA<BoundaryOk<UiScreenDocument>>());
      final document = (result as BoundaryOk<UiScreenDocument>).value;
      expect(document.screenId, 'agent.workspace');
    });

    test('a live tool-timeline entry is accepted, a duplicate is rejected', () {
      final wire = readWorkspace();
      final entries = timeline(wire)['children'] as List<Object?>;

      // The entry a live run appends after a tool executes.
      entries.add(<String, Object?>{
        'nodeType': 'zfa_text_node',
        'contractId': 'agent.tools.timeline.entry.live',
        'text': 'write_file ok',
      });

      final accepted = const UiScreenBoundaryParser().parse(wire);
      expect(accepted, isA<BoundaryOk<UiScreenDocument>>());

      // A second entry reusing a contract id breaks the UI contract.
      entries.add(<String, Object?>{
        'nodeType': 'zfa_text_node',
        'contractId': 'agent.tools.timeline.entry.live',
        'text': 'duplicate',
      });
      final rejected = const UiScreenBoundaryParser().parse(wire);
      expect(rejected, isA<BoundaryErr<UiScreenDocument>>());
      final violations = (rejected as BoundaryErr<UiScreenDocument>).violations;
      expect(
        violations.map((violation) => violation.code),
        contains('duplicate_contract_id'),
      );
    });
  });
}
