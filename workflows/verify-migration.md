# Verify the migration

After the merge, use the same target root, `UPSTREAM` and `NAME`.
Stop and resolve any failed check before claiming completion.

## Check selected structure

```bash
set -e
base="skills/$NAME"
checks="$base/scripts"
smoke="$checks/smoke-test.sh"
[[ -f "$smoke" ]] || smoke="$UPSTREAM/templates/skill/scripts/smoke-test.sh"
bash "$smoke" "$NAME" --phase 8 --workspace-root "$PWD"
if [[ -f "$base/routing.yaml" ]]; then
  bash "$checks/sync-routing.sh" "$NAME" --check
  health="$checks/route-health.sh"
  [[ -f "$health" ]] || health="$UPSTREAM/templates/skill/scripts/route-health.sh"
  bash "$health" "$base"
fi
for check in audit-orphans route-reachability; do
  if [[ -f "$checks/$check.sh" ]]; then
    (cd "$base" && bash "scripts/$check.sh")
  fi
done
```

Check trigger phrases against actual user language. Resolve or report weak
and overlapping routes. Smoke checks selected owners and rejects unresolved
`FILL:` and `FILLED:`. A pass does **not** prove that pre-existing user instructions survived.

## Reconcile source-to-destination evidence

For a genuinely empty source inventory, report that fact and skip the
manifest steps below. Still check task activation and discovery. Otherwise use a session file and keep original
sources readable until proof succeeds. The path is not a persistent downstream ledger.

```bash
MIGRATION_EVIDENCE_JSON="$(mktemp "${TMPDIR:-/tmp}/sba-migration-evidence.XXXXXX")"
```

Populate version 1 JSON using project-relative paths. Include snapshots under the
root for changed sources. Give each `inventory` item (`id`, `source`, `text`)
one disposition in `mappings` or `exclusions` by `inventory_id`. Exclusions
need a reason. Mappings need a destination, complete `activation_chain` and
mode `verbatim` or `rewrite`. For rewrites include `destination_text` and
`review`. Check meaning and authority yourself. The script checks presence,
chain links and evidence of review.

```bash
bash "$UPSTREAM/scripts/check-migration-evidence.sh" \
  --root "$PWD" --manifest "$MIGRATION_EVIDENCE_JSON"
```

Remove only your temporary evidence after review.

## Check activation and discovery

Trace an inspection and a changing task to confirm each instruction fires before the relevant action.
If an entry moved, replay discovery from every affected harness launch root,
including app subdirectories. Confirm prior shells, registrations and startup
hooks select the current owner and supply required context, or reconcile
unique instructions before retiring them. Check precedence. A successful
install or hook exit alone cannot establish discovery. Report live behavior
separately from structural checks.
