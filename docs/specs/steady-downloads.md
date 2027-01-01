# Spec: the next episode starts when one finishes

Status: Approved
Issue: MickMarch/medialab#291

## Problem

Auto-download adds a batch of episodes per show and looks again 6 hours later. Episodes
that download within the hour leave the show idle for the rest of it. A download that never
gets any data is replaced after about 7 hours: 6 without data, then an hour of watching.

## Goal and non-goals

Goal: a show always has its number of downloads going while there is something to get, and a
copy that never starts is replaced after about an hour.

Non-goals: a limit over all shows together; searching more often for what was not found;
replacing by itself what arrived in part.

## Design

Only medialab-orchestrator changes.

### A number of downloads at once

`follow_max_submissions_per_tick` (1 to 20, 3 by default) now means how many downloads of one
show are going at the same time. What somebody has set stays. A season pack or a whole series
counts as one.

| Download | Takes a spot |
|---|---|
| got data in the last hour, or was added less than an hour ago | yes |
| finished, on its way into the library | no |
| no data for an hour, or under Needs attention | no; it keeps trying |
| paused by a person | no |

A show is looked at again as soon as a spot comes free: a download finished, failed, was
deleted, or got no data for an hour. Several within a minute count as one. The check every 6
hours stays.

When a spot comes free, only episodes that were not looked for since the last regular check
are searched, and nothing when there are none. What was not found is looked for again at the
next regular check, as today. The pace of searches from MickMarch/medialab#288 applies.

A stalled download loses its spot once medialab saw it like that for ten minutes, while
qBittorrent reached others: after a night asleep, downloads need a moment to go on. When
nothing of a show gets data and no tracker answers, the regular check still tries one more.
After an error a show rests ten minutes, and after a refused download, which leaves a job
under Needs attention, until the next regular check.

Another copy of one that never started comes on top of the number. It sends nothing yet
when both happen, and holding its spot would hold up the show.

When a download that lost its spot gets data again, the show can have more going than its
number for a while. Nothing is stopped for it.

### Giving up sooner on what never starts

| Download | Today | New |
|---|---|---|
| never got any data, no sharers known | 6 h + 1 h of watching | 1 h of watching |
| never got any data, a tracker lists sharers | 12 h + 1 h | 2 h |
| stopped partway | asks after 6 h + 1 h | the same |

The first is a new setting, `unstarted_copy_hours`: 1 by default, 0 turns it off, and with
listed sharers it counts double. `dead_copy_hours` is for what stopped partway. The other rules
of docs/specs/dead-copies.md stay: the proof that qBittorrent is connected, the watching
while medialab runs, three copies and then a question, and never replacing what a person chose.
Movies follow the same rule.

## Decisions

1. **Stalled downloads give up their spot.** Otherwise a few dead copies hold up a whole show.
2. **The existing setting gets the new meaning.** Two numbers for nearly the same thing would
   confuse. The number of downloads somebody is used to stays about the same.
3. **An hour.** Copies that work normally start within minutes. Rejected: 15 minutes, which
   a slow start of the trackers can take.
4. **What stopped partway keeps its 6 hours.** It holds nothing up anymore, and replacing it
   throws data away.

## What is not known yet

How often a copy starts only after hours, when its sharer comes online. Those are now
replaced before that. After three copies the last one keeps running while somebody is asked.

## Test plan

- A finished, failed, deleted or stalled download starts the next episode; several at once
  make one check.
- New episodes never pass the number; a pack counts as one; a stalled one that
  comes back stops nothing.
- No search for what was looked for since the last regular check.
- Never started: replaced after the hour, after two with listed sharers; 0 turns it off.
- Partway: unchanged. Without a connection nothing is replaced.

## Rollout

Gateway only. After the update, shows with free spots are looked at once.
