# Spec: Follow, with upcoming release dates

Status: Shipped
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

Non-goals: a notification centre in the web UI (now [notification-centre.md](notification-centre.md)); per-person lists; a message for
every episode; calendar export.

## Design

### Words

| Today | Becomes |
|---|---|
| Auto-download, Stop auto-download | Follow, Stop following |
| Pause, badge Paused | level **Updates only** |
| Running, badge Auto | level **Download automatically** |
| Watchlist | Following |
| Download (picks by itself) | **1-tap Download** |
| Choose (opens the list) | **Download...** |
| Settings group Auto-download | Following |

Each level has an icon, used wherever a followed title appears:

| Level | Icon |
|---|---|
| Download automatically | a download arrow with a small clock at its upper right |
| Updates only | a bell |

The button of a title nobody follows says Follow. The options open in place as
today, with the level first, each with its icon; Download automatically is the
default and shows the options there are now.

### Buttons on a title

| Title | Buttons |
|---|---|
| Movie out at home | 1-tap Download, Download... |
| Movie in cinemas, not out at home | Follow, Download..., Showtimes, and its home date when known |
| Movie not in cinemas yet | Follow, and its dates when known |
| Show | 1-tap Download and Download... on a season or episode, Follow |
| Movie in the library | "Already in your library.", Another version... (the list), no 1-tap Download |
| Show in the library | Download more... (its episodes), Follow |
| Anything followed | the icon of its level and "Following", which opens the level and Stop following |

- "Out at home" is the rule Auto-download uses, including its fallback for thin
  data. When the dates cannot be read, all buttons are shown.
- Download... stays on a movie in cinemas, for a cam by hand.
- **Showtimes** opens a new tab with a Google search for
  "<title> showtimes near me". It is a plain link: nothing is sent until it is
  pressed, no location is added, and the address of this page is not passed on.
  In the Upcoming tab it is in the section In cinemas now.
- When either download button finds nothing for a movie, the answer offers
  **Follow, and download it when one appears**.
- The download step of a show, where the season is chosen, also offers **New episodes from now on**, which
  is Follow with Download automatically.

### Following page

Two tabs. **Upcoming** opens first when anything has a date or is in cinemas:

```
In cinemas now
  The Hunger Games: Sunrise on the Reaping [Movie]  Out at home, 28 December  (Showtimes)
  Dune: Part Three [Movie]                          No home release date yet  (Showtimes)
Next 7 days
  The Hunger Games: Sunrise on the Reaping [Movie]  Out at home, 28 December
  Stick, season 2 episode 10 [Show]                 29 December
Later
  A Knight of the Seven Kingdoms, season 2 [Show]   Starts 21 February
No date yet
  Severance [Show]                                  Season 3 announced
  Pluribus [Show]                                   No new season announced. Last episode 23 December 2025
Cancelled or ended
  VisionQuest [Show]                                Ended
```

- A movie has up to two entries, cinema and home. A show has its next episode;
  a season that has not started is one entry, "Starts".
- Each entry has the icon of its level and a Movie or Show badge, one per row.
- A movie in cinemas is listed on top. It is under its home date too, once that
  is known, and never under No date yet.
- A title without a date says what it waits for: the rest of a season that is
  under way, the next season TMDB lists without a date, or that no new season is
  announced, with the day of the last episode. Announced seasons come first.
  Until its dates were read once, it says so.
- A cancelled movie or show, and a show that has ended, stays followed but moves
  to the last section. A show with episodes still to come stays under its date.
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
| Updates only, season starts | Silo: season 4 starts today, 2 March. |
| Cancelled | Stick was cancelled. |
| Show ended | Silo has ended. |

- The first reading of a title is only remembered, so an update or a new follow
  sends nothing.
- A movie or season is told as out once, also when its date was gone for a while.
  A movie that TMDB never gives a home date is told when the fallback counts it as out.
- A date that disappears is not a message. The next one counts as moved.
- Downloaded titles keep today's message instead of the two for updates only.
- They use the existing delivery, tracking, on/off per person and detail
  setting. With titles off it says "There is news about something you follow."

### Services

| Service | Owns |
|---|---|
| medialab-contracts | `FollowLevel`, `UpcomingRelease`, `UpcomingResponse` |
| torrent-downloader | whether a movie was cancelled; episodes and dates exist |
| medialab-orchestrator | the daily reading, `GET /watchlist/upcoming`, the messages, whether a movie is out at home |
| medialab-web | buttons, Following page |
| medialab-bot | the words, the level, `upcoming`; "auto-download" is still understood |

The store keeps its pause column: paused is Updates only. Nothing followed
today changes, and nothing starts downloading because of the update.

## Decisions

1. Follow, with two levels and an icon for each (user). Rejected: Subscribe, which sounds like
   paying; Only tell me, which sounds silly.
2. This reverses decisions 1 and 2 of [auto-download.md](auto-download.md), the
   name and "no bookmarks". Updates only is not a bookmark: it reports.
3. Pause goes. Not downloading but staying on the list is Updates only.
   Going back to Download automatically catches up, as Resume does.
4. Dates page first (user). A notification centre waits until the messages have
   shown what is worth keeping.
5. No message per episode. A weekly show would drown the announcements.
6. A released movie offers Follow only after nothing was found (user).
7. 1-tap Download and Download... (user). "Choose" did not say that it
   downloads. The dots mean a step comes first.
8. Showtimes is a search link (user). Rejected: showing times here, which needs
   a paid service and a location.
9. A section and a message for cancelled titles (user). Ended shows go with them:
   both mean that nothing more is to come.
10. In the bot, `resume` shows a button instead of acting at once, unlike the
    [chatbot](chatbot.md) design. A title with updates only may never have been
    meant for downloading.
11. In cinemas now is a section of its own (user), and Showtimes is only there.
    Beside a date in Next 7 days, the button and the date ran together on a phone.

## Test plan

- contracts: level and upcoming shapes.
- medialab-orchestrator: upcoming order, what is in cinemas, what a title without
  a date waits for, the season start, a show without a
  date, both movie dates; each message in the table; no message on the first
  reading, for a vanished date, or twice for one change; Updates only never
  downloads; a failed reading of one title does not stop the others.
- medialab-web: buttons for each row of the table, also without dates; the
  Showtimes address with a title that needs escaping; the
  offer after an empty search; both tabs; the old address.
- medialab-bot: the level, `upcoming`, old and new words.

## Rollout

contracts, torrent-downloader, medialab-orchestrator, medialab-web and medialab-bot. One table for
the remembered dates, no change to existing rows. Database backup first. What a
title waits for adds columns to that table, filled right after the update
without messages; going back to an older gateway needs the backup.
