# Change-Managed Workflow

Use this for non-bug changes whose partial edits can drift: features, refactors, generated/copied files, shared configuration, or changes with derived targets. A feature or any request that adds or changes user-visible behavior, a business flow/state, or an external contract is Managed even when it sounds local: complete Requirement Definition, let [`task-execution.md`](task-execution.md) project its Task Anchor, bind the implementation through Steps 1-3, and only after `implementation-ready` derive the Native Plan before mutation. Other non-Simple changes use the same handoff; this workflow remains authoritative for domain order. Use [`subagent-auxiliary.md`](subagent-auxiliary.md) only for one admitted auxiliary workstream and [`refactor-fanout.md`](refactor-fanout.md) only for several independent usage batches.

Start without domain knowledge. An explicit business-rule request or a governing Requirement/Plan that already declares the applicable business-domain owner may activate `domain-routing.yaml` immediately after this workflow is selected; otherwise inspect the smallest source slice first and activate one domain only when an unresolved business decision appears. Read the governing Requirement and any consuming Plan directly; their existence alone does not activate a domain. Keywords alone do not activate a domain. Before the first mutation, read [`change-discipline.md`](../rules/change-discipline.md).

For a requirement-bearing behavior/contract change, always evaluate [`change-contract.md`](../protocol-blocks/change-contract.md). A clear source Requirement or explicit request may satisfy `requirement-ready` with zero questions; otherwise enter [`define-requirement.md`](define-requirement.md) internally and return only the minimum normative question. Never ask the user to re-route. Once ready, establish the Task Anchor and consume [`source-localization.md`](../protocol-blocks/source-localization.md). Steps 1-3 must bind the returned owner, Current -> Target, affected path, high-cost boundaries, and proof obligations. Only then mark `implementation-ready`, derive the Native Plan from the remaining steps, and permit mutation. For fixed-contract refactors or generated/copied changes, activate the contract only when desired outcome, authority, preservation, scope, or acceptance is not already fixed.

<!-- FITTED_START -->
## Steps

1. **Replay the Requirement and bound the owner region** — carry its Goal, acceptance, material Boundaries, authority, and preserved behavior.
   Resolve unclear outcomes or permissions before planning. Ask only about a
   remaining user decision. At `requirement-ready`, keep the goal, done
   conditions and boundaries in the Task Anchor.
2. Treat candidate modules as hypotheses. Trace current behavior from its
   source of truth to consumers, separating derived copies. Compare
   Current -> Target against the governing business rules when relevant.
3. **Map semantic fan-out** — name the invariant, each affected full/incremental/read/write path,
   generated artifact, registration, document, compatibility risk and check.
4. Once `implementation-ready`, derive the implementation Plan before editing.
5. To deliver the smallest semantically complete change, make one risk-sized change
   at a time. Preserve unrelated edits.
6. Use the owning generator to sync affected outputs. Verify requested and preserved
   cases with the cheapest sufficient fresh repository-owned fitted validation command. Report any
   unverified result. If the premise changes, recheck the owner or resolve
   the changed requirement before proceeding.
<!-- FITTED_END -->

For business-bearing work, record `business-model impact: unchanged / proposed change / unknown`.
A proposed type, flow, state, boundary or invariant change returns to Requirement Definition.
Apply the repair-depth rules in change discipline. Explicit stabilization constraints require disclosing unresolved structural work.

7. **Check drift** across all mapped targets, semantic paths, the user-confirmed Requirement mainline, and the Plan's technical decisions. If current or in-progress implementation diverges from desired meaning, invoke [`task-execution.md` § User Decision Drift Gate](task-execution.md#user-decision-drift-gate) immediately: pause the affected path, expose the gap/constraints/cost/risk, and obtain a user decision before continuing. If only a technical premise changes, rebind and revise the Plan. Do not silently fit the Requirement to existing code or wait until review/Closure.
8. Escalate validation only when concrete runtime or release risk requires more evidence.
9. **Run [Task Closure](task-closure.md)** once after the integrated change.

If templates, scaffolds, entry shells, or reusable project structure change, also follow [`edit-templates.md`](edit-templates.md). If this project has already activated an operation-permission model, apply its pre-operation classifier and closure check; the default scaffold assumes none.

## Completion Check

Scope, governing Requirement/mainline, applicable Plan technical decisions, any activated Change Contract, invariant, ownership/provenance, call chain, all semantic paths, fan-out targets, sync, resolved drift, targeted validation, and Task Closure are all accounted for without copying the complete shared protocols here.
