# Spec: Auto-download, one list for shows and movies

Status: Approved
Issue: MickMarch/medialab#205, MickMarch/medialab#215 (one-tap download)

## Problem

The watchlist has two kinds of entry that look alike and behave differently.
Following fetches a show's episodes by itself. Saved is only a bookmark, and
the user never wants a bookmark: a title is put on the list to be downloaded.
Movies can only be saved, so someone has to notice the digital release, search
and pick. The live list holds 16 followed shows and 10 saved movies.

This reverses the non-goal "following movies" in [watchlist.md](watchlist.md).

## Goal and non-goals

Goal: one action, **Auto-download**, for shows and movies. A title on the list
is searched for and downloaded by itself. A movie takes a quality (home
release, or cam until then) and a target resolution. Shows keep everything
they have today: start point, resolution, numbering, season packs, retry.

Non-goals: bookmarks; upgrading resolution after a download; more than one
list or per-user lists; picking among candidates; the messages about finished
downloads ([media-notices.md](media-notices.md)).

## Design

### Words the user sees

| Today | Becomes |
|---|---|
| Save, Unsave, Follow, Unfollow | Auto-download, Stop auto-download |
| Badges Saved, Following | Badge Auto, or Paused |
| Watchlist tabs Saved, Following | One list with a Movies / Shows / All toggle |

The page stays "Watchlist". Turning a title on opens the picker in place, as
Follow does now. "Paused" shows on the Watchlist page; the other pages say
"Auto" for every title on the list.

### Movie options

| Option | Values | Default |
|---|---|---|
| Quality | **Home release**: wait for the digital or disc version. **Cam until then**: take a cinema recording as soon as one exists, replaced later | Home release |
| Resolution | 4K, 1080p, 720p, with the existing lower-resolution fallback setting | 1080p |

### When a movie is searched

| Stage, from TMDB release dates | Home release | Cam until then |
|---|---|---|
| Before the cinema release | waits | waits |
| In cinemas, no home release yet | waits | searches for a cam |
| Out at home (digital or physical, any region) | searches for a home release | the same, replacing the cam if there is one |

- A movie with no home date on TMDB counts as out at home a fixed time after
  its cinema release (`movie_home_fallback_days`), so an old film with thin
  data is not stuck forever. So does a film long past its cinema release whose
  only home date is a reissue to come.
- Before the home date only releases labelled cam, telesync, telecine or
  screener are accepted. A "WEB-DL" that appears before one can exist is a fake.
- Once out at home, pre-release captures are refused, as they are today.
- A pick must match the title and year with the matcher from
  [torrent-title-match.md](torrent-title-match.md). Nobody looks at an
  automatic pick, so a doubtful match is not taken. The year is read from TMDB
  at each search; without one nothing is picked.
- Each movie is searched at most once per `movie_check_interval_hours`.

### Life of a movie on the list

```
waiting -> searching -> downloading -> done, leaves the list
                             |
                             +-- was a cam -> has cam -> searching (home) -> replacing -> done
paused: skipped by the poll at any point
```

- A cam is deleted only after the home release is in the library. Redo
  deletes first, so this is a new "replace when done" step built on the same
  deletion plan. If the new download fails, the cam stays. What goes is noted
  with its size and date, so a file that takes the name later is not deleted,
  and only the video and its subtitles go when the folder holds anything else.
- Every submission is recorded, so a deleted or failed job is not fetched
  again until Retry. Pressing Download by hand on a listed movie counts as its
  download.
- A movie already in Jellyfin is not downloaded; the picker says so.
  Auto-download never adds a second copy by itself. Keep both or Replace is
  asked only when the user presses Download. A cam on the list being replaced
  by its home release is the one exception.

### One-tap download

A title, season or episode gets two buttons:

| Button | Does |
|---|---|
| **Download** | Picks the best release at the preferred resolution, with the same picking step as Auto-download |
| **Choose** | Opens the list of search results, as today |

When Download finds nothing at the preferred resolution, nothing is downloaded
yet. It names the best lower one and asks:

> No 1080p found. Best available: 720p, 3.2 GB.
> **Download 720p** | **Choose from list**

With nothing at any resolution it says so and offers Choose. This holds
whatever `pick_resolution_fallback` says: that setting is for automatic picks,
where nobody is there to ask.

A release that another job already has is refused with the reason, instead of
being downloaded a second time.

### Services

| Service | Owns |
|---|---|
| medialab-contracts | `MovieQuality`, movie options and state on `WatchlistItem`, `release_quality` on the pick |
| torrent-downloader | `GET /discover/movie/{id}/availability` (cinema date, home date); `quality`, `title` and `year` on the pick endpoint, which must match the release name |
| medialab-orchestrator | movie rows, the movie part of the poll, replace when done, migration |
| medialab-web | the picker, the single list, badges |
| medialab-bot | one tap Auto-download with the defaults, and stop |

Movies run in the existing follow poll with its seeder floor and the
same VPN check as every download.

### Existing entries

- Followed shows become Auto-download with nothing changed.
- Saved movies become Auto-download, **paused**, with the default options, and
  the page shows one "Start all" button. Nothing starts downloading because of
  an update.
- A show that was only saved also arrives paused, new episodes only.

## Decisions

1. The name is Auto-download (user). Rejected: Wanted, On the lookout,
   Autopilot.
2. No bookmarks (user). Pause already covers "not yet".
3. The cam is replaced automatically (user), after the new one is ready, not
   before. Rejected: asking, or keeping the cam.
4. Existing saved titles arrive paused. Starting ten downloads during an
   update would be a surprise.
5. Fakes are refused by date rather than by name; their names look right.
6. The store keeps its `following` value for shows and movies alike, so there
   is no rename across every service and no lossy migration.
7. One-tap Download asks before taking a lower resolution (user). Rejected:
   taking it silently, as automatic picks do. The user is there to answer, and
   would only notice while watching; nothing is upgraded later.
8. Auto-download never makes a second copy of a movie already in the library
   (user).

## Open questions

1. `movie_home_fallback_days` starts at 180 and `movie_check_interval_hours`
   at 12. Both are guesses, and both are runtime settings.

## Test plan

- contracts: movie options validate; an old stored item still parses.
- torrent-downloader: availability with no dates, a cinema date only, and a
  home date in one region; the pick accepts only captures for cam, refuses
  them for home, and rejects a wrong title or year.
- medialab-orchestrator: every cell of the stage table; no repeat after a
  deleted or failed job; a cam is deleted only after the replacement is done,
  and kept when it fails; migration keeps shows and pauses saved movies.
- medialab-web: picker for each media type, single list, Start all, badges.
- One-tap download: the preferred resolution downloads at once; only a lower
  one asks and submits nothing until answered; nothing found offers the list;
  the answer is the same with the fallback setting on or off.
- medialab-bot: one-tap defaults for a movie and a show.

## Rollout

contracts, torrent-downloader, orchestrator, then web and bot together, since
the words change in both. The migration runs at orchestrator start; the
nightly database backup is taken first by hand. Remove this if the automatic
movie picks turn out wrong often enough that they get replaced by hand.
