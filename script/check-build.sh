#!/usr/bin/env bash
set -euo pipefail
if ! bundle exec jekyll build > /tmp/jekyll.log 2>&1; then
  tail -n 20 /tmp/jekyll.log; echo "BUILD FAILED"; exit 1
fi
if grep -iE 'error|warn' /tmp/jekyll.log; then
  echo "BUILD DIRTY"; exit 1
fi
# Output assertions are appended here by later tickets.
grep -q 'dormant_after_days' _config.yml || { echo "FAIL: dormant window missing"; exit 1; }
grep -rq 'stage-chip--dormant' _site/note/ || { echo "FAIL: no dormant chip on any note page"; exit 1; }
grep -rq 'note-banner--composted' _site/ || { echo "FAIL: no composted banner rendered"; exit 1; }
grep -rq 'growth__origin' _site/note/ || { echo "FAIL: no origin line rendered on any note page"; exit 1; }
echo "BUILD CLEAN"
