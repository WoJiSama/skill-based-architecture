# Receiving Code Review Workflow

Use this when acting on user, reviewer, PR/MR, or agent review feedback. Evaluating a critique and deciding to accept or push back is main-agent judgment; only an admitted mechanical recheck may use [`subagent-auxiliary.md`](subagent-auxiliary.md).

For Design-derived work, replay the governing Requirement Decision Context and the source Plan's relevant technical decisions before accepting a change; for business-bearing work, read the routed business rule. Purely technical Design-derived work consumes the Plan without requiring a business model.

<!-- FITTED_START -->
## Process

1. Read the whole review before acting on any item.
2. Restate each technical claim; clarify genuinely ambiguous feedback before editing.
3. Verify every claim against current code, behavior, and constraints. Reviewers can be wrong or stale.
4. Check whether the suggested change is warranted: inspect real usage and reject speculative “proper” implementations.
5. For accepted items, implement the smallest correction. For rejected items, state concrete evidence without defensiveness or performative agreement.
6. Re-run the affected checks and report evidence for each decision.
<!-- FITTED_END -->

Run [Task Closure](task-closure.md) if behavior changed.

Push back when feedback breaks a real case, misses a binding constraint, has no actual usage, or conflicts with an explicit user decision. If accepting feedback would change the confirmed product/business mainline, invoke [`task-execution.md` § User Decision Drift Gate](task-execution.md#user-decision-drift-gate): pause the affected path and ask the user immediately. Review owns this trigger and its acceptance check, not the gate's full evidence/decision procedure.

## Completion Check

- Whole review was read first.
- Every accepted/rejected item has code or runtime evidence.
- Relevant Requirement decisions and Plan technical choices were replayed; review-driven normative drift has an explicit user resolution.
- No praise/apology substituted for verification.
- Accepted changes were re-verified; rejected changes have concise evidence.
