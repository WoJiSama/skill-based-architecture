# Migration Workflow

## Quick Start

For an ordinary request such as `用 SBA 整理这个项目的规则`, the agent chooses the
smallest structure supported by evidence. Open each step only when reached.

1. Begin with a read-only code/config/rule scan using the [project profile](templates/skill/workflows/profile-project.md).
   Reuse its inventory throughout. For an interrupted migration,
   [resume](#if-a-phase-crashes). For an existing installation, follow the
   [upgrade path](#upgrading-an-existing-downstream-project).
2. Ask only when evidence cannot resolve a normative product/business decision,
   permission, supported scope, preserved behavior or acceptance choice that
   affects the result. Present the working conclusion for correction.
   If it conflicts with a confirmed decision, pause and consult the
   [User Decision Drift Gate](templates/skill/workflows/task-execution.md#user-decision-drift-gate).
3. Once the profile and decisions are ready, continue directly to preview and apply
   via [generation and merge](workflows/materialize-project.md). For scattered
   sources needing staged review or pressure testing, use the
   [nine-phase procedure](workflows/full-migration.md) with the same profile.
4. After merging, [verify structure, preserved meaning and activation](workflows/verify-migration.md).
   Report remaining gaps separately from verified results.

## If a Phase Crashes

The scaffold command rolls back paths it created when apply itself fails. If interruption happens later during Agent-led content migration, do not rerun the scaffold over the existing skill: inspect `git status --short`, compare the current source-instruction inventory with migrated destinations, and resume from the first unverified item. Existing entry files preserved by the scaffold remain the recovery source until their semantic merge is verified.

Use the [verification command](workflows/verify-migration.md) with `--phase N` to verify a materialized phase before moving on. A Single-file result may pass without Full-only phases or files; a complete scaffold remains strict for every owner it materializes. For Phase 9, use the [live pressure-test criteria](workflows/full-migration.md#phase-9-pressure-test-the-skill).
When Closure pressure applies, attest at least one entry in its Rationalizations
to Reject table from a real pressure test. Report missing proof honestly.
Otherwise use the project's own natural-language journey.

## Upgrading an Existing Downstream Project

When upstream releases new templates, hooks, scripts, or workflow improvements,
do **not** re-migrate. Use the agent-led upstream refresh path documented at
[`templates/skill/workflows/update-upstream.md`](templates/skill/workflows/update-upstream.md).
The user just says "上游项目更新了,帮我更新一下" or "update from upstream",
and the agent follows the downstream `skills/<name>/workflows/update-upstream.md`
owner only when that maintenance route was actually materialized. For a
partial migration or a project without that route, use the
[downstream ownership and incremental migration guide](workflows/upgrade-downstream.md)
to identify the local selection before applying any upstream changes.
