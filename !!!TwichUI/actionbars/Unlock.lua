-- TwichUI action bars: their entries in Unlock Mode and in Interface ownership.

local R = TwichUI
local A, U, O = R.ActionBars, R.Unlock, R.Ownership

local function Number(id, key, label, step)
    local limit = A.SETTINGS[key]
    local high = (key == "buttons" or key == "perLine") and A.byId[id].count or limit.high
    return { key = key, label = label, kind = "number", min = limit.low, max = high, step = step or 1,
        default = A.Default(id, key), get = function() return A.Get(id, key) end, set = function(v) A.Set(id, key, v) end }
end

-- A draft holds only the fields below; the rest of the look is the bar's own.
local function Whole(id, draft)
    local v = A.Values(id)
    for key, value in pairs(draft or {}) do if A.SETTINGS[key] then v[key] = value end end
    return v
end

for _, bar in ipairs(A.BARS) do
    local id = bar.id
    U.Register({
        id = "twichui.actionBar" .. bar.index, name = bar.name, category = "Combat", icon = "barGlows", page = "actionBars",
        available = function() return A.status == "running" and R.ActionBarFrames.Used(id) end,
        position = function() return A.Position(id) end,
        setPosition = function(x, y) A.SetPosition(id, x, y) end,
        default = function() return A.DefaultPosition(id) end,
        size = function(v) return A.Footprint(A.Trim(id, Whole(id, v))) end,
        frames = function() return { R.ActionBarFrames.headers[id] } end,
        note = function()
            if bar.pages then return "Changes page with your stance, form, stealth or a vehicle." end
            if bar.kind == "stance" then return "Shown for a character with stances, forms or auras." end
            if bar.kind == "pet" then return "Shown while you have a pet." end
            if bar.toggle and A.Get(id, "enabled") == "game" then return "Shown while " .. bar.name .. " is on in the game's Action Bars options." end
        end,
        fields = {
            Number(id, "size", "Button size"), Number(id, "spacing", "Spacing"),
            Number(id, "buttons", "Buttons"), Number(id, "perLine", "Buttons per row"),
            Number(id, "opacity", "Opacity", 5),
            { key = "empties", label = "Show empty slots", kind = "toggle", default = A.Default(id, "empties"),
                get = function() return A.Get(id, "empties") end, set = function(v) A.Set(id, "empties", v) end },
        },
        preview = function(parent)
            local sample = R.ActionBarLook.Sample(parent, id)
            return { Update = function(_, v) return sample:Update(A.Trim(id, Whole(id, v))) end }
        end,
    })
end

O.Register({
    id = "actionBars", name = "Action bars", switch = "actionBars", replaces = true,
    note = "TwichUI's bars show the same slots and use the same keys. Vehicle and special bars stay the game's. The experience bar, micro menu and bag bar are hidden meanwhile.",
    providers = { { "twichui", "TwichUI" }, { "game", "Game" } },
    gameLabel = function()
        local _, name = A.OtherProvider()
        return name or (A.TookFromEllesmere() and "Game or EllesmereUI") or nil
    end,
    get = function() return (A.status == "running" or A.status == "waiting") and "twichui" or "game" end,
    set = function(value) return A.Choose(value) end,
})
