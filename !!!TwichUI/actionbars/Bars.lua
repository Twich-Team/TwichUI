-- TwichUI action bars: the secure bars themselves. Each is a secure header holding twelve buttons of the library's
-- (Library.lua). Built, sized, placed and given keys out of combat only; in a fight the first bar still changes page,
-- because the game's own state driver does that through the header's secure snippet.
--
--   S.Build()        makes the bars that show; true, or false and why. Nothing of the game's is touched here.
--   S.Verify()       whether every shown bar really has its secure buttons
--   S.Layout(id)     sizes, places and draws a bar (or all) from the settings
--   S.Keys(on)       points the player's own action bar keys at these buttons, or gives them back
--   S.Show(on)       shows or hides them all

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
-- With empty slots hidden, an empty button lets clicks through to the world; also when a page change empties it.
local ON_STATE = [[
    local state, kind, action = ...
    self:EnableMouse((self:GetAttribute("twich-empties") or HasAction(action)) and true or false)
]]

local function Name(bar) return "TwichUIActionBar" .. bar.index end

local function BuildBar(bar)
    local name = Name(bar)
    local header = CreateFrame("Frame", name, UIParent, "SecureHandlerStateTemplate")
    header:SetFrameStrata("MEDIUM")
    header:Hide()
    S.headers[bar.id] = header
    for n = 1, PER_BAR do
        local command = bar.command .. n
        local button = L.Create(name .. "Button" .. n, n, header, command)
        button:SetAttribute("OnStateChanged", ON_STATE)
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
        RegisterStateDriver(header, "page", CONDITION)
    end
end

function S.Build()
    if InCombatLockdown() then return false, "combat" end
    for _, bar in ipairs(A.BARS) do
        if A.Shown(bar.id) and not S.headers[bar.id] then BuildBar(bar) end
    end
    return true
end

function S.Verify()
    for _, bar in ipairs(A.BARS) do
        if A.Shown(bar.id) then
            local header, records = S.headers[bar.id], B.Bar(bar.id)
            if not (header and header:IsProtected() and #records == PER_BAR) then return false, bar.name .. " is incomplete" end
            for _, record in ipairs(records) do
                if not (record.button:IsProtected() and record.button:GetAttribute("type") == "action" and B.Slot(record)) then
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

local function LayoutBar(id)
    local header = S.headers[id]
    if not header then return end
    local v = A.Values(id)
    local x, y = A.Position(id)
    header:SetSize(A.Footprint(v))
    header:ClearAllPoints()
    header:SetPoint("CENTER", UIParent, "CENTER", x, y)
    local hotkey, count, name = K.Text(v.size)
    local look = { empties = v.empties, flyout = Flyout(id, v), hotkey = hotkey, count = count, name = name }
    local locked = GetCVarBool("lockActionBars")
    for n, record in ipairs(B.Bar(id)) do
        local button = record.button
        button:SetAttribute("twich-empties", v.empties or nil)
        button:SetSize(v.size, v.size)
        button:ClearAllPoints()
        local cx, cy = A.Cell(n, v)
        button:SetPoint("TOPLEFT", header, "TOPLEFT", cx, cy)
        button:SetShown(n <= v.buttons)
        L.Lock(button, locked)
        L.Configure(button, look)   -- redraws the button, which also runs ON_STATE
        K.Fit(button, v.size)
    end
end

function S.Layout(id)
    if InCombatLockdown() then return false end
    if id then LayoutBar(id) else
        for _, bar in ipairs(A.BARS) do LayoutBar(bar.id) end
    end
    return true
end

function S.Lock()
    if InCombatLockdown() then return false end
    local locked = GetCVarBool("lockActionBars")
    B.Each(function(record) L.Lock(record.button, locked) end)
    return true
end

-- An action is on the pointer: hidden empty slots take it, and go back afterwards.
function S.Grid(on)
    if InCombatLockdown() then return end
    B.Each(function(record)
        if not A.Get(record.bar, "empties") then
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
            local bound = { GetBindingKey(record.command) }
            for _, key in ipairs(bound) do
                list[#list + 1] = { key, record.button:GetName() }
                signature[#signature + 1] = key .. ">" .. record.id
            end
        end)
    end
    signature = table.concat(signature, "\n")
    if signature == (given or "") then return true end   -- also what ends the event this very change causes
    given = signature
    owner = owner or CreateFrame("Frame", nil, UIParent)
    ClearOverrideBindings(owner)
    for _, one in ipairs(list) do SetOverrideBindingClick(owner, false, one[1], one[2], L.CLICK) end
    return true
end

function S.Show(on)
    if InCombatLockdown() then return false end
    for _, bar in ipairs(A.BARS) do
        local header = S.headers[bar.id]
        if header then header:SetShown(on and A.Shown(bar.id)) end
    end
    return true
end
