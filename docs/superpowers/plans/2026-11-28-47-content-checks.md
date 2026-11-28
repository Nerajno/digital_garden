# #47 PR 1: Content Checks Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every PR to `main` fails on bad front matter, dead wikilinks, unescaped Liquid in notes, broken `_data/*.yml`, a renamed/deleted note with no `301`, or a private file / denylisted name, with a `file:line: message` naming the problem.

**Architecture:** Pure rule functions live in two plain-Ruby modules under `script/lib/` (no Jekyll dependency, unit-tested with Minitest). Content rules run at build time through a new `_plugins/content_check.rb` hook that emits `Jekyll.logger.warn`, so the existing `script/check-build.sh` grep for `warn` fails the build (same pattern as `_plugins/stage_check.rb`). Git-based rules (redirects, privacy) run from `script/repo_check.rb`, called by `check-build.sh`.

**Tech Stack:** Ruby 4.0 stdlib (`yaml`, `date`, `set`, `open3`), Jekyll 4.4 hooks, Minitest, GitHub Actions.

**Spec:** Issue #47 body + acceptance comment (https://github.com/Nerajno/digital_garden/issues/47). This plan covers the content-check items only; html-proofer, axe/Lighthouse and branch protection are PRs 2-4.

## Global Constraints

- No new runtime gems. Only `minitest` is added, in a `:test` group of `Gemfile`.
- Every failure prints `<repo-relative path>:<line>: <message>` (line `0` when a whole file is at fault).
- Content-check warnings use the prefix `content check:`, repo-check failures `repo check:`.
- Current `main` must pass every check after this PR (baseline fixed in Task 6).
- Denylisted names are never printed: CI logs on a public repo are public.
- CI total stays under 5 minutes.

## Review Focus

1. **Denylist match printed into a public CI log.** Expect the message to name the file, line and denylist entry *number*, never the term. Pinned by `test_privacy_message_hides_term` (Task 4).
2. **`[[A::https://…]]` external-link form and `[[Note]]` matched by filename, not title.** Both are valid in `_includes/Content.html` and must not fail. Pinned by `test_external_wikilink_ignored` and `test_wikilink_resolves_by_slug` (Task 2).
3. **A note renamed with a `permalink:` override** (e.g. Credits → `/credits`). The required redirect source is the old permalink, not the slugified filename. Pinned by `test_redirect_uses_old_permalink` (Task 3).
4. **`{{` inside a fenced code block or inline code that IS wrapped in `{% raw %}`** must pass; the same text unwrapped must fail (it is evaluated even in code; see Garden Design Decisions:41). Pinned by `test_liquid_inside_raw_ok` and `test_liquid_in_inline_code_fails` (Task 2).
5. **Push to `main` / no `origin/main` locally.** `repo_check.rb` with an unknown base ref must skip the redirect rule with a notice, not crash or pass silently. Pinned by `test_cli_missing_base_ref_skips_redirects` (Task 4).

---

### Task 1: Test harness

**Files:**
- Modify: `Gemfile` (add `gem "minitest", "~> 5.25", group: :test`), `Gemfile.lock` (via `bundle install`)
- Create: `script/test.sh`, `test/test_helper.rb`, `test/smoke_test.rb`

**Interfaces:**
- Produces: `script/test.sh` runs every `test/*_test.rb` with `bundle exec ruby -Itest -Iscript/lib`; exits non-zero on any failure. `test/test_helper.rb` requires `minitest/autorun`.

- [ ] **Step 1:** Add the gem, run `bundle install`. Expected: `Gemfile.lock` gains `minitest`.
- [ ] **Step 2:** Write `test/smoke_test.rb` asserting `assert_equal 2, 1 + 1`, and `script/test.sh` (`set -euo pipefail`, loop requiring each test file in one Ruby process).
- [ ] **Step 3:** Run `script/test.sh`. Expected: `1 runs, 1 assertions, 0 failures`.
- [ ] **Step 4:** Delete the smoke test once Task 2's tests exist (same commit as Task 2). Commit: `chore: add Minitest harness for content checks (#47)`.

### Task 2: Content rules (front matter, Liquid, wikilinks, data)

**Files:**
- Create: `script/lib/content_rules.rb`, `test/content_rules_test.rb`

**Interfaces:**
- Produces:
  - `Finding = Struct.new(:path, :line, :message)` with `#to_s => "path:line: message"` (top-level in `ContentRules`, reused by Task 4).
  - `ContentRules.front_matter(path:, text:) -> Array<Finding>`
  - `ContentRules.liquid(path:, text:) -> Array<Finding>`
  - `ContentRules.wikilinks(path:, text:, targets:) -> Array<Finding>` where `targets` is a `Set<String>`.
  - `ContentRules.data_file(path:, text:) -> Array<Finding>`
  - `text` is the whole file including front matter; line numbers are 1-based file lines.

Rules (exact values):
- **front_matter:** file must open with a `---` block that parses with `YAML.safe_load(permitted_classes: [Date, Time])` (parse error → finding at the YAML error's line). `date` and `tended`, when present, must be raw text matching `/\A"?\d{4}-\d{2}-\d{2}"?\z/`. `feed` must be `show` or `hide`. A `title:` whose unquoted value contains `": "` must be quoted.
- **liquid:** after removing front matter and `{% raw %}…{% endraw %}` spans, any `{{` or `{%` is a finding on its line, *unless* front matter has `liquid: true`. Message: `Liquid in a note renders as code. Wrap it in {% raw %}…{% endraw %}, or set liquid: true if it is meant to run`.
- **wikilinks:** every `[[x]]` where `x` has no `::` must be in `targets`. Message: `[[x]] links to no published note. Fix the title or filename, or remove the brackets`.
- **data_file:** YAML must parse. For `_data/terms.yml`, every entry needs non-empty `term, topics, stage, added, my_version, definition`; finding on the entry's `- term:` line naming the missing keys.

- [ ] **Step 1: Write failing tests**, one per rule plus Review Focus 2 and 4:
  `test_valid_note_has_no_findings`, `test_date_not_iso_fails` (`date: 28/11/2026` → line 3), `test_feed_invalid_fails` (`feed: maybe`), `test_unquoted_colon_title_fails` (`title: Vue: Composables`), `test_quoted_colon_title_ok`, `test_unparseable_front_matter_fails`, `test_liquid_outside_raw_fails` (finding line = the `{{` line), `test_liquid_inside_raw_ok`, `test_liquid_in_inline_code_fails`, `test_liquid_opt_in_ok` (`liquid: true`), `test_dead_wikilink_fails`, `test_wikilink_resolves_by_slug`, `test_external_wikilink_ignored` (`[[Docs::https://x.dev]]`), `test_terms_missing_field_fails`, `test_bad_yaml_data_fails`.
- [ ] **Step 2:** Run `script/test.sh`. Expected: failures with `uninitialized constant ContentRules`.
- [ ] **Step 3:** Implement `script/lib/content_rules.rb` (stdlib only).
- [ ] **Step 4:** Run `script/test.sh`. Expected: all pass.
- [ ] **Step 5:** Commit: `feat: content rules for front matter, Liquid, wikilinks, data (#47)`.

### Task 3: Redirect rule

**Files:**
- Create: `script/lib/repo_rules.rb`, `test/repo_rules_test.rb`

**Interfaces:**
- Consumes: `ContentRules::Finding`.
- Produces:
  - `RepoRules.note_url(path:, text:) -> String`: front matter `permalink` if set, else `"/note/" + Jekyll-pretty slug of the basename` (spaces and ` - ` collapse to a single `-`, case and `.` kept: `Concept - GEO AIO and SEO.md` → `/note/Concept-GEO-AIO-and-SEO`, `Project - PersonalBlog.js.md` → `/note/Project-PersonalBlog.js`). Implement with a stdlib regex; do not require Jekyll.
  - `RepoRules.redirects(changes:, redirects_text:) -> Array<Finding>`. `changes` is `Array<{status: "D"|"R", old_path:, old_text:}>`. A source matches a `_redirects` line whose first field equals the URL or the URL + `.html`, with status `301`. Finding path `_redirects`, line 0, message `<old_path> was renamed or deleted; add "<url>  <new url>  301" to _redirects`.

- [ ] **Step 1: Failing tests:** `test_note_url_slugifies_filename` (both examples above), `test_redirect_present_ok`, `test_redirect_missing_fails`, `test_redirect_needs_301` (a `302` line fails), `test_redirect_uses_old_permalink` (old text has `permalink: /credits` → needs `/credits`).
- [ ] **Step 2:** Run `script/test.sh`. Expected: `uninitialized constant RepoRules`.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `script/test.sh`. Expected: all pass.
- [ ] **Step 5:** Commit: `feat: require a 301 for renamed or deleted notes (#47)`.

### Task 4: Privacy rule and `repo_check.rb` CLI

**Files:**
- Modify: `script/lib/repo_rules.rb`, `test/repo_rules_test.rb`
- Create: `script/repo_check.rb`, `test/repo_check_cli_test.rb`

**Interfaces:**
- Produces:
  - `RepoRules.private_paths(paths:) -> Array<Finding>`: any path starting `_notes/000 Inbox/` or `_notes/200 Private/`. Message `private note is committed; remove it from git (git rm --cached)`.
  - `RepoRules.denylist(files:, terms:) -> Array<Finding>`. `files` is `Array<{path:, text:}>`; case-insensitive whole-word match per line. Message `matches denylist entry #<1-based index>`; the term itself never appears.
  - `script/repo_check.rb [BASE_REF]`: reads `git ls-files`, skips binaries (null byte in first 8 KB) and `vendor/`, `Gemfile.lock`; reads `ENV["DENYLIST"]` (comma-separated, trimmed, blanks dropped; unset → prints `repo check: DENYLIST not set, skipping name scan`); builds `changes` from `git diff --name-status -M --diff-filter=DR BASE...HEAD -- "_notes/Public"` with `old_text` from `git show BASE:<old_path>`; unknown `BASE` (`git rev-parse --verify` fails) → prints `repo check: base <ref> not found, skipping redirect check`. Prints each finding as `repo check: <finding>`, exits 1 if any.

- [ ] **Step 1: Failing tests:** `test_private_path_fails`, `test_public_path_ok`, `test_denylist_whole_word_case_insensitive` (`acme` hits `Acme Corp`, not `acmeish`), `test_privacy_message_hides_term`, `test_empty_denylist_no_findings`, and CLI tests in a temp git repo (`Dir.mktmpdir`, `git init`, commits): `test_cli_clean_repo_exits_0`, `test_cli_deleted_note_without_redirect_exits_1`, `test_cli_missing_base_ref_skips_redirects`.
- [ ] **Step 2:** Run `script/test.sh`. Expected: failures.
- [ ] **Step 3:** Implement rules and CLI.
- [ ] **Step 4:** Run `script/test.sh`. Expected: all pass.
- [ ] **Step 5:** Commit: `feat: privacy guard and repo_check CLI (#47)`.

### Task 5: Wire into the build and CI

**Files:**
- Create: `_plugins/content_check.rb`
- Modify: `script/check-build.sh`, `.github/workflows/jekyll.yml`

**Interfaces:**
- Consumes: `ContentRules.*` (Task 2), `script/repo_check.rb` (Task 4).
- Produces: build warnings `content check: <finding>`.

Details:
- `_plugins/content_check.rb`: `require_relative "../script/lib/content_rules"`; `:site, :post_read` hook. `targets` = titles and `data["slug"]` of `site.collections["notes"].docs` plus titles of `site.pages`, mirroring `_includes/Content.html`. Run `front_matter`, `liquid`, `wikilinks` on `File.read(doc.path)` for every notes doc; run `data_file` on each `_data/*.yml`. Paths repo-relative.
- `check-build.sh`: run `script/test.sh` first; after the existing assertions, `bundle exec ruby script/repo_check.rb "${BASE_REF:-origin/main}"`.
- `jekyll.yml` `build` job: `actions/checkout@v4` with `fetch-depth: 0`; env `BASE_REF: origin/${{ github.base_ref || 'main' }}` and `DENYLIST: ${{ secrets.DENYLIST }}` on the build step.

- [ ] **Step 1:** Write the plugin and wiring.
- [ ] **Step 2:** Run `script/check-build.sh`. Expected: FAILS with `content check: _notes/Public/Garden Design Decisions.md:41: Liquid…` and `…Rolodex.md:16…` (proves wiring; fixed in Task 6).
- [ ] **Step 3:** Commit: `ci: run content and repo checks in the build (#47)`.

### Task 6: Baseline `main` and prove each rule blocks

**Files:**
- Modify: `_notes/Public/Garden Design Decisions.md:41` (wrap `{{ count }}` in `{% raw %}…{% endraw %}`), `_notes/Public/Rolodex.md` front matter (add `liquid: true`)
- This plan file stays committed; `docs/` is excluded from the build.

- [ ] **Step 1:** Apply both fixes. Run `script/check-build.sh`. Expected: `BUILD CLEAN`. Confirm `_site/note/Garden-Design-Decisions.html` now contains `{{ count }}` where it previously rendered `9`.
- [ ] **Step 2:** Break each rule on a scratch copy, run `script/check-build.sh`, record the failing line, revert: bad date, `feed: maybe`, dead `[[Nope]]`, `{{ x }}` unwrapped, `_data/stages.yml` with a tab-indent YAML error, `git mv` a note with no `301` (commit on a throwaway branch, `BASE_REF=main`), a committed `_notes/200 Private/x.md` (`git add -f`), `DENYLIST=Temare` hit. Expected: each fails naming file and line; none leaves changes behind (`git status` clean).
- [ ] **Step 3:** Commit: `fix: escape Liquid in Garden Design Decisions; opt Rolodex into Liquid (#47)`.
- [ ] **Step 4:** Push, open PR `Part of #47` with labels from #47 (`ci`). Expected: CI green, build job under 5 minutes.
