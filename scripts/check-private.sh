#!/usr/bin/env bash
# Pre-publish check for this PUBLIC repo. Run before promoting a topic branch to `main`:
#   scripts/check-private.sh -r 'main..<topic>'   # checks one branch
#   scripts/check-private.sh                      # checks the working-copy change (jj diff -r @)
#
# BLOCK (exit 1): added lines containing a term from the git-ignored `.private-terms` file (faction names and IDs,
# member names, local paths: one term per line, # comments), or something that looks like an API key.
# REVIEW (printed, not fatal): added lines that read like strategy, advice or preference rather than objective
# fact. A word list can only point at candidates; read every changed line yourself before publishing.
set -euo pipefail
cd "$(dirname "$0")/.."
rev=(-r @)
[ "${1:-}" = "-r" ] && rev=(-r "$2")

added=$(jj diff --git --no-pager "${rev[@]}" -- '~root:snapshots & ~root:scripts/check-private.sh' 2>/dev/null | grep -E '^\+[^+]' | sed 's/^+//' || true)
if [ -z "$added" ]; then echo "No added lines."; exit 0; fi
status=0

echo "== BLOCK: private terms and key-like strings"
if [ -f .private-terms ]; then
  terms=$(grep -v -E '^\s*(#|$)' .private-terms || true)
  if [ -n "$terms" ] && hits=$(printf '%s\n' "$added" | grep -n -i -w -F -f <(printf '%s\n' "$terms")); then
    printf '%s\n' "$hits"; status=1
  fi
else
  echo "  (no .private-terms file: create one, one term per line; it is git-ignored)"
fi
if hits=$(printf '%s\n' "$added" | grep -n -E '(key=|ApiKey )[A-Za-z0-9]{16}\b|\b[A-Za-z0-9]{16}\b.*\b(key|apikey)\b'); then
  printf '%s\n' "$hits"; status=1
fi
[ $status -eq 0 ] && echo "  none"

echo
echo "== REVIEW: lines that may be strategy, advice or preference (not fatal)"
words='\b(should|shouldn.t|best|good play|we|our|us)\b'
printf '%s\n' "$added" | grep -n -i -E "$words" || echo "  none"
echo
[ $status -eq 0 ] && echo "No blocking matches. Still read the full diff (jj diff) before publishing." \
  || echo "BLOCKING matches above: remove them before publishing."
exit $status
