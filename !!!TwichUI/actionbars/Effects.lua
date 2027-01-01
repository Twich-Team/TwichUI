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
local H, L = R.ActionBarCharges, R.ActionBarLibrary
local E = {}
R.ActionBarEffects = E

local OWNER, SAMPLE = "procs", "barSample"
local GOLD = "ffffd36a"
local running = false

local function Plain(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end
local function Moves() return R.Look.Motion.Enabled() end

local lit, cooling, global = {}, {}, {}
local function Cue(record, trigger)
    -- The existing overlay and cooldown observers own the rim. Never ask the
    -- game for an extra cooldown or infer a proc from the decorative effect.
    local reserved = lit[record.button] or cooling[record.button]
    return R.Spellcraft and R.Spellcraft.Cue and R.Spellcraft.Cue(record, trigger, reserved)
end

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
    local G = R.GlowStyles
    local metal = G and v.proc == G.METAL
    local color = v.procTint == "class" and ClassHex() or v.procTint == "color" and v.procColor
        or metal and G.METAL_COLOR or GOLD
    return { look = v.proc, color = color, tint = metal and G.MetalTint(v.proc, color) or nil,
        motion = Moves() and v.procMotion or "still", speed = v.procSpeed, size = v.procSize, opacity = v.procOpacity,
        halo = v.procHalo, trail = v.procTrail, thickness = v.procThickness, arrive = true }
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

-- One voice through the shared sound service, which keeps the gap between procs.
local function Sound(v) R.Experience.Audio.Play("proc", v.procSound, "actionbars") end

local function Light(record, on)
    local button = record.button
    if (lit[button] or false) == on then return end
    if on and R.Spellcraft then R.Spellcraft.Clear(record) end
    lit[button] = on or nil
    R.ActionBarLight.Proc(record, on)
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
            local changed = Light(record, on)
            if changed then
                if record.button:IsVisible() then Cue(record, "proc") end
                heard = changed
            end
        end
    end)
    if heard then Sound(heard) end   -- once, however many buttons hold the spell
end
local function OnGlowShow(spell) Glow(spell, true) end
local function OnGlowHide(spell) Glow(spell, false) end

---------------------------------------------------------------------------
-- A cooldown that ends: a band of light across the icon, or a soft flash
---------------------------------------------------------------------------
-- The Design Studio's flash, one for each button that ever needed it.
local flashes = {}
local function Flash(frame)
    local f = flashes[frame]
    if not f then
        f = R.DesignComponents.CooldownFlash(frame, frame.icon)
        flashes[frame] = f
    end
    return f
end
local function Quiet(frame)
    local f = flashes[frame]
    if f then f:Stop() end
end
-- With motion off the band becomes the flash: nothing travels, and nothing is lost.
local function Ready(frame, v, again)
    if v.ready == "none" then return end
    Flash(frame):Play(v.ready == "shimmer" and Moves(), v.size, again)
end

-- Whether a button's own cooldown runs, not the global one. The game keeps both answers readable in a fight, and vouches
-- for the second only while it is telling us that cooldowns changed.
local function Active(info)
    info = Plain(info)
    -- The table can carry restricted timing fields alongside the documented public flags.
    if type(info) ~= "table" or Plain(info.isEnabled) ~= true then return nil end
    return Plain(info.isActive)
end
function E.Cooling(info)
    local active = Active(info)
    if active == false then return false, false end
    if active ~= true then return nil end
    local shared = Plain(info.isOnGCD)
    if type(shared) == "boolean" then return not shared, shared end
end
local function Cooldown(record)
    local slot = B.Slot(record)
    return slot and C_ActionBar.GetActionCooldown(slot) or nil
end
-- A wand shot or a lockout marks spells as cooling down without calling it the global cooldown, so a spell's ready cue
-- also needs your own cast of it since the button last gave one. Items, and a client that hides your casts, go without.
local casts, answered, owed = {}, {}, {}   -- [spell] = number of its last cast, [button] = the one answered
local count, castsHidden = 0, false
local function Named(spell)
    return C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(spell)) or spell   -- every rank is one spell
end
local function OnCast(unit, _, spell)
    if Plain(unit) ~= "player" then return end
    local plain = Plain(spell)
    if not plain then castsHidden = true return end
    count = count + 1
    casts[Named(plain)] = count
end
local function Yours(record)
    local action = B.Action(record)
    if castsHidden or count == 0 or not action or action.item or not action.spell then return true end
    local cast = casts[Named(action.spell)]
    if not cast or answered[record.button] == cast then return false end
    answered[record.button] = cast
    return true
end

local function Ended(record, charge)
    if not record.button:IsVisible() then return end
    if not charge and not Yours(record) then return end
    local v = Setting(record.bar)
    local decorated = Cue(record, charge and "charge" or "ready")
    if not decorated then Ready(record.button, v) end
    R.ActionBarLight.Ready(record, v, charge, decorated)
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
        if not button:IsVisible() then
            cooling[button], owed[button] = nil, nil
            R.ActionBarLight.Cooling(record, false, true)
            return
        end
        local on, shared = E.Cooling(Cooldown(record))
        local was = cooling[button]
        if on and not was and R.Spellcraft then R.Spellcraft.Clear(record) end
        cooling[button] = on
        R.ActionBarLight.Cooling(record, on)
        -- Uncertainty must not leave the lighter GCD swipe on a possible own cooldown.
        shared = shared == true
        if global[button] ~= shared and (on or shared or (on == nil and global[button])) then
            global[button] = shared
            R.ActionBarLook.Swipe(button, Setting(record.bar), shared)
        end
        -- A shared GCD can cover the end of an own cooldown. It does not prove completion: the cue waits for its end.
        local due = was or owed[button]
        owed[button] = due and on == false and shared or nil
        if due and on == false and not shared then Ended(record) end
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
    if record and (down or record.reads) then
        local v = Setting(record.bar)
        Press(button, v)
        R.ActionBarLight.Press(record, v)
    end
end
local function UpdateCharge(record)
    local v = Setting(record.bar)
    if H.Observe(record, v, true) then
        if v.readyCharge then Ended(record, true) elseif v.chargeEmbers then Cue(record, "charge") end
    end
end
local function OnCharge(cooldown)
    local record = running and B.Of(cooldown:GetParent())
    if record then UpdateCharge(record) end
end
-- The sweep ran out: the game does not always say so with an event.
local function OnSwept(cooldown)
    local record = running and B.Of(cooldown:GetParent())
    if not record or not (cooling[record.button] or owed[record.button]) then return end
    -- isOnGCD only describes the cooldown during SPELL_UPDATE_COOLDOWN.
    local active = Active(Cooldown(record))
    if active == true then return end
    cooling[record.button], owed[record.button] = active, nil
    R.ActionBarLight.Cooling(record, false)
    if active == false then Ended(record) end
end

local function Reset(record)
    local button = record.button
    cooling[button], owed[button] = nil, nil
    if global[button] then R.ActionBarLook.Swipe(button, Setting(record.bar), false) end
    global[button] = nil
    R.ActionBarLight.Cooling(record, false, true)
    Quiet(button)
    if presses[button] then presses[button].group:Stop() end
    H.Clear(button)
    if R.ActionBarLight.ClearReady then R.ActionBarLight.ClearReady(record) end
    if R.Spellcraft and R.Spellcraft.Clear then R.Spellcraft.Clear(record) end
end
local function OnHide(button)
    local record = running and B.Of(button)
    if record then Reset(record) end
end
local function OnShow(button)
    local record = running and B.Of(button)
    if record then H.Observe(record, Setting(record.bar), false) end
end

local hooked = {}
local function Hook(record)
    local button = record.button
    if not hooked[button] then
        hooked[button] = true
        button:HookScript("PostClick", OnPress)
        button:HookScript("OnHide", OnHide)
        button:HookScript("OnShow", OnShow)
        if not record.reads then button.cooldown:HookScript("OnCooldownDone", OnSwept) end
    end
    -- the library makes this one when a spell first has charges
    local charge = button.chargeCooldown
    if charge and not hooked[charge] then
        hooked[charge] = true
        charge:HookScript("OnCooldownDone", OnCharge)
    end
end

local function OnCharges()
    local pt = R.Perf.on and R.Perf.Start("actionbars.charges")
    B.Each(function(record)
        Hook(record)
        UpdateCharge(record)
    end)
    if pt then R.Perf.Stop(pt) end
end

local function OnRestrictions()
    if R.Spellcraft and R.Spellcraft.Clear then R.Spellcraft.Clear() end
    B.Each(function(record)
        H.Clear(record.button)
        H.Observe(record, Setting(record.bar), false)
        if cooling[record.button] then R.ActionBarLight.Cooling(record, true, true) end
    end)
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
local function OwnsSpell(button, spell)
    spell = Plain(spell)
    local record = B.Of(button)
    local action = spell and record and B.Action(record)
    return action ~= nil and action.spell == spell
end
local function Check(record)
    Hook(record)
    if L and L.SetProcOwner(record.button, OwnsSpell) then D.Refresh(record.button) end
    Quality(record)
    Reset(record)
    H.Observe(record, Setting(record.bar), false)
    local on = Procced(record)
    if on and lit[record.button] and styles[record.bar] then
        D.Request(OWNER, record.button, styles[record.bar])
    else
        Light(record, on)
    end
end
B.OnChange(function(what, record)
    if not running then return end
    if (what == "content" or what == "added") and record then Check(record) end
end)

function E.Refresh(id)
    if id then settings[id], styles[id] = nil, nil else wipe(settings) wipe(styles) end
    wipe(global)   -- the bars were drawn again
    if not running then return end
    local function Refresh(record)
        Quality(record)
        H.Observe(record, Setting(record.bar), false)
        if R.Spellcraft and R.Spellcraft.Clear then R.Spellcraft.Clear(record) end
    end
    if id then for _, record in ipairs(B.Bar(id)) do Refresh(record) end else B.Each(Refresh) end
    for button in pairs(lit) do
        local record = B.Of(button)
        if not id or record.bar == id then
            Setting(record.bar)
            if styles[record.bar] then D.Request(OWNER, button, styles[record.bar]) else D.Release(OWNER, button) end
        end
    end
end

local EVENTS = { SPELL_ACTIVATION_OVERLAY_GLOW_SHOW = OnGlowShow, SPELL_ACTIVATION_OVERLAY_GLOW_HIDE = OnGlowHide,
    UNIT_SPELLCAST_SUCCEEDED = OnCast, SPELL_UPDATE_COOLDOWN = OnCooldowns, SPELL_UPDATE_CHARGES = OnCharges,
    ADDON_RESTRICTION_STATE_CHANGED = OnRestrictions, PLAYER_REGEN_ENABLED = OnRestrictions, PLAYER_REGEN_DISABLED = OnRestrictions }
function E.Start()
    if running then return end
    running = true
    wipe(settings)
    wipe(styles)
    for event, fn in pairs(EVENTS) do R:On(event, fn) end
    B.Each(Check)
end
function E.Stop()
    if not running then return end
    running = false
    for event, fn in pairs(EVENTS) do R:Off(event, fn) end
    D.ReleaseOwner(OWNER, true)
    if L then B.Each(function(record) L.SetProcOwner(record.button, false) end) end
    wipe(lit)
    B.Each(Reset)
    wipe(casts)
    wipe(answered)
    count, castsHidden = 0, false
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
