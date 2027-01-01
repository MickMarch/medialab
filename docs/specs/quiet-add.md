# Spec: Add to Library without a pop-up

Status: Approved
Issue: MickMarch/medialab#298

## Problem

Adding holds up browsing. A title is opened first. A movie or an episode then shows a
search bar until a copy was found, and a dialog with the result. A show asks what to add.
Adding five things takes five rounds of that.

## Goal and non-goals

One tap adds, and browsing goes on. The next tap does not wait for the last one.

Not meant: choosing several and adding them together; changing how an admin picks a copy
by hand.

## Design

**In the web UI.** Every movie and show in Search, Discover and on a person's page has the
button **Add to Library** on its row, as episodes and seasons have on a show's page. A tap
turns it into the badge **Coming Up** at once, in its place. The page does not move, nothing
opens, and no search is shown. The badge leads to the title in Coming Up.

What a tap adds:

| On | Adds |
|---|---|
| a movie | the movie; when it is not out yet, as soon as it is |
| a show | the whole show, with new episodes while it is running |
| a season or an episode | just that |

The choices of today (seasons, resolution, numbering) stay on the title's page, before and
after adding.

**What used to be a dialog** is on the title's card in Coming Up:

| What happened | There |
|---|---|
| still searching | looking for it |
| no good copy | not found, with the reason; it is looked for again like everything on the list |
| only a lower resolution | for an admin not found, only in another quality, to choose a version; for others it is taken, as before |
| over the limit of who added it | waits for an admin |

Only when a tap could not be kept at all, because the gateway does not answer, does the
button come back, with "Not added. Try again." beside it.

**Taking it back.** For ten seconds the badge has **Undo** beside it, unless it was there before. After that, Cancel in
Coming Up does it, as today.

**In the gateway.** Adding answers as soon as it is written down, and the search follows in
the background, one after the other, within the search limit. What was asked for is
kept in the database, so a restart loses nothing. Movies and shows already work like that
through the list; single seasons and episodes get the same.

| Endpoint | Does |
|---|---|
| `POST /titles/{type}/{id}/add` | adds a title, a season or an episode, and answers once that is written down, with whether it can be undone |
| `DELETE /titles/{type}/{id}/add` | takes back what the same person added with it in the last minute, and nothing that was there before |

The limits and who may add what stay as they are. The bot keeps its own way.

## Decisions

1. The result is in Coming Up and not in a short message at the edge of the page: a message
   covers what somebody looks at, and is gone when they look.
2. Undo instead of asking first. Asking is the pop-up this is about.
3. One tap on a show adds all of it, which is what the form starts with today. The limits per
   person hold, and less can be chosen on its page.

## Open questions

None.

## Test plan

- medialab-orchestrator: adding answers before the search; several at once run one after
  the other; a restart in between; twice the same; over the limit; no copy; undo before,
  during and after the search.
- medialab-web: the button on every row that can be added, and none where it is there or
  on its way; the badge after a tap, by keyboard too, with the focus kept; no dialog in any
  of the cases above; the gateway not answering.

## Rollout

Gateway, then web UI. One new table.
