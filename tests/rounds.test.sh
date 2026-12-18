#!/usr/bin/env bash
# validate-pr-fix-rounds.ts: the PR body of the "fix until clean" step.
set -u
. "$(dirname "$0")/lib.sh"
: "${KW_REPO:?run through tests/run.sh}"
V="$KW_REPO/scripts/validators/validate-pr-fix-rounds.ts"
if command -v bun >/dev/null; then RUN=(bun); else RUN=(npx tsx); fi
W="$(mktemp -d "${TMPDIR:-/tmp}/rounds-test.XXXXXX")"
check() { printf '%s\n' "$1" > "$W/body.md"; "${RUN[@]}" "$V" --body-file "$W/body.md" 2>&1; echo "exit=$?"; }

echo "validate-pr-fix-rounds.ts"
has "a body that never ran the step passes untouched" "exit=0" "$(check $'## What changed\n- a fix')"
has "rounds with an empty Não resolvido section pass" "exit=0" "$(check $'Rodada 1: 2 achados, 2 corrigidos.\nRodada 2: sem achados.\n\n## Não resolvido\n\nNenhum')"
has "an open item that is not called clean passes" "exit=0" "$(check $'Rodada 3: 1 achado aberto.\n\n## Não resolvido\n- src/a.ts:10 retry sem teto')"

out="$(check $'Rodada 1: 2 achados corrigidos.')"
has "a round without the Não resolvido section is rejected" "exit=1" "$out"
has "the reason names the missing section" "no \`## Não resolvido\` section" "$out"

out="$(check $'Rodada 4: ainda ha achados.\n\n## Não resolvido\nNenhum')"
has "more than 3 rounds is rejected" "exit=1" "$out"
has "the reason names the limit" "above the limit of 3" "$out"

out="$(check $'Rodada 2: tudo limpo.\n\n## Não resolvido\n- src/a.ts:10 retry sem teto')"
has "clean with an open item is rejected" "exit=1" "$out"
has "the reason names the open count" "lists 1 open item" "$out"

out="$(check $'Round 2: clean.\n\n## Unresolved\n- one thing left')"
has "the English wording is checked too" "exit=1" "$out"

has "not clean is not a clean claim" "exit=0" "$(check $'Rodada 2: não está limpo.\n\n## Não resolvido\n- src/a.ts:10 retry sem teto')"
has "words inside a code fence are ignored" "exit=0" "$(check $'Rodada 1: ok.\n\n```\nrodada 9 clean\n```\n\n## Não resolvido\nNenhum')"
has "a clean claim in a later section still counts" "exit=1" "$(check $'Rodada 1.\n\n## Não resolvido\n- a\n\n## Resumo\nTudo limpo.')"
has "no body is skipped" "SKIP" "$(PR_BODY= "${RUN[@]}" "$V" 2>&1)"
has "PR_BODY from the environment is read" "exit=1" "$(PR_BODY='Rodada 1.' "${RUN[@]}" "$V" >/dev/null 2>&1; echo "exit=$?")"
finish rounds
