#!/bin/bash
# process-census.sh — leftover processes of this user, counted by name (v8.0.6).
#
# A run leaves processes behind when a command started something it never ended:
# a `server & … | tail` whose tail waits on a pipe the server holds, a watcher,
# a headless browser, a container client. Their parent exits and they are handed
# to PID 1 (macOS launchd, a container's init) or, on Linux, to a `systemd` user
# manager. Nothing ends them, and they accumulate across sessions: on 2026-12-03
# several thousand `tail` processes drove a macOS system service into a kernel
# loop near the per-user process limit (kern.maxprocperuid 5333 on that machine).
#
# This file only COUNTS them. It never ends a process: ending one is the user's
# decision, so the warning names the command and leaves it to them.
#
#   _pc_run       → sets _PC_STATE (ok|unmeasured|timeout|off) and _PC_LINES
#                   ("<count><TAB><parent pids><TAB><name>" per name at or above
#                   the threshold, largest first). Runs at most once per process.
#   _pc_field     → `orphans=none|<name>:<n>,…|unmeasured|timeout` for the
#                   run-end event; nothing when the census is switched off.
#   _pc_warn_text → the warning as one paragraph; nothing below the threshold.
#
# APD_ORPHAN_WARN: the per-name threshold (default 50; `off` = no census). The
# baseline on a developer Mac (2026-12-03) was at most 7 orphans of one name,
# all launchd agents, so 50 stays clear of them and far below any process limit.
# The `ps` call is bounded (3 s): a machine in the state this exists to report
# is exactly where `ps` can stall, and the callers run inside hook time limits.

_PC_DONE=""
_PC_STATE=""
_PC_LINES=""

_pc_threshold() {
    local t="${APD_ORPHAN_WARN:-50}"
    case "$t" in
        off|OFF|Off) printf 'off'; return 0 ;;
        ''|*[!0-9]*) t=50 ;;
    esac
    [ "$t" -ge 1 ] 2>/dev/null || t=50
    printf '%s' "$t"
}

# _pc_tick → waits a tenth of a second and prints 1, or a whole second and prints
# 10 where `sleep` takes no fractions (busybox).
_pc_tick() { if sleep 0.1 2>/dev/null; then echo 1; else sleep 1; echo 10; fi; }

# _pc_count <ps output file> <uid> <threshold> → the census lines, largest first.
# An orphan: owned by <uid>, parent is PID 1 or a process named `systemd`.
_pc_count() {
    LC_ALL=C awk -v me="$2" -v th="$3" '
        NF >= 4 {
            c = $4; for (i = 5; i <= NF; i++) c = c " " $i
            n = split(c, a, "/"); nm = a[n]
            name[$1] = nm; ppid[$1] = $2; owner[$1] = $3
        }
        END {
            for (p in name) {
                if (owner[p] != me) continue
                pp = ppid[p]
                if (pp == 1 || ((pp in name) && name[pp] == "systemd")) {
                    cnt[name[p]]++
                    if (!((name[p], pp) in seen)) {
                        seen[name[p], pp] = 1
                        par[name[p]] = par[name[p]] (par[name[p]] == "" ? "" : ",") pp
                    }
                }
            }
            for (k in cnt) if (cnt[k] >= th) printf "%d\t%s\t%s\n", cnt[k], par[k], k
        }' "$1" 2>/dev/null | LC_ALL=C sort -t "$(printf '\t')" -k1,1nr -k3,3
}

_pc_run() {
    [ "$_PC_DONE" = 1 ] && return 0
    _PC_DONE=1; _PC_LINES=""
    local th uid tmp pid i=0 max=30
    th=$(_pc_threshold)
    if [ "$th" = off ]; then _PC_STATE=off; return 0; fi
    uid=$(id -u 2>/dev/null)
    if [ -z "$uid" ] || ! command -v ps >/dev/null 2>&1; then _PC_STATE=unmeasured; return 0; fi
    tmp=$(mktemp "${TMPDIR:-/tmp}/apd-pc.XXXXXX" 2>/dev/null) || { _PC_STATE=unmeasured; return 0; }
    # The subshell redirects itself with `exec` before it starts ps, so no copy of
    # the caller's stdout is held by a ps that outlives the budget (see telemetry.sh).
    ( exec > "$tmp" 2>/dev/null; ps -axo pid=,ppid=,uid=,comm= ) &
    pid=$!
    while kill -0 "$pid" 2>/dev/null; do
        if [ "$i" -ge "$max" ]; then
            kill "$pid" 2>/dev/null
            wait "$pid" 2>/dev/null
            rm -f "$tmp"
            _PC_STATE=timeout
            return 0
        fi
        i=$((i + $(_pc_tick)))
    done
    if ! wait "$pid" 2>/dev/null || [ ! -s "$tmp" ]; then
        rm -f "$tmp"; _PC_STATE=unmeasured; return 0
    fi
    _PC_LINES=$(_pc_count "$tmp" "$uid" "$th")
    rm -f "$tmp"
    _PC_STATE=ok
    return 0
}

# _pc_field → the run-end field (telemetry fields are space-separated key=value,
# so a name's spaces, commas, colons and pipes become `_`).
_pc_field() {
    _pc_run
    case "$_PC_STATE" in
        off) return 0 ;;
        unmeasured|timeout) printf 'orphans=%s' "$_PC_STATE"; return 0 ;;
    esac
    if [ -z "$_PC_LINES" ]; then printf 'orphans=none'; return 0; fi
    printf 'orphans=%s' "$(printf '%s\n' "$_PC_LINES" | LC_ALL=C awk -F'\t' '
        { nm = $3; gsub(/[ ,:|=]/, "_", nm); o = o (o == "" ? "" : ",") nm ":" $1 }
        END { printf "%s", o }')"
}

# _pc_warn_text → one paragraph naming each reported name (at most three) with
# the command that lists them and the command that would end them — and, v8.1.3,
# the same with -KILL: some leftovers ignore SIGTERM (60 SetStoreUpdateService
# instances on 2026-12-04 outlived the plain pkill). `-x` matches the full
# process name on macOS too (measured on names of 20–29 characters).
_pc_warn_text() {
    _pc_run
    [ "$_PC_STATE" = ok ] && [ -n "$_PC_LINES" ] || return 0
    local uid th txt n par nm k=0 rx
    uid=$(id -u 2>/dev/null); th=$(_pc_threshold)
    txt="APD: leftover processes on this machine - processes of this user whose parent has exited (orphans), at or above ${th} of one name:"
    while IFS="$(printf '\t')" read -r n par nm; do
        [ -n "$nm" ] || continue
        k=$((k + 1)); [ "$k" -gt 3 ] && break
        txt="$txt ${n} ${nm} processes."
        case "$nm" in
            *"'"*) ;;
            *) rx="[${nm:0:1}]${nm:1}"
               txt="$txt List them: ps -axo pid,ppid,lstart,command | grep -w '${rx}' - end them, if the user agrees: pkill -U ${uid} -P ${par} -x '${nm}'; those that ignore that signal: pkill -KILL -U ${uid} -P ${par} -x '${nm}'." ;;
        esac
    done <<EOF
$_PC_LINES
EOF
    txt="$txt They outlive the commands that started them and accumulate across sessions; thousands of them can stall the machine (per-user process limit). APD ends nothing - tell the user. The start times in the listing show which session left them."
    printf '%s' "$txt"
}

# _pc_hook_json [text] → the text (if given) and the warning as PostToolUse additionalContext on stdout (the
# form a PostToolUse hook's words reach the model in — measured on CC 2.1.333,
# 2026-12-03: the same text on stderr with exit 0 never reached the model).
_pc_hook_json() {
    local t
    t=$(_pc_warn_text)
    [ -n "${1:-}" ] && t="$1${t:+ $t}"
    [ -n "$t" ] || return 0
    t=$(printf '%s' "$t" | sed 's/\\/\\\\/g; s/"/\\"/g' | tr -d '\000-\037')
    printf '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"%s"}}\n' "$t"
}
