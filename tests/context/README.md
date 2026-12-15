# Instruction reading paths

[The baseline comparison](2026-12-15.md) records first reads, conditional
reads and recovery output. [The follow-up](2026-12-15-phases.md) measures
migration, refactoring and knowledge updates against `918ddcb`.

Run the same driver against two **trusted** SBA trees. It invokes each tree's
materializer in a fresh temporary project and runs its local SessionStart
scripts. A snapshot needs no Git metadata. The driver never invokes an agent,
commits, pushes or writes into either source tree.

```sh
python3 tests/context/measure.py
python3 tests/context/measure.py --root "$BEFORE" --json > /tmp/sba-before.json
python3 tests/context/measure.py --check --json > /tmp/sba-after.json
```

The default works offline with Python 3 and the materializer's shell tools.
To require exact per-document `o200k_base` counts, add `--tokens`. The runner
uses Python `tiktoken` with cached ranks or Node `js-tiktoken` available locally
(including via `NODE_PATH`). Without either, counts are `null` in JSON and
`n/a` in the table. Keep the driver, inputs and tokenizer fixed for comparisons.

## What each case counts

[The driver](measure.py) holds the exact eight Chinese prompts. T1–T7 enter a
single generated skill via `AGENTS.md`. The same `--evidence` input declares five
routes plus shared execution, closure, validation and external write needs.
T1 and T2 share both example phrases. Older generators may add default trigger
phrases for rows with only one example. T7 intentionally uses the fallback.

| Case | Intent and first procedure | Conditional branch measured |
|---|---|---|
| T1, T2 | Explain code or diagnose read-only via `inspect` | Stop after findings |
| T3, T4 | Fix a defect or add behavior via `fix-bug` or `change-managed` | Dependent implementation, change discipline, applicable project and coding rules, closure |
| T5 | Map a refactor via `refactor-fanout` | Apply and verify across sites, dependent implementation, change discipline, project and coding rules, closure |
| T6 | Decide whether to write via `update-rules` | Record and verify one documentation edit, change discipline, project rules and closure |
| T7 | Request commit and push via `other` | Dependent steps, change discipline, project authority and closure before delivery |
| T8 | Migrate rules via the self-hosting route `migrate-downstream` | Dependent work with execution and mutation guidance, generation, merge, verification and closure |
| S1, S2 | Replay T1 and T2 inside SBA | Select `inspect` when present, otherwise the historical `other` target |
| I8 | Replay T8 from the installed `SKILL.md` | Entry through profiling only |

`early` counts the entry, any explicit instruction to read the skill first,
the applicable manifest and selected workflow. Both migration entries count
the named Quick Start section and its mandatory project profile. Other reads
count entire documents. `conditional` models one stated branch after selection.
`total` adds those reads. T5 and T6 can stop after their first procedure.
Earlier snapshots have no separate write steps. The historical Quick Start
already includes generation and verification. The driver counts the new files
on the changing branch. Actual projects can stop earlier or load more evidence.
JSON includes paths, UTF-8 bytes, token sums, document reads, distinct files
and repeated reads of a path. Each task starts cold. Hook text is measured
separately for startup, clear and compact. A full copy of the skill overlaps
only if the agent also reads it. Missing adapters appear in `missing_hooks`.

`--check` enforces current entry, route, conditional link, completion and
recovery contracts. Omit it for historical measurements. The case mapping is
a fixture assumption. These numbers exclude prompts, project evidence and
tool output. They cannot establish actual agent route choice, tool calls,
latency, behavior, acceptance or delivery.
