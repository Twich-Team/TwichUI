-- TwichUI Developer Lab: the action bars. The production decisions on made-up situations: which page the first bar shows
-- (actionbars/Bars.lua's own macro condition), which slots its buttons then hold, whose glow a button shows
-- (glows/Draw.lua's ranks), when a cooldown's end is announced (Effects.lua) and what a received setup may change
-- (Share.lua). No button is made, no key is bound, and the player's own bars and settings are not read or written.
local R = TwichUI
local DL = R.DevLab
for _, kind in ipairs({ "bars", "wants", "leaves", "ready", "import" }) do DL.World.KINDS[kind] = true end

-- "[a][b] 1; [c] 2; 3" with the situation's true words. An unknown word is never true.
local function Choose(condition, on)
    for clause in condition:gmatch("[^;]+") do
        local words, value = clause:match("^%s*(.-)%s*(%w+)%s*$")
        if words == "" then return value end
        for group in words:gmatch("%[(.-)%]") do
            local all = true
            for word in (group .. ","):gmatch("([^,]*),") do all = all and (word:find("^@") or on[word]) and true or false end
            if all then return value end
        end
    end
end

local function New(run)
    local A, S, D, E, SH = R.ActionBars, R.ActionBarFrames, R.BarGlowDraw, R.ActionBarEffects, R.ActionBarShare
    assert(A and S and D and E and SH, "the action bars are not loaded")
    local on, wants, cooling, announced = {}, {}, false, 0
    local imported = "nothing"
    local self = {}
    function self.apply(_, e)
        if e.kind == "bars" then
            for word, value in pairs(e.set) do on[word] = value or nil end
        elseif e.kind == "wants" then wants[e.owner] = true
        elseif e.kind == "leaves" then wants[e.owner] = nil
        elseif e.kind == "ready" then
            local now, shared = E.Cooling(e.info)
            if cooling and now == false and not shared then announced = announced + 1 end
            cooling = now
        elseif e.kind == "import" then
            local clean, why = SH.clean(e.data)
            imported = clean and "accepted" or "refused: " .. tostring(why)
        end
    end
    function self.tick() end
    function self.state()
        local page = Choose(S.Pages(run.scenario.turns), on)
        return { page = page, slot = tonumber(page) and (tonumber(page) - 1) * A.PER_BAR + 1 or nil,
            shows = D.First(wants) or "nothing", cooling = cooling, announced = announced, import = imported }
    end
    function self.describe(_, v)
        return { { "Page of the first bar", v.page }, { "First button's slot", v.slot or "the game says" }, { "Glow shown", v.shows },
            { "On its own cooldown", v.cooling and "yes" or "no" }, { "Cooldown ends announced", v.announced }, { "Received setup", v.import } }
    end
    return self
end

DL.Adapter{ id = "actionbars", title = "Action Bars", new = New }
