-- SPDX-License-Identifier: GPL-3.0-or-later

local _, ns = ...
local E = ns.E
local fmtRep, normalize = E.fmtRep, E.normalize

local Chat = {}
ns.Chat = Chat

local C = {
  head = "|cff66ccff",
  dim = "|cff888888",
  ok = "|cff55dd55",
  warn = "|cffffaa33",
  bad = "|cffff5555",
  rep = "|cffffd100",
  r = "|r",
}

local function out(msg)
  DEFAULT_CHAT_FRAME:AddMessage(msg)
end
local function say(msg)
  out(C.head .. "Exalted Expat:" .. C.r .. " " .. msg)
end

local function questName(id)
  return E.questName(id)
end
local function factionDisplayName(id)
  return E.factionDisplayName(id)
end

local function standingLine(factionId)
  local s = E.standing(factionId)
  if not s then
    return nil
  end
  if s.toExalted <= 0 then
    return C.ok .. s.label .. C.r .. " (done!)"
  end
  return string.format("%s, %s to Exalted", s.label, fmtRep(s.toExalted)), s.toExalted
end

local function starterText(id, homeZone)
  local s = E.starter(id, homeZone)
  local name = s.name
  if s.kind == "object" then
    name = name .. " (object)"
  elseif s.kind == "item" then
    return name .. " (item drop)"
  elseif not s.kind then
    return name
  end
  if E.showCoords() and s.coords then
    return name .. " " .. C.dim .. "(" .. E.coordsText(s.coords) .. ")" .. C.r
  end
  return name
end

local function clothText(p)
  if not p.turnIns then
    return "Cloth donations cover the rest."
  end
  return string.format("That's about %d %s turn-ins (%s Runecloth) from level %d.", p.turnIns, p.turnInName, fmtRep(p.runecloth), p.turnInLevel)
end

local function prospectusText(factionId)
  local p = E.prospectus(factionId)
  if not p then
    return nil
  elseif p.exalted then
    return C.ok .. "Exalted." .. C.r
  elseif p.now then
    return C.ok .. "Quests you can do now cover the rest of the way to Exalted." .. C.r
  elseif p.level then
    return string.format("%sOn track:%s Exalted around level %d if you do each quest as it unlocks.", C.ok, C.r, p.level)
  end
  return string.format("%sShortfall:%s every quest left adds +%s, %s short of Exalted. %s", C.warn, C.r, fmtRep(p.available), fmtRep(p.short), clothText(p))
end

local function printSummary(factionId)
  local zones, t = E.evaluate(factionId)
  local standing, toExalted = standingLine(factionId)
  say(C.rep .. factionDisplayName(factionId) .. C.r .. (standing and (" — " .. standing) or ""))
  local complete = {}
  for _, z in ipairs(E.sortedZones(zones)) do
    if #z.left > 0 or #z.later > 0 then
      local parts = {}
      if #z.left > 0 then
        parts[#parts + 1] = string.format("%s%d left%s (+%s)", C.warn, #z.left, C.r, fmtRep(z.leftRep))
      end
      if #z.later > 0 then
        parts[#parts + 1] = string.format("%s%d at higher level (+%s)%s", C.dim, #z.later, fmtRep(z.laterRep), C.r)
      end
      out(string.format("  %s: %s", z.name, table.concat(parts, ", ")))
    elseif z.done > 0 then
      complete[#complete + 1] = z.name
    end
  end
  if #complete > 0 then
    table.sort(complete)
    out("  " .. C.ok .. "Complete:" .. C.r .. " " .. table.concat(complete, ", "))
  end
  local line = string.format("  Now: %d quests, +%s. Later: %d, +%s.", t.left, fmtRep(t.leftRep), t.later, fmtRep(t.laterRep))
  if toExalted then
    line = line .. string.format(" Listed total %s of %s needed.", fmtRep(t.leftRep + t.laterRep), fmtRep(toExalted))
  end
  out(line)
  local outlook = prospectusText(factionId)
  if outlook then
    out("  " .. outlook)
  end
  out(C.dim .. "  /expat next ranks zones, /expat <zone> for details." .. C.r)
end

local function printRow(row)
  local quests = E.quests()
  local tag = ""
  if row.status == "inlog" then
    tag = " " .. C.ok .. "[in log]" .. C.r
  end
  out(
    string.format(
      "  [%d] %s %s(%d)%s %s+%s%s — %s%s",
      row.level,
      questName(row.id),
      C.dim,
      row.id,
      C.r,
      C.rep,
      fmtRep(row.rep),
      C.r,
      starterText(row.id, row.zone),
      tag
    )
  )
  if row.status == "blocked" then
    local names = {}
    for _, pre in ipairs(row.detail) do
      names[#names + 1] = questName(pre) .. " (" .. pre .. ")"
    end
    out("      " .. C.warn .. "needs: " .. C.r .. table.concat(names, ", "))
  end
  local skill = quests.requiredSkill(row.id)
  if skill then
    out(string.format("      %sneeds profession skill %d at %d%s", C.warn, skill[1], skill[2], C.r))
  end
  local minRep = quests.requiredMinRep(row.id)
  if minRep then
    out(string.format("      %sneeds %s rep %s%s", C.warn, factionDisplayName(minRep[1]), fmtRep(minRep[2]), C.r))
  end
end

local function printZone(factionId, query, showAll)
  local matches = E.zoneMatches(factionId, query)
  if #matches == 0 then
    say("no " .. factionDisplayName(factionId) .. ' quests found in a zone matching "' .. query .. '".')
    return
  end
  for _, z in ipairs(matches) do
    say(string.format("%s%s%s — %s: %d done, %d left, %d later", C.rep, z.name, C.r, factionDisplayName(factionId), z.done, #z.left, #z.later))
    table.sort(z.left, E.byLevel)
    for _, row in ipairs(z.left) do
      printRow(row)
    end
    if #z.later > 0 then
      table.sort(z.later, E.byLevel)
      local names = {}
      for _, row in ipairs(z.later) do
        names[#names + 1] = string.format("%s (%d, +%s)", questName(row.id), row.req, fmtRep(row.rep))
      end
      out("  " .. C.dim .. "Later: " .. table.concat(names, "; ") .. C.r)
    end
    if #z.ineligible > 0 then
      if showAll then
        for _, row in ipairs(z.ineligible) do
          out(string.format("  %s%s (%d): %s%s", C.dim, questName(row.id), row.id, row.status == "skipped" and "skipped by you" or row.detail, C.r))
        end
      else
        out(string.format("  %s%d hidden (race/class, blacklist, repeatable, skipped). /expat %s all to list.%s", C.dim, #z.ineligible, query, C.r))
      end
    end
  end
end

local function levelRange(lo, hi)
  if lo == hi then
    return "level " .. lo
  end
  return string.format("levels %d-%d", lo, hi)
end

local function printNext(factionId, count)
  local ranked, other = E.nextZones(factionId)
  if #ranked == 0 then
    say("no " .. factionDisplayName(factionId) .. " quests in reach at level " .. E.player.level .. ". /expat shows what unlocks later.")
    return
  end
  say(string.format("where to go next for %s%s%s at level %d", C.rep, factionDisplayName(factionId), C.r, E.player.level))
  for i = 1, math.min(count, #ranked) do
    local e = ranked[i]
    local parts = {}
    if e.n > 0 then
      local range = e.hi > 0 and (", " .. levelRange(e.lo, e.hi)) or ""
      parts[#parts + 1] = string.format("%s+%s%s from %d quest%s%s", C.rep, fmtRep(e.now), C.r, e.n, e.n == 1 and "" or "s", range)
    end
    if e.soonN > 0 then
      parts[#parts + 1] = string.format("%s+%s more within %d levels%s", C.dim, fmtRep(e.soon), E.SOON_WITHIN_LEVELS, C.r)
    end
    local here = E.isHere(e.z) and (" " .. C.ok .. "[you're here]" .. C.r) or ""
    out(string.format("  %d. %s%s: %s", i, e.z.name, here, table.concat(parts, "; ")))
  end
  if #ranked > count then
    out(string.format("  %s%d more zone%s. /expat next %d to see them.%s", C.dim, #ranked - count, #ranked - count == 1 and "" or "s", #ranked, C.r))
  end
  if other and other.n > 0 then
    out(string.format("  %sPlus +%s from class, profession and other quests (/expat class).%s", C.dim, fmtRep(other.now), C.r))
  end
  out(C.dim .. "  /expat <zone> for the quests." .. C.r)
end

local function printQuest(id)
  local info = E.questInfo(id)
  if not info then
    say("QuestieDB has no quest " .. id .. ".")
    return
  end
  local detail = info.detail
  if type(detail) == "table" then
    local names = {}
    for _, pre in ipairs(detail) do
      names[#names + 1] = questName(pre) .. " (" .. pre .. ")"
    end
    detail = "needs " .. table.concat(names, ", ")
  end
  local reps = {}
  for _, r in ipairs(info.reps) do
    local text = factionDisplayName(r.faction) .. " " .. (r.amount > 0 and "+" or "") .. fmtRep(r.amount)
    reps[#reps + 1] = r.shared and (text .. " (shared)") or text
  end
  say(string.format("%s (%d): %s%s", info.name, id, info.status, detail and (" — " .. detail) or ""))
  out(string.format("  level %d (requires %d), %s, from %s", info.level, info.req, info.zoneName, starterText(id, info.zone)))
  if #reps > 0 then
    out("  rewards: " .. table.concat(reps, ", "))
  end
end

local MAX_AUDIT_ZONES = 8
local MAX_AUDIT_MISMATCHES = 3

local function signed(n)
  return (n >= 0 and "+" or "") .. fmtRep(n)
end

local function startText(a)
  if a.startSource == "set" then
    return fmtRep(a.start) .. " (set with /expat audit start)"
  end
  return string.format("%s (%s, from Wowcalc)", fmtRep(a.start), a.raceName or "your race")
end

local function differenceText(difference)
  if difference == 0 then
    return C.ok .. "matches" .. C.r
  elseif difference > 0 then
    return C.warn .. signed(difference) .. " more than expected" .. C.r
  end
  return C.bad .. fmtRep(-difference) .. " less than expected" .. C.r
end

local function mismatchText(m)
  local parts = {}
  for _, f in ipairs(m.factions) do
    parts[#parts + 1] = string.format("%s %s, expected %s", factionDisplayName(f.faction), signed(f.got), signed(f.expected))
  end
  return string.format("%s (%d): %s", questName(m.id), m.id, table.concat(parts, " · "))
end

local function printChecks(checks)
  if not checks then
    out(C.dim .. "  Turn-in checks: none yet. They run after each turn-in while /expat check is on." .. C.r)
    return
  end
  out(string.format("  Turn-in checks: %d matched, %d off.", checks.matched, checks.off))
  for i, m in ipairs(checks.mismatches) do
    if i > MAX_AUDIT_MISMATCHES then
      break
    end
    out(C.warn .. "    " .. mismatchText(m) .. C.r)
  end
end

local function printAudit(factionId)
  local a = E.audit(factionId)
  E.saveAuditReport(a)
  say(factionDisplayName(factionId) .. " audit")
  if a.start then
    out("  Starting rep: " .. startText(a))
  end
  out(string.format("  Completed quests: %d, %s after rounding", a.quests, signed(a.earned)))
  if not a.actual then
    out(C.dim .. "  The client didn't return your standing, so there's nothing to compare." .. C.r)
  elseif a.expected then
    out("  Expected standing: " .. fmtRep(a.expected))
    out(string.format("  Actual standing: %s, %s", fmtRep(a.actual), differenceText(a.difference)))
    if a.difference > 0 then
      out(C.dim .. "  Extra rep usually comes from sources the addon can't see: repeatable turn-ins and mob kills." .. C.r)
    elseif a.difference < 0 then
      out(C.dim .. "  The addon counts more than you got. Turn-in checks show which quests pay less." .. C.r)
    end
  else
    out(string.format("  Actual standing: %s. Starting rep for %s isn't known.", fmtRep(a.actual), a.raceName or "your race"))
    out(string.format("  Implied starting rep: %s. Set the real value with /expat audit start <n>.", fmtRep(a.impliedStart)))
  end
  local parts = {}
  for i, z in ipairs(a.zones) do
    if i > MAX_AUDIT_ZONES then
      parts[#parts + 1] = (#a.zones - MAX_AUDIT_ZONES) .. " more"
      break
    end
    parts[#parts + 1] = string.format("%s %d, %s", z.name, z.quests, signed(z.rep))
  end
  if #parts > 0 then
    out(C.dim .. "  By zone: " .. table.concat(parts, "; ") .. C.r)
  end
  printChecks(a.checks)
  out(C.dim .. "  Full report: /expat report. It reaches the saved variables file on /reload or logout." .. C.r)
end

local function showReport(factionId)
  local report = E.saveAuditReport(E.audit(factionId))
  if ns.Report then
    ns.Report.Show(report)
  else
    say "the report window isn't available."
  end
end

local function repCheckText(line)
  if line.ok then
    return string.format("%s %s ok", line.name, signed(line.got))
  end
  return string.format("%s%s %s, expected %s%s", C.warn, line.name, signed(line.got), signed(line.expected), C.r)
end

E.onRepCheck(function(result)
  local head = string.format("rep check, %s (%d): ", result.name, result.id)
  if result.unchecked then
    say(head .. C.dim .. "no reward window seen, so nothing to compare." .. C.r)
    return
  end
  local parts = {}
  for _, line in ipairs(result.factions) do
    parts[#parts + 1] = repCheckText(line)
  end
  say(head .. table.concat(parts, " · "))
end)

function Chat.Audit()
  if not E.ready() then
    say "QuestieDB isn't available, so there's nothing to check."
    return
  end
  local factionId = E.charDB().faction
  if factionId then
    printAudit(factionId)
    showReport(factionId)
  else
    say "no faction set. Use /expat faction <name>, e.g. /expat faction darnassus"
  end
end

local function help()
  say "commands"
  out "  /expat — summary by zone for your tracked faction"
  out "  /expat ui — open or close the window"
  out "  /expat options — open the settings page (Options > AddOns)"
  out "  /expat <zone> [all] — quests left in a zone (all: also hidden ones and why)"
  out "  /expat here — same, for the zone you're in"
  out "  /expat next [n] — zones ranked by the rep you can get there at your level"
  out "  /expat coords [on, off] — show where each quest starts (on by default)"
  out "  /expat faction <name> — track a faction (e.g. darnassus, stormwind)"
  out "  /expat quest <id> — why a quest is or isn't listed"
  out "  /expat skip <id> | unskip <id> | skips — your manual skip list"
  out "  /expat audit — compare completed quests and starting rep with your standing"
  out "  /expat audit start <n>, reset — set or clear your starting rep for the tracked faction"
  out "  /expat report — the full audit in a window you can copy from"
  out "  /expat check [on, off] — check the rep from each turn-in (on by default)"
end

local function needFaction()
  local charDB = E.charDB()
  if charDB.faction then
    return charDB.faction
  end
  say "no faction set. Use /expat faction <name>, e.g. /expat faction darnassus"
  return nil
end

local function handle(msg)
  if not E.ready() then
    say "QuestieDB isn't available, so there's nothing to check."
    return
  end
  E.refreshLevel()
  local charDB = E.charDB()
  local cmd, rest = (msg or ""):match "^%s*(%S*)%s*(.-)%s*$"
  cmd = cmd:lower()

  if cmd == "help" or cmd == "?" then
    help()
  elseif cmd == "ui" or cmd == "window" then
    if ns.UI and ns.UI.Toggle then
      ns.UI.Toggle()
    else
      say "the window isn't available."
    end
  elseif cmd == "options" or cmd == "settings" then
    if ns.Options and ns.Options.Open() then
      return
    end
    say "the settings page isn't available in this client."
  elseif cmd == "faction" then
    if rest == "" then
      if charDB.faction then
        say("tracking " .. factionDisplayName(charDB.faction) .. ".")
      else
        needFaction()
      end
      return
    end
    local id, err = E.resolveFaction(rest)
    if not id then
      say(err == "ambiguous" and ('"' .. rest .. '" matches more than one faction; be more specific.') or ('unknown faction "' .. rest .. '".'))
      return
    end
    E.setFaction(id)
    say("now tracking " .. factionDisplayName(id) .. ".")
  elseif cmd == "quest" then
    local id = tonumber(rest)
    if id then
      printQuest(id)
    else
      say "usage: /expat quest <id>"
    end
  elseif cmd == "skip" or cmd == "unskip" then
    local id = tonumber(rest)
    if not id then
      say("usage: /expat " .. cmd .. " <id>")
      return
    end
    E.setSkip(id, cmd == "skip")
    say(string.format("%s %s (%d).", cmd == "skip" and "skipping" or "no longer skipping", questName(id), id))
  elseif cmd == "audit" then
    local factionId = needFaction()
    if not factionId then
      return
    end
    local sub, value = rest:lower():match "^(%S*)%s*(.-)$"
    if sub == "" then
      printAudit(factionId)
    elseif sub == "start" and value == "reset" then
      E.setStartingRep(factionId, nil)
      say("starting rep for " .. factionDisplayName(factionId) .. " follows your race again.")
    elseif sub == "start" and tonumber(value) then
      E.setStartingRep(factionId, tonumber(value))
      say(string.format("starting rep for %s set to %s.", factionDisplayName(factionId), fmtRep(tonumber(value))))
    else
      say "usage: /expat audit, /expat audit start <n>, /expat audit start reset"
    end
  elseif cmd == "report" then
    local factionId = needFaction()
    if factionId then
      showReport(factionId)
    end
  elseif cmd == "check" then
    local arg = rest:lower()
    if arg == "on" or arg == "off" then
      E.setRepCheck(arg == "on")
    elseif arg == "" then
      E.setRepCheck(not E.repCheckOn())
    else
      say "usage: /expat check [on, off]"
      return
    end
    say(E.repCheckOn() and "checking rep after each turn-in." or "not checking rep after turn-ins.")
  elseif cmd == "coords" then
    local arg = rest:lower()
    if arg == "on" then
      E.setCoords(true)
    elseif arg == "off" then
      E.setCoords(false)
    elseif arg == "" then
      E.setCoords(not E.showCoords())
    else
      say "usage: /expat coords [on, off]"
      return
    end
    say(E.showCoords() and "showing quest-giver coordinates." or "hiding quest-giver coordinates.")
  elseif cmd == "next" and (rest == "" or tonumber(rest)) then
    local factionId = needFaction()
    if not factionId then
      return
    end
    printNext(factionId, math.max(1, math.floor(tonumber(rest) or 5)))
  elseif cmd == "skips" then
    local ids = {}
    for id in pairs(charDB.skip) do
      ids[#ids + 1] = id
    end
    table.sort(ids)
    if #ids == 0 then
      say "skip list is empty."
      return
    end
    say "skipped:"
    for _, id in ipairs(ids) do
      out(string.format("  %s (%d)", questName(id), id))
    end
  else
    local factionId = needFaction()
    if not factionId then
      return
    end
    if cmd == "" then
      printSummary(factionId)
    else
      local query, showAll = msg, false
      local trimmed = query:match "^(.-)%s+[Aa][Ll][Ll]%s*$"
      if trimmed then
        query, showAll = trimmed, true
      end
      if normalize(query) == "here" then
        query = GetZoneText()
      end
      printZone(factionId, query, showAll)
    end
  end
end

SLASH_EXALTEDEXPAT1 = "/expat"
SLASH_EXALTEDEXPAT2 = "/exaltedexpat"
SlashCmdList.EXALTEDEXPAT = handle

ns.handle = handle
