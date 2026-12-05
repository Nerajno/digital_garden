# CLAUDE.md — Nerando's Learning Garden

Read this first. It is the shared source of truth for every ticket; don't re-derive
conventions from the whole repo. If something here is wrong, fix this file in the same PR.

## Stack

- **Jekyll 4.4** on **Ruby 4.0.7** (static site), **Kramdown** (GFM input, Rouge highlighting)
- **Bulma 0.8.2** CSS (being replaced by the learning-garden restyle, #17)
- Plugins: `jekyll-feed`, `jekyll-sitemap`, `jekyll-tidy`
- Theme base: Jekyll Garden v0.4 (MIT) — wikilinks, backlinks, page previews, search, dark mode
- Notes are written in **Obsidian**; `_notes/Public/` is what gets published
- Ruby version lives in `.ruby-version` only: CI (`setup-ruby`) and Netlify read it; the `Dockerfile`
  tag must match it. `logger` and `bigdecimal` are in the Gemfile because Ruby 4 no longer ships
  them as default gems. Local Ruby must be built with OpenSSL linked
  (`RUBY_CONFIGURE_OPTS="--with-openssl-dir=$(brew --prefix openssl@3)" asdf install ruby 4.0.7`).
- Hosting: **Netlify** builds `main` and serves garden.developingdvlpr.com; every PR gets a deploy
  preview link. Build settings and headers live in `netlify.toml`; GitHub Actions only checks the
  build. CSS/JS are served `max-age=0, must-revalidate` (filenames aren't hashed) — never give
  them a long cache. Redirects go in `_redirects` (published via `include:` in `_config.yml`) — every renamed
  or moved note gets a `301` line there.
- **Weekly rebuild:** `.github/workflows/scheduled-rebuild.yml` calls a Netlify build hook
  (secret `NETLIFY_BUILD_HOOK`) every Monday, because Dormant is computed from the build time and
  a note only turns Dormant when the site rebuilds. Run it by hand from the Actions tab.

## Build and run

```bash
bundle install
bundle exec jekyll serve          # http://localhost:4000
bundle exec jekyll build          # output in _site/
```

**Build check (run before every commit):**

```bash
./script/check-build.sh           # prints BUILD CLEAN, or what failed
```

It builds, fails on any `error` or `warn` in the log (so `_plugins/stage_check.rb` warnings fail
it), then asserts rendered output (every stage in the homepage legend, the /notes tracks, stage
icons…). A ticket that adds a page-level guarantee appends its assertion there.

## Design language (learning garden)

Mockups: `docs/mockup-home.png`, `docs/mockup-note.png` (not published). Use the values
below — don't re-derive them from the images.

**Palette**

| Token | Hex | Use |
|---|---|---|
| ground | `#F3F5F0` | page background (sage) |
| surface | `#FFFFFF` | cards, panels |
| ink | `#17231C` | body text |
| muted | `#4F5E54` | secondary text, meta |
| line | `#D6DDD2` | borders, dividers |
| accent | `#24573F` | links, primary buttons, brand green |

Core pairing: green `#24573F` on sage `#F3F5F0`.

**Dark theme** (same token names; `assets/css/garden.css`)

| Token | Dark |
|---|---|
| ground | `#111813` |
| surface | `#18211B` |
| ink | `#E6EBE2` |
| muted | `#A9B5AC` |
| line | `#2C3A31` |
| accent | `#7FC4A0` |

Theme lives only on `<html data-theme="light|dark">` (saved in `localStorage`, applied by the
inline script at the top of the layout `<head>`); with no saved choice, `prefers-color-scheme`
follows the OS. Components use the tokens and never check the theme themselves.

**Fonts** (Google Fonts, `display=swap`, always with fallbacks)

- Headings: **Space Grotesk**
- Body: **IBM Plex Sans**
- Meta, dates, code: **IBM Plex Mono**

Every text/background pair must pass **4.5:1** contrast. Filled stage chips are all at least
**6.5:1** (the floor is light Budding); the Dormant chip has no fill, so its muted text sits on the
page at 6.25:1 light and 8.5:1 dark.

## Growth stages

Six stages on two tracks (epic #66). A note's track comes from its `type:` via `track:` in
`_data/note_types.yml`: concept, index and meta notes are **flower**, projects and work notes are
**food**. Both tracks start the same way and end in a different payoff:

- Flower track: **sprout → budding → bloom**
- Food track: **sprout → budding → fruit**
- Outside the growth path: **dormant** and **composted** are states, not steps

| Stage | Track | Meaning | Chip light (bg / text) | Chip dark (bg / text) |
|---|---|---|---|---|
| `sprout` | both | First notes. Probably wrong in places. | `#E3EFC4` / `#3B5212` | `#263318` / `#D4E8A6` |
| `budding` | both | It clicked. Written in my own words, with an example I've used. | `#F7DFBC` / `#7A3D08` | `#3A2810` / `#F5C98F` |
| `bloom` | flower | Applied in real work. I'd teach it from this note. | `#24573F` / `#FFFFFF` | `#7FC4A0` / `#111813` |
| `fruit` | food | Built, shipped, and used by someone who isn't me. | `#7E3A11` / `#FFFFFF` | `#E6B183` / `#111813` |
| `dormant` | outside | Untended for six months. Resting, not abandoned. | no fill, muted text, dashed `line` border | same, dark tokens |
| `composted` | outside | Retired deliberately, with a note on why and what it taught me. | `#E8E2D6` / `#43351F` | `#2E2A22` / `#D8CDBA` |

Chip colors are tokens (`--chip-<id>-bg` / `--chip-<id>-ink`) at the top of `assets/css/garden.css`;
use the tokens, not the hexes. Copy (labels, `plot`, `empty`) lives in `_data/stages.yml`.

- **Written stages** (`written: true`): sprout, budding, bloom, fruit, composted. Set them in front
  matter. A flower note never says `fruit` and a food note never says `bloom`.
- **Dormant is computed, never written** (`written: false`). `_includes/stage-of.html` shows a note
  as Dormant when its `tended` is older than `site.garden.dormant_after_days` (183, in
  `_config.yml`). The written stage stays in front matter and shows as "resting at Budding". The
  check runs at build time, hence the weekly rebuild.
- A note with no `stage` shows as "Unstaged" on /notes; a note with no `tended` never goes
  Dormant. A `type` missing from `note_types.yml` counts as flower.
- **Composted** always wins over Dormant and needs a non-empty `composted_reason`, shown in the
  note's composted banner.
- `_plugins/stage_check.rb` enforces all of the above (plus `origin` and `log`) as build warnings,
  so the build check fails on a broken note.
- Migration (#71): `seedling` was renamed `sprout`. The old `evergreen` became `bloom` or `fruit` by
  track; no note was evergreen at the time, so none moved. Neither old name is valid any more.

Layouts read the stage through `stage-of.html` (never `page.stage` directly, or Dormant is missed);
never hardcode per-note values.
Every chip shows its stage icon via `{% include stage-icon.html id=... %}` (inline SVG, `currentColor`,
decorative); a new stage needs a `when` branch there.

**Version badge:** `{% include version-badge.html v="1" %}` renders an outlined "v1" chip (tag glyph +
mono text, `--accent`). The nav shows it beside the site name from `site.garden.version` in
`_config.yml`; bump that to change it. On phones it drops to plain text so the name stays on one line.

## Dates

**`YYYY-MM-DD`** everywhere (front matter, data files, filenames). Older notes still use
`DD-MM-YYYY` until #15 converts them — don't copy that format.

## Front matter

Notes live in `_notes/Public/*.md` and get `layout: Post` and `/note/:title` permalinks
from `_config.yml` defaults, so don't set those per note.

```yaml
---
title: "Concept: Vue 3 Composables"   # quote titles containing a colon
feed: show                            # show | hide — lowercase only
date: 2026-03-26                      # planted date, YYYY-MM-DD
stage: budding                        # optional: sprout | budding | bloom | fruit | composted (see Growth stages)
tended: 2026-03-28                    # optional: last meaningful edit, YYYY-MM-DD; drives Dormant
origin: transplant                    # optional: seed | transplant | graft (_data/origins.yml); absent means seed
composted_reason: "Why it was retired" # required when stage: composted, not allowed otherwise
log:                                  # optional tending log, oldest first, one date per entry
  - 2026-03-28: Added the watcher example
format: list                          # optional: list-style note layout
type: concept                         # concept | index | meta | projects | work-notes (shelf on /notes; _data/note_types.yml)
start_here: 1                         # optional: 1–3, order in the /notes "Start here" row
start_here_label: the why             # optional: label after the number on that card ("01 · the why")
start_here_blurb: "One line for the card"  # optional; "{terms}" becomes the Rolodex term count
summary: "One line used on /notes"    # shown in the shelf tables and stage cards (falls back to the excerpt)
---
```

- `origin` is how the note got here, a fact rather than a stage: it shows as words in the
  Growth card ("Transplanted 11 Feb 2025"), never as a chip. A `graft` starts at budding, so its
  ladder skips sprout. Don't backfill it on old notes.
- Link between notes with Obsidian `[[wikilinks]]`, not file paths — they survive
  permalink changes and feed backlinks.
- Filenames: no leading/trailing spaces. Renaming a published note needs a `_redirects`
  line (see #15).
- **Liquid and `{{`:** any note containing `{{` (Vue templates, Handlebars…) wraps that
  code in `{% raw %}…{% endraw %}`, or Liquid eats it (`{{ count }}` renders as nothing or
  a number). Data files are never Liquid-parsed, so `_data/*.yml` values print literally —
  don't add `{% raw %}` there (it would show as text); an include that outputs code from
  data escapes it with `| escape` instead (see `_includes/term-card.html`).

## Rolodex

`/note/Rolodex` (`_notes/Public/Rolodex.md`) is built from `_data/terms.yml`: one entry per
term. `_includes/rolodex-spindle.html` lays out the "spindle" (A–Z tabs, one card, Prev/Next,
topic select, grid) and renders every card with `_includes/term-card.html`; `assets/js/spindle.js`
shows one card at a time with the URL hash (`#term-slug`) as state. Without JS every card shows as
a list. Styled in section 08b of `assets/css/garden.css`. Adding a term means editing only `terms.yml`.
A card links to `docs` (the official docs), then any `resources` (a list of `{ url, label }` for
further reading such as articles), then `note`.
When a term outgrows its card, write it up as a note and set the term's `note:` to its URL.
The homepage Highlights carousel (`_includes/rolodex.html`, `rolodex.css`/`rolodex.js`,
data in `_data/rolodex.yml`) is a separate component that owns the `.rolodex` class.

## Notes index

`/notes` (`pages/notes.md`, `notes_index: true`) is built from note front matter only: shelves
by `type` (`_includes/notes-by-type.html`, labels/order in `_data/note_types.yml`) and plots by
computed stage (`_includes/notes-by-stage.html`), grouped into the Flower, Food and Outside tracks
(group labels in `_data/tracks.yml`). Each stage in `_data/stages.yml` carries `track` (both,
flower, food or outside) and `written` (false only for dormant); its meanings are shared with the
homepage legend, and `plot` and `empty` are the /notes-only lines. Stages on both tracks get
track-specific anchors (`#plot-flower-sprout`), the rest `#plot-<stage>`; the note-page chip
links to the right one. `assets/js/notes-view.js` toggles
`?view=type|stage` and searches. A shown note without a known `type` lands in "Other" and
`_plugins/notes_type_check.rb` logs a build warning. Notes with `start_here` show only in the
"Start here" row and the stage view, not on the shelves, and empty shelves are hidden. The page
renders its own meta line and `<h1>` (the layout skips them when `notes_index` is set).

## Adding content

**New note:** use a template from `_notes/300 Templates/` (excluded from the build), one per
`type`: `Concept.md`, `Project.md`, `Work Notes.md`, `Index.md`. In Obsidian, turn on the core
**Templates** plugin, set its folder to `300 Templates` and its date format to `YYYY-MM-DD`; then
create the note in `_notes/Public/` and run *Insert template*. `{{title}}` and
`{{date:YYYY-MM-DD}}` are filled in on insert (the templates folder is never Liquid-parsed). A
`meta` note is rare: copy any template and change `type`.

Every template starts at `feed: hide` and `stage: sprout`, so a rough note can be committed
without showing up. Before flipping it to `feed: show`:

- [ ] `summary` is one honest line (it's what /notes shows)
- [ ] `stage` matches the note, and `tended` is today
- [ ] at least one `[[wikilink]]` to another note
- [ ] no employer systems, clients, colleagues, ticket numbers or internal code
- [ ] any `{{` in code is wrapped in `{% raw %}…{% endraw %}`
- [ ] no em-dashes; no bracketed `[placeholders]` left
- [ ] build check is clean and the deploy preview shows it on the right shelf and plot

**New Rolodex term** (small enough for a card, no note needed): append to `_data/terms.yml`
(field list at the top of that file). Minimum entry:

```yaml
- term: Term
  topics: [Vue 3]
  stage: sprout                       # terms are concepts: sprout | budding | bloom
  added: YYYY-MM-DD
  my_version: >-
    How it clicked, in my own words.
  definition: >-
    The official explanation.
  docs: { url: "https://…", label: "Docs name" }
```

When a term outgrows its card, write a Concept note and set the term's `note:` to its URL.

**Featured notes:** `start_here` (1–3) plus `start_here_label` / `start_here_blurb` put a note
in the /notes "Start here" row and take it off its shelf. Keep exactly three.

## Repo map

```
_notes/Public/    published notes (from Obsidian)
_notes/000 Inbox, 200 Private   excluded from the build — never publish
_notes/300 Templates   note templates (Concept, Project, Work Notes, Index), excluded from the build
_posts/           long-form posts (/post/:title)
_data/            now.yml (homepage), rolodex.yml (Highlights), terms.yml (Rolodex page),
                  stages.yml (stages, tracks, copy), note_types.yml (/notes shelves, track per type),
                  tracks.yml (track group labels), origins.yml (seed / transplant / graft)
_plugins/         notes_type_check.rb (build warning for notes without a type),
                  stage_check.rb (stage, track, composted_reason, origin and log rules)
_includes/        Nav, Footer, Homepage, Feed, Backlinks, Content, Related, rolodex, rolodex-spindle, term-card,
                  notes-by-type, notes-by-stage, stage-of (computed stage), stage-icon
_layouts/         Post.html (all page types), Stylesheet.html
assets/css/       style.css, main.css, Util.css, fruity.css, rolodex.css, garden.css, vendor/
assets/js/        Search, modeswitcher, Hamburger, rolodex, spindle (Rolodex page), notes-view (/notes)
pages/            index, notes feed, posts feed, lists, 404
script/           check-build.sh (the build check)
docs/             design references — excluded from the build
```

## Do not touch

- `Gemfile.lock` — unless the ticket says so
- `_notes/000 Inbox/`, `_notes/200 Private/` — private, never commit or publish
- Note body content — unless the ticket is a content ticket

## Public-content rule

Everything in `_notes/Public/` and this repo is public and read by recruiters.
**Never name employer systems, clients, colleagues, ticket numbers or internal code** in
notes. Rewrite as a generic example ("a reporting dashboard at work") that keeps the
learning point. If unsure, flag it for the owner instead of publishing it.

**No em-dashes in published copy** (notes, `_data/`, pages, README). Use a comma, colon,
parentheses or a period, whichever fits the sentence. Code comments are exempt.

## Workflow

- One ticket per branch (`feature/`, `fix/`, `docs/`, `chore/`…), from up-to-date `main`.
- Stay inside the ticket's **Scope guard**; note anything else as a follow-up.
- Run the build check before committing; PRs show a Netlify deploy preview.
- Tickets are GitHub issues grouped under epics (label `epic`): start from the open epic, e.g.
  #66 two-track rebrand or #79 /notes critique, and work its sub-issues.
