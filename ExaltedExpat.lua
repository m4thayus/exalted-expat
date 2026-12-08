-- Exalted Expat: which reputation quests are left for one faction, for this character.
-- Quest data comes from QuestieDB at runtime; see README.md.
-- SPDX-License-Identifier: GPL-3.0-or-later

local ADDON, ns = ...
local REQUIRED_CONTRACT = 4 -- raceMaskById, factionIDs (3) and classKeys (4)
local EXALTED = 42000 -- cumulative standing at Exalted (Neutral 0 = start)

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

local function fmtRep(n)
  local s = string.format("%.2f", n):gsub("0+$", ""):gsub("%.$", "")
  local int, frac = s:match "^(%d+)(.*)$"
  int = int:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
  return int .. frac
end

local function normalize(s)
  return (s or ""):lower():gsub("[^%w]", "")
end

-- Masks can exceed 32 bits (Skyborne uses bits 32/33), so no bit library here.
local function hasBit(mask, bitValue)
  return math.floor(mask / bitValue) % 2 == 1
end

------------------------------------------------------------------------------------------
-- State

local Q, Lib -- QuestDB, LibQuestieDB
local player = {} -- raceMask, classMask, level
local factionNameById = {} -- [69] = "Darnassus"
local factionIdByKey = {} -- normalized enum key -> id
local parentZone = {} -- subzone AreaID -> parent AreaID
local indexCache = {} -- factionId -> { {id=, rep=}, ... }
local db -- per-character saved variables (faction, skip list)
local gdb -- account-wide saved variables (out-level rule, coords)

local function isDone(id)
  return C_QuestLog.IsQuestFlaggedCompleted(id) == true
end

local function inLog(id)
  if C_QuestLog.GetLogIndexForQuestID then
    return C_QuestLog.GetLogIndexForQuestID(id) ~= nil
  end
  return false
end

local function questName(id)
  return Q.name(id) or ("quest " .. id)
end

local function zoneName(areaId)
  if areaId < 0 then
    return "Class, profession and other"
  end
  if areaId == 0 then
    return "Unsorted"
  end
  local info = C_Map.GetAreaInfo and C_Map.GetAreaInfo(areaId)
  if info and info ~= "" then
    return info
  end
  return "Area " .. areaId
end

local function rollUp(areaId)
  if areaId < 0 then
    return -1
  end -- one bucket for class, profession and other QuestSort categories
  local seen = 0
  while parentZone[areaId] and parentZone[areaId] ~= areaId and seen < 5 do
    areaId = parentZone[areaId]
    seen = seen + 1
  end
  return areaId
end

------------------------------------------------------------------------------------------
-- Setup

local function loadZoneParents()
  local zdb = Lib.Support and Lib.Support.Get and Lib.Support.Get "ZoneDB"
  local private = zdb and zdb.private
  if not private then
    return
  end
  for _, key in ipairs { "subZoneToParentZone", "subZoneToParentZoneOverride" } do
    local value = private[key]
    if type(value) == "string" then
      local chunk = loadstring(value)
      value = chunk and chunk()
    end
    if type(value) == "table" then
      for child, parent in pairs(value) do
        parentZone[child] = parent
      end
    end
  end
end

local function prettyFaction(key)
  return (key:lower():gsub("_", " "):gsub("(%a)([%w']*)", function(a, b)
    return a:upper() .. b
  end))
end

local function loadFactions()
  for key, id in pairs(Lib.Enum.factionIDs) do
    factionIdByKey[normalize(key)] = id
    factionNameById[id] = factionNameById[id] or prettyFaction(key)
  end
end

local function factionDisplayName(id)
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local data = C_Reputation.GetFactionDataByID(id)
    if data and data.name then
      return data.name
    end
  end
  return factionNameById[id] or ("faction " .. id)
end

local function loadPlayer()
  local _, _, raceId = UnitRace "player"
  local _, classFile, classId = UnitClass "player"
  player.raceMask = Lib.Enum.raceMaskById[raceId]
  player.classMask = Lib.Enum.classKeys[classFile] or (classId and 2 ^ (classId - 1))
  player.level = UnitLevel "player"
  player.raceId = raceId
end

------------------------------------------------------------------------------------------
-- Data

local function factionIndex(factionId)
  if indexCache[factionId] then
    return indexCache[factionId]
  end
  local list = {}
  for _, id in ipairs(Q.GetAllIds()) do
    local rewards = Q.reputationReward(id)
    if rewards then
      for _, pair in ipairs(rewards) do
        if pair[1] == factionId and pair[2] > 0 then
          list[#list + 1] = { id = id, rep = pair[2] }
          break
        end
      end
    end
  end
  indexCache[factionId] = list
  return list
end

local function anyDone(ids)
  if not ids then
    return nil
  end
  for _, id in ipairs(ids) do
    if isDone(id) then
      return id
    end
  end
  return nil
end

-- Returns status, detail.
-- status: done | skipped | ineligible | later | blocked | inlog | available
local function classify(id)
  if isDone(id) then
    return "done"
  end
  if db.skip[id] then
    return "skipped"
  end
  if ns.blacklist[id] then
    return "ineligible", "not in the game (Questie blacklist)"
  end
  if Q.specialFlags(id) % 2 == 1 then
    return "ineligible", "repeatable"
  end

  local races = Q.requiredRaces(id)
  if races ~= 0 and player.raceMask and not hasBit(races, player.raceMask) then
    return "ineligible", "race"
  end
  local classes = Q.requiredClasses(id)
  if classes ~= 0 and player.classMask and not hasBit(classes, player.classMask) then
    return "ineligible", "class"
  end

  local exclusive = anyDone(Q.exclusiveTo(id))
  if exclusive then
    return "ineligible", "exclusive with " .. questName(exclusive) .. " (done)"
  end
  local target = Q.breadcrumbForQuestId(id)
  if target ~= 0 and isDone(target) then
    return "ineligible", "breadcrumb; " .. questName(target) .. " done"
  end
  local untilDone = Q.availableUntilCompleted(id)
  if untilDone ~= 0 and isDone(untilDone) then
    return "ineligible", "closed by " .. questName(untilDone)
  end
  local maxLevel = Q.requiredMaxLevel(id)
  if maxLevel ~= 0 and player.level > maxLevel then
    return "ineligible", "missed: max level " .. maxLevel
  end

  if inLog(id) then
    return "inlog"
  end

  local reqLevel = Q.requiredLevel(id)
  if reqLevel > player.level then
    return "later", "level " .. reqLevel
  end

  local missing = {}
  for _, pre in ipairs(Q.preQuestGroup(id) or {}) do
    if not isDone(pre) then
      missing[#missing + 1] = pre
    end
  end
  local single = Q.preQuestSingle(id)
  if single and not anyDone(single) then
    missing[#missing + 1] = single[1]
  end
  if #missing > 0 then
    return "blocked", missing
  end
  return "available"
end

------------------------------------------------------------------------------------------
-- Out-leveled reputation
--
-- Classic rule: full rep while you're at most FULL_REP_GAP levels above the quest; each
-- level past that costs 20% of the listed value, down to a floor of 10%. Forever's exact
-- behavior is unconfirmed, so the gap is a per-character setting (/expat penalty).

local FULL_REP_GAP = 5
local MAX_LEVEL = 60

local function repGap()
  return gdb.fullRepGap or FULL_REP_GAP
end

local function repMultiplier(questLevel, level)
  if not questLevel or questLevel <= 0 or gdb.penaltyOff then
    return 1
  end
  local over = level - questLevel - repGap()
  if over <= 0 then
    return 1
  end
  return math.max(0.1, 1 - 0.2 * over)
end

-- Last character level that still earns full rep for a quest of this level.
local function lastFullLevel(questLevel)
  return questLevel + repGap()
end

-- A blocked quest whose missing prerequisite is above your level can't be done yet either.
local function blockedByLevel(row)
  if row.status ~= "blocked" then
    return false
  end
  for _, pre in ipairs(row.detail) do
    if Q.requiredLevel(pre) > player.level then
      return true
    end
  end
  return false
end

local function evaluate(factionId)
  local zones, totals = {}, { left = 0, leftRep = 0, leftEff = 0, later = 0, laterRep = 0, done = 0, ineligible = 0 }
  for _, entry in ipairs(factionIndex(factionId)) do
    local status, detail = classify(entry.id)
    local zoneId = rollUp(Q.zoneOrSort(entry.id))
    local z = zones[zoneId]
    if not z then
      z = { id = zoneId, name = zoneName(zoneId), left = {}, later = {}, done = 0, ineligible = {}, leftRep = 0, laterRep = 0, minLevel = 999 }
      zones[zoneId] = z
    end
    local row =
      { id = entry.id, rep = entry.rep, status = status, detail = detail, level = Q.questLevel(entry.id), req = Q.requiredLevel(entry.id), zone = zoneId }
    if status == "done" then
      z.done = z.done + 1
      totals.done = totals.done + 1
    elseif status == "later" then
      z.later[#z.later + 1] = row
      z.laterRep = z.laterRep + entry.rep
      totals.later = totals.later + 1
      totals.laterRep = totals.laterRep + entry.rep
    elseif status == "ineligible" or status == "skipped" then
      z.ineligible[#z.ineligible + 1] = row
      totals.ineligible = totals.ineligible + 1
    else
      row.mult = repMultiplier(row.level, player.level)
      z.left[#z.left + 1] = row
      z.leftRep = z.leftRep + entry.rep
      totals.left = totals.left + 1
      totals.leftRep = totals.leftRep + entry.rep
      totals.leftEff = totals.leftEff + entry.rep * row.mult
    end
    if status ~= "ineligible" and status ~= "skipped" and row.req < z.minLevel then
      z.minLevel = row.req
    end
  end
  return zones, totals
end

------------------------------------------------------------------------------------------
-- Output

local function standingLine(factionId)
  if not (C_Reputation and C_Reputation.GetFactionDataByID) then
    return nil
  end
  local data = C_Reputation.GetFactionDataByID(factionId)
  if not data or not data.currentStanding then
    return nil
  end
  local toExalted = EXALTED - data.currentStanding
  local label = data.reaction and _G["FACTION_STANDING_LABEL" .. data.reaction] or ""
  if toExalted <= 0 then
    return C.ok .. label .. C.r .. " (done!)"
  end
  return string.format("%s, %s to Exalted", label, fmtRep(toExalted)), toExalted
end

local function showCoords()
  return gdb.coords ~= false
end -- on unless turned off

local function fmtCoord(n)
  return (string.format("%.1f", n):gsub("%.0$", ""))
end

-- "(40.3, 59.7)" for a spawn list from QuestieDB ({[areaId] = {{x, y}, ...}}). Uses the
-- entity's main zone, adds the zone name when that isn't the row's zone, and notes extra spots.
local function spawnText(spawns, mainZone, homeZone)
  if type(spawns) ~= "table" then
    return nil
  end
  local zone = mainZone and spawns[mainZone] and mainZone
  if not zone then
    local most
    for z, list in pairs(spawns) do
      if z > 0 and (not most or #list > most) then
        zone, most = z, #list
      end
    end
  end
  local list = zone and spawns[zone]
  local p = list and list[1]
  if not (p and p[1] and p[2]) or p[1] < 0 or p[2] < 0 then
    return nil
  end
  local text = fmtCoord(p[1]) .. ", " .. fmtCoord(p[2])
  if #list > 1 then
    text = text .. "; " .. #list .. " spots"
  end
  if homeZone and rollUp(zone) ~= homeZone then
    text = zoneName(zone) .. " " .. text
  end
  return "(" .. text .. ")"
end

local function starterText(id, homeZone)
  local s = Q.startedBy(id)
  local name, where
  if s[1] and s[1][1] then
    local npc = s[1][1]
    name = NpcDB.name(npc) or "?"
    if showCoords() and NpcDB.spawns then
      where = spawnText(NpcDB.spawns(npc), NpcDB.zoneID and NpcDB.zoneID(npc), homeZone)
    end
  elseif s[2] and s[2][1] then
    local obj = s[2][1]
    name = (ObjectDB.name(obj) or "?") .. " (object)"
    if showCoords() and ObjectDB.spawns then
      where = spawnText(ObjectDB.spawns(obj), ObjectDB.zoneID and ObjectDB.zoneID(obj), homeZone)
    end
  elseif s[3] and s[3][1] then
    return (ItemDB.name(s[3][1]) or "?") .. " (item drop)"
  else
    return "unknown starter"
  end
  if where then
    return name .. " " .. C.dim .. where .. C.r
  end
  return name
end

local function sortedZones(zones)
  local list = {}
  for _, z in pairs(zones) do
    list[#list + 1] = z
  end
  table.sort(list, function(a, b)
    if a.minLevel ~= b.minLevel then
      return a.minLevel < b.minLevel
    end
    return a.name < b.name
  end)
  return list
end

local function printSummary(factionId)
  local zones, t = evaluate(factionId)
  local standing, toExalted = standingLine(factionId)
  say(C.rep .. factionDisplayName(factionId) .. C.r .. (standing and (" — " .. standing) or ""))
  local complete = {}
  for _, z in ipairs(sortedZones(zones)) do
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
  out(C.dim .. "  Zone figures are listed values; out-leveled quests give less. /expat next ranks zones, /expat <zone> for details." .. C.r)
end

local function printRow(row)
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
    elseif lastFullLevel(row.level) - player.level <= 3 and player.level < MAX_LEVEL then
      out(string.format("      %sfull rep until level %d%s", C.dim, lastFullLevel(row.level), C.r))
    end
  end
  local skill = Q.requiredSkill(row.id)
  if skill then
    out(string.format("      %sneeds profession skill %d at %d%s", C.warn, skill[1], skill[2], C.r))
  end
  local minRep = Q.requiredMinRep(row.id)
  if minRep then
    out(string.format("      %sneeds %s rep %s%s", C.warn, factionDisplayName(minRep[1]), fmtRep(minRep[2]), C.r))
  end
end

local function byLevel(a, b)
  if a.level ~= b.level then
    return a.level < b.level
  end
  return a.id < b.id
end

local function printZone(factionId, query, showAll)
  local zones = evaluate(factionId)
  local wanted = normalize(query)
  local matches = {}
  for _, z in pairs(zones) do
    if normalize(z.name):find(wanted, 1, true) then
      matches[#matches + 1] = z
    end
  end
  if #matches == 0 then
    say("no " .. factionDisplayName(factionId) .. ' quests found in a zone matching "' .. query .. '".')
    return
  end
  table.sort(matches, function(a, b)
    return a.name < b.name
  end)
  for _, z in ipairs(matches) do
    say(string.format("%s%s%s — %s: %d done, %d left, %d later", C.rep, z.name, C.r, factionDisplayName(factionId), z.done, #z.left, #z.later))
    table.sort(z.left, byLevel)
    for _, row in ipairs(z.left) do
      printRow(row)
    end
    if #z.later > 0 then
      table.sort(z.later, byLevel)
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

local SOON_LEVELS = 2 -- "later" quests this close to your level count toward a zone's pool as "soon"

local function isHere(z)
  return normalize(z.name) == normalize(GetZoneText and GetZoneText() or "")
end

local function levelRange(lo, hi)
  if lo == hi then
    return "level " .. lo
  end
  return string.format("levels %d-%d", lo, hi)
end

-- Ranks zones by the rep you can collect there now, after the out-level reduction.
local function printNext(factionId, count)
  local zones = evaluate(factionId)
  local ranked, other = {}, nil
  for _, z in pairs(zones) do
    local e = { z = z, now = 0, n = 0, soon = 0, soonN = 0, reduced = 0, lo = 999, hi = 0 }
    for _, row in ipairs(z.left) do
      if blockedByLevel(row) then
        e.soon = e.soon + row.rep
        e.soonN = e.soonN + 1
      else
        e.now = e.now + row.rep * row.mult
        e.n = e.n + 1
        if row.mult < 1 then
          e.reduced = e.reduced + 1
        end
        if row.level > 0 then
          if row.level < e.lo then
            e.lo = row.level
          end
          if row.level > e.hi then
            e.hi = row.level
          end
        end
      end
    end
    for _, row in ipairs(z.later) do
      if row.req <= player.level + SOON_LEVELS then
        e.soon = e.soon + row.rep
        e.soonN = e.soonN + 1
      end
    end
    if e.n + e.soonN > 0 then
      if z.id > 0 then
        ranked[#ranked + 1] = e
      else
        other = e
      end
    end
  end

  if #ranked == 0 then
    say("no " .. factionDisplayName(factionId) .. " quests in reach at level " .. player.level .. ". /expat shows what unlocks later.")
    return
  end
  table.sort(ranked, function(a, b)
    if a.now ~= b.now then
      return a.now > b.now
    end
    if a.soon ~= b.soon then
      return a.soon > b.soon
    end
    return a.z.name < b.z.name
  end)

  say(string.format("where to go next for %s%s%s at level %d", C.rep, factionDisplayName(factionId), C.r, player.level))
  for i = 1, math.min(count, #ranked) do
    local e = ranked[i]
    local parts = {}
    if e.n > 0 then
      local range = e.hi > 0 and (", " .. levelRange(e.lo, e.hi)) or ""
      parts[#parts + 1] = string.format("%s+%s%s from %d quest%s%s", C.rep, fmtRep(e.now), C.r, e.n, e.n == 1 and "" or "s", range)
    end
    if e.soonN > 0 then
      parts[#parts + 1] = string.format("%s+%s more within %d levels%s", C.dim, fmtRep(e.soon), SOON_LEVELS, C.r)
    end
    if e.reduced > 0 then
      parts[#parts + 1] = string.format("%s%d already reduced%s", C.warn, e.reduced, C.r)
    end
    local here = isHere(e.z) and (" " .. C.ok .. "[you're here]" .. C.r) or ""
    out(string.format("  %d. %s%s: %s", i, e.z.name, here, table.concat(parts, "; ")))
  end
  if #ranked > count then
    out(string.format("  %s%d more zone%s. /expat next %d to see them.%s", C.dim, #ranked - count, #ranked - count == 1 and "" or "s", #ranked, C.r))
  end
  if other and other.n > 0 then
    out(string.format("  %sPlus +%s from class, profession and other quests (/expat class).%s", C.dim, fmtRep(other.now), C.r))
  end
  local rule = gdb.penaltyOff and "out-level reduction off" or string.format("full rep up to %d levels over a quest", repGap())
  out(C.dim .. "  Rep shown at your level (" .. rule .. "; /expat penalty). /expat <zone> for the quests." .. C.r)
end

-- Zones elsewhere whose quests lose rep within the next `window` levels.
local function printExpiring(factionId, window)
  local zones = evaluate(factionId)
  local future = math.min(player.level + window, MAX_LEVEL)
  local list, hereEntry = {}, nil
  for _, z in pairs(zones) do
    if z.id > 0 then
      local e = { z = z, n = 0, now = 0, after = 0, already = 0, firstDrop = nil }
      for _, row in ipairs(z.left) do
        local after = repMultiplier(row.level, future)
        if after < row.mult then
          e.n = e.n + 1
          e.now = e.now + row.rep * row.mult
          e.after = e.after + row.rep * after
          if row.mult < 1 then
            e.already = e.already + 1
          end
          local drop = row.mult < 1 and player.level + 1 or lastFullLevel(row.level) + 1
          if not e.firstDrop or drop < e.firstDrop then
            e.firstDrop = drop
          end
        end
      end
      if e.n > 0 then
        if isHere(z) then
          hereEntry = e
        else
          list[#list + 1] = e
        end
      end
    end
  end

  local function lost(e)
    return e.now - e.after
  end
  table.sort(list, function(a, b)
    if lost(a) ~= lost(b) then
      return lost(a) > lost(b)
    end
    return a.z.name < b.z.name
  end)

  if gdb.penaltyOff then
    say "the out-level reduction is off (/expat penalty on), so nothing expires."
    return
  end
  if future <= player.level then
    say "you're at the level cap; rep from quests won't drop any further."
    return
  end

  local hereName = GetZoneText and GetZoneText() or ""
  if #list == 0 then
    say(string.format("nothing outside %s loses %s rep by level %d.", hereName ~= "" and hereName or "this zone", factionDisplayName(factionId), future))
  else
    say(string.format("%s rep that drops by level %d, outside %s", factionDisplayName(factionId), future, hereName ~= "" and hereName or "this zone"))
    for i, e in ipairs(list) do
      if i > 8 then
        out(string.format("  %s%d more zones.%s", C.dim, #list - 8, C.r))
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
          future,
          C.bad,
          fmtRep(lost(e)),
          C.r,
          e.firstDrop,
          extra
        )
      )
    end
  end
  if hereEntry then
    out(
      string.format(
        "  %sAlso here in %s: %d quest%s, -%s by level %d.%s",
        C.dim,
        hereEntry.z.name,
        hereEntry.n,
        hereEntry.n == 1 and "" or "s",
        fmtRep(lost(hereEntry)),
        future,
        C.r
      )
    )
  end
  out(
    string.format("  %sFull rep up to %d levels over a quest (/expat penalty). /expat <zone> shows each quest's last full-rep level.%s", C.dim, repGap(), C.r)
  )
end

local function printPenalty()
  if gdb.penaltyOff then
    say "out-level reduction is off; all figures are listed values. /expat penalty on to turn it back on."
  else
    say(string.format("full rep while you're up to %d levels above a quest, then -20%% per level down to 10%%.", repGap()))
    out(C.dim .. "  /expat penalty <levels> to change, /expat penalty off to ignore it, /expat penalty reset for 5." .. C.r)
  end
end

local function printQuest(id)
  if not Q.Exists(id) then
    say("QuestieDB has no quest " .. id .. ".")
    return
  end
  local status, detail = classify(id)
  if type(detail) == "table" then
    local names = {}
    for _, pre in ipairs(detail) do
      names[#names + 1] = questName(pre) .. " (" .. pre .. ")"
    end
    detail = "needs " .. table.concat(names, ", ")
  end
  local reps = {}
  for _, pair in ipairs(Q.reputationReward(id) or {}) do
    reps[#reps + 1] = factionDisplayName(pair[1]) .. " " .. (pair[2] > 0 and "+" or "") .. fmtRep(pair[2])
  end
  say(string.format("%s (%d): %s%s", questName(id), id, status, detail and (" — " .. detail) or ""))
  out(
    string.format(
      "  level %d (requires %d), %s, from %s",
      Q.questLevel(id),
      Q.requiredLevel(id),
      zoneName(rollUp(Q.zoneOrSort(id))),
      starterText(id, rollUp(Q.zoneOrSort(id)))
    )
  )
  if #reps > 0 then
    out("  rewards: " .. table.concat(reps, ", "))
  end
end

------------------------------------------------------------------------------------------
-- Commands

local function resolveFaction(text)
  local key = normalize(text)
  if key == "" then
    return nil
  end
  if tonumber(key) then
    return tonumber(key)
  end
  if factionIdByKey[key] then
    return factionIdByKey[key]
  end
  -- Prefix match; the shortest name wins ("storm" -> Stormwind, not Stormpike Guard).
  local found, foundLen, tie
  for k, id in pairs(factionIdByKey) do
    if k:find(key, 1, true) == 1 then
      if not foundLen or #k < foundLen then
        found, foundLen, tie = id, #k, false
      elseif #k == foundLen and id ~= found then
        tie = true
      end
    end
  end
  if tie then
    return nil, "ambiguous"
  end
  return found
end

local function help()
  say "commands"
  out "  /expat — summary by zone for your tracked faction"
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
  if db.faction then
    return db.faction
  end
  say "no faction set. Use /expat faction <name>, e.g. /expat faction darnassus"
  return nil
end

local function handle(msg)
  if not Q then
    say "QuestieDB isn't available, so there's nothing to check."
    return
  end
  player.level = UnitLevel "player"
  local cmd, rest = (msg or ""):match "^%s*(%S*)%s*(.-)%s*$"
  cmd = cmd:lower()

  if cmd == "help" or cmd == "?" then
    help()
  elseif cmd == "faction" then
    if rest == "" then
      if db.faction then
        say("tracking " .. factionDisplayName(db.faction) .. ".")
      else
        needFaction()
      end
      return
    end
    local id, err = resolveFaction(rest)
    if not id then
      say(err == "ambiguous" and ('"' .. rest .. '" matches more than one faction; be more specific.') or ('unknown faction "' .. rest .. '".'))
      return
    end
    db.faction = id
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
    db.skip[id] = (cmd == "skip") or nil
    say(string.format("%s %s (%d).", cmd == "skip" and "skipping" or "no longer skipping", questName(id), id))
  elseif cmd == "coords" then
    local arg = rest:lower()
    if arg == "on" then
      gdb.coords = nil
    elseif arg == "off" then
      gdb.coords = false
    elseif arg == "" then
      if showCoords() then
        gdb.coords = false
      else
        gdb.coords = nil
      end
    else
      say "usage: /expat coords [on, off]"
      return
    end
    say(showCoords() and "showing quest-giver coordinates." or "hiding quest-giver coordinates.")
  elseif cmd == "penalty" then
    local arg = rest:lower()
    if arg == "off" then
      gdb.penaltyOff = true
    elseif arg == "on" then
      gdb.penaltyOff = nil
    elseif arg == "reset" then
      gdb.penaltyOff, gdb.fullRepGap = nil, nil
    elseif tonumber(arg) and tonumber(arg) >= 0 and tonumber(arg) <= 60 then
      gdb.penaltyOff, gdb.fullRepGap = nil, math.floor(tonumber(arg))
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
    for id in pairs(db.skip) do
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

------------------------------------------------------------------------------------------
-- Boot

local frame = CreateFrame "Frame"
frame:RegisterEvent "ADDON_LOADED"
frame:RegisterEvent "PLAYER_LOGIN"
frame:RegisterEvent "PLAYER_LEVEL_UP"
frame:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    ExaltedExpatCharDB = ExaltedExpatCharDB or {}
    db = ExaltedExpatCharDB
    ExaltedExpatDB = ExaltedExpatDB or {}
    gdb = ExaltedExpatDB
    -- 0.2.0 briefly stored the out-level rule per character; move it to the account.
    if db.fullRepGap ~= nil or db.penaltyOff ~= nil then
      if gdb.fullRepGap == nil and gdb.penaltyOff == nil then
        gdb.fullRepGap, gdb.penaltyOff = db.fullRepGap, db.penaltyOff
      end
      db.fullRepGap, db.penaltyOff = nil, nil
    end
    db.skip = db.skip or {}
  elseif event == "PLAYER_LOGIN" then
    Lib = LibQuestieDB
    if not Lib then
      say "QuestieDB isn't loaded."
      return
    end
    local ok, message = Lib.RequireContract(REQUIRED_CONTRACT)
    if not ok then
      say("QuestieDB is too old: " .. tostring(message))
      return
    end
    Q = Lib.Quest
    loadFactions()
    loadZoneParents()
    loadPlayer()
    if not player.raceMask then
      say("QuestieDB doesn't know race ID " .. tostring(player.raceId) .. "; race filtering is off.")
    end
  elseif event == "PLAYER_LEVEL_UP" then
    player.level = tonumber(arg1) or UnitLevel "player"
  end
end)

SLASH_EXALTEDEXPAT1 = "/expat"
SLASH_EXALTEDEXPAT2 = "/exaltedexpat"
SlashCmdList.EXALTEDEXPAT = handle

ns.handle, ns.classify = handle, classify -- exposed for offline tests
