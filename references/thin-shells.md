# Reference — Thin Shells & Harness Templates


## .cursor/skills/\<name\>/SKILL.md Registration Entry Template

**Cursor-facing registration entry.** This scaffold keeps the formal skill at `skills/<name>/` and creates `.cursor/skills/<name>/SKILL.md` as the Cursor-facing activation surface. Keep this file as a thin registration shell; rule and workflow bodies stay in the formal skill.

```md
---
name: <project-name>
description: >
  This skill should be used when the user asks to "<trigger phrase 1>",
  "<trigger phrase 2>", or "<trigger phrase 3>".
  (Must match formal skill's description.)
---

# <Project Name> (Cursor Entry)

## Quick Routing (survives context truncation for routed carriers)

Task routes live in `skills/<name>/routing.yaml` for routed carriers. A direct
carrier keeps its sole task route in `skills/<name>/SKILL.md`.

For every new task:
1. If `routing.yaml` exists, read it and match exactly one task route; if none matches, use `other`.
2. If it does not exist, follow the sole direct procedure in `SKILL.md`.
3. Follow only the selected/sole procedure; the task route does not preload knowledge.
4. Let the procedure inspect the smallest evidence that can decide the next action.
5. Evaluate optional `domain-routing.yaml` only for an explicit business-rule request, known owner, or evidence-backed unresolved business decision; keywords identify candidates only.
6. Load mutation, testing, managed-execution, and closure contracts only when their phase begins and their owner was admitted.
```

Only the full catalog and projects with a domain manifest include domain lookup guidance. Domain candidates stay out of the shell. Domain-free projects omit `domain-routing.yaml`; the first admitted business owner materializes it atomically. See [`business-global-model.md`](business-global-model.md#orthogonal-task-and-domain-routing).

**Why a bootstrap?** In long conversations, Cursor summarizes earlier context.
For routed carriers, instructions like "go read `skills/<name>/SKILL.md`" get
truncated; the bootstrap keeps the lookup rule in every emitted routed shell
while route data stays in one YAML manifest. A direct carrier needs no empty
manifest and uses its sole-procedure pointer.

## Common Thin Shell Body (routed carriers)

The entry in [AGENTS.md](../templates/shells/AGENTS.md) shows the shared
structure. For a new task, a routed shell goes directly to the project
manifest. Honor `always_read`, match one route and start with that workflow.
In a multi-skill project, use the primary skill unless another description
matches better. Respect the harness's native precedence.

Edit `routing.yaml` for data and `scripts/sync-routing.sh` for shared behavior.
The script updates only managed blocks. Existing shells opt into behavior
sync with `<!-- BEHAVIOR_BLOCK_START -->` and `<!-- BEHAVIOR_BLOCK_END -->`.
Preserve local text, including project-specific authority boundaries.

**Request-clarity judgment** — vague wording is a signal, not an automatic blocker.
Use bounded read-only project evidence to narrow the scope. Ask only for a
remaining choice about intent or authority. Do not mutate before the outcome is verifiable.

Before retiring a legacy instruction to read the full entry, trace every
decision-changing clause to its reader. Keep universal constraints in the
entry or the manifest's Always Read list. Connect conditional constraints to
the workflow that needs them. Keep direct projects on the sole `SKILL.md`
procedure. Check both a read-only request and a change through the actual
entry after the merge.

## XML-Tag Injection

The thin shells above wrap two sections in literal XML-style tags: `<always-applicable>…</always-applicable>` and `<task-routing>…</task-routing>`. This is intentional and **load-bearing**.

### Why

Plain markdown headings (`## Always Read`, `## Quick Routing`) are navigation landmarks — useful for a human reader, but they carry no structural boundary at the token level. When a harness runs `/compact` or client-side summarization, the heading can be merged into a summary alongside adjacent prose, and the model loses the cue that "everything under this heading is a hard constraint."

XML-style tags survive that compression better for three reasons:

1. **Discrete boundary** — `<always-applicable>` and `</always-applicable>` bracket the content; a summarizer either keeps the tags (and therefore the block) or drops them (conspicuously removing the section). Markdown headings lack that atomic feel.
2. **Pattern recognition** — LLMs are trained on XML-wrapped system prompts and tool schemas, so they treat tag-bounded regions as higher-precedence constraint blocks than free prose.
3. **Separation of constraint types** — two tags, two roles: always-applicable content runs on *every* task; task-routing content loads only after route match. Keeping them in separate blocks prevents the agent from treating the route manifest as a universal rule or the Always Read list as optional.

The pattern is adopted from [OpenSpec](https://github.com/Fission-AI/OpenSpec)'s `<context>` / `<rules>` injection approach, adapted to our routing-table model.

### The two tags we standardize on

| Tag | Wraps | Runs on |
|---|---|---|
| `<always-applicable>` | Always Read list + universal gates (request-clarity judgment, session discipline) | **Every task**, no match required |
| `<task-routing>` | Pointer to `routing.yaml` + route matching protocol | **Only the matched route**, task-dependent |

### Rules of use

- The tags are pseudo-XML literal text — not validated HTML. All harnesses in the compatibility table below preserve them as-is in the agent's context.
- **Do not nest** the two tags. They are siblings, not parent/child.
- **Do not reuse** the tag names for other purposes in the same file. The load-bearing role depends on the agent seeing them in exactly one context each.
- **Do not promote** content out of the tags without a replacement structural marker, or the compression-resistance benefit is lost.
- Tags take **no attributes** — just `<always-applicable>` and `</always-applicable>`.

### When NOT to use

- Thin shells under ~20 lines with a single routing line: tags add noise without protection.
- Skill files whose entire body is already short enough to fit under the 100-line SKILL.md budget *and* whose routing is under 5 rows: plain headings may be sufficient. Add tags when compression risk is real (long sessions, multi-skill repos, harness with aggressive summarization).
- A harness that strips `<` / `>` from model context — none of the harnesses in the compatibility table below do this, but test first if you add a new harness.

## Per-Tool Templates

Per-harness shell templates and the tool compatibility matrix moved to [per-tool-shells.md](per-tool-shells.md). Combine each template with the [Common Thin Shell Body](#common-thin-shell-body-routed-carriers) above.

## SessionStart Hook (Optional)

Native entries handle startup. After `/clear` or `/compact`, a SessionStart
hook can point to one recovery path. Reuse a known active workflow. If its
instructions were lost, follow the pointer and recover only necessary evidence.

The upstream ships a ready-to-copy SessionStart hook at [`templates/hooks/session-start`](../templates/hooks/session-start) plus two config shims:

- [`templates/hooks/hooks.json`](../templates/hooks/hooks.json) — Claude Code settings fragment; copy or merge into `.claude/settings.json`
- [`templates/hooks/hooks-cursor.json`](../templates/hooks/hooks-cursor.json) — Cursor config (same script, different env var)

The script branches on `$CLAUDE_HARNESS` / `$SESSION_HARNESS` and emits the JSON shape each harness expects:

| Harness | JSON shape |
|---|---|
| Claude Code | `{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":...}}` |
| Cursor | `{"additional_context": ...}` |
| Copilot CLI / Gemini / OpenCode | `{"additionalContext": ...}` |

Test the installed matcher and payload in each harness. The template resolves
`SKILL_ROUTER_PATH`, legacy `SKILL_PATH`, the conventional router, or a single
unambiguous skill. Ambiguity emits nothing. The payload includes only a short
hint and the selected path. Pin an explicit path for multi-skill projects.

Long workflows can also install [`templates/hooks/workflow-state`](../templates/hooks/workflow-state). It reads `.skill-workflow-state` and injects only the matching `[workflow-state:*]` block from the active workflow, so `/compact` recovery keeps the current phase without replaying the full plan directory.

## Context Hygiene Playbook

Context-window management is a **user** skill, not only an agent skill. Skills and XML-tag injection raise the odds that the agent follows routing, but they cannot fix a session that has already drifted. Use this playbook to spot drift early and reset cleanly.

### When to `/clear` before a new task

The decision is cheaper than it feels: re-reading a few files costs seconds, but carrying stale context costs hours of wrong-direction work.

| Last task | New task | Action |
|---|---|---|
| Bug fix in `src/auth` | New feature in `src/auth` | **Keep** — file state, imports, related errors still relevant |
| Bug fix in `src/auth` | Unrelated refactor in `src/billing` | **/clear** — auth context is dead weight; will hallucinate imports |
| Planning/brainstorm (no edits) | First implementation pass | **Keep** — planning *is* the scaffold for the edits |
| Implementation pass done | Review/refinement of those edits | **Keep** — diff context is needed |
| Any finished task | Any unrelated task | **/clear** — old file reads and errors will bias the next task |

**Rule of thumb**: if the new task matches a **different route** in `routing.yaml`, `/clear`. Same route → keep.

### Diagnosing "is my skill actually loaded?"

This is two questions the user should separate:

1. **Did the client put the file into the context window?** — a *client* question, not a model question.
2. **Did the model actually follow what was in the file?** — a *model* question that only matters if #1 is yes.

The wrong diagnosis wastes hours. Check #1 first.

| Harness | How to inspect loaded memory files |
|---|---|
| Claude Code | `/context` — shows Memory files; look for `CLAUDE.md` in the list |
| Cursor | Agent side panel → Context inspector (or check which `.mdc` rules have `alwaysApply: true` applied) |
| Codex CLI | Check `.codex/` discovery output at session start |
| Gemini CLI | Run with `--debug`; `GEMINI.md` load status prints at startup |
| Other | Consult the harness's documentation for "context inspection" or "loaded rules" |

**If the shell file is missing from the loaded list**: discovery failure. Check case-sensitive filename, harness config (e.g. `.gemini/settings.json` `context.fileName`), then restart the session.

**If the shell file is loaded but the agent still ignores it**: compliance failure. Don't /clear immediately — it erases diagnostic value. First try:
1. *"Read `routing.yaml`, name the exact route and workflow selected for this task."* — forces the agent to show its canonical routing view.
2. *"This task maps to `<route>`. Re-read that route's workflow, then proceed."* — steers without resetting.
3. If the skill relies on XML-tag injection, check whether the literal strings `<always-applicable>` / `<task-routing>` still appear in the context inspector — if summarization stripped them, the tags lost their load-bearing role and `/clear` + SessionStart hook reload is the only fix.

### Manual nudges when the agent routes wrong

Drop-in phrases for when the agent picks the wrong workflow, invents a file, or skips re-reading:

- **"Re-read `routing.yaml` and follow the route for `<task type>`."** — resets the router without a full /clear.
- **"Before continuing, confirm the selected route id and workflow from `routing.yaml`."** — forces the agent to announce canonical routing before acting.
- **"You read those files earlier. Context may have compressed — re-read `<file>` before this step."** — explicit permission for re-reads, matching the Session Discipline principle in `SKILL.md`.
- **"Stop. This is a `<Lite|Folder-light|Full>` scope — don't expand beyond it."** — when the agent starts adding structure you didn't ask for (see Progressive Rigor in `SKILL.md`).

### Long-session hygiene

For sessions longer than ~2 hours of active editing:

1. **Checkpoint every ~30 minutes** — ask the agent for a one-sentence summary of completed work. This gives you a clean `/clear` boundary when needed.
2. **Watch for routing blur** — if the agent cites file paths not in `routing.yaml`, proposes fixes that contradict known gotchas, or stops quoting `✓ Check:` sentences when closing tasks: context has compressed. Nudge with a re-read phrase; if two or more of these trigger, `/clear` is non-negotiable.
3. **After `/compact`** — an installed SessionStart hook can suggest a recovery path. Check the current edit state. Remind the agent of current file state in one short message before the next edit.
4. **Before any requested commit/push/MR/deploy delivery** — enter the Task Closure Protocol. `Ready for Delivery` is not completion. Verify the requested artifact after the authorized handoff.
