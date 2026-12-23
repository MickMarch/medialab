# Spec: Discord message when new media is ready

Status: Shipped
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
| `full` | Stick Season 2 Episode 3 available |

A cinema recording reads "Avengers: Doomsday available in cam quality", with "Still
watching for the home release." while the movie is on Auto-download and not paused.
The home release after it reads "Avengers: Doomsday available as home release,
replacing the cam". A season pack reads
"Stick Season 2 available".

### Who gets it

Everyone who is approved for the bot. Approving turns messages on, and the hello
says so (MickMarch/medialab#236). `messages off` and `messages on` change it, and
turned off stays off. It was a second switch first, and the first real downloads
finished with nobody on the list.

### How it gets there

1. When a job reaches `DONE` the orchestrator stores a notice in its database,
   in the same step, so a crash cannot leave a finished job with no notice.
   Manual and automatic downloads both count.
2. The bot asks the gateway for waiting notices every
   `NOTICE_POLL_SECONDS`, sends them, then confirms them.
3. Notices that arrive close together go out as one message, so a season
   fetched episode by episode is one message with a list, not ten. At
   `discreet` it is always a single line.
4. With the bot, Discord or the network down, notices wait. Nothing is ever
   dropped: after a long gap they arrive as one catch-up message.

### No silent failures

Delivery is tracked per person and per notice.

| State | Meaning |
|---|---|
| `waiting` | not yet confirmed by Discord, retried on every poll |
| `sent` | Discord accepted it; the time and Discord's message id are stored |
| `failed` | Discord refused it for good (private messages blocked, account gone), with the reason |

- The bot confirms only after Discord accepts a message. If it stops between
  the two, the message goes out again: a rare duplicate instead of a loss.
  Each send carries a fixed nonce, so Discord drops a quick repeat.
- A dropped connection, rate limit or Discord outage is never `failed`; it
  stays `waiting`, with the last error and the number of attempts.
- The web settings page has a **Messages** section: the last messages with
  their state, time and reason, a Send again button on failed ones, and
  Send test message.
- The web app shows its warning banner when a message has failed, when one has
  waited longer than `notice_overdue_minutes`, or when messages are on but the
  bot has not asked for notices in that time. The doctor checks the same. A
  broken Discord cannot report itself, so the warning has to be elsewhere.
- Sent messages are kept 30 days. Waiting and failed ones are never cleaned up;
  they go only when the person turns messages off, or when Stop is used on the
  web page for someone who blocks the bot.
- At `off`, waiting messages are held and go out when messages are on again.

| Endpoint | Does |
|---|---|
| `GET /notices/pending` | waiting messages per person, already worded; also marks the bot as seen |
| `POST /notices/results` | sent, failed or try again, for each message |
| `GET /notices` | the history for the web page |
| `POST /notices/{id}/retry`, `POST /notices/test` | Send again, Send test message |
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
5. Every message is tracked until Discord accepts it (user). Rejected: dropping
   old ones, which is a silent loss. A rare duplicate is the accepted cost.

## Open questions

None.

## Test plan

- medialab-orchestrator: one notice per finished job; wording at every level;
  `discreet` never contains a title; grouping; a
  repeated result changes nothing; a crash between send and confirm sends
  again; waiting ones outlive any cleanup; overdue and silent-bot warnings.
- medialab-bot: on and off; send then confirm; a person who blocks private
  messages is marked failed and does not stop the others; a disconnect or rate
  limit stays waiting; the gateway being down is retried.
- medialab-web: the setting saves; the Messages section shows each state; Send
  again and Send test; the banner.

## Rollout

contracts, orchestrator, then bot and web. Then the user runs
`/notifications on` once. The `(Cam)` wording depends on `auto-download`; the
rest does not, so this can ship first. Remove it if the messages get muted.
