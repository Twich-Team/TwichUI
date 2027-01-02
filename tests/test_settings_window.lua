dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")
-- The settings window (TwichUI_Settings/Window.lua, Widgets.lua, Search.lua) with stand-in frames that keep
-- their size, points, text, scripts and shown state:
--   * nothing settings-only runs until the window is first asked for; features and profile changes work without it;
--   * opening builds one window; every page draws without error; reopening and navigating make nothing new;
--   * an unknown page opens the start page; an unknown setting opens the page at its top;
--   * search finds settings on pages that were never drawn, without drawing them; choosing a result goes to
--     its page and changes nothing; Up/Down/Enter/Esc in the search box;
--   * a control writes through its feature's setter; a greyed-out control says why and does nothing;
--   * "Reset this page" asks first, names its scope, and puts back only that page (pins untouched);
--   * Esc: the dropdown list first, then the window; the game's color picker is left to close itself; it goes
--     through the game's list of frames Esc closes, never RegisterGameMenuEscHandler (an addon calling that
--     taints the game's Esc path: ADDON_ACTION_FORBIDDEN for SpellStopCasting);
--   * the AddOns entry opens the window; a missing settings addon is explained, and nothing breaks.

---------------------------------------------------------------------------
-- Stand-in frames
---------------------------------------------------------------------------
local made = 0
local BACKDROP = { SetBackdrop = true, SetBackdropColor = true, SetBackdropBorderColor = true, GetBackdrop = true }
local function Fake(kind, parent, template)
  made = made + 1
  local f = { kind = kind, parent = parent, scripts = {}, hooks = {}, points = {}, shown = true, w = 0, h = 0,
    text = "", value = 0, min = 0, max = 1, enabled = true, focus = false, scroll = 0, children = {} }
  if parent and parent.children then table.insert(parent.children, f) end
  local function Fire(self, name, ...)
    if self.scripts[name] then self.scripts[name](self, ...) end
    for _, h in ipairs(self.hooks[name] or {}) do h(self, ...) end
  end
  f.Fire = Fire
  local methods = {
    SetScript = function(s, n, fn) s.scripts[n] = fn; s.hooks[n] = nil end,
    GetScript = function(s, n) return s.scripts[n] end,
    HookScript = function(s, n, fn) s.hooks[n] = s.hooks[n] or {}; table.insert(s.hooks[n], fn) end,
    SetSize = function(s, w, h) s.w, s.h = w, h end,
    SetWidth = function(s, w) s.w = w end, SetHeight = function(s, h) s.h = h end,
    GetWidth = function(s) return s.w end, GetHeight = function(s) return s.h end,
    SetPoint = function(s, ...) table.insert(s.points, { ... }) end,
    ClearAllPoints = function(s) s.points = {} end,
    GetPoint = function(s, i) local p = s.points[i or 1]; if p then return unpack(p) end end,
    Show = function(s) if not s.shown then s.shown = true; Fire(s, "OnShow") end end,
    Hide = function(s) if s.shown then s.shown = false; Fire(s, "OnHide") end end,
    SetShown = function(s, v) if v then s:Show() else s:Hide() end end,
    IsShown = function(s) return s.shown end,
    IsVisible = function(s) local p = s while p do if not p.shown then return false end p = p.parent end return true end,
    SetText = function(s, t)
      t = t == nil and "" or tostring(t)
      local changed = s.text ~= t
      s.text = t
      if changed and s.kind == "EditBox" then Fire(s, "OnTextChanged", true) end
    end,
    GetText = function(s) return s.text end,
    GetStringHeight = function(s)
      local width = s.w > 0 and s.w or 400
      return 12 * math.max(1, math.ceil(#s.text * 6 / width))
    end,
    GetStringWidth = function(s) return #s.text * 6 end,
    GetUnboundedStringWidth = function(s) return #s.text * 6 end,
    IsTruncated = function() return false end,
    SetEnabled = function(s, v) s.enabled = v and true or false; Fire(s, v and "OnEnable" or "OnDisable") end,
    Enable = function(s) s:SetEnabled(true) end, Disable = function(s) s:SetEnabled(false) end,
    IsEnabled = function(s) return s.enabled end,
    SetMinMaxValues = function(s, lo, hi) s.min, s.max = lo, hi end,
    SetValue = function(s, v)
      v = math.max(s.min, math.min(s.max, v))
      local changed = s.value ~= v
      s.value = v
      if changed then Fire(s, "OnValueChanged", v, true) end
    end,
    GetValue = function(s) return s.value end,
    GetThumbTexture = function(s) s.thumb = s.thumb or Fake("Texture", s); return s.thumb end,
    SetFocus = function(s) s.focus = true; Fire(s, "OnEditFocusGained") end,
    ClearFocus = function(s) if s.focus then s.focus = false; Fire(s, "OnEditFocusLost") end end,
    HasFocus = function(s) return s.focus end,
    SetScrollChild = function(s, child) s.child = child end,
    GetScrollChild = function(s) return s.child end,
    SetVerticalScroll = function(s, v) s.scroll = v end,
    GetVerticalScroll = function(s) return s.scroll end,
    GetVerticalScrollRange = function(s) return math.max(0, (s.child and s.child.h or 0) - s.h) end,
    IsMouseOver = function() return false end,
    GetEffectiveScale = function() return 1 end, GetScale = function() return 1 end,
    GetFrameLevel = function() return 1 end,
    GetFrameStrata = function(s) return s.strata or "MEDIUM" end,
    SetFrameStrata = function(s, value) s.strata = value end,
    IsOwned = function() return false end,
    GetParent = function(s) return s.parent end,
    SetParent = function(s, parent)
      if s.parent == parent then return end
      if s.parent and s.parent.children then
        for i, child in ipairs(s.parent.children) do if child == s then table.remove(s.parent.children, i); break end end
      end
      s.parent = parent
      if parent and parent.children then parent.children[#parent.children+1] = s end
    end,
    GetOwner = function(s) return s.owner end,
    SetOwner = function(s, o) s.owner = o end,
    GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end,
    SetFont = function() return true end,
    SetAlpha = function(s, a) s.alpha = a end, GetAlpha = function(s) return s.alpha or 1 end,
    CreateTexture = function(s) return Fake("Texture", s) end,
    CreateLine = function(s) return Fake("Line", s) end,
    CreateFontString = function(s) return Fake("FontString", s) end,
    -- the notification cards' animation (previews are shown from the appearance page)
    CreateAnimationGroup = function()
      local g = setmetatable({}, { __index = function() return function() end end })
      function g:Play() self.playing = true end
      function g:Stop() self.playing = false end
      function g:CreateAnimation() return setmetatable({}, { __index = function() return function() end end }) end
      return g
    end,
  }
  if kind == "ScrollFrame" then f.ScrollBar = Fake("Slider", f); f.ScrollBar.ThumbTexture = Fake("Texture", f.ScrollBar) end
  -- a method the game has and the stand-in doesn't need is a no-op; a field never set is nil, as on a real frame
  -- as in the game: a backdrop's methods exist only on a frame made with BackdropTemplate
  local backdrop = type(template) == "string" and template:find("BackdropTemplate", 1, true) ~= nil
  return setmetatable(f, { __index = function(_, k)
    if methods[k] then return methods[k] end
    if BACKDROP[k] and not backdrop then return nil end
    if type(k) == "string" and k:find("^%u") then return function() end end
  end })
end

local registeredEscHandlers = 0   -- calls an addon made into the game's own handler table (taints it)
local c, S = SettingsClient({ beforeInit = function(c)
  c.CreateFrame = function(kind, name, parent, template) local f = Fake(kind, parent, template); if name then c[name] = f end return f end
  c.UIParent = Fake("Frame")
  c.UIParent.w, c.UIParent.h = 1920, 1080
  c.GameTooltip = Fake("GameTooltip")
  c.GameMenuEscPriority = { Dialog = 1, Menu = 2, AddOn = 8 }
  c.RegisterGameMenuEscHandler = function() registeredEscHandlers = registeredEscHandlers + 1 end
  c.UISpecialFrames = { "ColorPickerFrame" }   -- as the game has it: the picker is in the list itself
  c.GetLocale = function() return "enUS" end
end })
local R, K = c.TwichUI, S.K
-- The game's CloseSpecialWindows (Blizzard_UIParentPanelManager): every listed frame that is shown is hidden.
local function PressEsc()
  local found = false
  for _, name in ipairs(c.UISpecialFrames) do
    local frame = c[name]
    if frame and frame:IsShown() then frame:Hide(); found = true end
  end
  return found
end

-- The settings client stands in for the window when it describes pages; this test wants the real one.
local function LoadWindow()
  local chunk = assert(loadfile(ROOT .. "../TwichUI_Settings/Window.lua")); setfenv(chunk, c); chunk("TwichUI_Settings", {})
end
LoadWindow()
local UI = R.SettingsUI
assert(UI and UI.escape == "special-frames", "Esc goes through the game's list of frames Esc closes")
assert(registeredEscHandlers == 0, "the game's own Esc handler table is never written to from the addon (taint)")

---------------------------------------------------------------------------
-- 1. Opening: one window, every page draws, nothing made twice
---------------------------------------------------------------------------
assert(not c.TwichUISettingsWindow, "no window before it is asked for")
assert(R:OpenSettings() == true)
local win = c.TwichUISettingsWindow
assert(win and win.shown and UI.IsShown(), "open")
local before = made
R:OpenSettings()
assert(made == before and c.TwichUISettingsWindow == win, "opening again makes nothing new")

UI.Close()
local previousQuickAccess = c.TwichUIDB.quickAccess
assert(R:OpenSettings("gear", nil, { readOnly = true, now = function() return 0 end, record = function() end }))
assert(c.TwichUIDB.quickAccess == previousQuickAccess and UI.IsPageActive("gear"),
    "a read-only evidence open shows the page without learning a new shortcut")

-- every page draws; drawing each again makes nothing new
for _, page in ipairs(K.NavOrder()) do UI.Navigate(page.key) end
local afterAll = made
for _ = 1, 3 do for _, page in ipairs(K.NavOrder()) do UI.Navigate(page.key) end end
assert(made == afterAll, "navigating again makes no frames: " .. (made - afterAll))

-- The World map's notice: a card above its page and its Places tab, drawn only while one of them is shown.
local function ShownText(frame, out)
  if frame.shown == false then return out end
  if type(frame.text) == "string" and frame.text ~= "" then out[#out + 1] = frame.text end
  for _, ch in ipairs(frame.children or {}) do ShownText(ch, out) end
  return out
end
local function NoticeShown()
  for _, t in ipairs(ShownText(win, {})) do
    if t:find("experimental feature and may have problems", 1, true) then return true end
  end
  return false
end
UI.Navigate("worldMap")
assert(NoticeShown(), "the World map page shows its experimental notice")
UI.Navigate("worldMapPlaces")
assert(NoticeShown(), "and so does its Places tab")
UI.Navigate("chronicle")
assert(not NoticeShown(), "no other page shows it")
UI.Close()
assert(not win.shown and not UI.IsShown(), "closed")
R:OpenSettings("chronicle")
assert(win.shown and made == afterAll, "reopened, nothing new")

-- unknown page and setting
R:OpenSettings("nope")
assert(R.SettingsUI and win.shown)
R:OpenSettings("chronicle", "TWICHUI_doesNotExist")
R:OpenSettings(nil, "TWICHUI_arrivalHold")   -- a setting alone: its page

-- A setting that used to sit behind "Show advanced options" is drawn at once, in view, with no toggle to open:
-- reaching it by link or search needs nothing to be turned on first.
do
  local function Visible(frame, text)
    if frame.text == text and frame.IsVisible and frame:IsVisible() then return true end
    for _, child in ipairs(frame.children or {}) do
      if Visible(child, text) then return true end
    end
    return false
  end
  assert(c.TwichUIDB.ui.showAdvanced == nil, "no advanced preference exists")
  R:OpenSettings("qol", "TWICHUI_qolSummonsWait")
  assert(Visible(win, "Wait before accepting a summon"), "the summon wait is drawn on Quality of life without any toggle")
  assert(Visible(win, "Accept summons from"), "beside Accept summons from")
  assert(not Visible(win, "Show advanced options") and not Visible(win, "Show"), "no disclosure control is drawn")
  R:OpenSettings("gear", "TWICHUI_gearStrictness")
  assert(Visible(win, "How big a gain counts"), "a formerly advanced gear setting is drawn")
  R:OpenSettings("overview")
  assert(not Visible(win, "Show advanced options"), "Home has no advanced-options checkbox")
end

---------------------------------------------------------------------------
-- 1b. Sidebar and tabs: a page under another is a tab of its parent, not a row of the list
---------------------------------------------------------------------------
do
  local side, inSide = K.SidebarOrder(), {}
  for _, page in ipairs(side) do
    assert(not page.parent, page.key .. " is top-level")
    assert(not inSide[page.key], page.key .. " is listed once")
    inSide[page.key] = true
  end
  local seen, children = {}, 0
  for _, page in ipairs(K.NavOrder()) do
    assert(not seen[page.key], page.key .. " appears once in navigation order")
    seen[page.key] = true
    if page.parent then
      children = children + 1
      assert(not inSide[page.key] and inSide[page.parent], page.key .. " is a tab of " .. page.parent .. ", not a sidebar row")
      local tabs = K.Tabs(page.key)
      assert(tabs[1].key == page.parent and K.Tabs(page.parent)[1].key == page.parent, "the parent's tab is first")
      local found
      for _, t in ipairs(tabs) do if t.key == page.key then found = true end end
      assert(found, page.key .. " has a tab")
    else
      assert(inSide[page.key], page.key .. " is in the sidebar")
    end
  end
  assert(children == 28, "twenty-eight secondary pages including Databar Designer, Presets and the Notification Center: " .. children)
  assert(K.Tabs("databars")[2].key == "databarDesigner", "Databars opens a Design workspace")
  assert(K.Tabs("databars")[3].key == "databarPresets", "Databars opens a Presets workspace")
  assert(R.SettingsCenter.CardArt("databars") == R.DesignTheme.Root .. "Cards\\databars", "Data Bars uses its feature art")
  local art = assert(io.open(ROOT .. "media/design-v1/Cards/databars.blp", "rb"))
  assert(art:read(4) == "BLP2", "Data Bars card art ships as a WoW texture")
  art:close()
  assert(#K.Tabs("adventureTracker") >= 2 and K.Tabs("adventureTracker")[2].key == "adventureTrackerLook",
    "the Tracker designer has its own sidebar entry, with its appearance as a tab of it")
  assert(#K.Tabs("overview") == 0 and #K.Tabs("goldLedger") == 0, "a feature without pages under it has no tabs")
  do   -- Markers: its own list in Everyday, then the two kinds of marker cycling and the bar, each a tab of its own
    local labels = {}
    for _, t in ipairs(K.Tabs("markers")) do labels[#labels + 1] = K.TabLabel(t) end
    assert(table.concat(labels, "|") == "General|Target markers|World markers|Marker bar", "Markers' tabs: " .. table.concat(labels, "|"))
    assert(#K.Tabs("qol") == 0, "Quality of life has no tabs")
  end
  assert(#K.Tabs("notifications") == 3 and K.Tabs("notifications")[2].key == "notificationsLook" and K.Tabs("notifications")[3].key == "notificationCenter", "Notifications has its appearance tab")
  assert(#K.Tabs("skins") == 0, "Addon skins has no pages under it, so no tabs")

  -- each secondary page: opened directly, it is shown under its parent's sidebar row
  for _, page in ipairs(K.NavOrder()) do
    R:OpenSettings(page.key)
    local shown, row = UI.Selected()
    assert(shown == page.key and row == (page.parent or page.key), page.key .. " selects " .. tostring(row))
  end
  -- and the way back and forth between tabs leaves one selected
  UI.Navigate("chronicleLook", "chronicleLookBgColor"); UI.Navigate("chronicle"); UI.Navigate("pinsLook")
  local shown, row = UI.Selected()
  assert(shown == "pinsLook" and row == "pins")
  UI.Navigate("overview")
  shown, row = UI.Selected()
  assert(shown == "overview" and row == "overview")
end

---------------------------------------------------------------------------
-- 1b2. Troubleshooting status: drawn with its values, optional addons folded while absent, a snapshot taken
-- when the page opens and dropped when the settings close, Refresh and the support window's button
---------------------------------------------------------------------------
do
  local function Visible(frame, text)
    if frame.text == text and frame.IsVisible and frame:IsVisible() then return true end
    for _, child in ipairs(frame.children or {}) do
      if Visible(child, text) then return true end
    end
    return false
  end
  local St = R.DiagStatus
  R:OpenSettings("troubleshooting")
  for _, label in ipairs({ "TwichUI version", "Release channel", "Game client", "Core", "Settings window", "Reload needed",
    "Status snapshot", "Support information", "Optional integrations" }) do
    assert(Visible(win, label), label .. " is drawn on the Troubleshooting page")
  end
  assert(Visible(win, "1.60.1 (build 70009)") and Visible(win, "Loaded this session") and Visible(win, "Started"), "the values are drawn")
  assert(not Visible(win, "Skin for Attune"), "integration detail is initially disclosed on demand")
  for _, section in ipairs(UI.View("troubleshooting").sections) do
    if section.header and section.header:GetName()=="Optional integrations" then section.toggle:Fire("OnClick") end
  end
  assert(Visible(win, "Skin for Attune") and Visible(win, "Data bar library (LibDataBroker)"), "all integration detail remains reachable")
  assert(Visible(win, "EllesmereUI") and Visible(win, "RestedXP") and not Visible(win, "EllesmereUI: Color picker"),
    "EllesmereUI is not installed here: one line, not five")
  assert(not Visible(win, "Healthy") and not Visible(win, "Safe"), "no verdict is drawn")
  assert(Visible(win, "Full report"), "diagnostic actions remain with the status workspace")
  -- the snapshot is taken when the page opens, and the next page's navigation leaves it alone
  local snap = St.Current()
  UI.Navigate("troubleshooting")
  assert(St.Current() ~= snap, "going to the page takes a new snapshot")
  snap = St.Current()
  UI.Refresh()
  assert(St.Current() == snap, "redrawing the page does not take another")
  K.rowsById["troubleshooting:status-snapshot"].click()
  assert(St.Current() ~= snap, "Refresh takes a new one")
  -- Support information closes the settings and opens the copy window
  local asked = 0
  local show = R.SupportWindow.Show
  R.SupportWindow.Show = function() asked = asked + 1 return true end
  K.rowsById["troubleshooting:support-information"].click()
  assert(asked == 1 and not UI.IsShown(), "it closes the settings and opens the support window")
  R.SupportWindow.Show = show
  -- closing dropped the snapshot; opening again takes one
  snap = St.Current()
  R.SettingsLauncher.Closed()
  assert(St.Current() ~= snap, "closing the settings drops the snapshot")
  local frames = made
  for _ = 1, 3 do R:OpenSettings("troubleshooting"); UI.Close() end
  assert(made == frames, "opening and closing the page makes nothing new")
  R:OpenSettings("overview")
end

---------------------------------------------------------------------------
-- 1c. Motion: eases only while something is easing, stops cleanly, and respects the preference
---------------------------------------------------------------------------
do
  local M = R.SettingsWidgets.Motion
  local ui = c.TwichUIDB.ui
  UI.Close(); M.Settle()
  assert(M.Count() == 0 and win.alpha == 1, "shut and settled: nothing easing, the window at full opacity")

  -- a Fader eases there, and nothing runs afterwards
  local f = M.Fader(function() end, 0)
  f:To(1, 0.1)
  assert(M.Count() == 1 and f:Active())
  M.Advance(0.04)
  assert(f.value > 0 and f.value < 1, "part of the way")
  f:To(0, 0.1)                      -- reversed mid-way: from where it is, not from the end
  assert(M.Count() == 1 and f.value > 0 and f.value < 1)
  M.Advance(1)
  assert(f.value == 0 and M.Count() == 0 and not f:Active(), "arrived, and the driver is idle")
  f:To(1, 1); M.Settle()
  assert(f.value == 1 and M.Count() == 0, "settling puts it where it was going")

  -- the preference: immediate states, nothing easing; changing it cancels what is easing
  ui.reduceSettingsMotion = true
  f:To(0, 0.1)
  assert(f.value == 0 and M.Count() == 0, "reduced: shown at once")
  ui.reduceSettingsMotion = false
  f:To(1, 1)
  assert(M.Count() == 1)
  local pref = S.variables.TWICHUI_reduceSettingsMotion
  assert(pref and pref:GetValue() == false, "the preference is on Home, off by default")
  pref:SetValue(true)
  assert(M.Count() == 0 and f.value == 1, "changing it settles what was easing")
  pref:SetValue(false)
  assert(ui.reduceSettingsMotion == false)

  -- the window: opens at once, fades in, arrives, closes immediately
  R:OpenSettings("overview")
  assert(win.shown and win.alpha == 0 and M.Count() >= 1, "opening starts a fade, the window is already there")
  UI.Navigate("chronicle")          -- during the window's own fade: no second fade on top
  M.Advance(1)
  assert(win.alpha == 1 and M.Count() == 0, "it arrived and the driver is idle")
  UI.Navigate("pins")
  assert(M.Count() == 1, "a new page's content eases in")
  UI.Navigate("chronicle"); UI.Navigate("gear"); UI.Navigate("chronicleLook", "chronicleLookBgColor")
  assert(M.Count() == 1, "rapid navigation: only the latest page is easing, nothing queued")
  assert(select(1, UI.Selected()) == "chronicleLook")
  M.Advance(1)
  assert(M.Count() == 0)
  UI.Navigate("pins")               -- left mid-arrival...
  UI.Close()                        -- ...and closed
  assert(not win.shown and M.Count() == 0 and win.alpha == 1, "closing is immediate and leaves nothing half-way")
  R:OpenSettings("pins")            -- reopened: shown, not found dim or stuck
  M.Advance(1)
  assert(win.shown and win.alpha == 1 and M.Count() == 0)

  -- reduced motion: no fade on opening or on a page
  UI.Close()
  ui.reduceSettingsMotion = true
  R:OpenSettings("overview")
  assert(win.alpha == 1 and M.Count() == 0, "opens at once")
  UI.Navigate("gear")
  assert(M.Count() == 0, "pages arrive at once")
  ui.reduceSettingsMotion = false
  UI.Close()
end

---------------------------------------------------------------------------
-- 2. Search: across pages, from descriptions only
---------------------------------------------------------------------------
UI.Close()
local Search = R.SettingsSearch
Search.Reset()
local drawn = made
local results = Search.Run("minimap")
assert(#results > 0 and made == drawn, "search draws nothing")
local labels = {}
for _, r in ipairs(results) do labels[#labels + 1] = r.entry.label end
local text = table.concat(labels, " | ")
assert(text:find("Show pins on the minimap", 1, true) and text:find("Pin names on the minimap", 1, true), text)
for _, result in ipairs(results) do
  if result.group == "Settings" then
    assert(result.entry.label:lower():find("minimap"), "direct label matches first among settings")
    break
  end
end
local sparkles = Search.Run("quest item sparkles")
local sparkleRow
for _, result in ipairs(sparkles) do
  if result.entry.row.id == "qolLootSparkles" then sparkleRow = result.entry end
end
assert(sparkleRow and sparkleRow.page == "qol" and made == drawn, "sparkles are searchable without constructing a page")
for _, query in ipairs({ { "herbalism sparkles", "qolHerbSparkles" }, { "mining sparkles", "qolOreSparkles" } }) do
  local found
  for _, hit in ipairs(Search.Run(query[1])) do
    if hit.entry.row and hit.entry.row.id == query[2] then found = hit.entry end
  end
  assert(found and found.page == "qol" and made == drawn, query[1] .. " finds its control without making a page")
end
assert(#Search.Run("") == 0 and #Search.Run("   ") == 0, "an empty query finds nothing")
assert(#Search.Run("xyzzy-nothing") == 0)
assert(#Search.Run("%a+") == 0, "a query is plain text, not a pattern")
local hold = Search.Run("how long the zone card")
assert(hold[1] and hold[1].entry.row.id == "arrivalHold" and Search.Note(hold[1].entry) == nil, "a formerly advanced setting is an ordinary result")
assert(#Search.Run("show advanced options") == 0 or Search.Run("show advanced options")[1].entry.label ~= "Show advanced options", "the removed switch is not found")
-- a control inside a collapsed secondary section: search finds it and opening the result expands its section first
do
  UI.Navigate("sharing")
  local view = UI.View("sharing")
  local sending
  for _, sec in pairs(view.sectionsById) do if sec.header and sec.header:GetName() == "Transport and compatibility" then sending = sec end end
  assert(sending and sending.collapsible, "sharing's transport options are a secondary section")
  sending.expanded = false
  local hit
  for _, r in ipairs(Search.Run("send configurations by")) do if r.entry.page == "sharing" and r.entry.row and r.entry.row.id == "shareTransport" then hit = r end end
  assert(hit, "search finds the transport choice")
  UI.Navigate(hit.entry.page, hit.entry.row.id)
  assert(sending.expanded, "and opening it expands the section that holds it")
  local open
  for _, sec in pairs(view.sectionsById) do if sec.header and sec.header:GetName() == "Addon configurations" then open = sec end end
  assert(open and not open.collapsible, "enabling, receiving and Open stay in the always-open section")
end
-- a secondary page's results name the feature and the tab, and open on that tab
do
  local checked = 0
  for _, e in ipairs(Search.Build()) do
    local page = K.pages[e.page]
    if page.parent then
      local parent = K.pages[page.parent]
      assert(e.context:find(parent.name, 1, true), e.label .. " is under " .. parent.name .. ": " .. e.context)
      if e.kind ~= "page" then assert(e.context:find(K.TabLabel(page), 1, true), e.context) end
      UI.Navigate(e.page, e.row and e.row.id or nil)
      local shown, row = UI.Selected()
      assert(shown == e.page and row == page.parent, e.label)
      checked = checked + 1
    end
  end
  assert(checked > 6, "rows and pages of secondary pages are indexed: " .. checked)
  local found = Search.Run("refreshment shares")
  assert(found[1] and found[1].entry.page == "refreshmentShares" and found[1].entry.kind == "page")
end
-- Search matches whole words or their prefixes, groups related results, and
-- only considers narrowly bounded title typos when no direct result exists.
do
  local results = Search.Run("porta")
  assert(#results > 0, "portal prefix finds real controls")
  for _, hit in ipairs(results) do
    assert(not hit.entry.label:lower():find("important", 1, true), "midword important is unrelated to portal")
  end
  local exact = Search.Run("target portrait")
  assert(#exact > 0 and exact[1].entry.label:lower():find("portrait", 1, true))
  local typo = Search.Run("chroncile")
  assert(#typo > 0 and typo[1].group == "Related", "bounded title typo")
  for _, query in ipairs({"minimap", "sound", "zone card", "chronicle"}) do
    local found = Search.Run(query)
    assert(#found > 0 and #found <= Search.LIMIT)
    for _, result in ipairs(found) do assert(result.group and result.entry.breadcrumb) end
  end
  local mana = Search.Run("mana")
  assert(mana[1] and mana[1].entry.page == "healerWatch" and mana[1].group == "Features",
    "a broad feature query prioritizes its relevant feature")
  local exactSetting = Search.Run("mana messages in chat")
  assert(exactSetting[1] and exactSetting[1].entry.label:lower() == "mana messages in chat",
    "an exact setting query still takes priority")
  local groups=Search.Groups(mana)
  assert(groups[1].name == "Features", "the feature group appears before the settings group")
  local seen,count={},0
  for _, group in ipairs(groups) do
    assert(not seen[group.name], "one heading per result group");seen[group.name]=true
    count=count+#group.results
  end
  assert(count<=10,"initial result group rendering is compact and bounded")
  local expandedCount=0
  for _, group in ipairs(Search.Groups(mana, true)) do expandedCount=expandedCount+#group.results end
  assert(expandedCount==#mana, "all ranked results remain reachable")
  assert(Search.Highlight("Target Portrait","portrait")=="Target |cffffd497Portrait|r","matching title is emphasized")
  assert(K.SameValue({varType=K.BOOL},nil,false), "unset Off equals effective default Off")
  assert(not K.SameValue({varType=K.BOOL},true,false), "real On change stays visible")
end
-- through the window: type, move, Enter
R:OpenSettings("overview")
local box
for _, child in ipairs(win.children[1] and win.children or {}) do end
local function FindEditBox(frame)
  for _, ch in ipairs(frame.children) do
    if ch.kind == "EditBox" and ch.scripts.OnArrowPressed then return ch end
    local found = FindEditBox(ch)
    if found then return found end
  end
end
box = FindEditBox(win)
assert(box, "the search box")
box:SetFocus()
box:SetText("zone card stays")
box.scripts.OnArrowPressed(box, "DOWN"); box.scripts.OnArrowPressed(box, "UP")
local valueBefore = c.TwichUIDB.ui.arrivalHold
box.scripts.OnEnterPressed(box)
assert(box.text == "" and not box.focus, "Enter goes to the result and lets go of the box")
assert(c.TwichUIDB.ui.arrivalHold == valueBefore, "choosing a result changes nothing")
-- Esc in the box: clears first, then lets go; neither closes the window
box:SetFocus(); box:SetText("pins")
box.scripts.OnEscapePressed(box)
assert(box.text == "" and box.focus and win.shown, "first Esc clears")
box.scripts.OnEscapePressed(box)
assert(not box.focus and win.shown, "second Esc lets go of the box")

---------------------------------------------------------------------------
-- 3. Controls write through their features; greyed-out ones say why
---------------------------------------------------------------------------
UI.Navigate("notifications")
local view = (function()
  -- the page's row frames, by setting
  local rows = {}
  local function Walk(frame)
    for _, ch in ipairs(frame.children) do
      if ch.kind == "Button" and ch.twichuiTip then rows[#rows + 1] = ch end
      Walk(ch)
    end
  end
  Walk(win)
  return rows
end)()
assert(#view > 10, "rows are drawn")
local arrivalSetting = S.variables.TWICHUI_arrival
arrivalSetting:SetValue(false)
assert(c.TwichUIDB.modules.arrival == false)
local subzones
for _, row in ipairs(K.pages.notifications.rows) do if row.switch == "arrivalSubzones" then subzones = row end end
assert(not subzones:Enabled() and subzones:DisabledReason():find("Show a title card", 1, true), subzones:DisabledReason())
arrivalSetting:SetValue(true)
-- a slider's own row follows a drag without drawing the page again
UI.Navigate("food")
S.variables.TWICHUI_foodDrinkSize:SetValue(44)
assert(R.FoodDrink.Get("size") == 44)

---------------------------------------------------------------------------
-- 4. Reset this page: asks, names its scope, resets only that page; pins untouched
---------------------------------------------------------------------------
c.C_Map = c.C_Map or {}
c.C_Map.GetMapInfo = function(id) return { mapID = id, name = "Map " .. id } end
assert(R.Pins.AddLocal({ map = 1429, x = 1, y = 2, name = "Kept", kept = true }))
local pinsBefore = #R.Pins.LocalPins()
local asked
c.StaticPopup_Show = function(key, text) asked = { key = key, text = text, dlg = c.StaticPopupDialogs[key] } return {} end
c.TwichUIDB.ui.chronicleClock = "24"
UI.Navigate("food")
local resetButton
local function FindButton(frame, label)
  for _, ch in ipairs(frame.children) do
    if ch.text and type(ch.text) == "table" and ch.text.text == label and ch.scripts.OnClick and ch:IsVisible() then return ch end
    local found = FindButton(ch, label)
    if found then return found end
  end
end
resetButton = FindButton(win, "Reset all page settings") or FindButton(win, "Reset this page")
assert(resetButton, "the page has a reset")
-- The window is drawn with the framed look (FrameLook.lua): its shell under its own text, and one bevel on every button.
local function Textures(frame)
  local n = 0
  for _, ch in ipairs(frame.children or {}) do if ch.kind == "Texture" then n = n + 1 end end
  return n
end
assert(win.shell and win.shell.corner and win.shell.edge and win.shell.parent == win, "the window's frame is the shared shell, on a frame of its own")
assert(not win.twichShell and not win.twichBand, "...and not the older rim and band as well")
assert(resetButton.twichLook and resetButton.twichLook.bevel.lit, "the settings' buttons are the framed look's")
assert(resetButton.twichCraft.skin == "button" and resetButton.twichLook.bevel.lit.alpha == 0, "quiet shared reset artwork replaces the old bevel")
local function FindText(frame, label)
  for _, ch in ipairs(frame.children or {}) do
    if type(ch.text) == "table" and ch.text.text == label and ch.kind == "Button" then return ch end
    local found = FindText(ch, label)
    if found then return found end
  end
end
local reloadButton = FindText(win, "Reload now")
assert(reloadButton, "the footer has its reload button")
assert(reloadButton.twichLook and reloadButton.twichCraft ~= nil, "the footer's button too: " .. tostring(reloadButton.twichLook) .. " " .. Textures(reloadButton))
resetButton.scripts.OnClick(resetButton)
assert(asked and asked.text:find("Food and drink", 1, true) and asked.text:find("map pins", 1, true), "it names the page and what it leaves alone")
assert(R.FoodDrink.Get("size") == 44, "nothing happens before it is accepted")
asked.dlg.OnAccept()
assert(R.FoodDrink.Get("size") == R.FoodDrink.DEFAULTS.size, "the page's settings are back to their defaults")
assert(c.TwichUIDB.ui.chronicleClock == "24", "other pages are not touched")
assert(#R.Pins.LocalPins() == pinsBefore, "pins are not touched")

---------------------------------------------------------------------------
-- 4b. A color swatch drives the game's picker the way the game's own swatches do: it must have what the
-- picker calls on it (SetColorRGB), follows the wheel, and a Cancel puts the old color back
---------------------------------------------------------------------------
do
  local picker = { shown = false }
  function picker:IsShown() return self.shown end
  function picker:GetColorRGB() return self.cur.r, self.cur.g, self.cur.b end
  function picker:GetPreviousValues() return self.prev.r, self.prev.g, self.prev.b end
  -- as Forever's ColorPickerFrameMixin:SetupColorPickerAndShow does: remember, then select the starting color,
  -- which runs the swatch function and calls SetColorRGB on the swatch it was opened from
  function picker:SetupColorPickerAndShow(info)
    self.info, self.shown = info, true
    self.prev = { r = info.r, g = info.g, b = info.b }
    self.cur = { r = info.r, g = info.g, b = info.b }
    self:Select(info.r, info.g, info.b)
  end
  function picker:Select(r, g, b)
    self.cur = { r = r, g = g, b = b }
    if self.info.swatchFunc then self.info.swatchFunc() end
    if self.info.swatch then self.info.swatch:SetColorRGB(r, g, b) end
  end
  c.ColorPickerFrame = picker

  UI.Navigate("chronicleLook", "chronicleLookBgColor")
  local swatch
  local function Walk(frame)
    for _, ch in ipairs(frame.children) do
      if rawget(ch, "SetColorRGB") and ch:IsVisible() and not swatch then swatch = ch end
      Walk(ch)
    end
  end
  Walk(win)
  assert(swatch, "the page has a color swatch")
  local setting = S.variables.TWICHUI_chronicleLookBgColor   -- the first swatch on the page
  local original = setting:GetValue()
  swatch.scripts.OnClick(swatch)
  assert(picker.info.swatch == swatch and picker.shown, "it opens the game's picker for itself")
  assert(setting:GetValue() == original, "opening it changes nothing")
  picker:Select(0.2, 0.4, 0.6)
  assert(setting:GetValue() == "ff336699", "the wheel sets the color: " .. tostring(setting:GetValue()))
  picker.info.cancelFunc()
  assert(setting:GetValue() == original, "Cancel puts the old color back")
  picker.shown = false
  c.ColorPickerFrame = nil
end

---------------------------------------------------------------------------
-- 4b2. Notification appearance (TwichUI_Settings/pages/Notifications.lua, modules/NotifyLook.lua): the page edits
-- the shared look or one card; a card that follows the shared look is greyed out and says so; a color edit that is
-- cancelled puts the card's look back; a preview card stays up while it is edited
---------------------------------------------------------------------------
do
  local NL, N = R.NotifyLook, R.Notify
  local K = S.K
  local scope, own = S.variables.TWICHUI_notifyLookScope, S.variables.TWICHUI_notifyLookOwn
  local title = S.variables.TWICHUI_notifyLookTitleColor
  UI.Navigate("notificationsLook")
  assert(UI.Selected() == "notificationsLook", "the page is a tab of Notifications")
  assert(K.pages.notificationsLook.parent == "notifications", "under Notifications")
  assert(NL.Scope() == "shared" and K.rowsById.notifyLookTitleColor:Enabled(), "the shared look is edited at first")
  assert(not K.rowsById.notifyLookOwn:Shown(), "the shared look has no 'own look' switch")
  assert(K.rowsById.notifyLookBodyColor:Shown(), "and every color")

  scope:SetValue("arrival")
  local row = K.rowsById.notifyLookTitleColor
  assert(NL.Scope() == "arrival" and K.rowsById.notifyLookOwn:Shown(), "a card has the switch")
  assert(not row:Enabled() and row:DisabledReason():find("follows the shared look", 1, true), "its settings are greyed out and say why")
  assert(not K.rowsById.notifyLookBodyColor:Shown(), "the zone card has no main text, so no color for it")
  local before = title:GetValue()
  title:SetValue("ff102030")
  assert(title:GetValue() == before and c.TwichUIDB.ui.notifyLookArrival == nil, "a value for a card that follows the shared look is refused, and nothing is saved")
  assert(c.TwichUIDB.ui.notifyLook == nil, "choosing a card changed nothing")

  own:SetValue(true)
  assert(NL.Own("arrival") and row:Enabled(), "with its own look the settings are open")
  assert(K.rowsById.notifyLookPadding:Enabled() == false and K.rowsById.notifyLookPadding:DisabledReason():find("opacity", 1, true),
    "padding waits for a backdrop")
  S.variables.TWICHUI_notifyLookBgOpacity:SetValue(30)
  assert(K.rowsById.notifyLookPadding:Enabled(), "and opens once there is one")
  S.variables.TWICHUI_notifyLookBgOpacity:SetValue(0)
  assert(NL.Get("arrival", "bgOpacity") == 0, "zero stays zero")

  -- the Show button puts the real card up, and a color edit is live on it, and Cancel puts it back
  local picker = { shown = false }
  function picker:IsShown() return self.shown end
  function picker:GetColorRGB() return self.cur.r, self.cur.g, self.cur.b end
  function picker:SetupColorPickerAndShow(info)
    self.info, self.shown = info, true
    self.cur = { r = info.r, g = info.g, b = info.b }
    if info.swatchFunc then info.swatchFunc() end
  end
  c.ColorPickerFrame = picker
  UI.Navigate("notificationsLook", "notificationsLook:zone-arrival-card")
  local show = FindButton(win, "Show")
  assert(show, "a Show button for each card")
  show.scripts.OnClick(show)
  assert(NL.Pinned("arrival") and N.State().active[1] == "arrival:preview", "the zone card is up as a preview")
  assert(FindButton(win, "Hide"), "its button now says Hide")
  UI.Navigate("notificationsLook", "notifyLookTitleColor")
  local swatch
  local function Walk(frame)
    for _, ch in ipairs(frame.children) do
      if rawget(ch, "SetColorRGB") and ch:IsVisible() and not swatch then swatch = ch end
      Walk(ch)
    end
  end
  Walk(win)
  assert(swatch, "the title color swatch")
  local original = NL.Get("arrival", "titleColor")
  swatch.scripts.OnClick(swatch)
  picker.cur = { r = 0.2, g = 0.4, b = 0.6 }
  picker.info.swatchFunc()
  assert(NL.Get("arrival", "titleColor") == "ff336699", "the wheel edits the card's own look live")
  assert(NL.Get("training", "titleColor") == original, "and no other card's")
  picker.info.cancelFunc()
  assert(NL.Get("arrival", "titleColor") == original, "Cancel puts the card's look back")
  assert(NL.Pinned("arrival"), "the preview is still up")
  picker.shown = false
  c.ColorPickerFrame = nil

  -- the resets say what they cover, and do only that
  NL.Set("arrival", "textScale", 120)
  S.variables.TWICHUI_notifyLookScope:SetValue("shared")
  NL.Set("shared", "textScale", 90)
  scope:SetValue("arrival")
  UI.Navigate("notificationsLook", "notificationsLook:reset-this-card")
  local resets = {}
  local function Collect(frame)
    for _, ch in ipairs(frame.children) do
      if ch.text and type(ch.text) == "table" and ch.text.text == "Reset" and ch.scripts.OnClick and ch:IsVisible() then resets[#resets + 1] = ch end
      Collect(ch)
    end
  end
  Collect(win)
  assert(#resets >= 2, "a reset for the shared look and one for the card")
  asked = nil
  resets[2].scripts.OnClick(resets[2])
  assert(asked and asked.text:find("Zone arrival card", 1, true) and asked.text:find("shared look", 1, true), "it names the card and what is left alone")
  assert(NL.Own("arrival"), "nothing happens before it is accepted")
  asked.dlg.OnAccept()
  assert(not NL.Own("arrival") and c.TwichUIDB.ui.notifyLookArrival == nil, "the card follows the shared look again, its own forgotten")
  assert(NL.Get("arrival", "textScale") == 90 and c.TwichUIDB.ui.notifyLook.textScale == 90, "the shared look was not touched")
  assert(c.TwichUIDB.modules.arrival == true, "whether the card is on is not touched")
  scope:SetValue("shared")
  asked = nil
  resets = {}
  Collect(win)
  resets[1].scripts.OnClick(resets[1])
  assert(asked and asked.text:find("Cards with a look of their own keep it", 1, true), "the shared reset says what it leaves")
  asked.dlg.OnAccept()
  assert(c.TwichUIDB.ui.notifyLook == nil, "the shared look is back to the defaults")
  NL.ClearPreviews()
  assert(not NL.Pinned("arrival"), "Hide all previews puts them away")
  UI.Navigate("overview")
end

---------------------------------------------------------------------------
-- 4c. EllesmereUI's color picker, when it is there: the same swatches open it instead of the game's, with the
-- same live preview, confirm and cancel; a stand-in that answers as EllesmereUIOptions' picker does (callbacks
-- take no arguments and read the frame; Cancel, click-away and the close box call cancelFunc, some of them
-- twice; OK fires swatchFunc and hides without cancelFunc; opening over an open one cancels it)
---------------------------------------------------------------------------
do
  local game = { shown = false }
  function game:IsShown() return self.shown end
  function game:GetColorRGB() return self.cur.r, self.cur.g, self.cur.b end
  function game:SetupColorPickerAndShow(info)
    self.info, self.shown, self.cur = info, true, { r = info.r, g = info.g, b = info.b }
    game.opened = (game.opened or 0) + 1
  end
  c.ColorPickerFrame = game

  local frame = Fake("Frame"); frame.shown = false
  local live, confirmed, shows, lastOpen = nil, false, 0, nil
  local cur = { r = 0, g = 0, b = 0 }
  function frame:GetColorRGB() return cur.r, cur.g, cur.b end
  frame.scripts.OnHide = function()
    if not confirmed and live and live.cancelFunc then live.cancelFunc() end
    confirmed = false
  end
  local eui = {}
  function eui:ShowColorPicker(info, anchor)
    if frame.shown and live and live.cancelFunc then live.cancelFunc() end
    live, lastOpen = info, { info = info, anchor = anchor }
    cur = { r = info.r, g = info.g, b = info.b }
    shows = shows + 1
    c.EllesmereUIColorPicker = frame   -- built by its first open
    frame.shown = true
  end
  local function Select(r, g, b) cur = { r = r, g = g, b = b }; if live.swatchFunc then live.swatchFunc() end end
  local function OK() live.swatchFunc(); confirmed = true; frame:Hide() end
  local function CancelBtn() confirmed = false; frame:Hide() end
  local function CloseBox() if live.cancelFunc then live.cancelFunc() end; frame:Hide() end

  local function Swatches()
    local list = {}
    local function Walk(f)
      for _, ch in ipairs(f.children) do
        if rawget(ch, "SetColorRGB") and ch:IsVisible() then list[#list + 1] = ch end
        Walk(ch)
      end
    end
    Walk(win)
    return list
  end
  local function Click(sw) sw.scripts.OnClick(sw) end

  UI.Navigate("chronicleLook", "chronicleLookBgColor")
  local list = Swatches()
  assert(#list >= 2, "the page has two swatches")
  local bg = S.variables.TWICHUI_chronicleLookBgColor
  local original = bg:GetValue()
  local writes = 0
  local plain = bg.SetValue
  bg.SetValue = function(self, v) writes = writes + 1; return plain(self, v) end

  -- EllesmereUI there but its options not loaded (no picker method yet): the game's picker, as before
  c.EllesmereUI = { PP = {} }
  Click(list[1])
  assert(game.shown and game.opened == 1 and shows == 0, "without ShowColorPicker the game's picker opens")
  game.info.cancelFunc(); game.shown = false
  assert(bg:GetValue() == original)

  -- and with it
  c.EllesmereUI = eui
  c.EllesmereUIColorPicker = frame
  writes = 0
  Click(list[1])
  assert(frame.shown and shows == 1 and game.opened == 1, "EllesmereUI's picker opens, not the game's")
  assert(lastOpen.anchor == list[1], "anchored on the swatch")
  local rgb = { R.SettingsWidgets.ParseHex(original) }
  assert(lastOpen.info.r == rgb[1] and lastOpen.info.g == rgb[2] and lastOpen.info.b == rgb[3],
    "it starts on the swatch's current color")
  assert(lastOpen.info.hasOpacity == false, "no opacity: these colors are opaque")
  assert(bg:GetValue() == original and writes == 0, "opening changes nothing")
  Select(0.2, 0.4, 0.6)
  assert(bg:GetValue() == "ff336699" and writes == 1, "the preview goes through the setting: " .. tostring(bg:GetValue()))
  Select(0.2, 0.4, 0.6)
  assert(writes == 1, "the same color twice is one write")
  OK()
  assert(not frame.shown and bg:GetValue() == "ff336699" and writes == 1, "OK keeps it, with no write of its own")
  bg:SetValue(original); writes = 0

  -- Cancel, however it is done, puts the color back once
  for name, how in pairs({ cancel = CancelBtn, close = CloseBox }) do
    Click(list[1]); Select(1, 0, 0)
    assert(bg:GetValue() == "ffff0000", name)
    how()
    assert(not frame.shown and bg:GetValue() == original, name .. " puts the old color back")
  end
  writes = 0
  Click(list[1])
  CancelBtn()
  assert(writes == 0, "cancelling what never changed writes nothing")

  -- a color given by the picker as exactly the starting one is not a change
  Click(list[1])
  Select(rgb[1], rgb[2], rgb[3])
  assert(writes == 0 and bg:GetValue() == original, "the starting color again changes nothing")
  CancelBtn(); bg:SetValue(original); writes = 0

  -- another swatch opened while one is open: the first is put back, the second is its own edit
  local other
  local before = {}
  for k, v in pairs(S.variables) do if k:find("^TWICHUI_chronicleLook.*Color$") then before[k] = v:GetValue() end end
  Click(list[1]); Select(0, 1, 0)
  assert(bg:GetValue() == "ff00ff00")
  Click(list[2])
  assert(bg:GetValue() == original, "the first swatch's color is back when another is opened")
  assert(frame.shown and lastOpen.anchor == list[2], "the picker is now the second swatch's")
  Select(0, 0, 1)
  local changed = {}
  for k, v in pairs(S.variables) do
    if before[k] and v:GetValue() ~= before[k] then changed[#changed + 1] = k end
  end
  assert(#changed == 1 and changed[1] ~= "TWICHUI_chronicleLookBgColor", "only the second swatch's setting changed")
  other = S.variables[changed[1]]
  CancelBtn()
  assert(other:GetValue() == before[changed[1]], "and Cancel puts that one back")

  -- the window closing, or another page shown, during an edit
  Click(list[1]); Select(1, 1, 0)
  win:Hide()
  assert(not frame.shown and bg:GetValue() == original, "closing the window puts the old color back and puts the picker away")
  UI.Open("chronicleLook")
  list = Swatches()
  Click(list[1]); Select(1, 1, 0)
  UI.Navigate("food")
  assert(not frame.shown and bg:GetValue() == original, "showing another page does the same")
  UI.Navigate("chronicleLook", "chronicleLookBgColor")
  list = Swatches()

  -- EllesmereUI installed but its picker not loaded yet: the first click has EllesmereUI load it (EnsureLoaded)
  -- and the picker opens a frame later, with the game's never involved
  do
    local loads = 0
    local lazy = {}
    function lazy:EnsureLoaded() loads = loads + 1; self.ShowColorPicker = eui.ShowColorPicker end
    c.EllesmereUI, c.EllesmereUIColorPicker = lazy, nil
    local s0, g0 = shows, game.opened or 0
    Click(list[1])
    assert(loads == 1 and shows == s0 and not frame.shown and not game.shown, "the first click loads EllesmereUI's picker, opening next frame")
    FlushTimers()
    assert(frame.shown and shows == s0 + 1 and (game.opened or 0) == g0 and lastOpen.anchor == list[1], "then it opens EllesmereUI's picker")
    Select(0.1, 0.2, 0.3)
    assert(bg:GetValue() == "ff1a334d")
    CancelBtn()
    assert(bg:GetValue() == original)
    Click(list[1])
    assert(loads == 1 and frame.shown and shows == s0 + 2, "loaded once, opened at once after")
    CancelBtn()

    -- given up before the frame passes: nothing opens
    lazy.ShowColorPicker, c.EllesmereUIColorPicker, loads = nil, nil, 0
    s0 = shows
    Click(list[1])
    R.SettingsWidgets.ColorPicker.Cancel()
    FlushTimers()
    assert(loads == 1 and shows == s0 and not frame.shown and bg:GetValue() == original, "an edit given up while it loads does not open")

    -- in combat it is not loaded: the game's picker, and loaded later out of combat
    lazy.ShowColorPicker, loads, g0 = nil, 0, game.opened or 0
    c.InCombatLockdown = function() return true end
    Click(list[1])
    assert(loads == 0 and game.shown and game.opened == g0 + 1, "in combat the game's picker opens and nothing is loaded")
    game.info.cancelFunc(); game.shown = false
    c.InCombatLockdown = function() return false end
    Click(list[1])
    FlushTimers()
    assert(loads == 1 and frame.shown, "out of combat it is loaded")
    CancelBtn()

    -- a load that leaves no picker: the game's, and not tried again
    lazy.ShowColorPicker, loads, g0 = nil, 0, game.opened or 0
    lazy.EnsureLoaded = function() loads = loads + 1 end
    Click(list[1])
    assert(loads == 1 and game.shown and game.opened == g0 + 1, "a load that gave no picker falls back to the game's")
    game.info.cancelFunc(); game.shown = false
    Click(list[1])
    assert(loads == 1 and game.opened == g0 + 2, "and is not tried again")
    game.info.cancelFunc(); game.shown = false
    assert(bg:GetValue() == original)
    c.EllesmereUI = eui
  end

  -- a picker that does not open (its frame stays down): the game's takes over, nothing half-applied
  local quiet = c.EllesmereUI
  c.EllesmereUI = { ShowColorPicker = function() end }
  game.opened = 0
  Click(list[1])
  assert(game.shown and game.opened == 1, "an EllesmereUI picker that did not show falls back to the game's")
  game.cur = { r = 0.5, g = 0.5, b = 0.5 }; game.info.swatchFunc()
  assert(bg:GetValue() == "ff808080", "the fallback picker previews through the setting")
  game.info.cancelFunc(); game.shown = false
  assert(bg:GetValue() == original, "and cancels")
  -- one that errors: reported, then the same fallback
  local faults = {}
  local realFault = R.Fault
  R.Fault = function(what, err) faults[#faults + 1] = what end
  c.EllesmereUI = { ShowColorPicker = function() error("boom") end }
  Click(list[1])
  assert(#faults == 1 and game.shown and game.opened == 2, "an erroring picker is reported and the game's opens")
  game.info.cancelFunc(); game.shown = false
  R.Fault = realFault
  c.EllesmereUI = quiet

  -- a profile change during an edit: the picker is put away, and nothing it holds can write into the new profile
  local function Pick()
    local sw = Swatches()[1]
    Click(sw)
    return sw
  end
  Pick()
  live = lastOpen.info
  local staleSwatch, staleCancel = live.swatchFunc, live.cancelFunc
  cur = { r = 1, g = 0, b = 1 }; staleSwatch()
  assert(bg:GetValue() == "ffff00ff")
  assert(R.Profiles.Create("PickerTest"))
  assert(not frame.shown, "a profile change puts the picker away")
  local inNew = bg:GetValue()
  staleSwatch(); staleCancel()
  assert(bg:GetValue() == inNew, "a callback from the old edit writes nothing into the new profile")
  assert(R.Profiles.Switch("Default"))
  bg:SetValue(original)
  assert(R.Profiles.Delete("PickerTest"))

  bg.SetValue = plain
  c.EllesmereUI, c.EllesmereUIColorPicker, c.ColorPickerFrame = nil, nil, nil
end

---------------------------------------------------------------------------
-- 5. Esc: the list first, then the window; never while the color picker is open
---------------------------------------------------------------------------
local Wg = R.SettingsWidgets
-- The layout is chosen on picture tiles: greyed with the buttons off, and a click writes once they are on.
UI.Navigate("food", "foodDrinkLayout")
local tile = FindButton(win, "Stacked")
assert(tile, "the layout choices show by name")
assert(not tile.enabled and R.FoodDrink.Get("layout") == "horizontal", "greyed out while the buttons are off")
S.variables.TWICHUI_foodDrink:SetValue(true)
assert(tile.enabled, "usable once the buttons are on")
tile.scripts.OnClick(tile)
assert(R.FoodDrink.Get("layout") == "vertical" and not Wg.MenuShown(), "a tile writes its choice without a list")
S.variables.TWICHUI_foodDrinkLayout:SetValue("horizontal")
-- A list, for Esc: the alert volume channel.
UI.Navigate("hazard")
local dropdown = FindButton(win, "Sound effects")
assert(dropdown, "the channel dropdown shows its choice by name")
dropdown.scripts.OnClick(dropdown)
assert(not Wg.MenuShown(), "greyed out while the alerts are off: no list")
S.variables.TWICHUI_hazardAlerts:SetValue(true)
dropdown.scripts.OnClick(dropdown)
assert(Wg.MenuShown(), "the list opens")
assert(PressEsc() and not Wg.MenuShown() and win.shown, "Esc puts the list away and leaves the window")
c.ColorPickerFrame = Fake("Frame")
assert(PressEsc() and not c.ColorPickerFrame:IsShown() and win.shown, "with the color picker open, Esc closes the picker only")
do
  local originalPage, originalMI = R.MagicInventoryPage, R.MagicInventory
  local focused, picker = true, false
  R.MagicInventoryPage = { CloseItemFilters = function() if focused then focused = false; return true end return false end }
  R.MagicInventory = { Picker = { IsShown = function() return picker end } }
  assert(PressEsc() and not focused and win.shown, "Escape closes the focused item editor before its parent settings window")
  picker = true
  assert(not PressEsc() and win.shown, "the settings Escape proxy leaves a native bag picker to its own close path")
  R.MagicInventoryPage, R.MagicInventory = originalPage, originalMI
end
local closed = 0
R.OnSettingsClosed(function() closed = closed + 1 end)
assert(PressEsc() and not win.shown and closed == 1, "then the window, and its previews are told")
assert(not PressEsc(), "nothing of ours left to close")

---------------------------------------------------------------------------
-- 6. Profiles: the footer and the page follow a switch, without stale values
---------------------------------------------------------------------------
R:OpenSettings("profiles")
assert(R.Profiles.Create("Second"))
assert(R.Profiles.Current() == "Second")
assert(R.Profiles.Switch("Default"))

---------------------------------------------------------------------------
-- 6b. The finishing pass: Home's wording and height, the scroll bar only where there is something to scroll,
-- Notifications' one introduction, and the tabs
---------------------------------------------------------------------------
do
  local function Find(frame, pred)
    if pred(frame) then return frame end
    for _, ch in ipairs(frame.children or {}) do
      local found = Find(ch, pred)
      if found then return found end
    end
  end
  local function Texts(frame, out)
    out = out or {}
    if frame.shown == false then return out end   -- a page or row not drawn now
    if type(frame.text) == "string" and frame.text ~= "" then out[#out + 1] = frame.text end
    if type(frame.text) == "table" and type(frame.text.text) == "string" then out[#out + 1] = frame.text.text end
    for _, ch in ipairs(frame.children or {}) do Texts(ch, out) end
    return out
  end
  local function Has(frame, text)
    for _, t in ipairs(Texts(frame)) do if t == text then return true end end
    return false
  end
  local viewport = 660 - (54 + 10) - (38 + 8)   -- the window's height less its header and footer (Window.lua)
  local scroll = Find(win, function(f) return f.kind == "ScrollFrame" and f.scrollBarHideable ~= nil end)
  assert(scroll and scroll.scrollBarHideable, "the content's scroll bar hides while nothing overflows")

  UI.Navigate("overview")
  local home=UI.View("overview").hero
  home.utilities=false;UI.Layout(UI.View("overview"))
  assert(Has(win,"General & help"), "Home keeps the utility disclosure available")
  home.views.utilities:Fire("OnClick")
  assert(Has(win, "Show welcome") and Has(win, "View commands"), "Home utilities retain descriptive help actions")
  home.views.utilities:Fire("OnClick")
  assert(not Has(win, "List"), "actions keep descriptive labels")
  -- Home opens with its three ways in at the top (its feature list is long enough to scroll below them)
  local homeHeight = scroll.child.h
  assert(homeHeight > 0, "Home is drawn: " .. homeHeight)
  assert(Has(win, "Explore TwichUI") and Has(win, "Customize") and Has(win, "What's New") and Has(win, "Changed settings"),
    "Settings Center opens with directory, appearance and changed settings")
  local blurb = false
  for _, t in ipairs(Texts(win)) do
    if t:find("Reset this page's settings to their defaults", 1, true) then blurb = true end
    assert(not t:find("Restore defaults:", 1, true), "the long scope sentence is not drawn")
  end
  assert(not blurb and UI.View("overview").reset.button.twichuiTip.title == "Restore this page's defaults", "scope help stays with the quiet Reset action")

  UI.Navigate("notifications")
  assert(scroll.child.h < viewport, "the focused notification task fits without scrolling: " .. scroll.child.h)
  UI.Navigate("qol")
  assert(scroll.child.h > viewport, "a long feature collection still scrolls")
  UI.Navigate("notifications", "arrivalReducedMotion")
  assert(Has(win, "Accessibility") and Has(win, "Reduced motion"), "Notifications has an Accessibility section")
  for _, t in ipairs(Texts(win)) do
    assert(not t:find("Small, quiet cards near the edges of the screen", 1, true), "the introduction is not said twice")
  end
  -- its tabs: the shown one is not a link; the other goes to its page
  local tabs = {}
  Find(win, function(f)
    if f.kind == "Button" and type(f.text) == "table" and (f.text.text == "General" or f.text.text == "Appearance") and f.twichCraft and f:IsVisible() then
      tabs[f.text.text] = f
    end
  end)
  assert(tabs.General and tabs.Appearance, "both tabs are drawn")
  assert(tabs.General.scripts.OnClick == nil and tabs.General.twichSelected, "the shown tab is marked and does nothing")
  assert(tabs.Appearance.scripts.OnClick and not tabs.Appearance.twichSelected, "the other is a way to its page")
  tabs.Appearance.scripts.OnClick(tabs.Appearance)
  assert(select(1, UI.Selected()) == "notificationsLook", "choosing a tab goes to its page")
  UI.Navigate("overview")
end

---------------------------------------------------------------------------
-- 7. The game's AddOns entry: one page with one button that opens the window
---------------------------------------------------------------------------
UI.Close()
local launcher = S.registered()
assert(launcher and launcher.name == "TwichUI" and launcher.frame, "one entry in the AddOns list")
local exited
c.SettingsPanel = Fake("Frame")
c.SettingsPanel.HasUnappliedSettings = function() return false end
c.SettingsPanel.ExitWithCommit = function(self, skip) exited = skip; self:Hide() end
launcher.frame:Show()
local open = FindButton(launcher.frame, "Open TwichUI Settings")
assert(open, "an Open TwichUI Settings button")
local settingsRows = 0
for _, ch in ipairs(launcher.frame.children) do if ch.kind == "CheckButton" or ch.kind == "Slider" then settingsRows = settingsRows + 1 end end
assert(settingsRows == 0, "and no settings of its own")
open.scripts.OnClick(open)
assert(win.shown and exited == true and not c.SettingsPanel.shown, "it opens TwichUI's window and closes the game's options without the Game Menu")
UI.Close()
-- the game's options have changes of their own waiting: they are left open, ours opens in front
c.SettingsPanel:Show(); exited = nil
c.SettingsPanel.HasUnappliedSettings = function() return true end
open.scripts.OnClick(open)
assert(win.shown and exited == nil and c.SettingsPanel.shown, "unapplied game settings are left for the player")
UI.Close()
assert(#R.SettingsLauncher.closers > 0)
---------------------------------------------------------------------------
-- 5. Feedback: what waits for a reload, why a control is unavailable, what a reset or an integration means
---------------------------------------------------------------------------
do
  local function Shown(frame, fragment)
    if type(frame.text) == "string" and frame.text:find(fragment, 1, true) and frame:IsVisible() then return true end
    for _, child in ipairs(frame.children or {}) do
      if Shown(child, fragment) then return true end
    end
    return false
  end
  local W = R.Switches
  local popupsBefore = S.popups

  -- 5a. Reload: one record (Switches.lua), shown next to the control and in the footer, cleared when reverted
  UI.Close(); R:OpenSettings("overview", "media")
  assert(not W.ReloadPending() and not Shown(win, "Reload your UI to apply"), "nothing waits to begin with")
  local media0, quiet0 = R:Enabled("media"), R:Enabled("quietLogin")
  R:SetEnabled("media", not media0)
  assert(W.IsPending("media") and W.ReloadPending(), "a changed switch that needs a reload is pending")
  assert(Shown(win, "Reload your UI to apply this change."), "the control says so beside it")
  assert(Shown(win, "Reload your UI to apply: Custom fonts and sounds."), "the footer names it")
  assert(not Shown(win, "and 1 more"), "one thing waits")
  R:SetEnabled("quietLogin", not quiet0)
  assert(Shown(win, "Reload your UI to apply: Custom fonts and sounds and 1 more."), "the footer counts the rest")
  assert(S.popups == popupsBefore, "with the window open it is a notice, not a question, and never an automatic reload")
  R:SetEnabled("media", media0)
  assert(not W.IsPending("media") and W.IsPending("quietLogin"), "turned back before a reload, it no longer waits")
  assert(Shown(win, "Reload your UI to apply: Hide addon welcome messages."), "the footer follows")
  R:SetEnabled("quietLogin", quiet0)
  assert(not W.ReloadPending() and not Shown(win, "Reload your UI to apply"), "nothing waits again, anywhere")

  -- a profile change moves what waits: a profile whose value is what loaded clears it, and coming back restores it
  do
    local P = R.Profiles
    local home = P.Current()
    R:SetEnabled("quietLogin", not quiet0)
    assert(W.IsPending("quietLogin") and Shown(win, "Reload your UI to apply: Hide addon welcome messages."), "set up: pending in this profile")
    local made = P.Create("Plain")   -- the default settings, which are what this session loaded with
    assert(made, "set up: a profile of defaults")
    assert(R:Enabled("quietLogin") == R.DEFAULT_MODULES.quietLogin)
    assert(W.IsPending("quietLogin") == (R.DEFAULT_MODULES.quietLogin ~= quiet0), "switching profiles re-reads it")
    P.Switch(home)
    assert(W.IsPending("quietLogin") and Shown(win, "Reload your UI to apply: Hide addon welcome messages."), "and back again it waits again")
    R:SetEnabled("quietLogin", quiet0)
    assert(not W.ReloadPending(), "reverted in the profile, nothing waits")
    P.Delete("Plain")
  end

  -- clicking is not enough: a switch set to the value the UI loaded with is never pending
  R:SetEnabled("media", media0)
  assert(not W.IsPending("media"), "setting what is already so waits for nothing")

  -- 5b. A page reset names what it turns on or off, and the reload it needs; it clears what it undoes
  local function Ask(button)
    asked = nil
    button.scripts.OnClick(button)
    return asked
  end
  UI.Navigate("overview")
  R:SetEnabled("media", not R.DEFAULT_MODULES.media)
  local resetPage = FindButton(win, "Reset this page")
  assert(resetPage, "Home has a reset")
  local q = Ask(resetPage)
  assert(q and q.text:find("of the", 1, true) and q.text:find("settings shown here differ", 1, true), "it counts what differs")
  assert(q.text:find("Custom fonts and sounds", 1, true), "it names the switch that changes")
  assert(q.text:find(R.DEFAULT_MODULES.media and "Turns on:" or "Turns off:", 1, true), "and which way")
  assert(not q.text:find("reload your UI", 1, true), "putting back a change not yet reloaded for needs no reload: it clears")
  -- when the session loaded with something else, the default is the change that needs one
  W.atLoad.media = not R.DEFAULT_MODULES.media
  q = Ask(resetPage)
  assert(q.text:find("Takes effect after you reload your UI: \"Custom fonts and sounds\". Nothing reloads by itself.", 1, true), q.text)
  W.atLoad.media = media0
  q = Ask(resetPage)
  q.dlg.OnAccept()
  assert(R:Enabled("media") == R.DEFAULT_MODULES.media, "the switch is back to its default")
  assert(W.IsPending("media") == (R.DEFAULT_MODULES.media ~= media0), "pending follows what the session loaded with")
  R:SetEnabled("media", media0)
  assert(not W.ReloadPending(), "back to what loaded: nothing waits")
  -- when nothing differs, nothing is asked
  local allDefault = FindButton(win, "Reset this page")
  q = Ask(allDefault)
  if q then q.dlg.OnAccept(); q = Ask(allDefault) end
  assert(q == nil, "a page already at its defaults asks nothing and changes nothing")

  -- 5c. A section reset asks first and says what it covers and what differs
  UI.Navigate("food")
  R.FoodDrink.Set("size", 50)
  local sectionReset
  for _, row in ipairs(K.pages.food.rows) do
    if row.kind == "button" and row.data.name == "Appearance" then sectionReset = row end
  end
  assert(sectionReset and sectionReset.reset and sectionReset.data.buttonText == "Reset", "Food and drink's appearance reset")
  asked = nil
  sectionReset.click()
  assert(asked and asked.key == "TWICHUI_SETTINGS_RESET_SECTION", "it asks")
  assert(asked.text:find("The place is kept", 1, true), "with the feature's own sentence about what is kept")
  assert(asked.text:find("1 of the", 1, true), "and how many shown here differ: " .. asked.text)
  assert(R.FoodDrink.Get("size") == 50, "nothing happens before it is accepted")
  asked.dlg.OnAccept()
  assert(R.FoodDrink.Get("size") == R.FoodDrink.DEFAULTS.size, "accepted, it resets")

  -- 5d. Combat: profile changes are greyed out with the reason, and follow combat starting and ending
  UI.Navigate("profiles")
  local newProfile = K.rowsById["profiles:new-profile"]
  assert(newProfile and newProfile:Enabled() and not Shown(win, "Profile changes wait until combat ends."), "available out of combat")
  c.InCombatLockdown = function() return true end
  c.FireEvent("PLAYER_REGEN_DISABLED")
  assert(not newProfile:Enabled() and newProfile:DisabledReason() == "Profile changes wait until combat ends.", "greyed out in combat")
  assert(Shown(win, "Profile changes wait until combat ends."), "and the reason is on the page")
  c.InCombatLockdown = function() return false end
  c.FireEvent("PLAYER_REGEN_ENABLED")
  assert(newProfile:Enabled() and not Shown(win, "Profile changes wait until combat ends."), "available again when combat ends")

  -- 5e. Integrations: a missing optional addon is a note, not an error, and never changes the chosen mode
  local MSL = R.MageSell
  R:SetEnabled("mageSell", true)
  MSL.Acknowledge(); MSL.SetMode("ellesmere")
  local mode = K.rowsById.mageSellMode
  local text, tone = mode.note()
  assert(tone == "warn" and text:find("Nothing is marked and nothing is sold by TwichUI", 1, true),
    "with EllesmereUI unusable the row says so: " .. tostring(text))
  assert(MSL.Mode() == "ellesmere", "the chosen mode is kept, not switched to selling")
  MSL.SetMode("direct")
  assert(mode.note() == nil, "no note when the mode doesn't need it")
  R:SetEnabled("mageSell", false)

  R:SetEnabled("mageTravel", true)
  c.LibStub = { GetLibrary = function() return nil end }
  local travel = K.rowsById.mageTravel
  assert(travel.note():find("nowhere to appear", 1, true), "no data bar library: said under the launcher")
  c.LibStub = { GetLibrary = function() return {} end }
  assert(travel.note() == nil, "with one, nothing is said")
  R:SetEnabled("mageTravel", false)
  c.LibStub = { GetLibrary = function() return nil end }
  assert(travel.note() == nil, "and nothing is said about a launcher that is off")

  local skin = K.rowsById.attuneSkin
  local before = R:Enabled("attuneSkin")
  R:SetEnabled("attuneSkin", true)
  local skinText, skinTone = skin.note()
  assert(skinTone == "warn" and skinText:find("EllesmereUI", 1, true), "a skin that is on without EllesmereUI says what is missing")
  R:SetEnabled("attuneSkin", before)

  UI.Close()
  assert(not W.ReloadPending(), "feedback tests leave nothing pending")
end

---------------------------------------------------------------------------
-- 8. Feature cards (Quality of life), sample previews, Home's ways in, icons
--   * the icon registry's files are there, at the sizes it says, and a missing or refused file falls back;
--   * Quality of life has 13 features in four groups, preserving all 22 settings and their prerequisites;
--   * one detail opens at a time, with combat resurrection always visible and disclosure writing nothing;
--   * search and direct navigation reveal hidden controls and retain highlight, focus and disabled explanations;
--   * samples are deliberate, play once, call no game action, write nothing, and stop on lifecycle changes;
--   * Home's changed-settings list compares with the defaults and goes to the control; nothing is made twice.
---------------------------------------------------------------------------
do
  local P, Icons, Search, W = R.SettingsPreviews, R.Icons, R.SettingsSearch, R.Switches
  local function Visible(frame, text, partial)
    if type(frame.text) == "string" and frame.IsVisible and frame:IsVisible()
      and (frame.text == text or (partial and frame.text:find(text, 1, true))) then return true end
    for _, child in ipairs(frame.children or {}) do
      if Visible(child, text, partial) then return true end
    end
    return false
  end
  local function Snapshot(v, out, indent)
    out, indent = out or {}, indent or ""
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
      local val = v[k]
      if type(val) == "table" then out[#out + 1] = indent .. tostring(k) .. ":"; Snapshot(val, out, indent .. " ")
      else out[#out + 1] = indent .. tostring(k) .. "=" .. tostring(val) end
    end
    return out
  end
  local function Saved()
    -- Navigation can update the character's local shortcut history. All feature/profile
    -- settings and other records must still be unchanged during preview and browsing.
    local saved = {}
    for key, value in pairs(c.TwichUIDB) do
      if key ~= "quickAccess" then saved[key] = value end
    end
    return table.concat(Snapshot(saved), "\n")
  end
  local function Click(b) b:GetScript("OnClick")(b) end
  c.LibStub = nil   -- section 5e leaves a stand-in that isn't callable; pages drawn here call LibStub when it exists

  -- Return the Favor uses the same card host, without turning on the feature or its movable sample.
  local savedBeforePreview = Saved()
  UI.Navigate("buffBack")
  local favorCard = K.pages.buffBack.rows[1]
  assert(favorCard.card.preview == "buffBack.list", "the feature card declares its preview")
  local favorHost = P.Host(win, favorCard.card.preview, 560)
  assert(favorHost and not favorHost.broken and #favorHost.scene.list.rows == 5,
    "the standard preview builds real sample rows")
  local previewFrames = made
  favorHost:Reset()
  assert(made == previewFrames and Saved() == savedBeforePreview and not R.BuffBackList.Previewing(),
    "refreshing the preview reuses frames and leaves saved data and the movable sample alone")
  favorHost:Release()

  -- Execute Range's inline sample shares the renderer without joining provider
  -- discovery, enabling the feature or writing preferences on page transitions.
  UI.Navigate("executeRange")
  local executePreview = K.pages.executeRange.def.host()
  assert(executePreview.samples and #executePreview.samples == 3, "execute inline sample builds on demand")
  local ER = R.ExecuteRange
  ER.Set("appearance", "zone"); ER.Set("threshold",25)
  local sample = executePreview.samples[1]
  assert(sample.decoration.fill._executeAlpha == .25, "preview refreshes immediately from settings")
  local frameCount, savedExecute = made, Saved()
  UI.Navigate("home"); UI.Navigate("executeRange")
  assert(made == frameCount and Saved() == savedExecute, "reopening preview reuses frames without preference writes")

  -- 8a. Icons
  local SHEET = { "home", "notifications", "qualityOfLife", "markers", "chatCleaning", "foodAndDrink", "hazardAlerts",
    "vendorRestocking", "auctionHouse", "journeyChronicle", "sleepingBag", "mapsNavigation", "gearComparison",
    "classResources", "addonSkins", "profilesSharing", "targetArt", "mapPins", "mapToolbar", "vendors", "mage", "guide",
    "ammunition", "troubleshooting", "navigation", "profiles", "explore", "appearance", "reviewChanges", "summons",
    "resurrection", "releaseSpirit", "declineDuels", "quickKeybind",
    "reminders", "reminderShow", "reminderWhen", "reminderPlacement", "reminderPreview", "reminderTest",
    "diagOverview", "diagTimeline", "diagMemory", "diagOperations", "diagEvents", "diagCompare", "diagErrors", "diagExport",
    "auraweave", "timeflow", "actionBars", "radial", "livingForge", "interfaceOwnership", "support" }
  local function TgaSide(path)
    local stem = ROOT .. path:gsub("^Interface\\AddOns\\!!!TwichUI\\", ""):gsub("\\", "/"):gsub("%.tga$", "")
    local f = io.open(stem .. ".tga", "rb")
    if not f then   -- shipped as the game's compressed format (tools/encode_blp.py)
      f = io.open(stem .. ".blp", "rb")
      if not f then return nil end
      local head = f:read(20)
      f:close()
      assert(head:sub(1, 4) == "BLP2", path .. " is a BLP2")
      local function U32(i) local a, b, c, d = head:byte(i, i + 3) return a + b * 256 + c * 65536 + d * 16777216 end
      return U32(13), U32(17)
    end
    local head = f:read(18)
    f:close()
    assert(head:byte(3) == 2 and head:byte(17) == 32, path .. " is an uncompressed 32-bit TGA")
    return head:byte(13) + head:byte(14) * 256, head:byte(15) + head:byte(16) * 256
  end
  for _, id in ipairs(SHEET) do
    local e = Icons.Get(id)
    assert(e and e.source == "sheet", id .. " is a sheet icon")
    assert(TgaSide(e.file) == 64 and TgaSide(e.small) == 32, id .. " has its 64 and 32 px files")
  end
  -- besides the sheets, only a feature's own artwork cut by its own tool (Healer Watch: tools/make_healer_watch_art.py; the
  -- Reminders designer's emblem: tools/make_reminder_designer_art.py; Guild Locations: tools/make_guild_locations_art.py; Action bar glows: tools/make_bar_glows_art.py;
  -- Fishing: tools/make_fishing_art.py)
  local OWN = { executeRange = true, classPortrait = true, healerWatch = true, healerWatchDrink = true, reminderDesigner = true, guildLocations = true, barGlows = true, camping = true, magicInventory = true, fishing = true, foresight = true, personalVitals = true }
  local count, own, loot, center, navigation, cards = 0, 0, 0, 0, 0, 0
  for id, e in pairs(Icons.list) do
    if e.source == "lootRolls" then loot = loot + 1 end
    if e.source == "sheet" then count = count + 1
    elseif e.source == "navigationArtwork" then   -- the approved sidebar art: a 64 and a 32 px file each
      navigation = navigation + 1
      assert(TgaSide(e.small) == 32, id .. " has its small icon")
    elseif e.source == "settingsCards" then       -- Quality of Life and notification card headings: one 64 px file
      cards = cards + 1
    elseif e.source == "settingsCenterV25" then
      center = center + 1
      if not e.aspect then assert(TgaSide(e.small) == 32, id .. " has its small icon") end
    elseif e.source == "mapPins" then
      assert(id == "mapPinsBroker" and e.file:match("map%-pins%-broker$"), "Map Pins reuses the broker texture")
    else
      assert(OWN[id] or e.source == "lootRolls" or e.source == "settingsHome" or e.source == "echoesOfFaith", id .. " is an icon of a known source")   -- Loot Rolls: tools/make_loot_roll_art.py
      own = own + 1
      assert(TgaSide(e.small) == 32, id .. " has its 32 px file")
    end
    local w, h = TgaSide(e.file)
    assert(w == e.size and h == e.size / (e.aspect or 1), id .. "'s file is " .. tostring(w) .. " px, the registry says " .. e.size)
  end
  assert(center == 5 and navigation == 12 and cards == 18, "registered artwork used by V2.5 Settings Center")
  assert(count == #SHEET and count == 55, "the original sheets, Auraweave and the seventh sheet: " .. count)
  assert(own - loot == 13, "the feature paintings including Foresight, Fishing, Execute Range, Echoes of Faith and Personal Vitals: " .. (own - loot))
  assert(loot == 14, "Loot Rolls' own icons: " .. loot)
  assert(Icons.Path("home", 20):find("%-small$") and not Icons.Path("home", 40):find("%-small$"), "the 32 px file when drawn small")
  local stub = { SetTexCoord = function() end, SetVertexColor = function() end }
  function stub:SetTexture(path) self.path = path; return path == Icons.FALLBACK end   -- refuses everything but the emblem
  assert(Icons.Apply(stub, "home", 40) == "fallback" and stub.path == Icons.FALLBACK, "a refused file falls back to the emblem")
  assert(Icons.Apply(stub, "no-such-icon", 40) == "fallback", "and so does an unknown id")
  local iconed = 0
  for _, page in ipairs(K.SidebarOrder()) do
    if page.def.icon then
      iconed = iconed + 1
      assert(Icons.Get(page.def.icon), page.key .. "'s icon " .. page.def.icon .. " is in the registry")
    end
  end
  assert(iconed == #K.SidebarOrder(), "every page in the list has an icon: " .. iconed .. " of " .. #K.SidebarOrder())
  local used = {}
  for _, page in ipairs(K.SidebarOrder()) do
    assert(not used[page.def.icon], page.key .. " shares " .. page.def.icon .. " with " .. tostring(used[page.def.icon]))
    used[page.def.icon] = page.key
  end

  -- 8b. Quality of life's cards
  -- Every persisted control remains a uniquely registered, searchable Settings row.
  local qolIds = {
    "qolSummons", "qolSummonsFrom", "qolSummonsWait", "qolResurrect", "qolResurrectCombat",
    "qolReleasePvP", "qolReleaseWait", "qolDuels", "qolDuelsFrom", "qolDuelsToDeath",
    "qolInvites", "qolInvitesFrom", "qolDeclineInvites", "qolDeclineInvitesFrom", "qolQuickKeybind",
    "qolGroupFinderZones", "qolHideErrors", "qolHideErrorsKeep", "qolHideErrorSpeech",
    "qolLootSparkles", "qolHerbSparkles", "qolOreSparkles",
  }
  for _, id in ipairs(qolIds) do
    local row = assert(K.rowsById[id], id .. " remains registered")
    assert(row.page == "qol" and row.setting == K.variables["TWICHUI_" .. id], id .. " retains its setting identity")
    local found
    for _, result in ipairs(Search.Run(row:GetName())) do
      if result.entry.row == row then found = true; break end
    end
    assert(found, id .. " remains searchable by its label")
  end
  local resettable = {}
  for _, setting in ipairs(K.Resettable("qol")) do resettable[setting.id] = true end
  assert(#K.Resettable("qol") == 22, "page reset owns exactly 22 unique settings")
  for _, id in ipairs(qolIds) do assert(resettable[id], id .. " remains in page reset") end
  local defaults = { qolSummonsFrom="known", qolSummonsWait=3, qolReleaseWait=2, qolDuelsFrom="known",
    qolInvitesFrom="friendsGuild", qolDeclineInvitesFrom="friendsGuild", qolHideErrorsKeep=true }
  for _, id in ipairs(qolIds) do
    local expected = defaults[id]
    if expected == nil then expected = false end
    assert(K.variables["TWICHUI_" .. id]:GetDefaultValue() == expected, id .. " retains its default")
  end
  local prerequisites = {
    qolSummonsFrom="qolSummons", qolSummonsWait="qolSummons", qolResurrectCombat="qolResurrect",
    qolReleaseWait="qolReleasePvP", qolDuelsFrom="qolDuels", qolDuelsToDeath="qolDuels",
    qolInvitesFrom="qolInvites", qolDeclineInvitesFrom="qolDeclineInvites", qolHideErrorsKeep="qolHideErrors",
  }
  for id, parent in pairs(prerequisites) do
    local row = K.rowsById[id]
    assert(row.parent == K.rowsById[parent] and not row:Enabled() and row:DisabledReason(), id .. " retains its disabled prerequisite")
  end
  assert(not K.rowsById.qolHideErrorSpeech.parent and K.rowsById.qolHideErrorSpeech:Enabled(), "error speech remains independent")
  -- The seven advisory overlaps follow Leatrix's actual option values, without changing settings.
  local leatrix = { qolSummons="AutoAcceptSummon", qolResurrect="AutoAcceptRes", qolReleasePvP="AutoReleasePvP",
    qolDuels="NoDuelRequests", qolInvites="AcceptPartyFriends", qolDeclineInvites="NoPartyInvites", qolHideErrors="HideErrorMessages" }
  local originalLoaded, originalDB = c.C_AddOns.IsAddOnLoaded, c.LeaPlusDB
  c.C_AddOns.IsAddOnLoaded = function(name) if name == "Leatrix_Plus" then return true end return originalLoaded(name) end
  c.LeaPlusDB = {}
  for id, option in pairs(leatrix) do
    c.LeaPlusDB[option] = "On"
    assert(R.QoL.LeatrixOverlap(id) and K.rowsById[id]:GetTooltip():find("Leatrix Plus", 1, true), id .. " reports its Leatrix overlap")
    c.LeaPlusDB[option] = "Off"
    assert(not R.QoL.LeatrixOverlap(id), id .. " clears its advisory when absent")
  end
  c.C_AddOns.IsAddOnLoaded, c.LeaPlusDB = originalLoaded, originalDB
  local cards = {}
  for _, row in ipairs(K.pages.qol.rows) do if row.card then cards[#cards + 1] = row end end
  assert(#cards == 13, "thirteen independent features on Quality of life: " .. #cards)
  for _, card in ipairs(cards) do
    assert(Icons.Get(card.card.icon) and card.primary and card.primary.switch, card:GetName() .. " retains artwork and its switch")
  end
  assert(K.rowsById.qolResurrectCombat.ruleOf == cards[2], "combat resurrection remains the existing dependent control")
  assert(K.rowsById.qolHideErrorSpeech.primaryOf and K.rowsById.qolHideErrorSpeech.primaryOf ~= K.rowsById.qolHideErrors.primaryOf,
    "speech is a separate independently operable feature")

  local calls = {}
  local function Spy(name) return function() calls[#calls + 1] = name end end
  c.C_SummonInfo = c.C_SummonInfo or {}
  c.C_SummonInfo.ConfirmSummon = Spy("ConfirmSummon")
  c.AcceptResurrect, c.RepopMe, c.CancelDuel = Spy("AcceptResurrect"), Spy("RepopMe"), Spy("CancelDuel")
  c.SendChatMessage = Spy("SendChatMessage")
  c.QuickKeybindFrame = { Show = Spy("QuickKeybindFrame:Show") }

  R:OpenSettings("qol")
  local view = UI.View("qol")
  local q = assert(view.qol, "QoL-specific presentation exists")
  local summons, resurrect, duels = q.sections.qolSummons, q.sections.qolResurrect, q.sections.qolDuels
  assert(#q.groups == 4, "four static group headings")
  for i, title in ipairs({ "Offers & invitations", "Interface", "Messages", "Sparkles" }) do
    assert(q.groups[i]:GetText() == title, "group order: " .. title)
  end
  local sectionCount = 0
  for _, sec in pairs(q.sections) do
    sectionCount = sectionCount + 1
    assert(sec.primaryView and sec.detailsButton, "each feature has one switch and disclosure")
  end
  assert(sectionCount == 13, "all 13 independent feature rows are drawn")
  local loaded0, db0 = c.C_AddOns.IsAddOnLoaded, c.LeaPlusDB
  c.C_AddOns.IsAddOnLoaded = function(name) if name == "Leatrix_Plus" then return true end return loaded0(name) end
  c.LeaPlusDB = {}
  for id, option in pairs(leatrix) do
    c.LeaPlusDB[option] = "On"; UI.Refresh()
    assert(q.sections[id].note:IsShown() and q.sections[id].note:GetText():find("Leatrix Plus", 1, true), id .. " displays its advisory")
    c.LeaPlusDB[option] = "Off"
  end
  c.C_AddOns.IsAddOnLoaded, c.LeaPlusDB = loaded0, db0; UI.Refresh()
  local purpose, height = summons.qolPurpose, summons.overviewHeight
  summons.qolPurpose = string.rep("A long translated feature purpose with readable words. ", 8)
  UI.Refresh()
  assert(summons.overviewHeight > height, "long purpose grows the row instead of overlapping the next feature")
  summons.qolPurpose = purpose; UI.Refresh()
  assert(Visible(win, "Also accept combat resurrections") and Visible(win, "Combat resurrection can return you", true), "combat policy and warning remain visible")
  assert(Visible(win, "Silence error speech"), "independent speech switch is visible")
  if q.open then Click(view.sectionsById[q.open].detailsButton) end
  local before = Saved()
  assert(not q.open and not Visible(win, "Wait before accepting a summon"), "the overview starts without detail")
  Click(summons.detailsButton)
  assert(q.open == summons.id and Visible(win, "Wait before accepting a summon"), "details reveal the existing controls")
  local v = view.rows.qolSummonsFrom
  local measure = v.label.GetStringWidth
  v.label.GetStringWidth = function() return 2000 end
  UI.Refresh(); assert(v.stacked, "a long control label stacks above its control")
  v.label.GetStringWidth = measure; UI.Refresh()
  assert(not v.stacked, "normal labels return to the ordinary row layout")
  local measureValue = v.control.text.GetStringWidth
  v.control.text.GetStringWidth = function() return 2000 end
  UI.Refresh(); assert(v.stacked and v.control:GetWidth() >= 236 and v.control:GetWidth() <= view.w, "a long choice stacks without overflowing the feature")
  v.control.text.GetStringWidth = measureValue; UI.Refresh()
  local reveal, revealFrame = UI.RevealFrame
  UI.RevealFrame = function(frame) revealFrame = frame; return reveal(frame) end
  Click(summons.helpButton)
  assert(revealFrame == summons.helpText, "opening help reveals the help instead of jumping to the first control")
  Click(summons.helpButton)
  Click(summons.sampleButton)
  assert(revealFrame == summons.preview.frame, "opening a sample reveals the sample instead of the first control")
  Click(summons.sampleButton)
  UI.RevealFrame = reveal
  local focused = view.rows.qolSummonsWait.frame
  c.GetCurrentKeyBoardFocus = function() return focused end
  focused:SetFocus()
  Click(summons.detailsButton)
  assert(not focused:HasFocus() and summons.detailsButton:HasFocus(), "closing detail moves hidden child focus to its disclosure")
  c.GetCurrentKeyBoardFocus = nil; summons.detailsButton:ClearFocus()
  Click(summons.detailsButton)
  Click(duels.detailsButton)
  assert(q.open == duels.id and not summons.open and duels.open, "opening another detail closes the first")
  assert(Visible(win, "Turn on \"Decline duel requests\" to choose exceptions."), "the prerequisite explanation remains visible")
  assert(Saved() == before, "browsing and opening details write nothing")
  Click(duels.primaryView.control)
  assert(R:Enabled("qolDuels") and K.rowsById.qolDuelsFrom:Enabled(), "parent switch enables dependent controls")
  K.variables.TWICHUI_qolDuelsFrom:SetValue("friends")
  Click(duels.primaryView.control)
  assert(not R:Enabled("qolDuels") and not K.rowsById.qolDuelsFrom:Enabled(), "turning off disables dependent controls")
  assert(K.variables.TWICHUI_qolDuelsFrom:GetValue() == "friends", "disabling the parent preserves the child's value")
  K.variables.TWICHUI_qolDuelsFrom:SetValue("known")
  Click(duels.detailsButton)

  -- Every dependent control is reachable through the real navigation/reveal path.
  before = Saved()
  for id in pairs(prerequisites) do
    UI.Navigate("overview")
    UI.Navigate("qol", id)
    assert(UI.Selected() == "qol" and view.rows[id].frame:IsVisible() and view.rows[id].highlighted,
      id .. " can be directly navigated to and highlighted")
  end
  Search.Reset()
  local hit
  for _, r in ipairs(Search.Run("summon delay")) do if r.entry.row and r.entry.row.id == "qolSummonsWait" then hit = r end end
  assert(hit, "global search finds the summon delay")
  UI.Go(hit)
  assert(q.open == summons.id and view.rows.qolSummonsWait.frame:IsVisible() and view.rows.qolSummonsWait.highlighted,
    "global search reveals and marks the hidden child")
  FlushTimers()
  assert(Saved() == before, "search and navigation do not write settings")

  -- Nine samples are opened deliberately; switching details stops each outgoing host.
  local sampleCount, played = 0, 0
  local endings = { qolSummons="Summon accepted.", qolDuels="Duel declined.",
    qolInvites="You joined Garrick's group.", qolDeclineInvites="Invitation declined." }
  for _, card in ipairs(cards) do
    local sec = view.sectionsById[card.id]
    if sec.sampleButton then
      if q.open ~= sec.id then Click(sec.detailsButton) end
      Click(sec.sampleButton)
      assert(sec.preview and sec.sampleOpen and sec.preview.frame:IsShown(), card:GetName() .. " sample opens on request")
      sampleCount = sampleCount + 1
      if sec.play then
        Click(sec.play); assert(sec.preview:IsPlaying(), card:GetName() .. " sample plays")
        for _ = 1, 80 do
          local step = sec.preview.frame:GetScript("OnUpdate")
          if not step then break end
          step(sec.preview.frame, 0.1)
        end
        assert(not sec.preview:IsPlaying() and sec.preview.done, card:GetName() .. " plays once and stops")
        local ending = endings[card.primary.switch]
        if ending then assert(Visible(win, ending), card:GetName() .. " shows its outcome") end
        played = played + 1
      else assert(sec.preview.def.static, card:GetName() .. " has a static sample") end
      Click(sec.detailsButton)
      assert(P.Playing() == 0 and not sec.sampleOpen and not sec.preview.frame:IsShown(), "collapse stops its sample")
    end
  end
  assert(sampleCount == 9 and played == 6, "all nine samples remain available, six playable")
  R.SettingsQoL.Resize(summons, 704)
  assert(summons.preview.frame:GetWidth() == 648 and summons.preview.stage:GetWidth() == 648 and summons.preview.caption:GetWidth() == 644,
    "wider layout resizes the existing sample host and caption")
  R.SettingsQoL.Resize(summons, 644)
  assert(summons.preview.frame:GetWidth() == 588 and summons.preview.stage:GetWidth() == 588 and summons.preview.caption:GetWidth() == 584,
    "returning to minimum width keeps the sample inside the detail")
  assert(#calls == 0 and Saved() == before, "sample and detail browsing invoke no game action and save nothing")
  Click(summons.detailsButton); Click(summons.sampleButton); Click(summons.play)
  Click(duels.detailsButton)
  assert(P.Playing() == 0 and not summons.sampleOpen and q.open == duels.id, "switching feature stops the outgoing sample")
  Click(duels.detailsButton)
  c.TwichUIDB.ui.reduceSettingsMotion = true
  Click(summons.detailsButton); Click(summons.sampleButton); Click(summons.play)
  assert(P.Playing() == 0 and summons.preview.done and Visible(win, "Summon accepted."), "reduced motion shows the completed sample immediately")
  assert(summons.preview.caption.text:find("Reduce window motion", 1, true), "reduced-motion caption explains it")
  c.TwichUIDB.ui.reduceSettingsMotion = false
  K.variables.TWICHUI_qolSummonsWait:SetValue(10); summons.preview:Reset()
  assert(summons.preview.caption.text:find("10 seconds", 1, true) and summons.preview.caption.text:find("faster", 1, true), "long wait caption preserves actual timing")
  K.variables.TWICHUI_qolSummonsWait:SetValue(3)
  Click(summons.sampleButton); Click(summons.detailsButton)
  Click(summons.detailsButton); Click(summons.sampleButton); Click(summons.play)
  UI.Navigate("gear")
  assert(P.Playing() == 0 and not summons.preview.frame:GetScript("OnUpdate"), "page hide stops transient sample work")
  R:OpenSettings("qol")
  assert(not summons.sampleOpen, "return does not reopen or autoplay a sample")
  for _ = 1, 10 do
    Click(summons.sampleButton); Click(summons.play); UI.Navigate("gear"); UI.Navigate("qol")
    assert(P.Playing() == 0 and not summons.sampleOpen, "navigation stops each sample")
  end
  Click(summons.sampleButton); Click(summons.play); UI.Close()
  assert(P.Playing() == 0, "closing Settings stops the sample")
  R:OpenSettings("qol")
  local frames = made
  for _ = 1, 3 do Click(summons.detailsButton); Click(summons.detailsButton) end
  assert(made == frames, "repeated disclosure reuses frames")
  -- Page reset preserves the selected detail while stopping a running sample.
  if q.open ~= summons.id then Click(summons.detailsButton) end
  Click(summons.sampleButton); Click(summons.play)
  K.variables.TWICHUI_qolSummonsWait:SetValue(5)
  asked = nil
  local qolReset = assert(FindButton(win, "Reset this page"))
  Click(qolReset); assert(asked and asked.dlg, "QoL page reset asks before changing settings")
  asked.dlg.OnAccept()
  assert(q.open == summons.id and P.Playing() == 0 and not summons.sampleOpen, "page reset keeps detail but stops its sample")
  assert(K.variables.TWICHUI_qolSummonsWait:GetValue() == 3, "page reset restores the existing option default")
  -- Duplicating the active profile does not apply new tables, but still invalidates detail and sample.
  Click(summons.sampleButton); Click(summons.play)
  local oldProfile = R.Profiles.Current()
  assert(R.Profiles.Duplicate("QoL test profile"))
  assert(not q.open and P.Playing() == 0 and not summons.sampleOpen, "profile identity change clears transient detail and sample")
  Click(summons.detailsButton); Click(summons.sampleButton); Click(summons.play)
  assert(R.Profiles.Switch(oldProfile))
  assert(not q.open and P.Playing() == 0 and not summons.sampleOpen, "profile apply clears detail and sample")
  R:OpenSettings("qol")

  -- 8e. Home: the ways in, the features, and settings that differ from their defaults
  R:OpenSettings("overview")
  local home = UI.View("overview").hero
  assert(home and #home.grid == 0, "Home has its own overview, separate from the directory")
  local recent = assert(home.recentRows[1].page, "a real visited feature appears among recents")
  Click(home.recentRows[1]); assert(UI.Selected() == recent.key, "recent configuration navigates to its canonical page")
  UI.Navigate("overview")
  local releaseState = c.TwichUISettingsDiscoveryDB
  c.TwichUISettingsDiscoveryDB = nil
  Click(home.editorial[2])
  assert(UI.Selected() == "explore", "Explore has its own destination")
  local explore = UI.View("explore").hero
  assert(#explore.grid == #K.SidebarOrder() - #K.GroupPages("home"), "Explore lists every available feature")
  Click(explore.filters[2].button)
  assert(R.SettingsDiscovery.Badge("healerWatch") == "Updated", "the Healer Watch release change is readable")
  for _, card in ipairs(explore.grid) do
    assert(card:IsShown() == (R.SettingsDiscovery.Badge(card.page.key) ~= nil), "unread filter shows matching actual features")
    if card.page.key == "healerWatch" then assert(card:IsShown(), "Healer Watch is among them") end
  end
  Click(explore.filters[1].button)
  Click(explore.grid[1])
  assert(UI.Selected() == "explore" and explore.selected == explore.grid[1].page, "a feature selects its inspector")
  Click(explore.inspector)
  assert(UI.Selected() == explore.grid[1].page.key, "the inspector opens its canonical page")
  UI.Navigate("whatsNew")
  local news = UI.View("whatsNew").hero
  assert(#news.newsRows > 0, "versioned release entries have their own screen")
  Click(news.mark)
  assert(R.SettingsDiscovery.UnreadCount() == 0 and R.SettingsDiscovery.GroupBadge("combat") == nil,
    "Mark all clears unread items and their parent badges")
  c.TwichUISettingsDiscoveryDB = releaseState
  UI.Navigate("globalAppearance")
  local wasChanged = #K.Changed()
  K.variables.TWICHUI_qolSummonsWait:SetValue(5)
  local found
  for _, item in ipairs(K.Changed()) do if item.setting.id == "qolSummonsWait" then found = item end end
  assert(found and #K.Changed() == wasChanged + 1, "a setting off its default is listed")
  R:OpenSettings("overview")
  Click(home.views.changed)
  assert(Visible(win, "Now: 5 seconds") and Visible(win, "Default: 3 seconds"), "with its value and its default")
  for _, row in ipairs(home.changedRows) do
    if row:IsShown() and row.item and row.item.setting.id == "qolSummonsWait" then Click(row) break end
  end
  assert(UI.Selected() == "qol" and Visible(win, "Wait before accepting a summon"), "choosing it opens its card at the control")
  K.variables.TWICHUI_qolSummonsWait:SetValue(3)
  assert(#K.Changed() == wasChanged, "back at its default, it is no longer listed")

  -- nothing is made twice by coming back
  frames = made
  for _ = 1, 3 do
    R:OpenSettings("qol"); Click(summons.detailsButton); Click(summons.detailsButton)
    R:OpenSettings("overview"); Click(home.editorial[2]); UI.Navigate("overview"); Click(home.editorial[1])
    UI.Close()
  end
  assert(made == frames, "opening, folding and switching Home's views make no new frames: " .. (made - frames))
  assert(not W.ReloadPending(), "card tests leave nothing pending")
end

UI.Open("reminders")
assert(UI.IsPageActive("reminders") and win.quietMaterials[1]:IsShown(), "Reminders explicitly owns its scoped materials")
assert(win.quietFrame.parts[1]:IsShown() and win.shell.corner.tl:GetAlpha() == 0,
  "the pilot shows painted frame art instead of stacking the old fittings")
assert(win.craftElements.crest:GetWidth() == 44 and win.craftElements.search:GetHeight() == 30,
  "the pilot uses the larger emblem and search geometry")
UI.SetQuery("reminder")
assert(not UI.IsPageActive("reminders") and win.craftElements.search:GetHeight() == 30,
  "search suppresses the active editor without resizing the focused painted search field")
UI.SetQuery("")
assert(UI.IsPageActive("reminders"), "clearing search restores the originating editor context")
local workspacePage = UI.Selected()
UI.SetWorkspaceVisible(true)
assert(UI.IsShown() and win:GetAlpha() == 0 and win:GetFrameStrata() == "LOW" and UI.Selected() == workspacePage,
  "a page workspace preserves the mounted Settings page")
UI.SetWorkspaceVisible(true)
UI.SetWorkspaceVisible(false)
assert(win:GetAlpha() == 1 and win:GetFrameStrata() == "HIGH" and UI.Selected() == workspacePage,
  "closing the workspace restores the same Settings page")
UI.Navigate("notifications")
assert(not UI.IsPageActive("reminders") and win.quietMaterials[1]:IsShown(), "other pages share the established materials")
assert(win.quietFrame.parts[1]:IsShown() and win.shell.corner.tl:GetAlpha() == 0,
  "ordinary pages share painted frame fittings")
assert(win.craftElements.crest:GetWidth() == 44 and win.craftElements.search:GetHeight() == 30
  and win.craftElements.searchArt.parts[1]:IsShown(), "ordinary pages share header and search styling")
UI.Close()
assert(not UI.IsPageActive("notifications"), "an individually mounted page is inactive while Settings is closed")

-- Reminders alone pins its chrome outside the body viewport, including after search/navigation.
UI.Open("reminders")
local reminderView = UI.View("reminders")
local bodyScroll = reminderView.frame.parent.parent
assert(reminderView.chrome and reminderView.title.parent == reminderView.chrome
  and reminderView.auxiliaryButton.parent == reminderView.chrome, "page heading and the ammunition button belong to fixed chrome")
assert(reminderView.chrome.parent == bodyScroll.parent, "fixed header is a sibling of the scrolling viewport")
assert(bodyScroll.points[1][5] == -reminderView.headerHeight - 1,
  "the real scroll viewport begins below the fixed header")
local headerPoint = reminderView.chrome.points[1]
bodyScroll:SetVerticalScroll(100)
UI.Refresh()
assert(reminderView.chrome.points[1] == headerPoint, "scrolling/redraw leaves header geometry fixed")
bodyScroll:SetVerticalScroll(10000)
UI.Refresh()
assert(bodyScroll:GetVerticalScroll() == bodyScroll:GetVerticalScrollRange(),
  "scoped accordion reflow clamps a stale scroll offset to the new content bottom")
UI.SetQuery("reminder")
assert(not reminderView.chrome:IsShown() and bodyScroll.points[1][5] == -1, "search uses its own full-height viewport")
UI.SetQuery("")
assert(reminderView.chrome:IsShown() and bodyScroll.points[1][5] == -reminderView.headerHeight - 1,
  "clearing search restores the bounded Reminders body")
UI.Navigate("ammoCustom")
local ammoView = UI.View("ammoCustom")
assert(ammoView.chrome:IsShown() and not reminderView.chrome:IsShown()
  and bodyScroll.points[1][5] == -ammoView.headerHeight - 1, "Known ammunition pins its heading above its own body")
assert(ammoView.title.parent == ammoView.chrome and ammoView.auxiliaryButton.parent == ammoView.chrome, "with the way back to reminders")
UI.Navigate("notifications")
assert(not reminderView.chrome:IsShown() and not ammoView.chrome:IsShown() and UI.View("notifications").chrome:IsShown(), "other pages also retain their heading above the viewport")

-- Actual window ownership during placement: close, reopen and Esc do not leak companions.
UI.Open("reminders")
local RM, RP, PV, placement = R.Reminders, R.RemindersPage, R.RemindersPreview, R.RemindersPlacement
local function Flush() for _ = 1, 6 do FlushTimers() end end
RP.Create("enchant"); RP.Refresh(); Flush()
assert(not PV.Enabled() and not PV.Shown(), "the larger companion preview is opt-in")
PV.SetEnabled(true); RP.Refresh(); Flush()
assert(PV.Shown(), "turning it on shows the companion")
local rid = RP.Selected()
assert(placement.Start(RM.Get(rid)) and not win:IsShown(), "placement really hides Settings instead of leaving an invisible input surface")
assert(not RP.EditorActive() and not PV.Shown() and placement.Parts():IsShown(), "toolbar owns the explicit positioning context")
for _ = 1, 3 do RP.Refresh(); RP.QueueRefresh(); Flush(); assert(not PV.Shown(), "refresh cannot reopen a companion during placement") end
placement.Cancel(true); Flush()
assert(win:IsShown() and UI.IsPageActive("reminders") and RP.Selected() == rid and not placement.Active(), "Cancel restores the same editing page and selection")
placement.Start(RM.Get(rid)); UI.Close(); Flush()
assert(not win:IsShown() and not placement.Active() and not PV.Shown(), "explicit Settings close cancels placement and stays closed")
UI.Open("reminders"); RP.Refresh(); Flush() -- this mock does not deliver inherited child OnShow
assert(win:IsShown() and PV.Shown(), "reopening after placement close restores the preview normally")
placement.Start(RM.Get(rid)); assert(PressEsc(), "placement participates in the established Escape path"); Flush()
assert(win:IsShown() and not placement.Active(), "closing the placement toolbar safely cancels and restores settings")
UI.Close()
for _ = 1, 3 do RP.Refresh(); PV.SetBackground("landscape"); Flush(); assert(not PV.Shown(), "background requests cannot show a gameplay companion") end

-- Quiet reset actions retain the same explicit destructive confirmation.
UI.Open("reminders")
local reset = UI.View("reminders").reset.button
assert(reset.twichReminderMaterial and reset.twichCraft.skin == "button", "Reminders reset uses shared quiet artwork")
reset:Fire("OnEnter"); assert(reset.twichCraft.skin == "button-hot", "Reset hover is visible before confirmation")
reset:Fire("OnMouseDown"); assert(reset.twichCraft.skin == "button-down", "Reset has a pressed art state")
reset:Fire("OnMouseUp"); reset:Fire("OnLeave")
local countBefore = #R.Reminders.List()
R:SetEnabled("reminders", false)
reset:Fire("OnClick")
assert(asked.key == "TWICHUI_SETTINGS_RESET_PAGE" and not R:Enabled("reminders"), "the painted reset still asks before changing settings")
asked.dlg.OnCancel()
assert(not R:Enabled("reminders") and #R.Reminders.List() == countBefore, "canceling reset preserves feature state and reminders")
reset:Fire("OnClick"); asked.dlg.OnAccept()
assert(R:Enabled("reminders") and #R.Reminders.List() == countBefore, "confirmed reset keeps its original page-only scope")
UI.Navigate("food")
assert(UI.View("food").reset.button.twichCraft.skin == "button", "page reset uses a quiet action before confirmation")
UI.Close()

-- Modernized disclosures remain reachable by direct/search navigation and never mutate settings.
do
  UI.Open("overview")
  local flips = 0
  local dense = R.SettingsWidgets.Checkbox(win, function(on) if on then flips = flips + 1 end end)
  dense:SetSize(16, 16)
  dense:SetChecked(true)
  assert(dense.denseMark and dense.denseMark:IsShown(), "a compact checkbox shows an explicit checkmark")
  dense:SetChecked(false)
  assert(not dense.denseMark:IsShown(), "the compact off state clears the checkmark")
  dense:Fire("OnClick")
  dense:SetActive(false); dense:Fire("OnClick")
  assert(flips == 1, "dense controls retain their enabled and disabled click behavior")
  dense:Hide()
  local before = {}
  for _, setting in ipairs(K.settings) do before[setting.variable] = setting:GetValue() end
  for _, page in ipairs(K.NavOrder()) do
    UI.Navigate(page.key)
    local view = UI.View(page.key)
    assert(view.chrome, page.key .. " has a fixed heading")
    local selectedTabs = 0
    for _, tab in ipairs(view.tabs and view.tabs.children or {}) do
      if type(tab.text) == "table" then
        assert(tab.text:GetWidth() >= tab.text:GetStringWidth(), "tab label fits: " .. tab.text:GetText())
        if tab.twichSelected == true then selectedTabs = selectedTabs + 1 end
      end
    end
    assert(not view.tabs or selectedTabs == 1, "one selected tab on " .. page.key)
    for _, section in ipairs(view.sections) do
      if section.toggle then
        local initial = section.expanded
        section.toggle:Fire("OnClick")
        assert(section.expanded ~= initial, "disclosure toggles " .. section.id)
        section.toggle:Fire("OnClick")
        local target
        for _, row in ipairs(section.rows) do if row.row:Shown() then target = row; break end end
        if target then
          section.expanded = false
          UI.Navigate(page.key, target.row.id)
          assert(section.expanded and target.frame:IsShown(), "direct reveal opens " .. target.row.id)
          section.expanded = initial
        end
      end
    end
  end
  UI.Navigate("overview")
  UI.Navigate("explore")
  local hero = UI.View("explore").hero
  hero.find:SetText("zzzznoexistingfeaturezzzz")
  assert(hero.empty:IsShown(), "local search has an honest empty state")
  hero.find:SetText("reminders")
  local shown = 0
  for _, cell in ipairs(hero.grid) do if cell:IsShown() then shown = shown + 1; assert(cell.page.key == "reminders") end end
  assert(shown == 1, "local search finds the actual feature")
  hero.find:SetText("")
  assert(hero.shown == "explore", "Explore opens the full catalog")
  for _, cell in ipairs(hero.grid) do assert(cell:IsShown(), "every registered feature is reachable") end
  hero.all:Fire("OnClick")
  assert(UI.Selected() == "overview", "the full catalog returns to Home")
  local sidebarCatalog = FindButton(win, "Explore")
  assert(sidebarCatalog, "the full catalog is always reachable from the pinned sidebar")
  UI.Navigate("profiles")
  sidebarCatalog:Fire("OnClick")
  assert(UI.Selected() == "explore", "the sidebar opens the full catalog from a configuration page")
  for _, setting in ipairs(K.settings) do
    assert(before[setting.variable] == setting:GetValue(), "presentation preserves " .. setting.variable)
  end
  UI.Close()
end

-- The compact Maps utility uses actual shared column geometry on wide screens
-- and returns to a single column on smaller screens without changing settings.
do
  local saved = c.TwichUIDB.ui.settingsWindow
  UI.Close()
  c.TwichUIDB.ui.settingsWindow={w=1750,h=900}
  UI.Open("mapToolbar")
  local view=UI.View("mapToolbar")
  local first,second,third=view.sections[1],view.sections[2],view.sections[3]
  assert(first.card:GetWidth()<view.w and first.top==second.top and second.top==third.top,"compact tiles occupy the same responsive layout row")
  local _,_,_,controlX=first.rows[1].control:GetPoint(1)
  assert(controlX and controlX>=120 and controlX<=345,"wide form controls stay near their labels")
  local _,_,_,x1=first.card:GetPoint(1)
  local _,_,_,x2=second.card:GetPoint(1)
  assert(x2>x1,"adjacent tiles occupy distinct columns")
  UI.Close();c.TwichUIDB.ui.settingsWindow={w=936,h=660}
  UI.Open("mapToolbar")
  assert(first.card:GetWidth()==view.w and second.top>first.top and third.top>second.top,"small layout stacks the same settings")
  UI.Close();c.TwichUIDB.ui.settingsWindow=saved
end

-- Descriptions in untitled sections share their top row with the help button.
do
  UI.Open("adventure")
  local section = UI.View("adventure").sections[1]
  assert(not section.titled and section.help and section.desc:IsShown())
  assert(section.desc:GetWidth() + section.help:GetWidth() + 40 <= section.card:GetWidth(),
    "untitled section text reserves the help button's width and padding")
  UI.Close()
end

-- Task navigation and samples change presentation only; direct search navigation keeps every ordinary row reachable.
do
  local before = {}
  for _, setting in ipairs(K.settings) do before[setting.variable] = setting:GetValue() end
  for _, page in ipairs(K.NavOrder()) do
    UI.Open(page.key)
    local view = UI.View(page.key)
    if view.tasks then
      local function OnlyThisTask(shown, owner)
        for _, section in ipairs(shown.sections) do
          local belongs = R.SettingsDesign.TaskFor(owner, section.header and section.header:GetName()) == shown.task
          if not belongs then assert(not section.card:IsShown(), "other tasks do not crowd the current task") end
        end
      end
      if view.experience then
        -- a feature family's strip moves between its destinations, which may be other pages
        for i, destination in ipairs(view.destinations or {}) do
          UI.Open(page.key)
          view.taskButtons[i]:Fire("OnClick")
          assert(UI.Selected() == destination.route, "the destination button opens its page " .. page.key)
          local shown = UI.View(destination.route)
          if shown.tasks then OnlyThisTask(shown, K.pages[destination.route]) end
        end
        UI.Open(page.key)
      elseif view.taskButtons then
        for i, button in ipairs(view.taskButtons) do
          button:Fire("OnClick")
          assert(view.task == view.tasks[i][1], "selected task follows its button")
          OnlyThisTask(view, page)
        end
      else
        assert(#view.tasks == 1, "only a single task goes without a task strip")
        OnlyThisTask(view, page)
      end
      for _, row in ipairs(page.rows) do
        if row:Shown() and row.kind ~= "header" then
          UI.Navigate(page.key, row.id)
          local target = view.rows[row.id]
          assert(target and target.frame:IsVisible(), "direct navigation reveals " .. row.id)
        end
      end
    end
  end
  local companion = R.SettingsCompanion
  UI.Open("healerWatch")
  local hwSample, hwView = companion.Frame(), UI.View("healerWatch")
  assert(hwSample.placement == "inline" and hwSample:GetWidth() == hwView.w, "the healer inspector fits the content area")
  assert(hwSample:GetParent() == hwView.chrome, "the sample stays in the fixed header outside the scrolling editor")
  assert(hwView.sampleHeight == hwSample:GetHeight(), "the layout reserves the complete sample")
  hwView.taskButtons[4]:Fire("OnClick")
  assert(not companion.Active() and hwView.hosted:IsShown() and R.HealerWatchPage.Parts().frame.stage:IsShown(), "Try it owns one isolated example")
  hwView.taskButtons[1]:Fire("OnClick")
  assert(hwView.headerHeight >= hwView.sampleTop + hwView.sampleHeight, "the fixed header reserves preview space")
  local preset = hwView.rows.healerWatchPreset
  assert(preset.strip and #preset.strip.buttons == 3 and preset.strip.value == preset.row:GetSetting():GetValue(),
    "the three layout choices reflect the authoritative Healer Watch setting")
  assert(UI.View("classPortrait").rows.classPortraitartwork.strip, "the two portrait styles are directly selectable")
  local manualScenario = R.HealerWatcher.Scenario()
  assert(companion.Hits().bar and companion.Hits().drink, "healer surface exposes semantic component targets")
  assert(companion.SelectPart("healerWatch.bar"), "the component list selects a real preview part")
  assert(companion.SelectedPart() == "healerWatch.bar" and hwView.rows.healerWatchBarTexture.frame:IsVisible(), "mana bar selection reveals the existing texture row")
  assert(hwSample:GetParent() == hwView.chrome and hwSample:IsVisible(), "deep navigation preserves the preview outside the scroll child")
  UI.Navigate("healerWatch", "healerWatchShowName")
  assert(companion.SelectedPart() == "healerWatch.name", "direct row reveal selects the corresponding preview part")
  hwView.rows.healerWatchManaFormat.frame:Fire("OnEnter")
  assert(companion.HighlightedPart() == "healerWatch.value" and companion.SelectedPart() == "healerWatch.name", "hover highlights the corresponding part without replacing selection")
  hwView.rows.healerWatchManaFormat.frame:Fire("OnLeave")
  assert(companion.HighlightedPart() == "healerWatch.name", "leaving a row restores the selected part")
  assert(companion.SelectPart("healerWatch.drink") and hwView.rows.healerWatchShowDrinking.frame:IsVisible(), "hidden scenario parts remain editable from the list")
  local surface = companion.Hits().bar:GetParent()
  -- The fake frames normally ignore scale. Record it on this private renderer
  -- to check the actual-size and fit contracts.
  surface.SetScale = function(frame, value) frame.sampleScale = value end
  surface.GetScale = function(frame) return frame.sampleScale or 1 end
  local function actual()
    return R.HealerWatcher.Config().scale / 100 * c.UIParent:GetEffectiveScale() / hwSample.canvas:GetEffectiveScale()
  end
  hwSample.zoom.onPick("actual")
  assert(math.abs(surface:GetScale() - actual()) < .001, "actual size tracks the configured gameplay scale")
  hwSample.zoom.onPick("half")
  assert(math.abs(surface:GetScale() - math.max(.25, actual() / 2)) < .001, "half size is relative to gameplay")
  hwSample.zoom.onPick("fit")
  assert(surface:GetScale() > actual(), "fit enlarges the small healer sample for inspection")
  assert(surface:GetWidth() * surface:GetScale() <= hwSample.canvas:GetWidth()
    and surface:GetHeight() * surface:GetScale() <= hwSample.canvas:GetHeight(), "fit stays within the canvas")
  hwSample.dock:Fire("OnClick")
  assert(hwView.sampleHeight == nil and hwSample:GetParent() == c.UIParent, "detaching reuses the scene in the screen companion")
  assert(surface:GetWidth() * surface:GetScale() <= hwSample.canvas:GetWidth(), "detached fit stays within its narrower canvas")
  hwSample.dock:Fire("OnClick")
  assert(hwSample.placement == "inline" and hwSample:GetParent() == hwView.chrome, "inline restores the same private renderer")
  local screenWidth = c.UIParent:GetWidth()
  c.UIParent:SetWidth(UI.Frame():GetWidth() + 120)
  UI.Layout(hwView)
  assert(not hwView.canDock and hwSample.placement == "inline", "a narrower client keeps the sample within the editor")
  c.UIParent:SetWidth(screenWidth)
  UI.Layout(hwView)
  hwSample.zoom.onPick("actual")
  assert(hwSample.zoom.value == "actual" and not hwSample.background:IsShown(),
    "canvas size updates the private sample; the healer stage offers no backdrop choice")
  hwSample.play:Fire("OnClick")
  assert(R.SettingsPreviews.Playing() == 1, "the example sequence starts a single preview updater")
  local sceneFrame = companion.Hits().bar:GetParent():GetParent()
  for _ = 1, 15 do sceneFrame:Fire("OnUpdate", .1) end
  assert(hwSample.pick.value == "low", "playback advances to the next provider-owned scenario")
  hwSample.play:Fire("OnClick")
  assert(R.SettingsPreviews.Playing() == 0, "pausing removes the updater")
  hwSample.scrub.slider:SetValue(4)
  assert(hwSample.pick.value == "drinking" and R.HealerWatcher.Scenario() == manualScenario, "seeking displays a made-up pose without changing the on-screen scenario")
  c.TwichUIDB.ui.reduceSettingsMotion = true
  hwSample.play:Fire("OnClick")
  assert(R.SettingsPreviews.Playing() == 0 and hwSample.scrub.slider:GetValue() == 5, "reduced motion displays the final pose without an updater")
  c.TwichUIDB.ui.reduceSettingsMotion = false
  hwSample.play:Fire("OnClick")
  UI.Navigate("overview")
  assert(R.SettingsPreviews.Playing() == 0 and not sceneFrame:IsShown(), "leaving the scene stops the timeline and hides the private scene")
  UI.Open("healerWatch")
  assert(companion.SelectedPart() == "healerWatch.drink" and hwSample.pick.value == manualScenario, "selection persists; sequence does not")
  UI.Open("notifications")
  assert(companion.Active() == "notifications" and companion.Frame():IsShown(), "visual page opens its isolated sample")
  local notifyCard = companion.Hits().title:GetParent()
  notifyCard.SetScale = function(frame, value) frame.sampleScale = value end
  companion.Refresh()
  assert(notifyCard.sampleScale and notifyCard:GetHeight() * notifyCard.sampleScale <= hwSample.canvas:GetHeight(),
    "notification content fits the canvas including its title")
  companion.Hits().title:Fire("OnClick")
  assert(UI.Selected() == "notificationsLook" and UI.View("notificationsLook").rows.notifyLookTitleFont.frame:IsVisible(), "sample text reveals its actual setting")
  UI.Navigate("notifications")
  UI.SetQuery("sound")
  assert(companion.Active() == nil and not companion.Frame():IsShown(), "search dismisses the sample")
  UI.SetQuery("")
  assert(companion.Active() == "notifications", "returning to the editor restores its sample")
  UI.Navigate("overview")
  assert(companion.Active() == nil, "Home never inherits a sample")
  UI.Navigate("classBarsLayout")
  assert(companion.Active() == "classBarsLayout" and companion.Hits().primary, "class resource bars use a persistent actual renderer")
  companion.Hits().primary:Fire("OnClick")
  assert(UI.Selected() == "classBarsLayout" and UI.View("classBarsLayout").rows.classBarsPrimaryWidth.frame:IsVisible(), "the bar opens its existing width setting")
  UI.Navigate("classPortrait")
  assert(companion.Active() == "classPortrait" and companion.Hits().art, "portrait artwork has its own sample")
  UI.Navigate("echoesOfFaith")
  assert(companion.Active() == "echoesOfFaith" and companion.Hits().slots, "the prayer sample has semantic edit targets")
  UI.Close(); companion.Refresh()
  assert(companion.Active() == nil and not companion.Frame():IsShown(), "closed refresh cannot resurrect a sample")
  assert(companion.SceneCount() <= 8, "sample renderers are bounded")
  for _, setting in ipairs(K.settings) do assert(before[setting.variable] == setting:GetValue(), "tasks and samples preserve " .. setting.variable) end
end

-- Target artwork style changes hide whole legacy sections and keep their controls reusable.
do
  local ta = R.TargetArt
  local style = S.variables.TWICHUI_targetArtStyle
  ta.Set("style", "modern")
  R:OpenSettings("targetArt")
  local view = UI.View("targetArt")
  local appearance
  for _, section in ipairs(view.sections) do
    if section.header and section.header:GetName() == "Appearance" then appearance = section end
  end
  assert(appearance and not appearance.card.shown, "modern hides the entire legacy appearance section")
  assert(not K.rowsById.targetArtScale:Shown(), "modern omits manual scale")
  local beforeStyle = made
  style:SetValue("legacy")
  assert(appearance.card.shown and K.rowsById.targetArtScale:Shown(), "legacy restores its settings immediately")
  assert(made == beforeStyle, "switching styles reuses its frames")
  R.TargetArtPage.Frame().inspect:Fire("OnClick")
  assert(view.rows.targetArtTuneScale.frame:IsVisible(), "clicking the preview opens the chosen artwork tuning")
  style:SetValue("modern")
  assert(not appearance.card.shown, "returning to modern hides legacy sections again")
  local found = false
  for _, result in ipairs(R.SettingsSearch.Run("target portrait")) do
    if result.entry.page == "targetArt" then found = true end
  end
  assert(found, "feature is searchable by its new name")
  UI.Close()
end

---------------------------------------------------------------------------
-- Quick access: the shortcuts under the list's fixed groups, and which navigation teaches them
---------------------------------------------------------------------------
do
  local QA = R.SettingsQuick
  local now = 1900000000
  QA.Now = function() return now end
  local MIN = 60
  local function Reset() c.TwichUIDB.quickAccess = nil; QA.shown = {} end
  -- the list's rows: every frame the window made for a page of the left-hand list (they carry a hover fader)
  local function Items(frame, out)
    if frame.hoverFade and frame.page and frame.scripts.OnClick then out[#out + 1] = frame end
    for _, ch in ipairs(frame.children or {}) do Items(ch, out) end
    return out
  end
  local function Shown(shortcuts)   -- keys of visible primary or shortcut rows, top to bottom
    local rows = {}
    for _, item in ipairs(Items(win, {})) do if item.shown and (shortcuts == nil or (item.shortcut == true) == shortcuts) then rows[#rows + 1] = item end end
    table.sort(rows, function(a, b) return a.navTop < b.navTop end)
    local keys = {}
    for _, item in ipairs(rows) do keys[#keys + 1] = item.page.key end
    return keys, rows
  end
  local function Click(key)
    for _, item in ipairs(Items(win, {})) do if item.page.key == key then item.scripts.OnClick(item); return end end
    error("no row for " .. key)
  end
  local function Has(text) for _, t in ipairs(ShownText(win, {})) do if t == text then return true end end return false end
  local function Index(keys, key) for i, k in ipairs(keys) do if k == key then return i end end end
  local function Score(key)
    local f = QA.Records()
    return f and f[key] and f[key].s or 0
  end

  UI.Close(); Reset()
  R:OpenSettings("overview")
  local keys = Shown()
  assert(not Has("Quick access"), "no history: no section")
  assert(c.TwichUIDB.quickAccess == nil, "opening and looking writes nothing")
  for _, category in ipairs(K.GROUPS) do
    if category.key ~= "home" and #K.GroupPages(category.key) > 0 then
      assert(Has(category.label), "the category is reachable: " .. category.label)
    end
  end
  -- Every registered root has one primary row, even when its category is collapsed.
  local found = {}
  for _, item in ipairs(Items(win, {})) do
    if not item.shortcut then
      assert(not found[item.page.key], "one primary row per feature")
      found[item.page.key] = true
    end
  end
  for _, page in ipairs(K.SidebarOrder()) do assert(found[page.key], page.key) end
  local category
  local function FindCategory(frame)
    if frame.twichuiTip and frame.twichuiTip.title == "Adventure" and frame.scripts.OnClick then category = frame end
    for _, ch in ipairs(frame.children or {}) do FindCategory(ch) end
  end
  FindCategory(win)
  assert(category, "Adventure has a category disclosure")
  UI.Navigate("pins")
  assert(Index(Shown(false), "pins"), "locating a feature expands its category")
  category:Fire("OnClick")
  assert(not Index(Shown(false), "pins"), "category collapses without navigating")
  assert(UI.Selected() == "pins")
  category:Fire("OnClick")
  assert(Index(Shown(false), "pins"), "category expands")
  Click("overview"); now = now + 11 * MIN
  assert(not Has("Quick access"), "one visit offers nothing")
  Click("pins")
  assert(Score("pins") > 1.9, "the second visit counts")
  assert(Has("Quick access"), "the section appears without a reload")
  assert(Index(Shown(true), "pins"), "its shortcut is drawn separately")
  assert(Index(Shown(false), "pins"), "the primary row remains in its category")

  local heading
  local function Find(frame)
    if frame.twichuiTip and frame.twichuiTip.title == "Quick access" then heading = frame end
    for _, ch in ipairs(frame.children or {}) do Find(ch) end
  end
  Find(win)
  assert(heading and heading.twichuiTip.body == "Features you visit often or recently.", "a short tooltip on the heading")

  -- the same feature again is not a visit: a tab of it, a row on it, the row itself, a rerender
  now = now + 30 * MIN
  local score = Score("pins")
  Click("pins"); UI.Navigate("pinsLook"); UI.Navigate("pins"); UI.Navigate("pins", "pinsLookBgColor"); UI.Refresh()
  assert(Score("pins") == score, "staying in a feature adds nothing")
  -- leaving for a tab-less page and coming back counts once
  Click("overview"); UI.Navigate("pinsLook")
  assert(Score("pins") > score, "arriving at a feature's tab from elsewhere is a visit to the feature, not to the tab")
  assert(QA.Records().pinsLook == nil, "tabs are never recorded under their own name")
  score = Score("pins")
  Click("overview"); Click("pins")
  assert(Score("pins") == score, "rapid navigation inside the cooldown adds nothing")

  -- the shortcut works, and a Home card, search and the All features button are routes that count too
  Click("overview")
  Click("pins")
  assert(UI.Selected() == "pins", "choosing a shortcut opens its page")
  now = now + 11 * MIN
  UI.Navigate("overview"); UI.Navigate("food")   -- a Home card, a link: Navigate is the one route
  assert(Score("food") == 1, "navigation from anywhere counts: food")
  UI.SetQuery("gear"); UI.Go({ entry = { page = "gear" } })
  assert(Score("gear") == 1, "a search result counts")

  -- Home and the configuration pages are not features
  for _, key in ipairs({ "overview", "profiles", "sharing", "troubleshooting" }) do UI.Navigate(key); now = now + 11 * MIN; UI.Navigate("overview"); now = now + 11 * MIN end
  local f = QA.Records()
  assert(f.overview == nil and f.profiles == nil and f.sharing == nil and f.troubleshooting == nil, "utility pages are never counted")
  -- primary category membership does not prevent a feature from becoming a shortcut.
  UI.Navigate("chronicle"); UI.Navigate("goldLedger")
  assert(f.chronicle and f.goldLedger, "categorized features are tracked")

  -- the window coming back is not a visit; a command naming a page is
  -- (asked of this window directly: the launcher tries the new Center first)
  Reset(); now = now + 86400
  UI.Close()
  R:OpenLegacySettings("hazard")
  assert(Score("hazard") == 1, "a named page counts when the window opens at it")
  UI.Close(); now = now + 30 * MIN
  R:OpenLegacySettings()
  assert(UI.Selected() == "hazard" and Score("hazard") == 1, "restoring the last page is not a visit")
  R:OpenLegacySettings("hazard")
  assert(Score("hazard") == 1, "naming the page already shown, with the window open, is not a visit")
  UI.Close(); now = now + 30 * MIN
  R:OpenLegacySettings("hazard")
  assert(Score("hazard") > 1.9, "naming it when the window opens counts again")

  -- the list is looked at when the window opens, not while it is used: a page that crosses the line mid-session
  -- is picked up (and the shown ones do not move)
  Reset()
  UI.Close(); R:OpenSettings("overview")
  for _, key in ipairs({ "pins", "food", "hazard" }) do
    for _ = 1, 3 do Click(key); now = now + 11 * MIN; Click("overview"); now = now + 11 * MIN end
  end
  keys = Shown(true)
  local order = { Index(keys, "pins"), Index(keys, "food"), Index(keys, "hazard") }
  assert(order[1] and order[1] < order[2] and order[2] < order[3], "the order they became habits: " .. table.concat(keys, ","))
  for _ = 1, 5 do Click("hazard"); now = now + 11 * MIN; Click("overview"); now = now + 11 * MIN end
  keys = Shown(true)
  assert(Index(keys, "pins") < Index(keys, "food") and Index(keys, "food") < Index(keys, "hazard"), "using a shortcut does not move it")
  for _, key in ipairs({ "gear", "mage", "cozyBag" }) do
    for _ = 1, 2 do Click(key); now = now + 11 * MIN; Click("overview"); now = now + 11 * MIN end
  end
  keys = Shown(true)
  local quick = 0
  for _, k in ipairs(keys) do if k == "pins" or k == "food" or k == "hazard" or k == "gear" or k == "mage" or k == "cozyBag" then quick = quick + 1 end end
  assert(quick == 3, "never more than three shortcuts: " .. table.concat(keys, ","))

  -- A page that is not a shortcut remains reachable and its category expands on navigation.
  Click("restedxp")
  keys = Shown(false)
  assert(Index(keys, "restedxp"), "the active page is visible in its primary category")
  assert(not Index(Shown(true), "restedxp"), "a single visit is not a shortcut")

  -- Navigation pins discovery outside the scrolling workspace and opens only the current module category.
  local _, rows = Shown()
  local inList, pinned = nil, 0
  local lastTop
  for _, row in ipairs(rows) do
    if row.pinned then
      pinned = pinned + 1
      assert(row.parent == rows[1].parent, "discovery is pinned together")
    else
      inList = inList or row.parent
      assert(row.parent == inList, "workspace and shortcut rows share one scroll child")
      if lastTop then assert(row.navTop > lastTop, "workspace rows do not overlap") end
      lastTop = row.navTop
    end
  end
  assert(pinned == 3, "Home, Explore and What's New stay pinned")
  assert(inList and inList.parent:GetScrollChild() == inList, "workspace rows are scrollable")
  local priorBadge = R.SettingsDiscovery.Badge
  R.SettingsDiscovery.Badge = function(key) if key == "healerWatch" then return "Updated" end return priorBadge(key) end
  UI.Navigate("healerWatch")
  local healer, combat
  for _, row in ipairs(inList.children) do
    if row.page and row.page.key == "healerWatch" and not row.shortcut then healer = row end
    if row.text and row.text.GetText and row.text:GetText() == "Combat" then combat = row end
  end
  assert(healer and healer.badge:IsShown() and healer.badge:GetText() == "•", "discovery uses a compact indicator")
  local _, labelX = healer.text:GetPoint(1)
  assert(labelX + healer.text:GetWidth() <= inList:GetWidth() - 18,
    "Healer Watch label has reserved space before the badge")
  local function SelectedNavigation(row)
    if row.navigationSelected ~= nil then return row.navigationSelected end
    return row.sel.parts[1]:IsShown()
  end
  assert(combat and SelectedNavigation(healer) and not SelectedNavigation(combat),
    "only the chosen destination has the navigation selection marker")
  assert(healer.twichuiTip.body():find("Updated", 1, true), "the full release status stays accessible")
  R.SettingsDiscovery.Badge = priorBadge
  UI.Navigate("mapToolbar")
  assert(Index(Shown(false),"mapToolbar") and Index(Shown(false),"worldMap"), "related map tools share a disclosure")
  assert(not Index(Shown(false),"restedxp"), "navigation closes unrelated expanded workspaces")
  UI.Navigate("worldMapPlaces")
  assert(UI.Selected()=="worldMapPlaces" and Index(Shown(false),"worldMap"), "deep map links keep the group reachable")
  UI.Close(); QA.Now = function() return time() end; Reset()
end


do
  local active=R.Profiles.Current()
  assert(not UI.SetReviewPrivacy(true),"review aliases require the developer companion")
  local prior=R.TestLab; R.TestLab={}
  assert(UI.SetReviewPrivacy(true))
  assert(UI.ReviewLabel("profile",active)~=active and UI.ReviewLabel("profile","count"):find("Profile",1,true))
  assert(UI.ReviewLabel("character","count"):find("Character",1,true))
  UI.SetReviewPrivacy(false); R.TestLab=prior
  assert(UI.ReviewLabel("profile",active)==active and R.Profiles.Current()==active,"review aliases never change profile identity")
end

print("PASSED")
