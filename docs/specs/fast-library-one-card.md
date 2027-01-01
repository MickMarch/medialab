# Spec: the Library opens at once, and one card for a title

Status: Approved
Issue: MickMarch/medialab#295

## Problem

The Library takes about three seconds to open, and again for every change of sort
or filter. Measured on the live system:

| Part | Share |
|---|---|
| people and genres from Jellyfin | half |
| the files of every episode | a third |
| what each person watched | a tenth |
| sorting, filtering and drawing | too little to notice |

So a better way to sort would change nothing. Asking Jellyfin again for what has not
changed is what takes the time. The same slow list is read to delete a title and to
tidy names. The Clean up page is slower still.

Besides, a title is drawn by three pieces of the web UI: the row of Search, Discover
and a person's page, the row of the Library, and the card of Coming Up. What one of
them learns, the others do not have. People already have one card everywhere.

## Goal and non-goals

The Library, its sorting and its filters answer at once. There is one card for a title,
and one for a person, wherever they are shown.

Not meant: a database copy of Jellyfin; sorting in the browser; a new look.

## Design

### Part 1: a list that is kept

The gateway keeps the last list of the library in memory.

- A visit gets the kept list at once. When it is older than a minute, a new one is read
  in the background for the next visit.
- It is read again right away after everything medialab itself changes: a download that
  was put in the library, a deletion, tidied names, cleaned up files. A deletion also
  takes the title off the kept list at once, so that nothing deleted is shown.
- What is changed in Jellyfin itself (watched, a file added by hand) shows within a
  minute, on the second visit.
- It is read once when the gateway starts. Only a visit before that is done waits.
- When Jellyfin does not answer, the kept list stays, and the page says from when it is.
- What decides about a deletion is always read fresh. A kept list is only for looking.

medialab-jellyfin asks its four questions at the same time instead of one after the
other, which makes the reading itself shorter.

Keeping a reading is done in three places by now (Coming Up, its look ups, this). They
get one helper, with its own tests: keep, read again in the background, forget.

Posters: the browser keeps them already; checked as part of this.

The Clean up page: measured first, then the same treatment for what it reads twice. It
looks at every file, so it keeps its button and never shows an old answer.

### Part 2: one card for a title

One piece of the web UI draws a title. Each page says which parts it wants.

| Part of the card | Search, Discover, person | Library | Coming Up |
|---|---|---|---|
| poster, name, year, kind | yes | yes | yes |
| in the library, on the list | yes | | |
| size, quality, date added | | yes | |
| counts, groups, next date | | | yes |
| who added it | | | yes |
| tick box, for an admin | | yes | |
| what it opens to | details | files and deleting | groups and choices |

A page asks for, and sends to the browser, only the parts it shows. Loading everything
and hiding some of it would make every page as slow as the slowest part, and what is
hidden can still be read by who should not see it.

## Decisions

1. A kept list instead of an index of our own that every change updates. An index is
   wrong as soon as one change is missed, and Jellyfin is changed by others too. A list
   that is read again corrects itself.
2. In the gateway instead of the web UI, so that the bot has it as well.
3. Parts that are asked for instead of one card with everything in it, hidden where it
   is not wanted. See above.
4. Part 1 goes live first: it is small and is what is noticed.

## Open questions

None.

## Test plan

- medialab-orchestrator: the helper (a second visit does not ask; an old list is given
  and read again once, also with many visits; forgetting during a reading; a failure
  keeps what was there); each change of medialab's own leads to a new reading; a deleted
  title is gone at once; a deletion never uses the kept list.
- medialab-jellyfin: the same answer as before with the questions asked together; one
  that fails.
- medialab-web: each page with its parts and without the others; sorting does not ask
  the gateway for anything but the list; ids stay unique.
- Live: the Library and a change of sort measured before and after.

## Rollout

Part 1: medialab-jellyfin, then the gateway, then the web UI for the note about an old
list. Part 2: the web UI alone. Each part goes live by itself. No migration.
