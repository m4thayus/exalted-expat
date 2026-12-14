# Working on Exalted Expat

Notes for coding agents (and humans) changing this addon. User-facing docs are in `README.md`.

## Writing

Applies to docs, commit messages, PR descriptions and code comments. The style is
Simplified Technical English (ASD-STE100), structural rules only. Precise technical terms
are fine, and so are contractions.

- Lead with the verdict: the answer or recommendation in the first two sentences.
- One idea per sentence. Active voice with a named actor. No semicolons.
- Use a list for three or more steps or conditions.
- Pick one name for a thing and reuse it. Don't rotate synonyms.
- Don't stack hedges, and don't compress a hedge into a fact. "This may fail" is not "this fails".
- No marketing adjectives (seamless, robust, powerful). Give the measurement or delete it.

## Recording decisions

- Capture the why. A decision, a deferral or a trade-off is recorded with its reasoning.
- The commit message is the default home for a why. The PR description carries the argument.
- Write a snapshot, not a changelog. State what holds today. Never narrate the change
  ("now does X", "used to", "was"). The diff carries the history. `CHANGELOG.md` is the one
  place for release history.
- This repo is public. Keep commit messages to what changed and the durable why.

## Comments in code

- Comments are code smells. A comment marks a place where the code failed to say something.
  Fix the code: rename, split, extract a function, or add a test whose failure states the rule.
  Aim for zero.
- When you prune a comment, prune the code. A shorter comment marks the same failure.
- A comment you still want after trying to fix the code needs a reason in the PR description:
  the fact it states and why code can't state it. The PR review decides whether it stays.
- Configuration meets a lower bar, not no bar. Decode what a vendor's setting name hides
  (an abbreviation, jargon, a third-party convention) and say why this value when the choice
  isn't obvious. Never restate the setting. Never keep a rejected setting commented out.
- A sync comment states one fact twice, and only across a boundary code can't cross (another
  repo, another language). Share a constant or a test first. Otherwise write it at both ends,
  each naming the other, and only for an invariant.

## Naming

- Files and modules: prefer one word. Add a qualifier only when the short name would collide
  or mislead. Spell words out (`handler`, never `hdlr`). No date prefixes.
- When a file mirrors an exported name, that ecosystem's convention wins (`ExaltedExpat.toc`
  must match the addon folder).

## Cleanup

Leave the files you touch better than you found them. When a change makes something
redundant (a dead parameter, an unused export, a forwarding alias), remove it in the same
change. Re-scan the edited files before calling the work done. This isn't a license to
refactor untouched code: a cleanup that would balloon the change becomes a follow-up note.

## Review

The pull request is the review. Changes land on `main` through a PR, never by a direct push,
except repo settings and CI that the owner asks for. Keep commits small and self-describing,
so each one reads on its own in the PR.

An agent working for the owner shows the wording of anything that goes to other people (PR
comments, issue replies) before it's posted.

## Commits

- One logical change per commit, with a body that says what changed and why.
- Use [Conventional Commits](https://www.conventionalcommits.org/) for commit subjects and PR
  titles: `type(scope): summary`, lowercase, imperative, no trailing period. Types: `feat`,
  `fix`, `refactor`, `docs`, `test`, `ci`, `chore`. Scopes are optional. Use the area touched
  (`ui`, `chat`, `core`, `data`, `release`). Mark breaking changes with `!` (`feat!:`) and a
  `BREAKING CHANGE:` footer, e.g. for saved-variable changes that drop old settings.
- Credit the agent with a `Co-Authored-By:` trailer. Do **not** add session links or other
  tool-run URLs (`Claude-Session:` and similar) to commit messages.
- Bump `## Version` in `ExaltedExpat.toc` for any change meant to be installed, and add a
  matching `## X.Y.Z` section to `CHANGELOG.md` (it becomes the release notes).
- Releases: push an annotated tag `vX.Y.Z` that matches the TOC version. The Release
  workflow builds the zip and publishes it. Don't tag without the owner's go-ahead.
- Don't rewrite pushed history unless the owner asks.
- PRs merge by squash. The PR title becomes the commit subject on `main` and the description
  becomes its body, so the title follows Conventional Commits and the description holds the why.
  Commits inside a PR still stay small, because the review reads them one by one.
- Update a PR branch from `main` by merging `main` into it. The squash discards those merge
  commits, so rebasing a pushed branch gains nothing.

## Runtime constraints

- WoW runs **Lua 5.1**: no `goto`, no `//` or bitwise operators, no `utf8` library. Use
  `loadstring`, not `load`, for strings.
- Race masks exceed 32 bits (Skyborne uses bits 32/33), so never use `bit.band`. Use the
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
- `UI.lua` is the window, `Report.lua` the copyable audit report, `Minimap.lua` the minimap
  button, and `Options.lua` the settings page
  (Blizzard's Settings API, with proxy settings that call the core's setters).
- New views (the window) read the same model functions. Don't duplicate quest logic in them.
- Call `E.changed(reason)` after changing saved state so open views refresh.
- Files load in TOC order. The offline test reads the TOC, so a new file only needs a TOC line.

## Data

- Quest data comes from **QuestieDB at runtime** (Forever build). Don't vendor its data.
  `Blacklist.lua` is the only vendored data. Regenerate it with `tools/gen_blacklist.lua`.
- `libs/` holds unmodified copies of LibStub, CallbackHandler-1.0, LibDataBroker-1.1 and
  LibDBIcon-1.0. Lint, format and the offline test skip them. Take each one from its upstream
  repo, never from another addon's bundled copy, which can be out of date:
  - LibStub and CallbackHandler-1.0: the Ace3 repo (`repos.curseforge.com/wow/ace3`, mirrored
    at `github.com/WoWUIDev/Ace3`).
  - LibDataBroker-1.1: `github.com/tekkub/libdatabroker-1-1`.
  - LibDBIcon-1.0: the latest tag in `repos.curseforge.com/wow/libdbicon-1-0`.
  Update a library by copying a newer release, never by editing it.
- `STARTING_REP_BY_RACE` in `ExaltedExpat.lua` holds starting rep for the four Alliance
  capitals, from Wowcalc's Forever reputation pages. The owner's Skyborne started Darnassus
  at Neutral, which matches Wowcalc's 500.
- Saved variables: `ExaltedExpatCharDB` (per character: tracked faction, skip list, starting
  rep overrides in `startRep`, turn-in check log in `repChecks`, last audit in `auditReport`) and `ExaltedExpatDB`
  (account: display preferences like `coords`, `minimap`, `window` and `repCheck`).
  A setting that's the same for every character belongs in the account table.

## Scope decisions

- The addon counts the rep QuestieDB lists for each quest. For Alliance factions it adds one
  inferred amount: 25% of the largest Alliance capital rep a quest lists, when QuestieDB lists
  no rep for the tracked faction. QuestieDB records only some of Forever's city shares. In game,
  Redridge quests paying Stormwind 25, 50, 75 and 100 paid Darnassus 6, 13, 19 and 25, and
  Nibbled-On Book paid Stormwind 50 and the other cities 12 or 13, matching QuestieDB's 12.5.
- Quests below level 11 (`MIN_SHARE_LEVEL`) pay no inferred share. Two Skyborne alts showed
  it: Umbraphage's standing was 500 plus the 12.5 that QuestieDB lists for Nibbled-On Book,
  with nothing from six Elwynn quests at levels 2 to 5. Aetherphage's was 500 plus Exploring
  the Alliance, with nothing from Report to Gryan Stoutmantle (level 10). Kobold Camp Cleanup
  (Stormwind 100, Darnassus 0) fits the same rule. RepForever's notes say the same.
- One city per quest shares. The source is the largest capital amount, and on a tie the one
  QuestieDB lists first. Every other capital gets a quarter of the source, including a second
  named city. Underground Assault (QuestieDB: Stormwind 100, Gnomeregan 100) paid Stormwind
  100, Gnomeregan 125, and Ironforge, Darnassus and Alliance 25 each.
- A quest that lists every capital already carries its shares, and the addon infers none.
  A listed amount equal to a quarter of the source is a share, not a second source.
- The audit skips quests in `Blacklist.lua`. The game flags Crown of the Earth (934) done
  alongside 7383, but 934 isn't in the game and never pays. Marrowphage's audit counted it
  until this rule.
- Horde factions get no inferred share. No in-game test covers them.
- Rep figures are a planning aid, not an exact count.
- The game keeps fractional rep and shows the change in whole points. In game, a 12.5 share
  showed as 13 on Messenger to Westfall and as 12 on Dusky Crab Cakes. So the audit adds exact
  amounts, and the turn-in check accepts the whole number below or above a fractional share.
- No race gets a rep bonus. Forever removed the Human Diplomacy bonus (10% more rep in
  Classic) in its racial overhaul, so the audit and the turn-in check apply none.
- Forever gives full rep for out-leveled quests. The owner turned in A Threat Within (level 1,
  +50 Stormwind) at level 25 and got the full 50, where Classic's rule would pay 5. So the
  addon has no out-level rule, and every figure is the listed rep.

## Testing

There's no build step. `make check` runs lint, the format check and the tests, and CI runs
the same target on every PR.

1. Run `make format` and `make check` before committing.
2. Add `run(...)` lines to `tools/emulator_test.lua` for new commands, including edge cases
   (bad arguments, level 60, settings off).
3. An intended output change means `tools/test.sh --update`. Read the diff of
   `tools/expected.txt` first: unrelated lines must not change.
4. A new client global goes in `.luacheckrc`, so luacheck still catches typos in the rest.
5. The test stubs `C_Map.GetAreaInfo`, `C_Reputation.GetFactionDataByID` and
   `C_QuestLog.GetLogIndexForQuestID`, so anything relying on them still needs an in-game check.

## Installing a change

The live copy in the game's `Interface/AddOns/ExaltedExpat` is not a git checkout. After
committing, copy the changed addon files there (or have the owner pull), and tell the owner
whether `/reload` is enough or the client needs a restart.
