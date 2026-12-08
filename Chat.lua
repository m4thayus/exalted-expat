-- SPDX-License-Identifier: GPL-3.0-or-later

local _, ns = ...
local E = ns.E
local fmtRep, normalize = E.fmtRep, E.normalize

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
  return string.format(
    "%sShortfall:%s every quest left adds about +%s (+%s from %s quests, about +%s shared from other cities' quests), %s short of Exalted. %s",
    C.warn,
    C.r,
    fmtRep(p.available),
    fmtRep(p.direct),
    E.factionDisplayName(factionId),
    fmtRep(p.shared),
    fmtRep(p.short),
    clothText(p)
  )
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
  local nowText = "+" .. fmtRep(t.leftRep) .. " listed"
  if t.leftEff < t.leftRep - 0.001 then
    nowText = nowText .. ", +" .. fmtRep(t.leftEff) .. " at your level"
  end
  local line = string.format("  Now: %d quests, %s. Later: %d, +%s.", t.left, nowText, t.later, fmtRep(t.laterRep))
  if toExalted then
    line = line .. string.format(" Listed total %s of %s needed.", fmtRep(t.leftRep + t.laterRep), fmtRep(toExalted))
  end
  out(line)
  local outlook = prospectusText(factionId)
  if outlook then
    out("  " .. outlook)
  end
  out(C.dim .. "  Zone figures are listed values. /expat next ranks zones, /expat <zone> for details." .. C.r)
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
  if row.mult and row.level > 0 then
    if row.mult < 1 then
      out(string.format("      %sout-leveled: +%s now (%d%%)%s", C.warn, fmtRep(row.rep * row.mult), math.floor(row.mult * 100 + 0.5), C.r))
    elseif E.lastFullLevel(row.level) - E.player.level <= 3 and E.player.level < E.MAX_LEVEL then
      out(string.format("      %sfull rep until level %d%s", C.dim, E.lastFullLevel(row.level), C.r))
    end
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
    if e.reduced > 0 then
      parts[#parts + 1] = string.format("%s%d already reduced%s", C.warn, e.reduced, C.r)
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
  local rule = E.penaltyOn() and string.format("Rep at your level by Classic's rule: full up to %d levels over a quest.", E.repGap()) or "Rep shown as listed."
  out(C.dim .. "  " .. rule .. " /expat penalty for the out-level rule, /expat <zone> for the quests." .. C.r)
end

local function printExpiring(factionId, window)
  local x = E.expiring(factionId, window)
  if not E.penaltyOn() then
    say "Forever gives full rep for out-leveled quests, so nothing expires. /expat penalty on applies Classic's rule."
    return
  end
  if x.future <= E.player.level then
    say "you're at the level cap; rep from quests won't drop any further."
    return
  end

  local hereName = GetZoneText and GetZoneText() or ""
  if #x.list == 0 then
    say(string.format("nothing outside %s loses %s rep by level %d.", hereName ~= "" and hereName or "this zone", factionDisplayName(factionId), x.future))
  else
    say(string.format("%s rep that drops by level %d, outside %s", factionDisplayName(factionId), x.future, hereName ~= "" and hereName or "this zone"))
    for i, e in ipairs(x.list) do
      if i > 8 then
        out(string.format("  %s%d more zones.%s", C.dim, #x.list - 8, C.r))
        break
      end
      local extra = e.already > 0 and string.format("; %s%d already reduced%s", C.warn, e.already, C.r) or ""
      out(
        string.format(
          "  %s: %d quest%s, %s+%s%s now, %s+%s%s at %d %s(-%s)%s; first drop at level %d%s",
          e.z.name,
          e.n,
          e.n == 1 and "" or "s",
          C.rep,
          fmtRep(e.now),
          C.r,
          C.rep,
          fmtRep(e.after),
          C.r,
          x.future,
          C.bad,
          fmtRep(e.lost),
          C.r,
          e.firstDrop,
          extra
        )
      )
    end
  end
  if x.here then
    out(
      string.format(
        "  %sAlso here in %s: %d quest%s, -%s by level %d.%s",
        C.dim,
        x.here.z.name,
        x.here.n,
        x.here.n == 1 and "" or "s",
        fmtRep(x.here.lost),
        x.future,
        C.r
      )
    )
  end
  out(
    string.format("  %sFull rep up to %d levels over a quest (/expat penalty). /expat <zone> shows each quest's last full-rep level.%s", C.dim, E.repGap(), C.r)
  )
end

local function printPenalty()
  if not E.penaltyOn() then
    say "rep is shown as listed. Forever gives full rep for out-leveled quests."
    out(C.dim .. "  /expat penalty on applies Classic's rule: full rep up to 5 levels over a quest, then -20% per level down to 10%." .. C.r)
  else
    say(string.format("Classic's rule is on: full rep while you're up to %d levels above a quest, then -20%% per level down to 10%%.", E.repGap()))
    out(C.dim .. "  /expat penalty <levels> to change the gap, /expat penalty off or reset to show listed rep." .. C.r)
  end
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
    reps[#reps + 1] = factionDisplayName(r.faction) .. " " .. (r.amount > 0 and "+" or "") .. fmtRep(r.amount)
  end
  say(string.format("%s (%d): %s%s", info.name, id, info.status, detail and (" — " .. detail) or ""))
  out(string.format("  level %d (requires %d), %s, from %s", info.level, info.req, info.zoneName, starterText(id, info.zone)))
  if #reps > 0 then
    out("  rewards: " .. table.concat(reps, ", "))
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
  out "  /expat expiring [levels] — quests elsewhere that lose rep within the next few levels (default 3)"
  out "  /expat coords [on, off] — show where each quest starts (on by default)"
  out "  /expat penalty [levels, off, on, reset] — how out-leveled quests are reduced"
  out "  /expat faction <name> — track a faction (e.g. darnassus, stormwind)"
  out "  /expat quest <id> — why a quest is or isn't listed"
  out "  /expat skip <id> | unskip <id> | skips — your manual skip list"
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
  elseif cmd == "penalty" then
    local arg = rest:lower()
    if arg == "off" then
      E.setPenaltyOn(false)
    elseif arg == "on" then
      E.setPenaltyOn(true)
    elseif arg == "reset" then
      E.resetPenalty()
    elseif tonumber(arg) and tonumber(arg) >= 0 and tonumber(arg) <= 60 then
      E.setRepGap(math.floor(tonumber(arg)))
    elseif arg ~= "" then
      say "usage: /expat penalty <levels>, off, on or reset"
      return
    end
    printPenalty()
  elseif cmd == "next" and (rest == "" or tonumber(rest)) then
    local factionId = needFaction()
    if not factionId then
      return
    end
    printNext(factionId, math.max(1, math.floor(tonumber(rest) or 5)))
  elseif cmd == "expiring" and (rest == "" or tonumber(rest)) then
    local factionId = needFaction()
    if not factionId then
      return
    end
    printExpiring(factionId, math.max(1, math.floor(tonumber(rest) or 3)))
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
