#!/usr/bin/env bash
# Rails: the three rails, the 3 files / 150 lines limit, risk paths, renames and the refusal cases.
set -u
. "$(dirname "$0")/lib.sh"
: "${KW_REPO:?run through tests/run.sh}"
C="bash $KW_REPO/scripts/classify-diff.sh --config $KW_REPO/.keepwright/rails.conf --numstat -"
T="$(printf '\t')"
rail() { printf '%b' "$1" | $C 2>/dev/null | sed -n 's/^rail=//p'; }

echo "classify-diff.sh"
eq "one small file is express" express "$(rail "5${T}5${T}src/app.ts\n")"
eq "3 files and exactly 150 lines is express" express "$(rail "50${T}0${T}a.ts\n50${T}0${T}b.ts\n25${T}25${T}c.ts\n")"
eq "4 files is standard" standard "$(rail "1${T}1${T}a.ts\n1${T}1${T}b.ts\n1${T}1${T}c.ts\n1${T}1${T}d.ts\n")"
eq "151 lines is standard" standard "$(rail "100${T}51${T}a.ts\n")"
eq "big diff with no risk path stays standard" standard "$(rail "900${T}0${T}a.ts\n1${T}1${T}b.ts\n1${T}1${T}c.ts\n1${T}1${T}d.ts\n")"
eq "a risk path beats the size: 1 line in auth is gold" gold "$(rail "1${T}0${T}src/auth/login.ts\n")"
for path in ".env.production" "src/payments/charge.ts" "infra/main.tf" ".github/workflows/ci.yml" "scripts/validators/run-all.sh" "lefthook.yml" "src/mailer/send.ts" ".keepwright/rails.conf" "scripts/automerge.sh" "db/migrations/001_init.sql"; do
  eq "risk path $path is gold" gold "$(rail "1${T}0${T}$path\n")"
done
eq "a plain docs file is express" express "$(rail "3${T}0${T}docs/guide.md\n")"
eq "a rename OUT of a risk path is gold (previous path column)" gold "$(rail "0${T}0${T}src/old-name.ts${T}src/auth/login.ts\n")"
eq "binary files count as 0 lines" express "$(rail "-${T}-${T}logo.png\n")"
OUT="$(printf '1\t0\tdb/migrations/001.sql\n' | $C)"
has "a migration needs proof" "needs_proof=1" "$OUT"
OUT="$(printf '1\t0\tsrc/auth/login.ts\n' | $C)"
has "an auth change is gold without the proof flag" "needs_proof=0" "$OUT"
has "the reason names the risk" "touches auth" "$OUT"

printf '' | $C >/dev/null 2>&1; eq "an empty diff exits 1" 1 "$?"
bash "$KW_REPO/scripts/classify-diff.sh" --nope >/dev/null 2>&1; eq "an unknown flag exits 2" 2 "$?"
EMPTY="$(mktemp "${TMPDIR:-/tmp}/rails-empty.XXXXXX")"
printf '# only comments\nmax_files 3\n\n' > "$EMPTY"
printf '1\t0\ta.ts\n' | bash "$KW_REPO/scripts/classify-diff.sh" --config "$EMPTY" --numstat - >/dev/null 2>&1
eq "a config with no risk rule is refused (gold would be unreachable)" 1 "$?"
printf 'risk blank \n' > "$EMPTY"
printf '1\t0\ta.ts\n' | bash "$KW_REPO/scripts/classify-diff.sh" --config "$EMPTY" --numstat - >/dev/null 2>&1
eq "a blank pattern is refused (it would match everything)" 1 "$?"

# Reading from git: rename of a risky file must not escape the ^ anchors.
G="$(mktemp -d "${TMPDIR:-/tmp}/rails-git.XXXXXX")"
( cd "$G" && git init -q . && git config user.email t@example.com && git config user.name t \
  && mkdir -p src/auth && echo 'a' > src/auth/login.ts && git add -A && git commit -q -m base \
  && git branch -M main && git checkout -q -b change && git mv src/auth/login.ts src/renamed.ts && git commit -q -am rename )
OUT="$(cd "$G" && bash "$KW_REPO/scripts/classify-diff.sh" --config "$KW_REPO/.keepwright/rails.conf" --base main)"
has "git mode: renaming a file out of auth is gold" "rail=gold" "$OUT"
finish classify
