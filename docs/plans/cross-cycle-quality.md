# Cross-cycle quality: what APD measures about itself

Status: theses agreed with the user on 2026-12-07; seed lifecycle under discussion; nothing implemented.

## Why

Every APD gate judges one run. Nothing looks across runs, yet the question that decides whether the method pays off is a cross-run one: does the code degrade as cycles accumulate, and what does each layer buy against what it costs. These theses add that dimension to the framework (measurement) and to the methodology (what APD claims about itself).

## Metrics are of three kinds

| Kind | Metrics | Measured by |
|---|---|---|
| Outcome | escaped defects, regressions after delivery, rework cost | later, outside the run that produced the code |
| Leading signal | mutation score, requirement coverage, process compliance, security findings in the run | the pipeline itself |
| Cost | tokens, human time, wall-clock, total cost | transcripts, events log |

- Functional correctness is the goal and cannot be measured at commit time: there it is a claim by the system that wrote the code. Its measure is escaped defects over time.
- Leading signals can all read 100% while the code is wrong: the K1b differential proves "same as before", not "correct"; the efiskalizacija parallel verifier missed a mutation of its partition check; Festico's requirement coverage was complete over criteria that left out the backoffice. A leading signal earns its place only by tracking an outcome.
- Process compliance is ~100% by construction under hard gates; the informative number is attempted non-compliance (blocks in `guard-audit.log`).
- Security findings: the count depends on how verbose the reviewer is; where a finding was found (in the run, after the commit, by a user) says more.
- Rework cost belongs near the top, not the bottom: total cost = pipeline cost + rework after delivery. Without rework the total measures only what APD costs, and APD always looks expensive.
- Wall-clock is missing from the original list and was the user's main complaint about efiskalizacija (4–6 h cycles); tokens were not.
- Human intervention splits in two: designed (Human gate, approvals on irreversible paths) and rescue (the user correcting the orchestrator). Only rescue should go down.

## Cumulative degradation hypothesis

The claim is the shape, not the order of the lines: without independent review, defects compound (wrong code becomes the base of the next change, the same agent's tests pin wrong behaviour, existing patterns are copied including wrong ones), so defects per cycle grow with the cycle number. Single-task benchmarks cannot see this by construction.

Conditions for a measurement that can refute it:

1. The y-axis is the stock of open defects (introduced minus removed) and counts defects introduced, not found. Found defects depend on detection effort: an arm with no review finds fewer and would look cleaner.
2. The instrument sits outside every arm: a hidden acceptance suite no arm sees, plus SZZ over the history afterwards.
3. Each arm differs from the previous one in one thing. Multi-agent = the same agents and prompts as APD without the gates; the difference then measures enforcement alone.
4. Tasks build on one another (shared modules), or there is nothing to compound. The model is fixed: in real history a model upgrade flattens every line and an observational study credits it to APD.
5. A second panel puts defects per delivered feature against total cost; "100 cycles" is not the same delivered work if one arm spends cycles on rework.

Prediction from the data so far: the APD line is not flat (two escapes in efiskalizacija already originate in APD runs; SEF-E2a's verify caught 93 failures five review agents missed). The claim worth defending is linear with a low slope versus accelerating.

Feasible first form: two arms (multi-agent without gates, APD), 30–40 small chained tasks, 2–3 repetitions each. Observational, in parallel: SZZ (Śliwerski, Zimmermann, Zeller 2005) over efiskalizacija's history — blame the lines each fix commit changed back to the commit that introduced them. Caveats: refactors and re-indentation blame the wrong commit (hence `escape` uses `blame -w -M`); recent cycles had less time for their defects to surface, so compare a fixed window after each commit (e.g. 30 days).

## What APD should claim about itself

APD asks every run for a criterion that can fail. The methodology gets one too: under APD the rate of introduced defects does not grow with the cycle number, and the stock of open defects stays bounded. Data that says otherwise is a finding about APD.

The enforcement floor is not lowered by averages (the model raises the average, APD guarantees the floor): a layer that rarely catches a defect on an irreversible path looks poor on average. Outcomes are weighted by severity / cost of the escape, not counted; the measurement calibrates (profiles, which layer on which path), it does not remove layers.

## Order

1. Seed lifecycle — the stock already grows and nobody counts it (below).
2. Escape recorded when a spec declares it fixes an earlier defect (`Fixes:`), instead of depending on someone running `apd pipeline escape`.
3. A per-project reader: introduced per cycle (with the censoring window), stock, detection lag, which layer found it.
4. SZZ backfill over history, once.

All of it measurement only: no new gate.

## Baseline (efiskalizacija, 2026-12-07)

- `deferred-tasks.md`: 588 entries (428 written by `spinoff-finding`, 160 by hand), 4991 lines; 502 `**Status:**` lines, 14 marked closed by hand in prose, the last on 2026-11-13. The file is ignored by git there, so the stock has no history.
- Inflow: 26 seeds over 16 runs on 2026-11-26…29 (~1.6 per run); 286 over 37 runs on 2026-11-30…12-07 (~7.7 per run; K1b-1 alone 18). Two causes not separated: v8.0.5 (severity decides what is fixed in the run, a Minor is spun off) and the multi-premises refactor cycles.
- Finding ids are local to a run (`1` appears 37 times); SEF-E3 consumed 15+ seeds and neither its commit nor the file says which.
- `escapes.log`: 5 records (2 with an APD origin run; found by verify, supervisor, builder, user, other). History: 807 commits, 291 start with "fix".

## Seed lifecycle before v8.2.0

`pipeline-advance spinoff-finding <id> "<reason>"` appends a prose block to `<memory>/deferred-tasks.md`: date, source task name, `**Status:** deferred (accepted, not fixed in this run)`, optional `**Source:** code review`, the `ADVERSARIAL:` / `SUPERVISION:` lines, the caller's finding id, the reason, a fixed next step. Plus a per-run `.deferred-findings` marker and an INFO line. No stable id, no run identity (the run is the `spec.done` epoch elsewhere in telemetry), no severity, no review the finding came from beyond the code-review flag, and no transition out of `deferred`: nothing can close a seed.

## Seed lifecycle: v8.2.0

`<memory>/seeds.log` is the machine record beside the prose: append-only, one event per line, `<time>|v1|<event>|<seed>|apd=<version> <key=value …>|<task>|<text>`. Measurement only — no gate reads it; the one new refusal is `spinoff-finding` without the severity the review gave (argument validation).

- **Ids.** `S-NNNN`, per project, one past the highest on record, assigned under the pipeline lock. The finding id of the run stays in the line (`fid=`), the seed id is what outlives the run.
- **Events.** `start` (the ledger began; `legacy=N`), `legacy` (an entry deferred-tasks.md held before), `open` (spinoff-finding), `close` (a committed run named it), `drop` (`apd pipeline seed-drop <id> "<reason>"`: duplicate, overtaken, decided against). A seed's first close or drop is final; later events for it are not read.
- **Close.** A spec card names the seeds it fixes on a `**Closes:**` line. At the reset after the commit they are closed when the card still hashes to its signature and HEAD is exactly one commit past the HEAD the verifier step recorded (its first parent; on an unborn record, a root commit). An edited card, no commit, a pull or several commits close nothing (INFO `seed-close-unsigned|no-commit|unlinked`). A close is a claim of the signed spec, not proof of the fix — the proof is the run's own review and verify.
- **Which commit.** The post-commit hook hands the commit it judged signed to the reset (`APD_RESET_COMMIT`); a close is `via=hook` when that commit is HEAD, `via=reset` otherwise (a Codex reset through MCP, a manual reset). Both carry `commit=` and `run=`.
- **Version and cycle.** Every line carries `apd=<version>`; `open`, `close` and `drop` carry `run=` (the `spec.done` epoch — the run id of `pipeline-events.log` and the metrics), so an event joins the run's telemetry and the APD version that produced it.
- **Severity.** Recorded as given, with its scale, never mapped: `cim` = critical/important/minor (Claude Code reviewers, every adversarial pass, the supervisor), `chml` = critical/high/medium/low (the Codex code reviewer). `critical` belongs to both: `cim` under Claude Code and for adversarial/supervision findings under Codex, `chml` for a Codex code-review finding, `unknown` when a Codex caller did not name the review. `show seeds` counts the scales apart and never adds them.
- **Legacy apart.** At the first spec advance, spinoff, seed-drop or reset the ledger begins: a `start` line with the count, then every `## ` entry of deferred-tasks.md as a `legacy` seed (`sev=none` — not guessed from the prose; the last `**Status:**` text kept as written). `show seeds` reports prospective and legacy in separate lines; entries written by hand after the ledger began are counted as "not in the ledger".
- **Interruptions.** The import is built in a file created exclusively and renamed into place only when whole (a killed import leaves that file, the next attempt writes it again — never half a ledger); a ledger another writer began meanwhile is kept. The ledger is written before the prose (a kill between them leaves the seed, never two seeds with one id). A last line a killed write left without its end is ended before the next event; lines without all their fields, of another format version or with a malformed id are skipped by every reader. The ledger is never written through a link. A ledger that cannot be written never stops a step: the spinoff records its prose and warns, the reset warns and finishes; only `seed-drop` (which exists to write it) refuses.

Stated limits: a commit landed for another reason exactly one commit past the verified HEAD counts as the delivery; a run superseded by a new spec without a reset records no closes; no `verified-tree.done` (no verifier step) → no close; `seeds.log` is exposed to git as deferred-tasks.md is (not excluded); a ledger begun by `apd verify`'s synthetic run is an ordinary ledger.
