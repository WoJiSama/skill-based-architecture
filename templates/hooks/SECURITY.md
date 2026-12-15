# Hook Injection — Trust Boundary

The SessionStart hook (`templates/hooks/session-start`) resolves one router path for a recovery hint on `/clear` or `/compact`. It never copies file contents into context. Use a trusted path because the agent may follow it. In a single-skill repo this is usually `skills/<name>/SKILL.md`; in a multi-skill repo it should be `skills/router/SKILL.md` or the file named by `SKILL_ROUTER_PATH`.

The workflow-state hook (`templates/hooks/workflow-state`) reads `.skill-workflow-state`, then injects the matching `[workflow-state:<status>]` block from the named workflow file. This is intentionally narrow: one state file, one allowlisted workflow path, one block. Absolute paths, `..`, and symlink components are ignored.

Review what each hook actually emits. Any text it returns as context can influence the agent on every matching event.

Three consequences:

1. **Never write external/untrusted content to a hook-injected file.** Web page contents, search results, third-party API responses, user-submitted strings, and anything fetched by the agent mid-session go in a *non-injected* file (e.g. `references/findings.md`, `references/gotchas.md`). They are read explicitly by the workflow when needed, never auto-injected.

2. **Review the selected router and any hook-read file as project instructions.** The recovery hook emits a path. Its target can influence the next decision when the agent follows that path.

3. **Review hook changes with the same rigor as CI config.** A new hook widens the trust surface. A hook that injects `$(pwd)/*.md` reads whatever an attacker can drop into the working directory. Pin one router path; don't inject globs or every skill file.

**Concrete rule:** if a file is on any hook's read path, write only project-maintainer-authored content to it. Research, user input, web fetches, and LLM-generated summaries route elsewhere.

Origin: trust-boundary principle condensed from [OthmanAdi/planning-with-files](https://github.com/OthmanAdi/planning-with-files).
