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
has "the English wording is checked too" "open item" "$out"

has "not clean is not a clean claim" "exit=0" "$(check $'Rodada 2: não está limpo.\n\n## Não resolvido\n- src/a.ts:10 retry sem teto')"
has "words inside a code fence are ignored" "exit=0" "$(check $'Rodada 1: ok.\n\n```\nrodada 9 clean\n```\n\n## Não resolvido\nNenhum')"
has "a clean claim in a later section still counts" "open item" "$(check $'Rodada 1.\n\n## Não resolvido\n- a\n\n## Resumo\nTudo limpo.')"
has "no body is skipped" "SKIP" "$(PR_BODY= "${RUN[@]}" "$V" 2>&1)"
has "PR_BODY from the environment is read" 'no `## Não resolvido` section' "$(PR_BODY='Rodada 1.' "${RUN[@]}" "$V" 2>&1)"
# Round 1 of the review of this very step (accepted findings, each written before its fix).
has "round written as 'Rodadas: 1, 2, 5' is above the limit" "above the limit of 3" "$(check $'Rodadas: 1, 2, 5\n\n## Não resolvido\nNenhum')"
has "'4a rodada' is above the limit" "above the limit of 3" "$(check $'4a rodada feita.\n\n## Não resolvido\nNenhum')"
has "'Round: 4' is above the limit" "above the limit of 3" "$(check $'Round: 4\n\n## Não resolvido\nNenhum')"
has "'não está totalmente limpo' is not a clean claim" "exit=0" "$(check $'Rodada 2: não está totalmente limpo.\n\n## Não resolvido\n- a.ts:1 x')"
has "'clean up' is not a clean claim" "exit=0" "$(check $'Rodada 2: clean up do cache.\n\n## Não resolvido\n- a.ts:1 x')"
has "'nenhum achado novo' with an open item is rejected" "open item" "$(check $'Rodada 2: nenhum achado novo.\n\n## Não resolvido\n- a.ts:1 x')"
has "'no accepted findings' with an open item is rejected" "open item" "$(check $'Round 2: no accepted findings.\n\n## Unresolved\n- a.ts:1 x')"
has "'sem achados aceitos' with an open item is rejected" "open item" "$(check $'Rodada 2: sem achados aceitos.\n\n## Não resolvido\n- a.ts:1 x')"
has "an open item in a second Não resolvido section counts" "open item" "$(check $'Rodada 1: limpo.\n\n## Não resolvido\nNenhum\n\n## Não resolvido\n- a.ts:1 x')"
has "**Nenhum** is an empty section" "exit=0" "$(check $'Rodada 1: limpo.\n\n## Não resolvido\n**Nenhum**')"
has "'Nenhum achado.' is an empty section" "exit=0" "$(check $'Rodada 1: limpo.\n\n## Não resolvido\nNenhum achado.')"
has "a title with a suffix is still the section" "exit=0" "$(check $'Rodada 1.\n\n## Não resolvido (0)\nNenhum')"
has "a missing --body-file is a usage error" "exit=2" "$("${RUN[@]}" "$V" --body-file "$W/nope.md" >/dev/null 2>&1; echo "exit=$?")"
# Round 2.
has "an item starting with 'Nada' is still an open item" "open item" "$(check $'Rodada 3: limpo.\n\n## Não resolvido\n- Nada resolvido no item 3\n- Nenhum fix para o bug 3')"
has "'5 rounds de benchmark' is not a fix round" "exit=0" "$(check $'Fiz 5 rounds de benchmark e 100 round trips.')"
has "'rodada 2026-12' is not a fix round" "exit=0" "$(check $'Ver rodada 2026-12 do changelog.')"
has "'Rodada 1/3' is a fix round" "no \`## Não resolvido\` section" "$(check $'Rodada 1/3: 2 achados corrigidos.')"
has "'Rodadas 1-4' is above the limit" "above the limit of 3" "$(check $'Rodadas 1-4 feitas.\n\n## Não resolvido\nNenhum')"
has "'Rodada nº 4' is above the limit" "above the limit of 3" "$(check $'Rodada nº 4 feita.\n\n## Não resolvido\nNenhum')"
has "'limpo, CI verde' with an open item is rejected" "open item" "$(check $'Rodada 2: limpo, CI verde.\n\n## Não resolvido\n- a.ts:1 x')"
has "'não há nenhum achado' with an open item is rejected" "open item" "$(check $'Rodada 2: não há nenhum achado.\n\n## Não resolvido\n- a.ts:1 x')"
has "a Não resolvido header inside a fence is not a section" "no \`## Não resolvido\` section" "$(check $'Rodada 1: ok.\n\n```\n## Não resolvido\nNenhum\n```')"
has "an item that is only inline code is open" "open item" "$(check $'Rodada 2: limpo.\n\n## Não resolvido\n- `src/a.ts:10`')"
has "a one-line fence does not swallow the body" "open item" "$(check $'```x``` nota\nRodada 1: limpo.\n\n## Não resolvido\n- bug')"
has "'typecheck clean' is not a clean claim" "exit=0" "$(check $'Rodada 2: corrigi. typecheck clean.\n\n## Não resolvido\n- a.ts:1 x')"
has "the command name is not a clean claim" "exit=0" "$(check $'Rodada 2. Rodei /keepwright:clean.\n\n## Não resolvido\n- a.ts:1 x')"
has "an HTML comment under the section is not an item" "exit=0" "$(check $'Rodada 3: limpo.\n\n## Não resolvido\n<!-- liste aqui -->\nNenhum')"
has "an HTML comment is not a round" "exit=0" "$(check $'<!-- Rodada 5 -->\nok')"
has "a subtitle does not end the section" "open item" "$(check $'Rodada 3: limpo.\n\n## Não resolvido\n### Itens\n- bug X')"
has "a fenced list under the section counts" "open item" "$(check $'Rodada 3: limpo.\n\n## Não resolvido\n```\n- bug X\n```')"
has "'não foi fácil mas está limpo' is a clean claim" "open item" "$(check $'Rodada 3: não foi fácil mas está limpo.\n\n## Não resolvido\n- bug X')"
BIG="$W/big.md"; { printf 'Rodada 1'; head -c 60000 /dev/zero | tr '\0' ' '; printf 'x'; } > "$BIG"
T0=$(date +%s); "${RUN[@]}" "$V" --body-file "$BIG" >/dev/null 2>&1; T1=$(date +%s)
eq "60 thousand spaces after a digit parse in under 2 seconds" 1 "$([ $((T1 - T0)) -lt 2 ] && echo 1 || echo 0)"
finish rounds
