# Getting Started with APD

From zero to your first pipeline commit.

APD runs on two AI coding runtimes:

- **Part A — Claude Code** (the original target; plugin-based install)
- **Part B — OpenAI Codex** (dual-runtime support; MCP-based install)

Pick the runtime you use. The pipeline semantics (spec → builder → reviewer → verifier → commit) are identical; only the adapter differs.

## Shared prerequisites

- `git` and `bash`
- `jq` installed (`brew install jq` on macOS, `apt install jq` on Linux) — required by both runtimes
- A git repository with some code in it

---

# Part A — Claude Code

## A-Prerequisites

- [Claude Code](https://docs.anthropic.com/en/docs/claude-code) **v2.1.295+** recommended (v2.1.139+ minimum)

> APD checks your Claude Code version automatically on session start. If it is below the recommended version, you will see a warning with instructions to update.

## Step 1 — Add the marketplace (one time)

> **Codex users:** see **Part B** below. Marketplace install works on
> Codex 0.124+ (the earlier 0.121.0 block from openai/codex#18258 was
> resolved upstream). CC users: marketplace works as documented here.

```console
> /plugin marketplace add zstevovich/claude-apd
```

## Step 2 — Install for your project

Open Claude Code **in your project directory** and install at project scope:

```console
~/Projects/my-project $ claude
> /plugin install claude-apd@zstevovich-plugins
```

Select **"Install for all collaborators on this repository (project scope)"**. This ensures hooks only fire in this project and teammates get the plugin automatically.

## Step 3 — Initialise

Start a new session, then run:

```console
~/Projects/my-project $ claude
> /apd-setup
```

> **Note:** Start a new session after installing — skills register on session start.

The skill will ask for:
- Project name and path
- Stack (backend, frontend, database)
- Ports
- Figma URL (optional)
- Miro board URL (optional)
- GitHub Projects URL (optional)

It will then:
- Replace all `{{PLACEHOLDER}}` values
- Detect your directory structure and propose agents
- Create agent files with correct scope and hooks
- Configure build/test commands

## Step 4 — Verify the setup

```console
> bash .claude/bin/apd verify
```

> **Expected result:** All checks pass across 10 categories (prerequisites, structure, hooks, placeholders, CLAUDE.md, agents, guards, pipeline E2E, verify-all.sh, gitignore). The verification runs 50+ checks — the exact number depends on your agent count.

If you see any FAIL items, follow the instructions in the output to fix them.

---

## Step 5 — Your first pipeline task

### 5.1 Load the pipeline guide, then write the spec card

Every task starts by loading `/apd-pipeline-guide` — the pipeline operating
manual. It walks through the gate at each advance, the plan and rationale file
contracts, and writes `.apd/pipeline/.guide-marker`; the spec advance
hard-blocks without it (no skip flag). If the task scope is vague, load
`/apd-brainstorm` first to converge on a design with the user.

Then write `.apd/pipeline/spec-card.md` with acceptance criteria using R* format:

```markdown
## Add user login endpoint
**Goal:** POST /api/auth/login accepting email + password, returning JWT.
**Effort:** high
**Out of scope:** Registration, password reset.
**Acceptance criteria:**
- R1: Returns 200 with JWT on valid credentials
- R2: Returns 401 on invalid credentials
- R3: Password compared via bcrypt
**Affected modules:** src/Auth/
**Risks:** None — new endpoint, no existing code affected.
**Rollback:** Delete the handler file.
**Human gate:** No — new endpoint, does not change existing API.
```

Share with the user. Wait for approval before proceeding. Then advance:

```console
> bash .claude/bin/apd pipeline spec "Add user login endpoint"

  APD ■ Spec: "Add user login endpoint"
  ■ spec → ■ builder → □ reviewer → □ verifier → commit

    Next steps:
    1. Write .apd/pipeline/implementation-plan.md (files + changes + ### Agents section)
    2. Dispatch project builders: Agent({ subagent_type: "<agent-name>", ... })
    3. Dispatch project reviewer: Agent({ subagent_type: "code-reviewer", ... })
       NEVER use superpowers: or feature-dev: agents — pipeline will BLOCK
```

> **Max 7 acceptance criteria per spec.** Larger features must be decomposed into smaller pipeline cycles. The spec is frozen after this step — cannot be modified mid-pipeline.

### 5.2 Write the implementation plan

Write `.apd/pipeline/implementation-plan.md`:

```markdown
## Implementation Plan: Add user login endpoint

### Agents
**Implements:** none

- backend-builder

### Files to create
**Implements:** R1, R2, R3

- `src/Auth/LoginHandler.cs` — POST endpoint, validates credentials, returns JWT

### Files to modify
**Implements:** none

- `src/Auth/AuthModule.cs` — register the new endpoint

### Notes
**Implements:** none

- Use bcrypt for password comparison (existing UserService.VerifyPassword)
```

> **Every `### Section` needs an `**Implements:**` header** — functional sections
> map to R-ids, scaffolding sections (Agents, Notes, Files to modify/create with
> no direct R mapping) use `none`. The builder advance hard-blocks otherwise
> (`verify-plan-spec`, strict by default).

### 5.3 Dispatch a builder

```console
> dispatch backend-builder with the approved spec and plan
```

The builder agent will:
- Read the implementation plan and spec card
- Implement the code (max 3–4 edit operations)
- Add `@trace R1`, `@trace R2`, `@trace R3` markers in test files
- Stay within its allowed scope (`guard-scope` enforces this)
- Not commit anything (`guard-git` blocks it)

When done:

```console
> bash .claude/bin/apd pipeline builder

  APD ■ Builder Complete  +4m 12s
  ■ spec → ■ builder → ■ reviewer → □ verifier → commit
```

### 5.4 Run the reviewer

```console
> dispatch code-reviewer to review the builder's changes
```

The reviewer looks for bugs, edge cases, and security issues. It does not suggest style changes. If the reviewer finds issues, the builder fixes them. Then:

```console
> bash .claude/bin/apd pipeline reviewer

  APD ■ Reviewer Complete  +3m 33s
```

### 5.5 Run the verifier

```console
> bash .claude/bin/apd pipeline verifier

  APD ■ COMMIT ALLOWED  total: 9m 20s
  ■ spec → ■ builder → ■ reviewer → ■ verifier → commit
    Ready: APD_ORCHESTRATOR_COMMIT=1 git commit ...
```

### 5.6 Commit

```console
> git add src/Auth/LoginHandler.cs tests/Auth/LoginTests.cs
> APD_ORCHESTRATOR_COMMIT=1 git commit -m "feat: add user login endpoint"
```

The commit will:
1. Check that all pipeline steps are complete (`pipeline-gate`)
2. Run build + test verification (`verify-all.sh`)
3. Check spec traceability — all R* criteria have @trace markers in tests
4. If everything passes — commit succeeds
5. Pipeline resets automatically, session log entry generated

You are now ready for the next task.

---

## What happens if you skip a step?

```
> APD_ORCHESTRATOR_COMMIT=1 git commit -m "feat: something"

BLOCKED: Pipeline steps not completed!
  [DONE] spec
  [DONE] builder
  [----] reviewer ← MISSING
  [----] verifier ← MISSING
```

The commit is blocked. Complete the missing steps first.

## What happens if an agent misbehaves?

```
# Agent tries to commit:
BLOCKED: git commit is only allowed with APD_ORCHESTRATOR_COMMIT=1 prefix.

# Agent writes outside its scope:
BLOCKED: File apps/frontend/App.tsx is outside allowed scope.
   Allowed paths: src/ tests/

# Agent tries to read secrets:
BLOCKED: Access to sensitive files not permitted.

# Orchestrator touches .apd/pipeline/ via bash:
BLOCKED: Bash write to protected pipeline state directory.
   Bash access to .apd/pipeline/ is blocked. Use the right channel:
     READ state      → apd pipeline show [spec|plan|state]
     WRITE your file → Write/Edit tool (spec-card.md, implementation-plan.md, ...)
     ADVANCE phase   → apd pipeline <spec|builder|reviewer|verifier|reset>
```

All blocks are logged to `guard-audit.log` with agent ID and timestamp.

---

## Diagnostics

```console
> bash .claude/bin/apd doctor
```

Shows: pipeline state, spec card validation, spec freeze hash, implementation plan, agent registry, guard coverage, trace coverage, adversarial review, GitHub sync, plugin version. Identifies problems with fix instructions.

---

## Quick reference

| Command | What it does |
|---------|-------------|
| `apd pipeline spec "Task"` | Start a new task (requires spec-card.md) |
| `apd pipeline builder` | Mark builder step complete (requires implementation-plan.md) |
| `apd pipeline reviewer` | Mark reviewer step complete |
| `apd pipeline verifier` | Mark verifier step complete |
| `apd pipeline status` | Show current pipeline state |
| `apd pipeline rollback` | Undo the last step |
| `apd pipeline metrics` | Show pipeline performance dashboard |
| `apd doctor` | Full pipeline diagnostics |
| `apd verify` | Full setup verification (50+ checks) |
| `apd verify --no-e2e` | The same without the synthetic end-to-end pipeline — it never touches `.apd/pipeline/` |
| `apd trace` | Check spec traceability coverage |
| `apd init` | Initialize or update APD in a project; ends with the verification without the end-to-end test (`apd verify` runs that) |
| `apd profile <name>` | Switch the agent model profile (burn / cruise / eco) |
| `apd roles list` | Show the 8 generic developer roles |
| `apd run-role <role> --launch` | Enter CC **as** the role — charter (scope/boundary) injected automatically (producer = own worktree, operator = main checkout) |
| `apd sync-role` | (from inside a worktree) merge the integration branch in — surfaces conflicts early |
| `apd merge-role <role>` | Read-only gate: is the role's branch ready to merge? |

All commands: `bash .claude/bin/apd <command>`

### Parallel work (optional)

For two independent features at once, give each producer role its own git worktree:

```bash
bash .claude/bin/apd run-role backend     # backend's worktree (feature branch + isolated pipeline)
bash .claude/bin/apd run-role frontend    # a second, parallel worktree — no collision
# ...work in each (run-role --launch enters a CC session in the worktree)...
bash .claude/bin/apd sync-role            # (inside a worktree) merge develop in periodically — early conflict = signal
bash .claude/bin/apd merge-role backend   # gate prints the git merge when backend-work is ready
```

Producer roles (backend/frontend/mobile/backoffice/reporting) get a worktree; operator roles (devops/debug/master) run in the main checkout — but both `run-role --launch` enter a CC session with the role's charter (scope + boundary) injected automatically, no manual prompt. Long-running worktrees drift, so `sync-role` (run from inside the worktree) merges the integration branch back in to surface conflicts early; the producer charter reminds the agent to do this. The merge gate never runs the merge — it advises, you merge. See the README "Parallel work" section for the full model.

---

---

# Part B — OpenAI Codex

APD runs on Codex through an MCP server. The orchestrator (main Codex model) plays all pipeline roles inline — there is no sub-agent dispatch — and APD enforces scope via the `apd_guard_write` MCP tool before every file write.

> **Marketplace install is the recommended path on Codex 0.124+** —
> upstream resolved openai/codex#18258. The direct-drop path below is
> preserved as a legacy/dev option (clone-and-PATH for working on the
> framework itself, or for stuck pre-0.124 environments).

## B-Prerequisites

```bash
# macOS
brew install uv jq
# make sure python3 is on PATH (xcode-select --install if not)
codex features enable codex_hooks   # one-time, global
```

Linux: install `uv`, `python3`, `jq`, and `codex` through your distro's package manager. Codex CLI via `npm i -g @openai/codex` or the [upstream installer](https://github.com/openai/codex).

## B-Step 0 — Get APD on your machine

**Recommended (Codex 0.124+):** marketplace install.

```bash
codex plugin marketplace add zstevovich/claude-apd
codex plugin marketplace upgrade codex-apd
```

Then enable in `~/.codex/config.toml`:

```toml
[plugins."apd@codex-apd"]
enabled = true
```

APD's manifest lives at `.agents/plugins/marketplace.json` per Codex spec; the MCP server self-registers via the plugin-shipped `.mcp.json` (no manual `[mcp_servers.apd]` block required for the plugin runtime — `install-codex-config` still writes a project-level override so the Codex TUI approval prompt is suppressed).

> **Legacy / dev path (pre-0.124 or framework development):** clone the repo and put `apd` on your PATH.
> ```bash
> git clone https://github.com/zstevovich/claude-apd ~/apd
> export PATH="$HOME/apd/bin:$PATH"   # add to ~/.zshrc or ~/.bashrc
> ```
> Useful for working on the framework itself (`~/Projects/apd-template`) or for old Codex builds where openai/codex#18258 was still open.

## B-Step 1 — Install APD on your project

From the project directory:

```bash
apd cdx init
```

This scaffolds:

- `.codex/config.toml` — registers the APD MCP server with Codex
- `.codex/hooks.json` — PreToolUse Bash hook routed to guard-bash-scope
- `.codex/bin/apd` — shortcut wrapper
- `.apd/config` — APD activation marker
- `.apd/rules/workflow.md` — pipeline workflow rules (paths rewritten to `.codex/`)
- `.apd/memory/{MEMORY,status,session-log}.md` — memory tree
- `.apd/agents/` — empty; populate next
- `AGENTS.md` — Codex project context (the analogue of CLAUDE.md)

The installer is idempotent — safe to re-run. Hybrid projects that already have `.claude/` skip the `.apd/` scaffold.

## B-Step 2 — Scaffold agent definitions

Pick the roles you want APD to enforce scope for. Five templates ship:

| Name | Default scope |
|------|---------------|
| `code-reviewer` | read-only |
| `backend-builder` | `src/`, `config/` |
| `frontend-builder` | `assets/`, `templates/` |
| `testing` | `tests/` |
| `adversarial-reviewer` | read-only |

```bash
apd cdx agents list                               # show available + installed
apd cdx agents add code-reviewer
apd cdx agents add backend-builder src/ config/   # override default scope
apd cdx agents add testing tests/
```

Each `add` writes `.apd/agents/<name>.md` with Codex-native frontmatter (no CC `hooks:` field) and substitutes `{{PROJECT_NAME}}`. Refuses to overwrite existing files unless `--force` is passed.

## B-Step 3 — Fill in `AGENTS.md`

Open `AGENTS.md` and replace the `Project context` block with your stack, entry points, test commands, and conventions. The upper sections (pipeline model, APD tool table, order of operations, rules/memory pointers, scope enforcement) are already filled in — don't rewrite them.

## B-Step 4 — Audit the setup

```bash
apd cdx doctor
```

Expected output: **PASS: N, FAIL: 0, WARN: M**. Doctor verifies prerequisites, global Codex config, `.codex/` wiring, `.apd/` content, AGENTS.md, and the MCP server (Python syntax + all 9 tools registered). Non-zero exit = number of failed checks.

## B-Step 4b — Install the Codex skills (optional but recommended)

Codex doesn't have CC's slash-skill system, but APD ships its Codex skill set (`apd-pipeline-guide`, `apd-brainstorm`, `apd-tdd`, `apd-debug`, `apd-finish`, `apd-audit`, `apd-github`, `apd-miro`) that the orchestrator can load by reference. Drop them into `~/.codex/skills/`:

```bash
apd cdx skills install                              # registers the skill set
apd cdx skills status                               # show install state
```

In a Codex session the orchestrator can then invoke them as `$apd-pipeline-guide`, `$apd-tdd`, `$apd-brainstorm`, etc. On Codex 0.124+, the marketplace install (B-Step 0 above) also surfaces these skills in the `/` slash menu; `apd cdx skills install` (default since v5.0.8) wires the same registration. The `--legacy-symlink` mode is preserved for backward compatibility but deprecated — prefer the marketplace path.

## B-Step 5 — Start a Codex session

```bash
cd /path/to/project
codex
```

Inside the session:

```
run apd_ping
```

Expected response:
```json
{
  "ok": true,
  "version": "4.7.20",
  "plugin_root": "/Users/you/.codex/...",
  "project_dir": "/path/to/project",
  "runtime": "codex"
}
```

## B-Step 6 — Your first pipeline task on Codex

The flow mirrors Part A's Step 5 exactly, but commands go through MCP tools instead of `Agent(...)` dispatch:

1. Write `.apd/pipeline/spec-card.md` with `R*` acceptance criteria (max 7)
2. Ask Codex: `run apd_advance_pipeline('spec', 'Add user login')`
3. Write `.apd/pipeline/implementation-plan.md`
4. Implement the changes yourself through Codex — before each file write the orchestrator must call `apd_guard_write(apd_role='<role>', file_path='<path>')`. The server reads scope from `.apd/agents/<role>.md` — you cannot widen it from the call. Exit 2 = BLOCKED (out of scope). The argument is `apd_role` (not `role`) to dodge Codex's multi_agent role-mismatch approval prompt.
5. `run apd_advance_pipeline('builder')`
6. Review the diff inline (orchestrator plays the reviewer role on Codex), then `run apd_advance_pipeline('reviewer')`
7. `run apd_advance_pipeline('verifier')` — this invokes `apd_verify_step()` which runs `.codex/bin/verify-all.sh` (or the framework default) and blocks on failure
8. Optional adversarial pass: `run apd_adversarial_pass(total=3, accepted=2, dismissed=1)`. When `total=0`, you must pass substantive `notes` describing what categories you examined and why nothing was flagged — empty 0/0/0 is rejected.
9. Commit normally — `APD_ORCHESTRATOR_COMMIT=1 git commit -m "..."` from a terminal outside Codex, since Codex does not ship a Git tool hook today

## B-Quick reference (Codex adapter)

| Command | What it does |
|---------|-------------|
| `apd cdx init` | Install APD into `.codex/` + scaffold `.apd/` on pure-Codex projects |
| `apd cdx agents list` | Show templates and installed agents |
| `apd cdx agents add <name> [scope ...]` | Scaffold an agent definition |
| `apd cdx skills install` | Register phase skills via the local Codex plugin marketplace (default since v5.0.8; surfaces them in `/` on 0.124+) |
| `apd cdx skills install --legacy-symlink` | Direct-drop symlink mode (deprecated fallback for pre-0.124 environments) |
| `apd cdx skills status` | Show install state for both modes |
| `apd cdx doctor` | Runtime-aware setup audit |
| `apd cdx test` | E2E smoke test (no Codex CLI required) |
| `apd cdx help` | Full help with prerequisites + typical flow |

Via MCP inside a Codex session: `apd_ping`, `apd_doctor`, `apd_advance_pipeline(step, arg?)`, `apd_guard_write(apd_role, file_path)`, `apd_verify_step()`, `apd_adversarial_pass(total, accepted, dismissed, notes="")`, `apd_list_agents()`, `apd_pipeline_state()`, `apd_pipeline_metrics(limit=N)`.

---

## Next steps

- Read the full [README](README.md) for architecture details and integration guides
- Explore the [example project](examples/nodejs-react/) to see a fully configured setup
- Try the [interactive demo](https://zstevovich.github.io/claude-apd/demo/)
