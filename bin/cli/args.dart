// CLI argument parsing: the flag-aware tokenizer and its validation, plus the
// small per-flag readers the command handlers use.
part of '../zfa_agent.dart';

/// Parsed command line: the positional command and the flagged options.
final class _ParsedArgs {
  _ParsedArgs(this.positional, this.flags);

  /// Flags every command accepts.
  static const Set<String> _globalFlags = <String>{'help', 'h', 'version'};

  /// Flags that carry no value: bare means true, `=true|false` is explicit.
  static const Set<String> _booleanFlags = <String>{
    'help',
    'h',
    'version',
    'allow-remote',
  };

  /// The flags each command understands (plus [_globalFlags]).
  static const Map<String, Set<String>> _commandFlags = <String, Set<String>>{
    'run': <String>{'prompt', 'session'},
    'serve': <String>{
      'session',
      'host',
      'allow-remote',
      'port',
      'token',
      'max-clients',
    },
    'attach': <String>{
      'port',
      'host',
      'token',
      'entity',
      'client-id',
      'protocol',
      'count',
    },
    'version': <String>{},
    'help': <String>{},
  };

  final List<String> positional;
  final Map<String, String> flags;

  /// The command this invocation names, or null when it names none.
  String? get command => positional.isEmpty ? null : positional.first;

  bool get help => flags['help'] == 'true' || flags['h'] == 'true';

  bool get version => flags['version'] == 'true';

  /// Rejects flags the command does not understand and malformed booleans.
  void validate() {
    final command = this.command;
    final allowed = <String>{..._globalFlags, ...?_commandFlags[command]};
    for (final name in flags.keys) {
      if (!allowed.contains(name)) {
        throw ZfaAgentUsageException(
          command == null
              ? 'unknown flag "--$name"'
              : 'unknown flag "--$name" for command "$command"',
        );
      }
      if (_booleanFlags.contains(name)) {
        final value = flags[name]!;
        if (value != 'true' && value != 'false') {
          throw ZfaAgentUsageException(
            '--$name expects true or false, got "$value"',
          );
        }
      }
    }
  }

  static _ParsedArgs parse(List<String> args) {
    final positional = <String>[];
    final flags = <String, String>{};
    for (var i = 0; i < args.length; i++) {
      final arg = args[i];
      if (arg == '--') {
        positional.addAll(args.skip(i + 1));
        break;
      }
      if (arg == '-h') {
        flags['help'] = 'true';
        continue;
      }
      if (!arg.startsWith('--')) {
        positional.add(arg);
        continue;
      }
      final equals = arg.indexOf('=');
      if (equals >= 0) {
        flags[arg.substring(2, equals)] = arg.substring(equals + 1);
        continue;
      }
      final name = arg.substring(2);
      if (_booleanFlags.contains(name)) {
        // `--flag true|false` is the space form of `--flag=true|false`;
        // without this the value would be silently dropped as a positional.
        final next = i + 1 < args.length ? args[i + 1] : '';
        if (next == 'true' || next == 'false') {
          flags[name] = next;
          i++;
        } else {
          flags[name] = 'true';
        }
        continue;
      }
      if (i + 1 >= args.length) {
        throw ZfaAgentUsageException('missing value for --$name');
      }
      flags[name] = args[++i];
    }
    return _ParsedArgs(positional, flags);
  }
}

/// The daemon token: `--token` or `ZFA_AGENT_DAEMON_TOKEN`.
String _token(_ParsedArgs parsed) {
  final token =
      parsed.flags['token'] ?? Platform.environment['ZFA_AGENT_DAEMON_TOKEN'];
  if (token == null || token.isEmpty) {
    throw const ZfaAgentUsageException(
      'a daemon token is required: pass --token or set ZFA_AGENT_DAEMON_TOKEN',
    );
  }
  return token;
}

/// Reads an integer flag within [min]/[max], or answers null when absent.
int? _intFlag(_ParsedArgs parsed, String name, {int? min, int? max}) {
  final raw = parsed.flags[name];
  if (raw == null) return null;
  final value = int.tryParse(raw);
  if (value == null) {
    throw ZfaAgentUsageException('--$name expects an integer, got "$raw"');
  }
  if (min != null && value < min) {
    throw ZfaAgentUsageException('--$name must be at least $min, got $value');
  }
  if (max != null && value > max) {
    throw ZfaAgentUsageException('--$name must be at most $max, got $value');
  }
  return value;
}

/// The bind address from `--host` (default 127.0.0.1).
InternetAddress _addressFlag(_ParsedArgs parsed) {
  final raw = parsed.flags['host'] ?? '127.0.0.1';
  final address = InternetAddress.tryParse(raw);
  if (address == null) {
    throw ZfaAgentUsageException('--host expects an IP address, got "$raw"');
  }
  return address;
}
