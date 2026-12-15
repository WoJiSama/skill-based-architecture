---
name: skill-based-architecture
description: >
  This skill should be used when the user asks to "organize the project rules",
  "clean up scattered documentation", "把规则迁移到 skills 目录", "优化 skill 路由",
  "提高 description 命中率", or "减少薄壳重复维护".
  Activate when a SKILL.md is too large, rules are duplicated across agent entry
  files, task routing or trigger_examples miss natural user language, or
  templates / thin shells / validation scripts need drift-resistant maintenance.
---

# Skill-Based Architecture

For a requested migration of another project's rules, follow [Quick Start](WORKFLOW.md#quick-start). To update an existing installation, follow [Downstream upgrade](WORKFLOW.md#upgrading-an-existing-downstream-project). Preserve existing entries. A single `SKILL.md` can suffice.

## Session Discipline

For inspections or work on SBA itself, match each new task by intent, `labels` and `trigger_examples` to exactly one route in `references/self-hosting-routing.yaml`. Use `inspect` for read-only investigation and `other` when unmatched. Follow only its `workflow`. Reuse current instructions and read only what the next decision needs. After compaction restore just the active workflow and relevant evidence.

## When needed

- Before behavior changes or dependent work, follow [Task Execution](templates/skill/workflows/task-execution.md). For changes or requested delivery apply [Closure](references/protocols.md#task-closure-protocol). Pure read-only work is exempt.
- For structure, principles, pitfalls or content placement, consult [Skill Design](references/skill-design.md) and [Progressive Rigor](references/progressive-rigor.md).
- For specific decisions use the [reference index](REFERENCE.md), [template guide](TEMPLATES-GUIDE.md) or [examples](EXAMPLES.md). For multiple skills check [routing](references/multi-skill-routing.md) or [composition](references/skill-composition.md).
