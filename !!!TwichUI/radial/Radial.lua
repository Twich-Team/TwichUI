-- TwichUI radial menu: hold one key, move towards a choice, let go. Off until the player turns it on and picks what is in
-- it; nothing is ever chosen for them. docs/bindings.md has the contract.
--
-- The key clicks a secure button. On the way down the game's secure environment shows the ring at the pointer; on the way
-- up it reads where the pointer is, gives the button that slot's spell, item or macro, and the same key release uses it.
-- Letting go in the middle, or outside the ring, does nothing. All of that works in combat; changing the ring waits.
--
--   M.Get()  { on, key, slots = { [1..8] = entry or nil } }    M.SetOn, M.SetKey, M.SetSlot(i, entry or nil)
--   M.status  "off" | "empty" | "no key" | "ready" | "waiting" (combat) | "taken" (a key binding has the key)
--
-- Saved (the profile's): TwichUIDB.ui.radial = { on = true?, key = "...", slots = { [i] = { kind, value, name } } }

local R = TwichUI
local Bind, E = R.Bindings, R.BindingEngine
local M = { status = "off", SLOTS = 8, RADIUS = 110, SIZE = 340, DEAD = 34 }
R.Radial = M

local KINDS = { spell = true, item = true, macro = true }
local listeners = {}
function M.OnChange(fn)
    for _, known in ipairs(listeners) do if known == fn then return end end
    listeners[#listeners + 1] = fn
end
local function Notify()
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn)
        if not ok then R.Fault("radial menu", err) end
    end
end

local function Saved(create)
    local ui = type(TwichUIDB) == "table" and type(TwichUIDB.ui) == "table" and TwichUIDB.ui
    if not ui then return nil end
    if type(ui.radial) ~= "table" then
        if not create then return nil end
        ui.radial = {}
    end
    if type(ui.radial.slots) ~= "table" then ui.radial.slots = {} end
    return ui.radial
end

local function Entry(one)
    local clean = type(one) == "table" and KINDS[one.kind] and Bind.Clean(one)
    return clean and clean.value and { kind = clean.kind, value = clean.value, name = clean.name } or nil
end

function M.Get()
    local saved = Saved() or {}
    local out = { on = saved.on == true, key = Bind.Key(saved.key), slots = {} }
    for i = 1, M.SLOTS do out.slots[i] = Entry(saved.slots and saved.slots[i]) end
    return out
end

local Refresh
local function Change(fn)
    local saved = Saved(true)
    if not saved then return false end
    fn(saved)
    Refresh()
    return true
end
function M.SetOn(on) return Change(function(saved) saved.on = on and true or nil end) end
function M.SetKey(key) return Change(function(saved) saved.key = Bind.Key(key) end) end
function M.SetSlot(i, entry)
    if not (type(i) == "number" and i >= 1 and i <= M.SLOTS and i % 1 == 0) then return false end
    return Change(function(saved) saved.slots[i] = Entry(entry) end)
end

-- Which of n places (the first at the top, then clockwise) a point is on. x, y: 0..1 across the ring's frame. nil: none.
function M.Pick(x, y, n, size, dead)
    if not (x and y) or n < 1 then return nil end
    local dx, dy = (x - 0.5) * size, (y - 0.5) * size
    if dx * dx + dy * dy < dead * dead then return nil end
    return math.floor((math.atan2(dx, dy) / (2 * math.pi)) * n + 0.5) % n + 1
end

-- Where place i of n is drawn, from the ring's middle.
function M.Point(i, n, radius)
    local a = (i - 1) / n * 2 * math.pi
    return math.sin(a) * radius, math.cos(a) * radius
end

-- The same arithmetic in the restricted environment.
local PRESS = [[
    local ring = self:GetFrameRef("ring")
    if down then
        self:SetAttribute("type", nil)
        ring:ClearAllPoints()
        ring:SetPoint("CENTER", "$cursor")
        ring:Show()
        return
    end
    local x, y = ring:GetMousePosition()
    local shown = ring:IsShown()
    ring:Hide()
    self:SetAttribute("type", nil)
    local n, size, dead = ring:GetAttribute("count"), ring:GetAttribute("size"), ring:GetAttribute("dead")
    if not (shown and x and n and n > 0) then return end
    local dx, dy = (x - 0.5) * size, (y - 0.5) * size
    if dx * dx + dy * dy < dead * dead then return end
    local i = math.floor((math.atan2(dx, dy) / (2 * math.pi)) * n + 0.5) % n + 1
    self:SetAttribute("macro", ring:GetAttribute("macro" .. i))
    self:SetAttribute("macrotext", ring:GetAttribute("text" .. i))
    self:SetAttribute("type", "macro")
]]

local button, ring, owner, ready, waiting
local pieces = {}
M.used = {}   -- the entries now on the ring, in ring order

local function Name(entry) return E.Names(entry) or entry.name end
M.Name = Name

function M.Icon(entry)
    local icon
    if entry.kind == "spell" then icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(entry.value)
    elseif entry.kind == "item" then icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.value)
    elseif GetMacroInfo then icon = select(2, GetMacroInfo(entry.value)) end
    if icon == nil or (issecretvalue and issecretvalue(icon)) then icon = R.Icons.Path("quickKeybind", 36) end
    return icon
end

-- Which choice the pointer is on, shown while the ring is up (only then). Draws only; chooses nothing.
local function Highlight()
    local scale = ring:GetEffectiveScale()
    local x, y = GetCursorPosition()
    local left, bottom = ring:GetLeft(), ring:GetBottom()
    if not (left and bottom) then return end
    x, y = (x / scale - left) / M.SIZE, (y / scale - bottom) / M.SIZE
    local i = (x >= 0 and x <= 1 and y >= 0 and y <= 1) and M.Pick(x, y, #M.used, M.SIZE, M.DEAD) or nil
    if i == ring.hot then return end
    ring.hot = i
    for n, piece in ipairs(pieces) do
        piece.glow:SetShown(n == i)
        piece.icon:SetSize(n == i and 52 or 44, n == i and 52 or 44)
    end
    ring.name:SetText(i and (Name(M.used[i]) or "") or "Let go here to cancel")
end

local function Build()
    if ring then return end
    local ctx, C = R.DesignTheme.New(), R.DesignComponents
    M.ctx = ctx
    ring = CreateFrame("Frame", "TwichUIRadialRing", UIParent, "SecureHandlerBaseTemplate")
    ring:SetSize(M.SIZE, M.SIZE)
    ring:SetFrameStrata("FULLSCREEN_DIALOG")
    ring:SetPoint("CENTER")
    ring:Hide()
    ring.name = C.Text(ctx, ring, "body", "")
    ring.name:SetPoint("CENTER")
    ring.name:SetWidth(M.RADIUS * 1.4)
    ring.name:SetJustifyH("CENTER")
    ring:SetScript("OnUpdate", Highlight)
    ring:HookScript("OnShow", function(self) self.hot = false end)
    button = CreateFrame("Button", "TwichUIRadialKey", UIParent, "SecureActionButtonTemplate")
    button:RegisterForClicks("AnyDown", "AnyUp")
    button:SetAttribute("useOnKeyDown", false)   -- the choice is made when the key comes up
    SecureHandlerSetFrameRef(button, "ring", ring)
    SecureHandlerWrapScript(button, "OnClick", button, PRESS)
    owner = CreateFrame("Frame", nil, UIParent)
end

local function Piece(i)
    local piece = pieces[i]
    if piece then return piece end
    local C, ctx = R.DesignComponents, M.ctx
    piece = C.Frame(ctx, "Frame", ring)
    piece:SetSize(56, 56)
    piece.icon = C.Icon(ctx, piece, 44, nil, "Gameplay/icon_socket_dark_iron")
    piece.icon:SetPoint("CENTER")
    piece.glow = C.Art(ctx, piece, "Gameplay/highlight_mask", "OVERLAY")
    piece.glow:SetAllPoints(piece.icon)
    piece.glow:Hide()
    pieces[i] = piece
    return piece
end

local function Fill(slots)
    local n = 0
    M.used = {}
    for i = 1, M.SLOTS do
        local entry = slots[i]
        local name = entry and (entry.kind == "macro" and entry.value or Name(entry))
        if name then
            n = n + 1
            M.used[n] = entry
            ring:SetAttribute("macro" .. n, entry.kind == "macro" and entry.value or nil)
            ring:SetAttribute("text" .. n, entry.kind == "spell" and "/cast " .. name or entry.kind == "item" and "/use " .. name or nil)
        end
    end
    ring:SetAttribute("count", n)
    ring:SetAttribute("size", M.SIZE)
    ring:SetAttribute("dead", M.DEAD)
    for i = 1, n do
        local piece = Piece(i)
        piece:ClearAllPoints()
        piece:SetPoint("CENTER", ring, "CENTER", M.Point(i, n, M.RADIUS))
        piece.icon:SetIcon(M.Icon(M.used[i]))
        piece:Show()
    end
    for i = n + 1, #pieces do pieces[i]:Hide() end
    return n
end

local function OnRegen()
    waiting = false
    R:Off("PLAYER_REGEN_ENABLED", OnRegen)
    Refresh()
end
local function Status(status)
    M.status = status
    Notify()
end

function Refresh()
    if not ready then return end
    local data = M.Get()
    if not ring and not (data.on and R.DesignComponents) then Status("off") return end   -- nothing is made until it is wanted
    if InCombatLockdown() then
        if not waiting then
            waiting = true
            R:On("PLAYER_REGEN_ENABLED", OnRegen)
        end
        Status("waiting")
        return
    end
    Build()
    ClearOverrideBindings(owner)
    ring:Hide()
    local n = Fill(data.slots)
    if not data.on or E.OtherProvider() then Status("off") return end
    if n == 0 then Status("empty") return end
    if not data.key then Status("no key") return end
    if E.keys[data.key] then Status("taken") return end
    SetOverrideBindingClick(owner, true, data.key, button:GetName())
    Status("ready")
end
M.Refresh = Refresh

R:On("PLAYER_LOGIN", function()
    ready = true
    Refresh()
    R:On("SPELLS_CHANGED", M.OnSpells)
end)
function M.OnSpells() if M.Get().on then Refresh() end end
Bind.OnChange(function() if M.Get().on then Refresh() end end)   -- a binding may have taken or given back the key
if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("views", "radial", function() Refresh() end)
end
