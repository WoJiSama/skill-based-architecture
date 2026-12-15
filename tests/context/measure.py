#!/usr/bin/env python3
"""Measure the static instruction paths of a trusted SBA checkout or snapshot."""

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
SKILL = "skills/sample/"
SELF = "references/self-hosting-routing.yaml"
QUICK = "WORKFLOW.md#quick-start"
PROFILE = "templates/skill/workflows/profile-project.md"
MATERIALIZE = "workflows/materialize-project.md"
VERIFY = "workflows/verify-migration.md"
INSPECT = "templates/skill/workflows/inspect.md"
TASKS = {
    "T1": ("inspect", "帮我看一下这段代码是做什么的"),
    "T2": ("inspect", "帮我查一下这个问题的原因"),
    "T3": ("fix-bug", "帮我修复这个 Bug"),
    "T4": ("change-managed", "帮我增加一个功能"),
    "T5": ("refactor-fanout", "帮我重构这个模块"),
    "T6": ("update-rules", "帮我把这个经验记录下来"),
    "T7": ("other", "帮我提交并推送代码"),
    "T8": ("migrate-downstream", "帮我整理这个项目的规则"),
}

# Explicit branches for a successful changing task. No delivery commands run.
MANAGED = "workflows/task-execution.md"
CHANGE = "rules/change-discipline.md"
PROJECT = "rules/project-rules.md"
CODE = "rules/coding-standards.md"
CLOSE = "workflows/task-closure.md"
PHASES = {"T5": "workflows/phases/refactor-apply.md",
          "T6": "workflows/phases/record-knowledge.md"}
BRANCHES = {
    **dict.fromkeys(("T3", "T4", "T5"), (MANAGED, CHANGE, PROJECT, CODE, CLOSE)),
    "T6": [CHANGE, PROJECT, CLOSE],
    "T7": [MANAGED, CHANGE, PROJECT, CLOSE],
}


def require(valid, message):
    if not valid:
        raise ValueError(message)


def sample(root, tmp):
    project = tmp / "sample"
    project.mkdir()
    triggers = {}
    for route, prompt in TASKS.values():
        if route not in ("other", "migrate-downstream"):
            triggers.setdefault(route, []).append(prompt)
    evidence = {
        "version": 1,
        "tasks": [{"id": route, "trigger_examples": examples}
                  for route, examples in triggers.items()],
        "maintenance_pressure": {"managed_execution": True, "closure": True,
                                 "validation": True, "external_writes": True},
    }
    manifest = tmp / "evidence.json"
    manifest.write_text(json.dumps(evidence), encoding="utf-8")
    subprocess.run(["bash", root / "scripts/scaffold-downstream.sh", "--target", project,
                    "--name", "sample", "--summary", "A sample export service",
                    "--evidence", manifest, "--apply"], cwd=project, check=True,
                   stdout=subprocess.DEVNULL)
    return project


def read(root, path):
    filename, _, anchor = path.partition("#")
    text = (root / filename).read_bytes().decode("utf-8")
    if anchor:
        require(path == QUICK, f"unsupported section {path}")
        match = re.search(r"^## Quick Start\n.*?(?=^## |\Z)", text, re.M | re.S)
        require(match, f"missing section {path}")
        text = match.group()
    require(text.strip(), f"empty {path}")
    return text


def routes(manifest):
    """Read only the block-list subset emitted by these two routing owners."""
    require(not re.search(r"^\s*required_reads:|^always_read:(?! *\[\] *$)", manifest, re.M),
            "unexpected eager reads, review the footprint model")
    rows = {}
    for row in re.split(r"^  - id: ", manifest, flags=re.M)[1:]:
        key = row.splitlines()[0].strip()
        targets = re.findall(r"^    workflow: (\S+)", row, re.M)
        require(key not in rows and len(targets) == 1 and "labels:" in row
                and re.search(r"^    trigger_examples:\n      - \S", row, re.M),
                f"invalid or duplicate route {key}")
        rows[key] = (targets[0], row)
    require("other" in rows, "missing fallback")
    return rows


def entry(base, prefix, manifest, check):
    shell = read(base, "AGENTS.md")
    require(manifest in shell, f"AGENTS.md does not select {manifest}")
    first = ["AGENTS.md"]
    # Earlier shells explicitly required a SKILL read. A link alone is navigation.
    if re.search(r"\bread [`\[]?(?:skills/[^/]+/)?SKILL\.md", shell, re.I):
        first.append(prefix + "SKILL.md")
    if check:
        require(len(first) == 1, f"unexpected startup read {first}")
    return first + [manifest], routes(read(base, manifest))


def check_generated(project, key, workflow, later):
    body = read(project, workflow)
    if not later:
        require("read-only" in body.lower() and "task-closure.md" not in body,
                f"{key} should stop after findings")
        return
    if key in PHASES:
        phase = SKILL + PHASES[key]
        link = os.path.relpath(phase, Path(workflow).parent)
        require(later[0] == phase and re.findall(r"\]\(([^)]+)\)", body) == [link],
                f"{key} must defer write guidance until {link}")
        stop = "no change" if key == "T5" else "no-write"
        require(stop in body.lower().split(f"]({link})")[0], f"{key} missing early stop")
        workflow, later = phase, later[1:]
    for path in later:
        owner = SKILL + CHANGE if path in (SKILL + CODE, SKILL + PROJECT) else workflow
        link = os.path.relpath(path, Path(owner).parent)
        require(f"]({link})" in read(project, owner), f"{key} missing {owner} -> {link}")
    require(re.search(r"verify[^.]+artifact", read(project, SKILL + CLOSE), re.I),
            f"{key} lost artifact verification")
    if key == "T7":
        require("authorization" in read(project, SKILL + PROJECT), "missing external authority check")


def measure_paths(root, project, check):
    cases = {}
    first, rows = entry(project, SKILL, SKILL + "routing.yaml", check)
    for key, (route, prompt) in TASKS.items():
        if key == "T8":
            continue
        require(route in rows, f"missing generated {route}")
        target, row = rows[route]
        require(target == f"workflows/{route}.md", f"{route} targets {target}")
        require(route == "other" or prompt in row, f"lost trigger for {key}")
        workflow = SKILL + target
        later = [SKILL + path for path in BRANCHES.get(key, [])]
        if key in PHASES and (project / SKILL / PHASES[key]).is_file():
            later.insert(0, SKILL + PHASES[key])
        if check:
            check_generated(project, key, workflow, later)
        cases[key] = (project, route, workflow, first + [workflow], later)

    first, rows = entry(root, "", SELF, check)
    quick = read(root, QUICK)
    require("migrate-downstream" in rows and rows["migrate-downstream"][0] == QUICK
            and PROFILE in quick, "missing Quick Start route or profile")
    if check:
        links = re.findall(r"\]\(([^)]+)\)", quick)
        steps = (PROFILE, MATERIALIZE, VERIFY)
        require([link for link in links if link in steps] == list(steps),
                "migration must profile before materialization and verification")
        early = quick + read(root, PROFILE)
        require(all(term not in early
                    for term in ("scaffold-downstream.sh", "smoke-test.sh", "check-migration-evidence.sh")),
                "migration loads later commands during profiling")
        require("](verify-migration.md)" in read(root, MATERIALIZE), "missing verification handoff")
    # Earlier snapshots inline these commands in Quick Start. Count each new
    # document in the changing branch even when measuring without --check.
    later = ["templates/skill/" + path for path in (MANAGED, CHANGE)]
    later.extend(path for path in (MATERIALIZE, VERIFY) if (root / path).is_file())
    later.append("templates/skill/" + CLOSE)
    cases["T8"] = (root, "migrate-downstream", QUICK, first + [QUICK, PROFILE], later)
    route = "inspect" if "inspect" in rows else "other"
    workflow = rows[route][0]
    if check:
        require(route == "inspect" and workflow == rows["other"][0] == INSPECT,
                "self-hosting inspection or fallback lost its read-only entry")
    for key in ("S1", "S2"):
        cases[key] = (root, route, workflow, first + [workflow], [])
    # Installed skills start at SKILL.md. Both revisions name Quick Start.
    skill = read(root, "SKILL.md")
    require("Quick Start" in skill and "(WORKFLOW.md" in skill, "missing migration entry")
    cases["I8"] = (root, "migrate-downstream", QUICK, ["SKILL.md", QUICK, PROFILE], [])
    return cases


def hook_contexts(root, check):
    result = {}
    for harness in ("claude", "codex"):
        script = root / f".{harness}/hooks/session-start"
        if not script.is_file() and (not check or harness == "codex"):
            continue
        result[harness] = {}
        for source in ("startup", "clear", "compact"):
            event = {"source": source, "hook_event_name": "SessionStart"}
            output = subprocess.check_output(
                ["bash", script], cwd=root, input=json.dumps(event), text=True,
                env=dict(os.environ, CLAUDE_HARNESS=harness, SKILL_PATH="SKILL.md"))
            raw = json.loads(output) if output.strip() else {}
            payload = raw.get("hookSpecificOutput", raw)
            body = payload.get("additionalContext", payload.get("additional_context", ""))
            if check:
                valid = not body if source == "startup" else SELF in body and read(root, "SKILL.md") not in body
                require(valid, f"unexpected {harness} {source} injection")
            result[harness][source] = body
    return result


def tokenize(texts):
    """Use a local tokenizer only. Block cache misses before tiktoken downloads ranks."""
    bodies = sorted(set(texts))
    try:
        import tiktoken
        with patch("tiktoken.load.read_file", side_effect=OSError("offline")):
            enc = tiktoken.get_encoding("o200k_base")
        return "tiktoken", {body: len(enc.encode_ordinary(body)) for body in bodies}
    except (ImportError, OSError, ValueError):
        pass
    if shutil.which("node"):
        script = """
        let tokenizer
        try { tokenizer = require("js-tiktoken") } catch (error) {
          if (error.code === "MODULE_NOT_FOUND") process.exit(3)
          throw error
        }
        const enc = tokenizer.getEncoding("o200k_base")
        const texts = JSON.parse(require("fs").readFileSync(0, "utf8"))
        console.log(JSON.stringify(texts.map(text => enc.encode(text, [], []).length)))
        """
        run = subprocess.run(["node", "-e", script], input=json.dumps(bodies), text=True,
                             stdout=subprocess.PIPE)
        if run.returncode != 3:
            run.check_returncode()
            return "js-tiktoken", dict(zip(bodies, json.loads(run.stdout)))
    return None, {}


def report(root, tmp, args):
    cases = measure_paths(root, sample(root, tmp), args.check)
    texts = {(base, path): read(base, path) for base, _, _, first, later in cases.values()
             for path in first + later}
    hooks = hook_contexts(root, args.check)
    backend, counts = tokenize(list(texts.values()) + [body for events in hooks.values()
                                                      for body in events.values()])
    require(backend or not args.tokens, "no local o200k_base tokenizer available")

    def size(bodies):
        return {"bytes": sum(len(body.encode()) for body in bodies),
                "tokens": sum(counts[body] for body in bodies) if backend else None}

    def metrics(base, paths):
        return {"paths": paths, "reads": len(paths), "files": len(set(paths)),
                "duplicate_reads": len(paths) - len(set(paths)),
                **size([texts[base, path] for path in paths])}

    result = {"scope": "static instructions", "live_agent": "unmeasured",
              "tokenizer": backend, "encoding": "o200k_base" if backend else None,
              "missing_hooks": sorted({"claude", "codex"} - hooks.keys()),
              "cases": {}, "hooks": {}}
    for key, (base, route, workflow, first, later) in cases.items():
        result["cases"][key] = {
            "prompt": TASKS["T" + key[1:]][1], "route": route, "workflow": workflow,
            "early": metrics(base, first), "conditional": metrics(base, later),
            "total": metrics(base, first + later)}
    skill = read(root, "SKILL.md")
    for harness, events in hooks.items():
        result["hooks"][harness] = {
            source: {**size([body]), "repeats_skill": skill in body,
                     "duplicate_bytes_if_skill_read": len(skill.encode()) if skill in body else 0}
            for source, body in events.items()}
    return result


def show(result):
    print("Static instructions only. Live behavior, tool calls and time unmeasured.")
    print("Tokens:", result["tokenizer"] or "unavailable", result["encoding"] or "")
    print("Case Route                Early + conditional = total bytes     Tokens   Files Reads Repeats")
    for key, row in result["cases"].items():
        total = row["total"]
        print(f"{key:4} {row['route']:20} {row['early']['bytes']:5} + {row['conditional']['bytes']:5}"
              f" = {total['bytes']:6}          {str(total['tokens']) if result['tokenizer'] else 'n/a':>6}"
              f"   {total['files']:5} {total['reads']:5} {total['duplicate_reads']:7}")
    for harness, events in result["hooks"].items():
        print(f"{harness} hook bytes (separate):", ", ".join(
            f"{event}={info['bytes']}" + (" (repeats SKILL)" if info["repeats_skill"] else "")
            for event, info in events.items()))
    for harness in result["missing_hooks"]:
        print(f"{harness} hook unavailable")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT, help="trusted SBA source tree to measure")
    parser.add_argument("--json", action="store_true", help="include all measured paths and phase counts")
    parser.add_argument("--check", action="store_true", help="enforce current routing and hook contracts")
    parser.add_argument("--tokens", action="store_true", help="fail unless o200k_base is available locally")
    args = parser.parse_args()
    try:
        with TemporaryDirectory(prefix="sba-context-") as tmp:
            result = report(args.root.resolve(), Path(tmp), args)
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"context measurement failed: {error}\n")
    if args.json:
        print(json.dumps(result, ensure_ascii=False, indent=2))
    else:
        show(result)
