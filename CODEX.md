# CODEX.md

SBA lives at the repository root. [SKILL.md](SKILL.md) owns the entry.

<!-- SELF_ROUTING_BLOCK_START -->
## Session Discipline

For inspections or work on SBA itself, match each new task by intent, `labels` and `trigger_examples` to exactly one route in `references/self-hosting-routing.yaml`. Use `inspect` for read-only investigation and `other` when unmatched. Follow only its `workflow`. Reuse current instructions and read only what the next decision needs. After compaction restore just the active workflow and relevant evidence.
<!-- SELF_ROUTING_BLOCK_END -->

## Conditional checks

- Only one clear read-only or fixed-contract maintenance action/check with no new desired behavior executes directly. For dependent work follow `templates/skill/workflows/task-execution.md`. For changes to user-visible behavior, a business flow/state or an external contract, also use `templates/skill/protocol-blocks/change-contract.md`. Keep `requirement-ready -> Task Anchor -> implementation-ready -> Native Plan -> mutation`. An incomplete Requirement returns current understanding, real risk/conflict, and the minimum normative question instead of a Plan.
- Run the compact Anchor Checkpoint before each main step. Present only useful alignment (do not repeat visible steps in chat). Use the user's natural language and explain internal terms in one plain sentence where used.
- For changes apply the highest path bucket in `references/protocols.md` § Task Closure Protocol, even for typos. Read-only work is exempt. Before requested commit/push/MR/deploy/publish enter `templates/skill/workflows/task-closure.md` and verify the requested artifact before completion.
- For template additions apply `templates/ANTI-TEMPLATES.md`. For principles, pitfalls and entry budgets consult the relevant section of `references/skill-design.md`.

## Codex-specific notes

- When executing `WORKFLOW.md` phases, prefer sequential edits over bulk rewrites — Codex's `apply_patch` works best on focused diffs.
- When modifying `templates/`, run `bash templates/skill/scripts/smoke-test.sh <test-name>` against a sample target before declaring completion.
