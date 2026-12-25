# Spec: Title and person pages

Status: Shipped
Issue: MickMarch/medialab#191

Allowed statuses: Draft, Approved, Shipped, Superseded. No implementation code
before Approved. No version numbers anywhere in a spec.

## Problem

A title card shows title, year, rating and overview, and nothing about the
people involved. Finding who is in something, or more work by an actor or
director, means leaving medialab for TMDB or IMDb and searching again by title.
The owner wants:

- a page per movie or show with everything TMDB knows;
- a cast row on every card;
- a page per person listing their movies and shows, paged and downloadable.

## Goal and non-goals

Goal:
- A title page for every movie and show: details, key people, full cast and
  crew on demand, and the same download, watchlist and trailer actions as a
  card.
- A horizontal cast row on every opened card.
- A person page: photo, biography and their movies and shows, paged at 10, 20
  or 50, each one openable and downloadable.
- A Titles | People toggle beside the search bar; People finds people by name
  and opens their page.
- One TMDB call per title, per person and per people search, cached, whatever
  the page size or sort.

Non-goals:
- The Discord bot: these are multi-step browsing flows, which are web-only
  (root `CLAUDE.md`, UI scope).
- Episode-level credits.
- Storing images on our side; the browser caches TMDB's CDN images.
- A library view of owned titles (#187).

## Design

### TMDB calls (torrent-downloader, the only TMDB key holder)

| Need | TMDB call | Calls |
|---|---|---|
| Movie page and the card's cast row | `GET /movie/{id}?append_to_response=credits,release_dates,external_ids` | 1 |
| Show page and the card's cast row | `GET /tv/{id}?append_to_response=aggregate_credits,content_ratings,external_ids` | 1 |
| Person page, every page size, filter and sort | `GET /person/{id}?append_to_response=combined_credits` | 1 |
| People search, one page of 20 | `GET /search/person?query=...&page=N` | 1 |

Both responses are trimmed to the contract models below and cached in the
existing `diskcache` under a new namespace. The key is the id plus
`TARGET_LANGUAGE`. The lifetime is `PEOPLE_CACHE_SECONDS` (default 604800,
7 days, one hour to 30 days, a runtime setting like `DISCOVER_CACHE_SECONDS`).

Opening a card and then its page costs one call, since the page reuses the
card's cached title. A person seen on ten titles costs one call when their page
is first opened, and none for the next 7 days. Cast photos come inside the
title response, so a cast row costs no call per person. TMDB has no endpoint
that returns several people at once, and none is needed.

New downloader endpoints, under the existing `/search/tmdb` router:

| Endpoint | Returns |
|---|---|
| `GET /search/tmdb/{media_type}/{tmdb_id}/full` | `TitleDetail` |
| `GET /search/tmdb/person/{person_id}` | `PersonDetail`, every credit, unpaged |
| `GET /search/tmdb/people?query=&page=1` | `PeopleSearchResponse` |

A 404 from TMDB becomes `404 TMDB_NOT_FOUND`. TMDB down becomes the existing
`503 TMDB_UNAVAILABLE`.

### Contracts (medialab-contracts)

- `CastMember`: `person_id`, `name`, `character` (a show joins its roles with
  " / "), `profile_path`, `order`, `episode_count` (shows only).
- `CrewMember`: `person_id`, `name`, `job` (a show joins its jobs), `department`,
  `profile_path`.
- `TitleDetail`:
  - The title: `media_type`, `tmdb_id`, `imdb_id`, `title`, `year`, `tagline`, `overview`,
    `genres`, `runtime_minutes` (a show's typical episode runtime), `status`,
    `vote_average`, `certification` (a US release date or content rating, when
    present), `poster_path`, `backdrop_path`.
  - The production: `original_language`, `production_companies`, `networks`
    (shows), `seasons` and `episodes` counts (shows), `budget` and `revenue`
    (movies, 0 hidden).
  - The people: `key_crew`, `cast` (billing order), `crew`.
  - Watchlist and library state, filled by the orchestrator.
- `PersonCredit`:
  - The title: `media_type`, `tmdb_id`, `title`, `year`, `poster_path`,
    `overview`, `vote_average`, `popularity`.
  - The person's part: `roles` (characters and jobs on that title, joined).
  - `in_library`, filled by the orchestrator.
- `PersonSummary`: `person_id`, `name`, `profile_path`, `biography`,
  `birthday`, `deathday`, `place_of_birth`, `known_for_department`.
- `PersonDetail`: `PersonSummary` plus every `credits`.
- `PersonCreditsPage`: `PersonSummary` plus `credits` (one page), `total`,
  `page`, `page_size`, `sort`, `kind`.
- `PersonHit`: `person_id`, `name`, `profile_path`, `known_for_department`,
  `known_for` (up to 3 titles).
- `PeopleSearchResponse`: `results` (`PersonHit`), `page`, `total_pages`,
  `total_results`.
- `ImageSize` (profile, large profile, backdrop) and `image_url`, beside the
  existing `PosterSize`.

Building a person's credits:
- Cast and crew entries for the same title merge into one credit. "Tom Hanks:
  Woody; Producer" is one row, not two.
- Talk-show and news appearances are dropped: TMDB TV genres 10767 (Talk) and
  10763 (News). This also drops crew work on such a show (a host who
  produces their own talk show loses that credit), which is accepted.
- Entries with no title or no poster stay. Unreleased work is listed with no
  year.

Key crew, in this order, each listed once per person:
- Movies: Director, Screenplay or Writer, Novel or Story, Producer, Original
  Music Composer, Director of Photography.
- Shows: Creator (`created_by`), Executive Producer (the top 3 by episode
  count), Original Music Composer.

### Orchestrator

| Endpoint | Does |
|---|---|
| `GET /titles/{media_type}/{tmdb_id}` | Downloader `.../full`, then watchlist and library state, using the existing `services/discover.py` helpers |
| `GET /people/{person_id}?page=1&page_size=10&sort=popular&kind=all` | Downloader `person/{id}`, then the `in_library` badge, filter, sort and slice into a `PersonCreditsPage` |

- `page_size` must be one of 10, 20 or 50 (a contracts constant), otherwise 422.
- `sort` is `popular` (TMDB popularity, descending, with guest TV
  appearances last: acting only, at most 2 episodes; added in
  MickMarch/medialab#195) or `newest` (year,
  descending, undated first).
- `kind` is `all`, `movie` or `show`.
- The library lookup is one Jellyfin call per media type, as discover already
  does, and is best effort.

| `GET /search/people?query=&page=1` | Downloader `.../people`, passed through |

These are stateless proxies like `/search/*`, so no job is created.

### Web (medialab-web)

**Card** (`partials/discover_detail.html`, used by discover, search results and
the watchlist):
- An "Open page" link to `/titles/{media_type}/{tmdb_id}`.
- Under the overview, a cast row loaded with `hx-get` when the card opens.
  - It shows the top 15 billed cast as one horizontally scrollable strip.
  - Each entry has a round photo with an initial when there is none, the name
    in the body font at normal weight, and the character in a smaller italic
    muted font.
  - Each entry links to the person page.
- If the title call fails, the row is left out and the card still works.

**Search bar**: a two-way toggle, Titles | People, beside the input, kept in
the query string (`?mode=people`).
- Titles: today's search, unchanged.
- People: a grid of person tiles (round photo, name, department, up to 3
  best-known titles), 20 per page with Previous and Next, as TMDB returns
  them. A tile opens the person page.
- The toggle is remembered for the session, so the next search uses the same
  mode.

**Title page** `/titles/{media_type}/{tmdb_id}`:
- A backdrop banner, the poster, the title and year, the tagline, and a facts
  line (certification, runtime, genres, status, rating).
- Links to IMDb and Rotten Tomatoes, in a new tab (MickMarch/medialab#252).
  IMDb opens the title by the id TMDB gives, or a search without one. TMDB has
  no Rotten Tomatoes id, so that link is always a search. Scores are not shown.
- The overview, then the same actions block as a card (Download into a
  `.download-slot`, Save / Follow, Watch trailer). Shows also link to the
  existing `/shows/{tmdb_id}` season browser.
- **Key people**: the key crew, then the top 5 billed cast, as photo tiles.
- **Full cast and crew**: a collapsed `<details>` with the whole cast in
  billing order, then the crew grouped by department, every name linking to
  the person page.
- **Details**: original language, production companies or networks, budget and
  revenue (movies), seasons and episodes (shows).

**Person page** `/people/{person_id}`:
- Photo, name, known for, birth and death dates and place, and a biography
  clamped to 6 lines with "More".
- Credits shown as the existing `poster_card` grid. Opening one shows the usual
  card with Download, so every credit can be downloaded from here. Each card
  carries the person's role on that title as a caption.
- Controls, all in the query string so the page can be bookmarked and the back
  button works:
  - Kind chips: All, Movies, Shows.
  - Sort: Popular, Newest.
  - Per page: 10, 20, 50.
  - Previous and Next, with "page N of M".
- Changing a control re-renders the grid only (htmx swap plus `hx-push-url`).

## Decisions

1. Paging, filtering and sorting happen in the orchestrator over one cached
   response. Rejected TMDB-side paging: TMDB returns the whole filmography
   in one response, so paging there would add calls and save nothing.
2. A full title response serves both the card's cast row and the page, cached
   once. Rejected a separate credits-only call for the card: it costs a second
   call per title for no gain.
3. Images are not proxied or stored. The browser and TMDB's CDN cache them,
   and they cost no API calls. Rejected a server-side image cache: more disk
   and code for no saving against the key.
4. Talk and news are filtered by TMDB genre ids, not by title text, because
   the genre ids are stable.
5. The person page reuses `poster_card` and `discover_detail`, so download,
   save and trailer behave the same everywhere. Rejected a person-specific
   card: a second download flow to maintain.
6. 7-day cache. Filmographies and credits change rarely, and a new release
   shows up within a week. Configurable.
7. People search uses `/search/person`, not the `/search/multi` call the
   title search already makes. Multi returns people mixed with titles (7 of
   20 for "dune"), so a name search would be thin. Tested 2026-12-21.
8. TMDB's page size of 20 is kept for people search. Rejected re-paging to
   10, 20 or 50: it would cost extra calls.
9. Web only. The bot keeps search, pick and download (UI scope).

## Open questions

None. Owner's choices are recorded in the issue.

## Test plan

medialab-contracts:
- Models round-trip.
- `PEOPLE_PAGE_SIZES` is `(10, 20, 50)`.

torrent-downloader (TMDB mocked at the service boundary with recorded
fixtures trimmed from the 2026-12-21 responses):
- A movie maps to `TitleDetail` with key crew in the defined order and cast in
  billing order.
- A show joins aggregate roles and lists creators first.
- Person credits merge cast and crew on the same title, and drop talk and news.
- The second call for the same id is served from cache (the client is called
  once). The cache key includes the language.
- People search maps hits with up to 3 known-for titles and is cached per
  query, page and language.
- TMDB 404 becomes 404; TMDB down becomes 503 `TMDB_UNAVAILABLE`.

medialab-orchestrator (downloader and Jellyfin clients mocked):
- `/titles` adds watchlist and library state.
- `/people` slices pages correctly, with totals and the last partial page.
- Popular and newest sort orders are correct, undated titles included.
- The kind filter works.
- A page size outside 10, 20, 50 gives 422.
- A failed library lookup still returns credits, unbadged.

medialab-web (gateway client mocked):
- The card renders the cast row partial, and leaves it out on a gateway error.
- The title page shows key people (key crew plus 5 cast), the full cast and
  crew details, and the download button.
- A show links to the season browser.
- The person page renders the grid with the role caption.
- The page size, sort and kind links carry the query string.
- Previous is hidden on page 1 and Next on the last page.
- The grid partial swaps without a full page.
- The search toggle renders both modes; People mode calls the people search
  and renders person tiles linking to `/people/{id}`; the mode survives the
  next search.

## Rollout

1. medialab-contracts PR, release, bump the root pin.
2. torrent-downloader PR (endpoints, cache, `PEOPLE_CACHE_SECONDS` in
   `.env.example` and settings), release.
3. medialab-orchestrator PR (proxies, paging), release.
4. medialab-web PR (card row, title page, person page), release.
5. Rebuild and restart the downloader, orchestrator and web. No migration and
   no new secret.
