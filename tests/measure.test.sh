#!/usr/bin/env bash
# flow-measure.sh: median and p90 per rail from a fixture (same math the gh-fed run uses).
set -u
. "$(dirname "$0")/lib.sh"
: "${KW_REPO:?run through tests/run.sh}"
F="$(mktemp "${TMPDIR:-/tmp}/measure.XXXXXX")"
cat > "$F" <<'JSON'
{"prs":[
 {"number":1,"created_at":"2026-12-18T18:00:00Z","merged_at":"2026-12-18T18:04:00Z","ci_green_at":"2026-12-18T18:03:00Z","files":[{"path":"src/a.ts","additions":5,"deletions":5}]},
 {"number":2,"created_at":"2026-12-18T19:00:00Z","merged_at":"2026-12-18T19:06:00Z","ci_green_at":"2026-12-18T19:05:00Z","files":[{"path":"src/b.ts","additions":5,"deletions":5}]},
 {"number":3,"created_at":"2026-12-18T20:00:00Z","merged_at":"2026-12-18T20:20:00Z","ci_green_at":"2026-12-18T20:15:00Z","files":[{"path":"a.ts","additions":9,"deletions":0},{"path":"b.ts","additions":9,"deletions":0},{"path":"c.ts","additions":9,"deletions":0},{"path":"d.ts","additions":9,"deletions":0}]},
 {"number":4,"created_at":"2026-12-18T21:00:00Z","merged_at":"2026-12-18T21:10:00Z","ci_green_at":null,"files":[{"path":"src/auth/login.ts","additions":9,"deletions":0}]}
],"deploys":["2026-12-18T18:07:00Z","2026-12-18T19:09:00Z","2026-12-18T20:30:00Z"]}
JSON
echo "flow-measure.sh"
J="$(bash "$KW_REPO/scripts/flow-measure.sh" --from-file "$F" --json)"
q() { printf '%s' "$J" | jq -r "$1"; }
eq "PRs counted" 4 "$(q .prs)"
eq "express: 2 PRs" 2 "$(q .rails.express.prs)"
eq "express median open>live: (7 + 9) / 2 = 8" 8 "$(q .rails.express.open_live_median_min)"
eq "express open>green median: (3 + 5) / 2 = 4" 4 "$(q .rails.express.open_green_median_min)"
eq "express merge>live median: (3 + 3) / 2 = 3" 3 "$(q .rails.express.merge_live_median_min)"
eq "express p90 open>live is the 2nd of 2 (nearest rank)" 9 "$(q .rails.express.open_live_p90_min)"
eq "standard open>live is 30" 30 "$(q .rails.standard.open_live_median_min)"
eq "gold has no deploy after the merge: counted, left out of live" "1 1" "$(q '.rails.gold | "\(.prs) \(.no_live)"')"
eq "gold has no CI-green time when a check never finished green" null "$(q .rails.gold.open_green_median_min)"
OUT="$(bash "$KW_REPO/scripts/flow-measure.sh" --from-file "$F")"
has "the table has the express row" "express" "$OUT"
has "the express target is met at 8 min" "met (8 min)" "$OUT"
bash "$KW_REPO/scripts/flow-measure.sh" --days x >/dev/null 2>&1; eq "a bad flag value exits 2" 2 "$?"
finish measure
