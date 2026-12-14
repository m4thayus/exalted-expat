# Exalted Expat

A checklist of the reputation quests a character still has left for one faction, filtered
to that character's race and class, in a window or in chat. Built for getting another race's mount
(Darnassus sabers on a Skyborne, Stormwind horses on someone else, and so on) in
World of Warcraft: Forever.

It's not a quest guide: no map pins, no arrows, no tracker. It shows where each quest starts
as plain coordinates, which `/expat coords off` hides. You quest on your own and check the
list when you think you've finished an area.

## The window

`/expat ui`, the minimap button, or Exalted Expat in the minimap's addon menu opens a window
built from Blizzard's own UI templates, so it matches the stock interface and any skin that
restyles it. Right-click the minimap button for the settings page.

- The header shows the tracked faction and a bar with one segment per rank, Neutral through
  Revered, each as wide as its share of the rep to Exalted. The solid fill and the white
  mark are your standing. The blue fill, in the rested XP color, is where every quest left
  would take you. Hover the bar for the numbers.
- The outlook line says at which level you'd reach Exalted if you did each quest as it
  unlocks. When every quest left isn't enough, it says how far short you'd be and how many
  repeatable Runecloth turn-ins (20 Runecloth each, from level 50) would cover the gap.
- The outlook counts every quest QuestieDB lists for your faction, plus the shared rep
  QuestieDB leaves out (see Shared city rep below).
- **Current** lists the quests left in the zone you're in, and follows you as you travel.
- **Next** ranks zones by the rep you can collect there at your level. Click a zone to open it.
- **By Zone** lists the quests left in the zone you pick from the dropdown. It starts on your
  current zone and keeps your pick when you travel.

Hover a quest for its details. Right-click it to skip it or print it to chat.

The window refreshes when you turn in a quest, level up or change zones. Esc closes it.
The minimap button comes from LibDBIcon, the library most addons use, so it fades in and out
with the other minimap buttons. Drag it around the minimap's edge to move it.

## Settings

Options → AddOns → Exalted Expat (or `/expat options`) has the tracked faction, quest-giver
coordinates, the turn-in rep check and the minimap button. The faction is per character. The rest apply to the whole
account.

## Install

1. Install **QuestieDB** (the data library Questie uses; it has no UI of its own). Get the
   **Forever** build, not "All Flavors". You only need the `QuestieDB` folder, not `Questie`.
2. Download `ExaltedExpat-vX.Y.Z.zip` from the
   [latest release](https://github.com/m4thayus/exalted-expat/releases/latest) and unzip it
   into your Forever install's `Interface/AddOns` folder, next to `QuestieDB`. You should end
   up with `Interface/AddOns/ExaltedExpat/ExaltedExpat.toc`.

   To run from source instead, clone into a folder named exactly **`ExaltedExpat`**. WoW only
   loads an addon whose folder name matches its `.toc`, so a clone named `exalted-expat`
   won't load:

   ```sh
   git clone https://github.com/m4thayus/exalted-expat.git ExaltedExpat
   ```

3. In game: `/expat faction darnassus`. The setting is saved per character.

If the addon list says "out of date", tick *Load out of date AddOns*. The TOC declares
Forever's interface `16001`.

To check QuestieDB loaded: `/run print(QuestDB and QuestDB.name(938))` should print `Mist`.

## Commands

| Command | What it does |
| --- | --- |
| `/expat ui` | Open or close the window |
| `/expat options` | Open the settings page |
| `/expat` | Summary by zone: quests left now, quests that unlock at a higher level, zones complete, listed rep vs. what you need for Exalted |
| `/expat <zone>` | Every quest left in that zone: level, ID, rep, who starts it and where (coordinates), and any unfinished prerequisite |
| `/expat <zone> all` | Same, plus the hidden quests and why each is hidden |
| `/expat here` | `/expat <zone>` for the zone you're standing in |
| `/expat next [n]` | Where to go next: zones ranked by the rep you can collect there at your level (top 5 by default) |
| `/expat coords [on, off]` | Show or hide quest-giver coordinates in the lists (on by default; no arg toggles) |
| `/expat faction <name>` | Track a faction. Prefix match, shortest name wins (`storm` → Stormwind) |
| `/expat quest <id>` | Why one quest is or isn't listed |
| `/expat skip <id>` / `unskip <id>` / `skips` | Your own skip list, for anything the data gets wrong |
| `/expat audit` | Compare your standing with your starting rep plus every completed quest (also the window's Audit button) |
| `/expat report` | The full audit, quest by quest, in a window you can copy from |
| `/expat audit start <n>` / `start reset` | Set your starting rep for the tracked faction, or go back to the race default |
| `/expat check [on, off]` | Check the rep from each turn-in against the addon's numbers (on by default; no arg toggles) |

## What counts

A quest is listed if QuestieDB says it rewards the faction or the quest earns shared city rep
(see below), and it is hidden when any of these is true:

- your race or class isn't allowed (`requiredRaces` / `requiredClasses`; Skyborne masks use bits 32/33)
- it's on Questie's blacklist (duplicates and quests not in the game; see `Blacklist.lua`)
- it's repeatable (cloth turn-ins and similar)
- you finished a quest it's mutually exclusive with, or the quest a breadcrumb leads to
- you're past its maximum level
- you put it on your skip list

Quests whose required level is above yours are counted separately as "later". Quests whose
prerequisites aren't done are still listed, with the missing prerequisite named.

## Shared city rep

In Forever, a quest for one Alliance capital also pays a quarter of its rep to the other
Alliance capitals: Stormwind, Ironforge, Gnomeregan Exiles and Darnassus. QuestieDB lists
only some of these shares. When it lists no rep for your faction, the addon adds 25% of the
largest Alliance capital rep the quest lists. When QuestieDB does list rep for your faction,
the addon uses that number.

Three rules decide when the addon adds a share:

1. **Quest level 11 and up.** Quests below level 11 pay no share. In game, six Elwynn quests
   (levels 2 to 5) and Report to Gryan Stoutmantle (level 10) paid Stormwind only.
2. **One city shares.** When a quest names two cities, only the larger one shares, or the one
   QuestieDB lists first when they tie. The other named city also gets the quarter. In game,
   Underground Assault (Stormwind 100, Gnomeregan 100) paid Gnomeregan 125 and 25 to each
   other city.
3. **QuestieDB's own shares win.** A quest whose QuestieDB data lists every capital already
   carries its shares, at any level, and the addon adds nothing.

Horde cities get no inferred share.

## Checking the numbers

Two tools test the addon's rep numbers against the game.

**Audit** (`/expat audit` or the window's Audit button) adds up:

1. your starting rep for the tracked faction,
2. the rep of every completed quest the addon lists for it,

and compares the sum with your standing. More rep than expected usually means sources the
addon can't see, such as repeatable turn-ins and mob kills. Less rep than expected means the
addon counts quests too high. The audit also shows rep by zone and the logged turn-in checks.

The game keeps fractional rep, so the audit adds exact amounts such as 12.5. Your standing
shows only whole points, and the chat line for a gain shows the change in whole points. A
12.5 share therefore shows as 12 or 13, depending on the fraction left over from earlier gains.
The turn-in check accepts either.

The full audit lists every counted quest with its ID, level, zone, name and rep, and marks
inferred shares. Two places hold it:

- **Report window** (`/expat report`, or the Audit button): select all, then Ctrl+C.
- **Saved variables**: each audit stores the report in `ExaltedExpatCharDB.auditReport`. WoW
  writes it to `WTF\Account\<account>\<realm>\<character>\SavedVariables\ExaltedExpat.lua`
  on `/reload` or logout, ready to compare with Wowhead, Wowcalc or other quest databases.

Starting rep comes from Wowcalc's race tables for the four Alliance capitals:

| Race | Stormwind | Ironforge | Gnomeregan Exiles | Darnassus |
| --- | --- | --- | --- | --- |
| Human | 4,000 | 3,100 | 3,100 | 3,100 |
| Dwarf | 3,100 | 4,000 | 3,100 | 3,100 |
| Gnome | 3,100 | 3,100 | 4,000 | 3,100 |
| Night Elf | 3,100 | 3,100 | 3,100 | 4,000 |
| High Order Skyborne | 3,100 | 2,000 | 2,000 | 500 |

Values count from the start of Neutral, so 3,100 is Friendly 100. For other races and
factions the audit shows the implied starting rep: your standing minus the completed quests.
`/expat audit start <n>` sets a known value.

Every race earns rep at the same rate, so the audit and the turn-in check apply no racial
bonus. WoW Forever humans do not get a reputation gain bonus: the racial Diplomacy bonus was
removed in the racial overhaul, so humans earn faction reputation at the same base rate as
other races.

**Turn-in check** (`/expat check`, on by default) records your standing with each Alliance
capital and the tracked faction when the quest reward window opens. One second after the
turn-in it prints what each faction gained next to what the addon expected, and logs any
mismatch for the audit. A quest turned in without the reward window gets no check.

## Out-leveled quests

Forever gives full reputation for quests you've out-leveled. A level 1 Stormwind quest, A
Threat Within, paid its full 50 rep to a level 25 character. So every rep figure is the
quest's listed value, whatever your level.

## Project layout

| Path | Purpose |
| --- | --- |
| `ExaltedExpat.toc` | Addon manifest: interface version, dependency on QuestieDB, saved variables, load order |
| `ExaltedExpat.lua` | Core: saved variables, QuestieDB access, quest classification and the model functions (`ns.E`) that return plain tables |
| `Chat.lua` | Slash commands and chat output, built on the core |
| `UI.lua` | The window and the addon-menu entry, built on the core |
| `Report.lua` | The audit report window, with text you can select and copy |
| `Minimap.lua` | The minimap button, registered with LibDBIcon |
| `libs/` | Bundled copies of LibStub, CallbackHandler-1.0, LibDataBroker-1.1 and LibDBIcon-1.0, under their own licenses |
| `Options.lua` | The settings page under Options → AddOns |
| `Blacklist.lua` | Generated subset of Questie's quest blacklist (see below) |
| `tools/emulator_test.lua` | Offline smoke test that runs the slash commands against real QuestieDB data |
| `tools/fixture_completed.txt` | Completed-quest IDs used by the offline test |
| `tools/gen_blacklist.lua` | Regenerates `Blacklist.lua` from a Questie checkout |
| `tools/test.sh` | Runs the offline tests against `tools/expected.txt` |
| `Makefile` | `make check` (lint, format check, tests), `make format` |
| `CHANGELOG.md` | One section per version; each becomes that release's notes |
| `.github/workflows/release.yml` | Builds the release zip and publishes the GitHub release for a version tag |
| `.github/labels.json` | Conventional Commits labels; `.github/workflows/labels.yml` syncs them to GitHub |
| `.github/workflows/pr-labels.yml` | Labels each PR from its Conventional Commits title |

Only the `.toc`, the `.lua` files it lists (`libs/` included) and `LICENSE` matter in game; `tools/` is ignored
by the client because the TOC doesn't list it.

## Development

Conventions for contributors and coding agents (commits, Lua 5.1 limits, chat escape codes,
scope decisions) are in `AGENTS.md`.

The addon has no build step. Edit the Lua, copy (or symlink) the folder into
`Interface/AddOns/ExaltedExpat`, and `/reload` in game.

When you change behavior:

1. Run the offline test (below) and read the output for the commands you touched.
2. Check the same commands in game, especially anything that calls a client API the test stubs
   (`C_Map.GetAreaInfo`, `C_Reputation.GetFactionDataByID`, `C_QuestLog.GetLogIndexForQuestID`).
3. Bump `## Version` in the TOC for anything you'll actually install.

### Releasing

1. Bump `## Version` in `ExaltedExpat.toc` and add a matching `## X.Y.Z` section to
   `CHANGELOG.md`.
2. Commit, then tag and push: `git tag -a v0.3.0 -m "Exalted Expat 0.3.0"` and
   `git push origin v0.3.0`.
3. The Release workflow checks the tag matches the TOC version, builds
   `ExaltedExpat-v0.3.0.zip` (the addon files only, inside an `ExaltedExpat` folder) and
   publishes the release with the changelog section as notes.

You can also run **Release** by hand from the Actions tab: enter the tag and the commit (full
SHA) or branch to release. If the tag doesn't exist yet, the workflow creates it there.

If Blizzard bumps Forever's interface number, update `## Interface` in the TOC. You can read
the current one in game with `/run print((select(4,GetBuildInfo())))`.

### Checks

`make check` runs everything CI runs:

- `make lint`: [luacheck](https://github.com/lunarmodules/luacheck) with `.luacheckrc`, which
  lists every WoW and QuestieDB global the addon uses.
- `make format-check`: [StyLua](https://github.com/JohnnyMorganz/StyLua) with `.stylua.toml`.
  `make format` rewrites the files.
- `make test`: `tools/test.sh` runs the offline tests and compares their output with
  `tools/expected.txt`. After an intended output change, run `tools/test.sh --update` and
  commit the new `expected.txt` with the change.

The tests need Lua 5.1 (`brew install lua@5.1` on macOS, `apt install lua5.1` on Linux).
`tools/test.sh` fetches the pinned QuestieDB commit into `.cache/questiedb` on first run.

`tools/emulator_test.lua` loads QuestieDB (Forever, Source mode) in QuestieDB's own client
emulator, stubs the WoW APIs the addon uses, and runs the commands for a Skyborne Hunter at
levels 13, 18, 22 and 60. `tools/fixture_completed.txt` marks the Teldrassil and Darnassus
quests done. `tools/ui_smoke.lua` then runs the window against stand-in frames. It checks
that every row, tooltip and menu path runs, but not the layout.

## Data and licensing

- Quest data is read from QuestieDB at runtime. Nothing is copied here, so updating the data
  means updating QuestieDB. Its Forever layer is derived from Wowhead's Forever data by the
  QuestieDB maintainers.
- `Blacklist.lua` is the only vendored data: the entries of Questie's quest blacklist, evaluated
  with Questie's Forever rules, that reward capital-city reputation. Regenerate it with
  `tools/gen_blacklist.lua` (instructions in the file).
- Questie and QuestieDB ask for GPLv3 on contributions and allow GPLv3 forks, so this addon is
  GPL-3.0-or-later. See `LICENSE`.
