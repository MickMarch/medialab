# Spec: Discover first, with seasonal and Kids lists

Status: Approved
Issue: MickMarch/medialab#241

## Problem

The web UI opens on Search, which also takes a place in the menu, while most
visits start by browsing. Discover has one list that is not a genre, Trending
this week, and it looks like a genre.

## Goal and non-goals

Goal: open on Discover, search from anywhere through an icon, and offer lists
that fit the time of year and children.

Non-goals: a child account or parental lock; lists people make themselves; the
Discord bot's lists; seasons of the southern hemisphere.

## Design

### Menu

Discover, Watchlist, Library, Jobs, Settings, then a magnifying glass that
opens the Search page. What to search for (all titles, movies, shows, people) is
one dropdown inside the search bar, before its button. The icon has the label "Search" for screen readers and
the selected colour while Search is open. The start page defaults to Discover.
An earlier choice is forgotten once: saving any look had stored the old default,
so the two cannot be told apart.

### Titles already in the library

The badge shows on the row, the opened card and the title's page. A movie then
says "Already in your library." and offers only Another version..., which opens
the list; a show offers Download more..., which opens its episodes, where each
says whether it is there.

### The list

```
Trending this week
Christmas            only in season
Kids
------------------
Action
Adventure
...
```

The divider is an `<hr>` inside the select, which browsers draw as a line and
nobody can choose. One that does not know it shows nothing in its place.

### Lists

| List | Shown | Movies | Shows |
|---|---|---|---|
| Valentine's | 1 to 14 February | romance, out at home: popular and best rated in turn, best rated without animation | not offered |
| Summer | 21 June to 31 August | keywords summer, summer vacation; no horror | not offered |
| Halloween | 1 to 31 October | keyword halloween | keyword halloween |
| Christmas | 20 November to 31 December | keyword christmas | keyword christmas |
| Winter | 1 January to 19 March, except while Valentine's is shown | keywords winter, snow; no christmas, no horror | not offered |
| Kids | always | genre Family, rated G or PG in the US | genre Kids |

Days are those at home (`TZ`), not UTC. At most one seasonal list is shown. In between there is none.

"Best rated" needs 3000 votes, so a film with a handful of perfect scores does
not lead. A title in both halves of Valentine's appears once on a page.

### Services

| Service | Owns |
|---|---|
| medialab-contracts | `DiscoverList` (trending, valentines, summer, halloween, christmas, winter, kids), the lists on `GenresResponse` |
| torrent-downloader | what each list asks TMDB, and which are in season; `list` on `GET /discover/{media_type}` |
| medialab-orchestrator | passes it on, with the library flags as today |
| medialab-web | the menu, the select, the names |

`list` and `genre` together are refused. A list out of season still answers
here; the page shows Trending for one that is not on offer. Lists are cached like Discover today.

## Decisions

1. Only seasons with enough good matches (user). TMDB has 8 movies tagged
   spring and 11 autumn, against 449 for Christmas.
2. Valentine's is a mix of popular and classic romance (user) instead of the
   keyword, which has 27 movies.
3. Seasonal shows only for Halloween and Christmas. The romance tag on shows
   leads with children's cartoons and Better Call Saul.
4. Kids uses the US rating as well as the genre. It is a list, not a lock, and
   the page does not promise more.
5. Search stays a page. Rejected: a box that opens over the page, which would
   need its own results view.

## Test plan

- contracts: the lists and their values.
- torrent-downloader: the season on the first and last day of each, and between
  them; Valentine's over Winter; the query of each list; the mix without
  duplicates; list with genre refused; a list not offered for shows refused.
- medialab-orchestrator: the list is passed on and flagged.
- medialab-web: menu order and icon label; start page default and a stored
  choice; the divider; a list in the address; page two keeps the list.

## Rollout

contracts, torrent-downloader, medialab-orchestrator, medialab-web. No migration.
