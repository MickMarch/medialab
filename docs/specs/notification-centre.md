# Spec: Notification centre

Status: Approved
Issue: MickMarch/medialab#258

## Problem

What changes about a followed title is sent by the bot and then gone. The web UI
shows how things are now, never what happened. Two events are not told at all: a
movie reaching cinemas, and a season announced without a date.

[following.md](following.md) decision 4 put this off until the messages had
shown what is worth keeping. They have sent one piece of news so far, so that is
still unproven; the user asked for the page now.

## Goal and non-goals

Goal: one page with every update about followed titles, newest first, with a bell that
shows how many are new; and every one of those updates in Discord as well.

Non-goals: push messages from the browser; e-mail; a list per person, since the web
UI has one login; an update for every new episode.

## Design

### Updates

| Update | Text | Discord today |
|---|---|---|
| Date announced | Severance: season 3 starts 14 May. | yes |
| Date moved | Starfighter moved from 26 May to 2 June (cinema). | yes |
| **In cinemas** | Dune: Part Three is in cinemas now. | **new** |
| Out at home | Dune: Part Three is out at home. | updates only |
| **Season announced** | Severance: season 3 was announced, no date yet. | **new** |
| Season starts | Silo: season 4 starts today, 2 March. | updates only |
| Cancelled, ended | Stick was cancelled. | yes |
| Ready to watch | Stick Season 2 Episode 3 available | yes |

- The page shows every row for every followed title. In Discord, "out at home" and
  "season starts" stay limited to titles with updates only: a title that downloads by
  itself gets "available" instead, and both would say the same thing twice.
- Ready to watch is about any finished download, also of a title nobody follows.
- **Leaving cinemas** cannot be told. TMDB, the source of all dates, has no last day
  in cinemas. The nearest is "out at home", which is when medialab stops
  listing a movie as in cinemas.
- The first reading of a title is only remembered, as today, so following something
  brings no old news.

### The page

- A **bell** in the menu bar on every page, with the number of new updates, up
  to "9+". It opens `/notifications`.
- One line per update: poster, text, a Movie or Show badge, and the time. Pressing it
  opens the title. Grouped as Today, Yesterday, Earlier.
- A switch: **All**, **Releases**, **Ready to watch**.
- Opening the page marks everything as seen, for everyone, since there is one login.
  What was new is marked on that visit.
- Updates are kept 90 days. The message detail setting is about Discord only: the
  page always names the title, also when messages are off.

### Services

| Service | Adds |
|---|---|
| medialab-contracts | `Notification` with kind, title, type, TMDB id, text, time, new or seen |
| medialab-orchestrator | a table written in the same step as the Discord message; the two new updates; `GET /notifications`, `GET /notifications/count`, `POST /notifications/seen` (up to the newest one shown) |
| medialab-web | the bell and the page |
| medialab-bot | nothing: it sends what the gateway words |

## Decisions

1. The page is fed by the gateway, beside the Discord messages. Rejected: reading the
   Discord history, which is empty when nobody has messages on.
2. Failed downloads stay on Jobs, which has buttons for them.
3. The bell reads its number when a page opens. Rejected: a live connection for news that
   is read once a day.

## Open questions

None.

## Test plan

- medialab-orchestrator: each update once, also after a restart and when a date comes and
  goes; written with no Discord person and with messages off; in cinemas is told
  on the day or at the next reading, and not for a movie followed while it plays; a season
  announced and dated on the same day is one update; seen up to an id leaves
  later ones new; 90 days.
- medialab-web: the bell on every page, also when the gateway is down; grouping, the
  switch, links; 320 and 384 px.

## Rollout

contracts, orchestrator, web. One new table; database backup first. The page starts
empty.
