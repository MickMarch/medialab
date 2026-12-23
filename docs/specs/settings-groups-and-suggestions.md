# Spec: settings in groups, and suggestions while typing

Status: Approved
Issue: MickMarch/medialab#237

## Problem

Settings are one long page of about 30 rows named by their keys, sorted by the
service that owns them. Someone looking for Discord messages did not find them.
Search shows Titles, Movies, Shows and People side by side, though Movies and
Shows are kinds of titles. Nothing appears until a name is typed out and sent.

## Goal and non-goals

Goal: every setting is under a group a person would look in; search asks "titles
or people" first; names are suggested while typing.

Non-goals: new settings, except the switch for a person's messages; suggestions
in Discord; correcting typing mistakes.

## Design

### Settings

Groups at the top in the style of the search choices, one shown at a time, each
with its own address (`/settings?group=discord`).

| Group | Holds |
|---|---|
| Appearance | theme, light or dark, start page, sign out |
| Discord | people, messages, how much a message says, address of this page |
| Downloads | resolution, lower resolution allowed, language, language filter, seeders, search time |
| Auto-download | delay, seeders, how often it looks, season packs, movies out at home |
| System | retries, checks, caches, everything else |

- A setting shows a plain name; its key stays visible, small, below it.
- A setting that no group names appears under System, so none can disappear.
- Each approved person has a **Messages** switch beside their name. The gateway
  says per person whether messages are on.
- Links to a section (the warning banner, the doctor) open the right group.

### Search

First choice: **Titles** or **People**. Under Titles a second one: **All**,
**Movies**, **Shows**, on its own row below. The last choice is remembered, as today.

### Colours

What is chosen gets a colour of its own, `--selected`, from the palette of the theme
and different from the colour of buttons and links. Both rows of Search, the groups
in Settings and the other choices of this style use it, with bold text.

| Theme | Colour | Light | Dark |
|---|---|---|---|
| Slate | purple | `#8e4ec6` | `#d19dff` |
| Catppuccin | teal | `#179299` | `#94e2d5` |
| Rose Pine | iris | `#907aa9` | `#c4a7e7` |
| Gruvbox | blue | `#076678` | `#83a598` |
| Flexoki | purple | `#5e409d` | `#8b7ec8` |

Text on it reaches 4.5:1 and the tab stands out from the page by 3:1, both tested.

### Suggestions

- From 3 letters, after a pause of 300 ms, up to 7 names under the box: small
  picture, name, year, movie or show. Only of the kind chosen.
- Names that start with the text come first, then the most popular.
- Picking one opens it at once. Enter without picking searches as today.
- Arrow keys, Enter and Escape work; so does touch.
- A slow or failed answer shows nothing and never blocks the search. An old
  answer never replaces a newer one.
- `GET /search/suggest?query=&kind=` on the gateway, from TMDB through the
  downloader, cached, with its own limit so that typing does not use up the
  limit of searching (20 a minute today).

Tried on the live system: an answer takes about half a second. "armag", "army of" and
"do no h" put the wanted title first and "zend" finds Zendaya. With "arm" TMDB
returned titles with the word "arm", not Armageddon. Three letters are often too few.

## Decisions

1. Groups of the web page, not of the services. Rejected: a group per service,
   which is what makes it hard now.
2. TMDB's search. Rejected: a downloaded list of all titles, which finds "arm"
   but needs a daily update and its own storage.

## Open questions

None.

## Test plan

- medialab-web: every setting the services declare has a group and a name, or is
  under System; each group opens by its address; the two search choices; the list
  of suggestions, empty, failed and late.
- medialab-orchestrator, torrent-downloader: order, kind, limit, cache; messages
  on or off per person.

## Rollout

contracts, torrent-downloader, orchestrator, web.
