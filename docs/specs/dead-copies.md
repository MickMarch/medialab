# Spec: a download that nobody shares

Status: Shipped
Issue: MickMarch/medialab#280

## Problem

Several downloads that Auto-download picked stayed at 0% for hours. The search
sites claimed dozens of sharers, while no tracker knew anyone with a whole copy
and most torrents never even got their list of files. Other downloads were
running at the same time, so neither the VPN nor the connection was the cause.

Search sites keep old numbers, so a pick cannot tell. Medialab does not notice
afterwards either: the health poll only knows errors, and leaves out stalls on
purpose (docs/specs/stuck-download-remediation.md, decision 7), since a resume
does not help. Another copy can help.

## Goal and non-goals

Goal: a download that nobody shares is replaced by another copy without a
question, and somebody is only asked when no copy works.

Non-goals: replacing slow downloads that do get data; checking the number of
sharers before the download; accepting a lower resolution than today; sources
other than torrents.

## Design

| Service | Owns |
|---|---|
| medialab-contracts | sharers and last activity of a transfer, the new reason |
| torrent-downloader | reading both from qBittorrent, and whether it is connected |
| medialab-orchestrator | deciding that a download is dead, the other copy, the setting |
| medialab-web, medialab-bot | the reason and its buttons |

### When a download is dead

All of these, checked by the health poll:

- it is not finished, not paused by a person, and got no data for 6 hours (a
  setting, 0 turns this off);
- nobody with a whole copy is known, and the people connected do not have all
  parts between them. After twice those hours without data it does not matter that a
  tracker lists somebody, who is gone or cannot be reached (MickMarch/medialab#287);
- qBittorrent reaches others: data came for some download lately, or a tracker
  answered. While it does not, for example without the VPN, nothing is dead;
- all of this held for an hour on end while medialab watched. Trackers take a
  while to answer after a start, and the computer can have been off overnight.

The time counts from qBittorrent's own last activity (sending counts too), or from when the download
was added, so a restart of medialab does not start it again.

The 6 hours are for a download that stopped partway. One that never got any data is replaced
after an hour; see `docs/specs/steady-downloads.md`.

### What happens

1. **Nothing arrived yet**: another copy replaces it, as "Try another copy"
   does. The dead copy is not picked again for that episode, season or movie.
2. **A season pack without another good pack**: Auto-download goes on with
   single episodes, as when no pack is found.
3. **Three copies were dead, there is no other one, or three searches broke
   off**: it goes under Needs
   attention: "Nobody is sharing it." The buttons are Try another copy, Choose
   a version, Keep waiting and Give up, which stops the download. Keep waiting asks
   again after a week.
4. **Part of it arrived, or a person chose that very version**: nothing is thrown
   away or swapped. It goes under Needs attention at once with the same buttons.

A download under Needs attention for this reason keeps running. When data
arrives, it goes on and leaves the list by itself.

The searches run one after the other beside the health poll, for 20 minutes per
check at most; the next check goes on from there. The limits of a general user
apply to the other copy, with the dead one taken off, unless an admin allowed
the rest of the title.

## Decisions

1. Act after downloading starts, not before. The number on a search site was
   wrong every time here, and asking trackers first would need its own traffic
   through the VPN.
2. Six hours. Shorter would drop copies whose only sharer is online in the
   evening, longer leaves an evening without a result.
3. Three copies. More would run through every old listing of a rare show.
4. Ask when part of it arrived. The missing sharer can come back, and starting
   again throws the data away.

## What is not known yet

Whether the other copies of rare titles are shared at all. The listings show
some, with numbers from the same sites. If most turn out dead too, the result
is an honest "Nobody is sharing it" within a day, not a download.

## Test plan

- torrent-downloader: sharers, last activity and connection from recorded
  qBittorrent answers, also for a torrent without its list of files.
- medialab-orchestrator: each condition alone does not make a download dead;
  the other copy leaves out every dead one; a pack goes on as episodes; the
  third dead copy asks; part of a download is never thrown away; data that
  arrives clears the item; Keep waiting; the time limit per check; setting 0.
- medialab-web, medialab-bot: the reason and the four buttons.

## Rollout

Contracts, downloader, gateway, then web and bot. Downloads that are dead at
the update are replaced from about an hour after it. Remove this again if the other
copies are nearly always dead too, and keep only the message.
