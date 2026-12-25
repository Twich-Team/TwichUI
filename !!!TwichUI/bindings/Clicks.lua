-- TwichUI bindings: click-casting on unit frames. A mouse click on a frame never reaches a key binding, so the frame
-- itself (a secure unit button) has to be given the action. This is the one contract for that:
--
--   K.Register(frame)     a secure unit button that wants the player's mouse bindings (TwichUI's own frames in 2.8)
--   K.Unregister(frame)   takes back exactly what was set
--
-- Only registered frames are ever touched. The game's party and raid frames are registered only while a binding asks
-- for them (its "frames", unproven until played) and get those bindings, aimed at the frame's unit first. Frames
-- registered here get the mouse bindings whose first target is the unit under the pointer, which is the frame's unit
-- while it is clicked. Out of combat only.

local R = TwichUI
local Bind, C = R.Bindings, R.BindingCompiler
local K = { frames = {} }
R.BindingClicks = K

local set = {}       -- frame -> { attribute names we set }
local current = {}   -- the last bindings applied

-- "SHIFT-BUTTON3" -> "shift-", "3". The game orders a click's modifiers alt, ctrl, shift.
local function Parts(key)
    local mods, button = key:match("^(.-)BUTTON(%d+)$")
    if button then return mods:lower(), button end
end

-- A click on a frame is aimed at that frame: under the pointer first, then whatever else the binding tries.
local function Aimed(one)
    local out, targets = {}, { "mouseover" }
    for k, v in pairs(one) do out[k] = v end
    for _, unit in ipairs(one.targets or {}) do if unit ~= "mouseover" then targets[#targets + 1] = unit end end
    out.targets = targets
    return out
end

-- game: for the game's own frames, the bindings that ask for them.
function K.Attributes(list, me, names, game)
    local mouse = {}
    for _, one in ipairs(list) do
        if one.key and Parts(one.key) then
            if game then
                if one.frames then mouse[#mouse + 1] = Aimed(one) end
            elseif one.targets and one.targets[1] == "mouseover" then mouse[#mouse + 1] = one end
        end
    end
    local out = {}
    for _, entry in ipairs((C.Keys(mouse, me, names))) do
        local prefix, button = Parts(entry.key)
        out[prefix .. "type" .. button] = "macro"
        out[prefix .. "macro" .. button] = entry.macro
        out[prefix .. "macrotext" .. button] = entry.macrotext
    end
    return out
end

-- Only what is still ours is put back: something written over it since is its writer's.
local function Clear(frame)
    for name, was in pairs(set[frame] or {}) do
        if frame:GetAttribute(name) == was.mine then frame:SetAttribute(name, was.before or nil) end
    end
    set[frame] = nil
end
local function Give(frame, attributes)
    Clear(frame)
    local done = {}
    for name, value in pairs(attributes) do
        done[name] = { before = frame:GetAttribute(name) or false, mine = value }
        frame:SetAttribute(name, value)
    end
    if next(done) then set[frame] = done end
end

function K.Register(frame)
    if InCombatLockdown() or not (frame and frame.SetAttribute and frame:IsProtected()) then return false end
    K.frames[frame] = true
    Give(frame, current)
    return true
end
function K.Unregister(frame)
    if InCombatLockdown() or not K.frames[frame] then return false end
    Clear(frame)
    K.frames[frame] = nil
    return true
end

local game = {}   -- the game's frames we registered
local function GameFrames()
    local out = {}
    for i = 1, 5 do out[#out + 1] = _G["CompactPartyFrameMember" .. i] end
    for i = 1, 40 do out[#out + 1] = _G["CompactRaidFrame" .. i] end
    for group = 1, 8 do   -- a raid kept in its groups
        for i = 1, 5 do out[#out + 1] = _G["CompactRaidGroup" .. group .. "Member" .. i] end
    end
    -- the portrait party frames, shown unless "raid-style party frames" is on
    local pool = PartyFrame and PartyFrame.PartyMemberFramePool
    if pool then
        for frame in pool:EnumerateActive() do out[#out + 1] = frame end
    end
    return out
end

-- Called by the engine, out of combat.
function K.Apply(list)
    if InCombatLockdown() then return false end
    local me, names = Bind.Me(), R.BindingEngine.Names
    current = K.Attributes(list, me, names)
    local theirs = K.Attributes(list, me, names, true)
    if next(theirs) then
        for _, frame in ipairs(GameFrames()) do
            if frame:IsProtected() then game[frame], K.frames[frame] = true, true end
        end
    else
        for frame in pairs(game) do K.Unregister(frame) end
        wipe(game)
    end
    for frame in pairs(K.frames) do Give(frame, game[frame] and theirs or current) end
    return true
end

-- The game makes its group frames as a group forms.
R:On("GROUP_ROSTER_UPDATE", function()
    if Bind.ForFrames() then R.BindingEngine.Refresh() end   -- in combat it waits for the end
end)
