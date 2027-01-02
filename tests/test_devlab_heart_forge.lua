-- Offline lifecycle check. The stand-ins prove routing and cleanup, never Forever API support.
local noop = function() end
local combat, binds, unbinds, duration, timers, identityReads, contextReads = false, 0, 0, nil, 0, 0, 0
local frames, rejectTint = {}, false
local castAlpha, castLease = 1, nil
local reduced = true
local methods = {
    GetFrameLevel = function() return 1 end,
    GetEffectiveScale = function() return 1 end,
    GetHeight = function(self) return self.height end,
    SetScript = function(self, script, fn) self[script] = fn end,
    HookScript = function(self, script, fn) self[script] = fn end,
    SetPoint = function(self, ...) self.point = { ... } end,
    SetSize = function(self, width, height) self.width, self.height = width, height end,
    SetWidth = function(self, width) self.width = width end,
    RegisterEvent = function(self, event) self.events[event] = true end,
    RegisterUnitEvent = function(self, event, unit) assert(unit == "player"); self.events[event] = true end,
    IsEventRegistered = function(self, event) return self.events[event] == true end,
    UnregisterAllEvents = function(self) self.events = {} end,
    Show = function(self) self.visible = true end,
    Hide = function(self)
        local shown = self.visible ~= false
        self.visible = false
        if shown and rawget(self, "OnHide") then self:OnHide() end
    end,
    IsVisible = function(self) return self.visible ~= false end,
    SetShown = function(self, shown) self.visible = shown end,
    SetAlpha = function(self, alpha) self.alpha = alpha end,
    SetValue = function(self, value)
        if rawget(self, "reject") then error("simulated sink rejection") end
        self.value = value
    end,
    SetStatusBarColor = function()
        if rejectTint then error("simulated panel build failure") end
    end,
    SetTimerDuration = function() timers = timers + 1 end,
    SetAttribute = function(self, name, value)
        assert(not combat, "protected mutation in combat")
        self.attributes[name] = value
    end,
}
local function Frame(kind)
    local frame = setmetatable({ kind = kind, events = {}, attributes = {} }, {
        __index = function(_, key) return methods[key] or (key:match("^%u") and noop or nil) end,
    })
    frames[#frames + 1] = frame
    return frame
end

local secret = setmetatable({}, { __tostring = function() error("restricted payload rendered as text") end })
local function Secret(value) return rawequal(value, secret) end
local function Load(path, env)
    local chunk = assert(loadfile(REPO .. path))
    setfenv(chunk, env)()
end

local R = {
    TestLab = { Category = noop, Case = noop }, DevLab = {}, Print = noop, PATH = "",
    DesignComponents = { Frame = function() return Frame("panel") end, Panel = function() return Frame("panel") end,
        Text = function() return Frame("text") end, Fill = function() return Frame("texture") end,
        TextShadow = noop, Button = function() return Frame("button") end },
    ClassBarResources = { Resolve = function(slot) return slot == "primary" end, Color = function() return 1, 1, 1 end, ClassColor = function() return 1, 1, 1 end },
    StatusBarMaterials = { Path = function(id) return id end },
    BindingClicks = { Register = function() assert(not combat); binds = binds + 1; return true end,
        Unregister = function() assert(not combat); unbinds = unbinds + 1; return true end },
    Experience = { Reduced = function() return reduced end, Resolve = function() return { decorative = true, time = 1, loops = 4 } end },
    Perf = { Call = function(_, fn, ...) return fn(...) end },
}
local env = setmetatable({
    TwichUI = R, CreateFrame = function(kind) return Frame(kind) end, UIParent = Frame("root"),
    InCombatLockdown = function() return combat end, issecretvalue = Secret,
    GetBuildInfo = function() return "1.60.1", "71619", "", 16001 end,
    GetPhysicalScreenSize = function() return 1920, 1080 end,
    PlayerCastingBarFrame = { IsForbidden = function() return false end, IsVisible = function() return true end,
        IsProtected = function() return false end, IsMouseClickEnabled = function() return false end,
        GetAlpha = function() return castAlpha end, SetAlpha = function(_, a) castAlpha = a end },
    C_Timer = { NewTimer = function(seconds, callback)
        assert(seconds == 1.25)
        castLease = { callback = callback, Cancel = function(self) self.cancelled = true end }
        return castLease
    end },
    UnitClass = function() identityReads = identityReads + 1; return "Priest", "PRIEST" end,
    UnitPowerType = function() contextReads = contextReads + 1; return 0, "MANA" end, UnitPowerMax = function() return 100 end,
    UnitHealth = function() return 9001 end, UnitHealthMax = function() return 10000 end,
    UnitPower = function() return 9002 end, UnitCastingDuration = function() return duration end,
    UnitChannelDuration = function() return duration end,
    Enum = { StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 }, StatusBarInterpolation = { Immediate = 0 } },
}, { __index = _G })
methods.CreateTexture = function() return Frame("texture") end

Load("!!!TwichUI/design/Tokens.lua", env)
Load("!!!TwichUI/design/Theme.lua", env)
Load("!!!TwichUI/experience/Assets.lua", env)
Load("!!!TwichUI/experience/Motion.lua", env)
Load("TwichUI_DeveloperLab/HeartForge.lua", env)
R.Unlock = { Register = noop }
Load("!!!TwichUI/vitals/Config.lua", env)
Load("!!!TwichUI/vitals/Renderer.lua", env)
Load("TwichUI_TestLab/HeartForgeView.lua", env)
Load("TwichUI_TestLab/HeartForgeR3.lua", env)
Load("TwichUI_TestLab/HeartForgeR31.lua", env)
Load("TwichUI_TestLab/HeartForgeEffects.lua", env)
Load("TwichUI_TestLab/HeartForgePlayback.lua", env)
Load("TwichUI_TestLab/HeartForgeReview.lua", env)
Load("TwichUI_TestLab/HeartForge.lua", env)
local command = R.DevLab.commands.heartforge
assert(#frames == 1 and env.TwichUIDeveloperLabDB == nil, "loading the files must be inert")
combat = true
command("start")
assert(#frames == 1 and binds == 0, "starting in combat must be inert")
combat = false
rejectTint = true
command("start")
local failedStart = env.TwichUIDeveloperLabDB.heartForge
assert(failedStart.counts["open.view-init.rejected"] == 1 and failedStart.counts["open.start.native-fallback"] == 1)
assert(binds == 0 and frames[2].visible == false, "partial construction must leave the probe hidden")
rejectTint = false
command("start")
local report = env.TwichUIDeveloperLabDB.heartForge
assert(report.counts["open.view-init.accepted"] == 1, "the next start must rebuild the panel")
assert(report.counts["open.health.accepted"] == 1 and binds == 1)
local listener = frames[#frames]
local button = frames[#frames - 1]
assert(button.attributes.unit == "player" and button.attributes["*type1"] == "target" and button.attributes["*type2"] == "togglemenu")
assert(listener.OnEvent and not rawget(listener, "OnUpdate"))
for _ = 1, 3 do listener:OnEvent("UNIT_POWER_FREQUENT", "player", "MANA") end
listener:OnEvent("UNIT_POWER_UPDATE", "player", "MANA")
assert(identityReads == 1 and contextReads == 1, "power ticks must reuse identity and resource context")
assert(report.counts["open.power.accepted"] == 4, "frequent power events update the fill without a duplicate on update")
listener:OnEvent("UNIT_DISPLAYPOWER", "player", "MANA")
assert(identityReads == 1 and contextReads == 2, "power type change refreshes only the resource context")

duration = secret
listener:OnEvent("UNIT_SPELLCAST_START", secret)
assert(timers == 0 and report.counts["open.timer-cast.restricted"] == 1)
duration = {}
listener:OnEvent("UNIT_SPELLCAST_START", secret)
assert(timers == 1 and report.counts["open.timer-cast.accepted"] == 1)
command("holdcast")
assert(castAlpha == 0 and report.counts["open.cast-hold.applied"] == 1)
listener:OnEvent("UNIT_SPELLCAST_STOP", secret)
assert(castAlpha == 1 and castLease.cancelled and report.counts["open.cast-hold.restored"] == 1)
listener:OnEvent("UNIT_SPELLCAST_START", secret)
command("holdcast")
castLease.callback()
assert(castAlpha == 1 and report.counts["open.cast-hold.restored"] == 2)
listener:OnEvent("UNIT_SPELLCAST_STOP", secret)
listener:OnEvent("UNIT_SPELLCAST_CHANNEL_START", "player", secret, secret)
listener:OnEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", secret, secret, secret)
assert(report.counts["open.cast-flow.clear"] == 1, "a restricted interruption field clears the channel without a settle")
listener:OnEvent("UNIT_SPELLCAST_CHANNEL_START", "player", secret, secret)
listener:OnEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", secret, secret, nil)
assert(report.counts["open.cast-flow.neutral-stop"] == 3, "plain actorless stop is only a neutral settle")
combat = true
command("stop")
assert(unbinds == 0 and report.counts["combat.stop.deferred"] == 1)
combat = false
local onEvent = listener.OnEvent
onEvent(listener, "PLAYER_REGEN_ENABLED")
assert(unbinds == 1 and not button.visible and not rawget(listener, "OnEvent") and next(listener.events) == nil)
assert(report.stopped and report.counts["open.stop.after-combat"] == 1)

local health
for _, frame in ipairs(frames) do
    if frame.kind == "StatusBar" and rawget(frame, "value") == 9001 then health = frame; break end
end
assert(health)
health.reject = true
command("start")
report = env.TwichUIDeveloperLabDB.heartForge
assert(report.counts["open.health.rejected"] == 1 and report.counts["open.start.native-fallback"] == 1)
assert(not button.visible and binds == 1 and next(listener.events) == nil)
assert(report.health == nil and report.duration == nil and report.power == nil)
health.reject = false
command("start")
report = env.TwichUIDeveloperLabDB.heartForge
assert(button.visible and binds == 2)
health.reject = true
combat = true
listener:OnEvent("UNIT_HEALTH", "player")
assert(report.counts["combat.health-fallback.activated"] == 1 and not health.visible)
assert(button.visible and unbinds == 1, "the visual fails closed while the protected hit area waits")
duration = {}
listener:OnEvent("UNIT_SPELLCAST_START", "player")
assert(report.counts["combat.timer-cast.accepted"] == 1, "personal cast remains independently available")
combat = false
listener:OnEvent("PLAYER_REGEN_ENABLED")
assert(unbinds == 2 and not button.visible, "the failed vitals release their secure hit area after combat")
command("stop")
assert(report.stopped)
command("assets")
local art = env.TwichUIDeveloperLabDB.heartForgeArtwork.results
local assets = 0
for _, result in pairs(art) do assert(result == "assigned"); assets = assets + 1 end
assert(assets == 20 and art["sigils/priest"], "all original TGA paths are registered")
command("preview")
assert(binds == 2, "gallery makes no live click registration")
command("preview")
for _, page in ipairs({ "assembly", "endpoints", "overlays", "type", "sigils", "casting", "gameplay", "hide" }) do
    command("review " .. page)
end
assert(binds == 2, "static review creates no live click registrations")
local viewFactory = R.TestLab.HeartForgeView
local fixture = viewFactory.Vitals(env.UIParent, R.DesignTheme.New(), false, viewFactory.profiles.signature)
local healthWidth = fixture.health.width
assert(not viewFactory.FitProbe(fixture, "health") and fixture.health.width == healthWidth,
    "unavailable masks never widen the native fill")
local texture, mask = Frame("texture"), Frame("mask")
fixture.health.GetStatusBarTexture = function() return texture end
fixture.health.CreateMaskTexture = function() return mask end
texture.AddMaskTexture = function(self, region) self.region = region end
texture.GetNumMaskTextures = function(self) return self.region and 1 or 0 end
mask.SetAllPoints = function(self, relative) self.relative = relative end
assert(viewFactory.FitProbe(fixture, "health") and fixture.health.width == 290 and mask.relative == fixture.health,
    "a fitted window widens a static fixture only after attachment against the fixed native bar")
local function CheckRail(bar, x, y, width, height)
    assert(bar.kind == "StatusBar" and bar.width == width and bar.height == height)
    assert(bar.point[1] == "TOPLEFT" and bar.point[2] == x and bar.point[3] == -y)
end
methods.CreateMaskTexture = function() error("V2 Phase A must never construct a mask") end
local layered = viewFactory.LayeredVitals(env.UIParent, R.DesignTheme.New())
local layeredCast = viewFactory.LayeredCast(env.UIParent, R.DesignTheme.New())
CheckRail(layered.health, 44, 10, 293, 20)
CheckRail(layered.power, 42, 33, 287, 13)
CheckRail(layeredCast.bar, 11, 7, 234, 12)
assert(not layered.shield and not layered.incoming and not layered.rim and not layeredCast.flow,
    "V2 Phase A renders no prediction, absorptions, or motion effects")
local v2Assets = 0
for _, result in pairs(viewFactory.CheckLayeredAssets()) do
    assert(result == "assigned")
    v2Assets = v2Assets + 1
end
assert(v2Assets == 27, "the supplied V2 kit has a separate complete registry")
for _, page in ipairs({ "v2", "v2-endpoints", "v2-sigils", "v2-casting", "v2-gameplay", "hide" }) do
    command("review " .. page)
end
assert(binds == 2 and R.Experience.Motion.Count() == 0, "the V2 review creates no binding or animation")

-- The Wardglass pages: effects anchored by the client, the laminate on its own reverse-filled bar, no masks.
local anchors, laminates = {}, {}
methods.SetReverseFill = function(self, reverse) laminates[#laminates + 1] = reverse and self or nil end
methods.GetStatusBarTexture = function(self)
    local fill = rawget(self, "fill")
    if not fill then
        fill = Frame("texture")
        rawset(self, "fill", fill)
        anchors[fill] = self
    end
    return fill
end
for _, page in ipairs({ "v2-ward", "v2-wardamount" }) do command("review " .. page) end
assert(#laminates == 8, "one laminate per fixture row")
for _, bar in ipairs(laminates) do
    assert(bar.width == 293 and bar.height == 20 and anchors[bar.point[2]] == nil and bar.point[2].height == 20
        and bar.point[1] == "TOPLEFT" and bar.point[3] == "TOPLEFT", "the laminate keeps the health rail")
end
local projections = 0
for _, frame in ipairs(frames) do
    local point = rawget(frame, "point")
    if frame.kind == "StatusBar" and point and anchors[point[2]] and point[3] == "TOPRIGHT" then projections = projections + 1 end
end
assert(projections == 17, "nine healing segments and eight crystal extensions start at a client fill edge")
assert(binds == 2 and R.Experience.Motion.Count() == 0, "the comparisons create no binding or animation")
methods.CreateMaskTexture, methods.SetReverseFill, methods.GetStatusBarTexture = nil, nil, nil
command("review hide")
-- R3: the kit's rails at each tested width, a grain that tracks its fill, and no masks.
methods.CreateMaskTexture = function() error("R3 static fixtures use no mask") end
methods.SetReverseFill = function(self, reverse) self.reverse = reverse end
methods.GetStatusBarTexture = function(self)
    if not rawget(self, "fill") then rawset(self, "fill", Frame("texture")) end
    return rawget(self, "fill")
end
methods.GetWidth = function(self) return self.width end
for width, delta in pairs({ [300] = -44, [344] = 0, [410] = 66 }) do
    local view = viewFactory.R3Vitals(env.UIParent, R.DesignTheme.New(), width)
    assert(view.width == width and view.health.width == 272 + delta and view.power.width == 272 + delta)
    assert(view.health.height == 18 and view.power.height == 16 and view.health.point[4] == 59 and view.health.point[5] == -9
        and view.power.point[5] == -30)
    viewFactory.R3Set(view, "health", 1)
    assert(view.health.value == 1 and view.grain.health.value == 1 and view.grain.health.width == view.health.width)
    local ward = viewFactory.R3Ward(view, 38)
    assert(ward.reverse and ward.width == view.health.width and ward.height == 18 and view.gem.visible)
end
for width, delta in pairs({ [212] = -44, [256] = 0, [322] = 66 }) do
    local cast = viewFactory.R3Cast(env.UIParent, R.DesignTheme.New(), width)
    assert(cast.width == width and cast.bar.width == 234 + delta and cast.bar.height == 12)
end
local r3Assets = 0
for _, result in pairs(viewFactory.CheckR3Assets()) do
    assert(result == "assigned")
    r3Assets = r3Assets + 1
end
assert(r3Assets == 33, "22 shipped textures and 11 kept by the control")
for _, page in ipairs({ "r3", "r3-endpoints", "r3-widths", "r3-sigils", "r3-casting", "r3-states", "r3-gameplay", "v2", "hide" }) do
    command("review " .. page)
end
assert(binds == 2 and R.Experience.Motion.Count() == 0, "the R3 review creates no binding or animation")
-- The core renderer: two rectangular tracks with rounded moving ends that keep their values, and an update builds nothing new.
local vitals = R.PersonalVitals
local D = vitals.Renderer
do
    methods.SetVertexOffset = function(self, vertex, x) self.lean = self.lean or {}; self.lean[vertex] = x end
    methods.CreateMaskTexture = function() return Frame("texture") end
    methods.AddMaskTexture = function(self, mask) self.mask = mask end
    methods.RemoveMaskTexture = function(self) self.mask = nil end
    local theme = R.DesignTheme.New()
    local view, cast = D.Vitals(env.UIParent, theme), D.Cast(env.UIParent, theme)
    local function Style(extra) return R.TestLab.HeartForgeR31.Style(theme, 3, extra) end
    view:SetStyle(Style({ width = 300 }))
    cast:SetStyle(Style({ castWidth = 212 }))
    local state = { health = 50, healthMax = 5000, power = 35, powerMax = 3500, absorb = 1900, incoming = 750,
        healthText = "50 / 5000" }
    view:Update(state)
    cast:Update({ progress = 54, name = "Greater Heal", seconds = "1.1 s" })
    -- One shared rectangular track: same left edge and width, nothing slanted.
    assert(not view.grain.health and not view.grain.power, "nothing is drawn over the chosen bar texture")
    for _, bar in ipairs({ view.health, view.power }) do
        local fill, mask = bar:GetStatusBarTexture(), D.MaskOf(bar)
        assert(bar.width == 199 and bar.point[4] == 64 and not fill.lean)
        -- the moving end's mask keeps its size and rides the fill's own right edge, so no width is ever read
        assert(mask and fill.mask == mask and mask.width == 384 and mask.height == 16 and mask.point[2] == fill
            and mask.point[1] == "RIGHT")
    end
    assert(view.health.point[5] == -11 and view.power.point[5] == -29)
    -- the comparison without rounding takes the masks off and puts them back
    D.round = false; view:SetStyle(Style({ width = 300 }))
    assert(not view.health:GetStatusBarTexture().mask)
    D.round = true; view:SetStyle(Style({ width = 300 }))
    assert(view.health:GetStatusBarTexture().mask == D.MaskOf(view.health))
    assert(view.health.value == 50 and view.heal.value == 750)
    assert(view.wardOver.value == 1900 and view.wardUnder.value == 1900 and view.wardOver.width == view.health.width)
    assert(view.gem.visible and cast.bar.value == 54 and cast.bar.width == 190)
    assert(cast.edge[1].point[2] == cast.bar:GetStatusBarTexture())
    local built = D.created
    for _, class in ipairs(D.CLASSES) do
        view:SetStyle(Style({ class = class }))
        view:Update(state)
        cast:SetStyle(Style())
        cast:Update({ progress = 10, name = "Mind Flay", interrupted = true })
    end
    assert(D.created == built, "changing class, style or values builds no new region")
    assert(view.sigil and view.width == 344 and view.health.width == 243)
    assert(#D.assets == 22, "the shipped kit")
    for _, asset in ipairs(D.assets) do
        local file = io.open(REPO .. "!!!TwichUI/media/vitals/" .. asset[1] .. ".tga", "rb")
        assert(file, "shipped texture " .. asset[1])
        file:close()
    end
end
for _, page in ipairs(R.TestLab.HeartForgeR31.order) do command("review " .. page) end
command("review hide")
methods.SetVertexOffset = nil
env.UIParent.GetSize = function() return 2867, 1200 end
env._G = { TwichUIActionBar1 = { IsVisible = function() return true end, GetEffectiveScale = function() return 1 end,
    GetRect = function() return 1250, 340, 360, 40 end } }
local place = R.TestLab.HeartForgeR31.Placement()
assert(place.source == "TwichUIActionBar1" and place.cast == 386 and place.vitals == 417)
env.UIParent.GetSize, env._G = nil, nil
assert(binds == 2 and R.Experience.Motion.Count() == 0, "the R3.1 review creates no binding or animation")
methods.CreateMaskTexture, methods.SetReverseFill, methods.GetStatusBarTexture, methods.GetWidth = nil, nil, nil, nil

local playback = R.TestLab.HeartForgePlayback
for _, fixture in ipairs({ "rest", "damage", "incoming", "shield", "critical", "casting", "complete", "channel", "interrupt", "hide" }) do
    playback.Show(fixture)
end
assert(binds == 2 and report.counts["open.UNIT_HEALTH.observed"] == nil, "playback uses no live events or secure binding")

local motion, effects = R.Experience.Motion, R.TestLab.HeartForgeEffects
local critical, rim = Frame("label"), Frame("texture")
effects.LastStand({ critical = critical, rim = rim }, secret)
assert(rawequal(critical.alpha, secret) and rawequal(rim.alpha, secret), "Last Stand forwards curve outputs unchanged")
reduced = false
command("playback play")
assert(motion.Count() == 0, "motion playback is paused while material review is active")
playback.Show("play")
motion.Advance(2)
assert(motion.Count() >= 2, "normal playback has an active damage trail while reduced playback does not animate it")
motion.Advance(13)
assert(motion.Count() == 0, "all playback and effect clocks are finite")
playback.Show("play")
motion.Advance(2)
playback.Show("hide")
assert(motion.Count() == 0, "closing playback cancels both fixtures and their clock immediately")

print("Heart Forge offline artwork registration, synthetic playback, cached power events, independent cast, and secure fallback PASSED.")
