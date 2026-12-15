<!-- FITTED_START -->
# Apply and verify the refactor

1. Plan checks and work inline by default. Consider delegation only if allowed
   and at least five independent sites need one transformation. Require disjoint
   writes, explicit checks for two or more batches and concrete concurrent
   main-thread work that outweighs coordination, review and integration costs.
2. Use the fewest batches. Give each owner its files, change, forbidden edits
   and check. Keep shared files with one owner. Regenerate derived copies.
   Replan on overlap, missed sites or inconsistent variants.
3. Review each diff and acceptance check. Reject unrelated edits. Search the
   repository for the old pattern, verify consistency and run the smallest
   cross-batch regression. Workers return evidence and candidate lessons.
   The main agent closes the integrated change once.
<!-- FITTED_END -->

Before the first mutation apply [Change Discipline](../../rules/change-discipline.md).
Before dispatch use the [contract and Return Status](../subagent-orchestration.md).
Launch independent batches together and continue the named main-thread work.
Run [Task Closure](../task-closure.md) after integration.
