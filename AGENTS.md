# Working on Exalted Expat

Notes for coding agents (and humans) changing this addon. User-facing docs are in `README.md`.

## Commits

- One logical change per commit, with a body that says what changed and why.
- Use [Conventional Commits](https://www.conventionalcommits.org/) for commit subjects and PR
  titles: `type(scope): summary`, lowercase, imperative, no trailing period. Types: `feat`,
  `fix`, `refactor`, `docs`, `test`, `ci`, `chore`. Scopes are optional; use the area touched
  (`ui`, `chat`, `core`, `data`, `release`). Mark breaking changes with `!` (`feat!:`) and a
  `BREAKING CHANGE:` footer, e.g. for saved-variable changes that drop old settings.
- Credit the agent with a `Co-Authored-By:` trailer. Do **not** add session links or other
  tool-run URLs (`Claude-Session:` and similar) to commit messages.
- Bump `## Version` in `ExaltedExpat.toc` for any change meant to be installed, and add a
  matching `## X.Y.Z` section to `CHANGELOG.md` (it becomes the release notes).
- Releases: push an annotated tag `vX.Y.Z` that matches the TOC version; the Release
  workflow builds the zip and publishes it. Don't tag without the owner's go-ahead.
- Don't rewrite pushed history unless the owner asks.

## Runtime constraints

- WoW runs **Lua 5.1**: no `goto`, no `//` or bitwise operators, no `utf8` library. Use
  `loadstring`, not `load`, for strings.
- Race masks exceed 32 bits (Skyborne uses bits 32/33), so never use `bit.band`; use the
  `hasBit` helper in `ExaltedExpat.lua`.
- In chat text, `|` starts an escape code (`|r` resets color, `|c` sets it, `|n`, `|H`, `|T`...).
  Don't write a literal `|` before a letter in user-facing strings: `[on|reset]` prints as
  `[oneset]`. Use commas or words instead.
- Client APIs that may be missing get guarded (`if C_Map.GetAreaInfo then ...`), as the
  existing code does.
- The addon folder must be named `ExaltedExpat` to match the TOC.
- Changing `## SavedVariables*` or other TOC lines needs a full client restart, not `/reload`.
  Say so when handing over such a change.

## Code layout

- `ExaltedExpat.lua` is the core (`ns.E`): state, QuestieDB access, classification and model
  functions that return plain tables. It never formats output.
- `Chat.lua` turns model results into chat lines and owns the slash commands.
- New views (the window) read the same model functions; don't duplicate quest logic in them.
- Call `E.changed(reason)` after changing saved state so open views refresh.
- Files load in TOC order; the offline test reads the TOC, so new files only need a TOC line.

## Data

- Quest data comes from **QuestieDB at runtime** (Forever build). Don't vendor its data.
  `Blacklist.lua` is the only vendored piece; regenerate it with `tools/gen_blacklist.lua`.
- Saved variables: `ExaltedExpatCharDB` (per character: tracked faction, skip list) and
  `ExaltedExpatDB` (account: settings that reflect game rules, like the out-level penalty,
  and display preferences like `coords`). Game-wide rules belong in the account table.

## Scope decisions

- The addon tracks quests whose main reward is the chosen faction's rep. The ~25% share
  Forever gives the other cities of your side is **intentionally not modeled** beyond what
  QuestieDB already lists; it would flood the lists with minor entries.
- Rep figures are a planning aid, not an exact count.
- Open question: whether Forever reduces rep for out-leveled quests. Classic does (full up
  to 5 levels over, then -20%/level to 10%); player reports suggest Forever gives full rep.
  `/expat penalty` and `/expat expiring` depend on the answer, so check before building
  more on that rule.

## Testing

There's no build step. Before committing behavior changes:

1. Clone QuestieDB (`git clone --depth 1 https://github.com/Questie/QuestieDB`) and run from its
   root:

   ```sh
   ./tools/lua-binary/linux-x64/lua /path/to/ExaltedExpat/tools/emulator_test.lua \
     /path/to/ExaltedExpat /path/to/ExaltedExpat/tools/fixture_completed.txt 13
   ```

   The emulator persona is `forever` (it was `camelot` in older QuestieDB).
2. Add `run(...)` lines to `tools/emulator_test.lua` for new commands, including edge cases
   (bad arguments, level 60, settings off).
3. Diff the output of existing commands against the previous run; unrelated output should
   not change.
4. The test stubs `C_Map.GetAreaInfo`, `C_Reputation.GetFactionDataByID` and
   `C_QuestLog.GetLogIndexForQuestID`, so anything relying on them still needs an in-game check.

## Installing a change

The live copy in the game's `Interface/AddOns/ExaltedExpat` is not a git checkout. After
committing, copy the changed addon files there (or have the owner pull), and tell the owner
whether `/reload` is enough or the client needs a restart.
