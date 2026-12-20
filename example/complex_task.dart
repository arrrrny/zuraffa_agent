// A full agent run: the model builds, debugs and proves a small Dart program
// using real tools (bash, read, write, edit) in a scratch workspace.
//
// Requires an OpenAI-compatible endpoint:
//
//   LLM_BASE_URL=https://api.subq.ai/v1 \
//   LLM_MODEL=subq-savant-1.4 \
//   LLM_API_KEY=... \
//   dart run example/complex_task.dart
//
// Set KEEP_WORKSPACE=1 to keep the scratch directory after the run.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

const String _task = '''
Build and prove a small Dart program in this workspace.

1. Create fizz.dart with:
   - String fizz(int n): 'Fizz' for multiples of 3, 'Buzz' for multiples of 5,
     'FizzBuzz' for multiples of both, otherwise the number as a string.
   - a main() that checks 1..20 against the expected values and, on any
     mismatch, prints the mismatch and exits with code 1; when everything
     matches it prints 'all checks passed' and exits 0.
2. Run `dart run fizz.dart` with the bash tool.
3. If it fails, read the file, fix it with the edit tool, and run it again.
4. Keep going until it exits 0.
5. Write a README.md in the workspace describing the program, then run
   `cat README.md`.
6. Report the final output of the program.
''';

Future<void> main() async {
  final baseUrl = _env('LLM_BASE_URL');
  final modelId = _env('LLM_MODEL');
  final apiKey = _env('LLM_API_KEY');
  if (baseUrl == null || modelId == null || apiKey == null) {
    stderr.writeln(
      'Set LLM_BASE_URL, LLM_MODEL and LLM_API_KEY (any OpenAI-compatible '
      'endpoint).\n'
      'Example:\n'
      '  LLM_BASE_URL=https://api.subq.ai/v1 LLM_MODEL=subq-savant-1.4 '
      'LLM_API_KEY=... dart run example/complex_task.dart',
    );
    exitCode = 64;
    return;
  }

  final workspace = await Directory.systemTemp.createTemp('zuraffa-example-');
  stdout.writeln('workspace: ${workspace.path}\n');
  try {
    final agent = _buildAgent(
      baseUrl: baseUrl,
      modelId: modelId,
      apiKey: apiKey,
      workspace: workspace,
    );
    final unsubscribe = agent.subscribe(_printEvent);
    try {
      await agent.prompt(_task);
    } finally {
      unsubscribe();
    }
    await _verify(workspace);
  } finally {
    if (Platform.environment['KEEP_WORKSPACE'] == '1') {
      stdout.writeln('\nworkspace kept at ${workspace.path}');
    } else {
      await workspace.delete(recursive: true);
    }
  }
}

Agent _buildAgent({
  required String baseUrl,
  required String modelId,
  required String apiKey,
  required Directory workspace,
}) {
  final bridge = PiToolWireBridge(
    tools: BuiltinPiUseCaseTools.all(
      execute: (tool, arguments, ctx) => _execute(tool, arguments, workspace),
    ),
    sessionId: 'example',
    approvalPort: InMemoryAgentApprovalPort(),
  );
  return Agent(
    model: Model(
      provider: 'example',
      modelId: modelId,
      contextWindow: 128000,
      baseUrl: baseUrl,
    ),
    systemPrompt:
        'You are a coding agent working inside one scratch workspace. '
        'Use the tools to inspect, write and run code. After every command, '
        'read its output before deciding what to do next. Keep working until '
        'the program passes its own checks.',
    tools: [
      for (final wire in bridge.tools)
        AgentTool<dynamic, dynamic>(
          name: wire.name,
          description: wire.description,
          parameters: wire.parameters,
          execute: (toolCallId, params, {onUpdate, isAborted}) => bridge.invoke(
            name: wire.name,
            toolCallId: toolCallId,
            arguments: params,
            context: ZfaContext.root(),
          ),
        ),
    ],
    getApiKey: (_) async => apiKey,
  );
}

Future<Result<Object?, AppFailure>> _execute(
  String tool,
  Map<String, Object?> arguments,
  Directory workspace,
) async {
  try {
    switch (tool) {
      case BuiltinPiUseCaseTools.bash:
        final command = arguments['command'] as String;
        final seconds = (arguments['timeout'] as num?)?.toInt() ?? 120;
        final process = await Process.start(
          'bash',
          ['-c', command],
          workingDirectory: workspace.path,
          includeParentEnvironment: false,
          environment: {
            'PATH': Platform.environment['PATH'] ?? '/usr/bin:/bin',
            'HOME': workspace.path,
            'TMPDIR': workspace.path,
          },
        );
        final out = StringBuffer();
        final err = StringBuffer();
        final outSub = process.stdout.transform(utf8.decoder).listen(out.write);
        final errSub = process.stderr.transform(utf8.decoder).listen(err.write);
        var timedOut = false;
        final rc = await process.exitCode.timeout(
          Duration(seconds: seconds),
          onTimeout: () {
            timedOut = true;
            process.kill(ProcessSignal.sigkill);
            return -1;
          },
        );
        await Future.wait([outSub.asFuture<void>(), errSub.asFuture<void>()])
            .timeout(
              const Duration(seconds: 5),
              onTimeout: () {
                unawaited(outSub.cancel());
                unawaited(errSub.cancel());
                return const <void>[];
              },
            );
        final output = '$out$err'.trim();
        return _ok(
          'exit $rc${timedOut ? ' (timed out after ${seconds}s)' : ''}'
          '${output.isEmpty ? '' : '\n$output'}',
        );
      case BuiltinPiUseCaseTools.read:
        final file = _workspaceFile(workspace, arguments['path'] as String);
        if (!await file.exists()) return _ok('error: ${file.path} not found');
        final lines = await file.readAsLines();
        final offset = (arguments['offset'] as int?) ?? 1;
        final limit = (arguments['limit'] as int?) ?? 200;
        return _ok(lines.skip(offset - 1).take(limit).join('\n'));
      case BuiltinPiUseCaseTools.write:
        final file = _workspaceFile(workspace, arguments['path'] as String);
        final content = arguments['content'] as String;
        await file.parent.create(recursive: true);
        await file.writeAsString(content);
        return _ok('wrote ${file.path} (${content.length} chars)');
      case BuiltinPiUseCaseTools.edit:
        final file = _workspaceFile(workspace, arguments['path'] as String);
        final oldText = arguments['oldString'] as String;
        final newText = arguments['newString'] as String;
        final content = await file.readAsString();
        if (!content.contains(oldText)) {
          return _ok('error: oldString not found in ${file.path}');
        }
        await file.writeAsString(content.replaceFirst(oldText, newText));
        return _ok('edited ${file.path}');
      default:
        return _err('tool "$tool" is not mounted by this example');
    }
  } on Object catch (error) {
    return _err('$error');
  }
}

File _workspaceFile(Directory workspace, String path) {
  final root = _normalized(workspace.absolute.path);
  final target = _normalized(path.startsWith('/') ? path : '$root/$path');
  if (target != root && !target.startsWith('$root/')) {
    throw ArgumentError.value(path, 'path', 'escapes the workspace');
  }
  final realRoot = _realPath(root);
  final realTarget = _realPath(target);
  if (realTarget != realRoot && !realTarget.startsWith('$realRoot/')) {
    throw ArgumentError.value(path, 'path', 'escapes the workspace');
  }
  return File(target);
}

String _normalized(String path) => Uri.file(path).normalizePath().toFilePath();

/// Resolves symlinks in the longest existing prefix of [path]; the
/// not-yet-existing tail is appended unchanged.
String _realPath(String path) {
  final normalized = _normalized(path);
  var existing = normalized;
  final tail = <String>[];
  while (FileSystemEntity.typeSync(existing, followLinks: false) ==
      FileSystemEntityType.notFound) {
    final parent = File(existing).parent.path;
    if (parent == existing) return normalized;
    tail.insert(0, existing.substring(parent.length + 1));
    existing = parent;
  }
  var resolved = _normalized(File(existing).resolveSymbolicLinksSync());
  for (final segment in tail) {
    resolved = _normalized('$resolved/$segment');
  }
  return resolved;
}

Result<Object?, AppFailure> _ok(String message) =>
    Result<Object?, AppFailure>.ok(message);

Result<Object?, AppFailure> _err(String message) =>
    Result<Object?, AppFailure>.err(AppFailure.policyDenied(message: message));

String? _env(String name) {
  final value = Platform.environment[name];
  return value == null || value.isEmpty ? null : value;
}

var _streamed = '';

void _printEvent(AgentEvent event) {
  switch (event) {
    case MessageUpdate(message: AssistantMessage message):
      final text = message.text;
      if (text.startsWith(_streamed) && text.length > _streamed.length) {
        stdout.write(text.substring(_streamed.length));
      } else if (text.isNotEmpty && text != _streamed) {
        stdout.write('\n$text');
      }
      _streamed = text;
    case MessageEnd(message: AssistantMessage message):
      if (message.text.length > _streamed.length) {
        stdout.write(message.text.substring(_streamed.length));
      }
      _streamed = '';
      stdout.writeln();
    case ToolExecutionStart(:final toolName, :final args):
      stdout.writeln('\n> $toolName ${args.isEmpty ? '' : args}');
    case ToolExecutionEnd(:final toolName, :final result, :final isError):
      stdout.writeln(
        '  $toolName -> ${_clip(_resultText(result))}'
        '${isError ? ' [error]' : ''}',
      );
    default:
      break;
  }
}

String _resultText(Object? result) {
  if (result is AgentToolResult<dynamic>) {
    return result.content
        .whereType<TextBlock>()
        .map((block) => block.text)
        .join('\n');
  }
  return '$result';
}

String _clip(String text, {int limit = 400}) {
  final flat = text.trim();
  return flat.length <= limit ? flat : '${flat.substring(0, limit)}…';
}

Future<void> _verify(Directory workspace) async {
  stdout.writeln('\n=== verification ===');
  final program = File('${workspace.path}/fizz.dart');
  if (!await program.exists()) {
    stderr.writeln('fizz.dart was never created');
    exitCode = 1;
    return;
  }
  final result = await Process.run('dart', [
    'run',
    'fizz.dart',
  ], workingDirectory: workspace.path);
  stdout.writeln('dart run fizz.dart -> exit ${result.exitCode}');
  final output = '${result.stdout}${result.stderr}';
  stdout.write(output);
  if (result.exitCode != 0 || !output.contains('all checks passed')) {
    stderr.writeln('\nthe program the agent left does not pass');
    exitCode = 1;
  }
}
