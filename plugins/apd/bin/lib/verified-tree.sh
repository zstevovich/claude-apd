#!/bin/bash
# verified-tree.sh — which working tree did the verifier step pass, and a way to
# run a command that must answer before a hook's time limit.
#
# Sourced by pipeline-advance (records the tree at the verifier step), guard-git
# (reads the record before a signed commit) and pipeline-post-commit (reads the
# recorded HEAD). Needs PROJECT_DIR, PIPELINE_DIR.
#
# Why: guard-git runs the project's verification inside a PreToolUse hook. Claude
# Code CANCELS a hook that passes its time limit and then RUNS the call, so a
# verification slower than the limit meant the commit went through unjudged. The
# record lets the guard see that the tree is the one the verifier step already
# verified, and the bounded runner lets it refuse — instead of being cancelled —
# when it is not and the verification does not fit.
#
# Nothing here WRITES the verified-tree record: the one writer is the verifier
# step, and it signs it the way the step flags are signed (validate-agent), so a
# record written by hand is refused like a hand-written `verifier.done`.
#
# v8.1.3: also sourced by track-agent, which records the tree the adversarial
# pass STARTED on (`adversarial-tree.done`, signed the same way) in a run whose
# spec froze SUPERVISION_WHEN=after-change; the verifier compares it with the
# tree it sees to decide whether the supervisor is owed.

_vt_file() { printf '%s' "$PIPELINE_DIR/verified-tree.done"; }

_vt_validator() {
    local os arch
    os=$(uname -s | tr '[:upper:]' '[:lower:]'); arch=$(uname -m)
    [ "$arch" = "x86_64" ] && arch="amd64"
    [ "$arch" = "aarch64" ] && arch="arm64"
    printf '%s' "${APD_PLUGIN_ROOT}/bin/compiled/validate-agent-${os}-${arch}"
}

# _vt_step_ok <step> — the record <step>.done carries its signature. Where the
# validator does not exist the step flags are unsigned too, and the record is
# taken as it is.
_vt_step_ok() {
    local v; v=$(_vt_validator)
    [ -f "$PIPELINE_DIR/$1.done" ] || return 1
    [ -x "$v" ] || return 0
    "$v" verify -step "$1" -pipeline-dir "$PIPELINE_DIR" >/dev/null 2>&1
}
_vt_record_ok() { _vt_step_ok verified-tree; }

# What the framework itself writes between the verifier step and the commit
# (pipeline state, logs, the shortcut) — the list the reviewed scope leaves out.
# With these in, a project that tracks its memory directory would never match
# its own record.
_VT_FRAMEWORK=".apd/pipeline .apd/memory .apd/lessons.md .apd/.pending-reload .claude/memory .claude/bin .claude/rules/workflow.md .claude/agents/*.bak.* .claude/settings.local.json .agents"

# _vt_head → the commit HEAD names, `unborn` before the first commit, empty
# outside a git work tree.
_vt_head() {
    command -v git >/dev/null 2>&1 || return 0
    git -C "$PROJECT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0
    git -C "$PROJECT_DIR" rev-parse -q --verify 'HEAD^{commit}' 2>/dev/null || printf 'unborn\n'
}

# _vt_fingerprint [path…] → `<HEAD>.<tree>`: the tree git itself would write for the
# project's working files as they are now — content, file modes, links, deleted
# and new files, the commit a submodule or a nested repository stands on.
# Staging changes nothing. Computed in a copy of the index with a throwaway
# object directory, so neither the repository's index nor its objects are
# touched. Prints nothing when it cannot be computed (no git, not a work tree,
# git refuses to add something).
_vt_fingerprint() {
    local head tmp tree
    head=$(_vt_head)
    [ -n "$head" ] || return 0
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/apd-vt.$$.XXXXXX" 2>/dev/null) || return 0
    tree=$(
        cd "$PROJECT_DIR" 2>/dev/null || exit 0
        idx=$(git rev-parse --git-path index 2>/dev/null)
        obj=$(git rev-parse --git-path objects 2>/dev/null)
        case "$obj" in (/*) ;; (*) obj="$PWD/$obj" ;; esac   # `(pattern)`: bash 3.2 reads a bare `)` here as the end of the substitution
        # -p: with a newer time on the copy git would trust the sizes and times it
        # holds and miss a same-size edit made in the second the index was written
        [ -f "$idx" ] && cp -p "$idx" "$tmp/index" 2>/dev/null
        # the repository's objects as an alternate, named in a file: the
        # environment variable is a `:`-separated list and breaks on a path with one
        mkdir -p "$tmp/objects/info" 2>/dev/null || exit 0
        printf '%s\n' "$obj" > "$tmp/objects/info/alternates" || exit 0
        export GIT_INDEX_FILE="$tmp/index" GIT_OBJECT_DIRECTORY="$tmp/objects"
        # a file marked assume-unchanged or skip-worktree is not read by `git add`;
        # in this copy every file is read
        if git ls-files -v 2>/dev/null | grep -q '^[a-zS] '; then
            # one call per bit: given together, git clears only the first
            git ls-files -z 2>/dev/null | git update-index -z --no-assume-unchanged --stdin >/dev/null 2>&1 || exit 0
            git ls-files -z 2>/dev/null | git update-index -z --no-skip-worktree --stdin >/dev/null 2>&1 || exit 0
        fi
        git add -A -- . >/dev/null 2>&1 || exit 0
        # shellcheck disable=SC2086
        git rm -r -q --cached --ignore-unmatch -- $_VT_FRAMEWORK "$@" >/dev/null 2>&1
        git write-tree 2>/dev/null
    )
    rm -rf "$tmp" 2>/dev/null
    [ -n "$tree" ] && printf '%s.%s\n' "$head" "$tree"
    return 0
}

# _vt_script_id <file> → what identifies the verification script that ran: the
# guard skips its own run only when the script it would run is that same one.
_vt_script_id() { printf 's%s' "$(cksum < "$1" 2>/dev/null | tr -s ' \t' '-')"; }   # never empty: an absent record has no id to equal

# The record's first line is `<epoch>|<time>|<HEAD>.<tree>|<script id>`; the tree
# is empty when the step verified nothing it can vouch for.
_vt_recorded_fp()     { [ -f "$(_vt_file)" ] && head -1 "$(_vt_file)" 2>/dev/null | awk -F'|' '{ print $3 }'; }
_vt_recorded_script() { [ -f "$(_vt_file)" ] && head -1 "$(_vt_file)" 2>/dev/null | awk -F'|' '{ print $4 }'; }
_vt_recorded_head()   { _vt_recorded_fp | awk -F. 'NF == 2 { print $1 }'; }

# v8.1.3 — what the adversarial pass started on. `adversarial-tree.done`:
# `<epoch>|<time>|<HEAD>.<tree>.<index>.<digest>` + the validator's signature
# line. Written once per run (spec re-advance and reset remove every `*.done`),
# never over an existing record; nothing is written when it cannot be measured
# before the deadline (seconds of the caller's shell, by default 2: track-agent
# runs in a SubagentStart hook with a 3 s limit) — no record means the
# supervisor is owed.
_vt_adv_file() { printf '%s' "$PIPELINE_DIR/adversarial-tree.done"; }

# Left out of this comparison beside _VT_FRAMEWORK: agent memory. Reviewers
# write their own memory while they run, and where git does not ignore it (one
# of nine local projects) that alone would change the tree; it is not what the
# supervisor reviews. The commit gate's tree (verified-tree.done) keeps it.
_VT_ADV_OUT=".claude/agent-memory .claude/agent-memory-local"

# _vt_index_tree [path…] → the tree of the index AS STAGED (no `git add`):
# what `git commit` takes. Same temporary copy and object directory as
# _vt_fingerprint; empty when git cannot write it (an unmerged entry).
_vt_index_tree() {
    local tmp tree
    [ -n "$(_vt_head)" ] || return 0
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/apd-vt.$$.XXXXXX" 2>/dev/null) || return 0
    tree=$(
        cd "$PROJECT_DIR" 2>/dev/null || exit 0
        idx=$(git rev-parse --git-path index 2>/dev/null)
        obj=$(git rev-parse --git-path objects 2>/dev/null)
        case "$obj" in (/*) ;; (*) obj="$PWD/$obj" ;; esac
        if [ -f "$idx" ]; then cp -p "$idx" "$tmp/index" 2>/dev/null || exit 0; fi
        mkdir -p "$tmp/objects/info" 2>/dev/null || exit 0
        printf '%s\n' "$obj" > "$tmp/objects/info/alternates" || exit 0
        export GIT_INDEX_FILE="$tmp/index" GIT_OBJECT_DIRECTORY="$tmp/objects"
        # shellcheck disable=SC2086
        git rm -r -q --cached --ignore-unmatch -- $_VT_FRAMEWORK "$@" >/dev/null 2>&1
        git write-tree 2>/dev/null
    )
    rm -rf "$tmp" 2>/dev/null
    printf '%s' "$tree"
}

# _vt_nested <dir> → `<HEAD> <tree> <staged>` of a repository nested in the
# project, measured WITHOUT running git under that repository's configuration:
# a builder can write it, and a core.fsmonitor hook or a clean filter there
# would run with the rights of the hook and the verifier (v8.1.3 security
# review). A throwaway repository read under no configuration at all — not the
# nested one's, not the user's, not the system's — adds the nested files to an
# empty index (none of its stat data is trusted), records the nested
# repository as a gitlink the way git records one (its HEAD), and reads the
# nested index as data (`ls-files -s`); an index that is not a regular file is
# not opened. A .git file is read as git reads it (read_gitfile_gently: "gitdir: "
# at the first byte, trailing CR and LF removed, a relative path taken from this
# directory) — reading it another way measured another index than the one git
# commits from (a CR LF ending hid a staged change; second security review) —
# and its content is part of the record. Fails when any of it cannot be
# measured, and for a .git file holding a NUL byte (git stops the path there,
# the shell would not).
_vt_nested() {
    local d="$1" tmp out
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/apd-vt.$$.XXXXXX" 2>/dev/null) || return 1
    out=$(
        unset GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_SYSTEM
        export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.fsmonitor GIT_CONFIG_VALUE_0=false
        git init -q --template= "$tmp/w" >/dev/null 2>&1 || exit 1
        export GIT_DIR="$tmp/w/.git"
        nl=$'\n' cr=$'\r'
        if [ -d "$d/.git" ]; then gi="$d/.git/index"; raw=dir
        elif [ -f "$d/.git" ]; then
            LC_ALL=C tr -d '\000' < "$d/.git" 2>/dev/null | cmp -s - "$d/.git" || exit 1
            g=$(cat "$d/.git" 2>/dev/null; printf x); g=${g%x}
            case "$g" in ("gitdir: "*) g=${g#gitdir: } ;; (*) exit 1 ;; esac
            while :; do case "$g" in (*"$nl"|*"$cr") g=${g%?} ;; (*) break ;; esac; done
            [ -n "$g" ] || exit 1
            case "$g" in (/*) ;; (*) g="$d/$g" ;; esac
            gi="$g/index"
            raw=$(cksum < "$d/.git" 2>/dev/null) && [ -n "$raw" ] || exit 1
        else exit 1; fi
        if [ -e "$gi" ] && [ ! -f "$gi" ]; then exit 1; fi
        cd "$d" 2>/dev/null || exit 1
        GIT_WORK_TREE="$d" GIT_INDEX_FILE="$tmp/i1" git add -A -- . >/dev/null 2>&1 || exit 1
        tree=$(GIT_WORK_TREE="$d" GIT_INDEX_FILE="$tmp/i1" git write-tree 2>/dev/null) && [ -n "$tree" ] || exit 1
        cd "${d%/*}" 2>/dev/null || exit 1
        GIT_WORK_TREE="${d%/*}" GIT_INDEX_FILE="$tmp/i2" git add -f -- "${d##*/}" >/dev/null 2>&1
        hd=$(GIT_INDEX_FILE="$tmp/i2" git ls-files -s 2>/dev/null | git hash-object --stdin 2>/dev/null)
        st=$(GIT_INDEX_FILE="$gi" git ls-files -s 2>/dev/null) || exit 1
        st=$(printf '%s' "$st" | git hash-object --stdin 2>/dev/null)
        [ -n "$hd" ] && [ -n "$st" ] || exit 1
        printf '%s %s %s %s\n' "$hd" "$tree" "$st" "$raw"
    )
    rm -rf "$tmp" 2>/dev/null
    [ -n "$out" ] || return 1
    printf '%s\n' "$out"
}

# _vt_adv_rest → what else decides what a commit carries or what git sees:
# the stash ref; the ignore sources outside the tree (.git/info/exclude, core.excludesFile, the global ignore file; sparse
# checkout needs no line: with a file outside its list `git add -A` fails, so
# the measurement is empty and the supervisor owed); and every nested
# repository within three levels outside .git/.claude/.apd (_vt_nested —
# efiskalizacija's plugins/ is ignored and holds two). Fails when a nested
# repository cannot be measured.
_vt_adv_rest() {
    local f g n nr
    cd "$PROJECT_DIR" 2>/dev/null || return 1
    git rev-parse --git-dir >/dev/null 2>&1 || return 1
    printf 'stash %s\n' "$(git rev-parse -q --verify refs/stash 2>/dev/null)"
    # --git-path: in a linked worktree git reads the common directory's exclude
    # file, not one under .git/worktrees/<name> (audit pass 2, W1)
    for f in "$(git rev-parse --git-path info/exclude 2>/dev/null)" "$(git config --path --get core.excludesFile 2>/dev/null)" "${XDG_CONFIG_HOME:-$HOME/.config}/git/ignore"; do
        [ -n "$f" ] || continue
        if [ -f "$f" ]; then printf 'file %s %s\n' "$f" "$(cksum < "$f" 2>/dev/null)"; else printf 'file %s -\n' "$f"; fi
    done
    while IFS= read -r g; do
        n=${g%/.git}; n=${n#./}
        nr=$(_vt_nested "$PROJECT_DIR/$n") || return 1
        printf 'nested %s %s\n' "$n" "$nr"
    done < <(find . -maxdepth 3 \( -path ./.git -o -path ./.claude -o -path ./.apd \) -prune -o -name .git -print 2>/dev/null | LC_ALL=C sort)
    return 0
}

# _vt_adv_fingerprint → `<HEAD>.<tree>.<index>.<digest>`: the working tree as
# _vt_fingerprint measures it (agent memory also left out), the index as staged,
# and a digest of _vt_adv_rest. Git's location variables are dropped first, so a
# prefix on the command that runs the verifier cannot point the measurement at
# another repository or index. Its configuration variables are KEPT — the
# measurement reads what the user's git reads (dropping an exported
# GIT_CONFIG_GLOBAL measured another file; audit pass 2, N1) — except two
# (second security review): GIT_CONFIG_PARAMETERS, which git ranks above
# GIT_CONFIG_COUNT, so a value there would beat the settings forced below; and
# GIT_CONFIG, which sends `git config` to another file, so the list of filters
# to switch off would come out empty. The configuration
# itself is not part of the record: every setting found that changes what
# `git add -A` sees is set below for the measurement, and nothing is measured
# when the project is not inside the work tree git reports (core.worktree
# pointed at a copy of the tree as it was would otherwise be measured).
# Then what lets git leave a file unread, or hash something other than the
# file, is set off for every git call here (appended to any GIT_CONFIG_COUNT
# entries), whatever the configuration says: a core.fsmonitor hook answering
# "nothing changed", relaxed stat checks (core.trustctime, core.checkStat), an
# ignored exec bit (core.fileMode), and every clean filter (emptied, not
# required) — every file is read as it is, as _vt_fingerprint already does for
# assume-unchanged (audit pass 2, V1/V3: set up before the adversarial start and
# undone after the verifier, each hid a builder's change). Empty when any part
# cannot be measured.
_vt_adv_fingerprint() {
    (
        unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
              GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CEILING_DIRECTORIES \
              GIT_NAMESPACE GIT_DISCOVERY_ACROSS_FILESYSTEM
        unset GIT_CONFIG_PARAMETERS
        unset GIT_CONFIG
        n=${GIT_CONFIG_COUNT:-0}; case "$n" in (''|*[!0-9]*) n=0 ;; esac
        # git reads the count in base 10; the shell's arithmetic would read a
        # leading zero as octal and wrap past 2^63, and the settings below would
        # land under keys git never reads (third security review): the count is
        # made decimal, and one of ten digits or more (git refuses it or needs a
        # billion entries) measures nothing
        while :; do case "$n" in (0?*) n=${n#0} ;; (*) break ;; esac; done
        case "$n" in (??????????*) exit 0 ;; esac
        set -- core.fsmonitor false core.fileMode true core.trustctime true core.checkStat default
        while IFS= read -r k; do
            set -- "$@" "$k.clean" "" "$k.process" "" "$k.required" false
        done < <(git -C "$PROJECT_DIR" config --name-only --get-regexp '^filter\..*\.(clean|smudge|process|required)$' 2>/dev/null | sed 's/\.[^.]*$//' | LC_ALL=C sort -u)
        while [ "$#" -gt 1 ]; do
            export "GIT_CONFIG_KEY_$n=$1" "GIT_CONFIG_VALUE_$n=$2"; n=$((n + 1)); shift 2
        done
        export "GIT_CONFIG_COUNT=$n"
        top=$(cd "$PROJECT_DIR" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null) || exit 0
        top=$(cd "$top" 2>/dev/null && pwd -P) || exit 0
        pd=$(cd "$PROJECT_DIR" 2>/dev/null && pwd -P) || exit 0
        case "$pd/" in ("$top"/*) ;; (*) exit 0 ;; esac
        # shellcheck disable=SC2086
        main=$(_vt_fingerprint $_VT_ADV_OUT); [ -n "$main" ] || exit 0
        # shellcheck disable=SC2086
        ix=$(_vt_index_tree $_VT_ADV_OUT); [ -n "$ix" ] || exit 0
        rest=$(_vt_adv_rest) || exit 0
        dg=$(printf '%s' "$rest" | git hash-object --stdin 2>/dev/null); [ -n "$dg" ] || exit 0
        printf '%s.%s.%s\n' "$main" "$ix" "$dg"
    )
}

# _vt_adv_snapshot [deadline] — writes and signs the record once. The measuring
# runs in a directory of its own (TMPDIR for it) that is removed afterwards,
# also when the measuring was killed at the deadline.
_vt_adv_snapshot() {
    local base fp v
    [ -e "$(_vt_adv_file)" ] && return 0
    base=$(mktemp -d "${TMPDIR:-/tmp}/apd-at.XXXXXX" 2>/dev/null) || return 0
    TMPDIR="$base" _vt_bounded "${1:-2}" "$base/out" _vt_adv_fingerprint >/dev/null 2>&1
    fp=$(head -1 "$base/out" 2>/dev/null)
    rm -rf "$base" 2>/dev/null
    case "$fp" in (?*.?*.?*.?*) ;; (*) return 0 ;; esac
    v=$(_vt_validator)
    if [ -x "$v" ]; then
        "$v" advance -step adversarial-tree -task "$fp" -pipeline-dir "$PIPELINE_DIR" >/dev/null 2>&1
    else
        printf '%s|%s|%s\n' "$(date +%s)" "$(date '+%Y-%m-%d %H:%M:%S')" "$fp" > "$(_vt_adv_file)"
    fi
    return 0
}
_vt_adv_recorded() { [ -f "$(_vt_adv_file)" ] && head -1 "$(_vt_adv_file)" 2>/dev/null | awk -F'|' '{ print $3 }'; }

# _vt_bounded <deadline> <output file> <command…> — runs the command in its own
# process group with stdout and stderr in the file, and returns its exit status,
# or 124 once the shell's SECONDS reaches the deadline; the whole group is then
# killed. The output goes to a file and not to the caller's stderr because a
# survivor holding the hook's pipe would keep the hook waiting past its limit.
_vt_bounded() {
    local deadline="$1" out="$2" pid rc
    shift 2
    set -m
    ( "$@" ) > "$out" 2>&1 < /dev/null &
    pid=$!
    set +m
    while kill -0 "$pid" 2>/dev/null; do
        if [ "$SECONDS" -ge "$deadline" ]; then
            kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null
            sleep 0.2 2>/dev/null || sleep 1
            kill -KILL -- "-$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null
            { wait "$pid"; } 2>/dev/null
            return 124
        fi
        sleep 0.1 2>/dev/null || sleep 1
    done
    { wait "$pid"; rc=$?; } 2>/dev/null
    return "$rc"
}
