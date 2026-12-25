/// The worker half of the agent isolate split (ZAG-011, issue #215).
///
/// pi owns the agent loop, so the loop runs in a dedicated background isolate
/// ([AgentIsolateWorker]) while the main isolate keeps the read/projection
/// [ZfaStore] and the UI. The two halves talk over:
///
/// - a **control** port pair for commands (prompt / steer / follow-up / abort /
///   shutdown) and lifecycle events (ready / started / completed / failed /
///   aborted / stopped), and
/// - two [IsolateZfaLink]s that carry `ZorphyPatch` frames for
///   [AgentSessionDocument] and [ToolExecutionRecord].
///
/// The worker hosts pi's [Agent] and projects its [AgentEvent]s with
/// [PiEventPatchProjector] into a worker-local [ZfaStore]; after every
/// projection it diffs the resulting rows against what it last sent and
/// broadcasts only the change as a patch. The host replica applies the same
/// patches in order, so both sides converge without the entity ever crossing
/// the boundary.
library;

import 'dart:async';
import 'dart:isolate';

import 'package:pi/pi.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/entities/tool_execution_record/tool_execution_record.dart';
import '../observability/agent_xray.dart';
import '../pi_bridge/pi_event_patch_projector.dart';

part 'agent_isolate_worker/worker.dart';
part 'agent_isolate_protocol.dart';
