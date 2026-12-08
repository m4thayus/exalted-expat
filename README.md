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
  Revered, each as wide as its share of the rep to Exalted. The solid fill is your standing.
  The light fill is where every quest left would take you. Hover the bar for the numbers.
- The outlook line says at which level you'd reach Exalted if you did each quest as it
  unlocks. When every quest left isn't enough, it says how far short you'd be and how many
  repeatable Runecloth turn-ins (20 Runecloth each, from level 50) would cover the gap.
- The outlook counts the quests that reward your faction directly, plus an estimate of the
  25% share Forever gives you from the other cities' quests on your side. The quest lists
  show only direct rep.
- **Next** ranks zones by the rep you can collect there at your level. Click a zone to open it.
- **Zone** lists the quests left in one zone: your current zone, or any zone from the
  dropdown. Hover a quest for its details. Right-click to skip it or print it to chat.

The window refreshes when you turn in a quest, level up or change zones. Esc closes it.
The minimap button fades in and out with the other minimap controls. Drag it around the
minimap's edge to move it.

## Settings

Options → AddOns → Exalted Expat (or `/expat options`) has the tracked faction, quest-giver
coordinates, the minimap button, and the out-level rep rule. The faction is per character.
The rest apply to the whole account.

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
| `/expat expiring [levels]` | Zones other than yours whose quests will lose rep within the next few levels (default 3), ranked by rep lost |
| `/expat coords [on, off]` | Show or hide quest-giver coordinates in the lists (on by default; no arg toggles) |
| `/expat penalty [levels, off, on, reset]` | Show or change the out-leveled rep rule (see below) |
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

## Out-leveled quests

In Classic, a quest gives full reputation while you're at most 5 levels above it. Each level
past that costs 20% of the listed value, down to a floor of 10% (so 6 over gives 80%, 9 over
20%, 10 or more 10%). `next`, `expiring`, the per-quest lines in `/expat <zone>` and the
"at your level" total in the summary all use this rule. The zone lines in the plain `/expat`
summary are still listed values.

Nobody has documented Forever's exact behavior yet, and some Classic Era players reported the
penalty starting earlier after patch 1.14. Treat the rule as an estimate. If a turn-in gives
less than expected, `/expat penalty 3` (or whatever gap matches) adjusts it;
`/expat penalty off` ignores the reduction entirely. The setting is account-wide, since the
game's rule is the same for every character. The tracked faction and skip list stay per
character.

## Project layout

| Path | Purpose |
| --- | --- |
| `ExaltedExpat.toc` | Addon manifest: interface version, dependency on QuestieDB, saved variables, load order |
| `ExaltedExpat.lua` | Core: saved variables, QuestieDB access, quest classification and the model functions (`ns.E`) that return plain tables |
| `Chat.lua` | Slash commands and chat output, built on the core |
| `UI.lua` | The window and the addon-menu entry, built on the core |
| `Minimap.lua` | The minimap button |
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

Only the `.toc`, the addon `.lua` files it lists and `LICENSE` matter in game; `tools/` is ignored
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
