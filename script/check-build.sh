#!/usr/bin/env bash
set -euo pipefail
bundle exec jekyll build > /tmp/jekyll.log 2>&1
if grep -iE 'error|warn' /tmp/jekyll.log; then
  echo "BUILD DIRTY"; exit 1
fi
# Output assertions are appended here by later tickets.
echo "BUILD CLEAN"
