#!/usr/bin/env bash
# Runs every shell test against an INSTALLED copy of the templates: apply.ts into a scratch git repo,
# the way a user gets them (placeholders resolved). Needs bash, git, jq and bun (or npx tsx).
#   bash tests/run.sh [name ...]      e.g. bash tests/run.sh classify gate
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/kw-tests.XXXXXX")"
KW_REPO="$SCRATCH/installed"
export KW_REPO
mkdir -p "$KW_REPO"
git init -q "$KW_REPO"
echo '{"name":"demo"}' > "$KW_REPO/package.json"
cat > "$SCRATCH/config.json" <<'JSON'
{ "project": "demo", "repo": "owner/demo", "stack": "nextjs", "deploy": "none", "runner": "github", "auth": "oauth" }
JSON
if command -v bun >/dev/null; then RUN=(bun); else RUN=(npx tsx); fi
"${RUN[@]}" "$ROOT/scripts/apply.ts" "$SCRATCH/config.json" --repo-path "$KW_REPO" > "$SCRATCH/apply.json" || { echo "apply failed"; exit 1; }

FAILED=0
NAMES=("$@"); [ ${#NAMES[@]} -gt 0 ] || NAMES=(classify gate automerge deploy measure contract audit subscription rounds)
for t in "${NAMES[@]}"; do
  bash "$ROOT/tests/$t.test.sh" || FAILED=1
done
if [ "$FAILED" -eq 0 ]; then echo "ALL PASSED"; else echo "FAILURES"; exit 1; fi
