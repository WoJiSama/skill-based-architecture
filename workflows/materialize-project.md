# Generate and merge the selected files

Enter after the [profile and decision gate](../WORKFLOW.md#quick-start).
Work in the target root using Bash and Python 3. Set `UPSTREAM` to SBA,
`NAME` to the kebab-case identifier and `SUMMARY` to a one-line description.

## Preview first

The generator stages and checks a temporary file map. It never overwrites existing project entry files.
Use this command for first generation. Do not copy the template tree.
Run both commands in the same Bash session or reconstruct the reviewed array.

```bash
plan=(bash "$UPSTREAM/scripts/scaffold-downstream.sh" --target "$PWD" --name "$NAME" --summary "$SUMMARY")
"${plan[@]}"
```

Compare creates, preserved entries, selected tasks and harnesses with the
profile. Stop on conflict. Use the [upgrade path](../WORKFLOW.md#upgrading-an-existing-downstream-project)
for an existing Skill. If detection misses a responsibility, append
`--evidence "$SESSION_JSON"` to the array with the complete reviewed selection
([example](../tests/context/measure.py)). Repeat preview whenever inputs change.
Apply only after review with the same arguments.

```bash
"${plan[@]}" --apply
```

## Merge before verification

1. For every `PRESERVE` row, reread the original. Keep a temporary source
   snapshot for proof before editing. Move durable clauses to their selected
   owners. Keep entry-specific instructions and integrate the matching
   bootstrap. Never replace a whole existing entry with a template.
2. Account for each inventoried clause once with its destination or explicit
   exclusion reason. Check applicability, exceptions and authority. Preserve
   every needed instruction on an actual task path before dropping a reread.
   Fill every `FILL:` with real project content. The generator resolves name
   and summary. Do not rename placeholders to bypass checks.
3. Keep the sole direct route in `SKILL.md`. It may point to one independent
   procedure. Where routing exists, edit
   `routing.yaml` for tasks and universal reads. Add a nonempty
   `domain-routing.yaml` only with the first business owner. Keep domain reads
   delayed. After either manifest or shell changes, regenerate marked blocks
   including Always Read and Common Tasks. Never edit those blocks by hand.

```bash
if [[ -f "skills/$NAME/routing.yaml" ]]; then
  bash "skills/$NAME/scripts/sync-routing.sh" "$NAME"
fi
```

After the merge, [verify the migration](verify-migration.md). On interruption
[resume from the first unverified item](../WORKFLOW.md#if-a-phase-crashes).
