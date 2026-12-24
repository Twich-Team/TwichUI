-- TwichUI Developer Lab: Auraweave. What each set of bars asks the game for (the filter, the excluded spells, the
-- longest duration, the count and the order) is production code: auraweave/Native.lua's own query, with the shipped
-- defaults. The client is what answers it in game, and no addon can see the answer, so only that step is EMULATED here.
local R = TwichUI
local DL = R.DevLab

local function New(run)
    local A = assert(R.AuraweaveConfig, "Auraweave is not loaded")
    local world = run.world
    local function Read(key) return A.DEFAULTS[key] end
    local asks = {
        harmful = assert(R.AuraweaveNative and R.AuraweaveNative.Query, "Auraweave has no query")(Read).harmful,
        helpful = R.AuraweavePlayerNative.Query(Read).helpful,
    }
    local self = {}
    local last = ""

    local function Matches(a, ask)
        local c = ask.candidates
        if (ask.filter:find("HARMFUL") and "harmful" or "helpful") ~= a.polarity then return false end
        if ask.filter:find("|PLAYER") and not a.mine then return false end
        if c.maxDuration and not (a.duration and a.duration > 0 and a.duration <= c.maxDuration) then return false end
        if c.excludeSpellIDs and c.excludeSpellIDs[a.spell] then return false end
        if c.includeSpellIDs and not c.includeSpellIDs[a.spell] then return false end
        return true
    end

    local function Bars(polarity)
        local ask = asks[polarity]
        local out = {}
        for i, a in ipairs(world:Auras(polarity == "harmful" and "target" or "player")) do
            if Matches(a, ask) then
                out[#out + 1] = { spell = a.spell, name = a.name, duration = a.duration, stacks = a.stacks, dispel = a.dispel,
                    order = i, left = a.expiresAt and math.max(0, a.expiresAt - world.now) or nil }
            end
        end
        table.sort(out, function(x, y)
            if ask.sort == "expiration" then
                local lx, ly = x.left or math.huge, y.left or math.huge
                if lx ~= ly then if ask.descending then return lx > ly end return lx < ly end
            elseif ask.sort == "name" and x.name ~= y.name then
                if ask.descending then return tostring(x.name) > tostring(y.name) end
                return tostring(x.name) < tostring(y.name)
            end
            if ask.descending then return x.order > y.order end
            return x.order < y.order
        end)
        while #out > ask.limit do out[#out] = nil end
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
        out[#out + 1] = { "Note", "the client's answer is emulated", "warning" }
        return out
    end
    return self
end

DL.Adapter{ id = "auraweave", title = "Auraweave", new = New }
