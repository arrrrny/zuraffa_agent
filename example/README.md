# zuraffa_agent examples

## `complex_task.dart` — a full agent run

Gives the model four real tools (`bash`, `read`, `write`, `edit`) over a scratch
workspace and asks it to build, run, debug and document a small Dart program.
The example verifies the result itself (`dart run fizz.dart`) after the agent
finishes and exits non-zero if the agent left a failing program.

Any OpenAI-compatible endpoint works; the key is read from the environment and
never appears in the code:

```sh
LLM_BASE_URL=https://api.subq.ai/v1 \
LLM_MODEL=subq-savant-1.4 \
LLM_API_KEY=... \
dart run example/complex_task.dart
```

Set `KEEP_WORKSPACE=1` to keep the scratch directory after the run.

Note: the `bash` tool executes real shell commands in the scratch workspace.

## `migration_v7_to_v1.dart` — legacy data migration

Migrates a v7 JSONL session into a pi tree and projects it into a `ZfaStore`:

```sh
dart run example/migration_v7_to_v1.dart <legacy.jsonl> <pi-tree.jsonl>
```
