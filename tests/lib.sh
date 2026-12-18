#!/usr/bin/env bash
# Tiny assertion helpers for the keepwright shell tests. Sourced, never run alone.
# Each test file runs against an INSTALLED copy of the templates ($KW_REPO), the way a user gets them.
PASS=0; FAIL=0
ok()   { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
bad()  { FAIL=$((FAIL + 1)); printf '  FAIL %s\n       %s\n' "$1" "$2"; }
eq()   { # name expected actual
  if [ "$2" = "$3" ]; then ok "$1"; else bad "$1" "expected [$2] got [$3]"; fi
}
has()  { # name needle haystack
  case "$3" in *"$2"*) ok "$1" ;; *) bad "$1" "expected to contain [$2] in [$3]" ;; esac
}
finish() { printf '%s: %s passed, %s failed\n' "$1" "$PASS" "$FAIL"; [ "$FAIL" -eq 0 ]; }
