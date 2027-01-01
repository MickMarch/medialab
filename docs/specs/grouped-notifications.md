# Spec: one notification for the episodes of a season

Status: Approved
Issue: MickMarch/medialab#299

## Problem

Every episode that is ready is a line of its own. A season that comes in over a day fills the
page and hides the rest, and the bell counts each of them.

## Goal and non-goals

What came in together is one line that grows. In Discord too.

## Design

> **Love Island USA, Season 6**
> 11 episodes ready to watch · 3:40 PM · **New**

- Episodes of one season that are ready are one line, as long as each came within 24 hours of
  the one before. A later one starts a new line.
- The line has the time of the newest episode and moves to the top with it.
- It is new again when an episode was added since it was seen, and then says how many:
  "11 episodes ready to watch, 1 new".
- It opens to which episodes, each with its time. A tap on the title leads to its page.
- One episode alone reads as today. A whole season or show in one download stays one line.
- The bell counts lines, not episodes.
- News about dates stays one line each; the same news is not repeated already.
- All, Ready to watch and News, the tabs at the top, stay as they are.

**In Discord**, when messages name titles (`full`), the bot has one message per line. When an episode joins a line, the bot sends
the line as it is now and then deletes its earlier message. Sent first and deleted after, so
that nothing is lost in between; when the deletion fails, the older message simply stays.
Messages of news and of what needs an admin are not replaced.

The gateway keeps storing each episode by itself and groups when it is asked, so the time
between can be changed later, and what is there already is grouped as well. An episode knows
its season from its download.

## Decisions

1. Group when reading, not when storing. Undoing or changing it loses nothing.
2. By season and not by show: that is what somebody starts to watch.

3. Replacing the Discord message instead of editing it: an edited message does not notify, and
   stays far up in the chat.

## Open questions

None.

## Test plan

- medialab-orchestrator: 24 hours counted from the last one, not the first; two seasons;
  downloads without an episode; deleted downloads; seen before and after one is added; the
  count.
- medialab-bot: the second episode replaces the message of the first; the deletion fails; a
  restart in between; another season; two people who both get it.
- medialab-web: one and several episodes, what is new, opening, each tab.

## Rollout

Contracts, gateway, bot and web UI.
