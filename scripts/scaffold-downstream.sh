#!/usr/bin/env bash
# Evidence-driven first-use materializer for a downstream project.
#
# The command deliberately has one public action: inspect, preview, then apply.
# It does not expose a tier/profile/capability switch.  The physical result is
# derived from target evidence and is complete only for the responsibilities
# that evidence admits.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="$(pwd)"
NAME=""
SUMMARY=""
MODE="dry-run"
EVIDENCE_PATH="${SBA_MATERIALIZATION_EVIDENCE:-}"

usage() {
  cat <<'EOF'
Usage: bash scripts/scaffold-downstream.sh --name <skill-name> --summary <text> [--target <dir>] [--apply]

Requires Bash and Python 3. Defaults to a read-only inventory and preview.
Existing project instructions are preserved for Agent-led semantic merge.
Existing skill or Cursor registration directories are hard conflicts because
rerunning over them is unsafe.  The command chooses only the owners and
harness surfaces supported by target evidence; it never asks for a shape.

Agent-only session evidence may be supplied with `--evidence <temporary-json>`
or `SBA_MATERIALIZATION_EVIDENCE`. It is read before staging and is never
copied into the downstream project; ordinary users do not choose a tier.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --name)
      [[ $# -ge 2 ]] || { echo "Missing value for --name" >&2; exit 2; }
      NAME="$2"
      shift 2
      ;;
    --summary)
      [[ $# -ge 2 ]] || { echo "Missing value for --summary" >&2; exit 2; }
      SUMMARY="$2"
      shift 2
      ;;
    --target)
      [[ $# -ge 2 ]] || { echo "Missing value for --target" >&2; exit 2; }
      TARGET="$2"
      shift 2
      ;;
    --apply)
      MODE="apply"
      shift
      ;;
    --dry-run)
      MODE="dry-run"
      shift
      ;;
    --evidence)
      [[ $# -ge 2 ]] || { echo "Missing value for --evidence" >&2; exit 2; }
      EVIDENCE_PATH="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown arg: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

[[ -n "$NAME" ]] || { echo "Missing required --name" >&2; exit 2; }
[[ -n "$SUMMARY" ]] || { echo "Missing required --summary" >&2; exit 2; }
[[ "$NAME" =~ ^[a-z0-9][a-z0-9-]*$ ]] || {
  echo "Skill name must be kebab-case: $NAME" >&2
  exit 2
}
[[ "$SUMMARY" != *$'\n'* ]] || { echo "Summary must be one line" >&2; exit 2; }
[[ -d "$TARGET" ]] || { echo "Target directory does not exist: $TARGET" >&2; exit 2; }
TARGET="$(cd "$TARGET" && pwd -P)"
command -v python3 >/dev/null 2>&1 || { echo "Python 3 is required for staging and validation" >&2; exit 2; }

# The staging checks and sync generator already use Python 3. Keep the session
# manifest, selected files and rollback journal in memory, including in preview.
python3 - "$ROOT" "$TARGET" "$NAME" "$SUMMARY" "$MODE" "$EVIDENCE_PATH" <<'PY'
from __future__ import annotations

from datetime import date
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

root, target = map(Path, sys.argv[1:3])
name, summary, mode, evidence_path = sys.argv[3:]
catalog = root / "templates/skill"
skill = f"skills/{name}"
cursor = f".cursor/skills/{name}"
entries = ("AGENTS.md", "CLAUDE.md", "CODEX.md", "GEMINI.md")
registries = (".cursor", ".claude", ".codex", ".agents", ".gemini")
inspection = {"inspect", "inspect-code"}
nonmutating = inspection | {"define-requirement", "plan-feature"}
# Each of these procedures can finish before it needs any write guidance.
# Keep continuations outside the namespace of project-defined task IDs.
write_phases = {
    "refactor-fanout": "workflows/phases/refactor-apply.md",
    "update-rules": "workflows/phases/record-knowledge.md",
}
pressure_keys = ("managed_execution", "closure", "validation", "upstream", "gotchas",
                 "shared_routing", "broad", "external_writes")
permission = ("Task scope does not automatically grant external write authority for databases, "
              "deployments, configuration, or shared systems; obtain explicit authorization "
              "before performing such writes.")


def present(rel):
    return os.path.lexists(target / rel)


def preflight():
    conflicts = []
    for parent in ("skills", ".cursor", ".cursor/skills", ".cursor/rules"):
        path = target / parent
        if path.is_symlink() or (path.exists() and not path.is_dir()):
            conflicts.append(f"{parent} is a symlink or not a directory")
    if not conflicts:
        for rel in (skill, cursor):
            if present(rel):
                if (rel == cursor and (target / cursor / "SKILL.md").is_file()
                        and not (target / skill / "SKILL.md").is_file()):
                    print(f"REVIEW: {cursor}/SKILL.md (formal owner missing: {skill}/SKILL.md; "
                          "preserve registration until ownership is resolved)")
                conflicts.append(f"{rel} already exists; inspect the current migration instead of rerunning")
    if conflicts:
        for conflict in conflicts:
            print("CONFLICT:", conflict)
        raise SystemExit(2)


def inventory_entries():
    paths = [*entries, ".codex/instructions.md", ".clinerules", ".windsurfrules",
             ".github/copilot-instructions.md", ".cursor/rules/workflow.mdc"]
    for folder, pattern in ((".cursor/rules", "*.mdc"), (".windsurf/rules", "*.md"),
                            (".claude", "*.md"), (".gemini", "*.md")):
        for glob in (pattern, "*/" + pattern):
            paths.extend(p.relative_to(target).as_posix() for p in sorted((target / folder).glob(glob)))
    review = {}
    for registry in registries:
        for path in sorted((target / registry / "skills").glob("*/SKILL.md")):
            if not path.is_file():
                continue
            rel = path.relative_to(target).as_posix()
            paths.append(rel)
            owner = f"skills/{path.parent.name}/SKILL.md"
            if not (target / owner).is_file():
                review[rel] = owner
    return dict.fromkeys(rel for rel in paths if (target / rel).is_file()), review


def read_sources(preserved):
    sources = {}
    for rel in (*preserved, "README.md", "CONTRIBUTING.md", "DEVELOPMENT.md",
                "package.json", "pyproject.toml", "Cargo.toml", "go.mod", "pom.xml", "Makefile"):
        path = target / rel
        if path.is_file():
            sources[rel] = path.read_text(encoding="utf-8", errors="replace")
    return sources


def text(value, field):
    if (not isinstance(value, str) or not value.strip() or len(value.splitlines()) != 1
            or re.search(r"[\x00-\x1f]", value)):
        raise ValueError(f"{field} must be one-line text")
    return value


def flags(obj, keys, field):
    if not isinstance(obj, dict):
        raise ValueError(f"{field} must be an object")
    for key in keys:
        if not isinstance(obj.get(key, False), bool):
            raise ValueError(f"{field}.{key} must be boolean")
    return {key for key in keys if obj.get(key)}


def session_evidence():
    path = Path(evidence_path)
    if not path.is_file():
        raise ValueError(f"Evidence manifest not found: {path}")
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict) or data.get("version") != 1:
        raise ValueError("evidence manifest version must be 1")
    if not isinstance(data.get("tasks", []), list):
        raise ValueError("evidence tasks must be a list")
    tasks = {}
    maintenance = data.get("maintenance_pressure")
    pressure = flags({} if maintenance is None else maintenance, pressure_keys, "maintenance_pressure")
    task_flags = {}
    for index, task in enumerate(data.get("tasks", [])):
        label = f"tasks[{index}]"
        selected = flags(task, ("managed", "closure", "gotcha", "upstream"), label)
        key = text(task.get("id"), label + ".id").strip()
        if not re.fullmatch(r"[a-z0-9][a-z0-9-]*", key):
            raise ValueError(label + ".id must be kebab-case")
        if key in tasks:
            raise ValueError(f"duplicate evidence task id: {key}")
        labels = task.get("labels", {})
        if not isinstance(labels, dict):
            raise ValueError(label + ".labels must be an object")
        en = text(labels.get("en", key.replace("-", " ").title()), label + ".labels.en")
        zh = text(labels.get("zh", "项目任务"), label + ".labels.zh")
        triggers = task.get("trigger_examples")
        if not isinstance(triggers, list) or not triggers:
            raise ValueError(label + ".trigger_examples must be non-empty")
        tasks[key] = (en, zh, [text(value, f"{label}.trigger_examples[{i}]")
                              for i, value in enumerate(triggers)])
        task_flags[key] = selected
    # One local flag is inline responsibility. A shared phase, or an explicit
    # project-wide declaration, independently admits the corresponding owner.
    for flag, owner, required in (("managed", "managed_execution", 2), ("closure", "closure", 2),
                                  ("gotcha", "gotchas", 1), ("upstream", "upstream", 1)):
        if sum(flag in selected for selected in task_flags.values()) >= required:
            pressure.add(owner)
    if not isinstance(data.get("harnesses", []), list):
        raise ValueError("evidence harnesses must be a list")
    harnesses = set()
    for index, value in enumerate(data.get("harnesses", [])):
        harness = text(value, f"harnesses[{index}]").strip().lower()
        if harness not in {"agents", "claude", "codex", "gemini", "cursor"}:
            raise ValueError(f"unsupported evidence harness: {harness}")
        harnesses.add(harness)
    return tasks, pressure, harnesses


# Infer recurring tasks from independently named operations. A noun in prose
# or a heading such as "Feature flags", "Design tokens" or "Preview" is not
# a procedure. Project evidence supplied by the agent takes precedence.
signals = {
    "inspect": (r"inspect(?:[- ]code| behavior)?|(?:review|check) (?:[\w-]+ )*readiness|read[- ]only (?:inspection|investigation)|只读(?:排查|检查|分析)|检查代码|分析原因",
                "Inspect project behavior", "只读排查", f"inspect {name}", f"分析 {name} 的原因"),
    "fix-bug": (r"(?:fix|debug|reproduce|resolve) (?:[\w-]+ )*(?:bugs?|defects?|errors?|failures?)|bug fix(?:es)?|bugs?|修复\s*(?:问题|故障|缺陷|报错|异常|bug)?",
                "Fix project bugs", "修复项目问题", f"fix a bug in {name}", f"修复 {name} 的问题"),
    "change-managed": (r"(?:add|implement|change|update) (?:[\w-]+ )*(?:features?|behaviou?r|functionality)|features?|新增功能|修改功能|功能开发|优化功能",
                       "Change project behavior", "修改项目行为", f"change {name} behavior", f"修改 {name} 的功能"),
    "refactor-fanout": (r"refactor(?:ing)?|rename|migrate|重构|改名|迁移",
                        "Refactor project usage", "重构项目用法", f"refactor {name} usage", f"重构 {name} 的调用"),
    "plan-feature": (r"plan(?:ning)?(?: a)?(?: feature)?|implementation plan|规划(?:功能)?|制定方案",
                     "Plan confirmed requirement implementation", "规划已确认需求的实现",
                     f"plan the confirmed {name} requirement", f"基于已确认需求规划 {name} 实现"),
    "receiving-review": (r"(?:code |receiving )?review(?: release| feedback)?|handle review|处理评审意见|评审|代码审查",
                         "Handle project review", "处理项目评审", f"review the {name} change", f"处理 {name} 的评审意见"),
    "update-rules": (r"(?:update|record|maintain) (?:project )?(?:rules|lessons|gotchas)|更新规则|记录经验",
                     "Update project rules", "更新项目规则", f"update {name} rules", f"更新 {name} 规则"),
    "update-upstream": (r"(?:refresh|update|sync) (?:from )?upstream|同步上游|同步模板",
                        "Refresh project from upstream", "同步项目上游", f"refresh {name} from upstream", f"同步 {name} 上游"),
}
other = ("Other / unlisted task", "其他 / 未列出的任务", ["other project task"])


def infer(sources, preserved):
    instructions = "\n".join(sources[rel] for rel in preserved)
    harnesses = set()
    for harness in ("claude", "codex", "gemini", "cursor"):
        if (present(harness.upper() + ".md") or present("." + harness)
                or harness in (os.getenv("SBA_HARNESS"), os.getenv("SESSION_HARNESS"))
                or re.search(rf"\b{harness}\s*(code|cli|harness|rules?|\.md)\b|\.{harness}/", instructions, re.I)):
            harnesses.add(harness)
    content = "\n".join(sources.values())
    headings = re.findall(r"^(?:#{1,4}|[-*])[ \t]+(.+?)[ \t]*$", content, re.M)
    headings.extend(re.findall(r"^((?:inspect code|read[- ]only investigation|只读排查|只读检查)(?: workflow|流程)?)[.:：。]?$",
                               content, re.M | re.I))
    tasks = {}
    for key, (pattern, en, zh, first, second) in signals.items():
        if any(re.fullmatch(rf"(?:{pattern})(?: (?:workflow|procedure|flow)|流程|步骤)?", h, re.I)
               for h in headings):
            tasks[key] = (en, zh, [first, second])
    if not tasks and re.search(r"\b(?:workflow|procedure|runbook)\b|步骤|流程", content, re.I):
        tasks["project-task"] = ("Project task procedure", "项目任务", [f"work on {name}", f"处理 {name} 任务"])

    pressure = set()
    for field, pattern in {
        "managed_execution": r"\btask[ _-]*(?:execution|anchor)\b|\bpause\s*(?:/|and )\s*resume\b|\bdecision drift\b|任务锚点|中断恢复",
        "closure": r"\b(?:task closure|closure|definition of done|AAR|external delivery|deployment approval)\b|交付验收|任务收尾",
        "gotchas": r"\b(?:lessons?|gotchas?|pitfalls?)\b|踩坑|重复故障|经验教训",
        "external_writes": r"\b(?:database|postgres|mysql|(?:sql|schema)[ _-]*migration|deploy(?:ment|ing)?|config(?:uration)?|nacos|consul|(?:shared|production)[ _-]*(?:system|service|environment))\b|数据库|部署|配置|共享系统|生产环境",
        "upstream": r"\b(?:upstream|vendor sync)\b|上游|同步模板",
    }.items():
        if re.search(pattern, content, re.I):
            pressure.add(field)
    if any(present(path) for path in ("UPSTREAM-CHANGES.md", ".upstream-sync")):
        pressure.add("upstream")
    if any(p.is_file() for pattern in ("*/SKILL.md", "*/routing.yaml", "*/*/routing.yaml")
           for p in (target / "skills").glob(pattern)):
        pressure.add("shared_routing")
    # Existing project declarations remain accepted by Quick Start.
    for rel in (".sba/evidence.yaml", ".sba/materialization.yaml", "sba-evidence.yaml", "SBA-EVIDENCE.md"):
        if not (target / rel).is_file():
            continue
        declaration = (target / rel).read_text(encoding="utf-8", errors="replace")
        for field, pattern in {
            "shared_routing": r"shared[_ -]?routing|multiple[_ -]?routes|routing[ _-]*source",
            "managed_execution": r"managed[_ -]?execution|task[_ -]?anchor|pause[_ -]?resume|decision[_ -]?drift",
            "closure": r"closure|AAR|external[_ -]?delivery|completion",
            "upstream": r"upstream|vendor|sync[_ -]?manifest",
            "broad": r"full[_ -]?runtime|broad[_ -]?maintenance|author[_ -]?maintenance",
            "external_writes": r"external[_ -]?write|database|deploy|publish[_ -]?config|configuration[_ -]?center|shared[_ -]?(system|service|environment)",
        }.items():
            if re.search(pattern, declaration, re.I):
                pressure.add(field)
    if len(harnesses) >= 2 and tasks:
        pressure.add("shared_routing")
    if (len(tasks) >= 2 or "upstream" in pressure) and any(
            present(p) for p in (".github/workflows", ".buildkite", ".circleci", "scripts", "Makefile", "package.json")):
        pressure.add("validation")
    return tasks, pressure, harnesses


def quoted(value):
    return json.dumps(value, ensure_ascii=False)


def render_routing(routes):
    lines = ["# Evidence-selected route owner.", "always_read: []", "tasks:"]
    for path, (key, (en, zh, examples)) in routes.items():
        lines.extend((f"  - id: {key}", "    labels:", f"      en: {quoted(en)}", f"      zh: {quoted(zh)}",
                      f"    workflow: {path}", "    trigger_examples:"))
        lines.extend(f"      - {quoted(example)}" for example in examples)
    return "\n".join(lines) + "\n"


def fitted_workflow(key, title):
    if key in ("define-requirement", "plan-feature"):
        return f"# {title}\n\n" + specialized[key]
    if key in inspection:
        template = "inspect.md"
    elif key in write_phases or key in ("fix-bug", "change-managed", "receiving-review"):
        template = key + ".md"
    else:
        template = "light-task.md.template"
    return f"# {title}\n\n" + fitted_body(catalog / "workflows" / template)


def fitted_body(source):
    """Read the shared standalone steps, leaving author-only guidance upstream."""
    lines = source.read_text(encoding="utf-8").splitlines(keepends=True)
    start, end = "<!-- FITTED_START -->", "<!-- FITTED_END -->"
    markers = [line.rstrip("\r\n") for line in lines]
    if markers.count(start) != 1 or markers.count(end) != 1:
        raise ValueError(f"missing or duplicated FITTED marker in {source}")
    body = "".join(lines[markers.index(start) + 1:markers.index(end)])
    if not body.strip():
        raise ValueError(f"empty or reversed FITTED region in {source}")
    return body


def hooks(owners, key, reader):
    """Each conditional link targets a selected owner, relative to its reader."""
    directory = Path(reader).parent

    def relative(path):
        return os.path.relpath(path, directory)

    links = []
    if "references/gotchas.md" in owners:
        links.append(f"If the symptom matches, check [observed pitfalls]({relative('references/gotchas.md')}).")
    if key not in nonmutating:
        if "workflows/task-execution.md" in owners:
            links.append(f"For dependent or interrupted work, use [Managed Task Execution]({relative('workflows/task-execution.md')}).")
        if "rules/change-discipline.md" in owners:
            links.append(f"Before the first mutation, read [Change Discipline]({relative('rules/change-discipline.md')}).")
        elif "rules/project-rules.md" in owners:
            links.append(f"Before changing files or shared state, check [project rules]({relative('rules/project-rules.md')}) "
                         f"and apply [coding standards]({relative('rules/coding-standards.md')}) to code edits.")
        if "workflows/task-closure.md" in owners:
            links.append(f"Before delivery or completion of a change, use [Task Closure]({relative('workflows/task-closure.md')}).")
    return "".join(f"\n- {link}" for link in links) + "\n" if links else ""


def description():
    return f"""---
name: {name}
description: >
  This skill should be used when the user asks to "work on {name}",
  "maintain {name}", or "处理 {name} 任务". Activate when the request concerns
  {summary}.
"""


def render_skill(owners, routes):
    text = description() + f"primary: true\n---\n\n# {name}\n\n{summary}\n\n"
    if "routing.yaml" in owners:
        text += fitted_body(catalog / "SKILL.routed.md.template")
    elif routes:
        _, (en, zh, examples) = routes["workflows/project-task.md"]
        text += ("## Always Read\n\nStart with the current request.\n\n## Common Tasks\n\n"
                 f"- {en} / {zh} — follow [the project procedure](workflows/project-task.md).\n"
                 f"  Match by intent, including {', '.join(map(quoted, examples))}.\n")
    else:
        text += fitted_body(catalog / "SKILL.single.md.template")
    text += """
## Project Boundaries

- Keep work within the selected project and the requested result.
- Preserve existing instructions until each source clause is mapped or explicitly excluded.
"""
    if "routing.yaml" not in owners:
        direct_key = routes.get("workflows/project-task.md", ("",))[0]
        if direct_key not in write_phases:
            text += hooks(owners, direct_key if direct_key in inspection else "", "SKILL.md")
    return text


def cursor_entry(routed):
    text = description() + f"""---

# {name} (Cursor Entry)
"""
    if routed:
        return text + """
## Quick Routing

<!-- ROUTING_BOOTSTRAP_START -->
<!-- ROUTING_BOOTSTRAP_END -->
"""
    return text + f"\nFollow the direct Common Tasks procedure in `skills/{name}/SKILL.md`.\n"


def command(*args, cwd):
    result = subprocess.run(args, cwd=cwd, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE)
    if result.returncode:
        raise ValueError(f"{' '.join(map(str, args))} failed\n{result.stdout}{result.stderr}")
    return result.stdout


def baseline():
    if not shutil.which("git"):
        return None
    sha = subprocess.run(["git", "-C", root, "rev-parse", "--verify", "HEAD"], capture_output=True,
                         text=True)
    if sha.returncode:
        return None
    origin = subprocess.run(["git", "-C", root, "config", "--get", "remote.origin.url"],
                            capture_output=True, text=True)
    return (f"upstream: {origin.stdout.strip() or root}\nsynced_sha: {sha.stdout.strip()}\n"
            f"synced_date: {date.today()}\n")


def fitted_contract(owners, external_writes):
    lines = ["# Fitted content contract: only owners admitted by this evidence plan."]
    if external_writes:
        lines.append("# Fitted external-write responsibility: adopted")
    lines.append("required_files:")
    for path in owners:
        if path.endswith(".md") or path == "routing.yaml":
            lines.extend([f"  - path: {path}", "    reason: Admitted project owner."])
    return "\n".join(lines) + "\n"


def select_files(tasks, pressure, harnesses, line_count, preserved):
    """Build the only per-run file map. Values are text or canonical copy sources."""
    broad = bool(pressure & {"broad", "validation", "upstream"}
                 or {"managed_execution", "closure", "shared_routing"} <= pressure)
    # A read-only task cannot carry a project-wide write or delivery contract.
    # In that combination only the fallback route needs the changing phase.
    inspect_only = bool(tasks) and set(tasks) <= inspection
    routed = (broad or len(tasks) >= 2 or "shared_routing" in pressure
              or (inspect_only and bool(pressure & {"external_writes", "closure", "managed_execution"})))
    folder = bool(routed or tasks or pressure or (not evidence_path and line_count >= 60))
    materialization = "broad" if broad else "folder" if folder else "direct"

    owners = {"SKILL.md": None}
    routes = {}
    if routed:
        for key, metadata in tasks.items():
            # Lifecycle filenames are consulted by shell sync even when an
            # unrelated project task happens to have the same identifier.
            stem = key
            if stem in ("task-execution", "task-closure"):
                stem = "route-" + stem
                while stem in tasks:
                    stem = "route-" + stem
            routes[f"workflows/{stem}.md"] = (key, metadata)
        routes.setdefault("workflows/other.md", ("other", other))
        owners["routing.yaml"] = render_routing(routes)
        owners["scripts/sync-routing.sh"] = catalog / "scripts/sync-routing.sh"
    elif tasks:
        routes["workflows/project-task.md"] = next(iter(tasks.items()))

    if folder and (not inspect_only or "external_writes" in pressure):
        owners["rules/project-rules.md"] = project_rules + ("- " + permission + "\n" if "external_writes" in pressure else "")
        owners["rules/coding-standards.md"] = coding_standards
        if broad:
            owners["rules/change-discipline.md"] = catalog / "rules/change-discipline.md"
    if "gotchas" in pressure:
        owners["references/gotchas.md"] = gotchas
    for field, key in (("managed_execution", "task-execution"), ("closure", "task-closure")):
        if field in pressure:
            owners[f"workflows/{key}.md"] = catalog / f"workflows/{key}.materialized.md.template"
    for path, (key, (title, _, _)) in routes.items():
        if key == "update-upstream":
            owners[path] = catalog / "workflows/update-upstream.md"
        elif key in write_phases:
            phase = write_phases[key]
            owners[path] = fitted_workflow(key, title)
            owners[phase] = fitted_body(catalog / phase) + hooks(owners, key, phase)
        else:
            owners[path] = fitted_workflow(key, title) + hooks(owners, key, path)
    owners["SKILL.md"] = render_skill(owners, routes)

    if broad:
        for check in ("smoke-test", "audit-orphans", "route-reachability", "route-health"):
            owners[f"scripts/{check}.sh"] = catalog / f"scripts/{check}.sh"
    if "validation" in pressure:
        owners["scripts/check-version-conformance.sh"] = catalog / "scripts/check-version-conformance.sh"
        owners["conformance.yaml"] = fitted_contract(owners, "external_writes" in pressure)
    if "upstream" in pressure:
        for script in ("sync-vendor", "upstream-status"):
            owners[f"scripts/{script}.sh"] = catalog / f"scripts/{script}.sh"
        owners["sync-manifest.yaml"] = ("# Project-owned vendor selection for upstream refresh.\n"
                                        "vendor:\n  - sync-manifest.yaml\n" +
                                        "".join(f"  - {path}\n" for path in owners if path.startswith("scripts/")))
        pointer = baseline()
        if pointer:
            owners[".upstream-sync"] = pointer
        else:
            print("REVIEW: no upstream Git revision available. First refresh requires a baseline review.")

    files = {f"{skill}/{path}": content for path, content in owners.items()}
    shells = [entry for entry in entries if entry == "AGENTS.md" or entry[:-3].lower() in harnesses]
    if "cursor" in harnesses:
        files[f"{cursor}/SKILL.md"] = cursor_entry(routed)
        if routed:
            shells.append(".cursor/rules/workflow.mdc")
    for shell in shells:
        if present(shell):
            preserved[shell] = None
            continue
        template = root / "templates/shells" / (shell if routed else "single-entry.md.template")
        files[shell] = (template.read_text(encoding="utf-8").replace("{{HARNESS}}", shell)
                        .replace("{{NAME}}", name).replace("{{SUMMARY}}", summary))
    return files, routes, materialization


def validate_stage(stage, files, routes, pressure):
    paths = {p.relative_to(stage).as_posix() for p in stage.rglob("*")
             if p.is_file() or p.is_symlink()}
    if paths != files.keys():
        raise ValueError(f"staged file set differs from preview: {sorted(paths ^ files.keys())}")
    for rel in files:
        path = stage / rel
        if not path.is_file() or path.is_symlink() or not path.stat().st_size:
            raise ValueError(f"invalid staged file: {rel}")
        if path.suffix in (".md", ".mdc", ".yaml") and re.search(
                r"FILL:|FILLED:|\{\{[^}]+\}\}|<trigger phrase|<condition [0-9]|<project-specific|"
                r"<中文标签>|<中文触发|<!-- FITTED_(?:START|END) -->", path.read_text(encoding="utf-8")):
            raise ValueError(f"unresolved materialization markers in {rel}")

    base = stage / skill
    manifest = base / "routing.yaml"
    if manifest.exists() and manifest.read_text(encoding="utf-8") != files[f"{skill}/routing.yaml"]:
        raise ValueError("staged routing.yaml no longer matches the selected tasks")
    # Path integrity catches broken targets. Also reject lost links to present
    # rules, even when another task still happens to reference those rules.
    rules = [base / "rules" / filename for filename in ("project-rules.md", "coding-standards.md")]
    if "external_writes" in pressure and permission not in rules[0].read_text(encoding="utf-8"):
        raise ValueError("external write authority rule missing from rules/project-rules.md")
    if rules[0].is_file():
        readers = {base / path: key for path, (key, _) in routes.items() if key not in nonmutating}
        if not readers:
            readers[base / "SKILL.md"] = ""
        for reader, key in readers.items():
            reached = set()
            pending = [reader]
            while pending:
                source = pending.pop()
                if source in reached:
                    continue
                reached.add(source)
                content = re.sub(r"<!--.*?-->", "", source.read_text(encoding="utf-8"), flags=re.S)
                targets = {(source.parent / link).resolve()
                           for link in re.findall(r"\]\(([^ #)]+)", content)}
                if source == reader and key in write_phases:
                    phase = base / write_phases[key]
                    if targets != {phase}:
                        raise ValueError(f"{reader.name} must lead only to {write_phases[key]}")
                    pending.append(phase)
                    continue
                for destination in targets:
                    if destination.parent == base / "rules" and destination.is_file():
                        pending.append(destination)
            for rule in rules:
                if rule not in reached:
                    raise ValueError(f"{reader.name} does not activate rules/{rule.name}")

    # Full smoke includes content conformance when a fitted manifest exists.
    command("bash", catalog / "scripts/smoke-test.sh", name, "--phase", "8",
            "--workspace-root", str(stage), cwd=stage)
    if manifest.is_file():
        command("bash", catalog / "scripts/route-reachability.sh", cwd=base)


def render_stage(stage, files, routes, pressure):
    for rel, content in files.items():
        destination = stage / rel
        destination.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(content, Path):
            shutil.copy(content, destination)
        else:
            destination.write_text(content, encoding="utf-8")
    base = stage / skill
    if f"{skill}/conformance.yaml" in files:
        contract = base / "conformance.yaml"
        contract.write_text(command("bash", root / "scripts/render-fitted-conformance.sh",
                                    contract, cwd=stage), encoding="utf-8")
    if f"{skill}/routing.yaml" in files:
        command("bash", base / "scripts/sync-routing.sh", name, cwd=stage)
    validate_stage(stage, files, routes, pressure)


def apply(stage, files):
    # Never overwrite a newly appeared entry or remove a pre-existing parent.
    created, directories = [], []
    preflight()
    try:
        for rel in files:
            source, destination = stage / rel, target / rel
            directory = target
            for part in Path(rel).parent.parts:
                directory /= part
                if directory.is_symlink():
                    raise ValueError(f"refusing symlink parent {directory}")
                if not directory.exists():
                    directory.mkdir()
                    directories.append(directory)
            with source.open("rb") as src, destination.open("xb") as dst:
                created.append(destination)
                shutil.copyfileobj(src, dst)
            shutil.copymode(source, destination)
            if destination.read_bytes() != source.read_bytes():
                raise ValueError(f"scaffold write verification failed: {rel}")
    except BaseException:
        for item in reversed(created):
            try:
                item.unlink()
            except OSError as error:
                print(f"FAIL: rollback of {item}: {error}", file=sys.stderr)
        for directory in reversed(directories):
            try:
                directory.rmdir()
            except OSError as error:
                print(f"FAIL: rollback of {directory}: {error}", file=sys.stderr)
        print("FAIL: scaffold apply rolled back newly created paths", file=sys.stderr)
        raise


def main():
    text(summary, "Summary")
    preflight()
    preserved, review = inventory_entries()
    sources = read_sources(preserved)
    line_count = sum(len(content.splitlines()) for content in sources.values())
    tasks, pressure, harnesses = session_evidence() if evidence_path else infer(sources, preserved)
    if "update-upstream" in tasks:
        pressure.add("upstream")
    files, routes, materialization = select_files(tasks, pressure, harnesses, line_count, preserved)
    routed = f"{skill}/routing.yaml" in files

    def admitted(key):
        return "admitted" if f"{skill}/workflows/{key}.md" in files else "deferred"

    with TemporaryDirectory(prefix="sba-") as tmp:
        stage = Path(tmp).resolve()
        render_stage(stage, files, routes, pressure)
        print("EVIDENCE INVENTORY:")
        print(f"  evidence_files={len(sources)} preserved_entries={len(preserved)} source_lines={line_count} "
              f"recurring_signals={len(tasks)} harness_signals={len(harnesses)}")
        print(f"  workflow_pressure={int(bool(routes))} managed_execution_pressure={int('managed_execution' in pressure)} "
              f"closure_pressure={int('closure' in pressure)} validation_pressure={int('validation' in pressure)} "
              f"upstream_pressure={int('upstream' in pressure)}")
        print(f"  external_write_pressure={int('external_writes' in pressure)}")
        print(f"DERIVED RESPONSIBILITIES: direct_route={'no' if routed else 'yes'} "
              f"shared_routing={'yes' if routed else 'no'}")
        print(f"  managed_execution={admitted('task-execution')} closure_owner={admitted('task-closure')}")
        for rel in preserved:
            print(f"PRESERVE: {rel} (Agent must migrate its meaning and keep the local shell hook)")
        for rel, owner in review.items():
            print(f"REVIEW: {rel} (formal owner missing: {owner}; preserve registration until ownership is resolved)")
        for rel in files:
            print(f"CREATE: {rel}")
        if mode != "apply":
            print("DRY-RUN: target unchanged; the evidence plan is session-scoped and was not written to the target")
            return
        apply(stage, files)
    if preserved:
        print("READY FOR SEMANTIC MERGE: evidence-selected Skill staged; preserved entries still require "
              "Agent-led merge and migration-evidence verification")
    else:
        print("APPLIED: evidence-selected Skill created; generated owners passed marker/path staging checks")
    print(f"APPLIED RESPONSIBILITIES: materialization={materialization} routed={int(routed)}")


project_rules = """# Project Rules

- Preserve existing project instruction meaning until each source clause has
  an evidence-backed destination or explicit exclusion.
- Make the smallest change that satisfies the selected task and verify it at
  the repository-owned boundary.
- Do not expand completion to historical tasks, adjacent repositories, or
  implicit follow-up delivery.
"""

coding_standards = """# Coding Standards

- Keep changes local to the smallest owner that can preserve the invariant.
- Use the repository's existing formatter, linter, and test commands when
  evidence identifies them; do not invent a framework or threshold.
- Comment non-obvious ownership, failure, and recovery boundaries only.
"""

gotchas = """# Observed Gotchas

The source inventory contains a recurring pitfall signal. Before adding a
project-specific entry, reproduce the symptom and record its cause, boundary,
and fitted verification here; do not fill this file with generic advice.
"""

specialized = {
    "define-requirement": """## Use When

Use this procedure when the requested result is to discuss, brainstorm,
clarify, correct, or confirm desired behavior before implementation planning.

## Requirement Definition

1. Preserve clear user wording and its authority. Evaluate only dimensions that
   can change this result: goal; scope, non-goals, and preservation;
   decision-bearing model/flow/state/order/interaction; rules and constraints;
   and observable, falsifiable acceptance. This is not a fixed questionnaire.
2. Inspect only the smallest project evidence that can resolve the current
   uncertainty. Discover Current owners, paths, behavior, feasibility, cost,
   and risk from the project instead of asking the user for technical facts.
3. Separate confirmed desired meaning, Current facts, assumptions, real
   risks/conflicts, and remaining normative choices. Code may falsify a premise
   but cannot choose desired product meaning.
4. If every activated user-owned choice is closed, return `requirement-ready` without another confirmation turn.
   Otherwise present the current understanding, name the real risk/conflict, ask the minimum normative question, and stop.
5. Discuss one load-bearing normative topic at a time. When it is unresolved,
   include current understanding, decisive evidence/constraints, material
   risk/trade-off, the Agent recommendation, and at most one minimum question;
   when it is clear, ask none.

## Boundary

Acceptance belongs to the Requirement; tests, browser/runtime checks, and human
review are later proof choices.
This procedure does not produce an implementation Plan, Task Breakdown, code mutation, or proof command.
Keep the Requirement Session-only by default.
Create or update the smallest Governing Requirement only when the user explicitly requests a Requirement/PRD artifact,
or an independent reader, review, recovery, validator, lifecycle, or handoff
needs it; first prove the real project code root and local archive contract.
Complexity and activity alone are not pressure.
A later Plan links this owner one way and cannot copy, narrow, resolve, or update it.
""",
    "plan-feature": """## Use When

Use this procedure to derive an implementation Plan from an already confirmed
Requirement. Desired-behavior discussion returns to Requirement Definition.

## Planning Sequence

1. Consume a named `requirement-ready` source without rewriting its goal,
   scope, flow/model, rules/constraints, preservation, or acceptance.
2. Project Goal, Done When, and material Boundaries into a Task Anchor.
3. Prove the canonical owner, Current behavior, Current -> Target, affected
   path, and material technical risks from project evidence.
4. Reach `implementation-ready` before deriving technical options, Task
   Interfaces, implementation order, or proof commands.
5. Map Requirement acceptance to the cheapest truthful proof, then return the implementation Plan.
   If a test needs an unstated expected result, return that
   question to Requirement Definition.

## Boundary

The Plan is a revisable implementation means and does not execute mutation.
Ordinary planning creates no persistent artifact unless explicit handoff,
review, recovery, conflict, or lifecycle pressure requires one.
Requirement-only artifact delivery stays in Requirement Definition.
Any durable implementation Plan is a separate one-way consumer under the local archive contract.
It never stores technical Plan content or lifecycle state in the Governing Requirement file.
""",
}


try:
    main()
except (OSError, ValueError) as exc:
    print(f"FAIL: {exc}", file=sys.stderr)
    raise SystemExit(2)
PY
