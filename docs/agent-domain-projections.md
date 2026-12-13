# Agent domain projections

`AgentSessionDocument` and `ToolExecutionRecord` are **Zuraffa-owned reactive
projections**, not a second canonical transcript or session store.

pi owns the agent runtime and its canonical session state: the JSONL session
tree, the turn/event log, and every tool execution it drives. The entities in
`lib/src/domain/entities/` are derived views of that state:

- `AgentSessionDocument` projects one live session: its working directory,
  model and provider identity, the current `AgentRunPhase`, token counters,
  cost and crash count. Its `runPhase` union is a UI/reaction shape; pi remains
  the authority for what the session is actually doing.
- `ToolExecutionRecord` projects one tool call of a session, keyed by
  `(sessionId, toolCallId)`: the tool name, its arguments, its output and error
  flag. It is a read model built from pi's event stream, never a write target.
- `AgentTurnRecord`, `ToolApprovalPolicy` and `CompactionPolicy` are the same
  kind of derived vocabulary: a turn summary, an approval decision and a
  compaction strategy.

Rules that follow from this:

1. **Never write these projections back as the source of truth.** Rebuilding
   them from pi's canonical tree is always possible, and the rebuild wins.
2. **Pi stays the runtime authority.** A projection can be stale or absent; pi's
   session state cannot be. Do not make runtime decisions from a projection
   when the runtime already answered.
3. **Integration stays in `lib/src/pi_bridge/`.** These entities are plain
   Zorphy archetypes in `lib/src/domain/`; the code that maps pi events into
   them belongs to the bridge, so the upstream pi Dart port stays pure.
