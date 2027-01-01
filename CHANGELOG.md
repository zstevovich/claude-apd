# Changelog

## v8.4.0 — 2027-01-01

**The end of a run asks for its resources back.** Cycles left temporary files, test databases, containers and processes behind until the disk or the memory was full. On one developer machine a single session held about 50 GB of temporary files, and 53 of 56 Docker volumes were unused.

- Every agent cleans up before it reports: it stops its processes, removes its containers and databases with their volumes, and deletes its temporary files and copies. Anything the next step needs is named in the report.
- The orchestrator releases the rest after the commit, checks that it is gone, and says so in one line. This also holds for a run that was rolled back or abandoned (`workflow.md` §4b, flow step 8b).
- The reminder arrives by itself: after a signed commit the post-commit hook hands the list to the model, and `apd pipeline reset` prints it.
- Only what the run created. Several sessions share a machine, so `docker … prune`, and `pkill` or `rm` by a general name, are ruled out.

**`apd review-copy` — the copy a review role works on.** Reviewers built their own copy of the code to run and break it, and the guards refused most of the ways they tried (6 of 11 blocks in one measured cycle). Now one command does it: `apd review-copy <new dir in the scratchpad> [--head] [--with <ignored dir>]`. It copies the tracked files and the new files in the review scope, and leaves out secrets, pipeline state, APD memory and files behind a link out of the project. What it cannot read fails the copy instead of shortening it. The three review agents name the command. The guards are unchanged.

**Copied messages are counted once.** Claude Code repeats the same messages in an agent's transcript after a compaction and on each resume, so one pass read 9 messages where there were 3. `apd report models` also counts a resumed reviewer as one pass. Events already in the log keep their old numbers.

**How it reaches a project.** The hook and the command come with the plugin update. `apd init` refreshes unedited agents and `workflow.md` at the next session start, with a backup, and merges into edited ones.

Proof: §168 (13 rows), §169 (29) and §170 (6), run against the old code: the rows for what changed are red there. An independent agent audited `review-copy` twice and its findings are fixed with rows; the last fixes and the cleanup rule were not audited again.

Stated:
- The cleanup is an instruction and a reminder, not a gate: nothing blocks a run that skips it, and APD deletes nothing itself.
- No full pipeline run on a real project before the release.
- A committed draft of a spec or plan is copied like any other tracked file.

## v8.3.3 — 2027-01-01

**Correction: no setting stops the copied messages.** v8.3.2 said `CLAUDE_CODE_FORWARD_USER_INTENT=0` in `~/.claude/settings.json` turns the copying off. The first real run on v8.3.2, with the switch in place, recorded an adversarial pass that was not blind (2 messages, 28 characters). Measured again in ordinary interactive sessions on Claude Code 2.1.358:

- In auto mode, Claude Code copies the messages you typed into every agent with a tool beyond Read, Grep and Glob (Bash, Write and WebFetch each measured), a nested agent included, whatever the main model.
- It does not in the default permission mode, nor for an agent with only Read, Grep and Glob.
- The switch at `0` changes nothing there, from the user settings, `--settings` or the process environment. If you added it, it does no harm and can be removed.

The v8.3.2 probes missed it because they ran from inside another Claude session, which Claude Code marks as nested and treats differently.

**What changed.** `apd report models` and SPEC say when the copying happens and promise no switch. The CC pipeline guide has a new rule: intent and suspicions stay out of the session until the adversarial pass has ended, and the orchestrator does not ask for them. The reviewer keeps Bash, because it runs the proofs of its findings; its instruction not to use the copied messages (v8.3.2) stays. No hook, gate or guard changes.

Proof: §168 is 10 rows; the report row and the guide row were red before the change.

Stated:
- Under auto mode, expect "not blind" for every pass where you typed something in the session. The count says how much reached the reviewer, not that it used it.
- The likely source is a setting Claude Code receives from its server for auto mode; that is not proven, and it can change without a new version.

## v8.3.2 — 2027-01-01

The Claude Code hooks are wired the way Claude Code reads them now, and APD measures whether the adversarial pass was blind. Found while comparing APD with Claude Code 2.1.358.

**`guard-lockfile` never ran.** Its `if` held a list of 18 rules joined with `|`; an `if` takes exactly one permission rule, so Claude Code skipped the hook on every call and lock files were not guarded. It is wired without `if`, and the script picks the lock files by name.

**A guard that dies stops the call.** The nine enforcing PreToolUse guards carry `"onFailure": "block"` (Claude Code 2.1.295 or later): a guard that times out, cannot start or exits with a code other than 0 or 2 used to let the call through unjudged. The two advisory guards, `guard-bash-portability` and `guard-lockfile`, still fail open. The recommended Claude Code version is 2.1.295 (a warning); the hard minimum stays 2.1.139.

**`track-agent` has 15 s** on SubagentStart and SubagentStop (was 3): cancelled stop hooks were found in real transcripts.

**Was the adversarial pass blind?** Claude Code (seen from 2.1.351, in some sessions) copies messages of your session into the agents it starts. They arrive in the agent's context, not through a tool, so `guard-spec-blind` cannot see them. At the stop of an adversarial reviewer APD now counts them in the agent's transcript and writes a `blind` event (`user_msgs=`, `user_chars=`, never the words) to `<memory>/pipeline-models.log`, warns above zero, and `apd report models` lists the passes that were not blind. Nothing blocks on it. The adversarial reviewer's definition tells it not to use such text and to report it.

**To turn the copying off** (WRONG, corrected in v8.3.3: the switch does not stop it in auto mode), put `"CLAUDE_CODE_FORWARD_USER_INTENT": "0"` in the `env` block of `~/.claude/settings.json`. Claude Code ignores it in a project's `settings.json` and `settings.local.json` (measured on 2.1.358), so `apd init` cannot do it for you. The variable is undocumented.

**How it reaches a project.** The hooks come with the plugin update. `apd init` refreshes an unedited `adversarial-reviewer.md` at the next session start, with a backup, and merges into an edited one; the text takes effect in the session after that.

Proof: §167 (hook wiring) and §168 (blindness, 9 rows). Before the bump the suite passed 3785/0 under bash 5 and /bin/bash 3.2 and 3780/0 on Linux ARM; test-system 36/0. New `test-cc-live` drives the hooks through a real Claude Code (10/0, not in CI). Trial on a copy of one real project's APD configuration: against v8.3.1, init changes only `adversarial-reviewer.md` (7 lines, backup kept), and a second init changes nothing.

Stated:
- No full pipeline run on a real project before the release; the first `blind` events come from use.
- No transcript, or one over 20 MB, writes no event: absence is not a zero.
- What turns the copying on by itself is not known.
- Two full local runs under load had 4 red rows in §157 and §159; they passed alone and in the later full runs. The cause is not established.

## v8.3.1 — 2026-12-22

**The hooks' event writer is bounded by the clock.** v8.3.0 waits for the `served`/`request` writer at most 40 rounds of `sleep 0.05` before ending it. On a slow machine each round costs more than it says: the macOS CI runner took about 4 s for the 40 rounds, past the 3 s limit of the SubagentStop hook, and a writer waiting in a child process finished its work before it was ended (one §166 row red on macOS CI, green on every local run). Both waits now also stop after 2 s on the clock (`$SECONDS`). Only a writer that hangs is affected; a normal write ends in milliseconds.

Proof: §166 +2 rows run both hooks with a `sleep` that takes 0.3 s for its 0.05 — each red when its clock check is removed (the wait lasts 12 s and the 10 s alarm ends the hook); the whole of §166 under that slow `sleep` was 3 red on v8.3.0 and is 51/51 now, under bash 5 and /bin/bash 3.2.

## v8.3.0 — 2026-12-22

Opus 5.6 and Sonnet 5.6: every pin moves to the new generation, and APD now records what each agent actually ran on. Nothing here adds a gate.

**Every pin on Opus 5.6 / Sonnet 5.6.** The four agent templates, the three .NET stack templates, `model-profiles.conf`, workflow.md, README, `CLAUDE.md.reference`, the setup and audit skills and SPEC name `claude-opus-5-6` and `claude-sonnet-5-6` (same list prices as 5.5: $4/$20 and $2/$10 per MTok). Effort values are unchanged and UNMEASURED on 5.6; the vendor says the levels do not map one to one from 5.5 and the API default is `medium`, which never applies to an agent because APD sets effort on every row. The 5.5 ids are still served and joined the legacy list of §141: no instruction surface may name them. Opus 5.6 requires 30-day data retention — an organisation under zero data retention gets a 400; keep such a project on the 5.5 ids with a project override (`.apd/model-profiles.conf`).

**A `reviewer` row in every profile.** Until now no profile carried one, so `code-reviewer` kept its template pin by absence. That held while the pin stood still, and a generation repin never reached it in a project with a declared profile: `apd-init` leaves a declared project's models alone, so it only warned "NOTHING manages this model". Measured on copies of the eight real projects: three `cruise` projects still ran `code-reviewer` on `claude-opus-5`, two generations back. Every profile now carries `reviewer|claude-opus-5-6|max` — the same value in every profile, equal to the template, so no profile lowers it — and `apd profile <name>` moves `code-reviewer` like every other role. A project table without the row keeps the v7.0 rule (a missing row = leave the agent alone).

**How the new pin reaches a project.** Without a declared profile, `apd-init` at the next session start repairs `code-reviewer` and `adversarial-reviewer` to the new pins (builders keep what they have, as before). With a declared profile, nothing changes until `apd profile <the declared name>` (or `/apd-setup` step 5c) is run; then `/reload-plugins` + `apd reload-done`, or a new session.

**`served` and `request` events.** Claude Code's hook payloads carry the model and effort the agent actually ran on (measured on CC 2.1.355: PreToolUse, SubagentStop and Stop; inside a subagent, the subagent's own values). APD wrote what the definition PINNED and never saw what was SERVED — and `CLAUDE_CODE_EFFORT_LEVEL` overrides the `effort:` line of every agent (measured). Two events go to their own file, `<memory>/pipeline-models.log` (the line format of `pipeline-events.log`), while a run is open (`spec.done` present):
- `served` — at each SubagentStop, from `track-agent`: `agent= id= model= effort= pin= pin_effort=` (the pin read from the definition's first frontmatter block; not read through a link).
- `request` — at each Agent dispatch, from `guard-agent-reload`: which agent was asked for and who asked (`by=orchestrator`, the agent's name, or `by=unknown` for a name that fails the check) with the caller's model and effort — the orchestrator's model was recorded nowhere until now.
Each hook runs its writer beside itself and waits for it at most ~2 s, then ends it: a failed write prints `WARN: telemetry` and never changes an exit code, a ledger line or a gate. Values are cut in the adapters and checked against a character list in the core; a value that fails is left out, not escaped. The file is kept out of git like the events log and named by `apd pipeline status` and the doctor when it cannot be written. This relaxes the v7.4 rule that no hook writes telemetry — the data exists only in hook payloads — but not the rule that `pipeline-events.log` is written by `pipeline-advance` alone.

**`apd report models [--days N]`.** Per agent: dispatches, the models and efforts served, how often the served model or effort differed from the pin, and who asked; then the last ten differences. A model counts as different only against a `claude-…` pin, comparing ids without the `[1m]` context suffix; missing values are counted apart, never as a difference.

**`apd doctor`: the effort override.** A warning when `CLAUDE_CODE_EFFORT_LEVEL` is set in the environment or in the `env` block of the project's `settings.local.json`, `settings.json` or the user's `settings.json` (named), since it overrides every agent's `effort:` line. A settings `effortLevel` alone is not reported (it does not override an agent's frontmatter).

Audit: one independent pass on the hooks (`audit-83b`; 40 track-agent and 35 guard-agent-reload payloads in four fixture states, both bashes, against v8.2.1). Content of the lines SAFE (no payload forges a line or a field; the agent name cannot lead the pin reader out of `.claude/agents/`), the report SAFE. NOT SAFE, each on a narrow input, all fixed with rows, not audited again:
- F1: the adapters put the model, effort and caller name on the argument list uncut. A 1.1 MB model with the reload marker standing made the exec fail (exit 126 or 1, not 2), so Claude Code let a refused dispatch through; a 600 KB model lost the ledger stop. Each value is now cut to one character past what the core accepts.
- F2: a jq older than 1.5 (no `try`) ended the track-agent adapter under `set -e` before the ledger stop. `|| true` again.
- Q2: a process swapping a FIFO in under the log between the writer's check and its open hung the budget refusal (12 of 60 runs; a hung PreToolUse hook is cancelled with the dispatch let through) and left the writer behind; a 100 MB definition with no closing `---` took 8.9 s against the 3 s hook. The writer now runs beside the hook and is ended after ~2 s with its children; the pin is read from the first 200 lines.
- F3: the hooks appended to `pipeline-events.log` without the pipeline lock; a line over 1 KB (written in pieces on macOS) tore, and a torn `run-end` hides its run from `escape`. The hook events moved to `pipeline-models.log`, their task cut to 120 characters.
- Q4: `guard-spec-blind` refused `pipeline-report` and `pipeline-report-turns` run directly but not `pipeline-report-models`, which prints the run's agents, who asked and task names. Every `pipeline-report*` script is refused now (Go guard, binaries rebuilt).
Also fixed on the way: a caller whose name fails the check was recorded as `by=orchestrator`; it is `by=unknown`.
After the commit, the automatic security review of the spec-blind rule: a name spelled in another case (`PIPELINE-report-models`, `PIPELINE-ADVANCE show spec`, `.claude/bin/APD report`) ran the same script on macOS and passed — identical on v8.2.1 for every blinded script, the spec card included. Command names are compared in lower case now (5 Go rows red before, a Go mutation). A glob in place of the name stays stated: `pipeline-report*` globs are refused by the prefix rule, `pipeline-adv*` passes as on v8.2.1.
Backlog (pre-existing, identical on v8.2.1): a FIFO at `guard-audit.log` hangs the budget refusal inside `log_block`; `--raw-payload` loses the ledger line for a payload over ~1 MB (macOS) or 128 KB (Linux); a payload that is not a JSON object ends the adapter with no ledger line; `--subagent-type` with no value loops in the core (the shim never sends it). The report's sort is quadratic in distinct names (8000 names 9.4 s; needs a hand-written log).

Stated:
- Effort values on 5.6 are carried over, not measured; `apd report models` + `apd report turns` are the measurement.
- Released before a window of real cycles on 5.6: the first project switched to the new pins on the day of the release.
- `served` needs a SubagentStop: an agent killed before its stop has no served line. SubagentStart carries neither model nor effort.
- `request` is written before the budget verdict, so a refused dispatch is also recorded.
- A writer still running after ~2 s is ended and its line lost; a hook Claude Code cancels loses its event.
- A project with a declared profile keeps its old pins until `apd profile` is run; init does not repin it (by design since v6.16.1).
- Codex: no served/request events (no such payload fields); `apd profile` stays CC-only.

Proof: §166, 49 rows (29 of the first 35 red on v8.2.1, the other six invariance rows — no `spec.done`, a synthetic task, a non-JSON payload, the reload gate, no run, an unwritable log; 14 more for the audit fixes); 63 mutations of the adapters, the core writers, the telemetry target, the exclude lines, the reader and the doctor check, every one caught. Go: 182 spec-blind mutations, every one caught. §141 +3 rows (every profile's reviewer row equals the template; with the shipped table a declared profile owns `code-reviewer` and `apd profile` moves a stale one to the pin), §136's README join now reads model AND effort column by column, three older rows that tested "no reviewer row" now build a table without one; 7 mutations of those joins, every one caught, and a stray 5.5 id is caught only by the new legacy entry. §154: two rows that locked "no hook sources telemetry / nothing reads the log" updated for the intended change. §154: the exclude row counts the models log. Suite 3714 → 3766 under bash 5 and /bin/bash 3.2; test-system 36/0; Linux ubuntu:24.04 non-root 88 failing rows, as on v8.2.1, all in the Codex installer sections and §97–§101, none in a section this release touches. Trial on copies of the eight real projects: no-profile projects get the new reviewer pins from init; declared projects lose the false "NOTHING manages" warning and `apd profile` moves every agent, `code-reviewer` included; the measurement project (already on 5.6 through an override) changes nothing.

## v8.2.1 — 2026-12-08

Three fixes from the first cycles on v8.2.0 (efiskalizacija, 2026-12-08). Nothing here adds a gate.

**A signed commit that did not land keeps the run.** The post-commit hook runs after any Bash call that exits 0, and the plain form of a signed commit (`APD_ORCHESTRATOR_COMMIT=1 git commit …` first in the command) reset the pipeline without asking whether a commit landed. On efiskalizacija the orchestrator ran `APD_ORCHESTRATOR_COMMIT=1 git commit -F <message file> 2>&1 | tail -4; git log --oneline -2; git status --short` after the commit gate had refused an earlier attempt, so the message file was never written. The commit failed, the call exited 0 and the finished run was reset with its work uncommitted. The gate then refused the real commit, and the owner committed by hand; that commit is tied to no run. The plain form is now judged as the other signed forms have been since v8.0.1: with the project's HEAD still where the verifier step recorded it (`verified-tree.done`), the run is kept and the hook says why. One exception from v8.0.1 stays: the plain form run from inside another repository (a nested one) resets as it always did, because the commit went there and the project's HEAD cannot show it. The hook learns where the command ran from the payload's `cwd`, which the Claude Code adapter now passes as `--cwd`; without it, the hook's own directory counts. No record (a run verified before v8.0.1, a project outside git) → reset, as before. A failed signed commit also closes no seed and writes no `run-end`; the next commit that lands does both.

HEAD back where the verifier left it is not taken as proof on its own. The independent audit found that `APD_ORCHESTRATOR_COMMIT=1 git commit -m x && git checkout -q main`, run from a task branch, kept the run open with its commit made: the next signed commit of unreviewed work would then have passed the pipeline gate. HEAD's reflog now decides: a `commit…` entry dated after the verifier's record means a commit landed, and the run resets. This holds for every signed form; the forms behind another command had kept such a call since v8.0.1. A reflog that cannot be read resets. The plain form in a call that names `cd`, `pushd` or `popd` resets, because the payload's `cwd` is where the call ended, not where the commit ran (`cd vendor/sdk`, commit, `cd ../..` committed into the nested repository). A call run in the background resets: it is judged when it starts, before its commit runs.

**A session older than the project leaves it alone.** Two Claude Code sessions on one project across a plugin update: the one started before the update keeps running the old plugin, and at its next compaction its session start pointed `.claude/bin/apd` back at the old plugin and ran the old `apd-init` over the project (`.apd-version`, `APD_VERSION`, the copied files). The newer session set everything forward again at its own compaction: four switches on efiskalizacija in one day, and one cycle ran on the hooks of one version and the `apd` command of the other. Now, when the project was set up by a newer APD than the plugin running AND a plugin that new is really installed beside this one (`_apd_project_ahead`: `.claude/.apd-version` or the config's `APD_VERSION`, whichever is newer, confirmed by `_apd_installed_at_least`: a sibling in the same plugin cache, Claude Code's `<version>/plugins/apd` or Codex's `<version>/`, with that version or newer and an executable `bin/apd`):
- `session-start` leaves an existing shortcut as it is (a missing one is still created) and does not run init. It tells the model which version the session runs and which set up the project, and to ask the user to start a new session, and records INFO `older-session|plugin=<this> project=<newer>` in guard-audit.log.
- `apd-init --quick` changes nothing and prints a NOTE with both versions. This is the run session-start makes in Claude Code and in Codex, and the one `apd update` makes.
The version files belong to the project, and anyone who writes the project can edit them. The automatic security review of the first cut found that a planted `99.0.0` would switch off every repair init makes at a session start. So the version alone never decides: only a plugin really installed in a plugin cache counts. Every write there is refused by the Bash guard, and a dev checkout never counts. The full `apd init` (no `--quick`) still proceeds, so an older APD installed on purpose takes the project over with one full init. Versions are compared as dotted numbers (8.10 > 8.9, 8.2 = 8.2.0); a value that is not digits and dots is never newer.

**The spinoff's prose names the source the caller gave.** `spinoff-finding … adv` run while only the code review was on record wrote `**Source:** code review (closed; …)` into `deferred-tasks.md`, while the ledger recorded `src=adv`. The prose now follows the given source: `adv` → `**Source:** adversarial review`, `sup` → `**Source:** supervision`, `cr` → the code-review wording (`(closed; …)` only while no adversarial or supervision pass is on record). With no source given it reads as before.

Audit: one independent pass, on the post-commit change only. NOT SAFE vs v8.2.0 on two inputs: F1, a commit on a task branch followed by a checkout back in the same call; F2, a commit into a nested repository from a call whose working directory ends in the project. Both were fixed with rows red on the first cut, and the fixes were not audited again. Found clean: the forms behind another command unchanged, the adapter's optional arguments under `/bin/bash` 3.2 and bash 5, and the new `rev-parse` call (no fsmonitor, hook or pager runs; ~27 ms). Automatic security reviews: the first cut let the project's version files alone switch init off, fixed (an installed plugin must confirm). The fix drew two more findings (the reflog can be rewritten, the directory-change test can be spelled around), acknowledged under Stated.

Stated:
- A plain commit run from a nested repository that failed still resets (the project's HEAD cannot tell).
- Git dates a reflog entry by `GIT_COMMITTER_DATE`, so a commit back-dated past the record is not seen. A commit in the very second the record was written is not seen either. With `logs/HEAD` missing, git reads the branch's reflog.
- A directory change the command text does not show (a function, `eval` of a built string, a sourced script) is not seen.
- The hook reads the command's text and HEAD's reflog. A call written to evade them keeps the run: a reflog entry deleted or back-dated, a directory change spelled so the text does not show it (`c\d`, `env -C`). Two automatic security reviews of the fix named these. v8.2.0 kept such a run with no evasion at all, measured: `git add src && APD_ORCHESTRATOR_COMMIT=1 git commit -m x && git checkout -q -` after a commit on a task branch. v8.2.1 resets that form. Backlog: record the branch tips when the verifier step writes its record, and compare them, instead of reading the reflog.
- A signed commit in the background that fails still resets.
- A Codex session gets no warning: its shortcut resolves the newest plugin at run time and its init refuses on its own.
- An older session's hooks still run the old plugin until it is restarted; only the project's files are protected.
- On efiskalizacija, the `run-end` of run 1796743978 carries the head of the failed attempt, and the hand commit `e8e87f9` belongs to no run. The logs are append-only and were not edited.

Proof: §165, 44 rows (23 red on v8.2.0; the other 21 are invariance rows: a commit that landed, a nested repository, no record, a project outside git, a non-repository directory, the form behind another command, an older project brought up to date, the full init over a newer project, a missing shortcut, the upgrade path, and the code-review wording). The §159 row that locked "the plain form resets whether or not HEAD moved" now runs from inside a nested repository, the case it named. The two §162 post-commit rows make a commit first. Mutations: 61 of the hook, the adapter, the version order, the project-ahead reader, init, session-start and the spinoff source, 60 caught. The 61st removes the v8.0.1 "no record → reset" test, which the reflog rule now makes redundant; the test is kept. Suite 3670 → 3714, bash 5 and `/bin/bash` 3.2; test-system 36/0; Linux ubuntu:24.04 non-root: the same 88 failing rows as v8.2.0 in the same container, none in §165 (44/44 green).

## v8.2.0 — 2026-12-07

A seed ledger: a spun-off finding is recorded from its spinoff to a close by a commit or a drop. Measurement only — no gate reads it.

Until now `spinoff-finding` wrote a block of prose to `deferred-tasks.md` and nothing more. The finding id is local to its run, there was no run identity, no severity, and nothing could close an entry. On efiskalizacija (2026-12-07) the file held 588 entries, 14 closed by hand in prose, the last on 2026-11-13, and the inflow had grown from ~1.6 to ~7.7 seeds per run.

**`<memory>/seeds.log`.** One event per line, `<time>|v1|<event>|<seed>|apd=<version> <key=value …>|<task>|<text>`: `start`, `legacy`, `open`, `close`, `drop`. Seed ids `S-NNNN`, per project, assigned under the pipeline lock. Every line carries the APD version; `open`, `close` and `drop` carry the run (the `spec.done` epoch, the run id of `pipeline-events.log` and the metrics).

**`spinoff-finding <id> "<reason>" <severity> [cr|adv|sup]`.** The severity the review gave is now required — the one new refusal, argument validation — and recorded as given with its scale, never mapped: `cim` (critical/important/minor: Claude Code reviewers, every adversarial pass, the supervisor) or `chml` (critical/high/medium/low: the Codex code reviewer). `critical` from a Codex caller is `chml` for a code-review finding, `cim` for an adversarial or supervision finding, `unknown` when the review is not named. The source defaults to `cr` when only the code review is on record. The prose entry gets the seed id in its heading, a `**Seed id:**` and a `**Severity:**` line; the command prints `**Closes:** S-NNNN`.

**`**Closes:**` on the spec card.** A task names the seeds it fixes. At the spec advance a named seed that is not open gets a NOTE (advice). At the reset after the commit the seeds are closed — only while the card still matches its signature and HEAD is exactly one commit past the HEAD the verifier step recorded. An edited card, no commit, a pull or several commits close nothing (INFO `seed-close-unsigned|no-commit|unlinked`). The post-commit hook hands the commit it judged signed to the reset: such a close is `via=hook`, any other `via=reset` (a Codex reset through MCP, a manual reset).

**`apd pipeline seed-drop <seed> "<reason>"`.** A seed that will not be done (a duplicate, overtaken, decided against) is recorded as dropped, apart from a close by a commit.

**`apd pipeline show seeds [legacy]`.** Prospective counts (opened, closed by a commit and how many via the hook, dropped, open), open seeds per scale — the scales are never added together — then the legacy block apart, entries written by hand since the ledger began, and malformed lines skipped.

**Legacy.** The ledger begins at the first spec advance, spinoff, seed-drop or reset: a `start` line with the count, then every `## ` entry of `deferred-tasks.md` as a `legacy` seed with `sev=none` (not guessed from the prose) and its last `**Status:**` text. `deferred-tasks.md` is read, never rewritten.

**Interruptions.** The import is built in a file created exclusively and renamed into place only when whole; a ledger another writer began meanwhile is kept. The ledger is written before the prose. A last line a killed write left without its end is ended before the next event; lines without all their fields are skipped by every reader. The ledger is never written through a link. A ledger that cannot be written never stops a spinoff or a reset (they warn); `seed-drop` refuses.

Audit: one independent pass. Reset never broken by the seed code, no new block, scales never mapped: SAFE. Unique ids NOT SAFE and recovery SAFE but for one input; all fixed with rows red on the code before the fix: workflow.md's format line carried two real-looking ids (`S-0412, S-0413`) that a card keeping the line would have closed — it now carries `S-NNNN`, and a `**Closes:**` line that names no id gets a NOTE; a ledger ending in NUL bytes (the shape a crash leaves) hid its cut last line and gave the same id twice — the last byte is now tested with `wc -l`; a ledger that could be written but not read gave S-0001 again — it is no longer written; a merge whose first parent is the verified HEAD closed seeds — a merge closes nothing; ids of nine digits or more are not well formed (the reader and the id parser now agree); a refused write no longer prints the shell's error; ids are read after backticks, full stops, slashes, links and a list marker; at most 100 ids of one card are read (a card with thousands would push the reset past the post-commit hook's 60 s). The fixes were not audited again.

Stated: a close is a claim of the signed spec, not proof of the fix; a single commit someone else made on the verified HEAD counts as the delivery; `APD_RESET_COMMIT` set by hand gives `via=hook`, and the signature of `verified-tree.done` is not checked for a close; a run committed but superseded by a new spec without a reset records no closes; no `verified-tree.done` → no close; ids are unique within one ledger file — two checkouts with a tracked memory dir hand out the same next id, and a merge of their ledgers holds it twice (the first event wins); a ledger lost and begun again numbers the legacy entries anew; a `## ` heading inside a code block of deferred-tasks.md is imported as an entry; a Codex step run through `.claude/bin/apd` in a hybrid project records `critical` as `cim`; `seeds.log` sits beside `deferred-tasks.md` and is not excluded from git.

Proof: §164, 66 rows (63 red on v8.1.3; the other three are invariance rows — the import never rewrites deferred-tasks.md, `**Closes:**` changes no verdict of the regression-surface and plan-spec checks, a reset with no `**Closes:**` leaves the ledger untouched — and hold on v8.1.3 by nature); 103 mutations of the ledger, the spinoff, the close, the drop, the show and the text, every one caught. Old rows calling `spinoff-finding` with two arguments now give a severity. Suite 3604 → 3670, bash 5 and `/bin/bash` 3.2; test-system 36/0; Linux ubuntu:24.04 non-root: the same 85 failing rows as v8.1.3, none in §164.

## v8.1.3 — 2026-12-05

Four fixes from the first cycles on v8.1.2 (efiskalizacija, 2026-12-04).

**`SUPERVISION_WHEN=after-change` is decided by what the run can commit, not by the agent ledger.** v8.1.0–v8.1.2 made the supervisor owed when any agent other than the adversarial reviewer had a ledger event after the first adversarial start, or had a start with no stop. A builder killed by a usage limit never gets a stop, so it read as still running and kept the supervisor owed for good — a false `supervision-missing` warning in the first real cycle (AVL-1), about one cycle in ten on that project, and a block once the gate goes strict.

- `track-agent` now records what the adversarial pass started on, at the first `adversarial-reviewer` start of such a run, after the start line is in the ledger: `.apd/pipeline/adversarial-tree.done`, signed like the step flags, measured within 2 s (the hook's limit is 3 s; 0.2–0.55 s on six local projects). It holds the working tree as the commit gate's `verified-tree.done` measures it (agent memory also left out — reviewers write their own memory while they run), the index as staged (what `git commit` takes), and a digest of the stash, the ignore files outside the tree and every repository nested within three levels (efiskalizacija's ignored `plugins/` holds two).
- The measurement reads every file as it is: `core.fsmonitor`, `core.fileMode`, `core.trustctime`, `core.checkStat` and every clean filter are set for it whatever the configuration says, git's location variables are dropped, and nothing is measured when the project is not inside the work tree git reports. Git's configuration variables are kept, except `GIT_CONFIG_PARAMETERS` (git ranks it above the forced settings) and `GIT_CONFIG` (it sends `git config` to another file); the forced settings follow the user's `GIT_CONFIG_COUNT` entries, the count read in base 10 as git reads it. A nested repository is never measured with git run under its own configuration, which a builder can write: a throwaway repository with no configuration at all reads its files, its HEAD, its index and its `.git` file, and a `.git` file is read as git reads it.
- The verifier measures again and compares. Nothing changed and no agent dispatched after the adversarial start still running → `supervision-not-required`. Owed when anything differs (an edit by any agent or by hand, a new, deleted or unstaged file, a staged change, a commit, a stash, a change to an ignore file outside the tree, a change inside a nested repository), when an agent dispatched or resumed after the adversarial start has no stop (it may still write), when there is no record (not a git work tree, not measured in time), when the record fails its signature, or when the state cannot be measured. Under the switch the verifier says why (stderr and an INFO `supervision-owed` line). An agent started BEFORE the adversarial pass and never stopped — the AVL-1 builder — no longer counts.
- Consequences: an agent that ran and changed nothing no longer makes the supervisor owed; an edit made outside any agent now does. With `REVIEW_ORDER=parallel` the two switches add up again.

**`apd pipeline escape` uses `git blame -w -M`.** The first escape record named the commit that only re-indented the line into a `try` block. A re-indent or a move within the file is no longer the origin. The one record in efiskalizacija was corrected by hand (origin `c83d47ee957c`, a commit from before run telemetry, so `origin_run=none`).

**guard-git lets `git config --get core.hooksPath` through.** v8.0.0 refused it as a `--no-verify` equivalent (v7.5.3 allowed it); a read with a read option before the key (`--get`, `--get-all`, `--get-regexp`) is allowed again, for the orchestrator and for pipeline agents. Setting it stays refused, and so do the bare `git config core.hooksPath` and a read through `--file` (as for `alias.`).

**The leftover-process warning adds a `-KILL` fallback.** Some leftovers ignore SIGTERM — 60 `SetStoreUpdateService` instances outlived the plain `pkill`. After each `pkill -U <uid> -P <parents> -x '<name>'` the warning now gives the same command with `-KILL`. (`-x` matches the full process name on macOS too; measured on names of 20–29 characters.)

Audit: one independent audit, two passes, on the after-change rule. Pass 1 found a change only in the index, in a nested repository, in the stash or in an ignore file outside the tree, and an agent still running at the verifier, all unseen, and leftover temporary directories; pass 2 found the exclude file of a linked worktree mismeasured, a dropped `GIT_CONFIG_GLOBAL` measuring another file, and filters, `core.fileMode` and a `HOME` prefix hiding a change. The automatic security review of the commits found that measuring a nested repository ran git under that repository's configuration — a builder's `core.fsmonitor` hook or clean filter would have run with the hook's rights — and then, on the fix, that a `GIT_CONFIG_PARAMETERS` or `GIT_CONFIG` on the verifier command beat or emptied the forced settings, and that a nested `.git` file ending in CR LF was read differently from git (a staged change there went unseen); and, on that fix, that a `GIT_CONFIG_COUNT` with a leading zero or past 2^64 put the forced settings under keys git never reads (the shell counted in base 8 or wrapped, git in base 10). All of these are fixed with rows that fail without the fix; the fixes after pass 2 and the security reviews were not audited again.

Stated: the record is taken when the adversarial pass starts, so an edit before that start is the adversarial pass's to judge; paths the measurement leaves out are not a change (pipeline state, memory, agent memory, `.claude/bin`, `.claude/rules/workflow.md`, `.claude/settings.local.json`, the root `.agents/`, `.apd/lessons.md`, `.apd/.pending-reload`, `.claude/agents/*.bak.*`); a change made after the verifier's measurement is not supervised in any mode — the commit gate only re-verifies — and that includes a builder started before the adversarial pass and still running in the background (the ledger cannot tell it from the killed AVL-1 builder; v8.1.2 said owed for it); a stop written by a hand-run `track-agent` satisfies the running-agent rule; attribute conversions and `core.ignoreCase` set before the start can hide a line-ending-only change or a case-only name; nested repositories deeper than three levels are not measured, and more than about thirty, or `XDG_CONFIG_HOME` exported only in the shell, owe the supervisor on every run (fail-safe); the ignore files are compared by CRC; a hook cancelled before its deadline leaves `apd-at.*` behind and no record; the orchestrator controls the environment of the command that runs the verifier — a `git`, `awk` or `grep` of its own on `PATH`, or a git switch such as `GIT_ICASE_PATHSPECS` on a case-sensitive file system, decides this gate as it decides every other gate of `pipeline-advance` (pre-existing, backlog).

Proof: §163 grew from 59 to 135 rows, each fix's rows red on the code before it; 61 mutations of the after-change, escape and census mechanisms, every one caught, and one more (a NUL byte in a nested `.git` file accepted) caught under `/bin/bash` 3.2 — under bash 5 the shell's own warning about the byte already leaves no record; three Go mutations for the hooksPath rule, all caught; suite 3527 → 3604 under bash 5; under `/bin/bash` 3.2 the whole suite before the last fix (3602) and §163 after it (135/0); test-system 36/0; Linux (ubuntu:24.04, non-root) the same 85 failing rows as v8.1.2, none in §163.

## v8.1.2 — 2026-12-03

`SUPERVISION_WHEN=after-change` no longer trusts any agent definition. Under the switch, the supervisor is owed when any agent other than `adversarial-reviewer` has a ledger event at or after the first adversarial start, or is still running.

v8.1.0 and v8.1.1 exempted the review roles judged read-only from their agent files. Those are files the orchestrator can edit, and three rounds of review found a way around each form of that trust:

- the file name differs from `name:`;
- a definition was edited after the session loaded it;
- the snapshot of the definitions could be refreshed by running the hook script by hand.

In each case a warning became an INFO line under the opt-in switch. This release removes the trust instead of patching it a fourth time: there is no `readonly=` in `.review-mode` and no `.session-agents`. `agent-scope.sh` and `session-start` are back to their v8.1.0 text.

Consequence: with `REVIEW_ORDER=parallel` the code reviewer runs beside the adversarial pass, so under `after-change` the supervisor is always owed there. The two switches do not add up, so a project picks the one that saves more. With the default sequential order the code review ends before the adversarial pass starts, and `after-change` keeps its full effect.

A `.session-agents` file left in a project's `.apd/pipeline/` by v8.1.1 is no longer read or written. It is harmless and left in place.

Proof: test-codex-adapter §163 is rewritten for the rule, 59 rows: the v8.1.1 trust rows are removed and five rows are added, four of them red on v8.1.1. Four mutations of the new rule, all caught. Suite 3527 under bash 5 and `/bin/bash` 3.2; test-system 36/0; ubuntu:24.04 non-root: the same failing rows as v8.1.1.

## v8.1.1 — 2026-12-03

Fix, from the automatic security review of v8.1.0: the list of review roles that `SUPERVISION_WHEN=after-change` trusts as read-only (`readonly=` in `.review-mode`) could name an agent that writes code. There were two ways:

- **File name vs `name:`.** The list was keyed on the file name, but the agent ledger records the frontmatter `name:`. A writable `x.md` declaring `name: code-reviewer` beside a read-only `code-reviewer.md` made `code-reviewer` read-only. Both names now count. A name is read-only only if every definition that carries it, by file name or by `name:`, has no Write/Edit and no scope.
- **The definition Claude Code runs is the one it loaded at the start of the session.** A writer whose `tools:` line was rewritten between the session start and the spec read as read-only, while Claude Code kept its cached, writable copy.
  - `session-start --startup` now records a sha256 of every agent definition in `.apd/pipeline/.session-agents`. It is not written on a compaction re-run and not wiped by reset. The orchestrator cannot write it.
  - The spec step trusts a definition as read-only only while its file is unchanged since then.
  - With no snapshot, or a changed file, the definition is not trusted and the supervisor is owed.

Effect: the supervision gate is warn-only, and the switch is opt-in. So at worst this turned a warning into an INFO line, and only if the orchestrator rewrote or created agent definitions. Projects without `SUPERVISION_WHEN=after-change` are not affected.

Proof: test-codex-adapter §163 +7 rows, 6 red on v8.1.0 and the seventh a control. 6 mutations, all caught. Suite 3525 → 3532 under bash 5 and `/bin/bash` 3.2; test-system 36/0; ubuntu:24.04 non-root: the same failing rows as v8.1.0. Not audited; the change narrows a list and only ever moves toward "the supervisor is owed".

**Stated limits.**

- A second session started later in the same project overwrites the snapshot.
- A reload through `/reload-plugins` or `/agents` is not observed. Both fail in the safe direction whenever a file changed.

## v8.1.0 — 2026-12-03

Two opt-in switches that shorten a run, and a record of what a run let through. A read-only retrospective over 98 cycles of one production project (2026-11-01 … 12-03, 441 hours) put the review layers at 43% of the wall clock: code review 28%, adversarial 10%, supervisor 5%. Per accepted Critical or Important finding: adversarial about 42 minutes, code review about 52, supervisor about 12 hours (2 in 91 passes). What it could not measure is how much the pipeline lets through. Nothing recorded a defect found later in code an earlier run had delivered.

**`apd pipeline escape <file>[:<line>] "<what>" [cr|adv|sup|verify|builder|prod|user|other]`** records such a defect. The origin is resolved, not typed:

- `git blame` names the commit that wrote the line, or `git log` the last commit for a whole file.
- The `run-end` event whose `head=` is that commit names the run and its task. It picks the first completed run, never a run whose spec was signed after the commit.
- One line goes to `<memory>/escapes.log`, plus an INFO line.
- It is refused for an uncommitted line (that is work in progress), outside git, for an unknown found-by, and when `escapes.log` is a link.
- It takes no pipeline lock and decides nothing.

The guide (Claude Code and Codex) tells the orchestrator to record one for any finding on lines the task did not write, and for any defect the user or production reports.

**Review mode.** Two switches are set by the project owner in `.apd/config` and frozen into `.apd/pipeline/.review-mode` when the spec is signed. The orchestrator cannot write that file, and a change to the config mid-run applies to the next task. They are Claude Code only: the Codex runtime reads the defaults, also in a run signed under Claude Code. A project that sets neither behaves exactly as v8.0.6.

- `REVIEW_ORDER=parallel`: the builder step gives the green light (`.adversarial-pending`), so the code reviewer and the adversarial reviewer can be dispatched in one message. This needs the same conditions as the reviewer step: no opt-out and an agent definition.
  - `track-agent` accepts the adversarial start once `builder.done` exists.
  - The verifier skips its `adversarial-before-reviewer` order check. In its place, it refuses an adversarial pass that started before the builder step was last signed (`adversarial-before-builder`), that is, a pass from before a rollback or a re-advance.
  - A builder rollback takes the adversarial state with it.
- `SUPERVISION_WHEN=after-change`: the supervisor is owed only when something that can change code ran from the first adversarial start on, or is still running.
  - Only the review roles that were read-only when the spec was signed do not count: a `tools:` line without Write/Edit, no declared scope, in every definition of the name.
  - Explore and every other agent count.
  - A supervisor that ran is judged as before.
  - Otherwise the verifier logs INFO `supervision-not-required`.
  - In the retrospective, every accepted supervisor finding came from a run with a change after the adversarial pass.

Proof:

- test-codex-adapter §163: 57 rows. 25 of the first 38 were red on v8.0.6; the rest are controls that must be the same as before.
- 46 mutations, all caught.
- An independent audit, two passes:
  - Pass 1 was NOT SAFE. B1: a fix made while the adversarial pass was still running was not counted. It also found a missing freshness check, a supervisor that ran without a summary, roles judged by name, a hybrid Codex read, and three escape defects.
  - Pass 2 found all of those closed. It found one new gap, a scoped review role listed as read-only, which is fixed with rows and not re-audited.
- Three existing rows changed with reasons:
  - The v7.4 rule "nothing reads the events log back" now names its one reader, `_ev_run_of_commit` in `telemetry.sh`.
  - The supervision wipe sites went from 4 to 5 (a builder rollback in a parallel run).
  - The telemetry calls in a rollback are written without a condition.
- Suite 3468 → 3525 under bash 5 and `/bin/bash` 3.2; test-system 36/0; ubuntu:24.04 non-root: the same 85 failing rows as v8.0.6, §163 green.

**Stated limits.**

- The supervision gate is warn-only, so `after-change` changes a warning, not a block.
- A change the orchestrator makes itself is not in the agent ledger.
- Blame names the last commit that touched a line, which can be a reformat.
- A `tools:` YAML block list is read by the existing `_agent_is_writable`, which does not see `- Write` on its own line.
- `escape` still runs the shared start of `pipeline-advance`, which creates `.apd/pipeline` if it is missing.
- After a re-advance plus a fresh adversarial pass, the supervisor is still owed. The rule measures from the first adversarial start of the run, so this is stricter than needed.

## v8.0.6 — 2026-12-03

Leftover processes are counted at the end of a run. On a developer Mac, several thousand leftover `tail` processes drove a system service into a kernel loop near the per-user process limit (`kern.maxprocperuid` 5333 there); the machine recovered only after the count was brought under the limit by hand. A process is left behind when the command that started it exits first — a `server & … | tail` whose tail waits on a pipe the server holds, a watcher, a headless browser — and PID 1 takes it over. Nothing ended them and nothing counted them. APD's v6.3 zombie sweep could not see them either: it looks only at its own ancestor chain, and an orphan's parent is PID 1.

`bin/lib/process-census.sh` counts this user's orphans by name — parent PID 1, or a `systemd` user manager on Linux — once per reset, under a 3 s budget (a machine in this state is where `ps` stalls):

- `run-end` in `pipeline-events.log` carries `orphans=none`, `orphans=<name>:<n>,…`, `orphans=unmeasured` or `orphans=timeout`.
- At or above the threshold (`APD_ORPHAN_WARN`, default 50 per name; `off` = no census) the reset prints a `WARN:` naming each name with the command that lists them (start times included) and the `pkill -U <uid> -P <parents> -x <name>` that would end them, and the post-commit hook hands the same text to the model as PostToolUse `additionalContext`. Measured on Claude Code 2.1.333: a PostToolUse hook's stderr with exit 0 never reaches the model; `additionalContext` does.
- It never ends a process. Ending one is the user's call; the text says so.

The baseline on the developer Mac was at most 7 orphans of one name, all launchd agents, so 50 stays clear of them and two orders of magnitude below the limit.

`APD_STALL_WATCH=off` in the environment switches the stall watcher off without touching `.apd/config` (`STALL_WATCH=off` there still works). The suite and test-system export it, and `APD_ORPHAN_WARN=off`: every throwaway project of the suite launched a one-poll watcher that left a log file in `~/.claude/logs` (9684 of them on that machine), and test-system's left a watcher for 15 minutes each run. The census reads the host's process table, so the suites switch it off and §162 drives it through a fake `ps`.

Proof: test-codex-adapter §162, 24 rows, 18 red on v8.0.5 (the other six are controls: switched off, below the threshold, an unsigned commit); 22 mutations, all caught — one of them for a defect the first Linux run found: the reset's last statement, `[ -n "$text" ] && echo …`, made the whole step exit 1 when there was nothing to warn about. Suite 3444 → 3468 under bash 5 and `/bin/bash` 3.2; test-system 36/0; ubuntu:24.04 non-root: the same 85 failing rows as v8.0.5, §162 green.

**Stated limits.** A leftover still owned by a live process (a running session's background task) is not an orphan and is not counted until its parent exits. Processes inside a container VM (Docker Desktop) are not in the host's process table. The census runs at the end of a pipeline run only — leftovers from work outside a pipeline show up at the next run's end. The source of the 2026-12-03 `tail` processes was not identified: they were cleaned up before anything recorded their command lines and parents.

## v8.0.5 — 2026-11-29

Review loop: severity decides what is fixed in the run. Ten cycles of a production project (2026-11-27…29) ran 27 fresh code reviews; 18 of them had nothing above Minor, and after 6 of those the orchestrator still sent a fix round and another fresh review of 15–30 minutes. One cycle ran six fresh reviews, the last three after "PASS — no findings". Nothing mechanical forced it — the reviewer gate checks once, at `apd pipeline reviewer` — the texts did. The guide defined dispositions for adversarial findings only, and "accept = real and in scope → fix via builder" took in every Minor of the code reviewer; it called a fresh reviewer after every fix the normal state; it sent the supervisor to check the adversarial fixes while `workflow.md` asked for a re-review before it; the reviewer template said "Minor (consider fixing)" and never said what PASS WITH FIXES means.

The guide (CC and Codex), `workflow.md` and both code-reviewer templates now say the same:

- Critical and Important are fixed in the run. A finding that breaks an acceptance criterion or a declared regression-surface item is Important whatever its label. On Codex: `[CRITICAL]`/`[HIGH]` fixed, `[MEDIUM]`/`[LOW]` spun off.
- A Minor is spun off, not fixed in the run. "Cheap to fix now" is not a reason: the fix is cheap, the review it owes is not.
- A verdict with nothing above Minor ends the code review. A re-review is owed only by the fix of a Critical or an Important; the reviewer gate is advanced once.
- After the adversarial fixes the supervisor is the check — no code review in between, unless a fix reached a file outside `.reviewed-files` with more than a test or a few lines. Codex has no supervisor: there the one re-review is that check.
- PASS = nothing above Minor · PASS WITH FIXES = at least one Important, no Critical · FAIL = at least one Critical.

`apd pipeline spinoff-finding` accepts a closed code review (`reviewer.done`) as the review on record, so the code reviewer's Minor has a record before any adversarial pass; before, the command refused it and orchestrators wrote `deferred-tasks.md` by hand. Such an entry carries `**Source:** code review`. Every new entry's status reads `deferred (accepted, not fixed in this run)` and its seed label `why deferred + follow-up task` — a spinoff is no longer only the record of an out-of-scope finding.

Existing projects: the guide arrives with the plugin; `workflow.md` and the code reviewer through the shipped-copy merge at session start (simulated on that project's customised reviewer: a clean merge, its local lines kept).

Proof: test-codex-adapter §161, 12 rows, all red on v8.0.4; 23 mutations, all caught. Two §151/§152 fixtures took "the previous shipped reviewer text" by its position in the registry and broke on this change; they now choose the base by content. Suite 3432 → 3444 under bash 5 and `/bin/bash` 3.2; test-system 36/0; ubuntu:24.04 non-root: the same failing set as v8.0.4, §161 green.

**Stated limits.** Guidance, not a gate: nothing refuses a fix round after a clean verdict or a code review before the supervisor. A project's own rules (orchestrator memories, lessons) that ask for a fresh review after every change keep applying until the project changes them.

## v8.0.4 — 2026-11-21

Fix: a fresh code reviewer dispatched together with a continued one was not recorded. The first real cycle that used review resume (shadow) sent the SendMessage to the stopped reviewer and the dispatch of the fresh reviewer in one message. `track-agent` took the continued reviewer's `resume` line as "a code reviewer already running" and refused the fresh one's start (`parallel-same-agent`, `elapsed=0s`). SubagentStart is post-spawn, so the agent ran its 24 minutes anyway, unrecorded; the reviewer gate did not count it and another fresh pass was needed — one review and one budget slot lost.

A reviewer whose agent id is in `.review-resumes` is no longer the reference for the parallel gate. Unchanged: a second fresh same-type agent within the window is refused, in either order; a re-started agent with no review-resume record is judged as before; builders are not affected.

**Stated limits.** The refusal at SubagentStart still cannot stop an agent from running — it only leaves its start unrecorded (pre-existing, v6.27 note in the script).

## v8.0.3 — 2026-11-20

Review resume reminds the orchestrator at the dispatch. Two real cycles ran with `APD_REVIEW_RESUME=shadow`: a snapshot was taken after every review and not one reviewer was continued — every re-review was a fresh one (25, 21 and 18 minutes in one cycle), because the steps stood only in the guide. Now, when a stopped code reviewer can be continued, the dispatch of the fix builder and the dispatch of a fresh code reviewer each carry a note naming its agent id, the `review-delta` command and the SendMessage; once per reviewer stop and class, logged as INFO `review-resume-hint`. Advice only — nothing is blocked, and with the switch unset or under Codex nothing changes.

The note is `additionalContext` on the hook's stdout. Measured on Claude Code 2.1.329: what a PreToolUse hook writes to stderr with exit 0 is filed in the transcript and never shown to the model.

**Stated limits.** Dispatches issued in one message may each carry the note. Not measured live: whether the orchestrator follows it. Found on the way, unchanged here: the wall-clock note of `guard-agent-reload` goes to stderr and so reaches the model only through the copy `pipeline-advance` prints.

## v8.0.2 — 2026-11-19

Fix: a false block of `guard-bash-scope` that cost agents a turn each on a real project — a scratchpad file named by `basename` or `date`.

**What was measured.** Three pipelines on one project under v8.0.1: 51 blocked commands read back from the transcripts with their exact text. The largest group was a write into the session scratchpad whose file name came from a substitution (`for t in tests/…Test.php; do n=$(basename $t .php); phpunit $t > $S/$n.txt; done`, `D=<scratchpad>/rv-$(date +%H%M); mkdir -p "$D"`), refused as "unresolved variable or substitution". The second was a code reviewer's `while read f; …; done < .apd/pipeline/.reviewed-files` with its output in the scratchpad, refused by the substring test that runs before the parser — that one is NOT fixed here, see the limits.

**What changed.**
- The target of a redirection, or of `mkdir`, `touch`, `tee`, in a directory that is literally in the session scratchpad, whose one unresolved component is built around `$(basename …)` or `$(date +FORMAT)` (digits-only conversions), is placed in that directory. `basename` takes one or two arguments — a plain literal that is not an option, a word in double quotes, or a bare variable the command assigned a single ordinary word (a loop variable: every item) — so it prints at most one name and that name has no slash. Every existing entry the name could be is resolved and must stay in the scratchpad.
- A variable carries such a name when its first assignment in the command is one (`n=$(basename $t .php)`), until anything else writes it.
- The rule is withdrawn — the command is judged exactly as in v8.0.1 — when the same command could plant a link in that directory or make `basename` and `date` something else: another write there by any other tool; a program handed to an interpreter; `eval`, `source`, `.`, `trap`, `alias`, `enable`, `hash`, a variable in command position; a function of that name; `PATH`, `IFS`, `BASH_ALIASES`, `BASH_CMDS`, a name reference, an assigning or indirect expansion, `select`.

**Proof.** 4171 distinct real commands that mention `basename`, `date` or `.reviewed-files`, plus 1500 others, judged by the v8.0.1 binary and the new one for a builder, a review role and the orchestrator: 107 go from refused to allowed, none from allowed to refused, the orchestrator has no difference. An independent audit judged the FIRST cut NOT SAFE (418 probes: two basenames spelling `../`, the rest of the path staying on a word split from an unquoted basename, GNU `basename -z`, `trap` / `source` / a respelled `PATH` replacing `basename`, and two groups of new refusals); the rule was rewritten narrower, each finding is a row in `guard/internal/bashscope/names_test.go`, and the rewrite has rows and mutations of its own. A second, narrow audit pass over the rewrite (267 probes × three callers) found the mark machinery sound and one defect in it, closed with rows and a mutation and NOT re-audited: `printf -vn …` — the name riding on the option — rewrote a variable that held a name without the guard noticing. Suite §160 goes through the launcher.

**Taken out before release.** The first cuts also let a review role READ `.apd/pipeline/.reviewed-files` after a writing word in the same command, by a scan of the command's text that ran before the parser. Seven defects were found in that one scan over five rounds, each fix opening the next — `cat` standing as an OPERAND (`dos2unix cat <list>`, likewise an escaped or quoted `<`) was read as the reading form, a mention hidden behind a backslash, a program in a word whose quoting the scan did not follow (`perl -e$'…\'…'`), a function or alias named `cat`, a builtin name broken by quotes (`al''ias`), a `trap … DEBUG`, a quote inside `"${x:-"…"}"`. A read of the list is refused exactly as in v8.0.1; doing it soundly means judging it from the parser's events, which is a change of its own.

**Stated limits.** A review role's command that names `.apd/pipeline/.reviewed-files` after a writing word (`mkdir -p <scratchpad>/rv && for f in $(cat <list>); …`) is still refused — read the list with the Read tool, or in a command of its own. Outside the scratchpad a name from a substitution is refused as before, also inside the caller's own scope. Only `basename` and `date +…` are names: `${t%.php}`, `$1`, `dirname` and every other substitution stay unresolved, and so does `basename` with an option, a pattern or a variable the command did not assign. One marked component per target, one basename in it. Unquoted in an ARGUMENT a basename is refused (`touch $S/p-$(basename $f)`) — write it in double quotes; `cp`, `mv`, `ln` and every other tool are judged as before. A link brought into the directory by a program the guard does not read (a script file that runs `ln`) is not seen, as no program's own writes are — the same holds in v8.0.1 for a name written out. Not changed here, found on the way and identical in v8.0.1: `python3 - arg <<EOF` — a program on stdin beside a positional argument — is not scanned for writes; `ln <file in the pipeline directory> <elsewhere>` followed by a write through the hard link passes; a link planted and written through by ONE command with the name written out passes; `timeout` as text inside a grep pattern after `\|` is refused by the portability guard; `ln -sf /usr/bin/git <dir>/git` is refused by guard-git.

## v8.0.1 — 2026-11-17

Fix: a signed commit is judged before Claude Code's hook time limit, and the pipeline is reset after a commit wherever the commit stands in the command.

**The defect.** `guard-git` runs the pipeline gate and the project's `verify-all.sh` inside a PreToolUse hook with a 30 s limit. Claude Code cancels a hook that passes its limit and then runs the call. On a project whose verification takes minutes every signed commit therefore went through unjudged — six of six on one real project in a day, on v7.5.3 and v8.0.0 alike — and nothing recorded it: cancelled guards are reported at the reviewer and verifier steps, and a commit comes after both.

**What changed.**
- The verifier step records the tree it verified in `.apd/pipeline/verified-tree.done`, signed the way the step flags are: HEAD, the tree git itself would write for the project's working files (content, file modes, links, deleted and new files, the commit a submodule or nested repository stands on; what the framework writes is left out; staging changes nothing) and the verification script that ran. It is computed in a copy of the index with a throwaway object directory — the repository is not touched. The record is written only when a verification ran and the tree is the same after it as before; a file edited while the verification ran is not recorded as verified, and the step says so (as it does when git cannot write the tree).
- The verifier step always really verifies: it removes `verified.timestamp` before its run, so the 120 s cache of the generated `verify-all.sh` no longer turns a second pass of the step into a skip.
- `guard-git` skips its own verification when the commit is made from that same tree and it would run that same script. Otherwise the verification runs in the hook as before — within a budget (`APD_COMMIT_GATE_SEC`, default 22 s, at most 25). A verification or a pipeline gate that does not finish in time REFUSES the commit (`commit-gate-timeout`) and is killed with everything it started; the message names the way out: run the verifier step again, which has no time limit, and commit without changing a file.
- `pipeline-post-commit` recognises a signed commit anywhere in the command (`git status --short && APD_ORCHESTRATOR_COMMIT=1 git commit …` left the finished pipeline standing), through the same judge as the guard. The plain form resets as before. The forms it used to miss reset when a commit landed in this project and keep the pipeline when HEAD did not move. Its hook is asked about every git command and has 60 s instead of 10 (a reset cut off at 10 s lost the run's `run-end` line).

**Behaviour to expect.**
- A file changed after the verifier step on a project with a slow verification blocks the commit until the verifier step is run again. That includes a commit-message file written into the project and a commit made in a nested repository.
- A verification that writes files into the tree (caches, reports) never matches its own record: add them to `.gitignore`.
- A pipeline that passed its verifier step before the update has no record: its commit runs the verification in the hook once more, within the budget.
- On a project whose verification is slower than the budget, commits used to go through unjudged. They are judged now — a commit the gate or the verification refuses is refused.

**Stated limits.** The fingerprint covers the project directory; in a repository larger than the project a change outside it is not seen. Ignored files are not part of it. Uncommitted changes inside a submodule or nested repository are not seen, only the commit it stands on. A nested repository with no commit, or a file git cannot read, gives no fingerprint: nothing is recorded as verified and the verification runs in the hook every time. A verification whose result depends on something other than the files (a database, the network) is trusted as of the verifier step. The verification's output is shown when it ends, not while it runs. The pipeline gate reads every unstaged and untracked file; several thousand of them do not fit the budget and the commit is refused until they are staged or ignored.

## v8.0.0 — 2026-11-16

Major: the three guards that read shell commands — `guard-bash-scope`, `guard-git`, `guard-spec-blind` — are judged by one compiled program, `apd-guard`, whose source is in the repository (`guard/`). Nothing about how a project is set up changes; what a guard allows and refuses changes in the ways listed below, which is why this is a major version.

**Why.** Each of the three read a command with its own bash/awk tokenizer. An independent review called that the weakest part of the framework: a shell is not a regular language, every audit pass since v7.1 found shapes the tokenizers read differently from bash, and each fix was another special case. `apd-guard` reads the command with a shell parser (`mvdan.cc/sh`) into one sequence of events — commands with their words and redirections, the places where a `cd` or an assignment stops leaking (subshells, substitutions, pipeline elements), loops, function calls — and all three guards judge that same reading.

**What stays the same.** The scripts `bin/core/guard-bash-scope`, `guard-git`, `guard-spec-blind` keep their names and arguments; `hooks/hooks.json`, the Claude Code and Codex adapters and the MCP server are untouched. Block messages and the reason names in `guard-audit.log` are the ones they were. The scripts now resolve the project, run the judge, print the message and write the log line; for a signed commit `guard-git` still runs the pipeline gate and `verify-all.sh`.

**A guard whose judge cannot answer refuses.** A missing or non-executable binary, an exit code other than "allow" or "block", a killed process, or an exit code 0 without the judge's own word `ok` (an empty file at the binary's path runs as an empty script) all block the call, with `guard-binary-missing` or `guard-error` in the log. Binaries ship for macOS and Linux on amd64 and arm64.

### Holes closed (each passed the v7.5.3 guards)

Write scope (`guard-bash-scope`):
- brace expansion — `cd src; rm {a,/etc/passwd}` deleted outside the scope;
- `cat <<X | sh`, a here-string fed to a shell, `tar xf`;
- a variable or the working directory set inside a subshell, a substitution or one side of a pipe counted for the commands after it;
- `X=v cmd` treated as a lasting assignment; `eval` read as a separate shell;
- the exemption for APD's own tools matched by path suffix (any script named like one passed);
- bundled short options (`curl -sSLo out`, `cp -rt dir`), abbreviated long options;
- shell functions (called quoted, defined in a subshell, shadowing a builtin);
- `HOME=` moving `~`, a quoted tilde.

Git (`guard-git`):
- git aliases and configuration supplied by the command (`-c alias.…`, `GIT_CONFIG_*`, `HOME=`, a nameref onto one of those variables);
- plumbing that does what a guarded command does (`commit-tree`, `update-ref`, `send-pack`).

Adversarial reviewer (`guard-spec-blind`):
- on a case-insensitive volume (stock macOS) `cat .APD/pipeline/spec-card.md` read the spec card;
- a symbolic link into the pipeline directory, or to one of its ancestors;
- `$HOME/…/project` where `~/…/project` was refused;
- a variable the command itself assigned (`x=.a*/p*/s*; cat $x`, `d=.apd; cat $d/*/*`);
- the dispatcher's aliases — `apd pl show spec`, `apd rp` — and `apd pipeline  show` with two spaces;
- `.reviewed-files` as the end of a word that also carried another path.

### Behaviour that changes for a working project

New refusals:
- a pipeline agent may not `git merge`, `rebase`, `cherry-pick`, `revert`, `am` or `pull`, and may not write git configuration;
- `git commit-tree`, `update-ref` and `send-pack` need the orchestrator's marker;
- git run through `xargs`, `find -exec` or `parallel` is refused unless the subcommand only reads (`diff`, `log`, `show`, `status`, `blame`, `ls-files`, `hash-object` …);
- after any nameref declaration (`declare -n`) in a command, git in that command is refused;
- `HOME=…` or `GIT_CONFIG_*` in front of git is refused;
- for the adversarial reviewer: Glob/Grep rooted at an ancestor of the project; a variable given more than 256 values and then used; shells nested more than eight deep.

Now allowed (the old guards refused them by mistake):
- the orchestrator's push when the remote comes from a variable and the marker is on the statement: `REMOTE=$(apd git-remote) && APD_ORCHESTRATOR_COMMIT=1 git push "$REMOTE" main` followed by anything;
- commands whose heredoc bodies carry PHP or SQL text that looked like a path or a pattern;
- `unzip -p`, `unzip -l` and other reads that were taken for writes; ANSI-C `\u` escapes in a command word; arithmetic that spans lines.

Refused because the parser does not read them, also when the write is in scope: `"$((cmd) )"`, a heredoc tag that is not ASCII, a heredoc tag with a backslash-escaped quote, a redirection whose file name carries a substitution (`> out-$(date +%s).txt`).

### Proof

- Go tests: table rows for each guard; `guard/mutations.py` removes one mechanism at a time — 416 mutations, each caught by a row (the whole list run in one go on the final source).
- The suite, with the compiled guards behind the launchers: 3306 checks, bash 5 and /bin/bash 3.2; test-system 36. Ten rows changed: five read the old scripts' text, five are verdicts the parser reads differently (listed above). It stood at 3325 while the bash guards were still beside the launchers; the 19 rows that tested the old tokenizer's emit protocol left with them.
- Measured before the audit fixes, with the bash guards still in the tree (they are in git history only now, so neither can be repeated on the final source): a shadow run of the whole suite with both judges on every guard call: 733 spec-blind calls and 404 git calls with the same verdict; bash-scope 578 of 587, the nine differences being the five verdicts above and four reason texts.
- Replay, measured at the same point: every Bash command the adversarial reviewer ever ran in the local transcripts (8,967), 4,000 commands that mention git and 6,000 others were judged by the old and the new guards — judged only, never executed. It found what no row had: a crash on an empty heredoc, the documented push recipe refused, `printf` with a variable argument read as a configuration write, `xargs git diff` refused, and a rule of mine (the reviewer gets no `ln`) that 37 real commands contradicted. After the fixes the new guards block five commands the old ones allowed (two artefacts of the replay's own fixture, three a reviewer experimenting with git configuration in the scratchpad) and allow about thirty the old ones blocked, all false blocks by inspection.
- As a non-root user in an ubuntu:24.04 container, on the final source: 85 failing rows, every one among the 88 v7.5.3 has there (the three missing are timing rows of `stall-watch`); the four binaries built in a Linux container are byte-identical to the ones built on macOS, and CI compares the committed binaries with a fresh build.
- One independent audit, three passes. Pass 1: NOT SAFE — nineteen commands the v7.5.3 guards refused and the first build allowed (a substitution in a `case` pattern or inside `[[ … ]]` was never read; a three-million-word brace expansion in dead code outlasted the hook timeout; the pipeline fence in another letter case; `read l; eval "$l"`; git named through a variable; eight shapes for the reviewer; an empty file at the binary's path allowed everything). All fixed, each with a row and a mutation. Pass 2: the nineteen closed and the launchers safe, eight findings around the fixes (after the reader loses track the orchestrator's fence was off for relative paths; a quoted multi-word variable in command position; substitutions inside extended patterns; a `)` in quotes inside `${x:-<(…)}`; the git re-read losing quoting; signed brace bounds; the root substitution behind wrappers; text fed to `eval`/`source`). Pass 3, narrow, over those fixes (1,510 commands on three engines, 2,451 verdicts): the eight closed; three opened by the fixes (an unquoted multi-word variable among the arguments behind a variable in command position, `time` out of a variable, a multi-word value dropped by the git reduction) and three older ones (`nice cd` in a variable, a `)` in a comment inside kept text, a recursive `ls` in an unreadable command) — fixed, each with rows and mutations. **There was no fourth pass: the fixes of the third are proven by rows and mutations only, not independently confirmed.**

### Stated

- The adversarial reviewer's `cd` out of the project is not followed, and a path assembled by a command substitution (`$(echo .apd/pipe)line`) is not caught.
- `git push $FLAGS` with a plain variable that expands to `--force` is not caught (as in v7.5.3).
- The pre-existing list from the audit (tools run by absolute path, `bash -lc`, `trap`, interpreters that build a path) is unchanged from v7.5.3 and is in the backlog.
- From the third audit pass, not fixed: a function defined among several items of a loop; for the adversarial reviewer, the project root reached through an unknown wrapper, held in a variable (`d=$(git rev-parse --show-toplevel); find $d`) or followed by `$(true)` / `${x:-/}`; text read into a variable and run without `eval`, or piped to `$SHELL`.
- False blocks, stated: `git -c key=$VAR …`; `c='cd src'; $c; touch a` for the orchestrator; `: {1..5000}; touch src/a`.
- As in v7.5.3: `env X=git bash -c '$X push --force'`, a conditional assignment (`false && g=true`), `printf … | bash /proc/self/fd/0`, `| ash`, interpreters that run their stdin, a script written to a file and sourced.
- The old bash guards are removed in this release (`bin/core/guard-*.bash`); there is no second engine and `APD_GUARD_ENGINE` does nothing.

Suite 3317 → 3306 (bash 5 and /bin/bash 3.2).

## v7.5.3 — 2026-11-13

Patch: a compaction in the middle of a pipeline is no longer refused.

**The defect.** `guard-compact` (the PreCompact hook) exited 2 for every compaction while a pipeline was unfinished, without looking at who asked for it. Measured on Claude Code 2.1.323 with a small context window: the hook payload carries `trigger` (`manual` or `auto`); a refused automatic compaction does not happen and is attempted again on every following step (seven refusals in one short probe, no PostCompact), so the context only grows. A long pipeline step was being walked toward the limit by the guard that meant to protect it.

**The fix.** The guard never blocks. In the middle of a pipeline it appends one INFO line to `guard-audit.log` — `compact-during-pipeline|trigger=<manual|auto|unknown> next=<step> task=<task>` — and exits 0. After the compaction `session-start` prints, under "Pipeline in progress", the commands that read the spec and the plan back from disk (`apd pipeline show spec`, `show plan`, `pipeline status`). The pipeline state itself was never in the context: it is on disk and a compaction does not touch it.

**Proof.** §158, 16 rows: both triggers and a missing/garbled one pass, the log line carries the trigger, the next step and the task, nothing is logged for a finished pipeline or with no pipeline, `session-start` names both commands, SPEC says what the guard does. 11 of the 16 are red on v7.5.2. Ten mutations, each flipping at least one row under both bashes; an eleventh flipped nothing and the code it touched was dead and is removed. As a non-root user in an ubuntu:24.04 container the set of failing rows is the one v7.5.2 has there. Not audited (one guard that now only records).

**Stated.** What Claude Code does at the real limit when the hook keeps refusing was not measured — it would take filling a whole window. After a compaction the orchestrator still has to read the spec and the plan itself; the commands are printed, not enforced. `session-start` still resets a pipeline whose oldest step is more than 24 hours old, also after a compaction — unchanged here.

Suite 3301 → 3317 (bash 5 and /bin/bash 3.2).

## v7.5.2 — 2026-11-12

Patch: `apd pipeline review-delta` left its temporary directory behind when the reader stopped reading early. Only a project with `APD_REVIEW_RESUME` set runs this code.

**The defect.** The delta was printed as it was computed and the temporary directory (`apd-rr.*`) was removed at the end. A reader that closes the pipe before the end — `review-delta | grep -q …`, `| head -1` — kills the process on its next write, and the removal never ran. The suite's own rows left one behind on most runs.

**The fix.** The whole delta is written to a file, the directory is removed, and only then is the output printed. The directory is now created from a full template under `TMPDIR` (`mktemp -t` on macOS does not use `TMPDIR`).

**Proof.** §157 +2 rows: read to the end (delta whole, directory gone) and a reader that closes the pipe after the first line. With the old print-then-remove order the second row is red and nothing else changes (3300/1); a hand run left the directory 11 times out of 11, the fix 0. As a non-root user in an ubuntu:24.04 container both rows are green and the set of failing rows is the one v7.5.1 has there. Not audited (one function).

**Stated.** The output arrives at the end, not as it is computed. A `review-delta` that is itself killed while computing still leaves its directory.

Suite 3299 → 3301 (bash 5 and /bin/bash 3.2).

## v7.5.1 — 2026-11-12

Patch, same day as v7.5.0: on Linux `apd pipeline review-delta` did not name a file it could not read. Found by the first CI run of v7.5.0 (both Linux jobs red on one §157 row, macOS green).

**The defect.** The delta asked `diff -q` whether the reviewed copy and the current file differ and read an exit code of 2 as "could not be read". GNU `diff -q` answers "differ" from the sizes alone and never opens the files, so an unreadable file of a different size came back as changed, the unified diff that followed printed nothing, and the file was left out of the output — not shown as unchanged, but not named `# NOT COMPARED` either. BSD diff opens the file, which is why macOS was green.

**The fix.** Both sides are tested for readability before `diff` is asked. Only `review-delta` is touched, so only a project with `APD_REVIEW_RESUME` set.

**Proof.** The §157 row `a file that cannot be read now is named NOT COMPARED, never left out`, executed as a non-root user in an ubuntu:24.04 container: red on v7.5.0, green with the fix, no other row changing. Not audited again (one branch, seven lines).

Suite 3299 (unchanged; bash 5 and /bin/bash 3.2).

## v7.5.0 — 2026-11-12

Minor: review resume — after a fix, the code reviewer that already read the task can be continued for the changes alone, instead of a fresh reviewer starting from zero. Opt-in and off by default: with `APD_REVIEW_RESUME` unset nothing in this release runs. §157 83 checks, 78 mutations each flipping at least one row, both bashes; three passes of independent audit, the last SAFE.

**Why.** Measured on ten real runs of one project (2–7 h each, serial, 95% agent time): reviews are about 41% of a run and fix cycles 33%, and every re-review after a fix starts from nothing — 22–29 minutes and 430–490k tokens of context to re-read a task the previous reviewer had just read.

**The switch.** `APD_REVIEW_RESUME=shadow|on`. Unset, any other value, or the Codex runtime → off. `on`: a continued reviewer's stop counts for the reviewer step like any other. `shadow`: the resume is allowed and recorded, but the gate does not count that stop — a fresh reviewer is still required, so the two can be compared on real runs before anything depends on the resume. The gate reads the mode from the record the guard wrote, not from the environment of the step.

**How it works.** At the next ALLOWED dispatch after a code reviewer stops, `guard-agent-reload` copies the task's files as that reviewer saw them (`.apd/pipeline/.review-snapshot/<id>/`: `files/`, `list`, `skipped`, `stamp`, `head`). After the fix, `apd pipeline review-delta [agent-id]` prints what changed since (read-only, takes no lock), and `guard-send-message` lets through exactly one thing it has always blocked: the orchestrator's SendMessage, by id, to a stopped code reviewer that has a snapshot of that stop. Each resume is a line in `.review-resumes`, an INFO `review-resume` in guard-audit, and one slot of the reviewer dispatch budget; two resumes per reviewer at most. Everything else gets the old block plus `Review resume refused: <reason>`.

**When there is no snapshot (and so no resume — a fresh reviewer as before).** A non-review agent has an event in the ledger since the reviewer started or resumed, or is still running; the project is not a git work tree with a commit; another copy is in progress. A file is listed as `skipped`, never copied, when it is a symlink, larger than 1 MB, modified in or after the second of the stop, or reached after the 10 s limit — and the delta names every such file `# NOT COMPARED`, never "no changes". The delta's base is the copy, else the HEAD recorded at snapshot time; if that commit is gone it says so.

**What the audit changed.** Pass 1: switch off SAFE (594 cases per bash), switch on NOT SAFE — a snapshot taken after the fix read as what the reviewer saw; a project in a subdirectory of its repository; names git quotes; an unreadable file or a changed mode left out of the delta; a commit made mid-task hiding its change; copying before the budget verdict; the shadow gate read from the environment. Pass 2: those closed; open — a builder running DURING the review, a file written in the same second as the stop, a vanished base commit, the time limit not covering the listing (56 s measured), two hooks copying at once, a repository with no commit or a bare one. Pass 3: SAFE on all three questions (findings closed, the fix round opened no silent delta, switch off identical to v7.4.3 on 162 pairs per bash but for the `review-delta` usage line).

**Stated.** Claude Code only. A change made by hand outside the ledger that leaves no newer mtime (a deletion, `mv` of an older file, `touch -r`) is not seen. Git-ignored files are not in the delta. Several resume calls in ONE message can pass the cap or the budget (each is judged before the others are recorded). "Reviewer" is a class by agent name. A lock left without a process id, or naming a live unrelated process, stays until the pipeline reset — no resume for that reviewer. A hook killed mid-copy followed at once by a dispatch can leave a snapshot with a cut list; the delta then over-reports. A second snapshot of the same reviewer depends on the `resume` line in the ledger. On a tree with 4000 pre-spec dirty files the hook takes its 10 s and the delta 67 s, all `NOT COMPARED`. Not executed: Linux/GNU userland before CI; a live Claude Code session (the 30 s hook cancel, the `resume` ledger line).

**Not changed.** With the switch unset: no gate, guard, exit code or file differs from v7.4.3.

Suite 3216 → 3299 (bash 5 and /bin/bash 3.2), test-system 36/0.

## v7.4.3 — 2026-10-11

Patch: a pass's review COUNTS are recorded by default again; its triage TEXT stays behind the switch.

**Why.** v7.4.1 switched off both writes that carry a pass's review state, because any file in the working tree could be read through commands `guard-spec-blind` let the adversarial reviewer run. v7.4.2 closed those commands. The event log is now protected the way the spec card is — by that guard — and the per-pass numbers are the data the telemetry was built for (does a second or third pass find anything).

**What changes.** `APD_REVIEW_STATE_TELEMETRY` has three readings. Unset, in a Claude Code-only project: the `review-state` event is written (numbers only: `adv=`, `advf=`, `do=`, `dr=`, `sup=`, `supf=`, `disp=`); no rollback entry. `APD_REVIEW_STATE_TELEMETRY=on`: the event and the rollback entry with the triage text, as in v7.4.1 and v7.4.2. `APD_REVIEW_STATE_TELEMETRY=off`: neither, as the default of v7.4.1 and v7.4.2.

**The ignore rule still holds.** The counts are written only to a `pipeline-events.log` that git ignores (`apd init` writes the exclude lines), or where there is no checkout. Where git would show the file, the default skips the event without a WARN and `apd pipeline status` / `apd doctor` print one line: `telemetry: review counts are not recorded (git does not ignore pipeline-events.log) — run apd init`. A project that committed the log under v7.4.0 needs `git rm --cached` first.

**Codex.** Under the Codex runtime, and in any project that has Codex installed (a `.codex/` entry in its root), the default is unchanged from v7.4.2 (no review state written): `guard-spec-blind` is a Claude Code hook and nothing keeps a Codex reviewer out of the memory directory, and one run can mix the two runtimes. The counts are written there only with `=on`. Found by the audit of this patch. Stated (audit-743, reasoned from the code, not executed on a real install): a Codex plugin registered globally can drive steps in a Claude Code project that never ran `apd cdx init` (no `.codex/`); counts written there by an earlier Claude Code step are within a Codex reviewer's reach.

**Also stated.** Where git does not answer inside the budget the counts are skipped and nothing reports it. `apd pipeline status` asks git one more question (about 0.1 s); a step that records a review state, about 0.2 s.

**Not changed.** No gate, guard or exit code. The triage text is kept mid-run only when asked for, and what v7.4.2 states about that still stands: a text guard does not stop a command built to evade it, and the same is true of the counts and of the spec card.

Suite 3197 → 3216 (bash 5 and /bin/bash 3.2), test-system 36/0.

## v7.4.2 — 2026-10-11

Patch: `guard-spec-blind` reads a command the way the shell will run it. The adversarial reviewer's blindness was a set of comparisons on the TEXT of a command, and the shell rewrites that text first. Measured on v7.4.1 and identical on v7.3.2, each of these returned exit 0 and printed the spec card: `cat .apd/pipe*/spec-card.md`, `cat .apd/{pipeline,x}/spec-card.md`, `cat .ap\d/pipeline/spec-card.md`, `git grep --no-index -n R1`, `git add -f . && git diff --cached`, `grep -rn R1` (no path = the current directory), `grep -rn R1 /absolute/path/of/the/project`. §155 517 checks (508 commands, one row each: 289 to refuse, 219 a reviewer must keep), 98 mutations each flipping at least one row, both bashes with identical verdicts; independent audit `audit-740` passes 9–12, the last two SAFE against v7.4.1 (0 of 4654 commands that the old guard refused and the new one allows).

**What is refused now, for the adversarial reviewer only.** A glob, brace group, escape or expansion that can name the pipeline or memory directory, something inside it or — for a reader — an ancestor (`_brace_alts`, `_gtok`, `_glob_reaches`, with the shell's leading-dot rule). git reading the working tree past the index (`--no-index`, `--untracked`, `--no-exclude-standard`, and the prefixes git accepts), staging (`git add`, `stage`, `update-index --add`), a subcommand or alias the text does not show, `ls-files` listing ignored files. A recursive reader with no path operand (grep -r, rg, ag, ack, find, fd, tree, du, ls -R — the rule the Grep and Glob tools have had since v7.0), and the project root under another name: an absolute path, `~`, `sub/..`, `$PWD`, `$(pwd)`, `$(git rev-parse --show-toplevel)`, `$CLAUDE_PROJECT_DIR`. A program that walks the tree from the current directory. Shell settings that change what a glob matches (`dotglob`, `globdots`, `extglob`, `GLOBIGNORE`), and `GREP_OPTIONS`. The orchestrator, builders and the contextual reviewer are not touched (0 of 294 refused in each role).

**What the audit changed.** Pass 9: no regression, but fail-opens inside every class the first cut claimed to close — an expansion turned into `*` inherited the leading-dot rule and so never matched `.apd`; the root as an absolute path or `$PWD`; a subcommand from a variable; `grep --directories recurse`. (That pass also EXECUTED a list of realistic commands instead of judging them, and `npx` downloaded packages into the user's `~/.npm/_npx` — outside its temp directory. From pass 10 on: judge with the guard, never execute a command list.) Pass 10: NOT SAFE for false blocks — judging every raw token as a path refused `ls src/*.{go,py}` and `grep -rn '.*' src`. The glob test moved to where the command is known, so a pattern, a `find -name` value or an interpreter's code is not a path. Pass 11: SAFE, and a list of what that move had reopened (`sed -n p <glob>`, `cat $(echo <glob>)`, a `for` list, a redirection target after a space, git arguments) — all closed. Pass 12: SAFE; two small forms it found reopened (`xargs -I{}`, `jq --rawfile`) were closed afterwards, with rows and mutations, and were not re-audited. Mutations found special cases for awk, sed and perl that no command could tell from their absence; they are gone, and `awk -f <glob>` / `sed -f <glob>` are judged like any path.

**Review-state telemetry stays OFF by default.** v7.4.1 switched it off until the guard was closed. It is closed against the natural and half-natural ways to read; it is not, and a text guard cannot be, closed against a command built to evade it (the root or a blinded name held in a variable, an option from a variable, a program that assembles the path). With `APD_REVIEW_STATE_TELEMETRY=on`, pass 1's triage is therefore within reach of a reviewer that sets out to get it after a rollback, where v7.3.2 has deleted it. Turning it on is a decision about that risk, not a default.

**Stated.** The guard reads bash. Claude Code's Bash tool may run the user's shell, and zsh expands globs differently (`**` without an option, qualifiers such as `(D)`, `<->`); no audit pass executed anything under zsh. The list of evasions in SPEC is what one auditor thought of in four passes, not a proof of completeness — every pass found new spellings. False blocks: of 1126 realistic reviewer commands judged, 36 are refused that v7.4.1 allowed — `cd src && rg main` (name the path: `rg main src`), a variable beside a component called `pipeline` or `memory`, a regex beginning with `.*` in a loop list, beside a process substitution or as a script argument (`python3 tool.py --pattern '.*'`), `ls -d .*`, `git config --get alias.x`. `git grep` over TRACKED memory files reads them as before. GNU grep/sed/find/xargs were reasoned about, not executed, before CI.

Suite 2680 → 3197 (bash 5 and /bin/bash 3.2), test-system 36/0.

## v7.4.1 — 2026-10-11

Patch, one day after v7.4.0: the run telemetry no longer keeps a pass's review state on disk in the middle of a run. v7.4.0 did, and that weakened the adversarial reviewer's independence in one flow; found after the release, by a commit security review (titles only) and four more passes of `audit-740`. §154 80 → 102 checks, 89 mutations each flipping at least one row, both bashes; audit passes 5–8, the last SAFE against v7.3.2 in the default configuration (11 flows searched byte for byte — working tree, ignored files, TMPDIR, every git object, stash, index).

**What was wrong in v7.4.0.** A rollback of the reviewer or verifier step is where the pipeline DELETES pass 1's summary and rationale before pass 2 runs. v7.4.0 kept them across that rollback: the triage text in `adversarial-rationale-rollbacks.md`, the counts in a `review-state` event. `guard-spec-blind` keeps the adversarial reviewer out of the memory directory, but it has to let it read what git shows — and once the file was tracked (a project that commits its memory directory whole) the next entry was in `git diff HEAD`; untracked, it was one `git add -A` away from `git diff --cached`; ignored, it was still readable through `git grep --no-index`, `git grep --untracked` and `git add -f .`, which the guard allows. v7.3.2 has nothing on disk at that point.

**What v7.4.1 does.** The two writes that carry a pass's review state — the `review-state` event and the rollback entry — happen only with `APD_REVIEW_STATE_TELEMETRY=on` in the step's environment. Without it, which is the default, `pipeline-events.log` holds `advance`, `rollback`, `verify` and `run-end`, `adversarial-rationale-rollbacks.md` is not created, no question is put to git before a step, and after a rollback pass 1's triage is nowhere — as on v7.3.2. The per-pass findings v7.4.0 set out to record are therefore NOT recorded until the guard refuses those git commands; that is the next release, and the default changes only with it.

**With the switch on,** the rules the audit forced still hold: the state is written only to a file git ignores (`git -C <project> check-ignore`, under the 3 s budget; tracked, merely untracked, a refusal by git that is not "no repository", or no answer = no write, one WARN naming the way out); the rollback entry is prepared in a temp file inside the memory directory, never TMPDIR.

**Also.** `apd init` adds `pipeline-events.log`, `adversarial-rationale-rollbacks.md` and `.apd-ev.*` of the memory directory to `.git/info/exclude` unless git already ignores them, and `templates/gitignore-entries.txt` carries the same names for a new project. A symlink in the place of a telemetry file is refused (an append through it left the project). `APD_TELEMETRY_TREE_SEC` accepts 1–20 only (`08` was an arithmetic error on every step's stderr; a large value could hold a step past the 30 s the Codex MCP wrapper allows).

**What the audit changed in this patch.** Pass 5: my first fix (the temp file out of TMPDIR) closed the weaker form of the finding; the git channel was the real one. Pass 6: "do not append to a TRACKED file" was not enough — an untracked file that is not ignored is one `git add -A` from the diff, and `git rm --cached` (which my WARN recommended) leaves exactly that state; a ceiling directory and a case-different tracked name gave a false "untracked". Pass 7: the ignore rule held in 16 of 17 shapes (a memory directory that is a symlink into the repo read as "no git"), and my argument that `git grep --no-index` was no regression held only where no rollback happens — in the rollback flow v7.3.2 has deleted the triage and v7.4.x had not. Hence the switch. Pass 8: default SAFE against v7.3.2 and v7.4.0; switch on, NOT SAFE against v7.3.2, for the guard hole alone.

**Stated.** Pre-existing and identical on v7.3.2, not changed here: `git grep --no-index`, `git grep --untracked`, `git add -f .` and a glob in a path (`cat .apd/pipe*/spec-card.md`) pass `guard-spec-blind` for the adversarial reviewer — they read the spec card. A project that ran v7.4.0 and committed its memory directory may have `adversarial-rationale-rollbacks.md` in its history: `git rm --cached` it and decide about the history. Work outside the 3 s budget grows with its input (the dispatch count over `.agents`, the copy of a rationale when the switch is on); measured only on unrealistic inputs.

Suite 2658 → 2680 (bash 5 and /bin/bash 3.2), test-system 36/0.

## v7.4.0 — 2026-10-10

Minor, observability only: the pipeline records what it did, and decides nothing more than it did before. No new gate, threshold, agent or review layer; the 20-column metrics row, every exit code and every existing file are what they were. §154 80 checks (35 of the first 55 red on v7.3.2), 71 mutations each flipping at least one row, bash 5 and /bin/bash 3.2, a trial on copies of eight real projects (transcripts identical to v7.3.2), independent audit `audit-740` in four passes (three NOT SAFE, the fourth SAFE against HEAD over 2100 steps).

**Why.** A run left ONE metrics row, written at reset from whatever state survived until then. A rollback deleted the adversarial and supervision summaries and their rationale unarchived, so a run with thirty dispatches closed as `0:0:0`; a re-advanced step overwrote its own timestamp; nothing recorded the working tree at any point; `verify-all` was not timed; a run replaced by a new spec without a reset left no row at all; a failed log write was silent. Any decision about what to optimise would have been made on the last state of each run.

**`pipeline-events.log`.** `bin/lib/telemetry.sh` (sourced by `pipeline-advance` and `pipeline-doctor`, by no hook) appends events to `<memory>/pipeline-events.log` as they happen: `<ts>|v1|<run>|<event>|<fields>|<task>`. `run` is the epoch of `spec.done` — column 3 of the metrics row — so the two files join on (run, task) with no new state. Events: `advance` and `rollback` (step, dispatch counts from the ledger, working-tree fields), `review-state` (the adversarial/supervision summary and rationale counts, observed at the top of every state-changing step — before a rollback, a reset or a spec re-advance can delete them), `verify` (duration and exit code of `verify-all`), `run-end` (`completed`, `partial`, or `superseded` for a run a new spec replaced; BLOCK lines since the spec, by reason). A rollback of the reviewer or verifier step also keeps the summaries and rationale it deletes, once per review state, in a new file `adversarial-rationale-rollbacks.md`; `adversarial-rationale-archive.md` is not touched by it.

**Rules it keeps.** Nothing reads an event back: no gate, guard, report or hook opens the file, and every function returns 0. A value that was not measured is absent, never 0 (`adv=` is missing when no summary exists, the tree fields are missing outside git, `blocks=` when there is no guard-audit.log). A `review-state` line is an observation, not a pass — what separates passes is `disp=` and `rollback … wiped=1`; its fingerprint includes the files' mtime, so a repeated or interrupted rollback or reset records nothing twice and a summary written again is recorded again. Emission sits after a step's own state changes, so a kill during telemetry leaves the state the step would have left without it. A failed write never changes an exit code and prints one `WARN: telemetry — <file> was not written` per file per invocation; `apd pipeline status` and `apd doctor` report the condition while it lasts. `APD-VERIFY-*` tasks write nothing.

**What the audit changed.** Pass 1, NOT SAFE, eleven findings: the 3 s budget on the git work did not hold — a redirection on the background subshell left the caller's pipe open in every git it forked, a step waited 13 s on a hung `git diff`, and through the Codex MCP tool it timed out at 30 s with `spec.done` written and the lock left behind (the row for it hung git in `rev-parse`, the one position that could not show it); `git diff` rewrote `.git/index` on a rollback, against the comment that called it read-only (`git diff-index` now); telemetry ran the project's external diff driver and filters; a rollback followed by a reset archived one rationale twice (the rollback text moved to its own file); counts parsed git's English summary sentence and wrote `files=0` for a changed tree under a localised git (`--numstat` now); untracked files were not part of the fingerprint in a project that is a subdirectory of its repo; a FIFO in the log's place hung the step. Pass 2, NOT SAFE, seven findings, two opened by the pass-1 fixes: a FIFO in the place of the new rollbacks file hung the rollback, and a NUL byte in a rationale put a bash warning on the step's stderr; also an untracked file named `-rf` blinded the fingerprint, and the dedup matched tasks as substrings. Pass 3, NOT SAFE, one blocker present since the first cut: with no temp file (`TMPDIR` unusable) the git work ran with no budget at all — it is `tree=unmeasured` now; plus numeric comparison of tasks (`42` = `42.0`), a CRLF log, and an unreadable rationale recorded as kept. Pass 4: SAFE — 25 steps × 21 variants × HEAD/NEW × both bashes with no line outside the allowed set, a hang at nine positions costing 3.6–4.1 s per step against 0.34 s.

**Stated.** An advance, rollback or reset that writes an event costs 0.15–0.3 s more (0.13–0.28 s of git on the eight real projects); a git that outlives the 3 s budget is left to finish on its own. A killed step loses its event and leaves an `apd-ev.*` file in TMPDIR. With an unusable TMPDIR every event carries `tree=unmeasured` with no warning, and a rollback keeps no rationale (it warns). `blocks=` counts every BLOCK line in the memory directory's guard-audit.log since the spec, another session's included. `files=`/`ins=`/`del=` use rename detection regardless of the user's `diff.renames`; a clean filter still runs for a modified tracked file; an untracked nested repository and the inside of a dirty submodule are not part of the fingerprint. The existing metrics columns still write 0 for a layer that did not run — the events do not repeat that, the old rows are not rewritten. Not in this release: the code-reviewer's findings (they are recorded nowhere), a human label for a false block, a reader for any of this in `apd report`. GNU coreutils, gawk and busybox were reasoned about, not executed, before CI.

Suite 2578 → 2658 (bash 5 and /bin/bash 3.2), test-system 36/0.

## v7.3.2 — 2026-10-05

Patch: init and a maintenance run of `/apd-setup` no longer drive the synthetic end-to-end task through a project's pipeline directory, and that test now leaves a task alone that has not reached its spec. Two notes from the first `/apd-setup` on v7.3.1 (PLAZMA: 1:1 with the framework, `verify-apd --no-e2e` 108/0/0, drift CLEAN, init and session start changed none of 747 files), each re-measured before a line changed. §153 58 checks (red 39/58 on v7.3.1), 55 mutations each flipping at least one row, both bashes, independent audit `audit-732` in six passes (pass 2 NOT SAFE — a generalisation of mine; passes 3–6 SAFE vs HEAD, the last over 137 pipeline states × both bashes with zero deviations).

**Init verifies without the end-to-end test.** `apd-init` without `--quick` ended with the full `verify-apd` — Section 8, a synthetic task driven through the project's real `.apd/pipeline/` — while `/apd-audit` had used `--no-e2e` since v7.2.4. It now runs `verify-apd --no-e2e` and prints the command for the rest (`apd verify`). `/apd-setup` step 6 and its checklist split the same way: the full check on a first setup (`apd-init` printed `Mode: New project`), `--no-e2e` when maintaining an existing project (`Mode: Update`), with an instruction to say in the report that the end-to-end test was not run. No script depended on init's full run: both session starts and `apd update` call `--quick`.

**A task that has not reached its spec is an active pipeline.** Section 8 skipped a pipeline with a spec, a `.done` marker or a lock. Measured on v7.3.1: a real task's `.guide-marker`, `.brainstorm-marker` and drafted `implementation-plan.md` were gone after the run — the marker overwritten by the synthetic one, then everything removed by the closing reset — and the session that owned them met the guide-marker BLOCK at `spec`. A non-empty marker whose task is not `APD-VERIFY-*`, or a non-empty plan whose first line is not the synthetic heading, now skips the test. The defensive cleanup at the top of `verify-apd` (the spec card a killed run leaves) had the same effect one step earlier, before the busy check looked: it now decides "synthetic" by the card's first heading (a real card that quotes the reserved name lower down was reset), and renames a real task's markers and plan aside inside the pipeline directory, resets, and renames them back. A run killed around that reset is repaired by the next full run, which puts the files back together and only into a pipeline with no sign of another task, and says so; otherwise they stay as `.apd-verify-keep.<name>` — never overwritten, never deleted — and both modes name them. `--no-e2e` still touches nothing; it now warns when it sees a killed run's spec card.

**What the audit changed.** Pass 1: the setup criterion named `.apd/config`, which a Claude Code project does not have (`.claude/.apd-config`) — it is init's `Mode:` line now; the cleanup-before-the-check path above; two rows that could not fail. Pass 2, NOT SAFE: I had widened the busy check to every file the reset removes, and one subagent dispatched outside a task (`track-agent` writes `.agents` for any) switched the end-to-end test off until a manual reset; an empty marker left by a killed run did the same. Withdrawn — those files belong to a signed task, which the spec card already covers, or to nobody — and an empty file is nobody's. Passes 3–5: the set-aside files moved from a temp directory into the pipeline directory (visible, self-repairing), are restored all-or-nothing, and the repair is announced only when it repairs an earlier run.

**.NET conventions template.** `EnableRetryOnFailure` was recommended with no word that a transaction opened by hand then has to run inside the execution strategy: after a bare `BeginTransactionAsync()` the first `SaveChangesAsync` or query throws `InvalidOperationException`. The line carries the rule and an example (`CreateExecutionStrategy().ExecuteAsync`), and the call is written with the three arguments the providers take — the two-argument form did not compile against Npgsql EF 10. The template is scaffolded once and then belongs to the project: existing .NET projects do not receive this text (scaffold is additive; `--force` rewrites).

**Stated.** A task or plan whose own name starts with the reserved `APD-VERIFY-` is read as synthetic. A marker written while Section 8 is running is lost (no lock is held across the section). The renames are one `mv` per file: a run killed between two of them leaves a task's files split — named in the output, not repaired. A set-aside file left beside another task comes back only after that pipeline is reset, as the marker of the older task, and one more reset clears it. `apd init` without `--quick` reports 15 fewer checks than before (Section 8's). Not executed in the audit: that the first operation after a bare `BeginTransactionAsync()` throws (needs a live database) and the SQL Server overload; executed: the call and the example compile against Npgsql EF 10.0.0.

Suite 2520 → 2578 (bash 5 and /bin/bash 3.2), test-system 36/0.

## v7.3.1 — 2026-10-04

Patch: a backup the sync writes is no longer left in `git status`. Reported from PLAZMA the day v7.3.0 landed (which it confirmed as fixing the drift report: the state that had passed as CLEAN is IMPORTANT, exit 1): init refreshed an `AGENTS.md` that the project's `.gitignore` ignores, and `AGENTS.md.bak.pre-v7.3.0` sat in the repo root as an untracked file — one `git add -A` from a commit. Checked on five local projects: the backups under `.claude/` and `.apd/` are hidden only because those directories are ignored there; the root-level one is not, anywhere. §152 33 checks (red 12/17 of the first set on v7.3.0), 24 mutations each flipping at least one row, both bashes, a trial on copies of eight real projects with their own `.gitignore`, independent audit `audit-731` in two passes (both SAFE vs HEAD; pass 1 with four low findings and six rows that could not fail, all closed).

**The mechanism.** After each copy's sync init checks whether a `<copy>.bak.*` exists that git would show, and appends `/<repo-relative path>.bak.*` to `.git/info/exclude` — local to the clone, outside history, so **the project's `.gitignore` is never modified** for the sake of APD's own backups (and a project that asked to see them, by negating the pattern, still does). It covers backups written by this run and ones left by an earlier version, `workflow.md`, every registry copy, every builder's charter backup, the Codex installer's `.codex/hooks.json.bak.*` / `config.toml.bak.*`, and the sync's transient files (`.apd/.shipped/*.new.md`, `*.pending`). The path is written as a literal (`[`, `*`, `?`, `\` escaped), the exclude file is the one git resolves (the common directory in a linked worktree), an existing file keeps its content, and outside a git repository — or with an exclude file that cannot be written — nothing happens and nothing is printed. The records `.apd/.shipped/*.md` are deliberately not excluded: committing them gives a team one merge base, and that is the project's choice.

**An unedited older copy in a project with a short name.** The canonical form used to recognise "a text the framework shipped" puts the project's name back to `{{PROJECT_NAME}}` wherever it occurs, so a name that is also part of ordinary words (`ro`, `api`, `a`) never matched: the copy was "merged … local edits kept" (same result, a wrong message). When the hash misses, the copy is now compared byte-for-byte with each stored text rendered for the project. Any edit, a whitespace-only one included, still goes to the merge — the audit ran 468 outcomes per bash (9 names × 21 variants × 3 copies): final bytes identical to v7.3.0 in every one, the only change of class is MERGED → REFRESHED on unedited copies.

**The flaky §93 row** that failed once on `ubuntu-24.04-arm` in the v7.3.0 CI run: the fixture wrote a transcript's two files a few milliseconds apart; across a second boundary the reconstructed pair was 1 s long and the validator's 3 s minimum rejected it. Reproduced by putting 1.2 s between the writes; the fixture now gives both files one mtime.

**Stated.** The pattern `<copy>.bak.*` also hides a file a user names that way themselves (`AGENTS.md.bak.notes`). The line lands in the exclude file git resolves: the target of a symlinked `info/exclude`, the outer repository when a project is nested in one. A project whose tracked copies are the project's own texts pays about 0.09 s per such copy on each init (the hash misses, the stored texts are rendered). Init is 0.1–0.4 s slower than v7.3.0 on a synced project.

Suite 2487 → 2520 (bash 5 and /bin/bash 3.2), test-system 36/0.

## v7.3.0 — 2026-10-04

Minor: one sync for every file the framework copies into a project. v7.2.4 changed the three review-agent templates and no installed project received the text — while init raised `APD_VERSION` to 7.2.4 and `apd audit-drift` said CLEAN (measured on PLAZMA the next day: all three agents byte-identical to the 7.2.3 templates, drift exit 0, verify-apd and the doctor green). The inventory behind the report found the same "written once" rule on every copy except one: `workflow.md` had a shipped-copy record and a merge since v7.1.6; the review agents were refreshed only when a MARKER was missing; the builder charter, the Codex `AGENTS.md`, the four Codex phase rules, the Codex `workflow.md` and the Codex review agents were written once and never again; drift compared the version, not the content. §151 78 checks (red 60/78 on v7.2.4 — the rest are "nothing happens" controls), 67 mutations each flipping at least one row, both bashes, five trial rounds on copies of the APD configuration of eight real projects (the trial changed the design twice), independent audit `audit-730` in six passes.

**The mechanism (`bin/lib/shipped-sync.sh`).** The v7.1.6 workflow.md state machine, parameterised; workflow.md itself now runs through it (§139's 53 rows hold its behaviour). For each tracked copy init renders the framework's text for the project and:
- a record that differs from it → a plain refresh when the copy equals the record, else `git merge-file` (local edits kept, backup `<file>.bak.pre-v<version>`; a conflict leaves the copy untouched);
- no record, a copy equal to an EARLIER shipped text (hash in `templates/shipped-history`) → refreshed with a backup, the record starts;
- no record, a copy made from an earlier text and then edited → merged from the NEAREST earlier text, which the plugin now ships (`templates/shipped-history.d/`, 70 texts, 548 KB); nearest by a minimal diff, a tie going to the older text;
- a file that shares less than half its lines with every shipped text (a hand-written `AGENTS.md`, a project's own reviewer) → the project's own: left alone, no record, no warning, INFO in drift.
`model:` and `effort:` lines belong to `apd profile` and the pin repair: they are carried from the project's copy into every comparison, so a profile switch is neither a framework change nor a local edit. A copy's line endings and BOM are kept. A changed agent text is announced as taking effect in the next session. A conflict prints a recipe that names three files on disk — the copy, the record, and the framework's text left as `.apd/.shipped/<key>.new.md` — and a row walks it to the end.

**Tracked** (one registry, read by init and by drift): `.claude/agents/{code-reviewer,adversarial-reviewer,supervisor}.md`; the charter block inside every builder agent (extracted and spliced back by a rename, the agent's mode, line endings and everything around the block kept; the record committed only after the block is in the agent); `AGENTS.md`, `.apd/rules/{brainstorm,tdd,debug,finish}.md`, the pure-Codex `.apd/rules/workflow.md`, `.apd/agents/{code-reviewer,adversarial-reviewer}.md`. **Not tracked, on purpose:** `principles.md` — the trial found it rewritten line by line in seven of eight projects (language, git rules); tracked, it reported a conflict on every init. It is the project's file once seeded, like `verify-all.sh` and the memory files.

**`apd audit-drift` dimension E** reads the same registry and the same renders: record ≠ framework text, no record + an earlier text (edited or not), no record + no stored text to merge from → IMPORTANT; local edits on the current text, or the project's own file → INFO. The PLAZMA state is a red row.

**workflow.md.** With no record, an unedited earlier shipped text is now refreshed (hash key `cc-workflow`). Four of eight local projects had been 144–217 lines behind since before v7.1.6, waiting for a by-hand step.

**Found on the way, and fixed.**
- `apd-init` on a PURE-CODEX project created `.claude/` on every session start — `rules/workflow.md`, `memory/*`, `.apd-version`, and attempts at CC review agents (the Codex session-start hook calls init); after that the installer and the resolver treated the project as a hybrid and read the CC copy of the rules. Init runs no CC-native step there now; a `.claude/` left behind by an older init is named in a warning, never removed.
- Init wrote agents with `sed "s/{{PROJECT_NAME}}/$PROJECT_NAME/g"`: a `&` in a project's name came out as `Plaz{{PROJECT_NAME}}ma`. Every render is a literal substitution now (init, the Codex installer, agents-scaffold).
- The `code-reviewer` marker refresh (`.reviewed-files`) replaced the file with NO backup — an old customised reviewer lost every local line. All three marker refreshes now refuse without a backup, keep a numbered one when the slot already holds another text, and print a fix only when the agent was written.
- A charter marker quoted inside a code fence counted as "already has a charter": that builder never received one.
- The SessionStart/PostCompact hook timeout was 5 s, and `session-start` runs init inside it (init ≈ 1 s at v7.2.4; 1.7 s with the sync on a synced project, 1.7–3.3 s on the first run after an update, 5.4 s in the measured worst case). Both are 30 s now (the Codex SessionStart hook 30, was 10) — a hook that outlives its timeout is cancelled, and that would have stopped init between two files.

**What the audit caught in my own work** (six passes; each NOT SAFE pass was fixed red-first): pass 1 — a marker refresh kept a stale `effort:` (F1), any project-authored file was "merged" against an unrelated base and conflicted forever (F2), a missing pin line conflicted on the pin alone (F4), CRLF agents (F5), a symlinked agent replaced by a regular file (F6), a no-op merge under concurrency (F7), fenced charter markers (F8), a block of the library defined twice (F9); pass 2 — my tie rule for the nearest text filed a pending framework change as a "local edit" and never delivered it (N1), and my fence fix appended a charter block per init to a builder with an unterminated fence (N2); pass 3 — plain `diff` is not minimal on macOS and chose a NEWER base, hiding one framework line (N3); pass 5 — an init killed between the charter record and the splice was never repaired (K1), and a leftover lock plus the hourly cache delayed recovery by up to an hour (K2); pass 4 and pass 6 SAFE. Kill matrix at the end: 232 kills, every state recovered, no half-written or empty file, nothing replaced without a backup.

**The next release cannot repeat v7.2.4's omission:** `bin/core/shipped-history --check` fails when a template's current text is not in the history, and §151 runs it — a changed template without `--write` is red.

**Stated (the audit's residue).** With no record, a copy that lost exactly the newest framework line is indistinguishable from one that never received it: the line comes back (backup kept); the same line reworded is a CONFLICT. A wrong OLDER base costs a conflict (10 of 1950 replayed copies), never a lost line. A copy rewritten by more than about half, or with an appendix over twice the template's length, is read as the project's own and no longer follows the framework (INFO). A conflict is reported on every init until somebody resolves it. An edited `workflow.md` with no record keeps the v7.1.6 report (no texts are stored for the two workflow keys — 44 KB per version), and a CRLF copy of an older `workflow.md` is refreshed to LF (backup kept). Records live in `.apd/`, which projects usually do not commit: a fresh clone has none and is resolved by hash or by the nearest earlier text. A charter placed inside an unterminated code fence renders as code and is not synced. The charter splice replaces the agent by rename, which breaks a hard link. A lock left by a killed init costs that copy up to two minutes. The first init after the update is slower: about 2–4 s once, then as before. Not covered: Linux/GNU `diff -d` behaviour beyond the CI suite, a full disk, how CC cancels a timed-out hook.

Suite 2409 → 2487 (bash 5 and /bin/bash 3.2), test-system 36/0.

## v7.2.4 — 2026-10-03

Patch: the guard gaps of an external audit (PLAZMA, 2026-10-02, Opus 5.5 on plugin 7.2.3 / CC 2.1.280–2.1.287), every claim re-measured before a line changed — two enforcement gaps and seven smaller items, one patch. §150 108 checks (red 58/91 of the pass-1 set on v7.2.3 — the rest are allowed-command controls and regression rows for the audit's own findings), 56 mutations each flipping at least one row, both bashes, independent audit `audit-724` in four passes: pass 1 NOT SAFE (R1 a STACK value the first cut narrowed below HEAD — `.swift`/`.cpp`/`.ts` allowed for the orchestrator on a KMP project; R2 test directories matched on the absolute path — a project under `…/Test/` passed the trace gate on production markers; F1–F3 false blocks; D1–D5 docs the code did not make true; C1–C4 report miscounts); pass 2 NOT SAFE (P2-R1 my F1 fix let a builder whose scope was never filled in write anywhere once a program named the scratchpad — reverted; P2-H1 my F3 fix gave a reviewer a scoped agent's symlink escapes — reverted; the memory declaration grepped over the whole file); pass 3 SAFE vs HEAD with one new false-block class (CRLF/BOM/blank-line frontmatter refused by the new memory reader — fixed); pass 4 SAFE vs HEAD.

**Guards cancelled on timeout ran the tool call anyway.** A PreToolUse hook that outlives its `timeout` is cancelled by CC and the call EXECUTES. Measured from a Bambi transcript (CC 2.1.280, one adversarial pass: guard-bash-scope, guard-secrets, guard-bash-portability and guard-spec-blind cancelled at 7–8.7 s on two Bash calls and a Read, all three calls ran) and live on CC 2.1.288 (a hook that sleeps 6 s and exits 2: `timeout: 2` → the command ran; `timeout: 20` → blocked). Across this machine's transcripts: 53 timed-out PreToolUse guards, 43 of them `guard-git` in orchestrator sessions. Every PreToolUse timeout is 30 s now (was 5). And what still slips is counted: `status` and the `reviewer`/`verifier` advances read the task window's transcripts for `"type":"hook_cancelled"` with `"timedOut":true` on an APD hook, print the per-guard count (naming the spec-blindness consequence when `guard-spec-blind` is among them) and log `INFO|guard-cancelled|…` at the advances. Reports, never blocks — the calls already ran.

**Review roles were unbounded on the shell.** The CC bash shim failed closed on an empty scope only for agents with Write/Edit in `tools:`; code-reviewer, adversarial-reviewer and supervisor fell through, so `echo > src/…`, `rm -rf src/…` and `sed -i … src/…` exited 0 for all three (measured with hook JSON) while their Write/Edit channel was closed. `permissionMode: plan` does not close it — not honoured when the main session runs in auto mode. Every registry agent with no scope is `--deny-all-writes` on the shell now: the session scratchpad stays open, `/tmp` does not; reads, `git diff`, test commands and interpreters that only read are unchanged. A program that writes is refused for an agent with no scope even into the scratchpad (redirect its output there instead) — judging it by the token rule a scoped agent gets was tried and the audit's second pass showed it passing `open('<sp>/x','w'); open('evil.py','w')` for a builder whose scope was never filled in; opening a reviewer's memory directory on the shell was tried and gave it a scoped agent's escapes (a symlink created in the scope and written through), so neither shipped. The memory declaration is read from the frontmatter only now (`_agent_declares_memory`; a body line `memory: project` used to open the Write/Edit exemption — pre-existing), tolerating CRLF, a BOM and blank lines before the opening `---`. The three review templates say where scratch output and mutation copies go (a reviewer asked for a mutation proof mutates a copy under the scratchpad, not the working tree) and that the guard is a backstop, not a sandbox. An agent with no registry file (a CC built-in such as Explore) keeps the old fall-through — stated.

**One transcript-directory rule.** CC files transcripts under the RESOLVED working directory; four readers (reconstruct-agents, the cancel report, the metrics model column, `report turns`) built the name from the path as given, so a project reached through a symlink (every macOS `mktemp` dir) had no transcripts. `_cc_transcript_dir` (`bin/lib/portable.sh`) tries the given path, then `pwd -P`.

**Smaller items.**
- The project's config before userConfig. userConfig is one value per user: `session-start` greeted PLAZMA as "FiscalFusionAI", `verify-trace` read the option only. Both read `.apd/config` first now.
- `guard-orchestrator`: ONE list of code extensions for every stack, case-insensitive. It took a leftover `nodejs` option and let the orchestrator write `.cs` in a .NET repo; reading the project's config first (the first cut) made a `kmp`/`kotlin`/`android` stack narrower than at HEAD, where the unknown value had fallen to the full list (audit R1: `.swift`, `.cpp`, `.h`, `.ts` went from blocked to allowed). The orchestrator writes code in no language, so STACK is not read there any more. The list now also covers what workflow.md always said and what the audit's second pass listed: build scripts and project files (`.kts`, `.gradle`, `.csproj`, `.props`, `.targets`, `.sln`, `.cmake`, `.mk`, Makefiles, Jenkinsfile/Rakefile/Gemfile/Podfile/Vagrantfile/justfile), stylesheets, HTML and server-side templates (twig, ejs, hbs, jinja/j2, njk, pug, liquid), schema and infra code (`.prisma`, `.proto`, `.graphql`, `.tf`), shell variants, Dockerfiles/Containerfiles; an extensionless script is not recognised (stated). Data-format files (`.json`, `.yaml`, `.toml`, `.xml`) stay allowed on purpose, and workflow.md now says so.
- `verify-trace` knows Kotlin: `*Test.kt`/`*Tests.kt`/`*Spec.kt` and the `*Test/` source sets (`commonTest/`, `androidUnitTest/`, …). Test directories are matched on the path RELATIVE to the project — on the absolute path a project under `~/Projects/Test/` (or `…/tests/`, `…/spec/`, pre-existing) counted every file as a test and the trace gate passed on markers in production code (audit R2).
- `verify-apd --no-e2e` skips Section 8, the synthetic pipeline that runs through the project's real pipeline directory and `gh-sync`, and the defensive cleanup of an earlier run's leftovers (audit D2); `/apd-audit` step 1 uses it. §6 counts a scope as declared only when the resolver reads a non-empty one (`scope: []` is not). `PIPELINE_TEST_SKIPPED` is initialised (an inherited variable decided before). §6 calls the `${CLAUDE_PLUGIN_ROOT}` hook form a declaration and accepts a YAML `scope:` key.
- `pipeline-advance status` and `show` take no lock: they moved the pipeline dir's mtime on every call and were refused while another session held the lock. §107 now probes the lock through `rollback`.
- `pipeline-doctor` §11 names the shortcut in `resolve-project.sh`'s order (a CC session on a hybrid project was told `.codex/bin/apd`).
- The per-agent hook premise, re-measured: on CC 2.1.259–2.1.287 the frontmatter `hooks:` block is no longer skipped — CC attempts it and it fails to launch ("references ${CLAUDE_PLUGIN_ROOT} but the hook is not associated with a plugin"). It enforces nothing either way; agent-scope.sh, the audit skill, the adversarial template and SPEC §7.4 say so.

**Stated (audit residue):** `memory:` after a `...` terminator or after a text line before the first `---`, and a form feed or NBSP around it, no longer open the memory exemption (HEAD's whole-file grep accepted them); a nested `"attachment":{…}` carrying an APD command earlier on a transcript line than the real one is counted (report only, not a CC shape); `.codex/skills/**` code is not allowlisted the way `.claude/**` is. A review role cannot run a program that writes, even into the scratchpad, and cannot write its memory directory through the shell (Write/Edit can); the bash guard sees the writes it can parse — tools that write by themselves (`awk` print-to-file, `tar -C`, `git apply`, build tools), a stdin-fed shell and a script written to the scratchpad then run are not seen, for a review role exactly as for a scoped builder; `mktemp` outside the scratchpad followed by a write to its variable is refused for a review role as it is for a builder; a guard can still be cancelled after 30 s — the count is the detection, a self-timing launcher that refuses before CC's timeout is the open follow-up; the live negative control (a guard sleeping past its timeout leaves a trace the advance reports) was run by hand on CC 2.1.288, the suite proves the report on fixture transcripts.

Suite 2300 → 2409 (bash 5 and /bin/bash 3.2), test-system 36/0. verify-apd was not executed against an installed-project fixture for this release (§150 runs `verify-apd --no-e2e` on a fixture; the full Section 8 path is unchanged).

## v7.2.3 — 2026-10-02

Patch: eight false blocks from the second live run (efiskalizacija, 2026-10-02 — one 2-hour pipeline on v7.2.1/v7.2.2, ADV 8:4:4, supervision 0:0:0, 9 blocks of which 8 were the guards' fault). Every block was recovered as the EXACT tool_use text from the session transcript (the guard-audit log collapses newlines, and a collapsed line replays differently) and reproduced on v7.2.2 before a fix. Four guards, §149 251 checks (red 21/65 on v7.2.2, then every shape of the audit's five passes as a row), 79 mutations all flipping, both bashes, Linux container, independent audit of the diff: five passes, 956 → 817 shapes per pass × HEAD/NEW × bash 5 and /bin/bash 3.2, 0 bash differences: pass 1 NOT SAFE (G1 a raw-text marker regex satisfied by a comment or string, G2/G3 restore clusters and raw occurrences, S1–S4 the crude statement tracker and stripped interpreter bodies, B1 creator calls without a mkdir word, B2 data mode inherited by a nested command-position substitution, B3 the depth cap losing the fence); pass 2 NOT SAFE (the @APD_MARK re-slice collapsed every signed statement under bash 3.2 — fail-open on a stock Mac, caught by the suite's 3.2 leg; the text cleaner eating interpolated paths and file://; unstepped wrappers, `find $(echo .)`, `cat <<EOF | sh`, `.//`); pass 3 (git + shim SAFE; substitution/dot command words, runners, interpreter shell-outs, `..`/`/`, creator calls outside any list); pass 4 (indirection escapes of a whole-argument rule → the rule dropped, relative tokens judged as at HEAD; N lines for data substitutions; `../<name>` a sibling; narrower shell-out test); pass 5: two fixes (`//etc/x` is `/etc/x`; `./...` is a Go name) then SHIP with the residue stated — the stated list is the auditor's own text

**guard-scope (CC shim).** A review role with `memory: project` — CC hands it Write for its memory — could not write a probe to the session scratchpad: the shared scratchpad rule lived in the core, behind the shim's fail-closed rules (the same reachability class as the v7.2.2 memory fix). The scratchpad is decided in the shim now. And the v7.2.2 memory exemption sat below the readonly rule: APD's own Codex review templates ship `readonly: true` and v6-era CC reviewers carry it (efiskalizacija's did — with 7.2.2 its memory would have stayed dead). Memory is not code; the case sits above readonly.

**guard-git.** `git restore --staged <path>` only unstages — allowed; `restore <path>`, `--worktree`, `-W`, `-SW` stay destructive (parser and raw path). The orchestrator's natural `git add a b && git status --short && APD_ORCHESTRATOR_COMMIT=1 git commit -F - <<'EOF'` was refused as unmarked because the marker was tested on the whole command only; a git statement carrying the marker as its own assignment prefix now counts — carried by the tokenizer (`@APD_MARK` on the emitted statement), after the audit showed a raw-text regex was satisfied by a comment, a string or the commit message itself — every statement still judged on its own. Short options are read as clusters (`-Wq` restores the worktree) and the raw path judges every `restore` occurrence.

**guard-spec-blind.** Three refusals of the adversarial reviewer's probes: `… | grep -c .` and the PHP `.` concat operator inside `cat > probe.php <<'EOF'` bodies read as "the project root". The ancestor rule now runs over the statements the shared tokenizer emits (new `guard-bash-scope --emit-words`: wrappers, assignments and keywords stepped, nested shells and substitutions as their own statements, heredoc bodies as data, `xargs` kept) — a bare `.` is the root only as a recursive reader's argument (`find`, `fd`, `ls`, `tree`, `du`, `rg`, `cp`, `rsync`, `tar`…; `grep`-likes with a recursive flag anywhere), so `env find .`, `sudo find .`, `FOO=1 find .`, `echo x;find .`, a `find .` on the next line and `wc -l $(find . …)` stay refused while `grep -c .`, `echo .` and the PHP concat dot are not. Named blinded paths are still matched on the raw text, heredoc bodies included — an interpreter runs its body (the audit's S2). An unreadable command falls back to the old rule (any bare `.` denies).

**guard-bash-scope.** Four refusals of in-scope builder/reviewer programs: regex delimiters (`"/^ \[…/"` → `/`, `\n\];\n/s` → `n/s`), the PHP `//` comment and `</td>` were judged as paths. The program text is cleaned of what yields path-shaped non-paths before the token scan — HTML tags, URLs (not `file://`, whose host is dropped and path kept), quoted regex literals recognised by a backslash escape, a leading `^` or a trailing `$`; a lone slash run and `/dev/null` are not judged; an ABSOLUTE name whose first component does not exist is not judged (creating one needs root) unless the program creates directories, the token follows an unknown variable or carries `..`; a RELATIVE name is always judged, as at HEAD — the audit's four passes showed a creator-call list misses spellings (`copy_tree`, fs-extra, Symfony) and a whole-argument rule is escaped by any indirection while re-introducing the MIME/date/template-name false blocks, so those stay stated (= HEAD); a `..` that survives canonicalisation is refused outright (it compared as a PREFIX of the scope while landing elsewhere — pre-existing). And the orchestrator's 5c recipe (`diff -u "$P/rules/workflow.md" … > <scratchpad>; echo "shipped: $(wc -l < "$P/rules/workflow.md")"`) was refused as an opaque shell body because the command named the plugin cache: audit R1 was written for `eval "$(…)"`, where the output RUNS; a quoted substitution in argument position is data, and its inner command is now parsed as a nested shell instead (`eval`, `sh -c` and command-position substitutions keep the refusal — also a command-position substitution INSIDE the data text, `"$($(cat <fence>))"`; backtick records parse with data mode off; beyond the depth cap a text naming a fence is refused).

**Stated residue (from the audit's pass 5):** spec-blind does not see a reader command assembled at run time inside a program beyond the assign-then-run shape, library tree walks (`os.walk('.')`, `File::Find`), the root spelled without a dot (`$PWD`, `$(pwd)`, `~+`, `$HOME`), a script written then run, git `!` aliases, `xargs -a`, a perl pipe-open, `vim .` — a NAMED pipeline/memory path is refused in all of them; fail-closed by design: any tool handed `.` (`npx eslint .`, `poetry run pytest .`, `go test .`, `php vendor/bin/phpunit .`), `ls ..`, `. ./env.sh`, a program naming both a reader word and a bare dot. bash guard: relative tokens judged as at HEAD, so quoted path-shaped arguments (`view('users/index')`, `res.set('Content-Type','application/json')`, `date('Y/m/d')`) still block next to a write as they did; `..` through a not-yet-existing in-scope dir refused; `/etc/`-style regexes with a root-existing segment, `~…~` delimiters, uppercase or unlisted URL schemes, a `)` inside a path, non-existent top-level absolute dirs (root-only) — stated. guard-git: the marker travels as `@APD_MARK` on the tokenized statement, the raw path honours the whole-command prefix only, the marker is not caller-bound (never was), `git <unknown-sub>` allowed as at HEAD. shim: own memory needs `memory: project|user|local` (quoted or commented accepted); the core still lets a scoped agent write any agent-memory directory (pre-existing).

**Stated:** a positional inside a write target (`> $SP/mut-$1.txt`) stays refused; a root container could `makedirs('/x')` without naming it; `ls .` / `tree .` / `du .` remain root reads for the adversarial reviewer; write-call detection still keys on literal `open('…'` forms (`open(os.path.normpath(…))` is not seen — pre-existing).

Suite 2048 → 2300 (bash 5 and 3.2), Linux container 2295, test-system 36/0, verify-apd FAIL set identical HEAD vs new.

## v7.2.2 — 2026-10-02

Patch: three plugin-side defects found by the first post-update live audit on a real project (Bambi, 2026-10-02, with the v7.2.1 audit skill) — each reproduced by execution before the fix, each with a red-first section (§148, 49 checks, red 22/40 on v7.2.1 plus the audit's delta rows), 19 mutations all flipping, both bashes, Linux container, and an independent decontextualised audit of the two guard changes.

**code-reviewer could not write its own memory since v7.0.0** (`memory: project`; 7 blocks on Bambi, last successful write 2026-07-26 — the day guard-scope went session-level). The CC shim's fail-closed "no declared scope" rule runs BEFORE the core, and the v7.0.5 agent-memory exemption lives in the core; review roles have no scope by design (bounded by omitting Write/Edit, not by `readonly: true`), so every reviewer memory write died in the shim while builders, which have a scope, reached the exemption. The shim now allows the agent's OWN `.claude/agent-memory/<agent_type>/` before its no-scope rule (after the readonly rule: a declared `readonly: true` still writes nothing) — narrower than the core (another agent's directory is refused), on the canonical path, with a surviving `..` refused (the directory does not exist on the first write, so canonicalisation cannot resolve it).

**`git stash` from a pipeline agent** passed (`stash`, `push`, `pop`, `apply`; only `drop` was destructive), and `git stash clear` passed for everyone. `drop|clear` are destructive for all callers now; an agent (payload `agent_type`) may only `list`/`show` — reason `stash-from-agent` — because stashing moves uncommitted work, its own and every other agent's, out of the tree; the orchestrator keeps push/pop (it owns the tree). `--help`/`-h` are reads. The same rule in the raw-scan fallback (git inside `"$(…)"`), with a non-word boundary and the read forms removed from the text before the match — the first cut's whitespace boundary let `echo "$(git stash)"` through and blocked `echo "$(git stash list)"`, and the audit found a per-command negative grep that let one `git stash show` veto every write in the same command (F1).

**`/apd-tdd` was mandatory and unreachable.** workflow.md requires it for every builder dispatch; no builder carries the `Skill` tool and no template preloaded it: 11 dispatches, 0 skill loads. Measured on CC 2.1.287 with three haiku probes: `skills: [apd-tdd]` preloads the plugin skill into the subagent (`claude-apd:apd-tdd` works too; the control saw nothing). The master builder template and the three .NET stack templates now carry `skills: - apd-tdd`; workflow.md, setup 5c (compares `skills`; existing builders get the line on reconcile) and the audit skill say so. No `Skill` tool is handed out — the preload is the mechanism.

**Audit (`audit-722`, fresh agent, both bashes, HEAD vs NEW on fixtures):** pass 1 SAFE vs HEAD on 428 shapes × HEAD/NEW × bash 5/3.2 (1712 runs, 0 bash differences) with three deltas closed red-first — F1 a per-command negative grep in the raw path let one `git stash show` veto every write in the same command, F5 a declared `readonly: true` agent could write its memory (exemption moved below the readonly rule), F7 `git stash --help`/`-h` refused; pass 2 SAFE on the fixed tree (900 runs; 38 hunt rows behind the read-strip all refused; sweep A: exactly the intended 9 deltas). Pre-existing, identical at HEAD, backlog: `GIT stash` on a case-insensitive FS (the raw normaliser and the stash grep are case-sensitive while the neighbouring greps use -i), `$(which git) <verb>` after a `git` statement, long global options and quoted `-C "a b"` values inside `$(…)` in the raw path, git aliases (invisible to a text guard), and the CC `if: Bash(git *)` gate semantics (prefix per the docs — not measured live)

Suite 1999 → 2048 (bash 5 and 3.2), Linux container 2043, test-system 36/0, verify-apd FAIL set identical HEAD vs new.

## v7.2.1 — 2026-10-02

Patch: the two audit skills (CC + Codex) and `/apd-setup` step 5c made true for the v7.0–v7.2 framework, read line by line against `apd-init`, `pipeline-doctor`, `pipeline-audit-drift`, `hooks.json`, `install-codex-config` and the templates before the first post-update audit on a real project. Docs + test rows; no gate, guard or hook changes.

**What the CC audit skill described was correct; what it missed was everything since v7.0:**
- **`maxTurns`** — not a word. Setup 5c says "report it, do NOT strip it" (v7.1.11); an auditor with the pre-v7.1.11 memory ("inert field") strips a working cap. Now the same rule, plus the v7.2 fact: the ledger records a same-id re-start as `resume`, so a capped-and-resumed agent is ONE dispatch.
- **`apd doctor` was never run** — the v7.2 "Model environment" section is where `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` shows up; the audit read the pins and could report "models aligned" while every subagent ran one forced model. §6 runs doctor and names the var.
- **Builder charter** (`<!-- apd:builder-charter -->`, v7.0) not in the body check — a builder without it has had no session since the update; init adds it, the audit says so instead of pasting.
- **`### Model discipline` / `### Agents`** sections of CLAUDE.md missing from §3 — the full-id rule was checked in workflow.md only; an older CLAUDE.md with the bare alias `opus` passed, and the drift script does not read that table.
- `guard-spec-blind` listed under "Hook check" as something the agent "must carry" — it is a text marker; the template says it is deliberately NOT wired per-agent (the guard runs session-level). An auditor looking for a hook would flag its absence.
- "Has step 9 (finish)" — section 9 of workflow.md is Mandatory skills; FINISH is step 9 of the flow. Colors for the adversarial (`red`) and supervisor (`purple`); `pipeline-skip-log.md` (the fourth memory file); the output format still said "1 reviewer" three review roles later.

**Codex audit skill:** the hooks section did not know the `SubagentStart`/`SubagentStop` → `track-subagent` pair the installer wires (block 5c; `codex-doctor` checks it). Worse: the §136 C2 join — "every hook the installer wires is named in the Codex audit" — was green because its regex read the `guard-*`/`session-start` variable lines, and `track-subagent` is wired only in the launcher form. The join now reads the launcher form (`$HOOK_LAUNCHER_Q <name>`); on the old skill it goes red.

**Setup 5c:** the sentence "every resume counts as a dispatch until the ledger learns to read a same-id re-start as a resume" was v7.1.11 text that v7.2.0 made false — replaced with the fact.

**Proof:** §147, 12 checks — each joins the sentence to the thing it describes (the env var read from the doctor's warn line, the charter marker from init, the memory list from `templates/memory`, the colors from the three templates, the Codex hook list from the installer); red 11/12 on v7.2.0, green after. 12 mutations, every one flips ≥ 1 row (incl. the C2 regex: old join green / new join red on the pre-edit Codex skill). Suite 1987 → 1999 (bash 5 and 3.2), Linux container 1994, test-system 36/0. No external audit (docs).

## v7.2.0 — 2026-10-01

**Six items of the post-v7.1 list in one release.** The user's call after v7.1.11: the remaining list is one release, not six patches. Each item still carries its own red-first section, its mutations, and — for the two that touch a guard or a gate — an independent decontextualised audit.

- **A same-id re-start is a resume, not a dispatch (item 3b, §143, 15 checks, 3 mutations).** The maxTurns re-measure (v7.1.11) showed that a SendMessage continuation fires `SubagentStart` AGAIN with the same agent id (8 starts, 1 stop for a 3-turn cap resumed 7 times), and a StartLife builder had already been resumed 11 hours after it finished. Every ledger consumer read those as dispatches: the dispatch budget counted them (one capped builder = N of 12, fail-closed), `agents-parse` reported them as unpaired starts (a false dropped-stop), `pipeline-report-turns` paired the stop with the last start only, and the parallel-same-agent gate could refuse a resume inside its 30 s window as a second copy. Bambi's 154 same-second duplicate `SubagentStart` pairs are the same shape. `track-agent` now records a start for an id that already has one as `resume` and skips the order and parallel gates for it — the agent running is the one they judged when it started; every counter keys on `start` and ignores `resume`. **The audit (`audit-resume`) said NOT SAFE on the first cut — one regression with teeth:** `start, stop, resume` (an agent that finished, was messaged again and is running) PASSED the builder and reviewer gates, because the validator paired the last start with the last stop; HEAD had blocked that shape by accident (its second `start` made the pair read 0 s). Fixed: a `stop` is evidence only while it is the id's LAST event (`_last_events`), both gates name a re-started agent ("Re-started and still running … a running agent is not evidence"), the supervision finality check counts a resume as activity and a re-started supervisor as not final; the parallel gate reads the last event too (a resumed agent is running); the resume test is an exact id compare (a BRE had read `R10.` as `R101`); both reports read a resume as a re-opened segment (one dispatch, walls summed); `guard-send-message` no longer claims SendMessage fires no hooks — it still blocks in a pipeline, which is what makes the resume path hard to reach there (the tension is stated in the code). §143 +9 rows, 5 more mutations. **Confirmation pass: every gate SAFE vs HEAD — and one regression my F2 fix had introduced in `pipeline-report`** (a resume before the stop lost the first segment, 9m read 4m; the row I had written for it was a grep on the source and locked the bug in): a resume now opens a new anchor only when the id's latest segment is closed, the row executes both durations through the real report; a 0 s paired dispatch stays 0 s in `report turns`; a fresh builder start after the supervisor's stop counts as activity for finality (pre-existing on HEAD); the re-started BLOCK text says what to do when no stop is coming. §143 +2, 3 more mutations; pass 3: pass 3 SAFE TO SHIP vs HEAD — every pass-2 finding closed by execution, every finality row equal or stricter than HEAD, bash 3.2 = bash 5. One reading change on a ledger WITHOUT resumes, stated: two stops for one id (a real StartLife shape) read 18m/14m on HEAD because the second stop paired with the start again; now start → last stop = 9m — the double count is gone.
- **The adversarial reviewer launches without CLAUDE.md (item 4, §144, 7 checks, 3 mutations).** CC 2.1.271 added `omitClaudeMd` to agent frontmatter. The reviewer's value is positional — it judges the diff without the intent — and the project's own instruction files are intent too. `omitClaudeMd: true` on the adversarial template only (the reviewer needs the conventions, the supervisor holds the spec); `apd-init` refreshes an existing adversarial agent that lacks the field through the v7.0 marker mechanism and — rule 0 — keeps `adversarial-reviewer.md.bak.pre-v<version>` of the file it replaces (the spec-blind refresh never did). Older CC ignores the field, which is today's behaviour.
- **A session model switch is recorded (item 5, §145, 8 checks, 3 mutations).** CC ≥ 2.1.247 fires `PostModelSwitch` after the session's model changed. The orchestrator's model is the one attribution column no profile sets, and a mid-task switch left no trace. New `hooks/hooks.json` entry → `bin/adapter/cc/track-model-switch` → `bin/core/track-model-switch`: one `INFO|orchestrator|model-switch|from=… to=…` line in guard-audit.log per switch. Post rather than Pre: a Pre event can be cancelled by another hook or the user, and a logged switch that did not happen would mislead the attribution. Ids are validated as plain tokens; an empty payload writes nothing; observational, never blocks; CC-only.
- **The doctor warns on `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` (item 6, §146, 5 checks, 1 mutation).** CC 2.1.257: with it set, every subagent runs `CLAUDE_CODE_SUBAGENT_MODEL` (or the session's main model) and the agent definition's `model:` is ignored — the declared profile and every template pin silently stop applying, and nothing in APD read the env. A new "Model environment" doctor section names the effective model; `CLAUDE_CODE_SUBAGENT_MODEL` alone is reported as harmless (it only defaults agents without a model line, which APD agents never are).
- **The two tokenizer limits the v7.1.7 audit stated (§140 +17, 3 mutations).** P1: bash tries `$((…))` as arithmetic and falls back to a substitution of a subshell — `echo "$((echo x > /etc/a) )"` writes, and the guard read every `$((` as arithmetic (fail-open, quoted and bare, incl. the orchestrator's pipeline fence). Now the matching close decides: an adjacent `))` is arithmetic, anything else opens `$( (` — emitted as two explicit groups, because a bare `((` with no word pending reads as an arithmetic COMMAND (the first cut lost the write that way). P2: a heredoc tag is a bash WORD — `<<'E'"O"F`, `<<E"OF"`, `<<E'OF'` all name `EOF`; the tokenizer read a shorter or longer tag, the body never closed, and every command after it was data (fail-open past the body, for guard-git too). Real-bash ground truth on 20 shapes, both bashes. **The audit (`audit-p12`, a 219-shape sweep × HEAD/NEW × both bashes, each with real-bash ground truth) said SAFE vs HEAD — 0 regressions, 56 shapes move from allowed-and-bash-wrote to blocked — and named five PRE-EXISTING fail-open classes, three in the area just closed. All five are closed in this release:** I1 a `$((` whose close sits on a later line was read as arithmetic (my own "previous behaviour" choice) → `OPENARITH`, unreadable, fails closed like a tag spanning lines (stated cost: in-scope multi-line arithmetic is refused); I2 a tag with an ANSI-C `$'…'` or locale `$"…"` segment was misread so the body never closed → decoded as bash decodes it (an undecoded escape → OPENTAG); I3 a command substitution INSIDE arithmetic (`$(( $(cmd) ))`, `(( $(cmd) ))`, a subscript) ran before the expression and was invisible → captured and re-parsed as a nested shell; I4 an UNQUOTED heredoc body is expanded by bash — its `$(…)` and backticks run — and the guard filed the body as data → the body stays data, every substitution in it goes out as a nested shell; I5 macOS awk dies on a lone multibyte byte in an unquoted tag under a UTF-8 locale (the field default) and nothing noticed — the rest of the command was allowed → the tokenizer runs under `LC_ALL=C` and ends with an `END` record the consumer requires; a tokenizer that stopped mid-command now fails closed (that canary alone flips 21 rows when removed; without `LC_ALL=C`, 26). Five of those classes reached the orchestrator's pipeline fence. §140 +29 more rows, 6 more mutations. **Confirmation pass (pass 2): SAFE TO SHIP vs HEAD on 311 rows, 0 fail-open left, 33 verdicts changed and every one intended — plus one new false-block class and one perf hole, both closed: in an unquoted heredoc body `\$(…)` and `` \` `` are LITERAL (the idiom for writing a shell script or Makefile through a heredoc; the first body scan read them as substitutions), `$$(` is the pid; and a line of unclosed `$((` was quadratic (830 on 10 KB → 8.6 s, past the 5 s hook timeout, and a timed-out hook does not block) — replaced by one paren map per line, exact and linear. §140 +6 more rows, 4 more mutations. **Pass 3: SAFE on 365 rows, 0 regressions — and the I4 mechanism had stopped one step short:** a `$(…)` or backtick spanning LINES inside an unquoted body was scanned on its opening line only (the write on line 2 or 3 was data; the orchestrator fence reachable) → the open substitution is tokenizer state across body lines, emitted as one nested shell at its close (or as collected at the terminator); a body backtick's inner text is what the nested parse sees. §140 +8 more rows, 1 more mutation (dropping the carry flips 5). **Pass 4: SAFE on 413 rows; the body capture still closed on a `)` bash ignores** — in a comment or an ANSI-C word — so the write after it was data (orchestrator fence reachable) → the capture is comment- and ANSI-C-aware; a bare `case` pattern `a)` inside a body substitution stays a stated limit (bash 3.2 refuses that shape; the quoted and top-level forms run through the real tokenizer). §140 +6 more rows, 1 more mutation. Stated, fail-closed, exotic: `prep_parens` starts every line unquoted, so a `$'\''` or a multi-line double-quoted word on the same line as a `$((` reads OPENARITH. Pass 5: pass 5 SAFE TO SHIP vs HEAD — 439 shapes × HEAD/NEW × bash 5 and /bin/bash 3.2, each against real bash under both; 0 regressions, 0 bash differences, no fail-open left except the stated bare `case a)` pattern inside a body substitution (bash 5 only; 3.2 refuses it); the comment rule probed on 26 shapes with 0 fail-opens and 0 false blocks.
- **Suite 1875 → 1987** (§140 +66, §143 26, §144 7, §145 8, §146 5); every mechanism mutation-proven (33 mutations, every one flips); green under bash 5, `/bin/bash` 3.2 and `ubuntu:24.04`. Harness lessons: a `"$(f "{\"json\"}")"` nest inside an eval'd test reads as several words under bash 3.2 (payloads moved to variables); the P1 first cut dropped the `$` and let `(` open the group — a bare `((` with no word pending is the arithmetic-COMMAND rule; the matrix's ground-truth runner used `timeout`, which macOS lacks.

## v7.1.11 — 2026-10-01

**`maxTurns` is enforced again — re-measured, and every place the framework said "no-op" now says what CC does.** The post-v7.1 list, item 3. On 2026-07-09 a controlled test on Claude Code 2.1.204 found agent-frontmatter `maxTurns` ignored (a `maxTurns: 3` subagent ran 34 turns), v6.31 removed the field from every template and the docs, the report legend, SPEC, `agents-parse.sh`, `apd-init` and the setup skill all said "no-op" since. Re-measured 2026-10-01 on 2.1.286 with the same shape (throwaway project, a haiku subagent with `maxTurns: 3`, 20 files to read one per turn): the subagent stopped after **exactly 3 turns**, Claude Code returned its output marked partial ("stopped at its 3-turn limit"), the orchestrator resumed it via `SendMessage` seven times (3+3+3+3+3+3+3+1 = 22 turns, one transcript), and a second run with logging hooks showed **8 `SubagentStart` events with the same agent id and 1 `SubagentStop`** at the end. The CC changelog dates the partial marking to 2.1.246; the enforcement began somewhere between 2.1.204 and 2.1.246.

- **What changes in the framework (docs and one skill instruction, no gate or guard):** `rules/workflow.md` §8's turn-budget subsection now states the measured semantics (partial output, resume, a start per resume, one stop) and keeps the rule that APD ships no `maxTurns` — the per-task dispatch budget is the sizing knob; the report's header and legend, the dispatcher comment, `agents-parse.sh`'s header, `apd-init`'s comment and both SPEC rows say the same. **`/apd-setup` step 5c no longer strips `maxTurns` as a dead field**: it is a working knob a project may have set on purpose — reported, kept unless the user says otherwise; other fields the template has no line for are still dead.
- **What does NOT change yet (next patch, stated in every surface):** the ledger counts each `start` line. A resume writes another `start` with the same id, so one capped-and-resumed dispatch reads as several dispatches to the budget and as extra unpaired starts to the dropped-stop signal (a real instance already exists: a StartLife builder resumed 11 hours later). Reading a same-id re-start as a resume touches `track-agent`, the dispatch budget and the parsers — a gate and a guard — and gets its own patch with an audit. No `maxTurns` returns to the templates: what a partial result should mean for the pipeline is a design decision, not a repin.
- **§142, 12 checks, red 11/12 against v7.1.10; 8 mutations, every one flips** (the twelfth row — the reconcile block still names `maxTurns` — is the §123 join kept meaningful). The measurement itself is not in the suite (it costs a live dispatch); the two runs' JSON results, transcripts and hook log are in the session scratchpad and summarised in `docs/SPEC.md`. No independent audit — docs and one skill sentence.

## v7.1.10 — 2026-10-01

**`apd report turns` read builders at 1–3 tok/s, and the v7.1.8 note blamed tool time. It was the numerator.** Measured on every Bambi and StartLife subagent transcript on this machine (2026-09-30): from CC ≥ 2.1.24x a response's transcript entries carry the API's final usage only when the response's last content block is written AFTER that usage arrives — every other entry holds the opening snapshot of 2–8 output tokens. Final usage sits on 10 % of responses at 2.1.278, 13 % at 2.1.284, 66 % at 2.1.280, 90 %+ before 2.1.24x. v7.1.8 took the largest usage per message id, which for most tool_use responses is the snapshot; a builder's 55 turns then summed to 3 600 tokens over 12 minutes = 5 tok/s, and the report called it a possible stall. Generation was 85–99 % of the wall on those runs, so the "tool time" story could not have explained it — a guessed diagnosis, written down as an observation.

- **tok/s = output tokens per second of GENERATION, on the turns whose entry carries the final usage** (`stop_reason` set, or `output_tokens_details` / `iterations` in the usage). A turn's generation time runs from the last `user` entry before it (the prompt or the tool_result that triggered it) — or the previous response's last block, whichever is later — to its last block; tool execution sits between a response's last block and the next `user` entry and is excluded. `attachment` entries are not anchors: at 2.1.284 a `deferred_tools_record` attachment is stamped at the same instant as the next thinking block (32 % of responses), which read 2 000 thinking tokens as 1.3 s and one dispatch as 252 tok/s until the anchor moved to the `user` entry. A transcript with no `version` field (unknown writer, e.g. the suite's fixtures) counts every turn as final.
- **Two new columns, one new rule.** `gen%` = the share of the wall the model was generating (the rest is tool execution and queueing); `usg%` = the share of turns the rate rests on. A rate below 10 is a stall verdict only across 3+ final-usage turns; on fewer it is shown in yellow as a sample; `n/a` when no final-usage turn has a measurable time. Real projects, last 30 days, old → new (usg%): Bambi backend-api 2 → 43 (15 %), general-purpose 1 → 10 (4 %, one turn — a sample, no verdict), code-reviewer 49 → 79, mobile 61 → 83 (gen% 74 — the rest is builds), supervisor 30 → 79; StartLife frontend-builder 2 → 57 (8 %), test-guardian 1 → 31, docs-writer 2 → 36, code-reviewer 5 → 63, adversarial-reviewer 33 → 89. No stall verdict survives on either project; the low-coverage rows (usg% 4–16) say how thin the sample is.
- **§96 +9 checks, red 9/25 against v7.1.9 (+ the existing `1|2|50` row, whose tok/s column moved from 6 to 7); 8 mutations, 7 flip (wall-clock denominator, finality ignored, any-entry anchor, legacy fallback removed, gen% on final turns only, sample rule removed, sample threshold moved) — the eighth, reading a response's tokens from its last entry instead of the largest, flips nothing because a final entry carries the total by construction; the `max` stays as defence and is stated, not claimed.** Fixtures: a tool-heavy dispatch (final 1 500 tokens over 20 s of generation inside a 230 s wall, with a snapshot-only response and an attachment stamped with the next block) reads 75 / usg 67 / gen 11 where the wall reading was 6 and a false stall; a versioned transcript with no final turn reads `n/a`; one final turn at 5 tok/s is a sample; three are a stall. Legacy fixtures (no `version`) read exactly as before. No independent audit — a read-only report; the proof is the red rows, the mutations and the old-vs-new run on real transcripts.

## v7.1.9 — 2026-09-30

**Every shipped model pin moves to the 5.5 generation, and the next repin is mechanical.** Anthropic's current lineup is Opus 5.5 and Sonnet 5.5 — `claude-opus-5-5` at $4/$20 per MTok (cheaper than Opus 5's $5/$25) and `claude-sonnet-5-5` at $2/$10 (the same as Sonnet 5); Opus 5 and Sonnet 5 are listed as legacy, still served, retirement of the 5.5 ids not sooner than September 2027. v7.0 pinned every shipped model to a full id so the framework says what it buys — which turns a generation change into a repin across 25 sites: `model-profiles.conf` (9 rows), seven agent templates (incl. the three .NET stack agents), the `rules/workflow.md` tables (§2 and §8), README, `CLAUDE.md.reference`, four `apd-setup`/`apd-audit` skill files, `apd-init`'s repair, the Codex doctor's warning and SPEC. v7.0 did that by hand and left two behind: SPEC still described the supervisor template as `claude-fable-5`, and `apd-init` carried a private copy of the reviewer/adversarial pins, so a file that matched init's copy read `ok` even when the template had moved on.

- **Data, not code.** The nine conf rows and the seven template `model:` lines are the change; efforts are untouched. The vendor states Sonnet 5.5's effort levels are recalibrated and Opus 5.5 defaults to `medium` on the API — APD sets effort explicitly on every row, so the default never applies, and the dial values stay UNMEASURED on 5.5 until `apd report turns` says otherwise (stated in the conf).
- **The templates are the one authority.** `apd-init` now reads its repair pins from `reviewer-template.md` and `adversarial-reviewer-template.md` (an unreadable template = no pin = no repair, with a warning); a declared profile with no `reviewer` row now WARNS when the file sits on a pin that is not the template's (it said `ok` at HEAD whenever the file matched init's literal).
- **§141, 50 checks, red 20/50 against v7.1.8; 16 mutations, every one flips.** No legacy id on any instruction surface (conf rows, templates, workflow.md, README, CLAUDE.md.reference, the setup/audit skills, codex-doctor — history in CHANGELOG/status/comments is not scanned; the legacy list lives in §141 and is extended at the next repin); every role table row, every `**Model:**` line, the §8 dispatch hints, the setup reference tables, the audit skill's list and SPEC's template rows joined against the four template pins; the eco default row equals the builder template (the floor), adversarial and supervisor effort `max` everywhere; live: init repairs a bare alias to a plugin COPY's changed template pin and names it. Three §139 rows and one §83 row had the shipped generation hard-coded and went red on the repin — rewritten to read the conf/template or a generation-agnostic pattern.
- **Consequence for existing projects.** `rules/workflow.md` changed → the v7.1.6 record merge applies it at the next session start on every project with a record (clean merge, backup `workflow.md.bak.pre-v7.1.9`); a project without a record warns → `/apd-setup` step 5c. Agents are NOT moved by init when a profile is declared (the v6.16.1 contract): `apd profile <declared>` moves the owned roles, step 5c reconciles the rest — until then the project keeps buying Opus 5 / Sonnet 5 under the same profile name. No independent audit: data + docs + one repair-path read of a template, all covered by the red rows and the mutations.

## v7.1.8 — 2026-09-30

**`apd report turns` counted content blocks as turns.** A Claude Code transcript writes one entry per CONTENT BLOCK of a model response — the thinking block, the text block, each tool call — and every entry repeats the response's `message.id` and carries a `usage` (some blocks a partial `output_tokens`, the last the total). Measured on this machine's subagent transcripts (CC 2.1.269–2.1.284): 116 entries for 62 responses, 201 for 88, usage on every entry. The report counted entries, so "turns" ran about 2× high and the token sum about 5–10 % high; tok/s, the stall discriminator, inherited both. First noticed while building v7.1.0 (2026-09-29) and left for its own patch.

- **A turn is a message id.** Turns = distinct `message.id` per transcript; a response's tokens = the largest `output_tokens` its blocks report; an entry without an id (older or synthetic transcripts) is a turn of its own — the pre-existing §96 fixture (no ids) still reads 3 turns. The legend says so ("one per message id"). Real projects, last 30 days, old → new: Bambi code-reviewer 71 → 29, mobile 98 → 56, backend-api 103 → 55, adversarial-reviewer 64 → 21, supervisor 68 → 28; StartLife frontend-builder 138 → 75, code-reviewer 65 → 27, docs-writer 93 → 42, test-guardian 111 → 61 (turns, median per dispatch); tok/s moved by at most 1 everywhere, so the stall verdicts stand.
- **§96 +2 checks, red 2/16 against v7.1.7:** a one-dispatch fixture with 2 responses × 3 blocks (partial then total usage) reads 1 dispatch / 2 turns / 50 tok/s (the entry count read 6 / 135). Mutation: counting entries again flips it. No independent audit this time — a read-only report, no gate or guard touched; the proof is the red row, the mutation and the old-vs-new run on real transcripts.

## v7.1.7 — 2026-09-30

**Three quoting forms the bash guard read wrong — the v7.1.5 audit found them, v7.1.5 and v7.1.6 shipped with them stated, this patch closes them.** All three were fail-open for a scoped agent since v7.1.0 (identical at every release since), and two of them reached the orchestrator's pipeline fence: (a) **ANSI-C quoting** — the tokenizer read `$'a\'b'` as `$` + a single-quoted word, so `\'` closed the quote and a `> /etc/x` after it vanished into the re-opened one; (b) **a substitution inside double quotes** — `"$(echo a > /etc/x)"` and a backtick were swallowed into the word, while bash runs the inner command; (c) **a quoted heredoc tag that does not close on its line** — bash keeps reading the command, so `<<'EO⏎F' > /etc/x` writes the file on line 2; the tokenizer had cut the tag at the line end and lost the redirect.

- **`$'…'` is its own quote mode, and its escapes are DECODED:** `\'` `\\` `\"`, `\n` `\t` `\r` `\a` `\b` `\e` `\f` `\v`, `\xHH` and octal — so `rm $'\x2fetc/x'` is judged as `rm /etc/x` and the orchestrator's `rm -rf $'.apd\x2fpipeline'` reaches the fence; an escape the guard does not decode (`\u…`) keeps its backslash, and a target or a COMMAND WORD still carrying one is refused (`$'\u0074ee' file` is opaque). A double dollar is the shell pid, not the start of ANSI-C quoting — only an odd run of dollars before the quote opens it. guard-git gains from it: `git commit -m $'a b' --no-verify` now emits `-m`, `a b`, `--no-verify` as words, and `$'\x67it' push --force` is a git statement.
- **A quoted substitution is a nested shell:** from `$(` (or a backtick) to the END of the quoted segment the text goes out as its own record — the whole tail, not the paren-balanced slice, because a `)` hidden in a comment, a `case` pattern or a heredoc inside it would otherwise cut the capture short (inner quotes and escapes are honoured only to find where the segment ends; lines are crossed) — and the guard re-parses it exactly like `bash -c`: an inner write out of scope, a nested `bash -c 'rm -rf …'`, or the orchestrator's `"$(rm -rf .apd/pipeline)"` is refused (`nested-shell-refusal`); `"$(cat src/a)" > src/b`, `"$(date)"` and `"$((1+2))"` pass. ONE nested parse per working directory per command — the first cut spawned one guard per substitution (120 of them: 6 s, over the hook timeout; now one), and the 40-shell budget that only emit mode had now binds in scope mode too (beyond it: refused). The word keeps the `$(` text, so guard-git's rule is unchanged (a substitution in a quoted `-m` stays OPAQUE → raw scan). An unterminated `"$(` is not a statement bash would run; the guard re-parses its tail and refuses it anyway (fail closed), OPAQUE for guard-git.
- **A heredoc tag spanning lines is unreadable, by design:** the tokenizer reports it (`OPENTAG`); a scoped agent is refused, guard-git falls back to the raw scan, the orchestrator is refused when the command names the fence. The in-scope form of the same shape is refused too — a stated limit, the shape has no legitimate use.
- **A heredoc tag with a quoted part followed by text** (`<<"E"OF`) now reads `EOF`; the first cut stopped at the quote, the body ran to the end of the text and every statement after it was swallowed (pre-existing).
- **Independent audit of the first cut (the tokenizer's auditor, rule 3): NOT SAFE — two regressions and three important findings, every one reproduced against real bash in a fixture copy, all closed:** C1 `$$'…'` read as ANSI-C quoting swallowed everything after bash's real closing quote — through the orchestrator's fence and guard-git; C2 an escape in the command word hid a writer that HEAD refused as a `$`-word; I1 one nested guard per quoted substitution (6 s for 120) with the budget only in emit mode; I2 the paren-balanced capture cut short by a comment, a `case` pattern or a heredoc; I3 the fence spelled with `\x2f` reached the orchestrator undecoded; plus the `<<"E"OF` tag. Red-first (24 rows), mutated. **Pass #2 on the reworked tree: SAFE TO SHIP vs HEAD** — every fix re-verified against real bash (120 substitutions 0.26 s, worst case 3.75 s, an exhausted budget fails closed, no budget files left behind), plus one more closed: a git argument carrying an undecoded escape (`git $'\u0070ush' --force` — bash 5 decodes it, the guard did not) is OPAQUE for guard-git now (raw scan). **Stated, not fixed (pre-existing, identical at every release):** `"$((cmd) )"` — bash falls back from arithmetic to a subshell, the tokenizer reads `$((` as arithmetic; heredoc tags with mixed quoting (`<<'E'"O"F`, `<<E"OF"`, `<<EO\⏎F`) read the wrong tag. **A false-block class, fail-closed by design:** text after a quoted substitution's `)` in the same double-quoted string is parsed as shell, so `echo "took $(echo 1) > 5s"` and `echo "$(date); rm is a word"` are refused — write such strings without the substitution, or the substitution without such text.
- **Two harness lessons on the way:** a comment inside the awk program is inside a bash single-quoted string — a `'` in it silently truncated the tokenizer (every check then failed CLOSED, which is why the matrix, not the suite, caught it); and `sub` is an awk builtin — naming the substitution state `sub` made the whole program unparseable, and everything then failed OPEN (§134 84/226). Renamed `insub`.
- **§140 (53 checks), red 25/53 against v7.1.6:** the three classes for the scoped agent and the orchestrator, their allow-shapes, inner-quote tracking, the audit's shapes (dollar parity, hex-spelled writers, the fence spelled with an escape, a paren in a comment / case / heredoc, 120 substitutions under 3 s, 45 nested shells refused, `<<"E"OF`), and guard-git's protocol. Mutations (12, every one flips ≥1 check): ANSI-C mode off 7; nested records dropped 12; tag report off 4; backslash-target rule off 1; inner quotes untracked 1 (the first cut's row for it stopped flipping once the nested text ran to the segment end — a row where the segment end decides what follows the string replaced it); dollar parity off 3; backslash command word not opaque 1; hex escapes not decoded 2; one nested parse per substitution 2; budget off in scope mode 1; tag continuation off 1; backslash git argument not OPAQUE 1. §134 226/0, §138 103/0, §139 53/0 unchanged.

## v7.1.6 — 2026-09-30

**`workflow.md` fell behind on every bump that changed its text, and nothing said so at session start.** User-observed after v7.1.3 changed the §2/§8 model tables: `apd-init` refreshed the project's copy only when a guidance MARKER was missing, so a text change without a new marker left every project on the old text; `apd audit-drift` reported the byte difference, but nothing runs it at session start, and init printed "ok". The v7.0.3 reason for not refreshing on a byte difference — "apd-setup asks the orchestrator to write a per-stack table into section 7" — described an instruction the skill never gave (section 7 holds four rules; four sites pointed at a "section 7 table" that never existed).

- **Shipped-copy record + three-way merge.** Init records the shipped `workflow.md` the project took in `.apd/.workflow.md.shipped` (on a fresh copy, on the marker/path refresh, and the moment a pre-v7.1.6 copy equals the shipped file). When the framework's file changes, init merges it into the project's copy with `git merge-file` (base = record, ours = project copy, theirs = new shipped): no local edits → plain refresh; a clean merge → applied, the pre-merge copy kept as `workflow.md.bak.pre-v<version>` (per version, never overwritten), record updated; a conflict → copy untouched, record kept old, a `warn` with the hand-merge command. It runs where init runs — at session start (hourly cache, forced on a plugin upgrade) — so the orchestrator sees it.
- **Pre-v7.1.6 projects (no record):** stale paths / a missing marker refresh with `.bak.preaudit` as before and start the record; a plain byte difference is now WARNED by init (it was silent) and points at `/apd-setup` step 5c, which creates the record.
- **Drift dimension C is record-aware:** IMPORTANT when the framework's file changed since the record (merge pending or conflicted); INFO when the copy differs by local edits while the record equals the shipped file; without a record the byte comparison stands and the finding names the missing record.
- **One marker list** — `bin/lib/workflow-markers.sh`, read by init and the drift script. Init's private copy still carried `DEPRECATED`, a marker that left the shipped file in v7.0 and could never fire. §136's dead-marker join now reads the shared list (it parsed the drift script's array — with the array gone it would have passed on an empty list, a lying check).
- **Section-7 references fixed** in `verify-contracts` (5 messages; "sekcija" → "section"), the drift recovery text, the setup skill and the init comment: "follow workflow.md section 7 (Cross-layer verification: the backend DTO is the source of truth)".
- **Independent audit (fresh agent, rule 3) said NOT SAFE on the first cut — four findings, every one reproduced under both bashes, all fixed before shipping:** **F1** the marker/stale-path sweep ran only when no record existed, so once a project had a record an emptied copy stayed empty, a deleted guidance section rode through the merge as a "local edit" and stale guard paths were reported as INFO — the refresh HEAD performed was gone (regression). The sweep now runs first in every state (empty file, stale paths, missing marker → refresh with backup + record). **F2** dimension C downgraded a byte difference to INFO when the record equalled the shipped file, on the theory that the difference must be local edits — an older framework text put back by a `git checkout` (with `.apd/` unversioned) or a restored backup looks identical, and v7.0.3's purpose (retracted guidance is drift) was lost. IMPORTANT again in both record states; init keeps local edits through its merge, it does not sanction them. **F3** both new warnings sent the orchestrator to step 5c, whose only workflow.md action was "refresh from the shipped copy" — the very overwrite the conflict branch had just prevented. The warnings now carry the exact commands (keep local edits: `cp <shipped> .apd/.workflow.md.shipped`; take the shipped file: `cp <shipped> .claude/rules/workflow.md`; a conflict: `git merge-file` with the three paths, then update the record) and step 5c asks which case applies. **F4** two session starts at once ran the block concurrently: the slower one merged against a copy the faster one had already replaced and wrote the old result over the new — the framework change vanished while the record claimed it was applied. A lock directory (`.apd/.workflow-merge.lock`, reclaimed after two minutes) serialises the block. **The rest of the same report — F5** the NEW-mode setup path copied the file without the record (the update path had it) → both write it; **F6/F7** a `fix` line was printed whether the copies succeeded or not — a read-only record meant "merged" every hour with nothing merged, and "backup:" named a file `cp` had refused → writability is checked first, nothing is applied without its backup, every write is checked and a failure is a `warn` that names the file; **F8** every failure around `git merge-file` was reported as a CONFLICT (a failing `mktemp`, a git error) → `git merge-file` returns the NUMBER of conflicts (1–127; named in the warning) and anything higher is an error, a missing temp file is its own warning. **The auditor's second pass (on the reworked tree) confirmed F1–F8 fixed and found four more that the rework itself had opened, plus two residuals — all closed:** **F9** a directory where the record should be produced an hourly `cmp: Is a directory` plus "not writable", and drift called the project CLEAN → one reading of the record for both scripts (regular non-empty file = record; missing or empty = none; a directory = one clear warning naming `rmdir`, and IMPORTANT in drift); **F10 (regression vs HEAD)** when the lock could not be created because `.apd/` itself was unwritable or a file, the whole block was skipped — including the marker refresh HEAD performed without needing `.apd/` → an `mkdir` failure with no lock in place means "nothing under .apd/ is writable": the sweep still runs, without a record, and says why; **F11** a stray lock FILE was never reclaimed (only a directory was) → any lock older than two minutes is reclaimed, and the message names the lock path; **F12** drift read an empty record with `-f` while init read it with `-s` — two verdicts and a recovery init would never perform → both read the same. Residuals: the `.bak.preaudit` slot was first-wins since v6.16.1, so a second refresh lost the edits made after the first → a backup is never skipped, the next one is numbered (`workflow.md.bak.preaudit.<epoch>`); the hand-merge command in the conflict warning and in step 5c was an in-place `git merge-file` — executed literally it writes `<<<<<<<` markers into the live rules file CC loads → `-p` into a temp file, then copy. Also: `worktree-bootstrap` carries the record into a worktree (else every session start there warned "no record"), and step 5c says that declaring today's shipped file as the base merges nothing that changed before. **Pass #3 (on the fixed tree): SAFE TO SHIP vs HEAD, with three things it still found, closed:** a stale lock that is a SYMLINK (followed by `-d`, never `rmdir`-able; dangling, invisible to `-e`) → the link itself is tested and removed; a stale lock inside a read-only `.apd/` (could not be removed → "held" forever) → treated like an uncreatable lock (sweep runs, record off, one warning); and two worktree findings — **F14** the record copy sat BELOW `worktree-bootstrap`'s idempotent exit, so with `.claude/.apd-config` tracked (the default) it never ran; **F15** a worktree branched at an OLDER `workflow.md` would receive main's newer record and merge a later framework change while keeping retracted sections as "local edits" → the copy is made only when the worktree's `workflow.md` does not exist yet or is byte-identical to main's; otherwise the pre-record warning is the honest state. **Pass #4 (targeted): SAFE TO SHIP vs HEAD** — symlink locks, the race on the new lock code, the numbered backups, F14 and F15 all re-verified under both bashes; its one suggestion taken: a worktree copy equal to main's RECORD is the same origin too (main's copy may carry an uncommitted local edit), so the record is copied there as well. Two deliberate calls, stated: with `rules/` read-only but the file writable, HEAD refreshed a stale copy WITHOUT a backup — this release warns and changes nothing (nothing is applied without its backup); a numbered pre-audit backup carries the pid as well as the epoch. Design notes (auditor): a lock left by a killed run is reclaimed after two minutes, but the hourly init cache means the retry happens at the next cache expiry or plugin upgrade; a record that is a symlink to a file shared between two projects reproduces the older-text shape in the other project — drift reports it. Twenty-seven §139 rows came from the audit's four passes, red-first; twenty-five mutations in all.
- **§139 (53 checks), red 23/26 of the first cut against v7.1.5, then 27 audit rows:** static joins (shared list alive, no private copies, every section-7 reference targets the heading, setup/audit skills and SPEC describe the record) + nine live shapes on a COPY of the plugin whose shipped file is then changed (fresh copy, record started, pre-record warn, marker refresh, local edit left alone / INFO, plain refresh, clean merge + backup + idempotence, conflict untouched + IMPORTANT until resolved). Mutations (7, every one flips ≥1 check): merge forced to fail 3; record not written 1; conflict overwrites the copy 1; refresh forgets the record 2; dim C ignores the record 3; pre-record warn silenced 1 (the first version of that check could not tell `warn` from `ok` — the mutation found it); dead marker in the list 1; lock removed 2; sweep gated on "no record" again 3; local-edit finding downgraded to INFO 2; NEW mode forgets the record 1; writability pre-check dropped 1; merge applied without a backup 2; every merge failure a conflict 1; mktemp failure a conflict 4; directory record unrecognised 1; unwritable `.apd/` read as a held lock 1; stray lock file never reclaimed 1; drift reads an empty record as one 1; first-wins backup slot 1; worktree copy dropped 1 (the first version of that row was fooled by a comment naming the path — it greps the `cp` line now); symlink lock not tested as a link 2; stale lock in a read-only `.apd/` read as held 1; worktree same-origin guard dropped 1; record-match origin dropped 1 (the first version of that row read the exit code, which dim A had already set — the mutation showed it, the row now reads the bucket). Two older checks locked the old text and went red in the full run — §76 E (`sekcija 7`) and §84 C (the private marker list in init) — and were rewritten to the new semantics rather than deleted: a bare byte difference is still never overwritten (marker refresh or merge only).

## v7.1.5 — 2026-09-30

**`guard-git` judged the command TEXT; now it judges git STATEMENTS.** User-reported on the first day of v7.1.4 and reproduced: `grep -rn "git commit" src/`, `cat x | grep "git commit"`, `echo "run: git commit -m x" > src/notes.txt` and `git log --oneline | grep "git commit"` were refused as unprefixed commits, and `git log --grep=co-authored-by` as an AI signature — the guard grepped the raw string. The same class as the v7.1 bash guard, fixed the same way: `guard-bash-scope` lends its tokenizer (`--emit-git`), printing one line per git statement with unit-separator-delimited words (0x1f — a tab can appear inside a word) — wrappers (`sudo`, `env`, `nice`), leading assignments and keywords stepped, `sh -c`/`eval`/heredoc-fed shells recursed — and `guard-git` applies its rules to those. Quoted text is data; a git word in a pipeline is its own statement.

- **Every verdict on a real git statement is unchanged** (all reason names kept: `commit-no-prefix`, `mass-staging`, `force-push`, `--no-verify`, `commit-all`, `ai-signature`, `claude-dir-no-prefix`, `destructive-git`, `force-delete-branch`, `pipeline-incomplete`, `verify-failed`), and a few got sharper: every argument of `git add` is judged (not only the first — `git add -v .` blocks), `-am` counts as `-a`, `-fu` counts as `-f`. The orchestrator marker keeps its exact semantics (the command starts with `APD_ORCHESTRATOR_COMMIT=1 `).
- **Found while reading: the AI-signature check never reached a prefixed commit.** The commit branch exited 0 before it, so `APD_ORCHESTRATOR_COMMIT=1 git commit -m "… Co-Authored-By: …"` passed the check (the pipeline gate was the only thing in the way) while `git log --grep co-authored-by` was refused. The check now runs on the commit that would carry the trailer, including a heredoc-fed message.
- **Narrowed on purpose:** `--no-verify` is refused on git statements only (`npm test -- --no-verify` is not git's business).
- **Stated limits (auditor):** on CC the hook is gated by `if: Bash(git *)`, so only commands that START with a git statement reach this guard at all — the read-only shapes that benefit are the `git log | grep "git commit"` kind; `guard-git` is not wired on Codex (pre-existing); `git commit -F file` never reads the file; each nested shell costs ~50 ms of the 5 s hook budget, which is why more than 8 nested shells per level are refused rather than parsed.
- **Fail closed, never open:** if the tokenizer cannot run, or if any statement is unreadable (`$X git commit`, `"$@"`, `eval "$V"` — the tokenizer prints `OPAQUE`), the pre-v7.1.5 raw scan judges the whole command unchanged. The HEAD-vs-new verdict diff over every §138 command shows exactly the intended shapes changing and nothing else.
- **The independent audit of the first cut said NOT SAFE — five fail-open classes against the previous release, all reproduced, all closed before shipping:** `git clean -f` (a single-letter cluster never matched the pattern; `-X` lost to case); `git -C "" commit` (an empty word vanished in a tab-split, taking the subcommand with it — the emit protocol uses the unit separator now, and a protocol CANARY forces the raw scan on any mismatch); `echo "$(git commit …)"` and backticks (a substitution anywhere is executed by the shell and invisible → `OPAQUE` → raw scan); `/usr/bin/git`, `xcrun git`, `stdbuf -o0 git`, `find -exec git`, `su -c "git …"` (git is recognised by the first `git`/`*/git` word behind ANY wrapper; `su -c` is recursed); a shell nested deeper than the cap (unreadable text is `OPAQUE`, and more than 8 nested shells per level are not parsed one by one — the hook timeout was a fail-open). Plus the false blocks the first cut introduced: `git add src/*.cs` (only a `*`-LEADING word is the whole tree), `git commit -m "-baseline"` (values of `-m`/`-F`/`--author`/… are not flags), `git clean -nd` (dry run). And sharper: commit `-n` and `-c core.hooksPath=…` are `--no-verify`; push `+refspec` is a force push; `git add ./`, `:/`, `--update` are mass staging.
- **Pass #2 of the same audit found four more, all opened by the first fixes, all closed:** a quoted word SPANNING LINES (the common multi-line `-m`) was cut by the tokenizer's line protocol and everything after it — `--no-verify` included — went unseen (first fixed as "an odd number of quotes on a line → opaque → raw scan"; pass #3 broke that — see below); "the first git word" picked a user name or a lock path (`runuser -u git -- git commit`, `ssh -l git host git push --force`, `flock /tmp/git git …`) — every `git`/`*/git` word starts a statement now; `git clean -fd -e -n` read the VALUE of `-e` as a dry run; per-level shell caps still allowed an 8×8×8 wall (29 s against a 5 s hook timeout that does not block on CC) — a total budget of 40 nested shells is carried through the tree. False blocks fixed: a stuck value ends a cluster (`-uno`, `-mfinal`, `-Snakey` are values, `-qam` still carries `-a`); `-c core.hookspath=` is matched case-insensitively. Stated narrowings: `printf 'Co-Authored-By …' > file` is a file write, not a commit (`-F file` is never read, before or now).
- **Pass #3 found the pass-2 fix itself bypassable — and the class turned out to live in the bash guard too.** The per-line quote count is even for mixed quotes (`-m "it's" 'body⏎rest' --no-verify "x'y"`) and for a backslash before a closing single quote (`'a\' 'body⏎rest' --no-verify`), so the word was split again and `--no-verify` after the break went unseen. The root cause was never guard-git's: the shared tokenizer cut every quoted word at the line end. It now keeps reading the word across the newline, exactly as bash does (checked against bash 5 and 3.2: `[-m] [it's] [body⏎rest] [--no-verify] [x'y]`); only a quote still open at the END of the text is reported (`OPENQ` → `OPAQUE` → raw scan — bash refuses such text anyway), and the character-counting pre-pass is gone. **Same class in `guard-bash-scope`, fail-open since v7.1.0:** a multi-line interpreter body (`python3 -c '⏎import os⏎os.remove("/etc/x")⏎'`, `node -e "⏎…⏎"`) arrived EMPTY, a multi-line `bash -c`/`sh -c`/`eval` body became one command word, and a heredoc after a word spanning lines lost its redirect — six shapes red at v7.1.4, all block now (a nested body gets its newlines back before the nested parse); the in-scope forms of the same shapes still allow. Ten §134 rows, red 6/10 against the v7.1.4 guard.
- **Pass #4 (targeted, plus the pass 1–3 sweep of 40 commands, both bashes, no bash difference): SAFE TO SHIP vs HEAD.** No regression in either guard. Two shapes got stricter by construction and are stated: a literal 0x1e byte written into a nested body becomes a newline in the nested parse (`bash -c 'echo a<0x1e>git push --force'` blocks where bash would only echo — over-block, never open); a trailing CR on an option (`--no-verify\r`) is refused (git would reject it anyway). **Three pre-existing fail-opens in the SCOPE guard, identical at v7.1.4, reproduced, NOT fixed here (one class per patch — they are the next one):** `echo $'a\'b' > /etc/x` (ANSI-C quoting: `\'` is an escaped quote inside `$'…'`; the tokenizer reads it as the closing quote and the redirect vanishes into the re-opened one — a plain `$'a'` is judged correctly), `echo "$(echo a > /etc/x)"` (a substitution inside double quotes is not parsed), `cat <<'EO⏎F' > /etc/x` (a heredoc tag carrying a newline — bash never matches the delimiter and still performs the redirect). guard-git is not affected by any of the three (its raw fallback catches every shape tried). Perf on a 3.5 KB / 110-line body: ≤ 0.22 s under bash 3.2. **Auditor incident, recorded:** its probe helper EXECUTED the probe text instead of printing it and ran `git push --force $'\''` in the repo root; it failed at once (no remote named `'`), nothing was sent, HEAD / reflog / remotes / working tree verified unchanged. Audit prompts now carry the rule: never run a probe through a real shell outside an isolated fixture repo.
- **§138 (103 checks):** the false-block shapes red before the change, every real statement green before and after, the emit contract itself, the fallback's presence. Verdict diff HEAD-vs-new over all 95 commands: 12 differ, every one an intended shape (the five read-only shapes and `npm --no-verify` loosened; six `git add` forms tightened). Mutations (22, every one flips ≥1 check, plus one stated below): tokenizer path off 15; protocol skew with the canary off 17; signature-in-commit 2; `--no-verify` 5; mass-staging 11; marker 3; force-push 1; destructive 21; OPAQUE fallback 5; wrapper-agnostic git word 3; substitution → OPAQUE 3; value-flag skipping 1; nested cap + nested failure 1; a quoted word read across the newline 4 (+6 in §134); an open quote at the end of the text 2; the nested-body newline restore 2 (§134); every-git-word 5; clean `-e` values 3; stuck-value clusters 4; case-insensitive hooksPath 2; total budget 1; 0x1f-in-word 2. The interpreter-body newline restore flips nothing — the write-call scan is line-agnostic; it only keeps the logged program text readable.

## v7.1.4 — 2026-09-30

**Three guards refused writes the framework itself sanctions, and one verifier miscounted.** All user-reported on the first day of v7.1 on a real project, all reproduced before the fix. No gate behaviour changes; every fix REMOVES a false block or a wrong number, and the writes that must stay blocked are locked in by mutation.

- **The plugin cache was fenced by a raw-string scan, not by the parser.** Three checks sat in front of the v7.1 tokenizer in `guard-bash-scope`: `<writer>…plugins/cache`, `>[^&].*plugins/cache`, and a runtime regex — so `ls /nope 2>/dev/null; cat ~/.claude/plugins/cache/…/apd-init`, `grep -rn "a > b" <plugin file>` and `grep -n "rm " <plugin file>` were all refused as "Bash write to plugin cache directory". Now the cache is judged on CANONICAL targets like everything else: a redirect, write op, `cd`-into, `mv`-out or a writing program naming a plugin path blocks (`plugin-cache-write`, every caller including the orchestrator); a read, an exec from the cache, a `cp` out of it, or a `find … | xargs grep` does not. A writer whose targets the guard cannot see (`xargs rm`, `find -exec`) still fails closed when the command names the cache. 21 new §134 rows. Note what the mutation showed: with the cache rule neutralised only the two ORCHESTRATOR rows flip — a scoped agent is already refused by the scope rule before the cache rule is reached (the cache is never inside a project scope), so the rule's own contribution is the scope-less caller, which is exactly where the raw scan used to matter.
- **The session scratchpad is sanctioned in every write guard, from one rule.** `guard-orchestrator` refused a `.sh` (or, on a python stack, a `.py`) helper in the session scratchpad — its extension check ran on whatever was left after stripping the project prefix, so an absolute path outside the project kept its extension. `guard-scope` (Write/Edit for agents) had no scratchpad rule at all. v7.0.5 had added it to the bash guard only. `_is_session_scratchpad` moved to `bin/lib/path-canon.sh` (next to the canonicaliser both guards already share) and all three guards use it; `/tmp/other/x.sh` and `/tmp/scratchpad/evil.sh` still block. §137.
- **`verify-apd` printed "Memory files N/4" while checking three.** The loop now covers all four shipped memory templates (`pipeline-skip-log.md` was missing) and the denominator is derived from `templates/memory`, never typed. §137 joins the loop against the template directory.

**The independent audit of this diff said NOT SAFE — five fail-open regressions against the previous release, all reproduced, all fixed and locked before shipping:**
- **C1** the orchestrator's early exit for APD tool commands sat BEFORE the parser, so `rm -rf ~/.claude/plugins/cache/z # apd pipeline status` — a comment — unlocked the cache. APD's own tools are now exempt from the PIPELINE fence only; the parser and the cache fence always run.
- **C2** `CMD="rm …"; sh -c "$CMD"` handed the nested guard the literal `$CMD` (open at the previous release too, for `/etc/passwd` as much as for the cache). Same-command assignments are expanded into the body first; a body that still BEGINS with a variable or a substitution is refused for every caller (`opaque-shell-body`: write the command out).
- **C3** a writing program with a bare file name run from a cwd inside the cache; **C4** `open('$P','w')` — the runtime token scan dropped `$`. A variable inside a writing program is now a path candidate: resolved → judged, unresolved → refused (scoped) or refused when the command names the cache (orchestrator); a writing program run from inside the cache blocks.
- **C5** the scratchpad exemption was checked before the traversal check in `guard-scope`, and `guard-orchestrator` had none — `/tmp/claude-501/x/y/scratchpad/../../../../..<project>/a.cs` wrote a project file out of scope through the Write tool. A path that still carries `..` is never the scratchpad, in the shared rule.
- **I1/I2** a DANGLING symlink in the scratchpad pointing at an out-of-scope project file: BSD `realpath` fails on it and the fallback kept the link's own path (Linux resolved it — canonicalisation differed by platform). `_canon_abs` now resolves one level by hand. **I3** a symlinked `~/.claude/plugins` loses `/plugins/cache/` in canonical form — the raw spelling is checked too. **M1** the scratchpad match is exact now (`claude-<digits>/<project>/<session>/scratchpad`; `claude-5evil` and other nestings do not match). **M3** `verify-apd` iterates `templates/memory` rather than a list. **M4** `$CLAUDE_PLUGIN_ROOT` — the hook's own spelling of the cache — is expanded before judging.

**Confirmation pass (same auditor, same day) found three more fail-opens and two false blocks my fixes had introduced — fixed and locked as well:**
- **N1** a variable in COMMAND position — `CMD="rm …"; $CMD`, `W="tee -a"; echo x | $W <cache>`, `set -- rm …; "$@"` — hid the write (open since v7.1 for any path). The statement is re-parsed with this command's assignments expanded; a command word that is still a variable or positional is refused (`opaque-shell-body`). A command substitution in command position stays what it was: its inner command is visible.
- **N2** the cwd-inside-the-cache rule looked at the FINAL cwd — `(cd <cache> && python …)`, `cd <cache>; …; cd /tmp`, `pushd … popd` all ended elsewhere. The cwd is now judged at the moment the writing program runs; the scoped cwd rule uses the same mark-time record.
- **N3** the dangling-link fix resolved ONE level; a two-link chain in the scratchpad re-opened the Write-tool path on macOS. `_canon_abs` follows a chain (40 hops, like the kernel).
- **F1 (mine)** the `$`-token rule refused nearly every Perl/PHP/Ruby writing program and any JS/Python text with a `$` in it — `$fh`, `$f`, `$stdin`, a `${n}` template, a literal `\$5`. Only a variable the SHELL would expand counts now: one this command assigned, or `HOME`/`PWD`/`TMPDIR`/`CLAUDE_PLUGIN_ROOT`.
- **F2 (mine)** the opaque-body rule refused `eval "$(direnv hook bash)"`, `eval "$(pyenv init -)"`, `sh -c "$(cat script.sh)"` — daily bootstrap whose inner command is visible. A body that begins with a command substitution is treated as before; only `$NAME`/`${…}`/`$@`/`$*`/positional bodies are refused.
- **M-a** APD's own tools are recognised by a command WORD (`apd pipeline …`, `pipeline-advance`, `verify-apd`, …), never by a substring — `rm -rf .apd/pipeline # apd pipeline` and `echo "# apd pipeline"; rm -rf .apd/pipeline` no longer unlock the pipeline fence for the orchestrator (pre-existing).

**Pass #3 (same auditor) found two more, both opened by MY pass-2 fixes, plus closed a pre-existing one:**
- **R1** the `$(…)` carve-out ran INVISIBLE text — `eval "$(echo rm -rf <cache>)"`, `sh -c "$(echo …)"`, `$(echo rm) -f <cache>/g` — the output of the substitution is the command, and the guard never sees it. When the command names the plugin cache or the pipeline dir, a substitution body or command word is refused (`opaque-shell-body`); `eval "$(direnv hook bash)"` and friends stay allowed.
- **R2** an UNKNOWN variable token dropped the literal path glued after it: `open(F,">$ENV{HOME}/.claude/plugins/cache/z/g")`, `` `${process.env.HOME}/.bashrc` `` — one token, skipped whole. The variable head is stripped and the remainder is judged as the path it is (what the pre-v7.1.4 scan did by splitting at `$`).
- **M-a2** (pre-existing) the APD-tool exemption from the pipeline fence covered the WHOLE command — `bash .claude/bin/apd pipeline status; rm -rf .apd/pipeline` rode along. The exemption is per STATEMENT now: each target records whether an APD tool's own statement registered it.

**Pass #4 said SAFE vs the previous release; three pre-existing holes in the same fence were closed before shipping anyway:**
- **P1** a nested shell's refusal was ignored for the orchestrator unless the outer command named the cache — `bash -c "rm -rf .apd/pipeline"`, `eval "rm -rf .apd/pipeline"`, a heredoc-fed bash, `D=~/.claude/plugins; bash -c "rm -rf $D/cache/z"` all reached the ledger or the cache through one nested shell (the `rm -rf .apd/pipeline` bypass class the v7.1 fence was built for). A nested refusal is a refusal for every caller now (`nested-shell-refusal`).
- **P2** any executable whose NAME ended in `pipeline-gate`/`pipeline-advance`/`verify-apd`/`pipeline-post-commit` owned the pipeline dir for its statement. APD's tools are recognised only at the plugin's own paths (`…/plugins/apd/bin/core/<tool>`, `$APD_PLUGIN_ROOT/bin/core/<tool>`, `.claude/bin/apd pipeline`).
- **F-a** the pipeline-dir "mention" is anchored to a path segment, so `eval "$(direnv hook bash)"; grep x .apd/pipeline-notes.md` is not refused; a mention in a comment or a heredoc body still counts (fail-closed, rare).

**Stated limits (measured by the auditor, pre-existing, not closed here):** APD's tools are recognised by path SHAPE (`…/plugins/apd/bin/core/<tool>`, `…/.claude/bin/apd`), so an orchestrator that deliberately builds a look-alike tree elsewhere owns the pipeline dir for that statement — intent, not drift, and outside what the guard defends against (README threat model); `git -C <cache> …` operations are not modelled; a mention of the cache in a comment or a heredoc body next to an `eval "$(…)"` is refused (fail-closed, rare).

**Mutations (every mechanism neutralised in turn, red count):** cache rule 2 (the orchestrator rows — a scoped agent is refused by scope first); C1 early exit 3; C2 substitution + opaque rule 5; C3 cwd rule 1; C4 `$` tokens 1; I3 raw spelling 1; M4 expansion 1; C5 traversal 2; I1 readlink 2; N3 chain 2; M1 exact layout 3; N1 command-position 5; N2 mark-time cwd 2; F1 known-variable rule 5; F2 substitution exclusion 3; M-a command-word recognition 2; R1 substitution-with-cache-mention 5; R2 variable-tail 3; M-a2 per-statement exemption 5 + 1; P1 nested refusal 7; P2 anchored tools 2; F-a anchored mention 2; orchestrator exemption 4; guard-scope exemption 2; shared scratchpad rule 4 + 7; verify-apd 2.

## v7.1.3 — 2026-09-30

**The setup and audit skills described a framework two or three releases old, and one of the audit's own checks would have failed a freshly generated project.** A line-by-line read of `apd-setup` and `apd-audit` (CC + Codex) against what `apd-init`, `pipeline-audit-drift`, `install-codex-config` and `model-profiles.conf` actually do. Docs, templates and one dead line in the drift script; no gate or guard behaviour changes.

- **Bare model aliases, three releases after v7.0 pinned full ids.** `opus / max / plan / orange` in `apd-setup` (twice), `opus/max` in its reference, and the tables in `rules/workflow.md` (§2 and §8), `templates/CLAUDE.md.reference` and the README — while `apd-audit` §5 demanded "full model ids, never bare aliases" in `workflow.md`, i.e. the audit would have flagged the file init had just copied. The older sweep matched `model: opus` but not `opus / max`. All full ids now; the orchestrator's own model is stated as not APD-managed; every role table gained the **Supervisor** row it had lacked since v6.30; the workflow §2 Builder effort (`high`) now matches the template (`xhigh`).
- **README profile table contradicted the conf** (`burn` claimed `claude-fable-5 / high`, `cruise` `opus / xhigh`, no supervisor column). Rewritten from `model-profiles.conf`, which the suite now checks it against.
- **`apd-setup` said `workflow.md` is not generated** while `apd-init` copies it into `.claude/rules/` and drift dimension C audits that copy. The "What gets generated" table now also names the three review agents init writes, the `apd` shortcut, `.apd/pipeline/` and the `.gitignore` entries; step 1 lists what init refreshes on its own with a backup (so setup neither redoes nor undoes it); step 3 says init already seeded `principles.md` from `en.md` and how a Serbian choice replaces it; 5b no longer promises stack templates that do not ship (`dotnet` is the only one).
- **The settings.json reference showed no `permissions` block.** An orchestrator generating the file from that reference would ship without the 8 mkdir deny patterns and the allow list — drift dimension A red on the spot, and every mandated write prompting. The reference now shows the shape init writes and says never to hand-write it.
- **Drift script: "three dimensions" with four, and a marker that could never flag.** `DEPRECATED` left `rules/workflow.md` in v7.0 with `max_defects`; a marker absent from the shipped file has `framework_count 0`, so the check was inert for two releases. Removed; both audit skills now say four dimensions, describe the v7.0.3 byte comparison, and the Codex mirror says honestly that dimensions A/C/D read CC files and are skipped on a pure-Codex project (it had claimed a "Codex equivalent").
- **"Eight" MCP tools for a server that registers ten** (since `apd_prepare_dispatch`, v6.36) — Codex audit, README, SPEC, CLAUDE.md. The Codex audit's hooks section also gained `guard-bash-portability`, which `apd cdx init` wires and `apd doctor` does not check.
- **CC audit now checks the v7.1 supervisor contract** (`**Question:**` tagging + `### Notes`; init refreshes a pre-v7.1 copy with `supervisor.md.bak.pre-v7.1`) and lists `Bash(bash .claude/bin/apd *)` + the deny patterns among the settings it verifies.
- **§136 (33 checks) — every one a join against the code or the conf:** files apd-init writes vs the setup table; the pre-approved pipeline files and the deny count vs the audit text; the dimension count spelled in the script header and both audits vs the `# Dimension` blocks; every drift marker present in the shipped `workflow.md` (dead-marker check) and named in both audits; the byte-compare described; the supervisor contract checked; MCP tool count = server registrations = installer tuple = every documented number; every Codex hook the installer wires named; no bare aliases in the two skills, `workflow.md`, `CLAUDE.md.reference`, README; workflow Builder effort = template; README profile rows = conf; Supervisor row in all three role tables. Red before the fixes: 29 of 33.

## v7.1.2 — 2026-09-30

**The guide told the orchestrator how to recover from the v7.1 budget, and nothing about how to stay under it.** A read of `apd-pipeline-guide` the day after v7.1.0: the dispatch budget appeared only as a row in the BLOCK-recovery table, the wall-clock nudge appeared nowhere, and the "scope is signed" rule lived as a footnote of the adversarial section although reviewer and supervisor findings arrive the same way. §114 could not see any of it — it joins the guide against `log_block` reasons, and both signals are INFO. Docs only; no gate or guard changes.

- **Proactive, before the BLOCK tables:** a *Dispatch budget* paragraph under the phase map (builder 12 / reviewer 6 / adversarial 2, `apd pipeline status` line, the sizing rule "a plan that needs more than half the builder budget is two tasks", `dispatch_budget:` in the signed card, `raise-cap dispatch` as the last resort logged `cap-raise`, and that a same-task spec re-advance wipes the counters and is logged `dispatch-budget-reset`) and a *Wall-clock nudge* paragraph (what the 90-min NOTE means and what it is not: a prompt to raise a cap).
- **One rule for every source of in-flight findings:** new section *Scope is signed* — reviewer, adversarial and supervisor findings outside the R-criteria become spinoffs; re-advancing the spec to absorb them starts the run over on a bigger scope with the clock already spent.
- **Codex mirror says what is true there:** the budget is honest-inert on Codex (counted, never refused); the nudge lives in the advance, so it prints on both runtimes.
- **§135 (25 checks) closes the hole that let this drift:** a second doc-vs-code join on the INFO signals the orchestrator sees (`wall-clock-nudge`, `dispatch-budget-reset`, `cap-raise`, `adversarial-opt-out-denied` — each must still be emitted by `pipeline-advance` AND named in both guides), the budget triple and the nudge threshold read from `dispatch-budget.sh` rather than remembered, the budget paragraph placed ahead of the BLOCK tables, the scope section naming the supervisor and `spinoff-finding`, the runtime-honesty split (Codex says inert, CC must not), and the Codex `AGENTS.md` template naming the nudge (it lives in the advance, so it prints there too). Red before the text landed: 14 of 24, and the 25th red on its own before the `AGENTS.md` bullet.

## v7.1.1 — 2026-09-29

**The first Linux run of v7.1.0 failed on one class: a path whose only existing ancestor is `/`.** `_canon_abs` (the canonicaliser both scope guards share since v7.1.0) re-attached the missing tail to `$(cd / && pwd -P)/tail`, which is `//private/tmp/…` — the macOS-physical scratchpad form that §134 uses, on a system where `/private` does not exist. The scratchpad pattern never matched and eight scratchpad checks went red on `ubuntu-latest` and `ubuntu-24.04-arm` while `macos-latest` passed. Agents on Linux write to `/tmp/claude-<uid>/…/scratchpad`, whose ancestor exists, so the field was not affected; the bug is real for any path under a root component that does not exist.

- `_canon_abs` strips the trailing slash of the ancestor before re-attaching the tail; a static check asserts `/zz-not-here/…` comes back with one leading slash, and a look-alike scratchpad under a foreign root is still refused.
- Verified in an `ubuntu:24.04` container (mawk 1.3.4, bash 5.2): §134 128/0, full suite 1406/0 — 1409 on macOS, the three extra being Darwin-only: the §122 `/bin/bash` 3.x parse, the heredoc-in-`$( )` scan, and the real-Darwin `timeout` probe (verified by diffing the two runs' check names, not assumed).

## v7.1.0 — 2026-09-29

**Four mechanisms, one cause.** Two production projects had pipelines running five to eight hours, and the logs said why: 86–97% of the wall time was agents, not the orchestrator idling, and the gates that should have bounded the churn were counting the wrong thing. Spec, evidence and the full audit trail: `docs/plans/v7.1-pipeline-leadership.md`.

- **Dispatch budget (CC).** A per-task budget of DISPATCHES by role class — builder 12, reviewer 6, adversarial 2 by default — counted from the `.agents` ledger and enforced before the subagent spawns (`PreToolUse(Agent)`). The cycle cap counts `pipeline-advance` calls; measured runs dispatched 4–5 builders per advance and 20 of one type per task. Spec-time `dispatch_budget: builder=N reviewer=M adversarial=K` (honoured only from the SIGNED spec), in flight `apd pipeline raise-cap dispatch <class> <N|unlimited> "<reason>"` (raises only, logged). Classes are snapshotted at the spec advance into `.dispatch-classes`, so editing an agent's frontmatter mid-task changes nothing; a same-task spec re-advance is logged with the counts it discards. BLOCK reason `dispatch-budget-exceeded`; `apd pipeline status` shows `dispatches: builder N/12 · …`. Honest-inert on Codex. New `bin/lib/dispatch-budget.sh`.

- **Wall-clock nudge (INFO, never blocks).** Past `APD_WALL_NUDGE_SEC` (default 90 min) the builder and reviewer advances and the first dispatch over the line print the elapsed time and the dispatch counts.

- **Supervisor contract.** Every supervision finding carries `**Question:** Q1 R<n> | Q2 <path>[:line] | Q3 RS<n>`; the verifier checks the anchor against the spec and the reviewed scope (`supervision-rationale-untagged`, `supervision-question-invalid`). A `### Notes` section carries wording drift, stale comments and declaration gaps with no disposition and no count. Measured before: `SUPERVISION:8:7:1` with seven accepted notes, seven spinoffs and a second supervisor pass. `apd-init` refreshes a `supervisor.md` that predates the contract, keeping the previous copy as `supervisor.md.bak.pre-v7.1`.

- **Lean opt-out file rule.** `adversarial: skip` is honoured only at ≤2 R-criteria AND fewer than 5 files in `.reviewed-files` — the condition workflow.md had promised since v6.x and nothing measured (a 164-file change had gone Lean). The reviewer step measures before deciding and the verifier re-measures on the final state; denials now log `adversarial-opt-out-denied|criteria=N files=M`. `.reviewed-files` no longer lists what the framework itself writes.

- **`guard-bash-scope` reads shell as shell.** A quote-, escape-, arithmetic- and heredoc-aware tokenizer replaces the substring scanner. A `>` inside a quoted pattern, a generic `IReadOnlyList<string>`, `->`/`=>`/`>=`, `==` and heredoc bodies are text; `$VAR` set in the same command, `cd`/`pushd`/`popd`, absolute paths inside the scope and the session scratchpad all resolve; keywords (`then`, `do`, `{`, `!`) and wrappers (`sudo -u`, `nice -n`, `timeout N`, `env -i`) are stepped over; `eval` and `bash -c` text is re-parsed by the guard; interpreters are scanned for WRITE calls only, and a writing program must name only in-scope paths; `xargs <writer>` is refused (targets not visible); `find … -delete|-exec`, `git rm|mv|restore|checkout --`, `sed -Ei`, `perl -pi`, `ln`, `truncate`, `rsync`, `curl -o`, `wget -O`, `sort -o`, `tar -x`, `chmod` are write ops; `mv` counts its source. Measured on one project: 166 of 170 September blocks hit subagents on exactly these shapes, and three agents had written themselves memory notes on how to phrase commands around the guard. Every true write of the same shape still blocks — §134 holds 126 paired checks and 25 mutation proofs. The orchestrator can no longer reach `.apd/pipeline/` through `cd`, a variable, `rm -rf` or `truncate` (the bare-dir bypass known since v6.8.11). New `bin/lib/path-canon.sh`, shared with `guard-scope`.

- **Audit attribution.** The CC shim exports `AGENT_TYPE`/`AGENT_ID`, so a subagent's block is logged as `<id>(<type>)` instead of `orchestrator`; the payload `cwd` is forwarded; the logged excerpt grew from 100 to 200 chars.

**Two independent pre-release audits, three passes each, earned their keep.** The gates audit found the budget reading the LIVE spec-card (an appended `builder=unlimited` lifted the gate with no trace), the verifier deciding Lean on the reviewer-time file list, the class read from an agent file the orchestrator may edit mid-task, and the `rm -rf .apd/pipeline` hole now carrying the budget. The parser audit found four fail-open classes in the first cut — three of them commands the old substring scanner had blocked by accident — then two regressions introduced by the fixes themselves (bash 3.2 keeps the quote characters of a quoted `${s//pat/"$v"}` replacement; a symlink at the last path component through the canonicalisation cache). Every finding was reproduced by execution, fixed and paired with a check. Suite 1210 → 1409, green under bash 5 and `/bin/bash` 3.2; `test-system` 36/0; `verify-apd` on a scaffolded project unchanged against main.

## v7.0.9 — 2026-08-01

**APD was blocking commits on its own documentation.** `rules/workflow.md` ships `// @trace R1` and `// @trace R2 R3` as examples of what a builder should write, and it is copied into every project as `.claude/rules/workflow.md` — untracked on a fresh install, unstaged after any `apd init` that refreshes it. Since v7.0.5 `pipeline-gate` blocks when an unstaged or untracked file carries a `@trace` for an R-id the spec declares, and it scanned every candidate file. So the moment a spec declared R1, R2 or R3 — which is most specs — the gate refused the commit and pointed at APD's own instruction file as if it were the run's evidence.

- **`.claude/`, `.apd/`, `.codex/` and `.agents/` are no longer candidates.** They are framework scaffold, never a task's proof. Real code, tests and documentation are unaffected: a marker in `tests/`, `src/` or `docs/` still blocks exactly as before.

- **The self-test's own fixture had the same shape.** `verify-apd` writes `tests/apd-verify-trace-test.tmp` carrying `@trace R1` so the traceability step has something to find, then never removed it — so the later "gate must PASS when all four steps are done" check ran with a planted unstaged trace and failed. It also meant the "gate blocks after rollback" check passed for the wrong reason: blocking on the fixture rather than on the rollback. The fixture is now cleared once the verifier steps that need it are done.

**Reported from a live project as a single failing check on `apd init`, and attributed to v7.0.8. A bisect says otherwise: v7.0.4 passes, v7.0.5 blocks** — the defect shipped with the original check and sat there for three days. It was not caught because `verify-apd` is a third E2E surface that no CI job runs, the same way `test-system` sat at 27/9 for six weeks until v7.0.4 put it in CI. Adding `verify-apd` to CI needs a scaffolded project and is filed rather than rushed.

Suite 1204 → 1210, including a check that `workflow.md` still ships the markers that make the exemption necessary — if it ever stops, the exemption is guarding nothing and should be revisited.

## v7.0.8 — 2026-07-31

**The defect v7.0.7 fixed in a report also lived in the gate that blocks commits — and there it told the operator to delete the evidence.** `pipeline-gate` blocks when an unstaged or untracked file carries a `@trace` for an R-id this spec declares. It scanned whole files, and R-ids restart at R1 in every spec, so a marker committed by an older cycle carried today's number by coincidence: a tracked file touched for an unrelated reason was blocked as "tracing THIS spec", and the recovery text said to remove the marker that claimed it. That marker is legitimate and its test really exists — following the advice would have traded a blocked commit for silently lost coverage. Reproduced on the same shape the user hit on FiscalFusionAI: leftover markers sitting in files the diff touches.

- **A tracked file now contributes only the surplus over its HEAD blob** — the same multiset rule `verify-trace` uses. Untracked files have no blob and still count in full, which is the case this check was born for. Red-green on five shapes: inherited-unrelated and moved-marker stop blocking; task-added, untracked-new and second-copy still block.

- **A non-ASCII filename could smuggle this run's evidence past the gate.** git quotes such paths by default, so `ls-files` returned a literal `"tests/\305\241....cs"`, the `[ -f ]` test failed on that string, and the file was skipped — an untracked file carrying the run's only proof walked straight past the one check whose purpose is to stop exactly that. Pre-existing since v7.0.5, found while measuring this change, fixed with `core.quotePath=false`.

- **The recovery text no longer contradicts itself.** A renamed file has no blob at its new path, so its inherited markers legitimately appear — and the old wording claimed nothing inherited could. It now speaks of markers not already in HEAD *at that path* and says plainly that staging is the fix and deleting a marker is not.

**Limits, measured and stated:** a multiset counts how many, not which, so moving a marker from one test to another in the SAME file keeps the count and does not block — the surviving HEAD copy keeps `verify-trace` green while the new test that actually exercises the change is the one left out of the commit. And a rename reaches the block through the untracked branch: not an exotic corner, since a plain `mv` or writing-new-then-deleting-old (the usual agent pattern) both land there, while only `git mv` avoids it.

The independent audit confirmed no path fails closed that used to pass, verified identical behaviour under bash 3.2.57 and 5.3.9, and caught one real error in this release's own documentation — the claim that reaching the rename case required a deliberate `git reset`. It does not, and the block message contradicted itself in exactly that case. Both corrected, and the rename behaviour is now locked in by tests. Every one of the nine checks in this area has a mutation that flips it.

Suite 1201 → 1204.

## v7.0.7 — 2026-07-31

**v7.0.6 shipped a signal that could not do the one thing it was written for, and the first real run said so.** A refactor on FiscalFusionAI reported `4/4` with R1 resting entirely on markers from older cycles — the gate would have been green had the new test not existed at all. The fresh/inherited split was supposed to catch exactly that and did not: it grepped the WHOLE file, so a marker counted as this run's evidence whenever it merely sat in a file the task touched. A refactor by definition touches existing files, and inherited markers live inside them. The label was right about which files, wrong about which evidence.

- **Freshness is a marker multiset against the HEAD blob, not a line diff.** The obvious fix — count `+` lines from `git diff HEAD` — is wrong for the motivating case: git reports an inherited marker as added whenever its line merely moved, got reindented, or the file's line endings changed, and moving and reindenting lines is what a refactor *is*. Comparing per-R-id occurrence counts against `HEAD:./<file>` and emitting only the surplus is stable under all of it. Verified across nine shapes: moved, reindented, CRLF-rewritten, added-then-reverted and out-of-scope all read `inherited only`; appended, second-copy, untracked and already-staged read `fresh`.

- **A filename with glob metacharacters pulled evidence from a different file.** `.reviewed-files` entries were handed to git as pathspecs, so a scoped `tests/a[1]_test.cs` resolved `tests/a1_test.cs` — a criterion reported `fresh(1)` on a marker sitting in a file the task never touched, while the scoped file had none. Pathspecs are `:(literal)` now.

- **Staging your own work no longer erases it.** `.reviewed-files` is built from `git diff --name-only HEAD`, which includes the index, so a builder that `git add`s mid-run stays in scope — but nothing asserted the freshness side survived staging, and one plausible mutation (`git diff` without `HEAD`) passed every check. It has its own check now.

- **Still report-only.** The exit code is unchanged in every path, verified old-vs-new across seven shapes. What changes is that the number now means what it says.

**What this does NOT fix, stated because the last release overstated its own reach:** a file the task RENAMES has no blob at its new path, so its inherited markers still read fresh; a marker added to a file that was already dirty when the spec was signed reads fresh (`.task-baseline` stores a hash written without `-w`, so the pre-task blob is not in the object store); and `.reviewed-files` can hold git-quoted paths for non-ASCII names, which are skipped — that one can *under*-report genuinely fresh evidence, and the fix belongs where the list is written, not here.

**The root is still untouched and worth naming:** a marker carries only `R[0-9]+`, and R-ids restart at R1 in every spec, so `@trace R1` is ambiguous by construction. Every fix at this layer is a better approximation of a question the marker format cannot answer exactly. A stable suffix would end it; cleaning markers by hand would not.

An independent audit found the glob defect, the staging gap and four overstated claims, and reproduced each by execution before it was accepted. Every mechanism has a mutation that flips exactly its own checks — except `:(literal)`, which flips none in isolation because the multiset path no longer uses a pathspec to count; it is kept as defence and that is said rather than claimed as covered.

Suite 1190 → 1195; `test-system` 36/0.

## v7.0.6 — 2026-07-29

**The trace gate has been passing for months without measuring anything.** R-ids restart at R1 in every spec, so a marker written for an older task satisfies today's criterion of the same number. Counted on PLAZMA: **1429 `@trace R1` markers across 755 files**, against a commit touching two. Every criterion of every new spec resolves against inherited markers — the gate cannot fail no matter what the task does or omits. That is not a strict check passing; it is a dead one wearing a green tick.

It also explains two findings that looked separate. The supervisor's case on 2026-07-27 — two untracked test files, the only proof of an accepted finding, and every gate green — was this. So was the migration lesson two days later: `EnsureCreatedAsync` builds the schema in every Testcontainers fixture, so no test ever executes a migration, while trace stayed green on markers from previous tasks. One root, two symptoms.

- **Coverage now says whose evidence it counted.** `.reviewed-files` is already exactly "files this task touched", content-aware since v6.37 — traces are counted separately inside it, and each criterion is labelled `fresh(N)` or `inherited only`, with a summary line stating how many are green on inherited markers alone.

- **Reported, not enforced.** A criterion legitimately covered by an untouched existing test must not start failing runs, so the exit code is unchanged. The numbers come first and the gate decision after a rollout window — the same staged approach as the regression-surface gate in v6.17. What this does remove is the false confidence: a run where every criterion is `inherited only` now says so out loud.

- **The 4th field nearly repeated an old bug.** `pipeline-report` parsed the `TRACE:` line with exactly three variables, so the new count would have been absorbed into the missing-ids field — the same absorption that corrupted the metrics columns in v6.30. Sink added, and a check asserts the line stays parseable.

Not fixed, and worth stating: `verify-trace` still knows nothing about migrations. For that class the rule stays human — a green suite does not prove DDL when the schema under test was never built by a migration.

Suite 1176 → 1185.

## v7.0.5 — 2026-07-28

**Two v7.0.4 pipelines ran on a real project, and the guards that started enforcing in v7.0 produced eighteen blocks between them. Three were false, and the supervisor found a gap no gate could see.**

- **A lambda arrow is not a redirection.** `grep -rn "RuleFor(x => x.Value)" --include=*.cs src/` was refused as an out-of-scope write, because `=>` contains `>` and the redirect scan extracted `x.Value)` as a "target" — a read-only search, blocked twice in one run, on any codebase with lambdas. Arrows are stripped before the scan now. The narrow fix beats teaching the regex about quoting: removing quoted spans would also erase the target in `echo x > "/tmp/out.txt"`, turning a false block into a miss. A redirect that follows an arrow in the same command still blocks.

- **The session scratchpad is a sanctioned write target.** Five blocks of the shape `dotnet test … -v q > <scratchpad>/x.log` — the directory Claude Code hands the session and instructs the agent to use. Refusing it protects nothing; it pushes build output into the repo. The exemption requires BOTH a `claude-<uid>` temp root AND a `scratchpad` segment, so `/tmp/out.txt` and `/tmp/scratchpad/evil.txt` still block.

- **Agent memory is writable again.** Four blocks on `.claude/agent-memory/<agent>/*.md`, the directory that exists so an agent can carry a lesson between dispatches. It is not code and no code scope covers it; it only appeared to work for years because per-agent frontmatter hooks never fired. The rest of `.claude/` — settings, agent definitions — stays protected.

- **Evidence this run produced must reach the commit.** Builder cycle 4 added two test files, both untracked, and they were the only proof of an accepted supervisor finding. Every gate stayed green: `verify-trace` asks whether an R-id has coverage *anywhere*, and older tests satisfied both; the stage-completeness warn filters by builder scope, and the tests sat under `tests/` while the builder was scoped to `src/`. `pipeline-gate` now BLOCKS when an unstaged or untracked file carries a `@trace` for an R-id this spec declares — the one question that matters, independent of scope and of who wrote the file. Unrelated untracked files, foreign R-ids and unmarked files do not block; recovery is one `git add` and the message names each file with the R-ids it claims.

**Three of the four mechanisms had no test until the mutation run said so.** Removing the agent-memory exemption and the scratchpad allowance both left the suite green — the code worked and nothing was guarding it. §129 now asserts each exemption exists *and* stays narrow. That is the third time in two days the same rule collected: `test-system` measured its own mistake, `verify-trace` measures the wrong question, and these two were not measured at all.

Suite 1170 → 1176.

## v7.0.4 — 2026-07-27

**An outside review pointed at a test nobody runs; underneath it was a real guard bug.** `test-system` — a script whose own header says "run before every push" — sat at 27 PASS / 9 FAIL on a fresh clone for six weeks and was not in CI. Eight of those nine failures were the test's own fault. The ninth was not.

- **`guard-scope` false-blocked the first file in a scoped directory that did not exist yet.** On macOS `realpath` resolves nothing for a file that is not on disk, and the fallback (`cd "$(dirname)" && pwd -P`) needs the PARENT to exist — so writing `src/foo.cs` before `src/` existed left `ABS_PATH` logical while `PROJ_CANON` was physical (`/tmp` vs `/private/tmp`), the prefix strip failed, and a file squarely inside scope was rejected as "outside the project". An agent scoped to `tests/` could not create the first test file. The normaliser now canonicalises the deepest ancestor that exists and re-attaches the missing tail. Same class as the v6.37.1 symlink fix, and the direction of risk is identical: it removes false blocks and opens nothing — proven on a 9-case matrix where traversal, sibling-prefix (`src-evil/` under `src`), out-of-scope and file-as-scope collisions all still block.

- **`test-system` was measuring its own mistakes.** Its guard helper piped CC hook JSON at `bin/core/<guard>`, whose contract is `--command`/`--file-path` arguments — the JSON payload is the ADAPTER's protocol. The guards received nothing, exited 0, and six checks read that as "enforcement is broken" while the same guards were blocking in production. Separately, the plan fixture carried no `**Implements:**` header on any section, and the plan-spec gate has been strict since v6.8.1, so the spec never advanced and three more checks failed downstream. Both fixed: 27/9 → 36/0.

- **`test-system` is now in CI.** That is the actual lesson. A second E2E surface that nobody runs does not decay into a missing test, it decays into a lying one — and it hid a live defect under eight false alarms for six weeks.

- **The README no longer claims "No bypass from within Claude Code".** It states the threat model instead: APD defends against *drift*, not *intent*. Whoever runs the session owns the machine — `.apd/config` can be deleted, the plugin toggled off, a guard edited. APD makes those moves deliberate and auditable (`apd toggle off` mid-pipeline is itself blocked without a written reason) but cannot make them impossible. The enforcement table reads as "the natural shortcut is closed", not "the door is welded".

Suite 1167 → 1170; `test-system` 27/9 → 36/0, both green in CI. Each fix has a mutation that flips exactly its own checks — removing the scope branch fails one check, and pointing the test helper back at `bin/core` reproduces the original 27/9 verbatim.

## v7.0.3 — 2026-07-26

**Three checks that reported a project healthy while it was not, found by running v7.0.2 on a real project the day it shipped.** Bambi declared profile `cruise`, and: 7 of 9 agents sat on stale models, the supervisor on a model no profile names, and `workflow.md` was 103 lines behind — still instructing the orchestrator to raise `maxTurns`, a field v6.31 removed after a controlled test proved CC ignores it. `apd audit-drift` said CLEAN. Every mechanical check agreed.

- **`audit-drift` dimension C was one-way.** It asked "the framework has this marker, does the project?" and never the reverse, so a project carrying a section the framework had DELETED passed — the more dangerous half, because the orchestrator then follows retracted instructions as if they were current. When every marker is present, dim C now byte-compares against the shipped `rules/workflow.md` (a plain `cp` with zero placeholders, so byte-equality is the whole contract) and reports the changed-line count. Detection only: the automatic refresh stays marker-based, because a byte difference is frequently content `apd-setup` itself told the project to write, and the backup slot is first-wins — auto-overwriting would destroy every edit after the first, unbacked, and silently under Codex.

- **The permissions merge kept its own list of four sentinels.** If all four matched, the merge was skipped — so each time the required list grew, existing projects never received the new entries. It failed this way twice: the v6.10 deny expansion (patched in v6.16.1 by adding a deny sentinel) and again from the pre-v6.7 trio to seven pipeline files, which is why `.guide-marker`, `.adversarial-rationale.md` and both supervision files never arrived on Bambi — on exactly the paths APD promises to pre-approve so the gates it MANDATES do not prompt. The probe is gone; the merge computes the result and writes only when it differs. No second list to fall behind.

- **`/apd-setup` gained step 5c: reconcile the project 1:1, by asking.** Models against the declared profile, `workflow.md`/config/permissions via `audit-drift`, agent frontmatter against the shipped template, and fields the framework no longer ships. One report, one question, full alignment recommended — never a subset, because a half-aligned project then reports IN SYNC for a state nobody chose. Declining is a valid end state. Where references collide the authority is named rather than guessed: `model-profiles.conf` owns `model`/`effort` (a missing row means "this profile does not mention that role", never "reset to the default row", so a `cruise` builder is not dragged down to the template pin), the template owns structural fields, `scope` stays project-specific. `apd-init` is unchanged here by design — it reports who owns a model, not whether the value is right.

**The pre-release audit earned its keep for the fifth time, and the finding was mine.** Reserving `exit 1` for "nothing changed" collided with CPython, which exits 1 on any uncaught exception — and that call discards stderr. A truncated or conflict-marked `settings.json` therefore reported a green "permissions (pipeline + apd commands)" while applying nothing: v7.0.3 would have re-created the bug it was written to fix, on the projects that needed it, and called them healthy. No-change is `exit 3` now, 127 stays "python3 missing", and anything else warns with the command to diagnose it. The audit also caught two of the new checks passing on a deliberately broken mechanism (both greped a message instead of asserting state) and a 3-line window that guarded one of three `_profile_owns` branches — that one, once widened, immediately flagged a branch that turned out to be restoring a profile pin rather than overriding it.

Suite 1149 → 1167. Every mechanism has a mutation that flips exactly its own checks.

## v7.0.2 — 2026-07-26

**The second layer of the same problem: the scripts now PARSE under the bash macOS ships, and two of them still behaved differently under it.** v7.0.1 fixed the parse error; `macos-latest` came back with four failures that no local run had ever produced, because every local run has used Homebrew bash 5.

- **Spec-blindness failed OPEN on every stock Mac.** The path normaliser collapsed `/./` and `//` with `${p//\/.\//\/}` — and bash 5 strips the backslash from `\/` in a REPLACEMENT while bash 3.2 keeps it. So `.apd/./pipeline/spec-card.md` normalised to `.apd\/pipeline/spec-card.md`, no comparison matched, and the adversarial reviewer could read the spec card through any path spelled with a `/./` or a doubled slash. Measured side by side on both interpreters. The replacement is a bare slash now.

- **`guard-file-edit` aborted before it guarded anything.** It passed `"${FILE_PATHS[@]}"` to python, and on an EMPTY array that is an unbound-variable error under `set -u` in bash 3.2 (bash 4.4 made it expand to nothing). An `apply_patch` carries no `--file-path`, so the array is empty in the normal case: the guard died, and the CI signature is what makes this class dangerous rather than merely broken — **both ALLOW checks failed and the BLOCK check PASSED, for the wrong reason.** All 29 bare array expansions under `set -u` across the codebase are now the empty-safe form.

- **§122 gained both checks, and the suite is now run under both interpreters.** Parse every shipped script with `/bin/bash` on Darwin; flag any heredoc nested in a command substitution; flag any bare `"${arr[@]}"` under `set -u` (platform-independent — the defect is in the text). Red-green on each. Locally the whole suite is now driven with a bash 3.2 first on PATH, which reproduces the runner exactly and turned a 12-minute CI round trip into a 4-minute one.

Suite 1148 → 1149, and green under bash 3.2 as well as 5.

## v7.0.1 — 2026-07-26

**What the first CI run said, an hour after v7.0.0 was pushed.** Both Linux legs passed — `ubuntu-latest` and `ubuntu-24.04-arm`, the run that motivated adding the ARM leg. `macos-latest` failed. That is not an outcome anyone predicts on a framework developed on macOS, and the reason is worth stating plainly.

- **`install-codex-config` could not be parsed by the bash macOS actually ships.** Six sites wrote `STATUS="$(` newline `python3 - … <<'PY' … PY )"`, and bash 3.2 cannot handle a heredoc nested inside a command substitution: it hunts the closing paren through the heredoc body, Python's parentheses supply one first, and the file dies with a syntax error a thousand lines later — at an innocent `echo "… change(s) written."`. macOS has shipped `/bin/bash` 3.2.57 since 2007 and will not ship a newer one, so **the Codex installer never worked on a stock macOS**; it worked for anyone whose `bash` resolves to Homebrew 5. Every APD script says `#!/bin/bash`, and hooks wired as `"command": "bash"` resolve through PATH, which is why the maintainer's machine has been running a different interpreter than a plain user's for as long as this has existed. All six sites now redirect the heredoc to a file and read the status back; `codex-doctor` carried the same construct — it happened to parse, which is worse, and it is fixed too.

- **§122 makes the class mechanical.** On Darwin the suite now parses every shipped script with `/bin/bash` itself, and separately flags any heredoc nested inside a command substitution before it becomes a syntax error. Red-green: a probe script using `;;&` (bash 4+) flips exactly the first check; the second flipped for real on `codex-doctor` when it was written.

- **The portability CI job tested nothing and reported failure.** GitHub runs `run:` blocks under `bash -e`, so the first `check` — whose whole point is that the guard exits 2 — aborted the step before a single assertion printed. Both platforms failed with "Process completed with exit code 2" and zero `ok` lines. The exit code is captured with an `if` now, which is the only form that survives `-e`.

Suite 1146 → 1148 on macOS, unchanged on Linux.

## v7.0.0 — 2026-07-26

**A major because of what changes on upgrade, not because of how much changed.** Two guards — `guard-scope` and `guard-secrets` — had never executed on Claude Code at all: they were wired to per-agent frontmatter hooks, and those do not fire (measured on CC 2.1.220, both schema forms, against a session-level control that fired and blocked). Agent write scope was therefore unenforced on CC, and the secrets guard never ran. They run now, session-level, which means an upgrade can surface blocks on paths that were silently unguarded before — including a writable agent whose scope cannot be resolved, which now fails closed. Add to that the three deprecations promised for this major, and an adversarial layer that no longer switches itself off when its agent file is missing.

**Migration.** Nothing to do for most projects: the next session-start `apd-init` re-pins models, widens the permission allow list, and inserts the builder charter. Two things are worth checking first. Run `apd doctor` — it now FAILs when an agent declares Write/Edit but no scope the resolver can read, which is the one condition that will stop a builder on its first write. And if a project carries `adversarial: max_defects=N`, the field is dead: the spec advance says so once and continues.



Applies the standing rule — a test that cannot go red proves nothing — retroactively. Each mechanism was neutered in a throwaway copy of the repo and the full suite re-run; anything that stayed green had no proof. Both E2E surfaces were probed, since `verify-apd` is inert in the framework repo (`APD_ACTIVE=false`) and needs an installed-project fixture.

**Findings.** Of 13 guards, 5 had proof. Of 18 log_block gates, 12. Of the remaining 34 exit sites in `pipeline-advance`, 9. `stall-watch` had none — its 7 assertions were all greps. The sharpest case: `guard-pipeline-state` was named in 20 assertions and executed in exactly one, which matched the hint TEXT and never the exit code, so a guard that had stopped blocking still passed a check called "→ BLOCK".

**Tests added** (`test-codex-adapter` 920 → 983): §104 guard BLOCK+ALLOW exit codes incl. the `guard-permission-denied` logger, §105 `verify-plan-spec` executed with its ALLOW directions, §52 L–P rationale field/status consistency and `max_defects`, §106 forged `.done` files and the frozen spec, §97 stall-watch lifecycle run rather than grepped, §107 pipeline lock, §108 phase ordering, §109 sub-gate translation, §110 remaining preconditions. `:6862` now asserts exit 2 as well as the hint.

### Removed — BREAKING

Three deprecations that were promised for this major, removed on schedule. None of them takes anything off the enforcement floor: each was a second, weaker lever over behaviour another gate already governs, and the suite proves the survivor still fires (`wholesale dismissal still blocks with max_defects gone`).

- **`adversarial: max_defects=N` is gone** (deprecated v6.9). It capped how many findings could be dismissed. The rationale gate covers the same misuse and covers it better — a count cap is satisfied by dismissing *fewer* findings without justifying any of them, while the rationale gate demands a reason for each, reconciles the counts against the summary, and hard-blocks 100%-orchestrator-dismiss. The field was also gameable in the other direction: `max_defects=0` to look strict, raised when the run hit it, which is what forced the v6.3 immutability snapshot and produced the v6.8.1 cascade (3 guard blocks and 2 resets in one 33-minute run). That snapshot (`.spec-max-defects-history`) goes with it; `.spec-hash` still freezes the card against direct edits. **A spec that still carries the line is not blocked** — the field is dead, not dangerous — but the spec advance says so once and logs `max-defects-removed`, because a reader who believes a cap is in force when nothing enforces it is worse off than one who knows there is none.

- **The `--skip-brainstorm` shim is gone** (the flag itself went in v6.15). The shim existed to give a stale `workflow.md` a specific message instead of an obscure failure; that window has passed. The flag is now an ordinary unrecognised argument, and the outcome is unchanged where it matters: the spec advance still requires `.guide-marker` unconditionally, so passing it yields the guide-marker BLOCK — the actionable message, rather than one about a flag that no longer exists.

- **`.brainstorm-marker` is no longer writable** through the guards. It was kept on the allowlists through the v6.15 upgrade window so a task mid-flight at the switch could still write its marker; nothing has written one since. The reset wipe keeps it as hygiene for files left behind by pre-v6.15 runs.

**Test surface dropped 1108 → 1071**, which is the point rather than a regression: 539 lines of assertions existed to protect the removed mechanisms, including a test that literally encoded the promise (`verifier gate appears prematurely removed (should stay until v7.0)`). What replaced them is smaller and sharper — most importantly the pair that separates *cleanup* from *loosening*: a stale `max_defects=1` no longer gates D=3, **and** the same three findings dismissed by the orchestrator instead still block.

### Added

- **`.apd/lessons.md` — the pipeline now keeps the class, not just the fix.** APD enforced the *finding* and dropped the *generalization*. An accepted adversarial finding produced a fix in code and nothing else: the class it belonged to left with the run, and the next task met the same shape from scratch. `adversarial-rationale-archive.md` has accumulated every finding and disposition since v6.13 and nothing ever read it back — the framework was producing knowledge and discarding it.

  `apd pipeline lesson "<rule as a class>" "<what it cost>"` appends to `.apd/lessons.md`: runtime-neutral (one path on CC and Codex), outside `pipeline/` so no reset wipes it, and trackable in git because it is team knowledge rather than session state. A mandatory source keeps each line traceable to something the project actually paid for; a 20-character floor on both fields keeps out rules nobody who was absent could apply; an exact-duplicate rule is refused, because a file that repeats itself is the noise this must not become. Read back with `apd pipeline show lessons`, logged as `INFO|lesson-recorded`.

  **Deliberately not auto-distilled from the archive.** A machine summary of every past finding becomes noise that every builder then carries in its system prompt, and noise there is worse than silence — so it takes a decision, at the one moment the decision is cheap. `/apd-finish` now asks, in both mirrors, whether an accepted finding generalizes, and warns past ~20 entries that a file gets skimmed rather than read.

  **The half that makes it education rather than an archive:** the builder charter tells builders to read `.apd/lessons.md` before they start, and it is step 1 of the builder workflow. A recorded class then arrives automatically on every future dispatch instead of waiting for someone to go looking. §117 asserts both halves — the command's validation and durability across a reset, and the fact that something routes the file to a builder at all.

- **A builder charter — the role that writes the code was the only one nobody taught.** Guards are mechanics; the average comes from education, and APD had that backwards by role. The orchestrator gets a mandatory operating manual it cannot advance without. The supervisor gets a four-question charter. The adversarial reviewer gets a template that explains its own blindness. The agent that actually produces the code got a FORBIDDEN list and a scope path — the least-educated role and the most consequential one.

  The charter carries only what nothing else tells a builder. **Who reads the diff after it stops:** a contextual reviewer, an adversarial reviewer that *cannot see the spec, the plan or any statement of intent*, and a supervisor judging the final post-fix diff. That one fact changes behaviour — code defensible only once you know the intent will draw findings, and "the spec asked for it" is not available as an answer to a reader who cannot see the spec. **Where the bar rises:** two or more of irreversible side effect / atomicity across an unguaranteed boundary / concurrency over shared state / state accumulating over time, because there a defect lives in the composition of the steps rather than at a line you can read — so an executed proof replaces an opinion, a test that FAILS before the change and passes after, one per error branch, written in the same step as the fix. **What the spec puts on it:** the regression surface with its `**Cover:**` items is the builder's obligation, not the reviewer's. **That scope is a boundary:** if the work needs a file outside it, say so and stop — routing the same write through a shell command is the move the guard exists to catch. **And that a repeated shape is reported, not fixed** — quietly widening the diff breaks the scope and the reviewer's baseline at once.

  Builder agents are project-authored (their scope is the project's), so `apd-init` cannot regenerate them from the template. It inserts the block once, keyed on the machine marker `<!-- apd:builder-charter -->` rather than on prose, into agents that can WRITE only — the read-only roles carry their own contracts and would be diluted by this one. Existing projects self-heal on the next session-start. §116 proves each half by its own mutation: dropping the insert flips three checks, and dropping the writable-only filter flips exactly the one asserting read-only agents are left alone — the assertion that is vacuous under the first mutation and only discriminates under the second.

- **`guard-spec-blind` — the adversarial reviewer's blindness is now enforced, not merely intended.** The role's whole value is positional: it judges the diff without knowing the intent behind it. That was a claim. The template never mentions the spec, but the agent carries `Read, Glob, Grep, Bash`, its `Read` hook is `guard-secrets` (env files and keys) and `guard-pipeline-state` is `Write|Edit`. Measured on a fixture, every channel returned exit 0 for `cat .apd/pipeline/spec-card.md` — and reading the spec is the most natural thing an agent does when it wants to understand a task, so this was default behaviour, not a hypothetical attack.

  The guard blinds the whole `.apd/pipeline/` directory and the APD memory directory — a previous pass's rationale contaminates a fresh look as much as the spec does, and `adversarial-rationale-archive.md` carries every earlier run's triage. It also closes the sanctioned read paths (`apd pipeline show`, `apd report`), which print the same content through a different door. **One exception:** `.apd/pipeline/.reviewed-files` stays readable — it IS the review scope and the template instructs the agent to read it; blinding it would break the role the guard exists to protect.

  Two channels, because one matcher cannot cover both: a path matcher has nothing to match in a Bash command string. The path channel canonicalizes (so a traversal onto the spec is caught) and fails closed on anything it cannot resolve; the Bash channel scans tokens with globbing disabled, so `cat .apd/pipeline/*` is caught even though no blinded filename appears in it.

  **Caller identity comes from the payload.** The obvious home for a per-role guard is the agent's own frontmatter `hooks:` block — but that block never executes (see the next entry), so mounting it there would have been decoration. The guard runs session-level for every caller and exits immediately unless the payload's `agent_type` is the adversarial reviewer. The orchestrator (which has no `agent_type`), the builders, the reviewer and the supervisor all pass through — blinding any of them would deadlock the pipeline. Opt-out `APD_SKIP_SPEC_BLIND_GUARD=1`. **CC-only, inert under Codex** — the Codex payload carries no equivalent role tag on tool calls, and a blanket hook would blind the orchestrator; declaring that plainly follows the v6.33 supervision precedent rather than shipping a false claim.

  Installed projects self-heal: `apd-init` treats a missing `guard-spec-blind` as a stale-agent content marker and refreshes from template — preserving a profile-managed `model:`/`effort:`, since a blind refresh would have silently reverted a `burn` or `eco` project to the template default (the v6.16.1 no-revert contract, which every new marker re-breaks).

- **Agent write-scope and the secrets guard are enforced again — they had never run on CC.** Building the guard above surfaced the reason its first wiring would have been inert: **per-agent frontmatter `hooks:` blocks do not fire.** Measured on CC 2.1.220 — a logging hook declared there never ran, in either schema form, while the identical hook in `settings.json` fired and blocked; the hook script works standalone and the subagent genuinely ran, so neither is the explanation.

  `guard-scope` (carrying each agent's `{{SCOPE_PATHS}}`) and `guard-secrets` appear nowhere in `hooks/hooks.json` — frontmatter was their only wiring. So on CC, **an agent's write scope was never enforced and the secrets guard never executed**. `guard-bash-scope` was wired session-level but without scope paths, so it enforced the protected paths (pipeline state, plugin cache) and nothing agent-specific. Codex was the better-protected runtime throughout: its writes go through `apd_guard_write` → `bin/core/guard-scope`, the path hardened in v6.37.0.

  Fixed by moving enforcement to `hooks/hooks.json` and identifying the caller from the payload, which carries `agent_type` and `agent_id` for tool calls made inside a subagent and neither for the orchestrator's own. New `bin/lib/agent-scope.sh` resolves the declared scope from the agent REGISTRY — YAML `scope:` first, then the `guard-scope` hook command — never from caller arguments, so an agent cannot widen its own scope (the rule `apd_guard_write` already applied). A readonly agent blocks outright; a writable agent with no declared scope blocks fail-closed; an agent outside the APD registry is left alone, because users run their own subagents in APD projects. The bash side deliberately does NOT fail closed on a missing scope — read-only roles legitimately run `git diff`.

  The frontmatter hook command keeps its role as the scope DECLARATION; only enforcement moved.

  **This is a real behaviour change, not a refactor:** projects will now see out-of-scope writes blocked where they silently succeeded before. That restores the floor rather than raising it.

  Live-verified through real CC with the discriminating pair, from inside a subagent: an in-scope write succeeded, an out-of-scope write was blocked (`BLOCKED: File outside/evil.txt is outside the allowed scope. Allowed paths: src/`). The pair matters — the first attempt blocked the out-of-scope write for the wrong reason (the resolver died under `set -e` on a grep that simply found nothing, yielding an empty scope and blocking everything), and only an in-scope ALLOW could tell the two apart.

  Tests: §111 spec-blind (34 checks) + §112 the restored layer (20), **983 → 1038**, exit codes rather than messages, ALLOW directions covered, and the resolver exercised under the same `set -euo pipefail` its callers use. Mutation-proven: reintroducing the `set -e` bug flips 3 checks, removing the `hooks.json` wiring flips the reachability check, disabling fail-closed flips 1, and skipping the `agent_type` resolution flips all 4 blocking checks.

- **`apd report turns` now reports the SERVED model per agent, and warns when one agent ran under several.** A profile sets what an agent should run; only the transcript records what it actually got. Measured on this corpus: agents pinned to the bare alias `opus` were served `claude-opus-4-8` through 2026-07-23 and `claude-opus-5` from 2026-07-25 — same config, different model, nothing recorded anywhere. The per-run metrics row already carried a `model` column, but that is the ORCHESTRATOR's model; profiles set the AGENTS' models, so the telemetry recorded the one model that could not answer the question. Turn and duration comparisons across such a window are unsound, and the report now says so instead of averaging silently.

- **Opus 5 is introduced explicitly, and every model APD ships or repairs is pinned to a full id.** `model-profiles.conf` moved `cruise|default` and `burn|adversarial` from `opus` to `claude-opus-5`; the CC agent templates (reviewer, generic builder, adversarial, the three .NET stack builders) moved off `opus`/`sonnet` to `claude-opus-5`/`claude-sonnet-5`.

  The important one was `apd-init`, which REPAIRED agents back to a bare alias on every run — that is how a project stays pinned to "whatever opus means today" across re-inits, and it was locked in by a test that required the alias. Measured on this corpus: agents carrying `model: opus` were served `claude-opus-4-8` through 2026-07-23 and `claude-opus-5` from 2026-07-25, with no config change and nothing recorded anywhere; over the same boundary the median completed run went from 63 to 104 minutes. Nobody chose that, and no APD artefact could show it.

  Existing projects re-pin on their next session-start init. Three static checks now fail on any bare alias — in the conf, in a shipped template, or written back by `apd-init` — because pinning once without a guard just defers the next silent move. Codex templates keep the gpt-* namespace, untouched.

- **Profiles after Opus 5: two rule changes, not just new values.** Full record in `docs/plans/v7.0-profiles-after-opus-5.md`.

  **Precedence.** A missing role row means "this profile does not mention that role", so the agent keeps its template pin — never "reset to the default row". Only `supervisor` behaved this way; `reviewer` fell back to `default`, which silently stripped `code-reviewer` off its template `effort: max` the moment any profile was applied. A profile default overriding a deliberate template value is backwards, and the trap would have repeated for every role added later. Unnamed agents still take `default`, otherwise "leave it alone" turns profiles into no-ops — both halves are tested.

  **Topology.** Every profile now carries a supervisor row, so row presence no longer doubles as supervision on/off. While it did (eco only), eco and burn were not one pipeline at two prices but two different pipelines: cross-profile telemetry was not comparable, and drift analysis could not separate "worse because the model is cheaper" from "worse because a layer never ran". An off switch, if it is ever needed, has to be explicit.

  **Fable leaves the agents.** Measured across the corpus: fable builder $71.80/dispatch, opus-5 $41.27, sonnet-5 $18.78 — the burn default was the most expensive line in the table, and the vendor puts Opus 5 at max within 0.5% of Fable's peak CursorBench score at half the cost per task, at identical per-token pricing. Fable stays on-demand and as an orchestrator choice. Note the supervisor was NOT the expensive item it was assumed to be ($20.48, one focused pass) — the topology fix is about comparability, not cost.

  Cost of the two rule changes: an eco run goes from roughly $152 to roughly $200, stated up front rather than discovered later. The effort values remain the least evidenced part of the table — `cruise` and `eco` at `high` vs `xhigh`, and what Opus 5 at `max` costs per task, are all open and measurable only through runs.

- **The portability guard is symmetric, and CI finally runs on Linux.** `guard-bash-portability` shipped Darwin-only: it protected macOS users from GNU-isms and was inert on Linux. That is the wrong way round for a framework developed on macOS — a BSD-ism reaches a Linux user unchallenged, while the reverse is caught the moment it is typed. The Linux direction now blocks `sed -i ""`, `stat -f`, `date -v`/`-j`/`-r <epoch>`, `tail -r`, `md5`, `base64 -D`, `sysctl hw.*` and `find -E`, each naming the GNU equivalent.

  The two that matter most do not fail loudly, they lie: on GNU `sed -i ""` consumes the empty string as the SCRIPT, so the command exits 0 and the file is unchanged; `stat -f` means `--file-system`, so it exits 0 and returns the wrong data. Everything else at least errors.

  The framework's own 77 scripts were audited in both directions and came out clean — every `stat`/`date` call already carries a BSD-first, GNU-fallback chain, and the one `tac` vs `tail -r` spot is explicitly commented. But **nothing had ever executed them on Linux**: there was no CI at all, while `CLAUDE.md` listed "CI | GitHub Actions" in the stack table. `.github/workflows/test.yml` now runs the full suite on `macos-latest` and `ubuntu-latest` (`fail-fast: false` — when one platform breaks, the other's result is the more interesting half), plus a job that drives BOTH guard directions from BOTH hosts, since a host only proves its own side natively. The `CLAUDE.md` row now says what actually runs.

  Caveat stated rather than discovered: the suite has never executed on Linux, so the first workflow run is the verification, not a formality.

  Tests: 9 BSD-isms blocked, 9 GNU forms passed, and one symmetry check — `sed -i ""` must be ALLOWED on darwin and BLOCKED on linux, since a check that looks at one side cannot tell a symmetric guard from one that is simply strict everywhere. The block first shipped green against a torn-down fixture (`APD_PROJECT_DIR` pointing at a deleted directory makes the guard resolve `APD_ACTIVE=false` and exit 0, so every assertion passed against nothing); it now owns its fixture and opens with a liveness check that fails if the guard is inert.

### Fixed

- **Two `apd-audit` checks pushed projects backwards.** The skill that exists to catch drift carried drift, and twice it was drift with a direction: it required builders to be `sonnet` and the reviewer `opus`, so auditing a correctly pinned project would have walked it back to the bare aliases this release removed everywhere else; and it demanded a `Write(...)` permission twin alongside `Edit(...)`, which CC 2.1.208 ignores and `apd-init` strips on every run — audit and init would have undone each other on each session-start. It also flagged `memory: project` as universally required, inverting the `memory: none` contract that makes the adversarial reviewer and the supervisor worth dispatching, named `bin/core/` for hook paths that live under `bin/adapter/cc/`, listed four workflow markers where the script checks six, pointed the mandatory-skills table at brainstorm rather than the guide, and never checked that the adversarial and supervisor agents exist at all — omitting the file whose absence disabled the layer.

- **`apd-toggle` walked the user into a block it never mentioned.** Its description invites use when someone "hit a guard block they want to bypass"; since v6.29 that exact move exits 2 with `toggle-off-active-pipeline`, and the sanctioned routes — `spinoff-finding`, `raise-cap`, `reset` — were named nowhere in the skill.

- **`apd-finish` told CC to push to `origin`.** v6.33 shipped `git-remote-resolve` precisely so the remote is never assumed, and updated the Codex mirror; the CC mirror kept three hardcoded `git push -u origin` lines. `apd-profile` still described supervision as an eco-only layer and did not state that a profile owns only the roles it names. `apd-brainstorm` — in all three of its mirrors — taught a free-form `Regression surface:` while `verify-regression-surface` parses `- RS<N>:` + `**Cover:**`, so a spec the skill was satisfied with failed at the builder advance: producer and gate agreed on the content and disagreed on the shape.

- **The adversarial layer went off in silence when its agent definition was missing.** The reviewer step wrote `.adversarial-pending` only when an `adversarial-reviewer` definition existed, and every verifier adversarial check keys on that marker. So with no definition there was no marker, no requirement, and no complaint: measured as a discriminating pair — with the definition present the verifier BLOCKED on the missing pass; with it absent the same pipeline created `verifier.done` carrying zero findings, no rationale, no BLOCK and no audit entry.

  Two things made it reachable rather than theoretical. `.claude/agents/` is covered by no guard, so `rm` was a one-command, unlogged bypass of the floor. And a project sits in exactly that state after a first `apd-init`, which scaffolds no agents — the second run does, which is why `/apd-setup` (it runs both scripts) never exposed it. Three fixtures in the suite were themselves relying on the hole to advance their reviewer, which is the measure of how invisible it was.

  The requirement no longer depends on the file existing. A missing definition is a setup fault, not an opt-out: the reviewer advance BLOCKs with `adversarial-agent-missing`, decided BEFORE `create_done` so a block does not leave the phase half-advanced. The verifier asks the same question again (`adversarial-unaccounted`), because the definition can be removed after the reviewer signs off and the reviewer-side check cannot see that. `adversarial: skip` at ≤2 R-criteria remains the only sanctioned way past, now evaluated by one shared `_adversarial_opt_out_ok()` rather than duplicated. §115 covers both sites and — the part that matters — includes the negative controls: a valid Lean opt-out must still advance and still reach `verifier.done`, or "closes the hole" would be indistinguishable from "blocks every small task". Red-green: neutering the reviewer check flips exactly its two assertions, the verifier check exactly its two.

  `pipeline-doctor` was the one diagnostic that could have caught this, and it stated the inverse — `warn "No adversarial-reviewer agent — Full pipeline adversarial dispatch will BLOCK"` while nothing blocked at all. It now fails, with a message that matches the measured behaviour.

- **`apd-setup` generated project agents with bare model aliases.** `reference/agent-templates.md` specified `model | sonnet` for builders and `model | opus` for the reviewer, and its generation rule says to build agents from that table rather than copy the templates — so the aliases won over the pinned template ids. This release pinned every model id across the conf, the shipped templates and `apd-init` repair, and guarded all three with tests; the sweep missed the generator that writes agents into real projects, which is the path that mattered most. Both are now full ids. The same file also named the wrong hook prefix (`bin/core/` instead of the `bin/adapter/cc/` shims) and did not say that the hook block is DATA — per-agent hooks never fire, but `agent-scope.sh` reads the `guard-scope` command out of that block to resolve an agent's writable scope, so a wrong SCOPE_PATHS list there is a real enforcement defect rather than a cosmetic one.

- **`apd-init` pre-approved three of the seven pipeline files the framework mandates writing.** The `settings.json` allow list carried `spec-card.md`, `implementation-plan.md` and `.adversarial-summary` — the pre-v6.7 set — while `guard-pipeline-state` has long allowed `.adversarial-rationale.md`, `.guide-marker` and the two supervision files. Those are not optional extras: the rationale is hard-gated at the verifier and `.guide-marker` is hard-gated at the spec advance, so the framework required writes it had never pre-approved. Now all seven, Edit-only.

- **A declared model profile was treated as ownership of every role.** `apd-init` skipped its model check whenever `MODEL_PROFILE` was set, on the assumption that `apd profile` owned the value. Since this release removed the `default` fallback for named roles, a conf with no `reviewer` row leaves `code-reviewer` alone — so init deferred to the profile, the profile ignored the role, and nothing checked it. Init still does not rewrite (reverting a hand-picked model on every session-start is the footgun v6.16.1 removed) but now says which case it is: managed by the profile, on the template pin, or unowned and drifted. `apd-init` also announced the supervisor as "required by eco profile", one release after every profile gained a supervisor row, and `reference/init-checklist.md` listed neither the adversarial nor the supervisor agent among the artifacts its gap analysis checks — omitting the very file whose absence disabled the layer.

- **The pipeline guide had drifted from the framework it documents, and a stale contract directs with full confidence.** `apd-pipeline-guide` is what the orchestrator reads before every task; three of its claims were measurably wrong against the code, on a suite that was green at 1057/0.

  It recommended raising a blocked cycle cap by editing `max_cycles` in the signed spec — three releases after `raise-cap` shipped BECAUSE that path forces a spec re-advance which wipes `.agents` and destroys the builder evidence already earned. The gate's own BLOCK message named `raise-cap`; the guide, and `workflow.md`, still pointed at the destructive path, so the only thing teaching the safe recovery was the error text itself. It claimed `pipeline_mode: polish` "skips adversarial for 1-2 R hotfixes" — polish only lowers the caps 2 → 1; the opt-out is a separate field (`adversarial: skip — <reason>`, honoured only at ≤2 R-criteria) that the guide never named, so an orchestrator following it planned a Lean run and met a Full-run gate with no way to recover. And it scoped supervision to `eco`, which this same release invalidated by giving every profile a `supervisor` row — the drift was introduced by the commit next to it. That last one also widened the strict-flip blast radius from eco projects to every CC project, which the rollout notes now say.

  The Codex mirror carried its own: it still described the v6.30 supervision gate as profile-inert and told the orchestrator to arrange a pass from the CC side, obsolete since v6.33 made the gate honest-inert on the Codex runtime; and it never mentioned `apd_prepare_dispatch`, though v6.36 removed the inline builder/reviewer path and the gates now require a real native subagent.

  Beyond the wrong claims, the guide was silent on mechanisms that stop a run: `orchestrator-code-write` (the orchestrator may not write production code — the pipeline's premise, absent from its operating manual), `send-message-during-pipeline`, the portability guard, the rationale accounting BLOCKs (it taught the file's shape but not that T/A/D must reconcile with the summary), and `adversarial-summary-without-dispatch` — while documenting its supervision twin. Three more became reachable on CC for the first time in this release: `spec-blind`, `secret-access` and `out-of-scope-write` were wired to per-agent frontmatter hooks, which never fire.

  Both mirrors, `workflow.md`, `AGENTS.md` and `SPEC.md` are corrected, and the BLOCK tables are split into gate BLOCKs (fire at an advance) and guard BLOCKs (fire on a tool call), which is the architecture rather than one flat list.

- **§114 makes this class of drift mechanical.** Docs are asserted against what the code emits, not against a remembered version: every `log_block` reason in `pipeline-advance` must appear in the guide (add a gate BLOCK and the suite fails until it is documented or explicitly exempted); every guard wired in `hooks.json` must be named there; and the supervision claim is checked against `model-profiles.conf` itself, so a topology change fails the docs rather than silently outdating them. Red-green: with the docs reverted, 16 of the section's 18 checks fail, each naming its own defect — the two that stay green are the ones that read code rather than prose.

- **A hook that drained stdin with `cat` could hang forever.** `adapter/cdx/session-start` guarded the drain with `[ ! -t 0 ]`, but "not a TTY" is not "will reach EOF": invoked from a harness or CI that inherited an open socket on fd 0, `cat` waits for an EOF that never comes — no output, no child process, no clue. It cost two 26-minute stalls in one session before the cause was found. The drain is now bounded with `read -t`, and both E2E suites `exec </dev/null` so no fixture can inherit a blocking stdin. Locked in by §113, which builds the condition on purpose (a fifo held open by a writer that never closes it) — the suites can no longer reproduce it themselves, which is exactly why the first version of this fix passed every test while protecting nothing.

- **`stall-watch` could not be stopped and could not stop itself.** `INT`/`TERM` were trapped onto a handler that never exits, so the loop resumed — only `SIGKILL` worked (measured: TERM to 9 daemons, 9 survivors). Separately, `session_dead` was computed only when transcripts existed, so a watcher pointed at a directory CC never opened could never conclude the session was gone; with a spec-card holding `idle_since` at 0, both exits were dead. Adds `SW_MAX_LIFE` (default 24h) as an unconditional ceiling.
- **Both test surfaces leaked watchers.** Every fixture advancing `spec` launched one; 387 stale pid files and 3603 logs had accumulated. `test-codex-adapter` and `verify-apd` now cap them with `SW_MAX_ITERS=1`.

### Fixed — found by the independent audit of this release

Four decontextualised auditors read the branch before it shipped. Every finding was reproduced by execution before being accepted; every defect below was introduced by this release, under a green suite.

- **One markdown line defeated two gates.** The criteria counter read a `sed` range that ended at the first `^**` heading, so a `**Notes:**` line among the acceptance criteria truncated the count. A 12-criteria spec passed a `max 7` decomposition check, and — worse — a 6-criteria spec looked like 2 and qualified for the ≤2 adversarial opt-out: `verifier.done`, no summary, no rationale, no audit entry, the console cheerfully reporting "opt-out, 2 criteria". That is the exact end state the adversarial fix in this same release claimed to close. The count is now taken over the whole card, deduped by R-id, from ONE helper — there were four copies, including one in the MCP server. The failure direction is now safe: a miscount can only over-count, and over-counting is stricter.

- **The 100%-dismiss gate did not fire below three findings.** `ADVERSARIAL:2:0:2` — every finding dismissed by the orchestrator — reached `verifier.done`. Threshold lowered to two; a single finding stays exempt, and that pair is what distinguishes "lowered the bar" from "blocks any dismissal at all".

- **Spec-blindness enforced spellings, not files.** The adversarial reviewer must not read the spec card; the guard checked the shapes I had thought of. Eleven forms walked through it, starting with the DEFAULT one — `Grep` with no `path` searches the whole project, reaches the spec, and carries nothing for a path matcher to match. Now the tool name reaches the guard, an ancestor directory counts as reaching, tokens are normalised and stripped of shell punctuation, globs compare their literal prefix, and the project root is checked rather than skipped.

- **The scope resolver understood two declaration forms out of six.** Every form it could not read resolved to nothing, and nothing is a TOTAL write ban because `guard-scope` fails closed — so a quoted hook argument, a YAML block list, a legacy `guard-scope.sh` path or a path containing a space did not loosen enforcement, they froze a working agent on its first write, mid-pipeline, on a project that had been fine. It also read `^scope:` over the whole file, so a prose line in an agent's body could widen it past what its hook command declared — a fail-open on a file the orchestrator is allowed to write. Resolution is frontmatter-only now.

- **`apd pipeline lesson` reported success on a failed write.** `{ …; } > file` does not report a failed redirection — bash prints `Permission denied` and the compound still returns 0 — so the first repair was decoration and the command announced "Recorded L1" while nothing reached disk. For a feature whose entire purpose is that knowledge is not discarded, a false success is worse than an error. Both writes are simple commands now. Dedupe also compared rules as substrings (a shorter rule that was a prefix of an existing one was refused as "already recorded"), and ids came from a count, so the hand-merge the command itself recommends produced two blocks with the same id.

### Fixed — what the guards do now that they actually run

Making two guards live for the first time on CC surfaced their gaps and their false positives on the same day. A guard nobody meets is a guard nobody measures.

- **A writable agent with an unresolvable scope was blocked on Write/Edit and unbounded on the shell** — the sanctioned channel guarded, the one beside it open. It fails closed there too now, as a WRITE ban rather than a shell ban, so the agent can still run `git diff` and the test command. Writability is read from `tools:`, not from `readonly:`: APD's own review roles carry no such flag, they simply omit Write/Edit, so "not readonly" describes every agent we ship.

- **`2>&1` counted as a write.** A bare `>` in the write-operation list meant a file-descriptor duplication looked like a redirect with no extractable target, and the guard fell through to a strict per-token check that blocked whenever nothing else on the line happened to be in scope. Measured: `pytest -q 2>&1 | tail -20` and `npm test 2>&1 | tail -5` — the ordinary test command of an ordinary builder — were BLOCKED as out-of-scope writes. Redirects are judged by their target now, and `/dev/null|stdout|stderr|tty` are not targets.

- **`guard-secrets` matched `.key` as a substring**, so `jq -r '.key'`, `data.keys()` and `grep -rn "api.keys"` were all blocked. Secret extensions match as dot-delimited components of a filename now; `keystore`, `jks` and `p12` are listed explicitly, because they used to be caught only by accident as substrings of `.key` and the stricter rule would have dropped them silently. The path is also checked as RESOLVED, so an innocently named symlink cannot launder a secret. Found while building the matrix: the token loop dropped the LAST token for want of a trailing newline, and the last token of a command is usually the file — `cat certs/server.pem` passed clean.

- **A notebook was the one file an agent could write outside its scope.** `NotebookEdit` names its target `notebook_path`, and the `Write|Edit` hook matcher is a regex that matches it; every shim read only `file_path`, and an empty path makes the core exit 0.

- **`apd doctor` now asks, before a run, whether each agent's scope can be read at all.** Scope resolution is fail-closed, so the answer used to arrive as a builder dying on its first write with a message about a placeholder. Also: inserting the builder charter rewrote every line ending in a CRLF file, because Python's text mode translates on read and never restores.

### Fixed — the first Linux run this suite has ever had

`.github/workflows/test.yml` was written but had never executed, so "Linux support" rested on discipline. A local `ubuntu:24.04` container scored **975 PASS / 161 FAIL** against a macOS run of 1140/0. Two of the causes were ours.

- **`stat -f %m … || stat -c %Y …`, in eight places.** It reads as "BSD first, GNU second" and is broken on GNU, where `-f` means "report the FILESYSTEM": it ignores the unknown `%m`, prints five lines to STDOUT, and only then exits non-zero — so command substitution keeps both branches and the variable holds a filesystem report with the epoch glued on the end. Nothing errors. The value is simply never a number again, and each consumer fails in whichever direction its own guard points: `[ "$LOCK_MTIME" -gt 0 ]` goes false, so **a stale pipeline lock is never reclaimed on Linux** and the next session waits on a dead one; `date -d "@$blob"` fails, so `reconstruct-agents` writes empty timestamps and the recovery it exists for produces a zero-duration pair. That one idiom accounted for 60 of the 161 failures. It is now a single validated helper (`bin/lib/portable.sh`), and the validation rather than the ordering is what makes it safe. The `date -r` / `date -j -f` / `date -v` chains written in the same style were checked, not assumed — they fail on the other platform without writing to stdout, so they compose correctly.

- **`uname -m` says `aarch64` on Linux ARM; the shipped binary carries Go's name for it, `arm64`.** Six hand-written copies of that mapping stopped at `x86_64`, so the lookup missed a binary that IS shipped — and the consequence is not a missing feature: the agent-ledger check fails CLOSED, so APD refuses to advance at all on Graviton, a Raspberry Pi, or Docker on an Apple Silicon laptop, while `pipeline-gate` quietly SKIPS signature verification because its validator call is an `elif [ -x ]`. An x86_64-only CI matrix would never have found this, which is why `ubuntu-24.04-arm` is now a leg of it.

The other three causes were the environment rather than the framework, and saying so matters as much as fixing them: `uv` is absent from both runner images and `install-codex-config` correctly refuses without it (the first check fails and ~150 cascade off it, which reads as a broken framework); a fixture proved nothing as root, since `chmod a-w` does not stop uid 0; and sections `cd` into a fixture and `rm -rf` it, after which Linux bash writes `shell-init: error retrieving current directory` from every child process into the very output the next assertions capture.

**Linux 1141/0, macOS 1146/0.** The five checks that differ are the ones a container cannot express — most notably a zombie-sweep fixture that is unbuildable when the suite is pid 1, which it is when bash execs the last command of `bash -c`. The sweep counts a process only when its PPID lies in the chain back to init and stops AT init without adding it, deliberately; in that shape the fixture's own child is init's, and no valid parent exists. Those two assertions now say out loud that they are not observable rather than failing. On a runner the suite is not pid 1, so the coverage returns.

## v6.37.1 — 2026-07-22

**guard-scope: two false-BLOCK fixes (live report — "APD treats Dockerfile as the directory Dockerfile/").** Both fixes only remove false blocks; every existing BLOCK case still blocks (proven by the test matrix).

- **A scope entry can now be a single FILE, not only a directory.** The matcher normalized every entry to a `dir/` prefix and compared the raw file path, so a scope entry like `Dockerfile` became the prefix `Dockerfile/` which the file itself could never match — a file-scoped agent was structurally impossible (its own file always BLOCKed as out-of-scope). Fixed with the same both-sides-slash idiom the codebase's other two matchers (guard-bash-scope, pipeline-gate) already used: `"$REL_PATH/"` vs `"entry/"`. `Dockerfile` now matches scope `Dockerfile`; `Dockerfile.evil` and `src-evil/` under scope `src` still fail the prefix — the collision defence is intact.
- **PROJECT_DIR is canonicalized before the prefix strip (latent, exposed by the new test).** `ABS_PATH` is physical (realpath / `pwd -P`) but `PROJECT_DIR` could be a logical symlinked form (macOS `/var` → `/private/var`, `/tmp` → `/private/tmp`, user-symlinked checkouts) — the prefix strip failed, `REL_PATH` stayed absolute, and an EXISTING in-project file was false-BLOCKed as "outside the project directory". PROJECT_DIR is now canonicalized the same way before stripping; files genuinely outside the project still block.

Both runtimes covered by one fix — the CC shim and Codex `apd_guard_write` both wrap `bin/core/guard-scope`.

### Tests

Red-green proven: the file-scope assert FAILS on the pre-fix script (919/1) and passes after (920/0). New §6 asserts: file scope entry matches its own file; `Dockerfile.evil` under scope `Dockerfile` blocks; `src-evil/x.ts` under scope `src` blocks. **917 → 920/0.**

## v6.37.0 — 2026-07-20

**Codex hybrid-project hardening — seven fixes from a live Codex bug report (efiskalizacija, a hybrid CC-first project run under Codex).** The report was verified finding-by-finding against source; most were real, several stemmed from the v6.36.0 native-dispatch feature.

- **Scope enforcement was fail-OPEN for writable Codex agents (CRITICAL class).** On a hybrid CC-first project, CC agents declare their writable scope in the `guard-scope` HOOK command, not YAML `scope:`. `apd_guard_write` read only YAML → empty scope → `guard-scope` with no paths → `exit 0` (allow-all): a writable Codex agent could write ANYWHERE. Fixed: `_scope_from_hook_command()` reads the scope from the agent's `guard-scope` hook command when YAML scope is absent; a writable agent with NO scope declared anywhere now BLOCKS (fail-closed, was silent allow-all). Codex-path only; CC (which enforces via the hook) is unchanged.
- **Re-dispatch deadlock.** `apd_prepare_dispatch` derived `task_name` from the role alone, so re-dispatching a role produced an identical Codex task name; Codex refuses to recreate it, nesting sub-agents until "agent thread limit". Fixed: a short unique nonce suffix (the `track-subagent` hook binds by the pending file, not the task_name).
- **Raising a cycle cap destroyed valid agent evidence.** Editing `max_cycles` needs a spec re-sign, which wipes `.agents` (and on Codex forces a redundant re-dispatch). New `apd pipeline raise-cap <builder|reviewer> <N|unlimited> "<reason>"` lifts the budget in place via a `.<phase>-cap-override` — no spec re-sign, evidence preserved. Raises only (never lowers a cap); reason required + sanitized; logged `INFO|cap-raise`; cleared on spec re-advance / reset.
- **Reviewer scope: circular + un-scoped.** `.reviewed-files` was generated at the reviewer step, but the reviewer instruction reads it → circular dependency; and it was the whole dirty worktree. Fixed: generated at the BUILDER step (exists before the reviewer runs), scoped to the task by subtracting a spec-time `.task-baseline` snapshot. The subtraction is **content-aware** (git blob hashes, not filenames) so a task edit to a file that was already dirty at spec time is still reviewed — never under-scopes.
- **codex-doctor:** the "canonical registry" line reported `.apd/agents/` even when the real registry is `.claude/agents/` (hybrid) — now names the resolved dir. New warning that `MODEL_PROFILE` (an `apd profile` value) is CC-only and INERT under Codex — a Claude model in the config (e.g. the `claude-fable-5` supervisor) is not something Codex can run.
- **Test hygiene:** the `stall-status` test now uses an isolated `HOME` so a real stalled pipeline in the shared `~/.claude/run/stall/` no longer masks it.

### Audit

Independent pre-bump audit (decontextualized agent) — found **1 CRITICAL that the green suite passed**: the reviewed-files task-scoping was name-only, so a task edit to a pre-existing-dirty file was silently dropped from the reviewer's list (a net regression — the reviewer would skip a changed file). Fixed to content-aware (hash comparison) + a red-green lock-in test. Two MINORs also fixed (raise-cap `reason` was unsanitized → guard-audit.log line-injection; the success message over-claimed "Raised" when the value didn't exceed the cap). Independently re-verified by execution across the full path matrix (spaces, git-quoted/unicode, deleted files, no-net-change) — SAFE.

### Tests

`test-codex-adapter` — §6b (hook-command scope + fail-closed), §101 (unique task_name), §41 (raise-cap), §103 (reviewed-files timing + content-aware task scope), §37 (MODEL_PROFILE warn), plus the stall-status isolation → **903 → 917/0**. SPEC + reviewer templates + `apd` help updated.

## v6.36.1 — 2026-07-16

**`apd-init` generates Edit-only permission rules — silences the CC 2.1.208 "use Edit(path)" startup warnings.** Claude Code 2.1.208 unified file-permission matching: `Edit(path)` now covers ALL file-editing tools (Write, Edit, MultiEdit, NotebookEdit), and a `Write(path)` rule is inert for file-permission checks. Every APD project's `.claude/settings.json` carried `Write(...)` allow twins alongside their `Edit(...)` equivalents (memory + pipeline paths), so on 2.1.208+ each one printed a startup warning ("Write(...) is not matched by file permission checks — use Edit(path)"). The rules still worked via the Edit twin, but the wall of warnings was alarming.

**Fixed.** `apd-init` now emits **Edit-only** allow rules for its managed paths (create mode) and, on repair, **strips** any legacy `Write(...)` allow twin for those paths (`Write(.claude/memory/**)`, `Write(**/.claude/memory/**)`, `Write(.apd/pipeline/*)`, `Write(**/.apd/pipeline/*)`) while leaving every other allow entry — including the user's own rules — untouched. The re-init probe sentinels moved to `Edit(...)`, and a residual APD `Write(...)` allow twin now re-triggers the merge, so existing projects self-heal on the next session-start init (no manual edit needed). The legacy `.pipeline/`→`.apd/pipeline/` path migration also maps to `Edit(...)`. Requires CC ≥ 2.1.208 for the write-allow (where `Edit` covers `Write`) — CC's own recommended form. Deny rules are unchanged (APD's deny set is the `Bash(mkdir …)` guards; secret-file protection lives in the `guard-secrets` hook, not settings.json).

### Tests

`test-codex-adapter` — §30 asserts create mode is Edit-only (no `Write(...)` twins); the update/drift fixture (Live F2) asserts repair strips the twins to Edit-only while preserving user rules and merging deny 4→8; red-green verified against the pre-fix `apd-init` → **901 → 903/0**. SPEC.md `init` row gains the Edit-only (D) note.

## v6.36.0 — 2026-07-16

**Native Codex subagent dispatch — the Codex runtime now enforces real builder/reviewer/adversarial subagents instead of inline self-attestation.** Previously the pipeline special-cased Codex: with no subagent-dispatch signal, the builder and reviewer gates synthesized `BUILDER_RAN="codex-orchestrator"` / `REVIEWER_RAN=...` and passed, and the adversarial recording trusted a Codex-written summary with no dispatch behind it. That inline carve-out is removed. Codex now produces the same validator-checked, hook-written `.agents` dispatch evidence as CC.

**Mechanism.** A new MCP tool `apd_prepare_dispatch(apd_role)` reserves the next pipeline phase for exactly one native Codex subagent and returns a Codex-safe `task_name` (Codex reports `agent_type=default`, so it cannot select a custom role directly). A new lifecycle hook `bin/adapter/cdx/track-subagent` consumes that short-lived binding at `SubagentStart`, binds the real runtime `agent_id` to the canonical APD role, and closes the pair at `SubagentStop` — writing the `.agents` ledger through `track-agent`. `apd_prepare_dispatch` is role→phase gated (builder must be writable; reviewer/adversarial read-only), path/symlink-validated against the agents root, and serialized via a single 120s-TTL pending binding. `install-codex-config` wires the two hooks (matcher `*`, idempotent merge that preserves unrelated user hooks and replaces stale entries); `codex-doctor` verifies the wiring and treats `.apd/agents/` as the canonical role registry (the old TOML-migration nudge is gone); `apd_adversarial_pass` now requires a real `|start|adversarial-reviewer|` event, and the verifier gate additionally requires the paired stop. `AGENTS.md` + the Codex TDD/debug/finish rules + `apd-tdd`/`apd-finish` skills are rewritten so the orchestrator coordinates and dispatches rather than implementing/reviewing source itself.

### Audit

Independent pre-commit framework-audit (decontextualized agent, rule 3) — CLEAN, no CRITICAL, no floor regression: the change materially *strengthens* the floor (Codex self-attestation is gone; no fabrication/bypass path found — `.agents` is blanket-blocked from Write/Edit and bash on Codex, and the compiled validator rejects zero-duration forged entries). It found **1 IMPORTANT + 3 MINOR, all fail-closed**. Fixed this release:
- **IMPORTANT — adversarial gate false-block on hook non-delivery.** The tightened gate requires both `|start|` and `|stop|` for `adversarial-reviewer`. When a `SubagentStop` hook silently drops (a documented CC failure mode, observed 2026-06-04 / 2026-06-29) a *completed* adversarial pass was blocked with a misleading "agent was never dispatched" message that hardcoded CC syntax and offered no recovery. Now the gate distinguishes start-without-stop (hook non-delivery → points at `reconstruct-agents` on CC, or "wait for the child to stop" on Codex) from no-start-at-all (runtime-appropriate dispatch hint — `apd_prepare_dispatch` on Codex, `Agent({...})` on CC), mirroring the builder/reviewer gate treatment. Red-green verified.
- **MINOR — malformed dispatch binding wedged SubagentStart.** Under `set -euo pipefail`, a `jq` failure on a corrupt `.dispatch-pending.json` aborted `track-subagent` before its own cleanup, so every subsequent `SubagentStart` hit the same bad file. A `jq` failure is now treated as an empty role → the bad binding is removed.

Deferred (fail-closed, low-reach): `_agents_dir` vs `APD_AGENTS_DIR` divergence on a non-standard `.codex/agents`-only layout (the doctors already `fail` on it); pending-binding attribution imprecision inherent to Codex exposing only `agent_type=default`.

### Tests

`test-codex-adapter` — §101 (native lifecycle: prepare-dispatch validation + safe `task_name`, real-UUID→role pairing round-trip, hook wiring, no stale inline bypass) plus §102 (adversarial gate hook-non-delivery messaging, CC + Codex) and existing sections reseeded with real Codex start/stop pairs → **879 → 901/0**. SPEC.md reconciled for the removed inline model (tool count 9→10, `.agents` telemetry source, lifecycle builder step, Codex hooks table, reconstruct scope).

## v6.35.0 — 2026-07-15

**Version-agnostic Codex install — `.codex/` survives plugin upgrades.** `install-codex-config` pinned the *versioned* plugin-cache path (`…/codex-apd/apd/<X.Y.Z>/…`) into the project's `.codex/config.toml` (MCP `cwd`), `.codex/bin/apd` shortcut, and `.codex/hooks.json` guard commands. A plugin bump moves the cache dir, so every reference broke at once — the Codex MCP server failed to start with `No such file or directory`, and the shortcut itself was dead so `apd cdx init` recovery was unreachable. (The v6.34.0 bump triggered this live on a hybrid project.)

**Fixed — project-local, version-STABLE launchers that resolve the current cache at runtime.** `install-codex-config` now writes three launchers into `.codex/bin/` (a path that never moves): `apd` (shortcut), `apd-hook` (hook dispatcher, `apd-hook <guard-name>`), and `apd-mcp` (MCP launcher). Each bakes an `_apd_home()` resolver: on a marketplace install (versioned dir) it iterates `<parent>/*/ | sort -V -r` and returns the first dir with an executable `bin/apd`; on a dev checkout it uses the baked path. Then `config.toml` → `command = "bash"`, `args = ["<project>/.codex/bin/apd-mcp"]` (no `cwd`); `hooks.json` → `bash "<project>/.codex/bin/apd-hook" <guard>` (path quoted, so a project path with a space still runs); the shortcut is the self-resolving launcher. All `.codex/` references now point at stable project paths that resolve the volatile cache at runtime, so a plugin upgrade needs no re-init. The same old format was generated/validated in six places (install, the MCP-server `_bootstrap_shortcut`, the `session-start` shortcut drift-guard, and three `codex-doctor` checks) — all moved to the version-agnostic form and kept in lockstep, so nothing re-pins the launcher or false-warns on a healthy project. `codex-doctor` keeps a pinned-`cwd` detector as a migration aid for pre-v6.35 installs (`--fix` regenerates to the new form).

### Audit

Independent pre-commit audit (decontextualized agent) — this touches user projects, so it earned its keep. It found the rule-5 migration was **incomplete**: a CRITICAL (the `session-start` drift-guard clobbered a good version-agnostic launcher back to the pinned form on every throttled session, also dropping `APD_RUNTIME=codex`), two IMPORTANT (`codex-doctor` false-warned on healthy v6.35 projects; the resolver fell back to the deleted baked path when a non-version sibling sorted on top), and two MINOR (unquoted hook path; deferred eval fixtures). All fixed in-session and re-verified — the combined worst case (spaced path + deleted baked + hostile sibling) runs clean.

### Tests

`test-codex-adapter` — 12 format assertions migrated (uv→bash, cwd→none, guard paths→`apd-hook`), an upgrade-simulation test (install from a fake versioned cache, rename it, confirm the launcher self-resolves the new dir), a resolver-sibling-skip test, and a session-start no-clobber test → **879/0**.

## v6.34.0 — 2026-07-14

**macOS portability guard + hybrid-Codex robustness.** An orchestrator on macOS wrapped a verifier re-run in `timeout` (absent on macOS/BSD); it silently never started (command-not-found swallowed in the background), so the orchestrator misdiagnosed a hang and nearly committed on a masked result. The platform fact is in context but agents don't act on it — so the reliable lever is a hard guard. A Codex APD audit separately surfaced two hybrid-Codex setup gaps.

**Added — `guard-bash-portability` (PreToolUse Bash, macOS/BSD only).** On Darwin, hard-blocks (exit 2) GNU/Linux-isms that don't exist or silently corrupt, each with the macOS form in the message: `timeout`, `tac`, `nproc`, `date -d`, `stat -c`, `grep -P`, `readlink -f`, `find -printf`, `sed -i 's/…'` / `sed --in-place` (BSD needs `-i ''`). Precise command-position matcher (POSIX ERE only — the guard runs on BSD grep — with a `sudo`/`command`/`time` wrapper prefix and a heredoc-body strip), so `gtimeout`, `sed -i ''`, quoted strings, heredoc bodies, and substrings (`candidate`, `--date=iso`) all pass — empirically matrix-verified. APD_ACTIVE-gated; opt-out `APD_SKIP_PORTABILITY_GUARD=1`. Wired for both runtimes (CC hooks.json + Codex `.codex/hooks.json` via `install-codex-config`). Fail-open shims. **Added `apd env`** (`bin/core/env-info`) — platform + portability cheat-sheet the guard's block message points at. `workflow.md` + Codex `AGENTS.md` gained a "Platform portability" section including the rule: never pipe the build/verifier through `head`/`tail` (the pipe's exit code is the tail's, masking a real failure — capture to a file and read it, `set -o pipefail`); poll the pipeline's own signal (`.done` / `apd pipeline status`) instead of eyeballing hidden output and re-running blindly.

**Fixed — AGENTS.md Stack row shipped as an unfilled placeholder.** `install-codex-config`, when it writes AGENTS.md (only if missing), now runs `pipeline-stack-detect` and fills the Stack table row with the detected high-confidence stacks (e.g. `.NET, Node/Vite`), leaving the other user-fill rows and keeping the placeholder if nothing is detected — so the Codex orchestrator reads the real stack, not a generic "fill this in" instruction.

**Fixed — `apd cdx agents migrate` silently no-op'd on hybrid CC-first projects.** When `.apd/agents/` is empty but the authoritative agents live in `.claude/agents/` (which Codex already reads via the resolver), migrate now explains that no migration is needed instead of printing a bare "nothing to migrate" that read as a broken command.

### Audit

Independent pre-commit audit (decontextualized agent): SAFE TO BUMP, 0 critical / 0 important. It empirically stress-tested the matcher (false positives + false negatives), verified the user-file mutations (`.codex/hooks.json`, `AGENTS.md`) are idempotent and non-destructive, and confirmed the migrate happy path is intact. All MINOR findings fixed in-session: a heredoc-body false positive (now stripped), wrapper/long-form false negatives (`sudo`/`command`/`time`, `sed --in-place`), and shim fail-open on malformed JSON. A SIGPIPE (exit 141) in the first AGENTS.md-fill draft — `python3 -` reading its program from a heredoc while JSON was piped to the same stdin — was caught and fixed before the audit (JSON passed as argv).

### Tests

`test-codex-adapter` §99 (guard block/pass matrix, opt-out, force seam, both-runtime wiring, `apd env`) + §100 (AGENTS.md Stack fill + migrate clarity) → **876/0**.

## v6.33.0 — 2026-07-14

**Codex runtime attribution & correctness, plus a push-remote resolver.** This release closes two telemetry blind spots that fooled real pipeline analyses, hardens the v6.30 supervision gate against a Codex false-pass, and removes the finish flow's hardcoded `origin` assumption.

**Added — `apd git-remote` (`bin/core/git-remote-resolve`):** a read-only push-remote resolver that removes the finish flow's hardcoded `origin` assumption (a repo whose remote is `esir` failed the first push). Resolution order: `APD_GIT_REMOTE` from `.apd/config` → the current branch's `@{upstream}` remote → the only remote → `origin` (preferred among multiple) → an all-remotes-same-URL alias set (shortest name) → otherwise ambiguous (lists candidates, exit 1, the orchestrator asks the user). Prints only the remote name on stdout; never runs push/add/commit — the push stays orchestrator-driven under `APD_ORCHESTRATOR_COMMIT=1` (guard-git enforces the prefix and blocks `--force`). `--report` summarizes remote/branch/upstream; `--set-remote <name>` pins `APD_GIT_REMOTE` in `.apd/config`. Wired into apd-finish (CC skill) + codex `rules/finish.md`, both of which now resolve the remote instead of assuming origin.

**Added — per-run runtime + model columns in `pipeline-metrics.log` (cols 19–20).** The metrics namespace was runtime- and model-blind: a Codex run was indistinguishable from a CC run, and a cross-vendor GLM-on-CC run indistinguishable from Opus — two real analyses had to reconstruct the runtime/model forensically. `runtime` (`cc`|`codex`) comes from `APD_RUNTIME`; `model` (the per-run orchestrator model) is resolved at the reset write from the CC transcript's `"model"` field via an agent-id in `.agents` (this run's session → main transcript, unique even under parallel sessions; Codex ⇒ `codex`, unresolved ⇒ `unknown`; best-effort, never fails the reset). Baked into the row so the log stays self-describing after transcripts are pruned. `apd report` renders a `Runtime: <rt> · <model>` line.

**Fixed — Codex supervision false-pass (v6.30 gate).** On a hybrid Codex project sharing the eco config, the supervision gate fired on Codex runs — which structurally cannot dispatch the CC frontier supervisor — and, because `.agents` is never written on Codex, silently skipped its fabrication/finality checks and trusted a Codex-written summary as a `supervision-pass model=claude-fable-5` with no fable dispatch on record (observed live on efiskalizacija). The gate is now **honest-inert on `APD_RUNTIME=codex`**: it logs `supervision-not-applicable|runtime=codex`, never a pass, never a strict block (which also unblocks the future Phase-2 strict flip for hybrid Codex projects). The CC fabrication check was tightened in the same spirit: a pass now requires positive proof of a supervisor dispatch (absence of the ledger is absence of proof, not "no problem").

**Fixed — `.codex/bin/apd` shortcut now exports `APD_RUNTIME=codex`.** A Codex pipeline advanced via the bare shortcut (rather than the MCP tool, which set it in `_codex_env`) was silently treated as CC by the whole script. Both shortcut generators — `install-codex-config` and the MCP server's bootstrap — now write the export, and their skip-checks upgrade pre-export shortcuts on the next install/server-start.

**Fixed — `apd report --history` crash on dotted model ids.** The history reader stopped at `agents_x`, so a col-20 model id containing a dot (`glm-5.2`, `gpt-4.1`) spilled into an arithmetic context and aborted the reader — on exactly the cross-vendor runs the model column targets (Claude ids use dashes, so they never tripped it). A `_rest` sink on both history reads fixes it (and a pre-existing v6.30 bitwise-OR corruption of the MaxTurn-exhaust aggregate in the same loop).

### Audit

Two independent pre-commit audits (decontextualized agents). Supervision honest-inert: SAFE TO BUMP, 0 critical / 0 important — the auditor reproduced the pre-fix false-pass and confirmed forged-ledger and unset-runtime shapes fail safe. Runtime/model columns: found the `apd report --history` crash (important) — fixed + regression-tested — and confirmed the resolver never fails the reset (every branch degrades to `unknown`/`codex`) and the parallel-session claim holds (17-hex agent-ids empirically unique across 476 real agent files, zero cross-session basename collisions).

### Tests

`test-codex-adapter` §95 (Codex honest-inert + CC fabrication tightening), the metrics runtime/model columns (write + resolve-from-transcript + history-crash regression), the shortcut export (install + upgrade + MCP bootstrap), and §98 (git-remote-resolve) → **858/0**.

## v6.32.0 — 2026-07-12

**Stall-watch — structural stream-stall detection with click-to-focus notifications.** CC subagent dispatches hit stream stalls (the model emits zero bytes for 15–47 min; CC's own byte-watchdog recovery is broken upstream — GitHub #49716/#39755 — and there is no per-subagent abort, #61405 "not planned"), which hang the pipeline while the user waits blind. There is no in-CC fix; the only reliable lever is the human pressing `Esc` on the stalled dispatch. This ships a first-class detector as a real, cross-platform feature (superseding the ad-hoc personal scripts explored earlier).

**Added — `plugins/apd/bin/stall-watch`:** an external, read-only, NOTIFY-only detector. **Auto-launched detached by `pipeline-advance spec`** (default ON; opt-out `STALL_WATCH=off` in `.apd/config`), logging to `~/.claude/logs/`, never to CC stdout. It watches the newest subagent transcript on disk; a zero-byte gap ≥ 150s while the agent is still running = a stall → a cross-platform desktop notification whose **click focuses that project's VS Code window** (runs `code <project>`; macOS `terminal-notifier`, Linux `notify-send`; degrades to a bell if the notifier binary is absent). Re-pings every 30s ("STILL stalled"). Three false-alarm guards (any one ⇒ not a live stall): last event `stop_reason=end_turn`, a STOP in `.agents`, or the session's MAIN transcript newer than the subagent (the orchestrator has moved on). Self-exits when the pipeline ends (spec-card gone) or the session is abandoned. PID-file dup-guard, one per project. It never kills anything — the human cancels the stalled dispatch with `Esc` and re-dispatches (the only reliable lever).

**Added — `apd stall-status` (`bin/core/stall-status`):** a read-only status-line indicator. Prints `⚠ STALL: <project> <Nm>` when a watcher is firing, `👁 <N>` when N pipelines are watched with none stalled, empty when idle; prunes dead-PID entries. Add it to your own CC `statusLine` — APD never clobbers it.

**Fixed — worktree memory-Edit permission hang.** An `Edit`/`Write` to `<memory>/…` inside a linked worktree misses the bare `Edit(.claude/memory/**)` allow rule (which only matches a relative path), so it hits a CC permission prompt and — if the user is away — hangs the whole pipeline (a 74-min hang was observed on a worktree). `apd-init` now also writes the `**/`-prefixed forms `Edit(**/.claude/memory/**)` / `Write(**/.claude/memory/**)` in both the create and update branches, matching the `.apd/pipeline` rules that already carried them.

**Dependency:** `terminal-notifier` (macOS) / `notify-send` (Linux) for click-to-focus; without it the feature still detects and bells.

**Tests:** `test-codex-adapter` §97 (+10) plus a §30 memory-rule lock-in → 840/0. Design plan at `docs/plans/stall-watch.md`.

## v6.31.0 — 2026-07-09

**Real turn/duration telemetry replaces the `maxTurns` mechanism — which a controlled test proved is a no-op.** Investigating why a pipeline "felt too long" surfaced that the whole `maxTurns` story was built on a misread signal. A controlled test settled it: the `maxTurns:` frontmatter field in `.claude/agents/*.md` is **ignored** by Claude Code (a subagent with `maxTurns: 3` ran 34 turns and finished a 14-step chain; only the CLI `--max-turns` main-loop flag binds, and APD never sets it). So the field never limited anything — builders freely exceeded their values (measured: 40→94 turns) — and every "start without a stop" in the telemetry was always a **dropped `SubagentStop` hook**, never a maxTurn exhaust. The "~22% exhaust rate" was misattributed; SPEC's "start without stop = maxTurn hit" was false; the apd-init repair, the apd-audit "missing maxTurns" check, and the `report maxturns` proxy were all acting on an inert field.

**Added — `apd report turns` (real telemetry):** new `bin/core/pipeline-report-turns` reads the actual CC subagent transcripts (`~/.claude/projects/<slug>/*/subagents/agent-<id>.jsonl`, same slug derivation as `reconstruct-agents`), joins them with `agent-history.log`, and reports per agent type: dispatches, median turns, median wall, effective generation rate (tok/s), and dropped-stop count. **tok/s is the honest API/infra-stall discriminator** — steady ~50-150 = generation-bound (the duration is real work, not latency); a sustained low rate flags a genuine stall. An unpaired start with a full transcript is surfaced as a dropped-stop (recover with `apd pipeline reconstruct-agents`), and a finished dispatch whose transcript was pruned is counted as `no-transcript` rather than silently dropped. Read-only; `--days N` (default 14).

**Removed — `maxTurns` (CC only, zero behavior change):** deleted `pipeline-report-maxturns` + its `report maxturns`/`mt` dispatch + help; removed the maxTurns repair block from `apd-init`; **inverted apd-audit** (missing maxTurns is no longer a defect — the `01-missing-maxturns` eval removed from all three mirror locations, its worked example replaced with a missing-scope example); removed the `maxTurns:` field from the seven CC agent templates; corrected the false `workflow.md` "Raising maxTurns makes pipelines faster" section and the SPEC "start without stop = maxTurn hit" claim; cleaned the apd-setup docs/reference/evals. **Codex `max_turns` is intentionally left intact** — a different runtime, not yet tested for the same inertness; the same controlled test is needed there before removing it.

### Audit

Independent pre-commit audit (decontextualized agent) + empirical exercise of the new tool: **no floor regression** — maxTurns was never a gate, and the removal left every guard/gate/rationale path and the eval-mirror counts intact; Codex confirmed untouched. Verdict SAFE TO BUMP with three MINOR robustness items in the new read-only tool, all fixed in-session (a `--days` with no value crashing under `set -u`; a per-row color threshold that could contradict the summary stall verdict; a paired dispatch with a pruned transcript being dropped from all counts).

### Tests

- **test(test-codex-adapter §96):** +7 — 4 static (script exists/executable, dispatcher routes `turns`/`t`, reads transcripts, computes tok/s) + 3 live on a synthetic fixture (paired dispatch tok/s + no-stall verdict + dropped-stop detection with the reconstruct-agents hint). Removed §69 (the maxturns proxy). Eval count 27→26 (removed scenario) and mirror 24→23; §24 assertions updated. **828 / 0.**

**Migration:** none. `maxTurns` in existing project agents was already inert and stays harmless; nothing needs editing. Use `apd report turns` for turn/duration observability. Codex projects are unaffected (`max_turns` untouched).

## v6.30.0 — 2026-07-05

**Supervision layer: a profile-coupled frontier-model final review — eco runs get a strong last look before the verifier.** The economics are asymmetric: building consumes the vast majority of a run's tokens (multi-dispatch builder loops), while reviewing the final diff is a single dispatch over a bounded artifact. Putting the strongest available model (`claude-fable-5`) at the cheapest-per-value position — the final verdict — lets the eco profile (Sonnet builders) carry most tasks without giving up a frontier-grade quality check. It also closes a documented gap: nobody was REQUIRED to look at the final diff after adversarial findings were fixed (the corpus has a fix-of-findings regression that only a voluntary re-review caught), and the v6.17 Regression-surface claims were presence-checked but never evaluated.

The supervisor is NOT a second adversarial. Its charter is four questions about the FINAL state: (1) does the final diff still satisfy every R-criterion, (2) did fix-of-findings introduce collateral, (3) do the Regression-surface/Evidence claims hold against the diff, (4) is this safe to commit. Bug-hunting the new code is explicitly forbidden — that already happened, decontextualized, in the adversarial pass (whose positional value is untouched). The supervisor stacks BOTH independence axes over eco builders: fresh context AND a different, stronger model.

- **Profile coupling as data:** a `supervisor` role row in `model-profiles.conf` — presence of the row = supervision applies. v1 ships it on `eco` only (`eco|supervisor|claude-fable-5|max`); `cruise`/`burn` have no row → gate inert. The `supervisor` role has NO default fallback: on profiles without a row the agent file is left untouched (keeps its frontier template pin instead of being dragged to builder tier).
- **Gate at the verifier (adversarial pattern 1:1):** when the declared `MODEL_PROFILE` carries a supervisor row AND adversarial ran (Full mode — Lean stays lean), the verifier checks `.supervision-summary` (`SUPERVISION:T:A:D` + Notes) and, for `T>0`, `.supervision-rationale.md` with the SAME per-finding contract as the adversarial rationale (Severity/Status/Rationale, three dispositions including spinoff, ≥40-char dismissals, 100%-orchestrator-dismiss block). Plus: a **dispatch-backed check** (summary without a `supervisor` start in `.agents` = fabrication), a **finality check** (the last supervisor STOP must be the last agent activity on record — a pre-fix supervision cannot catch fix-of-findings collateral, which is the point of the layer), and a **churn cap** (2 completed passes; exhausted dispatches don't count).
- **No opt-out, by design:** no spec-card field, no skip flag, no `--force`. The only ways out are `apd pipeline reset` or switching profile BEFORE the spec advance (mid-pipeline profile switch is already refused). **Env is one-way:** `APD_SUPERVISION_GATE=strict` may escalate above the default; any downgrade attempt is ignored and audited (`supervision-gate-downgrade-ignored`). There is no `off` and no synthetic skip — the independent pre-commit audit showed a gate an env prefix can silence is cheaper to bypass than to satisfy.
- **Staged rollout:** `SUPERVISION_GATE_DEFAULT=warn` (Phase 1 — advisory, collects live evidence; warn fires are audited as `supervision-warn`, passes as `supervision-pass|model=…` for per-run attribution). Phase 2 flips the default to strict after eco+supervision runs are compared against the cruise baseline — at that flip, verify-apd Section 8 MUST pre-write supervision fixtures for eco projects (recorded in SPEC §24).
- **Supervisor agent:** new `templates/supervisor-template.md` (`memory: none`, `model: claude-fable-5`, read-only toolset); scaffolded by apd-init as the fourth default agent, with no hardcoded model repair (profile owns rewrites).
- **State lifecycle:** both files wiped at all four sites (spec re-advance, reset, both rollback branches) and archived into `adversarial-rationale-archive.md` (own `### Supervision rationale` sub-block) at the task-terminal wipes; `show state` digest line; `spinoff-finding` precondition widened to supervision-on-record; metrics columns 16–18 (`sup_t|sup_a|sup_d`).
- **Hybrid CC+Codex:** projects sharing the APD config see the gate in Codex sessions too — the Codex `guard-file-edit` allowlist carries both supervision files and the Codex guide documents the case (run the supervision pass from the CC side). Pure Codex never declares `MODEL_PROFILE` → inert.

### Fixed

- **`apd report` (pre-existing, v6.7.1):** the last-run metrics parser read 12 named columns, so columns 13+ were absorbed into `agents_x` on 15-col rows — silently suppressing the MaxTurn-exhaust line. Every column is now named with a `_rest` sink (same fix applied to the `apd pipeline metrics` aggregate reader, where the absorption made `$((sum + adv_w))` evaluate `|` as a bitwise OR: warns 2 → 6).

### Audit

Independent pre-commit audit (decontextualized agent) + a verification pass: **no floor regression in existing gates**; 6 IMPORTANT findings all fixed in-session (two-way env override contradicting the no-opt-out decision → one-way; the bitwise-OR metrics bug; the hybrid Codex dead-end; the missing finality check; starts-based cap burning budget on maxTurn exhausts; zero warn-path telemetry). Full record in `docs/plans/supervision-layer.md`.

### Tests

- **test(test-codex-adapter §95):** +21 net — 8 static (conf rows, template contract, gate wiring incl. one-way env + no `off`, 4 wipe sites + archive, guards + education surfaces, init scaffold, spinoff precondition, metrics/report columns) + 14 live (warn default, strict BLOCK + audit, valid dispatch-backed pass, wipe + archive on re-advance, fabrication BLOCK, churn-cap BLOCK, no-profile inert, cruise inert, synthetic-still-active + SYNTHETIC-tagged telemetry, downgrade-ignored, finality BLOCK, 18-col metrics no-corruption, profile apply no-fallback/eco-pin) + 3 drift fixtures + the 15→18-col e2e lock-in. **826 / 0.**

**Migration:** none for cruise/burn/Codex (gate inert). eco projects: next `apd profile eco` apply pins the supervisor agent; the verifier emits an advisory WARN until a supervision pass is recorded — a hard BLOCK only arrives with the Phase 2 strict flip, announced in a future release.

## v6.29.0 — 2026-07-01

**Spinoff-finding: a sanctioned third disposition, so no one disables APD to land an out-of-scope fix.** Observed bypass (cross-vendor, GLM-frequent): when the adversarial reviewer surfaces a finding that is *real but out of the task's declared scope* — and the builder is at its cycle cap — the orchestrator reaches for `apd toggle off`, commits the fix directly, then toggles back on. That disables the **whole** enforcement layer (guards, caps, gates) mid-run, and it lands the fix with no fresh adversarial, no reviewer, no failing-test-first — precisely the treatment a real (often concurrency/rule-1) defect most needs. The root cause was a **missing** cheap, sanctioned in-pipeline path for "accepted, but out of scope and beyond the cap"; the cap and spec-immutability were doing their jobs and left no legitimate option but the nuclear toggle.

Three layers, all additive — the enforcement floor is unchanged (verified by an independent pre-commit audit):

- **`apd pipeline spinoff-finding <id> "<reason>"`** — records the finding as a follow-up task **seed** (source task + finding id + source `T:A:D` + why-out-of-scope + next-step) in the persistent `<memory>/deferred-tasks.md`, plus a per-run `.deferred-findings` marker. It does **not** touch the cycle cap and does **not** touch the immutable spec-card. The spun-off finding becomes its own APD task next — full spec + fresh adversarial + red-green test. Read the backlog with `apd pipeline show deferred`. Both args are mandatory (the reason is auditable — distinct from a dismissal); precondition is an adversarial pass on record. A spun-off finding is still `**Status:** accepted` in the rationale (it's real — it counts in `A`); `spinoff-finding` is the deferral record, not a fourth rationale status.
- **Toggle-off friction** — `apd toggle off` is refused (exit 2) while a pipeline is active (`APD_ACTIVE` + a `spec-card.md` present); the BLOCK points at `spinoff-finding` (record it) or `apd pipeline reset` (end the run). Override with `apd toggle off --force "<reason>"` (reason mandatory, loudly audited). `toggle on` and idle / dormant / framework-self projects are unaffected. This is a speed-bump on the `apd toggle` path, not an airtight wall (a direct `settings.json` edit still bypasses it) — the real lever is removing the *incentive* (the sanctioned path above).
- **Soft layer** — the pipeline guide (CC + Codex), `workflow.md`, and the Codex `AGENTS.md` now teach three dispositions (accept / dismiss / **spinoff**) and instruct the orchestrator to list spinoff **first and recommended** when asking the user what to do about an out-of-scope finding at the cap. Changing the framing changes the outcome.

### Implementation

- **feat(pipeline-advance):** `spinoff-finding` subcommand (+ `ARG2`), `show deferred` read path, `.deferred-findings` in the state digest and both wipe sites (reset + spec re-advance).
- **feat(toggle-apd):** active-pipeline OFF-flip friction + `--force "<reason>"` valve (a flag right after `--force` is not swallowed as the reason).
- **docs:** SPEC.md (subcommand, toggle CLI, two state-file rows), guide (CC + Codex), workflow.md, Codex AGENTS.md.

### Tests

- **test(test-codex-adapter §94):** +18 — static wiring (subcommand, read path, friction, soft-layer across all four docs, status-clarification, both wipe sites) + live (spinoff happy path / missing-reason BLOCK / pre-adversarial BLOCK / spec-card + cap untouched / show deferred) + live toggle friction (active-pipeline BLOCK, `--force` without reason, `--force "reason"` allowed, `toggle on` unaffected, `--force <flag>` not swallowed, idle allowed). **805 / 0.**

**Migration:** none. Purely additive; no existing gate touched. The toggle-off friction is CC-only (settings); `spinoff-finding` is runtime-neutral.

## v6.28.1 — 2026-07-01

**eco/cruise Sonnet slots pinned to Claude Sonnet 5.** Anthropic released Claude Sonnet 5 (`claude-sonnet-5`) — same standard price as Sonnet 4.6 ($3/$15 per MTok; introductory $2/$10 through Aug 31 2026), a newer knowledge cutoff (Jan 2026 vs Aug 2025), 1M context / 128k output, adaptive thinking, no breaking API changes. A clean drop-in for the Sonnet-tier profile slots.

`model-profiles.conf` previously used the CC `sonnet` alias in those slots; the alias resolves at session time, so the served Sonnet generation was neither pinned nor recorded. This pins `claude-sonnet-5` explicitly in the three Sonnet slots — `cruise` adversarial, `eco` builder, `eco` adversarial — making the served model knowable per run (the same per-run model-attribution concern behind the `MODEL_PROFILE` audit entry). `eco` benefits most: its builder moves from Sonnet 4.6 to Sonnet 5 (smarter + fresher knowledge at the same or lower cost). The adversarial slot is risk-free — adversarial value is positional (fresh context over model tier), so a smarter Sonnet there is at worst neutral. `opus` / `fable` rows stay as aliases (only deliberately-chosen models are pinned).

### Implementation

- **data(model-profiles.conf):** `cruise|adversarial`, `eco|default`, `eco|adversarial` → `claude-sonnet-5` (effort levels unchanged: `max` / `xhigh`). Pure template-data change; no script, guard, or hook logic touched.

### Tests

- `test-codex-adapter` **787 / 0** (§83 asserts row presence, not literal model strings; live-apply tests use their own fixtures).

**Migration:** none. CC only. Re-apply with `apd profile eco` (or `cruise`) + reload. `effort: max`/`xhigh` acceptance on Sonnet 5 verifies on the first live `eco`/`cruise` dispatch (high confidence — Sonnet 4.6 supports both with the same effort parameter).

## v6.28.0 — 2026-06-29

**Hook-non-delivery: a clear recovery hint at the builder/reviewer gates.** When CC's SubagentStart/Stop hooks silently don't fire (background dispatch / harness), the `.agents` evidence ledger stays empty even though agents ran, and `apd pipeline builder` / `reviewer` would BLOCK with a confusing "no agent dispatched". The gate now detects the on-disk CC transcripts and, if any exist for the current task, BLOCKs with a clear hint pointing at the explicit recovery — run `apd pipeline reconstruct-agents`, then re-run.

It deliberately does **not** auto-apply the reconstruction. The CC transcript directory is orchestrator-writable (`guard-bash-scope` only protects `.apd/pipeline/`), so silently trusting transcripts inside a gate would be a fabrication-assist path — an adversarial orchestrator could forge a transcript with two `printf`s. So the detect runs in dry-run mode (counts, writes nothing) and recovery stays an explicit, visible operator step. The enforcement floor is unchanged: the gate still BLOCKs; nothing is auto-trusted.

(An auto-apply design was built first, then caught by the independent pre-commit audit — a reminder that enforcement-code changes need an independent reviewer.)

### Implementation

- **feat(pipeline-advance):** the shared `_reconstruct_from_transcripts` gains a dry-run / detect-only mode (`RA_DRY_RUN=1`); the builder and reviewer gates call it on an empty-`.agents` BLOCK and append a `reconstruct-agents` hint when transcripts exist. The subcommand and the gates share the one reconstruct path (single source of truth).
- **docs:** SPEC.md gate detect+hint note (with the transcript-writability caveat); workflow.md safety-net line.

### Tests

- **test(test-codex-adapter §93):** BLOCK + hint with no auto-apply and `.agents` left untouched; explicit `reconstruct-agents → builder` still recovers (escape hatch); no-transcript → BLOCK without a false hint. **787 / 0.**

**Migration:** none. CC only.

## v6.27.0 — 2026-06-28

**Agent-reload drift gate — now actually prevents the dispatch.** v6.26.0 placed the gate on the `SubagentStart` hook, which fires AFTER the subagent has already spawned: `exit 2` there only prints to stderr while the agent runs to completion. So the v6.26 gate was a *detector*, not a preventer — the first dispatch after a forgotten reload still ran the stale model. (Found on a live run, then confirmed against CC's hook docs: `SubagentStart` "shows stderr only" vs `PreToolUse` "blocks the tool call".)

v6.27 moves the gate to **`PreToolUse` on the `Agent` tool** — which is PRE-spawn, so `exit 2` genuinely blocks the dispatch before the subagent starts. Verified empirically before shipping: a `PreToolUse(Agent)` exit-2 hook stops the dispatch with no `SubagentStart`/`SubagentStop` ever firing (and the subagent-dispatch matcher is confirmed to be `Agent`).

Everything else is unchanged: `apd profile` still drops `.apd/.pending-reload`, `apd reload-done` and a `startup` session clear it, compaction leaves it, and `APD_SKIP_RELOAD_GATE=1` opts out.

### Implementation

- **feat(guard-agent-reload):** new `bin/core/guard-agent-reload` (the gate logic: `APD_ACTIVE` short-circuit → opt-out → marker → exit 2) + CC adapter shim `bin/adapter/cc/guard-agent-reload` (drains the PreToolUse payload, forwards to core).
- **feat(hooks.json):** new `PreToolUse` matcher `Agent` → `guard-agent-reload`.
- **fix(track-agent):** removed the (post-spawn) SubagentStart blocking gate; replaced it with a lightweight **canary** — it only WARNS (never blocks) and still records the start, firing solely if the pre-spawn guard ever fails to fire (e.g. a future CC build renaming the `Agent` matcher). A stale-run signal instead of silent zero-protection.
- **docs:** SPEC.md guard table + guard-detail row + profile/reload-done/state-file rows updated to `PreToolUse(Agent)`/`guard-agent-reload`, with the canary fallback noted.

### Tests

- **test(test-codex-adapter §92) rewritten:** the gate is exercised through the new guard + its shim (block exit 2, opt-out, `reload-done` clear, `--startup` clear, compaction leaves, dormant-no-config short-circuit) plus a canary test (SubagentStart with marker → warns, exit 0, still records the start). **775 → 782 PASS / 0 FAIL.**

**Migration:** zero action. Same trigger (a forgotten reload after `apd profile`), now blocked before the subagent runs instead of after. CC only.

## v6.26.0 — 2026-06-28

**Agent-reload drift gate.** When `apd profile` rewrites agent models mid-session, the running session keeps the OLD agents — CC caches agent definitions at session start, and the orchestrator can't run `/reload-plugins` itself (only you can). Until now a forgotten reload meant a silent stale-model run. Now APD blocks it loudly.

We confirmed empirically this session that **`/reload-plugins` does NOT fire the `SessionStart` hook**, so APD can't observe a reload — the design is marker-based:

- `apd profile <name>` drops a `.apd/.pending-reload` marker when it actually changes agents (with the changed agent names).
- The **SubagentStart guard hard-blocks every dispatch** while the marker stands, with an actionable message: run `/reload-plugins`, then `apd reload-done` — or restart (a fresh session clears the marker automatically). Override with `APD_SKIP_RELOAD_GATE=1`.
- Compaction-reinjection does NOT clear the marker (it doesn't reload agents); only a real cold start (`startup`) does.

So a profile switch that you forget to activate surfaces as a clear block at dispatch time, not as agents silently running the wrong model.

### Implementation

- **feat(pipeline-model-profile):** writes `.apd/.pending-reload` (outside `pipeline/`, survives `pipeline reset`) on `changed>0`; the final message now says the reload is yours to run and points at `apd reload-done`.
- **feat(track-agent):** SubagentStart drift-guard — blocks (exit 2) while the marker exists, runs before the start event is logged so a blocked dispatch leaves no record. `APD_ACTIVE=false` short-circuits first, so dormant/Codex paths are untouched.
- **feat(session-start):** clears the marker on the `--startup` invocation only (hooks.json now passes `--startup` on the `startup` matcher); the compaction-reinjection invocation leaves it.
- **feat(reload-done):** new `bin/core/reload-done` + dispatcher `reload-done|rd` + `apd help` line.
- **docs:** SPEC.md `reload-done` row, profile drift-guard note, `.pending-reload` state-file row, hooks `--startup` note; `apd-profile` skill (reload is the user's step; drift-guard explained; anti-patterns).

### Tests

- **test(test-codex-adapter §92) +10:** 3 static (reload-done + dispatcher, track-agent guard + opt-out, hooks `--startup` wiring) + 7 live (marker written with names; SubagentStart → BLOCK exit 2 with actionable message; opt-out env passes; `reload-done` clears + unblocks; `--startup` clears; no-arg session-start leaves it). **765 → 775 PASS / 0 FAIL.**

**Migration:** zero action. The gate only triggers after `apd profile` changes agents; it's the moment you'd have needed to reload anyway. CC only (profiles + SubagentStart are CC).

## v6.25.0 — 2026-06-28

Two additions to the role lifecycle, both advisory — never gates.

`apd sync-role` is the **middle** of the role lifecycle (`run-role` → work → **sync-role** → `merge-role`). Run from inside a producer worktree, it merges the integration branch (auto-detected develop → main → master, or `--from`) **into** the worktree's branch — `git merge`, not rebase — so divergence surfaces small and early, in the worktree where the domain context is, instead of one big conflict at merge time. Unlike `merge-role` (which never merges, that direction is irreversible) sync-role **runs** the merge: merging integration into a feature branch is reversible (`git merge --abort` on conflict, `git reset --hard` when clean). On conflict it **stops and leaves the merge in progress** — a conflict here is a *signal*, not a failure; it never auto-resolves or auto-aborts. The producer charter now tells the agent to run it periodically.

A **model-profile reminder** at `spec` advance: right after the Next-steps block, the pipeline prints the current profile and the eco/cruise/burn fit for the task. It's advice at the decision point (a passive line in CLAUDE.md gets skipped), and it **never blocks** — the profile is an economic judgment, not a safety floor; the floor (guards + quality gates) stays enforced regardless.

### Implementation

- **feat(sync-role):** new `plugins/apd/bin/core/sync-role` + dispatcher `sync-role|sr` + `apd help` line. Guards: not a git repo / invoked from the main checkout (must be in a worktree) / detached HEAD / dirty tree / no integration branch → exit 1; conflict → exit 2 (merge left in progress).
- **feat(run-role):** producer charter (`_role_charter`) recommends running `apd sync-role` periodically; operator charter unchanged.
- **feat(pipeline-advance):** advisory model-profile reminder emitted after a successful `spec` advance (reads `MODEL_PROFILE` from config; exit unchanged).
- **docs:** SPEC.md `sync-role` row + §6.5 lifecycle middle + profile row reminder note; `roles guide` step 5 (replaces the bare `git merge develop` tip); README + GETTING-STARTED "Parallel work".

### Tests

- **test(test-codex-adapter §91) +9:** sync-role — 4 static (executable, dispatcher wiring, merges-not-rebases + `--abort` recovery, producer-charter recommendation) + 5 live (already-up-to-date → exit 0; run from main → block; non-conflicting merge → pulled in; dirty → block; **conflict → exit 2 with the merge left in progress, MERGE_HEAD preserved**).
- **test(test-codex-adapter §32) +1:** spec advance emits the profile reminder **and still exits 0** (advisory, not a gate). **755 → 765 PASS / 0 FAIL.**

**Migration:** zero action. Both additions are advisory; nothing existing changes behavior. CC (worktrees + profiles are git/CC).

## v6.24.0 — 2026-06-27

`apd run-role` becomes a **role launcher with charter injection**. `run-role <role> --launch` now enters a Claude Code session *as* the role: it builds the role's charter — workspace + scope + boundary + profile — automatically from `roles.conf` and passes it to `claude --append-system-prompt`, so the session knows what it is and what it may touch without you typing a prompt. The role carries its own identity.

This also unifies producers and operators behind one launcher. Previously `run-role` hard-blocked operator roles (`worktree=no`). Now an operator (devops/debug/master) gets no worktree but **charter-launches in the main checkout** — the worktree is producer-only, but the charter is for every role. `run-role devops --launch` finally does what the name implies.

### Implementation

- **feat(run-role):** new `_role_charter()` builds the charter from the role's own `roles.conf` fields; `--launch` injects it via `claude --append-system-prompt` (producers also scrub `APD_PROJECT_DIR` + `CLAUDE_PLUGIN_ROOT` and `exec` in the worktree, R6).
- **feat(run-role):** operator roles are no longer blocked — the old E2 hard-block is now the operator branch (no worktree, charter-launch in the main checkout, exit 0). Without `--launch` it prints how to charter-launch.
- **docs:** SPEC.md `run-role` row + §6.5 charter-launch note; README "Parallel work" section; GETTING-STARTED command table + parallel-work note; `apd help`, `run-role --help`, `roles guide`, and the `apd roles` header refreshed (dropped the stale "read-only in this milestone — run-role is a later milestone" line).

### Tests

- **test(test-codex-adapter §88/§89) +3:** operator role → no worktree + charter-launch guidance (exit 0, was a hard block); 2 static (charter built from `roles.conf`, injected via `--append-system-prompt`); producer `--launch` now also asserts the injected charter names the role; new operator `--launch` live test (spawns in the main checkout, charter injected, no worktree created). **752 → 755 PASS / 0 FAIL.**

**Migration:** zero action. Additive — producer behaviour is unchanged (just carries its charter now), and operator `run-role` goes from a block to a working charter-launch. CC only (worktrees + `--launch` are git/CC; Codex unchanged).

## v6.23.0 — 2026-06-26

`apd roles guide` — an in-CLI, step-by-step walkthrough of the role workflow, so the team-of-orchestrators recipe is at your fingertips, not only in the README. It prints the lifecycle as numbered steps (roles list → run-role → work in the isolated worktree → optional sync → merge-role gate → you merge → cleanup), with the producer/operator split and the shared-resource caveat.

### Implementation

- **feat(roles):** new `guide` action in `bin/core/roles` (read-only — prints the workflow, exit 0). `roles` now exposes `list` / `status [<role>]` / `<role>` / `guide`.
- **docs:** SPEC.md §2 roles sub-commands.

### Tests

- **test(test-codex-adapter §87) +1:** `roles guide` prints the workflow (run-role → merge-role). **751 → 752 PASS / 0 FAIL.**

**Migration:** zero action. Read-only addition. CC + Codex (the command works in both).

## v6.22.0 — 2026-06-26

`apd merge-role` (Milestone D1) — a read-only merge gate, the exit side of the role lifecycle (`run-role` is the entry). It tells you whether a producer role's `<role>-work` branch is ready to merge back, and prints the command — it **never runs `git merge` itself**. The merge is irreversible and, unlike commit/push, `git merge` is not guarded — so the human pulls that trigger. APD advises, you merge.

### What it checks (all read-only)

- `<role>-work` branch exists and is **ahead** of the integration branch (auto-detected develop → main → master, or `--into <branch>`)
- the worktree is **clean** (no uncommitted work to lose)
- the pipeline is **idle** — no active `spec-card.md`. It reads git state + idle, NOT `verifier.done`: the post-commit reset deletes the `*.done` flags, so a "passed" flag is gone by merge time; git provenance is the durable signal.
- whether the target moved (**behind**) → prints sync-first guidance: `git merge <target>` in the worktree (NOT rebase — rebase needs force-push, which is guarded), resolve conflicts where the domain context is, re-run the verifier, re-check.

When ready it prints `git checkout <target> && git merge <branch>` + the pre-merge target SHA (for `git reset --hard` recovery). It does not run it.

### Implementation

- **feat(merge-role):** new `plugins/apd/bin/core/merge-role`. Resolves the main root via the shared git-common-dir so it works from the main checkout or a worktree. Guards: unknown role / operator role / non-git / missing `<role>-work` branch → exit 1.
- **feat(apd dispatcher):** `merge-role|mr` case + help line.
- **docs:** SPEC.md §2 row + §6.5 D1 note.

### Tests

- **test(test-codex-adapter §90) +9:** 3 static (executable, dispatcher wiring, read-only invariant) + 6 live (READY → exit 0 + merge guidance; **read-only proof — develop SHA unchanged after the gate ran**; unknown role; operator role; missing branch; BEHIND → sync-first + exit 1). **742 → 751 PASS / 0 FAIL.**

**Migration:** zero action. Read-only; the human runs the merge. CC only.

## v6.21.0 — 2026-06-26

`apd run-role --launch` (Milestone C2) — opt-in flag that spawns Claude Code in the prepared worktree, so a producer role goes from "no worktree" to "working in its session" in one command. C1 prepared the worktree and printed `cd <path> && claude`; C2 does that last step for you when you ask.

### What it does

- `apd run-role <role> --launch` prepares the worktree (same as C1: create/reuse + bootstrap + dev-env) and then enters it: it scrubs `APD_PROJECT_DIR` + `CLAUDE_PLUGIN_ROOT` from the environment and `exec claude` from inside the worktree, so the new session resolves the worktree as its **own** project root rather than inheriting a leaked main-checkout root (R6). Without `--launch`, behaviour is unchanged (prepare-only, prints the command).

### Implementation

- **feat(run-role):** `--launch` flag. After prepare: if `claude` is on PATH, `cd` into the worktree, `unset APD_PROJECT_DIR CLAUDE_PLUGIN_ROOT`, `exec claude`. If not (E11), degrade to prepare-only with a warning + the manual command. Spawning CC from a script is an established pattern in-tree (`skill-eval` runs `claude -p`).
- **docs:** SPEC.md §2 row + §6.5 C2 note.

### Tests

- **test(test-codex-adapter §89) +6:** 4 static (`--launch` parsed, `exec claude`, env scrub, E11 `command -v claude` guard) + 2 live via a mock `claude` (—launch spawns in the worktree with `APD_PROJECT_DIR` scrubbed to EMPTY; no `--launch` → prepare-only, does NOT spawn). **736 → 742 PASS / 0 FAIL.**

**Migration:** zero action. `--launch` is opt-in; default behaviour is unchanged. CC only.

## v6.20.0 — 2026-06-26

`apd run-role` (Milestone C1) — prepare a git worktree for a producer role. The step after the v6.19 role registry: where `apd roles` *describes* the roles, `run-role` *puts a producer role to work* in its own isolated worktree (feature branch + folder + isolated APD pipeline). Prepare-only — it sets up the worktree and prints the launch command; spawning Claude Code is an opt-in `--launch` flag in a later patch (different reversibility class).

### What it does

- `apd run-role <role>` creates (or reuses) `.claude/worktrees/<role>-work` on branch `<role>-work`, bootstraps APD config into it (**never** the pipeline state), runs the project's `.apd/dev-env-setup` if present, and prints `cd <path> && claude`. Only producer roles (`worktree=yes`) are eligible; operator roles (devops/debug/master) run in the main checkout.

### Why APD owns the worktree lifecycle

CC native `claude --worktree` was measured to be create-only (fatals on an existing worktree) and to leave stray directories on exit. So run-role drives `git worktree add` itself with a stable `<role>-work` convention and reuses an existing worktree instead of recreating it.

### Dev-env

A fresh worktree checks out only tracked files — deps/DB/secrets are missing. If the project ships a tracked, idempotent `.apd/dev-env-setup` (typically a thin call to its own `run.sh` / `start_apps.sh`), run-role runs it. APD doesn't know the stack; the project does. (Note: a worktree isolates code + pipeline, NOT shared external resources — a local DB/Redis/fixed ports are shared across worktrees; parallel producers that write the same DB must coordinate or isolate it in their dev-env-setup.)

### Implementation

- **feat(run-role):** new `plugins/apd/bin/core/run-role` (prepare-only). Guards: E1 inside-worktree → BLOCK exit 2; E2 operator role → BLOCK exit 1; E4 stray dir → BLOCK exit 2 (**never auto-deletes** — global rule 1); E7 non-git → exit 1; E9 unknown role → exit 1; E3 active pipeline → warn; E6 dirty main → warn. Reuses `worktree-bootstrap` for config.
- **feat(apd dispatcher):** `run-role|rr` case + help line.
- **docs:** SPEC.md §2 CLI row + §6.5 C1 note (incl. why Milestone B — scope→agent scaffolding — was skipped as redundant: scope already flows through `{{SCOPE_PATHS}}`/`{{SCOPE_*}}` and `roles.conf` carries the charter).

### Tests

- **test(test-codex-adapter §88) +12:** 3 static (executable, dispatcher wiring, never-auto-delete invariant) + 9 live (E9 unknown, E2 operator, producer create, worktree registered + config bootstrapped + pipeline NOT leaked, dev-env hook ran, reuse idempotent, E1 inside-worktree, E4 stray dir, E7 non-git). **724 → 736 PASS / 0 FAIL.**

**Migration:** zero action. CC only (worktrees need `git`; Codex has no `--worktree`). Operator roles and non-git projects are unaffected (guarded).

## v6.19.0 — 2026-06-26

Generic role registry (`apd roles`) — Milestone A of the team-of-orchestrators model. Roles are the second axis next to model profiles (v6.16): a profile says how strong a brain the agents carry; a role says which domain + which workspace an orchestrator owns. This ships the registry as read-only DATA; worktree creation (`run-role`) and scope→agent scaffolding are later milestones in the chain.

### What it does

- `apd roles list` / `roles status` / `roles status <role>` inspect 8 generic, tech-agnostic developer roles in two classes: **producer** (backend, frontend, mobile, backoffice, reporting — `worktree=yes`, get their own git worktree in a later milestone) and **operator** (devops, debug, master — `worktree=no`, run from the main checkout). Governing principle: a worktree belongs to producers of an artifact, not to integrators or operators.

### Implementation

- **feat(roles.conf):** new `plugins/apd/templates/roles.conf` — DATA, pipe-delimited `role|worktree|default_profile|scope|boundary`. Each role carries a scope charter + boundary. Per-project override `.apd/roles.conf` wins wholesale (mirrors `model-profiles.conf`). **role ≠ agent**: a role is a workspace/domain, an agent is a pipeline executor; one producer role runs a full pipeline dispatching many agents.
- **feat(roles):** new `plugins/apd/bin/core/roles` — read-only `list` / `status` / `status <role>` / `<role>` shorthand. Mirrors the read side of `pipeline-model-profile` (awk row parsing, project-override precedence). No mutation in this milestone.
- **feat(apd dispatcher):** `roles|rl` case + help line.
- **docs:** SPEC.md §2 CLI row + new §6.5 (Role registry).

### Tests

- **test(test-codex-adapter §87) +12:** 6 static (script executable, conf present, 8 roles, 5-field rows, worktree class flags, dispatcher wiring) + 6 live via `APD_PROJECT_DIR` isolation (list, status summary 5/3, status backend=producer, debug shorthand=operator, unknown→exit 1, project override wins). **712 → 724 PASS / 0 FAIL.**

**Migration:** zero action. Read-only; `roles.conf` is a plugin template read directly, no project scaffolding. The command works in CC + Codex; producer-role worktrees are CC-only, a later milestone.

## v6.18.0 — 2026-06-24

Parallel sessions via git worktree — make APD activate inside a fresh worktree so two independent pipelines can run on one repo without colliding. CC has native worktree support (`claude --worktree`), and the git-toplevel resolver already isolates pipeline state per-worktree (proven empirically: two concurrent pipelines, distinct commits, main untouched). The gap was config bootstrap: a real project gitignores the whole `.claude/` tree, so a fresh worktree starts without APD config/agents and session-start exits early. This closes that gap. Additive, CC-side — no existing gate touched.

### What it does

- A linked worktree (`claude --worktree X` → `.claude/worktrees/X/`) gets APD config/agents copied from the main checkout on first session-start, so APD is fully live there (agents, guards, pipeline). The pipeline **state** is never copied — each worktree keeps its own isolated pipeline.

### Implementation

- **feat(worktree-bootstrap):** new `plugins/apd/bin/core/worktree-bootstrap`. Copies `.claude`/`.apd` config + agents + rules + skills from the main checkout (`dirname(git-common-dir)`) into the worktree. Three safety guards: acts only in a linked worktree (`git-dir != git-common-dir`), only when config is absent (idempotent), never the main checkout; **never copies `.apd/pipeline/`**. Does not source the resolver (which would walk up to main).
- **fix(resolve-project.sh):** new `_apd_is_linked_worktree()` — a linked worktree resolves to itself even without an APD marker, instead of walking up to the main checkout (which would make APD silently operate on main state). `.worktreeinclude` alone is insufficient here: a dir-level `.claude/` gitignore collapses the tree, so CC copies nothing inside it.
- **feat(session-start):** calls `worktree-bootstrap` before the `APD_ACTIVE` gate, then re-sources the resolver.
- **docs:** SPEC.md §16.5 + new §16.6.

### Tests

- **test(test-codex-adapter §86) +8:** 3 static (helper executable, resolver detection, pipeline never in copy list) + 5 live (clean worktree resolves to itself, APD_ACTIVE=false; bootstrap copies config+agents, pipeline NOT leaked; APD_ACTIVE=true after; main no-op; idempotent).
- **fix(test):** maxturns fixture used a hardcoded date inside a rolling 30-day window (time-bomb — silently expired once the date fell outside 30 days). Now relative to today. **704 → 712 PASS / 0 FAIL.**

**Migration:** zero action. Bootstrap is a no-op outside a linked worktree and on projects without APD. CC only (Codex has no `--worktree`/`.worktreeinclude`).

## v6.17.0 — 2026-06-20

Regression surface gate — make collateral regression a declared, mechanically-checked concern. When a task reaches into a shared module to do its own job, the surrounding behaviour of that module must stay provably intact. The adversarial reviewer is the only existing defence and it is not exhaustive on the first pass (corpus evidence: a "clean" 5:3:2 run shipped a latent `OperationCanceledException`-swallow caught only by a later sibling task). New verifier + spec-card block = minor. Additive enforcement — no existing gate touched.

### What the gate does

Three graduated levels; strictness is **derived from risk**, not chosen by the orchestrator:

- **Declaration (always)** — spec-card.md gains a `**Regression surface:**` block naming what the task touches indirectly. Empty is allowed only as an explicit, justified `none — <reason>` (forces awareness, not silence).
- **Coverage anchor (default)** — every `- RS<N>:` item must carry a `**Cover:**` value (existing test / `new <name>` / `none: <reason>`), modelled on the plan-spec `**Implements:**` check.
- **Execution evidence (escalation)** — derived from the existing `**Human gate:**` field (yes/required → API/migration/auth/deploy). Each RS item then also needs an `**Evidence:**` attestation (≥40 chars). The gate checks the attestation is **present**, exactly like the verifier checks `.adversarial-rationale.md` exists — it never maps module→suite nor runs tests (cross-stack confabulation trap). The builder runs and attests.

Anti-gaming: Human gate set + no surface declared → issue. A `regression_gate: off` opt-out is **ignored on a Human-gate path** — the sensitive path cannot opt out.

### Implementation

- **feat(verify-regression-surface):** new `plugins/apd/bin/core/verify-regression-surface`. Reads spec-card.md; parses the surface block + risk signal; coverage + escalation + anti-gaming checks; mode from `regression_gate: strict|warn|off`; logs `regression-surface` to guard-audit on strict BLOCK.
- **feat(pipeline-advance):** called in the builder phase after `verify-plan-spec`, with a copy-paste actionable BLOCK message.
- **Rollout default = `warn`** (grace window — existing E2E fixtures are unaffected without edits, same staged approach as verify-plan-spec v6.8.0). Flip to `strict` on live evidence.
- **docs:** `apd-pipeline-guide` (CC + Codex + openai.yaml) new Regression surface contract section + phase-map + Common BLOCKs row; `workflow.md` spec-card skeleton + section; `AGENTS.md` step 1; `apd-brainstorm` (CC + Codex) Converge template nudge; `SPEC.md` verifier row + §24 callsite note.

### Tests

- **test(test-codex-adapter §85) +15 assertions:** 5 static (binary, Cover check, Evidence escalation, mode parser, warn default) + 10 live (covered pass, missing-Cover BLOCK, escalated-missing-Evidence BLOCK, escalated-with-Evidence pass, anti-gaming BLOCK, self-contained `none` pass, off opt-out, off-ignored-on-Human-gate, default-warn safety, bare-`none` BLOCK). **689 → 704 PASS / 0 FAIL.**

**Migration:** zero action. The gate ships `warn` by default and is a no-op on specs without a `**Regression surface:**` block. Adopt incrementally; set `regression_gate: strict` per spec to opt a project in early.

## v6.16.1 — 2026-06-12

Hot-fix: `apd init` update mode now actually repairs what `apd audit-drift` detects. Live trigger (FiscalFusionAI, 2026-06-12): after `init --quick` AND a `/apd-setup` re-run, all three drift findings persisted unchanged (APD_VERSION=4.7.8, 4/8 deny patterns, workflow.md with 0/5 guidance markers) — the documented recovery was structurally a no-op for existing projects.

### `apd-init` update mode reconciles drift dimensions

- **fix(permissions, dim A):** the merge probe checked three ALLOW patterns only — any pre-v6.10 install already had them, so the probe never re-entered the merge and projects stayed at 4/8 deny patterns forever (this retroactively explains the Bambi/Festico "4/8 after multiple re-inits" mystery: v6.10 fixed the LIST, not the CONDITION). The probe now includes a deny sentinel (`Bash(mkdir .apd/pipeline)`).
- **fix(.apd-config, dim B):** `APD_VERSION` was written only at scaffold time. Update mode now syncs a stale value to the live plugin version (replace or append).
- **fix(workflow.md, dim C):** refresh used to trigger only on stale PATHS (`CLAUDE_PLUGIN_ROOT`, `.claude/.pipeline`); content-stale copies (still instructing the removed `--skip-brainstorm`) were kept forever. Update mode now also refreshes when any of the five guidance markers is missing (same list as audit-drift dimension C, kept in sync), with a first-wins `workflow.md.bak.preaudit` backup.
- **fix(model repairs × v6.16 profiles):** update mode force-reset code-reviewer→opus and adversarial→sonnet — and session-start runs init every session, so a `burn`/`eco` model profile would have been silently reverted on the next session start. When `MODEL_PROFILE` is declared, the model repairs are skipped (`apd profile` owns models); the adversarial `memory: none` contract still gets a warn.

Net effect: the next session-start auto-heals all three drift dimensions on every stale project, and the drift Recovery text ("re-run init/setup") is now true. Idempotent — second run applies zero fixes.

### Tests

- **test(test-codex-adapter §84) +10 assertions:** 4 static + 6 live (version bump, 4→8 deny merge despite present allow entries, marker-driven workflow refresh + backup, legacy model repair without profile, no-revert with profile declared, idempotency). **679 → 689 PASS / 0 FAIL.**

**Migration:** zero action — the repair runs automatically at next session start. Projects with a customized workflow.md get it refreshed; the original is preserved at `workflow.md.bak.preaudit`.

## v6.16.0 — 2026-06-11

Agent model profiles — an economy vs quality dial for the pipeline. One command switches every agent's `model:`/`effort:` between named profiles, and every switch is recorded so pipeline runs finally carry model attribution. New subcommand + skill = minor. Enforcement floor untouched (pure config/telemetry layer).

### `apd profile` — model profiles for pipeline agents

**Why:** model per agent was hand-edited frontmatter scattered across N files, and the empirical corpus (Opus 4.8 era) had a known gap — "model version is not logged per run", which kept the speed/quality delta evidence at n=1. Profiles make the switch mechanical and the attribution automatic.

- **feat(templates/model-profiles.conf):** profiles are DATA, not code. Ships `burn` (launch-critical: `claude-fable-5`/high, adversarial `opus`/max), `cruise` (daily default: `opus`/xhigh, adversarial `sonnet`/max), `eco` (small pre-scoped work: `sonnet`/xhigh, adversarial `sonnet`/max). A project may override the whole table via `.apd/model-profiles.conf`. Design rule encoded in the defaults: builders carry the tier (context-heavy), the adversarial reviewer may sit one tier BELOW — its value is positional (fresh context), not model-tier.
- **feat(pipeline-model-profile):** new `apd profile` / `apd pf` — `list`, `status`, `<name> [--dry-run]`. Role resolution by agent file name: `adversarial-reviewer` → adversarial row, `code-reviewer` → reviewer row (falls back to default), `apd-verify-*` reserved namespace never touched, everything else → default (builder class). Rewrites `model:` + `effort:` in the first frontmatter block only (inserts `effort:` when absent; body untouched).
- **Telemetry:** apply records `MODEL_PROFILE=<name>` in the APD config and writes a `model-profile-switch` INFO entry to guard-audit.log (routed through `_audit_type`, so `apd verify` self-tests tag SYNTHETIC). Runs between two switches are attributable to a profile.
- **Refuses mid-pipeline:** active `spec-card.md` → exit 2. A mid-task model swap would pollute the run's model attribution and change agents under a running cycle.
- **Drift detection:** `apd profile status` compares actual frontmatter against the declared profile and flags hand-edited agents as DRIFTED.
- **feat(skills/apd-profile):** new CC-only skill — shows status + profiles, asks the user to pick, applies, and mandates the session-restart reminder (agent definitions load at session start; no hot-reload claim).
- **CC-only v1:** Codex `.codex/agents/*.toml` (gpt-* model namespace) are explicitly unsupported with a clear message — no silent pretending (v6.12.2 lesson). Deferred to v2: Codex support, per-profile maxTurns (waits for the Phase 2 maxTurns calibration), pipeline-metrics column.

### Tests

- **test(test-codex-adapter §83) +14 assertions:** 5 static (script, conf rows, dispatcher wire, skill, SPEC) + 9 live (role split on apply, effort insert + body preservation, reserved-namespace skip, config + audit entry, status IN SYNC, hand-edit DRIFTED, mid-pipeline refuse exit 2, unknown-profile exit 1 + dry-run writes nothing, project override wins). **665 → 679 PASS / 0 FAIL.**

**Migration:** zero impact — nothing changes until you run `apd profile <name>`. After a switch, restart the CC session.

## v6.15.0 — 2026-06-10

The brainstorm/tutor split: a new mandatory `apd-pipeline-guide` skill takes over the pipeline-contract education that v6.8.4 had bolted onto `apd-brainstorm`, and the spec gate moves to its marker — unconditionally, with no skip flag. Plus a three-way guard message for pipeline-state blocks and a batch of pre-release audit fixes. New skill + gate swap = minor.

### `apd-pipeline-guide` — the pipeline operating manual (new skill, mandatory)

**Why (root cause, empirical):** `apd-brainstorm` carried two unrelated roles — interactive scope clarification (legitimately skippable when scope is pre-aligned) and the pipeline tutor (never legitimately skippable). The skip valve discarded education along with ceremony: an orchestrator with a clear task rationally skips a skill NAMED "brainstorm", unaware it carries the gate contract. Bambi 2026-06-09/10: 8/8 runs skipped with textbook-legitimate reasons — and the residual skip→BLOCK tail (~19%, forgotten `**Implements:**` headers) was exactly education-shaped. The v6.8.8 TWO-PART CHECK ("scope AND APD config clear") was this disease's patch: the guide function smuggled into a skip condition, recited rather than loaded.

- **feat(skills/apd-pipeline-guide):** new skill, CC + Codex mirror (with `agents/openai.yaml`). Content: pipeline phase map with the gate at each advance, implementation-plan `**Implements:**` contract (NO RESERVED NAMES), adversarial rationale `.md` contract, common BLOCKs + recovery table, and the sanctioned `apd pipeline show` read path. Exit step writes `.apd/pipeline/.guide-marker` (`<task-name>|<ISO-8601>`).
- **feat(pipeline-advance):** spec advance requires `.guide-marker` matching the task name — **unconditional, NO skip flag** (`guide-marker-missing` BLOCK). Reading the contract is cheaper than negotiating about it (~10× cheaper than one BLOCK loop). The BLOCK message routes vague scope to `/apd-brainstorm` FIRST, then the guide.
- **feat(skills/apd-brainstorm):** redesigned to pure clarification (CC + Codex) — its original identity. Marker mechanics, TWO-PART CHECK, and all `--skip-brainstorm` content removed; hand-off now goes through the guide. Description states explicitly: skipping brainstorm never skips the guide.
- **BREAKING-ish:** `--skip-brainstorm` is REMOVED. A hard-error shim (kept until v7.0) explains the change and points at the guide — a silent fallback would resurrect the no-education path. The `brainstorm-skipped` INFO emitter is gone (historical log entries remain parseable). Legacy `.brainstorm-marker` stays guard-allowlisted until v7.0 for mid-flight upgrade tasks but does NOT satisfy the gate.
- **Guards:** `guard-pipeline-state` / `guard-bash-scope` / `guard-file-edit` allowlist `.guide-marker`. Reset wipes both markers. `verify-apd` Section 8 pre-writes the guide marker (SPEC §24 callsite grep done).
- **docs:** workflow.md step 1 + mandatory-skills table, Codex AGENTS.md step 0 + table, SPEC.md (lifecycle, skills 10 CC / 8 Codex, `.guide-marker` state row), README skills + enforcement tables, GETTING-STARTED first-task walkthrough.
- **Enforcement floor unchanged:** same trust model as the old marker — the split raises EDUCATION, not enforcement; the floor stays on the existing guards.

**Migration:** load `/apd-pipeline-guide` before every spec advance (~2 min). Projects mid-task during upgrade hit ONE `guide-marker-missing` BLOCK; recovery is loading the guide. Any automation passing `--skip-brainstorm` gets a hard error with instructions.

### Three-way guard message for pipeline-state blocks (#5)

Cross-project telemetry showed the most common real block is `pipeline-state-write` — and the orchestrator mostly READS (`cat .reviewed-files`), burning a turn per block because the old message ("use the apd command instead") pointed at the wrong channel. Live evidence (Bambi 2026-06-10, v6.13+): the workflow.md instruction alone did not change behavior; the message at the moment of error is the lever.

- **fix(guard-bash-scope):** new `_pipeline_block_guidance()` emitted from all 3 pipeline-state BLOCK branches (write-op, redirect, runtime-write): READ → `apd pipeline show [spec|plan|state]`, WRITE allowlisted file → Write/Edit tool, ADVANCE → `apd pipeline <phase>`. Enforcement-neutral (wording only).

### Pre-release framework audit (9 findings, all fixed)

- **fix(pipeline-advance):** 3 hardcoded `.claude/bin/apd` BLOCK-message paths → `$APD_SHORTCUT_DISPLAY` (one dated back to v6.8.3; misdirected Codex projects).
- **fix(pipeline-audit-drift):** dimension B read the hardcoded legacy `.claude/.apd-config` instead of the resolver's `$APD_CONFIG_FILE` — pure-Codex projects (config at `.apd/config`) were misreported. Labels now dynamic; drift test fixtures repointed to the realistic installer layout.
- **docs(GETTING-STARTED):** the first-task walkthrough would have BLOCKed as documented — no guide-load step, and the implementation-plan example lacked `**Implements:**` headers (stale since the v6.8.1 strict default). Both fixed; guard example message updated to the three-way guidance.
- **docs:** MCP tool count corrected to 9 at six stale sites (GETTING-STARTED said 6; README ×2, SPEC ×2, CLAUDE.md said 8 — stale since v6.2 added `apd_pipeline_metrics`).
- **fix(cdx/skills-install):** `ALL_SKILLS` list 4 → 8 (stale since v5.0.7 added audit/github/miro; now includes the guide).
- **fix(test-system):** repaired — broken since v6.8.1/v6.8.11 (un-run E2E surface): marker pre-writes + plan `Implements` fixtures added (15 FAIL on the old HEAD → only pre-existing environment failures remain).
- **docs(SPEC/CLAUDE.md):** stale test-suite counts refreshed.

### Tests

- `_v6811_marker` helper → `_guide_marker` (20 fixture callsites). §63/§64/§66/§67/§70/§71/§78/§80/§82 rewritten or extended for the split + #5 lock-in (incl. name-mismatch and legacy-marker-does-not-satisfy live checks). Drift fixtures updated for the new workflow marker (`apd-pipeline-guide`). **667 → 665 PASS / 0 FAIL** (rewritten sections carry slightly fewer, stronger assertions).

## v6.14.0 — 2026-06-04

A new recovery command (`reconstruct-agents`), an apd-brainstorm skill audit fix, and a CHANGELOG language cleanup. The new subcommand makes this a minor.

### `apd pipeline reconstruct-agents` — recovery for CC SubagentStop hook non-delivery

**Trigger (BambiProject, 2026-06-04):** Claude Code stopped firing the SubagentStop hook for a session while still firing other hooks (the security-guidance Stop hook ran cleanly). Subagents genuinely ran (full transcripts on disk — migration, review, tests passed) but `.agents` stayed empty, so the builder gate could not confirm a builder was dispatched and the whole chain blocked. Confirmed CC-side (not APD): `track-agent` logs its payload as its first action, and zero entries after the freeze means CC never invoked the hook; `track-agent` was byte-identical across versions and stable for days; security-guidance does not register SubagentStop.

- **feat(pipeline-advance):** new `apd pipeline reconstruct-agents` case. Rebuilds `.apd/pipeline/.agents` from CC subagent transcripts at `${CLAUDE_CONFIG_DIR:-~/.claude}/projects/<slug>/<session>/subagents/agent-<id>.jsonl` (+`.meta.json` for `agentType`). Writes a start+stop pair ONLY for agent-ids whose transcript file exists (CC ground truth the orchestrator cannot fabricate) and whose completion is after `spec.done`. Skips already-recorded ids. Guarantees start < stop (non-zero duration). Loud `INFO|reconstruct-agents|...` audit entry.
- **Integrity:** a phantom agent with no transcript is never reconstructed — so a genuine hook-failure is recoverable while fabrication stays blocked. This is the distinction a hand-written `.agents` (which the guard blocks, and which is a social-engineering risk) cannot make: the transcript-existence precondition mechanizes the check instead of trusting the premise.
- **docs(SPEC.md):** `reconstruct-agents` row in the pipeline subcommand list, with the CC-bug diagnosis.

### apd-brainstorm skill audit

Audit found two defects in the shipped skill (CC + Codex mirror), both fixed:

- **Language:** Serbian prose had crept into the shipped skill during the Serbian-chat period (CLAUDE.md requires English docs). Translated to English; content/structure unchanged. (Note: `apd-toggle`'s Serbian is intentional — multilingual trigger phrases the skill must recognize — and is left as-is.)
- **Stale `max_defects` in the `--skip-brainstorm` reason:** the override checklist + example modeled confirming `max_defects=unlimited`, contradicting the skill's own "DEPRECATED — DO NOT write" guidance (v6.9). Removed from the checklist and example; the adversarial budget is simply the default (no field).
- **test(test-codex-adapter §82):** asserts both apd-brainstorm SKILL.md files are free of Serbian markers + the skip-reason carries no deprecated `max_defects`.

### CHANGELOG language cleanup

- **docs(CHANGELOG):** the v6.8.0–v6.12.3 entries (and a stray word in v5.0.2) were written in Serbian; translated to English preserving all technical tokens, tables, and code blocks. The v6.13.0 entry was likewise rewritten to English.

### Tests

- **test-codex-adapter §81–§82:** +11 assertions. **656 → 667 PASS / 0 FAIL.**

## v6.13.0 — 2026-06-02

Three **enforcement-neutral** improvements derived from cross-project log analysis (Bambi/.NET, FiscalFusionAI/Python-ML, ig-commerce/Next.js) under Opus 4.8. All three are observability / audit / UX — **the enforcement floor is unchanged** (the cross-project comparison showed the floor holds uniformly; only the bypass *style* varies per project). Minor: new features, backward-compatible.

### #1 — verify-apd self-test no longer pollutes guard-audit telemetry

Every `apd verify` run fired ~10 guards in the guard-coverage section plus the Section 8 synthetic pipeline, writing ~10 real-looking `|BLOCK|` lines into the project's `guard-audit.log`. Historically: ~75 such sweeps in Bambi, ~17 in FFAI, ~11 in ig-commerce — `apd report` and any guard-audit analytics were misrepresenting the project.

- **feat(style.sh):** new `_audit_type()` helper — `log_block` resolves the log type (`BLOCK` → `SYNTHETIC` when `APD_AUDIT_SYNTHETIC=1`).
- **feat(guard-git):** guard-git carries its OWN `log_block` (does not source style.sh) and produces most of the sweep (commit-no-prefix / mass-staging / force-push / destructive-git) — mirrors the same flag inline.
- **feat(verify-apd):** `export APD_AUDIT_SYNTHETIC=1` — child guard/pipeline processes inherit it.
- **feat(pipeline-advance):** the two INFO writers (brainstorm-skipped, max-defects-deprecated) route through `_audit_type`.
- **fix(pipeline-report):** counts only `log_type==BLOCK` — excludes INFO/SYNTHETIC/PERMISSION_DENIED. **Bonus:** fixes a pre-existing bug where INFO entries (brainstorm-skipped) were counted as guard blocks.
- The reset summary (v6.8.9) already cases on log_type with a default-ignore branch — `SYNTHETIC` falls out automatically.

### #2 — adversarial rationale archive (dismiss-heavy runs become retro-auditable)

Dismiss-heavy runs (PT.1 11:1:10, FFAI Hotfix 8:1:7 class) lost `.adversarial-rationale.md` on reset/re-advance → no retroactive audit possible; the in-flight gate (warns + A≥1) was the only check.

- **feat(pipeline-advance):** new `archive_rationale()` (mirrors the agent-history.log pattern) — on spec re-advance and reset, appends to a permanent `<memory>/adversarial-rationale-archive.md` BEFORE the wipe. Entry: `## Archived <ts> — <task>` + `**Summary:** ADVERSARIAL:T:A:D` + full rationale body. Task name from `spec.done`. Skipped under `APD_AUDIT_SYNTHETIC=1`. Does NOT archive on rollback (same-task re-run, intermediate noise). Cross-reference with `pipeline-metrics.log` by timestamp.

### #4 — sanctioned read-only pipeline state

The most frequent *real* `pipeline-state-write` BLOCK across all three projects was the orchestrator **reading** state via bash (`cat .reviewed-files`, `ls .apd/pipeline`) → BLOCK → recover, losing a turn each time. The guard correctly blocks bash access (a read can be recon for a fake-review bypass), but there was no clean read channel.

- **feat(pipeline-advance):** `apd pipeline show [spec|plan|state]` + a `print_pipeline_state()` digest (also shown by `status`). `spec`/`plan` = full echo (the orchestrator's own authored files); `state`/default = digest (criteria count, plan present?, reviewed-files COUNT, adversarial T:A:D, rationale findings + Do/Dr, cycle counts). Generated state is NEVER raw-dumped — counts/digest only (recon-bounded). **Guard untouched** — only a legitimate channel added.
- **docs(workflow.md + AGENTS.md):** "Inspecting pipeline state" — use `apd pipeline show`/`status`, do NOT bash cat/ls on `.apd/pipeline`.

### Other

- **docs(SPEC.md):** guard-audit `TYPE` (BLOCK/INFO/PERMISSION_DENIED/SYNTHETIC), `adversarial-rationale-archive.md`, `show` subcommand.
- **test(test-codex-adapter §78–§80):** +26 assertions (incl. guard-git static+live). **632 → 656 PASS / 0 FAIL.**

## v6.12.3 — 2026-05-28

Third hot-fix the same day, **structural instead of manual** after the user's point that "v6.12.2 prevents NEW confabulation but does not FIX existing ones". Implemented **drift dimension D — feature claim drift** in `pipeline-audit-drift` (v6.10 family).

**What dim D does:**

Scans `.claude/rules/workflow.md` + `.claude/CLAUDE.md` + `CLAUDE.md` (project root) for any line that mentions BOTH:
- a contracts command (`verify-contracts` or `apd contracts`)
- AND an unsupported language (PHP / Python / Java / Go / Ruby / Kotlin / Rust)

Match = IMPORTANT drift with a per-claim breakdown. awk-based detection (not a grep regex) because the pattern requires "both X and Y in the same line in any order" — a grep regex cannot express that cleanly.

**Sample output (synthetic confabulation):**

```
IMPORTANT:
  1. [.claude/rules/workflow.md] Feature claim drift — 3 unsupported language claim(s)
    - contracts command → PHP (verify-contracts supports TypeScript ↔ C# only as of v6.12+)
    - contracts command → Python (...)
    - contracts command → Go (...)
    Effect: orchestrator (or human reading docs) believes feature exists; relies on it; silent gap in cross-layer review coverage.
    Recovery: edit the file — replace 'apd verify-contracts ... <lang>' claims with 'manual cross-layer type mapping (see workflow.md sekcija 7 for the table)'. Framework reality: verify-contracts errors on unsupported langs (v6.12.2+ shows file-count + supported pairs).
```

**Why a structural fix over manual cleanup:**

User insight: the anti-pattern in the apd-setup skill (v6.12.2) prevents future confabulations but does not fix existing ones. An apd-setup re-run is not a reliable cleanup because it is additive (not destructive). A manual edit is a 2-minute job for one project, but the class of problem can recur — drift detection closes the **class**, not the instance.

**Validation:**

- Synthetic project with 3 false claims (PHP + Python + Go) → detected with a per-claim list
- Festico in its current state (section 7 has manual guidance) → NOT flagged (the manual "Backend DTO is source of truth" + "For each field, map the type" is not caught because there is no command+language combination on the same line)
- Clean workflow.md with "Manual cross-layer review — automatic verification only for TS ↔ C# pairs" → NOT flagged

**Highlights:**

- **feat(pipeline-audit-drift):** new `_check_feature_claims()` helper, iterates 7 unsupported languages × 2 file types (workflow.md + CLAUDE.md). awk-based both-on-same-line detection.
- **fix(skills/apd-audit/SKILL.md):** Section 8 dimension 4 documented (CC + Codex mirror)
- **test(test-codex-adapter §77) +8 assertions:** 5 static + 3 live (confabulation detected, clean guidance not flagged, CLAUDE.md scan covered)
- **Test count 624 → 632 PASS / 0 FAIL.**

**Migration:** projects with existing confabulation in workflow.md/CLAUDE.md will see IMPORTANT in `apd audit-drift`. The recovery action in the message explicitly states what to do — replace with a "manual cross-layer type mapping" reference.

**What this achieves structurally:**

v6.12.2 anti-pattern (prevent) + v6.12.3 drift detection (detect existing) = both layers covered for the confabulation pattern. A Festico-style problem can no longer slip through silently — either apd-setup does not write confabulation, or the audit catches it.

## v6.12.2 — 2026-05-28

Second hot-fix the same day, after Festico's second observation. `verify-contracts` has two fail-quietly patterns that create a **silent false-pass** illusion:

1. **`--changed` mode message is ambiguous** — "Changes do not affect types at layer boundaries" did not distinguish "no relevant change" from "language pair not supported". A user editing a PHP DTO gets this message and thinks "OK, nothing to do".
2. **Full directory mode error message is generic** — "Unrecognized backend language" does not tell the user what WAS detected (what exactly is failing).

Plus a documentation crisis: **Festico CLAUDE.md/workflow.md claim "apd verify-contracts checks PHP DTO ↔ TS automatically"** — that is the orchestrator's confabulation in apd-setup, not a framework template claim. The framework template does not mention verify-contracts at all. The orchestrator probably saw `apd verify` in the SPEC and invented the functionality.

**Highlights:**

### A. `--changed` mode — more precise detection

- **Added:** detection of `UNSUPPORTED_CHANGED` files — .php/.py/.java/.go/.rb/.kt/.rs inside backend/frontend dirs
- **Output:** when changes are detected in an unsupported language, emit explicit:
  ```
  Detected N changed file(s) in unsupported language(s).
    Sample (up to 5):
      backend/src/Module/Foo.php
    Contract verifier supports TypeScript ↔ C# only.
    PHP/Python/Java/Go/Ruby/Kotlin/Rust require manual cross-layer review.
    See workflow.md sekcija 7 (cross-layer type mapping) for the table.
  ```
- **Plus NOTE** after the "Changes detected in type files" hint: "verifier supports TypeScript ↔ C# only. For other backends, this command will error — see workflow.md section 7 for the manual review process."

### B. Full mode error enriched with `_lang_summary`

- **New helper function:** `_lang_summary()` uses `find -not -path` (no grep pipe with the pipefail problem) to count `.cs/.ts/.tsx/.php/.py/.java/.go/.rb/.kt/.rs` files
- **Error now shows:**
  ```
  ERROR: Unrecognized backend language in backend/src. Supported pairs: TypeScript ↔ C#.
    Detected: 0 .cs, 0 .ts/.tsx, 658 .php, 0 .py, 0 .java, ...
    PHP/Python/Java/Go/Ruby/Kotlin/Rust are not yet supported. For these stacks,
    see workflow.md sekcija 7 (cross-layer type mapping) — manual review process.
  ```

### C. Script header — explicit list

- "NOT supported (require manual cross-layer review): PHP, Python, Java, Go, Ruby, Kotlin, Rust"

### D. apd-setup skill anti-pattern

- New anti-pattern in `skills/apd-setup/SKILL.md`: "Don't promise framework features that don't exist in generated CLAUDE.md / workflow.md. Especially: `apd verify-contracts` supports TypeScript ↔ C# only (v6.12+)." Plus guidance: "When uncertain about framework feature scope, read `${CLAUDE_PLUGIN_ROOT}/plugins/apd/bin/core/<command>` script header for exact supported scope, or `docs/SPEC.md`."
- Empirical reference: Festico apd-setup 2026-05-28 (orchestrator confabulated a PHP support claim)

### E. Tests §76 +9 assertions

- 6 static (header lists unsupported langs, `_lang_summary` helper, full mode invokes helper, `--changed` detects UNSUPPORTED_CHANGED, workflow.md section 7 reference, apd-setup anti-pattern)
- 3 live (PHP diff → unsupported warning, full mode shows .php file count, TS-only diff → no false unsupported warning)

**Test count 615 → 624 PASS / 0 FAIL.**

**Cross-project verification:**

| Scenario | Pre-fix | Post-fix |
|---|---|---|
| Festico `backend/src` (658 .php) full mode | "Unrecognized backend language" (generic) | Explicit count + "see workflow.md sekcija 7" |
| `--changed` sa PHP diff | "Changes do not affect types" (misleading) | "Detected N changed file(s) in unsupported language(s)" |
| TS-only diff | works | still works (no false positive) |

**Festico cleanup:** the orchestrator's confabulation in Festico CLAUDE.md/workflow.md remains (a per-project artifact, not a framework bug). The user has already documented the limitation in Festico MEMORY.md. A future `apd-setup` re-run with v6.12.2+ should NOT re-confabulate because the anti-pattern in the skill is now explicit. Plus drift detection (v6.10) will flag a stale workflow.md if the orchestrator does not update it.

**Out of scope (deferred to v6.13/v6.14):**

- **PHP parser** — real feature work. Festico exists + v6.13 will likely have PHP/Symfony stack-aware scaffolding, so it can be grouped there. With the current `_lang_summary` helper, adding a PHP parser is incremental (an `extract_php_types` function + a "$BACKEND_LANG = php" branch).
- **Layout flexibility** (feature-folder DTO scan) — still deferred to v6.14+.

## v6.12.1 — 2026-05-28

Hot-fix for the `verify-contracts` script. Bug surfaced 2026-05-28 in BambiProject — `apd contracts <src> <dst>` reported the backend dir as "unknown" even though 100+ `.cs` files exist there.

**Two root causes in the `detect_language()` function:**

1. **`grep -qv X` exit 1 on empty stdin** — on empty input (no files matched by find), `grep -qv` emits a "no matches" exit 1. With `set -euo pipefail` that kills the script before it reaches the `elif` branch.
2. **`grep -q .` SIGPIPE on upstream find** — `grep -q .` reads the first line and exits, which triggers SIGPIPE on the upstream `find`. With `pipefail`, the whole pipe returns non-zero, and the if-branch evaluates as "no match" even when files exist.

**Fix:** capture the filtered output into a variable, check non-empty with `[ -n "$var" ]`. `|| true` on the pipe neutralizes the exit-1-on-no-matches from grep with empty input. Plus parentheses around the find `-o` operator for portability between GNU and BSD find implementations.

```bash
# Before (broken)
if find "$dir" -name "*.ts" -o -name "*.tsx" 2>/dev/null | grep -qv node_modules; then

# After (fixed)
local ts_files
ts_files=$(find "$dir" \( -name "*.ts" -o -name "*.tsx" \) 2>/dev/null | grep -v node_modules 2>/dev/null || true)
if [ -n "$ts_files" ]; then
```

**Verification cross-project:**

| Dir | Pre-fix | Post-fix |
|---|---|---|
| BambiProject `src/` (100+ .cs) | unknown ❌ | **csharp** ✓ |
| BambiProject `apps/backoffice/` | unknown ❌ | **typescript** ✓ |
| Festico `web/` (.ts/.tsx) | typescript (worked) | **typescript** ✓ |
| Empty dir | crash (set -e) | **unknown** ✓ (no crash) |

**Test §75 +5 assertions:** 3 static (no `grep -qv` in code, capture-into-var pattern, parens around find -o) + 2 live (detect_language under set -euo pipefail returns correct language tags on empty/csharp/typescript dirs; empty dir does not crash).

**Test count 610 → 615 PASS / 0 FAIL.**

**Out of scope (separate discussion for v6.13/v6.14):**

The user's second observation — `verify-contracts` full directory mode expects a "one backend types dir ↔ one frontend types dir" layout (e.g. `server/src/types/` ↔ `client/src/types/`). BambiProject has DTOs scattered across feature folders (`src/PLAZMA.Application/Features/**/*.cs`), and the backoffice uses `apps/backoffice/src/features/**/types.ts` plus `src/types/`. That is an architectural assumption, not a BSD grep bug — it requires a design change (multi-dir glob support, feature-folder DTO scan, or a config field `apd:contracts.layout`). For now: `--changed` mode (which uses git diff) is the usable path.

## v6.12.0 — 2026-05-26

Third minor in the v6.10-v7.0 setup+audit chain — **stack-aware template scaffolding**. .NET is the first target stack (BambiProject reference). Realizes the "knowledge encoding system" pillar: on `apd-setup` invocation the orchestrator gets stack-specific agents + skills automatically, instead of 50-100h of manual customization.

**Highlights:**

- **feat(templates/stack/dotnet/):** new directory with templates:
  - **Agents (3):** `backend-api.md.tmpl`, `database.md.tmpl`, `test-guardian.md.tmpl` with `{{SCOPE_BACKEND}}` / `{{SCOPE_INFRA}}` / `{{SCOPE_DOMAIN}}` / `{{SCOPE_TESTS}}` placeholders
  - **Skills (2):** `dotnet-conventions.md` (generic Result pattern, DDD aggregates, thin endpoints, EF Core defaults, FluentValidation pitfalls, customization checklist) + `ef-core-migrations.md` (naming, idempotency, down() requirement, two-chain testing, production deploy discipline, concurrency tokens)
- **feat(pipeline-stack-scaffold):** new bash script — copies templates into `.claude/{agents,skills}/` with placeholder substitution. Additive default (skip-if-exists). Flags: `--list-stacks`, `--dry-run`, `--force` (overwrite + `.bak.preaudit` backup, BambiProject pattern).
- **feat(apd dispatcher):** `apd scaffold` / `apd sc` sub-command. Help text updated.
- **fix(skills/apd-setup/SKILL.md):** new Section 5b "Stack-aware scaffolding (v6.12+)" — orchestrator invokes `pipeline-stack-detect` first, shows results, asks the user YES/NO per stack, runs `pipeline-stack-scaffold <stack> --dry-run` then the actual scaffold. Multi-stack opt-in handling.
- **docs(SPEC.md):** `apd scaffold` entry in the CLI subcommand table.
- **test(test-codex-adapter §74) +22 assertions:** 12 static (script + .NET template dir + 3 agents + 2 skills + placeholder usage + skill reference + flags + dispatcher + apd-setup skill) + 7 live (--list-stacks, scaffold empty project, placeholder substitution, re-run skip, --force overwrite, .bak.preaudit creation, unknown stack error).
- **Test count 588 → 610 PASS / 0 FAIL.**

**Generic vs project-specific extraction:**

Templates are **generic .NET clean-architecture patterns** — NOT PLAZMA-specific (Wolverine, i18n key formats, JWT role conventions). Those are per-project customizations the user adds after scaffolding. The dotnet-conventions skill has an explicit **"Customization Checklist"** section that guides the user through post-scaffold polish.

**Multi-stack support:**

`pipeline-stack-detect` (v6.11) detects all stacks in a monorepo. apd-setup asks per stack. Multi-stack projects like BambiProject (.NET + Node/Vite + KMP/Compose) get a scaffold per stack — the user can opt out of each one individually.

**Additive policy + drift detection synergy:**

- New file → created from template
- Existing file matching baseline → skipped (no churn)
- Existing file stale per template → drift detection (v6.10) flags it separately; the user decides whether to `--force` upgrade with a backup

This combines safety (no destructive surprise) with an upgrade path (drift visible, manual decision).

**v6.10-v7.0 chain progress:**

| Version | Content | Status |
|---|---|---|
| v6.10.0 | apd-audit drift detection + apd-init python merge fix | SHIPPED |
| v6.11.0 | Read-only stack detection mechanism | SHIPPED |
| **v6.12.0** | **Stack-aware template scaffolding (.NET first)** | **SHIPPED 2026-05-26** |
| v6.13 | Second stack (Node/React or PHP/Symfony — TBD after live test) | Backlog |
| v7.0 | max_defects parser removal + finalization | Backlog |

**Backlog open:**

- v6.12 live test in BambiProject — `apd scaffold dotnet --dry-run` to see what would happen (Bambi already has custom agents), then `--force` to compare generated vs existing
- Live test in Festico — can `apd scaffold` leave existing PHP/Symfony agents alone and just skip them (Festico has no .NET, nobody needs scaffold)
- v6.13 next stack — candidates Node/React (Festico Next + Bambi Vite ref) or KMP/Compose (Bambi mobile ref). User decision after v6.12 evaluation.

## v6.11.0 — 2026-05-26

Second minor in the v6.10-v7.0 setup+audit chain — **read-only stack detection mechanism**. Foundation for v6.12 stack-aware template scaffolding (.NET first target, BambiProject reference).

**Highlights:**

- **feat(pipeline-stack-detect):** new bash script detecting 7+ stack categories:
  - **.NET** (high confidence) — `*.sln` or `*.csproj`
  - **PHP/Symfony** (high) — `composer.json` + `symfony.lock` / `config/packages/` / `bin/console`
  - **PHP generic** (medium) — `composer.json` without Symfony markers
  - **Node/Next** (high) — `package.json` + `next.config.{js,ts,mjs}`
  - **Node/Vite** (high) — `package.json` + `vite.config.{js,ts,mjs}`
  - **Node/React** (medium) — `package.json` with `react` in dependencies
  - **Node generic** (low) — `package.json` without framework markers
  - **KMP/Compose** (high) — `settings.gradle.kts` + `composeApp/` or `commonMain/`
  - **Android (KMP-less)** (medium) — `build.gradle.kts` + `AndroidManifest.xml`
  - **Python/Django** (high) — `manage.py` + `requirements.txt`/`pyproject.toml`
  - **Python/FastAPI** (high) — `pyproject.toml`/`requirements.txt` with a `fastapi` dependency
  - **Python generic** (low) — `pyproject.toml`/`requirements.txt` without framework
- **Multi-stack monorepo support** — BambiProject (the only real-world test) detected as **3 stacks simultaneously** (.NET + Node/Vite + KMP/Compose). The script lists each with confidence + signal files.
- **Output modes:** human-readable by default (color-coded confidence column + signals path), `--json` flag for machine-readable output (v6.12 template scaffolding will consume it).
- **Internal dir exclusion:** the scan skips `.claude/`, `.apd/`, `audit/`, `node_modules/`, `vendor/`, `.git/`, `build/`, `dist/`, `target/`, `.next/`, `.gradle/` — focus on real project structure.
- **Exit code:** 0 always by default (informational, not a failure). `--strict` flag exits 1 if zero stacks are detected.
- **feat(apd dispatcher):** `apd stack` (alias `apd st`) sub-command + `apd audit-drift` (alias `apd drift`) sub-command. Help text updated.
- **docs(SPEC.md):** `apd stack` entry in the CLI subcommand table.
- **test(test-codex-adapter §73) +15 assertions:** 11 static (script exists, sources libs, 5 stack signal patterns, --json mode, internal dir exclusion, apd dispatcher wires stack + audit-drift) + 5 live (empty/strict/synthetic .NET/synthetic PHP-Symfony/JSON output).
- **Test count 572 → 588 PASS / 0 FAIL.**

**Live-tested empirical evidence:**

| Project | Detected | Notes |
|---|---|---|
| BambiProject | .NET (high) + Node/Vite (high) + KMP/Compose (high) | Real 3-stack monorepo correctly identified |
| Festico | PHP/Symfony (high) + Node/Next (high) | Real 2-stack project correctly identified |

**Why "v6.11 read-only":** detection is the foundation. v6.12 will consume the JSON output to pick templates on `apd-setup` invocation. Developing it as a separate phase enables empirical iteration — the user can now test detection on their own projects and report false positives/negatives before template scaffolding depends on it.

**Backlog open:**

- v6.11 live test in Bambi/Festico/Test (already ad-hoc validated through the development cycle)
- v6.12 stack-aware template scaffolding — `apd-setup` invokes pipeline-stack-detect, generates agents + skills + conventions per stack (.NET first target)
- v6.13 second stack (TBD after v6.12 evaluation)
- v7.0 max_defects parser removal

## v6.10.0 — 2026-05-26

First minor in the v6.10-v7.0 setup+audit improvement chain (per the project-v6.10-v7.0-setup-audit-roadmap memo). Drift detection in the `apd-audit` skill + a side-fix in `apd-init` that BambiProject + Festico evidence surfaced.

**Empirical trigger:**

BambiProject + Festico both had drift after multiple re-inits:
- `.claude/settings.json` deny patterns: **4/8** (only slash-prefixed; 4 bare-dir variants missing). That is a bypass vector: `mkdir .apd/pipeline` (without a leading slash) is not caught by the guard.
- BambiProject `.claude/.apd-config` `APD_VERSION=6.8.11` vs plugin v6.9.0 (1 minor stale)
- BambiProject `.claude/rules/workflow.md` 4 markers missing (`Implements:`, `rationale gate`, `DEPRECATED`, `unconditional`) — the workflow is from the v6.0/v6.5 era, not refreshed through the v6.7-v6.9 chain

**Root cause — apd-init python merge bug:** the `required_deny` python list in `apd-init` had only 4 patterns (slash-prefixed); the template literal had 8. Re-init reinforced only 4, a fresh init got 8. BambiProject + Festico both went through re-init during the v6.5-v6.9 period and stayed at 4.

**Highlights:**

### A. Pre-req fix: apd-init python merge

- **fix(apd-init):** `required_deny` python list 4 → 8 patterns (added 4 bare-dir variants). Closes the bypass vector + ensures v6.10 drift detection does not flag BambiProject/Festico as stale forever (once apd-setup is re-run).

### B. New script: pipeline-audit-drift

- **feat(pipeline-audit-drift):** new bash script with 3 drift dimensions:
  - settings.json deny patterns vs framework baseline (8 patterns hardcoded, SSOT with apd-init)
  - .apd-config APD_VERSION vs current plugin version (minor/major drift = IMPORTANT, patch-only = INFO)
  - workflow.md content markers (`Implements:`, `rationale gate`, `DEPRECATED`, `unconditional`) — framework workflow.md baseline as reference
- Severity buckets: CRITICAL / IMPORTANT / INFO / CLEAN, with a per-item recovery action
- Framework self-detection: skips drift checks when APD_FRAMEWORK_SELF=true (on the framework repo itself)
- Exit code: 1 if CRITICAL/IMPORTANT, 0 if INFO-only or CLEAN — usable in CI / pre-commit hooks

### C. Skill integration

- **fix(skills/apd-audit/SKILL.md):** new Section 8 "Drift Detection (v6.10+)" — describes the 3 dimensions, output buckets, recovery action (re-run `/apd-setup`)
- **fix(plugins/apd/skills/apd-audit/SKILL.md):** Codex mirror with the same section

### D. SPEC.md + tests

- **docs(SPEC.md):** `apd audit-drift` (v6.10) entry in the CLI subcommand table
- **test(test-codex-adapter §72) +13 assertions:** 8 static (script exists/executable, sources libs, deny patterns baseline, APD_VERSION check, workflow markers check, apd-init python merge lock-in 8 patterns, CC + Codex skill Section 8) + 5 live (clean project → exit 0, missing deny patterns → IMPORTANT, stale APD_VERSION minor → IMPORTANT, stale workflow markers → IMPORTANT, patch-only APD_VERSION → INFO + exit 0)
- **Test count 559 → 572 PASS / 0 FAIL.**

**Migration:**

Projects that re-inited through v6.5-v6.9 (probably most real projects) will see drift in `/apd-audit` until they re-run `/apd-setup` (v6.10+ now writes all 8 patterns). Run `bash ${CLAUDE_PLUGIN_ROOT}/plugins/apd/bin/core/pipeline-audit-drift` to see the concrete missing items.

**Roadmap continuity:**

- **v6.11:** Stack detection mechanism (read-only) — detect .NET/PHP/Symfony/Node/Next/KMP signals
- **v6.12:** Stack-aware template scaffolding (.NET first, BambiProject reference)
- **v6.13:** Second stack (TBD after v6.12 evaluation)
- **v7.0:** max_defects parser removal + finalization

A phased approach enables empirical iteration between phases and risk amortization.

## v6.9.0 — 2026-05-24

Minor release — closes the v6.8 chain with three structural interventions:

1. **`adversarial: max_defects=N` field SOFT-DEPRECATED** — to be removed in v7.0. The field continues to function for a graceful transition (verifier gate v6.1 B2 + immutability check v6.3 D both active), but emits a deprecation WARN + INFO log entry on every spec advance where the field is present.
2. **`verify-apd` Section 8 lock-in** in `test-codex-adapter` §71 — closes the blind-spot from issues #10/#11 with static asserts on fixture content.
3. **Pre-bump checklist** codified in `docs/SPEC.md` §24 — a 3-step audit before any bump change that alters guard/gate/hook behavior.

**Why soft-deprecate `max_defects`:** the v6.8 chain (10 patches in 2 days) empirically validated the **rationale gate (v6.7) as sufficient standalone enforcement** for adversarial quality. Per-finding rationale ≥40 chars for dismissed findings + 100%-Do hard-block + bulk-accept rationale validation structurally covers the misuse pattern `max_defects` was meant to prevent. Plus empirical evidence (v6.8 dev cycle, 2026-05-22): tasks with `max_defects=0` ran 26-33 min with a 3-guard BLOCK cascade vs an identical task WITHOUT the field running 13 min clean. `max_defects` became redundant — the worst option is `=0` (forces accept-everything), and realistically any use of the field just serves RLHF anchoring versus the field not existing.

**Highlights:**

### A. max_defects soft deprecation

- **fix(pipeline-advance):** track `MAX_DEFECTS_PRESENT=true/false` before defaulting `CURRENT_MAX="unlimited"`. When the field is explicitly present (`adversarial: max_defects=N` or `=unlimited`), emit a deprecation WARN to stderr with explanation + migration instruction. Plus log an `INFO|orchestrator|max-defects-deprecated|task=X value=N` entry to `guard-audit.log` for telemetry. NO behavior change — verifier gate + immutability check both still active.
- **fix(rules/workflow.md):** §7 SEVERITY GATE reworded with a DEPRECATED v6.9 marker + migration instruction. Drop the polish-mode use-case prescription (the `pipeline_mode: polish` preset is now preferred).
- **fix(skills/apd-brainstorm/SKILL.md) CC + Codex mirror:** "Adversarial budget" section refactored as a DEPRECATED notice — preserves the empirical evidence references (Add contact form / Rate limit / Admin lista comparison) but explicitly says DO NOT WRITE. The "Common BLOCKs" table flags `max_defects-exceeded` + `max_defects-raised-mid-pipeline` as DEPRECATED + adds a migration instruction.
- **fix(templates/codex/AGENTS.md):** mirror the DEPRECATED wording in the step 1 spec card writing instructions.

### B. verify-apd Section 8 lock-in (issues #10 + #11 vector closed)

- **test(test-codex-adapter §71):** static asserts on fixture content in `verify-apd` Section 8 — `.brainstorm-marker` pre-write for APD-VERIFY-TEST + APD-VERIFY-OPT-OUT, `implementation-plan.md` with `**Implements:** R1` for both synthetic tasks, a synthetic `.adversarial-rationale.md` matching the ADVERSARIAL summary. **If someone next changes a gate in pipeline-advance and forgets to update verify-apd, test-codex-adapter will fail before push** — preventive lock-in vs a reactive hot-fix patch (like #12 + #13 that this avoids).

### C. Pre-bump checklist in SPEC.md §24

- **docs(SPEC.md):** new section §24 with **MANDATORY** 3-step audit commands (grep for pipeline-advance callsites + grep for synthetic fixtures + test-codex-adapter run). Plus deprecation policy: minor for warn, major for removal, 2-version graceful window.

### Tests

- **§71 (15 assertions):** 7 static for max_defects deprecation (markers + parser logic + WARN message + skill content) + 4 live behavioural (warn emits, INFO logs, no warn when field absent, verifier gate STILL active in v6.9) + 4 static for verify-apd Section 8 lock-in.
- **§63 Static I updated** for the generalized `DO NOT write adversarial: max_defects` wording (without `=0` specifically, since the whole field is deprecated).
- **Test count 544 → 559 PASS / 0 FAIL.**

**Migration (v6.9 → v7.0 transition):**

| Project state | What to do |
|---|---|
| Spec has no `max_defects` field | Nothing — already on v7.0 baseline |
| Spec has `adversarial: max_defects=N` (anywhere N≥0) | Remove the line. The rationale gate covers misuse structurally. |
| Spec has `adversarial: max_defects=unlimited` | Remove the line — explicit unlimited = default |
| `pipeline_mode: polish` projects | No change — polish preset is preferred for hotfixes, drops adversarial entirely |

v6.9 does NOT change behavior — it only emits a warn. v7.0 will remove the parser branches in `pipeline-advance` (lines ~311-345 immutability check + lines ~850-870 verifier severity gate) and the log entries.

**Backlog open after v6.9:**

- v6.9 live test in BambiProject — verify (a) WARN emit on max_defects use, (b) INFO entry in guard-audit, (c) field still works (verifier gate active).
- Phase 2 maxTurns calibration — 1-2 weeks of aggregated telemetry → workflow.md defaults update.
- v6.9.x patch chain if the live test reveals skill content gaps around skip-brainstorm wording (we now reference "max_defects=unlimited" in the canonical reason — needs an update).
- v7.0 plan — `max_defects` parser removal + BREAKING CHANGES section + test-codex-adapter §71 (a) part assertions deleted.

## v6.8.13 — 2026-05-23

Second hot-fix within the same hour, same class of problem as #10 (now #11) — the `apd verify` E2E test trips on a second gate. v6.8.12 fixed the brainstorm-marker gate in verify-apd Section 8, but the plan-spec consistency gate (v6.8.0) remained exposed because Section 8 writes a minimal plan (`echo "## Plan: APD-VERIFY-TEST" > implementation-plan.md`) without an `**Implements:**` header. After v6.8.12 the spec step passed but the builder blocks with `BLOCKED: Spec R1 not implemented by any plan section` → 12 cascading FAILs.

**Highlights:**

- **fix(verify-apd Section 8): pre-write a valid implementation-plan.md** for both synthetic task names (`APD-VERIFY-TEST` + `APD-VERIFY-OPT-OUT`). The format has `### Section 1 — verification stub` + `**Implements:** R1`, which satisfies the verify-plan-spec parser's bidirectional check (forward: R1 in Implements exists in spec; reverse: spec R1 covered in plan; symmetric: the single section has an Implements header).
- **Zero impact on test count.** `test-codex-adapter` stays 544/0 (a separate E2E surface).
- **Issue #11 closed** with the fix commit.

**Structural lesson (same pattern twice in the same hour):**

`apd verify` is structurally a blind-spot for all gate-affecting changes. The current workflow is: edit guard → update test-codex-adapter → ship. Now obvious: edit guard → update test-codex-adapter → **review every `pipeline-advance` callsite in `plugins/apd/bin/`** → ship. Pre-bump audit command:

```bash
grep -rn 'pipeline-advance\|pipeline-gate' plugins/apd/bin/
```

Next time we need to change a gate that affects `spec`/`builder`/`reviewer`/`verifier` advance, we must not only update the test-codex-adapter fixtures but also walk through verify-apd Section 8 manually. It may be worth considering integrating `apd verify` into the `test-codex-adapter` family or adding a pre-bump checklist to workflow.md.

## v6.8.12 — 2026-05-23

Hot-fix for a v6.8.11 oversight ([#10](https://github.com/zstevovich/claude-apd/issues/10)). v6.8.11 made the `brainstorm-marker` gate unconditional, but only the `test-codex-adapter` fixtures were covered. The other E2E test script — `verify-apd` (run via `apd verify`) — has a Section 8 that drives a synthetic spec advance without a marker. After the v6.8.11 deploy, `apd verify` on a clean project or after `apd pipeline reset` produces 13 cascading FAILs starting from `BLOCKED: Brainstorm marker missing for spec advance (1 R-criteria declared)`.

**Highlights:**

- **fix(verify-apd Section 8): pre-write a canonical `.brainstorm-marker`** for both synthetic task names (`APD-VERIFY-TEST` in the main flow, `APD-VERIFY-OPT-OUT` in the adversarial opt-out test). Format identical to what the skill writes on exit (`<task>|<iso-utc-timestamp>`). The existing `pipeline-advance reset` trap in Section 8 already deletes the marker — no new cleanup needed.
- **Zero impact on test count.** `test-codex-adapter` stays 544/0 — `verify-apd` Section 8 is not unit-tested in the test-codex-adapter family (a separate E2E surface).

**Issue analysis:**

The issue #10 diagnosis is correct: `pipeline-advance:230-265` enforces the marker for every spec advance with R-criteria; verify-apd's synthetic spec declares R1, trips the gate, exits non-zero, and all downstream tests in Section 8 cascade because spec.done was never written. Sections 1-7 + 9-10 pass clean (103 PASS) — only Section 8 affected.

**Fix choice:** marker write instead of the `--skip-brainstorm '<reason>'` opt-out (both valid per the issue). The marker write simulates the "orchestrator loads the skill" happy-path — representative of what the E2E test should cover. `--skip-brainstorm` would bypass the gate entirely, which is NOT what verify-apd Section 8 tests.

**Migration:** zero project-side impact. `apd verify` now runs clean through Section 8 on v6.8.12. Projects that ran `apd verify` on v6.8.11 and saw FAILs — re-run after the plugin update.

## v6.8.11 — 2026-05-23

Twelfth patch in the v6.8 chain — structural intervention on the entry discipline layer. Drop the R-count > 2 carve-out from the `brainstorm-marker` hard gate. The v6.8.5 gate was designed with an `R > 2` threshold as a "smart-friction" carve-out for trivial tasks; BambiProject 2026-05-23 evidence showed the threshold is gameable — the orchestrator atomizes non-trivial work into 2 R-criteria specifically to bypass the gate. v6.8.11 forces a brainstorm load on every spec advance regardless of declared R-count. Opt-out via `--skip-brainstorm '<reason>'` (v6.8.8 friction) preserved.

**Empirical trigger (BambiProject 2026-05-23, both on the v6.8.10 plugin):**

| Task | Declared R | Duration | Adversarial | Brainstorm gate |
|---|---|---|---|---|
| Photo Bill CTA | 2/2 | 32m 22s | N/A | not triggered |
| MS.4 Android Barkoder still-image | 2/2 | 40m 25s | N/A | not triggered |

Both pipelines really ran like a 4-6 R cycle (multi-layer mobile + tests + 6/3 files with 72% builder→reviewer iteration time); both should have routed through `/apd-brainstorm`. Plus secondary bypass evidence: the orchestrator tried `rm -rf .apd/pipeline && mkdir -p .apd/pipeline` to wipe the v6.3 max_defects immutability ledger + reset the audit trail (the `PROTECTED_PIPELINE` substring match misses the bare-dir form without a trailing slash).

**Strategic insight (user 2026-05-23):** APD enforcement layers (guards + rationale gates + plan-spec consistency + brainstorm marker) make the END quality of the cycle robust — the orchestrator hits BLOCKs, retries, converges to a clean commit. Quality is not the open problem. The open problem is the **resource cost** of indiscipline at entry. The cost of one BLOCK loop cycle (plan-spec + max_defects raise + rationale-missing + rm -rf attempt + reset cascade) is 30-100K tokens. The cost of one brainstorm load is 3-5K tokens. A per-task brainstorm load is ~10× cheaper than one BLOCK loop cycle that undisciplined entry triggers downstream.

**Highlights:**

- **fix(pipeline-advance): brainstorm-marker gate UNCONDITIONAL.** Drop `[ "$CRITERIA_COUNT" -gt 2 ]` from both checks (marker presence + `--skip-brainstorm` reason validation). The gate fires on every spec advance regardless of R-count. BLOCK message reworded: drop the "non-trivial task" branding and the "Trivial tasks (≤2 R-criteria) skip this gate automatically." line. Adds the BambiProject 2026-05-23 R-atomization empirical reference (30-40 min with adversarial N/A vs 10-15 min for brainstorm-loaded equivalents).
- **fix(skills/apd-brainstorm/SKILL.md) CC + Codex mirror: "Default: load on every new task" paragraph** at the top of the "When to use / When to skip" section. "Skip when" reworded to "Skip only when" + canonical skip cases enumerated (genuine 1:1 mirror of a just-completed task, single-line bug fix with one R-criterion, hotfix with pre-aligned scope).
- **fix(rules/workflow.md step 1 + templates/codex/AGENTS.md step 0): MANDATORY load wording reword** — "unconditional, every new task" instead of a conditional `>2 R-criteria` list. Plus BambiProject MS.4 + Photo Bill CTA empirical reference.
- **test(bin/core/test-codex-adapter):**
    - New `_v6811_marker DIR TASK` helper at the top of the file — writes a canonical `.brainstorm-marker` for fixtures that drive `pipeline-advance spec` without intending to test the gate. 11 fixtures updated across §31/§32/§38/§42/§43/§45/§51/§52 + the Python subdir MCP test.
    - §64 Live L flipped: was "trivial R≤2 bypasses gate", now "trivial R≤2 ALSO BLOCKs without marker per v6.8.11".
    - §64 Static E updated to recognize BambiProject MS.4 / Photo Bill CTA evidence references alongside the existing Bambi Cycle E.
    - **New §70 (11 assertions):** 7 static (gate condition no longer R>2, v6.8.11 comment marker, `--skip-brainstorm` reason unconditional, workflow.md unconditional wording, CC + Codex SKILL.md unconditional wording, AGENTS.md unconditional wording) + 4 live (R=1 no marker → BLOCK, R=1 + marker → passes, R=2 + `--skip-brainstorm` + reason → passes opt-out preserved, R=2 + `--skip-brainstorm` without reason → BLOCK).
- **Test count 533 → 544 PASS / 0 FAIL** (+11 new in §70, plus 1 modified in §64 Live L).
- **Migration:** projects that operated under the R≤2 carve-out will see a new BLOCK on the first spec advance per task. Recovery is the documented opt-out: load the `/apd-brainstorm` skill (recommended) OR `--skip-brainstorm '<concrete reason>'` (canonical use cases: 1:1 mirror, single-line bug fix, pre-aligned hotfix).

**Strategic pivot:** the previously-noted defensive guard for `rm -rf .apd/pipeline` is DEFERRED in favor of α (unconditional brainstorm load). Hypothesis: if the orchestrator knows the pipeline from the start, the nuclear-wipe escape valve becomes unnecessary. Re-evaluate after the BambiProject v6.8.11 live test.

**Twelve-patch v6.8 chain (retrospective):**

| Patch | Layer | Trigger |
|---|---|---|
| v6.8.0-1 | Guard | Discovery |
| v6.8.2 | Observability | Admin signals |
| v6.8.3 | UX | Rate limit |
| v6.8.4 | Education | CSRF ignored |
| v6.8.5 | Enforcement | "Without brainstorm" — R>2 gate |
| v6.8.6 | Polish | CSRF UX |
| v6.8.7 | Skill content | Soft-delete gaps |
| v6.8.8 | Override friction | Bambi Cycle E bypass |
| v6.8.9 | Telemetry polish | Product sort_order bug |
| v6.8.10 | MaxTurns telemetry | User-observed structural |
| **v6.8.11** | **Entry discipline** | **R-atomization bypass** |

## v6.8.10 — 2026-05-22

Eleventh same-day patch — a telemetry surface for empirical maxTurns calibration. User-observed structural problem: the current maxTurns values (60 builders / 80 reviewers from workflow.md) are set intuitively, not empirically calibrated. Empirical evidence: the Bambi v6.8 era (last 7 days) had 15 `mobile` rapid re-dispatch events (gap <120s = proxy for maxTurn exhaust). v6.8.10 adds read-only telemetry that calibrates per-agent values empirically. No behavior change — pure observability. Tests: 528 → 533 (+5 in §69).

- **feat(bin/core/pipeline-report-maxturns): new script for maxTurns telemetry.** Parses `agent-history.log`, computes per agent_type:
    - Total starts in the last N days (default 30)
    - Rapid re-dispatch count (gap <RAPID_THRESHOLD seconds, default 120)
    - Average gap between stop and the next start of the same agent_type
  Outputs a formatted table with color-coded counts:
    - red+bold: ≥5 rapid re-dispatches (likely exhaust, suggested action emitted)
    - yellow: 2-4 rapid re-dispatches (marginal)
    - dim: 1 rapid re-dispatch (incident)
    - green: 0 rapid re-dispatches (clean)
  Plus a suggested action per agent_type — reads the current `maxTurns` from `.claude/agents/<agent>.md` frontmatter and suggests raising +20 turns:
    ```
    + mobile — current maxTurns=60 → consider raising to 80
      Edit: .claude/agents/mobile.md frontmatter
    ```
- **feat(bin/core/pipeline-report): maxturns sub-command dispatcher.** `apd report maxturns` (or `apd report mt`) → exec pipeline-report-maxturns. Plus `--days N` and `--threshold-seconds S` overrides passed through the dispatcher.
- **docs(bin/apd): CLI help update.** Help comment adds a `report maxturns` entry for visibility.
- **Empirical baseline (Bambi v6.8 era, last 30 days):**
    | Agent | Starts | Rapid re-dispatch | Suggested |
    |---|---|---|---|
    | mobile | 295 | **15** | 60 → 80 |
    | devops | 169 | **7** | 60 → 80 |
    | code-reviewer | 413 | **5** | 80 → 100 |
    | backend-api | 265 | 2 | (marginal) |
    | testing/database/backoffice/adversarial | — | 0 | (clean) |
- **Tests:** `test-codex-adapter` §69 adds 5 assertions: script exists/executable, dispatcher case present, rapid counter logic present, maxTurns frontmatter parse present, live synthetic fixture with mobile re-dispatch returns expected output. Test count 528 → 533.
- **Migration:** zero project-side impact. Pure telemetry — read-only surface. User-driven calibration: after reviewing `apd report maxturns`, manually edit `.claude/agents/<name>.md` frontmatter with the suggested maxTurns value.
- **Strategic context:** v6.8.10 is a **Phase 1 telemetry-first** step toward eventual per-agent maxTurns calibration. Phase 2 (next 1-2 weeks of cross-project usage) — calibrate defaults in workflow.md based on aggregated telemetry. Phase 3 (potential v6.9+) — adaptive scaling per task complexity (R-criteria count → suggested adjustment).

## v6.8.9 — 2026-05-22

Tenth same-day patch — trivial session-log bug fix discovered in the Bambi Product sort_order task post-mortem. Pre-v6.8.9: `pipeline-advance reset` loops through `guard-audit.log` and counts ALL entries without filtering by the `log_type` field. INFO entries (`brainstorm-skipped` from v6.8.8) were counted as "blocks" → false positive `Problems: Guard blocks detected` for a task that was actually clean. Bambi Product sort_order (19m 12s, ZERO BLOCK, 1 INFO entry with a brainstorm skip reason) exposed the bug — session-log reported "Guard blocks detected" even though the pipeline passed correctly. Tests: 524 → 528 (+4 in §68).

- **fix(pipeline-advance reset): case-based `log_type` filter for guard-audit counting.**
    ```bash
    case "$log_type" in
        BLOCK)
            BLOCKS=$((BLOCKS + 1))
            BLOCK_REASONS="${BLOCK_REASONS}${log_reason}\n"
            ;;
        INFO)
            SKIP_EVENTS=$((SKIP_EVENTS + 1))
            SKIP_REASONS="${SKIP_REASONS}${log_reason}\n"
            ;;
        *) ;;  # PERMISSION_DENIED and others — ignored in summary
    esac
    ```
- **feat(pipeline-advance reset): SKIP_SUMMARY for INFO events.** After the BLOCKS counter logic, a parallel `SKIP_SUMMARY` builds the string "<N> info events: <top-3 reasons>". Visible in the session-log as a **separate** line (not as a false-positive guard block).
- **feat(session-log entry): conditional `**Skip events:**` line.** Added only when `SKIP_SUMMARY` is non-empty (no noise for tasks without INFO events; explicit visibility when present). Format example:
    ```
    **Guardrail that helped:** N/A
    **Skip events:** 1 info events: brainstorm-skipped (1x)
    ```
    Plus the `Problems:` field stays "No problems" (because GUARD_SUMMARY="N/A" — the BLOCK counter was not incremented).
- **Test §68 (4 static assertions):** case-based filter, SKIP_SUMMARY variable, conditional Skip events line, BLOCK/INFO counter increments in separate branches.
- **Test count 524 → 528 PASS / 0 FAIL.**
- **Migration:** zero project-side impact. Pre-v6.8.9 session-log entries have a "false positive" `Problems: Guard blocks detected` for tasks with only INFO events (e.g. brainstorm-skipped) — but those entries already exist + cannot be retroactively fixed. New entries after the v6.8.9 install show the correct semantics.

## v6.8.8 — 2026-05-22

Ninth same-day patch — structurally closing the `--skip-brainstorm` escape valve. Live evidence from the Bambi Cycle E task (2026-05-22, 3h cascade vs Test 20min clean the same day + Export CSV 15m clean): the orchestrator hit the brainstorm-marker BLOCK but bypassed it with the `--skip-brainstorm` flag. Self-reflective signal from the orchestrator: "the skill would be ceremony over an already-achieved alignment" but "the skill probably also checks things I miss... had I loaded it, I might have avoided the later max_defects problem". Tension: the skill content "When to skip" gently allows skipping for pre-aligned design, the hard gate forces a load — the orchestrator resolves it via a cheap override + scope-only rationalization. v6.8.8 closes it structurally: `--skip-brainstorm` requires an explicit reason argument. Tests: 515 → 524 (+9 in §67).

- **fix(pipeline-advance): `--skip-brainstorm` requires reason argument.** Pre-v6.8.8: `--skip-brainstorm` was a boolean flag without an argument — a cheap override the orchestrator uses automatically. v6.8.8: an argument MUST follow the flag. Without a reason → BLOCK with a specific message requiring:
    1. Scope alignment (user approved design informally)
    2. APD config clarity (max_defects + plan **Implements:** on EVERY section + rationale .md format)
  Plus a log entry in guard-audit.log: `INFO|orchestrator|brainstorm-skipped|task=X reason=Y` (sanitized + truncated to 200 chars).
- **fix(pipeline-advance): brainstorm-marker BLOCK message reorganized.** Pre-v6.8.8: "Two ways forward (a) Load skill (b) Override". v6.8.8: "(a) **RECOMMENDED** — Load skill / (b) Override — **ONLY IF** scope IS pre-aligned AND APD config decisions ARE explicit, requires concrete reason". Plus an explicit empirical reference: "Bambi Cycle E 3h cascade pattern" as learning material. Plus an EXAMPLE reason with concrete text.
- **fix(skills/apd-brainstorm/SKILL.md, CC + Codex): "When to skip" TWO-PART CHECK rewording.**
    1. Scope is aligned (task specified OR user approved informally)
    2. APD config decisions are explicit (4 sub-questions: budget, plan format, rationale format, BLOCK recovery)
  
  Both parts MUST be YES for legitimate skipping. **"If you cannot confirm BOTH — DO NOT skip"** with an empirical evidence reference (Bambi Cycle E). The override flag explicitly requires a reason mentioning BOTH parts.
- **fix(SKILL.md Step 5 marker write section): Override description update.** From boolean flag → reason argument. Format example + audit log mention.
- **Strategic note:** v6.8.8 is NOT forcing a skill load absolutely — the orchestrator can still legitimately skip when both conditions are met. The goal is **friction proportional to risk**: mental friction (writing an explicit reason) → the orchestrator re-examines "do I really need to skip" → if yes, it writes an audit-traceable rationale. This is analogous to the v6.7 rationale gate for adversarial dismissal — the "force structured rationale" pattern generalized to the skip override.
- **Tests:** `test-codex-adapter` §67 adds 9 assertions: SKIP_BRAINSTORM_REASON parser + missing-reason BLOCK + brainstorm-skipped audit log + RECOMMENDED on (a) + empirical reference + TWO-PART CHECK in CC + Codex skills + live BLOCK without reason + live PASS with reason. Plus §60 Live J updated for the new syntax (test fixture migration). Test count 515 → 524.
- **Migration:** projects that use `--skip-brainstorm` (without an argument) in scripts will get a BLOCK on the next task. Quick fix — add a reason argument: `--skip-brainstorm "<concrete reason>"`. The Bambi orchestrator's self-reflective lesson is a literal template for the reason content.

## v6.8.7 — 2026-05-22

Eighth same-day patch — skill content polish for 2 signals from the Soft-delete task post-mortem (live evidence 2026-05-22 15:04-15:30). Both signals are from the skill education layer (v6.8.4) — the orchestrator learned parts of the skill but not all of it. v6.8.7 fills those education gaps. Tests: 507 → 515 (+8 in §66).

- **(A) fix(apd-brainstorm): Step 4 design summary template forces explicit Risks + Rollback fields.** Pre-v6.8.7 the template had Goal / Scope / Approach / Files / Mode / Adversarial budget — but NOT Risks / Rollback. In the Soft-delete spec the orchestrator omitted Risks (3 legitimate risks: concurrent delete+read race, migration over an existing table, CSRF reuse) and Rollback (revert commit + optional DROP COLUMN). v6.8.7 template explicitly adds the fields + warning: "Risks + Rollback are NOT optional for tasks with DB migration / new public endpoint / auth changes / external API". Trivial tasks may say "minimal" or "revert commit", but without explicit documentation the adversarial reviewer cannot catch the gap.
- **(B) fix(apd-brainstorm): Downstream gates section explicit "NO RESERVED NAMES" rule + Agents/Notes in the format example.** Soft-delete plan empirical evidence: the orchestrator learned the `**Implements:** none` pattern for file-list sections (Files to modify, Files to create) but forgot it for Agents/Notes — asymmetric learning triggered a plan-spec-consistency BLOCK on 2 missing headers (issues=2). v6.8.7 format example adds Agents + Notes with an explicit comment "← NO RESERVED NAMES — Agents needs **Implements:** too". Plus explicit warning prose: "**EVERY `### Section` MUST have `**Implements:**` header — NO EXCEPTIONS.** The rule is uniform across functional sections (Backend, Frontend, Database, Tests) AND scaffolding sections."
- **(C) fix(workflow.md §3c): NO RESERVED NAMES rule explicit in the format example + Rules bullet.** Bullet updated from "set to `none` for scaffolding sections (file lists, agents, notes, documentation)" to an explicit "NO RESERVED NAMES" warning + concrete empirical evidence reference + "Treat EVERY `###` section the same way: declare R-ids OR `none`."
- **(D) fix(plugins/apd/skills/apd-brainstorm/SKILL.md): Codex mirror parity.** Step 4 Risks/Rollback warning + Downstream gates NO RESERVED NAMES rule.
- **Empirical baseline for the v6.8.7 trigger (Soft-delete task, 2026-05-22):** 20m 58s pipeline, 5:1:4 ADVERSARIAL (real adversarial work), 3 BLOCKs (all intended) — brainstorm-marker + plan-spec-consistency (issues=2 Agents/Notes) + rationale-100pct-orch-dismiss. v6.8.7 goal: reduce the 2 missing Implements in the plan-spec issues count → 0 in the next task.
- **Tests:** `test-codex-adapter` §66 adds 8 static assertions: CC skill Step 4 template forces Risks + Rollback, CC skill non-optional warning, CC skill NO RESERVED NAMES rule, CC skill Agents/Notes Implements in the format example, Codex mirror non-optional warning, Codex mirror NO RESERVED NAMES, workflow.md NO RESERVED NAMES, workflow.md scaffolding list. Test count 507 → 515.
- **Migration:** zero project-side impact. Pure skill/workflow content polish.

## v6.8.6 — 2026-05-22

Seventh same-day patch — UX polish for 2 bugs from the CSRF live test post-mortem (user observation). Both bugs are technically **intended behavior** but with confusing BLOCK messages. v6.8.6 does not change logic, only refines messages. Tests: 502 → 507 (+5 in §65).

- **fix(track-agent): clearer message for the adversarial-out-of-order BLOCK.** Pre-v6.8.6: the orchestrator dispatches adversarial-reviewer before reviewer.done → SubagentStart hook exit 2 + the start event is NOT written to .agents (intentional — a fake start must not be logged if the gate blocks). The user interpreted it as a bug ("the hook didn't record the first start event") because the BLOCK message didn't warn them explicitly. Now the message includes:
    - "NOTE: This SubagentStart was rejected — the start event is NOT recorded in .agents."
    - "After running 'apd pipeline reviewer', re-dispatch adversarial-reviewer (fresh agent dispatch, not retry)."
    The user knows exactly what to do.
- **fix(guard-pipeline-state): typo detection + correction hint.** Pre-v6.8.6: the orchestrator writes `.adversarial-rationale` (without the `.md` extension) → the guard blocks with a generic "Direct write to pipeline state file: .adversarial-rationale". The user had to ask: "maybe it needs .md?". The v6.8.6 case statement detects 3 typo cases:
    - `.adversarial-rationale` → "Did you mean '.adversarial-rationale.md'?"
    - `spec-card` → "Did you mean 'spec-card.md'?"
    - `implementation-plan` → "Did you mean 'implementation-plan.md'?"
    All three standard pipeline state markdown files with extension-typo potential get an explicit correction suggestion.
- **Live evidence (CSRF task, 2026-05-22):** the orchestrator hit both scenarios — re-dispatch adversarial after the first BLOCK + pipeline-state-direct-write BLOCK on `.adversarial-rationale`. Both had OK gate semantics but confused the orchestrator + cost minutes in recovery. v6.8.6 goal: <5s recovery per typo.
- **Tests:** `test-codex-adapter` §65 adds 5 assertions: track-agent "NOT recorded" note + re-dispatch instruction, guard-pipeline-state typo case + "Did you mean" hint, live BLOCK output with typo-bait input. Test count 502 → 507.
- **Migration:** zero impact. Pure message polish.

## v6.8.5 — 2026-05-22

Sixth same-day patch — hard gate that **forces a `/apd-brainstorm` skill load** before a non-trivial spec advance. The v6.8.4 educational layer is passive (workflow.md MANDATORY guidance is textual), so the orchestrator skipped it. Live evidence from the Test CSRF task (2026-05-22): 4 BLOCKs in 7 minutes (plan-spec-consistency + adversarial-before-reviewer × 2 + pipeline-state-direct-write) despite the v6.8.0-4 chain. The user's thesis: "without the brainstorm skill we won't make the orchestrator respect discipline" — empirically confirmed. v6.8.5 transforms the skill load from a "recommendation" into a "mandatory checkpoint" via a marker file. Tests: 489 → 502 (+13 in §64).

- **feat(pipeline-advance): brainstorm-marker hard gate.** Before `create_done "spec"` in the spec branch, a new check: if the R-criteria count in spec-card.md > 2 and `.apd/pipeline/.brainstorm-marker` does not exist (or the task name inside it does not match), BLOCK with an explicit instruction "Load /apd-brainstorm skill first". `log_block "brainstorm-marker-missing"` to guard-audit.log.
- **feat(pipeline-advance): `--skip-brainstorm` override flag.** Escape valve for experimental / pre-specified tasks. `bash .claude/bin/apd pipeline spec --skip-brainstorm "Task name"`. Flag parsed from `$@` (can be before or after the task name).
- **feat(apd-brainstorm SKILL.md): Step 5 instructs marker write.** The skill exit action now includes:
    ```bash
    printf '%s|%s\n' "Task name" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > .apd/pipeline/.brainstorm-marker
    bash .claude/bin/apd pipeline spec "Task name"
    ```
    Plus an explicit explanation of the gate and the override flag. Codex mirror identical (with the `apd:apd_advance_pipeline` MCP tool path).
- **fix(guard-pipeline-state): allowlist `.brainstorm-marker`.** Without this allowlist, the skill would hit a BLOCK when it tries to write the marker. Header comment + case statement updated.
- **fix(guard-file-edit, Codex): allowlist `.brainstorm-marker`.** AUTHORING_ALLOWLIST gets a new entry. The Codex orchestrator can write the marker via apply_patch / Edit / Write.
- **fix(guard-bash-scope): allow brainstorm-marker bash redirect.** The skill uses `printf > .apd/pipeline/.brainstorm-marker` — without this exception it would hit the "Bash redirect to protected pipeline state directory" BLOCK.
- **fix(pipeline-advance reset cleanup): wipe `.brainstorm-marker`.** Both reset paths (spec re-advance soft cleanup + explicit `pipeline-advance reset`) get `.brainstorm-marker` in the rm -f list. The next task starts fresh.
- **Trivial tasks bypass automatically.** R-count ≤ 2 (hotfix/polish) does not trigger the gate — the orchestrator is not forced to load the skill for 1-2 R-criterion tasks. Smart-friction: friction only where the cascade BLOCK pattern was observed.
- **Empirical baseline from the v6.8 dev cycle (5 tasks in Test):**
    | Task | Duration | T:A:D | BLOCKs | brainstorm load |
    |---|---|---|---|---|
    | Landing page (v6.6 baseline) | 8m 49s | 5:0:5 | 0 | n/a |
    | Add contact form | 33 min | 0:0:0 (anticipatory) | 3 cascade | NO |
    | Admin lista | 13m 25s | 10:1:9 | 2 rationale | NO |
    | Rate limit | 26m 11s | 8:8:0 (forced accept) | 3 | NO |
    | **CSRF protection (v6.8.4)** | **N/A (in progress)** | **N/A** | **4 BLOCKs in 7min** | **NO** |
  Pattern: the orchestrator skipped the skill load on all 4 tasks despite the workflow.md hint + v6.8.4 SKILL update. The v6.8.5 hard gate is realistically the only structural fix.
- **Tests:** `test-codex-adapter` §64 adds 13 assertions: BRAINSTORM_MARKER + SKIP_BRAINSTORM static parsers, reset cleanup, guard-pipeline-state + guard-file-edit + guard-bash-scope allowlists, CC + Codex SKILL.md marker instruction, live R>2 without marker → BLOCK, --skip-brainstorm override works, matching marker → spec advance passes, R≤2 trivial bypass automatic, reset wipes marker. Test count 489 → 502.
- **Migration:** projects that upgrade v6.8.4 → v6.8.5 and continue an active pipeline: if the next task has >2 R-criteria, the orchestrator gets a BLOCK with an instruction. Quick fix — load the `/apd-brainstorm` skill, walk through it (the skill writes the marker), then `apd pipeline spec`. Trivial tasks (1-2 R) do not break.

## v6.8.4 — 2026-05-22

Fifth same-day patch — structural intervention on the educational surface, not the guard layer. **Root cause spotted by user observation:** `apd-brainstorm` SKILL.md still prescribes `max_defects=0` in the Adversarial budget table despite the v6.8.1 workflow §0b update. The orchestrator reading the skill therefore still learns pre-v6.8.1 guidance, which triggered cascade BLOCKs in Add contact form (33 min, 3 cascade BLOCKs) and Rate limit (26 min, T=8:A=8:D=0 forced accept all). v6.8.4 transforms apd-brainstorm from a "vague-task clarifier" into an **"APD pipeline tutor"** — the orchestrator gets education about the gates BEFORE writing the spec. Plus workflow.md/AGENTS.md explicit MANDATORY load skill for non-trivial tasks. Tests: 480 → 489 (+9 in §63).

- **fix(skills/apd-brainstorm/SKILL.md): drop the pre-v6.8.1 max_defects=0 prescription.** Pre-v6.8.4 table:
    ```
    | 1–2 (hotfix)     | max_defects=unlimited |
    | 3–4 (real task)  | max_defects=0         |
    | 5+ (complex)     | max_defects=0 or N    |
    ```
    Post-v6.8.4:
    ```
    | 1–7 R (default — almost all tasks) | omit field (= unlimited) |
    | polish-mode (1-2 R hotfix)         | pipeline_mode: polish    |
    | Power-user explicit budget         | max_defects=N (rare)     |
    ```
    Plus explicit "DO NOT write max_defects=0 for standard tasks" with empirical evidence from the v6.8 dev cycle.
- **feat(skills/apd-brainstorm/SKILL.md): new section "Downstream gates the spec triggers".** Educates the orchestrator BEFORE writing the spec about:
    - Implementation plan format with `**Implements:** R1, R3` headers per section + scaffolding `none`
    - Plan-spec gate bidirectional check + v6.8.1 strict default
    - Adversarial rationale file format (Finding/Severity/Status/Rationale) + v7.1 + v7.6 BLOCK consequences
- **feat(skills/apd-brainstorm/SKILL.md): new section "Common BLOCKs + recovery".** Table with 7 BLOCK reasons (plan-spec-consistency, max_defects-exceeded, max_defects-raised-mid-pipeline, rationale-missing, rationale-100pct-orch-dismiss, max_builder_cycles-exceeded, adversarial-before-reviewer) + a concrete quick fix per case.
- **fix(plugins/apd/skills/apd-brainstorm/SKILL.md): Codex mirror update.** Similar structure, terser (the Codex skill is generally more concise). Drop the prescription + add the gates + BLOCKs sections.
- **fix(workflow.md step 1): MANDATORY load /apd-brainstorm BEFORE writing spec-card.md** when ANY:
    - Task is vague/broad/improve X style
    - Task has >2 R-criteria
    - Task introduces a DB migration or security surface
    - User has not pre-specified files/R-criteria/budget
  Plus an explicit description "Skill is the APD pipeline tutor (v6.8.4+)" + empirical reference.
- **fix(templates/codex/AGENTS.md): step 0 MANDATORY brainstorm load** + step 1 (Write spec card) gets a "DO NOT write `adversarial: max_defects=0`" explicit warning with rationale.
- **Empirical baseline (4 tasks in the v6.8 dev cycle):**
    | Task | Duration | T:A:D | BLOCK-ovi | `max_defects` field |
    |---|---|---|---|---|
    | Landing page (v6.6 baseline) | 8m 49s | 5:0:5 | 0 | unlimited (no field) |
    | Add contact form | **33 min** | 0:0:0 (anticipatory) | 3 cascade | **=0 explicit** |
    | Admin lista | 13m 25s | 10:1:9 | 2 rationale | unlimited (no field) |
    | Rate limit | **26m 11s** | **8:8:0** (forced accept) | 3 | **=0 explicit** |
  Pattern: max_defects=0 = 2x-4x slower vs no field. The apd-brainstorm SKILL was the cause of writing max_defects=0.
- **Tests:** `test-codex-adapter` §63 adds 9 static assertions: CC skill drops the 3-4 prescription, default omit-field, Downstream gates section, Common BLOCKs section, Codex mirror parity (drop + sections), workflow.md MANDATORY load, AGENTS.md step 0 MANDATORY, AGENTS.md spec-card warning. Test count 480 → 489.
- **Migration:** zero project-side impact. Skill content + workflow guidance polish.

## v6.8.3 — 2026-05-22

Same-day usability patch responding to v6.8.2 live evidence (Test 2nd task): `verify-plan-spec` log_block works but the workflow.md MANDATORY/Sanity preventive guidance did NOT help — the orchestrator again forgot the `**Implements:**` headers (2× plan-spec-consistency BLOCK 17s apart) and again forgot `.adversarial-rationale.md` (rationale-missing + 100pct-orch-dismiss BLOCK pair). Root cause: workflow.md is a context document read at SessionStart, not actively in the tool-call context during plan/rationale writing. Tests: 476 → 480 (+4 in §62).

- **fix(pipeline-advance): actionable BLOCK message for plan-spec consistency.** Pre-v6.8.3: `BLOCKED: plan-spec consistency check failed. Fix .apd/pipeline/implementation-plan.md per the messages above` — vague, the orchestrator has to go back to workflow.md for the syntax (~60s cost). v6.8.3: a concrete copy-paste fix template directly in the BLOCK output with a `### Backend / **Implements:** R1, R3` example + `### Files to modify / **Implements:** none` example + "Apply fix, then re-run" instruction. The orchestrator applies immediately (~5-10s).
- **fix(workflow): §3c MANDATORY marker at the top of the section.** Bridged the "rules-at-the-bottom" problem: pre-v6.8.3 the rules were below the format example (1 scroll). v6.8.3 adds an explicit **MANDATORY** marker right under the §3c heading with a "Common mistake" warning ("write plan without **Implements:** headers → BLOCK → go back and add. Saves 60s by writing headers from the start").
- **fix(AGENTS.md): step 3 MANDATORY marker (Codex mirror).** The Codex orchestrator gets the same visually-prominent instruction. Plus "Write headers FROM THE START — verify-plan-spec strict mode hard-BLOCKS otherwise" stated explicitly up front.
- **Empirical baseline (v6.8.2 Test):** 2 plan-spec-consistency BLOCKs (12 issues → 9 issues → pass) 17s apart + 2 rationale BLOCKs (rationale-missing → rationale-100pct-orch-dismiss). Net cost ~3-5 min recovery vs ~5-10s with v6.8.3 inline templates. **Real limit:** the orchestrator's RLHF training pattern and memory weight can still cause forgetting. v6.8.3 does not erase the BLOCK pattern — it reduces recovery friction.
- **Tests:** `test-codex-adapter` §62 adds 4 static assertions: pipeline-advance BLOCK contains the `**Implements:** R1, R3` literal, `**Implements:** none` scaffolding hint, workflow §3c MANDATORY marker, Codex AGENTS.md MANDATORY marker. Test count 476 → 480.
- **Strategic note:** v6.8.3 closes the "vague BLOCK message" gap. The next patch (if any) probably targets a **session-start hook reminder** or an **on-demand plan-check command** for preventive validation. Open question for the future.

## v6.8.2 — 2026-05-22

Same-day observability patch responding to v6.8.1 live verification in the `~/Projects/Test` "Admin lista kontakt poruka" task (13m 25s, 3× speedup vs v6.8.0 baseline). The run passed clean but surfaced two fine signals: (a) `verify-plan-spec` does not log BLOCKs to guard-audit.log while the other gates do (observability gap); (b) the orchestrator forgets `.adversarial-rationale.md` before the verifier advance — the gate works reactively (v7.1 BLOCK), but the workflow guidance is not visually prominent. Tests: 472 → 476 (+4 in §61).

- **fix(verify-plan-spec): log_block "plan-spec-consistency" call in the BLOCK branch.** A strict-mode BLOCK now writes an entry to guard-audit.log with the format `BLOCK|orchestrator|plan-spec-consistency|issues=N mode=strict`. Format consistent with the other gate log entries (max_defects-exceeded, rationale-missing, etc.). `apd report` and forensic analysis now have visibility into plan-spec block events.
- **fix(workflow): step 6 + step 7 stronger preventive reminder for .adversarial-rationale.md.** Step 6 — an explicit **MANDATORY** marker for writing the rationale file "BEFORE attempting verifier advance"; an explicit explanation "Common mistake: orchestrator finishes adversarial dispatch, jumps directly to verifier, hits v7.1 BLOCK". Step 7 — a new **Sanity check FIRST** bullet that explicitly requires `.adversarial-rationale.md` presence before `apd pipeline verifier`. Pre-v6.8.2 the instruction was there, but nested in a long checklist; now it is visually salient. The Codex AGENTS.md already has an equally strong instruction (lines 46 + 57) — workflow.md is now at parity.
- **Empirical baseline from the v6.8.1 live verify:** Pipeline duration 13m 25s vs 33m for the previous task of the same scope (**3.0× speedup**). ADVERSARIAL:10:1:9 — real adversarial work, not front-load anticipation. Spec `max_defects=unlimited` (workflow §0b update active). Plan has `**Implements:**` headers on all sections (strict default forces it). 2 BLOCKs in the session-log: `rationale-missing (1x)` + `rationale-100pct-orch-dismiss (1x)` — the gate worked reactively but effectively; the orchestrator learned in real time (3 behaviors recorded by the user). Zero max_defects/cycle-cap cascade BLOCKs.
- **Tests:** `test-codex-adapter` §61 adds 4 assertions: (a) verify-plan-spec source contains a log_block call with the plan-spec-consistency reason, (b) workflow.md step 6 has a MANDATORY marker for the rationale file, (c) workflow.md step 7 has a preventive Sanity check, (d) a live default-strict BLOCK actually writes an entry to guard-audit.log. Test count 472 → 476.
- **Migration:** zero impact on existing projects. Pure observability + docs polish. Users who already have a v6.8.1 install: one marketplace upgrade + reinstall, no project-side fixup needed.

## v6.8.1 — 2026-05-22

Same-day patch responding to live evidence from `~/Projects/Test` "Add contact form" run (~33 min total, 3 guard block triggers, 16 agent dispatches vs 6 baseline for similar scope). Root cause: workflow.md §0b preskripcija **"real task → max_defects=0"** caused orchestrator to:
1. Hit `max_defects-exceeded` BLOCK at 03:21:33 (`ADV_D=5 max_defects=0`).
2. Attempt mid-pipeline raise → caught by v6.3 D immutability gate at 03:22:48.
3. Cascade into multi-cycle reset + builder-cycle-cap exhaustion (03:36:47).
4. Front-load anti-pattern: orchestrator pre-emptively packed 5 anticipated fixes (F1-F5) into FIRST plan to ensure max_defects=0 passes — bigger builder context, lost adversarial fresh-eyes value.

Plus the v6.8.0 verify-plan-spec gate emitted 11 WARN linija but orchestrator ignored them (soft-warn mode = ignored signal). Tests: 468 → 472 (+4 in §60).

- **fix(workflow): §0b removes the `max_defects=0` prescription for the real-task default.** Default is now `unlimited` (= no field in spec-card.md). The field remains an optional power-user override for polish-mode tasks where you genuinely know the budget up front. Rationale: the v6.7 rationale gate (per-finding ≥40 chars + 100%-Do hard-block) structurally covers the same misuse pattern without a preflight budget cap; the v6.1 B2 budget cap is now belt-without-suspenders.
- **fix(verify-plan-spec): DEFAULT_MODE flip from `warn` to `strict`.** Single-line change. Plan sections without `**Implements:**` headers, or plans missing R-ids from spec-card.md, now BLOCK by default. Graceful migration path: set `plan_consistency_gate: warn` in spec-card.md to keep v6.8.0 soft behavior; `plan_consistency_gate: off` to skip entirely.
- **test(test-codex-adapter): §60 — strict-by-default lock-in.** Four new assertions: no-mode-field + missing-R-id → BLOCK + exit 1; no-mode-field + section-without-Implements → BLOCK + exit 1; no-mode-field + perfect plan → exit 0 silent; explicit `plan_consistency_gate: warn` override → WARN + exit 0 (migration path verification). Plus updated §59 Static E from `DEFAULT_MODE="warn"` baseline to `DEFAULT_MODE="strict"`. Plus retro-added `plan_consistency_gate: off` to 5 existing test fixtures (§42 builder cycle cap, §43 reviewer cycle cap + polish mode, §45 reviewer rollback, §51 stale dispatch filter, §52 rationale gate) so they continue testing their own gate logic without v6.8 strict mode interference.
- **Migration note.** Projects that upgrade v6.8.0 → v6.8.1 and still have plans without `**Implements:**` headers get a BLOCK on the first `apd pipeline builder`. Fix: add `**Implements:** R1, R3` (or `none`) headers on every `### Section`. Alternative: add `plan_consistency_gate: warn` to spec-card.md for soft mode during the transition. **Projects that have `max_defects=0` in their spec-card templates or reuse spec patterns get a soft hint** (no automatic BLOCK on field presence; the field continues to work as before — but workflow.md guidance no longer recommends writing it).
- **Empirical record.** The `.claude/memory/status.md` v6.8.1 phase section records details of the 2026-05-22 Test 33-min run as a baseline for future force-multiplier comparisons. A `feedback-max-defects-zero-friction` memory entry should be added separately to the project memory.

## v6.8.0 — 2026-05-22

New structural gate that closes the **plan-spec ambiguity gap**: orchestrator-authored `implementation-plan.md` is now mechanically verified against `spec-card.md` R-criteria via per-section `**Implements:**` headers. Bidirectional check — every spec `R*` must be referenced by ≥1 plan section, every plan section must declare R-ids or `none`. Ships with `plan_consistency_gate: strict|warn|off` field in spec-card.md; default `warn` in v6.8.0 (issues emit WARN, no block) to give existing projects a grace window. v6.8.1 will flip default to `strict`. Tests: 456 → 468 (+12 in §59; baseline +37 already grew from §53–§58 across v6.7.x).

- **feat(verify): new `plugins/apd/bin/core/verify-plan-spec` parser.** Parses `### Section` headings in `.apd/pipeline/implementation-plan.md`, extracts per-section `**Implements:** R1, R3` declarations, runs three checks: (1) forward — every R-id in `**Implements:**` must exist in spec-card.md, (2) reverse — every spec R-id must appear in ≥1 section's `**Implements:**`, (3) symmetric — every section must have an `**Implements:**` header (or `**Implements:** none` for scaffolding like file lists, agents, notes). Backward compat: if spec-card.md is missing R-criteria entirely, or if implementation-plan.md doesn't exist, exit 0 silent (other gates already block).
- **feat(pipeline): `pipeline-advance builder` calls verify-plan-spec.** Gate runs after the existing implementation-plan.md presence check, before BUILDER_RAN. The script itself decides the exit code by mode (read from spec-card.md). v6.8.0 default mode `warn`: issues print to stderr but `pipeline-advance` continues. `plan_consistency_gate: strict` opt-in: BLOCK with explicit error directing orchestrator to fix the plan or downgrade to `warn`.
- **feat(spec-card): three-level `plan_consistency_gate` field.** New opt-out field in spec-card.md alongside existing `adversarial: max_defects=N` / `adversarial: rationale_gate=off` patterns. Three values: `strict` (BLOCK on missing/unknown R-id or missing `**Implements:**`), `warn` (emit WARN, no block), `off` (skip entirely — for exploratory/experimental tasks where plan is deliberately rough draft). Default v6.8.0 = `warn`, v6.8.1+ = `strict`.
- **docs: workflow.md §3c rewritten.** New format example shows every `### Section` with mandatory `**Implements:**` header (Backend → R1, R3; Frontend → R2, R4; Files to modify/create/Agents/Notes → `none`). Two new bullets in Rules section: format requirement + opt-out field semantics.
- **docs: AGENTS.md (Codex) Order of operations step 3.** Mirror update — Codex orchestrator gets the same instruction with same opt-out flag reference.
- **docs: SPEC.md §9.** New `verify-plan-spec` row in verifiers table; spans gate behavior, mode parser, exit codes, builder-branch caller.
- **Strict symmetric rule, no reserved section names.** An earlier design draft considered exempting `Files to modify`, `Files to create`, `Agents`, `Notes` from the `**Implements:**` requirement. Rejected in favor of explicit `**Implements:** none` on those sections — eliminates parser special cases, gives a consistent rule to the orchestrator, and the WARN-on-missing-header signal genuinely distinguishes "orchestrator forgot" from "scaffolding section by design".
- **Gaming pattern closed by reverse check.** Mechanically putting `**Implements:** none` on all sections does not defeat the gate because the reverse check fails on uncovered R-ids — every spec R* must appear in ≥1 non-none section.
- **Tests:** `test-codex-adapter` §59 adds 12 assertions covering: binary exists/executable, forward+reverse+mode-parser+DEFAULT_MODE static greps (5), live perfect plan, live missing-R, live unknown-R-id, live section-without-Implements (default warn mode, 4), live opt-out off, live strict mode + missing-R, live strict mode + section-without-Implements (3). Live setup uses isolated synthetic project with .apd/pipeline/{spec-card.md,implementation-plan.md} fixtures. Test count 456 → 468.
- **Migration:** postojeci projekti continue to work — gate emits WARN, doesn't block. To upgrade plan-ove to the new format, add `**Implements:** R1, R3` (or `none`) to each `### Section`. v6.8.1 will flip default to `strict`; CHANGELOG v6.8.1 entry will document migration step explicitly.
- **Why this matters strategically.** The discussion record (`~/.claude/plans/hajde-da-prodiskutujemo-na-sequential-giraffe.md`, 2026-05-20) traces the root cause analysis: the real root of defects is not adversarial dismissal or builder overrun, but **a fuzzy spec → fuzzy plan → builder works in the fog → downstream gates operate on a wide ambiguity surface**. The current pipeline has two mechanical anchors (`verify-trace` for spec↔tests, presence check for plan), but the uncovered gap between them is that the plan technically exists yet does not map explicitly to the R-criteria. v6.8 closes that layer.

## v6.7.7 — 2026-05-20

Closes the 2 WARN signals reported from FiscalFusionAI v6.7.6 validation (126 PASS / 0 FAIL / 2 WARN baseline). Both review-class agent templates now self-declare the no-commit boundary, matching what `guard-git` already enforces at the bash level. Defense-in-depth: the bash guard catches actual attempts; the template text tells the agent the boundary BEFORE it tests the guard. Tests: 454 → 456 (+2 in §58).

- **fix(templates): add explicit FORBIDDEN / no-commit block to all 4 reviewer templates.** Both CC (`templates/reviewer-template.md` + `templates/adversarial-reviewer-template.md`) and Codex (`templates/codex/agents/code-reviewer.md` + `templates/codex/agents/adversarial-reviewer.md`) gain a `## FORBIDDEN` section listing: "NEVER commit changes" (with reference to `guard-git` being the runtime enforcer), "NEVER edit or create project source files" (reviewers are read-only by role), "NEVER add AI signatures" (style is human). The text patches the same gap that `templates/agent-template.md` already had — reviewers were the only template family missing it.
- **Why this matters even though `guard-git` already enforces.** The bash-level block is the safety net, not the docs. Agents that learn about the prohibition only by hitting the guard waste turns + emit confusing failure paths. Explicit template text says "here's the boundary, don't go near it" before the agent has to discover it experimentally. `verify-apd` Section 6 validator at lines 480-485 specifically checks for `NEVER.*commit | FORBIDDEN | ZABRANJENO | NIKADA.*commit` patterns in agent .md files — the WARN existed because reviewers genuinely lacked the text, not because the validator was wrong.
- **Existing projects** scaffolded pre-v6.7.7 do NOT auto-pick up the template changes — agent files in `.claude/agents/` are copied once at `/apd-setup` time and never overwritten. To pick up the new prohibition, re-run `apd-init` or manually copy the templates. The 2 WARN signals will persist on those projects until refreshed.
- **Tests:** `test-codex-adapter` §58 adds 2 assertions: all 4 reviewer templates contain `NEVER commit` or `FORBIDDEN` text; `verify-apd` Section 6 still does the validation check (keeps the lock-in alive). Test count 454 → 456.

## v6.7.6 — 2026-05-20

**Hotfix.** `verify-apd` had three stale assumptions from prior version migrations that surfaced when a user ran `/apd-setup` on a v6.7.5 install. None affected production behavior — the hooks fired correctly per the direct §7 guard tests — but the E2E verification script reported false failures, undermining trust in `apd verify` output. Tests: 450 → 454 (+4 in §57).

- **fix(verify-apd): hook detection reads `args[0]`, not `.command` (v6.6.0 exec-form catch-up).** Three checks at lines 264 / 275 / 284 (`SessionStart → session-start`, `PreToolUse(Bash) → guard-git`, `PostToolUse(Bash) → pipeline-post-commit`) used `jq '.hooks[].command'` then `grep` for the script name. Since v6.6.0 migrated `hooks/hooks.json` to args exec form, `.command` is now just `"bash"` and the script path lives in `.args[0]` — grep against `"bash"` always failed → 3 false-FAIL reports per `apd verify` run. Helper jq expression `(.command // "") + " " + ((.args // []) | join(" "))` concatenates both fields and matches across the old shell-string form (backward compat) and the new args form. Surfaced 2026-05-20 by an orchestrator running `/apd-setup` in `~/Projects/NetProjects/FiscalFusionAI` — a separate project from BambiProject, giving APD its first multi-project fresh-install validation signal.
- **fix(verify-apd): Section 8 writes `.adversarial-rationale.md` before verifier (v6.7.0 catch-up).** Section 8 line 904 wrote `ADVERSARIAL:3:2:1` to `.adversarial-summary` then expected verifier to pass; line 926 wrote `ADVERSARIAL:1:0:1` for the ordering-test BLOCK assertion. v6.7.0 added the rationale-file hard-block (v7.1) — both calls now hit `BLOCKED: Adversarial rationale file missing` instead of their intended outcome. Both spots now write a minimal valid rationale matching the T:A:D count + clean up the file at the end. The ordering-test gate fires earlier in `pipeline-advance` than the rationale gate, so the test assertion (`grep "before reviewer"`) still works, but the rationale file is now present defensively.
- **fix(verify-apd): cascade — adversarial ordering test setup failure resolves.** The original report mentioned a third bug: "adversarial ordering test setup failed (no reviewer.done after rollback)". Root cause was the previous test (Bug #2) blocking on rationale-missing and never completing the rollback handoff cleanly. Fixing Bug #2 resolves this cascade automatically.
- **No production behavior change.** Guards still fire correctly (the §7 direct-call guard tests prove this — 12/12 PASS pre-fix). The fix is to `verify-apd`'s detection logic, not to any hook script. Hooks have always worked since v6.6.0.
- **Lesson:** `verify-apd` runs in the framework's own development workflow (`bash plugins/apd/bin/core/test-codex-adapter` includes Section 8 of verify-apd indirectly), but the hook-detection grep ran against the framework's own `hooks/hooks.json` — which was migrated to args form in v6.6.0. We should have caught these false-FAILs at the v6.6.0 ship moment but didn't, because nobody ran a fresh `apd verify` cycle on a freshly-installed project. The 2026-05-20 user-report is the first such fresh-install signal in 4 days. Adds to [[feedback-test-hook-path-blindspot]] — there is a sibling pattern: scripts that VALIDATE the runtime hook surface need to be re-run after every hook-format migration, not just regression-checked via static parser tests.
- **Tests:** `test-codex-adapter` §57 adds 4 static assertions: `_CMD_CONCAT` helper present, Section 8 3:2:1 test writes rationale, ordering test writes rationale, cleanup removes rationale. Test count 450 → 454.

## v6.7.5 — 2026-05-19

Quick in-session toggle for the APD plugin's enabled state. CC-only — Codex has no `enabledPlugins` concept. Tests: 443 → 450 (+7 in §56).

- **feat(cli): `apd toggle [on|off]` flips `claude-apd@zstevovich-plugins` in CC settings.** New `plugins/apd/bin/core/toggle-apd` script wired into the apd CLI dispatcher. Default behavior: smart-detection scans `<project>/.claude/settings.local.json` → `<project>/.claude/settings.json` → `~/.claude/settings.json` and edits the first file that already contains the key. If the key is absent everywhere, defaults to `settings.local.json` (per-developer, gitignored, no team-wide impact). Why smart-detection matters: CC merges `settings.local.json` over `settings.json`, so writing to a file that does NOT hold the active value has no visible effect. Detection picks the file whose value CC will actually read.
- **fix(jq): smart-detection uses `has()` presence check, not truthiness.** Initial implementation used `jq -e '.enabledPlugins[$k]'` which returns failure for `false` (jq treats `false` as not-truthy) — this mis-classified an explicitly-disabled APD as "key missing" and edited the wrong file. Caught during local sanity test before ship; fixed by switching to `jq -e '.enabledPlugins | has($k)'`. Same gotcha resolved in the current-value reader: `jq '.enabledPlugins[$k] // "missing"'` returns RHS on both `null` AND `false`; replaced with an explicit `if has($k) then ... else "missing" end` conditional. Lock-in assertion in §56 (Static B) ensures this regression cannot ship again.
- **feat(skill): `/apd-toggle` CC slash command (`skills/apd-toggle/SKILL.md`).** Parses user intent (off/on/flip + optional `--global` / `--project` / `--local`), invokes `bash .claude/bin/apd toggle [arg]`, then calls `/reload-plugins` via the SlashCommand tool for in-session pickup — closes the bonus reload-without-restart wish. Anti-patterns section warns against manually editing settings JSON instead of using the script (smart-detection + jq atomic edit are not trivial to reproduce by hand). Total CC skill count 8 → 9.
- **flags supported:** `on`/`enable`/`true`/`1` force enable; `off`/`disable`/`false`/`0` force disable; `--global` writes to `~/.claude/settings.json`; `--project` writes to project tracked `settings.json`; `--local` writes to per-dev `settings.local.json`; no-arg flips current.
- **Atomic edit safety:** writes go through `mktemp` + `jq` + `mv`; partial-write or jq failure cannot corrupt the existing settings file. Trap cleans the temp file on early exit.
- **Reports:** prints `Old → New`, the edited file path, smart-detection note (if applied), and the reload hint. Output line `APD plugin: true → false` is the primary user-visible signal.
- **docs: SPEC.md §2** new `toggle` row in CLI surface table. **SPEC.md §7.1** CC skills table grows to 9 with `apd-toggle` row.
- **Tests:** `test-codex-adapter` §56 adds 7 assertions: script + CLI verb presence, `has()` static check, true→false flip, false→true flip (the bug-regression case), explicit `off` arg, missing-file → settings.local.json creation, smart-detection picks settings.json when key lives there. HOME-isolated test setup ensures no real `~/.claude/settings.json` is touched. Test count 443 → 450.

## v6.7.4 — 2026-05-19

**Hotfix.** v6.7.0 introduced `.adversarial-rationale.md` as a required pipeline state file that the orchestrator authors directly, but the guards on both runtimes (`guard-pipeline-state` on CC, `guard-file-edit` on Codex) were never updated to allow that path. Result: the orchestrator hit a hard BLOCK when trying to write the rationale file the verifier demanded, leaving the pipeline stuck between adversarial and verifier. Surfaced live on BambiProject MR.13a (2026-05-19, v6.7.3 install). Tests: 441 → 443 (+2 static).

- **fix(guard-pipeline-state, CC): allow `.adversarial-rationale.md`.** Added to the orchestrator-writeable allowlist (`spec-card.md`, `implementation-plan.md`, `.adversarial-summary`, `.adversarial-rationale.md`). Header comment + case statement updated.
- **fix(guard-file-edit, Codex): allow `.adversarial-rationale.md`.** Added to `AUTHORING_ALLOWLIST` in the Python guard block — Codex orchestrator can now write the rationale file via apply_patch / Edit / Write without needing a prior `apd_guard_write` call to clear the path.
- **docs: SPEC.md §4.3** `guard-pipeline-state` allowlist row updated; v6.7.4 tag added in-line.
- **Test §52 lock-in:** 2 new static assertions verify the allowlist additions on both runtimes so this regression cannot ship silently again.
- **Lesson:** the v6.7.0 test suite covered the rationale gate logic end-to-end via direct `cat > file` writes from the test harness — never going through the CC Write tool path, so the guard-pipeline-state hook was bypassed in tests. Real-world dispatch goes through the hook. Added to `feedback-validation-futility` thinking: format tests aren't enough when the runtime hook path differs from the test write path.

## v6.7.3 — 2026-05-18

v6.4 backlog F1 + F3 — template-only directives that complement the v6.7.2 F2 detection arm. F1 makes the orchestrator include an explicit finalization clause in every builder dispatch prompt; F3 forces builders to ground their self-reports in `git diff --stat` + `git status --short`, preventing hallucinated rename/file-add claims. Tests: 438 → 441 (+3 in §55).

- **docs(workflow): F1 mandatory dispatch finalization clause.** `workflow.md` step 5 now reads: "Mandatory finalization clause in EVERY builder dispatch prompt: 'When the build passes AND the tests you wrote pass, STOP IMMEDIATELY. Do NOT re-verify. Do NOT search "one more time" to confirm. Verification of completeness is the reviewer's job, not yours.'". Cross-ref to v6.7.2 F2 in the same block — F2 is the telemetry/detection arm; F1 is the upstream dispatch-prompt rule. Pure template; can't be runtime-enforced (we don't see what orchestrator writes to its subagent), but reinforces against the RLHF "thorough" default and complements the F4 `STOP IMMEDIATELY` wording in dispatch templates shipped in v6.3.0.
- **docs(templates): F3 git-state self-check directive.** Added a "Before stopping — git-state self-check" block to the Exit criteria section of `templates/agent-template.md` (CC master) + Codex `templates/codex/agents/{backend-builder,frontend-builder,testing}.md`. Each block instructs: `command -v git >/dev/null 2>&1 && git diff --stat && git status --short`, then "Report **exactly** which files you changed (or that you changed none). Do not claim work you did not do — hallucinated renames or file additions that aren't in `git status` mislead the reviewer and waste a re-dispatch.". Targets the 2026-05-11 incident where the agent claimed "renamed nonPursQrDoesNotResetTimers" but didn't actually do so — verifier confidence broke down. Reviewer templates intentionally skipped — they don't write code; the directive doesn't apply.
- **Memory: v6.4 builder-overrun backlog** marks F1 + F3 as DONE. Full F-family now closed:
  - F1 — workflow.md dispatch finalization (DONE v6.7.3)
  - F2 — track-agent duration outlier flag (DONE v6.7.2)
  - F3 — agent-template git-state self-check (DONE v6.7.3)
  - F4 — dispatch-template STOP IMMEDIATELY wording (DONE v6.3.0)
- **Existing projects:** scaffolded pre-v6.7.3 do NOT auto-pick up the template changes — re-run `apd-init` or refresh agent files manually. Codex projects do not regenerate agents from the cache automatically.
- **Tests:** `test-codex-adapter` §55 adds 3 assertions: workflow.md carries F1 clause; CC `agent-template.md` has F3 directive; all 3 Codex builder/testing templates have F3 directive + `command -v git` guard. Test count 438 → 441.

## v6.7.2 — 2026-05-18

v6.4 backlog F2 — `track-agent` SubagentStop now flags long-running agents that produced no recent file writes. Targets the 2026-05-11 intra-dispatch overrun pattern (1 builder, 23 min, 15 min of post-success "verification" loop with no code changes). Post-hoc detection only — surfaces signal, does not block. Tests: 435 → 438 (+3 in §54).

- **feat(track-agent): agent duration outlier flag (F2).** On `SubagentStop`, compute duration from the paired start event in `.agents`. When `> APD_AGENT_LONG_RUN_THRESHOLD_SEC` (default 600s) AND no uncommitted file (via `git status --porcelain` + `stat` mtime) has been modified in the trailing 5 min, emit a stderr WARN ("possible verification loop") and append `ts|agent_type|agent_id|duration_sec` to `$MEMORY_DIR/agent-overrun.log`. Disable: `APD_AGENT_LONG_RUN_THRESHOLD_SEC=0`.
- **Write-detection method:** `git status --porcelain` filters to candidate files (uncommitted changes + untracked); per-file `stat` mtime compared against `stop_epoch - 300s`. Avoids filesystem-wide `find` — no false-positive noise from build artifacts or dependency caches. False-positive scenario: legitimate long-but-quiet research tasks (e.g., extensive Read-only scan); user can lift the threshold per session.
- **Why post-hoc instead of intercepting:** track-agent is a SubagentStop hook — by the time it fires, the agent has already exited. Real-time intervention would need a SubagentInProgress hook (doesn't exist) or polling. Post-hoc WARN at stop time + `agent-overrun.log` history is enough for users to spot the pattern and re-tune their dispatch prompts.
- **docs: SPEC.md §5.4** documents the new telemetry file format, threshold env var, and 2026-05-11 incident reference.
- **Memory: v6.4 builder-overrun backlog** marks F2 as DONE. F1 (workflow.md dispatch finalization helper) + F3 (git-state mandatory self-check in agent template) remain open.
- **Tests:** `test-codex-adapter` §54 adds 3 assertions: static check for env var + WARN msg + log path; live simulation (20-min back-dated start + no file writes) → WARN + log entry; live with `APD_AGENT_LONG_RUN_THRESHOLD_SEC=0` → silent. Test count 435 → 438.

## v6.7.1 — 2026-05-18

Phase 4 patch — `pipeline-metrics.log` extended with per-status dismissal columns and rationale-warn counter. `apd pipeline metrics` cumulative report surfaces the new data without breaking legacy 12-column rows. Tests: 430 → 435 (+5 in §53).

- **feat(metrics): three new columns at positions 13–15.** `adv_do` (orchestrator dismissals), `adv_dr` (reviewer-self-dismissals), `adv_w` (count of soft-warn lines from rationale-quality scan: short rationales <40 chars or lazy-pattern matches). Read from `.adversarial-rationale.md` at reset time; the awk pass that runs in verifier is mirrored here so the warn count is consistent between live verifier output and historical metrics. Column 10 (`adv_d`) stays as `adv_do + adv_dr` for backward compat with v6.6 and earlier readers — no breaking change.
- **feat(metrics): apd pipeline metrics renders dismissal split + warns line.** Cumulative "Adversarial review" section now shows `Dismissal split: Do=N (orchestrator) Dr=N (reviewer-self)` and `Rationale warns: N (rationale text <40 chars or lazy pattern)` when non-zero. Old 12-column rows produce empty trailing fields that default to 0 — they render the same as before.
- **docs: SPEC.md §5.4** documents the v6.7.1 column extension and backward-compat behavior.
- **Tests:** `test-codex-adapter` §53 adds 5 assertions (2 static + 3 live): writer emits Do/Dr/Warns vars, apd report parses + renders them, 12-col legacy row renders without Do/Dr split, 15-col row renders with split + warns, end-to-end (rationale → verifier → reset → 15-col row with correct counts). Test count 430 → 435.

## v6.7.0 — 2026-05-18

Adversarial dismissal quality — `pipeline-advance verifier` now reads `.apd/pipeline/.adversarial-rationale.md` and hard-blocks the 100% orchestrator-dismissal bypass pattern. Three-status classification (accepted / dismissed / reviewer-self-dismissed) lets clean reviewer-self-dismiss runs sign through while catching orchestrator rationalization-without-action. Tests: 419 → 430 (+11 in §52).

- **feat(pipeline): adversarial rationale gate.** New file `.apd/pipeline/.adversarial-rationale.md` required after every adversarial pass with `T>0`. One `## Finding N — <title>` block per finding with `**Severity:** critical|important|minor`, `**Status:** accepted|dismissed|reviewer-self-dismissed`, `**Rationale:** <text>`. `pipeline-advance verifier` hard-blocks on six conditions: missing file (v7.1), finding-block count != T (v7.3), Severity/Status/Rationale field count drift per block (v7.4), accepted count != A (v7.5), dismissed sum != D (v7.5), and the 100%-orchestrator-dismiss pattern T>=3 && A==0 && Do>=1 (v7.6). Reset, full reset, and verifier/reviewer rollback all wipe the rationale file.
- **feat(pipeline): per-task opt-out.** spec-card.md `adversarial: rationale_gate=off` skips the entire rationale gate for tasks where strict structured rationales are not appropriate (exploratory phase, hotfix path). Default is on. Same bold/italic tolerance pattern as `adversarial: max_defects` (v6.1.2).
- **feat(pipeline): soft quality warnings.** When all hard gates pass, `pipeline-advance verifier` runs an awk pass over the rationale file. Rationale text under 40 chars for dismissed/reviewer-self-dismissed entries emits `! WARN Finding N: rationale only N chars`. Lazy-pattern matches (`ok`, `n/a`, `false positive`, `not applicable`, `skip`, `no`) emit `! WARN Finding N: rationale matches lazy pattern`. Non-blocking — surfaces in stderr for visibility.
- **feat(templates): adversarial-reviewer Status field.** Both CC (`adversarial-reviewer-template.md`) and Codex (`templates/codex/agents/adversarial-reviewer.md`) now require per-finding `Status: active | self-dismissed`. Self-dismissed entries must include a `Note: <reason>` for the orchestrator to copy verbatim into the rationale file as `reviewer-self-dismissed`. The distinction prevents healthy adversarial runs (reviewer raises noise and processes it itself) from false-triggering the 100%-dismiss gate.
- **docs: workflow.md step 6b expanded.** New rationale-file write instruction between adversarial dispatch and verifier step, including format spec and gate behavior notes. Step 7 documents the rationale gate alongside the existing severity gate (v6.1 B2).
- **docs: Codex AGENTS.md guardrails.** `apd_adversarial_pass` row expanded with rationale-file requirement; new guardrail bullet for orchestrators on Codex runtime.
- **docs: SPEC.md §5.3** documents the new state file row with full format spec and gate behavior.
- **Live evidence motivating the fix:** 2026-05-16 landing-page test (`~/Projects/Test`, v6.6.0) produced `ADVERSARIAL:5:0:5` with five orchestrator-only dismissals — three legitimate (out-of-scope per APD diff rule), two weak ("already an existing pattern elsewhere"). 2026-05-18 MR.9 BambiProject (cross-stack mobile + backend) had a numerically-healthy 8:4:4 but the session transcript revealed the orchestrator's entire dismissal rationale was one line: *"1 Critical + 3 Important. Dispatch fixes."*. Zero per-finding documentation; closure summary mentioned only the four accepted findings. v6.7 forces the structured rationale and hard-blocks the bypass pattern at the verifier gate.
- **Tests:** `test-codex-adapter` §52 adds 11 assertions (4 static + 7 live): hard-gate expression presence, BLOCK message identifiers, reset cleanup coverage, 5:0:5+no-file BLOCK, count-mismatch BLOCK, 100%-dismiss BLOCK, Dr=5 SIGN, 5:2:3 SIGN, short-rationale WARN, lazy-pattern WARN. Test count 419 → 430.
- **Implementation design:** `docs/plans/v6.7-adversarial-dismissal-quality.md` — full phased plan with file format spec, parser rules, BLOCK message catalog, risk register, and bump strategy. Phase 4 (pipeline-metrics columns + `apd report` integration) deferred to v6.7.1 patch.

## v6.6.0 — 2026-05-16

`hooks/hooks.json` migrated to CC 2.1.139 `args: string[]` exec form. Hard-block on CC < 2.1.139. Tests: 416/0 (no regressions). Live-verified end-to-end in `~/Projects/Test`.

- **feat(hooks): migrate to args exec form.** All 13 hook entries in `hooks/hooks.json` (1 SessionStart, 6 PreToolUse, 1 PostToolUse, 1 SubagentStart, 1 SubagentStop, 1 PreCompact, 1 PostCompact, 1 PermissionDenied) now use `"command": "bash", "args": ["${CLAUDE_PLUGIN_ROOT}/plugins/apd/bin/..."]` instead of `"command": "bash \"<path>\""`. Exec form spawns the command directly without a shell — fewer escaping pitfalls, no shell-injection surface, and matches CC's documented modern hook form.
- **Hard-block below CC 2.1.139.** On CC < 2.1.139 the `args` field is silently ignored and `bash` runs with no script path — every APD guard becomes a silent no-op. To make this user-visible instead of a silent failure, `APD_MIN_VERSION` and `APD_FUNCTIONAL_VERSION` in both `session-start` and `verify-apd` (plus the `plugins/apd/.apd-version` overrides) pin to `2.1.139`. Users on older CC see a hard-block message at SessionStart with the upgrade command, not a degraded session where guards quietly stop working.
- **SPEC.md §4.1 updated** to document the exec form migration, the version-pin rationale, and that Codex hooks (`install-codex-config`) are unaffected — `args` exec form is a CC-only feature; Codex hook schema is separate.
- **Live test (2026-05-16):** after `/plugin marketplace update zstevovich-plugins` + `/plugin uninstall claude-apd` + `/plugin install claude-apd@zstevovich-plugins` + hard restart, `~/Projects/Test` showed: plugin cache populated `claude-apd/6.6.0/`, `installed_plugins.json` updated to version 6.6.0, exec form rendered as `[bash ${CLAUDE_PLUGIN_ROOT}/plugins/apd/bin/adapter/cc/guard-bash-scope]` in CC hook trace, and `guard-bash-scope` correctly blocked `echo test > .apd/pipeline/spec-card.md` with `BLOCKED: Bash redirect to protected pipeline state directory`. End-to-end signal: hook fired, script reached its `exit 2 + BLOCKED:` message, args exec form is functional on this CC version.

## v6.5.4 — 2026-05-14

`pipeline-doctor` §9 GitHub Sync no longer warns on idle pipelines. Tests: 413 → 416.

- **fix(doctor): gate GH-sync warning on active pipeline.** `pipeline-doctor` §9 GitHub Sync emitted `gh CLI available but no issue linked (.gh-issue missing)` on every doctor run when `gh` was installed — including idle pipelines (no `spec-card.md`) where there is no task to link an issue to. The warn was pure noise: users who want GitHub Projects integration run `/apd-github` when starting a task, and users who don't want it skip it entirely; nagging on every idle doctor run adds nothing. Fix: gate the warn behind `[ -f "$PIPELINE_DIR/spec-card.md" ]`. Idle pipelines now print a softer dim hint ("link a task with /apd-github when needed") that doesn't register as a WARN line in the summary. Active pipelines (real task in flight) keep the warn — that's where linking an issue actually matters. The fix is one if-branch + one dim echo; no behavioral changes outside §9.
- **Live-verified before bump:** tmp project with `.apd/config` + empty `.apd/pipeline/` → `pipeline-doctor` prints the dim hint, no WARN. Same project with `spec-card.md` added → WARN fires as before.
- **Test:** `test-codex-adapter` §50 (3 assertions): static gate check (grep finds `spec-card.md` adjacent to the warn string), live idle test (no `spec-card.md` → no warn in output), live active test (with `spec-card.md` → warn fires). Live block guarded by `command -v gh` so CI hosts without `gh` installed don't false-pass. Test count 413 → 416.

## v6.5.3 — 2026-05-14

`verify-apd` Section 6 stub-tolerance + defensive cleanup. Diagnosed from BambiProject v6.5.2 live test on the same evening v6.5.2 shipped. Tests: 410 → 413.

- **fix(verify): F1 — Section 6 (Agents) skips reserved `apd-verify-*` namespace.** BambiProject v6.5.2 live test surfaced two new `✗` lines in verify-apd output: `Agent apd-verify-builder — model is NOT defined` and `Agent apd-verify-builder — guard-git is NOT registered (agent can commit!)`. The Section 6 quality validator (lines 384-451) iterates every `.md` file under `$APD_AGENTS_DIR` and asserts that frontmatter contains `model:`, that hook config registers `guard-git`, that secrets are gated, etc. The Section 8 synthetic builder stub introduced in v6.5.2 (3-line `---\nname: apd-verify-builder\n---`) cannot pass these checks by design — it's a dispatch-placeholder, not a real agent. Fix: a `case "$AGENT_NAME" in apd-verify-*) continue ;; esac` at the top of the for-loop short-circuits the `apd-verify-*` reserved namespace before any check fires, and `AGENT_COUNT` is incremented only after the namespace filter clears (so the registry count stays accurate). Real project agents never use this prefix (B2 reserved-namespace decision from v6.5.2). With v6.5.2 in production, every BambiProject-style consumer where the stub survives a SIGKILL-ed prior run would hit this FAIL — F1 makes the agent-quality check tolerant of the namespace.
- **fix(verify): F2 — defensive cleanup at the top of verify-apd.** Diagnosed root cause for "stub keeps coming back": the Section 8 cleanup trap fires only on EXIT/INT/TERM. SIGKILL, CC harness timeouts (Background command termination, `kill -9`, process-group reaper) all bypass the trap, so the stub written at Section 8 line 775 lives on indefinitely after an abnormal termination. v6.5.2's "bezuslovan" trap was a real fix for graceful exits but not for SIGKILL — the trap mechanism itself depends on signal-handler cooperation. Fix: a 9-line cleanup block runs immediately after `apd_header "Verification"` and before Section 1. It globs `$APD_AGENTS_DIR/apd-verify-*.md` with `for _stale_stub in ...; do [ -f "$_stale_stub" ] && rm -f "$_stale_stub"; done` (the `[ -f ]` guard handles the no-match-literal-glob case under bash without `nullglob`); also: if `spec-card.md` heading matches `^##? *\[?APD-VERIFY-`, it invokes `pipeline-advance reset` to wipe any leftover synthetic pipeline state from a prior run. Both guards are scoped to the reserved namespace so they never touch real project agents or non-synthetic spec cards. Belt-and-suspenders with the v6.5.2 trap-side cleanup — F2 catches what the trap missed.
- **Live-verified before bump:** scripted reproduction with two `apd-verify-*` stubs (`apd-verify-builder.md`, `apd-verify-stuff.md`) + real `backend-builder.md` (`---\nname: backend-builder\nmodel: opus\n---\nREAL`) → simulated F2 glob → both stubs gone, real `backend-builder.md` intact with the `REAL` sentinel preserved.
- **Test:** `bin/core/test-codex-adapter` §49 grows from 7 to 10 assertions: (F1) grep finds the `apd-verify-*) continue` case clause in verify-apd source; (F2 static) grep finds the `apd-verify-*.md` glob paired with `rm -f "$_stale_stub"`; (F2 live) the mktemp + 2-stub + 1-real-agent scenario asserts the glob purges all `apd-verify-*` files while leaving the real agent untouched. Test count 410 → 413.
- **Note for existing BambiProject contamination:** v6.5.3 defensive cleanup will purge the `apd-verify-builder.md` stub on the next `verify-apd` invocation. The 30-byte `backend-builder.md` (+ `.bak.preaudit`) leftover from old pre-v6.5.2 verify-apd runs is NOT touched by F2 because the filter is `apd-verify-*`, not `backend-builder`. User-driven recovery: inspect file size — real APD agent files are 2-4 KB; the 30-byte file is the historical stub. `rm` at user discretion.

## v6.5.2 — 2026-05-14

`verify-apd` Section 8 cleanup hardening — two failure modes diagnosed from BambiProject `apd doctor` output on the same day v6.5.1 shipped. Tests: 403 → 410.

- **fix(verify): bezuslovan Section 8 cleanup on every exit path.** `restore_pipeline_state` (the EXIT/INT/TERM trap) previously branched on `HAD_EXISTING_PIPELINE`: if the pipeline was empty when verify-apd started (the common case on a freshly reset project), the trap restored nothing and left every synthetic artifact behind — `spec-card.md` with the `## APD-VERIFY-TEST` heading, `spec.done` / `builder.done` / `reviewer.done`, four `a000000…`-ID start/stop pairs in `.agents`, plus `.adversarial-pending` and `.adversarial-summary`. The next `apd doctor` run on that project showed `Active task: APD-VERIFY-TEST` with `✗ verifier: NOT done` despite the user never having run a real pipeline. Fix: new `SECTION_8_ENTERED` flag set `true` at the very top of Section 8 (right after the `_apd_verify_pipeline_busy` skip-gate clears). Trap branches on the flag and calls `bash $SCRIPT_DIR/pipeline-advance reset` bezuslovno before the existing backup-restore layer fires. The existing `HAD_EXISTING_PIPELINE`-gated `cp $BACKUP_DIR/*.done $PIPELINE_DIR/` then layers backup state on top of the reset, preserving the original behavior for projects that did have prior `.done` files. Net effect: idle-project verify-apd runs now end in a fully clean pipeline directory instead of half-state.
- **fix(verify): synthetic builder uses reserved name `apd-verify-builder`.** Section 8 line 754 (pre-fix) wrote a 30-byte stub at `$APD_AGENTS_DIR/backend-builder.md` when the file was absent. `CREATED_BUILDER=true` then gated the trap-side `rm -f`. The bug: every subsequent verify-apd run found the stub present → set `CREATED_BUILDER=false` → trap left the file untouched → the stub became permanent. BambiProject's real agent roster is backend-api / backoffice / database / mobile / testing (no `backend-builder`), so the Apr 29 verify-apd run created the stub, `apd-audit` backed it up as `backend-builder.md.bak.preaudit` (same 30 bytes), and from that point on every `apd doctor` run on BambiProject showed `✓ backend-builder (?/?)` because the agent-registry parser found YAML with only a `name:` field, no `model:` or `effort:`. Fix: synthetic builder name changed to `apd-verify-builder` (reserved namespace for verify-apd's internal use). Trap removes it bezuslovno (no `CREATED_*` flag) because the name is guaranteed never to belong to a real project agent. `code-reviewer` and `adversarial-reviewer` keep their original names because `pipeline-advance` hardcodes `adversarial-reviewer` for the ordering check at lines 631 (`grep "|stop|adversarial-reviewer|"`) and 672 (`grep "|start|adversarial-reviewer|"`); their stub creation continues to gate on `CREATED_REVIEWER` + `CREATED_ADVERSARIAL`. The opt-out section (APD-VERIFY-OPT-OUT, line 905-906) also re-creates the `apd-verify-builder.md` stub idempotently in case `pipeline-advance reset` between the two sub-tests wiped agent files.
- **Live-verified before bump:** scripted reproduction of the BambiProject scenario — tmp project with `APD-VERIFY-TEST` synthetic state (spec-card.md, *.done, .agents, .adversarial-*) + `apd-verify-builder.md` (30-byte stub) + real `backend-builder.md` (55 bytes, mock content) → `pipeline-advance reset` + `rm -f apd-verify-builder.md` (the trap's bezuslovan cleanup pair) → pipeline directory empty, `apd-verify-builder.md` removed, real `backend-builder.md` untouched with all 55 bytes intact.
- **Test:** `bin/core/test-codex-adapter` §49 (7 assertions): (A) `verify-apd` source has zero `backend-builder` references confirming B2 rename completeness; (B) `SECTION_8_ENTERED=true` flag literal present; (C) `awk` extract of the trap function body grep-matches both `SECTION_8_ENTERED.*true` and `pipeline-advance.*reset`; (D) same extract finds the `rm -f "$APD_AGENTS_DIR/apd-verify-builder.md"` literal; (E-G) live cleanup test reproduces BambiProject scenario via `mktemp -d` + manual synthetic state seeding + `pipeline-advance reset` invocation, asserts pipeline directory empty + stub removed + real `backend-builder.md` (with `REAL CONTENT` sentinel) preserved. Test count 403 → 410.
- **Note:** existing BambiProject contamination (the artifacts that surfaced this bug) is NOT auto-recovered by v6.5.2 — fix is forward-only. To clean BambiProject: `bash .claude/bin/apd pipeline reset` + `rm .claude/agents/backend-builder.md .claude/agents/backend-builder.md.bak.preaudit` if those are stale stubs (verify size — real agent files are 2-4 KB; the 30-byte stub is the BambiProject regression artifact).

## v6.5.1 — 2026-05-14

Verification-script path fix. No behavior change in any pipeline, guard, or MCP code path. Tests: 403/0 (unchanged baseline).

- **fix(verify): `hooks/hooks.json` lives at repo root, not `plugins/apd/`.** `plugins/apd/bin/core/verify-apd:230` and `plugins/apd/bin/core/test-hooks:94` both read `$APD_PLUGIN_ROOT/hooks/hooks.json` (= `plugins/apd/hooks/hooks.json`), but per the CLAUDE.md architecture map `hooks/hooks.json` is at the repo root (CC auto-discovery anchor — the v6.0 self-containment plan considered moving it under `plugins/apd/hooks/` but the move never happened because CC requires the anchor at the top-level plugin root, not nested). The two references were stale remnants of that proposed move. Post-fresh-install `verify-apd` therefore printed `✗ Plugin hooks/hooks.json DOES NOT EXIST` as the very first hooks-section result, which masked the rest of the verification report and made the install look broken when in fact every hook was wired correctly. Both scripts now compute `REPO_ROOT="$APD_PLUGIN_ROOT/../.."` (per CLAUDE.md convention for scripts that need repo-root paths — the same pattern the Codex marketplace manifest and top-level CC skills already use) and read `$REPO_ROOT/hooks/hooks.json`. After fix `verify-apd` emits `✓ Plugin hooks/hooks.json valid JSON` and continues into the rest of section 3a (SessionStart, PreToolUse Bash → adapter/cc/guard-git, PostToolUse Bash → pipeline-post-commit, PostCompact, PermissionDenied — all of which were previously skipped because the parent `if` branch short-circuited on the missing file). `test-codex-adapter`: 403/0 — no regressions in the primary E2E suite (the test does not exercise this code path because verify-apd is invoked separately).

## v6.5.0 — 2026-05-13

Framework self-detection — plugin can be enabled in its own source repo without auto-scaffolding or pipeline enforcement turning the framework into a managed consumer project. Tests: 397 → 403.

- **feat(resolve): framework self-detection.** Until v6.5 the only way to keep APD out of its own source was a total plugin disable in `.claude/settings.local.json` (`"claude-apd@zstevovich-plugins": false`). That worked but cost the framework developer access to slash skills + MCP tools while working in the dev repo itself. `resolve-project.sh` now flags `APD_FRAMEWORK_SELF=true` when the resolved `PROJECT_DIR` contains BOTH `plugins/apd/VERSION` AND `.claude-plugin/plugin.json` with `"name": "claude-apd"`. When the flag is set, `APD_ACTIVE=false` is forced regardless of whether a config file exists. `apd-init` prints a one-line "framework dev mode" message and exits 0 (`--quick` stays silent for hook callers). `session-start` emits a once-per-session banner and exits 0 before any scaffolding can run. Guards (which already no-op on `APD_ACTIVE=false`) stay silent. Skills + MCP tools register normally because CC handles those at the plugin level, not via APD's activation marker — so enabling `claude-apd@zstevovich-plugins` in `settings.local.json` now gives the framework developer slash skills + MCP without auto-scaffolding the framework into a managed consumer project. Override for dogfooding the framework on itself: `APD_FRAMEWORK_DEV_MODE=force-enable`. New `test-codex-adapter` §48 (6 assertions: detection on real markers, force-enable override restores activation, foreign plugin.json doesn't false-positive, apd-init message + no scaffold writes, --quick silent exit). Test count 397 → 403. CLAUDE.md Critical Rules section documents the new flag + override.

## v6.4.0 — 2026-05-12

v6.3 audit cleanup + Codex config drift mitigation. Tests: 369 → 397.

- **fix: nine logic-quality findings from v6.3.0 audit.** Max-effort code review across the non-Codex-adapter framework caught 1 CRITICAL + 4 HIGH + 3 MEDIUM + 1 LOW issue. CRITICAL: `guard-bash-scope` checked "any path in scope" rather than "the write target in scope" — `cp src/innocent /etc/passwd` passed when scope=src/. Now identifies the actual destination per write-op family (redirects, tee, cp/mv/install positional tail, dd of=, mkdir/touch/rm/rmdir args, sed -i files after pattern; BSD/GNU sed handled, octal escape for embedded quotes in awk source). HIGH: spec re-advance now wipes `.builder-count`/`.reviewer-count` (was carrying counters across tasks, blocking fresh tasks with misleading prior-task messages); `gh-sync` uses `jq --arg t "$ARG2"` + `contains($t)` to prevent injection; `verify-apd` parses the actual spec-card heading format (was matching `^# Task:` which the template never emits, so Section 8 always skipped); `workflow.md §0b` reworded "every dispatch costs a cycle" → "every `pipeline-advance <phase>` call costs a cycle" to match code semantic. MEDIUM: zombie sweep filters by ancestor PID chain (no more cross-terminal false positives); reviewer rollback clears stale `.adversarial-summary`; `apd-init` eager `.apd-version` sync drops `[ -n "$PROJ_V" ]` guard so missing files get the version too. LOW: `rotate-session-log` uses `wc -l | tr -d ' '` instead of `grep -cv … || echo 0` (was producing multi-line "0\n0" in archive metadata). New `test-codex-adapter` §44 (16 assertions: 8 pre-audit bug repros + 8 happy paths covering cp/mv/sed -i BSD+GNU/rm/mkdir/tee/dd/multi-file) + §45 (1 assertion: rollback to reviewer clears stale summary). Test count 369 → 386.
- **feat(cdx): v6.4 G1 — codex-doctor version-mismatch detection + --fix.** Closes the live failure from the 2026-05-12 Test session on Codex 0.130.0: marketplace upgrade cleaned v6.2.0 but project `.codex/config.toml` cwd still pointed there, Codex MCP startup failed with "No such file or directory (os error 2)". Doctor's Project `.codex/` section now reads cwd from `[mcp_servers.apd]` (awk-based), extracts the version (sed regex `cache/codex-apd/apd/<X.Y.Z>`), and compares with installed plugin cache versions (`sort -V` picks highest). Three branches: stale (cwd dir no longer exists in cache) → BAD with explicit recovery command; older-but-still-installed → WARN with migration hint; matching → silent. The new `--fix` flag at the script entry parses out of `$@` before the optional project-path positional; when version-mismatch detected, invokes the latest-installed plugin's `apd cdx init <project>` to rewrite the config.toml. Closes the v6.4 G1 backlog item from `project-v6.4-codex-config-drift-backlog.md`. New `test-codex-adapter` §46 (5 assertions: stale-detection, recovery-hint path, older-version warn, matching-silent, --fix-invokes-recovery). Test count 386 → 391.
- **feat(cdx): v6.4 G2 — `[features].codex_hooks` → `[features].hooks` rename.** Codex 0.130 renamed the hooks feature flag and emits a per-session deprecation warning when only the old key is present. Plugin never wrote the flag directly (only printed CLI hints + checked for it in global config), so scope was detection + auto-recovery. `codex-doctor` Global Codex config section branches on four states: new-name-only (OK, Codex 0.130+ canonical), old-name-only (WARN with rename instructions; `--fix` does macOS-safe `sed -i.bak` rename in place), both (OK + soft warn about redundant deprecated key), neither (BAD with both-form enable hint). `install-codex-config` post-install hint now says `codex features enable hooks` (new form) with a one-line fallback for older Codex 0.121–0.125. `apd help` text updated to match. The legacy form is preserved in hints for now — once we have telemetry that no users are on pre-0.124, the fallback line can drop. New `test-codex-adapter` §47 (6 assertions: all four detection states + --fix rename + install hint mentions both forms). Test count 391 → 397.

## v6.3.0 — 2026-05-11

BambiProject Cycle 1 post-mortem — five framework backlog closures targeting both inter-dispatch overrun (3+ builder cycles for polish work) and the orchestrator-discipline failure modes surfaced by the 2026-05-11 incident. Test count: 328 → 361.

- **feat(pipeline): v6.3 D — spec-card max_defects immutability across re-advance.** `pipeline-advance spec` writes a `.spec-max-defects-history` snapshot (`<task>|<value>`) alongside `.spec-hash`. On subsequent spec advance for the same task name, raising `max_defects` (numeric > prev, or → `unlimited`) is BLOCKED. Lowering is allowed. Reset wipes the snapshot — the explicit escape valve for a real pivot. Closes the rollback+re-advance loophole that defeated the v6.1.2 B2 severity gate (BambiProject Cycle 1 spec-card amended `max_defects=0 → 6` mid-pipeline). Same bold/italic tolerance as the verifier-side parser. New `test-codex-adapter` §38 (7 assertions: first-write, raise-block, lower-allow, different-task-allow, reset-wipes, post-reset-fresh). Test count 328 → 335.
- **feat(rules): v6.3 E — orchestrator communication discipline.** Anti-epilogue rules in orchestrator-facing templates target the RLHF-default end-of-turn lessons-learned recap + "what I did + next steps" multi-bullet wrap-ups. (a) `plugins/apd/rules/workflow.md` — new `## 0a. Communication discipline` section before "Lean vs Full"; Do-NOT list (lessons-learned bullets, recaps, self-narration, restating user command, multi-paragraph wrap-ups) vs Do list (one-line state updates during work, one-sentence end-of-turn, real questions). (b) `plugins/apd/templates/CLAUDE.md.reference` — new `**Communication:**` critical-rule bullet alongside Author/Style. (c) `plugins/apd/templates/codex/AGENTS.md` — new `### Communication discipline` subsection under APD before Pipeline. Dispatch templates (builder/reviewer/adversarial) audited and left untouched — their structured output formats do not license epilogues. New `test-codex-adapter` §39 (6 assertions verifying anti-epilogue phrasing present in all three files). Test count 335 → 341. Existing projects scaffolded pre-v6.3 do not auto-pick up the rule; re-run `apd-init` or manual `workflow.md` refresh required.
- **feat(track-agent): v6.3 A — post-agent zombie sweep on SubagentStop.** `track-agent` SubagentStop branch now runs a process-table audit after every subagent stop. Catches polling-loop zombies (`while pgrep | while true | while sleep | tail -f | watch -n`) and gradle daemons left behind by the subagent's bash invocations. Closes the BambiProject Cycle 1 multi-hour gradle zombie: builder dispatched `while pgrep -f testDebugUnitTest; do sleep 5; done` which infinite-looped because the gradle daemon AND the polling shell both carried the matched pattern in argv. User manually `pkill`-ed 45 min later. Uses `ps -axo "pid= command="` (cross-platform; BSD pgrep lacks `-a`); filters out `track-agent`, `/claude`, sweep itself, `ps -axo`. Surfaces up to 5 hits as WARN to stderr + appends `<ts>|<agent>|<pid>|<cmd>` rows to `zombie-audit.log` under `MEMORY_DIR`. Informational — never blocks the agent stop event. Opt-out: `APD_ZOMBIE_SWEEP=0`. Pattern set deliberately excludes `node`/`python`/`dotnet` — too broad in dev-server-heavy projects, false positives erode trust. Still CC-only — Codex 0.128 has no SubagentStop hook equivalent. New `test-codex-adapter` §40 (5 assertions covering spawn-and-detect, audit-log capture, opt-out, no-stale-match after kill). Test count 341 → 346.
- **feat(pipeline): v6.3 C — builder cycle cap (max_cycles).** `pipeline-advance builder` now counts dispatches per task in `.builder-count` and blocks runaway re-dispatch loops. Default cap = 2 (one initial + one re-dispatch after reviewer rejection). Counter persists across rollback + re-advance — every dispatch costs a cycle. Reset wipes. Closes the BambiProject Cycle 1 runaway pattern (3 builder cycles for a polish task, ~28 min agent time). Override per spec via line in spec-card.md: `builder: max_cycles=4` (explicit higher cap with rationale), `builder: max_cycles=unlimited` (no cap). Parser uses the same bold/italic tolerance as `adversarial: max_defects`. Block message names three forward paths: (a) STOP and review whether implementation-plan.md is complete or adversarial is flagging the same issue repeatedly; (b) decompose into smaller tasks and reset; (c) raise the cap with rationale via rollback + re-advance. Counter is NOT incremented when blocked — re-running after rollback + cap raise starts from the same number, not one above. `workflow.md §0b` documents the field. New `test-codex-adapter` §41 (7 assertions: first/second advance under default cap, third blocked, no counter bump on block, raised cap, unlimited allows arbitrary dispatches, reset wipes). Test count 346 → 353.
- **feat(pipeline): v6.3 B — reviewer cycle cap + `pipeline_mode: polish`.** Scoped down from the original B memo. (a) Reviewer cycle cap (mirror of v6.3 C builder cap). `.reviewer-count` counter at `pipeline-advance reviewer`; default 2; override via `reviewer: max_cycles=N|unlimited`. Reset wipes. (b) `pipeline_mode: polish` preset. Lowers BOTH builder and reviewer default caps to 1 — no re-dispatch. Explicit per-phase `max_cycles` still takes precedence over the preset. Named `polish` (not `lean`) to avoid conflict with the existing "Lean" semantic (= `adversarial: skip` opt-out for tiny tasks). Deliberately deferred to v6.4: adversarial cycle cap (rare in practice; no `pipeline-advance adversarial` step; needs a different counter mechanism) + auto-spec follow-up for dismissed adversarial findings (separate feature, not a fix). `workflow.md §0b` renamed (singular → plural "phase cycle caps"), polish-mode subsection added. New `test-codex-adapter` §42 (8 assertions: default cap=2 first+second allow, third block, no bump on block, reset wipes, polish caps both at 1, explicit override beats preset). Side fix: §40 (v6.3 A zombie sweep) flakiness eliminated. Original wait loop checked pgrep visibility before invoking track-agent, but the sweep uses `ps -axo`, which has different process-table flush timing on some runs. Replaced with explicit ps-only wait (up to 2 s). 8-run stress test confirms stability. Test count 353 → 361. With `pipeline_mode: polish` + defaults, the BambiProject Cycle 1 second builder dispatch would have BLOCKED at #2, forcing human review at the right moment instead of 3 cycles of agent thrash.

## v6.2.0 — 2026-05-06

Diagnostics symmetry across both runtimes for stale plugin cache cleanup, plus SPEC threat-model rationale motivated by the CC 2.1.121–128 scan. Test count: 278 → 280.

- **docs(spec): rationale for guard-based enforcement.** Added a paragraph to §4.3 explaining why APD relies on guard `exit 2` + the compiled `validate-agent` Go binary instead of CC permission prompts. Motivated by CC 2.1.121 + 2.1.126: `--dangerously-skip-permissions` now skips writes to `.claude/skills/`, `.claude/agents/`, `.claude/commands/`, and the entire `.claude/`, `.git/`, `.vscode/`, and shell config files. Anyone running CC in that mode bypasses every permission rule, so APD's enforcement boundary cannot live there.
- **feat(cc): stale plugin cache detection in `pipeline-doctor`.** New block in §10 reads `~/.claude/plugins/installed_plugins.json`, finds the active `claude-apd@<marketplace>` install path, and lists sibling per-version cache directories not referenced by the JSON. Each is shown with `du -sh` size and a manual `rm -rf` hint. Read-only — no destructive action from the doctor. Detected 48 MB of stale cache on the development machine (3 dirs: 6.1.0, 6.1.1, 6.1.2). Verified `claude plugin prune` does not handle this scenario — it only cleans auto-installed dependencies.
- **fix(cc): remove broken `CACHE_NAME` warn from `pipeline-doctor` §10.** The pre-existing `basename(dirname($APD_PLUGIN_ROOT))` check had been a false-positive every run since v6.0 self-containment moved the plugin payload into `plugins/apd/` (`CACHE_NAME` always resolved to `plugins`, never to a version string). New stale-cache detection above covers the meaningful diagnostic; the broken block deleted.
- **feat(codex): symmetric stale plugin cache detection in `codex-doctor`.** New "Plugin cache" section between MCP server and Summary checks `$CODEX_HOME/plugins/cache/*` for sibling version dirs. Codex's v6.0+ self-contained cache layout makes the walk simpler: `$APD_PLUGIN_ROOT` is itself the version dir, so `dirname` lands on the version-parent directly. Dev-mode runs (`$APD_PLUGIN_ROOT` outside the cache prefix) print `_ok` "running from non-cache path" instead of false-positiving.
- **test: 2 new assertions in `test-codex-adapter` §15.** Asserts that `apd cdx doctor` output contains a `Plugin cache` section and that the dev-mode `running from non-cache path` skip fires (tests scaffold via `mktemp`, so APD_PLUGIN_ROOT is the dev repo path). Count 278 → 280.
- **docs(spec): §14 audit cleanup.** Removed 5 stale entries (Codex 0.121.0 marketplace blocker, slash-menu skill listing, .mcp.json gap, manifest version lag from §13 + §14) — all resolved in 0.124+ or v6.0. Reworded 3 entries (`SessionStart`, `codex exec`, pipeline reset) to drop stale version references ("v5.1 candidate", "v4.7.21+F2 docs"). 13 → 9 limitations.
- **test: regression coverage for `guard-bash-scope` read/write distinction.** New `test-codex-adapter` §27 (10 assertions) verifies that read commands (`cat`, `grep`, `head`, `tail`, `wc`, `less`) on `.apd/pipeline/spec-card.md` ALLOW (exit 0) and write commands (`>`, `>>`, `cp`, `rm`, `sed -i`) BLOCK (exit 2). Closes the 2026-04-10 Bambi Run #9 false-positive memo as RESOLVED on current master (the original bug does not reproduce; coverage prevents future regression).
- **feat(pipeline-gate): stage completeness soft warn.** After `.done` signature verification succeeds, `pipeline-gate` now lists modified files in any dispatched builder's scope that are not staged for commit. Reads `.apd/pipeline/.agents` for dispatched builders, finds each agent file (`.apd/agents/<name>.md` or `.claude/agents/<name>.md`), extracts scope from either Codex YAML `scope:` list or CC inline `guard-scope <paths>` hook command, and cross-references against `git diff --name-only` + `git ls-files --others --exclude-standard`. Soft warn — exit 0 always (per memo: sometimes files are intentionally left out). Closes the 2026-04-16 BambiProject "Verifikacija emaila #31" miss (RegisterScreen.kt left out of a 22-file commit). New `test-codex-adapter` §28 (4 assertions: positive warn + file naming + no-false-positive when staged + no-false-positive out-of-scope). Test count 280 → 294.
- **feat(track-agent): CC parallel same-type dispatch gate.** `track-agent` SubagentStart now blocks (exit 2) when an agent of the same `agent_type` started within `APD_PARALLEL_WINDOW` seconds (default 30) and has not emitted a matching `SubagentStop` for its `agent_id`. Closes 2026-04-16 BambiProject #48 (3× backend-api dispatched in 34s, drove orchestrator into destructive-git recovery). Cross-platform epoch math (`date -j` BSD / `date -d` GNU). Different agent types are unaffected. `APD_PARALLEL_WINDOW=0` disables the gate. CC-only — Codex has no equivalent hook surface (per `reference-codex-0.128-doc-verified.md`); Codex side requires orchestrator discipline. New `test-codex-adapter` §29 (5 assertions: first dispatch ALLOW + parallel BLOCK + different-type ALLOW + after-stop ALLOW + window=0 ALLOW). Test count 294 → 299.
- **fix(apd-init): mkdir deny coverage.** `apd-init` settings.json `permissions.deny` block extended from 4 to 8 patterns. The original 4 all required a `*/` prefix (e.g. `Bash(mkdir */.apd/pipeline)`), which CC's glob does not match against the bare form `mkdir .apd/pipeline` — the most common orchestrator pre-pipeline command. New 4 patterns cover the bare form (`Bash(mkdir .apd/pipeline)`, `Bash(mkdir -p .apd/pipeline)`, `Bash(mkdir .apd/pipeline/*)`, `Bash(mkdir -p .apd/pipeline/*)`). `permissions.deny` overrides hook-ask since CC 2.1.101, so the prompt never appears — naive users no longer get the chance to approve a destructive directory create. Defense in depth still includes `guard-bash-scope` and `guard-pipeline-state`. New `test-codex-adapter` §30 (9 assertions: settings.json exists + each of the 8 deny patterns present verbatim). Test count 299 → 308.
- **test: lock-in `pipeline-advance spec` hard block.** Existing behavior since v3.6.0 (lines 184-198) — exits 1 when `spec-card.md` is missing or has no `R*` acceptance criteria — was never covered by an automated test. New `test-codex-adapter` §31 (2 assertions). Closes the spec-card side of `project-enforcement-gaps`; the adversarial-summary side is superseded by the v6.1 `.adversarial-pending` hard gate (already covered by §23/§25). Test count 308 → 310.
- **test: lock-in `pipeline-advance builder` hard block on missing plan.** Existing behavior (lines 240-244) — builder exits 1 when `.apd/pipeline/implementation-plan.md` is absent — was never covered by an automated test. New `test-codex-adapter` §32 (1 assertion). Closes `project-implementation-plan-step` (the plan-as-precondition design ships as builder-step gate rather than a separate `pipeline-advance plan` subcommand). Test count 310 → 311.
- **test: lock-in `superpowers:` agent prefix rejection.** Existing behavior (`pipeline-advance` lines 257-265 reviewer + 363-371 builder) — reviewer/builder steps reject any `.agents` `stop` event whose `agent_type` matches `^superpowers:` and emit `BLOCKED: No project Reviewer/Builder agent was dispatched!` with guidance toward `Agent({ subagent_type: "code-reviewer", ... })` — was never covered by an automated test. New `test-codex-adapter` §33 (2 assertions: rejection exit + guidance message). Closes `feedback-superpowers-conflict`; superpowers is also disabled at the `enabledPlugins` level by `apd-init`. Test count 311 → 313.
- **feat(mcp): `apd_pipeline_metrics()` 9th MCP tool.** Reads `.apd/memory/pipeline-metrics.log` and returns structured runs (timestamp, task, phase ts, status, adversarial summary T/A/D, agent counts). `limit` arg caps recent runs (0 = all, max 200). Closes the v6.1 deferred item; replaces the `apd-miro` workaround that read the log directly. Also wired into `install-codex-config` `_APD_TOOLS` tuple, `codex-doctor` `EXPECTED_TOOLS` list, and `plugins/apd/.mcp.json` per-tool approval block. New `test-codex-adapter` §34 (3 assertions: total/list, limit subset, numeric field parse) + §2 loop count adjusted from 8 → 9. Test count 313 → 317.
- **docs(skill): switch Codex `apd-miro` to `apd:apd_pipeline_metrics()`.** Procedure step 1 now calls the MCP tool instead of `cat .apd/memory/metrics.csv`; Exit criteria reference updated; `agents/openai.yaml` `default_prompt` rewrites the workaround language. Closes the v6.1.0 known gap noted in the original `apd_pipeline_metrics()` audit (CHANGELOG v6.1.0 A6 bullet). CC `skills/apd-miro/SKILL.md` is unchanged — CC uses the `bash .claude/bin/apd pipeline metrics` CLI shortcut, not MCP. No test impact.
- **feat(mcp): C2 Phase 2a — TOML agent parser support.** `apd_mcp_server` now reads Codex-canonical `.codex/agents/<name>.toml` files alongside the legacy `.apd/agents/<name>.md` format. New `_parse_agent_toml()` (via `tomllib` on 3.11+, `tomli` fallback) and `_parse_agent()` dispatcher; `_agents_dir()` priority is `.claude/agents/` → `.codex/agents/` → `.apd/agents/`. `apd_list_agents` globs both extensions; `apd_guard_write` tries `.toml` before `.md`. `--with tomli` added to `args` in `plugin .mcp.json`, `install-codex-config`, and `codex-doctor` so Python <3.11 has the parser. **No behavior change for existing users** — projects with only `.apd/agents/*.md` keep working. Test §35 (4 assertions: TOML list discovery + in-scope allow + out-scope block + legacy `.md` backward-compat). Test count 317 → 321. Phases 2b–2d (migration utility, flip default, sunset) deferred to subsequent v6.2 sessions.
- **feat(cdx): C2 Phase 2b — `apd cdx agents migrate` utility.** New subcommand in `agents-scaffold` converts `.apd/agents/*.md` → `.codex/agents/*.toml` in-place. Supports `--dry-run` (preview without writing) and `--force` (overwrite existing targets). Idempotent: re-run skips files that already exist. Source `.md` files are preserved so the legacy fallback in `_agents_dir()` continues to work. Output TOML has Codex-documented fields (`name`, `description`, `model`, `model_reasoning_effort`, `developer_instructions`) plus a clearly labelled "APD extensions" section (`max_turns`, `scope`, `readonly`). Body content uses `"""..."""` by default, falls back to `'''...'''` literal string if body itself contains `"""`. `bin/apd` help text + `agents-scaffold` help text updated. Test §36 (5 assertions: dry-run no-write, real migrate creates target, TOML field shape, idempotent skip, source preserved). Test count 321 → 326. Phases 2c (flip `add` default to `.toml`/`.codex/agents/`) and 2d (sunset `.md` fallback target v6.4) remain.
- **fix(cdx): codex-doctor surfaces migrate hint.** When `.apd/agents/` contains `.md` agent files but `.codex/agents/` has no `.toml` files, `codex-doctor` now warns and suggests `apd cdx agents migrate` so users discover the C2 migration path through their existing health check. Hint clears automatically once migration completes (counts go to 0/N+ on next run). Test §37 (2 assertions: hint appears + hint clears). Test count 326 → 328.

## v6.1.3 — 2026-05-04

CC + Codex plugin audit cleanup. Test count: 257 → 278. Verified against `developers.openai.com/codex/{hooks,subagents,mcp,plugins/build}`.

- **fix(cc): drop redundant monitor declaration.** `monitors/monitors.json` ran the same `session-start` script that already fires as `SessionStart` + `PostCompact` hooks. The monitor produced a "Monitor stream ended" notification every session with zero added behavior. Removed the file and the `monitors:` field in `plugin.json`; SPEC §11.1 + §19 + README + CLAUDE.md aligned with the monitor-less layout.
- **fix(cc): bump `APD_MIN_VERSION` to 2.1.101.** First CC release where the `SessionStart` hook fires reliably for plugins. `session-start` + `verify-apd` now read `MIN_CC_VERSION` from `plugins/apd/.apd-version` (relocated from repo root, where it had been orphaned since v6.0 plugin self-containment).
- **feat(codex): apply_patch / Edit / Write enforcement.** New `bin/core/guard-file-edit` (core) + `bin/adapter/cdx/guard-file-edit` (cdx shim) block file-edit targets that have not been pre-cleared by `apd_guard_write`. The MCP tool records cleared targets into `.apd/pipeline/.guarded-writes` (10 min TTL); the file-edit hook reads that cache. `install-codex-config` block 5a wires the `PreToolUse apply_patch|Edit|Write` hook into project `.codex/hooks.json`. `spec-card.md` + `implementation-plan.md` allowlisted; `.apd/pipeline/` state and outside-project paths block hard. Canonical payload `tool_name: "apply_patch"` per Codex docs.
- **fix(guard): runtime-write detection in protected dirs.** `guard-bash-scope` now also runs the runtime-write detector (node / python / ruby / php / perl `-e` writes) when the command targets the plugin cache or `.apd/pipeline/`, closing a shell-bypass for those paths. DRY refactor extracted `_runtime_write_detected` helper.
- **fix(codex): canonical agent frontmatter.** All 5 `templates/codex/agents/*.md` use `model: gpt-5.4` (was `sonnet`/`opus`) and `model_reasoning_effort: high` (was `effort: xhigh`). Documented Codex 0.128 model values are `gpt-5.3-codex-spark` / `gpt-5.4` / `gpt-5.4-mini`; canonical effort field is `model_reasoning_effort`. Closes the v6.1.1 deferred M4 item.
- **fix(codex): `AGENTS.md` template structure.** Replaced `<fill in>` placeholders with required `## Stack` / `## APD` / `### Pipeline` / `### Guardrails` / `### Mandatory skills` / `### Human gate` sections so freshly scaffolded projects pass `apd-audit` + `codex-doctor` checks. Skill refs use bare names (`apd-brainstorm`) instead of MCP-tool-style `apd:apd-brainstorm`.
- **fix(codex): `codex-doctor` extended checks.** Added `AGENTS.md` required-sections + `<fill in>` + file-edit hook wiring checks. Hybrid checkout `.claude/` warning softened.
- **fix(pipeline): reset clears `.guarded-writes`.** `pipeline-advance reset` rm-line includes the new clearance cache file.

## v6.1.2 — 2026-04-29

Hotfix from BambiProject live pipeline evidence: spec-card.md authored with markdown-bold around the `adversarial:` directive (`**adversarial:** skip — <reason>`) was not recognized by `pipeline-advance`'s opt-out parser. The verifier therefore demanded the adversarial pass even though the spec opted out — the user's workaround was to dispatch a trivial adversarial-reviewer to satisfy the gate.

- **fix(pipeline): markdown-bold tolerance on adversarial directive parsing.** Both `pipeline-advance` parser sites — the reviewer-step `adversarial: skip` opt-out (introduced in v3.x) and the verifier-step `adversarial: max_defects=N` severity gate (introduced in v6.1 B2) — relaxed their regex from `^adversarial:` to `^[-*_ \t]*adversarial[-*_ \t]*:`. Six skip-variant inputs and three max_defects bold-variant inputs now match: `**adversarial:**`, `**adversarial**:`, `*adversarial:*`, `- adversarial:`, `**Adversarial:**`, plus the original plain form. Test section 26 covers all variants. Tests: 248 → 257.

## v6.1.1 — 2026-04-29

Codex skill-payload quality fixes from the v6.1.0 audit. Test count: 246 → 248.

- **H1 — apd-brainstorm advance-vs-exit clarified.** Codex and CC brainstorm skill text now distinguishes "do not advance while asking questions / presenting options / revising design" from the required exit: after explicit user approval, write the spec-card.md and call the spec pipeline advance as the only valid exit. Codex `agents/openai.yaml` prompt now carries the same wording.
- **H2 — Codex-native audit evals.** Added three `runtime: codex` apd-audit scenarios covering missing builder scope, stale `.claude/` references in `AGENTS.md`, and missing APD MCP per-tool approval blocks. Canonical evals now total 27; `eval-mirror` keeps CC mirror at 24 by excluding Codex-only scenarios and keeps Codex mirror at 24.
- **H3 — Both-runtime eval fixtures seed AGENTS.md.** The brainstorm, GitHub Projects, and Miro "both" scenarios now materialize `AGENTS.md` alongside `CLAUDE.md`, so Codex skill behavior is not tested against Claude-only context.
- **M5 — skill-eval runtime filtering.** `skill-eval --list` now shows the `runtime` field. `--rubric` and `--judge` execute only scenarios whose `runtime` is `both` or matches `--runtime`; explicit `--dry-run --runtime <cc|codex>` validates the same no-spawn execution subset. Section 24 adds coverage for the Codex subset (21/27), raising `test-codex-adapter` to 248 checks.
- **Deferred M4 — Codex agent `model:` values.** Left `sonnet` / `opus` in Codex agent templates untouched. Needs an author decision on whether those fields are descriptive labels or runtime selectors before changing to `gpt-5.x`.

## v6.1.0 — 2026-04-28

Skill quality + pipeline gate refinements per `docs/plans/v6.1-skills-and-pipeline-improvements.md`. Test count: 226 → 246.

**Track A — Skills authoring quality**

- **A1 — Pushy descriptions across 15 skills.** Description field now leads with a third-person trigger statement, lists explicit trigger phrases, and uses MANDATORY for hard-required skills (apd-tdd, apd-debug, apd-finish). Targets undertriggering surfaced by skill-creator audit. CC + Codex mirrors. Char counts 373–556, all under the 1024 description limit.
- **A2 — Concrete examples in 5 skills.** Anthropic-format Input/Output Example blocks (2-3 per skill) added to apd-debug, apd-audit, apd-finish, apd-github, apd-miro for both CC and Codex mirrors. Each example grounds the skill methodology in a realistic scenario: failing-test → root-cause walks for apd-debug, audit recommendation blocks for apd-audit, decision trees for apd-finish, lifecycle states for apd-github, and frame-update before/after for apd-miro.
- **A3 — Terminology consistency sweep.** Glossary normalized across all 15 skill files: `pipeline step → pipeline phase`, `acceptance criteria → R-criteria`, `Result: X issues → X findings`, `structural issue → structural finding`, `spec card → spec-card.md` for file references. The literal `## Spec card` heading inside sample issue bodies is left as-is.
- **A4 — Eval framework.** Scenario-driven evaluation harness for every shipped skill. Canonical source `plugins/apd/evals/<skill>/*.json` (24 scenarios — 8 skills × 3 each); `bin/core/skill-eval` runner with `--list`, `--dry-run`, `--rubric`, `--judge` modes; `bin/core/eval-mirror` syncs canonical scenarios into `skills/<skill>/evals/` (CC) and `plugins/apd/skills/<skill>/evals/` (Codex). Evals are advisory, not a pipeline gate. Spec under `plugins/apd/evals/README.md`.
- **A5 — Progressive disclosure for `apd-setup`.** Split the 389-line monolith SKILL.md (over Anthropic's 500-line soft ceiling for active-context skills, and frequently triggered) into a 140-line top-level guide plus three on-demand `reference/` files: `agent-templates.md` (auto-detect rules + builder/reviewer specs), `rules-templates.md` (CLAUDE.md sections, verify-all, rules, memory, settings, gitignore, MCP recommendations), and `init-checklist.md` (gap analysis table + example walkthrough + verification). SKILL.md links to each reference using Anthropic Pattern 1 (`See [reference/Y](reference/Y)`). CC-only — Codex `apd cdx init` CLI is unaffected.
- **A6 — Fully-qualified MCP tool names in Codex skills.** 83 bare references to APD MCP tools (`apd_advance_pipeline`, `apd_pipeline_state`, `apd_guard_write`, etc.) across 7 Codex `SKILL.md` + 7 `agents/openai.yaml` files now use Anthropic's `ServerName:tool_name` form (`apd:apd_advance_pipeline`, …). Audit also surfaced three references to a non-existent `apd_pipeline_metrics()` tool in `apd-miro`; replaced with a documented combination of `apd:apd_pipeline_state()` plus a direct `.apd/memory/metrics.csv` read until a metrics MCP tool ships.
- **A7 — Time-sensitive language audit.** Single hit: `apd-tdd` Codex SKILL.md pinned the `apd_role` parameter workaround to Codex 0.121.0. Rephrased as version-free ("Codex's multi_agent role-mismatch approval prompt") so the note ages cleanly across Codex releases.

**Track B — Pipeline gate refinements**

- **B1 — Adversarial pre-flight gate.** Closes the bambi run #34 ~2m wasted dispatch surfaced when adversarial-reviewer was triggered before reviewer.done. Two-prong gate:
    - **Hard (mechanical):** CC `track-agent` SubagentStart exits 2 when `adversarial-reviewer` is dispatched without `reviewer.done` OR without the `.adversarial-pending` marker (= adversarial opted out or already recorded). Codex `apd:apd_adversarial_pass` refuses early at the recording step with a parallel error.
    - **Soft (instruction):** `plugins/apd/rules/workflow.md` step 6b spells out the order gate; both `apd-tdd` SKILL.md Hand-off blocks (CC + Codex) point at the marker as the green light; `apd:apd_advance_pipeline` and `apd:apd_adversarial_pass` MCP docstrings name the gate.
    - test-codex-adapter section 23 covers all three branches per runtime (no marker → block, only reviewer.done → block, both markers → accept) plus a fourth check that regular `code-reviewer` dispatch is never caught by the adversarial gate. 232 → 239 checks.
- **B2 — Severity gate (`max_defects` spec-card field).** New optional `adversarial: max_defects=N|unlimited` line in `spec-card.md` lets the user opt into a strict severity threshold. `pipeline-advance verifier` parses the field and refuses to advance when the adversarial dismissed-defect count (`D` in `ADVERSARIAL:T:A:D`) exceeds the budget. Default (field absent) = `unlimited` — same behavior as pre-v6.1, no migration cost. Both `apd-brainstorm` skill files (CC + Codex) recommend per task size: hotfix → `unlimited`, real task → `0`, complex → `0` or `N` with rationale. test-codex-adapter section 25 covers parse + decision branches: `max_defects=2` (parsed, D=8 > 2 → block, D=2 → allow), missing field (default unlimited), `max_defects=unlimited` (explicit), colon variant `max_defects: 3`, plus a smoke test on the BLOCKED message wording. 239 → 246 checks.
- **B3 — maxTurns bump across the board.** Bambi run #34 produced 2 maxTurn exhausts on 7-R features (code-reviewer hit at 4m 8s, adversarial-reviewer at 5m+) and live builder runs showed re-dispatch mid-feature too. Memory feedback `feedback-maxturn-counterintuitive-speedup.md` already validated higher maxTurns wins because re-dispatch costs more turns than running through. Final landscape:
    - **Builders** (backend, frontend, testing, master `agent-template.md`): `40 → 60`
    - **Reviewers** (`reviewer-template.md`, `adversarial-reviewer-template.md` + matching Codex variants): `30 → 80`
    - Reviewers get the larger budget because they walk every file in the diff; builders write code in chunks. testing was at 30 pre-bump (drift); now aligned with the builder default at 60.
    - workflow.md, apd-setup SKILL + reference docs updated. Test count unchanged (246) — the change is purely data-value.

**Other**

- `docs/SPEC.md` 7.2 updated to 7 Codex skills (was stale at 4); new 7.3 section documents the eval framework; test-codex-adapter check count updated.

## v6.0.3 — 2026-04-27

Critical regression fix for CC users on v6.0.x. Session-start hook reported
`guard-git`, `pipeline-advance`, and `pipeline-gate` as MISSING, breaking
the pipeline.

**Root cause.** v6.0 moved every framework binary into `<repo>/plugins/apd/`,
but `bin/lib/resolve-project.sh` still set `APD_PLUGIN_ROOT = $CLAUDE_PLUGIN_ROOT`
verbatim when CC was running the hook. CC sets `CLAUDE_PLUGIN_ROOT` to the
plugin cache **repo root** (e.g. `~/.claude/plugins/cache/.../6.0.1/`),
not the plugin folder. So `SCRIPT_DIR = $APD_PLUGIN_ROOT/bin/core` resolved
to a path that no longer exists in v6.0+ (`bin/` lives under
`plugins/apd/`, not at root). Direct script invocation kept working
because the fallback branch walked up from `${BASH_SOURCE[0]}` to land
inside `plugins/apd/`. The mismatch only surfaced under CC hook execution.

**Fix.** `resolve-project.sh` now detects v6.0+ layout and adjusts:
when `$CLAUDE_PLUGIN_ROOT/plugins/apd/bin` exists, set
`APD_PLUGIN_ROOT = $CLAUDE_PLUGIN_ROOT/plugins/apd`. Falls back to the
old behaviour for pre-v6.0 caches that still have `bin/` at the plugin
root, so users on a stale cache during transition keep working until
they `/plugin update`.

## v6.0.2 — 2026-04-27

Fixes Codex TUI prompting for APD MCP tool approval even though `plugins/apd/.mcp.json` declared every APD tool with `approval_mode = "approve"`.

Live Codex 0.125 testing showed that plugin-shipped MCP approval metadata is not applied by the TUI approval gate. `install-codex-config` now writes a project-local, complete `[mcp_servers.apd]` override into `<project>/.codex/config.toml`: `command = "uv"`, relative `mcp/apd_mcp_server.py`, `cwd = "<plugin-root>"`, plus all eight `[mcp_servers.apd.tools.<tool>] approval_mode = "approve"` blocks. This keeps plugin `.mcp.json` as the self-registration fallback while making the effective no-prompt path use Codex's working config surface.

Important detail: APD writes the full parent transport block, not just per-tool approval sections. Per-tool sections alone create an implicit TOML parent with no transport and Codex fails with `invalid transport in mcp_servers.apd`.

`codex-doctor`, `test-codex-adapter`, `docs/SPEC.md`, and `plugins/apd/mcp/README.md` were updated to match the hybrid model.

## v6.0.1 — 2026-04-27

`verify-apd` Section 8 (synthetic pipeline end-to-end test) now refuses to run when an active real-task pipeline is in flight. Previously, if the test got triggered (via `apd verify` re-run, or other code paths that invoke verify-apd) while a project was mid-pipeline, it would overwrite `spec-card.md` and `implementation-plan.md` with `APD-VERIFY-OPT-OUT`/`APD-VERIFY-TEST` content, append fake agent events to `.agents`, set the pipeline lock, and (when gh-sync is wired) open a GitHub issue — forcing a manual ~3-minute recovery to restore real state.

Hard guard added at the top of Section 8: skips the entire end-to-end test when any of these are true:
- `spec-card.md` exists with a task name not starting with `APD-VERIFY-` (or with no `# Task:` header at all)
- `.lock` directory present (another pipeline operation in flight)
- `spec.done` exists for a task other than an `APD-VERIFY-*` synthetic

When skipped, `verify-apd` prints a clear warning telling the user to `apd pipeline reset` first if they want to exercise the test, and surfaces the skip in the summary as `Pipeline: skipped (active pipeline)`. The remaining 8 sections still run as usual.

Reported live by a CC user during a real GDPR-delete task pipeline, with the same incident also having corrupted a previous welcome-bonus pipeline (commits `58dde25` etc.). No more silent overwrites.

## v6.0.0 — 2026-04-27 — Plugin self-containment

**Major refactor.** Every framework binary, template, rule, and the MCP server itself now live inside `plugins/apd/`. The Codex plugin cache, which only mirrors the plugin folder, finally contains everything the MCP server needs — closing the v5.0.9–10 plugin-shipped `.mcp.json` gap that was reverted in v5.0.11. `install-codex-config` becomes cleanup-only for the MCP server section; per-project `<project>/.codex/config.toml` no longer carries `[mcp_servers.apd*]` blocks.

### Layout changes (repo root → `plugins/apd/`)

```
bin/        →  plugins/apd/bin/
mcp/        →  plugins/apd/mcp/
rules/      →  plugins/apd/rules/
templates/  →  plugins/apd/templates/
VERSION     →  plugins/apd/VERSION
```

Stays on the repo root (CC plugin auto-discovery + repo tooling):

- `.claude-plugin/{plugin.json,marketplace.json}` — CC manifests
- `hooks/hooks.json` — auto-discovered by Claude Code from `${CLAUDE_PLUGIN_ROOT}/hooks/`
- `skills/` — auto-discovered by Claude Code (top-level CC skills, including the CC-only `apd-setup`)
- `monitors/monitors.json` — referenced by `.claude-plugin/plugin.json` relative to repo root
- `.agents/plugins/marketplace.json` — Codex marketplace manifest
- `bump-version`, `.gitignore`, `README.md`, `CHANGELOG.md`, `LICENSE`, `docs/`, `examples/`

### MCP server self-registration

`plugins/apd/.mcp.json` now ships with the plugin and registers the APD MCP server with `cwd: "."`. Codex auto-loads this from the plugin cache at `~/.codex/plugins/cache/codex-apd/apd/<v>/`, which now contains `mcp/apd_mcp_server.py`. Per-tool approval modes for all 8 tools live in the same manifest under `mcpServers.apd.tools.<name>.approval_mode`.

### Migration for existing users

`apd cdx init` (i.e. `install-codex-config`) detects any legacy `[mcp_servers.apd]` and `[mcp_servers.apd.tools.<tool>]` blocks in `<project>/.codex/config.toml` and removes them. Backup of the original is written next to the file (`config.toml.bak.<epoch>`). After upgrading the plugin via `codex plugin marketplace upgrade codex-apd`, run `apd cdx init` once per project to clean up the legacy blocks.

### Path reference updates

- `${CLAUDE_PLUGIN_ROOT}/bin/...` → `${CLAUDE_PLUGIN_ROOT}/plugins/apd/bin/...` in all CC hooks, monitors, top-level CC skills, agent templates, and example agent files
- `APD_PLUGIN_ROOT` (computed by every script) now resolves to `plugins/apd/` instead of repo root. Scripts that need repo-root-only paths (the Codex marketplace manifest, top-level skills) reference an explicit `REPO_ROOT="$APD_PLUGIN_ROOT/../.."` instead
- `bump-version` updates `plugins/apd/VERSION`, `plugins/apd/.codex-plugin/plugin.json`, and `.agents/plugins/marketplace.json` in addition to the CC manifests

### Tests

`bin/core/test-codex-adapter` reorganised: 213 passing checks (was 209 before v6.0). New checks cover plugin `.mcp.json` validity, `cwd: "."`, all 8 per-tool approval entries, and migration of legacy `[mcp_servers.apd*]` blocks. `codex-doctor` now flags legacy MCP blocks and verifies plugin `.mcp.json` presence.

### Breaking

- Anyone with hardcoded `apd-template/bin/...` or `apd-template/mcp/...` paths in external scripts must update to `apd-template/plugins/apd/bin/...` etc.
- Pre-v6.0 `.codex/config.toml` files keep working until `apd cdx init` is rerun, but the plugin-shipped registration takes precedence — running both can cause Codex to spawn the MCP server twice.

## v5.0.11 — 2026-04-27

Fourth patch in the v5.1 chain. Reverts the v5.0.9-10 plugin .mcp.json self-registration experiment after a second live-test crash.

### What broke (again)

After v5.0.10 shipped, `codex plugin marketplace upgrade codex-apd` pulled the new `plugins/apd/.mcp.json`. Codex started without the v5.0.9 `invalid transport` crash (good), but `apd_ping` failed with:

```
⚠ MCP client for `apd` failed to start: MCP startup failed: handshaking with MCP server failed: connection closed: initialize response
```

`~/.codex/log/codex-tui.log` shows the actual cause:

```
MCP server stderr (uv): can't open file '/Users/zoranstevovic/.codex/plugins/cache/codex-apd/mcp/apd_mcp_server.py': [Errno 2] No such file or directory
```

### Root cause

The Codex plugin cache layout is narrower than we assumed. After `codex plugin marketplace upgrade`, the plugin lives at `~/.codex/plugins/cache/codex-apd/apd/<version>/` and contains only the contents of `plugins/apd/` from the repo — `.codex-plugin/`, `.mcp.json`, `skills/`. It does **not** include `mcp/apd_mcp_server.py`, `bin/core/*`, `bin/adapter/cdx/*`, or `VERSION`, all of which live at the repo root *outside* the plugin directory. With `cwd: "../.."` in our manifest, Codex resolved cwd to `~/.codex/plugins/cache/codex-apd/` and spawned `uv run python mcp/apd_mcp_server.py` from there — file not found.

Plugin-shipped self-registration is fundamentally incompatible with our current layout. The fix is to move `mcp/`, `bin/`, and `VERSION` into `plugins/apd/` (plugin self-containment), which is a structural refactor — v6.0 territory, not a patch. Until then, the absolute-path writer in `install-codex-config` stays.

### Revert

- **Removed: `plugins/apd/.mcp.json`** — broken self-registration entry.
- **`bin/adapter/cdx/install-codex-config`** — restored to v5.0.8 behaviour. Writes `[mcp_servers.apd]` (command + args, absolute path to the active checkout's `mcp/apd_mcp_server.py`) plus 8 per-tool `[mcp_servers.apd.tools.<name>]` approval blocks. The legacy block is no longer "removed on next run"; it is now the canonical block we want there.
- **`bin/adapter/cdx/codex-doctor`** — MCP checks reverted to config.toml-based (looks for `[mcp_servers.apd]` + 8 per-tool blocks; warns when path doesn't match `APD_PLUGIN_ROOT`).
- **`docs/SPEC.md` §3, §12, §18.1** — reverted to v5.0.8 wording, with a new explanatory paragraph at the end of §3 documenting the failed v5.0.9-10 attempt as a cautionary note pointing at the v6.0 plugin-self-containment refactor.
- **`bin/core/test-codex-adapter`** — back to the v5.0.8 form. Total 211 → 209 PASS / 0 FAIL (the 2 plugin-mcp-specific checks added in v5.0.10 are gone with their feature).

### Lessons

- The "test through marketplace" rule held: v5.0.9 and v5.0.10 both passed all 211 unit tests because the framework tests run against the dev repo where `mcp/apd_mcp_server.py` exists at `${APD_PLUGIN_ROOT}/mcp/`. The marketplace cache is a different path layout entirely. Only the live `codex plugin marketplace upgrade` + TUI session catches this.
- Feedback memory updated: don't assume the plugin cache mirrors the repo; check what files Codex actually copies into `~/.codex/plugins/cache/<marketplace>/<plugin>/<version>/` before designing plugin-relative paths.

### Live unblock for users on v5.0.10

If your project's `.codex/config.toml` was emptied during the v5.0.10 attempt, run `apd cdx init` once v5.0.11 ships — it will rewrite `[mcp_servers.apd]` and per-tool approvals back into the file.

## v5.0.10 — 2026-04-26

Third patch in the v5.1 chain. Emergency fix for v5.0.9 — live test caught a Codex startup crash that local-cache testing would have missed.

### What was broken in v5.0.9

v5.0.9 shipped `plugins/apd/.mcp.json` and stopped writing top-level `[mcp_servers.apd]` into user config.toml — but kept writing the eight `[mcp_servers.apd.tools.<name>]` per-tool approval blocks. After running `apd cdx init` on a v5.0.9 project, `<project>/.codex/config.toml` contained only the per-tool blocks. TOML semantics implicitly defines `mcp_servers.apd` as a parent table whenever any `[mcp_servers.apd.tools.<name>]` block exists; that parent had no `command` / `url`, so Codex refused to start: `Error loading config.toml: invalid transport in mcp_servers.apd`. Per-tool blocks cannot legally exist without a parent transport block in user config.

### Fix

- **`plugins/apd/.mcp.json` gains a `tools` field.** Codex `RawMcpServerConfig` accepts `tools: HashMap<String, McpServerToolConfig>` per `codex-rs/config/src/mcp_types.rs:241`; `McpServerToolConfig` carries the `approval_mode` field (line 56). All eight APD tools (`apd_ping`, `apd_doctor`, `apd_advance_pipeline`, `apd_guard_write`, `apd_verify_step`, `apd_adversarial_pass`, `apd_list_agents`, `apd_pipeline_state`) now declare `approval_mode = "approve"` inside the plugin manifest itself. Codex picks them up alongside the server registration.
- **`bin/adapter/cdx/install-codex-config` is cleanup-only.** It writes nothing under `[mcp_servers.apd*]`; on re-run it strips both pre-v5.0.9 top-level `[mcp_servers.apd]` and v5.0.9 per-tool `[mcp_servers.apd.tools.*]` blocks. If config.toml has nothing to clean, the script is a no-op (the file is not even created).
- **`bin/adapter/cdx/codex-doctor` updated.** New OK check: plugin `.mcp.json` includes per-tool approvals for all 8 APD tools. New BAD check: legacy `[mcp_servers.apd.tools.*]` block(s) still in user config.toml — explains the `invalid transport` crash and points at `apd cdx init` for cleanup.

### Doc updates

- `docs/SPEC.md` §3 — clarifies that all MCP config (server + per-tool approvals) ships in plugin `.mcp.json` since v5.0.10.
- `docs/SPEC.md` §12 (configuration surfaces) — `<project>/.codex/config.toml` row reworded as cleanup-only.
- `docs/SPEC.md` §18.1 — Step 1 of `install-codex-config` is now "MCP cleanup-only" with a pointer back to v5.0.10 motivation.

### Tests

- `bin/core/test-codex-adapter` — replaced `wrote per-tool approval blocks` assertion with `first install skips MCP cleanup on empty config (nothing to remove)`. Replaced eight `config.toml auto-approves <tool>` checks with eight `plugin .mcp.json auto-approves <tool>` checks. Added a hard fail-on-presence check for `[mcp_servers.apd*]` in user config. Repair test now expects "[removed] legacy APD MCP block" instead of "[updated] APD per-tool approvals". TOML parse check now skips when config.toml doesn't exist (no-op installs leave it absent). Total 210 → 211 PASS / 0 FAIL.

### Live unblock

If you ran `apd cdx init` on v5.0.9 and Codex now refuses to start with `invalid transport in mcp_servers.apd`, empty the project config (or run v5.0.10's `apd cdx init` once it ships):

```bash
> <project>/.codex/config.toml          # one-shot unblock
# OR after v5.0.10 marketplace-upgrade:
bash <project>/.codex/bin/apd cdx init   # cleanup happens automatically
```

## v5.0.9 — 2026-04-26

Second patch in the v5.1 chain. Plugin self-registers its MCP server via `plugins/apd/.mcp.json`; closes the v5.0.6 exec-mode bootstrap gap.

### What was broken

`install-codex-config` wrote `[mcp_servers.apd]` into every user's `<project>/.codex/config.toml` with the absolute path to the dev checkout's `mcp/apd_mcp_server.py`. That worked locally but was the root cause of every "MCP path is stale" repair, every WARN about plugin MCP overwriting earlier definitions, and the entire reason `codex exec` had no automatic APD bootstrap (the user-config block had to be written manually first via `apd cdx init`, which doesn't fire in exec mode).

### Fix

- **New file: `plugins/apd/.mcp.json`** registers the APD MCP server with `command: "uv"`, `args: ["run", "--with", "mcp", "python", "mcp/apd_mcp_server.py"]`, `cwd: "../.."`. Codex 0.124+ auto-loads plugin-shipped `.mcp.json` (`core-plugins/loader.rs::normalize_plugin_mcp_server_value`), normalises `cwd` against the plugin root (`plugins/apd/`), and the resulting `cwd = repo-root` is then applied to the stdio launcher's `Command::current_dir` (`rmcp-client/stdio_server_launcher.rs:231`). The Python server already self-locates via `Path(__file__).resolve().parent.parent`, so it finds the rest of the repo from there.
- **`bin/adapter/cdx/install-codex-config` no longer writes `[mcp_servers.apd]`.** That block is now provided by the plugin. The installer keeps the per-tool `[mcp_servers.apd.tools.<name>]` approval blocks (plugin `.mcp.json` doesn't carry per-tool approvals). Crucially, the existing replace logic still treats `[mcp_servers.apd]` as APD-owned, so any legacy block from APD < v5.0.9 is **removed on next run** — without that cleanup, Codex would print "plugin MCP overwrote earlier server definition" on every session.
- **`bin/adapter/cdx/codex-doctor` updated.** Old check ("config.toml has `[mcp_servers.apd]`") now reports a WARN if it finds the legacy block, and a new check confirms `plugins/apd/.mcp.json` registers the apd server. A second new check verifies all 8 per-tool approval blocks are present.

### Why `cwd: "../.."`?

The plugin's MCP server (`mcp/apd_mcp_server.py`) lives at the repo root — outside the plugin directory itself — because it depends on `bin/core/*`, `bin/adapter/cdx/*`, and `VERSION` which all live at the repo root. The `cwd: "../.."` value places the spawned process at `plugins/apd/../..` = repo root, which is what the Python server expects via its `__file__`-based path resolution. A future major release will move all of this into a self-contained `plugins/apd/` and drop the `../..`.

### Doc updates

- `docs/SPEC.md` §3 (MCP server) — explains the plugin .mcp.json registration path, the `cwd: "../.."` rationale, and the residual install-codex-config role.
- `docs/SPEC.md` §12 (configuration surfaces) — `<project>/.codex/config.toml` row reworded: "8 per-tool approval blocks; `[mcp_servers.apd]` ships in plugins/apd/.mcp.json".
- `docs/SPEC.md` §18.1 (install-codex-config steps) — Step 1 reworded as "per-tool approvals + legacy cleanup".

### Tests

- `bin/core/test-codex-adapter` — replaced "config.toml has `[mcp_servers.apd]`" check with a paired "no legacy block" + "plugin .mcp.json registers apd". Repair test now asserts the legacy block is removed instead of rewritten. Doctor label scan updated. Total: 209 → 210 PASS / 0 FAIL.

### Live verification still needed

This patch ships untested-in-TUI per the marketplace-only rule. Next step is `codex plugin marketplace upgrade codex-apd` on `~/Projects/Test`, then a fresh TUI session to confirm `apd_ping` works **without** `install-codex-config` having pre-written the server block.

## v5.0.8 — 2026-04-26

First patch in the v5.1 chain. Surfaces a real install bug discovered during the v5.0.7 live marketplace test on `~/Projects/Test`.

### What was broken

`apd cdx skills install` defaulted to `direct-drop` mode (symlinks into `~/.codex/skills/apd-*`). That default was correct for Codex 0.121.0 because the marketplace install path was upstream-blocked (openai/codex#18258). On Codex 0.124+ the marketplace path works, the plugin cache populates correctly, and skills surface in the `/` slash menu — but the legacy `~/.codex/skills/apd-*` symlinks coexist with the plugin cache and produce **duplicates in the slash menu** (4 historical Codex skills shown twice; the 3 newly-ported v5.0.7 skills shown once because they had no legacy symlinks).

### Fix

- **`bin/adapter/cdx/skills-install` default flipped to marketplace.** `apd cdx skills install` (no flag) now registers the local marketplace and enables `[plugins."apd@codex-apd"]` instead of writing user-level symlinks. Reflected in subcommand dispatch: `MODE` now defaults to `marketplace`.
- **`--legacy-symlink` flag retained** (alias `--direct`, `--symlink-mode`). Existing automation that explicitly opts into direct-drop continues to work, but the script now prints a deprecation banner on every run explaining why the mode is bad on 0.124+ and pointing the user at the new default. The flag will be removed in a future major.
- **`--marketplace` install no longer prints the `EXPERIMENTAL` warning.** That warning was specific to 0.121's broken path-resolution; on 0.124+ the install is the supported flow. Replaced with a one-liner pointing the user at `codex plugin marketplace upgrade codex-apd` for the cache-refresh step.
- **`status` output reordered.** Marketplace block now leads (labeled "default since v5.0.8"); direct-drop block follows under a "deprecated" header.

### Doc updates

- `docs/SPEC.md` §1 (install matrix) and §19 (skill install spec) — reworded to match the new defaults.
- `bin/adapter/cdx/skills-install` header comment rewritten to lead with marketplace and label direct-drop as deprecated.
- `bin/adapter/cdx/skills-install` help text updated to surface `--legacy-symlink` instead of bare `--copy` / `--force` flags.

### Tests

- `bin/core/test-codex-adapter` — three updates and two new checks. Old "default install creates 4 symlinks" reframed as "`--legacy-symlink` install creates 4 symlinks". New checks: `--legacy-symlink prints deprecation warning`, `status shows legacy Direct-drop section labelled deprecated`. Total 207 → 209 PASS / 0 FAIL.

### Live cleanup for existing installs

If you ran `apd cdx skills install` before v5.0.8 and now see duplicate APD skills in the slash menu, remove the legacy symlinks once:

```bash
rm ~/.codex/skills/apd-brainstorm ~/.codex/skills/apd-debug ~/.codex/skills/apd-finish ~/.codex/skills/apd-tdd
```

Then restart the TUI. The marketplace cache will continue to provide the skills.

## v5.0.7 — 2026-04-26

Skill quality release — every APD skill on both runtimes now conforms to a single canonical template, with explicit triggers, exit criteria, and anti-patterns. Closes the long-standing structural drift across the eight CC skills and brings the Codex side from 4 → 7 skills.

### Skill template canon

- **New file** — `templates/skill-template.md` codifies frontmatter (CC: `name`, `description`, `effort`, `allowed-tools`, optional `disable-model-invocation`; Codex: just `name` and `description`), a four-section mandatory body (When to use / When to skip · Steps · Exit criteria · Anti-patterns) plus two optional sections (Iron Law where the skill has a real invariant, Hand-off where transitions exist), and an effort taxonomy. Anti-patterns explicitly accepts two formats: "Don't → Do" pairs (procedural skills) and "Common rationalizations" tables (anti-self-deception, used by tdd / debug / brainstorm / finish).
- **Cross-runtime parity table** — eight CC skills, seven on Codex; `apd-setup` is intentionally CC-only because `apd cdx init` CLI replaces it.

### CC skills brought to compliance (8 of 8)

- **Frontmatter** — added missing `allowed-tools` to `apd-setup`, `apd-brainstorm`, `apd-finish`, `apd-github`, `apd-miro`. The remaining three already had it.
- **Body** — added explicit `When to use / When to skip`, `Exit criteria`, and `Hand-off` sections to all eight (most had implicit equivalents in `Integration` / checklist tail).
- **Specific fixes:**
  - `apd-setup` — Step 1's "MANDATORY: run init scripts" was a top-level paragraph; refactored into a numbered first step under `## Steps`. Renumbered the rest (1→2 detect, 2→3 gather, 3→4 auto-detect agents, 4→5 generate files with subsections renumbered 5.1–5.8, 5→6 verify). Added Anti-patterns and Hand-off (→ `apd-audit`) — previously had neither.
  - `apd-audit` — removed forced "Iron Law" line ("NO TASK WITHOUT A HEALTHY PIPELINE FIRST" wasn't really an invariant, just a recommendation).
  - `apd-github` and `apd-miro` — added Anti-patterns sections (had none before).
  - All four "Common Rationalizations" tables (audit, brainstorm, debug, tdd) renamed to lower-case "Common rationalizations" to match template wording.

### Codex skills brought to compliance + parity (4 → 7)

- **New ports** — `plugins/apd/skills/apd-audit/`, `plugins/apd/skills/apd-github/`, `plugins/apd/skills/apd-miro/`. Each ships a `SKILL.md` adapted for Codex (references `AGENTS.md` instead of `CLAUDE.md`, `.apd/agents/` instead of `.claude/agents/`, `apd_pipeline_state()` / `apd_doctor()` / `apd_verify_step()` MCP tools instead of bash commands, `${APD_PLUGIN_ROOT}` instead of `${CLAUDE_PLUGIN_ROOT}`) plus an `agents/openai.yaml` with `display_name`, `short_description`, and `default_prompt` (Codex per-skill UX metadata, distinct schema from the plugin manifest's `interface.defaultPrompt`).
- **Existing 4 Codex skills** (`apd-brainstorm`, `apd-debug`, `apd-finish`, `apd-tdd`) — added explicit `When to use / When to skip`, `Exit criteria`, and `Hand-off` sections to match the template. Bodies otherwise unchanged.

### Validation

- `bin/core/test-codex-adapter` — 207 PASS / 0 FAIL.
- All 7 Codex `agents/openai.yaml` files parse as valid YAML.
- All 15 `SKILL.md` files (8 CC + 7 Codex) have valid YAML frontmatter.

### Known carry-over (not in this release)

- **`codex exec` has no APD bootstrap path** — flagged in v5.0.6, still open. Candidate for v5.1, likely via `.mcp.json` self-registration.

## v5.0.6 — 2026-04-26

Live re-validation against Codex 0.125.0 + manifest fix for hard limit introduced in 0.124+.

- **Codex 0.125.0 sanity test passed.** TUI session opened from `~/Projects/Test`, first user prompt fired `SessionStart` hook on schedule (`gap-analysis: ran` after stale-cache detection). `codex_hooks` is now listed in the stable feature set on 0.125. Tracks original v5.0.4 evidence (0.124) plus this re-confirmation; openai/codex#15269 quirk (fires on first prompt, not banner) still applies.
- **`plugins/apd/.codex-plugin/plugin.json` — `defaultPrompt` schema fix.** Codex 0.124+ enforces a hard cap of 3 entries × 128 chars each on `interface.defaultPrompt`; longer entries are silently dropped (`codex-tui.log` shows `WARN ... ignoring interface.defaultPrompt[0]: prompt must be at most 128 characters`). The previous single 240+ char entry was being ignored entirely. Replaced with three short user-facing starter prompts: "Bootstrap APD: run apd_doctor and gap analysis." / "Brainstorm a new APD spec card." / "Audit APD setup with apd_doctor."
- **Doc consequence — exec-mode bootstrap is no longer claimed via `defaultPrompt`.** SPEC §4.2, §11.2, §14, §19.3 reworded. The earlier hypothesis that the orchestrator picked up a long `defaultPrompt` as a system-style instruction is no longer valid in 0.124+; `defaultPrompt` is now strictly user-facing UX. `codex exec` lacks an automatic APD bootstrap path until a real upstream entry point ships — flagged as a known limitation, candidate for v5.1 (likely via `.mcp.json` self-registration).

## v5.0.5 — 2026-04-26

Docs-only patch closing two issues surfaced by `framework-audit`:

- **`docs/SPEC.md` §4.1 heading** — corrected "13 entries across **7** event types" → "**8** event types". The table below already listed all eight (adding `PostCompact` between `PreCompact` and `PermissionDenied`); only the heading counter was stale. Restores alignment with the durable rule "update SPEC in same commit as any framework change".
- **`README.md` Skills table** — added the missing `/apd-miro` row. `skills/apd-miro/` ships, but the Skills table listed only 7 of 8 skills.

## v5.0.4 — 2026-04-26

Documentation-only patch capturing live Codex 0.124.0 validation findings from a full TUI session test against `~/Projects/Test`.

### What we learned live

- **Plugin install via GitHub marketplace works on 0.124.** `codex plugin marketplace add zstevovich/claude-apd` clones the repo into `~/.codex/.tmp/marketplaces/codex-apd`, then enabling the plugin (`[plugins."apd@codex-apd"] enabled = true`) makes skills appear in the slash menu immediately.
- **MCP auto-registration works end-to-end.** After plugin enable, a fresh TUI session on a clean project leads to `.codex/config.toml` being populated with `[mcp_servers.apd]` + 8 per-tool approval blocks, and `.codex/hooks.json` with both `PreToolUse Bash → guard-bash-scope` and `SessionStart → cdx session-start`. Working hypothesis (not yet proven): the orchestrator invokes `apd cdx init` on its own because `defaultPrompt` tells it to call `apd_doctor`, which flags the gap. Unknown whether Codex itself also has a post-install hook path.
- **`apd_ping` via MCP returns a valid response on every session.** Confirmed output: `{"ok": true, "version": "5.0.2", "plugin_root": "/Users/.../apd-template", "project_dir": "/Users/.../Test", "runtime": "codex"}`.
- **`SessionStart` hook fires in TUI — but on first user prompt, not at banner display.** Tracked upstream as openai/codex#15269 ("SessionStart not firing on session start instead it fires on first user prompt submission"). Practical effect: gap-analysis runs on the first turn of every fresh TUI session, not at open. If the user cancels before sending the first message, the hook does not fire for that session.
- **`codex_hooks` feature is now `stable` on 0.124** (was "under development" on 0.121).
- **Plugin marketplace upstream is no longer blocked on 0.124.** The 0.121 issue (openai/codex#18258) appears resolved — `plugins` feature flag is stable, GitHub and local marketplaces both register cleanly.

### Documentation updates

- `docs/SPEC.md` §4.2 — version bumped from 0.121 to 0.124; added SessionStart first-prompt quirk + reference to openai/codex#15269.
- `docs/SPEC.md` §11.2 — reworded for 0.124 semantics; added live-validation paragraph with exact session and hook timestamps from the 2026-04-26 test.
- `docs/SPEC.md` §14 — updated SessionStart known-limitation entry; added new entry for the `.mcp.json` plugin-manifest gap (ongoing backlog for v5.1).

### Outstanding research (not blocking)

- **`.mcp.json` in plugin manifest.** Other Codex plugins (cloudflare, build-ios-apps) declare MCP servers via `.mcp.json` at plugin root. APD's `plugins/apd/` does not, so our MCP server is registered via post-install `apd cdx init` rather than natively by the plugin. Worth investigating whether we can ship an `.mcp.json` that tolerates a Python stdio server without hardcoded paths — deferred to v5.1 unless blocking.
- **Which actor wrote `.codex/config.toml` during the first fresh session** — the leading guess is the orchestrator itself, triggered by `defaultPrompt → apd_doctor` spotting the gap. Not a correctness issue but worth confirming so we know whether we can rely on it or need a harder post-install hook.

## v5.0.3 — 2026-04-26

Fixes a project-resolution bug surfaced by the first real Codex 0.124 TUI SessionStart test on a pure-Codex project.

### Context

- **New reality on Codex 0.124.0:** `SessionStart` hook **does** fire in TUI mode (per live test on `~/Projects/Test`, 2026-04-26 21:13:39). The earlier assumption that Codex only fired `SessionStart` in TUI on 0.121 and `codex exec` was blocked is now obsolete — in 0.124, hooks declared in `.codex/hooks.json` are honoured.
- Plugin-based MCP + hooks distribution (registered via `codex plugin marketplace add`) also works end-to-end: `apd_ping` returns a valid response with `version: 5.0.2`, `runtime: codex`, and the right `project_dir` after marketplace install + plugin enable.

### Bug

`bin/lib/resolve-project.sh` only recognised `.claude/` and `CLAUDE.md` as project markers. On a pure-Codex project (only `.codex/` and `AGENTS.md`), the upward walk climbed past the project and matched `~/.claude/` (the user-global CC config), resolving `PROJECT_DIR=$HOME` and tripping `APD_ACTIVE=false`. The session-start script then exited early, skipping the apd-init gap analysis.

Log evidence from the failing run:

```
21:13:39 START pwd=/Users/zoranstevovic/Projects/Test
21:13:39 resolve: PROJECT_DIR=/Users/zoranstevovic APD_ACTIVE=false
21:13:39 EXIT: APD_ACTIVE=false
```

### Fix

- `bin/lib/resolve-project.sh` now treats `.codex/` and `AGENTS.md` as first-class project markers alongside `.claude/` and `CLAUDE.md`, via a new `_apd_has_marker` helper used in all three resolution paths (git toplevel, pwd, upward walk).
- The upward-walk path now explicitly stops at `$HOME` and refuses to resolve `PROJECT_DIR=$HOME`. This prevents `~/.codex/` (global Codex config) and `~/.claude/` (global CC config) from being mistaken for a project root when a hook fires from a path with no markers above it.
- Verified on a clean `~/Projects/Test` (only `.codex/` present): `resolve: PROJECT_DIR=/Users/zoranstevovic/Projects/Test APD_ACTIVE=true gap-analysis: ran`.

### Tests

- `bash bin/core/test-codex-adapter` → **207/0 PASS** (no regressions).
- `verify-apd` on `examples/nodejs-react` → **60/20/2** (baseline held).

## v5.0.2 — 2026-04-26

Two fixes that together close the CRITICAL "SessionStart on Codex" gap, plus a convenience CLI for plugin updates.

### Codex SessionStart equivalent (A + B combined)

The CC `SessionStart` hook was fixed in CC 2.1.101 (re-confirmed on 2.1.119). Codex 0.121.0 fires `SessionStart` in TUI only, never in `codex exec`. Before this release, cdx had no runtime equivalent to CC's `bin/core/session-start` — no dynamic gap-analysis, no shortcut drift guard, no auto apd-init.

- **`bin/adapter/cdx/session-start`** (new) — drains stdin, restores `.codex/bin/apd` shortcut if deleted, runs `apd-init --quick` gap analysis with the same 1h throttle pattern as CC. Silent log at `<APD_PLUGIN_ROOT>/cdx-session-start.log`.
- **`bin/adapter/cdx/install-codex-config`** — new block 6 merges `SessionStart` into `.codex/hooks.json` idempotently, preserving any existing PreToolUse/PostToolUse entries.
- **`plugins/apd/.codex-plugin/plugin.json`** — `defaultPrompt` extended to instruct the orchestrator to call `apd_doctor` at session open. This is the exec-mode path (hook does not fire there). Caveat: activation of the new `defaultPrompt` depends on upstream `/plugin install` marketplace path, which is blocked in Codex 0.121.0 (openai/codex#18258). Fully active once upstream issue resolves.
- **`bin/adapter/cdx/codex-doctor`** — new check reports whether `.codex/hooks.json` wires SessionStart.
- **`bin/core/test-codex-adapter`** — +6 tests covering first-run write, hooks.json content, script executable bit, manifest mention of `apd_doctor`, and merge preservation in the repair scenario. Baseline moved 201 → 207.

### `apd update` convenience CLI

- **`bin/core/apd-update`** (new) — one command that pulls the framework with `git pull --ff-only` and re-runs project init (`install-codex-config` for `.codex/`, `apd-init --quick` for `.claude/`). Idempotent. Flags: `--check-only` (dry-run, exits before pull), `--skip-pull` (reinit only, no git fetch). Aborts cleanly on dirty working tree or non-FF divergence.
- **`bin/apd`** — dispatches `update` / `up` to the new script, help block updated.

### Documentation

- **`docs/SPEC.md`** — §1 (Distribution: `apd update` row), §2 (CLI surface: `update` subcommand), §4.2 (Codex hooks: now 2 hooks, SessionStart table), §11.2 (Codex session-start dual path — TUI hook + exec `defaultPrompt`), §12 (hooks.json content), §14 (SessionStart known-limitations updated).

## v5.0.1 — 2026-04-24

Two small post-merge fixes.

- **`rules/workflow.md`** — align opener of `## 0. Lean vs Full mode` with Codex `AGENTS.md` (*"Not every task needs every gate. Pick the mode at spec time:"*). Previously the CC wording (*"Every pipeline cycle runs in one of two modes"*) read neutrally and the orchestrator defaulted to Full even for Lean-eligible tasks; the Codex phrasing encourages picking the lighter mode when it fits.
- **`bin/core/pipeline-doctor`** — include `guard-compact` and `guard-send-message` in the Guard Coverage section. Both guards exist in `bin/core/` and are wired in `hooks/hooks.json`, but doctor listed only 8/10. Now reports 10/10.

Verified on `examples/nodejs-react`: `verify-apd` baseline unchanged at 60/20/2.

## v5.0.0 — 2026-04-24

**Multi-runtime era.** APD becomes first-class on both Claude Code and OpenAI Codex. The major bump reflects the conceptual shift, not breaking changes — existing CC users see only additive changes (new files under `mcp/`, `plugins/apd/`, `bin/adapter/cdx/`, `bin/compiled/`). Codex side ships an MCP server (8 tools), per-tool approval registration, hook adapter, install flow, 4 Codex-native skills, AGENTS.md template, and direct-drop plus marketplace distribution paths.

The release also bundles four runtime-polish fixes (F1-F4), a documentation reorganisation (Part B for Codex install + authoritative runtime SPEC), and the corrections from two real-world Codex Lean tests (commits `bc6a93a` and `7374bd7`) on the PHP test project.

### Codex adapter (consolidated since v4.7.x)

- **MCP server** (`mcp/apd_mcp_server.py`) — FastMCP wrapper exposing 8 tools: `apd_ping`, `apd_doctor`, `apd_pipeline_state`, `apd_list_agents`, `apd_advance_pipeline`, `apd_guard_write`, `apd_verify_step`, `apd_adversarial_pass`. Defense in depth on `apd_guard_write` (regex `[A-Za-z0-9_.-]+` whitelist + filesystem escape detection). Empty-pass guard on `apd_adversarial_pass` (notes ≥80 chars when total=0). Per-tool approval blocks written into project `.codex/config.toml` (Codex 0.121.0 has no server-wide default).
- **Codex plugin manifest** (`plugins/apd/.codex-plugin/plugin.json`) — APD interface, capabilities, `defaultPrompt` injecting "Follow the APD pipeline …" at session start.
- **Codex marketplace** (`.agents/plugins/marketplace.json`) — `INSTALLED_BY_DEFAULT` registration so APD is first-class in every Codex project (when upstream `/plugin install` works; current 0.121.0 has openai/codex#18258 blocking it — direct-drop is the supported path).
- **Codex skills** (`plugins/apd/skills/{apd-brainstorm, apd-tdd, apd-debug, apd-finish}/`) — markdown body + `agents/openai.yaml` per skill.
- **Codex install adapter** (`bin/adapter/cdx/install-codex-config`) — 8-step idempotent flow: MCP server registration → per-agent sandbox skip (intentional, Codex 0.121.0 doesn't enforce) → `.codex/bin/apd` shortcut → `.apd/config` seed → AGENTS.md write-only-if-missing → `.apd/rules/*` → pure-Codex `.apd/` scaffold (skipped on hybrid) → hooks.json merge.
- **Codex skills install** (`bin/adapter/cdx/skills-install`) — direct-drop (default, symlinks `~/.codex/skills/apd-*` → repo) and `--marketplace` modes (latter experimental, blocked upstream).
- **Codex hook adapter shim** (`bin/adapter/cdx/guard-bash-scope`) — parses Codex hook stdin JSON and forwards to core `guard-bash-scope`. Single PreToolUse Bash event wired (Codex 0.121.0 supports only this reliably in `codex exec` mode).
- **Codex doctor** (`bin/adapter/cdx/codex-doctor`) — 6-section audit (prerequisites, global config, project `.codex/`, .apd content, AGENTS.md, MCP server syntax + 8 tool functions present).
- **AGENTS.md template** (`templates/codex/AGENTS.md`) — Codex orchestrator master guide; mirrors CLAUDE.md role for the Codex runtime.
- **5 Codex agent templates** (`templates/codex/agents/`) — backend-builder, frontend-builder, testing, code-reviewer, adversarial-reviewer.
- **4 Codex rules** (`templates/codex/rules/{brainstorm, debug, finish, tdd}.md`) — phase-specific orchestrator guidance.

### F1 — Inline "Next:" runtime guidance

`bin/core/pipeline-advance` builder/reviewer/verifier cases now print a runtime-neutral "Next:" line at the end of each gate. Reviewer case has 3 branches (Lean opt-out / Full pending / fallback). Spec case retained its existing CC-flavored Next-steps block as separate concern. **Why:** orchestrator was reading lifecycle from AGENTS.md/workflow.md only — runtime reinforcement closes the loop.

### F2 — Reset lifecycle documentation

- `templates/codex/AGENTS.md` — added step 10 (`apd_advance_pipeline("reset")`) to the Order of operations. Previously orchestrator never knew to call reset, causing telemetry loss + stale spec-card.
- `rules/workflow.md` — corrected two false "auto-resets" claims (lines 43, 86); pipeline does NOT auto-reset, must be called manually. Documented the correct command and what it archives.

### F3 — guard-audit.log sanitisation

Heredoc commit messages were producing 51 garbage lines in real Test logs, surfacing as 51 WARNs per `apd report` call.

- **Writers** (`bin/lib/style.sh::log_block` + `bin/core/guard-git::log_block`): collapse newlines/CR in `cmd_summary` so each blocked event is exactly one log line.
- **Parsers** (`bin/core/pipeline-report` + `bin/core/pipeline-advance` reset case): silently skip orphan lines (legacy multi-line entries from pre-fix writers) instead of WARN-spamming. Pattern matches `^YYYY-MM-DD HH:MM:SS|`.

Net: zero WARN output post-fix; legacy garbage is invisible to users; future writes are one-line.

### F4 — Caller-provided "New rule" with "None" default

`pipeline-advance` reset case: caller passes optional learning string as 2nd arg (`apd_advance_pipeline("reset", "always run composer dump-autoload after model changes")`); session-log entry uses it directly. Empty/missing → "None" (no manual session-log edit needed). Newlines sanitised so each event stays one log line.

Removes user-facing placeholder `[fill in or "None"]` that previously required manual session-log edit. AGENTS.md step 10 + workflow.md document the optional 2nd arg.

### Documentation

- **`docs/SPEC.md`** — authoritative runtime map. 23 sections (Part I surface map + Part II internals). Documents every guard, MCP tool, hook event, constant (budget thresholds, timeouts, regex patterns), install step, manifest field. Auto-loaded into framework-internal CLAUDE.md context. **Convention:** code without a SPEC entry is undocumented; update SPEC in the same commit as any framework change.
- **`GETTING-STARTED.md` Part B polish** — Step 1 (marketplace) flagged as Codex 0.121.0 upstream-blocked (openai/codex#18258); Part B (direct-drop) noted as recommended Codex install today.

### Tests

- `bash bin/core/test-codex-adapter` → **201/0 PASS** maintained throughout the F1-F4 series; bash syntax checks (`bash -n`) clean on every modified script.
- Two real-world Codex Lean test cycles: comment-validator-minimum-lengths (1m 32s) and category-validator-no-leading-digit (1m 39s). Test 2 was the definitive Lean decision-logic validation (clean prompt, orchestrator independently picked Lean with original-wording rationale).
- `examples/nodejs-react` verify-apd baseline confirmed at **60/20/2** (the 20 FAILs are structural: install-time files not shipped in example + 8 guard tests needing real hook context).

### Known limitations (carried forward)

- Codex 0.121.0 marketplace install upstream-blocked (openai/codex#18258). Direct-drop is the supported install path.
- Codex `/` slash menu doesn't list APD skills (same upstream).
- `pipeline-advance` spec case retains CC-specific Next-steps block (works for CC, ignored by Codex orchestrator).
- `SessionStart` hook flagged not firing on some projects (CRITICAL backlog).
- F4 caller-provided arg path live-validated only via documentation read in Test 2; arg-path live test pending (default "None" path is exercised on every reset).
- `bump-version` script does NOT update `plugins/apd/.codex-plugin/plugin.json` automatically — fixed manually for this release; backlog item to extend the script.

---

## v4.7.21 — 2026-04-23

Codex usage tuning — four soft levers that shave ~25-35% tokens on a typical mixed workload without touching pipeline gating. Additive changes only; existing callers of `apd_verify_step()` / `apd_pipeline_state()` keep working unchanged.

### Added
- **`templates/codex/AGENTS.md` — Recon section** before "Order of operations". Gives the Codex orchestrator three explicit rules before writing the spec card: (1) structural tools first (`apd_list_agents()` + `apd_pipeline_state()`) instead of opening files, (2) Grep/rg over full-file Read, (3) `≤ 7 file reads` green zone with "decompose the task instead" as the escape hatch beyond that. Pure guidance — no gate. Addresses the biggest concrete token burner observed on real Codex cycles (orchestrator reading 14+ files during recon when 5-7 would suffice).
- **Lean vs Full pipeline documentation** — formalises the previously-undocumented `adversarial: skip — <reason>` opt-out in `bin/core/pipeline-advance`. Lean skips adversarial for small, contained work (<5 files, no migration/auth/public-API/security/cross-module refactor); Full (default) runs every gate. Mechanical cap preserved: opt-out is only honored when the spec has ≤ 2 `R*:` criteria, otherwise the line is ignored. Added to `rules/workflow.md` (new `## 0. Lean vs Full mode` section), `templates/codex/AGENTS.md` (new section + step 7/8 reorder so adversarial correctly precedes the verifier gate — matches actual `pipeline-advance` enforcement), and `templates/codex/rules/brainstorm.md` (mode selection in the "Converge on a design" summary template).
- **`apd_pipeline_state()` `budgets` field** — advisory green/yellow/red status for `spec_criteria` (green ≤4, yellow 5-7), `reviewed_files` (green ≤4 → Lean-eligible, yellow 5-6, red 7+ → split the task), and `verifier_duration_s` (informational, nullable until verifier.done exists). No gate blocks on status — pure visibility to inform the Lean vs Full choice. New helper `_budget_status(value, green_max, yellow_max)`.
- **`apd_verify_step(scope="full"|"fast")` parameter** — fast mode passes `APD_VERIFY_SCOPE=fast` to verify-all.sh so a customised verifier can run build + touched-files tests only during builder REFACTOR iteration. Invalid scope rejected; empty string falls back to `full`. `pipeline-advance verifier` always runs with the default (env var unset → `full`) so the gate is unaffected. Safe-by-default: an uncustomised verify-all.sh just ignores the env var and runs its full logic. Framework reference at `bin/core/verify-all` and generated header in `apd-init` both `export APD_VERIFY_SCOPE="${APD_VERIFY_SCOPE:-full}"`; `.NET` example in `bin/core/verify-all` gains a commented fast-mode branch as the template pattern.

### Fixed
- **Framework-fallback path in `apd_verify_step` dropped `APD_VERIFY_SCOPE`.** When neither `.codex/bin/verify-all.sh` nor `.claude/bin/verify-all.sh` existed, the tool fell through to `_run_core("verify-all", ...)` which built a fresh env dict independently — `scope="fast"` silently degraded to `full` on the fallback. `_run_script`/`_run_core` now accept an optional `env_extra` kwarg overlaid on `_codex_env()`; `apd_verify_step` forwards `{"APD_VERIFY_SCOPE": scope}` explicitly on the fallback call. Caught by code review before landing.

### Tests
- `test-codex-adapter` grows four checks under new section **20c. apd_verify_step scope**: default resolves to `full` with env propagation, `scope="fast"` propagates `APD_VERIFY_SCOPE=fast`, invalid scope rejected with descriptive error, framework-fallback path forwards `APD_VERIFY_SCOPE` through `_run_core` (spy-based). Section 20 (`apd_pipeline_state`) gains a budgets-shape check. Test harness helper extraction now pulls `_budget_status` alongside the existing helpers. Total: **201/0 passing** (up from 196).

---

## v4.7.20 — 2026-04-18

### Added
- **`rules/workflow.md`** — new orchestrator rule explicitly permitting evidence-based verification of review findings against primary external sources (API docs, protocol specs, library contracts). Clarifies the adjacent "NEVER re-read code" rule: `WebFetch`-ing official documentation to check a specific claim in a review finding is NOT the same as replicating review work. Captures real-world pattern from BambiProject where the orchestrator dismissed a `Postmark ContentId` format finding by consulting Postmark docs — reviewer had hallucinated the format requirement, docs confirmed our code was correct. Documents the `accept-with-evidence | dismiss-with-evidence` requirement so future orchestrators don't drift back to feeling-based dismissals.

---

## v4.7.19 — 2026-04-18

### Added
- **`rules/workflow.md`** — new "MaxTurn sizing" subsection under *Model and effort discipline*. Captures the counterintuitive but real finding from two consecutive BambiProject runs: raising `maxTurns` makes pipelines *faster*, not slower, because it eliminates re-dispatch overhead (new agent re-reading spec/plan/sources from scratch) and prevents the context discontinuity bugs that reviewers catch and force fix cycles for. Documents APD defaults (40 builders / 30 reviewers), per-project override path (edit `.claude/agents/<name>.md`, auto-migration preserves non-legacy values), and an anti-pattern warning against lowering maxTurns "to save tokens".

---

## v4.7.18 — 2026-04-18

Deep audit bundle 5 — docs and nits. Closes out the audit cycle.

### Fixed
- **L2. `rotate-session-log` inconsistent echo/printf.** Line 72 used `printf '%s\n'`, line 74 used plain `echo` — the latter drops a trailing newline when the final line of kept content has none. Normalized to `printf '%s\n'` in both branches.

### Added
- **`docs/plans/README.md` + `docs/specs/README.md`** — archival markers explaining that dated planning/design documents reflect the state at time of writing and are not updated as the framework evolves. Points readers to authoritative current sources (CHANGELOG, templates, rules) and flags the specific drifts the audit found (`.claude/.pipeline/` → `.apd/pipeline/` in v4.3.4; `maxTurns` bumped in v4.7.13). Addresses L3 + L4 without editing every historical line — the docs remain as-written for context.

### Not applicable
- **L1** (`adapter/cc/guard-scope` missing scope paths) was a false positive. The adapter receives scope paths via `"$@"` from the per-agent hook template definition (`bash .../guard-scope {{SCOPE_PATHS}}`), which expands to `src/ tests/`-style positional args at template instantiation. Audit assumed hooks don't forward args — but this adapter is only called from template-generated agent frontmatter, not from `hooks/hooks.json`, so the args path works as designed.

---

## v4.7.17 — 2026-04-18

Deep audit bundle 4 — medium cleanup. Seven fixes across guards, init, reset, and test harness.

### Fixed
- **M1. `verify-contracts` file listing broke on spaces.** `for file in $file_list` word-split filenames that contain spaces, silently skipping them. Replaced with NUL-delimited `find -print0 | while read -r -d ''` and inline filtering for `node_modules`/`bin`/`obj`/`.d.ts`.
- **M2. `apd-init` stale-path migration left `.bak` leaks.** Four consecutive `sed -i.bak` calls on the same file each overwrote the previous `.bak`, and any intermediate failure left the file partially patched. Collapsed into one `sed -i.bak -e … -e … -e … -e …` invocation plus a post-loop `rm -f agents/*.bak` safety net.
- **M3. `pipeline-post-commit` regex was fragile to whitespace.** Now tolerant of leading whitespace and multiple spaces between the env var prefix and `git commit`, so CC payload formatters that collapse spaces no longer silently skip the post-commit reset.
- **M4. `verify-apd` session-log cleanup missed `APD-VERIFY-OPT-OUT`.** Only matched `APD-VERIFY-TEST`, so every run leaked one opt-out entry into the permanent log. Now matches any `APD-VERIFY-` prefix (TEST, OPT-OUT, and any future variants).
- **M6. `guard-bash-scope` whitelist was substring match, not prefix.** An allowed path of `src/` matched `other-project/src/foo` because `"src/"` appears as a substring. Now prefix-match after normalizing leading `./` and `~/`. **Behavior change for existing agents:** any agent whose allowed paths only passed via substring coincidence (e.g. allowed `lib/` matching `src/lib/foo`, or allowed `backend/src/` matching `api/backend/src/...`) will now correctly block. If an existing agent starts failing Bash writes after upgrade, the fix is to add the actual directory to the agent's scope paths.
- **M7. `session-start` → `apd-init --quick` timeout risk.** On projects with many agents and legacy frontmatter, the sed loops inside could approach the 5s hook budget on every new session. Cached: re-runs at most once per hour (stored in `.apd/pipeline/.last-init-check`).
- **M8. Half-done reset left no breadcrumb.** A killed `pipeline-advance reset` released the lock on EXIT but left the pipeline dir in a partial state with no indication. Now marks `.reset-in-progress` at reset start, removes it only on clean completion, and emits a `WARN: previous pipeline reset did not complete cleanly` on the next `pipeline-advance` call so the user can inspect.

### Not applicable
- **M5** (spec step deletes `implementation-plan.md` without atomic replace) was already fixed in a prior cleanup — spec-step `rm -f` no longer lists `implementation-plan.md`. Audit caught a false positive from an older source snapshot.

---

## v4.7.16 — 2026-04-18

Deep audit bundle 3 — security hardening across guards and timestamp parsing.

### Fixed
- **`guard-scope` path traversal.** `${FILE_PATH#"$PROJECT_DIR"/}` does not normalize paths, so `src/../../escape/foo` could slip past a prefix match on `src/`. Added canonicalization via `realpath` with a `cd + pwd -P` fallback, plus a defensive `..`-substring check that blocks any unresolved traversal even if normalization failed.
- **Adversarial-ordering check silent skip.** When the `.agents` timestamp couldn't be parsed by either `date -j -f` (BSD) or `date -d` (GNU), `ADV_EPOCH` became 0 and the whole ordering check was bypassed. Now fail-closed: unparseable timestamp → block with `adversarial-timestamp-unparseable` reason.
- **`guard-audit.log` silent skip.** Same pattern in `pipeline-advance` session-log enrichment and `pipeline-report` guard-blocks count — unparseable log timestamps were silently dropped from the count. Now emit a `WARN: … timestamp unparseable …` line before continuing, so the gap is visible.
- **`guard-git` mass-staging regex missed `--all=` long-form.** Expanded trailing character class to include `=`, so `git add --all=anything` and `git add -A=anything` also trip the block.
- **`validate_agent_entry` bash fallback was a single grep.** When the Go binary was missing (unsupported platform, corrupted install), enforcement silently degraded to `grep -q "|evt|name|"` — trivially satisfied by writing one forged line. Now fail-closed by default; users on unsupported platforms can opt in with `APD_ALLOW_UNVALIDATED_AGENTS=1`, which also prints a WARN every run.

### Note
H6 (`eval` with unsanitized `$ts` in `pipeline-report`) was already eliminated in v4.7.14 when the per-agent duration block was refactored — no longer applicable.

---

## v4.7.15 — 2026-04-18

Deep audit bundle 2 — lock handling and atomicity fixes.

### Fixed
- **Stale-lock reclaim race in `pipeline-advance`.** When two processes concurrently detected a stale lock (>5min), both could run `rmdir` + `mkdir` and both thought they owned the lock. The fallback `mkdir` return code is now checked, and a loser bails out with a clear "reclaimed by another session" message.
- **`verify-apd` backup directory collision.** Backup of live `.done` files went to a fixed `/tmp/apd-verify-backup/`, so concurrent runs or a stale leftover could silently restore wrong state into a live pipeline. Backup now uses `mktemp -d` (per-run unique path) and the cleanup restore clears it explicitly.
- **`pipeline-advance reset` agent-log atomicity.** The sequence was: parse `.agents` for metrics → write metrics → write session log → archive `.agents`. A crash between metrics write and archive lost the agent log permanently. Archive now happens immediately after parse, before any other write — the least-reconstructible record is safe first.

### Why it matters
All three issues were invisible under normal operation but guaranteed data loss on specific failure paths: concurrent dispatch (already observed in MEMORY), interrupted verify-apd runs, and Claude-Code timeouts mid-reset. None were reproducible in day-to-day use, hence the need for an audit to find them.

---

## v4.7.14 — 2026-04-18

Deep audit bundle 1 — three quick-win fixes surfaced by the v4.7.13 framework audit.

### Fixed
- **`pipeline-report` per-agent duration was dead code.** The Agents box compared the event field against `"START"`/`"STOP"` (uppercase) while `track-agent` writes lowercase `start`/`stop`, so durations never materialized. The `eval`-based bash parsing also treated the timestamp as an epoch integer when it is actually a human-readable string. Rewrote to lowercase match + `date -j`/`date -d` epoch conversion + tmp-file start/stop pairing (no `eval`).
- **`apd report --history` on Linux silently rendered an empty runs list.** The reverse-display used `tail -r || tac`, but `tail -r` is BSD-only and `tac` is GNU-only — fine on macOS, fine on most Linux distros, but the chain could still fail silently on setups missing both. Replaced with portable `awk` reverse.
- **`gh-sync builder|reviewer|verifier` recursively re-ran the pipeline step.** It added a GitHub comment and then called `pipeline-advance "$STEP"`, but `pipeline-advance` already invokes `gh-sync` at the end of each step — any direct call to `gh-sync builder` double-advanced. Removed the self-referential pipeline-advance call; gh-sync is now strictly side-effects (issue comment).

### Migration
Zero-effort. The per-agent duration section will now populate in `apd report`; the history list renders correctly on all platforms; any existing automation that used `gh-sync builder` directly no longer double-advances the pipeline.

---

## v4.7.13 — 2026-04-18

Follow-up to v4.7.12 (maxTurn metric). The metric revealed that default `maxTurns` values baked into templates were the actual cause of silent agent exhaust — builders capped at 20, reviewers at 15, both too tight for realistic tasks.

### Changed
- **`templates/agent-template.md`** — builder `maxTurns: 20` → `40`
- **`templates/reviewer-template.md`** — `maxTurns: 15` → `30`
- **`templates/adversarial-reviewer-template.md`** — `maxTurns: 15` → `30`
- **`examples/nodejs-react/.claude/agents/*`** — bumped to match new defaults
- **`skills/apd-setup/SKILL.md`** + **`skills/apd-audit/SKILL.md`** — documented new values

### Auto-migration
`apd init` (or `/apd-setup` gap analysis) now detects legacy `maxTurns: 20` on builders and `maxTurns: 15` on reviewers, bumps them to the new defaults, and reports `bumped maxTurns 20 → 40`. User-set values (anything other than the exact legacy numbers) are left untouched.

### How to customize
If you want a different limit on any agent, edit `.claude/agents/<name>.md` directly — the auto-migration only rewrites the exact legacy values.

---

## v4.7.12 — 2026-04-18

Real-world signal surfaced from BambiProject run #24: agents that exhaust maxTurn never fire `SubagentStop`, so the pipeline looked healthy in `apd report` even when 2/4 agents silently hit the budget wall.

### Added
- **MaxTurn exhaust tracking** — `.agents` log is parsed at pipeline reset; counts of total dispatches and exhausted agents (`start` without matching `stop`) are appended as two new columns to `pipeline-metrics.log`.
- **`apd report`** — new `MaxTurn exhaust: N/M agents` line in the current-run Agents box (only when > 0) and in the last-completed Quality box.
- **`apd report --history`** — new `MaxTurn Exhaust` section with aggregate rate across runs (green <10%, yellow <25%, red above), plus `mx:N` marker on each run row.
- **`bin/lib/agents-parse.sh`** — `parse_agents_log FILE` helper for consistent counting across callers.

### Migration
Zero-effort. Existing `pipeline-metrics.log` rows without the new columns render as before (aggregate section hidden). New rows start accumulating from the first post-upgrade pipeline.

---

## v4.7.11 — 2026-04-17

Follow-up to v4.7.10 — auto-refresh existing reviewer agents + stop `apd verify` from polluting metrics.

### Fixed
- **`pipeline-metrics.log` pollution** — `apd verify` creates synthetic APD-VERIFY-TEST / APD-VERIFY-OPT-OUT pipelines to exercise pipeline-advance. Those were being logged as real runs, showing up in `apd report --history` as "…" partial entries. Now `pipeline-advance` skips metrics writes when task name matches `APD-VERIFY-*`.

### Changed
- **`apd-init` auto-refreshes reviewer agents** — detects missing `.reviewed-files` directive (added in v4.7.10) in `code-reviewer.md` / `adversarial-reviewer.md` and regenerates from the current plugin templates. Lets existing projects adopt the scope fix without re-running `/apd-setup`.
- **`apd-init` cleans existing pollution** — one-time pass that strips `APD-VERIFY-*` entries from `pipeline-metrics.log` if present.

### Migration
Run `bash .claude/bin/apd init --quick` on any existing project to:
1. Refresh reviewer templates with the `.reviewed-files` scope directive
2. Clean historical APD-VERIFY pollution from metrics log

---

## v4.7.10 — 2026-04-17

### Fixed
- **Reviewer scope drift** — second real-world incident on BambiProject: `adversarial-reviewer` was auditing files from a previous commit (ProcessFfaiWebhookCommand + WebhookSignatureMiddleware) instead of the current pipeline's changes — all 3 findings out-of-scope. Root cause: templates told the orchestrator "give the reviewer a list of changed files" without defining *how* to compute that list, letting orchestrator reasoning drift to `git diff HEAD~1 HEAD` after a fresh commit.

### Changed
- **`pipeline-advance reviewer`** now writes `.apd/pipeline/.reviewed-files` — the authoritative file scope for the current run. Computed as uncommitted tracked changes (`git diff --name-only HEAD`) plus untracked files (`git ls-files --others --exclude-standard`).
- **`templates/adversarial-reviewer-template.md`** — "What you receive" section rewritten: read ONLY files in `.reviewed-files`, dismiss findings outside that list, stop if empty/missing.
- **`templates/reviewer-template.md`** — new "Scope — files to review" section with the same directive.
- **`pipeline-advance reset` / post-commit cleanup / rollback** — all paths now also remove `.reviewed-files` for consistency.

### Migration notes
Existing projects keep using their generated `code-reviewer.md` / `adversarial-reviewer.md` until re-run of `/apd-setup` or `apd-init`. The `pipeline-advance` scope-write runs immediately for everyone — new runs produce `.reviewed-files`, agents that don't yet reference it will behave as before.

---

## v4.7.9 — 2026-04-16

### Fixed
- **verify-apd test harness** — "verifier passes with adversarial summary" test (lines 775–782) wrote `.adversarial-summary` without first injecting `|start|adversarial-reviewer|` into the agents log. `pipeline-advance` correctly hard-gates this (adversarial-summary-without-dispatch), so the test FAILed even on a healthy framework. The subsequent "adversarial ordering" test (lines 784–813) cascaded: rollback after the failed verifier removed `reviewer.done` instead of the never-created `verifier.done`, breaking setup.

Fix: inject fake `adversarial-reviewer` start/stop entries before writing `.adversarial-summary`, matching the pattern used at lines 796–797 for the ordering test. Reported by an external orchestrator analysis.

---

## v4.7.8 — 2026-04-16

Pipeline report now distinguishes critical guard saves from routine enforcement blocks.

### Changed
- **`apd report` — guard block breakdown** — the Quality section now lists each triggered guard reason with its count, marked `!` (critical save) or `·` (routine enforcement). Previously reports showed only a total count, which treated `destructive-git (2)` the same as `commit-no-prefix (1)`.

### Critical reasons (`!` yellow)
`destructive-git`, `force-push`, `--no-verify`, `secret-access`, `out-of-scope-write`, `out-of-scope-bash-write`, `lockfile-write`, `orchestrator-code-write`, `mass-staging` — these would have caused real damage if allowed through.

### Routine reasons (`·` dim)
`commit-no-prefix`, `push-no-prefix`, `adversarial-before-reviewer`, `pipeline-state-write`, `adversarial-summary-without-dispatch`, `pipeline-incomplete` — framework enforcing ordering/process, not damage prevention.

### Motivation
Real-world run (BambiProject "Verifikacija emaila #31") fired 3 guard blocks — two were `destructive-git` saves (builder tried `git stash drop`, orchestrator tried `git checkout -- . && git clean -fd` on 22 modified files), one was `orchestrator-code-write`. Previous report showed `Guard blocks: 3` with no indication that the framework had just prevented data loss.

---

## v4.7.7 — 2026-04-16

Builder effort bumped to `xhigh` for Opus 4.7 / future Sonnet 4.7 coding gains.

### Changed
- **Builder effort: `high` → `xhigh`** — new Opus 4.7 effort tier is Anthropic's recommended default for coding and agentic tasks. Applied to:
  - `templates/agent-template.md` — master builder frontmatter
  - `skills/apd-tdd/SKILL.md` — TDD skill runs at xhigh
  - `skills/apd-setup/SKILL.md` — setup generates new builders with xhigh
  - `rules/workflow.md` — model/effort discipline tables
  - `templates/CLAUDE.md.reference` — project template table
  - `README.md` — Five roles table

### Forward-compat note
Sonnet 4.6 does not support `xhigh` and will transparently degrade to `high` (Claude Code graceful fallback). Real effect kicks in when Sonnet 4.7 lands. No token cost change on Sonnet 4.6.

### Unchanged
- Orchestrator, Reviewer, Adversarial Reviewer — still `max` (all valid on their respective models).
- Builder model stays `sonnet` — we do not switch to Opus for implementation.

---

## v4.7.6 — 2026-04-15

### Added
- **Case study** — GLM-5 vs Claude Opus comparison on `apd.run` landing page. First completed pipeline run on a non-Anthropic model: 17m 13s, 52 guard blocks, 7/7 spec coverage, 99 files changed.

---

## v4.7.5 — 2026-04-14

### Fixed
- **session-start** — explicit `exit 0` at end prevents monitor from reporting false failure. `apd-init --quick` failure logged but does not propagate.
- **apd-init** — quick mode reports fix count before exiting

---

## v4.7.4 — 2026-04-14

### Fixed
- **monitors.json** — correct schema: `name` (required), `description`, `command`. Removed `timeout_ms` (not in plugin manifest schema, only in Monitor tool schema).

---

## v4.7.3 — 2026-04-14

### Fixed
- **monitors.json** — removed `name` and `persistent` keys not recognized by CC plugin system

---

## v4.7.2 — 2026-04-14

### Updated
- **Homepage** — plugin "Visit website" now links to `apd.run`

---

## v4.7.1 — 2026-04-14

### Added
- **PreCompact guard** — `guard-compact` blocks compaction while pipeline is in progress (CC 2.1.105+). Prevents context loss mid-pipeline. Allows compaction when pipeline is idle or complete.

### New enforcement
| What is blocked | Guard |
|----------------|-------|
| Compaction during active pipeline | `guard-compact` (PreCompact hook) |

---

## v4.7.0 — 2026-04-14

Plugin monitors — reliable session context loading.

### Added
- **Plugin monitors** — `monitors/monitors.json` with `apd-session-context` monitor that auto-arms on session start (CC 2.1.105+). Replaces unreliable SessionStart hook as primary context loader.
- SessionStart hook kept as fallback for CC < 2.1.105. Both are idempotent.

### Infrastructure
- Scanned CC 2.1.105–2.1.107 for APD-relevant changes

---

## v4.6.4 — 2026-04-14

### Added
- **Landing page** — `apd.run` homepage with hero, pipeline visualization, feature cards, stats, and install CTA
- **CNAME** — custom domain configuration for `apd.run`

---

## v4.6.3 — 2026-04-14

### Added
- **Interactive demo** — Report scene added to demo page with auto-padded box drawing
- **Pipeline Runs reports view** — Dashboard/Reports tab toggle with side-by-side terminal reports for Bambi and MojOff (last 10 runs each, all stats: trend, session, adversarial insights)

---

## v4.6.2 — 2026-04-14

### Fixed
- **History limit scopes all stats** — `--history N` now computes all statistics (avg, success rate, adversarial, session, trend) from the last N runs only, not the full log

---

## v4.6.1 — 2026-04-14

### Added
- **History limit** — `apd report --history 5` or `--history=5` shows last N runs
- **Desc sort** — history runs listed newest-first

---

## v4.6.0 — 2026-04-14

Pipeline report command — full recap dashboard for CLI.

### Added
- **`apd report`** — formatted pipeline recap with task info, step timing, spec coverage bar, adversarial findings, guard blocks, and agent durations. Called automatically by `apd-finish` before presenting push/PR options.
- **`apd report --history`** — all completed runs with success rate, trend analysis (last 3 vs prev 3), session stats (today/this week), adversarial insights (most hits, cleanest task).
- **Visual progress bars** — pipeline progress (`████████ 4/4`) and spec coverage (`██████████░░ 5/6`) with color-coded bars.
- **Iteration detection** — warns when builder→reviewer dominates total time, indicating possible rework cycles.
- **Changed files summary** — shows file count and top-level directories affected by the pipeline run.
- **Pipeline report screenshot** in README.

### Updated
- `apd-finish` SKILL.md — new Step 2 shows report before presenting options to user.

---

## v4.5.1 — 2026-04-13

### Added
- **`apd version`** — new command to display current version
- **Version in help** — `apd help` now shows version next to title

---

## v4.5.0 — 2026-04-13

CLI branding and stale hook cleanup.

### Added
- **CLI logo** — `apd_logo()` in `style.sh` renders pixel-art APD logo with terminal colors (violet A, blue P, green D, pipeline indicator). Displayed in `apd help` and `apd init`.
- **Stale SessionStart cleanup** — `apd-init` update mode detects and removes project-level SessionStart hooks from `settings.json` that override the plugin's `hooks.json` (common in pre-v4 projects).

---

## v4.4.0 — 2026-04-12

Runtime contract adapter layer — Phase 2 of ADR-001.

### Architecture
- **Adapter layer** — 9 guard scripts split into `bin/adapter/cc/` (CC-specific stdin JSON parsing) and `bin/core/` (platform-agnostic CLI args). Core guards are now testable without Claude Code or jq.
- **Explicit fail-open/fail-closed policy** — enforcement guards (git, scope, bash-scope, secrets, orchestrator, pipeline-state) fail-closed when jq is missing; advisory guards (lockfile, track-agent, pipeline-post-commit) fail-open with documented rationale.

### Updated
- `hooks.json` — all 8 hook entries point to `bin/adapter/cc/` shims
- Agent templates — all guard references updated to adapter paths
- `verify-apd` — functional tests use CLI args; adapter shim existence checks added; plugin detection validates both core and adapter layers
- `apd-init` — detects and auto-migrates stale `bin/core/guard-*` paths in existing agent files with visible STALE PATH warning

### Infrastructure
- `track-agent` debug logging moved from adapter to core via `--raw-payload` arg — adapter layer stays thin
- ADR-001 design spec and implementation plan added to `docs/`

---

## v4.3.4 — 2026-04-12

Pipeline relocation, quality enforcement, and SubagentStop workaround.

### Breaking change
- **Pipeline directory relocated** — `.claude/.pipeline/` → `.apd/pipeline/`. Claude Code treats `.claude/` as a protected path, causing permission prompts on every Write/Edit regardless of `permissions.allow` settings. Moving to `.apd/pipeline/` eliminates forced prompts.
- **Automatic migration** — `apd init` (update mode) detects old `.claude/.pipeline/`, moves contents to `.apd/pipeline/`, updates `.gitignore`, permission patterns in `settings.json`, and `workflow.md`.

### New enforcement
- **Adversarial dispatch verification** — verifier blocks if `.adversarial-summary` exists but no `adversarial-reviewer` start entry in `.agents` log. Prevents `ADVERSARIAL:0:0:0` bypass without actual dispatch.
- **Orchestrator code write instructions** — stronger workflow.md rules against orchestrator writing code directly or reading files after review to "verify". Reduced code-write guard blocks from 3/task to 0/task.

### Fixes
- **SubagentStop workaround** — CC SubagentStop hook has ~42% failure rate (GitHub #27755). Go binary now accepts agents with start but no stop if 30+ seconds elapsed. Eliminates false "No agent dispatched" blocks.
- **Rollback preserves implementation plan** — `pipeline-advance rollback` of builder step no longer deletes `implementation-plan.md`. Plan is frozen spec.
- **Workflow.md auto-update** — `apd init` update mode now replaces `workflow.md` when it contains stale `.claude/.pipeline` paths.
- **Timezone fix in Go binary** — elapsed time calculation uses local timezone for start timestamp parsing.
- **test-system agent_id format** — fake agent entries use valid CC agent_id format and realistic start/stop timing.

### Infrastructure
- **Agent dispatch debug logging** — `track-agent` logs full SubagentStart/Stop hook JSON to `agent-dispatch-debug.log` for dispatch analysis.
- **bump-version script** — local tool for consistent version updates across all files (plugin.json, marketplace.json, README, CLAUDE.md, memory).
- All guards, templates, rules, documentation, and tests updated for new `.apd/pipeline/` path.

---

## v4.2.0 — 2026-04-11

Enforcement hardening + quality gates.

### New enforcement
- **Adversarial ordering** — verifier blocks if adversarial-reviewer ran before reviewer step completed. Pipeline flow: builder → reviewer → fix → adversarial.
- **Adversarial opt-out limit** — skip only allowed for tasks with <=2 criteria. 3+ criteria = must dispatch adversarial-reviewer.
- **mkdir deny** — `permissions.deny` blocks orchestrator from creating `.pipeline/` directory manually. Must use `apd pipeline spec`.
- **SendMessage guard** — blocks SendMessage during active pipeline (SubagentStart/Stop hooks don't fire for continued agents).

### Fixes
- **Guard read false positive** — `cat spec-card.md 2>/dev/null` no longer blocked (redirect operators excluded from pipeline write check)
- **AGENTS_LOG missing in verifier** — adversarial ordering check was silently skipped because variable was undefined
- **sed criteria terminator** — `^\*\*[^A]` → `^\*\*[A-Z]` (correctly stops at `**Affected modules:`)
- **guard-bash-scope** — `*pipeline*` → `*.pipeline/*` (avoids matching APD tool names)
- **track-agent** — removed `log_block` from SubagentStart warning (not a real block, inflated counter)
- **Glob permissions** — added `**/.pipeline/` wildcard variants for absolute path matching
- **Implementation plan preserved** — `pipeline-advance spec` no longer deletes plan on re-run

### Infrastructure
- **Plugin update flow** — version bump required for `/plugin update` to pull changes (same version = cached)
- **Verify-apd** — adversarial ordering E2E test added (98 checks total)

---

## v4.1.1 — 2026-04-10

Fixes and hardening after real-world testing on Bambi and Test projects.

- **Complete audit trail** — all 8 guards now log to guard-audit.log via shared `log_block()`. Previously only guard-git logged blocks.
- **Forgery detection logged** — verify_done tamper attempts now written to guard-audit.log
- **Plugin cache guard** — fixed false positive blocking script execution (2>&1 matched as write)
- **verify-apd E2E tests** — fixed signed .done parsing, lock cleanup, adversarial agent ordering, trace markers, session-log fill-in cleanup
- **test-hooks** — checks plugin hooks.json instead of project settings.json (removed 3 false WARNs)
- **session-start** — shortcut creation moved before apd-init (prevents hook timeout), debug log includes date
- **apd-setup** — runs session-start as workaround for SessionStart hook not firing
- **guard-bash-scope** — removed over-broad "apd " whitelist bypass
- **.adversarial-summary** — multi-line safe parsing (head -1)
- **Dead feature removed** — pipeline-skip-log.md references cleaned up
- **Pipeline run #8** — documented (Test blog, 3 guard blocks, 8 adversarial findings)

---

## v4.1.0 — 2026-04-10

Tamper-proof pipeline enforcement with compiled Go binary.

### Highlights
- **Compiled Go validator** — `bin/compiled/validate-agent-*` creates HMAC-signed `.done` files. Orchestrator cannot forge pipeline steps — signature verified at every step transition and commit gate.
- **Adversarial reviewer hard gate** — verifier blocks if adversarial-reviewer agent exists but was not dispatched. Opt-out via `adversarial: skip` in spec-card.md.
- **SendMessage guard** — blocks SendMessage during active pipeline (SubagentStart/Stop hooks don't fire for continued agents).

### Enforcement
- Agent dispatch validation via compiled binary (timestamp, hex agent_id, start/stop pairs, duration)
- guard-bash-scope: blocks mkdir, touch, rm on .pipeline/ and all writes to plugin cache
- Criteria counter: counts R* only within Acceptance criteria section
- Git toplevel resolution: `resolve-project.sh` uses `git rev-parse --show-toplevel`
- Pipeline permissions: `apd-init` auto-configures settings.json allowlist
- Stale path detection: `apd-init` and `pipeline-doctor` detect legacy directories and old path references
- workflow.md: all paths updated to `bash .claude/bin/apd pipeline`

### Pipeline runs
- Run #6: First clean run — adversarial gate blocked verifier, forced dispatch
- Run #7: 7 bypass attempts, all blocked (direct edit, fake dispatch, SendMessage, max criteria)

---

## v4.0.0 — 2026-04-10

Scripts restructured — single entry point, clean architecture.

- **`scripts/apd`** — single entry point for all APD commands: `apd pipeline|doctor|verify|trace|init|gh|test`. One shortcut, one interface.
- **`scripts/core/`** — all 22 scripts moved here without `.sh` extensions. Executables have no extension, libraries (lib/) keep `.sh`.
- **Planned agents check** — implementation-plan.md `### Agents` section lists needed agents. pipeline-advance.sh builder warns if planned agents were not dispatched.
- **guard-bash-scope.sh in plugin hooks** — orchestrator's Bash writes to .pipeline/ now blocked (was only in agent templates before).
- **Auto GitHub sync** — gh-sync reuses existing issues instead of creating duplicates, circular call removed.
- **POSIX file lock** — replaced Linux-only flock with mkdir-based lock, auto-removes on exit, stale detection >5min.
- **Pipeline doctor shortcut** — session-start creates `.claude/scripts/apd` (replaces separate apd-pipeline/apd-doctor shortcuts).
- **track-agent.sh warnings** — red WARNING when builder dispatched without pipeline-advance.sh builder.

### Breaking changes
- All hook paths changed: `scripts/<name>.sh` → `scripts/core/<name>`
- Existing projects must run `/apd-setup` to update agent hook paths
- Old shortcuts (apd-pipeline, apd-doctor) auto-removed, replaced by single `apd`

### Enforcement hardening (v4.0.0)
- **Compiled Go validator** — `bin/compiled/validate-agent-*` creates HMAC-signed `.done` files. Orchestrator cannot forge pipeline steps — signatures verified at every step transition and commit gate.
- **Adversarial reviewer hard gate** — `pipeline-advance verifier` blocks if adversarial-reviewer agent exists but was not dispatched. Opt-out via `adversarial: skip` in spec-card.md.
- **Agent dispatch validation** — compiled binary checks timestamp format, hex agent_id, start/stop pairs, minimum duration.
- **SendMessage guard** — `guard-send-message` blocks SendMessage during active pipeline (SubagentStart/Stop hooks don't fire for SendMessage).
- **guard-bash-scope hardened** — blocks mkdir, touch, rm on .pipeline/ and all writes to plugin cache directory.
- **Criteria counter fix** — counts R* only within Acceptance criteria section (sed instead of grep).
- **Git toplevel resolution** — `resolve-project.sh` uses `git rev-parse --show-toplevel` as primary method for correct subdirectory/worktree support.
- **Pipeline permissions** — `apd-init` auto-configures settings.json allowlist for pipeline files and apd commands.
- **Stale path detection** — `apd-init` and `pipeline-doctor` detect and remove legacy `scripts.old/` directories and stale `pipeline-advance` references.
- **workflow.md** — all paths updated from `${CLAUDE_PLUGIN_ROOT}/bin/core/pipeline-advance` to `bash .claude/bin/apd pipeline`.

---

## v3.7.0 — 2026-04-10

Pipeline hardening — mechanical enforcement, anti-bypass, concurrent session protection.

- **Max 7 acceptance criteria** — `pipeline-advance.sh spec` hard-blocks specs with >7 R* criteria, forcing feature decomposition into smaller pipeline cycles.
- **Pre-flight checklist** — after spec step, displays next steps with exact Agent tool dispatch format and superpowers warning.
- **Spec freeze** — sha256 hash saved on spec step, verifier blocks if spec-card.md modified mid-pipeline. Must rollback to change scope.
- **Auto GitHub sync** — `pipeline-advance.sh` calls `gh-sync.sh` at every step (best-effort, non-blocking). Board moves automatically: Spec → In Progress → Review → Testing → Done.
- **Pipeline state guard** — `guard-pipeline-state.sh` blocks Write/Edit to .done, .agents, .spec-hash, .trace-summary. Only pipeline-advance.sh can create state files.
- **Bash write protection** — `guard-bash-scope.sh` always protects `.pipeline/` directory, even without ALLOWED_PATHS. Blocks echo/tee/sed/cp/mv to pipeline state via Bash.
- **File lock** — `flock` prevents concurrent pipeline operations. Second session gets BLOCKED.
- **Reviewer block message** — specific fix instructions with exact Agent tool syntax, "do not rollback" warning.
- **No-rollback rule** — workflow.md: if pipeline step fails, fix and retry instead of rolling back code.
- **Explicit agent dispatch format** — workflow.md documents `Agent({ subagent_type: "code-reviewer" })`, warns against superpowers agents.

---

## v3.6.0 — 2026-04-10

Implementation plan step and enforcement gaps — orchestrator must write plan before dispatching builder, spec-card.md is now mandatory.

- **Implementation plan step** — orchestrator writes `.pipeline/implementation-plan.md` (files to change + 1-2 sentences per file) before dispatching builder. Builder reads the plan instead of searching the codebase. `pipeline-advance.sh builder` hard-blocks without it.
- **Hard block: spec-card.md** — `pipeline-advance.sh spec` now requires spec-card.md to exist with R* acceptance criteria. Previously allowed advance without it, making spec traceability a no-op.
- **Soft warn: adversarial-summary** — `pipeline-advance.sh verifier` warns if adversarial-reviewer agent is configured but `.adversarial-summary` was not written. Does not block.
- **workflow.md** — step 4 clarified with plan file requirement, new section 3c (implementation plan format).
- **Builder template** — reads implementation-plan.md and spec-card.md in workflow step 1.
- **Cleanup** — `implementation-plan.md` added to spec, reset, and builder rollback cleanup.

---

## v3.5.2 — 2026-04-09

- **`apd-init.sh`** — gap analysis now creates `adversarial-reviewer.md` from template when missing. Previously `/apd-setup` reported 100 PASS but didn't detect the missing agent.

---

## v3.5.1 — 2026-04-09

Audit fixes and polish.

- **Critical fix: spec-card.md lifecycle** — was deleted during spec step (before builder/verifier could read it), now correctly deleted on pipeline reset
- **Dynamic version** — `apd-init.sh` reads version from `plugin.json` instead of hardcoding; no more version drift
- **Version sync** — marketplace.json, CLAUDE.md, README.md, apd-setup SKILL.md all aligned
- **README.md** — "Four roles" → "Five roles", added Adversarial Reviewer section and Mermaid diagram update
- **CLAUDE.md** — fixed stale `/apd-init` → `/apd-setup`, updated skills directory listing
- **Templates** — CLAUDE.md.reference and workflow.md section 8 model tables include Adversarial Reviewer
- **Metrics display fix** — "Last 5" and duration loop properly consume adversarial columns, preventing partial task misidentification
- **Adversarial parsing** — triple cat|cut replaced with single IFS read

---

## v3.5.0 — 2026-04-09

Adversarial reviewer — context-free code review that catches what contextual reviewers miss.

- **Adversarial reviewer template** — new agent (sonnet/max, `memory: none`, read-only). Reviews code changes with zero task context. Finds bugs, security issues, and edge cases that the regular reviewer misses because it "knows what the builder was trying to do."
- **Pipeline step 6b** — optional step between reviewer and verifier. Orchestrator dispatches adversarial reviewer, evaluates findings (accept/dismiss), fixes legitimate issues before verifier.
- **Hit rate metrics** — orchestrator writes `ADVERSARIAL:total:accepted:dismissed` to `.pipeline/.adversarial-summary`. Session-log shows per-task hit rate, pipeline metrics show cumulative hit rate across all tasks. Tracks whether the feature adds value or generates noise.
- **Five roles** — workflow.md updated from four to five roles (Orchestrator, Builder, Reviewer, Adversarial Reviewer, Verifier) with model/effort table.
- **Metrics fix** — `grep '|completed$'` pattern updated to handle trailing adversarial columns in pipeline-metrics.log.

---

## v3.4.0 — 2026-04-09

Spec traceability — mechanical verification that every acceptance criterion has test coverage.

- **`verify-trace.sh`** — new verification script. Parses `.pipeline/spec-card.md` for R1-RN acceptance criteria, scans test files for `@trace R*` markers, blocks commit if any criterion lacks test coverage. Stack-aware test file detection (nodejs, python, php, dotnet, go, java). Colored output via style.sh.
- **Spec persistence** — orchestrator writes spec card to `.pipeline/spec-card.md` before advancing pipeline. Ephemeral lifecycle: born on spec step, verified before commit, deleted on reset.
- **Pipeline integration** — `pipeline-advance.sh` validates spec-card.md has R* criteria on spec step, runs verify-trace.sh as verifier gate, caches trace summary for session-log, cleans up on rollback.
- **Session-log enhancement** — auto-generated session-log entries now include `**Spec coverage:**` field (e.g., "3/3 (all covered)").
- **Builder template** — updated workflow: read spec-card.md, add `@trace R*` markers in test files.
- **Reviewer template** — new check: verify `@trace R*` markers cover all acceptance criteria, flag missing as Critical.
- **workflow.md** — R* format for acceptance criteria, spec persistence rule, new section 3b (spec traceability).

---

## v3.3.2 — 2026-04-08

Framework polish and naming consistency.

- **`/apd-audit` skill** — qualitative framework audit (version consistency, stale refs, hook correctness, script quality, docs accuracy)
- **Skill prefix convention** — all skills renamed to `apd-*` prefix (`github-projects` → `apd-github`, `miro-dashboard` → `apd-miro`) to avoid name conflicts with project skills
- **`apd-init.sh --version`** — reads version dynamically from plugin.json
- **verify-apd.sh** — skip guard-scope check for read-only agents (0 WARN for properly configured projects)
- **MCP recommendations** — `/apd-setup` recommends MCP servers based on stack (context7, postgres, github, docker, miro)
- **Correct MCP packages** — `@modelcontextprotocol/server-postgres` and `server-github` (not `@anthropic-ai`)

---

## v3.2.7 — 2026-04-08

Visual identity, skill quality, pipeline fixes. See [GitHub Release](https://github.com/zstevovich/claude-apd/releases/tag/v3.2.7).

---

## v3.2.6 — 2026-04-08

Skill quality overhaul and `/apd-init` → `/apd-setup` rename.

- **Skill refactor** — all 7 skills rewritten with CSO descriptions ("Use when..." trigger-only), Iron Laws, rationalization tables, Red Flags, DOT process diagrams, integration sections
- **`/apd-init` → `/apd-setup`** — renamed to reflect both init and maintenance role
- **`/apd-upgrade` removed** — replaced by `apd-init.sh --quick` auto-update on session start
- **Mandatory skill enforcement** — workflow.md step 9 added, brainstorm/tdd/debug/finish are mandatory at specified pipeline points
- **`allowed-tools`** — apd-tdd and apd-debug get tool access without permission prompts
- **`disable-model-invocation`** — apd-setup is user-only (not auto-triggered)

---

## v3.2.5 — 2026-04-08

Mandatory skill enforcement in workflow and version bump.

---

## v3.2.4 — 2026-04-08

Per-step pipeline colors, agent visual identity, hook and template fixes.

- Per-step colors: spec=violet, builder=blue, reviewer=orange, verifier=green, commit=violet
- Agent `color` field in templates (purple/blue/orange/green)
- ☭ agent dispatch icon in track-agent.sh
- `if` field moved to hook object level in agent/reviewer templates (was at matcher-group)
- ANSI color tuning: lighter violet (177), sharper orange (208)
- TERM-based color detection for Claude Code Bash context
- Auto-allow memory file writes in generated settings.json

---

## v3.2.3 — 2026-04-08

Post-commit hook fix and color detection.

- Fixed `if` patterns in hooks.json — env var prefixes not matched by Claude Code pattern matching. Simplified to `Bash(git *)` and `Bash(git commit*)`
- Added TERM color detection (covers Claude Code Bash tool where no TTY exists)

---

## v3.2.2 — 2026-04-08

Fix verify-apd.sh spec assertion to match new branded header format.

---

## v3.2.1 — 2026-04-08

Unified CLI visual identity. Shared style library replaces inline color definitions and box drawing across all scripts.

### New

- **`scripts/lib/style.sh`** — shared style library with TTY-aware colors, branded markers (■ □ ◆ ✓ ✗ !), and output helpers (apd_header, apd_blocked, pass, fail, warn, ok, fix, skip, err, section, show_pipeline, format_duration)
- **Branded headers** — all script output uses `APD ■ Title` prefix instead of box drawing
- **Minimal sections** — `── Name ──` dim separators replace double-line boxes (╔══╗)
- **Consistent markers** — ✓/✗/! replace [PASS]/[FAIL]/[WARN] in test-hooks.sh

### Changed

- `pipeline-advance.sh` — all box headers/footers removed, uses style.sh (-82 lines)
- `pipeline-gate.sh` — box blocked output → `APD □ BLOCKED:` format
- `session-start.sh` — 5 boxes (version warnings, self-heal, header) → branded headers
- `apd-init.sh` — inline colors/helpers → source style.sh
- `verify-apd.sh` — box header/summary → sections with dim separators
- `verify-contracts.sh` — RED/GREEN/YELLOW → style.sh aliases, boxes → sections
- `test-hooks.sh` — [PASS]/[FAIL]/[WARN] → ✓/✗/!, === → branded header

---

## v3.2.0 — 2026-04-08

Comprehensive audit and fix release. 21 issues fixed across scripts, skills, hooks, templates and documentation.

### Critical fixes

- **hooks.json `if` field placement** — moved from matcher group level to individual hook objects. Conditional hooks (guard-git, guard-lockfile, pipeline-post-commit) now filter correctly instead of firing on every tool call
- **Non-existent `apd-pipeline` command** — `rules/workflow.md` and `templates/CLAUDE.md.reference` referenced `bash .claude/scripts/apd-pipeline` which never existed. Fixed to `bash ${CLAUDE_PLUGIN_ROOT}/scripts/pipeline-advance.sh`
- **verify-apd.sh test assertions** — 4 E2E pipeline tests checked for strings that `pipeline-advance.sh` never emits ("Pipeline started", "Builder completed", etc). Fixed to match actual output ("APD Pipeline", "Builder Complete", etc)
- **Portable sed** — replaced macOS-only `sed -i ''` with `sed -i.bak` + cleanup (5 occurrences in `apd-init.sh`). Replaced `\n` in sed replacement strings with `awk` for cross-platform JSON manipulation
- **Version consistency** — hardcoded versions `3.0.0` and `3.1.2` updated to `3.2.0` across `apd-init.sh`, `apd-init/SKILL.md`, `apd-upgrade/SKILL.md`, `CLAUDE.md`, `README.md`, `MEMORY.md`
- **principles template** — ".claude/ directory must not go to git" was wrong. Fixed to accurate gitignore policy (only `.pipeline/` and `settings.local.json` are excluded)
- **apd-upgrade skill** — `rm -f .claude/rules/workflow.md` replaced with `cp` from plugin, since rules are not auto-loaded from plugins

### Important fixes

- **verify-apd.sh agent cleanup** — dummy agent files created during E2E test now use proper `printf` (not `echo` with `\n`) and are cleaned up via `restore_pipeline_state`
- **pipeline-advance.sh init guard** — changed from counting all repo commits to counting only `.claude/`-related commits. Existing repos with 3+ commits can now init APD without `APD_FORCE_INIT=1`
- **pipeline-advance.sh usage header** — removed non-existent `skip` command, added `init "Description"`
- **apd-brainstorm skill** — bare `pipeline-advance.sh` call fixed to full `bash ${CLAUDE_PLUGIN_ROOT}/scripts/` path
- **apd-finish skill** — relative `.claude/scripts/verify-all.sh` path fixed to use `git rev-parse --show-toplevel`
- **GETTING-STARTED.md** — duplicate "Step 3" heading fixed (now Steps 3, 4, 5)

---

## v3.1.0–v3.1.9 — 2026-04-08

Mechanical enforcement release. Agents must actually run before pipeline advances, orchestrator cannot write code, superpowers plugin blocked.

### Mechanical enforcement (v3.1.0)

- **Agent dispatch verification** — `pipeline-advance.sh builder/reviewer` checks `.agents` log for actual agent dispatch. No more self-reporting
- **guard-orchestrator.sh** — blocks orchestrator from writing code files directly. Forces agent dispatch
- **Standardized reviewer agent** — `reviewer-template.md` with opus/max enforcement
- **Model and effort discipline** — workflow.md enforces sonnet/high for builders, opus/max for reviewers
- **userConfig support** — `plugin.json` userConfig fields for `project_name`, `stack`, `author_name`

### Superpowers blocking (v3.1.1–v3.1.2)

- **APD dormant mode** — hooks exit early in non-initialized projects (no `.apd-config`)
- **Superpowers disabled** — `/apd-setup` writes `"superpowers@claude-plugins-official": false` to project `settings.json`
- **apd-init.sh** — mechanical init/update script with gap analysis for existing projects

### Pipeline automation (v3.1.3–v3.1.6)

- **Shell injection for /apd-setup** — skill auto-executes bash script via `!command` pattern
- **Stronger wording** — MANDATORY run script first, no agent self-analysis
- **session-start.sh runs apd-init.sh --quick** — automatic gap check on every session start
- **Pipeline shortcut** — `session-start.sh` creates `.claude/scripts/apd-pipeline` symlink

### Tracking and cleanup (v3.1.7–v3.1.9)

- **Agent history log** — `track-agent.sh` records agent dispatches to `.agents` and archives to `agent-history.log`
- **Session log agents field** — session-log entries include dispatched agent names
- **workflow.md refresh** — `apd-init.sh` update mode detects and replaces stale `CLAUDE_PLUGIN_ROOT` references in project `workflow.md`

### Visual identity (v3.1.0)

- Stellar violet squares for pipeline indicators (■ □ ◆)
- Enterprise-grade terminal output with consistent color scheme
- 4 APD skills replacing superpowers equivalents: `apd-brainstorm`, `apd-tdd`, `apd-debug`, `apd-finish`

---

## v3.0.0 — 2026-04-08

**Major release: APD evolves from a copy-paste template into a full Claude Code plugin ecosystem.**

APD v1.0 started as a folder you copied into your project. v2.0 grew into a framework with 20 patterns across 4 layers. v3.0 completes the transformation: APD is now a proper Claude Code plugin — install it once, use it everywhere.

### The journey: template → framework → ecosystem

| Version | Era | How it worked |
|---------|-----|---------------|
| v1.0 | Template | Copy `.claude/` into project, replace placeholders manually |
| v2.0–2.8 | Framework | 17 scripts, 4 skills, 20 patterns, but still copy-paste |
| **v3.0** | **Ecosystem** | **Install once via marketplace, `/apd-setup` generates everything** |

### Breaking changes

- APD no longer works by copying `.claude/` into projects
- Install via marketplace: `/plugin marketplace add zstevovich/claude-apd` + `/plugin install claude-apd@zstevovich-plugins`
- Start new session, then run `/apd-setup`
- Scripts live in the plugin (`${CLAUDE_PLUGIN_ROOT}/scripts/`), not in the project
- Only `verify-all.sh` remains in the project (stack-specific build commands)
- Agent hooks use `${CLAUDE_PLUGIN_ROOT}` instead of hardcoded paths

### New architecture

```
Plugin (installed once):           Project (generated per-project):
  scripts/ (17 scripts)              .claude/agents/*.md
  hooks/hooks.json                   .claude/rules/workflow.md
  rules/workflow.md                  .claude/rules/principles.md
  skills/ (4 skills)                 .claude/scripts/verify-all.sh
  templates/agent-template.md        .claude/memory/
  templates/verify-all/              .claude/.apd-config
  templates/principles/              .claude/.apd-version
  templates/memory/                  .claude/settings.json
  .claude-plugin/plugin.json         CLAUDE.md
  .claude-plugin/marketplace.json
```

### New features

- **Plugin distribution** — marketplace.json for self-hosted distribution via `/plugin install`
- **`resolve-project.sh`** — shared library sourced by all scripts. Resolves `PROJECT_DIR` (user's project) and `APD_PLUGIN_ROOT` (plugin install) automatically. Enables scripts to work from any directory
- **`/apd-upgrade` skill** — migrates v2.x copy-paste installations to v3.x plugin architecture (backup, extract config, remove old scripts, update agent hooks)
- **`pipeline-advance.sh init`** — dedicated command for initial project setup. Distinct from `skip` (hotfix): no HOTFIX label, no skip log entry, auto-fills "None" in session log
- **Visual pipeline progress** — ASCII progress bar shows pipeline state at every step:
  ```
  [spec]---[builder]---[reviewer]--- verifier  --> commit
  ```
- **Improved auto-summary** — session-log entries now capture committed files (via `git diff HEAD~1`) instead of working tree. Guard block count filtered by task timestamp (excludes E2E test blocks)
- **Complete settings.json** — `/apd-setup` generates attribution (empty, no AI signatures) and Notification hook
- **`.apd-config`** — project configuration file (`PROJECT_NAME`, `APD_VERSION`, `STACK`) read by session-start.sh for dynamic project name
- **`.apd-version`** — tracks installed APD version for upgrade detection
- **Per-stack verify-all templates** — `templates/verify-all/` with ready-made snippets for .NET, Node.js, Java, Python, Go, PHP
- **Per-language principles templates** — `templates/principles/` for English and Serbian
- **Plugin hooks** — `hooks/hooks.json` with `${CLAUDE_PLUGIN_ROOT}` paths, conditional `if` fields, PostCompact, PermissionDenied

### Full English internationalization

All 400+ Serbian strings translated to English across 46 files:
- 17 bash scripts (comments, echo messages, error output)
- 4 skills (descriptions, procedures, examples)
- Rules, templates, agents, examples, documentation
- README.sr.md removed — single English README

### Deep audit — 52 issues fixed

Pre-release audit identified and fixed 52 issues:
- 11 critical (broken YAML quotes, missing files, wrong paths)
- 13 high (unquoted patterns, non-atomic writes, missing script lists)
- 14 medium (POSIX compatibility, trap cleanup, template gaps)
- 14 low (documentation, comments, minor inconsistencies)

Critical fixes include:
- Agent TEMPLATE.md had missing opening quotes in all `command:` values — hooks would not work
- `[popuni]` grep pattern not updated to `[fill in]` — session-log gate was non-functional
- 6 verify-all templates had untranslated Serbian error messages
- Script paths in skills/rules referenced `.claude/scripts/` instead of `${CLAUDE_PLUGIN_ROOT}/scripts/`

### Plugin system alignment

Verified against real Claude Code v2.1.94 plugin system:
- `hooks/hooks.json` auto-discovered (NOT declared in plugin.json — causes duplicate error)
- `skills/` auto-discovered (NOT declared in plugin.json)
- Agent template moved from `agents/` to `templates/` (avoid auto-discovery as invocable agent)
- Rules NOT auto-loaded from plugins — `/apd-setup` copies `workflow.md` to project
- Marketplace file enables self-hosted distribution

### Real-world validation

Tested end-to-end on a PHP + PostgreSQL + Vanilla JS project:
- `/apd-setup` generated 80 PASS, 0 FAIL setup
- Guard system blocked 16 violations (mass-staging, force-push, pipeline-incomplete, verify-failed)
- Pipeline gate correctly blocked commits without completed steps
- verify-all.sh ran PHPUnit and blocked on test failures
- Session log populated with auto-summaries

### Migration from v2.x

Run `/apd-upgrade` after installing the plugin. It will:
1. Backup your `.claude/` directory
2. Extract configuration from existing files
3. Remove scripts (now in plugin)
4. Update agent hook paths to `${CLAUDE_PLUGIN_ROOT}`
5. Create `.apd-config` and `.apd-version`
6. Verify with `verify-apd.sh`

### Installation

```bash
# In Claude Code:
/plugin marketplace add zstevovich/claude-apd
/plugin install claude-apd@zstevovich-plugins

# Start new session, then:
/apd-setup
```

---

## v2.8 — 2026-04-07

Adopts Claude Code v2.1.85–v2.1.89 platform features. Reduces hook overhead, adds context resilience and audit coverage.

### New features

- **Conditional `if` hooks** (v2.1.85+) — guard-git fires only on `Bash(git *)`, guard-lockfile only on lock file writes, pipeline-post-commit only on `APD_ORCHESTRATOR_COMMIT=1 git commit*`. Eliminates unnecessary process spawning for every `ls`, `cat`, or non-git Bash command
- **PostCompact hook** (v2.1.76+) — re-runs `session-start.sh` after context compaction to reinject project status, pipeline state, and last session. Prevents context loss in long sessions
- **PermissionDenied hook** (v2.1.89+) — `guard-permission-denied.sh` logs denied actions with tool name and agent ID (read from stdin JSON via jq) to `guard-audit.log`. Catches what guard scripts do not cover
- **`effort` frontmatter** (v2.1.80+) — `/apd-setup` runs at `effort: max`, `/miro-dashboard` and `/github-projects` at `effort: high`
- **Version check** — `session-start.sh` warns on startup if Claude Code is below v2.1.89 (recommended) or v2.1.32 (minimum functional). `verify-apd.sh` includes version as a PASS/WARN/FAIL check (54 checks total)

### Review fixes

- PermissionDenied hook changed from inline `echo` with shell env vars (always logged `unknown`/`orchestrator`) to proper script that reads `tool_name` and `agent_id` from stdin JSON
- `if` pattern on guard-git expanded to `Bash(git *) | Bash(APD_ORCHESTRATOR_COMMIT=1 git *)` to catch prefixed commands in both orchestrator and agent contexts
- `verify-apd.sh` now checks PostCompact and PermissionDenied hook registration

### Minimum Claude Code versions

| Level | Version | What works |
|-------|---------|-----------|
| Minimum functional | v2.1.32 | Pipeline, guards, agents |
| Recommended | v2.1.89+ | All features including conditional hooks, PostCompact, PermissionDenied, effort |

---

## v2.7 — 2026-04-06

Performance optimisation based on Trivue production analysis.

### New features

- **Verifier cache** — `pipeline-advance.sh verifier` writes a timestamp to `verified.timestamp`. When `verify-all.sh` runs again during the commit hook (<120s later), it detects the fresh cache and skips the rebuild. Eliminates the double build+test that was causing ~12 min overhead on .NET + Next.js projects
- Cache is invalidated on: pipeline reset, new spec, verifier rollback

### Impact

Trivue reported Reviewer→Verifier taking 12m 39s due to double verification (Verifier agent + guard-git commit hook both running `verify-all.sh`). With cache, the commit hook completes in <1s when Verifier has already passed.

---

## v2.6 — 2026-04-06

- **Getting Started guide** — step-by-step walkthrough from zero to first pipeline commit in 5 minutes. macOS terminal-style examples, verify output as readable table, spec card as blockquote, quick reference table
- **Interactive demo** — animated terminal demo showing guardrails blocking and pipeline flow (GitHub Pages)
- **Demo GIF** — embedded in README for instant visual preview
- **Architecture diagrams** — "20 Patterns in 4 Layers" grid + Pipeline Flow with GitHub Projects feedback loops
- **Gitignore cleanup** — `guard-audit.log` and `pipeline-metrics.log` added as runtime files
- **Review fixes** — session-log gate regex, stat fallback, PostToolUse verification, skip log silent drop

---

## v2.5.2 — 2026-04-06

- **New architecture diagrams** — "20 Patterns in 4 Layers" grid (Memory, Pipeline, Guards, Integrations) + Pipeline Flow with GitHub Projects feedback loops. Both EN and SR README
- **Gitignore cleanup** — added `guard-audit.log` and `pipeline-metrics.log` as runtime files

---

## v2.5.1 — 2026-04-06

Patch release: 2 HIGH and 4 MEDIUM fixes from code review.

### Bug fixes

- **HIGH: Session-log gate bypassed** — v2.4 gate checked for `[fill in]` but v2.5 auto-generated entries wrote `[fill in or "None"]` which didn't match. Gate was non-functional against auto-summaries. Fixed: pattern now matches `[fill in` (any variant)
- **HIGH: Spurious pipeline reset** — empty `stat` output in self-healing evaluated as `now - 0`, producing a massive age that triggered stale pipeline reset. Fixed: validates output before arithmetic
- **MEDIUM: PostToolUse hook not verified** — `verify-apd.sh` (51 checks now) and `test-hooks.sh` now check that `pipeline-post-commit.sh` is registered
- **MEDIUM: E2E test blocked by gate** — `verify-apd.sh` pipeline test now backs up and cleans session-log before `spec` step
- **MEDIUM: Skip log silent drop** — `pipeline-advance.sh skip` now always appends even if skip-log file doesn't exist

---

## v2.5 — 2026-04-06

Dream Consolidation: auto-generated session-log summaries from pipeline context.

### New features

- **Auto-summary on pipeline reset** — `pipeline-advance.sh reset` now generates populated session-log entries from pipeline context instead of `[fill in]` skeletons. Collects: changed files from `git diff`, guard blocks from `guard-audit.log`, bottleneck detection from step timestamps. Only **New rule** remains as `[fill in]` (requires human judgement)
- **Meta-summary on session-log rotation** — `rotate-session-log.sh` now generates a one-line consolidation when archiving entries: total tasks, date range, problem count, guard block count, new rules count
- **Fixed rotation regex** — `rotate-session-log.sh` now correctly matches `## [date]` format (was missing the brackets)

### Context

Production analysis (MojOff, 19 tasks) showed 12 of 14 auto-generated entries had unfilled `[fill in]` placeholders. v2.4 added a gate that blocks new tasks until entries are filled. v2.5 eliminates most placeholders by auto-generating content from data already available in the pipeline.

### Closes

- Closes #2 — auto-generate session-log summary from pipeline context

---

## v2.4 — 2026-04-06

Session-log enforcement based on real-world production findings.

### New features

- **Session-log gate** — `pipeline-advance.sh spec` now blocks new tasks if the previous session-log entry contains unfilled `[fill in]` placeholders. Shows which entry needs completion and lists the required fields. Forces the orchestrator to document what was done before starting new work

### Context

Production analysis of MojOff (19 pipeline tasks, 77 PASS verify-apd) revealed that 12 of 14 auto-generated session-log entries had unfilled `[fill in]` placeholders. The auto-append on pipeline reset creates skeleton entries, but without enforcement the orchestrator skips filling them in. This was the only soft rule in APD without mechanical enforcement — now it is enforced at the pipeline level.

### Edge cases verified

- Template session-log with HTML-commented examples: passes (no `[fill in]` in examples)
- Empty session-log: passes
- Missing session-log file: passes
- Properly filled entry: passes
- Entry with `[fill in]`: blocks with clear error message

---

## v2.3 — 2026-04-04

Security and reliability fixes based on independent framework audit.

### Bug fixes

- **CRITICAL: Pipeline reset timing** — moved pipeline reset from PreToolUse (before commit) to PostToolUse (after successful commit). Previously, if `git commit` failed after guard-git approved it (merge conflict, disk full, native pre-commit hook), the pipeline was already reset and the next commit would bypass pipeline checks. Now `pipeline-post-commit.sh` runs only after successful commit execution
- **guard-secrets coverage** — added guard-secrets.sh to `Read` and `Write|Edit` matchers in agent TEMPLATE.md. Previously, agents could `Read .env.production` or `Write` to sensitive files without being blocked (guard-secrets was only on the `Bash` matcher)

### New features

- **gh-sync.sh** — wrapper script that synchronises pipeline steps with GitHub Projects. Creates issues with spec cards, adds comments on each step, closes with commit reference or skip label. Remembers issue number across pipeline steps
- **pipeline-post-commit.sh** — PostToolUse hook that resets pipeline only after confirmed successful commit

### Updated files

- `.claude/scripts/guard-git.sh` — removed background pipeline reset (the timing bug)
- `.claude/scripts/pipeline-post-commit.sh` — new PostToolUse hook
- `.claude/scripts/gh-sync.sh` — new GitHub sync wrapper
- `.claude/settings.json` — added PostToolUse hook registration
- `.claude/agents/TEMPLATE.md` — guard-secrets on Read + Write|Edit matchers
- `.claude/skills/github-projects/SKILL.md` — gh-sync.sh documentation
- `examples/nodejs-react/` — both agents updated with new hook coverage

---

## v2.2 — 2026-04-04

Adds GitHub Projects integration for pipeline task tracking.

### New features

- **`/github-projects` skill** — maps APD pipeline phases to GitHub Projects v2 board columns (Spec → In Progress → Review → Testing → Done). Creates issues with spec cards, moves cards through columns, closes on commit
- **GitHub Projects section in CLAUDE.md** — configurable `{{GITHUB_PROJECT_URL}}` placeholder with pipeline tracking rules
- **`/apd-setup` updated** — asks for GitHub Projects URL during setup
- **README.md** — full GitHub Projects integration docs with column mapping, labels, metrics, and Miro vs GitHub comparison table

---

## v2.1 — 2026-04-04

Adopts Claude Code v2.1.72+ features for improved agent control and observability.

### New features

- **effort frontmatter** — `high` for Builders, `max` for Reviewer/Verifier. Enforces reasoning effort at the agent level instead of relying on documentation alone
- **agent_id audit logging** — `guard-git.sh` now logs every blocked action with agent ID, type, reason, and command to `guard-audit.log`. Enables per-agent activity analysis
- **Miro channels** — `claude --channels miro` enables real-time push notifications when the board changes. Supports board change alerts, CI/CD integration, and async human gate approval

### Updated files

- `.claude/agents/TEMPLATE.md` — added `effort: {{effort}}` frontmatter field
- `.claude/scripts/guard-git.sh` — agent metadata extraction + `log_block()` on all 10 exit points
- `.claude/skills/apd-setup/SKILL.md` — effort and channels guidance
- `CLAUDE.md` — Miro channels and dashboard references
- `README.md` — channels documentation in Miro integration section
- `examples/nodejs-react/` — both agents updated with `effort: high`

---

## v2.0 — 2026-04-04

Major release: from template to full-stack agentic development framework.

### New features

**Guardrails**
- Runtime write detection in `guard-bash-scope.sh` — blocks `node -e`, `python -c`, `ruby -e`, `php -r`, `perl -e` filesystem writes outside scope
- `verify-contracts.sh` — cross-layer type verification (TypeScript + C# parser) with nullable awareness, MATCH/MISMATCH/MISSING detection
- `verify-apd.sh` — 50 automated checks across 10 categories with summary table
- Self-healing session start — auto-fixes broken permissions, stale pipelines, shows merge conflict locations

**Pipeline**
- `pipeline-advance.sh metrics` — dashboard with avg/min/max duration, per-step averages, skip rate, last 5 tasks
- `pipeline-advance.sh rollback` — revert one step without full reset
- `pipeline-metrics.log` — append-only structured log for analytics
- Auto-append to session-log on pipeline reset

**Integrations**
- Figma integration — configurable design source with MCP and skill references
- Miro integration — board as source of truth for specs, architecture, planning
- `/miro-dashboard` skill — pushes pipeline status and metrics to Miro board
- Auto-detect agent scope in `/apd-setup` — reads project structure and proposes agents

**Documentation**
- English README (international English) + Serbian README.sr.md with cross-links
- Mermaid architecture diagrams (pipeline flow + guardrail infrastructure)
- CQRS architecture section with agents per stack, spec card templates, contract table
- Agent examples for 7 stacks: .NET, Node.js, Java/Spring Boot, Python/Django, Python/FastAPI, Go, PHP/Symfony
- Populated example project (`examples/nodejs-react/`)

**Quality**
- Canary upgraded to self-healing (auto chmod +x, auto pipeline reset, merge conflict detection)
- `test-hooks.sh` for quick static verification
- Pipeline skip log with `stats` command and >30% threshold warning

### Breaking changes

None. Fully backwards-compatible with v1.x configurations.

---

## v1.4 — 2026-04-04

- Hardened `guard-bash-scope.sh` — exit 2 (block) instead of exit 0 (warn)
- Added `test-hooks.sh` — 21 checks for hook configuration
- Added `pipeline-advance.sh rollback` command
- Added session-log example entries for onboarding
- Auto-append session-log on pipeline reset
- Removed obsolete files (setup.sh, conventions.md, superpowers specs/plans)

## v1.3 — 2026-03-25

- Interactive `/apd-setup` skill for project configuration
- ADR framework with templates
- Guard-lockfile for lock file protection
- Pipeline flag system (spec → builder → reviewer → verifier)
- Pipeline gate (blocks commit without all steps)
- Session log rotation
- MCP configuration example

## v1.2

- Guard-bash-scope and guard-secrets hooks
- Agent template with full hook coverage
- Pipeline advance with timestamps

## v1.0

- Initial APD template
- guard-git.sh, guard-scope.sh
- CLAUDE.md template with placeholders
- Workflow and principles rules
- Memory system (MEMORY.md, status.md, session-log.md)
