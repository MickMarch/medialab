# Spec: Phone-first title and person pages, and themes

Status: Approved
Issue: MickMarch/medialab#199

## Problem

On a phone the title and person pages are hard to use. Part of that was an old
cached stylesheet (MickMarch/medialab#198), but at 375px the current layout is
still poor: two rows of navigation, a poster that fills the first screen, and
key people as a tall grid of centred faces. The page is 2090px tall. The app
also has one hardcoded dark palette.

## Goal and non-goals

Goal: title and person pages that read well on a phone first and use the width
on a desktop, cast as compact badges everywhere, and five themes with light and
dark, chosen in Settings.

Non-goals: new data, new gateway endpoints, restyling the flow of the Jobs,
Watchlist or Settings pages beyond colours, custom user palettes.

## Design

Only medialab-web changes.

**Person badge.** One link, about 54px high, corners of 12px, a light emboss
(inset highlight plus a small shadow), a 38px photo with 9px corners (initial
when there is none), the name, and the role under it in smaller muted text. The
role is one line with an ellipsis. Used by the card's cast row and the title
page's cast.

**Title page, in order:** backdrop (16:9 on a phone, up to 320px high on a
desktop), small poster beside title, facts and genres, a full-width Download
with Save and Trailer under it, overview, cast (two-row sideways scroller with
a cut-off badge at the edge), crew grouped by job as label and names, details.
"See all" opens the full cast or crew as a list with roles in full. On a
desktop the poster overlaps the backdrop, title, actions and overview sit
beside it, and crew and details share a row.

**Person page, in order:** photo beside name and facts, biography cut to four
lines with "Read more", kind filter, sort and page size, then credits as rows
(small poster, title, year and role, library or watchlist badge) in place of
the poster grid. A row opens the same detail card as today.

**Navigation on a phone** is one row that scrolls if needed. The brand is hidden
and Sign out moves to the Settings page at every width.

**Themes.** Every colour becomes a CSS variable set by `data-theme` and
`data-mode` on `<html>`. Status badges use a filled colour with its own text
colour.

| Theme | Light | Dark | Source and license |
|---|---|---|---|
| Slate (default) | Radix slate and blue | same | radix-ui/colors, MIT |
| Catppuccin | Latte | Mocha | catppuccin/palette, MIT |
| Rose Pine | Dawn | Main | rose-pine/palette, MIT |
| Gruvbox | light | dark | morhetz/gruvbox, MIT/X11 |
| Flexoki | light | dark | kepano/flexoki, MIT |

A few roles use a darker shade than the palette's default so text passes. The
licenses ship in a third-party notices file.

**Choosing.** Settings gets an Appearance section: theme, and mode as System,
Light or Dark. It applies at once and is kept in a long-lived cookie, read by
the server so the first paint is right. An unknown value falls back to the
default.

## Decisions

1. The choice is per browser, in a cookie. A gateway setting was rejected:
   one shared password means it would change the look for everyone.
2. System is the default mode, so existing users follow their device.
3. The main action sits under the title, not in a sticky bottom bar. The
   research found only weak evidence for the bar, and it covers content.
4. Sideways scrolling is only for the first cast members. The full cast is a
   list, because long carousels are hard to get through.
5. Roles are cut with an ellipsis in badges but shown in full under "See all".
6. Everforest and Solarized were rejected: their light accents or text fall
   under 4.5:1.

## Open questions

None.

## Test plan

medialab-web:

- Every theme defines every variable in both modes, and text, muted, accent,
  button and badge pairs reach 4.5:1 (computed in a test).
- No colour literal remains outside the theme blocks.
- The cookie sets `data-theme` and `data-mode`; unknown values fall back.
- The Appearance form saves and re-renders; it requires a session.
- Title page: crew grouped by job, section order, full roles under "See all".
- Person page: credit rows keep filter, sort, paging and the detail card.
- Checked by hand at 320, 375 and 1280px in every theme: no sideways page
  scroll.

## Rollout

One medialab-web PR for themes, then one for the pages. No migration.
