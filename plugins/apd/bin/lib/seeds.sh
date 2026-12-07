#!/bin/bash
# APD seed ledger — the life of a finding that is not fixed in the run that found
# it (sourced by pipeline-advance).
#
# A spinoff (`pipeline-advance spinoff-finding`) used to be a block of prose in
# deferred-tasks.md and nothing more: no stable id (the finding id is local to its
# run), no run, no severity, and no way out of "deferred" — the stock of known,
# unfixed findings grew and nobody could count it. `<memory>/seeds.log` is the
# machine record beside that prose: append-only, one event per line,
#
#   <time>|v1|<event>|<seed>|apd=<version> <key=value …>|<task>|<text>
#
#   start   the ledger began (`legacy=N`: entries of deferred-tasks.md imported)
#   legacy  an entry deferred-tasks.md held before the ledger began; severity not
#           recorded (`sev=none` — it is not guessed from the prose); the
#           entry's last `**Status:**` text kept as it was written
#   open    spinoff-finding: run, severity AS GIVEN with its scale (cim:
#           critical|important|minor — the Claude Code reviewers, every
#           adversarial pass, the supervisor; chml: critical|high|medium|low —
#           the Codex code reviewer; never mapped onto each other; unknown when
#           a Codex caller gave `critical` without naming the review), the
#           review it came from, the caller's id
#   close   a committed run whose SIGNED spec card named the seed in
#           `**Closes:**` (commit = HEAD exactly one commit past the HEAD the
#           verifier step recorded; via=hook when the post-commit hook handed
#           that commit over, via=reset otherwise)
#   drop    seed-drop: will not be done, or a duplicate (reason kept)
#
# Measurement only: no gate reads this file and no step decides anything on it.
# A seed is legacy|open until its first close or drop; later events for it are
# skipped. Lines a killed write left without their fields are skipped by every
# reader, and the next write first ends such a line. The ledger is never written
# through a link.

_seeds_file() { printf '%s/seeds.log' "${MEMORY_DIR:-}"; }

# _seeds_clean <text> → one line with no field separator, at most 500 characters
_seeds_clean() {
    local t="${1:-}"
    t="${t//$'\r'/ }"; t="${t//$'\n'/ }"; t="${t//|//}"
    printf '%s' "${t:0:500}"
}

# _seeds_word <text> → the same as a single word (spaces → _), at most 80 characters
_seeds_word() {
    local w
    w=$(_seeds_clean "${1:-}")
    w="${w//[[:space:]]/_}"
    printf '%s' "${w:0:80}"
}

# _seeds_norm <word> → S-NNNN, or nothing when the word is not a seed id. The
# number is read in base 10 (a leading zero is not octal here).
_seeds_norm() {
    local n="${1:-}"
    case "$n" in S-*|s-*) n="${n#??}" ;; *) return 0 ;; esac
    case "$n" in ''|*[!0-9]*) return 0 ;; esac
    while :; do case "$n" in 0?*) n="${n#0}" ;; *) break ;; esac; done
    case "$n" in ?????????*) return 0 ;; esac   # nine digits or more: not an id of this ledger
    [ "$n" -gt 0 ] 2>/dev/null || return 0
    printf 'S-%04d\n' "$n"
}

# _seeds_run → the epoch of the current spec (the run id everywhere in telemetry), or none
_seeds_run() {
    local r
    r=$(head -1 "${PIPELINE_DIR:-}/spec.done" 2>/dev/null | cut -d'|' -f1)
    case "$r" in ''|*[!0-9]*) r=none ;; esac
    printf '%s' "$r"
}

# _seeds_task → the current spec's task name, or -
_seeds_task() {
    local t
    t=$(head -1 "${PIPELINE_DIR:-}/spec.done" 2>/dev/null | cut -d'|' -f3)
    printf '%s' "${t:--}"
}

# _seeds_line <event> <seed> <fields> <task> <text> → one ledger line (no newline)
_seeds_line() {
    printf '%s|v1|%s|%s|apd=%s%s|%s|%s' "$(date +"%Y-%m-%d %H:%M:%S")" "$1" "$2" \
        "$(_seeds_word "${APD_VERSION:-unknown}")" "${3:+ $3}" "$(_seeds_clean "${4:-}")" "$(_seeds_clean "${5:-}")"
}

# _seeds_events → the well-formed event lines, in order
_seeds_events() {
    local f
    f=$(_seeds_file)
    [ -f "$f" ] || return 0
    LC_ALL=C awk -F'|' '
        NF == 7 && $2 == "v1" && $1 ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9]:[0-9][0-9]$/ \
          && ( ($3 == "start" && $4 == "-") || (($3 == "legacy" || $3 == "open" || $3 == "close" || $3 == "drop") && $4 ~ /^S-[0-9][0-9][0-9][0-9][0-9]?[0-9]?[0-9]?[0-9]?$/) )
    ' "$f" 2>/dev/null
    return 0
}

# _seeds_state <id> → legacy | open | closed | dropped | (nothing: no such seed)
_seeds_state() {
    _seeds_events | LC_ALL=C awk -F'|' -v id="$1" '
        $4 != id { next }
        ($3 == "legacy" || $3 == "open") { if (s == "") s = $3; next }
        $3 == "close" { if (s == "legacy" || s == "open") s = "closed"; next }
        $3 == "drop"  { if (s == "legacy" || s == "open") s = "dropped"; next }
        END { print s }'
}

# _seeds_next_id → one past the highest id on record
_seeds_next_id() {
    local m
    m=$(_seeds_events | LC_ALL=C awk -F'|' '$4 ~ /^S-/ { n = substr($4, 3) + 0; if (n > m) m = n } END { print m + 0 }')
    printf 'S-%04d\n' "$(( ${m:-0} + 1 ))"
}

# _seeds_append <line> — one event, one write. A last line a killed write left
# without its end (cut text, or the NUL bytes a crash leaves) is ended first, so
# the two never run together. A ledger that cannot be read is not written: the
# next id would be counted from nothing.
_seeds_append() {
    local f
    f=$(_seeds_file)
    [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ] || return 1
    if [ -s "$f" ] && [ "$(tail -c 1 "$f" 2>/dev/null | wc -l | tr -d ' ')" = 0 ]; then
        { printf '\n' >> "$f"; } 2>/dev/null || return 1
    fi
    { printf '%s\n' "$1" >> "$f"; } 2>/dev/null
}

# _seeds_ensure — the ledger exists and can be written. It begins once: a `start`
# line, then every `## ` entry deferred-tasks.md already holds as a `legacy` seed,
# in file order. Built in a file of fixed name beside it (created exclusively, so
# not through a link) and renamed into place only when whole: a killed import
# leaves that file — the next attempt removes and writes it again — never half a
# ledger. deferred-tasks.md is read, never rewritten. Non-zero = no ledger now.
_seeds_ensure() {
    local f tmp d src
    [ -n "${MEMORY_DIR:-}" ] && [ -d "$MEMORY_DIR" ] || return 1
    f=$(_seeds_file)
    [ -L "$f" ] && return 1
    [ -f "$f" ] && return 0
    d="$MEMORY_DIR/deferred-tasks.md"
    src=/dev/null
    if [ -e "$d" ]; then
        [ -f "$d" ] && [ -r "$d" ] || return 1
        src="$d"
    fi
    tmp="$MEMORY_DIR/.seeds.log.import"
    rm -f "$tmp" 2>/dev/null
    if ! ( set -C
           LC_ALL=C awk -v ts="$(date +"%Y-%m-%d %H:%M:%S")" -v v="$(_seeds_word "${APD_VERSION:-unknown}")" '
               function clean(s) { gsub(/\r/, " ", s); gsub(/\|/, "/", s); return substr(s, 1, 500) }
               function flush() {
                   if (!have) return
                   n++
                   L[n] = sprintf("%s|v1|legacy|S-%04d|apd=%s line=%d date=%s sev=none|%s|%s", ts, n, v, hl, hd, clean(h), clean(st))
               }
               /^## / {
                   flush(); have = 1; h = substr($0, 4); hl = NR; st = ""; hd = "none"
                   if (h ~ /^\[[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\]/) hd = substr(h, 2, 10)
                   next
               }
               have && /^\*\*Status:\*\* / { st = substr($0, 13) }   # the last one: a close added below the old line
               END {
                   flush()
                   printf "%s|v1|start|-|apd=%s legacy=%d|-|\n", ts, v, n
                   for (i = 1; i <= n; i++) print L[i]
               }' "$src" > "$tmp" ) 2>/dev/null; then
        rm -f "$tmp" 2>/dev/null
        return 1
    fi
    [ -e "$f" ] && { rm -f "$tmp" 2>/dev/null; [ -f "$f" ] && [ ! -L "$f" ]; return; }
    mv -f "$tmp" "$f" 2>/dev/null || { rm -f "$tmp" 2>/dev/null; return 1; }
    return 0
}

# _seeds_open <sev> <scale> <src> <finding id> <task> <text> → the new id; nothing
# (non-zero) when the ledger could not be written
_seeds_open() {
    local id
    _seeds_ensure || return 1
    id=$(_seeds_next_id)
    _seeds_append "$(_seeds_line open "$id" "run=$(_seeds_run) sev=$1 scale=$2 src=$3 fid=$(_seeds_word "$4")" "$5" "$6")" || return 1
    printf '%s\n' "$id"
}

# _seeds_closes_ids → the seed ids the spec card names on its `**Closes:**` lines
# (a list marker before it is allowed), one per line (canonical form). Ids are
# separated by spaces or , ; ( ) [ ] / . and backticks; other words are ignored.
_seeds_closes_ids() {
    [ -f "${PIPELINE_DIR:-}/spec-card.md" ] || return 0
    LC_ALL=C awk '/^[-*+ \t]*\*\*Closes:\*\*/ { sub(/^[-*+ \t]*\*\*Closes:\*\*/, ""); gsub(/[],;()[\/.`]/, " "); for (i = 1; i <= NF; i++) print $i }' \
        "$PIPELINE_DIR/spec-card.md" 2>/dev/null \
    | while IFS= read -r _w; do _seeds_norm "$_w"; done | LC_ALL=C sort -u
}

# _seeds_closes_line → 0 when the card has a `**Closes:**` line at all
_seeds_closes_line() {
    LC_ALL=C grep -qE '^[-*+[:space:]]*\*\*Closes:\*\*' "${PIPELINE_DIR:-}/spec-card.md" 2>/dev/null
}

# At most this many ids of one card are read: each costs a pass over the ledger,
# and the reset runs inside the post-commit hook's time limit
_SEEDS_CLOSES_MAX=100

# _seeds_capped <ids> → the first _SEEDS_CLOSES_MAX of them
_seeds_capped() { printf '%s\n' "$1" | head -n "$_SEEDS_CLOSES_MAX"; }

# _seeds_spec_note — at the spec advance: a seed the card names that is not open
# gets a NOTE (advice; the step goes on)
_seeds_spec_note() {
    local ids id st n bad=""
    ids=$(_seeds_closes_ids)
    if [ -z "$ids" ]; then
        _seeds_closes_line && echo "    NOTE: the **Closes:** line names no seed id (S-0412 form) — this run will close nothing (advice only)." >&2
        return 0
    fi
    n=$(printf '%s\n' "$ids" | grep -c .)
    if [ "$n" -gt "$_SEEDS_CLOSES_MAX" ]; then
        echo "    NOTE: **Closes:** names $n seeds; only the first $_SEEDS_CLOSES_MAX are read (advice only)." >&2
        ids=$(_seeds_capped "$ids")
    fi
    _seeds_ensure || return 0
    while IFS= read -r id; do
        [ -n "$id" ] || continue
        st=$(_seeds_state "$id")
        case "$st" in legacy|open) ;; *) bad="$bad $id (${st:-no such seed})" ;; esac
    done <<EOF
$ids
EOF
    if [ -n "$bad" ]; then
        echo "    NOTE: **Closes:** names seeds that are not open:$bad — this run will not close them (advice only; apd pipeline show seeds)." >&2
    fi
    return 0
}

# _seeds_reset_close — at a reset, while the run's files are still there. The seeds
# the SIGNED card names in **Closes:** are closed when the run committed: HEAD is
# exactly one commit past the HEAD the verifier step recorded (its only parent is
# that HEAD; on an unborn one, HEAD has no parent). A merge, several commits, an
# amend or no commit at all close nothing; a single commit someone else made on
# the verified HEAD cannot be told apart (stated). Prints what it closed; never fails.
_seeds_reset_close() {
    local ids n was head parent merge via id st closed="" run task
    ids=$(_seeds_closes_ids)
    [ -n "$ids" ] || return 0
    n=$(printf '%s\n' "$ids" | grep -c .)
    if [ "$n" -gt "$_SEEDS_CLOSES_MAX" ]; then
        _audit_info seed-close-capped "named=$n read=$_SEEDS_CLOSES_MAX"
        ids=$(_seeds_capped "$ids")
    fi
    if ! _spec_card_is_signed; then
        _audit_info seed-close-unsigned "ids=$(printf '%s ' $ids)card changed after it was signed"
        return 0
    fi
    was=$(_vt_recorded_head)
    head=$(_vt_head)
    case "$head" in ''|unborn) head="" ;; esac
    if [ -z "$was" ] || [ -z "$head" ] || [ "$head" = "$was" ]; then
        _audit_info seed-close-no-commit "ids=$(printf '%s ' $ids)no commit past the verified HEAD"
        return 0
    fi
    parent=$(git -C "$PROJECT_DIR" rev-parse -q --verify 'HEAD^1^{commit}' 2>/dev/null)
    merge=$(git -C "$PROJECT_DIR" rev-parse -q --verify 'HEAD^2^{commit}' 2>/dev/null)
    if [ -n "$merge" ] || { [ "$was" = unborn ] && [ -n "$parent" ]; } || { [ "$was" != unborn ] && [ "$parent" != "$was" ]; }; then
        _audit_info seed-close-unlinked "ids=$(printf '%s ' $ids)HEAD is not one commit past the verified HEAD"
        return 0
    fi
    via=reset
    [ -n "${APD_RESET_COMMIT:-}" ] && [ "$APD_RESET_COMMIT" = "$head" ] && via=hook
    if ! _seeds_ensure; then
        echo "WARN: seed ledger cannot be written ($(_seeds_file)) — closes not recorded" >&2
        return 0
    fi
    run=$(_seeds_run); task=$(_seeds_task)
    while IFS= read -r id; do
        [ -n "$id" ] || continue
        st=$(_seeds_state "$id")
        case "$st" in
            legacy|open)
                if _seeds_append "$(_seeds_line close "$id" "run=$run commit=$(printf '%.12s' "$head") via=$via" "$task" "")"; then
                    closed="$closed $id"
                else
                    echo "WARN: seed ledger cannot be written ($(_seeds_file)) — $id not closed" >&2
                fi ;;
            *) _audit_info seed-close-skipped "id=$id state=${st:-no-such-seed}" ;;
        esac
    done <<EOF
$ids
EOF
    [ -n "$closed" ] && echo "Seeds closed:$closed"
    return 0
}

# _seeds_show [legacy] — `apd pipeline show seeds`: the stock, prospective and
# legacy apart, severities per scale (never added across scales), then the open
# seeds (or, with `legacy`, the legacy ones still open, to name them in **Closes:**)
_seeds_show() {
    local f d listed withid
    f=$(_seeds_file)
    if [ ! -f "$f" ]; then
        echo "Seed ledger: not started — it starts at the next spec advance, spinoff-finding, seed-drop or reset."
        return 0
    fi
    d="${MEMORY_DIR:-}/deferred-tasks.md"
    listed=0; withid=0
    if [ -f "$d" ]; then
        listed=$(LC_ALL=C grep -c '^## ' "$d" 2>/dev/null); listed=${listed:-0}
        withid=$(LC_ALL=C grep -cE '^## \[[0-9-]+\] S-[0-9]+ ' "$d" 2>/dev/null); withid=${withid:-0}
    fi
    _seeds_events | LC_ALL=C awk -F'|' -v mode="${1:-}" -v listed="$listed" -v withid="$withid" \
        -v total="$(LC_ALL=C grep -c . "$f" 2>/dev/null)" -v file="$f" '
        function fld(s, k,   a, i, n) { n = split(s, a, " "); for (i = 1; i <= n; i++) if (index(a[i], k "=") == 1) return substr(a[i], length(k) + 2); return "" }
        { good++ }
        $3 == "start" { if (began == "") { began = substr($1, 1, 10); bv = fld($5, "apd"); declared = fld($5, "legacy") + 0 }; next }
        $3 == "legacy" { if (!($4 in st)) { st[$4] = "legacy"; kind[$4] = "L"; nl++; order[++no] = $4; head[$4] = $6; d0[$4] = fld($5, "date") }; next }
        $3 == "open" {
            if (!($4 in st)) {
                st[$4] = "open"; kind[$4] = "P"; np++; order[++no] = $4
                sv[$4] = fld($5, "sev"); sc[$4] = fld($5, "scale"); d0[$4] = substr($1, 1, 10)
                head[$4] = $6; txt[$4] = $7
            }
            next
        }
        $3 == "close" { if (st[$4] == "legacy" || st[$4] == "open") { st[$4] = "closed"; if (fld($5, "via") == "hook") hook[kind[$4]]++ }; next }
        $3 == "drop"  { if (st[$4] == "legacy" || st[$4] == "open") st[$4] = "dropped"; next }
        END {
            for (i = 1; i <= no; i++) { id = order[i]; c[kind[id], st[id]]++ }
            printf "Seed ledger: %s (began %s, APD %s)\n", file, began, bv
            printf "Prospective (since the ledger began): opened %d, closed by a commit %d (%d via the post-commit hook), dropped %d, open %d\n", \
                np, c["P","closed"], hook["P"], c["P","dropped"], c["P","open"]
            for (i = 1; i <= no; i++) { id = order[i]; if (kind[id] == "P" && st[id] == "open") o[sc[id], sv[id]]++ }
            printf "  open, critical/important/minor:      critical %d, important %d, minor %d\n", o["cim","critical"], o["cim","important"], o["cim","minor"]
            printf "  open, critical/high/medium/low (Codex code reviewer): critical %d, high %d, medium %d, low %d\n", o["chml","critical"], o["chml","high"], o["chml","medium"], o["chml","low"]
            if (o["unknown","critical"] > 0) printf "  open, critical with the scale not known: %d\n", o["unknown","critical"]
            printf "Legacy (imported from deferred-tasks.md; severity not recorded): %d — closed by a commit %d, dropped %d, still listed %d\n", \
                nl, c["L","closed"], c["L","dropped"], c["L","legacy"]
            if (nl != declared) printf "WARN: the ledger declares %d legacy entries and holds %d\n", declared, nl
            hand = listed - nl - withid
            if (hand > 0) printf "Not in the ledger: %d entries of deferred-tasks.md written without spinoff-finding since the ledger began\n", hand
            if (total - good > 0) printf "Skipped: %d malformed line(s)\n", total - good
            if (mode == "legacy") {
                printf "\nLegacy seeds still listed:\n"
                for (i = 1; i <= no; i++) { id = order[i]; if (kind[id] == "L" && st[id] == "legacy") printf "  %s  %s  %s\n", id, d0[id], substr(head[id], 1, 110) }
            } else {
                printf "\nOpen seeds:\n"
                for (i = 1; i <= no; i++) { id = order[i]; if (kind[id] == "P" && st[id] == "open") printf "  %s  %s/%s  %s  %s — %s\n", id, sv[id], sc[id], d0[id], substr(head[id], 1, 50), substr(txt[id], 1, 70) }
            }
        }'
    return 0
}
