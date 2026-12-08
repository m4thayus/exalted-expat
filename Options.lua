-- SPDX-License-Identifier: GPL-3.0-or-later

local _, ns = ...
local E = ns.E

local Options = {}
ns.Options = Options

local CAPITAL_FACTIONS = { 72, 47, 54, 69, 76, 81, 68, 530 }
local MAX_REP_GAP = 10

local category

local function hasSettingsApi()
  return Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting and Settings.RegisterAddOnCategory
end

local function proxy(key, varType, name, default, get, set)
  return Settings.RegisterProxySetting(category, "EXALTED_EXPAT_" .. key, varType, name, default, get, set)
end

local function factionChoices()
  local container = Settings.CreateControlTextContainer()
  local tracked = E.charDB().faction
  local listed = false
  for _, id in ipairs(CAPITAL_FACTIONS) do
    container:Add(id, E.factionDisplayName(id))
    listed = listed or id == tracked
  end
  if tracked and not listed then
    container:Add(tracked, E.factionDisplayName(tracked))
  end
  return container:GetData()
end

local function addFactionDropdown()
  local createDropdown = Settings.CreateDropdown or Settings.CreateDropDown
  if not (createDropdown and Settings.CreateControlTextContainer) then
    return
  end
  local setting = proxy("FACTION", Settings.VarType.Number, "Tracked faction", CAPITAL_FACTIONS[1], function()
    return E.charDB().faction or CAPITAL_FACTIONS[1]
  end, function(id)
    E.setFaction(id)
  end)
  createDropdown(category, setting, factionChoices, "The faction whose reputation quests this character tracks.")
end

local function addCheckbox(key, name, default, get, set, tooltip)
  local createCheckbox = Settings.CreateCheckbox or Settings.CreateCheckBox
  createCheckbox(category, proxy(key, Settings.VarType.Boolean, name, default, get, set), tooltip)
end

local function addRepGapSlider()
  if not (Settings.CreateSlider and Settings.CreateSliderOptions) then
    return
  end
  local setting = proxy("REP_GAP", Settings.VarType.Number, "Full rep up to this many levels over a quest", 5, E.repGap, E.setRepGap)
  local options = Settings.CreateSliderOptions(0, MAX_REP_GAP, 1)
  if MinimalSliderWithSteppersMixin and options.SetLabelFormatter then
    options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
  end
  Settings.CreateSlider(category, setting, options, "Classic's rule is 5. Each level past it costs 20% of a quest's rep, down to 10%.")
end

local function register()
  category = Settings.RegisterVerticalLayoutCategory "Exalted Expat"
  addFactionDropdown()
  addCheckbox("COORDS", "Show quest-giver coordinates", true, E.showCoords, E.setCoords, "Adds where each quest starts to the lists, as map coordinates.")
  addCheckbox(
    "MINIMAP",
    "Show minimap button",
    true,
    ns.MinimapButton.isShown,
    ns.MinimapButton.setShown,
    "Left-click opens the window, right-click opens these settings. Drag it around the minimap."
  )
  addCheckbox("PENALTY", "Reduce rep for out-leveled quests", true, function()
    return not E.penaltyOff()
  end, function(on)
    E.setPenaltyOff(not on)
  end, "Estimates rep with Classic's out-level rule. Forever may give full rep regardless of level.")
  addRepGapSlider()
  Settings.RegisterAddOnCategory(category)
end

function Options.Open()
  if not (category and Settings.OpenToCategory) then
    return false
  end
  Settings.OpenToCategory(category:GetID())
  return true
end

E.onChange(function(reason)
  if reason == "login" and not category and hasSettingsApi() then
    register()
  end
end)
