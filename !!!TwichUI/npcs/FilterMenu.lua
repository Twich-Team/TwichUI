-- TwichUI: the NPC filter on the world map's tool bar
-- A small funnel button on the map tools bar (pins/MapTools.lua draws it and calls Toggle) that opens a compact menu of the
-- kinds of NPC the map shows (npcs/Kinds.lua's list, in the settings' order), each a checkbox. It is another way to set the same
-- choices the Vendors and trainers settings hold (npcs/Prefs.lua's show.<kind>): there is no second copy, and the map
-- (npcs/Map.lua) draws from those choices as it always did, so a change made here is drawn at once and seen in the settings.
--   The button: on by default (Map Toolbar settings: "Show NPC filter button"; ui.partyPins.npcFilter) and there only while
--     Vendors and trainers is on, as Navigate is there only while Navigation is. Hiding it changes no filter and stops none.
--   The menu: one row per kind (checkbox, its icon, its name), always all of them, whether or not the area has any; Show
--     all and Hide all, which change only these kinds (and write them in one go, so the map is drawn once). It stays open
--     while you check several. It is made the first time it is opened and only repainted afterwards: opening it reads
--     nothing from the list of NPCs. A list too tall for the map scrolls.
--   Several roles: an NPC shows while any one of its kinds is checked, wearing the icon of its first checked kind (the rule
--     npcs/Map.lua already had: NpcKinds.Primary with the checked kinds). An NPC picked out by the NPC search is drawn for as
--     long as it is picked out whatever is checked, and only that one; a change here leaves the pick as it is and does not
--     change what is saved for it.
--   Closes with: a click anywhere else, Esc, the same button, another tool or the help or the search list opening, the map,
--     the bar, the button or Vendors and trainers going off.
-- Saved: nothing here. Nothing is listened to per frame; the one listener (the prefs' change notice) repaints only an open menu.

local R = TwichUI
local PL = R.PinsLook
local NK, NP = R.NpcKinds, R.NpcPrefs
local FM = {}
R.NpcFilterMenu = FM

local NAME = "TwichUINpcFilter"
local WIDTH = 260
local PAD = 10
local GUTTER = 16                 -- room for the scroll bar when the list has to scroll
local ROW_H, HEAD_H, ICON = 24, 20, 16
local MIN_LIST = 110              -- the least of the list that is shown when the room is short
local EDGE = 8                    -- kept clear of the map's lower edge
local NOTE = "An NPC with several roles shows while any one of them is checked."
local HOW = "Click to show or hide these on the world map."

local C, ctx
local menu, scroll, content, note, showAll, hideAll
local rows, heads = {}, {}        -- rows[kind id]; heads[section id]
local owner                       -- the button it hangs from
local stats = { opens = 0, changes = 0, bulk = 0 }

function FM.Wanted() return R:Enabled("npcMap") and PL.Pref("npcFilter") == true end
function FM.IsOpen() return menu ~= nil and menu:IsShown() end

-- An open settings window shows the choices again (a window never opened has nothing to redraw).
local function SyncSettings()
    local UI = R.SettingsUI
    if UI and UI.RefreshValues then pcall(UI.RefreshValues) end
end

---------------------------------------------------------------------------
-- Closing
---------------------------------------------------------------------------
function FM.Close()
    if not (menu and menu:IsShown()) then return false end
    menu:Hide()
    return true
end

local function OnGlobalMouseDown()
    if not (menu and menu:IsShown()) then return end
    if menu:IsMouseOver() then return end
    if owner and owner:IsMouseOver() then return end   -- the button's own click closes it, once
    FM.Close()
end

---------------------------------------------------------------------------
-- The state: the checkboxes and the two bulk buttons, from the saved choices
---------------------------------------------------------------------------
local function Repaint()
    if not menu then return end
    local on, total = 0, 0
    for _, kind in ipairs(NK.LIST) do
        local row = rows[kind.id]
        local checked = NP.Shown(kind.id)
        total = total + 1
        if checked then on = on + 1 end
        row:SetValue(checked)
        row.icon:SetAlpha(checked and 1 or 0.45)
        row.icon:SetDesaturated(not checked)
    end
    -- a button that would change nothing is disabled
    showAll:SetEnabled(on < total)
    hideAll:SetEnabled(on > 0)
end

-- One kind. Returns whether the choice was kept.
function FM.SetKind(id, value)
    if not (NK.BY_ID[id] and R:Enabled("npcMap")) then return false end
    local ok = NP.Set("show." .. id, value and true or false)
    if ok then
        stats.changes = stats.changes + 1
        SyncSettings()
    end
    return ok
end

-- Every kind at once, in one change.
function FM.SetAll(value)
    if not R:Enabled("npcMap") then return false end
    local ok = NP.SetAllShown(value and true or false)
    if ok then
        stats.bulk = stats.bulk + 1
        SyncSettings()
    end
    return ok
end

-- The prefs changed (here, in the settings, by a profile): an open menu shows it.
NP.Subscribe(function()
    if menu and menu:IsShown() then Repaint() end
end)

---------------------------------------------------------------------------
-- Building (once, the first time it opens)
---------------------------------------------------------------------------
local function TextButton(label, tip, onClick)
    local b = C.Button(ctx, menu, label, 76, "secondary", onClick, 24)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT", 0, -2)
        GameTooltip:SetText(label, 1, 1, 1)
        GameTooltip:AddLine(tip, 0.78, 0.74, 0.66, true)
        if not self:IsEnabled() then GameTooltip:AddLine("Already the case.", 0.62, 0.58, 0.51) end
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function NewRow(kind)
    -- the whole row is the target: the box and the name both toggle
    local b = C.Check(ctx, content, kind.label, NP.Shown(kind.id), function() FM.SetKind(kind.id, not NP.Shown(kind.id)) end,
        false, { plain = true, externalState = true })
    b.kind = kind
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(ICON, ICON)
    b.icon:SetPoint("LEFT", b, "LEFT", 30, 0)
    b.icon:SetTexture(kind.icon)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.text:SetPoint("RIGHT", b, "RIGHT", -4, 0)
    b.text:SetWordWrap(false)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT", -2, 0)
        GameTooltip:SetText(self.kind.label, 1, 1, 1)
        if self.kind.tip then GameTooltip:AddLine(self.kind.tip, 0.78, 0.74, 0.66, true) end
        GameTooltip:AddLine(HOW, 0.86, 0.69, 0.30, true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function Build(parent)
    if menu then return end
    C = R.DesignComponents
    menu = CreateFrame("Frame", NAME, parent)
    ctx = R.QuietForged.Context(menu)
    menu:SetFrameStrata("HIGH")
    menu:EnableMouse(true)                    -- a click on the menu is not a click on the map
    menu:Hide()
    C.Floating(ctx, parent, menu)
    menu.title = C.Text(ctx, menu, "controlLabel", "NPC filters", "titleText")
    menu.title:SetWordWrap(false)
    showAll = TextButton("Show all", "Checks every kind of NPC. Only these choices change: not your pins, pings or route, and nothing is deleted or sent.", function() FM.SetAll(true) end)
    hideAll = TextButton("Hide all", "Unchecks every kind of NPC, so no NPC markers show. Only these choices change: not your pins, pings or route, and nothing is deleted or sent.", function() FM.SetAll(false) end)

    scroll, content = C.Scroll(ctx, menu)

    for _, section in ipairs(NK.SECTIONS) do
        heads[section.id] = C.Text(ctx, content, "supporting", section.label, "supportText")
        heads[section.id]:SetWordWrap(false)
    end
    for _, kind in ipairs(NK.LIST) do rows[kind.id] = NewRow(kind) end
    note = C.Text(ctx, content, "supporting", NOTE, "supportText")
    note:SetWordWrap(true)
    note:SetJustifyV("TOP")

    menu:SetScript("OnShow", function() R:On("GLOBAL_MOUSE_DOWN", OnGlobalMouseDown) end)
    menu:SetScript("OnHide", function()
        R:Off("GLOBAL_MOUSE_DOWN", OnGlobalMouseDown)
        for _, row in pairs(rows) do
            if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
        end
        if GameTooltip:IsOwned(showAll) or GameTooltip:IsOwned(hideAll) then GameTooltip:Hide() end
        local T = R.MapTools
        if T and T.Repaint then T.Repaint() end   -- the button is lit only while the menu is open
    end)
    if UISpecialFrames then tinsert(UISpecialFrames, NAME) end   -- Esc closes it (never through the game menu's handler list)
end

---------------------------------------------------------------------------
-- Drawing (each time it opens, and when the look changes)
---------------------------------------------------------------------------
-- The room below the button, down to the map's lower edge, in the menu's units; nil when it can't be told.
local function Room()
    local container = WorldMapFrame and WorldMapFrame.GetCanvasContainer and WorldMapFrame:GetCanvasContainer()
    if not (owner and container) then return nil end
    local top, bottom = owner:GetBottom(), container:GetBottom()
    local so, sc, sm = owner:GetEffectiveScale(), container:GetEffectiveScale(), menu:GetEffectiveScale()
    if not (top and bottom and so and sc and sm and sm > 0) then return nil end
    return (top * so - bottom * sc) / sm - 3 - EDGE
end

local function Layout()
    local pad, rowH, headH, width = PAD, ROW_H, HEAD_H, WIDTH
    local container = WorldMapFrame and WorldMapFrame.GetCanvasContainer and WorldMapFrame:GetCanvasContainer()
    local wide = container and container:GetWidth() or 0
    if wide > 0 then width = math.min(width, math.max(200, math.floor(wide * 0.6))) end
    local inner = width - pad * 2

    -- the name, and under it the two bulk buttons
    local topH = 50
    menu.title:ClearAllPoints()
    menu.title:SetPoint("TOPLEFT", menu, "TOPLEFT", pad + 4, -pad)
    local half = math.floor((inner - 6) / 2)
    showAll:SetSize(half, 24)
    showAll:ClearAllPoints()
    showAll:SetPoint("TOPLEFT", menu, "TOPLEFT", pad, -pad - 22)
    hideAll:SetSize(half, 24)
    hideAll:ClearAllPoints()
    hideAll:SetPoint("LEFT", showAll, "RIGHT", 6, 0)

    -- the list: a heading and its kinds, section after section, then the note
    local function Place(need)
        local w = inner - (need and GUTTER or 0)
        local y = 0
        for _, section in ipairs(NK.SECTIONS) do
            local head = heads[section.id]
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -y - 3)
            head:SetWidth(w - 8)
            y = y + headH
            for _, kind in ipairs(NK.LIST) do
                if kind.section == section.id then
                    local row = rows[kind.id]
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
                    row:SetSize(w, rowH)
                    y = y + rowH
                end
            end
        end
        note:ClearAllPoints()
        note:SetPoint("TOPLEFT", content, "TOPLEFT", 6, -y - 6)
        note:SetWidth(w - 12)
        y = y + 6 + math.ceil(note:GetStringHeight() or 24) + 4
        content:SetSize(w, y)
        return y, w
    end
    local contentH = Place(false)
    local room = Room()
    local chrome = pad * 2 + topH + 6
    local maxList = room and math.max(MIN_LIST, room - chrome) or contentH
    local need = contentH > maxList
    local listH, w = contentH, inner
    if need then
        w = select(2, Place(true))
        listH = maxList
    end
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", menu, "TOPLEFT", pad, -(pad + topH + 6))
    scroll:SetSize(w, listH)
    scroll:SetVerticalScroll(0)
    menu:SetSize(width, chrome + listH)
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -3)   -- inside the map: the bar's right end is the map's
    menu:SetFrameLevel((owner:GetParent():GetFrameLevel() or 1) + 20)
end

---------------------------------------------------------------------------
-- Opening
---------------------------------------------------------------------------
-- anchor: the filter button. Returns whether the menu is open. The caller (the tool bar) has put away what it shouldn't
-- share the map's attention with.
function FM.Open(anchor)
    if not FM.Wanted() then
        if R.PinsMap and R.PinsMap.Notice then R.PinsMap.Notice("Vendors and trainers is turned off in TwichUI's settings.") end
        return false
    end
    if not (anchor and anchor.GetParent and anchor:GetParent()) then return false end
    Build(anchor:GetParent())
    owner = anchor
    stats.opens = stats.opens + 1
    Layout()
    Repaint()
    menu:Show()
    menu:Raise()
    return true
end

function FM.Toggle(anchor)
    if FM.IsOpen() then FM.Close() return false end
    return FM.Open(anchor)
end

-- Vendors and trainers, or the button, went off: nothing stays open. (The tool bar draws itself again.)
function FM.Refresh()
    if not FM.Wanted() then FM.Close() end
    local T = R.MapTools
    if T and T.Refresh then T.Refresh() end
end


-- Read only, for /tui diagnostics and the tests: states and counts.
function FM.Snapshot()
    local checked = 0
    for _, kind in ipairs(NK.LIST) do if NP.Shown(kind.id) then checked = checked + 1 end end
    return { wanted = FM.Wanted(), built = menu ~= nil, open = FM.IsOpen(), kinds = #NK.LIST, checked = checked,
        opens = stats.opens, changes = stats.changes, bulk = stats.bulk }
end
function FM.Row(id) return rows[id] end
