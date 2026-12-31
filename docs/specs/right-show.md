# Spec: the right show, and falling back by itself

Status: Shipped
Issue: MickMarch/medialab#274

## Problem

Auto-download took ten episodes of other versions for the Czech/Slovak
"Love Island" (2021), and a season of "12 Monkeys" for "12 12 12" (2026). The
files that finished were renamed to the wanted episodes and reported as done.

- The follow poll asks for a pick without the title and year, so the title
  check that movies get never runs for shows.
- That check ignores the country: "Love Island US" passes for any
  "Love Island", and fails for "Love Island USA".
- Nothing looks at the file after the download.
- A season without a season pack waits for a person to choose.

An existing file is not overwritten: a second one gets a numbered name. The
wrong file still counts as the episode.

## Goal and non-goals

Goal: an automatic download is for the right show or is not placed without a
person. What cannot be found as one download is looked for in smaller parts,
without a question.

Non-goals: recognising a show from its picture or sound; blocking what a
person picks by hand (the mismatch is shown, the choice stays theirs);
replacing episodes that are already in the library.

## Design

| Service | Owns |
|---|---|
| medialab-contracts | origin countries and original language of a show, the hold reason, the series scope |
| torrent-downloader | country and upload date rules, picking a whole-series release |
| medialab-orchestrator | passing title, year, countries and air date; the fallback; the check after downloading |
| medialab-web, medialab-bot | the country beside titles that share a name; the two buttons on a held download |

### 1. Before downloading

The poll passes the title, year, TMDB id and air date with every pick; the
downloader looks up the countries and other names.

| Release name says | Result |
|---|---|
| another title | refused |
| the title and a country the show is from ("US" and "USA" are the same) | accepted |
| the title and another country | refused |
| the title and another start year | refused |
| the title alone, and the wanted title itself ends in a country | refused |
| the title alone otherwise | accepted, and checked after downloading |

A release uploaded more than two days before the episode aired is refused. For
a season the first episode counts. A missing date refuses nothing. Some sites
show every old upload as one year old. That makes a release look newer than it
is, never older, so the rule cannot refuse a right one because of it.

### 2. Falling back

1. **Whole series**: only when everything from the first episode is wanted, the
   show has ended, it has two seasons or more, and none of it is in the library
   or on its way.
2. **Whole seasons**: as today, then once more with the longer search and the
   lower seeder floor.
3. **Single episodes**: in the same check, for every season still missing.

Episodes a pack turns out not to contain are looked for again one by one.
Limits on size and free space apply to each step. The choices "Search longer",
"Accept fewer seeders" and "Episode by episode" and the matching notice go
away. Seasons waiting for a choice continue with single episodes.

A whole series is only taken in the chosen resolution, and one that is over a
limit goes by season without asking anybody. When its download gets stuck, "Try
another copy" goes on season by season.

A season that fell back accepts single episodes with as few seeders as the last
look for the pack did, and the pack is looked for again after a week. One check
starts searches for 20 minutes at most and the next goes on from there.

### 3. After downloading

Before an automatic show download is placed, its sound languages and length are
read from the file. It is held when:

- the sound is tagged, and has neither the show's original language nor
  English; or
- another show has the same name, and the original language is missing; or
- the length is less than half or clearly more than double the listed one.

An untagged language or an unlisted length holds nothing. For a pack, most of
the episodes must fail before it is held.

A held download stays out of the library and appears under Needs attention with
the reason, the release name and two buttons:

- **It's the right one**: place it.
- **Wrong show**: delete it, never pick that release again, search again.

Only releases that medialab chose are checked, by Auto-download, the one-button
download or "Try another copy". A sound track without a known language holds
nothing, whatever the other tracks say. A file that cannot be read holds
nothing either. Czech and Slovak count as one language, and so do Serbian,
Croatian and Bosnian, since they are tagged as each other. A show whose name ends in a country shares the name of the one
without it. Until somebody answers, "Try again" is refused.

### 4. Seeing which show it is

When two shows in a result list share a name, each card shows its country and
year. The title page and Coming Up show the same for such a show, and so does
what needs attention. A list compares its own results; the title page and
Coming Up ask TMDB whether another show has the name. A name that already ends
in its country gets none beside it. The country is written "USA", "UK" or as
TMDB names it, and is left out when TMDB does not answer.
Titles in the library keep the names Jellyfin has.

### 5. What is already there

Not built. A check over finished show downloads was to list the ones whose
release name does not fit. The name rules of part 1 and the sound and length
rules of part 3 were run once over an existing library instead and found
nothing, and since then every automatic download is checked before it is placed.
What is left for it is what a person picks by hand, which is their choice.
Worth another look when a wrong show turns up in a library.

## Decisions

1. Refuse on the name first, look at the file second. Checking only the file
   would download the wrong show every time.
2. A bare title is accepted for a show that shares its name. Refusing it would
   leave the UK "Love Island" with almost nothing, since its releases rarely
   name the country.
3. Hold, not delete. The check can be wrong, and a download is slow to repeat.
4. Whole-series packs were left out of season packs because a wrong parse could
   place a wrong season. Files are placed by the season in their own name. A
   file without one is not placed, and its episode is looked for by itself.

## Known limits

Two shows with the same name, language and length, whose releases name neither
country nor year, cannot be told apart when both aired before the upload.

5. PyAV reads the files. It gave the same answers as ffprobe and MediaInfo,
   was the fastest, and comes as one Python package. It runs in a process of
   its own with a time limit, since a broken file can crash it, and only opens
   video files, never a list that points elsewhere.

## Test plan

- torrent-downloader: every row of the name table with the real Love Island,
  Botched, Euphoria and 12 Monkeys names; the date rule with early, late,
  missing and "one year old" dates; whole-series names.
- medialab-orchestrator: the poll passes title, year, countries and air date;
  each fallback step, and that no step asks; waiting seasons continue; a pack
  with missing episodes; each hold rule, and that untagged files pass; both
  buttons.
- medialab-web, medialab-bot: country only on shared names; both buttons.

## Rollout

Contracts first, then downloader before gateway, then web and bot. Part 1 goes
live on its own first, since wrong downloads are happening now. Then part 2,
then parts 3 and 4.
