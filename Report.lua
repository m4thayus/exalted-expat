-- SPDX-License-Identifier: GPL-3.0-or-later

local _, ns = ...
local E = ns.E
local fmtRep = E.fmtRep

local Report = {}
ns.Report = Report

local FRAME_NAME = "ExaltedExpatReportFrame"
local WIDTH, HEIGHT = 560, 480
local SEPARATOR = " · "

local window
local reportText = ""

local function signed(n)
  return (n >= 0 and "+" or "") .. fmtRep(n)
end

local function repText(row)
  local counted = signed(row.counted)
  if row.shared then
    return string.format("%s (shared, %s)", counted, fmtRep(row.shared))
  elseif row.listed ~= row.counted then
    return string.format("%s (listed %s)", counted, fmtRep(row.listed))
  end
  return counted
end

local function startText(r)
  if not r.start then
    return string.format("unknown for %s, implied %s", r.raceName or "your race", r.impliedStart and fmtRep(r.impliedStart) or "?")
  end
  return string.format("%s (%s)", fmtRep(r.start), r.startSource == "set" and "set with /expat audit start" or ((r.raceName or "race") .. ", from Wowcalc"))
end

local function summaryLines(r)
  local lines = {
    "Exalted Expat audit: " .. r.factionName,
    string.format("Character: %s, level %s", r.raceName or "?", tostring(r.level or "?")),
  }
  if r.savedAt then
    lines[#lines + 1] = "Saved: " .. r.savedAt
  end
  lines[#lines + 1] = "Starting rep: " .. startText(r)
  lines[#lines + 1] = string.format("Completed quests: %d, %s after rounding", r.quests, signed(r.earned))
  if r.expected then
    lines[#lines + 1] = "Expected standing: " .. fmtRep(r.expected)
  end
  if r.actual then
    lines[#lines + 1] = "Actual standing: " .. fmtRep(r.actual)
  end
  if r.difference then
    lines[#lines + 1] = "Difference: " .. signed(r.difference)
  end
  return lines
end

local function questLines(r)
  local lines = { "", "Quests (ID, level, zone, name, rep counted)" }
  for _, row in ipairs(r.rows) do
    lines[#lines + 1] = table.concat({ row.id, "level " .. row.level, row.zone, row.name, repText(row) }, SEPARATOR)
  end
  return lines
end

local function mismatchLines(checks)
  if not checks then
    return {}
  end
  local lines = { "", string.format("Turn-in checks: %d matched, %d off", checks.matched, checks.off) }
  for _, m in ipairs(checks.mismatches) do
    local parts = {}
    for _, f in ipairs(m.factions) do
      parts[#parts + 1] = string.format("%s %s, expected %s", E.factionDisplayName(f.faction), signed(f.got), signed(f.expected))
    end
    lines[#lines + 1] = table.concat({ m.id, E.questName(m.id), table.concat(parts, ", ") }, SEPARATOR)
  end
  return lines
end

function Report.Text(r)
  local lines = summaryLines(r)
  for _, list in ipairs { questLines(r), mismatchLines(E.charDB().repChecks) } do
    for _, line in ipairs(list) do
      lines[#lines + 1] = line
    end
  end
  return table.concat(lines, "\n")
end

local function keepReadOnly(editBox, userInput)
  if userInput then
    editBox:SetText(reportText)
    editBox:HighlightText()
  end
end

local function selectAll()
  window.Text:SetFocus()
  window.Text:HighlightText()
end

local function buildText()
  local scroll = CreateFrame("ScrollFrame", nil, window.Inset, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", window.Inset, "TOPLEFT", 8, -8)
  scroll:SetPoint("BOTTOMRIGHT", window.Inset, "BOTTOMRIGHT", -28, 8)
  local text = CreateFrame("EditBox", nil, scroll)
  text:SetMultiLine(true)
  text:SetAutoFocus(false)
  text:SetFontObject(ChatFontNormal)
  text:SetWidth(WIDTH - 60)
  text:SetScript("OnEscapePressed", text.ClearFocus)
  text:SetScript("OnTextChanged", keepReadOnly)
  scroll:SetScrollChild(text)
  window.Text = text
end

local function buildSelectAllButton()
  local button = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
  button:SetSize(100, 22)
  button:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -8, 3)
  button:SetText "Select all"
  button:SetScript("OnClick", selectAll)
  window.SelectAll = button
  local hint = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 12, 9)
  hint:SetText "Select all, then Ctrl+C to copy. Saved to disk on /reload or logout."
end

local function build()
  window = CreateFrame("Frame", FRAME_NAME, UIParent, "ButtonFrameTemplate")
  window:SetSize(WIDTH, HEIGHT)
  window:SetPoint "CENTER"
  window:SetToplevel(true)
  window:SetClampedToScreen(true)
  window:SetMovable(true)
  window:EnableMouse(true)
  window:RegisterForDrag "LeftButton"
  window:SetScript("OnDragStart", window.StartMoving)
  window:SetScript("OnDragStop", window.StopMovingOrSizing)
  if window.SetTitle then
    window:SetTitle "Exalted Expat audit"
  end
  if ButtonFrameTemplate_HidePortrait then
    ButtonFrameTemplate_HidePortrait(window)
  end
  tinsert(UISpecialFrames, FRAME_NAME)
  buildText()
  buildSelectAllButton()
  window:Hide()
end

function Report.Show(report)
  if not window then
    build()
  end
  reportText = Report.Text(report)
  window.Text:SetText(reportText)
  window:Show()
end
