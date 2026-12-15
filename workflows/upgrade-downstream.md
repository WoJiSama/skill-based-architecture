# Upgrade an Existing Downstream Project

When upstream adds new templates, hooks, protocol-blocks, scripts, or workflow improvements, existing downstream projects need an **agent-led upstream refresh** — not a full re-migration and not user-performed diffing.

A local `skills/<name>/workflows/update-upstream.md` owns an installed refresh.
When the project has no such procedure, inspect the current owners first.
Use the [upstream procedure](../templates/skill/workflows/update-upstream.md)
for the applicable comparison and verification steps. Preserve the chosen
project scope. Do not install a maintenance route just to perform a one-off
comparison.

A tracking project may have an internal `.upstream-sync` pointer. If no Git
baseline was available at generation time, review the first refresh before
recording a verified revision.

The upstream repo also carries `UPSTREAM-CHANGES.md`. During a refresh, the agent should read it from the cloned upstream repo to identify likely changed areas and intended downstream handling. The file is only a map: actual upstream/downstream diffs remain the source of truth, and downstream projects should not copy, create, or maintain their own version.

Upstream maintainers should run `bash scripts/check-upstream-changes.sh` before committing downstream-facing upstream changes. The check fails when watched files change without a same-diff `UPSTREAM-CHANGES.md` update; if the change has no downstream refresh impact, record that explicitly in `UPSTREAM-CHANGES.md`.

## Ownership Rules

- **Project-owned, never overwrite** — `rules/project-rules.md`, `rules/coding-standards.md`, `references/gotchas.md`, project-specific workflows, `SKILL.md` prose, `routing.yaml` trigger examples.
- **Mechanism-owned, agent may port changes** — `scripts/*.sh`, universal hooks, protocol-blocks, reusable workflow scaffolding, `conformance.yaml`. Still compare before editing; do not blind-copy over local changes.
- **Routed projects** — edit the local routing manifest and synchronize marked blocks with the owning script. Keep direct procedures in their project-owned `SKILL.md`.

## Agent Procedure

1. Inventory existing entries, project rules, fitted verification, and any vendor selection. Keep user changes intact.
2. Follow the [refresh procedure](../templates/skill/workflows/update-upstream.md) at one verified upstream revision. Compare both sides and patch only adopted responsibilities. Ask only when evidence cannot resolve a semantic conflict.
3. Before removing a legacy entry read, trace each decision-changing rule to a normal task path. Keep manual clauses outside generated blocks.
4. Run the checks for the selected owners. For a generated conformance declaration, compare the candidate from the current upstream renderer against the project's declared owners. Preserve custom assertions. A complete scaffold contract applies only to projects that adopted it.
5. Verify the affected tasks and report what changed, what stayed local, skipped items and gaps. Advance a tracking pointer only after the applicable checks pass.

## What NOT to do

- Quick Start rejects existing Skill directories. Resume unfinished migration or refresh the selected owners.
- Don't ask the user to manually diff upstream and downstream; the workflow exists so the agent does that work.
- Don't use whole-file replacement unless the target is missing or the agent verifies the local file is an unmodified old upstream template.
- Don't copy `UPSTREAM-CHANGES.md` into downstream projects; it is read only from the cloned upstream repo.
- Don't propagate experimental upstream additions or recreate deleted universal behavior bundles during migration — only the canonical clean state belongs downstream.
- Don't use absolute paths in subagent prompts when probing — they bypass `isolation: worktree` and leak writes back to main (see [`examples/behavior-failures.md`](../examples/behavior-failures.md)).

## Ongoing Maintenance

Use these mechanisms where the project adopted them. A small project can keep completion checks in its sole procedure.

1. **Self-evolution** — `task-closure.md` includes the after-action review scan and `update-rules.md` the recording / learn-from-mistakes steps, so the Agent proactively records new patterns, pitfalls, and conventions discovered during tasks. The sync trigger table itself is also a living document that grows as new mapping relationships are discovered. The review is lightweight, but it still happens before the task is considered done.
2. **Self-maintenance** — `maintain-docs.md` provides file health checks, split procedures, and merge procedures. Line counts are **signals, not commands** — exceeding a threshold triggers evaluation, not automatic action. Only split when the file genuinely covers separable topics; only merge when fragments genuinely belong together.

## Incremental Migration

Not every project can migrate all 9 phases in one pass. A phased approach:

1. **Round 1 — Structure + Rules**: create `skills/<name>/`, write `SKILL.md`, extract rules only.
2. **Round 2 — Workflows**: extract workflows; update `SKILL.md` task entries.
3. **Round 3 — References + Thin shells**: move references; convert root entries to thin shells.

Key principles:

- Each round should leave the project in a **working state** — no broken references.
- Old files can coexist temporarily; mark them with `<!-- MIGRATING: see skills/<name>/ -->` until fully moved.
- Don't block daily work for migration; migrate a file when you next need to edit it.
- After each round, run the Phase 8 checklist on the parts completed so far.
