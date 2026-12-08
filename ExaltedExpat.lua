-- SPDX-License-Identifier: GPL-3.0-or-later

local ADDON, ns = ...
local E = {}
ns.E = E

local REQUIRED_CONTRACT = 4 -- raceMaskById, factionIDs (3) and classKeys (4)
local EXALTED_STANDING = 42000
local OTHER_ZONE = -1
local UNSORTED_ZONE = 0
local MAX_ZONE_NESTING = 5
local QUEST_FLAG_DELAY_SECONDS = 0.5
E.MAX_LEVEL = 60
E.SOON_WITHIN_LEVELS = 2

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

local function hasBit(mask, bitValue)
  return math.floor(mask / bitValue) % 2 == 1
end

local quests, questie
local player = {}
local factionNameById = {}
local factionIdByEnumKey = {}
local parentZoneById = {}
local questsByFaction = {}
local charDB
local accountDB
E.player = player

function E.ready()
  return quests ~= nil
end
function E.quests()
  return quests
end
function E.charDB()
  return charDB
end
function E.accountDB()
  return accountDB
end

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
  return quests.name(id) or ("quest " .. id)
end
local questName = E.questName

function E.zoneName(areaId)
  if areaId == OTHER_ZONE then
    return "Class, profession and other"
  end
  if areaId == UNSORTED_ZONE then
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
    return OTHER_ZONE
  end
  local depth = 0
  while parentZoneById[areaId] and parentZoneById[areaId] ~= areaId and depth < MAX_ZONE_NESTING do
    areaId = parentZoneById[areaId]
    depth = depth + 1
  end
  return areaId
end
local rollUp = E.rollUp

function E.questZone(id)
  return rollUp(quests.zoneOrSort(id))
end

local function loadZoneParents()
  local zdb = questie.Support and questie.Support.Get and questie.Support.Get "ZoneDB"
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
        parentZoneById[child] = parent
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
  for key, id in pairs(questie.Enum.factionIDs) do
    factionIdByEnumKey[normalize(key)] = id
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
  player.raceMask = questie.Enum.raceMaskById[raceId]
  player.classMask = questie.Enum.classKeys[classFile] or (classId and 2 ^ (classId - 1))
  player.level = UnitLevel "player"
  player.raceId = raceId
end

function E.refreshLevel()
  player.level = UnitLevel "player"
end

function E.resolveFaction(text)
  local key = normalize(text)
  if key == "" then
    return nil
  end
  if tonumber(key) then
    return tonumber(key)
  end
  if factionIdByEnumKey[key] then
    return factionIdByEnumKey[key]
  end
  local found, foundLen, tie
  for k, id in pairs(factionIdByEnumKey) do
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

function E.setFaction(id)
  charDB.faction = id
  E.changed "faction"
end

function E.setSkip(id, skip)
  charDB.skip[id] = skip or nil
  E.changed "skip"
end

function E.showCoords()
  return accountDB.coords ~= false
end
function E.setCoords(on)
  if on then
    accountDB.coords = nil
  else
    accountDB.coords = false
  end
  E.changed "coords"
end

local function factionIndex(factionId)
  if questsByFaction[factionId] then
    return questsByFaction[factionId]
  end
  local list = {}
  for _, id in ipairs(quests.GetAllIds()) do
    local rewards = quests.reputationReward(id)
    if rewards then
      for _, pair in ipairs(rewards) do
        if pair[1] == factionId and pair[2] > 0 then
          list[#list + 1] = { id = id, rep = pair[2] }
          break
        end
      end
    end
  end
  questsByFaction[factionId] = list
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

function E.classify(id)
  if isDone(id) then
    return "done"
  end
  if charDB.skip[id] then
    return "skipped"
  end
  if ns.blacklist[id] then
    return "ineligible", "not in the game (Questie blacklist)"
  end
  if quests.specialFlags(id) % 2 == 1 then
    return "ineligible", "repeatable"
  end

  local races = quests.requiredRaces(id)
  if races ~= 0 and player.raceMask and not hasBit(races, player.raceMask) then
    return "ineligible", "race"
  end
  local classes = quests.requiredClasses(id)
  if classes ~= 0 and player.classMask and not hasBit(classes, player.classMask) then
    return "ineligible", "class"
  end

  local exclusive = anyDone(quests.exclusiveTo(id))
  if exclusive then
    return "ineligible", "exclusive with " .. questName(exclusive) .. " (done)"
  end
  local target = quests.breadcrumbForQuestId(id)
  if target ~= 0 and isDone(target) then
    return "ineligible", "breadcrumb; " .. questName(target) .. " done"
  end
  local untilDone = quests.availableUntilCompleted(id)
  if untilDone ~= 0 and isDone(untilDone) then
    return "ineligible", "closed by " .. questName(untilDone)
  end
  local maxLevel = quests.requiredMaxLevel(id)
  if maxLevel ~= 0 and player.level > maxLevel then
    return "ineligible", "missed: max level " .. maxLevel
  end

  if inLog(id) then
    return "inlog"
  end

  local reqLevel = quests.requiredLevel(id)
  if reqLevel > player.level then
    return "later", "level " .. reqLevel
  end

  local missing = {}
  for _, pre in ipairs(quests.preQuestGroup(id) or {}) do
    if not isDone(pre) then
      missing[#missing + 1] = pre
    end
  end
  local single = quests.preQuestSingle(id)
  if single and not anyDone(single) then
    missing[#missing + 1] = single[1]
  end
  if #missing > 0 then
    return "blocked", missing
  end
  return "available"
end
local classify = E.classify

local FULL_REP_GAP = 5
local REP_LOSS_PER_LEVEL = 0.2
local MIN_REP_SHARE = 0.1

function E.repGap()
  return accountDB.fullRepGap or FULL_REP_GAP
end
function E.penaltyOff()
  return accountDB.penaltyOff == true
end
function E.setPenaltyOff(off)
  accountDB.penaltyOff = off or nil
  E.changed "penalty"
end
function E.setRepGap(levels)
  accountDB.penaltyOff = nil
  accountDB.fullRepGap = levels
  E.changed "penalty"
end
local repGap = E.repGap

function E.repMultiplier(questLevel, level)
  if not questLevel or questLevel <= 0 or accountDB.penaltyOff then
    return 1
  end
  local over = level - questLevel - repGap()
  if over <= 0 then
    return 1
  end
  return math.max(MIN_REP_SHARE, 1 - REP_LOSS_PER_LEVEL * over)
end
local repMultiplier = E.repMultiplier

function E.lastFullLevel(questLevel)
  return questLevel + repGap()
end
local lastFullLevel = E.lastFullLevel

function E.blockedByLevel(row)
  if row.status ~= "blocked" then
    return false
  end
  for _, pre in ipairs(row.detail) do
    if quests.requiredLevel(pre) > player.level then
      return true
    end
  end
  return false
end
local blockedByLevel = E.blockedByLevel

function E.evaluate(factionId)
  local zones, totals = {}, { left = 0, leftRep = 0, leftEff = 0, later = 0, laterRep = 0, done = 0, ineligible = 0 }
  for _, entry in ipairs(factionIndex(factionId)) do
    local status, detail = classify(entry.id)
    local zoneId = rollUp(quests.zoneOrSort(entry.id))
    local z = zones[zoneId]
    if not z then
      z = { id = zoneId, name = zoneName(zoneId), left = {}, later = {}, done = 0, ineligible = {}, leftRep = 0, laterRep = 0, minLevel = 999 }
      zones[zoneId] = z
    end
    local row = {
      id = entry.id,
      rep = entry.rep,
      status = status,
      detail = detail,
      level = quests.questLevel(entry.id),
      req = quests.requiredLevel(entry.id),
      zone = zoneId,
    }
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

E.RANKS = {
  { reaction = 4, min = 0, max = 3000 },
  { reaction = 5, min = 3000, max = 9000 },
  { reaction = 6, min = 9000, max = 21000 },
  { reaction = 7, min = 21000, max = EXALTED_STANDING },
}

function E.rankLabel(reaction)
  return _G["FACTION_STANDING_LABEL" .. reaction] or ("Rank " .. reaction)
end

function E.standing(factionId)
  if not (C_Reputation and C_Reputation.GetFactionDataByID) then
    return nil
  end
  local data = C_Reputation.GetFactionDataByID(factionId)
  if not data or not data.currentStanding then
    return nil
  end
  return {
    label = data.reaction and E.rankLabel(data.reaction) or "",
    reaction = data.reaction,
    current = data.currentStanding,
    toExalted = EXALTED_STANDING - data.currentStanding,
    exalted = EXALTED_STANDING,
  }
end

local CAPITALS_BY_SIDE = {
  Alliance = { 72, 47, 54, 69 },
  Horde = { 76, 81, 68, 530 },
}
local SHARED_REP_FRACTION = 0.25
local RUNECLOTH = 14047
local RUNECLOTH_PER_TURN_IN = 20

local function asksForRunecloth(questId)
  local objectives = quests.objectives and quests.objectives(questId)
  for _, item in ipairs(objectives and objectives[3] or {}) do
    if item[1] == RUNECLOTH then
      return true
    end
  end
  return false
end

local function repeatableRuneclothTurnIn(factionId)
  for _, entry in ipairs(factionIndex(factionId)) do
    if quests.specialFlags(entry.id) % 2 == 1 and asksForRunecloth(entry.id) then
      return { questId = entry.id, rep = entry.rep, level = quests.requiredLevel(entry.id) }
    end
  end
  return nil
end

local function sameSideCapitals(factionId)
  local side = UnitFactionGroup and UnitFactionGroup "player"
  for _, id in ipairs(CAPITALS_BY_SIDE[side] or {}) do
    if id == factionId then
      return CAPITALS_BY_SIDE[side]
    end
  end
  return {}
end

local function unlockLevel(status, questId)
  if status == "later" then
    return quests.requiredLevel(questId)
  elseif status == "available" or status == "blocked" or status == "inlog" then
    return player.level
  end
  return nil
end

local function addAt(byLevel, level, rep)
  byLevel[level] = (byLevel[level] or 0) + rep
end

local function directRepByUnlockLevel(factionId)
  local byLevel, total = {}, 0
  for _, z in pairs(evaluate(factionId)) do
    for _, row in ipairs(z.left) do
      addAt(byLevel, player.level, row.rep)
      total = total + row.rep
    end
    for _, row in ipairs(z.later) do
      addAt(byLevel, row.req, row.rep)
      total = total + row.rep
    end
  end
  return byLevel, total
end

local function sharedRepByUnlockLevel(factionId, byLevel)
  local direct = {}
  for _, entry in ipairs(factionIndex(factionId)) do
    direct[entry.id] = true
  end
  local bestOtherCapitalRep = {}
  for _, capital in ipairs(sameSideCapitals(factionId)) do
    if capital ~= factionId then
      for _, entry in ipairs(factionIndex(capital)) do
        if not direct[entry.id] and entry.rep > (bestOtherCapitalRep[entry.id] or 0) then
          bestOtherCapitalRep[entry.id] = entry.rep
        end
      end
    end
  end
  local total = 0
  for questId, rep in pairs(bestOtherCapitalRep) do
    local level = unlockLevel(classify(questId), questId)
    if level then
      addAt(byLevel, level, rep * SHARED_REP_FRACTION)
      total = total + rep * SHARED_REP_FRACTION
    end
  end
  return total
end

function E.prospectus(factionId)
  local standing = E.standing(factionId)
  if not standing then
    return nil
  end
  if standing.toExalted <= 0 then
    return { exalted = true }
  end
  local byLevel, direct = directRepByUnlockLevel(factionId)
  local shared = sharedRepByUnlockLevel(factionId, byLevel)
  local outlook = { needed = standing.toExalted, current = standing.current, direct = direct, shared = shared, available = direct + shared }
  local levels = {}
  for level in pairs(byLevel) do
    levels[#levels + 1] = level
  end
  table.sort(levels)
  local cumulative = 0
  for _, level in ipairs(levels) do
    cumulative = cumulative + byLevel[level]
    if cumulative >= standing.toExalted then
      outlook.level = level
      outlook.now = level <= player.level
      return outlook
    end
  end
  outlook.short = standing.toExalted - outlook.available
  local turnIn = repeatableRuneclothTurnIn(factionId)
  if turnIn then
    outlook.turnIns = math.ceil(outlook.short / turnIn.rep)
    outlook.runecloth = outlook.turnIns * RUNECLOTH_PER_TURN_IN
    outlook.turnInLevel = turnIn.level
    outlook.turnInName = questName(turnIn.questId)
  end
  return outlook
end

function E.isHere(z)
  return normalize(z.name) == normalize(GetZoneText and GetZoneText() or "")
end
local isHere = E.isHere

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
      if row.req <= player.level + E.SOON_WITHIN_LEVELS then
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

local function fmtCoord(n)
  return (string.format("%.1f", n):gsub("%.0$", ""))
end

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

function E.starter(id, homeZone)
  local s = quests.startedBy(id)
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

function E.questInfo(id)
  if not quests.Exists(id) then
    return nil
  end
  local status, detail = classify(id)
  local reps = {}
  for _, pair in ipairs(quests.reputationReward(id) or {}) do
    reps[#reps + 1] = { faction = pair[1], amount = pair[2] }
  end
  local zone = rollUp(quests.zoneOrSort(id))
  return {
    id = id,
    name = questName(id),
    status = status,
    detail = detail,
    level = quests.questLevel(id),
    req = quests.requiredLevel(id),
    zone = zone,
    zoneName = zoneName(zone),
    starter = E.starter(id, zone),
    reps = reps,
    skill = quests.requiredSkill(id),
    minRep = quests.requiredMinRep(id),
  }
end

local function say(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffExalted Expat:|r " .. msg)
end

local function movePenaltySettingFromCharacterToAccount()
  if charDB.fullRepGap == nil and charDB.penaltyOff == nil then
    return
  end
  if accountDB.fullRepGap == nil and accountDB.penaltyOff == nil then
    accountDB.fullRepGap, accountDB.penaltyOff = charDB.fullRepGap, charDB.penaltyOff
  end
  charDB.fullRepGap, charDB.penaltyOff = nil, nil
end

local function changedOnceQuestFlagsUpdate()
  if C_Timer and C_Timer.After then
    C_Timer.After(QUEST_FLAG_DELAY_SECONDS, function()
      E.changed "quest"
    end)
  else
    E.changed "quest"
  end
end

local events = CreateFrame "Frame"
events:RegisterEvent "ADDON_LOADED"
events:RegisterEvent "PLAYER_LOGIN"
events:RegisterEvent "PLAYER_LEVEL_UP"
events:RegisterEvent "QUEST_TURNED_IN"
events:RegisterEvent "QUEST_ACCEPTED"
events:RegisterEvent "QUEST_REMOVED"
events:RegisterEvent "ZONE_CHANGED_NEW_AREA"
events:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    ExaltedExpatCharDB = ExaltedExpatCharDB or {}
    charDB = ExaltedExpatCharDB
    ExaltedExpatDB = ExaltedExpatDB or {}
    accountDB = ExaltedExpatDB
    movePenaltySettingFromCharacterToAccount()
    charDB.skip = charDB.skip or {}
  elseif event == "PLAYER_LOGIN" then
    questie = LibQuestieDB
    if not questie then
      say "QuestieDB isn't loaded."
      return
    end
    local ok, message = questie.RequireContract(REQUIRED_CONTRACT)
    if not ok then
      say("QuestieDB is too old: " .. tostring(message))
      return
    end
    quests = questie.Quest
    loadFactions()
    loadZoneParents()
    loadPlayer()
    if not player.raceMask then
      say("QuestieDB doesn't know race ID " .. tostring(player.raceId) .. "; race filtering is off.")
    end
    E.changed "login"
  elseif not quests then
    return
  elseif event == "PLAYER_LEVEL_UP" then
    player.level = tonumber(arg1) or UnitLevel "player"
    E.changed "level"
  elseif event == "ZONE_CHANGED_NEW_AREA" then
    E.changed "zone"
  else
    changedOnceQuestFlagsUpdate()
  end
end)
