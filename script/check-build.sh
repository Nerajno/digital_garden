#!/usr/bin/env bash
set -euo pipefail
bundle exec jekyll build > /tmp/jekyll.log 2>&1
if grep -iE 'error|warn' /tmp/jekyll.log; then
  echo "BUILD DIRTY"; exit 1
fi
# Output assertions are appended here by later tickets.
grep -rq 'note-banner--composted' _site/ || { echo "FAIL: no composted banner rendered"; exit 1; }
echo "BUILD CLEAN"
