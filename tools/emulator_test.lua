local addonDir, completedFile, level = arg[1], arg[2], tonumber(arg[3] or 13)
assert(addonDir and completedFile, "usage (from a QuestieDB checkout): lua emulator_test.lua <addon-dir> <completed-ids-file> [level]")
local client = dofile "emulator/client.lua"
local emulator = dofile "emulator/metadata.lua"
local config = dofile "src/config.lua"
client.reset()
client.install { expansion = "Forever", gameType = "forever" }
emulator.loadAddon("QuestieDB.toc", config.addonName)
assert(LibQuestieDB and QuestDB, "QuestieDB did not load")

local completed = {}
for line in io.lines(completedFile) do
  local id = tonumber(line:match "^(%d+)")
  if id then
    completed[id] = true
  end
end

local lines = {}
DEFAULT_CHAT_FRAME = {
  AddMessage = function(_, m)
    lines[#lines + 1] = (m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
  end,
}
C_QuestLog = {
  IsQuestFlaggedCompleted = function(id)
    return completed[id] == true
  end,
  GetLogIndexForQuestID = function()
    return nil
  end,
}
local areaNames = {
  [1] = "Dun Morogh",
  [11] = "Wetlands",
  [12] = "Elwynn Forest",
  [15] = "Dustwallow Marsh",
  [16] = "Azshara",
  [17] = "The Barrens",
  [28] = "Western Plaguelands",
  [33] = "Stranglethorn Vale",
  [36] = "Alterac Mountains",
  [38] = "Loch Modan",
  [9] = "Northshire Valley",
  [44] = "Redridge Mountains",
  [46] = "Burning Steppes",
  [51] = "Searing Gorge",
  [141] = "Teldrassil",
  [148] = "Darkshore",
  [331] = "Ashenvale",
  [357] = "Feralas",
  [361] = "Felwood",
  [400] = "Thousand Needles",
  [405] = "Desolace",
  [406] = "Stonetalon Mountains",
  [440] = "Tanaris",
  [618] = "Winterspring",
  [1519] = "Stormwind City",
  [719] = "Blackfathom Deeps",
  [1537] = "Ironforge",
  [1657] = "Darnassus",
}
C_Map = {
  GetAreaInfo = function(id)
    return areaNames[id]
  end,
}
local reputation = 5260
local standings = {}
C_Reputation = {
  GetFactionDataByID = function(id)
    return { name = id == 69 and "Darnassus" or nil, currentStanding = standings[id] or reputation, reaction = 5 }
  end,
}
local questOnScreen
GetQuestID = function()
  return questOnScreen
end
FACTION_STANDING_LABEL4 = "Neutral"
FACTION_STANDING_LABEL5 = "Friendly"
FACTION_STANDING_LABEL6 = "Honored"
FACTION_STANDING_LABEL7 = "Revered"
FACTION_STANDING_LABEL8 = "Exalted"
UnitRace = function()
  return "Skyborne", "Skyborne", 95
end
UnitClass = function()
  return "Hunter", "HUNTER", 3
end
UnitLevel = function()
  return level
end
local zoneText = "Teldrassil"
GetZoneText = function()
  return zoneText
end
SlashCmdList = {}
local handlers = {}
CreateFrame = function()
  return {
    RegisterEvent = function() end,
    SetScript = function(_, _, f)
      handlers[#handlers + 1] = f
    end,
  }
end
if not loadstring then
  loadstring = load
end

function LibStub() end

local ns = {}
local function isVendoredLibrary(file)
  return file:match "^libs\\" ~= nil
end

local function loadAddonFilesInTocOrder()
  for line in io.lines(addonDir .. "/ExaltedExpat.toc") do
    local file = line:match "^%s*([^#%s][^%s]*%.lua)%s*$"
    if file and not isVendoredLibrary(file) then
      assert(loadfile(addonDir .. "/" .. file))("ExaltedExpat", ns)
    end
  end
end
loadAddonFilesInTocOrder()
ExaltedExpatCharDB = { fullRepGap = 4, penaltyOff = true }
ExaltedExpatDB = { classicPenalty = true, fullRepGap = 3, minimap = { angle = 90 } }
handlers[1](nil, "ADDON_LOADED", "ExaltedExpat")
for _, saved in ipairs { ExaltedExpatCharDB, ExaltedExpatDB } do
  assert(saved.fullRepGap == nil and saved.penaltyOff == nil and saved.classicPenalty == nil, "out-level settings must be dropped on load")
end
handlers[1](nil, "PLAYER_LOGIN")

local function run(cmd)
  lines = {}
  SlashCmdList.EXALTEDEXPAT(cmd)
  print("> /expat " .. cmd)
  for _, l in ipairs(lines) do
    print(l)
  end
  print()
end

run ""
run "faction darn"
run ""
run "teldrassil all"
run "darkshore"
run "quest 953"
run "coords"
run "quest 953"
run "coords bogus"
run "coords on"
run "quest 6344"
run "quest 934"
run "skip 938"
run "skips"
run "darnassus"
run "here"
run "next"
level, zoneText = 22, "Darkshore"
run "next 3"
run "darkshore"
run "penalty"
run "expiring"
level, zoneText = 13, "Teldrassil"
reputation = 30000
run ""
reputation = 42000
run ""
reputation = 5260
run "faction storm"
run "faction"
run "faction darn"
run "redridge"
run "quest 125"
run "quest 2040"
run "quest 109"
run "northshire"
run "faction storm"
run "redridge"

local function turnIn(id, gains, label, rewardWindowSeen)
  lines = {}
  questOnScreen = id
  if rewardWindowSeen ~= false then
    handlers[1](nil, "QUEST_COMPLETE")
  end
  for factionId, gain in pairs(gains) do
    standings[factionId] = (standings[factionId] or reputation) + gain
  end
  handlers[1](nil, "QUEST_TURNED_IN", id)
  print("> turn in " .. id .. ": " .. label)
  for _, l in ipairs(lines) do
    print(l)
  end
  print()
  standings, questOnScreen = {}, nil
end

run "faction darn"
run "audit"
run "audit start 1000"
run "audit"
run "audit start reset"
local saved = ExaltedExpatCharDB.auditReport
print(
  string.format(
    "> saved report: %s, %d quests, first %d %s (%s, counted %d)",
    saved.factionName,
    #saved.rows,
    saved.rows[1].id,
    saved.rows[1].name,
    saved.rows[1].zone,
    saved.rows[1].counted
  )
)
print()
run "audit start lots"
turnIn(121, { [69] = 6, [72] = 25, [47] = 6, [54] = 6 }, "every city paid what the addon expects")
turnIn(93, { [72] = 50, [69] = 12, [47] = 13, [54] = 12 }, "a 12.5 share shows as 12 or 13")
turnIn(2040, { [72] = 100, [54] = 125, [47] = 25, [69] = 25 }, "two named cities, only the first shares")
turnIn(109, { [72] = 75 }, "level 10 quest, no shares expected")
turnIn(244, { [72] = 25 }, "only Stormwind paid")
turnIn(244, { [72] = 25 }, "no reward window before the turn-in", false)
turnIn(7, { [72] = 100 }, "level 2 quest, no shares expected")
run "check off"
turnIn(244, { [72] = 25 }, "checks off")
run "check"
run "audit"
reputation = 3000
run "audit"
reputation = 5260
run "faction storm"

local function enterZone(name)
  zoneText = name
end
dofile(addonDir .. "/tools/ui_smoke.lua")(ns, run, enterZone)
