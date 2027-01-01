# Spec: why a title is stuck, and settling it at once

Status: Approved
Issue: MickMarch/medialab#286

## Problem

Coming Up shows that something is wrong with a title, but not why, and it cannot be
settled in one go. Observed with an older show of about sixty episodes:

- **The same question many times.** 15 episodes had the same problem, each with its own
  line and buttons.
- **The status is not honest.** The card said "12 downloading" while hardly any of them got
  data, and "looking for 29 more" without saying that no good copy exists.
- **One title in two places.** Its problems are under Needs attention, its other episodes
  under Downloading. Neither shows the whole.
- **Half of the page has no cards.** Downloading, Waiting and Ready to watch have posters.
  Out at home and all of Not out yet are text lists.
- **What can be done is spread out.** Problems are on Coming Up, adding and choosing a
  version on the title's page, deleting in the Library, redoing on All downloads.

## Goal and non-goals

Goal: one look at a card says how a title is doing, opening it says why, and one choice
settles all episodes with the same problem. A title's own page can do everything for it. The
page stays as simple as it is now for a general user.

Non-goals: a second, larger Coming Up for admins; lower quality or fewer sharers without
somebody asking for it; new sources; more than one title in one choice. All downloads stays
as it is.

Two faults found along the way are fixed on their own: MickMarch/medialab#287 (a download
without data that is not seen as dead) and #288 (one large show keeps others from being
searched for).

## Design

| Service | Owns |
|---|---|
| medialab-contracts | the counts, groups and choices of a card |
| torrent-downloader | saying why no copy was picked |
| medialab-orchestrator | the groups, the search for a group, carrying out a choice |
| medialab-web, medialab-bot | cards, groups and their buttons |

### Part 1: cards everywhere

Every title on Coming Up is the same card, in every section: poster, name, one line of
status, who added it. That includes Out at home, In cinemas now, the dated titles, No date yet
and Cancelled or ended, which keep their order and headings. A card with nothing
to open does not open. Who added a title that is not out yet comes with part 2, since the
shared model does not carry it.

- Every card of a known title has **Open page**. Today only the name leads there, which is
  easy to miss.
- **Don't add it** becomes **Stop getting the rest** once something of the title is ready.

### Part 2: an honest status, and why

The line on a card counts episodes, and leaves out what is zero:

> **Severance** · 6 of 62 ready, 2 downloading, 10 slow, 15 need you, 29 not found

| Word | Means |
|---|---|
| ready | in the library |
| downloading | got data in the last hour, or is being put in the library |
| slow | started, and got no data for an hour |
| need you | waits for an answer |
| not found | searched for, and no good copy exists |

"Of 62" is every episode that was asked for and has been broadcast. Until a title was
searched for once, it says "looking for 29". For a general user "need you" is "waiting for
an admin" when the answer is not theirs to give.

**A title is in one place.** When it needs the person who is looking, it is under Needs
attention, which stays first and closed, and not in another section too. Otherwise it is in the first
that applies of Downloading, Waiting, Ready to watch and Not out yet. A title where
everything is slow is under Waiting.

**Opened, a card shows groups** instead of one long list, those that need an answer first. Each
has its reason, its episodes, and its choices. The episodes open to single rows with their
progress.

> **Nobody shares these** · 13 episodes: S6 E5, E7, E8 and 10 more
> Try again · Other options · Keep waiting · Give up
>
> **Stopped partway, the last sharer left** · 2 episodes, 98% and 15%
> Try again · Other options · Keep waiting · Give up
>
> **No good copy found** · 29 episodes
> 21 have too few sharers, 5 only exist below 720p, 3 were not found at all
> Other options

The reasons are those of today's problems, and for what was not found:

| Reason | When |
|---|---|
| too few sharers | a copy in an accepted resolution has fewer than the minimum |
| only in lower quality | copies exist, all below 720p |
| not found at all | no copy of it is listed |
| not searched yet | its turn has not come |

torrent-downloader gives the reason together with "no copy", from the same search. The gateway
keeps the last one per episode, with its time.

### Part 3: one choice for a group

**Try again** searches once more for every episode of the group, with the usual rules.
**Keep waiting** and **Give up** do what they do today, for all of them. **Other options** is
for an admin:

| Option | What it accepts, for these episodes only |
|---|---|
| Fewer sharers | any copy that lists at least one |
| Lower quality | 480p, or a copy that names no resolution |
| The whole season | a download with the full season, also when it lists few sharers |

They can be combined. Nothing starts yet: medialab searches first and shows what it would get.

> Found for 9 of 13 episodes, 11 GB: 6 in 720p, 3 in 480p. 4 not found.
> Search sites often list sharers that are gone, so some of these may not work either.
> **Get these 9** · Cancel

- The search takes a few seconds per episode and runs in the gateway with its
  progress on the card. Leaving the page does not stop it. What it found can be used for an
  hour, and there is one such search at a time.
- It takes turns with Auto-download, and stays below the search limit.
- Copies that were dead before are left out, as today.
- **Get these** replaces the stuck downloads that a copy was found for. Where part of an
  episode had arrived, the question says so, because that part is thrown away.
- A whole season shows its size and how many of its episodes are ready already. Those
  stay as they are: only the missing ones are put in the library.
- What was accepted holds for this one time. Later episodes follow the usual rules.

**In the bot**, `attention` shows one message per group instead of one per episode, with the same
choices as buttons, including what was found before anything starts.

| Endpoint | Does |
|---|---|
| `GET /coming-up` | cards with counts and groups |
| `GET /titles/{type}/{id}/status` | the same card for one title |
| `POST /titles/{type}/{id}/groups/{group}/{action}` | Try again, Keep waiting or Give up for a group |
| `POST /titles/{type}/{id}/groups/{group}/search` | starts a search with the chosen options (admin) |
| `GET /titles/{type}/{id}/search` | its progress and what it found |
| `POST /titles/{type}/{id}/search/accept` | gets what was found (admin) |

An action names the episodes that the person saw. What changed in the meantime is left out, and
the answer says how many.

### Part 4: everything on the title's page

The page of a movie or show gets what it lacks, at the level it belongs to:

| Level | Today | Added |
|---|---|---|
| Title | add, choose a version, keep adding | the status and groups of part 2, delete |
| Season | add, choose a version | its counts, delete |
| Episode | add, choose a version, retry | progress or reason, resolution and size, delete |
| Version | nothing | every file of a movie or episode, each with delete |

Deleting is for admins and shows every file first, as in the Library. The Library keeps its
list, filters, bulk delete and Delete. It only holds what Jellyfin has, so it cannot be
the place for a title of which nothing arrived yet. Its **Open page** and that of Coming Up
lead to the same page.

## Decisions

1. **One page that gets deeper, not a second one for admins.** Two pages would drift apart. A
   general user sees the same cards, without Other options.
2. **The title's page is the complete one, not the Library.** Otherwise a title with nothing in
   Jellyfin has no place.
3. **Search first, then ask.** A button that says "fix" and brings back the same dead copies
   helps nobody. The result shows what is gained before something is thrown away.
4. **Lower quality only by hand.** It was decided before that Auto-download does not go below
   720p by itself. That stays.
5. **Groups by reason, not by season.** The answer depends on the reason. A group can still be
   opened to answer for a single episode.
6. **A title is in one section.** In two, neither shows how it is doing. The cost is that a
   title with one problem is not under Downloading for an admin; its line under Needs
   attention says what still downloads.

## Open questions

1. Can a whole season be downloaded next to episodes that are ready, with only the missing
   ones put in the library? To be tried with a real season before part 3 is built. If not,
   the option says which files it replaces.

## What is not known yet

Whether fewer sharers or a whole season get more than now. The numbers of the search
sites were wrong most of the time for the show this came from. If these options hardly ever
bring a working copy, they are removed and the reasons stay.

## Test plan

- torrent-downloader: each reason for "no copy" from recorded results, also when several
  apply; the nearest miss wins.
- medialab-orchestrator: the counts add up to what was asked for; slow against downloading at
  the hour; one section per title, for an admin and for a general user; groups by reason; an
  action on a group where one episode changed meanwhile; each option alone and combined;
  nothing starts before it is accepted; a found copy that is too old; one search at a time;
  the search limit; a general user is refused Other options.
- medialab-web: a card in every section; Open page; the groups; progress and result of a
  search; the added rows on the title's page for both roles.
- medialab-bot: one message per group; the choices; what was found before it starts.
- By hand, on a phone: see why a show is stuck and settle it, without leaving Coming Up.

## Rollout

Each part goes live by itself, in this order. Part 1 is web only. Parts 2 and 3: contracts,
downloader, gateway, then web and bot. Part 4: gateway, then web. #287 and #288 come before
part 3, because its searches need the same limit.
