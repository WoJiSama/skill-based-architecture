# CLAUDE.md

Use `skills/{{NAME}}/`. In multi-skill projects default to `primary: true` unless another description matches better.

<!-- external-fact: verified=2026-04-28 source=https://code.claude.com/docs/en/skills -->

Conflicts between loaded project instructions → formal docs in `skills/{{NAME}}/` win. This does not override Claude native skill name precedence: personal `~/.claude/skills/<same-name>` overrides project `.claude/skills/<same-name>`.

<always-applicable>

**Always Read**

<!-- ALWAYS_READ_START -->
- None by default.
<!-- ALWAYS_READ_END -->

**Request-clarity judgment** — vague wording is a signal, not an automatic blocker. Inspect read-only evidence first. Ask only for unresolved choices or authority. Verify scope before editing.
<!-- REQUEST_CLARITY_OWNER_START -->
See `skills/{{NAME}}/protocol-blocks/ambiguous-request-gate.md`.
<!-- REQUEST_CLARITY_OWNER_END -->

</always-applicable>

<task-routing>

<!-- ROUTING_BOOTSTRAP_START -->
For each new task, read `skills/{{NAME}}/routing.yaml` and honor `always_read`.
Match exactly one route by intent, `labels` and `trigger_examples` (fallback `other`).
Follow only its `workflow`. The task route does not preload knowledge.
Start with the smallest deciding evidence. Load rules and checks only when needed.
For an explicit business-rule request, a Plan naming its domain owner or an unresolved
business decision, consult optional `skills/{{NAME}}/domain-routing.yaml`.
Keywords identify candidates only. A Plan alone does not activate a domain.
Append one relevant owner by default and retain the task workflow.
<!-- ROUTING_BOOTSTRAP_END -->

</task-routing>

<!-- BEHAVIOR_BLOCK_START -->
- After compaction recover the current workflow and relevant evidence. Questions and diagnosis stay read-only. Preserve local instructions and stay within scope.
- Only one clear read-only or fixed-contract maintenance action runs directly. Changes to behavior, business flows/state or contracts require `requirement-ready -> Task Anchor -> implementation-ready -> Native Plan -> mutation`. If unclear, give the current understanding, risk and minimum open question before planning. Run the Anchor Checkpoint before each main step and do not repeat visible steps in chat. See `skills/{{NAME}}/workflows/task-execution.md` for managed work.
- Before any requested commit/push/MR/deploy/publish delivery or completing a change, follow `skills/{{NAME}}/workflows/task-closure.md`. `Ready for Delivery` still requires verified delivery when requested.
- When asked to record knowledge, keep project rules in `skills/{{NAME}}/` and personal preferences in agent memory.
<!-- BEHAVIOR_BLOCK_END -->
