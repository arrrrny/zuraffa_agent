/// The host half of the agent isolate split (ZAG-011, issue #215).
///
/// [AgentIsolateHost] lives in the main (UI/CLI) isolate. It owns the
/// read/projection [ZfaStore], spawns the worker isolate that hosts pi's
/// [Agent], dispatches commands over the control port, and applies the
/// `ZorphyPatch` frames the worker broadcasts over two [IsolateZfaLink]s.
///
/// Cancellation is the host's `ZfaContext`: cancelling
/// [ZfaContext.cancellation] sends the worker pi's own abort, and an elapsed
/// [ZfaContext.deadline] does the same on its timer. The worker isolate never
/// outlives the host: [close] sends the shutdown command and waits for the
/// worker to release its links.
library;

import 'dart:async';
import 'dart:isolate';

import 'package:pi/pi.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/entities/tool_execution_record/tool_execution_record.dart';
import '../observability/agent_xray.dart';
import 'agent_isolate_worker.dart';
import 'app_lifecycle.dart';

part 'agent_isolate_host/host.dart';
part 'agent_isolate_host/connection.dart';

/// Starts a worker isolate running [entryPoint] with [bootstrap].
///
/// Returns the spawned [Isolate] when one was created (so the host can watch
/// it for exit and errors), or `null` when the deployment runs the worker
/// in-process. The default is [Isolate.spawn].
typedef AgentIsolateSpawner = Future<Isolate?> Function(
  void Function(AgentIsolateBootstrap) entryPoint,
  AgentIsolateBootstrap bootstrap,
);

Future<Isolate?> _spawnIsolate(
  void Function(AgentIsolateBootstrap) entryPoint,
  AgentIsolateBootstrap bootstrap,
) =>
    // Paused until the host has registered its exit/error listeners: an
    // isolate that exits first never delivers its exit event, and the
    // handshake would await a worker that is already gone.
    Isolate.spawn(entryPoint, bootstrap, paused: true);
