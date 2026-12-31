# Spec: colourful themes

Status: Approved
Issue: MickMarch/medialab#272

## Problem

The five themes of `mobile-pages-and-themes.md` colour buttons and links. Their
backgrounds are nearly black or nearly white, so on a page full of posters they
look the same. A person of the household asked for more colour.

## Goal and non-goals

Six themes that colour the whole page: background, cards, lines and buttons.
Each has a dark and a light side: Ocean (blue, turquoise), Forest (green, gold),
Berry (plum, pink), Sunset (warm brown, orange), Royal (violet, yellow) and
Cherry (red, rose).

Not part of this: themes a person makes, a theme per account, pictures as a
background.

## Design

Only medialab-web changes. Each theme is a palette in `static/themes.css` with
the variables the others have, plus its name in the `Theme` enum. The choice
stays a cookie of the browser. The new ones come first in the list on Profile.

## Decisions

1. The five current themes stay, below the new ones, so nobody's choice
   changes. Rejected: removing those that look alike.
2. Slate stays the default. Rejected: a colourful default, which would change
   the page of everybody who never chose.
3. A button that deletes never looks like the main button. Where the main colour
   is red or orange, the colour for deleting and errors moves away from it.

## Test plan

medialab-web: every palette is complete, all text pairs reach a contrast of
4.5:1 on both sides, what is selected stands out, and the delete colour differs
from the main button.

## Rollout

One PR in medialab-web. No migration.
