-- Layout Studio's saved entries (unlock/Studio.lua): applying a layout keeps what it can't speak for; a shared layout's
-- size limit and version; the move of per-profile layouts and presets to the account-wide list. Elements are stand-ins.
ROOT = ROOT or "../!!!TwichUI/"
local failures = 0
local function Check(cond, what) if not cond then failures = failures + 1 print("FAIL: " .. what) end end

local function Load(db)
    TwichUIDB = db
    UIParent = { GetWidth = function() return 1600 end, GetHeight = function() return 900 end }
    InCombatLockdown = function() return false end
    GetTime = function() return 0 end
    TwichUI = { On = function() end, Fault = function(_, err) error(err) end }
    for _, f in ipairs({ "unlock/Registry.lua", "unlock/Draft.lua", "unlock/Studio.lua" }) do
        assert(loadfile(ROOT .. f))("!!!TwichUI", {})
    end
    return TwichUI.Unlock, TwichUI.LayoutStudio
end

local function Element(U, id, locked)
    local x, y = 0, 0
    return U.Register({ id = id, name = id,
        position = function() return x, y end, setPosition = function(a, b) x, y = a, b end,
        default = function() return 0, 0 end, size = function() return 40, 20 end,
        owner = locked and function() return { position = "Other", locked = true } end or nil })
end

---------------------------------------------------------------------------
-- Applying a layout
---------------------------------------------------------------------------
do
    local function Anchor(to) return { to = to, point = "CENTER", rel = "CENTER", x = 0, y = 30 } end
    local db = { modules = {}, ui = {
        unlockAnchors = { locked = Anchor("a"), absent = Anchor("a"), fresh = Anchor("a"), a = Anchor("screen:TOP") },
        unlockGroups = { { "absent", "other" }, { "a", "fresh" } },
    } }
    local U, S = Load(db)
    Element(U, "a") Element(U, "b") Element(U, "locked", true) Element(U, "fresh")
    local entry = { name = "L", elements = { a = { x = 100, y = 0 }, b = { x = -100, y = 0 } }, anchors = {}, groups = { { "a", "b" } } }
    Check(S.ApplyLayout(entry), "applies")
    local an = db.ui.unlockAnchors
    Check(an.locked and an.absent and an.fresh, "anchors of locked, absent and newer elements stay")
    Check(an.a == nil, "an element the layout covers takes the layout's anchor (none)")
    local function Grouped(x, y)
        for _, g in ipairs(db.ui.unlockGroups) do
            local found = {}
            for _, id in ipairs(g) do found[id] = true end
            if found[x] and found[y] then return true end
        end
        return false
    end
    Check(Grouped("a", "b"), "the layout's group is made")
    Check(Grouped("absent", "other"), "a group of absent elements stays")
    Check(Grouped("a", "fresh"), "an element the layout doesn't know stays with its group")
    Check(S.Undo(), "undo")
    an = db.ui.unlockAnchors
    Check(an.a and an.locked and an.absent and an.fresh, "undo puts the anchor back and keeps the others")
end

---------------------------------------------------------------------------
-- What a shared entry may be
---------------------------------------------------------------------------
do
    local _, S = Load({ modules = {}, ui = {} })
    local function Big(n)
        local elements = {}
        for i = 1, n do elements["e" .. i] = { x = 1, y = 2 } end
        return { name = "Big", elements = elements }
    end
    Check(S.Clean("layout", Big(500)), "a layout well over 600 keys is taken")
    Check(S.Clean("layout", Big(1400)) == nil, "but not one without end")
    Check(S.Clean("preset", { switches = {} }).v == 1, "an entry from before versions is version 1")
    Check(S.Clean("preset", { v = 2, switches = {} }) == nil, "a newer shape is refused")
    Check(S.Keep("preset", { name = "P", switches = {} }).v == 1, "a saved entry says its version")
end

if failures > 0 then error(failures .. " failures") end
print("test_unlock_library: ok")
