# Spec: Private Discord bot, rude to strangers

Status: Approved
Issue: MickMarch/medialab#213

## Problem

Every member of the Discord server can run every command, including `/delete`.
Discord's command menu also lists them for everyone, with names such as
"Search TMDB" and "stop-seeding", so the bot's purpose is public.

**Who needs it:** the owner, who shares a server with people who are not meant
to use or know about medialab. **Without code:** Server Settings > Integrations
can limit the commands to chosen members and hides them from the rest. That
works today and is worth doing until this ships. It gives no brush-off, does not
cover private messages, and is set up again for every server.
**Remove it when** the bot is replaced by another way in.

## Goal and non-goals

The bot works only in a private message, only for people the owner approved, and
shows nothing about itself to anyone else. Not included: chatting (#210),
different rights per person, and approving people from Discord.

## Design

### No commands at all

Discord shows a bot's commands to everyone who shares a server with it, in
private messages too. There is no way to show them to some people only there. So
the bot has none, neither in the server nor in private messages. An approved
person just writes to it:

| They write | The bot |
|---|---|
| A title, such as `dune` | Searches it, as `/search` does today |
| `menu`, `help`, `hi`, `hello`, `hey`, `start`, `?`, or an old command such as `/jobs` | Shows the menu |

The menu is one message with buttons, so nothing has to be typed:

> **Popular** | **Watchlist** | **Downloads** | **Jobs**
> **Storage** | **Stop seeding** | **Delete** | **Messages on/off**

Short words are searched, not taken for the menu: "Up", "It" and "F1" are movies.

Everything behind the buttons stays as it is. Three buttons ask one question
first, in place of the options the commands had: Popular and Watchlist (movies or
shows), and Jobs (which ones). `/settings` has no button. It needs a service, a
setting and a value, and the web UI has all three on one page. The answers to a title search end
with a **Menu** button.

### Everyone else

- A person who is not approved gets one of about 100 rude one-liners, in a
  private message or when they mention the bot in a server. A line is not
  repeated until the others are used up.
- In a server everyone gets that, approved or not. Nothing gives away that some
  people have access.
- The lines say only that it does not want to talk. Nothing about media, access,
  a list or an owner. Rude, but no slurs, threats, or remarks about what a person
  is.
- At most one line per person every 10 seconds, and bots are ignored, so it cannot be
  used to spam a channel or argue with another bot.
- A button on an old message is checked on every press, so someone who was
  removed gets a brush-off there as well.

### Approving people

Settings in the web UI gets a **Discord people** section:

| Person | | |
|---|---|---|
| Mick (@mick) | Approved | **Remove** |
| Sam (@sam_87) | Wrote to the bot today | **Approve** / **Forget** |

1. The person writes anything to the bot and gets a brush-off.
2. They appear in the list, with their unique @name.
3. Someone with the web password presses **Approve**. The bot says hello and
   shows them the menu.

The first person is approved the same way, so there is no id to look up and no
setting to edit. After the update the bot is rude to the owner too, until they
approve themselves.

**Remove** also turns off their media-ready messages. Only the newest 20 people
who wrote are kept, and what they wrote is never stored.

### When medialab does not answer

The bot keeps the last list it read. An approved person is told that medialab
does not answer; anyone else gets a brush-off. With no list at all, everyone does.

### Services

| Service | Owns |
|---|---|
| medialab-contracts | `BotPerson`, its state, the requests |
| medialab-orchestrator | The list, in the job database: `GET /bot/people`, `PUT /bot/people/{id}` (seen by the bot), `POST .../approve`, `DELETE`. Media-ready messages go only to approved people |
| medialab-bot | The check before anything else, the menu, the lines |
| medialab-web | The section in Settings |

The commands registered in the server today are removed at the first start.

### What the owner does by hand

- Write to the bot, then approve yourself in Settings.
- In the Developer Portal: turn **Public Bot** off, and clear the bot's
  description. Its name and picture are public too, and "Media Lab" is a hint.
- If `DISCORD_NOTIFY_WEBHOOK_URL` is set, use a channel only trusted people can
  read: those notices name titles.

## Decisions

1. No commands, only messages and buttons. Rejected: commands limited to private
   messages. Discord still lists them there for every member of the server.
2. The list is managed in the web UI. Rejected: ids in `.env`, which need a
   restart and a developer setting in Discord to look up.
3. Being approved means everything, delete included. Rejected: rights per
   person; nobody has asked for it.
4. The bot is rude in a server even to approved people. Rejected: being nice
   there, which shows who has access.
5. The check sits in one place that every message and button passes. Rejected:
   a check in each command, where one is forgotten sooner or later.

## Open questions

1. Private messages need a shared server and the person's privacy setting to
   allow them. The brush-off cannot reach someone who blocks it; nothing is lost.
2. To try with the real bot before building the rest: that text in a private
   message arrives without extra rights (Discord's documentation says so), and
   that answers only the person can see work there.

## Test plan

- contracts: the person and their states.
- orchestrator: seen, approve, remove, the limit of 20, removal turns messages
  off, media-ready messages skip people who are not approved, a login is needed.
- bot: a stranger never causes a gateway call other than being noted; every
  button and message passes the check; no commands are registered; about 100
  different lines, none with a word from a list of give-aways (media, movie,
  download, torrent, server, access, approved); no repeat before all are used; the
  10 seconds; bots ignored; removed while a menu is open; gateway away.
- web: the section, approve, remove, forget.

## Rollout

contracts, orchestrator, then web and bot together. No data is changed. Anyone
with messages turned on is approved by the migration, so none are lost; today
that is nobody.
