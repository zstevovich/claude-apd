#!/bin/bash
# APD pipeline telemetry (v7.4) — an append-only event log, observability only.
#
# `pipeline-metrics.log` holds ONE row per run, written at reset from whatever
# state survived until then. Three things never reached it: a rollback deletes
# the adversarial/supervision summaries and rationale (a run with thirty
# dispatches closed as 0:0:0), a re-advanced step overwrites its own timestamp
# (the time spent on the repeat is gone), and nothing recorded what the working
# tree looked like at any point. This file records those as EVENTS, at the
# moment they happen, in `<memory>/pipeline-events.log`:
#
#   <ts>|v1|<run>|<event>|<k=v k=v …>|<task>
#
#   run    the epoch of `spec.done` — the same value as column 3 of the metrics
#          row, so the two files join on (run, task). No new state.
#   event  advance | rollback | review-state | verify | run-end
#          (review-state carries a pass's COUNTS and is written unless
#          APD_REVIEW_STATE_TELEMETRY=off; the rollback entry in
#          adversarial-rationale-rollbacks.md carries the triage TEXT and is
#          written only with APD_REVIEW_STATE_TELEMETRY=on — see
#          `_ev_review_counts_on` and `_ev_review_state_on`)
#          v8.3: served | request — written by HOOKS, not by pipeline-advance,
#          and to their OWN file, `<memory>/pipeline-models.log` (same line
#          format): `served` by track-agent at SubagentStop (the model and
#          effort the agent ran on, next to the pin of its definition),
#          `request` by guard-agent-reload at PreToolUse(Agent) (the caller's
#          model and effort). Read by `apd report models` only. Their own file
#          because a hook appends without the pipeline lock: next to a line of
#          pipeline-advance longer than the stdio buffer (1 KB on macOS, written
#          in pieces) a hook's line landed in the middle of it, and a torn
#          `run-end` hides its run from `escape` (audit-83b F3).
#
# `review-state` is an OBSERVATION, not a pass: one line each time the
# adversarial/supervision files on disk differ from what was last recorded
# (a summary first, then the same summary with its rationale, are two lines of
# one pass). What separates passes is on the same line and in the neighbouring
# events: `disp=` (builder/reviewer/adversarial dispatches since the spec, from
# the `.agents` ledger) and a `rollback … wiped=1`.
#
# Rules this file keeps, each with a row in test-codex-adapter §154:
#   - It decides NOTHING. No caller reads an event back to choose a branch; every
#     function returns 0. The numbers are raw data: an unchanged tree
#     fingerprint is a fact about the tree, not a verdict about progress.
#   - A value that was not measured is ABSENT, never 0 (`adv=` is missing when
#     no adversarial summary exists; the diff fields are missing outside git).
#   - A failed write never changes an exit code, and is never silent: one WARN
#     on stderr per invocation, and `_ev_probe` (status, doctor) reports the
#     condition while it lasts. No marker file — the probe reads the live state.
#   - `APD-VERIFY-*` tasks and APD_AUDIT_SYNTHETIC=1 write nothing (the same
#     exclusion as the metrics row and the guard-audit SYNTHETIC tag).
#
# Sourced by: bin/core/pipeline-advance, bin/core/pipeline-doctor, and (v8.3) the
# track-agent and guard-agent-reload hooks for the served/request events.
# Needs: PIPELINE_DIR, MEMORY_DIR, PROJECT_DIR (resolve-project.sh), _file_mtime
# (portable.sh).

_EV_WARNED=""

_ev_file()    { printf '%s' "${MEMORY_DIR:-}/pipeline-events.log"; }
_ev_rb_file() { printf '%s' "${MEMORY_DIR:-}/adversarial-rationale-rollbacks.md"; }
_ev_models_file() { printf '%s' "${MEMORY_DIR:-}/pipeline-models.log"; }

# _ev_run / _ev_task — the identity of the run on disk (empty when no spec.done)
_ev_run()  { head -1 "$PIPELINE_DIR/spec.done" 2>/dev/null | cut -d'|' -f1; }
_ev_task() { head -1 "$PIPELINE_DIR/spec.done" 2>/dev/null | cut -d'|' -f3; }

# _ev_unwritable [file] → prints WHY the file (default: the event log) cannot be
# appended to, nothing when it can. Every writer in this file asks it BEFORE it
# opens or reads the file, so the step's WARN, `status` and the doctor cannot
# disagree — and a FIFO, a device or a directory in the file's place is never
# opened (a FIFO with no reader blocks the open forever: audit-740 F10 for the
# event log, N1 for a `grep` on the rollbacks file).
_ev_unwritable() {
    local f="${1:-$(_ev_file)}"
    if [ -z "${MEMORY_DIR:-}" ] || [ ! -d "${MEMORY_DIR:-}" ]; then
        echo "memory directory missing: ${MEMORY_DIR:-<unset>}"
    elif [ ! -x "$MEMORY_DIR" ]; then
        echo "$MEMORY_DIR cannot be entered"
    elif [ -L "$f" ]; then
        # dangling or not: an append through a symlink lands wherever it points,
        # outside the project included (audit-740 pass 5)
        echo "$f is a symlink"
    elif [ -e "$f" ] && [ ! -f "$f" ]; then
        echo "$f is not a regular file"
    elif [ -e "$f" ] && [ ! -w "$f" ]; then
        echo "$f is not writable"
    elif [ ! -e "$f" ] && [ ! -w "$MEMORY_DIR" ]; then
        echo "$MEMORY_DIR is not writable"
    fi
    return 0
}

# _ev_probe → one line per telemetry file that cannot be written (status, doctor)
_ev_probe() {
    local f why
    for f in "$(_ev_file)" "$(_ev_rb_file)" "$(_ev_models_file)"; do
        # the rollbacks file is written only with the review-state switch on;
        # off, nothing depends on it and its state is not reported
        if [ "$f" = "$(_ev_rb_file)" ] && ! _ev_review_state_on; then continue; fi
        why=$(_ev_unwritable "$f")
        [ -n "$why" ] && echo "telemetry: ${f##*/} cannot be written ($why) — the pipeline is unaffected, run telemetry is not recorded"
    done
    # v7.4.3: by default the counts are skipped in SILENCE when git does not
    # ignore the log (see `_ev_pass_observe`); this is where that is said.
    if _ev_review_counts_on && ! _ev_review_state_on && [ "$(_ev_git_ignored "$(_ev_file)")" = exposed ]; then
        f=$(_ev_file)
        echo "telemetry: review counts are not recorded (git does not ignore ${f##*/}) — run apd init; a file already tracked: git rm --cached it first"
    fi
    return 0
}

# _ev_warn [file] [reason] — once per file per invocation, naming the file that was not written
_ev_warn() {
    local f="${1:-$(_ev_file)}" why
    case "$_EV_WARNED" in *"|${f##*/}|"*) return 0 ;; esac
    _EV_WARNED="$_EV_WARNED|${f##*/}|"
    why="${2:-$(_ev_unwritable "$f")}"
    echo "WARN: telemetry — ${f##*/} was not written (${why:-append failed}). The pipeline is not affected; this step's telemetry is missing." >&2
    return 0
}

# _ev_task_clean <task> → the task as it is written in the last field of a line
_ev_task_clean() {
    local t="$1"
    t=${t//$'\n'/ }; t=${t//$'\r'/ }; t=${t//|/ }
    printf '%s' "$t"
}

# _ev_write <run> <task> <event> <fields> — append one event. Always returns 0.
_ev_write() {
    local run="$1" task="$2" ev="$3" fields="$4" f rt line
    [ "${APD_AUDIT_SYNTHETIC:-}" = "1" ] && return 0
    case "$task" in APD-VERIFY-*) return 0 ;; esac
    task=$(_ev_task_clean "$task")
    fields=${fields//$'\n'/ }; fields=${fields//|/ }
    rt=cc; [ "${APD_RUNTIME:-}" = "codex" ] && rt=codex
    f=${_EV_TARGET:-$(_ev_file)}
    line="$(date +"%Y-%m-%d %H:%M:%S")|v1|${run:-unknown}|${ev}|rt=${rt}${fields:+ $fields}|${task}"
    if [ -z "$(_ev_unwritable "$f")" ] && { printf '%s\n' "$line" >> "$f"; } 2>/dev/null; then
        return 0
    fi
    _ev_warn "$f"
    return 0
}

# _ev_write_hook <run> <task> <event> <fields> — a hook's event (v8.3: served,
# request): the same line, written to pipeline-models.log, the task cut to 120
# characters so a hook's line stays short of the 1 KB a write may be split at.
_ev_write_hook() {
    local _EV_TARGET t
    _EV_TARGET=$(_ev_models_file)
    t=$(_ev_task_clean "$2"); t=${t:0:120}
    _ev_write "$1" "$t" "$3" "$4"
}

# _ev_tree_fields → `head=… wt=… files=N ins=N del=N untracked=N` for the working
# tree against HEAD, APD's own pipeline and memory directories left out (the
# pipeline writes there on every step). Prints nothing outside a git checkout.
# `git diff` rewrites .git/index whenever a tracked file's stat data is stale,
# with or without --no-optional-locks (measured on git 2.56, audit-740 F3) —
# `git diff-index` compares the same content and leaves the index alone. The
# project's external diff driver and textconv are switched off and untracked
# files are hashed unfiltered: telemetry runs no program a project configured
# (F4). A clean filter still runs for a MODIFIED tracked file — git cannot
# compare it otherwise. Untracked files are read with cksum from the project
# directory: `git hash-object --stdin-paths` resolves names from the repository
# ROOT, so in a project that is a subdirectory of its repo it found none of
# them and `wt` never moved (F9). `--` ends cksum's options: one untracked file
# named `-rf` made cksum fail for the whole batch (N3). `-M` gives the plumbing
# the rename detection `git diff` has by default (a staged rename read as two
# files, N7).
_ev_tree_fields() {
    command -v git >/dev/null 2>&1 || return 0
    git --no-optional-locks -C "$PROJECT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0
    local head wt ns untracked out=""
    set -- -- . ':(exclude).apd/pipeline' ':(exclude).apd/memory' ':(exclude).claude/memory'
    head=$(git --no-optional-locks -C "$PROJECT_DIR" rev-parse --short=12 HEAD 2>/dev/null) || head=""
    if [ -n "$head" ]; then
        out="head=$head"
        wt=$( { git --no-optional-locks -C "$PROJECT_DIR" diff-index -p -M --no-ext-diff --no-textconv HEAD "$@" 2>/dev/null
                ( cd "$PROJECT_DIR" 2>/dev/null && git --no-optional-locks ls-files -z --others --exclude-standard "$@" 2>/dev/null \
                    | xargs -0 cksum -- 2>/dev/null )
              } | git --no-optional-locks hash-object --stdin 2>/dev/null | cut -c1-12 )
        [ -n "$wt" ] && out="$out wt=$wt"
        # --numstat, not --shortstat: the sentence is translated by a localised
        # git and a parser that missed it wrote files=0 for a changed tree (F8).
        # A binary file counts as a file; its "-" columns add nothing.
        ns=$(git --no-optional-locks -C "$PROJECT_DIR" diff-index --numstat -M --no-ext-diff --no-textconv HEAD "$@" 2>/dev/null) && \
            out="$out $(printf '%s\n' "$ns" | awk -F'\t' 'NF >= 3 { f++; if ($1 ~ /^[0-9]+$/) i += $1; if ($2 ~ /^[0-9]+$/) d += $2 } END { printf "files=%d ins=%d del=%d", f, i, d }')"
    fi
    if untracked=$(git --no-optional-locks -C "$PROJECT_DIR" ls-files --others --exclude-standard "$@" 2>/dev/null); then
        untracked=$(printf '%s' "$untracked" | grep -c .)
        out="${out:+$out }untracked=${untracked:-0}"
    fi
    printf '%s' "$out"
}

# _ev_tree_bounded → `_ev_tree_fields`, given _EV_TREE_SEC seconds. The git work
# is the only part of this file whose cost grows with the project, and a step
# has callers with a clock (the Codex MCP wrapper allows pipeline-advance 30 s):
# past the budget the fields are replaced by `tree=timeout` and the step ends
# (`tree=unmeasured` when the temp file for the result cannot be created).
# (APD_TELEMETRY_TREE_SEC changes the budget, up to 20 s — the suite uses it to
# hold the window open for a kill; a larger value is ignored, so the variable
# cannot push a step past the 30 s its callers allow.)
# The result goes through a temp file, not a pipe, and the subshell redirects
# itself with `exec` BEFORE it starts anything: a redirection written on the
# subshell instead leaves bash's saved copies of the caller's stdout in every
# process the function forks, and the caller's `$(…)` then waits for the last
# git to exit — the budget measured 13 s against a git that hung in `diff`
# (audit-740 F1). A git that outlives the budget is left to finish on its own;
# it holds nothing of the step's.
# _ev_tick → waits a tenth of a second and prints 1, or — with a sleep that takes
# no fractions (busybox) — a whole second and prints 10. The unit of both waits.
_ev_tick() { if sleep 0.1 2>/dev/null; then echo 1; else sleep 1; echo 10; fi; }
_EV_TREE_SEC=3
case "${APD_TELEMETRY_TREE_SEC:-}" in
    [1-9]|[1-9][0-9]) [ "$APD_TELEMETRY_TREE_SEC" -le 20 ] && _EV_TREE_SEC=$APD_TELEMETRY_TREE_SEC ;;   # `08` is not a number to bash arithmetic
esac
_ev_tree_bounded() {
    local tmp pid i=0 max=$(( _EV_TREE_SEC * 10 ))
    # No temp file (TMPDIR missing, read-only, full): the fields are not measured.
    # Calling _ev_tree_fields directly here would be the one path with no budget
    # at all — 12 s against a slow git, forever against a hung one (audit-740 B1).
    tmp=$(mktemp "${TMPDIR:-/tmp}/apd-ev.XXXXXX" 2>/dev/null) || { printf 'tree=unmeasured'; return 0; }
    ( exec > "$tmp" 2>/dev/null; _ev_tree_fields ) &
    pid=$!
    while kill -0 "$pid" 2>/dev/null; do
        if [ "$i" -ge "$max" ]; then
            kill "$pid" 2>/dev/null
            wait "$pid" 2>/dev/null
            rm -f "$tmp"
            printf 'tree=timeout'
            return 0
        fi
        i=$((i + $(_ev_tick)))
    done
    wait "$pid" 2>/dev/null
    cat "$tmp" 2>/dev/null
    rm -f "$tmp"
    return 0
}

# _ev_disp_field → `disp=<builder>/<reviewer>/<adversarial>` — dispatches since
# the spec, read from the ledger by the budget's own counter. Nothing when there
# is no ledger (no dispatch was recorded — which is not the same as none ran).
_ev_disp_field() {
    [ -f "$PIPELINE_DIR/.agents" ] || return 0
    type _dispatch_count >/dev/null 2>&1 || return 0
    printf 'disp=%s/%s/%s' "$(_dispatch_count builder)" "$(_dispatch_count reviewer)" "$(_dispatch_count adversarial)"
}

# _ev_join <field group>… → the non-empty groups, one space apart
_ev_join() {
    local o="" a
    for a in "$@"; do [ -n "$a" ] && o="${o:+$o }$a"; done
    printf '%s' "$o"
}

# _ev_capture — remember the run on disk (identity, spec timestamp, dispatch
# counts) in _EV_C_*. A step that deletes pipeline state calls this BEFORE the
# deletion and emits AFTER it, so the telemetry work never sits between two of
# the step's own state changes: a kill during it leaves exactly the state the
# step would have left without telemetry, and one event missing.
_ev_capture() {
    _EV_C_RUN=$(_ev_run); _EV_C_TASK=$(_ev_task); _EV_C_DISP=$(_ev_disp_field)
    _EV_C_SINCE=$(head -1 "$PIPELINE_DIR/spec.done" 2>/dev/null | cut -d'|' -f2)
    _EV_C_HAS=0; [ -f "$PIPELINE_DIR/spec.done" ] && _EV_C_HAS=1
    return 0
}

# _ev_step <advance|rollback> <step> [extra fields] — a phase transition, from
# the captured run when `_ev_capture` ran in this invocation, else from disk.
_ev_step() {
    [ "${_EV_C_HAS:-}" = 1 ] || _ev_capture
    _ev_write "$_EV_C_RUN" "$_EV_C_TASK" "$1" "$(_ev_join "step=$2" "${3:-}" "$_EV_C_DISP" "$(_ev_tree_bounded)")"
    _EV_C_HAS=""
    return 0
}

# _ev_pass_fp → fingerprint of the review state on disk (name, mtime, content of
# each of the four files that exists); empty when none exists. The mtime is part
# of it on purpose: the same files seen twice (a repeated or interrupted
# rollback/reset) give the same value, a summary written again — even with
# identical text — gives a new one.
_ev_pass_fp() {
    local n any=0
    for n in .adversarial-summary .adversarial-rationale.md .supervision-summary .supervision-rationale.md; do
        [ -f "$PIPELINE_DIR/$n" ] && any=1
    done
    [ "$any" = 1 ] || return 0
    for n in .adversarial-summary .adversarial-rationale.md .supervision-summary .supervision-rationale.md; do
        [ -f "$PIPELINE_DIR/$n" ] || continue
        printf '%s %s\n' "$n" "$(_file_mtime "$PIPELINE_DIR/$n")"
        cat "$PIPELINE_DIR/$n" 2>/dev/null
    done | cksum 2>/dev/null | tr -s ' \t' '-' | sed 's/-*$//'
}

# _ev_seen <run> <event> <task> [fp] → 0 when the log holds a line of that event
# for exactly that run AND exactly that task (and, when given, that review-state
# fingerprint). Fields are compared whole: a substring match read task `fix` as
# already recorded once `fix-2` was, and `r`, `v1` or an empty task matched the
# line's own `|run-end|` and `|v1|` (audit-740 N4). The values travel in the
# environment — `awk -v` would interpret a backslash in a task name — and every
# comparison is forced to TEXT with `""`: awk compares two number-looking
# strings as numbers, so task `42.0` was "seen" once `42` was on record (R1).
# A trailing CR on the last field (a log saved with CRLF) is not part of the
# task (R2).
_ev_seen() {
    local f
    f=$(_ev_file)
    [ -f "$f" ] || return 1
    local n
    n=$(EV_R="${1:-unknown}" EV_E="$2" EV_T="$(_ev_task_clean "$3")" EV_F="${4:-}" LC_ALL=C awk -F'|' '
        NF == 6 { t = $6; sub(/\r$/, "", t)
            if (($2 "") == "v1" && ($3 "") == (ENVIRON["EV_R"] "") && ($4 "") == (ENVIRON["EV_E"] "") && (t "") == (ENVIRON["EV_T"] "") \
                && ((ENVIRON["EV_F"] "") == "" || index($5 " ", " fp=" ENVIRON["EV_F"] " "))) found = 1 }
        END { print found + 0 }' "$f" 2>/dev/null)
    [ "$n" = 1 ]
}

# _ev_pass_observe <at> — record the review state as it stands, once. Called at
# the top of every state-changing step, i.e. before any of them can delete it.
_ev_pass_observe() {
    _ev_review_counts_on || return 0
    [ -f "$PIPELINE_DIR/spec.done" ] || return 0
    local run task fp fields line n
    fp=$(_ev_pass_fp)
    [ -n "$fp" ] || return 0
    run=$(_ev_run); task=$(_ev_task)
    _ev_seen "$run" review-state "$task" "$fp" && return 0
    # The counts of a pass are review state too (`adv=2:1:1` tells the next pass
    # what the last one found): recorded only in a log git ignores. Asked for
    # explicitly (`=on`), a log git shows is a WARN; by default it is a silent
    # skip that `apd pipeline status` and the doctor report (`_ev_probe`).
    if _ev_review_state_on; then
        _ev_review_state_allowed "$(_ev_file)" || return 0
    else
        # a log that cannot be written is reported by the events every step
        # writes anyway; a BLOCKED step wrote none before v7.4.3 and stays quiet
        [ -z "$(_ev_unwritable)" ] || return 0
        case "$(_ev_git_ignored "$(_ev_file)")" in exposed|unknown) return 0 ;; esac
    fi
    fields="at=$1 fp=$fp"
    n=$(_ev_disp_field); [ -n "$n" ] && fields="$fields $n"
    if [ -f "$PIPELINE_DIR/.adversarial-summary" ]; then
        line=$(grep '^ADVERSARIAL:' "$PIPELINE_DIR/.adversarial-summary" 2>/dev/null | head -1)
        case "$line" in
            ADVERSARIAL:*[!0-9:]*|'') fields="$fields adv=unparsed" ;;
            ADVERSARIAL:*:*:*)        fields="$fields adv=${line#ADVERSARIAL:}" ;;
            *)                        fields="$fields adv=unparsed" ;;
        esac
    fi
    if [ -f "$PIPELINE_DIR/.adversarial-rationale.md" ]; then
        n=$(grep -c '^## Finding ' "$PIPELINE_DIR/.adversarial-rationale.md" 2>/dev/null); fields="$fields advf=${n:-0}"
        n=$(grep -c '^\*\*Status:\*\* dismissed$' "$PIPELINE_DIR/.adversarial-rationale.md" 2>/dev/null); fields="$fields do=${n:-0}"
        n=$(grep -c '^\*\*Status:\*\* reviewer-self-dismissed$' "$PIPELINE_DIR/.adversarial-rationale.md" 2>/dev/null); fields="$fields dr=${n:-0}"
    fi
    if [ -f "$PIPELINE_DIR/.supervision-summary" ]; then
        line=$(grep '^SUPERVISION:' "$PIPELINE_DIR/.supervision-summary" 2>/dev/null | head -1)
        case "$line" in
            SUPERVISION:*[!0-9:]*|'') fields="$fields sup=unparsed" ;;
            SUPERVISION:*:*:*)        fields="$fields sup=${line#SUPERVISION:}" ;;
            *)                        fields="$fields sup=unparsed" ;;
        esac
    fi
    if [ -f "$PIPELINE_DIR/.supervision-rationale.md" ]; then
        n=$(grep -c '^## Finding ' "$PIPELINE_DIR/.supervision-rationale.md" 2>/dev/null); fields="$fields supf=${n:-0}"
    fi
    _ev_write "$run" "$task" review-state "$fields "
    return 0
}

# _ev_git_ignored <file> → what git would do with a file that carries a pass's
# review state: `ignored` (an exclude or .gitignore rule covers it and it is not
# in the index), `exposed` (not ignored — or tracked: git reports no rule for a
# tracked file), `nogit` (no git, or the project is not a checkout git can
# read) or `unknown` (git did not answer inside the budget).
#
# Why the question is "ignored" and not "untracked" (audit-740 pass 6, L2/L3):
# an untracked file that is NOT ignored is one `git add -A` away from the
# diff — the orchestrator staging mid-run, or anyone — and `git rm --cached`
# leaves exactly that state. Only an ignored file stays out of `git diff`,
# `git diff --cached`, `git status` and `git add -A`. Asked from the project
# directory (a ceiling directory hid the repository from a question asked
# inside the memory directory), in a background subshell under the tree budget;
# the answer is the exit status, so no temp file is involved.
_ev_git_ignored() {
    command -v git >/dev/null 2>&1 || { printf 'nogit'; return 0; }
    local rc
    rc=$(_ev_git_rc check-ignore -q -- "$1")
    case "$rc" in
        0) printf 'ignored' ;;
        1) printf 'exposed' ;;
        t) printf 'unknown' ;;
        *)  # git refused the question (128). "Not a repository" is one reason; "the
            # path is beyond a symbolic link" is another — a memory directory that
            # is a symlink into the same repository — and there git still shows
            # the file to everyone else (audit-740 pass 7, B1). So: a checkout
            # git can read from the project directory = exposed.
            case "$(_ev_git_rc rev-parse --is-inside-work-tree)" in
                0) printf 'exposed' ;;
                t) printf 'unknown' ;;
                *) printf 'nogit' ;;
            esac ;;
    esac
    return 0
}

# _ev_git_rc <git arguments…> → the exit status of `git -C <project> …`, or `t`
# when it did not finish inside the budget. Background subshell, no output, no
# temp file.
_ev_git_rc() {
    local pid i=0 max=$(( _EV_TREE_SEC * 10 ))
    ( exec >/dev/null 2>&1; git --no-optional-locks -C "$PROJECT_DIR" "$@" ) &
    pid=$!
    while kill -0 "$pid" 2>/dev/null; do
        if [ "$i" -ge "$max" ]; then
            kill "$pid" 2>/dev/null
            wait "$pid" 2>/dev/null
            printf 't'
            return 0
        fi
        i=$((i + $(_ev_tick)))
    done
    wait "$pid" 2>/dev/null
    printf '%s' "$?"
    return 0
}

# _ev_review_counts_on — v7.4.3: ON unless APD_REVIEW_STATE_TELEMETRY=off.
#
# The `review-state` event holds numbers only (`adv=2:1:1`, findings, dismissals,
# dispatches). v7.4.1 switched it off together with the triage text because any
# file in the working tree was readable through commands guard-spec-blind let
# the adversarial reviewer run; v7.4.2 made the guard refuse them, so the log
# is now protected the way the spec card is — by that guard, not beyond it. A
# number gives the next pass nothing to copy; the text does, and stays behind
# `_ev_review_state_on`.
#
# Not under the Codex runtime (audit-743 F1): guard-spec-blind is a Claude Code
# hook and nothing blinds a Codex reviewer to the memory directory, so there the
# counts are written only when asked for (`=on`), as before v7.4.3. The same in
# a project that has Codex installed (`.codex/`), whatever runtime runs the
# step: one run can mix the two, and counts written by a Claude Code step are
# then read by a Codex reviewer (audit-743 pass 2).
_ev_review_counts_on() {
    case "${APD_REVIEW_STATE_TELEMETRY:-}" in on) return 0 ;; off) return 1 ;; esac
    [ "${APD_RUNTIME:-}" != "codex" ] && [ ! -e "${PROJECT_DIR:-.}/.codex" ]
}

# _ev_review_state_on — v7.4.1: OFF unless APD_REVIEW_STATE_TELEMETRY=on.
# Since v7.4.3 it governs the triage TEXT only (the rollback entry).
#
# A pass's review state (the `review-state` event with its counts, the rollback
# entry with the triage text) is written in the MIDDLE of a run, and a rollback
# is exactly the step that used to DELETE that state before the next adversarial
# pass. Any file in the working tree — ignored or not, memory directory or not —
# is readable through `git grep --no-index` / `--untracked` and `git add -f .`,
# which guard-spec-blind lets the adversarial reviewer run (as it did before
# v7.4, where the same commands read the spec card). So keeping that state on
# disk across a rollback hands pass 2 what v7.3.2 had removed (audit-740 pass 7,
# B2). Until the guard refuses those commands, the two writes stay off by
# default; the phase, verify and run-end events carry no review state and are
# always written. With the switch on, the ignore rule below still applies.
_ev_review_state_on() { [ "${APD_REVIEW_STATE_TELEMETRY:-}" = "on" ]; }

# _ev_review_state_allowed <file> — may this invocation write a pass's review
# state into <file>? Yes when git ignores it or there is no checkout; otherwise
# one WARN naming the way out, and no.
_ev_review_state_allowed() {
    case "$(_ev_git_ignored "$1")" in
        exposed) _ev_warn "$1" "git does not ignore it, and a later adversarial pass reads what git shows — run apd init, or add /${1#$PROJECT_DIR/} to .git/info/exclude (a file already tracked: git rm --cached it first)"; return 1 ;;
        unknown) _ev_warn "$1" "git did not say whether it ignores the file"; return 1 ;;
    esac
    return 0
}

# _ev_archive_rollback — a rollback of the reviewer or verifier step deletes the
# rationale files, and until v7.4 nothing kept them (only reset and the spec
# re-advance archive, into adversarial-rationale-archive.md). The text goes to
# its OWN file, adversarial-rationale-rollbacks.md: the existing archive stays
# byte for byte what it was, so a rollback followed by a reset can never put
# one rationale into it twice (audit-740 F7). It is kept out of git (see
# `_ss_exclude_telemetry`) and appended to only while git ignores it (S1). One entry per review state — the
# `pass-fp` line, written last, is the record. The entry is prepared in a temp
# file and appended with one `cat`; that is not an atomic write (N5): a kill in
# the middle of it leaves a partial entry WITHOUT its mark, and the next
# rollback of the same state then appends the whole entry after it. The files
# are copied, never read into a variable — a command substitution drops NUL
# bytes and trailing blank lines and, under bash ≥ 4.4, says so on stderr (N2).
_ev_archive_rollback() {
    _ev_review_state_on || return 0
    [ "${APD_AUDIT_SYNTHETIC:-}" = "1" ] && return 0
    [ -s "$PIPELINE_DIR/.adversarial-rationale.md" ] || [ -s "$PIPELINE_DIR/.supervision-rationale.md" ] || return 0
    local task run a mark tmp n
    task=$(_ev_task); run=$(_ev_run)
    case "$task" in APD-VERIFY-*) return 0 ;; esac
    a=$(_ev_rb_file)
    [ -z "$(_ev_unwritable "$a")" ] || { _ev_warn "$a"; return 0; }
    # S1 (audit-740 passes 5 and 6): this file is written in the MIDDLE of a run,
    # between two adversarial passes. guard-spec-blind keeps the reviewer out of
    # the memory directory but must let it read what git shows, so the entry is
    # appended only to a file git IGNORES (init writes the exclude lines; this is
    # the rule that holds when they are not there). No answer from git = no append.
    _ev_review_state_allowed "$a" || return 0
    mark="<!-- pass-fp: ${run:-unknown}/$(_ev_pass_fp) -->"
    grep -qF -- "$mark" "$a" 2>/dev/null && return 0
    # The entry is prepared INSIDE the memory directory, never in TMPDIR: it holds
    # a pass's triage, which guard-spec-blind keeps from the adversarial reviewer
    # by blinding the pipeline and memory directories. A copy in /tmp — and a
    # killed step leaves its temp file behind — would sit outside both.
    tmp=$(mktemp "$MEMORY_DIR/.apd-ev.XXXXXX" 2>/dev/null) || { _ev_warn "$a" "no temp file to prepare the entry in"; return 0; }
    # An entry is appended — and so marked as kept — only when every source file
    # was read: an unreadable rationale used to leave a marked entry without the
    # text, in silence, and the mark then kept it from ever being added (R3).
    if {
        printf '\n<!-- ============================================================ -->\n'
        printf '## Rolled back %s — %s\n**Run:** %s\n' "$(date +"%Y-%m-%d %H:%M:%S")" "${task:-(unknown)}" "${run:-unknown}"
        for n in .adversarial-summary .adversarial-rationale.md .supervision-summary .supervision-rationale.md; do
            [ -s "$PIPELINE_DIR/$n" ] || continue
            printf '\n### %s\n\n' "$n"
            cat "$PIPELINE_DIR/$n" || { rm -f "$tmp"; break; }
            printf '\n'
        done
        [ -f "$tmp" ] && printf '\n%s\n' "$mark"
    } > "$tmp" 2>/dev/null && [ -f "$tmp" ]; then
        { cat "$tmp" >> "$a"; } 2>/dev/null || _ev_warn "$a"
    else
        _ev_warn "$a" "a summary or rationale file could not be read"
    fi
    rm -f "$tmp"
    return 0
}

# _ev_run_of_commit <sha12> [commit epoch] → `<run>|<task>` of the run that committed it (see
# below); nothing when none is on record (or no
# log). v8.1.0, for `apd pipeline escape`: the one place anything reads an event
# back, to NAME the run a defect came from in another record — no gate, guard,
# report or hook reads it, and no step decides anything on it.
_ev_run_of_commit() {
    local f
    f=$(_ev_file)
    [ -f "$f" ] || return 0
    # The run that MADE the commit is the first run-end with that head and
    # status=completed; later runs that ended without a commit (partial,
    # superseded) carry the same head (audit-810 C1). Without a completed one,
    # the first match.
    # A run whose spec was signed AFTER the commit cannot have made it — a commit
    # made by hand, then a run that ended without committing (audit-810 pass 2).
    awk -F'|' -v h="head=$1" -v ct="${2:-}" '$4 == "run-end" && index(" " $5 " ", " " h " ") && (ct == "" || $3 + 0 <= ct + 0) {
            if (any == "") any = $3 "|" $6
            if (done == "" && index(" " $5 " ", " status=completed ")) done = $3 "|" $6 }
        END { o = (done != "") ? done : any; if (o != "") print o }' "$f" 2>/dev/null
    return 0
}

# _ev_run_end <status> — the run has left the pipeline directory (reset, or a
# spec advance over a run that was never reset). Needs `_ev_capture` from before
# the deletion; once per run. `blocks=` counts the BLOCK lines guard-audit.log
# holds from the spec's timestamp on, `by=` splits them by reason; both are
# absent when the log is. `orphans=` (v8.0.6, process-census.sh): leftover
# processes of this user at or above the per-name threshold at that moment —
# `none`, `<name>:<n>,…`, `unmeasured` or `timeout`; absent when switched off.
_ev_run_end() {
    [ "${_EV_C_HAS:-}" = 1 ] || return 0
    local fields audit by
    _EV_C_HAS=""
    # (run, task): two specs signed in the same second share the epoch (audit-740 F5)
    _ev_seen "$_EV_C_RUN" run-end "$_EV_C_TASK" && return 0
    fields=$(_ev_join "status=$1" "$_EV_C_DISP" "$(_ev_tree_bounded)" "$(type _pc_field >/dev/null 2>&1 && _pc_field)")
    audit="${MEMORY_DIR:-}/guard-audit.log"
    if [ -f "$audit" ] && [ -n "$_EV_C_SINCE" ]; then
        by=$(awk -F'|' -v s="$_EV_C_SINCE" '
            $2 == "BLOCK" && $1 ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] / && $1 >= s { n++; c[$4]++ }
            END { o = ""; for (k in c) o = o (o == "" ? "" : ",") k ":" c[k]; printf "%d %s", n + 0, o }' "$audit" 2>/dev/null \
            | tr -d '\n')
        case "$by" in
            [0-9]*) fields="$fields blocks=${by%% *}"
                    [ -n "${by#* }" ] && [ "${by#* }" != "$by" ] && fields="$fields by=$(printf '%s' "${by#* }" | tr ',' '\n' | LC_ALL=C sort | tr '\n' ',' | sed 's/,$//; s/ /_/g')" ;;
        esac
    fi
    _ev_write "$_EV_C_RUN" "$_EV_C_TASK" run-end "$fields"
    return 0
}
