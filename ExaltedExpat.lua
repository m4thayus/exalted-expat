-- Exalted Expat: which reputation quests are left for one faction, for this character.
-- Quest data comes from QuestieDB at runtime; see README.md.
-- SPDX-License-Identifier: GPL-3.0-or-later
--
-- This file is the core: saved variables, QuestieDB access and the model functions that
-- answer "what's left, where, and how much". They return plain tables; Chat.lua and UI.lua
-- turn those into chat lines and the window. Nothing here prints except boot errors.

local ADDON, ns = ...
local E = {}
ns.E = E

local REQUIRED_CONTRACT = 4 -- raceMaskById, factionIDs (3) and classKeys (4)
local EXALTED = 42000 -- cumulative standing at Exalted (Neutral 0 = start)
E.MAX_LEVEL = 60
E.SOON_LEVELS = 2 -- "later" quests this close to your level count toward a zone as "soon"

function E.fmtRep(n)
  local s = string.format("%.2f", n):gsub("0+$", ""):gsub("%.$", "")
  local int, frac = s:match "^(%d+)(.*)$"
  int = int:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
  return int .. frac
end

function E.normalize(s)
  return (s or ""):lower():gsub("[^%w]", "")
end
local normalize = E.normalize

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
local db -- per-character saved variables (faction, skip list, window)
local gdb -- account-wide saved variables (out-level rule, coords)
E.player = player

function E.ready()
  return Q ~= nil
end
function E.Q()
  return Q
end
function E.db()
  return db
end
function E.gdb()
  return gdb
end

-- Listeners are told when anything shown might have changed (quest turned in, level up,
-- skip list or setting changed). The window uses this to refresh.
local listeners = {}
function E.onChange(fn)
  listeners[#listeners + 1] = fn
end
function E.changed(reason)
  for _, fn in ipairs(listeners) do
    fn(reason)
  end
end

local function isDone(id)
  return C_QuestLog.IsQuestFlaggedCompleted(id) == true
end

local function inLog(id)
  if C_QuestLog.GetLogIndexForQuestID then
    return C_QuestLog.GetLogIndexForQuestID(id) ~= nil
  end
  return false
end

function E.questName(id)
  return Q.name(id) or ("quest " .. id)
end
local questName = E.questName

function E.zoneName(areaId)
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
local zoneName = E.zoneName

function E.rollUp(areaId)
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
local rollUp = E.rollUp

function E.questZone(id)
  return rollUp(Q.zoneOrSort(id))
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

function E.factionDisplayName(id)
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

function E.refreshLevel()
  player.level = UnitLevel "player"
end

-- Returns id, or nil plus "ambiguous". Prefix match; the shortest name wins
-- ("storm" -> Stormwind, not Stormpike Guard).
function E.resolveFaction(text)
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

------------------------------------------------------------------------------------------
-- Settings and lists the user changes

function E.setFaction(id)
  db.faction = id
  E.changed "faction"
end

function E.setSkip(id, skip)
  db.skip[id] = skip or nil
  E.changed "skip"
end

function E.showCoords()
  return gdb.coords ~= false
end -- on unless turned off
function E.setCoords(on)
  if on then
    gdb.coords = nil
  else
    gdb.coords = false
  end
  E.changed "coords"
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
-- detail: a reason string, or for "blocked" the list of missing prerequisite IDs.
function E.classify(id)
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
local classify = E.classify

------------------------------------------------------------------------------------------
-- Out-leveled reputation
--
-- Classic rule: full rep while you're at most FULL_REP_GAP levels above the quest; each
-- level past that costs 20% of the listed value, down to a floor of 10%. Forever's exact
-- behavior is unconfirmed, so the gap is an account-wide setting (/expat penalty).

local FULL_REP_GAP = 5

function E.repGap()
  return gdb.fullRepGap or FULL_REP_GAP
end
function E.penaltyOff()
  return gdb.penaltyOff == true
end
local repGap = E.repGap

function E.repMultiplier(questLevel, level)
  if not questLevel or questLevel <= 0 or gdb.penaltyOff then
    return 1
  end
  local over = level - questLevel - repGap()
  if over <= 0 then
    return 1
  end
  return math.max(0.1, 1 - 0.2 * over)
end
local repMultiplier = E.repMultiplier

-- Last character level that still earns full rep for a quest of this level.
function E.lastFullLevel(questLevel)
  return questLevel + repGap()
end
local lastFullLevel = E.lastFullLevel

-- A blocked quest whose missing prerequisite is above your level can't be done yet either.
function E.blockedByLevel(row)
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
local blockedByLevel = E.blockedByLevel

-- zones[areaId] = { id, name, left = {row}, later = {row}, ineligible = {row}, done,
--                   leftRep, laterRep, minLevel }
-- row = { id, rep, status, detail, level, req, zone, mult (left rows only) }
function E.evaluate(factionId)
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
local evaluate = E.evaluate

function E.byLevel(a, b)
  if a.level ~= b.level then
    return a.level < b.level
  end
  return a.id < b.id
end

function E.sortedZones(zones)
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

-- { label, reaction, current, toExalted } or nil when the client can't tell us.
function E.standing(factionId)
  if not (C_Reputation and C_Reputation.GetFactionDataByID) then
    return nil
  end
  local data = C_Reputation.GetFactionDataByID(factionId)
  if not data or not data.currentStanding then
    return nil
  end
  return {
    label = data.reaction and _G["FACTION_STANDING_LABEL" .. data.reaction] or "",
    reaction = data.reaction,
    current = data.currentStanding,
    toExalted = EXALTED - data.currentStanding,
    exalted = EXALTED,
  }
end

function E.isHere(z)
  return normalize(z.name) == normalize(GetZoneText and GetZoneText() or "")
end
local isHere = E.isHere

-- Zones whose name contains `query`, sorted by name.
function E.zoneMatches(factionId, query)
  local zones = evaluate(factionId)
  local wanted = normalize(query)
  local matches = {}
  for _, z in pairs(zones) do
    if normalize(z.name):find(wanted, 1, true) then
      matches[#matches + 1] = z
    end
  end
  table.sort(matches, function(a, b)
    return a.name < b.name
  end)
  return matches
end

-- Where the quest's rep is pooled at your level.
-- Returns ranked (sorted best first) and `other` (the class/profession bucket, or nil).
-- entry = { z, now, n, soon, soonN, reduced, lo, hi }
function E.nextZones(factionId)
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
      if row.req <= player.level + E.SOON_LEVELS then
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
  table.sort(ranked, function(a, b)
    if a.now ~= b.now then
      return a.now > b.now
    end
    if a.soon ~= b.soon then
      return a.soon > b.soon
    end
    return a.z.name < b.z.name
  end)
  return ranked, other
end

-- Zones whose quests lose rep within `window` levels.
-- Returns { future, list (sorted by rep lost, excludes current zone), here (current zone or nil) }.
-- entry = { z, n, now, after, already, firstDrop, lost }
function E.expiring(factionId, window)
  local zones = evaluate(factionId)
  local future = math.min(player.level + window, E.MAX_LEVEL)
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
        e.lost = e.now - e.after
        if isHere(z) then
          hereEntry = e
        else
          list[#list + 1] = e
        end
      end
    end
  end
  table.sort(list, function(a, b)
    if a.lost ~= b.lost then
      return a.lost > b.lost
    end
    return a.z.name < b.z.name
  end)
  return { future = future, list = list, here = hereEntry }
end

------------------------------------------------------------------------------------------
-- Quest givers

local function fmtCoord(n)
  return (string.format("%.1f", n):gsub("%.0$", ""))
end

-- From a QuestieDB spawn list ({[areaId] = {{x, y}, ...}}): the entity's main zone and its
-- first point. Returns { x, y, text = "40.3, 59.7", zone = name-if-not-homeZone, spots } or nil.
local function spawnInfo(spawns, mainZone, homeZone)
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
  return {
    x = p[1],
    y = p[2],
    text = fmtCoord(p[1]) .. ", " .. fmtCoord(p[2]),
    zone = (homeZone and rollUp(zone) ~= homeZone) and zoneName(zone) or nil,
    zoneId = zone,
    spots = #list,
  }
end

-- "(Ashenvale 26.2, 38.7; 3 spots)" style text without the parentheses.
function E.coordsText(c)
  local text = c.text
  if c.spots > 1 then
    text = text .. "; " .. c.spots .. " spots"
  end
  if c.zone then
    text = c.zone .. " " .. text
  end
  return text
end

-- { name, kind = "npc" | "object" | "item" | nil, coords = spawnInfo or nil }.
-- coords is filled regardless of the coords setting; callers decide whether to show it.
function E.starter(id, homeZone)
  local s = Q.startedBy(id)
  if s[1] and s[1][1] then
    local npc = s[1][1]
    return {
      name = NpcDB.name(npc) or "?",
      kind = "npc",
      coords = NpcDB.spawns and spawnInfo(NpcDB.spawns(npc), NpcDB.zoneID and NpcDB.zoneID(npc), homeZone),
    }
  elseif s[2] and s[2][1] then
    local obj = s[2][1]
    return {
      name = ObjectDB.name(obj) or "?",
      kind = "object",
      coords = ObjectDB.spawns and spawnInfo(ObjectDB.spawns(obj), ObjectDB.zoneID and ObjectDB.zoneID(obj), homeZone),
    }
  elseif s[3] and s[3][1] then
    return { name = ItemDB.name(s[3][1]) or "?", kind = "item" }
  end
  return { name = "unknown starter" }
end

-- Everything about one quest, for /expat quest and tooltips.
function E.questInfo(id)
  if not Q.Exists(id) then
    return nil
  end
  local status, detail = classify(id)
  local reps = {}
  for _, pair in ipairs(Q.reputationReward(id) or {}) do
    reps[#reps + 1] = { faction = pair[1], amount = pair[2] }
  end
  local zone = rollUp(Q.zoneOrSort(id))
  return {
    id = id,
    name = questName(id),
    status = status,
    detail = detail,
    level = Q.questLevel(id),
    req = Q.requiredLevel(id),
    zone = zone,
    zoneName = zoneName(zone),
    starter = E.starter(id, zone),
    reps = reps,
    skill = Q.requiredSkill(id),
    minRep = Q.requiredMinRep(id),
  }
end

------------------------------------------------------------------------------------------
-- Boot

local function say(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffExalted Expat:|r " .. msg)
end

local frame = CreateFrame "Frame"
frame:RegisterEvent "ADDON_LOADED"
frame:RegisterEvent "PLAYER_LOGIN"
frame:RegisterEvent "PLAYER_LEVEL_UP"
frame:RegisterEvent "QUEST_TURNED_IN"
frame:RegisterEvent "QUEST_ACCEPTED"
frame:RegisterEvent "QUEST_REMOVED"
frame:RegisterEvent "ZONE_CHANGED_NEW_AREA"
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
    E.changed "login"
  elseif not Q then
    return
  elseif event == "PLAYER_LEVEL_UP" then
    player.level = tonumber(arg1) or UnitLevel "player"
    E.changed "level"
  elseif event == "ZONE_CHANGED_NEW_AREA" then
    E.changed "zone"
  else
    -- Completion flags update a moment after QUEST_TURNED_IN, so refresh on the next frame.
    if C_Timer and C_Timer.After then
      C_Timer.After(0.5, function()
        E.changed "quest"
      end)
    else
      E.changed "quest"
    end
  end
end)

ns.classify = E.classify -- exposed for offline tests
