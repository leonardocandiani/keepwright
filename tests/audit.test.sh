#!/usr/bin/env bash
# audit.ts: a repo with the fast flow audits at 100%; an old merge workflow, a config that cannot reach gold
# and a repo with nothing are each reported as what they are.
set -u
. "$(dirname "$0")/lib.sh"
: "${KW_REPO:?run through tests/run.sh}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if command -v bun >/dev/null; then RUN=(bun); else RUN=(npx tsx); fi
audit() { "${RUN[@]}" "$ROOT/scripts/audit.ts" --repo-path "$1"; }
W="$(mktemp -d "${TMPDIR:-/tmp}/audit-test.XXXXXX")"

echo "audit.ts: fast flow"
eq "an installed repo audits at 100" 100 "$(audit "$KW_REPO" | jq .coverage)"
eq "and reports the three rails reachable" 3 "$(audit "$KW_REPO" | jq '[.present[] | select(startswith("rails:"))] | length')"

cp -R "$KW_REPO" "$W/blind"
printf 'max_files 3\nmax_lines 150\nrisk nothing ^zzz-never-matches/\n' > "$W/blind/.keepwright/rails.conf"
OUT="$(audit "$W/blind" | jq -r '.missing | join(" | ")')"
has "a config whose risk rules match nothing leaves gold unreachable" "rails: gold is not reachable" "$OUT"

printf 'max_files 0\nmax_lines 0\nrisk workflows ^\\.github/\n' > "$W/blind/.keepwright/rails.conf"
OUT="$(audit "$W/blind" | jq -r '.missing | join(" | ")')"
has "limits of zero leave express unreachable" "rails: express is not reachable" "$OUT"

cp -R "$KW_REPO" "$W/old"
printf '# keepwright:managed\nname: PR Auto-Merge (Tier S)\n' > "$W/old/.github/workflows/pr-auto-merge.yml"
OUT="$(audit "$W/old" | jq -r '.missing | join(" | ")')"
has "the old inert-only merge workflow is called out" "old inert-only merge workflow" "$OUT"

mkdir "$W/empty" && git init -q "$W/empty"
OUT="$(audit "$W/empty" | jq -r '.missing | join(" | ")')"
has "an empty repo has no classifier to probe" "rails: gold cannot be checked" "$OUT"
finish audit
