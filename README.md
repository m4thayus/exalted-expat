# Exalted Expat

Chat-only checklist of the reputation quests a character still has left for one faction,
filtered to that character's race and class. Built for getting another race's mount
(Darnassus sabers on a Skyborne, Stormwind horses on someone else, and so on) in
World of Warcraft: Forever.

It's not a quest guide: no map pins, no arrows, no tracker. You quest on your own and run
`/expat` when you think you've finished an area.

## Install

1. Install **QuestieDB** (the data library Questie uses; it has no UI of its own). You only
   need the `QuestieDB` folder, not `Questie`.
2. Copy this `ExaltedExpat` folder into your Forever install's `Interface/AddOns` folder,
   next to `QuestieDB`.
3. In game: `/expat faction darnassus`. The setting is saved per character.

If the addon list says "out of date", tick *Load out of date AddOns*. The TOC declares
Forever's interface `16001`.

## Commands

| Command | What it does |
| --- | --- |
| `/expat` | Summary by zone: quests left now, quests that unlock at a higher level, zones complete, listed rep vs. what you need for Exalted |
| `/expat <zone>` | Every quest left in that zone: level, ID, rep, who starts it, and any unfinished prerequisite |
| `/expat <zone> all` | Same, plus the hidden quests and why each is hidden |
| `/expat here` | `/expat <zone>` for the zone you're standing in |
| `/expat faction <name>` | Track a faction. Prefix match, shortest name wins (`storm` → Stormwind) |
| `/expat quest <id>` | Why one quest is or isn't listed |
| `/expat skip <id>` / `unskip <id>` / `skips` | Your own skip list, for anything the data gets wrong |

## What counts

A quest is listed if QuestieDB says it rewards the faction, and it is hidden when any of these
is true:

- your race or class isn't allowed (`requiredRaces` / `requiredClasses`; Skyborne masks use bits 32/33)
- it's on Questie's blacklist (duplicates and quests not in the game; see `Blacklist.lua`)
- it's repeatable (cloth turn-ins and similar)
- you finished a quest it's mutually exclusive with, or the quest a breadcrumb leads to
- you're past its maximum level
- you put it on your skip list

Quests whose required level is above yours are counted separately as "later". Quests whose
prerequisites aren't done are still listed, with the missing prerequisite named.

Reputation numbers are the listed values. Quests you've out-leveled give less, and the
addon doesn't try to model that.

## Data and licensing

- Quest data is read from QuestieDB at runtime. Nothing is copied here, so updating the data
  means updating QuestieDB. Its Forever layer is derived from Wowhead's Forever data by the
  QuestieDB maintainers.
- `Blacklist.lua` is the only vendored data: the entries of Questie's quest blacklist, evaluated
  with Questie's Forever rules, that reward capital-city reputation. Regenerate it with
  `tools/gen_blacklist.lua` (instructions in the file).
- Questie and QuestieDB ask for GPLv3 on contributions and allow GPLv3 forks, so this addon is
  GPL-3.0-or-later. See `LICENSE`.

## Testing offline

`tools/emulator_test.lua` loads QuestieDB (Forever, Source mode) in QuestieDB's own client
emulator, stubs the few WoW APIs used here, and runs the commands for a level 13 Skyborne
Hunter. `tools/fixture_completed.txt` marks the Teldrassil and Darnassus quests done.
Run it from a QuestieDB checkout:

```sh
./tools/lua-binary/linux-x64/lua /path/to/ExaltedExpat/tools/emulator_test.lua \
  /path/to/ExaltedExpat /path/to/ExaltedExpat/tools/fixture_completed.txt 13
```
