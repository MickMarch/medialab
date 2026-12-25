# Spec: Follow, with upcoming release dates

Status: Draft
Issue: MickMarch/medialab#242

## Problem

Auto-download is offered for every movie, also one that can be downloaded right
now. Its name says nothing about news, and there is no way to keep an eye on a
title without downloading it. Release dates are looked up but never shown
together. Of the 24 titles on the list about 8 have a date to come; the others
wait for an announcement nobody would notice.

## Goal and non-goals

Goal: one word, **Follow**, for "keep me posted", with a choice of whether to
download too; the button only where it makes sense; a page of dates; a message
when a date is announced or moves.

Non-goals: a notification centre in the web UI; per-person lists; a message for
every episode; calendar export.

## Design

### Words

| Today | Becomes |
|---|---|
| Auto-download, Stop auto-download | Follow, Stop following |
| Pause, badge Paused | level **Updates only** |
| Running, badge Auto | level **Download automatically** |
| Watchlist | Following |
| Settings group Auto-download | Following |

Follow has a bell. The options open in place as today, with the level first;
Download automatically is the default and shows the options there are now.

### Buttons on a title

| Title | Buttons |
|---|---|
| Movie out at home | Download, Choose |
| Movie not out at home | Follow, Choose, and its date when known |
| Show | Download, Choose where they are today, Follow |
| Anything followed | the bell filled in, which opens the level and Stop following |

- "Out at home" is the rule Auto-download uses, including its fallback for thin
  data. When the dates cannot be read, all buttons are shown.
- Choose stays on a movie in cinemas, for a cam by hand.
- When Download or Choose finds nothing for a movie, the answer offers
  **Follow, and download it when one appears**.
- The Download step of a show also offers **New episodes from now on**, which
  is Follow with Download automatically.

### Following page

Two tabs. **Upcoming** opens first when anything has a date:

```
Next 7 days
  The Hunger Games: Sunrise on the Reaping   Out at home, 28 December
  Stick, season 2 episode 10                 29 December
Later
  A Knight of the Seven Kingdoms, season 2   Starts 21 February
No date yet
  Severance, Ted Lasso, ...
```

- A movie has up to two entries, cinema and home. A show has its next episode;
  a season that has not started is one entry, "Starts".
- Each entry says whether it is downloaded automatically.
- **All titles** is today's Watchlist page, with its Movies / Shows toggle.
- `/watchlist` keeps working and leads to the new page.

### Messages

The gateway reads the dates of everything followed once a day and remembers
them. A difference makes a message, in one message when there are several:

| Change | Message |
|---|---|
| First date | Severance: season 3 starts 14 May. |
| Date moved | Star Wars: Starfighter moved from 26 May to 2 June (cinema). |
| Updates only, movie out at home | Dune: Part Three is out at home. |
| Updates only, season starts | Silo: season 4 starts today. |

- The first reading of a title is only remembered, so an update or a new follow
  sends nothing.
- A date that disappears is not a message. The next one counts as moved.
- Downloaded titles keep today's message instead of the last two.
- They use the existing delivery, tracking, on/off per person and detail
  setting. With titles off it says "There is news about something you follow."

### Services

| Service | Owns |
|---|---|
| medialab-contracts | `FollowLevel`, `UpcomingRelease`, `UpcomingResponse` |
| torrent-downloader | nothing new: episodes and availability exist |
| medialab-orchestrator | the daily reading, `GET /watchlist/upcoming`, the messages, whether a movie is out at home |
| medialab-web | buttons, Following page |
| medialab-bot | the words, the level, `upcoming`; "auto-download" is still understood |

The store keeps its pause column: paused is Updates only. Nothing followed
today changes, and nothing starts downloading because of the update.

## Decisions

1. Follow, with two levels (user). Rejected: Subscribe, which sounds like
   paying; Only tell me, which sounds silly.
2. This reverses decisions 1 and 2 of [auto-download.md](auto-download.md), the
   name and "no bookmarks". Updates only is not a bookmark: it reports.
3. Pause goes. Not downloading but staying on the list is Updates only.
   Going back to Download automatically catches up, as Resume does.
4. Dates page first (user). A notification centre waits until the messages have
   shown what is worth keeping.
5. No message per episode. A weekly show would drown the announcements.
6. A released movie offers Follow only after nothing was found (user).

## Test plan

- contracts: level and upcoming shapes.
- medialab-orchestrator: upcoming order, the season start, a show without a
  date, both movie dates; each message in the table; no message on the first
  reading, for a vanished date, or twice for one change; Updates only never
  downloads; a failed reading of one title does not stop the others.
- medialab-web: buttons for each row of the table, also without dates; the
  offer after an empty search; both tabs; the old address.
- medialab-bot: the level, `upcoming`, old and new words.

## Rollout

contracts, medialab-orchestrator, medialab-web and medialab-bot. One table for
the remembered dates, no change to existing rows. Database backup first.
