/// One pi turn as a kernel stream use case (issue #279).
///
/// The stream counterpart of [PromptAgentUseCase]: the same
/// [PromptAgentIntent] starts the turn, but instead of projecting the final
/// document it yields pi's own [AgentEvent]s as they arrive, so a UI can render
/// thinking/tool deltas without polling the store.
///
/// It extends the kernel's [ZfaStreamUseCase] directly. `zfa make` emits a
/// `kind: watch` use case as a stub body (the ephemeral phase grammar only
/// wires one `Result`-returning port call), and this repo never hand-edits
/// generated output, so the stream archetype is subclassed here exactly as the
/// generator's `kind: watch` shape would.
library;

import 'dart:async';

import 'package:pi/pi.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../intents/agent_turn_intent.dart';

/// Streams pi's events while one prompt turn runs.
///
/// The kernel [ZfaStreamUseCase] re-checks the context before every emission
/// and on cancellation, so a cancelled turn ends with a typed error instead of
/// emitting more. Cancelling the subscription aborts pi, so the turn does not
/// keep running behind a closed stream.
final class StreamAgentEventsUseCase
    extends ZfaStreamUseCase<PromptAgentIntent, AgentEvent> {
  /// Creates the use case over [agent].
  const StreamAgentEventsUseCase({required this.agent});

  /// The pi agent whose events (and turn) this use case drives.
  final Agent agent;

  @override
  Stream<AgentEvent> execute(PromptAgentIntent intent, ZfaContext ctx) {
    late final StreamController<AgentEvent> controller;
    void Function()? unsubscribe;
    var closed = false;

    Future<void> close() async {
      if (closed) return;
      closed = true;
      unsubscribe?.call();
      unsubscribe = null;
      await controller.close();
    }

    controller = StreamController<AgentEvent>(
      onListen: () {
        unsubscribe = agent.subscribe(controller.add);
        agent
            .prompt(intent.prompt)
            .then(
              (_) => close(),
              onError: (Object error, StackTrace stackTrace) async {
                if (!controller.isClosed) {
                  controller.addError(error, stackTrace);
                }
                await close();
              },
            );
      },
      onCancel: () {
        if (closed) return;
        closed = true;
        unsubscribe?.call();
        unsubscribe = null;
        agent.abort();
        // End the controller's lifecycle too: a cancelled subscription is
        // unlistened, so a later `addError` would be dropped and
        // `controller.done` would never complete.
        unawaited(controller.close());
      },
    );
    return controller.stream;
  }
}
