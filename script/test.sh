#!/usr/bin/env bash
# Runs the unit tests for the content and repo checks (#47).
set -euo pipefail
cd "$(dirname "$0")/.."
bundle exec ruby -Itest -Iscript/lib -e 'Dir["test/*_test.rb"].sort.each { |f| require File.expand_path(f) }'
