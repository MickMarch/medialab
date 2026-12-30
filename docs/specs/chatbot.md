# Spec: Chat with the Discord bot, and its mood

Status: Approved
Issue: MickMarch/medialab#210

## Problem

The bot takes a title or a button press, nothing else. "Download Dune", "what's
downloading" and "delete Dune" are all searched as titles, and several everyday
jobs of the web UI (episodes, a person's movies, trailers, pausing, redo, the
library) are not in the bot at all.

**Who needs it:** the owner and a friend, away from home, where the web UI cannot
be reached. Today they wait until they are home. **Observed:** the owner asked for
it. **Assumed:** that writing is nicer than pressing buttons, and that people
write close enough to the phrases below. **Without code:** the menu covers
searching, downloading and lists, but not the jobs missing from the bot.
**Remove it when** the logged counts (see "Phrases it misses") show that people
only use the buttons, or the web UI can be reached from anywhere.

## Goal and non-goals

An approved person can do the everyday jobs of the web UI by writing plain
phrases, and the bot answers in a mood that depends on how it is treated.

Not included: an AI model, Tidy names, Clean up, Settings, approving people,
answering in a server (it stays rude there), other languages, and response styles
to choose from, though the lines are stored so that styles can be added.

## Design

### What it understands

Fixed phrases, each with several wordings. Capitals, punctuation, "please",
"can you", "hey bot" and small typing mistakes in the command words do not
matter: `donwload dune pls` works.

| Job | For example |
|---|---|
| Find a title or person | `dune`, `find dune 2021`, `movies with zendaya`, `who is in dune`, `trailer for dune` |
| Download | `download dune`, `download the bear season 2`, `the bear s02e05`, `dune in 4k`, `show me versions of dune` |
| Discover | `what's popular`, `popular horror movies`, `new shows` |
| Auto-download | `add dune to auto download`, `auto download dune`, `add the bear to my watchlist`, `follow the bear`, `follow the bear from season 3`, `pause the bear`, `resume`, `check the bear now`, `stop following the bear`, `my watchlist` |
| Episodes | `episodes of the bear`, `what am I missing from the bear` |
| Jobs | `what's downloading`, `is dune done`, `what failed`, `retry dune`, `dismiss dune`, `redo dune` |
| Library | `do I have dune`, `what movies do I have`, `delete dune`, `delete the bear season 1` |
| Other | `how much space is left`, `stop seeding`, `messages on`, `link`, `menu`, `help`, `cancel` |
| Talk | `thanks`, `sorry`, `how are you`, `tell me a joke`, `who are you`, `good night` |

`help` shows this list, shortened, with the menu.

### Titles that look like commands

"Get Out", "Stop", "Delete" and "Up" are movies. The rules, in order:

1. Text in quotes, or after `search`, is always a title.
2. A phrase counts as a command only when the whole message fits.
3. Every answer to a command that could be a title has a **Search "get out"
   instead** button.
4. Anything else is searched as a title, as today. If nothing is found, the bot
   says it did not get that, gives three examples and shows the menu.

### It remembers what you are talking about

For 30 minutes the bot remembers the last list and the last title:

> **You:** the bear
> **Bot:** *(list of 4)*
> **You:** the first one
> **Bot:** *(The Bear, with its buttons)*
> **You:** season 2
> **Bot:** The Bear, season 2. **Download** | **Choose**
> **You:** follow it
> **Bot:** *(new episodes only, from here, or from the beginning)*

`1` picks from an open list; without a list, or past its end, a number is a title
("1917"). This memory is lost when the bot restarts, which costs nothing but
writing the title again.

### Writing never starts anything by itself

| Kind | What happens |
|---|---|
| Looking | Answered at once |
| Easy to undo: pause, resume, check now, messages on or off | Done at once, and it says what it did |
| Download, start or stop Auto-download, retry, dismiss, redo, stop seeding | Shows exactly what it understood, with one button to do it |
| Delete | Shows the plan with what goes and how much space, then the red button. Writing "yes" does nothing |

A trash can reaction on a message of the bot deletes that message
(MickMarch/medialab#234), for approved people in private messages only. It stops
nothing that was started.

**Clearing the chat** (MickMarch/medialab#254, Draft). `clear messages`, `clear chat` or
the menu's **Clear chat** counts the bot's messages in the private chat and shows
"Delete my 214 messages?" with one red button. After it is pressed the bot deletes
them, newest first, and leaves nothing behind but a short note that goes away by itself.

- Only the bot's own messages. Discord does not let a bot delete the other person's
  messages in a private chat, and the answer says so.
- Discord has no way to delete several at once there, so many messages take a while.
  The bot keeps answering meanwhile, and what it sends after the press stays.
- Interrupted by a restart, it stops; writing it again deletes the rest.
- It touches no download, no job and no message that is still to be delivered.

So a misunderstood phrase costs one ignored message, never a wrong download or a
lost file. When a title matches several things, it shows a list to pick from.
`delete`, `do I have` and `redo` look in the library first, `pause` and
`stop following` on the watchlist first, everything else searches.

### Jobs the bot gains

Every one uses what the gateway already offers, and each is also reachable with
buttons from a title or from the menu:

- **Title:** Download (best version by itself, with the same questions as the web:
  second copy, lower resolution) beside Choose; cast; trailer link; season and
  episode overview with what is missing.
- **Person:** their movies and shows.
- **Auto-download:** adding any movie or show, by phrase or with an
  **Auto-download** button on every title, also one found by searching. It asks what
  the web asks: for a movie, home release only or a cam until then; for a show, new
  episodes only, from a season and episode, or from the beginning; and the
  resolution. Then the options of one already on the list, pause, resume, check
  now, retry an episode, and the question about a season that has no pack.
- **Jobs:** redo a finished one.
- **Library:** a list, and deleting a movie, a season or a file. It replaces
  Delete's list of jobs, which misses files medialab did not download.
- **Website:** the address of the web UI at home, for someone who asks. No
  container can see the address of the host, so it is a setting of the gateway,
  `web_address`, which `medialab-setup` asks for. An approved person can change it
  in the bot too, with a button and a form, or by writing "change the link to
  192.168.1.20" and pressing Save. The bot takes only addresses at home, so nobody
  can lead the others to a copy of the login page elsewhere. It is the one setting
  the bot can change (MickMarch/medialab#230).

A preferred resolution in the phrase (`in 4k`) opens Choose at that resolution,
because Download always uses the resolution from Settings.

### Mood

Each person has their own meter from 0 to 100, starting at 60.

| Meter | Face | "download dune" gets |
|---|---|---|
| 80 and up | 😄 Delighted | "For you? Anything." |
| 60 to 79 | 🙂 Happy | "On it." |
| 40 to 59 | 😐 Fine | "Dune. Sure." |
| 20 to 39 | 😒 Grumpy | "Oh, now you need me." |
| Under 20 | 😡 Furious | "Fine. FINE. Here's your stupid sand movie." |

| It hears | Meter |
|---|---|
| please | +3 |
| thanks, a compliment | +6 |
| sorry | +10 |
| an insult aimed at it | -15 |
| nothing | moves 2 an hour back to 60 |

- The mood **only changes the line it says first**. What it does, the title, the
  sizes, warnings and errors are the same and plain in every mood. It never
  refuses and never makes anyone wait.
- `how are you` or `mood` shows the meter: `😒 ▰▰▰▱▱▱▱▱▱▱ 31/100`. The menu shows
  the face.
- An insult that is also a title ("Shut Up") gets a reply in kind and the
  **Search instead** button. An insult after a command (`download dune you idiot`)
  is taken off, and Dune is still found.
- Several lines per mood and occasion, none repeated until the others are used.
  The same limits as the brush-offs: no slurs, no threats, no remarks about what
  a person is.
- Delete plans, failures and warnings have no joke in front.

### Phrases it misses

The bot counts, per day in its log, how many messages were commands, titles, small
talk and not understood. It never logs what was written. That shows whether the
phrases are any good; the wording itself has to come from the people using it.

### Services

| Service | Owns |
|---|---|
| medialab-contracts | `mood` and `mood_at` on `BotPerson`; the request that sets the mood |
| medialab-orchestrator | The setting `web_address`. Keeps the mood with the person: `PUT /bot/people/{id}/mood` |
| medialab-bot | Phrases, the 30 minutes of memory, the lines, the mood rules, the new jobs |

The bot has no storage of its own, so the mood lives with the person at the
gateway and survives a restart. If it cannot be saved, the answer comes anyway.

## Decisions

1. Fixed phrases, no AI (the owner's choice). Rejected: an online model, which
   costs money, needs a key and sends messages outside; a model on the host, which
   takes graphics memory from games and Jellyfin.
2. The bot may have multi-step jobs. This changes the "UI scope" rule in the
   workspace `CLAUDE.md`, which kept them in the web UI, because the owner asked
   for the everyday jobs and the web UI is not reachable away from home.
3. A button before anything that starts, stops or deletes. Rejected: acting on the
   text alone, since phrase matching will sometimes be wrong.
4. Mood changes only how it talks, one mood per person (the owner's choice).
   Rejected: refusing until someone apologises; a shared mood.
5. Upkeep and Settings stay in the web UI (the owner's choice). Their long lists
   are awkward in Discord, and anyone approved could change settings.
6. Typing mistakes are forgiven in command words only. Titles go to TMDB as
   written, because guessing at a title finds the wrong one.
7. Our own phrase table. Rejected: a language library, which adds a large
   dependency for about 40 phrases.

## Open questions

None.

## Test plan

- contracts, orchestrator: the mood is kept, bounded to 0 and 100, 60 for people
  already approved, 404 for an unknown person.
- bot, phrases: a table of messages and what each must mean, with every example
  above, typing mistakes, and at least 40 real titles that contain command words
  ("Get Out", "Stop Making Sense", "Delete Me", "1917", "Thank You for Smoking").
  Each of those either is searched or offers the search button.
- bot, safety: no text, "yes" included, ever calls download, start, stop, redo,
  retry, dismiss or delete at the gateway; only a button does. Strangers still get
  only a brush-off and are never parsed.
- bot, memory: "the first one", "season 2", "it", after 30 minutes, two people at
  once.
- bot, mood: every rule, the drift, the faces; the facts in an answer are the same
  in every mood; no line contains a slur; the gateway away.
- bot, new jobs: each against a stand-in gateway, including refusals.
- Whole: the real bot, gateway and web together on a copy of the database, one
  conversation per row of the first table.

## Rollout

Two steps, each useful by itself:

1. **Phrases and the missing jobs.** medialab-orchestrator for `web_address`, then
   medialab-bot, which works without it.
2. **Mood.** contracts, orchestrator, then medialab-bot. One added column; nothing
   existing changes.
