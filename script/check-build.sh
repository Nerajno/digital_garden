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
! grep -nE 'stage: (seedling|evergreen)' _data/terms.yml || { echo "FAIL: old stage names in terms.yml"; exit 1; }
for s in sprout budding bloom fruit dormant composted; do
  grep -q "stage-chip--$s" _site/index.html || { echo "FAIL: $s missing from homepage legend"; exit 1; }
done
! grep -nE 'seedling|evergreen' _data/now.yml || { echo "FAIL: old stage names in now.yml"; exit 1; }
echo "BUILD CLEAN"
