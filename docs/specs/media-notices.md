# Spec: Discord message when new media is ready

Status: Draft
Issue: MickMarch/medialab#206

## Problem

A followed episode downloads and nobody is told. The orchestrator can post to
a Discord channel webhook, but only for followed shows and only when the
download starts, which is not when it can be watched. The webhook is not set
on the live setup, so nothing is sent at all.

## Goal and non-goals

Goal: the bot sends a private message when new media is ready to watch, at a
level of detail the user picks in the web settings or in the bot.

Non-goals: messages in a server channel; email or phone push; a message when a
download starts; different detail levels per person.

## Design

### Detail level

One runtime setting, `media_notice_detail`, owned by the orchestrator, so the
web settings page and the bot's `/settings` both show it with no extra work.

| Value | Message |
|---|---|
| `off` | none |
| `discreet` (default) | Check web UI for new media |
| `full` | Stick Season 2 Episode 3 available; Avengers: Doomsday (Cam) available |

`(Cam)` is shown for any pre-release capture. A replaced cam reads
"Avengers: Doomsday available in full quality". A season pack reads
"Stick Season 2 available".

### Who gets it

Each person runs `/notifications on` in Discord once, and the bot messages
them from then on. `/notifications off` stops it. Nobody has to find a user
id, and nobody is messaged without asking.

### How it gets there

1. When a job reaches `DONE` the orchestrator stores a notice. Manual and
   automatic downloads both count.
2. The bot asks the gateway for waiting notices every
   `NOTICE_POLL_SECONDS`, sends them, then confirms them.
3. Notices that arrive close together go out as one message, so a season
   fetched episode by episode is one message with a list, not ten. At
   `discreet` it is always a single line.
4. With the bot off, notices wait. Older than a day, they are dropped, so
   nobody gets a flood after a holiday.

| Endpoint | Does |
|---|---|
| `GET /notices` | waiting notices, already worded for the current detail level |
| `POST /notices/ack` | confirms the ones that were sent |
| `PUT`, `DELETE /notices/recipients/{discord_user_id}` | on, off |

The gateway words the message, so at `discreet` the title never reaches
Discord or the bot's log.

### The webhook

Credential warnings and "no season pack found" keep using the webhook when it
is set. The "submitted" notice for followed shows is removed; the ready
message replaces it.

## Decisions

1. Private message (user). Rejected: a channel, or both.
2. The bot asks the gateway. Rejected: the gateway sending with the bot's
   token, which would put that secret in a second service.
3. `discreet` is the default. A message shows on a lock screen.
4. Ready to watch, not download started.

## Open questions

None.

## Test plan

- medialab-orchestrator: one notice per finished job; wording at every level;
  `discreet` never contains a title; grouping; expiry; ack is idempotent.
- medialab-bot: on and off; send then confirm; a person who blocks private
  messages does not stop the others; the gateway being down is quiet.
- medialab-web: the setting is listed and saves.

## Rollout

contracts, orchestrator, bot. Web needs no change. Then the user runs
`/notifications on` once. The `(Cam)` wording depends on `auto-download`; the
rest does not, so this can ship first. Remove it if the messages get muted.
