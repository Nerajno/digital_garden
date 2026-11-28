---
title: "Concept: State Machines"
feed: hide
date: 2026-11-28
tended: 2026-11-28
stage: sprout
type: concept
summary: "A thing that can only be in one named state at a time, and only moves along the paths you allow."
---

## My version

[How it clicked, in my own words. An analogy or a comparison to something I already know.]

## Official definition

A finite state machine is a model with a fixed set of **states**, exactly one of which is current, and a set of **transitions** that move it from one state to another in response to an **event**. Anything not listed as a transition can't happen. ([Wikipedia: Finite-state machine](https://en.wikipedia.org/wiki/Finite-state_machine))

Four words do the work:

| Word | Means | In this garden |
|---|---|---|
| State | where it is right now | `budding` |
| Event | what happened | I rewrote the note in my own words |
| Transition | the allowed move for that event | `sprout` → `budding` |
| Guard | a rule that can block a move | a concept note can't become `fruit` |

## Example I've used

This garden. Every note's growth stage is a small state machine:

```
                 ┌──► bloom    (flower track: concepts, indexes)
sprout ──► budding
                 └──► fruit    (food track: projects, work notes)

any stage ──► composted        (final, needs a reason)
any stage ··► dormant          (computed: untended for 183 days)
dormant   ··► written stage    (tend the note again)
```

The written moves live in front matter (`stage: budding`). The guards live in a build plugin that refuses impossible states:

```ruby
if stage == "fruit" && track == "flower"
  warn.(doc, "is type '#{doc.data["type"]}' (flower track) but has stage 'fruit'")
end
```

Dormant is the interesting one: nobody writes it. It's a **derived state**, worked out from the data each time the site builds, so it can't drift out of sync with `tended`:

{% raw %}
```liquid
{%- if so_note.stage == "composted" -%}
composted
{%- elsif so_days > site.garden.dormant_after_days -%}
dormant
{%- else -%}
{{- so_note.stage -}}
{%- endif -%}
```
{% endraw %}

Order matters there: composted is checked first, so a retired note never shows as merely resting.

## Where it shows up

- Booleans that travel in packs: `isLoading`, `isError`, `isDone` on the same component usually means one `status` with three values, and no way to be loading and errored at once.
- UI flows: a form is `idle → submitting → success | error`; a modal is `closed → open → closing`.
- Anything with "can't go back" rules: orders, tickets, approvals, a note's growth stage.
- Smell to watch for: an `if` that checks two flags to work out where you are. Name the state instead.

## Related

- [[Garden Design Decisions]]
- [[Concept - Vue 3 Composables]]
- [[Rolodex]]
