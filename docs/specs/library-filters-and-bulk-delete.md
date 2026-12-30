# Spec: Library page: sorting, filters and deleting several titles

Status: Approved
Issue: MickMarch/medialab#256 (sorting and filters), MickMarch/medialab#255 (deleting several)

## Problem

The Library page has three sorts, a Movies / Shows switch and a name box, and
deletes one title at a time. With 115 titles, "what did we watch already that
takes the most room" takes opening titles one by one.

Measured on the live library (89 movies, 26 shows) through the Jellyfin API:

| Known to Jellyfin | Movies | Shows |
|---|---|---|
| Genres, cast, rating | 87 | 26 |
| Length | 89 | 5 |
| Running or ended | - | 26 |
| Audio language | 47 to 49; "undetermined" for 40 | not measured |
| Watched | per Jellyfin user, of which there are two | same |

## Goal and non-goals

Goal: find titles in the library by what they are, and delete a selection after
seeing everything that goes.

Non-goals: deleting several seasons or episodes across titles (a title still
opens for that); saved filters; the bot, since upkeep is for the web UI.

## Design

### Sorting

A choice and a direction button. Titles without the value come last either way.

| Sort | First direction |
|---|---|
| Name | A to Z |
| Date added | newest |
| Size on disk | largest |
| Release year | newest |
| Rating (TMDB score, as Jellyfin has it) | highest |
| Length | shortest; movies only |

### Filters

A **Filters** button beside the sort opens them; the number in use is on the button.
What is chosen shows as chips above the list, each with a cross, and "Clear all".
Everything is in the address, so Back and a bookmark work.

| Filter | Choices |
|---|---|
| Genre | those in the library, several |
| People | type a name, suggestions from the library; actors and directors, several |
| Watched | watched, not watched |
| Quality | 4K, 1080p, 720p, SD |
| Years | from, to |
| Length | under 90 minutes, 90 to 120, over 2 hours; movies only |
| Show status | running, ended; shows only |

- Filters narrow each other. Two genres or two people mean titles with both;
  two qualities mean either, since a title has one.
- Jellyfin names show genres differently ("Action & Adventure", "Sci-Fi &
  Fantasy", "War & Politics"). Each counts as both of its halves, so Action finds
  movies and shows.
- Watched means by anyone in Jellyfin; a show is watched when one person saw all
  of it. medialab does not know which Jellyfin user is looking at the page.
- The name box and the Movies / Shows switch stay as they are. The line with the
  number of titles and their size counts what is shown.

### Deleting several titles

1. **Select** puts a checkbox on every row. A bar at the bottom says "3 selected,
   24 GB", with **Select all shown**, **Cancel** and **Delete**. A filter hides rows
   but never keeps a hidden one selected.
2. **Delete** shows one dialog: every title with its size, opening to its files; the
   total; and the titles that cannot be deleted, with the reason. One checkbox,
   "Also stop following these shows", when some are followed. It says that this
   cannot be undone.
3. The page deletes them one after another with the delete that exists, each
   checked again against what was shown, and says "3 of 12". A title that changed or
   fails is kept and named at the end; the others go on. Closing the page stops
   after the current title.

At most 50 titles at a time.

### Services

| Service | Adds |
|---|---|
| medialab-contracts | `LibraryTitle`: genres, people, rating, length, running or ended, watched; a request and response for several plans |
| medialab-jellyfin | `GET /library/titles?details=true` fills them. Without it the answer is as today, because cast makes it several times larger and other callers do not need it |
| medialab-orchestrator | passes `details` on; `POST /library/deletion-plans` for up to 50 titles, from one listing of the library |
| medialab-web | the page |

## Decisions

1. No audio language filter: it is unknown for nearly half of the movies, so it
   would hide titles that do have English.
2. No age rating filter: the library mixes Canadian and US ratings, and a list of
   both would be confusing. It can come when a mapping is worth it.
3. The page deletes title by title through the existing delete. Rejected: one call for
   all, a second path for the most dangerous thing medialab does, which could also
   run longer than a request may.
4. No typing "delete" to confirm. The dialog lists everything, and the button is
   red and not the one in focus.

## Open questions

None.

## Test plan

- medialab-jellyfin: details only when asked; watched by one of two users; titles
  without genres, people or length.
- medialab-orchestrator: plans for several titles equal the single plans; a refused
  title does not stop the others; more than 50 is refused.
- medialab-web: each sort in both directions with missing values last; each filter,
  and several together; a show genre counts as both halves; hidden rows are not
  selected; the dialog lists refused titles; a failure in the middle continues; 320
  and 384 px without sideways scroll.

## Rollout

Two steps, each useful by itself: sorting and filters (contracts, jellyfin,
orchestrator, web), then deleting several (contracts, orchestrator, web).
