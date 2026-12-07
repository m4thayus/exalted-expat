-- Offline smoke test: loads QuestieDB (Forever, Source mode) in QuestieDB's own emulator,
-- stubs the handful of WoW APIs Exalted Expat uses, and runs the slash commands.
-- Run from the QuestieDB repo root:
--   lua <path>/emulator_test.lua <path-to-ExaltedExpat> <completed-ids-file> [level]
local addonDir, completedFile, level = arg[1], arg[2], tonumber(arg[3] or 13)
local client = dofile("emulator/client.lua")
local emulator = dofile("emulator/metadata.lua")
local config = dofile("src/config.lua")
client.reset()
client.install({ expansion = "Forever", gameType = "camelot" })
emulator.loadAddon("QuestieDB.toc", config.addonName)
assert(LibQuestieDB and QuestDB, "QuestieDB did not load")

local completed = {}
for line in io.lines(completedFile) do
  local id = tonumber(line:match("^(%d+)"))
  if id then completed[id] = true end
end

local lines = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) lines[#lines + 1] = (m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end }
C_QuestLog = { IsQuestFlaggedCompleted = function(id) return completed[id] == true end,
               GetLogIndexForQuestID = function() return nil end }
local areaNames = { [141] = "Teldrassil", [1657] = "Darnassus", [148] = "Darkshore", [331] = "Ashenvale" }
C_Map = { GetAreaInfo = function(id) return areaNames[id] end }
C_Reputation = { GetFactionDataByID = function(id)
  return { name = id == 69 and "Darnassus" or nil, currentStanding = 5260, reaction = 5 } end }
FACTION_STANDING_LABEL5 = "Friendly"
UnitRace = function() return "Skyborne", "Skyborne", 95 end
UnitClass = function() return "Hunter", "HUNTER", 3 end
UnitLevel = function() return level end
GetZoneText = function() return "Teldrassil" end
SlashCmdList = {}
local handlers = {}
CreateFrame = function()
  return { RegisterEvent = function() end, SetScript = function(_, _, f) handlers[#handlers + 1] = f end }
end
if not loadstring then loadstring = load end

local ns = {}
for _, file in ipairs({ "Blacklist.lua", "ExaltedExpat.lua" }) do
  assert(loadfile(addonDir .. "/" .. file))("ExaltedExpat", ns)
end
handlers[1](nil, "ADDON_LOADED", "ExaltedExpat")
handlers[1](nil, "PLAYER_LOGIN")

local function run(cmd)
  lines = {}
  SlashCmdList.EXALTEDEXPAT(cmd)
  print("> /expat " .. cmd)
  for _, l in ipairs(lines) do print(l) end
  print()
end

run("")
run("faction darn")
run("")
run("teldrassil all")
run("darkshore")
run("quest 6344")
run("quest 934")
run("skip 938")
run("skips")
run("darnassus")
run("here")
run("faction storm")
run("faction")
