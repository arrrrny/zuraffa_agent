// The `zrf` help text.
part of '../zfa_agent.dart';

String _usage(String version) =>
    '''
zrf $version

Usage: zrf <command> [options]

Commands:
  run     One-shot agent run.
          --prompt <text>   The prompt to run (required).
          --session <id>    Session identity (default: default).

  serve   Background daemon exposing the live session.
          --session <id>    Session identity (default: default).
          --host <ip>       Bind address (default: 127.0.0.1).
          --allow-remote[=true|false]
                            Permit a non-loopback --host (the token is
                            sent in cleartext without TLS).
          --port <n>        Bind port 0..65535 (default: 0, ephemeral).
          --token <t>       Daemon token (or ZFA_AGENT_DAEMON_TOKEN).
          --max-clients <n> Concurrent attach cap, at least 1 (default: 16).

  attach  Attach to a running daemon over SocketZfaLink.
          --port <n>        Daemon port 1..65535 (required).
          --host <ip>       Daemon address (default: 127.0.0.1).
          --token <t>       Daemon token (or ZFA_AGENT_DAEMON_TOKEN).
          --entity <e>      session | tool (default: session).
          --client-id <id>  Reconnect as an existing client.
          --protocol <n>    Override the protocol version (drift check).
          --count <n>       Detach after n patches, at least 1.

  version Print the CLI version.
  --version
          Print the CLI version (same as `version`).
  help    Print this help.

Exit codes: 0 success, 1 failure, 2 usage, 3 drift, 4 session lock,
130 cancelled (shutdown request).
''';
