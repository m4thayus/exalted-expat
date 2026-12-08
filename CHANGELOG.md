# Changelog

Each `## X.Y.Z` section becomes the notes of the GitHub release tagged `vX.Y.Z`.

## 0.4.0

- New window: `/expat ui`, the minimap button, or Exalted Expat in the minimap's addon menu.
  - The header shows the tracked faction and a bar with one segment per rank, Neutral
    through Revered, sized by each rank's share of the rep. A light fill shows where every
    quest left would take you.
  - An outlook line gives the level you'd reach Exalted at if you did each quest as it
    unlocks, or how far short every quest left would leave you and how many Runecloth
    turn-ins would cover it. It includes an estimate of the 25% share from the other cities'
    quests on your side.
  - **Next** ranks zones by the rep you can collect there at your level.
  - **Zone** lists one zone's quests with rep, quest giver, coordinates and missing
    prerequisites. Hover for details, right-click to skip.
  - It refreshes on turn-ins, level-ups and zone changes.
- New minimap button: left-click for the window, right-click for settings, drag to move. It
  fades with the other minimap controls.
- New settings page under Options → AddOns (`/expat options`): tracked faction, coordinates,
  minimap button, and the out-level rep rule.
- The `/expat` summary ends with the same outlook line.
- Rep figures are listed values by default, because Forever gives full rep for out-leveled
  quests. Classic's out-level rule is an opt-in (`/expat penalty on` or the settings page).
  An earlier `/expat penalty off` choice is dropped, since off is the default.
- Needs a full game restart after updating (new files and TOC lines), not just `/reload`.

## 0.3.0

- Quest lists and `/expat quest` show where each quest starts, from QuestieDB's spawn data:
  `Sentinel Tysha Moonblade (40.3, 59.7)`. The zone is named when the quest giver is in a
  different zone from the list (`Delgren the Purifier (Ashenvale 26.2, 38.7)`), and objects
  with several locations note how many.
- New `/expat coords [on, off]` to hide or show them (on by default, account-wide).
  Coordinates are text only; there are still no map pins or arrows.

## 0.2.1

- `/expat penalty` is now account-wide (it reflects a game rule, not a character choice).
  A value set per character in 0.2.0 moves to the account automatically.
- Needs a full game restart after updating (new saved-variables file), not just `/reload`.

## 0.2.0

- New `/expat next [n]`: zones ranked by how much of your faction's rep you can collect there
  at your current level.
- New `/expat expiring [levels]`: zones other than yours whose quests lose rep within the next
  few levels (default 3).
- New `/expat penalty`: show or change the out-leveled rep rule (Classic: full rep up to 5
  levels over a quest, then -20% per level down to 10%). Forever may not reduce rep at all;
  see the README.
- `/expat <zone>` rows show "full rep until level N" or the reduced value; the summary adds an
  at-your-level total.

## 0.1.0

- First version: per-zone checklist of remaining reputation quests for one faction, filtered
  to your race and class, with `/expat`, `/expat <zone> [all]`, `/expat here`,
  `/expat faction`, `/expat quest` and a manual skip list.
