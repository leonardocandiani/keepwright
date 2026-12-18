#!/usr/bin/env bash
# deploy.sh and deploy-watch.sh against a real bare remote and stub hooks that only record their calls.
set -u
. "$(dirname "$0")/lib.sh"
: "${KW_REPO:?run through tests/run.sh}"
W="$(mktemp -d "${TMPDIR:-/tmp}/deploy-test.XXXXXX")"
# TEST_HEALTH lists the SHAs whose health proof fails; TEST_CURRENT is what hook_install put in place last.
export TEST_CALLS="$W/calls" TEST_HEALTH="$W/bad-shas" TEST_CURRENT="$W/current" TEST_STATE="$W/state"
: > "$TEST_CALLS"; : > "$TEST_HEALTH"

git init -q --bare "$W/origin.git" && git -C "$W/origin.git" symbolic-ref HEAD refs/heads/main
git init -q "$W/seed" && cd "$W/seed" || exit 1
git config user.email t@example.com; git config user.name t
mkdir -p scripts .keepwright web api docs
cp "$KW_REPO"/scripts/deploy.sh "$KW_REPO"/scripts/deploy-watch.sh scripts/
cat > .keepwright/deploy.conf.sh <<'CONF'
DEPLOY_CONFIGURED=1
DEPLOY_BRANCH="main"
DEPLOY_STATE_DIR="$TEST_STATE"
DEPLOY_AUTO_ROLLBACK=1
SERVICES=("web|^web/" "api|^api/")
hook_installed_sha() { cat "$DEPLOY_STATE_DIR/sha" 2>/dev/null; }
hook_record_sha() { mkdir -p "$DEPLOY_STATE_DIR" && printf '%s\n' "$1" > "$DEPLOY_STATE_DIR/sha"; }
hook_install() { echo "install ${1:0:7}" >> "$TEST_CALLS"; echo "$1" > "$TEST_CURRENT"; }
hook_restart() { echo "restart $1" >> "$TEST_CALLS"; }
hook_health() { ! grep -q "$(cat "$TEST_CURRENT")" "$TEST_HEALTH"; }
CONF
echo 1 > web/a; echo 1 > api/a; echo 1 > docs/a
git add -A && git commit -q -m c1 && git branch -M main && git remote add origin "$W/origin.git" && git push -q origin main
git clone -q "$W/origin.git" "$W/rt"
push() { ( cd "$W/seed" && echo "$RANDOM" > "$1" && git add -A && git commit -q -m "$2" && git push -q origin main && git rev-parse HEAD ); }
D() { ( cd "$W/rt" && bash scripts/deploy.sh "$@" 2>&1 ); }
sha() { [ -r "$TEST_STATE/$1" ] && tr -d '[:space:]' < "$TEST_STATE/$1"; true; }
calls() { tr '\n' ',' < "$TEST_CALLS"; }
reset_calls() { : > "$TEST_CALLS"; }
C1="$(cd "$W/seed" && git rev-parse HEAD)"

echo "deploy.sh"
OUT="$(DEPLOY_CONF="$KW_REPO/.keepwright/deploy.conf.sh" D)"
has "stays a green no-op while DEPLOY_CONFIGURED=0" "not configured" "$OUT"

OUT="$(D --seco)"
has "first run, dry: every service is planned (no installed SHA)" "services: web api" "$OUT"
eq "dry run executed nothing" "" "$(calls)"
D >/dev/null
eq "first deploy installs and restarts every service" "install ${C1:0:7},restart web,restart api," "$(calls)"
eq "the installed SHA is recorded" "$C1" "$(sha sha)"
has "a nothing-new run says so" "nothing new" "$(D)"

reset_calls; C2="$(push web/a c2)"
has "dry run plans only the touched service" "services: web" "$(D --dry-run)"
D >/dev/null
eq "a web change restarts only web" "install ${C2:0:7},restart web," "$(calls)"
eq "the previous SHA advanced (a service restarted)" "$C1" "$(sha sha-previous)"

reset_calls; C3="$(push docs/a c3)"
D >/dev/null
eq "a docs change installs and restarts nothing" "install ${C3:0:7}," "$(calls)"
eq "the previous SHA did not move for a docs commit" "$C1" "$(sha sha-previous)"
eq "the log has a line per change, with an ok result" 3 "$(awk -F'\t' '$5 == "ok"' "$TEST_STATE/deploy.log" | wc -l | tr -d ' ')"

echo "deploy.sh: failed health proof"
reset_calls; C4="$(push api/a c4)"; echo "$C4" >> "$TEST_HEALTH"
OUT="$(D)"
has "reports HEALTH_FAILED_ROLLED_BACK" "HEALTH_FAILED_ROLLED_BACK" "$OUT"
eq "installs the broken SHA, then the previous one again" "install ${C4:0:7},restart api,install ${C3:0:7},restart api," "$(calls)"
eq "the runtime is still recorded at the good SHA" "$C3" "$(sha sha)"
eq "the broken SHA is paused" "$C4" "$(sha paused)"
reset_calls
OUT="$(D)"
has "a paused SHA is not retried" "paused" "$OUT"
eq "and nothing ran" "" "$(calls)"
reset_calls; C5="$(push api/a c5)"
D >/dev/null
eq "the branch moved: deploys again" "install ${C5:0:7},restart api," "$(calls)"
eq "the pause is gone" "" "$(sha paused)"

echo "deploy.sh: rollback"
reset_calls
D --voltar >/dev/null
eq "--voltar goes back to the SHA installed before the last deploy that restarted a service" "$C3" "$(sha sha)"
eq "rollback reinstalls and restarts only what the diff touched" "install ${C3:0:7},restart api," "$(calls)"
eq "the branch tip is paused so the watcher does not redeploy the undone commit" "$C5" "$(sha paused)"
has "continuous run stays paused" "paused" "$(D)"
OUT="$(D --rollback)"
has "rollback again goes forward to the SHA it left" "mode: rollback" "$OUT"
eq "which is the one before" "$C5" "$(sha sha)"

( cd "$W/rt" && TEST_STATE="$W/state2" bash scripts/deploy.sh --rollback 2>&1 ) > "$W/out"
has "rollback with no deploy on record is a clear error" "NO_MARKER" "$(cat "$W/out")"

echo "deploy.sh: --no-auto-rollback"
reset_calls; C6="$(push api/a c6)"; echo "$C6" >> "$TEST_HEALTH"
OUT="$(D --no-auto-rollback)"
has "stops and reports HEALTH_FAILED" "HEALTH_FAILED" "$OUT"
eq "without reinstalling the previous SHA" 2 "$(wc -l < "$TEST_CALLS" | tr -d ' ')"
bash "$W/rt/scripts/deploy.sh" --nope >/dev/null 2>&1; eq "an unknown flag exits 2" 2 "$?"

echo "deploy-watch.sh"
rm -f "$TEST_STATE/paused"; reset_calls; C7="$(push web/a c7)"
( cd "$W/rt" && bash scripts/deploy-watch.sh --once 2>&1 ) > "$W/out"
has "sees the new tip with ls-remote and deploys" "deploying" "$(cat "$W/out")"
eq "through the same deploy.sh (api too: c6 never made it)" "install ${C7:0:7},restart web,restart api," "$(calls)"
reset_calls
( cd "$W/rt" && bash scripts/deploy-watch.sh --once 2>&1 ) > "$W/out"
eq "nothing to do when the tip is installed" "" "$(calls)"
finish deploy
