# Spec: Library page

Status: Approved
Issue: MickMarch/medialab#187

## Problem

The web UI tracks downloads, not the library. A title that did not come from a
medialab job cannot be deleted or replaced there, so the user does it in
Windows folders, which leaves medialab and Jellyfin out of step.

Measured on the live setup: Jellyfin holds 73 movies and 21 shows with 516
episodes. Two movies have no TMDB id. Five movies are single files in the
library root instead of a folder of their own. No folder holds a video that
Jellyfin does not show.

## Goal and non-goals

Goal: a Library tab that lists everything Jellyfin holds and lets the user
open, delete and replace it, whether or not medialab downloaded it.

Non-goals: playing media (Jellyfin does that); renaming files by hand;
compressing media (#207); anything in the Discord bot, which is for quick
remote downloading.

## Design

### The page

`/library`, between Watchlist and Jobs in the menu, and a start page choice.
A Movies / Shows / All toggle, a filter box, and a sort: title, newest, largest.
One line per title, as on Search: poster, title, year, Movie or Show label,
quality, size, date added.

| Action | Movie | Show |
|---|---|---|
| Open page | cast, details | cast, details |
| Browse episodes | - | seasons and episodes, missing ones marked, as today |
| Delete | the movie | the show, a season or an episode |
| Replace | pick another release | per season or episode |

A title without a TMDB id is listed with what Jellyfin knows and can be
deleted. Replace is not offered, since there is nothing to search by.

### Deleting

Works on what is on disk, not on job records.

1. The gateway resolves each item's path from Jellyfin to its own media mount,
   using `MEDIA_HOST_DIR` as the host's name for it. It refuses anything
   outside the library folders, the folder itself, a link, and a file another
   title uses.
2. The user sees the exact files, the size, and the torrent if one is still
   there, then confirms. Deleting is permanent, and the dialog says so.
3. A movie in its own folder goes with the folder. A movie that is a single
   file in the library root goes with the files that share its name; nothing
   else in the root is touched.
4. Any medialab job for the same files becomes DELETED, and Jellyfin is told.
5. An episode of a show on Auto-download is marked ignored, so it is not
   fetched again. Deleting a whole show asks whether to stop Auto-download too.

A movie or an episode can be there in several versions, which Jellyfin shows
as one title. Each is listed with its quality and size and can be deleted
alone; an episode with a version left does not count as deleted.

### Replacing

Opens the usual torrent list. The old files stay until the new ones are in the
library, then they are removed: the "replace when done" step that
`auto-download` builds for cam movies. A failed download changes nothing.

### Services

| Service | Adds |
|---|---|
| medialab-jellyfin | `GET /library/titles`: id, TMDB id, title, year, path, size, resolution, date added |
| medialab-orchestrator | `GET /library`, `POST /library/deletion-plan`, `POST /library/delete`; path mapping and safety checks |
| medialab-web | the page |

## Decisions

1. Jellyfin is the source of the list. Rejected: scanning folders, which would
   disagree with what the user sees when watching.
2. Two steps: list and delete first, replace after Auto-download, which builds
   the part it needs.
3. Delete for good, with the exact files shown. Rejected: a recycle folder,
   which frees no space.
4. Fixing a wrong match stays in Jellyfin (Identify) for now. Two titles are
   affected, and it is one menu there.

## Open questions

None.

## Test plan

- medialab-jellyfin: titles with and without a TMDB id, size of a multi-file
  show, paging.
- medialab-orchestrator: path mapping from Windows to the mount; refuses the
  library root, `..`, and links that lead outside; single-file movies take only
  files sharing the exact name; jobs become DELETED; episodes on Auto-download
  become ignored; a file that is already gone is not an error.
- medialab-web: toggle, filter, sort, plan then confirm, titles without an id.

## Rollout

contracts, jellyfin, orchestrator, web. Remove it if deleting still happens in
Windows folders a month later.
