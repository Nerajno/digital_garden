#!/usr/bin/env bash
set -euo pipefail
# Unit tests for the content and repo checks (#47)
script/test.sh > /tmp/check-tests.log 2>&1 || { tail -n 40 /tmp/check-tests.log; echo "TESTS FAILED"; exit 1; }
if ! bundle exec jekyll build > /tmp/jekyll.log 2>&1; then
  tail -n 20 /tmp/jekyll.log; echo "BUILD FAILED"; exit 1
fi
if grep -iE 'error|warn' /tmp/jekyll.log; then
  echo "BUILD DIRTY"; exit 1
fi
# Internal links, #anchors, images and alt text (#47). External links are
# skipped (flaky in CI); javascript: is the private-link placeholder.
bundle exec htmlproofer _site --disable-external --assume-extension .html \
  --ignore-urls '/^javascript:/' > /tmp/htmlproofer.log 2>&1 \
  || { grep -v 'already initialized\|previous definition' /tmp/htmlproofer.log | tail -n 30; echo "FAIL: html-proofer"; exit 1; }
# Output assertions are appended here by later tickets.
grep -q 'dormant_after_days' _config.yml || { echo "FAIL: dormant window missing"; exit 1; }
grep -rq 'stage-chip--dormant' _site/note/ || { echo "FAIL: no dormant chip on any note page"; exit 1; }
grep -rq 'note-banner--composted' _site/ || { echo "FAIL: no composted banner rendered"; exit 1; }
! grep -nE 'stage: (seedling|evergreen)' _data/terms.yml || { echo "FAIL: old stage names in terms.yml"; exit 1; }
for s in sprout budding bloom fruit dormant composted; do
  grep -q "stage-chip--$s" _site/index.html || { echo "FAIL: $s missing from homepage legend"; exit 1; }
done
! grep -nE 'seedling|evergreen' _data/now.yml || { echo "FAIL: old stage names in now.yml"; exit 1; }
# Tending log (#89): once any published note has a log, it must render.
if grep -lq '^log:' _notes/Public/*.md 2>/dev/null; then
  grep -rq 'class="tending-log"' _site/note/ || { echo "FAIL: a note has a log but no tending log rendered"; exit 1; }
fi
grep -rq 'growth__origin' _site/note/ || { echo "FAIL: no origin line rendered on any note page"; exit 1; }
for t in flower food outside; do
  grep -q "data-track=\"$t\"" _site/notes.html || { echo "FAIL: track $t missing from /notes"; exit 1; }
done
grep -q "class=\"stage-icon\"" _site/notes.html || { echo "FAIL: no stage icons rendered on /notes"; exit 1; }
! grep -rn evergreen _data _includes assets/css || { echo "FAIL: evergreen still in _data, _includes or assets/css"; exit 1; }
# Renamed/deleted notes need a 301; no private files or denylisted names (#47)
ruby script/repo_check.rb "${BASE_REF:-origin/main}"
echo "BUILD CLEAN"
