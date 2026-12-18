#!/usr/bin/env bash
# contract-check.sh: the risk test must pass on the PR and fail on the base.
set -u
. "$(dirname "$0")/lib.sh"
: "${KW_REPO:?run through tests/run.sh}"
W="$(mktemp -d "${TMPDIR:-/tmp}/contract-test.XXXXXX")"
cd "$W" || exit 1
git init -q . && git config user.email t@example.com && git config user.name t
mkdir -p scripts .keepwright/contracts
cp "$KW_REPO/scripts/contract-check.sh" scripts/
echo 'echo 1' > calc.sh
git add -A && git commit -q -m base && git branch -M main && git update-ref refs/remotes/origin/main HEAD
git checkout -q -b change
echo 'echo 2' > calc.sh
printf '[ "$(bash calc.sh)" = 2 ]\n' > risk.test.sh
printf '[ -f calc.sh ]\n' > old.test.sh
git add -A && git commit -q -m change
run() { bash scripts/contract-check.sh --contract "$1" --base origin/main 2>&1; }
contract() { printf 'typecheck: true\nschema: true\nrisk_test: %s\ntest_files: %s\n' "$2" "$3" > ".keepwright/contracts/$1.contract"; git add -A; git commit -q -m "contract $1"; }

echo "contract-check.sh"
contract good "bash risk.test.sh" risk.test.sh
has "a risk test that passes on the PR and fails on the base verifies" "contract: verified" "$(run .keepwright/contracts/good.contract)"

contract passes-on-base "bash old.test.sh" old.test.sh
has "a test that also passes on the base proves nothing" "PASSES on the base" "$(run .keepwright/contracts/passes-on-base.contract)"

printf 'typecheck: true\nschema: true\nrisk_test: bash risk.test.sh\n' > .keepwright/contracts/partial.contract; git add -A; git commit -q -m partial
has "a contract with a missing part is refused" "no 'test_files:'" "$(run .keepwright/contracts/partial.contract)"

printf 'typecheck: false\nschema: true\nrisk_test: bash risk.test.sh\ntest_files: risk.test.sh\n' > .keepwright/contracts/badtype.contract; git add -A; git commit -q -m badtype
has "a failing typecheck is refused" "typecheck failed" "$(run .keepwright/contracts/badtype.contract)"

printf 'typecheck: true\nschema: false\nrisk_test: bash risk.test.sh\ntest_files: risk.test.sh\n' > .keepwright/contracts/badschema.contract; git add -A; git commit -q -m badschema
has "a failing schema check is refused" "schema check failed" "$(run .keepwright/contracts/badschema.contract)"

# The tests already landed on the base: a PR that only points at them proves nothing new.
git update-ref refs/remotes/origin/main HEAD
git checkout -q -b later
printf 'typecheck: true\nschema: true\nrisk_test: bash risk.test.sh\ntest_files: risk.test.sh\n' > .keepwright/contracts/notinpr.contract; git add -A; git commit -q -m notinpr
has "a test file the PR did not touch is refused" "not part of the PR" "$(run .keepwright/contracts/notinpr.contract)"
has "a missing contract file is refused" "not found" "$(run .keepwright/contracts/none.contract)"
eq "the base worktree was cleaned up" 1 "$(git worktree list | wc -l | tr -d ' ')"
finish contract
