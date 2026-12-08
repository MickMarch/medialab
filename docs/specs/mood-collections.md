# Spec: Mood collections

Status: Draft
Issue: MickMarch/medialab#160

## Problem

Jellyfin has no way to browse by genre or mood the way a streaming service
does. Its Home screen has fixed sections (Continue Watching, Next Up, Latest
per library), and each library is one flat poster wall. Finding "something
light tonight" means scrolling or remembering titles.

Jellyfin already stores what grouping needs for every owned item. TMDB
genres are in `Genres`, and TMDB keywords are in `Tags`. The keywords
include TMDB's mood terms (`hilarious`, `intense`, `foreboding`, `adoring`,
`philosophical`). There are no collections today.

## Goal and non-goals

Goal: a small set of curated mood collections, such as "Feel-good", "Edge of
your seat" and "Mind-bending", built only from titles already on disk and
kept in step automatically. Collections are a standard Jellyfin item type,
so the web client, Findroid and the TV apps all show them without a plugin.

Non-goals:
- Requestable or placeholder titles in a collection. Jellyfin shows only
  real media (`docs/decisions/0012-jellyfin-shows-only-real-media.md`);
  discovery stays in medialab-web.
- Home screen rows. Those need the community Home Screen Sections plugin,
  which only works in the web client.
- Per-user moods, and editing moods from the web UI.
- Ordering inside a collection, which is the client's sort.
- Bot or web UI surfaces.

## Design

| Repo | Change |
|---|---|
| medialab-contracts | `MoodCollectionSync` (`name: str`, `item_ids: list[str]`) and `MOOD_COLLECTION_TAG = "medialab-mood"`. Also `TaggedItem` (`item_id`, `media_type`, `tmdb_id`, `genres`, `tags`, `community_rating`) and `TaggedItemsResponse`. |
| medialab-jellyfin | `GET /library/tagged-items`: every Movie and Series in the movie and show libraries, with genres, tags and community rating, read with `Fields=Genres,Tags`. `PUT /collections/mood`, body `MoodCollectionSync`: finds the collection by name among those tagged `MOOD_COLLECTION_TAG`, creates it when absent (`POST /Collections`, then tags it), adds missing ids and removes extra ids, which makes it idempotent. `DELETE /collections/mood/{name}` removes a tagged collection, never its items. All calls use the `Authorization: MediaBrowser Token="..."` header form. |
| medialab-orchestrator | `services/moods.py`: the `MOODS` table (below), a pure `mood_members(items, mood, size) -> list[str]`, and a `MoodSyncPoller` loop. Each tick reads tagged items once, computes each mood, PUTs each collection, and DELETEs tagged collections whose name is no longer in `MOODS`. Two runtime INT settings: `mood_sync_interval_seconds` (default 21600, 0 pauses the loop, re-read before every sleep like the follow poll) and `mood_collection_size` (default 40, 0 disables the feature and leaves existing collections alone). The first tick runs at startup. |

### Mood rule

A mood is a frozen dataclass with these fields:
- `name`
- `genres`: a frozenset; any one of them qualifies a title
- `tags`: a frozenset of TMDB keywords
- `exclude_genres`

A title is a member when all of these hold:
1. It has at least one of the mood's genres.
2. It has at least one of the mood's tags.
3. It has none of the excluded genres.

Matching ignores case. Members are ranked by more matching tags first, then
community rating, then `item_id` so the order is stable. The ranked list is
cut to `mood_collection_size`. A title can sit in several moods. A mood with
no members gets no collection, and an existing tagged one for it is deleted,
so an empty collection never shows in a client.

Initial table (tuned during implementation against the live library, see
Open questions):

| Mood | Genres | Tags (any) | Exclude |
|---|---|---|---|
| Feel-good | Comedy, Family, Animation, Romance | hilarious, adoring, cheerful, joyful, lighthearted, feel-good, enthusiastic, wholesome | Horror |
| Edge of your seat | Thriller, Action, Crime | intense, suspenseful, tense, frantic, gripping | |
| Mind-bending | Science Fiction, Mystery, Fantasy | philosophical, mind-bending, surrealism, time travel, bewildered, complex | |
| After dark | Horror, Thriller | foreboding, ominous, disturbing, psychological horror, creepy | |
| Big adventure | Adventure, Fantasy, Science Fiction | epic, bold, space adventure, quest, swashbuckler | Horror |
| Heartfelt | Drama, Romance | emotional, melancholy, inspirational, sentimental, tearjerker | Horror |

## Decisions

1. **Collections, not home rows.** Rejected: the Home Screen Sections plugin,
   because Findroid and the TV apps ignore it. Rejected: Netflix-style rows in
   medialab-web, because that is another app to open on the TV. Collections
   are core Jellyfin and show in every client.
2. **Owned titles only.** The first draft mixed in Discover placeholders so a
   heart inside a collection filed a request. The Discover libraries were
   removed, and decision 0012 bars stand-in items from Jellyfin. A mood
   collection is a view over files already on disk.
3. **Membership comes from Jellyfin's own genres and tags.** Rejected: calling
   TMDB keyword endpoints from torrent-downloader. Jellyfin has already
   fetched the same TMDB data for every item, so this costs no extra calls and
   needs no TMDB key outside torrent-downloader.
4. **A mood needs both a genre and a tag.** Rejected: genre only, which is
   what Jellyfin's Genres tab already gives. Rejected: tag only, because a
   keyword like "intense" also appears on dramas and would blur the mood.
5. **Moods are a code table in the orchestrator.** Rejected: a runtime
   setting, because the settings contract has no list or object type, and
   moods change rarely enough to ship as a minor release.
6. **Ownership by collection tag.** medialab-jellyfin only creates, edits or
   deletes collections tagged `MOOD_COLLECTION_TAG`. A collection the user
   made by hand is never touched, even when its name matches a mood.
7. **Its own loop on a 6-hour default.** The first draft rode the Discover
   reconcile tick, which no longer exists. Rejected: syncing after every
   completed job, because a finished download is not in Jellyfin until its
   scan settles, and the extra coupling buys minutes on a browsing feature.
   The loop follows the existing poller pattern (interval re-read each tick,
   0 pauses), so nothing new is learned to operate it.

## Open questions

1. **Tag vocabulary.** TMDB mood keywords are sparse on older titles, and an
   owned-only library is smaller than the old mixed pool. If a mood ends up
   with fewer than about 10 members on the live library, widen its tags
   before Approved, or drop the mood. Resolve by running `mood_members`
   against a tagged-items dump during implementation; record the final table
   here.
2. **Findroid collection display.** Confirm on the device that Findroid lists
   collections. If it does not, add a host-setup note on enabling the
   Collections view.

## Test plan

- **medialab-contracts:**
  - `MoodCollectionSync` and `TaggedItem` round trip.
  - The tag constant's value.
- **medialab-jellyfin:**
  - Tagged items cover the movie and show libraries with genres, tags and
    rating.
  - The PUT creates and tags a missing collection.
  - It adds only missing ids and removes extras.
  - A second identical PUT makes no Jellyfin calls beyond the reads.
  - An untagged collection with the same name is not touched; a tagged one
    is created beside it.
  - The DELETE refuses an untagged collection.
- **medialab-orchestrator:**
  - `mood_members`: genre without tag excluded, tag without genre excluded,
    excluded genre wins, case-insensitive match, ranking order including the
    `item_id` tiebreak, the size cap.
  - A tick PUTs every non-empty mood, deletes a stale tagged mood, and
    deletes the collection of a mood that has no members.
  - A size of 0 skips the sync; an interval of 0 pauses the loop.
  - A medialab-jellyfin error is logged and the loop keeps ticking.
  - Both settings appear in the settings registry with their bounds.

## Rollout

1. medialab-contracts PR and release.
2. medialab-jellyfin PR and release.
3. medialab-orchestrator PR and release, after pin bumps in both.
4. Deploy. The first tick at startup creates the collections. No migration
   and no manual host step, apart from the possible Findroid note in open
   question 2.
