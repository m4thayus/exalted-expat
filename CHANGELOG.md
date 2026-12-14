# Changelog

Each `## X.Y.Z` section becomes the notes of the GitHub release tagged `vX.Y.Z`.

## 0.6.0

Needs a full client restart: the TOC loads a new file, `Report.lua`.

- `/expat audit` and the window's Audit button compare your standing with your starting
  rep plus every completed quest. Starting rep for the four Alliance capitals comes from
  Wowcalc's race tables. `/expat audit start <n>` sets your own value.
- `/expat report` and the Audit button open the full audit, quest by quest, in a window you
  can copy from. Each audit also stores the report in the saved variables file.
- After each turn-in, the addon prints the rep each Alliance capital and your tracked faction
  gained next to what it expected. Mismatches are logged and shown in the audit. Turn it off
  with `/expat check off` or in the settings. A fractional share such as 12.5 passes as 12 or
  13, because the game keeps the fraction and shows whole points.

- Shared city rep follows three in-game findings. Quests below level 11 pay no share. On a
  quest that names two cities, only one shares, and the other named city also gets the
  quarter. Quests whose QuestieDB data lists every capital keep their listed amounts. The
  starter-valley exception is gone, because the level rule covers it.
- The audit skips blacklisted quests. Crown of the Earth (934) shows as done but never pays.
- `/expat quest` shows an inferred share on a named city as "(+25 shared)".

## 0.5.0

- Shared city rep: when QuestieDB lists no rep for your Alliance faction on a quest that
  pays another Alliance capital, the addon counts 25% of the largest capital amount. In game,
  Redridge quests paying Stormwind 25, 50, 75 and 100 paid Darnassus 6, 13, 19 and 25.
- Quests that start in Northshire Valley, Coldridge Valley or Shadowglen get no inferred share.
- Rep totals and the outlook line rise for every Alliance faction. Horde factions don't change.

## 0.4.0

- New window: `/expat ui`, the minimap button, or Exalted Expat in the minimap's addon menu.
  - The header shows the tracked faction and a bar with one segment per rank, Neutral
    through Revered, sized by each rank's share of the rep. A white mark shows your standing
    and a blue fill in the rested XP color shows where every quest left would take you.
  - An outlook line gives the level you'd reach Exalted at if you did each quest as it
    unlocks, or how far short every quest left would leave you and how many Runecloth
    turn-ins would cover it.
  - **Current** lists the quests left in the zone you're in.
  - **Next** ranks zones by the rep you can collect there at your level.
  - **By Zone** lists one zone's quests with rep, quest giver, coordinates and missing
    prerequisites. Hover for details, right-click to skip.
  - It refreshes on turn-ins, level-ups and zone changes.
- New minimap button: left-click for the window, right-click for settings, drag to move. It
  uses LibDBIcon, so it fades with the other minimap buttons.
- New settings page under Options → AddOns (`/expat options`): tracked faction, coordinates
  and the minimap button.
- The `/expat` summary ends with the same outlook line.
- Removed `/expat penalty` and `/expat expiring`. Forever gives full rep for out-leveled
  quests, so every figure is the listed rep and no quest loses rep as you level. Their saved
  settings are dropped on load.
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
