# Spec: names that follow Jellyfin's documentation

Status: Approved
Issue: MickMarch/medialab#216

Builds on [jellyfin-naming](jellyfin-naming.md), which places new downloads.

## Problem

- A second copy of a movie or episode gets the same name as the first and
  overwrites it, or sits beside it under one name when the extension differs.
  Jellyfin supports several versions of both, told apart by a label.
- 28 of 73 movies and 3 of 21 shows here were in the library before medialab
  named things and keep their release names. Anyone who installs medialab with
  a library of their own has the same problem, on a larger scale.
- Movies in parts, separate audio tracks and two subtitle formats are misplaced
  or thrown away.

Checked on 2026-12-22 against Jellyfin's movies and shows pages, and against
the source of the Jellyfin version installed here:

- Versions of a movie are grouped only when every file in the folder starts with
  the folder's name. One odd name and none are grouped.
- Labels sort by quality only when they look like `1080p`; `4K` does not.
- Watched marks and progress of episodes are stored under the show's ids. Those
  of most movies are stored under Jellyfin's own item id, which comes from the
  path: of 48 movies with a position here, 40 were. A rename can lose them, so
  they are saved first and put back after.

## Goal and non-goals

**Goal.** Every new download, and every existing title the user agrees to
rename, has a documented name; no download silently replaces another.

**Non-goals.** Renaming anything without a preview. Fixing titles Jellyfin has
matched wrongly. Moving titles between libraries. Edition labels such as
Director's Cut, which release names do not carry reliably.

## Design

### Names

```
Movies/Dune (2021) [tmdbid-438631]/Dune (2021) [tmdbid-438631] - 2160p.mkv
Movies/Dune (2021) [tmdbid-438631]/Dune (2021) [tmdbid-438631] - 2160p.en.srt
Movies/Dune (2021) [tmdbid-438631]/Dune (2021) [tmdbid-438631] - 1080p.mkv
Shows/Silo (2023) [tmdbid-125988]/Season 01/Silo S01E01 - 1080p.mkv
```

- A movie carries its TMDB id in the folder and the file name, a show in the
  folder. The job has the id from the search, so nothing is looked up again. No
  id: none is written.
- Every new file gets its quality as the label. Unknown quality: no label.
- The quality comes from the release name; an existing file's from Jellyfin,
  which has measured it.
- The same quality twice: the second is labelled `1080p (2)`.
- A new file for a title that is already there goes into the folder Jellyfin
  has for it, not a second one beside it.
- Parts of a movie become `- 1080p-cd1`, `- 1080p-cd2`.
- Audio tracks, `.ssa` and `.sup` files travel with their video, as subtitles do.
- A name without a label is also as documented, so the 45 movies and 18 shows
  that already follow the docs are left alone. A new file in such a folder starts
  with that folder's name, without an id.

### Downloading what is already there

| What is there | What happens |
|---|---|
| Nothing | Downloads as now |
| Only a cam | Replaced without asking, once the new one is in the library |
| Anything else, movie or episode | The download step asks: **Keep both** or **Replace** |
| Auto-download | Never adds a second copy; replaces only a cam |

"Replace" uses the replace-when-done step: the old copy goes only after the new
one is in the library. Until that step exists (it comes with Auto-download),
only Keep both is offered. The choice is stored on the job. If a job without
one finds a copy there, it keeps both.

A copy is a cam when its job's release name says so. Jellyfin cannot tell, so a
cam that medialab did not download is asked about.

### Tidy names

A button on the Library page, for the whole library or one title. Setup and the
README mention it for people who bring a library; nothing starts by itself.

1. **Preview.** Each title that would change, old name above new, with a
   checkbox. Titles left alone are listed with the reason.
2. **Rename.** The chosen titles, one at a time, with progress. A title moves
   completely or not at all. Jellyfin is told after each.
3. **Check.** After the first title, and then after every ten, each must be
   listed under its new name with the same TMDB id. Only then are the saved
   watched marks and positions put back and does the run go on. If Jellyfin does
   not follow within 15 minutes, the run stops and says so.
4. **Undo.** Every move is written down before it is made. The last run can be
   undone, and an interrupted one continued.

Every folder is renamed, also a documented one that lacks the id. Copies of a
movie with the same TMDB id are joined in one folder as its versions; pictures
and text files that the joined folder already has stay in the old one.

A title is left alone when:

- Jellyfin has no TMDB match for it, or no year;
- two shows would end up in one folder;
- it is a disc folder (`VIDEO_TS`, `BDMV`);
- it lies outside the media folder, is a link, or shares a file with another title;
- a torrent in qBittorrent still uses its files, or someone is watching it.

An episode whose number is unknown, or on which Jellyfin and the file name
disagree, keeps its file name while its folder is renamed.

Renames stay on one drive, so they take no time or space, and never overwrite: a
taken name stops that title. Files that are not recognised move along with their
folder. Jobs are updated with the new paths, so deleting keeps working.

A torrent client medialab does not know about cannot be checked. The preview
says that renaming breaks seeding from this folder in other programs.

### Services

| Service | Adds |
|---|---|
| medialab-contracts | the existing-copy choice on the download request; preview, run and undo models |
| medialab-jellyfin | watched marks for a title, to compare before and after; what is playing now |
| medialab-orchestrator | labels and existing folders in `services/rename.py`; the preview as a pure function over a listing; the run, its record and undo |
| medialab-web | Keep both or Replace in the download step; the Tidy names page |

The bot is not changed: it keeps both when a copy is there and says so.

## Decisions

1. Older titles are renamed too, shown first (user).
2. It must work for any library, not only this one (user).
3. Ask on a second copy, except a cam (user).
4. Always label new files. Rejected: labelling only from the second copy on,
   which means renaming the first each time and leaves Jellyfin's default
   version to chance.
5. `2160p`, not `4K`, because Jellyfin sorts only the former.
6. A page with a preview rather than a script, so it can be used from a phone
   and nobody has to edit a command. The same steps are gateway endpoints.
7. Copies are not made first. The record of moves is the way back; a copy of
   a whole library would not fit.

8. Names carry the TMDB id (user), because it is more reliable. Jellyfin does
   not show it: its screens use the title from TMDB, and the version list shows
   only the label. Rejected: names without it, which read better in a folder.

9. All folders are renamed, and copies of a movie are joined (user). The first
   design left those with a documented name unticked and refused to join.

## Open questions

None.

## Test plan

- medialab-orchestrator: labels, the same quality twice, an existing folder with
  another name, parts, audio tracks; a second copy never overwrites; each reason
  for leaving a title alone; a preview changes nothing; undo restores every path
  exactly; an interrupted run continues; jobs follow the new paths.
- medialab-jellyfin: watched marks per user; nothing playing.
- medialab-web: the choice appears only when there is a copy; preview, reasons,
  progress and undo.
- By hand: a dry run over this library, then one title that has been watched,
  checked in Jellyfin before the rest.

## Rollout

contracts, jellyfin, orchestrator, web. New downloads first, then Tidy names.
Remove Tidy names if it is only ever used once and setup does not need it.
