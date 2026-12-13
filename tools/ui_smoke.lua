return function(ns, run, enterZone)
  local texts, tooltip = {}, {}

  local function isDataField(key)
    return type(key) ~= "string" or key:match "^[%l_]"
  end

  local function stub(name)
    local o = { __name = name }
    return setmetatable(o, {
      __index = function(t, k)
        if isDataField(k) then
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
        elseif k == "SetMinMaxValues" then
          return function(self, low, high)
            rawset(self, "__min", low)
            rawset(self, "__max", high)
          end
        elseif k == "SetValue" then
          return function(self, value)
            rawset(self, "__value", value)
          end
        elseif k == "GetWidth" then
          return function()
            return 320
          end
        elseif k == "GetFrameLevel" then
          return function()
            return 1
          end
        elseif k == "GetStringWidth" then
          return function(self)
            return #(rawget(self, "__text") or "") * 5
          end
        elseif k == "GetPoint" then
          return function()
            return "CENTER", nil, "CENTER", 0, 0
          end
        elseif k == "CreateFontString" or k == "CreateTexture" or k == "CreateAnimationGroup" or k == "CreateAnimation" then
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
  local settingNames = {}
  Settings = {
    VarType = { Boolean = "boolean", Number = "number" },
    RegisterVerticalLayoutCategory = function(name)
      return {
        name = name,
        GetID = function()
          return name
        end,
      }
    end,
    RegisterProxySetting = function(_, variable, _, name, _, get, set)
      settingNames[#settingNames + 1] = name
      return { variable = variable, get = get, set = set }
    end,
    RegisterAddOnCategory = function() end,
    CreateCheckbox = function() end,
    CreateDropdown = function() end,
    CreateSlider = function() end,
    CreateSliderOptions = function()
      return {}
    end,
    CreateControlTextContainer = function()
      local data = {}
      return {
        Add = function(_, value, label)
          data[#data + 1] = value .. "=" .. label
        end,
        GetData = function()
          return data
        end,
      }
    end,
    OpenToCategory = function(id)
      print("> ui: settings opened at " .. tostring(id))
    end,
  }
  local minimapIcons = {}
  local libraries = {
    ["LibDataBroker-1.1"] = {
      NewDataObject = function(_, _, object)
        return object
      end,
    },
    ["LibDBIcon-1.0"] = {
      Register = function(_, name, object, db)
        minimapIcons[name] = { object = object, db = db, shown = not db.hide }
      end,
      Show = function(_, name)
        minimapIcons[name].shown = true
      end,
      Hide = function(_, name)
        minimapIcons[name].shown = false
      end,
    },
  }
  LibStub = function(name)
    return libraries[name]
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
  local function strip(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
  end
  local function rows()
    local f = _G.ExaltedExpatFrame
    return f.ScrollBox and f.ScrollBox.__rows or {}
  end
  local function dump(label)
    print("> ui: " .. label)
    local f = _G.ExaltedExpatFrame
    f.ScrollBox.__rows = nil
    UI.Refresh()
    print("  header: " .. tostring(f.Header.Faction.__text) .. " / " .. strip(f.Header.Standing.__text))
    local segments = {}
    for _, segment in ipairs(f.Header.Segments) do
      segments[#segments + 1] = string.format(
        "%s now %s, projected %s, of %s",
        strip(segment.Label.__text),
        tostring(segment.Current.__value),
        tostring(segment.Projected.__value),
        tostring(segment.Current.__max)
      )
    end
    print("  ranks: " .. table.concat(segments, " | "))
    print("  caption: " .. tostring(f.Caption.__text))
    for i, b in ipairs(rows()) do
      if i > 8 then
        print("  ... " .. (#rows() - 8) .. " more rows")
        break
      end
      print(string.format("  [%s] %s | %s | %s", b.__data.kind, strip(b.Title.__text), strip(b.Value.__text), strip(b.Sub.__text)))
    end
    print()
  end

  local function rowScripts(row)
    local scripts = {}
    row.SetScript = function(_, event, handler)
      scripts[event] = handler
    end
    row.built = nil
    views[#views].init(row, row.__data)
    return scripts
  end

  enterZone "Durotar"
  run "ui"
  dump "Current tab in Durotar, a zone with no Stormwind quests"
  enterZone "Elwynn Forest"
  ns.E.changed "zone"
  dump "Current tab after entering Elwynn Forest"
  UI.SelectTab(2)
  dump "Next tab"
  UI.SelectTab(3)
  dump "By Zone tab (current zone)"

  print "> ui: tooltip and menu for first quest row"
  local first
  for _, b in ipairs(rows()) do
    if b.__data.kind == "quest" then
      first = b
      break
    end
  end
  if first then
    local scripts = rowScripts(first)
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

  UI.SelectTab(2)
  local zoneRow
  for _, b in ipairs(rows()) do
    if b.__data.kind == "zone" then
      zoneRow = b
      break
    end
  end
  if zoneRow then
    local scripts = rowScripts(zoneRow)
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

  print("> ui: audit button: " .. tostring(_G.ExaltedExpatFrame.AuditButton.__text))
  run "faction darn"
  print "> ui: audit button clicked"
  local chat = DEFAULT_CHAT_FRAME.AddMessage
  DEFAULT_CHAT_FRAME.AddMessage = function(_, message)
    print(strip(message))
  end
  UI.Audit()
  DEFAULT_CHAT_FRAME.AddMessage = chat
  print()
  local report = _G.ExaltedExpatReportFrame
  local reportLines = {}
  for line in (report.Text.__text .. "\n"):gmatch "(.-)\n" do
    reportLines[#reportLines + 1] = line
  end
  print("> ui: report window shown: " .. tostring(report:IsShown()) .. ", " .. #reportLines .. " lines")
  for i = 1, 14 do
    print("  " .. reportLines[i])
  end
  print "  ..."
  for i = #reportLines - 4, #reportLines do
    print("  " .. reportLines[i])
  end
  print()
  run "faction storm"
  ns.E.changed "login"
  print("> ui: settings registered: " .. table.concat(settingNames, "; "))
  run "options"
  local icon = minimapIcons.ExaltedExpat
  print("> ui: minimap icon registered: " .. tostring(icon ~= nil and icon.shown) .. ", position: " .. tostring(icon.db.minimapPos))
  icon.object.OnClick(nil, "RightButton")
  ns.MinimapButton.setShown(false)
  print("> ui: minimap setting after hiding: " .. tostring(ns.MinimapButton.isShown()) .. ", icon shown: " .. tostring(icon.shown))
  ns.MinimapButton.setShown(true)
end
