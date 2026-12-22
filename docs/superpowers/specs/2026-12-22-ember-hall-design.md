# Ember Hall: iPhone redesign

Approved by the owner on 2026-12-11 from the proposal canvas. Tokens and rules live in `NORSE_MIXOLOGY_BUILD.md` → Design System; this file records what each screen is for.

## Why

The app opened on a list, said the same status four different ways, and set most text at 10 to 13 pt. The redesign answers "what can I make tonight?" first, uses one wording for status, and is readable from across a counter.

## Screens

- **Tonight** (new, first tab): how many cocktails you can make, a row of those drinks, and the one bottle that would add the most. Settings opens from the gear.
- **Recipes:** Ready, Close (a swap, or one bottle away) and All, each with a count. Common filters are chips; the rest are in the filter sheet. "For my taste" keeps only drinks that lean your way.
- **Recipe:** the drink's colour and glass (or your first photo), a status card, ingredients with ml/oz and batch size, method, and "Make instead" when something is missing. The bottom button is the next step: "Start mixing", or "I have it" / "Add to list".
- **Start mixing:** ingredients to put out, then one step at a time in large type, with the screen kept awake.
- **Cabinet:** shelves of tiles by kind, a "running low" mark, the pantry, and what the shelves make. The shopping list is its second segment.
- **Saved:** favourites, each with its status today.
- **Settings:** taste sliders, pantry, measurements and appearance, backup, about.
- **Taste quiz:** two drinks to choose between, or "I like both". The pantry is the sixth step on first run.

## Decisions

- Running low is a mark for the user. It doesn't affect matching, and it is optional in backups, so older files still restore.
- A slider near the middle settles on exactly 0.5, "No preference", which leaves that flavour out of the sorting.
- "Last backup" is recorded only when the share sheet reports that the file was saved or sent.
