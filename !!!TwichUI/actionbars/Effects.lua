-- TwichUI action bars: what moves on a button. Procs the game reports, a cooldown that ends, and a press. Procs are
-- drawn by glows/Draw.lua as the owner "procs", so a button has one glow whoever asks for it: a Reminder of the player's
-- or an Action bar glows choice shows in its place, and a proc comes back when that lets go.
--
-- Everything is an AnimationGroup the client runs, made the first time a button needs it. There is no OnUpdate, and
-- nothing here writes to the button: the pieces are TwichUI's own frames over it, or its icon's own animation.
--
--   E.Start() / E.Stop()    with the bars (Main.lua)
--   E.Refresh(id)           a bar's (or every bar's) settings changed
--   E.Style(v)              the glow a bar's settings ask for, or nil
--   E.Pose(cell, what, v)   for samples: "proc", "ready" (again and again) or nil

local R = TwichUI
local A, B, D = R.ActionBars, R.ActionButtons, R.BarGlowDraw
local E = {}
R.ActionBarEffects = E

local OWNER, SAMPLE = "procs", "barSample"
local GOLD = "ffffd36a"
local SHIMMER = R.PATH .. [[media\auraweave\fx\edge_shimmer.tga]]
local MASK = "Gameplay/highlight_mask"
local running = false

local function Plain(value)
    if value == nil or (issecretvalue and issecretvalue(value)) then return nil end
    return value
end
local function Moves() return R.Look.Motion.Enabled() end

---------------------------------------------------------------------------
-- Procs
---------------------------------------------------------------------------
local function ClassHex()
    local class = Plain((select(2, UnitClass("player"))))
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return color and ("ff%02x%02x%02x"):format(color.r * 255, color.g * 255, color.b * 255) or GOLD
end
function E.Style(v)
    if v.proc == "none" then return nil end
    return { look = v.proc, color = v.procTint == "class" and ClassHex() or v.procTint == "color" and v.procColor or GOLD,
        motion = Moves() and v.procMotion or "still", speed = v.procSpeed, size = v.procSize, opacity = v.procOpacity,
        thickness = v.procThickness, arrive = true }
end

local settings, styles = {}, {}   -- [bar] = what its settings ask for, read once for each change
local function Setting(bar)
    local v = settings[bar]
    if not v then
        v = A.Values(bar)
        settings[bar], styles[bar] = v, E.Style(v)
    end
    return v
end

local SOUND_GAP, sounded = 1.5, 0
local function Sound(v)
    if v.procSound == "none" or GetTime() - sounded < SOUND_GAP then return end
    sounded = GetTime()
    local path = R:ResolveSound(v.procSound)
    if path then PlaySoundFile(path, "SFX") end
end

local lit = {}   -- [button] = true: the game says its spell has procced
local function Light(record, on)
    local button = record.button
    if (lit[button] or false) == on then return end
    lit[button] = on or nil
    local v = Setting(record.bar)
    if on and styles[record.bar] then
        D.Request(OWNER, button, styles[record.bar])
    else
        D.Release(OWNER, button)
    end
    return on and v or nil
end
local function Procced(record)
    if not (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) then return false end
    local action = B.Action(record)
    return action ~= nil and action.spell ~= nil and Plain(C_SpellActivationOverlay.IsSpellOverlayed(action.spell)) == true
end
local function Glow(spell, on)
    spell = Plain(spell)
    if not spell then return end
    local heard
    B.Each(function(record)
        local action = B.Action(record)
        if action and action.spell == spell then
            heard = Light(record, on) or heard
        end
    end)
    if heard then Sound(heard) end   -- once, however many buttons hold the spell
end
local function OnGlowShow(spell) Glow(spell, true) end
local function OnGlowHide(spell) Glow(spell, false) end

---------------------------------------------------------------------------
-- A cooldown that ends: a band of light across the icon, or a soft flash
---------------------------------------------------------------------------
-- The band's art, the frame that clips it and both animations; one for each button that ever needed it.
local flashes = {}
local function Flash(frame)
    local f = flashes[frame]
    if f then return f end
    f = CreateFrame("Frame", nil, frame)
    f:SetAllPoints(frame.icon)
    f:SetClipsChildren(true)
    f:SetFrameLevel(frame:GetFrameLevel() + 3)
    f:Hide()
    f.wash = f:CreateTexture(nil, "ARTWORK")
    f.wash:SetAllPoints()
    f.wash:SetTexture(R.DesignTheme.Asset(MASK))
    f.wash:SetBlendMode("ADD")
    -- a frame of its own, because only a frame's children are clipped while they move
    f.beam = CreateFrame("Frame", nil, f)
    local art = f.beam:CreateTexture(nil, "ARTWORK")
    art:SetAllPoints()
    art:SetTexture(SHIMMER)
    art:SetBlendMode("ADD")
    art:SetRotation(math.rad(-60))
    local function Done() f:Hide() end
    f.sweep = f.beam:CreateAnimationGroup()
    f.move = f.sweep:CreateAnimation("Translation")
    f.move:SetDuration(0.45)
    f.move:SetSmoothing("IN_OUT")
    f.sweep:SetScript("OnFinished", Done)
    f.pulse = f.wash:CreateAnimationGroup()
    local fade = f.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetDuration(0.5)
    fade:SetSmoothing("OUT")
    f.pulse:SetScript("OnFinished", Done)
    flashes[frame] = f
    return f
end
local function Quiet(frame)
    local f = flashes[frame]
    if not f then return end
    f.sweep:Stop()
    f.pulse:Stop()
    f:Hide()
end
-- With motion off the band becomes the flash: nothing travels, and nothing is lost.
local function Ready(frame, v, again)
    if v.ready == "none" then return end
    local f = Flash(frame)
    local sweeps = v.ready == "shimmer" and Moves()
    f.sweep:Stop()
    f.pulse:Stop()
    f.beam:SetShown(sweeps)
    f.wash:SetShown(not sweeps)
    if sweeps then
        f.beam:SetSize(v.size * 2, v.size * 0.7)
        f.beam:ClearAllPoints()
        f.beam:SetPoint("CENTER", f, "CENTER", -v.size, 0)
        f.move:SetOffset(v.size * 2, 0)
    end
    local group = sweeps and f.sweep or f.pulse
    group:SetLooping(again and "REPEAT" or "NONE")
    if sweeps then f.move:SetEndDelay(again and 0.9 or 0) end
    f:Show()
    group:Play()
end

-- Whether a button's own cooldown runs, not the global one. The game keeps both answers readable in a fight, and vouches
-- for the second only while it is telling us that cooldowns changed.
local cooling, global = {}, {}
function E.Cooling(info)   -- its own cooldown runs, the global one does
    if type(info) ~= "table" or Plain(info.isActive) ~= true then return false, false end
    local shared = Plain(info.isOnGCD) == true
    return not shared, shared
end
local function Cooling(record)
    local slot = B.Slot(record)
    return E.Cooling(slot and C_ActionBar.GetActionCooldown(slot) or nil)
end
local function Ended(record)
    if record.button:IsVisible() then Ready(record.button, Setting(record.bar)) end
end
local seen
local function OnCooldowns()
    local now = GetTime()
    if seen == now then return end   -- the game says it many times over in one frame
    seen = now
    local pt = R.Perf.on and R.Perf.Start("actionbars.cooldowns")
    B.Each(function(record)
        local button = record.button
        if not record.held or record.reads then return end
        -- out of sight nothing is followed, so nothing that ended meanwhile is announced when the bar returns
        if not button:IsVisible() then cooling[button] = nil return end
        local on, shared = Cooling(record)
        local was = cooling[button]
        cooling[button] = on
        if (on or shared) and global[button] ~= shared then
            global[button] = shared
            R.ActionBarLook.Swipe(button, Setting(record.bar), shared)
        end
        if was and not on then Ended(record) end
    end)
    if pt then R.Perf.Stop(pt) end
end

---------------------------------------------------------------------------
-- A press: the icon gives way a little and comes back. The button's size and place never change.
---------------------------------------------------------------------------
local DEPTH = { soft = 0.93, strong = 0.86 }
local presses = {}
local function Press(frame, v)
    local depth = DEPTH[v.press]
    if not depth or not Moves() then return end
    local p = presses[frame]
    if not p then
        p = { group = frame.icon:CreateAnimationGroup() }
        for i = 1, 2 do
            local step = p.group:CreateAnimation("Scale")
            step:SetOrder(i)
            step:SetDuration(i == 1 and 0.05 or 0.11)
            step:SetSmoothing(i == 1 and "OUT" or "IN_OUT")
            p[i] = step
        end
        presses[frame] = p
    end
    p[1]:SetScaleFrom(1, 1) p[1]:SetScaleTo(depth, depth)
    p[2]:SetScaleFrom(depth, depth) p[2]:SetScaleTo(1, 1)
    p.group:Stop()
    p.group:Play()
end
-- After the click has been handled, by mouse or key: only the picture answers.
local function OnPress(button, _, down)
    local record = running and B.Of(button)
    if record and (down or record.reads) then Press(button, Setting(record.bar)) end
end
local function OnCharge(cooldown)
    local record = running and B.Of(cooldown:GetParent())
    if record and Setting(record.bar).readyCharge then Ended(record) end
end
-- The sweep ran out: the game does not always say so with an event.
local function OnSwept(cooldown)
    local record = running and B.Of(cooldown:GetParent())
    if not record or not cooling[record.button] then return end
    local slot = B.Slot(record)
    local info = slot and C_ActionBar.GetActionCooldown(slot)
    if type(info) == "table" and Plain(info.isActive) == true then return end
    cooling[record.button] = false
    Ended(record)
end
local hooked = {}
local function Hook(record)
    local button = record.button
    if not hooked[button] then
        hooked[button] = true
        button:HookScript("PostClick", OnPress)
        if not record.reads then button.cooldown:HookScript("OnCooldownDone", OnSwept) end
    end
    -- the library makes this one when a spell first has charges
    local charge = button.chargeCooldown
    if charge and not hooked[charge] then
        hooked[charge] = true
        charge:HookScript("OnCooldownDone", OnCharge)
    end
end

---------------------------------------------------------------------------
-- With the bars
---------------------------------------------------------------------------
-- What a button holds changed: its proc is asked for again, and the cooldown that ran belonged to something else.
local function Quality(record)
    local action = Setting(record.bar).quality and not record.reads and B.Action(record)
    local quality = action and action.item and C_Item and C_Item.GetItemQualityByID and Plain(C_Item.GetItemQualityByID(action.item))
    R.ActionBarLook.Quality(record.button, quality or nil)
end
local function Check(record)
    Hook(record)
    Quality(record)
    cooling[record.button] = nil
    Light(record, Procced(record))
end
B.OnChange(function(what, record)
    if not running then return end
    if what == "content" and record then Check(record) elseif what == "added" then Hook(record) end
end)

function E.Refresh(id)
    if id then settings[id], styles[id] = nil, nil else wipe(settings) wipe(styles) end
    wipe(global)   -- the bars were drawn again
    if not running then return end
    if id then for _, record in ipairs(B.Bar(id)) do Quality(record) end else B.Each(Quality) end
    for button in pairs(lit) do
        local record = B.Of(button)
        if not id or record.bar == id then
            Setting(record.bar)
            if styles[record.bar] then D.Request(OWNER, button, styles[record.bar]) else D.Release(OWNER, button) end
        end
    end
end

local EVENTS = { SPELL_ACTIVATION_OVERLAY_GLOW_SHOW = OnGlowShow, SPELL_ACTIVATION_OVERLAY_GLOW_HIDE = OnGlowHide,
    SPELL_UPDATE_COOLDOWN = OnCooldowns }
function E.Start()
    if running then return end
    running = true
    E.Refresh()
    for event, fn in pairs(EVENTS) do R:On(event, fn) end
    B.Each(Check)
end
function E.Stop()
    if not running then return end
    running = false
    for event, fn in pairs(EVENTS) do R:Off(event, fn) end
    D.ReleaseOwner(OWNER)
    wipe(lit)
    wipe(cooling)
    wipe(global)
    for frame in pairs(flashes) do Quiet(frame) end
end
function E.Snapshot()
    local out = { lit = 0, flashes = 0, presses = 0 }
    for _ in pairs(lit) do out.lit = out.lit + 1 end
    for _ in pairs(flashes) do out.flashes = out.flashes + 1 end
    for _ in pairs(presses) do out.presses = out.presses + 1 end
    return out
end

A.OnChange(function(what, id) if what == "config" then E.Refresh(id) end end)

---------------------------------------------------------------------------
-- Samples
---------------------------------------------------------------------------
function E.Pose(cell, what, v)
    local style = what == "proc" and E.Style(v)
    if style then
        style.arrive = nil
        D.Request(SAMPLE, cell, style)
    else
        D.Release(SAMPLE, cell)
    end
    if what == "ready" then Ready(cell, v, true) else Quiet(cell) end
end
