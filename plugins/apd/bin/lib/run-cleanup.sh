#!/bin/bash
# run-cleanup.sh — the cleanup the orchestrator owes at the end of a run.
#
# A run leaves copies of the tree, test databases, containers with anonymous
# volumes and background processes behind; they pile up over the cycles until
# the disk or the memory is full. Only the session that created them knows
# which are its own — other sessions work on the same machine — so APD deletes
# nothing here: it tells the orchestrator, at the moment the run ends, what to
# remove and what never to touch.
#
#   _rc_cleanup_text → the instruction as one paragraph.

_rc_cleanup_text() {
    printf '%s' "APD: the run is over - release everything it used BEFORE you report it finished or start the next task. (1) Stop every process you or your agents started: background commands, servers, watchers, tail -f, test runners (by their task id or PID). (2) Remove every container and database they created, with its volumes: docker rm -f -v <name>; named volumes and networks of the run too. (3) Delete their temporary files: this session's scratchpad contents and the directories they made elsewhere (mktemp, TMPDIR). Keep only what the user asked to keep or what is still to be read. (4) Check that they are gone, and say in one line what was released and what could not be. Only what THIS run created: other sessions and the user have their own containers, processes and files. No docker prune, no pkill or rm by a general name; if you cannot tell whose it is, leave it and name it to the user."
}
