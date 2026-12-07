# Changelog

Each `## X.Y.Z` section becomes the notes of the GitHub release tagged `vX.Y.Z`.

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
