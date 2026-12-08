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
C_Reputation = {
  GetFactionDataByID = function(id)
    return { name = id == 69 and "Darnassus" or nil, currentStanding = reputation, reaction = 5 }
  end,
}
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

local ns = {}
local function loadAddonFilesInTocOrder()
  for line in io.lines(addonDir .. "/ExaltedExpat.toc") do
    local file = line:match "^%s*([^#%s][^%s]*%.lua)%s*$"
    if file then
      assert(loadfile(addonDir .. "/" .. file))("ExaltedExpat", ns)
    end
  end
end
loadAddonFilesInTocOrder()
local characterPenaltySetting = { fullRepGap = 4 }
ExaltedExpatCharDB = characterPenaltySetting
handlers[1](nil, "ADDON_LOADED", "ExaltedExpat")
assert(ExaltedExpatDB.fullRepGap == 4 and ExaltedExpatCharDB.fullRepGap == nil, "a per-character penalty gap must move to the account")
ExaltedExpatDB.fullRepGap = nil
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
run "penalty"
run "penalty on"
level, zoneText = 22, "Darkshore"
run "next 3"
run "darkshore"
run "penalty 3"
assert(ExaltedExpatDB.fullRepGap == 3 and ExaltedExpatCharDB.fullRepGap == nil, "penalty not account-wide")
run "next 3"
run "penalty off"
run "next 3"
run "penalty reset"
run "penalty bogus"
run "penalty on"
level, zoneText = 18, "Ashenvale"
run "expiring"
run "expiring 6"
level, zoneText = 13, "Teldrassil"
run "expiring"
run "penalty off"
run "expiring"
run "penalty reset"
level = 60
run "expiring"
level = 13
reputation = 30000
run ""
reputation = 42000
run ""
reputation = 5260
run "faction storm"
run "faction"

dofile(addonDir .. "/tools/ui_smoke.lua")(ns, run)
