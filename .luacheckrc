local questiedb = { "LibQuestieDB", "NpcDB", "ObjectDB", "ItemDB" }

local client = {
  "ButtonFrameTemplate_HidePortrait",
  "C_Map",
  "C_QuestLog",
  "C_Reputation",
  "C_Timer",
  "ChatFontNormal",
  "CreateDataProvider",
  "CreateFrame",
  "CreateScrollBoxListLinearView",
  "date",
  "DEFAULT_CHAT_FRAME",
  "FACTION_BAR_COLORS",
  "GameTooltip",
  "GetQuestDifficultyColor",
  "GetQuestID",
  "GetZoneText",
  "LibStub",
  "MenuUtil",
  "MinimalSliderWithSteppersMixin",
  "PanelTemplates_SetNumTabs",
  "PanelTemplates_SetTab",
  "PanelTemplates_TabResize",
  "ScrollBoxConstants",
  "ScrollUtil",
  "Settings",
  "tinsert",
  "UIParent",
  "UnitClass",
  "UnitFactionGroup",
  "UnitLevel",
  "UnitRace",
}

std = "lua51"
max_line_length = 160
exclude_files = { ".cache/", "libs/" }

globals = {
  "ExaltedExpatDB",
  "ExaltedExpatCharDB",
  "SlashCmdList",
  "SLASH_EXALTEDEXPAT1",
  "SLASH_EXALTEDEXPAT2",
  "UISpecialFrames",
  "ExaltedExpat_OnAddonCompartmentClick",
  "ExaltedExpat_OnAddonCompartmentEnter",
  "ExaltedExpat_OnAddonCompartmentLeave",
}

read_globals = {}
for _, list in ipairs { questiedb, client } do
  for _, name in ipairs(list) do
    table.insert(read_globals, name)
  end
end

local client_stand_ins = { "111", "112", "113", "121", "122", "131", "142", "143" }
files["tools/"] = { ignore = client_stand_ins }
