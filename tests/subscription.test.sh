#!/usr/bin/env bash
# validate-no-subscription-login: one case that passes, and cases that fail. Observe mode never blocks.
set -u
. "$(dirname "$0")/lib.sh"
: "${KW_REPO:?run through tests/run.sh}"
if command -v bun >/dev/null; then RUN=(bun); else RUN=(npx tsx); fi
V="$KW_REPO/scripts/validators/validate-no-subscription-login.ts"
W="$(mktemp -d "${TMPDIR:-/tmp}/sub-test.XXXXXX")"
mkdir -p "$W/.keepwright" "$W/customer-facing" "$W/internal"
check() { ( cd "$W" && "${RUN[@]}" "$V" 2>&1 ); }

echo "validate-no-subscription-login"
cp "$KW_REPO/.keepwright/customer-facing.conf" "$W/.keepwright/customer-facing.conf"
check >/dev/null; eq "observe is the default mode shipped" "observe" "$(awk '$1=="mode"{print $2}' "$W/.keepwright/customer-facing.conf")"

sed -i.bak 's/^mode .*/mode enforce/' "$W/.keepwright/customer-facing.conf"
printf 'const c = new Anthropic({ apiKey: env.ANTHROPIC_API_KEY, baseURL: "https://gateway.ai.cloudflare.com/v1/a/g/anthropic" });\n' > "$W/customer-facing/agent.ts"
OUT="$(check)"; eq "an API key through the gateway passes" 0 "$?"
has "and says so" "no subscription login signal" "$OUT"

printf 'const t = process.env.CLAUDE_CODE_OAUTH_TOKEN;\n' > "$W/customer-facing/agent.ts"
OUT="$(check)"; eq "a subscription token in a customer file fails in enforce" 1 "$?"
has "and names the file and the reason" "customer-facing/agent.ts: uses CLAUDE_CODE_OAUTH_TOKEN" "$OUT"

printf 'import { query } from "@anthropic-ai/claude-agent-sdk";\n' > "$W/customer-facing/agent.ts"
check >/dev/null; eq "the Agent SDK with no key and no gateway fails" 1 "$?"
printf 'import { query } from "@anthropic-ai/claude-agent-sdk";\nconst k = process.env.ANTHROPIC_API_KEY;\n' > "$W/customer-facing/agent.ts"
check >/dev/null; eq "the Agent SDK with an API key passes" 0 "$?"

printf 'exec("claude -p hello");\n' > "$W/customer-facing/agent.ts"
check >/dev/null; eq "the CLI in a script fails" 1 "$?"
printf 'readFileSync(os.homedir() + "/.claude/.credentials.json");\n' > "$W/customer-facing/agent.ts"
check >/dev/null; eq "reading the Claude Code home fails" 1 "$?"

printf 'const ok = 1;\n' > "$W/customer-facing/agent.ts"
printf 'const t = process.env.CLAUDE_CODE_OAUTH_TOKEN;\n' > "$W/internal/review.ts"
check >/dev/null; eq "a subscription login in an internal file is fine" 0 "$?"

printf 'const t = process.env.CLAUDE_CODE_OAUTH_TOKEN;\n' > "$W/customer-facing/agent.ts"
sed -i.bak 's/^mode .*/mode observe/' "$W/.keepwright/customer-facing.conf"
OUT="$(check)"; eq "observe mode warns and exits 0" 0 "$?"
has "the warning is printed" "OBSERVE (not blocking)" "$OUT"

rm "$W/.keepwright/customer-facing.conf"
check >/dev/null; eq "no config means nothing to check" 0 "$?"
finish subscription
