-- SPDX-License-Identifier: GPL-3.0-or-later

local _, ns = ...
local E = ns.E

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local DEFAULT_ANGLE = 225
local RIM_OFFSET = 10
local FADE_OUT_DELAY_SECONDS = 1
local FADE_OUT_SECONDS = 0.2

local button
local fadeOut
local dragging = false

local function settings()
  local accountDB = E.accountDB()
  accountDB.minimap = accountDB.minimap or {}
  return accountDB.minimap
end

local function placeAtAngle(degrees)
  local radius = Minimap:GetWidth() / 2 + RIM_OFFSET
  local radians = math.rad(degrees)
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", radius * math.cos(radians), radius * math.sin(radians))
end

local function cursorAngle()
  local scale = Minimap:GetEffectiveScale()
  local cursorX, cursorY = GetCursorPosition()
  local centerX, centerY = Minimap:GetCenter()
  return math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX))
end

local function followCursor()
  settings().angle = cursorAngle()
  placeAtAngle(settings().angle)
end

local function buildFadeOut()
  fadeOut = button:CreateAnimationGroup()
  local alpha = fadeOut:CreateAnimation "Alpha"
  alpha:SetFromAlpha(1)
  alpha:SetToAlpha(0)
  alpha:SetStartDelay(FADE_OUT_DELAY_SECONDS)
  alpha:SetDuration(FADE_OUT_SECONDS)
  fadeOut:SetToFinalAlpha(true)
end

local function showWithMinimapControls()
  fadeOut:Stop()
  button:SetAlpha(1)
end

local function hideWithMinimapControls()
  if dragging or Minimap:IsMouseOver() or button:IsMouseOver() then
    return
  end
  fadeOut:Play()
end

local function build()
  button = CreateFrame("Button", "ExaltedExpatMinimapButton", Minimap)
  button:SetSize(31, 31)
  button:SetFrameStrata "MEDIUM"
  button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag "LeftButton"
  button:SetHighlightTexture "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"

  local background = button:CreateTexture(nil, "BACKGROUND")
  background:SetSize(20, 20)
  background:SetTexture "Interface\\Minimap\\UI-Minimap-Background"
  background:SetPoint("TOPLEFT", 7, -5)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetSize(17, 17)
  icon:SetTexture(ns.UI.ICON)
  icon:SetPoint("TOPLEFT", 7, -6)
  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture "Interface\\Minimap\\MiniMap-TrackingBorder"
  border:SetPoint "TOPLEFT"

  button:SetScript("OnClick", function(_, mouseButton)
    if mouseButton == "RightButton" and ns.Options then
      ns.Options.Open()
    else
      ns.UI.Toggle()
    end
  end)
  button:SetScript("OnDragStart", function(self)
    dragging = true
    self:SetScript("OnUpdate", followCursor)
  end)
  button:SetScript("OnDragStop", function(self)
    dragging = false
    self:SetScript("OnUpdate", nil)
    hideWithMinimapControls()
  end)
  button:SetScript("OnEnter", function(self)
    showWithMinimapControls()
    ns.UI.ShowLauncherTooltip(self, "ANCHOR_LEFT")
  end)
  button:SetScript("OnLeave", function()
    GameTooltip:Hide()
    hideWithMinimapControls()
  end)
  Minimap:HookScript("OnEnter", showWithMinimapControls)
  Minimap:HookScript("OnLeave", hideWithMinimapControls)
  buildFadeOut()
  button:SetAlpha(0)
  placeAtAngle(settings().angle or DEFAULT_ANGLE)
end

function MinimapButton.isShown()
  return not settings().hide
end

function MinimapButton.setShown(shown)
  settings().hide = not shown or nil
  if shown and not button then
    build()
  end
  if button then
    button:SetShown(shown)
  end
end

E.onChange(function(reason)
  if reason == "login" and Minimap and MinimapButton.isShown() then
    build()
  end
end)
