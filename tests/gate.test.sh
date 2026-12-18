#!/usr/bin/env bash
# The merge decision. Ports the cases of the Central's automerge-portao.test.ts to the keepwright gate.
set -u
. "$(dirname "$0")/lib.sh"
: "${KW_REPO:?run through tests/run.sh}"
A="$(printf 'a%.0s' $(seq 1 40))"; B="$(printf 'b%.0s' $(seq 1 40))"
green() { printf '{"id":%s,"name":"%s","status":"completed","conclusion":"success"}' "$1" "$2"; }
BASE="{\"open\":true,\"draft\":false,\"fork\":false,\"labels\":[],\"files\":[{\"path\":\"src/example.ts\",\"added\":10,\"deleted\":10}],
\"head_sha\":\"$A\",\"tested_sha\":\"$A\",\"merge_state\":\"clean\",\"behind_by\":0,\"own_checks\":[\"Auto-merge\"],
\"checks\":[$(green 1 'Type check'),$(green 2 Lint),$(green 3 Validators),$(green 4 Tests)]}"
gate() { printf '%s' "$BASE" | jq -c ". + $1" | bash "$KW_REPO/scripts/automerge-gate.sh" --config "$KW_REPO/.keepwright/rails.conf"; }
field() { printf '%s\n' "$2" | sed -n "s/^$1=//p"; }
act() { field action "$(gate "$1")"; }
expect() { eq "$1" "$3" "$(act "$2")"; }
RUNNING='{"id":9,"name":"Auto-merge","status":"in_progress","conclusion":null}'
CHECKS_ALL="[$(green 1 'Type check'),$(green 2 Lint),$(green 3 Validators)"

echo "automerge-gate.sh: merges"
expect "green CI, CLEAN, same SHA, up to date: merge" '{}' merge
expect "the merge job itself in progress does not count as a pending check" "{\"checks\":$CHECKS_ALL,$RUNNING]}" merge
expect "UNSTABLE caused only by the merge job itself (real case, PR 1375): merge" "{\"merge_state\":\"unstable\",\"checks\":$CHECKS_ALL,$RUNNING]}" merge
expect "an old cancelled check replaced by a green one with a higher id (body edited)" "{\"checks\":[{\"id\":1,\"name\":\"Validators\",\"status\":\"completed\",\"conclusion\":\"cancelled\"},$(green 7 Validators),$(green 2 Lint)]}" merge
expect "gold with no label merges on green CI (the notice is the review)" '{"files":[{"path":"src/auth/login.ts","added":3,"deleted":1}]}' merge
expect "a workflow change merges on green CI" '{"files":[{"path":".github/workflows/ci.yml","added":3,"deleted":1}]}' merge
expect "a migration WITH the proof label merges" '{"files":[{"path":"db/migrations/0042_x.sql","added":9,"deleted":0}],"labels":["migration-ok"]}' merge
expect "skipped and neutral checks count as green" "{\"checks\":$CHECKS_ALL,{\"id\":8,\"name\":\"extra\",\"status\":\"completed\",\"conclusion\":\"skipped\"},{\"id\":10,\"name\":\"n\",\"status\":\"completed\",\"conclusion\":\"neutral\"}]}" merge
OUT="$(gate '{"files":[{"path":"a.ts","added":900,"deleted":0},{"path":"b.ts","added":1,"deleted":0},{"path":"c.ts","added":1,"deleted":0},{"path":"d.ts","added":1,"deleted":0}]}')"
eq "a big PR with no risk path merges on the standard rail" "merge standard" "$(field action "$OUT") $(field rail "$OUT")"
eq "the gold merge asks for the after-merge notice" 1 "$(field needs_notice "$(gate '{"files":[{"path":"src/auth/login.ts","added":1,"deleted":0}]}')")"
eq "the express merge does not" 0 "$(field needs_notice "$(gate '{}')")"

echo "automerge-gate.sh: does not merge"
expect "draft" '{"draft":true}' skip
expect "hold label" '{"labels":["hold"]}' skip
expect "hold beats the proof label" '{"files":[{"path":"db/migrations/1.sql","added":1,"deleted":0}],"labels":["migration-ok","hold"]}' skip
OUT="$(gate '{"files":[{"path":"db/migrations/0042_x.sql","added":9,"deleted":0},{"path":"a.ts","added":1,"deleted":0}]}')"
eq "a migration with no proof label waits" "skip gold" "$(field action "$OUT") $(field rail "$OUT")"
has "the reason names the label" "migration-ok" "$(field reason "$OUT")"
expect "closed or already merged" '{"open":false}' skip
expect "fork PR" '{"fork":true}' skip
expect "head different from the tested SHA" "{\"head_sha\":\"$B\"}" skip
expect "no check at all" '{"checks":[]}' skip
expect "only the merge job's own check exists" "{\"checks\":[$RUNNING]}" skip
expect "pending check" "{\"checks\":[$(green 1 'Type check'),{\"id\":3,\"name\":\"Lint\",\"status\":\"in_progress\",\"conclusion\":null},$(green 4 Validators)]}" skip
expect "failed check" "{\"checks\":[{\"id\":3,\"name\":\"Lint\",\"status\":\"completed\",\"conclusion\":\"failure\"},$(green 4 Validators)]}" skip
expect "the required check is missing even with the others green" "{\"checks\":[$(green 1 'Type check'),$(green 2 Lint)]}" skip
expect "UNSTABLE with a failing check from someone else keeps skipping" "{\"merge_state\":\"unstable\",\"checks\":$CHECKS_ALL,{\"id\":9,\"name\":\"scan\",\"status\":\"completed\",\"conclusion\":\"failure\"}]}" skip
for s in dirty blocked unknown draft has_hooks; do expect "mergeable_state $s" "{\"merge_state\":\"$s\"}" skip; done
expect "unknown distance to the base" '{"behind_by":null}' skip
expect "BEHIND with no commit behind is an inconsistent read" '{"merge_state":"behind","behind_by":0}' skip
expect "empty file list cannot be classified" '{"files":[]}' skip

echo "automerge-gate.sh: behind the base"
expect "CLEAN but behind: update the branch instead of merging" '{"behind_by":3}' update
expect "BEHIND and behind: update" '{"merge_state":"behind","behind_by":1}' update
expect "behind but the CI is red: no update" "{\"behind_by\":2,\"checks\":[{\"id\":3,\"name\":\"Lint\",\"status\":\"completed\",\"conclusion\":\"failure\"},$(green 4 Validators)]}" skip
expect "behind but on hold: no update" '{"behind_by":2,"labels":["hold"]}' skip
expect "behind but draft: no update" '{"behind_by":2,"draft":true}' skip
expect "behind with a conflict: no update" '{"behind_by":2,"merge_state":"dirty"}' skip

echo "automerge-gate.sh: policy comes from the config"
CFG="$(mktemp "${TMPDIR:-/tmp}/gate-cfg.XXXXXX")"
sed -e 's/^hold_label .*/hold_label segurar/' -e 's/^proof_label .*/proof_label prova-ok/' -e 's/^required_check .*/required_check Tests/' "$KW_REPO/.keepwright/rails.conf" > "$CFG"
G2() { printf '%s' "$BASE" | jq -c ". + $1" | bash "$KW_REPO/scripts/automerge-gate.sh" --config "$CFG"; }
eq "renamed hold label is honored" skip "$(field action "$(G2 '{"labels":["segurar"]}')")"
eq "the old hold label no longer holds" merge "$(field action "$(G2 '{"labels":["hold"]}')")"
eq "renamed required check is enforced" skip "$(field action "$(G2 "{\"checks\":[$(green 1 Validators)]}")")"
printf 'not json' | bash "$KW_REPO/scripts/automerge-gate.sh" --config "$CFG" >/dev/null 2>&1; eq "garbage on stdin exits 1" 1 "$?"
finish gate
