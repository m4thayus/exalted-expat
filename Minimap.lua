-- SPDX-License-Identifier: GPL-3.0-or-later

local _, ns = ...
local E = ns.E

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local NAME = "ExaltedExpat"

local registered = false

local function icon()
  return LibStub("LibDBIcon-1.0", true)
end

local function adoptHandBuiltButtonAngle(minimap)
  if minimap.angle then
    minimap.minimapPos = minimap.minimapPos or minimap.angle
    minimap.angle = nil
  end
end

local function settings()
  local accountDB = E.accountDB()
  accountDB.minimap = accountDB.minimap or {}
  adoptHandBuiltButtonAngle(accountDB.minimap)
  return accountDB.minimap
end

local function register()
  local dbIcon, broker = icon(), LibStub("LibDataBroker-1.1", true)
  if registered or not dbIcon or not broker then
    return
  end
  local launcher = broker:NewDataObject(NAME, {
    type = "launcher",
    text = "Exalted Expat",
    icon = ns.UI.ICON,
    OnClick = function(_, mouseButton)
      if mouseButton == "RightButton" and ns.Options then
        ns.Options.Open()
      else
        ns.UI.Toggle()
      end
    end,
    OnEnter = function(owner)
      ns.UI.ShowLauncherTooltip(owner, "ANCHOR_LEFT")
    end,
    OnLeave = function()
      GameTooltip:Hide()
    end,
  })
  dbIcon:Register(NAME, launcher, settings())
  registered = true
end

function MinimapButton.isShown()
  return not settings().hide
end

function MinimapButton.setShown(shown)
  settings().hide = not shown or nil
  local dbIcon = icon()
  if not registered or not dbIcon then
    return
  end
  if shown then
    dbIcon:Show(NAME)
  else
    dbIcon:Hide(NAME)
  end
end

E.onChange(function(reason)
  if reason == "login" then
    register()
  end
end)
