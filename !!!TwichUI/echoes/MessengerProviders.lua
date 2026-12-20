-- Divine Messenger's read-only unit-frame adapters. No aura state is read here.
-- Source contracts: Gethe/wow-ui-source forever d3c9f5a; EllesmereUI b454f2b.
-- EUI secure headers pre-create their buttons and later change only the public
-- unit attribute. Collect parked buttons too, so first combat assignments need
-- no new addon objects. Parent visibility and anchors follow the provider.
local R = TwichUI
local P = { MAX_FRAMES = 256 }
R.EchoesMessengerProviders = P

local listeners = {}
local watched = setmetatable({}, { __mode = "k" })
local hooks = setmetatable({}, { __mode = "k" })
local FRAME_METHODS = { "GetObjectType", "GetParent", "HookScript", "CreateTexture" }

local function Plain(value) return not (issecretvalue and issecretvalue(value)) end
-- A plain table reference does not establish permission to read its contents.
-- Native provider pools and namespaces may deny indexing/iteration after a
-- restriction transition even when issecretvalue(table) is false. Check the
-- documented access APIs before touching any external table. Unknown access
-- is unsupported; never inspect the contents to discover whether they work.
local function Table(value)
    if type(value) ~= "table" or not Plain(value) then return false end
    local supported = false
    if type(canaccesstable) == "function" then
        local ok, accessible = pcall(canaccesstable, value)
        if not ok or not Plain(accessible) or accessible ~= true then return false end
        supported = true
    end
    if type(issecrettable) == "function" then
        local ok, secret = pcall(issecrettable, value)
        if not ok or not Plain(secret) or secret ~= false then return false end
        supported = true
    end
    return supported
end
local function Frame(frame)
    if not Table(frame) then return false end
    for _, method in ipairs(FRAME_METHODS) do
        local fn = frame[method]
        if not Plain(fn) or type(fn) ~= "function" then return false end
    end
    local isForbidden = frame.IsForbidden
    if not Plain(isForbidden) then return false end
    if type(isForbidden) == "function" then
        local ok, forbidden = pcall(isForbidden, frame)
        if not ok or not Plain(forbidden) or forbidden then return false end
    end
    return true
end

-- Only group recipients, including their pets. Never target/focus/nameplates.
function P.ValidUnit(unit)
    if not Plain(unit) or type(unit) ~= "string" or #unit > 12 then return false end
    if unit == "player" or unit == "pet" then return true end
    local index = unit:match("^party(%d+)$") or unit:match("^partypet(%d+)$")
    if index then local n = tonumber(index); return index == tostring(n) and n >= 1 and n <= 4 end
    index = unit:match("^raid(%d+)$") or unit:match("^raidpet(%d+)$")
    if index then local n = tonumber(index); return index == tostring(n) and n >= 1 and n <= 40 end
    return false
end

function P.Unit(frame)
    if not Frame(frame) then return end
    -- The attribute is also the displayed vehicle unit on Blizzard compact
    -- frames. A restricted attribute is unknown, never replaced with an old
    -- cached token. These reads identify the frame, never the prayer.
    if type(frame.GetAttribute) == "function" then
        local ok, unit = pcall(frame.GetAttribute, frame, "unit")
        if not ok or not Plain(unit) then return end
        if unit ~= nil then return P.ValidUnit(unit) and unit or nil end
    end
    local unit = frame.displayedUnit
    if not Plain(unit) then return end
    if unit == nil then unit = frame.unit end
    if P.ValidUnit(unit) then return unit end
end

local function Notify(frame)
    for _, fn in ipairs(listeners) do pcall(fn, frame) end
    local state = Frame(frame) and watched[frame]
    if state then for _, fn in ipairs(state) do pcall(fn, frame) end end
end

local function EnsureWatch(frame)
    if not Frame(frame) then return false end
    if watched[frame] then return true end
    watched[frame] = {}
    -- These are public unit/layout changes, not aura slot callbacks. No frame
    -- visibility, alpha, animation progress or hidden aura value is inspected.
    local ok = pcall(frame.HookScript, frame, "OnAttributeChanged", function(_, attribute)
        if Plain(attribute) and attribute == "unit" then Notify(frame) end
    end)
    pcall(frame.HookScript, frame, "OnSizeChanged", function() Notify(frame) end)
    return ok
end

function P.Watch(frame, fn)
    if type(fn) ~= "function" or not EnsureWatch(frame) then return end
    local list = watched[frame]
    for _, f in ipairs(list) do if f == fn then return end end
    list[#list + 1] = fn
end

local function Hook(object, method, callback)
    if not Table(object) or type(object[method]) ~= "function" or type(hooksecurefunc) ~= "function" then return end
    local seen = hooks[object]
    if not seen then seen = {}; hooks[object] = seen end
    if seen[method] then return end
    if pcall(hooksecurefunc, object, method, callback or function() Notify() end) then seen[method] = true end
end

local function Namespace()
    local eui = _G.EllesmereUI
    local modules = Table(eui) and eui._ModuleNS
    local ns = Table(modules) and modules.EllesmereUIRaidFrames
    return Table(ns) and ns or nil
end

local function InstallHooks()
    -- UnitFrame_SetUnit also covers regular party/pet vehicle overrides, whose
    -- displayed token is kept in frame.unit rather than a separate attribute.
    local function Changed(frame) if Frame(frame) and watched[frame] then Notify(frame) end end
    Hook(_G, "UnitFrame_SetUnit", Changed)
    Hook(_G, "CompactUnitFrame_SetUnit", Changed)
    Hook(_G, "CompactUnitFrame_UpdateInVehicle", Changed)
    Hook(_G.PartyFrame, "InitializePartyMemberFrames")
    Hook(_G.CompactRaidFrameContainer, "LayoutFrames")
    Hook(_G.CompactPartyFrame, "RefreshMembers")
    local ns = Namespace()
    if ns then
        Hook(ns, "_CreatePartyHeader")
        Hook(ns, "_LayoutPartyFrames")
        Hook(ns, "_UpdatePartyVisibility")
        Hook(ns, "PF_Apply")
        if Table(ns._PF) then Hook(ns._PF, "EnsureBuilt"); Hook(ns._PF, "EnsureOwnerBuilt") end
    end
end

function P.Subscribe(fn)
    if type(fn) ~= "function" then return end
    listeners[#listeners + 1] = fn
    InstallHooks()
    return function()
        for i, f in ipairs(listeners) do if f == fn then table.remove(listeners, i); break end end
    end
end

local function Raid()
    if type(IsInRaid) ~= "function" then return false end
    local ok, raid = pcall(IsInRaid)
    return ok and Plain(raid) and raid == true
end

local function CompactParty()
    local manager = _G.EditModeManagerFrame
    if Table(manager) and type(manager.UseRaidStylePartyFrames) == "function" then
        local ok, compact = pcall(manager.UseRaidStylePartyFrames, manager)
        if ok and Plain(compact) and type(compact) == "boolean" then return compact end
    end
    if type(GetCVarBool) == "function" then
        local ok, compact = pcall(GetCVarBool, "useCompactPartyFrames")
        if ok and Plain(compact) and type(compact) == "boolean" then return compact end
    end
    return nil
end

-- Choose default-frame layouts from public UI configuration, not visibility.
-- This prevents a second self messenger on PlayerFrame beside the compact
-- party/raid self button. EUI's own hidden header parents select its layouts.
function P.Current(record)
    if not Table(record) or not Frame(record.frame) then return false end
    if record.layout == "ellesmere" then return true end
    if record.layout == "regular" then return not Raid() and CompactParty() == false end
    if record.layout == "compact-party" then return not Raid() and CompactParty() == true end
    if record.layout == "compact-raid" then return Raid() end
    return false
end

function P.Collect()
    InstallHooks()
    local out, seen = {}, {}
    local function Add(frame, kind, provider, layout)
        if #out >= P.MAX_FRAMES or not Frame(frame) or seen[frame] then return end
        seen[frame] = true
        EnsureWatch(frame)
        out[#out + 1] = { frame = frame, unit = P.Unit(frame) or "none", kind = kind, provider = provider, layout = layout }
    end
    local function List(list, limit, kind, provider, layout)
        if not Table(list) then return end
        for i = 1, limit do Add(list[i], kind, provider, layout) end
    end

    -- Known EUI headers are actual secure unit buttons, unlike its option
    -- preview frames and Extra Frames duplicates. No private frame data used.
    List(_G.ERFPartyHeader, 5, "party", "ellesmere", "ellesmere")
    Add(_G.ERFPartySelfButton, "party", "ellesmere", "ellesmere")
    for group = 1, 8 do List(_G["ERFGroupHeader" .. group], 5, "raid", "ellesmere", "ellesmere") end
    List(_G.ERFFlatHeader, 40, "raid", "ellesmere", "ellesmere")
    local ns = Namespace()
    local pets = ns and ns._PF
    if Table(pets) then
        List(pets.buttons, 40, "pet", "ellesmere", "ellesmere")
        List(pets.ownerButtons, 6, "pet", "ellesmere", "ellesmere")
    end
    if #out > 0 then return out, "ellesmere" end

    -- Default regular party frames (current pooled layout and the historical
    -- global form), compact party, discrete raid groups and pooled flat raid.
    local player = _G.EllesmereUIUnitFrames_Player
    local pet = _G.EllesmereUIUnitFrames_Pet
    Add(Frame(player) and player or _G.PlayerFrame, "party", Frame(player) and "ellesmere" or "blizzard", "regular")
    Add(Frame(pet) and pet or _G.PetFrame, "pet", Frame(pet) and "ellesmere" or "blizzard", "regular")
    local party = _G.PartyFrame
    for i = 1, 4 do
        local frame
        if Table(party) then frame = party["MemberFrame" .. i] end
        if Plain(frame) and frame == nil then frame = _G["PartyMemberFrame" .. i] end
        Add(frame, "party", "blizzard", "regular")
        if Table(frame) then Add(frame.PetFrame, "pet", "blizzard", "regular") end
    end
    local compact = _G.CompactPartyFrame
    if Table(compact) then
        List(compact.memberUnitFrames, 5, "party", "blizzard", "compact-party")
        List(compact.petUnitFrames, 5, "pet", "blizzard", "compact-party")
    end
    for i = 1, 5 do Add(_G["CompactPartyFrameMember" .. i], "party", "blizzard", "compact-party") end
    for group = 1, 8 do
        local frame = _G["CompactRaidGroup" .. group]
        if Table(frame) then List(frame.memberUnitFrames, 5, "raid", "blizzard", "compact-raid") end
    end
    local container = _G.CompactRaidFrameContainer
    local reservations = Table(container) and container.frameReservations
    if Table(reservations) then
        -- Use only the actual raid/pet pools, not flagged main-tank duplicates,
        -- target mini-frames or raidFake edit-mode previews. Pool values are
        -- provider frame references; their mapping keys are never inspected.
        for _, key in ipairs({ "raid", "pet" }) do
            local pool = reservations[key]
            if Table(pool) then
                local count = 0
                if Table(pool.reservations) then
                    for _, frame in pairs(pool.reservations) do
                        count = count + 1
                        if count > 80 then break end
                        Add(frame, key == "pet" and "pet" or "raid", "blizzard", "compact-raid")
                    end
                end
                List(pool.unusedFrames, 80, key == "pet" and "pet" or "raid", "blizzard", "compact-raid")
            end
        end
    end
    return out, #out > 0 and "blizzard" or "unsupported"
end
