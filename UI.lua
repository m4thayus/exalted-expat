-- SPDX-License-Identifier: GPL-3.0-or-later

local _, ns = ...
local E = ns.E
local fmtRep = E.fmtRep

local UI = {}
ns.UI = UI

local FRAME_NAME = "ExaltedExpatFrame"
local ICON = "Interface\\Icons\\INV_Misc_Map_01"
UI.ICON = ICON
local ROW_HEIGHT, HEADER_HEIGHT, NOTE_HEIGHT, OUTLOOK_HEIGHT = 38, 26, 34, 62
local RANK_GAP = 2
local PROJECTED_ALPHA = 0.7
local PROJECTED_WHITE_MIX = 0.5

local DIM = "|cff888888"
local WARN = "|cffffaa33"
local OK = "|cff55dd55"
local GOLD = "|cffffd100"

local TAB_NEXT, TAB_ZONE = 1, 2

local window
local state = { tab = TAB_NEXT, zoneId = nil, dirty = true }

local function difficultyColor(level)
  if GetQuestDifficultyColor and level and level > 0 then
    local c = GetQuestDifficultyColor(level)
    if c then
      return c.r, c.g, c.b
    end
  end
  return 1, 0.82, 0
end

local function plural(n, word)
  return n .. " " .. word .. (n == 1 and "" or "s")
end

local function starterLine(id, homeZone)
  local s = E.starter(id, homeZone)
  local text = s.name
  if s.kind == "object" then
    text = text .. " (object)"
  elseif s.kind == "item" then
    text = text .. " (item drop)"
  end
  if E.showCoords() and s.coords then
    text = text .. "  " .. DIM .. E.coordsText(s.coords) .. "|r"
  end
  return text
end

local function prereqNames(ids)
  local names = {}
  for _, pre in ipairs(ids) do
    names[#names + 1] = E.questName(pre)
  end
  return table.concat(names, ", ")
end

local function showQuestTooltip(owner, row)
  local info = E.questInfo(row.id)
  if not info then
    return
  end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(info.name, difficultyColor(info.level))
  GameTooltip:AddLine(string.format("Level %d, requires %d  (ID %d)", info.level, info.req, info.id), 1, 1, 1)
  local s = info.starter
  if s then
    local where = (E.showCoords() and s.coords) and (" (" .. E.coordsText(s.coords) .. ")") or ""
    GameTooltip:AddLine("Starts with " .. s.name .. where, 0.8, 0.8, 0.8, true)
  end
  for _, r in ipairs(info.reps) do
    GameTooltip:AddDoubleLine(E.factionDisplayName(r.faction), (r.amount > 0 and "+" or "") .. fmtRep(r.amount), 0.8, 0.8, 0.8, 1, 0.82, 0)
  end
  if row.mult and row.mult < 1 then
    GameTooltip:AddLine(
      string.format("Out-leveled: +%s at your level (%d%%)", fmtRep(row.rep * row.mult), math.floor(row.mult * 100 + 0.5)),
      1,
      0.67,
      0.2,
      true
    )
  end
  if info.status == "blocked" and type(info.detail) == "table" then
    GameTooltip:AddLine("Needs: " .. prereqNames(info.detail), 1, 0.67, 0.2, true)
  elseif info.status == "later" then
    GameTooltip:AddLine("Unlocks at level " .. info.req, 0.6, 0.6, 0.6)
  elseif info.status == "inlog" then
    GameTooltip:AddLine("In your quest log", 0.33, 0.87, 0.33)
  end
  if info.skill then
    GameTooltip:AddLine(string.format("Needs profession skill %d at %d", info.skill[1], info.skill[2]), 1, 0.67, 0.2)
  end
  GameTooltip:AddLine " "
  GameTooltip:AddLine("Right-click for options", 0.5, 0.5, 0.5)
  GameTooltip:Show()
end

local function showZoneTooltip(owner, e)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(e.z.name)
  if e.n > 0 then
    GameTooltip:AddLine(string.format("+%s from %s you can do now", fmtRep(e.now), plural(e.n, "quest")), 1, 1, 1)
  end
  if e.soonN > 0 then
    GameTooltip:AddLine(string.format("+%s more within %d levels", fmtRep(e.soon), E.SOON_WITHIN_LEVELS), 0.6, 0.6, 0.6)
  end
  if e.reduced > 0 then
    GameTooltip:AddLine(plural(e.reduced, "quest") .. " already reduced for your level", 1, 0.67, 0.2)
  end
  GameTooltip:AddLine " "
  GameTooltip:AddLine("Click to see the quests", 0.5, 0.5, 0.5)
  GameTooltip:Show()
end

local function questMenu(owner, row)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then
    return
  end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(E.questName(row.id))
    root:CreateButton("Skip this quest", function()
      E.setSkip(row.id, true)
    end)
    root:CreateButton("Print details to chat", function()
      ns.handle("quest " .. row.id)
    end)
  end)
end

local function rowOnClick(self, button)
  local data = self.data
  if not data then
    return
  end
  if data.kind == "zone" then
    state.zoneId = data.entry.z.id
    UI.SelectTab(TAB_ZONE)
  elseif data.kind == "quest" and button == "RightButton" then
    questMenu(self, data.row)
  end
end

local function rowOnEnter(self)
  local data = self.data
  if not data then
    return
  end
  if data.kind == "quest" then
    showQuestTooltip(self, data.row)
  elseif data.kind == "zone" then
    showZoneTooltip(self, data.entry)
  end
end

local function rowOnLeave()
  GameTooltip:Hide()
end

local function initRow(button, data)
  if not button.built then
    button.Title = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    button.Title:SetPoint("TOPLEFT", 8, -4)
    button.Title:SetPoint("RIGHT", -70, 0)
    button.Title:SetJustifyH "LEFT"
    button.Title:SetWordWrap(false)
    button.Sub = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.Sub:SetPoint("TOPLEFT", button.Title, "BOTTOMLEFT", 0, -3)
    button.Sub:SetPoint("RIGHT", -8, 0)
    button.Sub:SetJustifyH "LEFT"
    button.Sub:SetWordWrap(false)
    button.Value = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    button.Value:SetPoint("TOPRIGHT", -8, -4)
    button.Value:SetJustifyH "RIGHT"
    local hl = button:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture "Interface\\QuestFrame\\UI-QuestTitleHighlight"
    hl:SetBlendMode "ADD"
    hl:SetAllPoints()
    hl:SetAlpha(0.5)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", rowOnClick)
    button:SetScript("OnEnter", rowOnEnter)
    button:SetScript("OnLeave", rowOnLeave)
    button.built = true
  end
  button.data = data
  button:EnableMouse(data.kind == "quest" or data.kind == "zone")
  button.Value:SetText ""
  button.Sub:SetText ""
  button.Title:SetTextColor(1, 0.82, 0)
  button.Title:SetFontObject(data.kind == "header" and "GameFontHighlight" or "GameFontNormal")
  button.Sub:SetWordWrap(data.kind == "note")

  if data.kind == "header" then
    button.Title:SetText(data.text)
    button.Title:SetTextColor(1, 1, 1)
    if data.value then
      button.Value:SetText(data.value)
    end
  elseif data.kind == "note" then
    button.Title:SetText ""
    button.Sub:SetText(data.text)
  elseif data.kind == "zone" then
    local e = data.entry
    local here = E.isHere(e.z) and ("  " .. OK .. "you're here|r") or ""
    button.Title:SetText(data.rank .. ". " .. e.z.name .. here)
    button.Value:SetText(GOLD .. "+" .. fmtRep(e.now) .. "|r")
    local parts = {}
    if e.n > 0 then
      local range = e.hi > 0 and (e.lo == e.hi and (", level " .. e.lo) or string.format(", levels %d-%d", e.lo, e.hi)) or ""
      parts[#parts + 1] = plural(e.n, "quest") .. range
    end
    if e.soonN > 0 then
      parts[#parts + 1] = DIM .. "+" .. fmtRep(e.soon) .. " within " .. E.SOON_WITHIN_LEVELS .. " levels|r"
    end
    if e.reduced > 0 then
      parts[#parts + 1] = WARN .. e.reduced .. " reduced|r"
    end
    button.Sub:SetText(table.concat(parts, "  ·  "))
  elseif data.kind == "quest" then
    local row = data.row
    button.Title:SetText(string.format("[%d] %s", row.level, E.questName(row.id)))
    if data.later then
      button.Title:SetTextColor(0.6, 0.6, 0.6)
      button.Value:SetText(DIM .. "+" .. fmtRep(row.rep) .. "|r")
      button.Sub:SetText(DIM .. "Unlocks at level " .. row.req .. "|r  " .. starterLine(row.id, row.zone))
    else
      button.Title:SetTextColor(difficultyColor(row.level))
      local value = "+" .. fmtRep(row.rep)
      if row.mult and row.mult < 1 then
        value = WARN .. "+" .. fmtRep(row.rep * row.mult) .. "|r"
      end
      button.Value:SetText(GOLD .. value .. "|r")
      local sub = starterLine(row.id, row.zone)
      if row.status == "inlog" then
        sub = OK .. "In log|r  " .. sub
      elseif row.status == "blocked" then
        sub = WARN .. "Needs " .. prereqNames(row.detail) .. "|r"
      end
      button.Sub:SetText(sub)
    end
  end
end

function UI.clothText(p)
  if not p.turnIns then
    return "Cloth donations cover the rest."
  end
  return string.format("That's about %d %s turn-ins (%s Runecloth) from level %d.", p.turnIns, p.turnInName, fmtRep(p.runecloth), p.turnInLevel)
end

function UI.prospectusText(factionId)
  local p = E.prospectus(factionId)
  if not p then
    return nil
  elseif p.exalted then
    return OK .. "Exalted." .. "|r"
  elseif p.now then
    return OK .. "On track:|r the quests you can do now cover the rest of the way to Exalted."
  elseif p.level then
    return string.format("%sOn track:|r Exalted around level %d if you do each quest as it unlocks.", OK, p.level)
  end
  return string.format(
    "%sShortfall:|r every quest left adds about +%s (+%s direct, about +%s shared from other cities' quests), %s short of Exalted. %s",
    WARN,
    fmtRep(p.available),
    fmtRep(p.direct),
    fmtRep(p.shared),
    fmtRep(p.short),
    UI.clothText(p)
  )
end

local function nextElements(factionId)
  local list = {}
  local ranked, other = E.nextZones(factionId)
  if #ranked == 0 then
    list[#list + 1] =
      { kind = "note", height = NOTE_HEIGHT, text = "Nothing in reach at level " .. E.player.level .. ". Type /expat to see what unlocks later." }
    return list
  end
  local outlook = UI.prospectusText(factionId)
  if outlook then
    list[#list + 1] = { kind = "note", height = OUTLOOK_HEIGHT, text = outlook }
  end
  list[#list + 1] = { kind = "header", height = HEADER_HEIGHT, text = "Where to go next at level " .. E.player.level, value = DIM .. "rep at your level|r" }
  for i, e in ipairs(ranked) do
    list[#list + 1] = { kind = "zone", height = ROW_HEIGHT, entry = e, rank = i }
  end
  if other and other.n > 0 then
    list[#list + 1] =
      { kind = "note", height = NOTE_HEIGHT, text = string.format("Plus +%s from class, profession and other quests (/expat class).", fmtRep(other.now)) }
  end
  return list
end

local function pickZone(factionId, zones)
  if state.zoneId and zones[state.zoneId] then
    return zones[state.zoneId]
  end
  for _, z in pairs(zones) do
    if E.isHere(z) and (#z.left > 0 or #z.later > 0) then
      return z
    end
  end
  local ranked = E.nextZones(factionId)
  return ranked[1] and ranked[1].z or nil
end

local function zoneElements(factionId)
  local list = {}
  local zones = E.evaluate(factionId)
  local z = pickZone(factionId, zones)
  state.zones = zones
  state.zoneId = z and z.id or nil
  if not z then
    list[#list + 1] = { kind = "note", height = NOTE_HEIGHT, text = "No zones with quests left." }
    return list
  end
  table.sort(z.left, E.byLevel)
  table.sort(z.later, E.byLevel)
  list[#list + 1] = {
    kind = "header",
    height = HEADER_HEIGHT,
    text = string.format("%d done, %d left, %d later", z.done, #z.left, #z.later),
    value = #z.left > 0 and (GOLD .. "+" .. fmtRep(z.leftRep) .. "|r") or nil,
  }
  for _, row in ipairs(z.left) do
    list[#list + 1] = { kind = "quest", height = ROW_HEIGHT, row = row }
  end
  if #z.left == 0 then
    list[#list + 1] = { kind = "note", height = NOTE_HEIGHT, text = "Nothing left here at your level." }
  end
  if #z.later > 0 then
    list[#list + 1] = { kind = "header", height = HEADER_HEIGHT, text = "Later", value = DIM .. "+" .. fmtRep(z.laterRep) .. "|r" }
    for _, row in ipairs(z.later) do
      list[#list + 1] = { kind = "quest", height = ROW_HEIGHT, row = row, later = true }
    end
  end
  if #z.ineligible > 0 then
    list[#list + 1] = {
      kind = "note",
      height = NOTE_HEIGHT,
      text = string.format(
        "%s hidden (race or class, blacklist, repeatable, skipped). /expat %s all lists them.",
        plural(#z.ineligible, "quest"),
        z.name:lower()
      ),
    }
  end
  return list
end

local function fillBar(bar, rank, value, color)
  bar:SetMinMaxValues(rank.min, rank.max)
  bar:SetValue(math.max(rank.min, math.min(value, rank.max)))
  bar:SetStatusBarColor(color.r, color.g, color.b)
end

local function fillRankSegment(segment, current, projected, reachedReaction)
  local rank = E.RANKS[segment.index]
  local color = FACTION_BAR_COLORS and FACTION_BAR_COLORS[rank.reaction] or { r = 0, g = 0.6, b = 0.1 }
  fillBar(segment.Current, rank, current, color)
  fillBar(segment.Projected, rank, projected, {
    r = color.r + (1 - color.r) * PROJECTED_WHITE_MIX,
    g = color.g + (1 - color.g) * PROJECTED_WHITE_MIX,
    b = color.b + (1 - color.b) * PROJECTED_WHITE_MIX,
  })
  local endsHere = projected > rank.min and projected < rank.max and projected > current
  segment.ProjectedEnd:SetShown(endsHere)
  if endsHere then
    local x = (segment.width or 0) * (projected - rank.min) / (rank.max - rank.min)
    segment.ProjectedEnd:ClearAllPoints()
    segment.ProjectedEnd:SetPoint("TOP", segment, "TOPLEFT", x, 0)
    segment.ProjectedEnd:SetPoint("BOTTOM", segment, "BOTTOMLEFT", x, 0)
  end
  local label = E.rankLabel(rank.reaction)
  segment.Label:SetText(rank.reaction <= reachedReaction and label or (DIM .. label .. "|r"))
  segment.Label:SetShown(segment.Label:GetStringWidth() + 4 <= (segment.width or 0))
end

local function updateHeader(factionId)
  local header = window.Header
  local standing = factionId and E.standing(factionId)
  header.Faction:SetText(factionId and E.factionDisplayName(factionId) or "No faction tracked")
  for _, segment in ipairs(header.Segments) do
    segment:SetShown(standing ~= nil)
  end
  if not standing then
    header.Standing:SetText ""
    return
  end
  local outlook = E.prospectus(factionId)
  local projected = standing.current + (outlook and outlook.available or 0)
  for _, segment in ipairs(header.Segments) do
    fillRankSegment(segment, standing.current, projected, standing.reaction or 0)
  end
  if standing.toExalted <= 0 then
    header.Standing:SetText(OK .. "Exalted|r")
  else
    header.Standing:SetText(string.format("%s, %s to Exalted", standing.label, fmtRep(standing.toExalted)))
  end
end

function UI.ShowStandingTooltip(owner)
  local factionId = E.charDB().faction
  local standing = factionId and E.standing(factionId)
  if not standing then
    return
  end
  GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
  GameTooltip:SetText(E.factionDisplayName(factionId))
  for _, rank in ipairs(E.RANKS) do
    local into = math.max(0, math.min(standing.current, rank.max) - rank.min)
    GameTooltip:AddDoubleLine(E.rankLabel(rank.reaction), string.format("%s / %s", fmtRep(into), fmtRep(rank.max - rank.min)), 1, 0.82, 0, 1, 1, 1)
  end
  local outlook = E.prospectus(factionId)
  if outlook and not outlook.exalted then
    GameTooltip:AddLine " "
    GameTooltip:AddLine("Solid: your standing now.", 0.8, 0.8, 0.8)
    GameTooltip:AddLine(
      string.format(
        "Light: after every quest left, about +%s (+%s direct, about +%s shared).",
        fmtRep(outlook.available),
        fmtRep(outlook.direct),
        fmtRep(outlook.shared)
      ),
      0.8,
      0.8,
      0.8,
      true
    )
    GameTooltip:AddLine(UI.prospectusText(factionId), 1, 1, 1, true)
  end
  GameTooltip:Show()
end

local function zonePickerEntries()
  local list = {}
  for _, z in pairs(state.zones or {}) do
    if z.id > 0 and (#z.left > 0 or #z.later > 0) then
      list[#list + 1] = z
    end
  end
  table.sort(list, function(a, b)
    return a.name < b.name
  end)
  return list
end

local function fillZonePicker(picker)
  picker:SetupMenu(function(_, root)
    for _, z in ipairs(zonePickerEntries()) do
      local label = z.name .. (#z.left > 0 and ("  " .. DIM .. "(" .. #z.left .. ")|r") or "")
      root:CreateRadio(label, function()
        return state.zoneId == z.id
      end, function()
        state.zoneId = z.id
        UI.Refresh()
      end)
    end
  end)
  local current = state.zoneId and state.zones and state.zones[state.zoneId]
  if picker.OverrideText then
    picker:OverrideText(current and current.name or "Choose a zone")
  end
end

local function updateCaptionRow(factionId)
  local picker = window.ZonePicker
  local onZoneTab = state.tab == TAB_ZONE and factionId ~= nil
  local current = state.zoneId and state.zones and state.zones[state.zoneId]
  if picker then
    picker:SetShown(onZoneTab)
    if onZoneTab then
      fillZonePicker(picker)
    end
  end
  window.Caption:SetShown(not (onZoneTab and picker))
  if state.tab == TAB_NEXT and factionId then
    window.Caption:SetText(DIM .. "Zones ranked by the rep you can collect there now|r")
  elseif onZoneTab and current then
    window.Caption:SetText(current.name)
  else
    window.Caption:SetText ""
  end
end

local function savePosition()
  local accountDB = E.accountDB()
  local point, _, relPoint, x, y = window:GetPoint(1)
  accountDB.window = { point = point, relPoint = relPoint, x = x, y = y }
end

local function restorePosition()
  local w = E.accountDB().window
  window:ClearAllPoints()
  if w and w.point then
    window:SetPoint(w.point, UIParent, w.relPoint or w.point, w.x or 0, w.y or 0)
  else
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  end
end

local function buildTabs()
  window.Tabs = {}
  local names = { "Next", "Zone" }
  for i, label in ipairs(names) do
    local tab = CreateFrame("Button", FRAME_NAME .. "Tab" .. i, window, "PanelTabButtonTemplate")
    tab:SetID(i)
    tab:SetText(label)
    if i == 1 then
      tab:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 12, 2)
    else
      tab:SetPoint("LEFT", window.Tabs[i - 1], "RIGHT", 3, 0)
    end
    tab:SetScript("OnClick", function(self)
      UI.SelectTab(self:GetID())
    end)
    if PanelTemplates_TabResize then
      PanelTemplates_TabResize(tab, 0)
    end
    window.Tabs[i] = tab
  end
  if PanelTemplates_SetNumTabs then
    PanelTemplates_SetNumTabs(window, #names)
  end
end

local function makeMovable()
  window:SetMovable(true)
  window:EnableMouse(true)
  window:RegisterForDrag "LeftButton"
  window:SetScript("OnDragStart", window.StartMoving)
  window:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    savePosition()
  end)
end

local function closeOnEscape()
  tinsert(UISpecialFrames, FRAME_NAME)
end

local function newBar(parent, level)
  local bar = CreateFrame("StatusBar", nil, parent)
  bar:SetAllPoints()
  bar:SetFrameLevel(parent:GetFrameLevel() + level)
  bar:SetStatusBarTexture "Interface\\TargetingFrame\\UI-StatusBar"
  return bar
end

local function buildRankSegment(header, index)
  local segment = CreateFrame("Frame", nil, header)
  segment:SetHeight(14)
  local background = segment:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints()
  background:SetColorTexture(0, 0, 0, 0.5)
  segment.Projected = newBar(segment, 1)
  segment.Projected:SetAlpha(PROJECTED_ALPHA)
  segment.Current = newBar(segment, 2)
  segment.ProjectedEnd = segment.Current:CreateTexture(nil, "OVERLAY")
  segment.ProjectedEnd:SetColorTexture(1, 1, 1, 0.9)
  segment.ProjectedEnd:SetWidth(2)
  segment.ProjectedEnd:SetPoint "TOP"
  segment.ProjectedEnd:SetPoint "BOTTOM"
  segment.Label = segment.Current:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  segment.Label:SetPoint "CENTER"
  segment.index = index
  segment:SetScript("OnEnter", function(self)
    UI.ShowStandingTooltip(self)
  end)
  segment:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  return segment
end

local function layOutRankSegments(header)
  local span = E.RANKS[#E.RANKS].max - E.RANKS[1].min
  local usable = header:GetWidth() - RANK_GAP * (#header.Segments - 1)
  local x = 0
  for i, segment in ipairs(header.Segments) do
    local rank = E.RANKS[i]
    local width = usable * (rank.max - rank.min) / span
    segment:ClearAllPoints()
    segment:SetPoint("TOPLEFT", header.Faction, "BOTTOMLEFT", x, -8)
    segment:SetWidth(width)
    segment.width = width
    segment.Label:SetShown(segment.Label:GetStringWidth() + 4 <= width)
    x = x + width + RANK_GAP
  end
end

local function buildStandingHeader()
  local header = CreateFrame("Frame", nil, window)
  header:SetPoint("TOPLEFT", 64, -30)
  header:SetPoint("TOPRIGHT", -12, -30)
  header:SetHeight(44)
  header.Faction = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  header.Faction:SetPoint("TOPLEFT", 0, -2)
  header.Standing = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  header.Standing:SetPoint("TOPRIGHT", header, "TOPRIGHT", -4, -6)
  header.Standing:SetJustifyH "RIGHT"
  header.Segments = {}
  for i in ipairs(E.RANKS) do
    header.Segments[i] = buildRankSegment(header, i)
  end
  header:SetScript("OnSizeChanged", layOutRankSegments)
  layOutRankSegments(header)
  window.Header = header
end

local function placeInsetBelowHeader()
  window.Inset:ClearAllPoints()
  window.Inset:SetPoint("TOPLEFT", window, "TOPLEFT", 4, -112)
  window.Inset:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -6, 26)
end

local function buildCaptionAndZonePicker()
  window.Caption = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  window.Caption:SetPoint("BOTTOMLEFT", window.Inset, "TOPLEFT", 8, 9)
  window.Caption:SetPoint("RIGHT", window, "RIGHT", -12, 0)
  window.Caption:SetJustifyH "LEFT"
  local ok, picker = pcall(CreateFrame, "DropdownButton", nil, window, "WowStyle1DropdownTemplate")
  if ok and picker and picker.SetupMenu then
    picker:SetPoint("BOTTOMLEFT", window.Inset, "TOPLEFT", 4, 3)
    picker:SetWidth(220)
    window.ZonePicker = picker
  end
end

local function buildList()
  local scrollBox = CreateFrame("Frame", nil, window.Inset, "WowScrollBoxList")
  scrollBox:SetPoint("TOPLEFT", window.Inset, "TOPLEFT", 4, -4)
  scrollBox:SetPoint("BOTTOMRIGHT", window.Inset, "BOTTOMRIGHT", -20, 4)
  local scrollBar = CreateFrame("EventFrame", nil, window.Inset, "MinimalScrollBar")
  scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, 0)
  scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 0)
  local view = CreateScrollBoxListLinearView()
  view:SetElementExtentCalculator(function(_, data)
    return data.height
  end)
  view:SetElementInitializer("Button", initRow)
  ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
  window.ScrollBox = scrollBox
end

local function buildRepRuleFooter()
  window.RepRule = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  window.RepRule:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 12, 8)
  window.RepRule:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -12, 8)
  window.RepRule:SetJustifyH "LEFT"
end

local function build()
  window = CreateFrame("Frame", FRAME_NAME, UIParent, "ButtonFrameTemplate")
  window:SetSize(400, 540)
  window:SetToplevel(true)
  window:SetClampedToScreen(true)
  if window.SetTitle then
    window:SetTitle "Exalted Expat"
  end
  if window.SetPortraitToAsset then
    window:SetPortraitToAsset(ICON)
  elseif ButtonFrameTemplate_HidePortrait then
    ButtonFrameTemplate_HidePortrait(window)
  end
  makeMovable()
  closeOnEscape()
  restorePosition()
  buildStandingHeader()
  placeInsetBelowHeader()
  buildCaptionAndZonePicker()
  buildList()
  buildRepRuleFooter()
  buildTabs()
  window:SetScript("OnShow", function()
    if state.dirty then
      UI.Refresh()
    end
  end)
  window:Hide()
end

function UI.Refresh()
  if not window then
    return
  end
  if not window:IsShown() then
    state.dirty = true
    return
  end
  state.dirty = false
  if not E.ready() then
    return
  end
  E.refreshLevel()
  local factionId = E.charDB().faction
  updateHeader(factionId)

  local elements
  if not factionId then
    elements =
      { { kind = "note", height = NOTE_HEIGHT, text = "Pick the faction you're working on with /expat faction <name>, e.g. /expat faction darnassus." } }
  elseif state.tab == TAB_NEXT then
    elements = nextElements(factionId)
  else
    elements = zoneElements(factionId)
  end
  updateCaptionRow(factionId)

  window.ScrollBox:SetDataProvider(CreateDataProvider(elements), ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition or nil)

  local rule = E.penaltyOn() and string.format("Classic out-level rule: full rep up to %d levels over a quest.", E.repGap()) or "Rep shown as listed."
  window.RepRule:SetText(rule .. "  /expat help")
end

function UI.SelectTab(i)
  if not window then
    return
  end
  if state.tab ~= i and window.ScrollBox.ScrollToBegin then
    window.ScrollBox:ScrollToBegin()
  end
  state.tab = i
  if PanelTemplates_SetTab then
    PanelTemplates_SetTab(window, i)
  end
  state.dirty = true
  UI.Refresh()
end

function UI.Toggle()
  if not window then
    build()
    UI.SelectTab(state.tab)
  end
  if window:IsShown() then
    window:Hide()
  else
    state.dirty = true
    window:Show()
  end
end

function UI.Open(tab)
  if not window then
    build()
  end
  if tab then
    state.tab = tab
  end
  if not window:IsShown() then
    window:Show()
  end
  UI.SelectTab(state.tab)
end

E.onChange(function(reason)
  if reason == "faction" then
    state.zoneId = nil
  end
  if reason == "zone" and state.tab == TAB_ZONE then
    state.zoneId = nil
  end
  UI.Refresh()
end)

function ExaltedExpat_OnAddonCompartmentClick(_, mouseButton)
  if mouseButton == "RightButton" and ns.Options then
    ns.Options.Open()
  else
    UI.Toggle()
  end
end

function UI.ShowLauncherTooltip(owner, anchor)
  GameTooltip:SetOwner(owner or UIParent, anchor or "ANCHOR_LEFT")
  GameTooltip:SetText "Exalted Expat"
  local factionId = E.ready() and E.charDB() and E.charDB().faction
  if not factionId then
    GameTooltip:AddLine("No faction tracked yet.", 0.8, 0.8, 0.8)
  else
    E.refreshLevel()
    local s = E.standing(factionId)
    local standing = s and (s.toExalted > 0 and string.format("%s, %s to Exalted", s.label, fmtRep(s.toExalted)) or (s.label .. ", done!")) or ""
    GameTooltip:AddDoubleLine(E.factionDisplayName(factionId), standing, 1, 0.82, 0, 1, 1, 1)
    local ranked = E.nextZones(factionId)
    if ranked[1] then
      GameTooltip:AddLine(string.format("Next: %s, +%s", ranked[1].z.name, fmtRep(ranked[1].now)), 1, 1, 1)
    end
    local outlook = UI.prospectusText(factionId)
    if outlook then
      GameTooltip:AddLine(outlook, 1, 1, 1, true)
    end
  end
  GameTooltip:AddLine("Click to open or close the window. Right-click for settings.", 0.5, 0.5, 0.5, true)
  GameTooltip:Show()
end

function ExaltedExpat_OnAddonCompartmentEnter(_, owner)
  UI.ShowLauncherTooltip(owner)
end

function ExaltedExpat_OnAddonCompartmentLeave()
  GameTooltip:Hide()
end
