#!/usr/bin/env bash
set -euo pipefail
bundle exec jekyll build > /tmp/jekyll.log 2>&1
if grep -iE 'error|warn' /tmp/jekyll.log; then
  echo "BUILD DIRTY"; exit 1
fi
# Output assertions are appended here by later tickets.
grep -q 'dormant_after_days' _config.yml || { echo "FAIL: dormant window missing"; exit 1; }
echo "BUILD CLEAN"
