-- UI smoke test: replaces the Blizzard frame API with permissive stand-ins so UI.lua's
-- logic (building the window, both tabs, every row kind, tooltips, menus) runs offline.
-- It can't check layout or looks, only that nothing errors and rows get sensible text.
-- Called from emulator_test.lua after the chat tests: dofile(path)(ns, run)
return function(ns, run)
  local texts, tooltip = {}, {}

  -- A stand-in object: every method exists and does nothing, SetText/AddLine are recorded,
  -- and missing fields are created on demand as more stand-ins.
  local function stub(name)
    local o = { __name = name }
    return setmetatable(o, {
      __index = function(t, k)
        -- Plain data fields (lowercase, like `built` or `data`) start out nil, as on a real frame.
        if type(k) ~= "string" or k:match "^[%l_]" then
          return nil
        end
        if k == "SetText" or k == "SetFormattedText" then
          return function(self, s)
            rawset(self, "__text", s)
            texts[#texts + 1] = s
          end
        elseif k == "GetText" then
          return function(self)
            return rawget(self, "__text")
          end
        elseif k == "IsShown" then
          return function(self)
            return rawget(self, "__shown") == true
          end
        elseif k == "Show" then
          return function(self)
            rawset(self, "__shown", true)
            local f = rawget(self, "__onshow")
            if f then
              f(self)
            end
          end
        elseif k == "Hide" then
          return function(self)
            rawset(self, "__shown", false)
          end
        elseif k == "SetShown" then
          return function(self, v)
            rawset(self, "__shown", v and true or false)
          end
        elseif k == "SetScript" then
          return function(self, ev, f)
            if ev == "OnShow" then
              rawset(self, "__onshow", f)
            end
          end
        elseif k == "GetPoint" then
          return function()
            return "CENTER", nil, "CENTER", 0, 0
          end
        elseif k == "CreateFontString" or k == "CreateTexture" then
          return function()
            return stub(k)
          end
        end
        local child = function() end
        rawset(t, k, child)
        return child
      end,
    })
  end

  local views = {}
  CreateFrame = function(_, name, _, template)
    local f = stub(template or "Frame")
    f.Inset = stub "Inset"
    if template == "WowScrollBoxList" then
      f.SetDataProvider = function(self, provider)
        local view = views[#views]
        self.__elements = provider.elements
        self.__rows = {}
        for _, data in ipairs(provider.elements) do
          local button = stub "Row"
          view.init(button, data)
          button.__data = data
          self.__rows = self.__rows or {}
          self.__rows[#self.__rows + 1] = button
        end
      end
    end
    if name then
      _G[name] = f
    end
    return f
  end
  CreateScrollBoxListLinearView = function()
    local v = { SetElementExtentCalculator = function() end }
    v.SetElementInitializer = function(_, _, init)
      v.init = init
    end
    views[#views + 1] = v
    return v
  end
  ScrollUtil = { InitScrollBoxListWithScrollBar = function() end }
  CreateDataProvider = function(elements)
    return { elements = elements }
  end
  ScrollBoxConstants = { RetainScrollPosition = true }
  UISpecialFrames = {}
  tinsert = table.insert
  PanelTemplates_SetNumTabs = function() end
  PanelTemplates_SetTab = function() end
  PanelTemplates_TabResize = function() end
  FACTION_BAR_COLORS = { [5] = { r = 0, g = 0.6, b = 0.1 } }
  GetQuestDifficultyColor = function()
    return { r = 1, g = 1, b = 0 }
  end
  GameTooltip = stub "GameTooltip"
  GameTooltip.AddLine = function(_, s)
    tooltip[#tooltip + 1] = s
  end
  GameTooltip.AddDoubleLine = function(_, a, b)
    tooltip[#tooltip + 1] = a .. " " .. b
  end
  GameTooltip.SetText = function(_, s)
    tooltip[#tooltip + 1] = s
  end
  local menuTitles = {}
  MenuUtil = {
    CreateContextMenu = function(owner, gen)
      local root = {
        CreateTitle = function(_, s)
          menuTitles[#menuTitles + 1] = s
        end,
        CreateButton = function(_, s)
          menuTitles[#menuTitles + 1] = s
        end,
      }
      gen(owner, root)
    end,
  }

  local UI = ns.UI
  local function rows()
    local f = _G.ExaltedExpatFrame
    return f.ScrollBox and f.ScrollBox.__rows or {}
  end
  local function dump(label)
    print("> ui: " .. label)
    local f = _G.ExaltedExpatFrame
    f.ScrollBox.__rows = nil
    UI.Refresh()
    print("  header: " .. tostring(f.Header.Faction.__text) .. " / " .. tostring(f.Header.Bar.Text.__text))
    print("  caption: " .. tostring(f.Caption.__text))
    for i, b in ipairs(rows()) do
      if i > 8 then
        print("  ... " .. (#rows() - 8) .. " more rows")
        break
      end
      local strip = function(s)
        return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
      end
      print(string.format("  [%s] %s | %s | %s", b.__data.kind, strip(b.Title.__text), strip(b.Value.__text), strip(b.Sub.__text)))
    end
    print("  footer: " .. tostring(f.Footer.__text))
    print()
  end

  run "ui"
  dump "Next tab"
  UI.SelectTab(2)
  dump "Zone tab (current zone)"

  -- Hover and right-click the first quest row, then click the first zone row on Next.
  print "> ui: tooltip and menu for first quest row"
  local first
  for _, b in ipairs(rows()) do
    if b.__data.kind == "quest" then
      first = b
      break
    end
  end
  if first then
    -- initRow set these scripts; the stub recorded nothing, so reach them via the UI's own
    -- handlers by re-initializing with a capturing SetScript.
    local scripts = {}
    first.SetScript = function(_, ev, f)
      scripts[ev] = f
    end
    first.built = nil
    views[#views].init(first, first.__data)
    scripts.OnEnter(first)
    scripts.OnClick(first, "RightButton")
    for _, l in ipairs(tooltip) do
      print("  tip: " .. tostring(l):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end
    for _, l in ipairs(menuTitles) do
      print("  menu: " .. l)
    end
  end
  print()

  UI.SelectTab(1)
  local zoneRow
  for _, b in ipairs(rows()) do
    if b.__data.kind == "zone" then
      zoneRow = b
      break
    end
  end
  if zoneRow then
    local scripts = {}
    zoneRow.SetScript = function(_, ev, f)
      scripts[ev] = f
    end
    zoneRow.built = nil
    views[#views].init(zoneRow, zoneRow.__data)
    scripts.OnClick(zoneRow, "LeftButton")
    dump("after clicking zone row 1 (" .. zoneRow.__data.entry.z.name .. ")")
  end

  run("skip " .. (first and first.__data.row.id or 0))
  dump "Zone tab after skipping that quest"
  run("unskip " .. (first and first.__data.row.id or 0))
  run "coords off"
  dump "Zone tab with coords off"
  run "coords on"
  run "ui"
  print("> ui: window shown after second /expat ui: " .. tostring(_G.ExaltedExpatFrame:IsShown()))
  tooltip = {}
  ExaltedExpat_OnAddonCompartmentEnter("ExaltedExpat", stub "CompartmentButton")
  print "> ui: addon compartment tooltip"
  for _, l in ipairs(tooltip) do
    print("  tip: " .. tostring(l))
  end
  ExaltedExpat_OnAddonCompartmentClick()
  print("> ui: window shown after compartment click: " .. tostring(_G.ExaltedExpatFrame:IsShown()))
end
