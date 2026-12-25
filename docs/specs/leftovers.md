# Spec: Clean up leftovers

Status: Shipped
Issue: MickMarch/medialab#219

## Problem

Files stay behind that belong to nothing, and removing them takes someone who
knows where to look. Seen on the live system: a fake `.exe` that sat in staging
for months, finished downloads left in staging after their job was deleted
(about 10 GB), and a torrent in qBittorrent whose files and job were gone.

The library today, after Tidy names, holds these:

| Leftover | Count |
|---|---|
| Folders with no video (Barbarian, Demon Slayer, the old Dune: Part Two folder) | 3 folders, 39 small files |
| Text files from torrent sites | 19 |
| Sample videos (Superman, Call Me by Your Name) | 2, about 410 MB |
| Staging, qBittorrent | none |

Two of the three folders have one cause: deleting a download from Jobs removes
the video and leaves the subtitles, pictures and `.nfo` files next to it.
Delete on the Library page already takes those along.

## Goal and non-goals

Goal: one page lists what is left over, why, and its size, and removes what the
user picks. Deleting a download stops making new leftovers.

Non-goals: cleaning by itself or on a schedule; finding duplicate or
low-quality titles; anything outside the media folder and qBittorrent; undo.

## Design

### What counts as a leftover

| Kind | Rule | Ticked |
|---|---|---|
| Folder without a video | A title folder with no video anywhere in it, and only subtitles, pictures, metadata and text | Yes |
| The same, with other files in it | Any file of another type | No |
| A folder whose only video is named `sample` | | No |
| Text or link file from a torrent site | `.txt`, `.url`, `.htm`, `.html` in a title folder, not named after one of its videos, under 20 kB and not in a subtitle folder | Yes |
| Sample video | Named `sample`, or ending in it, and under a tenth of the size of the title's largest video | Yes |
| The same, but with an episode number in its name | Could be an episode | No |
| Program in a title or staging folder | `.exe`, `.scr`, `.bat`, `.cmd`, `.msi`, `.lnk` | Yes |
| Staging, already in the library | Every video in it has a file of the same size in the library folder of the title it is named after, or was placed in | Yes |
| Staging, anything else with a video | "The library has no copy of this" | No |
| Staging, no video | Only files of no use without one | Yes |
| Staging, holds files medialab does not know | An archive, for example | No |
| Torrent whose job is finished or deleted | qBittorrent still lists it | Yes |
| The same, never finished, of a dismissed job | Its partial files would lose their torrent | No |
| Torrent medialab never had a job for | "Not added by medialab" | No |

Removing a torrent leaves its files, which are then judged on their own.

An unknown thing is shown unticked rather than hidden or guessed at.

### Never listed

- Files or torrents of a job that is not finished, or needs attention: Jobs
  has the actions for those.
- A torrent that is still downloading, and the files of any torrent
  qBittorrent still has. Removing the torrent comes first.
- Anything changed in the last hour.
- Anything while Tidy names is running.
- A folder that cannot be read in full, or that has a link in it.
- Links, and anything outside the library and staging folders.

### The page

"Clean up" next to "Tidy names" in Settings > Maintenance. Items are grouped by
kind, each with its reason, its size and its files on request. A total follows the
ticks. The button names the count and size, and a dialog repeats them and says
that deleting is permanent.

### Services

| Service | Owns |
|---|---|
| medialab-contracts | `Leftover` (kind, title, reason, files, size, ticked, fingerprint), list, request and result |
| medialab-orchestrator | The rules, `GET /library/leftovers`, `POST /library/leftovers/remove`, and the fix to deleting a download |
| medialab-web | The page |
| medialab (root) | `bin/medialab-doctor.sh` prints the count and names the page; never a failure |

Deleting takes `files_lock`, works the list out again, and skips an item whose
fingerprint no longer matches, saying so. One failure does not stop the rest.
When the media folder is missing or empty the page says so and lists nothing.
Jellyfin is told about each library folder that changed.

### Deleting a download

Deleting a job also removes the files that carry its videos' names, with the
rule the Library page uses. The folder goes with them once it holds nothing but
pictures, metadata and text; an archive or music in it keeps it. Videos go
first, so one that is playing keeps everything that belongs to it. The confirmation lists them.

## Decisions

1. A page with a preview, no automatic cleaning. A leftover can be the only
   copy, as White Chicks was. Rejected: a nightly job.
2. Delete for good, as the Library page does. Rejected: a recycle folder, which
   becomes the next leftover.
3. Fix the cause as well as the result. Rejected: the page alone, which would
   have to be used after every deletion.
4. "The library has its own copy" is decided by file size, not by title. The
   same title can be another version.
5. Tidy names keeps leaving the second set of pictures in the old folder. It
   deletes nothing, by its own rule; this page lists that folder.

## Open questions

None.

## Test plan

- medialab-orchestrator: one test per row of the two lists above; a changed
  item is skipped; one failure leaves the others done; a missing drive; a
  folder that gains a video between preview and delete stays; deleting a
  download of a movie, of one of two versions, and of one episode.
- medialab-web: groups, ticks, total, dialog, nothing left over, errors.
- By hand: run against a names-only copy of the real library first.

## Rollout

contracts, orchestrator, web, then the doctor. No
migration. Remove the page if it finds nothing for a few months.
