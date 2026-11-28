---
title: "Stage fixture"
feed: hide
date: 2026-11-27
type: meta
summary: "Visual check for the six stage chips. Never published."
---

<!--
Stage fixture (#66, ticket 4). One block per stage for checking chips in both
themes. This folder is excluded from the build, so this file ships nothing.

To look at it: copy it to _notes/Public/, run `bundle exec jekyll serve`, open
/note/_stage-fixture, toggle the theme (and a greyscale filter in devtools),
then delete the copy. `feed: hide` keeps the copy off /notes and out of
stage_check.rb while you look.
-->

## Sprout

<span class="stage-chip stage-chip--sprout">Sprout</span> Both tracks. Hand-written. First notes, probably wrong in places.

## Budding

<span class="stage-chip stage-chip--budding">Budding</span> Both tracks. Hand-written. It clicked, with an example I've used.

## Bloom

<span class="stage-chip stage-chip--bloom">Bloom</span> Flower track only (concept, index, meta). Hand-written.

## Fruit

<span class="stage-chip stage-chip--fruit">Fruit</span> Food track only (projects, work-notes). Hand-written.

## Dormant

<span class="stage-chip stage-chip--dormant">Dormant</span> Outside the path. Computed from `tended`, never written in front matter.

## Composted

<span class="stage-chip stage-chip--composted">Composted</span> Outside the path. Hand-written, and needs `composted_reason`.
