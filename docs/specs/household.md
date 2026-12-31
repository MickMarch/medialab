# Spec: medialab for the whole household

Status: Shipped
Issues: MickMarch/medialab#260 (names), #261 (Coming Up), #262 (people and roles),
#263 (needs an admin)

## Problem

medialab is built around its owner. Someone who knows Netflix, Spotify and Audible has
to ask the owner for a movie, for three reasons:

- **Names.** "Download" means "save to this phone" in every app they know. "Following",
  "Jobs" and "In Jellyfin" describe how medialab works, not what they get.
- **One password.** It opens everything, deleting and settings included.
- **Problems are scattered.** A stuck download is on Jobs, a season without a pack on
  Following, a new person on Settings. Nothing says who is waiting.

Observed: requests go through the owner, everyone shares one Jellyfin account on the
TVs, and the phone is where a second person would use medialab. **Not tested:** that
better names and one page are enough for them to manage alone. Part 2 ends with that test,
before the larger parts are built.

## Goal and non-goals

Goal: a person who does not know what a torrent is picks something on their phone, sees
when it can be watched, and turns on the TV. They cannot break anything, and what they
cannot solve reaches an admin, who handles it when there is time.

Non-goals: a separate list per person; more than two roles; children signing in; people in
other homes; age limits, which Jellyfin has per user.

In the examples Sam is the admin and Alex is a general user. No name is written into the code.

## Design

### Part 1: names (#260)

| Today | New |
|---|---|
| Download, Follow, Follow when out | **Add to Library** |
| Downloading | **Adding, 40%** |
| Followed, not out yet | **Coming 14 March**, or **Coming, no date yet** |
| In Jellyfin | **Ready to watch** |
| Follow the new episodes | **Keep adding new episodes** (switch) |
| Stop following | **Stop adding new episodes**; for a movie **Remove** |
| Follow, updates only | **Just keep me posted** (admin) |
| Download... | **Choose a version** (admin) |
| Following and Jobs | **Coming Up** |

One button, and medialab works out what it means:

| Title | Add to Library does |
|---|---|
| Movie that is out | gets it now |
| Movie that is not out | gets it when it is out |
| Show | asks: whole show, some seasons, or only new episodes; with the switch, on for a show still running |
| Already there or on its way | no button; the state stands in its place |

- Quality is never asked. It comes from Settings, as with today's one-tap download. When
  nothing exists at that quality, the best lower one is taken for a general user; an admin
  is asked, as today.
- The words torrent, seeders, release, job and scan appear only on admin pages.
- The bot uses the same words. Everything people can write today keeps working.

### Part 2: Coming Up (#261)

`/coming-up` replaces Following and Jobs, whose addresses lead there. The menu is
**Discover, Coming Up, Library**, and **Settings** for an admin.

> ▸ **Needs attention (2)**: Severance, Dune
>
> **Downloading**
> ▾ Severance - 2 downloading, 5 ready, 1 problem
>     Season 2 Episode 6, 40%
>     Season 2 Episode 7, 12%
>
> **Waiting**: ▸ The Bear - 3 waiting
> **Ready to watch**: Arrival
> **Not out yet**: Dune: Part Three - 18 December

- **One card per title.** A show opens to its episodes, in episode order. A season that came as
  one download is one row. A movie shows its progress on the card, with nothing to open.
- **A card stands in one group:** the first that applies of Downloading (which includes the
  steps after it, worded "Almost ready"), Waiting, Ready to watch, Not out yet. A show that
  downloads and has a next season coming names that date on its card.
- **Needs attention** is first, closed, with the number and the names. Only the affected
  episodes are in it; the show's card stays in its own group with a mark. It
  is not there when nothing is wrong.
- **Ready to watch** covers the last 7 days. Older titles are in the Library.
- **Not out yet** is by date, with "In cinemas now", "No date yet" and "Cancelled or ended"
  as on today's Upcoming.
- Choices about a followed show (seasons, pause, quality) move to its title page.
- Today's Jobs page stays for admins as Settings > Maintenance > **All downloads**, with its
  filters, bulk delete and stop seeding.

**The test.** After parts 1 and 2 are live, a second person uses the site on their phone for five
minutes, with no help: find a movie, add it, say when it can be watched. What stops
them is fixed before part 3 starts, and may change parts 3 and 4.

### Part 3: people, roles and profiles (#262)

**Signing in.** With a Jellyfin name and password.

1. The web UI passes them to the gateway, which has medialab-jellyfin ask Jellyfin.
2. Jellyfin says whether they are right and who it is. The session Jellyfin opens for that
   is closed at once.
3. An approved person is signed in. Anyone else sees "Ask Sam to let you in" and is put on the
   attention list.

- **Nobody gets in without approval**, so a child's account or the shared TV account stays out by
  not being approved. Being a Jellyfin administrator gives no rights in medialab.
- The password is never stored or logged, also not in an error about a wrong form.
- An account without a password is refused: anyone who knows its name could use it.
- Wrong name, wrong password and disabled account get the same answer. Attempts are limited per
  address and per name, below the number at which Jellyfin locks an account.
- medialab asks Jellyfin every 15 minutes whether a signed-in person still exists and is
  enabled. While Jellyfin is down, the last answer counts.
- **`WEB_PASSWORD` becomes the emergency key,** behind a small link on the sign-in page. It
  opens everything as an admin without a name. It approves the first admin and works when Jellyfin
  is down. Only the admin should have it.

**Roles.**

| | General | Admin |
|---|---|---|
| Discover, Library, Coming Up, notifications, own profile | yes | yes |
| Add to Library | yes, within the limits | yes |
| Cancel a title that is not ready yet, stop adding episodes | what they added | everything |
| Try another copy | what they added, twice | everything |
| "We're done with this" | yes | not needed |
| Delete, choose a version, just keep me posted | no | yes |
| Settings, people, All downloads, Clean up, Tidy names | no | yes |

- **Limits for a general user**, both in Settings: one request may take 100 GB, and 50 GB of
  the disk stays free. Downloads start until the next one would pass a limit; the
  rest wait as one item for an admin. That way a long show can be started the same evening.
- **The gateway decides, not the page.** The web UI and the bot say with every call who it is
  for; the gateway looks up the role and refuses. Hidden buttons are only for comfort. Every
  gateway address states who may use it, and one that does not is refused. Calls without a
  person are accepted only where a service itself needs them, such as health and the
  bot collecting messages.
- **Added by** is stored with each title and download. What exists today, and what is
  added with the emergency key, has no name and belongs to the admins. The first person to add
  a title owns it.
- The last admin cannot be removed or made general. Removing someone signs them out
  everywhere; what they added stays.

**People** in Settings replaces Discord people: picture, name, role, which Discord person it is,
Approve, Remove. A Discord person approved today and not connected to anybody has the
rights of a general user, with their Discord name.

**Profile**, behind the picture in the top corner:

| | |
|---|---|
| Name | the Jellyfin name until another is entered; at most 40 characters. It is not the sign-in name. |
| Picture | kept in Jellyfin, so the TV shows the same one. JPEG, PNG or WebP up to 10 MB, cropped square and written anew at 512 px, which removes the place a phone stores in a photo. Without one: the first letter on a colour. |
| Look, start page | as today, per browser |
| Messages | on or off, when connected to Discord |
| Sign out | |

Names and pictures show on Coming Up cards ("added by Alex") and on the attention list.
"Seen" in the notification centre becomes per person.

### Part 4: what needs an admin (#263)

One list, kept by the gateway, with the same contents in the web UI and in Discord.

| Item | Reads | Buttons |
|---|---|---|
| Stuck download | Alex is waiting for Severance S2 E6. The copy stopped downloading. | Try another copy, Try again, Choose a version, Give up |
| Over a limit | Alex wants all of ER. 98 GB was added, 11 seasons wait. | Add the rest, Leave it at this |
| Season without a pack | Silo season 3 is not there as one download. | the choices Following has today |
| Done with it | Alex is done with Arrival, 14 GB. | Delete, Keep |
| New person | "alex" wants to use medialab. | Approve, Approve as admin, Refuse; in Discord a link to the web page |

- **Nothing waits for a quick answer.** An item stays until someone deals with it or it solves
  itself, also after a restart. Dealt with in one place, it is gone in the other; a press on
  an old button says "Already taken care of" and changes nothing.
- **What a general user sees** for their own download: what happened in plain words and **Try
  another copy**. After two tries, or **Ask Sam**, it reads "Sam is on it", or "An admin is
  on it" when there are several. A problem with somebody else's title only reads "Delayed".
- **Try another copy** picks the best one that has not failed for this title before. It is not
  offered when files are already in the library; then it goes to the admin.

**In the web UI** it is the Needs attention group on Coming Up, for an admin with every kind of
item, and a number on the menu link.

**In Discord:**

- **A message names the person:** "Alex needs you: Severance S2 E6 is stuck.", with a **Show
  me** button that works at any later time. Items that arrive close together are one message.
- It is sent once per item: at once for a request, a new person, or a download that an admin
  or medialab itself added; for Alex's own download when both tries are used, on **Ask Sam**,
  or after 24 hours.
- **`attention`** (also "what needs me", and the menu button) goes through the list one at a time:

  > **1 of 4** - Alex is waiting for Severance S2 E6. The copy stopped downloading.
  > [Try another copy] [Try again] [Choose a version] [Give up] [Skip] [Stop]

  After a button the next one follows. Nothing is held open: stopping halfway loses nothing, and
  `attention` starts again with what is left. A general user gets their own items.
- **Ready messages** also carry the name: an admin gets "Dune is ready to watch, added by Alex".
  A connected general user gets only what they added.
- With messages at `discreet` the text is "Something needs you", without a name or a title. At
  `off` nothing is sent; the command still works.

### Services

| Service | Adds |
|---|---|
| medialab-contracts | person, role, attention item and its kinds, the header that names the person |
| medialab-jellyfin | check a name and password; list accounts; read and save a picture |
| medialab-orchestrator | tables for people and for requests; added by; roles on every address; the attention list; the Coming Up list, already grouped |
| torrent-downloader | leave out copies that failed when it picks one |
| medialab-web | the names, Coming Up, sign-in, People, Profile |
| medialab-bot | the names, `attention`, messages with names, who is asking |

| Endpoint | Does |
|---|---|
| `GET /coming-up` | cards by group, for the person asking |
| `POST /household/sign-in` | check with Jellyfin; answers the person, or waiting |
| `GET /household`, `PUT` and `DELETE /household/{id}` | list, change role, name and Discord person, remove |
| `POST /household/{id}/sign-out` | sign this person out on every device |
| `GET`, `PUT /household/{id}/picture` | the picture |
| `GET /attention` | the items the person may act on |
| `POST /attention/{id}/{action}` | do it; refused when already done |
| `POST /attention/{id}/ask_admin` | hand an own stuck download to an admin |
| `POST /library/{item_id}/done-with` | ask for a title to be deleted |

The gateway's `/people` is about actors, hence `/household`.

Stuck downloads and seasons without a pack are read from the downloads and shows themselves, never
copied, so the list cannot disagree with them. Only requests, titles somebody is done with, and new
people are stored.

## Decisions

1. **Add to Library** (user). Rejected: Download, which means something else on a phone.
2. One page for Following and Jobs. Both answer "when can I watch it".
3. Only the failed episode goes to Needs attention. Rejected: the whole show, which would hide
   its running downloads in a closed group.
4. Two roles and one shared list. Rejected: a list per person, since the household watches
   on the same TVs.
5. Jellyfin accounts for signing in (user: more accounts are easy to make). Rejected: a second set
   of passwords.
6. The role is chosen in medialab. Rejected: taking it from Jellyfin, where the TV
   account is an administrator today.
7. No approval for ordinary requests. Asking first is what this is meant to end.
8. The size limit counts what is found while downloading. Rejected: a size before adding,
   which needs a search per season and is a guess for what is not out.
9. The display name is kept in medialab, the picture in Jellyfin. Changing the Jellyfin name
   would change what the person types to sign in.
10. One attention list for both places (user), so there is nothing to keep equal.
11. "Alex added Dune" is not a message by itself. Rejected as noise; the name is on the card
    and on the ready message.
12. A new person is approved in the web UI only (user). The bot shows the item with a link, as
    [private-bot.md](private-bot.md) has it. Rejected: approving from Discord, where a stolen
    account could let anyone in. The gateway also refuses it, and any change of a role or a Discord
    person, when an admin asks from Discord.
13. 100 GB per request and 50 GB free to start with (user). Both can be changed.
14. The library filters, deleting several titles and the notification centre are finished
    first (user), with the new names in them.

## Open questions

None.

## Tried on a throwaway Jellyfin

- Jellyfin accepts a picture for a user with medialab's key.
- medialab's Jellyfin key keeps working, and the TV stays signed in, when the TV account is no
  longer an administrator.

## Security

- The site is plain `http` at home, so a password can be read by someone already on the home
  network. That is true today; now it is also a Jellyfin password. A password used
  nowhere else is advised on the People page.
- The header that names the person is believed only with the gateway's key, which only the web UI
  and the bot have.
- Part 3 and part 4 get a security review besides the normal one.

## Test plan

- medialab-contracts: the shapes and roles.
- medialab-jellyfin: right, wrong, disabled and passwordless accounts; Jellyfin's session closed
  after the check, also after an error; no password in a log or an answer; pictures.
- medialab-orchestrator: **every address has a role, and a test fails for one that has none**;
  each admin action refused for a general user, for a removed one and without a person; the last
  admin; added by, old rows included; both limits; each attention item appears, is dealt with once
  and disappears; two presses at the same time; messages once per item, with the name,
  and without it at `discreet`; grouping on Coming Up, with a show in several states.
- torrent-downloader: a failed copy is not picked again.
- medialab-web: no admin link, button or page for a general user; sign-in, waiting, emergency key;
  a changed session cookie is refused; a file that is not a picture; old addresses; 320 and 384 px.
- medialab-bot: `attention` from first to last, Skip, Stop, already done, nothing to do; an old Show
  me button; a general user sees only their own; old phrases still work.

## Rollout

Four parts, each live before the next.

1. Names: contracts and orchestrator (chosen seasons, no later episodes, jobs of one title), then
   web and bot.
2. Coming Up: contracts, orchestrator, web. Then the test with a second person.
3. People: contracts, jellyfin, orchestrator, web and bot, in one update. Database backup first.
   Everyone signs in again.
4. Attention: contracts, downloader, orchestrator, web, bot.

By hand, for part 3:

1. In Jellyfin, make an account for each person, with a password. One of them is the
   admin's own, and it becomes a Jellyfin administrator too.
2. Sign in to medialab with it, then approve it as admin with the emergency key.
3. Connect the Discord people on the People page.
4. Once the new administrator works in Jellyfin, take that right from the TV account. It keeps the
   watch history and stays signed in on the TVs.

On approval, "UI scope" in the root `CLAUDE.md` gets the attention list as something the bot does.
