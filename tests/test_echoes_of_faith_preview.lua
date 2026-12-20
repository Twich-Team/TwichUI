-- Private settings previews: actual renderer/config, synthetic ordinary frames.
-- This is lifecycle/geometry evidence, not Forever rendering or combat proof.
local ROOT = ROOT or "../!!!TwichUI/"
local failures, checks = 0, 0
local function Check(ok, why)
    checks = checks + 1
    if not ok then failures = failures + 1; print("FAIL: " .. why) end
end
local env = setmetatable({}, { __index = _G }); env._G = env
local combat, made, plays, stops = false, 0, 0, 0
local function Forbidden() error("private preview touched live or secret state") end
local R = { PATH = "P\\", Fault = function(_, err) error(err) end }
env.TwichUI, env.TwichUIDB = R, { ui = {}, modules = {} }
env.InCombatLockdown = function() return combat end
env.issecretvalue = function() return false end
env.UnitName, env.UnitAura, env.UnitGUID, env.UnitClass = Forbidden, Forbidden, Forbidden, Forbidden
env.C_UnitAuras = setmetatable({}, { __index = Forbidden })
env.C_Timer = setmetatable({}, { __index = Forbidden })
R.Echoes, R.EchoesSim, R.EchoesMessenger = setmetatable({}, { __index = Forbidden }),
    setmetatable({}, { __index = Forbidden }), setmetatable({}, { __index = Forbidden })

local function Object(parent, kind)
    made = made + 1
    local o = { parent = parent, kind = kind, scripts = {}, shown = true }
    function o:EnableMouse(on) self.mouse = on end
    function o:SetClipsChildren(on) self.clips = on end
    function o:SetAllPoints(other) self.fill = other end
    function o:SetSize(w, h) self.width, self.height = w, h end
    function o:GetWidth() return self.fill and self.fill:GetWidth() or self.width or 1 end
    function o:GetHeight() return self.fill and self.fill:GetHeight() or self.height or 1 end
    function o:SetScale(scale) self.scale = scale end
    function o:GetEffectiveScale() return (self.scale or 1) * (self.parent and self.parent:GetEffectiveScale() or 1) end
    function o:ClearAllPoints() self.point = nil end
    function o:SetPoint(...) self.point = { ... } end
    function o:SetTexture(path) self.texture = path end
    function o:SetColorTexture(...) self.color = { ... } end
    function o:SetBlendMode(blend) self.blend = blend end
    function o:SetTexCoord(...) self.coords = { ... } end
    function o:SetAlpha(alpha) self.alpha = alpha end
    function o:SetText(text) self.text = text end
    function o:SetScript(event, fn)
        assert(event ~= "OnUpdate", "preview must not install a Lua animation driver")
        self.scripts[event] = fn
    end
    function o:SetShown(on)
        if self.shown == on then return end
        self.shown = on
        local fn = self.scripts[on and "OnShow" or "OnHide"]
        if fn then fn(self) end
    end
    function o:Show() self:SetShown(true) end
    function o:Hide() self:SetShown(false) end
    o.IsShown, o.IsVisible, o.GetAlpha, o.IsPlaying, o.GetProgress = Forbidden, Forbidden, Forbidden, Forbidden, Forbidden
    function o:CreateTexture() return Object(self, "Texture") end
    function o:CreateFontString() return Object(self, "FontString") end
    function o:CreateAnimationGroup()
        local group = Object(self, "AnimationGroup")
        function group:SetLooping() end
        function group:Play() plays = plays + 1 end
        function group:Stop() stops = stops + 1 end
        function group:CreateAnimation()
            local a = Object(self, "Animation")
            for _, key in ipairs({ "SetFromAlpha", "SetToAlpha", "SetDuration", "SetOrder", "SetSmoothing", "SetOffset", "SetDegrees", "SetScaleFrom", "SetScaleTo" }) do
                a[key] = function() end
            end
            return a
        end
        return group
    end
    return o
end
env.CreateFrame = function(kind, _, parent)
    assert(kind ~= "AuraContainer", "private samples must never create an AuraContainer")
    assert(kind == "Frame", "private samples use ordinary frames only")
    return Object(parent, kind)
end
local D = { G = { canvas = 1024, reg = { x = 432, y = 311, size = 452 }, gem = 98, radiance = 90, halo = 145,
    pips = { { 246, 376 }, { 250, 478 }, { 268, 576 }, { 304, 669 }, { 361, 744 } } } }
function D.Path(key, pixels) return "Dawn\\" .. key .. "_" .. math.ceil(pixels) end
function D.Ppu(frame) return frame:GetEffectiveScale() end
D.Art, D.PreviewLayout, D.TogglePreview = Forbidden, Forbidden, Forbidden
R.EchoesDawn = D
local function Load(file) local fn = assert(loadfile(ROOT .. file)); setfenv(fn, env); fn() end
Load("echoes/Config.lua"); Load("echoes/MessengerArt.lua"); Load("echoes/Preview.lua")
local C, P = R.EchoesConfig, R.EchoesPreview
local parent = Object(nil, "Frame"); parent:SetSize(320, 190)
local scene = P.Create(parent)
Check(scene.frame.parent == parent and scene.frame.mouse == false, "scene is a private mouse-transparent child")
Check(scene:Draw("messenger", 3), "Messenger sample draws without any live tracker APIs")
Check(scene.mode == "messenger" and scene.charges == 3 and scene.running, "sample selection is local explicit state")
Check(scene.messenger.count.text == "", "charge option reads current configuration")
Check(scene.messenger.host.point[1] == "RIGHT" and scene.messenger.host.point[3] == "LEFT" and scene.messenger.host.point[4] == -3,
    "default sample uses the shared live outside anchor geometry")
local before = made
scene:Draw("messenger", 1)
Check(made == before, "repeated sample drawing reuses frames, regions and animation groups")

C.Set("messengerCount", true); C.Set("messengerSize", 42)
C.Set("messengerPlacement", "overlay"); C.Set("messengerPoint", "TOPRIGHT")
C.Set("messengerX", 17); C.Set("messengerY", -12)
scene:Draw("messenger", 5)
local point = scene.messenger.host.point
Check(point[1] == "TOPRIGHT" and point[3] == "TOPRIGHT" and point[4] == 17 and point[5] == -12,
    "overlay preview uses shared point and offsets without rewriting settings")
Check(scene.messenger.count.text == "5" and scene.messenger.art.size > 40, "live configuration refresh changes sample size and count")
local savedX = C.Get("messengerX")
for _, x in ipairs({ -128, 128 }) do
    for _, y in ipairs({ -128, 128 }) do
        C.Set("messengerX", x); C.Set("messengerY", y)
        scene:Draw("messenger", 3)
        local bounds, scale = scene.bounds, scene.fitScale
        Check((bounds.right - bounds.left) * scale <= 296.001 and (bounds.top - bounds.bottom) * scale <= 166.001 and scale <= 1,
            "extreme offset footprint fits uniformly inside the contextual well")
    end
end
Check(C.Get("messengerX") == 128 and savedX == 17, "fitting leaves chosen offsets untouched")

local oldPlays = plays
scene.frame:Hide()
Check(not scene.running and stops > 0, "hiding contextual scene stops private ambient effects")
scene.frame:Show()
Check(scene.running and plays > oldPlays, "reopening contextual scene resumes private ambient effects")
Check(scene:Arrival(), "private Messenger sample can demonstrate arrival without engine events")
scene:Draw("messenger", 0)
Check(scene.messenger.host.shown == false and scene.messenger.count.text == "", "empty sample has no misleading active Messenger")
for _, group in ipairs(scene.messenger.art.ambient) do Check(group.bound == false, "empty sample retains no playing ambient groups") end

Check(scene:Draw("dawnweaver", 3), "Dawnweaver draws private approved artwork without touching live ornament")
Check(scene.messenger.sample.shown == false and scene.dawn.sample.shown, "mode switching leaves only requested sample visible")
Check(scene.dawn.gems[3].shown and not scene.dawn.gems[4].shown, "Dawnweaver sample reflects explicit charge choice")
Check(scene.dawn.halos[1].blend == "ADD" and scene.dawn.radiance[1].blend == "ADD", "Dawnweaver authored light layers remain additive")
Check(scene.dawn.art.width == 1024 * 64 / D.G.reg.size, "Dawnweaver geometry comes from shared approved metadata")
before = made
scene:Draw("dawnweaver", 5); scene:Draw("dawnweaver", 1); scene:Draw("messenger", 3)
Check(made == before, "switching samples and charge scenarios creates no retained-object growth")
for _, group in ipairs(scene.messenger.art.ambient) do Check(group.bound == true, "returning from Dawnweaver restarts private Messenger ambient") end

-- Replace the saved profile table: every Draw must obtain a fresh snapshot.
env.TwichUIDB.ui.echoes = { messengerSize = 24, messengerPlacement = "outside", messengerSide = "BOTTOM", messengerX = 0, messengerY = 0 }
scene:Draw("messenger", 3)
Check(scene.messenger.host.point[1] == "TOP" and scene.messenger.host.point[3] == "BOTTOM" and scene.messenger.host.point[5] == -3,
    "profile replacement refreshes placement without retaining old configuration")
Check(scene.messenger.art.size <= 25, "profile replacement refreshes sample size")

before = made; combat = true
local ok, why = scene:Draw("dawnweaver", 5)
Check(not ok and why == "combat" and scene.pending and not scene.running, "combat safely defers redraw and suspends existing private animation")
Check(made == before, "combat redraw creates no objects")
local second = P.Create(parent); before = made
Check(not second:Draw("messenger", 3) and made == before and second.messenger == nil, "first sample construction is deferred in combat")
combat = false
Check(second:Draw("messenger", 3) and not second.pending, "deferred sample builds on the next ordinary refresh")
parent:SetSize(200, 120)
second.frame.scripts.OnSizeChanged()
Check((second.bounds.right - second.bounds.left) * second.fitScale <= 176.001, "canvas resize recalculates fitting")

-- An offline settings client may not load the optional Dawnweaver renderer.
local absentEnv = setmetatable({ TwichUI = { EchoesConfig = C, EchoesMessengerArt = R.EchoesMessengerArt }, CreateFrame = env.CreateFrame,
    InCombatLockdown = env.InCombatLockdown }, { __index = env })
local fn = assert(loadfile(ROOT .. "echoes/Preview.lua")); setfenv(fn, absentEnv); fn()
local absent = absentEnv.TwichUI.EchoesPreview.Create(parent)
ok, why = absent:Draw("dawnweaver", 3)
Check(not ok and why == "art unavailable" and not absent.running, "missing Dawnweaver metadata fails gracefully without copying geometry")

if failures > 0 then error(failures .. " failed of " .. checks) end
print("ECHOES PRIVATE PREVIEW TESTS PASSED (" .. checks .. " checks)")
