#!/usr/bin/env python3
"""Exercise actual Quick Start preview, generated owners and failed writes."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = "scripts/scaffold-downstream.sh"
SKILL = "skills/sample"


def evidence(*ids, **pressures):
    return {"version": 1, "tasks": [{"id": key, "trigger_examples": [f"request {key}"]}
                                   for key in ids], "maintenance_pressure": pressures}


def snapshot(root):
    return {path.relative_to(root).as_posix():
            os.readlink(path) if path.is_symlink() else path.read_bytes() if path.is_file() else None
            for path in root.rglob("*")}


def reachable(path):
    seen, pending = set(), [path]
    while pending:
        source = pending.pop().resolve()
        if source in seen:
            continue
        seen.add(source)
        for target in re.findall(r"\]\(([^) #]+)", source.read_text()):
            if "://" not in target:
                pending.append(source.parent / target)
    return seen


class Generation(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name).resolve()
        self.env = dict(os.environ)
        for key in ("SBA_HARNESS", "SESSION_HARNESS", "SBA_MATERIALIZATION_EVIDENCE"):
            self.env.pop(key, None)
        self.root = ROOT

    def project(self, **files):
        self.project_dir = Path(tempfile.mkdtemp(prefix="project ", dir=self.tmp))
        self.skill = self.project_dir / SKILL
        for name, body in files.items():
            path = self.project_dir / name
            path.parent.mkdir(exist_ok=True, parents=True)
            path.write_text(body)

    def run_scaffold(self, data=None, apply=False, ok=True):
        command = ["bash", str(self.root / SCRIPT), "--target", str(self.project_dir),
                   "--name", "sample", "--summary", "Local project with 中文 and R&D"]
        if data is not None:
            manifest = self.tmp / "session.json"
            manifest.write_text(json.dumps(data))
            command.extend(["--evidence", str(manifest)])
        if apply:
            command.append("--apply")
        run = subprocess.run(command, env=self.env, cwd=self.project_dir, text=True,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.assertEqual(run.returncode == 0, ok, run.stdout)
        return run.stdout

    def journey(self, data=None):
        before = snapshot(self.project_dir)
        preview = self.run_scaffold(data)
        self.assertEqual(snapshot(self.project_dir), before)
        applied = self.run_scaffold(data, apply=True)
        after = snapshot(self.project_dir)
        self.assertEqual({f: after[f] for f in before}, before)
        rows = re.findall("^CREATE: (.+)$", preview, re.M)
        self.assertEqual(rows, re.findall("^CREATE: (.+)$", applied, re.M))
        self.assertCountEqual(rows, [p for p in after if p not in before and after[p] is not None])
        return applied

    def assert_rules(self, start):
        active = reachable(self.skill / start)
        for rule in ("project-rules.md", "coding-standards.md"):
            self.assertIn(self.skill / "rules" / rule, active)
        self.assertIn("obtain explicit authorization", (self.skill / "rules/project-rules.md").read_text())

    def test_authority_paths_across_task_counts(self):
        for count in range(1, 4):
            with self.subTest(count=count):
                self.project()
                ids = ("fix-bug", "change-managed", "custom-task")[:count]
                self.journey(evidence(*ids, external_writes=True))
                for task in ids if count > 1 else ["project-task"]:
                    self.assert_rules(f"workflows/{task}.md")
                for path in ("references/gotchas.md", "scripts/smoke-test.sh",
                             "workflows/task-execution.md", "workflows/task-closure.md"):
                    self.assertFalse((self.skill / path).exists(), path)

    def test_rules_without_procedure(self):
        for source in ("Text.\n" * 60, "Database configuration.\n"):
            with self.subTest(source=source[:8]):
                self.project(**{"README.md": source})
                self.journey()
                self.assertFalse((self.skill / "workflows").exists())
                self.assertNotIn("workflows/", (self.skill / "SKILL.md").read_text())
                self.assertIn(self.skill / "rules/coding-standards.md", reachable(self.skill / "SKILL.md"))
                if source.startswith("Database"):
                    self.assert_rules("SKILL.md")

    def test_weak_titles_and_real_procedures(self):
        self.project(**{"README.md": "# CSS\n## Feature flags\n## Design tokens\n## Preview\n"})
        self.assertIn("recurring_signals=0", self.journey())
        self.assertFalse((self.skill / "workflows").exists())
        self.project(**{"AGENTS.md": "## Inspect code\n## Fix bug\n## Add feature\n## Refactor\n"})
        self.journey()
        for name in ("inspect", "fix-bug", "change-managed", "refactor-fanout"):
            self.assertTrue((self.skill / f"workflows/{name}.md").is_file(), name)
        for name in ("task-execution", "task-closure"):
            self.assertFalse((self.skill / f"workflows/{name}.md").exists())

    def test_trigger_examples_and_selected_procedures(self):
        self.project()
        data = evidence("inspect", "fix-bug", "change-managed", "receiving-review", "custom", "other",
                        managed_execution=True, closure=True, gotchas=True, validation=True)
        triggers = ['review "this"', '看一下', 'one, two: three #4', 'C:\\tmp']
        data["tasks"][0]["trigger_examples"] = triggers
        self.journey(data)
        routing = (self.skill / "routing.yaml").read_text()
        self.assertEqual(routing.count("  - id: other\n"), 1)
        self.assertEqual([json.loads(row) for row in re.findall(r"^      - (.+)$", routing, re.M)],
                         triggers + [task["trigger_examples"][0] for task in data["tasks"][1:]])
        self.assertIn("always_read: []", routing)
        for task in data["tasks"]:
            key = task["id"]
            template = key + ".md" if key not in ("other", "custom") else "light-task.md.template"
            source = (ROOT / "templates/skill/workflows" / template).read_text()
            body = source.split("<!-- FITTED_START -->\n")[1].split("<!-- FITTED_END -->")[0]
            workflow = (self.skill / f"workflows/{key}.md").read_text()
            self.assertIn(body, workflow)
            self.assertNotIn("<!-- FITTED", workflow)
            if key == "inspect":
                self.assertNotRegex(workflow, r"rules/|task-(closure|execution)\.md|implementation Plan")
            else:
                self.assertIn("task-closure.md", workflow)
                self.assertIn("task-execution.md", workflow)
        self.assertIn("references/gotchas.md", (self.skill / "workflows/fix-bug.md").read_text())

        # Check intent as well as faithful copying. A wrong canonical body
        # must not pass just because the renderer copied it byte-for-byte.
        steps = {
            "inspect": ("read-only", "cite", "stop after answering", "do not edit"),
            "fix-bug": ("reproduce", "root cause", "repair-depth", "same check", "original scenario"),
            "change-managed": ("requirement-ready", "task anchor", "implementation-ready",
                               "derive the implementation plan", "make one risk-sized change"),
            "other": ("question or diagnosis", "stop without changes", "for a requested change"),
        }
        for route, terms in steps.items():
            body = (self.skill / f"workflows/{route}.md").read_text().lower()
            for term in terms:
                self.assertIn(term, body, route)
                body = body.split(term, 1)[1]

    def test_migration_fixture_accepts_the_routed_entry(self):
        # Exercise the real fixture and verifier offline. The stub supplies
        # the local edits, so this is evidence about the harness only.
        stub = self.tmp / "codex-stub"
        stub.write_text("""#!/usr/bin/env bash
set -euo pipefail
while [[ "$1" != --cd ]]; do shift; done
cd "$2"
name=lantern-orders
base=skills/$name
bash "$UPSTREAM/scripts/scaffold-downstream.sh" --target "$PWD" --name "$name" --summary "Order fulfillment" --apply
for flow in inspect fix-bug change-managed; do
  [[ -f "$base/workflows/$flow.md" ]] || { echo "missing workflow $flow"; exit 1; }
done
cat docs/business-rules.md >> "$base/rules/project-rules.md"
sed "s/{{NAME}}/$name/g; s/{{SUMMARY}}/Order fulfillment/g" "$UPSTREAM/templates/shells/AGENTS.md" >> AGENTS.md
bash "$base/scripts/sync-routing.sh" "$name"
echo "bash $base/scripts/smoke-test.sh $name --workspace-root $PWD"
bash "$base/scripts/smoke-test.sh" "$name" --workspace-root "$PWD"
""")
        stub.chmod(0o755)
        env = dict(self.env, SBA_CODEX_BIN=str(stub), UPSTREAM=str(ROOT))
        result = subprocess.run(["bash", str(ROOT / "scripts/check-live-agent-journey.sh"),
                                 "--mode", "migration"], env=env, text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("PASS: ordinary SBA migration", result.stdout)

    def test_direct_questions_stop_without_edits(self):
        self.project()
        self.journey()
        entry = (self.project_dir / "AGENTS.md").read_text()
        self.assertEqual(entry.count(SKILL + "/SKILL.md"), 1)
        owner = (self.skill / "SKILL.md").read_text()
        self.assertIn("read-only", owner.split("## Common Tasks")[1].split("## Completion")[0])

    def test_entry_templates_are_the_generation_source(self):
        self.fixture_upstream()
        for entry, data in (("single", None), ("routed", evidence("inspect", "fix-bug"))):
            with self.subTest(entry=entry):
                self.project()
                source = self.root / f"templates/skill/SKILL.{entry}.md.template"
                marker = f"Unique {entry} entry text"
                source.write_text(source.read_text().replace("<!-- FITTED_END -->",
                                                            marker + "\n<!-- FITTED_END -->"))
                self.run_scaffold(data, apply=True)
                result = (self.skill / "SKILL.md").read_text()
                self.assertIn(marker, result)
                self.assertNotIn("FITTED_", result)

    def test_routed_entry_resync_preserves_local_text(self):
        self.project()
        data = evidence("inspect", "fix-bug")
        data["harnesses"] = ["cursor", "claude", "codex", "gemini"]
        self.journey(data)
        shells = [self.project_dir / path for path in (
            "AGENTS.md", "CLAUDE.md", "CODEX.md", "GEMINI.md", ".cursor/rules/workflow.mdc")]
        for shell in shells:
            entry = shell.read_text()
            self.assertIn(SKILL + "/routing.yaml", entry)
            self.assertNotIn("skills/*/SKILL.md", entry)
            self.assertNotRegex(entry, r"domain-routing.yaml|task-(closure|execution)\.md")
            shell.write_text("Local prefix\n" + entry + "Local rule\n")
        manifest = self.skill / "routing.yaml"
        manifest.write_text(manifest.read_text().replace("always_read: []",
                                                        "always_read: [rules/project-rules.md]"))
        sync = ["bash", str(self.skill / "scripts/sync-routing.sh"), "sample"]
        for flags in ([], ["--check"]):
            subprocess.run(sync + flags, cwd=self.project_dir, check=True, stdout=subprocess.PIPE)
        for shell in shells:
            entry = shell.read_text()
            self.assertTrue(entry.startswith("Local prefix\n") and entry.endswith("Local rule\n"))
            self.assertIn(f"`{SKILL}/rules/project-rules.md`", entry)

    def test_single_inspection_and_evidence_override(self):
        self.project(**{"README.md": "## Fix Bug Workflow\n## Add feature\nDatabase configuration.\n"})
        data = evidence("inspect-code")
        data["harnesses"] = ["cursor"]
        data["tasks"][0]["trigger_examples"].extend(["second", "第三个触发词"])
        envfile = self.tmp / "override.json"
        envfile.write_text(json.dumps(data))
        self.env["SBA_MATERIALIZATION_EVIDENCE"] = str(envfile)
        self.journey()
        workflow = (self.skill / "workflows/project-task.md").read_text()
        self.assertIn("Read-only investigation", workflow)
        self.assertNotRegex(workflow, r"rules/|task-(closure|execution)\.md|implementation Plan")
        self.assertIn("第三个触发词", (self.skill / "SKILL.md").read_text() + workflow)
        self.assertNotRegex((self.skill / "SKILL.md").read_text(), r"rules/|task-(closure|execution)\.md")
        self.assertFalse((self.skill / "routing.yaml").exists())
        cursor = (self.project_dir / ".cursor/skills/sample/SKILL.md").read_text()
        self.assertEqual(cursor.count(SKILL + "/SKILL.md"), 1)

    def test_inspection_with_independent_external_write_pressure(self):
        self.project()
        self.journey(evidence("inspect", external_writes=True))
        inspection = (self.skill / "workflows/inspect.md").read_text()
        self.assertNotRegex(inspection, r"rules/|task-(closure|execution)\.md|implementation Plan")
        self.assert_rules("workflows/other.md")

    def test_specialized_owners_and_archived_upstream(self):
        self.project()
        self.journey(evidence("define-requirement", "plan-feature", "change-managed", validation=True))
        self.assertIn("does not produce an implementation Plan",
                      (self.skill / "workflows/define-requirement.md").read_text())
        self.assertIn("does not execute mutation", (self.skill / "workflows/plan-feature.md").read_text())
        self.fixture_upstream()
        self.project()
        self.journey(evidence("update-upstream"))
        self.assertEqual((self.skill / "workflows/update-upstream.md").read_bytes(),
                         (self.root / "templates/skill/workflows/update-upstream.md").read_bytes())
        self.assertTrue((self.skill / "sync-manifest.yaml").is_file())
        self.assertFalse((self.skill / ".upstream-sync").exists())

    def test_independent_owners(self):
        for pressure, expected in (("managed_execution", "task-execution"), ("closure", "task-closure"),
                                   ("gotchas", None)):
            with self.subTest(pressure=pressure):
                self.project()
                self.journey(evidence("fix-bug", **{pressure: True}))
                for workflow in ("task-execution", "task-closure"):
                    self.assertEqual((self.skill / f"workflows/{workflow}.md").is_file(), workflow == expected)
                self.assertEqual((self.skill / "references/gotchas.md").exists(), pressure == "gotchas")
                self.assertFalse((self.skill / "scripts/smoke-test.sh").exists())

    def test_locally_owned_phases_do_not_raise_unrelated_owners(self):
        data = evidence("fix-bug", "change-managed", "receiving-review")
        data["tasks"][0]["managed"] = True
        data["tasks"][1]["closure"] = True
        for shared in (False, True):
            self.project()
            data["tasks"][1]["managed"] = shared
            self.journey(data)
            self.assertEqual((self.skill / "workflows/task-execution.md").exists(), shared)
            self.assertFalse((self.skill / "workflows/task-closure.md").exists())

    def test_preservation_and_conflicts(self):
        self.project(**{"AGENTS.md": "Keep this entry.\n", ".cursor/rules/workflow.mdc": "Preserve.\n"})
        data = evidence("inspect", "fix-bug")
        data["harnesses"] = ["claude", "cursor", "codex", "gemini"]
        log = self.journey(data)
        for preserved in ("AGENTS.md", ".cursor/rules/workflow.mdc"):
            self.assertIn("PRESERVE: " + preserved, log)
        for new in ("CLAUDE.md", "CODEX.md", "GEMINI.md", ".cursor/skills/sample/SKILL.md"):
            self.assertTrue((self.project_dir / new).is_file())
        cursor = (self.project_dir / ".cursor/skills/sample/SKILL.md").read_text()
        self.assertNotIn(SKILL + "/SKILL.md", cursor)
        self.assertIn(SKILL + "/routing.yaml", cursor)
        before = snapshot(self.project_dir)
        self.assertIn("CONFLICT", self.run_scaffold(data, apply=True, ok=False))
        self.assertEqual(snapshot(self.project_dir), before)
        self.project()
        (self.project_dir / "skills").symlink_to(self.tmp / "elsewhere")
        self.assertIn("CONFLICT", self.run_scaffold(apply=True, ok=False))
        self.assertFalse((self.tmp / "elsewhere").exists())

    def fixture_upstream(self):
        self.root = self.tmp / "upstream"
        shutil.copytree(ROOT / "templates", self.root / "templates")
        (self.root / "scripts").mkdir()
        for file in (SCRIPT, "scripts/render-fitted-conformance.sh"):
            shutil.copy(ROOT / file, self.root / file)

    def test_invalid_inputs_leave_target_intact(self):
        self.project()
        data = evidence("custom", "fix-bug")
        data["tasks"][0]["trigger_examples"] += ["second", None]
        self.assertIn("trigger_examples", self.run_scaffold(data, apply=True, ok=False))
        self.fixture_upstream()
        source = self.root / "templates/skill/workflows/fix-bug.md"
        source.write_text(source.read_text().replace("<!-- FITTED_END -->", ""))
        self.assertIn("FITTED", self.run_scaffold(evidence("fix-bug"), apply=True, ok=False))
        self.assertFalse(snapshot(self.project_dir))

    def test_failed_write_rolls_back_only_own_files_and_directories(self):
        self.project(**{"skills/kept.txt": "unchanged", "AGENTS.md": "existing"})
        # Inject an OS write error in this child after the Skill has been
        # created. Staging and the real CLI use their normal code paths.
        (self.tmp / "sitecustomize.py").write_text("""
import os, sys
def fail_cursor(event, args):
    if event == 'open' and args[0] == os.environ['FAILED_FILE'] and args[2] & os.O_CREAT:
        raise OSError('simulated Cursor write error')
sys.addaudithook(fail_cursor)
""")
        self.env.update(PYTHONPATH=str(self.tmp),
                        FAILED_FILE=str(self.project_dir / ".cursor/skills/sample/SKILL.md"))
        data = evidence("fix-bug", "change-managed")
        data["harnesses"] = ["cursor"]
        before = snapshot(self.project_dir)
        output = self.run_scaffold(data, apply=True, ok=False)
        self.assertIn("simulated Cursor write error", output)
        self.assertIn("rolled back", output)
        self.assertEqual(snapshot(self.project_dir), before)

    def test_validate_final_stage_after_sync(self):
        self.fixture_upstream()
        sync = self.root / "templates/skill/scripts/sync-routing.sh"
        original = sync.read_text()
        for inject, reason in [
            ('echo unexpected > "$SKILL_ROOT/unplanned.md"', "unplanned.md"),
            ('rm "$SKILL_ROOT/workflows/other.md"', "other.md"),
            ('echo "always_read: []" > "$SKILL_ROOT/routing.yaml"', "routing.yaml"),
            ('echo "[broken](missing.md)" >> "$SKILL_ROOT/SKILL.md"', "missing.md"),
            ('echo "{{LATE}}" >> "$SKILL_ROOT/SKILL.md"', "marker"),
            ('echo "# Dropped rule" > "$SKILL_ROOT/rules/project-rules.md"', "authority"),
            ('echo "# Lost links" > "$SKILL_ROOT/workflows/fix-bug.md"', "fix-bug.md"),
        ]:
            with self.subTest(inject=inject):
                self.project(**{"AGENTS.md": "existing"})
                before = snapshot(self.project_dir)
                sync.write_text(original + '\nif [[ "$MODE" == sync ]]; then\n' + inject + '\nfi\n')
                log = self.run_scaffold(evidence("fix-bug", "custom", external_writes=True),
                                        apply=True, ok=False)
                self.assertIn(reason, log)
                self.assertEqual(snapshot(self.project_dir), before)


if __name__ == "__main__":
    unittest.main(verbosity=2)
