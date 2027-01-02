-- Adventure Center: the run tracker (a compact strip while you are in a party dungeon or raid) and the run summary card.
-- Bosses are shown in encounter order. Gold is loot money only (vendors, mail, trade, bank and the
-- Auction House are excluded). Experience appears only where the client reports it.
local R = TwichUI
local A = R.Adventure
local UI = A.UI
local Store, Runs, Layout = A.Store, A.Runs, A.TrackerLayout
local T = {}
A.Tracker = T

local ICON = { time = R.PATH .. [[media\loot\hourglass-small]], gold = R.PATH .. [[media\npcs\coins-small]],
    deaths = R.PATH .. [[media\partydeath\tombstone]], wish = UI.STAR, loot = R.PATH .. [[media\loot\chest-small]],
    xp = R.PATH .. [[media\loot\upgrade-small]], quests = UI.Art("quests", 16),
    wipes = R.PATH .. [[media\guides\status-failed-small.tga]] }
local SKULL = R.PATH .. [[media\reminders\gallery\reminder-curse-skull-small.tga]]
local STATS = {
    { "time", "statTime", "Time", "Time elapsed" }, { "gold", "statGold", "Gold", "Gold looted" },
    { "deaths", "statDeaths", "Deaths" }, { "wish", "statWishlist", "Wishlist" },
    { "loot", "statLoot", "Loot", "Items seen" }, { "quests", "statQuests", "Quests", "Objectives" },
    { "xp", "statXP", "XP", "Experience" }, { "wipes", "statWipes", "Wipes" },
}
local MAX_BOSSES, BOSS_STEP, BOSS_X = 7, 57, 272
local COMPACT_HEIGHT, COMPACT_STEP, COMPACT_BOSSES = 54, 45, 5
local f, card, ticker, appearance, PaintSummary
local userHidden = {}       -- run id -> hidden by the player for this session
local summaryShown = {}     -- run id -> most advanced snapshot shown this session
local wasInside = false
local route
local positionRouteOwner = {}
local watchedRoute
local Menu

local function BindContext(frame)
    local function OnMouseUp(_, button)
        if button == "RightButton" then return Menu() end
    end
    if frame:IsObjectType("Button") then frame:HookScript("OnMouseUp", OnMouseUp)
    else frame:SetScript("OnMouseUp", OnMouseUp) end
end

---------------------------------------------------------------------------
-- Placement
---------------------------------------------------------------------------
local function Place()
    f:ClearAllPoints()
    f:SetScale(Store.Get("trackerScale"))
    local x, y = Store.Get("trackerX"), Store.Get("trackerY")
    if x and y then f:SetPoint("CENTER", UIParent, "CENTER", x, y)
    else f:SetPoint("TOP", UIParent, "TOP", 0, -96) end
end
local function SavePlace()
    local cx, cy = f:GetCenter()
    if not cx then return end
    local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x = math.floor(cx - UIParent:GetWidth() / s / 2 + .5)
    local y = math.floor(cy - UIParent:GetHeight() / s / 2 + .5)
    Store.Set("trackerX", math.max(-4000, math.min(4000, x)))
    Store.Set("trackerY", math.max(-4000, math.min(4000, y)))
end
-- Where the tracker's centre is, in offsets from the screen's centre: what is saved, or where it sits now.
function T.Position()
    local x, y = Store.Get("trackerX"), Store.Get("trackerY")
    if x and y then return x, y end
    if f and f:GetCenter() then
        local cx, cy = f:GetCenter()
        local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return math.floor(cx - UIParent:GetWidth() / s / 2 + .5), math.floor(cy - UIParent:GetHeight() / s / 2 + .5)
    end
    return 0, math.floor(UIParent:GetHeight() / Store.Get("trackerScale") / 2) - 128
end
-- Sets either offset (nil keeps it); the other stays where the tracker is now.
function T.SetPosition(x, y)
    local cx, cy = T.Position()
    local nx, ny = x or cx, y or cy
    Store.Set("trackerX", math.max(-4000, math.min(4000, nx)))
    Store.Set("trackerY", math.max(-4000, math.min(4000, ny)))
    if f then Place() end
end
function T.ResetPosition()
    Store.Set("trackerX", false); Store.Set("trackerY", false)
    if f then Place() end
end

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------
local function Medal(i)
    local m = UI.Panel(f.bosses, "espresso")
    m:SetSize(51, 52)
    m.portrait = m:CreateTexture(nil, "ARTWORK", nil, 1)
    m.portrait:SetPoint("TOPLEFT", 3, -3); m.portrait:SetPoint("BOTTOMRIGHT", -3, 3)
    m.fallback = m:CreateTexture(nil, "ARTWORK", nil, 1)
    m.fallback:SetPoint("CENTER", 0, 3); m.fallback:SetSize(32, 32)
    UI.Icon(m.fallback, "targetArt", 32)
    local numberBase = R.Look.Solid(m, "OVERLAY", { .10, .065, .045 }, .92)
    m.numberBase = numberBase
    numberBase:SetSize(18, 15); numberBase:SetPoint("BOTTOMLEFT", 3, 3)
    m.num = UI.Text(m, 11, false); m.num:SetPoint("CENTER", numberBase); m.num:SetJustifyH("CENTER")
    -- The shared action-socket rim draws over the portrait but below the
    -- encounter's own defeated and failure artwork.
    if R.GameplayLook then
        m.socket = R.GameplayLook.Art(m, "Gameplay/icon_socket_dark_iron", "ARTWORK", 2)
        m.socket:SetAllPoints()
    end
    m.done = m:CreateTexture(nil, "OVERLAY", nil, 4)
    m.done:SetSize(29, 29); m.done:SetPoint("BOTTOMRIGHT", 3, -2)
    m.done:SetTexture(UI.ADV .. "defeated-seal.tga")
    m.defeated = m:CreateTexture(nil, "OVERLAY", nil, 5)
    m.defeated:SetSize(35, 35); m.defeated:SetPoint("CENTER")
    m.defeated:SetTexture(R.PATH .. [[media\guides\status-failed.tga]])
    m.defeated:SetVertexColor(1, .65, .64)
    m.defeated:SetAlpha(.76)
    m:EnableMouse(true)
    BindContext(m)
    m:SetScript("OnEnter", function(self)
        if not self.boss or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(self.boss.index .. ". " .. UI.Plain(self.boss.name), 1, .94, .80)
        GameTooltip:AddLine(self.kill and (self.kill.t and ("Defeated " .. date("%H:%M", self.kill.t)) or "Defeated") or "Not defeated yet", .85, .80, .70)
        if self.boss.optional then GameTooltip:AddLine("Optional: not needed for a full clear.", .68, .63, .54) end
        if self.boss.rare then GameTooltip:AddLine("Rare: may not appear in every run.", .68, .63, .54) end
        if self.wish and self.wish > 0 then GameTooltip:AddLine(self.wish .. (self.wish == 1 and " wishlist item" or " wishlist items") .. " listed for this dungeon.", .86, .70, .40) end
        GameTooltip:Show()
    end)
    m:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    m.wishMark = m:CreateTexture(nil, "OVERLAY", nil, 3); m.wishMark:SetSize(19, 19); m.wishMark:SetPoint("TOPRIGHT", 3, 3); m.wishMark:SetTexture(UI.STAR)
    m:SetPoint("LEFT", (i - 1) * BOSS_STEP, 0)
    return m
end

local function Stat(id, label)
    local s = CreateFrame("Frame", nil, f)
    s.face = R.CraftLook.PanelFace(s, "espresso")
    s:SetSize(60, 35)
    s.icon = s:CreateTexture(nil, "ARTWORK"); s.icon:SetSize(23, 23); s.icon:SetPoint("LEFT", 6, 0)
    s.icon:SetTexture(ICON[id])
    s.label = UI.Text(s, 10, false, UI.MUTED); s.label:SetPoint("TOPLEFT", 32, -3)
    s.label:SetText(label)
    s.text = UI.Text(s, 15, true); s.text:SetPoint("BOTTOMLEFT", 32, 3)
    s:EnableMouse(true)
    BindContext(s)
    UI.Tip(s, function(self) return self.title end, function(self) return self.body end)
    return s
end

local FlipMode
local function CompactMode()
    local layout, edited = Layout.Get("floating")
    if edited then return layout.single end
    return Store.Get("trackerCompact")
end
Menu = function()
    if UI.IsMenuShown(f) then UI.CloseMenu(f); return end
    if GameTooltip then GameTooltip:Hide() end
    local _, edited = Layout.Get("floating")
    local run = Runs.Current()
    local inst = Runs.Content(run)
    local entries = {
        { text = CompactMode() and "Expand tracker" or "Collapse tracker",
            icon = R.PATH .. [[media\textures\arrow-bronze.tga]], action = function() FlipMode() end },
        { text = "Tracker settings", icon = R.PATH .. [[media\loot\gear-small]], action = function()
            if edited and R.OpenSettings then R:OpenSettings("adventureTracker")
            else T.SetAppearanceShown(true) end
        end },
        { text = Store.Get("trackerLocked") and "Unlock position" or "Lock position", action = function() Store.Set("trackerLocked", not Store.Get("trackerLocked")) end },
        { text = "Reset position", action = T.ResetPosition },
        { text = "Run summary so far", disabled = run == nil, action = function() if run then T.ShowSummary(run) end end },
        { text = "Hide for this run", action = function() if run then userHidden[run.id] = true end; T.Update({}) end },
        { text = "Adventure Center", action = function() A.Open("overview") end },
    }
    if not edited and R.OpenSettings then
        entries[#entries + 1] = { text = "Tracker Layout Designer", action = function() R:OpenSettings("adventureTracker") end }
    end
    if T.CanStartRoute() then
        table.insert(entries, 5, { text = route and "Close route guide" or "Start route guide", action = function()
            if route then T.CloseRoute() else T.StartRoute() end
        end })
        table.insert(entries, 6, { text = "Dungeon Routes map", action = T.OpenRouteMap })
        local recorder = A.RouteRecording
        local floor = recorder and recorder.Floor(inst)
        if floor and recorder.Get(inst.instance, floor) then
            if A.Routing.Available(inst, A.Routing.RAGEFIRE_FLOOR) then
                table.insert(entries, 7, { text = "Use suggested boss order", action = function() T.StartRoute("guide") end })
            end
            table.insert(entries, 7, { text = "Use private route", action = function() T.StartRoute("recorded") end })
        end
    end
    return UI.Menu(f, "Dungeon Tracker", entries, 235)
end

FlipMode = function()
    local layout, edited = Layout.Get("floating")
    if edited then
        layout.single = not layout.single
        layout.preset = "Custom"
        Layout.Save("floating", layout)
    else
        Store.Set("trackerCompact", not Store.Get("trackerCompact"))
    end
end

local function RefreshAppearance()
    if not appearance or not appearance:IsShown() then return end
    appearance.sync = true
    local compact = Store.Get("trackerCompact")
    appearance.compact:Select(compact)
    appearance.expanded:Select(not compact)
    for key, row in pairs(appearance.sliders) do
        local value = math.floor(Store.Get(key) * row.multiplier + .5)
        row.slider:SetValue(value)
        row.value:SetText(value .. "%")
    end
    for key, button in pairs(appearance.toggles) do button:SetChecked(Store.Get(key)) end
    appearance.sync = false
end

local function BuildAppearance()
    local p = UI.Panel(UIParent, "espresso")
    appearance = p
    p:SetFrameStrata("DIALOG"); p:SetClampedToScreen(true); p:EnableMouse(true)
    p:SetSize(316, 395); p:Hide()
    p.sliders, p.toggles = {}, {}
    local function Label(text, x, y, size)
        local value = UI.Text(p, size, size >= 16)
        value:SetPoint("TOPLEFT", x, -y)
        value:SetText(text)
        return value
    end
    Label("Dungeon Tracker", 14, 12, 22)
    p.close = R.FrameLook.Close(p, function() T.SetAppearanceShown(false) end)
    p.close:SetSize(22, 22); p.close:SetPoint("TOPRIGHT", -10, -10)
    UI.Rule(p, 14, 44, 288)
    Label("Display mode", 14, 53, 14)
    p.expanded = UI.Segment(p, "Expanded", 14, 75, 140, function() Store.Set("trackerCompact", false) end)
    p.compact = UI.Segment(p, "Compact", 162, 75, 140, function() Store.Set("trackerCompact", true) end)

    local function Slider(key, title, y, low, high, multiplier)
        Label(title, 14, y, 14)
        local value = UI.Text(p, 14)
        value:SetPoint("TOPRIGHT", -15, -y)
        local slider = CreateFrame("Slider", nil, p)
        slider:SetPoint("TOPLEFT", 16, -y - 21); slider:SetSize(284, 18)
        slider:SetOrientation("HORIZONTAL"); slider:SetMinMaxValues(low, high)
        slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
        R.CraftLook.Sheet(slider, "field", { layer = "BACKGROUND", corner = 4, inset = { 0, 5, 0, 5 } })
        slider:SetThumbTexture(R.PATH .. [[media\style-v2\craft\slider-thumb.tga]])
        slider:GetThumbTexture():SetSize(18, 18)
        slider:SetScript("OnValueChanged", function(_, v)
            if not p.sync then Store.Set(key, math.floor(v + .5) / multiplier) end
        end)
        p.sliders[key] = { slider = slider, value = value, multiplier = multiplier }
    end
    Slider("trackerOpacity", "Background opacity", 116, 0, 100, 1)
    Slider("trackerScale", "Tracker scale", 163, 60, 160, 100)
    UI.Rule(p, 14, 206, 288)
    Label("Shown metrics", 14, 217, 16)

    local function Check(key, label, x, y, width)
        local hit = CreateFrame("Button", nil, p)
        hit:SetPoint("TOPLEFT", x, -y); hit:SetSize(width, 22)
        local check = R.Look.Checkbox(hit, function(value) Store.Set(key, value) end)
        check:SetPoint("LEFT")
        local title = UI.Text(hit, 14)
        title:SetPoint("LEFT", check, "RIGHT", 6, 0); title:SetText(label)
        hit:SetScript("OnClick", function() check:Click() end)
        p.toggles[key] = check
    end
    for i, spec in ipairs(STATS) do
        Check(spec[2], spec[4] or spec[3], 14 + ((i - 1) % 2) * 148, 242 + math.floor((i - 1) / 2) * 23, 140)
    end
    UI.Rule(p, 14, 336, 288)
    Check("trackerEmblem", "Dungeon emblem", 14, 342, 140)
    Check("trackerProgress", "Progress bar", 162, 342, 140)
    Label("Right-click the tracker for run options.", 14, 368, 12)
end

function T.SetAppearanceShown(show)
    if not show then
        if appearance then appearance:Hide() end
        return
    end
    if not T.IsShown() then return end
    if not appearance then BuildAppearance() end
    local scale = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local drop = f:GetBottom() * scale >= appearance:GetHeight() + 8
    appearance:ClearAllPoints()
    appearance:SetPoint(drop and "TOPRIGHT" or "BOTTOMRIGHT", f, drop and "BOTTOMRIGHT" or "TOPRIGHT", 0, drop and -7 or 7)
    appearance:Show()
    RefreshAppearance()
    return appearance
end

function T.AppearanceFrame() return appearance end

local function Controls(_, elapsed)
    f.hoverElapsed = (f.hoverElapsed or 0) + elapsed
    if f.hoverElapsed < .08 then return end
    f.hoverElapsed = 0
    local hoverOnly = Store.Get("trackerHoverOnly")
    local hovered = (appearance and appearance:IsShown()) or UI.IsMenuShown(f)
    if not hovered and hoverOnly then
        if MouseIsOver then hovered = MouseIsOver(f) else hovered = f:IsMouseOver() end
    end
    local alpha = (not hoverOnly or hovered) and 1 or 0
    f:SetAlpha(alpha)
    if f.skin then f.skin:SetAlpha(alpha) end
end

---------------------------------------------------------------------------
-- The player's look: frame (a MenuStyle look), text (font, size, color) and strata. Off, the tracker keeps its own
-- walnut face and fonts. The frame is a sibling placed just behind the tracker, because a child frame would cover
-- the text that the tracker draws on itself.
---------------------------------------------------------------------------

local function InTracker(fs)
    local p = fs:GetParent()
    for _ = 1, 8 do
        if not p then return false end
        if p == f then return true end
        p = p:GetParent()
    end
    return false
end

-- Draws one string in the chosen font, size and color. fresh: its font was just set by the tracker's own code, so
-- what it reads back is the native one. A string we styled earlier is recognised by what it reads back.
local function StyleText(fs, fresh)
    local file, size, flags = fs:GetFont()
    if not file then return end
    local sig = file .. "|" .. size
    if fresh or fs.twichSig ~= sig then fs.twichFile, fs.twichSize, fs.twichFlags = file, size, flags or "" end
    local MS = R.MenuStyle
    local font, scale = Store.Get("trackerFont"), Store.Get("trackerTextScale")
    local targetFile = font ~= "default" and MS and MS.Fonts and MS.Fonts.Resolve(font, fs.twichFile) or fs.twichFile
    local targetSize = math.max(6, math.floor(fs.twichSize * scale / 100 + .5))
    if targetFile ~= file or targetSize ~= size then
        if fs:SetFont(targetFile, targetSize, fs.twichFlags) == false then fs:SetFont(fs.twichFile, targetSize, fs.twichFlags) end
    end
    local now, nowSize = fs:GetFont()
    fs.twichSig = now and (now .. "|" .. nowSize)
    if Store.Get("trackerTextColorOn") then
        if not fs.twichColor then fs.twichColor = { fs:GetTextColor() } end
        local r, g, b = A.TrackerLookColor(Store.Get("trackerTextColor"))
        fs:SetTextColor(r, g, b)
    elseif fs.twichColor then
        fs:SetTextColor(unpack(fs.twichColor)); fs.twichColor = nil
    end
end
-- Settings-only samples use the same text style in their private layout renderer.
function T.StyleSampleText(fs) StyleText(fs, true) end
function A.TrackerLookColor(hex)
    local MS = R.MenuStyle
    -- not "MS and MS.ParseColor(hex)": an "and" keeps only the first of the three values
    if MS then
        local r, g, b = MS.ParseColor(hex)
        if r then return r, g, b end
    end
    return 1, 1, 1
end
if R.CraftLook then
    R.CraftLook.TextHook = function(fs) if f and InTracker(fs) then StyleText(fs, true) end end
end

local function StyleTree(frame)
    for _, region in ipairs({ frame:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "FontString" then StyleText(region) end
    end
    for _, child in ipairs({ frame:GetChildren() }) do StyleTree(child) end
end

function T.Restyle()
    if not f then return end
    local strata = Store.Get("trackerStrata")
    f:SetFrameStrata(strata)
    local skin = f.skin
    local custom = Store.Get("trackerCustomLook") and T.Look ~= nil
    if skin then
        skin:SetFrameStrata(strata)
        skin:SetShown(custom and f:IsShown())
        if custom then
            skin:SetScale(f:GetEffectiveScale() / UIParent:GetEffectiveScale())
            T.Look.Apply(skin)
            if R.FrameLook then R.FrameLook.Frame(skin, T.Look, Store.Get("trackerFrameScale")) end
        end
    end
    StyleTree(f)
end

R:OnInit(function()
    local MS = R.MenuStyle
    if not (MS and MS.New) then return end
    local FL = R.FrameLook
    T.Look = MS.New("adventureTrackerLook", Store.LOOK_DEFAULTS,
        FL and { extraBorders = { { FL.QUIET_BORDER, FL.QUIET_BORDER_LABEL } } } or nil)
    local function Refresh() if f then T.Update({ settings = true }) end end
    T.Look.Subscribe(Refresh)
    MS.Fonts.Subscribe(Refresh)
    Store.OnChange("trackerLook", function(key)
        if key:find("^trackerCustomLook$") or key:find("^trackerStrata$") or key:find("^trackerFont$")
            or key == "trackerPadding" or key == "trackerFrameScale" or key == "trackerX" or key == "trackerY" or key:find("^trackerText") then Refresh() end
    end)
end)

-- The tracker's own face fades with this; a custom look draws its own, so the face is off.
local function TrackerOpacity()
    return Store.Get("trackerCustomLook") and 0 or Store.Get("trackerOpacity") / 100
end

local function Build()
    if f then return end
    f = CreateFrame("Frame", "TwichUIAdventureTracker", UIParent)
    f:SetSize(520, 64); f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetFrameLevel(8)
    f.skin = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    f.skin:SetFrameLevel(6); f.skin:EnableMouse(false); f.skin:SetAllPoints(f); f.skin:Hide()
    f:HookScript("OnShow", function() T.Restyle() end)
    f:SetScript("OnDragStart", function(self) if not Store.Get("trackerLocked") then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePlace() end)
    BindContext(f)
    f.face = R.CraftLook.PanelFace(f, "walnut")
    f.emblem = f:CreateTexture(nil, "ARTWORK")
    f.emblem:SetSize(36, 36); f.emblem:SetPoint("LEFT", 8, 0)
    f.emblem:SetTexture(R.PATH .. [[media\partydeath\role-dps.tga]])
    local artRim = UI.Panel(f, "espresso"); artRim:SetPoint("TOPLEFT", 9, -9); artRim:SetSize(73, 68)
    f.artRim = artRim
    f.art = UI.Banner(artRim); f.art:SetPoint("TOPLEFT", 3, -3); f.art:SetPoint("BOTTOMRIGHT", -3, 3)
    f.name = UI.Text(f, 20, true); f.name:SetSize(169, 24)
    f.progress = UI.Text(f, 14, true, UI.GOLD); f.progress:SetSize(172, 17)
    f.note = UI.Text(f, 12, false, UI.MUTED); f.note:SetSize(172, 15)
    f.bar = UI.Progress(f, 170, 8)
    f.rule = UI.Rule(f, 10, 83, 1)
    f.divider = R.Look.Solid(f, "BORDER", { .59, .42, .25 }, .62)
    f.divider:SetSize(1, 34)
    f.bosses = CreateFrame("Frame", nil, f); f.bosses:SetSize(MAX_BOSSES * BOSS_STEP, 52)
    f.bosses:SetPoint("TOPLEFT", BOSS_X, -11)
    f.medals = {}
    for i = 1, MAX_BOSSES do f.medals[i] = Medal(i) end
    f.extra = UI.Text(f.bosses, 13, false, UI.MUTED); f.extra:SetWidth(185)
    f.more = UI.Button(f.bosses, "+0", nil, nil, 51, 42, function()
        local inst = Runs.Content(Runs.Current())
        if inst then A.Open("journal", { instance = inst.id, tab = "bosses" }) end
    end)
    UI.Tip(f.more, "See every encounter", "Open the instance's Bosses tab in Adventure Journal.")
    f.stats = {}
    for _, s in ipairs(STATS) do f.stats[s[1]] = Stat(s[1], s[3]) end
    BindContext(f.more)
    f:SetScript("OnHide", function() f.skin:Hide(); UI.CloseMenu(f); T.SetAppearanceShown(false); f:SetAlpha(1) end)
    f:Hide()
    Place()
end

---------------------------------------------------------------------------
-- Painting
---------------------------------------------------------------------------
local function Wanted(run)
    return A.active and run and run.state == "active" and Runs.inside and Store.Get("trackerShown") and not userHidden[run.id]
end

local function RouteInstance(run, requested)
    local current = Runs.Content(run)
    if not requested or current and requested.id == current.id then return current end
    -- The two Blackrock Spire wings share the same live map. Until a known boss
    -- identifies the wing, the player can choose a matching prebuilt guide.
    if current and run.instance == 229 and (requested.id == 229 or requested.id == 1229) then
        for _, kill in pairs(run.kills) do if kill.known then return end end
        return A.Content.Instance(requested.id)
    end
end

function T.CanStartRoute(instance)
    local run = Runs.Current()
    if not Wanted(run) then return false end
    local current = RouteInstance(run, instance)
    if not current then return false end
    if A.Routing.Supports(current, A.Routing.DefaultFloor(current)) then return true end
    local floor = A.RouteRecording.Floor(current)
    return floor ~= nil and A.RouteRecording.Get(current.instance, floor) ~= nil
end

local function RecordedBoss(run, inst, point)
    return point.boss and Runs.BossKill(run, A.Content.BossByKey(inst, point.boss))
end

local function SaveRouteStep(run)
    if route and (route.mode == "prebuilt" or route.mode:find("^mapped:")) and run and run.id == route.run and not Store.held then
        local point = route.steps[route.step]
        run.tankAssist = { step = route.step, instance = route.instance, detours = route.includeDetours, mode = route.mode,
            name = point.name, floor = point.floor, kind = point.kind }
    end
end

local function LoadRoute(run, inst, mode, includeDetours, fromStep)
    local saved = run.tankAssist
    local savedMode
    if type(saved) == "table" and saved.instance == inst.id then
        if saved.mode == nil or saved.mode == "prebuilt" then savedMode = "prebuilt" end
        if type(saved.mode) == "string" and A.RouteData.MappedChoices then
            for _, option in ipairs(A.RouteData.MappedChoices(inst)) do
                if saved.mode == "mapped:" .. option.id then savedMode = saved.mode; break end
            end
        end
    end
    if not mode then
        mode = savedMode or A.RouteData.Get(inst) and A.Routing.DefaultMode(inst)
            or A.Routing.Available(inst, A.Routing.RAGEFIRE_FLOOR) and "guide" or "recorded"
    end
    local floor = mode == "recorded" and A.RouteRecording.Floor(inst) or A.Routing.DefaultFloor(inst)
    local steps, title, landmarkFloor = A.Routing.Instructions(inst, floor, mode, includeDetours)
    if not steps then return false end
    local firstStep = 1
    for i, point in ipairs(steps) do
        if point.boss and not point.optional then
            if not RecordedBoss(run, inst, point) then break end
            firstStep = math.min(i + 1, #steps)
        end
    end
    local detours = includeDetours ~= false
    if savedMode and mode == savedMode and saved.detours == detours
        and Store.Int(saved.step, 1, #steps) then
        local point = steps[saved.step]
        if A.Routing.CheckpointMatches(point, saved, landmarkFloor) then
            firstStep = math.max(firstStep, saved.step)
        end
    end
    if Store.Int(fromStep, 2, #steps) then firstStep = math.max(firstStep, fromStep) end
    route = { run = run.id, instance = inst.id, step = firstStep, steps = steps, title = title, mode = mode, includeDetours = detours }
    SaveRouteStep(run)
    if A.NavigationEvidence then A.NavigationEvidence.RouteStarted() end
    return true
end

function T.StartRoute(mode, includeDetours, instance, fromStep)
    if not T.CanStartRoute(instance) then return false end
    local run = Runs.Current()
    local saved = run.tankAssist
    local savedInstance = not instance and run.instance == 229 and type(saved) == "table"
        and (saved.instance == 229 or saved.instance == 1229) and A.Content.Instance(saved.instance)
    local inst = RouteInstance(run, instance or savedInstance) or Runs.Content(run)
    if includeDetours == nil and type(saved) == "table" and saved.instance == inst.id then includeDetours = saved.detours end
    if not LoadRoute(run, inst, mode, includeDetours, fromStep) then return false end
    T.Update()
    return true
end

function T.StepRoute(delta)
    if not route or (delta ~= 1 and delta ~= -1) then return end
    T.SetRouteStep(math.max(1, math.min(#route.steps, route.step + delta)))
end

function T.SetRouteStep(index, source)
    if not route or not Store.Int(index, 1, #route.steps) or route.step == index then return end
    local previous = route.step
    route.step = index
    if A.NavigationEvidence then A.NavigationEvidence.Route(source or "manual", previous, index) end
    route.positionState = nil
    SaveRouteStep(Runs.Current())
    T.Update()
end

function T.CloseRoute()
    route = nil
    T.Update()
end

function T.RouteState()
    if route then return route.step, #route.steps, route.title end
end

function T.RoutePreview(inst)
    if route and route.instance == inst.id and route.mode ~= "guide" then
        return route.mode, route.step, route.includeDetours
    end
end

local function ReadRoutePosition(sample)
    if not route or route ~= watchedRoute then return end
    local run = Runs.Current()
    if not Runs.inside or not run or run.id ~= route.run or run.state ~= "active" then return end
    if (sample.restriction and sample.status ~= "live") or sample.reason == "restricted" or sample.reason == "outside" then
        route.positionState = nil
        return
    end
    local reader = A.DungeonPosition
    local step = route.steps[route.step]
    local _, point = reader.MatchFloor(sample, route.positionBindings)
    local target, advance
    if step.verifiedTransition then
        local pin = step.transitionPin or step.pin
        target = { verified = true, instance = route.worldInstance, floor = step.floor,
            toFloor = step.toFloor, x = pin[1], y = pin[2] }
        route.positionState, advance = reader.AdvanceTransition(route.positionState, point, target)
    elseif step.arrivalRadius or step.worldArrival then
        target = { verified = true, instance = route.worldInstance, floor = step.floor, key = route.step,
            kind = step.kind, x = step.pin[1], y = step.pin[2], radius = step.arrivalRadius, worldArrival = step.worldArrival }
        route.positionState, advance = reader.AdvanceCandidate(route.positionState, point, target)
    end
    if advance then T.SetRouteStep(route.step + 1, step.verifiedTransition and "floor" or "position") end
end

local function WatchRoutePosition(run)
    local reader = A.DungeonPosition
    local step = route and route.steps[route.step]
    local nextStep = route and route.steps[route.step + 1]
    local transition = step and step.verifiedTransition and (step.transitionPin or step.pin)
        and nextStep and nextStep.floor == step.toFloor
    local watch = run and step and nextStep and Store.Get("routeAutoProgress") and (step.arrivalRadius or step.worldArrival or transition)
    if watchedRoute and (not watch or route ~= watchedRoute) then
        reader.Unsubscribe(positionRouteOwner)
        watchedRoute.positionState = nil
        watchedRoute = nil
    end
    if not watch or watchedRoute then return end
    if not route.positionBindings then
        local inst = A.Content.Instance(route.instance)
        local data, _, _, _, overhead = A.Journal.MapPresentation(inst)
        local floors = data and data.floors or overhead and { overhead }
        route.positionBindings = reader.FloorBindings(run.instance, floors)
        route.worldInstance = run.instance
    end
    if #route.positionBindings == 0 then return end
    watchedRoute = route
    reader.Subscribe(positionRouteOwner, ReadRoutePosition)
end

-- The tracker bar's "Dungeon map" button: show the popped-out map for the dungeon you are in, or hide it again.
function T.ToggleDungeonMap()
    local inst = Runs.Content(Runs.Current())
    if not inst then return end
    local open = A.Routing.Popout()
    if open and open.inst == inst then A.Routing.ClosePopout() else A.Routing.ShowPopout(inst) end
    T.Update({})
end

function T.OpenRouteMap()
    local inst = route and A.Content.Instance(route.instance) or Runs.Content(Runs.Current())
    if inst and T.CanStartRoute(inst) then
        if route and A.Routing.ShowPopout(inst) then return end
        A.Open("journal", { instance = inst.id, tab = "map", tankAssist = true, trackerRoute = route ~= nil })
    end
end

local function PaintRoute(top, opacity, width)
    if not route then
        if f.route then f.route:Hide() end
        return 0
    end
    if not f.route then
        local row = CreateFrame("Frame", nil, f)
        row.face = R.CraftLook.PanelFace(row, "espresso")
        f.route = row
        row.title = UI.Text(row, 13, true, UI.GOLD)
        row.title:SetPoint("TOPLEFT", 8, -5)
        row.note = UI.Text(row, 13, false, UI.IVORY, true)
        row.note:SetPoint("TOPLEFT", 8, -23)
        row.note:SetJustifyV("TOP")
        row.back = UI.Button(row, "Back", nil, nil, 44, 24, function() T.StepRoute(-1) end)
        row.next = UI.Button(row, "Next", nil, nil, 44, 24, function() T.StepRoute(1) end)
        row.done = UI.Button(row, "Close", nil, nil, 47, 24, T.CloseRoute)
        row.map = UI.Button(row, "Map", nil, nil, 41, 24, T.OpenRouteMap)
        row.done:SetPoint("RIGHT", -5, 0)
        row.next:SetPoint("RIGHT", row.done, "LEFT", -3, 0)
        row.back:SetPoint("RIGHT", row.next, "LEFT", -3, 0)
        row.map:SetPoint("RIGHT", row.back, "LEFT", -3, 0)
        row:EnableMouse(true)
        for _, region in ipairs({ row, row.back, row.next, row.done, row.map }) do BindContext(region) end
        UI.Tip(row, function() return row.title:GetText() end, function() return row.note:GetText() end)
    end
    local row = f.route
    Layout.Backdrop(row.face, opacity)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 8, -top)
    row:SetPoint("TOPRIGHT", -8, -top)
    row.title:SetWidth(width - 218)
    row.note:SetWidth(width - 218)
    row.note:SetHeight(0)
    local point = route.steps[route.step]
    local cue = A.Routing.Cue(point.kind)
    UI.Set(row.title, ("%d/%d · %s%s"):format(route.step, #route.steps, cue and (cue .. ": ") or "", point.name))
    UI.Set(row.note, point.note)
    local noteHeight = math.max(17, math.ceil(row.note:GetStringHeight()) + 2)
    row.note:SetHeight(noteHeight)
    local height = math.max(58, 28 + noteHeight)
    row:SetHeight(height)
    row.back:SetEnabled(route.step > 1)
    row.next:SetEnabled(route.step < #route.steps)
    row:Show()
    return height + 8
end

local function Tick()
    if not f or not f:IsShown() then return end
    local run = Runs.Current()
    if run and f.layout and f.layout:IsShown() then
        f.layout:SetElapsed(UI.Duration(Runs.Elapsed(run)))
        return
    end
    local timer = f.stats.time
    if run and timer:IsShown() then
        timer.text:SetText(UI.Duration(Runs.Elapsed(run)))
        if timer.text:GetStringWidth() > timer:GetWidth() - (f.compact and 24 or 34) then T.Update() end
    end
end
local function StartTicker()
    if ticker or not (C_Timer and C_Timer.NewTicker) then return end
    ticker = C_Timer.NewTicker(1, R.Perf.Wrap("adventure.trackerTick", Tick))
end
local function StopTicker() if ticker then ticker:Cancel(); ticker = nil end end
function T.TickerActive() return ticker ~= nil end

local function Values(run)
    return {
        time = { UI.Duration(Runs.Elapsed(run)), "Elapsed time", "Time from the first pull to the clear or last visit." },
        gold = { UI.Money(run.gold), "Gold looted", "Money looted in this run." },
        deaths = { tostring(run.deaths or 0), "Your deaths", "How many times you died during this run." },
        wish = { tostring(Runs.WishRemaining(run)), "Wishlist drops still possible", "Starred items whose boss you have not defeated yet." },
        loot = { tostring(#(run.loot or {})), "Items seen", "Item drops you saw from loot messages." },
        quests = { run.quests and ((run.quests.done or 0) .. "/" .. (run.quests.total or 0)) or "—", "Quest progress", "Progress for applicable quests in your log on entry." },
        xp = { run.xpKnown and tostring(run.xp) or "—", "Experience", run.xpKnown and "Experience gained in this run." or "No experience reported yet." },
        wipes = { tostring(run.wipes or 0), "Group wipes", "Full party wipes recorded by the run tracker." },
    }
end

function T.Snapshot(run)
    local inst = Runs.Content(run)
    local killed, required = Runs.Progress(run)
    local data = { name = UI.Plain(run.name), kind = run.kind, instance = inst, killed = killed, required = required, bosses = {} }
    for _, boss in ipairs(inst and inst.bosses or {}) do
        local kill = Runs.BossKill(run, boss)
        data.bosses[#data.bosses + 1] = { boss = boss, kill = kill }
        if not kill and not data.nextBoss and not (boss.optional or boss.rare) then data.nextBoss = UI.Plain(boss.name) end
    end
    for id, value in pairs(Values(run)) do data[id] = value[1] end
    if inst and A.Routing.PopoutAvailable(inst) then
        data.map = "Map"
        local open = A.Routing.Popout()
        data.mapOpen = open ~= nil and open.inst == inst
    end
    if not run.quests or (run.quests.total or 0) == 0 then data.quests = nil end
    if route and route.run == run.id then
        local point = route.steps[route.step]
        data.routeIndex, data.routeTotal = route.step, #route.steps
        data.route = ("%d/%d · %s"):format(route.step, #route.steps, UI.Plain(point.name))
        data.routeNote = UI.Plain(point.note)
    end
    return data
end

local function PaintLayout(run, layout)
    T.SetAppearanceShown(false)
    if not f.layout then
        f.layout = Layout.View(f, {
            context = BindContext, step = T.StepRoute, map = T.OpenRouteMap, toggleMap = T.ToggleDungeonMap, bosses = function()
                local inst = Runs.Content(Runs.Current())
                if inst then A.Open("journal", { instance = inst.id, tab = "bosses" }) end
            end,
        })
    end
    f.name:Hide(); f.progress:Hide(); f.bar:Hide(); f.note:Hide(); f.rule:Hide()
    f.artRim:Hide(); f.emblem:Hide(); f.bosses:Hide(); f.divider:Hide()
    if f.route then f.route:Hide() end
    for _, stat in pairs(f.stats) do stat:Hide() end
    local pad = Store.Get("trackerPadding")
    f.layout:ClearAllPoints()
    f.layout:SetPoint("TOPLEFT", pad, -pad)
    f.layout:Show()
    local width, height = f.layout:Paint(layout, T.Snapshot(run), UIParent:GetWidth() - 44)
    local fw, fh = math.max(24, width + 2 * pad), math.max(24, height + 2 * pad)
    Layout.Backdrop(f.face, TrackerOpacity())
    f:SetSize(fw, fh)
    f:SetScale(math.min(Store.Get("trackerScale"), (UIParent:GetWidth() - 24) / fw, (UIParent:GetHeight() - 24) / fh))
    f.compact = layout.single
    return f.layout.parts.time and f.layout.parts.time:IsShown()
end

local function Paint(run)
    if f.layout then f.layout:Hide() end
    f.name:Show(); f.progress:Show(); f.bosses:Show()
    local compact = Store.Get("trackerCompact")
    f.compact = compact
    local opacity = TrackerOpacity()
    local emblem, progressBar = Store.Get("trackerEmblem"), Store.Get("trackerProgress")
    local inst = Runs.Content(run)
    local killed, required, total, extra = Runs.Progress(run)
    local identityX = compact and (emblem and 50 or 12) or (emblem and 92 or 12)
    local height = compact and COMPACT_HEIGHT or 137
    Layout.Backdrop(f.face, opacity)
    f.artRim:SetShown(emblem and not compact)
    if emblem and not compact then f.art:SetInstance(inst) end
    f.emblem:SetShown(emblem and compact)
    f.emblem:ClearAllPoints(); f.emblem:SetPoint("TOPLEFT", 8, -9)
    f.name:ClearAllPoints(); f.name:SetPoint("TOPLEFT", identityX, compact and (progressBar and -6 or -9) or -8)
    f.progress:ClearAllPoints(); f.progress:SetPoint("TOPLEFT", identityX, compact and (progressBar and -27 or -31) or -35)
    f.note:ClearAllPoints(); f.note:SetPoint("TOPLEFT", identityX, -64)
    UI.Set(f.name, run.name)
    local nameWidth = compact and math.max(145, math.min(238, math.ceil(f.name:GetStringWidth()) + 8)) or 169
    f.name:SetWidth(nameWidth)
    f.progress:SetText(required > 0 and (killed .. " / " .. required .. " bosses" .. (killed >= required and " · clear" or "")) or "Boss list unknown")
    f.progress:SetWidth(compact and math.max(nameWidth, 153) or 172)
    f.bar:ClearAllPoints(); f.bar:SetPoint("TOPLEFT", identityX, compact and -45 or -54)
    f.bar:SetSize(compact and nameWidth or 170, compact and 4 or 8)
    f.bar:SetShown(progressBar)
    f.bar:SetValue(required > 0 and killed / required or 0, required > 0 and killed >= required and UI.GREEN or UI.GOLD)
    local notes, flags = {}, run.flags or {}
    if flags.resumed then notes[#notes + 1] = flags.resumed == "reload" and "Resumed after reload" or "Re-entered" end
    if flags.afterInferredReset then notes[#notes + 1] = "New run after a reset" end
    if #notes == 0 then notes[1] = run.completedAt and "Clear recorded" or run.kind == "raid" and "Raid in progress" or "Dungeon in progress" end
    f.note:SetText(table.concat(notes, " · "))
    -- Medallions
    local wished = inst and A.Loot.WishedByInstance()[inst.id]
    local limit, step = compact and COMPACT_BOSSES or MAX_BOSSES, compact and COMPACT_STEP or BOSS_STEP
    local shown = math.min(total, limit)
    local portraitX = compact and (identityX + nameWidth + 16) or BOSS_X
    f.bosses:ClearAllPoints(); f.bosses:SetPoint("TOPLEFT", portraitX, compact and -6 or -11)
    f.bosses:SetHeight(compact and 42 or 52)
    for i, m in ipairs(f.medals) do
        local boss = i <= shown and inst and inst.bosses[i]
        m:SetShown(boss and true or false)
        if boss then
            m:ClearAllPoints(); m:SetPoint("LEFT", (i - 1) * step, 0)
            m:SetSize(compact and 40 or 51, compact and 42 or 52)
            local kill = Runs.BossKill(run, boss)
            m.boss, m.kill = boss, kill
            local portrait = UI.EncounterPortrait(m.portrait, boss, inst)
            m.portrait:SetShown(portrait ~= "placeholder")
            m.fallback:SetShown(portrait == "placeholder")
            for _, image in ipairs({ m.portrait, m.fallback }) do
                if image.SetDesaturation then image:SetDesaturation(kill and (compact and .24 or 1) or 0)
                else image:SetDesaturated(kill ~= nil and not compact) end
                image:SetAlpha(kill and (compact and .96 or .52) or 1)
            end
            m.num:SetShown(not compact); m.numberBase:SetShown(not compact)
            m.num:SetText(tostring(i))
            m.done:SetShown(kill ~= nil and not compact)
            m.defeated:SetShown(kill ~= nil and compact)
            m:SetAlpha((boss.optional or boss.rare) and not kill and .7 or 1)
            local n = 0
            if wished and wished.bosses[boss.key] then for _ in pairs(wished.bosses[boss.key]) do n = n + 1 end end
            m.wish = n; m.wishMark:SetShown(n > 0 and not kill)
        end
    end
    local overflow = total - shown
    f.more:ClearAllPoints(); f.more:SetPoint("LEFT", shown * step + 1, 0); f.more:SetShown(overflow > 0)
    f.more:SetSize(compact and 37 or 51, compact and 35 or 42)
    f.more.text:SetWidth(compact and 29 or 39)
    f.more:SetText("+" .. overflow)
    f.extra:ClearAllPoints(); f.extra:SetPoint("LEFT", shown * step + 2, 0)
    f.extra:SetText(shown == 0 and (extra > 0 and (extra .. " encounters recorded") or "Awaiting first encounter") or "+" .. extra .. " other")
    local hasExtra = (shown == 0 and not compact) or (overflow <= 0 and extra > 0)
    f.extra:SetShown(hasExtra)
    local portraitEnd = portraitX + shown * step + (overflow > 0 and (compact and 41 or 57)
        or hasExtra and (compact and math.ceil(f.extra:GetStringWidth()) + 6 or 66) or 0)
    -- Stats
    local x = compact and portraitEnd + 18 or 10
    local y = compact and -11 or -91
    local values = Values(run)
    local hasStats = false
    for _, s in ipairs(STATS) do
        local id, key = s[1], s[2]
        local stat = f.stats[id]
        local on = Store.Get(key) and (id ~= "quests" or (run.quests and (run.quests.total or 0) > 0))
        stat:SetShown(on and true or false)
        if on then
            hasStats = true
            local v = values[id]
            stat.text:SetText(v[1]); stat.title, stat.body = v[2], v[3]
            stat.face:SetShown(not compact); stat.face.rim:SetShown(not compact)
            Layout.Backdrop(stat.face, opacity)
            stat.label:SetShown(not compact)
            stat.text:ClearAllPoints()
            if compact then stat.text:SetPoint("LEFT", 24, 0) else stat.text:SetPoint("BOTTOMLEFT", 32, 3) end
            stat.icon:SetTexture(compact and id == "deaths" and SKULL or ICON[id])
            stat.icon:SetDesaturated(compact and id == "deaths")
            stat.icon:ClearAllPoints(); stat.icon:SetPoint("LEFT", compact and 0 or 6, 0)
            stat.icon:SetSize(compact and 21 or 23, compact and 21 or 23)
            local valueWidth = math.ceil(stat.text:GetStringWidth())
            if id == "time" then valueWidth = math.max(38, valueWidth) end
            stat:SetWidth(compact and math.max(38, valueWidth + 27)
                or math.max(stat.label:GetStringWidth(), valueWidth) + 40)
            stat:SetHeight(compact and 32 or 35)
            stat:ClearAllPoints(); stat:SetPoint("TOPLEFT", x, y)
            x = x + stat:GetWidth() + (compact and 11 or 6)
        end
    end
    f.divider:ClearAllPoints(); f.divider:SetPoint("TOPLEFT", portraitEnd + 1, -10)
    f.divider:SetShown(compact and hasStats and shown > 0 and opacity > 0)
    local width = compact and x - (hasStats and 11 or 18) + 12 or math.max(455, x + 7, portraitEnd + 12)
    if route then width = math.max(width, 480) end
    f:SetWidth(width)
    f:SetHeight(height + PaintRoute(height - 2, opacity, width))
    f:SetScale(math.min(Store.Get("trackerScale"), (UIParent:GetWidth() - 24) / width))
    f.rule:SetWidth(width - 20); f.rule:SetShown(not compact and opacity > 0)
    f.note:SetShown(not compact)
    RefreshAppearance()
end

local function SummaryStage(run)
    return (run.completedAt or run.state == "complete") and "clear" or "progress"
end

local function OfferSummary(run)
    if run and summaryShown[run.id] ~= SummaryStage(run) then T.ShowSummary(run) end
end

function T.Update(dirty)
    local run = Runs.Current()
    local inside = Runs.inside == true
    if route and (not inside or not run or run.id ~= route.run or run.state ~= "active") then route = nil end
    if route and dirty and (dirty.kill or dirty.complete) then
        local inst = Runs.Content(run)
        if inst and inst.id == route.instance then
            local point = route.steps[route.step]
            if route.step < #route.steps and RecordedBoss(run, inst, point) then
                route.step = route.step + 1
                if A.NavigationEvidence then A.NavigationEvidence.Route("boss", route.step - 1, route.step) end
                route.positionState = nil
                SaveRouteStep(run)
            end
        elseif inst and not RouteInstance(run, A.Content.Instance(route.instance)) then
            if not LoadRoute(run, inst, nil, route.includeDetours) then route = nil end
        end
    end
    WatchRoutePosition(run)
    A.Routing.SyncPopout()
    if not dirty and A.Broker and A.Broker.UpdateTracker then A.Broker.UpdateTracker() end
    if dirty and card and card:IsShown() and card.run then
        if dirty.runDeleted and not Runs.ByID(card.run.id) then card:Hide(); card.run = nil
        else PaintSummary(card.run) end
    end
    -- Leaving an instance mid-run, or a run ending, offers the summary once.
    if dirty and A.active and Store.Get("summaryShown") then
        if wasInside and not inside then
            local last = run or Runs.History(nil, 1)[1]
            if last and (next(last.kills) or #last.loot > 0) then OfferSummary(last) end
        elseif dirty.complete then
            OfferSummary(run)
        elseif dirty["end"] then
            local last = Runs.History(nil, 1)[1]
            if last and last.state ~= "active" and next(last.kills) then OfferSummary(last) end
        end
    end
    wasInside = inside
    if not Wanted(run) then
        if f then f:Hide() end
        StopTicker()
        return
    end
    Build()
    if dirty and (dirty.settings or dirty.start) then Place() end
    local layout, custom = Layout.Get("floating")
    local timed
    if custom then timed = PaintLayout(run, layout)
    else Paint(run); timed = f.stats.time:IsShown() end
    f:Show()
    T.Restyle()
    local hover = Store.Get("trackerHoverOnly")
    f:SetScript("OnUpdate", hover and Controls or nil)
    Controls(f, .08)
    if timed then StartTicker() else StopTicker() end
end
function T.Hide()
    route = nil
    WatchRoutePosition()
    A.Routing.ClosePopout()
    if f then f:Hide() end
    if card then card:Hide() end
    StopTicker()
end
-- The header button: show or hide the tracker for this run.
function T.Toggle()
    local run = Runs.Current()
    if not run then A.Open("overview"); return end
    if not Runs.inside then T.ShowSummary(run); return end
    if Wanted(run) then userHidden[run.id] = true
    else
        userHidden[run.id] = nil
        if not Store.Get("trackerShown") then Store.Set("trackerShown", true) end
    end
    T.Update({})
end
function T.IsShown() return f ~= nil and f:IsShown() end

---------------------------------------------------------------------------
-- Run summary
---------------------------------------------------------------------------
local function BuildCard()
    if card then return end
    card = CreateFrame("Frame", "TwichUIAdventureSummary", UIParent)
    local width = 534
    card:SetSize(width, 470); card:SetPoint("TOP", UIParent, "TOP", 0, -152); card:SetFrameStrata("FULLSCREEN_DIALOG")
    card:SetClampedToScreen(true); card:EnableMouse(true); card:SetMovable(true); card:RegisterForDrag("LeftButton")
    card:SetScript("OnDragStart", card.StartMoving)
    card:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); self.userPlaced = true end)
    R.CraftLook.PanelFace(card, "walnut")
    local hero = UI.Panel(card, "chestnut"); hero:SetPoint("TOPLEFT", 8, -8); hero:SetSize(width - 16, 116)
    card.art = UI.Banner(hero); card.art:SetPoint("TOPLEFT", 3, -3); card.art:SetPoint("BOTTOMRIGHT", -3, 3)
    local shade = R.Look.Solid(hero, "ARTWORK", { .08, .047, .03 }, .68)
    shade:SetDrawLayer("ARTWORK", 2); shade:SetAllPoints(card.art)
    card.title = UI.Text(hero, 13, true, UI.GOLD); card.title:SetDrawLayer("OVERLAY", 3); card.title:SetPoint("TOPLEFT", 14, -9); card.title:SetText("Run Summary")
    card.name = UI.Text(hero, 26, true); card.name:SetDrawLayer("OVERLAY", 3); card.name:SetPoint("TOPLEFT", 14, -29); card.name:SetWidth(width - 72)
    card.state = UI.Text(hero, 13); card.state:SetDrawLayer("OVERLAY", 3); card.state:SetPoint("TOPLEFT", 15, -60); card.state:SetWidth(width - 60)
    card.progress = UI.Text(hero, 12, false, UI.IVORY); card.progress:SetDrawLayer("OVERLAY", 3); card.progress:SetPoint("BOTTOMLEFT", 15, 23)
    card.bar = UI.Progress(hero, width - 46, 8); card.bar:SetPoint("BOTTOMLEFT", 15, 12)
    card.close = R.FrameLook.Close(hero, function() card:Hide() end); card.close:SetPoint("TOPRIGHT", -6, -6); card.close:SetSize(22, 22)
    UI.Tip(card.close, "Close Run Summary")

    card.stats = {}
    local metricW = (width - 40) / 4
    for i, data in ipairs({ { "Time", "time" }, { "Gold looted", "gold" }, { "Your deaths", "deaths" }, { "Quests", "quests" } }) do
        local box = UI.Panel(card, "walnut"); box:SetPoint("TOPLEFT", 8 + (i - 1) * (metricW + 8), -133); box:SetSize(metricW, 53)
        local icon = box:CreateTexture(nil, "ARTWORK"); icon:SetTexture(ICON[data[2]]); icon:SetSize(24, 24); icon:SetPoint("LEFT", 7, 0)
        local text = UI.Text(box, 12, false, UI.MUTED); text:SetPoint("TOPLEFT", 34, -8); text:SetWidth(metricW - 36); text:SetText(data[1])
        local value = UI.Text(box, 16, true); value:SetPoint("BOTTOMLEFT", 34, 6); value:SetWidth(metricW - 36)
        card.stats[i] = value
    end

    local encounters = UI.Card(card, "Recorded encounters", "journal"); encounters:SetPoint("TOPLEFT", 8, -196); encounters:SetSize(253, 112)
    card.kills = {}
    for i = 1, 3 do
        local frame = CreateFrame("Frame", nil, encounters.body); frame:SetSize(227, 20); frame:SetPoint("TOPLEFT", 0, -(i - 1) * 21)
        frame.icon = frame:CreateTexture(nil, "ARTWORK"); frame.icon:SetSize(17, 17); frame.icon:SetPoint("LEFT")
        frame.text = UI.Text(frame, 12); frame.text:SetPoint("LEFT", 23, 0); frame.text:SetWidth(202)
        UI.Tip(frame, function(self) return self.label end)
        frame:EnableMouse(true)
        card.kills[i] = frame
    end
    card.noKills = UI.Text(encounters.body, 13, false, UI.MUTED, true); card.noKills:SetPoint("TOPLEFT", 0, -4); card.noKills:SetSize(220, 49); card.noKills:SetJustifyV("TOP")

    local treasure = UI.Card(card, "Loot recorded", "loot"); treasure:SetPoint("TOPLEFT", 271, -196); treasure:SetSize(255, 112)
    card.icons = {}
    for i = 1, 6 do
        local icon = UI.ItemIcon(treasure.body, 30); icon:SetPoint("TOPLEFT", (i - 1) * 37, 0)
        icon.star = icon:CreateTexture(nil, "OVERLAY", nil, 3); icon.star:SetSize(12, 12); icon.star:SetPoint("TOPRIGHT", 3, 3); icon.star:SetTexture(UI.STAR)
        card.icons[i] = icon
    end
    card.lootLine = UI.Text(treasure.body, 12, false, UI.MUTED); card.lootLine:SetPoint("TOPLEFT", 0, -40); card.lootLine:SetWidth(231)
    card.lootNone = UI.Text(treasure.body, 13, false, UI.MUTED); card.lootNone:SetPoint("TOPLEFT", 0, -4); card.lootNone:SetText("No item drops recorded.")

    local party = UI.Card(card, "Party", "players", "Rate group…", function()
        if card.run then card:Hide(); A.Open("players", { run = card.run.id }) end
    end)
    party:SetPoint("TOPLEFT", 8, -318); party:SetSize(width - 16, 76)
    card.partyPanel = party
    card.rate = party.action
    UI.Tip(card.rate, "Rate group", "Review teammates privately in your Player Journal.")
    card.party = {}
    for i = 1, 4 do
        local frame = CreateFrame("Frame", nil, party.body); frame:SetSize(110, 27); frame:SetPoint("TOPLEFT", (i - 1) * 116, 0)
        frame.art = frame:CreateTexture(nil, "ARTWORK"); frame.art:SetSize(22, 22); frame.art:SetPoint("LEFT")
        frame.name = UI.Text(frame, 12); frame.name:SetPoint("LEFT", 27, 0); frame.name:SetWidth(83)
        frame:EnableMouse(true)
        UI.Tip(frame, function(self) return self.fullName end, function(self) return self.detail end)
        card.party[i] = frame
    end
    card.partyNote = UI.Text(party.body, 12, false, UI.MUTED); card.partyNote:SetPoint("LEFT", 0, 0)

    local row = 434
    card.history = UI.Button(card, "Run History", 10, row, 104, 27, function()
        if card.run then card:Hide(); A.Open("history", { run = card.run.id }) end
    end)
    card.journal = UI.Button(card, "Journal", 120, row, 80, 27, function()
        local inst = card.run and Runs.Content(card.run)
        if inst then card:Hide(); A.Open("journal", { instance = inst.id, tab = "history" }) end
    end)
    UI.Tip(card.journal, "Adventure Journal", "Open this dungeon's page in the Adventure Journal.")
    card.keep = UI.Button(card, "Keep run", 232, row, 90, 27, function()
        if not card.run then return end
        Runs.Keep(card.run.id, true)
        card:Hide()
    end, "confirmation")
    card.discard = UI.Button(card, "Discard run", 328, row, 100, 27, function()
        local run = card.run
        if not run then return end
        if not card.confirmDiscard then
            card.confirmDiscard = true
            card.discard:SetText("Sure? Discard")
            return
        end
        card.confirmDiscard = nil
        if Runs.Discard(run.id) then card:Hide(); card.run = nil end
    end, "danger")
    card:HookScript("OnHide", function() card.confirmDiscard = nil; card.discard:SetText("Discard run") end)
    card.xp = UI.Text(card, 12, false, UI.MUTED); card.xp:SetPoint("BOTTOMRIGHT", -12, 44)
    card.done = UI.Button(card, "Close", 451, row, 73, 27, function() card:Hide() end)
    tinsert(UISpecialFrames, "TwichUIAdventureSummary")
end

function PaintSummary(run)
    local inst = Runs.Content(run)
    local killed, required, _, extra = Runs.Progress(run)
    card.art:SetInstance(inst)
    UI.Set(card.name, run.name)
    local clear = SummaryStage(run) == "clear"
    local state = clear and "Clear recorded" or run.state == "partial" and "Partial clear" or run.state == "abandoned" and "Left early"
        or Runs.inside and "In progress" or "Run paused"
    local reason = run.endReason == "reset" and " · instance reset" or run.endReason == "expired" and " · window to resume ended"
        or run.endReason == "left" and " · entered another instance" or ""
    card.state:SetText(state .. reason .. " · " .. UI.Date(run.started))
    card.state:SetTextColor(unpack(clear and UI.GREEN or run.state == "partial" and UI.AMBER or UI.IVORY))
    card.progress:SetText(required > 0 and (killed .. "/" .. required .. " required bosses defeated" .. (extra > 0 and (" · " .. extra .. " other") or ""))
        or extra > 0 and (extra .. " encounters recorded") or "Boss list unavailable")
    card.bar:SetValue(required > 0 and killed / required or 0, clear and UI.GREEN or UI.GOLD)
    card.stats[1]:SetText(UI.Duration(Runs.Elapsed(run)))
    card.stats[2]:SetText(UI.Money(run.gold))
    card.stats[3]:SetText(tostring(run.deaths))
    card.stats[4]:SetText(run.quests and ((run.quests.total or 0) > 0 and ((run.quests.done or 0) .. "/" .. run.quests.total) or "None") or "Unknown")
    card.xp:SetShown(Store.Get("statXP")); card.xp:SetText(run.xpKnown and (run.xp .. " XP") or "XP unrecorded")

    local kills = {}
    for key, kill in pairs(run.kills) do
        local boss = A.Content.BossByKey(inst, key)
        if not boss or key == boss.key or not run.kills[boss.key] then
            kills[#kills + 1] = { key = key, kill = kill, boss = boss }
        end
    end
    table.sort(kills, function(a, b)
        local at, bt = a.kill.t or 0, b.kill.t or 0
        return at == bt and a.key < b.key or at > bt
    end)
    for i, row in ipairs(card.kills) do
        local entry = kills[i]
        row:SetShown(entry ~= nil)
        if entry then
            local kill = entry.kill
            row.label = entry.boss and entry.boss.name or kill.name or "Encounter"
            UI.EncounterPortrait(row.icon, entry.boss or A.Content.Boss(inst, kill.name) or kill.name, inst)
            UI.Set(row.text, row.label)
        end
    end
    card.noKills:SetShown(#kills == 0); card.noKills:SetText("No defeated bosses recorded.")

    local loot, yours, wished = {}, 0, 0
    for _, entry in ipairs(run.loot) do
        if entry.self then yours = yours + 1 end
        if A.Loot.IsWished(entry.item) then wished = wished + 1 end
        loot[#loot + 1] = entry
    end
    local function Rank(entry) return (entry.self and 2 or 0) + (A.Loot.IsWished(entry.item) and 1 or 0) end
    table.sort(loot, function(a, b)
        local ar, br = Rank(a), Rank(b)
        if ar ~= br then return ar > br end
        return (a.t or 0) > (b.t or 0)
    end)
    for i, icon in ipairs(card.icons) do
        local entry = loot[i]
        icon:SetShown(entry ~= nil)
        if entry then
            icon:SetItem(entry.item, entry.count)
            local on = A.Loot.IsWished(entry.item)
            icon.extra = (entry.self and "You received it." or entry.who and ("Received by " .. UI.Plain(entry.who) .. ".") or "Seen in loot.")
                .. (on and "\nOn your wishlist." or "")
            icon.star:SetShown(on)
        end
    end
    card.lootNone:SetShown(#loot == 0); card.lootLine:SetShown(#loot > 0)
    card.lootLine:SetText(#loot .. " total · " .. yours .. " yours" .. (wished > 0 and (" · " .. wished .. " wished") or ""))
    local overflow = #run.party - #card.party
    local columnW = (card.partyPanel:GetWidth() - 24) / math.max(1, math.min(#run.party, #card.party))
    for i, row in ipairs(card.party) do
        local member = run.party[i]
        row:SetShown(member ~= nil)
        if member then
            row:SetWidth(columnW - 5)
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", card.partyPanel.body, "TOPLEFT", (i - 1) * columnW, 0)
            row.name:SetWidth(columnW - 32)
            row.fullName = member.name or member.key
            local found = A.Players.Lookup(member.key, member.guid)
            row.detail = found and found.rating and ("Your rating " .. found.rating .. "/5") or "Unrated"
            if member.late then row.detail = row.detail .. " · joined late" end
            row.art:SetTexture(UI.ClassBadge(member.class, true) or UI.Art("players", 32))
            UI.Set(row.name, row.fullName); row.name:SetTextColor(unpack(UI.ClassColor(member.class)))
        end
    end
    card.partyNote:SetShown(#run.party == 0)
    card.partyNote:SetText("No party members were recorded.")
    if overflow > 0 then
        local last = card.party[#card.party]
        last.fullName, last.detail = (overflow + 1) .. " more teammates", "Open the group review for the full roster."
        last.art:SetTexture(UI.Art("groupFinder", 32)); UI.Set(last.name, last.fullName)
        last.name:SetTextColor(unpack(UI.GOLD))
    end
    card.partyPanel:SetTitle(Store.Get("reviewReminder") and #run.party > 0 and "Rate your teammates" or "Party")
    card.rate:SetEnabled(#run.party > 0); card.journal:SetEnabled(inst ~= nil)
    card.confirmDiscard = nil; card.discard:SetText("Discard run")
    card.keep:SetText(run.kept and "Kept" or "Keep run"); card.keep:SetEnabled(not run.kept)
    card.discard:SetEnabled(Runs.CanDiscard(run))
    UI.Tip(card.keep, "Keep this run", "Protects it from automatic cleanup in Run History.")
    UI.Tip(card.discard, "Discard this run", "Removes it from Run History. Use this when you entered for something other than a run.")
end

function T.ShowSummary(run)
    if not run or not A.active then return end
    BuildCard()
    summaryShown[run.id] = SummaryStage(run)
    card.run = run
    PaintSummary(run)
    card:SetScale(math.min(1, math.max(.45, (UIParent:GetWidth() - 22) / card:GetWidth()), math.max(.45, (UIParent:GetHeight() - 22) / card:GetHeight())))
    if not card.userPlaced then
        local parentScale = UIParent:GetEffectiveScale()
        local screenHeight = UIParent:GetHeight()
        local cardHeight = card:GetHeight() * card:GetEffectiveScale() / parentScale
        local topOffset = 152
        if Runs.inside and T.IsShown() and f:GetBottom() and f:GetTop() then
            local trackerScale = f:GetEffectiveScale() / parentScale
            local below = screenHeight - f:GetBottom() * trackerScale + 8
            local above = screenHeight - f:GetTop() * trackerScale - cardHeight - 8
            if below + cardHeight <= screenHeight then topOffset = below
            elseif above >= 0 then topOffset = above end
        end
        card:ClearAllPoints()
        card:SetPoint("TOP", UIParent, "TOP", 0, -topOffset)
    end
    card:Show(); card:Raise()
end
function T.SummaryShown() return card ~= nil and card:IsShown() end

Store.OnChange("tracker", function(key)
    if key == "trackerCustomLayout" or key:find("^trackerBroker") then return end
    if key:find("^tracker") or key:find("^stat") then
        if f and (key == "trackerX" or key == "trackerY" or key == "trackerScale") then Place() end
        T.Update()
    end
end)
