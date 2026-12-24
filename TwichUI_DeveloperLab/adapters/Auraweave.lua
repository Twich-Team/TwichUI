-- TwichUI Developer Lab: Auraweave. In game, the client itself picks, filters, orders and fills Auraweave's bars
-- (auraweave/Native.lua), and no addon can see the result. This adapter EMULATES those choices from the same shipped
-- settings and default ignore list so the bars can be seen and exercised; only the drawing (auraweave/Appearance.lua)
-- and the ignore data are production code.
local R = TwichUI
local DL = R.DevLab

local function New(run)
    local A, I = assert(R.AuraweaveConfig, "Auraweave is not loaded"), R.AuraweaveIgnores
    local world = run.world
    local cfg = A.DEFAULTS
    local hidden = {}
    local shown = {}
    for key in (cfg.defaultsShown or ""):gmatch("[^,]+") do shown[key] = true end
    for _, group in ipairs(I.GROUPS) do
        if not shown[group[1]] then for _, id in ipairs(group[5]) do hidden[id] = true end end
    end
    local self = {}
    local last = ""

    local function Bars(polarity)
        local target = polarity == "harmful" and "target" or "player"
        local out = {}
        for _, a in ipairs(world:Auras(target)) do
            local keep = a.polarity == polarity and (not cfg.onlyMine or a.mine)
            if cfg.timedOnly then keep = keep and a.duration and a.duration > 0 and a.duration <= cfg.maxDuration end
            if polarity == "helpful" and hidden[a.spell] then keep = false end
            if keep then
                out[#out + 1] = { spell = a.spell, name = a.name, duration = a.duration, stacks = a.stacks, dispel = a.dispel,
                    left = a.expiresAt and math.max(0, a.expiresAt - world.now) or nil }
            end
        end
        table.sort(out, function(x, y)
            local lx, ly = x.left or math.huge, y.left or math.huge
            if lx ~= ly then return lx < ly end
            return tostring(x.name) < tostring(y.name)
        end)
        local limit = polarity == "helpful" and cfg.helpfulLimit or cfg.harmfulLimit
        while #out > limit do out[#out] = nil end
        return out
    end

    local function Look()
        local v = { harmful = Bars("harmful"), helpful = Bars("helpful") }
        local names = {}
        for _, p in ipairs({ "harmful", "helpful" }) do
            for _, b in ipairs(v[p]) do names[#names + 1] = b.name end
        end
        v.count, v.names = #names, table.concat(names, ", ")
        return v
    end

    function self.apply() end
    function self.tick()
        local v = Look()
        if v.names ~= last then
            last = v.names
            run:Log("feature", v.count == 0 and "no bars" or ("bars: " .. v.names), { event = "bars" })
        end
    end
    self.state = Look
    function self.describe(_, v)
        local out = { { "Bars", v.count } }
        for _, p in ipairs({ "harmful", "helpful" }) do
            for _, b in ipairs(v[p]) do
                out[#out + 1] = { p == "harmful" and "On target" or "On you", b.name .. (b.left and (" %.0fs"):format(b.left) or "") }
            end
        end
        out[#out + 1] = { "Note", "filtering is emulated", "warning" }
        return out
    end
    return self
end

DL.Adapter{ id = "auraweave", title = "Auraweave (emulated filtering)", new = New }
