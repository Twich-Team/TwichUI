-- Renderer contract, not proof of live AuraContainer behavior or GPU rendering.
local ROOT = ROOT or "../!!!TwichUI/"
local failures, checks = 0, 0
local function Check(ok, why)
    checks = checks + 1
    if not ok then failures = failures + 1; print("FAIL: " .. why) end
end
local env = setmetatable({}, { __index = _G }); env._G = env
local combat, made, plays, calls = false, 0, 0, 0
env.TwichUI = { PATH = "Interface\\AddOns\\!!!TwichUI\\" }
env.InCombatLockdown = function() return combat end
env.issecretvalue = function() return false end
local groups = {}
local function Forbid() error("restricted state inspection/callback installation") end
local function Record(self, ...) self.calls[#self.calls + 1] = { ... }; calls = calls + 1 end
local setters = { "EnableMouse", "SetClipsChildren", "SetAllPoints", "SetSize", "ClearAllPoints", "SetPoint", "SetTexture",
    "SetBlendMode", "SetTexCoord", "SetAlpha", "SetLooping", "SetFromAlpha", "SetToAlpha", "SetDuration", "SetOrder",
    "SetSmoothing", "SetOffset", "SetDegrees", "SetScaleFrom", "SetScaleTo" }
local function Object(parent, kind)
    made = made + 1
    local object = { parent = parent, kind = kind, calls = {} }
    for _, key in ipairs(setters) do
        local name = key
        object[name] = function(self, ...)
            Record(self, name, ...)
            if name == "SetBlendMode" then self.blend = select(1, ...) end
            if name == "SetTexture" then self.texture = select(1, ...) end
            if name == "SetSize" then self.width, self.height = ... end
            if name == "SetAlpha" then self.alpha = select(1, ...) end
        end
    end
    object.GetEffectiveScale = function() return 1 end
    object.IsShown, object.IsVisible, object.GetAlpha = Forbid, Forbid, Forbid
    object.IsPlaying, object.GetProgress, object.SetScript, object.HookScript = Forbid, Forbid, Forbid, Forbid
    object.CreateTexture = function(self) return Object(self, "Texture") end
    object.CreateAnimationGroup = function(self)
        local g = Object(self, "AnimationGroup")
        g.animations = {}; groups[#groups + 1] = g
        g.Play = function() plays = plays + 1 end
        g.Stop = function() end
        g.CreateAnimation = function(group, animationKind)
            local a = Object(group, animationKind); a.target = group.parent
            group.animations[#group.animations + 1] = a
            return a
        end
        return g
    end
    return object
end
env.CreateFrame = function(kind, _, parent) return Object(parent, kind) end
local function Button(options)
    options = options or {}
    local button = Object(nil, "AuraButton")
    button.shown, button.assigned = {}, {}
    if not options.noShown then
        button.AddAuraShownAnimation = function(self, g)
            if options.rejectShown then error("shown unsupported") end
            assert(not self.shown[g], "duplicate shown registration"); self.shown[g] = true
        end
        button.RemoveAuraShownAnimation = function(self, g) self.shown[g] = nil end
    end
    if not options.noAssigned then
        button.AddAuraAssignedAnimation = function(self, g)
            if options.rejectAssigned then error("assigned unsupported") end
            assert(not self.assigned[g], "duplicate assignment registration"); self.assigned[g] = true
        end
        button.RemoveAuraAssignedAnimation = function(self, g) self.assigned[g] = nil end
    end
    return button
end
local chunk = assert(loadfile(ROOT .. "echoes/MessengerArt.lua")); setfenv(chunk, env); chunk()
local A = env.TwichUI.EchoesMessengerArt
local config = { messengerSize = 28, messengerIntensity = 65, messengerAmbient = true, messengerArrival = true }
local button = Button()
local renderer = A.Build(button, { config = config })
Check(renderer and #renderer.errors == 0, "native renderer builds without errors")
Check(renderer.capabilities.ambient and renderer.capabilities.arrival, "native capabilities register independently")
Check(plays == 0, "live renderer never manually starts native animation groups")
Check(button.width == 28 and button.height == 28, "canvas uses configured square size")
for _, texture in pairs(renderer.layers) do
    Check(texture.blend == "ADD", "every authored layer uses additive blending")
    Check(texture.width == texture.height, "every authored layer preserves square aspect")
    Check(texture.texture:find("_128$"), "small layers use 128 px runtime textures")
end
local function Descendant(object, owner)
    while object do if object == owner then return true end; object = object.parent end
    return false
end
for _, group in ipairs(groups) do
    Check(Descendant(group, button), "adopted group belongs to aura button subtree")
    for _, animation in ipairs(group.animations) do
        Check(Descendant(animation.target, button), "every animation target belongs to aura button subtree")
    end
end
local before = made
Check(A.Apply(renderer, config), "repeat apply succeeds")
Check(made == before and #renderer.errors == 0 and plays == 0, "repeat apply reuses objects and avoids duplicate native registration")
Check(not A.PreviewArrival(renderer), "real aura renderer cannot simulate an arrival")

config.messengerReducedMotion = true
A.Apply(renderer, config)
Check(not next(button.shown) and not next(button.assigned), "reduced motion removes all native animation bindings")
Check(renderer.layers.wisps.alpha == 0 and renderer.layers.dust.alpha == 0 and renderer.layers.arrival.alpha == 0,
    "reduced motion leaves no moving or transient art")
Check(renderer.layers.core.alpha == 0.95 and renderer.layers.halo.alpha > 0, "reduced motion retains core and faint halo")
config.messengerReducedMotion = false; config.messengerIntensity = 0
A.Apply(renderer, config)
Check(renderer.layers.core.alpha == 0.95, "zero glow intensity preserves accurate core marker")
Check(not next(button.shown) and not next(button.assigned), "zero glow intensity disables all effects")

config.messengerIntensity = 65
local missingShown = A.Build(Button({ noShown = true }), { config = config })
Check(not missingShown.capabilities.ambient and missingShown.capabilities.arrival,
    "missing ambient API preserves independent native arrival")
local missingArrival = A.Build(Button({ noAssigned = true }), { config = config })
Check(missingArrival.capabilities.ambient and not missingArrival.capabilities.arrival,
    "missing arrival API preserves native ambient art")
local static = A.Build(Button({ noShown = true, noAssigned = true }), { config = config })
Check(not static.capabilities.ambient and not static.capabilities.arrival and static.layers.core.alpha == 0.95,
    "no animation APIs falls back to static accurate core")
local rejected = A.Build(Button({ rejectShown = true }), { config = config })
Check(not rejected.capabilities.ambient and rejected.capabilities.arrival and #rejected.errors > 0,
    "native rejection is bounded and leaves static core plus independent arrival")
local errors = #rejected.errors; A.Apply(rejected, config)
Check(#rejected.errors == errors, "repeated capability failures do not grow diagnostics")

local preview = A.Build(Button({ noShown = true, noAssigned = true }), { preview = true, config = config })
Check(plays > 0 and preview.capabilities.ambient, "ordinary labelled preview can play its own ambient groups")
local count = plays
Check(A.PreviewArrival(preview) and plays == count + 1, "ordinary preview can demonstrate authored arrival")
A.Suspend(preview); count = plays
A.Apply(preview, config)
Check(plays == count + #preview.ambient, "suspended ordinary preview restarts ambient groups when reopened")
A.Stop(preview)
for _, record in ipairs(preview.ambient) do Check(record.bound == false, "preview stop clears ambient ownership") end
before, count = made, calls
combat = true
Check(not A.Apply(renderer, config) and not A.Stop(renderer), "combat refuses aura subtree mutations")
Check(A.Build(Button()) == nil, "combat refuses creating aura renderer")
-- Button() above is the test fixture; no renderer object or region was created.
Check(made == before + 1 and calls == count, "combat operations create no renderer objects and call no setters")
Check(A.Suspend(renderer), "combat suspension only stops already owned groups")
combat = false
Check(A.Path("core", 128):find("_128$") and A.Path("core", 129):find("_256$"), "variant selection follows physical canvas pixels")

-- Binary contract of supplied runtime artwork. Source crops/atlas are never paths
-- selected by the renderer; opaque black alpha is deliberately neutral only in ADD.
local stems = { "Core", "Halo", "Wisps", "Dust", "Arrival", "Comet", "Trail", "Dissolve", "Ember" }
local archived = { Comet = true, Trail = true, Dissolve = true, Ember = true }   -- kept, not shipped: nothing draws them
for _, stem in ipairs(stems) do
    for _, size in ipairs({ 128, 256 }) do
        local folder = archived[stem] and REPO .. "assets/archive/addon-media/echoes/messenger/"
            or ROOT .. "media/echoes/messenger/"
        local path = folder .. "Messenger" .. stem .. "_" .. size .. ".tga"
        local file = assert(io.open(path, "rb")); local bytes = file:read("*a"); file:close()
        local w = bytes:byte(13) + bytes:byte(14) * 256
        local h = bytes:byte(15) + bytes:byte(16) * 256
        Check(bytes:byte(3) == 2 and bytes:byte(17) == 32 and w == size and h == size and #bytes == 18 + size * size * 4,
            "runtime TGA is uncompressed 32-bit POT art: " .. stem .. " " .. size)
    end
end
if failures > 0 then error(failures .. " failed of " .. checks) end
print("ECHOES MESSENGER ART TESTS PASSED (" .. checks .. " checks)")
