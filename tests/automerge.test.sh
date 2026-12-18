#!/usr/bin/env bash
# automerge.sh end to end against a stub `gh` that serves canned GitHub answers and records every write.
set -u
. "$(dirname "$0")/lib.sh"
: "${KW_REPO:?run through tests/run.sh}"
W="$(mktemp -d "${TMPDIR:-/tmp}/automerge-test.XXXXXX")"
mkdir "$W/bin"
SHA="$(printf 'a%.0s' $(seq 1 40))"
export STUB_DIR="$W" STUB_SHA="$SHA"

cat > "$W/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "gh $*" >> "$STUB_DIR/calls"
case "$*" in
  *"pr comment"*) a="$*"; f="${a#*--body-file }"; cat "${f%% *}" > "$STUB_DIR/comment.txt"; exit 0 ;;
  *"pr merge"*|*"workflow run"*|*"update-branch"*) exit 0 ;;
  *"pr view"*) echo "m3rg3m3rg3" ;;
  *"/files"*) cat "$STUB_DIR/files.jsonl" ;;
  *"/check-runs"*) printf '%s\n' '{"id":1,"name":"Validators","status":"completed","conclusion":"success"}' '{"id":2,"name":"Lint","status":"completed","conclusion":"success"}' ;;
  *"/compare/"*) echo "${STUB_BEHIND:-0}" ;;
  *"/pulls/"*) cat "$STUB_DIR/pr.json" ;;
esac
STUB
chmod +x "$W/bin/gh"
PATH="$W/bin:$PATH"

pr_json() { # labels-json
  printf '{"state":"open","merged":false,"draft":false,"mergeable_state":"clean","changed_files":1,"labels":%s,"head":{"sha":"%s","repo":{"full_name":"o/r"}},"base":{"ref":"main","repo":{"full_name":"o/r"}}}' "$1" "$SHA" > "$W/pr.json"
}
files() { printf '{"path":"%s","added":3,"deleted":1}\n' "$1" > "$W/files.jsonl"; }
run() { ( cd "$KW_REPO" && RAILS_CONF="$W/rails.conf" bash scripts/automerge.sh --pr 7 --sha "$SHA" --repo o/r "$@" 2>&1 ); }
calls() { cat "$W/calls" 2>/dev/null; }
fresh() { : > "$W/calls"; }

echo "automerge.sh"
sed 's/^mode .*/mode observe/' "$KW_REPO/.keepwright/rails.conf" > "$W/rails.conf"
pr_json '[]'; files src/app.ts; fresh
OUT="$(run)"
has "observe mode says what it would do" "observe: would merge PR #7 (express track)" "$OUT"
case "$(calls)" in *"pr merge"*) bad "observe mode must not merge" "$(calls)" ;; *) ok "observe mode did not merge" ;; esac

sed 's/^mode .*/mode enforce/' "$KW_REPO/.keepwright/rails.conf" > "$W/rails.conf"
fresh; OUT="$(run)"
has "enforce mode merges" "merged (squash" "$OUT"
has "tied to the tested SHA" "--match-head-commit $SHA" "$(calls)"
case "$(calls)" in *"pr comment"*) bad "an express merge sends no gold notice" "$(calls)" ;; *) ok "an express merge sends no gold notice" ;; esac

files src/auth/login.ts; fresh; OUT="$(run)"
has "gold merges on green CI without a label" "action=merge rail=gold" "$OUT"
has "and posts the after-merge notice with the rollback command" "pr comment 7" "$(calls)"
has "the notice carries the deploy rollback" "bash scripts/deploy.sh --rollback" "$(cat "$W/comment.txt")"
has "and the revert of the merge commit" "git revert m3rg3m3rg3" "$(cat "$W/comment.txt")"

files db/migrations/0042_add.sql; fresh; OUT="$(run)"
has "a migration waits for its proof label" "migration-ok" "$OUT"
case "$(calls)" in *"pr merge"*) bad "a migration without the label must not merge" "$(calls)" ;; *) ok "a migration without the label did not merge" ;; esac
pr_json '[{"name":"migration-ok"}]'; fresh; OUT="$(run)"
has "with the label it merges" "merged (squash" "$OUT"

pr_json '[{"name":"hold"}]'; files src/app.ts; fresh; OUT="$(run)"
has "hold keeps it" "action=skip" "$OUT"

pr_json '[]'; fresh; OUT="$(DEPLOY_WORKFLOW=deploy-main.yml run)"
has "without a PAT it dispatches the deploy workflow after the merge" "workflow run deploy-main.yml" "$(calls)"
fresh; OUT="$(AUTOMERGE_TOKEN=x DEPLOY_WORKFLOW=deploy-main.yml run)"
case "$(calls)" in *"workflow run"*) bad "with a PAT the push triggers the deploy: no dispatch" "$(calls)" ;; *) ok "with a PAT the push triggers the deploy: no dispatch" ;; esac

fresh; OUT="$(STUB_BEHIND=2 run)"
has "behind and without a PAT: a warning, no update" "no AUTOMERGE_TOKEN" "$OUT"
fresh; OUT="$(STUB_BEHIND=2 AUTOMERGE_TOKEN=x run)"
has "behind with a PAT: updates the branch tied to the head" "expected_head_sha=$SHA" "$(calls)"

fresh; OUT="$(AUTOMERGE_OFF=1 run)"
has "the kill switch decides nothing" "kill switch" "$OUT"
eq "and reads nothing from GitHub" "" "$(calls)"
( cd "$KW_REPO" && bash scripts/automerge.sh --pr x --sha "$SHA" --repo o/r >/dev/null 2>&1 ); eq "a bad PR number exits 2" 2 "$?"
finish automerge
