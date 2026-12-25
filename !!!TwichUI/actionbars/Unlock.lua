-- TwichUI action bars: their entries in Unlock Mode and in Interface ownership.

local R = TwichUI
local A, U, O = R.ActionBars, R.Unlock, R.Ownership

local function Number(id, key, label, step)
    local limit = A.LIMITS[key]
    return { key = key, label = label, kind = "number", min = limit[1], max = limit[2], step = step or 1,
        default = A.Default(id, key), get = function() return A.Get(id, key) end, set = function(v) A.Set(id, key, v) end }
end

for _, bar in ipairs(A.BARS) do
    local id = bar.id
    U.Register({
        id = "twichui.actionBar" .. bar.index, name = bar.name, category = "Combat", icon = "barGlows",
        available = function() return A.status == "running" and A.Shown(id) end,
        position = function() return A.Position(id) end,
        setPosition = function(x, y) A.SetPosition(id, x, y) end,
        default = function() return A.DefaultPosition(id) end,
        size = function(v) return A.Footprint(v) end,
        frames = function() return { R.ActionBarFrames.headers[id] } end,
        note = function()
            if bar.pages then return "Changes page with your stance, form, stealth or a vehicle." end
            return "Shown while " .. bar.name .. " is on in the game's Action Bars options."
        end,
        fields = {
            Number(id, "size", "Button size"), Number(id, "spacing", "Spacing"),
            Number(id, "buttons", "Buttons"), Number(id, "perLine", "Buttons per row"),
            { key = "empties", label = "Show empty slots", kind = "toggle", default = A.Default(id, "empties"),
                get = function() return A.Get(id, "empties") end, set = function(v) A.Set(id, "empties", v) end },
        },
        preview = function(parent) return R.ActionBarLook.Sample(parent, id) end,
    })
end

O.Register({
    id = "actionBars", name = "Action bars", switch = "actionBars", replaces = true,
    note = "TwichUI's bars show the same slots and use the same keys. Stance, pet and vehicle bars stay the game's.",
    providers = { { "twichui", "TwichUI" }, { "game", "Game" } },
    gameLabel = function()
        local _, name = A.OtherProvider()
        return name or (A.TookFromEllesmere() and "Game or EllesmereUI") or nil
    end,
    get = function() return (A.status == "running" or A.status == "waiting") and "twichui" or "game" end,
    set = function(value) return A.Choose(value) end,
})
