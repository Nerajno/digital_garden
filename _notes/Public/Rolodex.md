---
title: The Rolodex
feed: show
date: 2026-03-28
stage: budding
tended: 2026-10-09
type: index
liquid: true # runs the spindle include and script tag; see _plugins/content_check.rb
start_here: 2
summary: "Terms I understand, in my own words."
start_here_label: the words
start_here_blurb: "{terms} terms I actually understand, in my own words."
---

This page is a living index of terms, concepts, and ideas I've encountered and actually understood. It's not a glossary of definitions I've copied; each entry is written in my own words once something has clicked. Think of it as a personal vocabulary: the language I've picked up while building, reading, and figuring things out. New entries get added whenever a concept earns its place.

{% comment %} Built from _data/terms.yml by _includes/rolodex-spindle.html: add a term there, not here. {% endcomment %}

{% include rolodex-spindle.html %}

<script src="{{ '/assets/js/spindle.js' | relative_url }}?v={{ site.time | date: '%s' }}" defer></script>
