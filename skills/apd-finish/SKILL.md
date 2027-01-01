---
name: apd-finish
description: MANDATORY after every successful APD pipeline commit. Use as soon as the pipeline reports commit done — verifies tests from a clean state, shows the pipeline report, presents four options (push, push+PR, keep local, discard), executes the user's choice. Triggers on "after commit", "push", "PR", "pull request", "deploy", "next", "pipeline done", "shipped", commit hash present in pipeline state.
effort: high
allowed-tools: Read Bash
---

# APD Finish

## The Iron Law

```
NO PUSH WITHOUT USER DECISION FIRST
```

The pipeline produced a commit. Now the user decides what happens with it. Never auto-push, never assume.

## When to use / When to skip

**Use when:**
- A pipeline cycle just produced a successful commit
- All four pipeline phases (spec → builder → reviewer → verifier) are complete
- The user has not yet made a push/PR/keep/discard decision

**Skip when:**
- The pipeline failed before commit — go back to `apd-debug`, not finish
- The user has already pushed — there is nothing to decide
- This is a hotfix outside the pipeline — different decision flow, don't apply pipeline summary template

## Process

```dot
digraph finish {
    VERIFY [label="1. Verify\ntests pass"];
    OPTIONS [label="2. Present options"];
    PUSH [label="Push to remote"];
    PR [label="Push + Create PR"];
    KEEP [label="Keep local"];
    DISCARD [label="Discard (confirm)"];

    VERIFY -> OPTIONS;
    OPTIONS -> PUSH [label="1"];
    OPTIONS -> PR [label="2"];
    OPTIONS -> KEEP [label="3"];
    OPTIONS -> DISCARD [label="4"];
}
```

### Step 1: Verify

```bash
git log --oneline -1
bash "$(git rev-parse --show-toplevel)/.claude/scripts/verify-all.sh"
```

If tests fail → fix before proceeding.

### Step 2: Pipeline Report

```bash
bash "$(git rev-parse --show-toplevel)/.claude/bin/apd" report
```

Show the formatted pipeline recap so the user sees what was done before deciding.

### Step 2b: Did this run teach the project anything?

If the run ACCEPTED any adversarial or supervision finding, ask one question
before moving on: **does it generalize?** A finding is an instance; the thing
worth keeping is the class.

- The fix already landed in code — that part is done.
- If the same shape can appear in another module, another handler, another task,
  record it once so the next builder meets the class instead of the instance:

  ```bash
  bash .claude/bin/apd pipeline lesson "<the rule, as a class>" "<what it cost>"
  bash .claude/bin/apd pipeline show lessons   # what the project already knows
  ```

  Builders are told to read `.apd/lessons.md` before they start, so a recorded
  class is education that arrives automatically on every future dispatch.

Write the RULE, not the patch: if it only makes sense for one file it belongs in
a code comment. **Do not record a lesson for every finding** — a file past ~20
entries gets skimmed rather than read, and then it teaches nothing. One good
class beats five restatements of the same run. Commit the file; it is team
knowledge, not session state.

### Step 3: Present Options

```
Pipeline complete. What would you like to do?

1. Push to remote (current branch)
2. Push and create a Pull Request
3. Keep local (I'll handle it)
4. Discard this work
```

### Step 4: Execute

#### Option 1: Push
```bash
# Resolve the push remote first — never assume "origin" (handles esir, upstream, etc.)
REMOTE=$(bash .claude/bin/apd git-remote) && APD_ORCHESTRATOR_COMMIT=1 git push -u "$REMOTE" <branch>
```

#### Option 2: Push + PR
```bash
REMOTE=$(bash .claude/bin/apd git-remote) && APD_ORCHESTRATOR_COMMIT=1 git push -u "$REMOTE" <branch>
gh pr create --title "<feature>" --body "$(cat <<'EOF'
## Summary
<what changed>

## APD Pipeline
- Spec: approved
- Builder: <agents used>
- Reviewer: code-reviewer (opus/max) — verdict: PASS
- Verifier: all tests pass
- Pipeline duration: <time>

## Test Plan
- [ ] <verification steps>
EOF
)"
```

#### Option 3: Keep
Report branch name and status. Done.

#### Option 4: Discard
**Require typed confirmation:** "Type 'discard' to confirm."
```bash
git checkout main
git branch -D <branch>
```

## Red Flags — STOP

| Thought | Reality |
|---------|---------|
| "User probably wants me to push" | Never assume. Ask. |
| "I'll push and create PR in one go" | User might want to review locally first. |
| "Skip verification, we just ran tests" | Verify again. Something might have changed. |
| "Force push to fix the branch" | Never force push. guard-git blocks it anyway. |
| "Push to origin" | The remote may not be `origin` (e.g. `esir`). Run `apd git-remote` — never assume. |

## Rules

- **Never push without asking the user first**
- **Never force-push** (guard-git blocks this anyway)
- **Resolve the push remote with `apd git-remote`** — never hardcode `origin`. If it exits
  non-zero (ambiguous), ask the user or pin it with `apd git-remote --set-remote <name>`
- **Always verify tests** before presenting options
- **PR body must include APD pipeline summary** — proves the work was reviewed

## Examples

**Example 1 — Clean pipeline, user picks Push.**

*Input:* `apd pipeline status` shows commit done. `verify-all.sh` returns green. User has not yet decided.

*Output:*
```
Pipeline complete. What would you like to do?

  1. Push to remote (current branch)
  2. Push and create a Pull Request
  3. Keep local (I'll handle it)
  4. Discard this work

> 1

REMOTE=$(bash .claude/bin/apd git-remote) && APD_ORCHESTRATOR_COMMIT=1 git push -u "$REMOTE" feature/order-refund
→ https://github.com/org/repo/tree/feature/order-refund
```

**Example 2 — Verifier red blocks the finish menu.**

*Input:* Pipeline reports commit done, but rerunning `verify-all.sh` from clean shows two failing integration tests (`OrderRefundSpec.refundFailsTwice`, `WebhookSpec.signatureMismatch`).

*Output:* Do NOT present the four options. Hand off to apd-debug:
```
Verifier red after commit:
  - test/integration/OrderRefundSpec.refundFailsTwice
  - test/integration/WebhookSpec.signatureMismatch

Switching to apd-debug — Phase 1: trace data flow on the two failures.
```

**Example 3 — User picks PR, body carries the pipeline summary.**

*Input:* User picks option 2 after a clean pipeline (6 R-criteria, 11m 32s, adversarial 5/3/2).

*Output:* PR opened with this body:
```markdown
## Summary
Add idempotent POST /orders/:id/refund with audit log.

## APD Pipeline
- Spec: approved
- Builder: backend-api (sonnet/xhigh)
- Reviewer: code-reviewer (opus/max) — verdict: PASS
- Adversarial: 5/3/2 (total/accepted/dismissed)
- Verifier: all tests pass
- Duration: 11m 32s

## Test Plan
- [ ] POST /refund twice with same Idempotency-Key → second is a no-op
- [ ] webhook fires exactly once on the first call
```
Return the PR URL to the user; do not auto-start a new pipeline.

## Exit criteria

You're done when:
- The run's processes, containers, databases and temporary files have been released (the list the reset printed)
- Tests have been verified from a clean state — green
- The pipeline report has been shown to the user
- The user has explicitly picked one of the four options (typed, not implied)
- The chosen option has been executed end-to-end (push completed, PR URL returned, branch deleted, etc.)
- For Discard: the user typed `discard` literally before any branch was removed

## Hand-off

- This is a **terminal skill** — when it completes, the cycle is closed
- If verification fails at Step 1 → switch to `apd-debug` (do NOT present finish options on red tests)
- After option 1/2 success → return push/PR URL to the user; do not auto-start a new pipeline
