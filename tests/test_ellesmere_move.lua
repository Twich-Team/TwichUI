-- unlock/EllesmereMove.lua: the once-per-profile move of places EllesmereUI used to hold. A small fake world stands in
-- for the game and for EllesmereUI (its anchor links move a registered stand-in when asked).
ROOT = ROOT or "../!!!TwichUI/"
local failures = 0
local function Check(cond, what) if not cond then failures = failures + 1 print("FAIL: " .. what) end end

local function World(opt)
    local w = { timers = {}, events = {}, combat = false, anchors = opt.anchors or {}, scale = opt.scale or 1,
        loaded = opt.loaded ~= false, installed = opt.installed ~= false }
    local env = setmetatable({}, { __index = _G })
    w.env = env
    local ui = opt.ui or {}
    env.TwichUIDB = { modules = opt.modules or {}, ui = ui }
    local UIParent = {
        GetWidth = function() return 1600 end, GetHeight = function() return 900 end,
        GetCenter = function() return 800, 450 end, GetEffectiveScale = function() return w.scale end,
        GetScale = function() return w.scale end,
    }
    env.UIParent = UIParent
    env.CreateFrame = function()
        local f = { x = 0, y = 0 }
        function f:SetSize() end
        function f:ClearAllPoints() end
        function f:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
        function f:GetCenter() return 800 + self.x, 450 + self.y end
        function f:GetEffectiveScale() return w.scale end
        return f
    end
    env.InCombatLockdown = function() return w.combat end
    env.C_Timer = { After = function(_, fn) w.timers[#w.timers + 1] = fn end }
    env.C_AddOns = { DoesAddOnExist = function() return w.installed end }
    w.elements = {}
    if w.loaded and w.installed then
        env.EllesmereUI = {
            MakeUnlockElement = function(t) return t end,
            RegisterUnlockElements = function(_, list) for _, e in ipairs(list) do w.elements[e.key] = e end end,
            ReapplyOwnAnchor = function(key)
                local a, e = w.anchors[key], w.elements[key]
                if a and e and not e.isHidden() then e.getFrame():SetPoint("CENTER", UIParent, "CENTER", a[1], a[2]) end
            end,
        }
    end
    local R = {}
    env.TwichUI = R
    function R.On(_, event, fn) w.events[event] = w.events[event] or {} table.insert(w.events[event], fn) end
    R.Profiles = { Generation = function() return 1 end, OnApply = function() end }
    local function Simple(key, dx, dy)
        return {
            Position = function() local p = ui[key] if p then return p.x, p.y end return dx, dy end,
            SetPosition = function(x, y) ui[key] = x and { x = x, y = y } or nil end,
            Footprint = function() return 80, 40 end,
        }
    end
    R.FoodDrink = Simple("foodDrinkPosition", 0, -120)
    R.Camping = Simple("campingBarPosition", 0, -170)
    R.Camping.Get = function(k) return ui.campingBar and ui.campingBar[k] end
    R.Camping.Set = function(k, v) ui.campingBar[k] = v end
    ui.navigation = ui.navigation or {}
    R.NavPrefs = { Get = function(k) return ui.navigation[k] end, Set = function(k, v) ui.navigation[k] = v end }
    local chunk = assert(loadfile(ROOT .. "unlock/EllesmereMove.lua"))
    setfenv(chunk, env)
    chunk()
    function w.fire(event) for _, fn in ipairs(w.events[event] or {}) do fn() end end
    function w.run() for _ = 1, 40 do local fn = table.remove(w.timers, 1) if not fn then return end fn() end end
    function w.login() w.fire("PLAYER_ENTERING_WORLD") w.run() end
    return w
end

local function At(p, x, y) return p and math.abs(p.x - x) < 0.2 and math.abs(p.y - y) < 0.2 end

do -- an anchored element is read from where EllesmereUI puts it, and the old record is kept
    local w = World({ modules = { foodDrinkUnlock = true }, ui = { foodDrinkPosition = { x = 10, y = 20 } },
        anchors = { TwichUI_FoodDrink = { 300, -200 } } })
    w.login()
    local db = w.env.TwichUIDB
    Check(At(db.ui.foodDrinkPosition, 300, -200), "moved to where it sat")
    Check(db.modules.foodDrinkUnlock == false, "the choice is off")
    Check(At(db.ui.euiMove.foodDrink.from.TwichUI_FoodDrink, 10, 20), "the old place is kept")
    Check(w.elements.TwichUI_FoodDrink.isHidden() == true, "hidden from EllesmereUI's Unlock Mode afterwards")
    w.anchors.TwichUI_FoodDrink = { 1, 1 } w.login()
    Check(At(db.ui.foodDrinkPosition, 300, -200), "only once")
end

do -- never saved and not anchored: nothing is written
    local w = World({ modules = { foodDrinkUnlock = true } })
    w.login()
    Check(w.env.TwichUIDB.ui.foodDrinkPosition == nil and w.env.TwichUIDB.modules.foodDrinkUnlock == false, "the default stays unset")
end

do -- EllesmereUI not installed: what shows is already the record
    local w = World({ installed = false, ui = { campingBar = { unlockMode = true }, campingBarPosition = { x = 5, y = 6 } } })
    w.login()
    Check(At(w.env.TwichUIDB.ui.campingBarPosition, 5, 6) and w.env.TwichUIDB.ui.campingBar.unlockMode == false, "kept as it was")
end

do -- installed but not loaded: waits
    local w = World({ loaded = false, modules = { foodDrinkUnlock = true } })
    w.login()
    Check(w.env.TwichUIDB.modules.foodDrinkUnlock == true, "still pending")
end

do -- login in combat: nothing until it ends
    local w = World({ modules = { foodDrinkUnlock = true }, anchors = { TwichUI_FoodDrink = { 40, 50 } } })
    w.combat = true w.login()
    Check(w.env.TwichUIDB.modules.foodDrinkUnlock == true and w.env.TwichUIDB.ui.foodDrinkPosition == nil, "not in combat")
    w.combat = false w.fire("PLAYER_REGEN_ENABLED") w.run()
    Check(At(w.env.TwichUIDB.ui.foodDrinkPosition, 40, 50), "after combat")
end

do -- navigation keeps its own units under another UI scale, and nothing ends up off screen
    local w = World({ scale = 0.8, modules = { foodDrinkUnlock = true },
        ui = { navigation = { unlockMode = true, position = { x = 100, y = 200 } } },
        anchors = { TwichUI_FoodDrink = { 5000, -5000 } } })
    w.login()
    local ui = w.env.TwichUIDB.ui
    Check(At(ui.navigation.position, 125, 250), "100 on screen is 125 in the frame's own units")
    Check(ui.navigation.arrowPosition == nil and ui.navigation.unlockMode == false, "an unmoved arrow stays unset")
    Check(At(ui.foodDrinkPosition, 792, -442), "kept on screen")
end

do -- moved by the player while it was pending: their place stands
    local w = World({ loaded = false, modules = { foodDrinkUnlock = true }, ui = { foodDrinkPosition = { x = 1, y = 2 } } })
    w.fire("PLAYER_ENTERING_WORLD") w.run()
    w.env.TwichUI.EllesmereMove.Run()
    w.env.TwichUIDB.ui.foodDrinkPosition = { x = 77, y = 88 }
    w.env.EllesmereUI = { MakeUnlockElement = function(t) return t end, RegisterUnlockElements = function() error("not needed") end }
    w.login()
    Check(At(w.env.TwichUIDB.ui.foodDrinkPosition, 77, 88) and w.env.TwichUIDB.modules.foodDrinkUnlock == false, "their place stands")
end

if failures > 0 then print(failures .. " FAILED") os.exit(1) end
print("ELLESMERE MOVE TESTS PASSED")
