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

do
    local bar, other = "twichui.actionBar2", "other"
    local barAnchor = { to = "screen:BOTTOM", point = "BOTTOM", rel = "BOTTOM", x = -22, y = 160 }
    local db = { modules = {}, ui = { unlockAnchors = { [bar] = barAnchor, [other] = barAnchor } } }
    local U, S = Load(db)
    assert(loadfile(ROOT .. "actionbars/Config.lua"))()
    local A = TwichUI.ActionBars
    Check(A.Arrange("expanded") and S.UndoLabel() == "Expanded", "an arrangement shares Layout Studio's undo")
    Check(db.ui.unlockAnchors[bar] == nil and db.ui.unlockAnchors[other] == barAnchor, "only the arranged anchor is cleared")
    Check(S.Undo() and not S.UndoLabel() and not A.CanUndoArrangement(), "the arrangement undo is consumed once")
    Check(U.Same(db.ui.unlockAnchors[bar], barAnchor) and db.ui.unlockAnchors[other] == barAnchor, "undo restores the prior anchor")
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

---------------------------------------------------------------------------
-- The move to the account-wide lists
---------------------------------------------------------------------------
do
    local function Layout(name, x) return { name = name, elements = { a = { x = x, y = 0 } }, anchors = {}, groups = {} } end
    local db = { modules = {}, profileState = { live = "Default" },
        ui = { unlockLayouts = { Layout("My layout", 1) }, unlockPresets = { { name = "P", switches = { food = true } } } },
        profiles = {
            Healer = { ui = { unlockLayouts = { Layout("My layout", 2), Layout("Raid", 3) } } },
            Copy = { ui = { unlockLayouts = { Layout("My layout", 1) } } },
        } }
    local _, S = Load(db)
    local function Names(kind)
        local out = {}
        for _, e in ipairs(S.List(kind)) do out[#out + 1] = e.name .. "=" .. (e.elements and e.elements.a.x or "") end
        return table.concat(out, "|")
    end
    Check(Names("layout") == "My layout=1|My layout (Healer)=2|Raid=3", "each once, same names kept apart: " .. Names("layout"))
    Check(#S.List("preset") == 1 and S.List("layout")[1].v == 1, "presets move too, with a version")
    Check(#db.ui.unlockLayouts == 1 and db.ui.unlockLayouts[1].v == nil and #db.profiles.Healer.ui.unlockLayouts == 2,
        "the old lists are as they were")
    Check(S.Migrate() == 0 and #S.List("layout") == 3, "a second run adds nothing")
    S.Delete("layout", 1)
    S.Rename("layout", 1, "Renamed")
    local _, again = Load(db)
    Check(again.Migrate() == 0 and #again.List("layout") == 2, "a later login doesn't bring deleted or renamed ones back")
    table.insert(db.ui.unlockLayouts, Layout("Newer", 9))
    Check(again.Migrate() == 1 and #again.List("layout") == 3, "one saved by an earlier build since is still taken")

    local many = {}
    for i = 1, 15 do many[i] = Layout("L" .. i, i) end
    local more = {}
    for i = 1, 15 do more[i] = Layout("M" .. i, i) end
    local _, full = Load({ modules = {}, ui = { unlockLayouts = many }, profiles = { B = { ui = { unlockLayouts = more } } } })
    Check(#full.List("layout") == 30, "none is left behind past the limit")
    local ok, why = full.Keep("layout", { elements = {} })
    Check(ok == false and why == "full", "and no new one is added past it")
    local empty = { modules = {}, ui = {} }
    local _, none = Load(empty)
    Check(#none.List("layout") == 0 and empty.unlockLibrary == nil, "nothing is created with nothing to move")
end

if failures > 0 then error(failures .. " failures") end
print("test_unlock_library: PASSED")
