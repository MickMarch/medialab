# Spec: Torrent results that match the picked title first

Status: Approved
Issue: MickMarch/medialab#197

## Problem

A search for the show Boiling Point (2023) returned its season pack among the
2021 film, music, adult releases, and other shows with an episode called
"Boiling Point". Rows are ordered by seeders alone, so an episode of Bering Sea
Gold with 95 seeders was downloaded by mistake. The show looked like it had no
hits.

## Goal and non-goals

Goal: releases of the picked title come first, and the rest are out of the way
but reachable. Non-goals: hiding results for good, changing the automatic pick
for followed shows, new search sources.

## Design

- **torrent-downloader:** `GET /search/torrents` takes optional `title` and
  `year`. When `title` is given, each result carries `titleMatch`: the title
  parsed from the release name equals the picked title or the alternative
  query (ignoring case, punctuation and "&" against "and"), and a year in the
  name equals the picked year. A movie release may differ by one year. For a
  show the name must also carry a season, an episode or a complete-series
  marker.
- **medialab-orchestrator:** passes both parameters and the field through.
- **medialab-web:** sends the picked title and year, lists matches by
  resolution, and folds the rest under "Other results (N)". With no match the
  fold is open under a line saying nothing matched the title. The order the
  downloader returns inside a scope is kept, where today the page re-sorts by
  seeders.

## Decisions

1. Results are marked, not dropped. Release names use other titles (foreign or
   abbreviated), so a strict filter would hide good ones.
2. The year is not added to a show's search text. Many show releases carry no
   year, so it would lose results.
3. The parameters are optional, so the bot keeps working unchanged.

## Open questions

None.

## Test plan

- Downloader: the names recorded from the real search. The 2023 season packs,
  "S01E04 1080p" and "S01 WEBRip" match; the 2021 film, Bering Sea Gold, A Small
  Light, the EP and the adult release do not.
- Orchestrator: parameters and field pass through.
- Web: matches first, the fold's count, the fold open when nothing matches,
  order kept.

## Rollout

Downloader, then orchestrator, then web. Each works with the older others.
