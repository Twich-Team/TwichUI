-- TwichUI action bars: the secure bars themselves. Each is a secure header holding twelve buttons of the library's
-- (Library.lua). Built, sized, placed and given keys out of combat only; in a fight the first bar still changes page,
-- because the game's own state driver does that through the header's secure snippet.
--
--   S.Build()        makes the bars that show; true, or false and why. Nothing of the game's is touched here.
--   S.Used(id)       whether a bar is wanted and this character has a use for it
--   S.Verify()       whether every bar in use really has its secure buttons
--   S.Layout(id)     sizes, places and draws a bar (or all) from the settings
--   S.Keys(on)       points the player's own action bar keys at these buttons, or gives them back
--   S.Show(on)       puts them on screen when their settings say, or takes them all away

local R = TwichUI
local A, B, L, K = R.ActionBars, R.ActionButtons, R.ActionBarLibrary, R.ActionBarLook
local S = { headers = {} }
R.ActionBarFrames = S

local PER_BAR = A.PER_BAR
-- Every page the first bar can be asked to show. The special ones (vehicle, temporary form, override) are the last three.
local PAGES = 18
-- Page 1 gives way to the player's own page choice, then to a stance, form or stealth page: the game's own order
-- (Blizzard_ActionBarController). A vehicle or override bar comes before all of them.
local SPECIAL = "[overridebar][possessbar][shapeshift][vehicleui] special; "
local CONDITION
do
    local parts = { SPECIAL }
    for page = 2, 6 do parts[#parts + 1] = ("[bar:%d] %d; "):format(page, page) end
    for bonus = 1, 5 do parts[#parts + 1] = ("[bonusbar:%d] %d; "):format(bonus, 6 + bonus) end
    CONDITION = table.concat(parts) .. "1"
end
S.CONDITION = CONDITION

-- The player's own turns come after a vehicle's bar and before everything else, a held key before a friendly target.
local TURNS = { { "turnShift", "[mod:shift]" }, { "turnCtrl", "[mod:ctrl]" }, { "turnAlt", "[mod:alt]" }, { "turnFriend", "[@target,help,nodead]" } }
function S.Pages(chosen)   -- chosen: other turns than the player's, for the Developer Lab
    local turns = {}
    for _, turn in ipairs(TURNS) do
        local other = A.byId[chosen and (chosen[turn[1]] or "none") or A.Get("bar1", turn[1])]
        if other then turns[#turns + 1] = ("%s %d; "):format(turn[2], other.page) end
    end
    return SPECIAL .. table.concat(turns) .. CONDITION:sub(#SPECIAL + 1)
end

-- Runs in the game's secure environment, in combat too. Which special page it is only the game's functions say.
local ON_PAGE = [[
    local page = newstate
    if page == "special" then
        if HasVehicleActionBar() then page = GetVehicleBarIndex()
        elseif HasOverrideActionBar() then page = GetOverrideBarIndex()
        elseif HasTempShapeshiftActionBar() then page = GetTempShapeshiftBarIndex()
        elseif HasBonusActionBar() then page = GetBonusBarIndex()
        else page = GetActionBarPage() end
    end
    page = tostring(page)
    self:SetAttribute("state", page)
    self:ChildUpdate("state", page)
]]
-- For a bar that hides its empty slots: an empty button lets clicks through to the world, also when a page change
-- empties it.
local ON_STATE = [[
    local state, kind, action = ...
    self:EnableMouse(HasAction(action) and true or false)
]]

local M = R.ActionBarSmall

local function BuildBar(bar)
    local header = CreateFrame("Frame", bar.frame, UIParent, "SecureHandlerStateTemplate")
    header:SetFrameStrata("MEDIUM")
    header:Hide()
    S.headers[bar.id] = header
    if bar.kind then
        M.Create(bar, header)
        return
    end
    for n = 1, PER_BAR do
        local command = A.Binding(bar, n)
        local button = L.Create(bar.frame .. "Button" .. n, n, header, command)
        if bar.pages then
            for page = 1, PAGES do L.SetPage(button, page, (page - 1) * PER_BAR + n) end
        else
            L.SetPage(button, 0, (bar.page - 1) * PER_BAR + n)
        end
        K.Attach(button)
        B.Add(bar.id, n, button, command)
    end
    if bar.pages then
        header:SetAttribute("_onstate-page", ON_PAGE)
    end
end

-- Whether a bar should exist now: wanted, and with something to show (a class without stances has no stance bar).
local function Used(bar)
    return A.Shown(bar.id) and (not bar.kind or M.Count(bar.kind) > 0)
end
S.Used = function(id) return Used(A.byId[id]) end

-- Whether every bar in use has been made.
function S.Ready()
    for _, bar in ipairs(A.BARS) do if Used(bar) and not S.headers[bar.id] then return false end end
    return true
end

function S.Build()
    if InCombatLockdown() then return false, "combat" end
    for _, bar in ipairs(A.BARS) do
        if Used(bar) and not S.headers[bar.id] then BuildBar(bar) end
    end
    return true
end

function S.Verify()
    for _, bar in ipairs(A.BARS) do
        if Used(bar) then
            local header, records = S.headers[bar.id], B.Bar(bar.id)
            if not (header and header:IsProtected() and #records == bar.count) then return false, bar.name .. " is incomplete" end
            for _, record in ipairs(records) do
                local button = record.button
                if not (button:IsProtected() and (bar.kind or button:GetAttribute("type") == "action" and B.Slot(record))) then
                    return false, bar.name .. " button " .. record.index .. " is not an action button"
                end
            end
        end
    end
    return true
end

-- A flyout opens away from the nearest edge of the screen.
local function Flyout(id, v)
    local x, y = A.Position(id)
    if v.perLine < v.buttons and v.perLine == 1 then return x > 0 and "LEFT" or "RIGHT" end
    return y > 0 and "DOWN" or "UP"
end

local drawn = {}   -- [bar] = what its buttons were last configured with
local function Signature(value)
    if type(value) ~= "table" then return tostring(value) end
    local parts = {}
    for key, inner in pairs(value) do parts[#parts + 1] = tostring(key) .. "=" .. Signature(inner) end
    table.sort(parts)
    return "{" .. table.concat(parts, ",") .. "}"
end
local function LayoutBar(id)
    local header = S.headers[id]
    if not header then return end
    local bar = A.byId[id]
    local v = A.Trim(id, A.Values(id))
    local x, y = A.Position(id)
    header:SetSize(A.Footprint(v))
    header:SetFrameStrata(v.layer:upper())
    header:ClearAllPoints()
    header:SetPoint("CENTER", UIParent, "CENTER", x, y)
    if bar.pages then
        local pages = S.Pages()
        if header.twichPages ~= pages then
            header.twichPages = pages
            RegisterStateDriver(header, "page", pages)
        end
    end
    local variant = not bar.kind and (K.LiveSocketVariant or K.DefaultSocketVariant) or nil
    local key, count, name = K.Text(v, variant)
    local look = { empties = v.empties, flyout = Flyout(id, v), key = key, count = count, name = name, keyShow = v.keyShow,
        nameShow = v.nameShow, tooltip = v.tooltip, range = v.range, numbers = K.Numbers(v) }
    local locked = GetCVarBool("lockActionBars")
    local signature = Signature(look)
    local fresh = drawn[id] ~= signature   -- the library redraws a button whenever it is configured: only for a reason
    drawn[id] = signature
    for n, record in ipairs(B.Bar(id)) do
        local button = record.button
        button:SetSize(v.size, v.size)
        button:ClearAllPoints()
        local cx, cy = A.Cell(n, v)
        button:SetPoint("TOPLEFT", header, "TOPLEFT", cx, cy)
        button:SetShown(n <= v.buttons)
        if bar.kind then
            K.Letters(button, v)
        else
            L.Lock(button, locked)
            if fresh then
                -- the snippet only runs on a bar that hides its empty slots: it costs a secure call for each redraw
                button:SetAttribute("OnStateChanged", not v.empties and ON_STATE or nil)
                button:EnableMouse(true)
                L.Configure(button, look)   -- redraws the button, which also runs ON_STATE
            end
            button.Count:SetAlpha(v.countShow and 1 or 0)
        end
        K.Fit(button, v, variant)
    end
    if bar.kind then
        M.Update(bar.kind)
        M.Keys(bar.kind)
    end
    K.Plate(header, v)
    R.ActionBarFade.Apply(id)
end

function S.Layout(id)
    if InCombatLockdown() then return false end
    local pt = R.Perf.on and R.Perf.Start("actionbars.layout")
    if id then LayoutBar(id) else
        for _, bar in ipairs(A.BARS) do LayoutBar(bar.id) end
    end
    if pt then R.Perf.Stop(pt) end
    return true
end

function S.Lock()
    if InCombatLockdown() then return false end
    local locked = GetCVarBool("lockActionBars")
    B.Each(function(record) if not record.reads then L.Lock(record.button, locked) end end)
    return true
end

-- An action is on the pointer: hidden empty slots take it, and go back afterwards.
function S.Grid(on)
    if InCombatLockdown() then return end
    B.Each(function(record)
        if not record.reads and not A.Get(record.bar, "empties") then
            record.button:EnableMouse(on or B.Action(record) ~= nil)
        end
    end)
end

-- The player's keys stay bound to the game's own commands (nothing is saved); while TwichUI's bars are in use each is
-- sent to the button that shows the same slot.
local owner, given
function S.Keys(on)
    if InCombatLockdown() then return false end
    local list, signature = {}, {}
    if on then
        B.Each(function(record)
            if not S.Used(record.bar) then return end
            -- the extra bars' keys are bound to their buttons already
            local bound = not record.command:find("^CLICK") and { GetBindingKey(record.command) } or {}
            for _, key in ipairs(bound) do
                -- the library turns its own word into a left click; the game's templates want the real thing
                list[#list + 1] = { key, record.button:GetName(), record.reads and "LeftButton" or L.CLICK }
                signature[#signature + 1] = key .. ">" .. record.id
            end
        end)
    end
    signature = table.concat(signature, "\n")
    if signature == (given or "") then return true end   -- also what ends the event this very change causes
    given = signature
    owner = owner or CreateFrame("Frame", nil, UIParent)
    ClearOverrideBindings(owner)
    for _, one in ipairs(list) do SetOverrideBindingClick(owner, false, one[1], one[2], one[3]) end
    return true
end

-- When each bar is on screen, decided by the game's own state driver, in a fight too. A bar that is away takes no clicks;
-- its keys still work. Every bar but the first leaves the screen for a vehicle's or an override bar, as the game's do.
local WHEN = { always = "show", combat = "[combat] show; hide", peace = "[nocombat] show; hide", target = "[exists] show; hide",
    group = "[group] show; hide", never = "hide" }
local AWAY = "[overridebar][vehicleui] hide; "
function S.Condition(id)
    local bar, when = A.byId[id], WHEN[A.Get(id, "show")]
    if bar.pages then return when end
    if bar.kind == "pet" then return "[overridebar][vehicleui][possessbar][nopet] hide; " .. when end
    if bar.kind == "stance" then return "[overridebar][vehicleui][possessbar] hide; " .. when end
    return AWAY .. when
end

local driven = {}
function S.Show(on)
    if InCombatLockdown() then return false end
    for _, bar in ipairs(A.BARS) do
        local id, header = bar.id, S.headers[bar.id]
        if header then
            local condition = on and Used(bar) and S.Condition(id) or nil
            if driven[id] ~= condition then
                driven[id] = condition
                if condition then RegisterStateDriver(header, "visibility", condition)
                else
                    UnregisterStateDriver(header, "visibility")
                    header:Hide()
                end
            end
            if bar.kind then M.Listen(bar.kind, condition ~= nil) end
        end
    end
    return true
end
