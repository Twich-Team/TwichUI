-- The production arbiter, art and shared motion on ordinary fake frames.
local watched, builds = {}, {}
local Methods = {}
local function Frame(parent)
    local f = setmetatable({ parent = parent, visible = true, alpha = 1, parts = {}, scripts = {}, width = 32, height = 32 },
        { __index = function(_, key) return Methods[key] or (key:match("^Set") and function() end) end })
    if parent then parent.parts[#parent.parts + 1] = f end
    return f
end
function Methods:SetScript(name, fn)
    self.scripts[name] = fn
    if name == "OnUpdate" then assert(not self.parent, "only the shared driver may tick") end
end
function Methods:GetFrameLevel() return 4 end
function Methods:GetWidth() return self.width end
function Methods:GetHeight() return self.height end
function Methods:GetEffectiveScale() return 1 end
function Methods:SetSize(w, h) self.width, self.height = w, h end
function Methods:SetAlpha(alpha) self.alpha = alpha end
function Methods:GetAlpha() return self.alpha end
function Methods:GetEffectiveAlpha() return self.alpha * (self.parent and self.parent:GetEffectiveAlpha() or 1) end
function Methods:IsShown() return self.visible end
function Methods:IsVisible() return self.visible and (not self.parent or self.parent:IsVisible()) end
function Methods:SetShown(on) if on then self:Show() else self:Hide() end end
function Methods:Show()
    if self.visible then return end
    self.visible = true
    if self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Methods:Hide()
    if not self.visible then return end
    self.visible = false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Methods:CreateTexture() return Frame(self) end
function Methods:CreateMaskTexture() return Frame(self) end
function Methods:AddMaskTexture(mask) self.mask = mask end
function Methods:SetPoint(point, relative, anchor, x, y)
    self.point, self.anchor, self.x, self.y = point, relative, x, y
end
function Methods:SetRotation(angle) self.angle = angle end
function Methods:SetTexture(path) self.texture = path end
function Methods:SetAllPoints(socket) self.anchor = socket end
function Methods:ClearAllPoints() self.anchor = nil end
function Methods:SetTexCoord(...) self.texcoord = { ... } end
function Methods:SetAtlas(atlas) self.atlas = atlas end
function Methods:CreateAnimationGroup() return Frame(self) end
function Methods:CreateAnimation() return Frame(self) end
function Methods:Play() self.playing = true end
function Methods:Pause() self.playing = false end
function Methods:Stop() self.playing = false end
wipe = function(t) for key in pairs(t) do t[key] = nil end end
CreateFrame = function(_, _, parent)
    local frame = Frame(parent)
    if parent then builds[#builds + 1] = frame end
    return frame
end

local delegated = setmetatable({}, { __mode = "k" })
TwichUI = { PATH = "", Look = { Motion = { Enabled = function() return true end } },
    DesignTheme = { Asset = function(path) return path end },
    ActionBarLibrary = { ProcOwned = function(button) return delegated[button] end },
    ActionButtons = { OnChange = function(fn) watched[#watched + 1] = fn end },
    Profiles = { Available = function() return true end, OnApply = function() end },
    Artwork = { ART = {} }, Perf = {}, Fault = function(_, errorText) error(errorText) end,
}
TwichUIDB = { ui = {} }
UnitClass = function() return "Mage", "MAGE" end
local function Load(path) assert(loadfile(ROOT .. path))() end
Load("design/Illumination.lua")
Load("glows/Styles.lua")
Load("experience/Config.lua")
Load("experience/Motion.lua")
Load("experience/Assets.lua")
Load("experience/Anchors.lua")
Load("experience/Effects.lua")
Load("experience/Recipes.lua")
Load("experience/Spellcraft.lua")
Load("actionbars/Config.lua")
Load("glows/Catalog.lua")
Load("glows/Config.lua")
Load("artwork/Catalog.lua")
Load("reminders/Config.lua")
Load("glows/IlluminatedMetal.lua")
Load("glows/MetalRibbon.lua")
Load("glows/LivingHighlights.lua")
Load("glows/Draw.lua")

local R = TwichUI
local D, X = R.BarGlowDraw, R.Experience
local function Button(owned)
    local button = Frame()
    button.twichSocket, button.icon = Frame(button), Frame(button)
    button.twichSocketKind, button.twichSocketWeight = "brass", "broad"
    button.twichSocketVariant, button.twichSignalCorner = "spellcraft-r3", true
    delegated[button] = owned
    return button
end
local function Style(look, motion)
    return { look = look, color = "ffffcc99", opacity = 100, size = 100, speed = 100, motion = motion or "moving", thickness = 2 }
end
local gold, blue, arcane = Style("living-metal"), Style("living-signal"), Style("living-arcane")
for _, choice in ipairs(R.GlowStyles.LIVING) do
    assert(R.ActionBars.Valid("proc", choice[1]))
    assert(R.BarGlows.STYLE_FIELDS.look(choice[1]))
    assert(R.Reminders.ValidGlow("look", choice[1]))
end
local G, BG, RM, A = R.GlowStyles, R.BarGlows, R.Reminders, R.ActionBars
assert(A.Get("all", "proc") == G.METAL)
assert(R.Reminders.ReadGlow({ look = "pixel" }).look == "pixel")
assert(R.Reminders.ReadGlow({ look = "living-signal" }).look == "living-signal")
assert(RM.ReadGlow({ enabled = true, spell = 123 }).look == G.METAL)
assert(not RM.ReadGlow({ enabled = false, spell = 123 }).on)
assert(RM.ReadGlow({ look = "proc", color = "ff123456", speed = 150 }).color == "ff123456")
assert(RM.ReadGlow({ look = G.METAL, opacity = 66, speed = 150, halo = 0, trail = 64 }).halo == 0)
local prior = TwichUIDB.ui
TwichUIDB.ui = {
    actionBars = { all = { procSpeed = 125 }, bar2 = { proc = "none" }, bar3 = { proc = "proc" }, bar4 = { proc = G.QUIET } },
    barGlows = { types = { lowStock = { enabled = false }, missingBuff = { look = "proc", color = "ff123456" } },
        spells = { ["proc:123"] = { color = "ff2873cf", opacity = 58, motion = "still" } } },
}
assert(A.Get("bar1", "proc") == G.METAL and A.Get("bar1", "procSpeed") == 125)
assert(A.Get("bar2", "proc") == "none" and A.Get("bar3", "proc") == "proc" and A.Get("bar4", "proc") == G.QUIET)
assert(BG.TypeField("lowStock", "look") == G.METAL and not BG.TypeEnabled("lowStock"))
assert(BG.Style("missingBuff").look == "proc" and BG.Style("missingBuff").color == "ff123456")
local spell = BG.Style("proc", "123")
assert(spell.look == G.METAL and spell.tint == "ff2873cf" and spell.opacity == 58 and spell.motion == "still")
assert(BG.Style("proc").color == G.METAL_COLOR and not BG.Style("proc").tint)
assert(A.Own("all", "proc") == nil and TwichUIDB.ui.barGlows.types.lowStock.look == nil, "implicit defaults need no writes")
TwichUIDB.ui = prior
BG.Invalidate("profile")

local b = Button(true)
D.Request("procs", b, gold)
local overlay = builds[1]
local raisedRim = overlay.highlight.highlight
assert(raisedRim.anchor == b.twichSocket and raisedRim.texture:match("/R3/brass_broad_bright$"))
assert(raisedRim:IsShown() and overlay.halo and overlay:IsShown())
assert(overlay.highlight.specular:IsShown() and overlay.highlight.specular.anchor == b.twichSocket)
assert(overlay.radiance:IsShown() and overlay.haloTarget > .5, "the active socket has a visible outer shoulder")
local reflection, mask = overlay.reflection, overlay.reflectionMask
assert(reflection:IsShown() and reflection.mask == mask and reflection.anchor == b.twichSocket)
assert(mask.texture:match("metal_reflection%.tga$") and mask.anchor == b.twichSocket)
local startX, startY = mask.x, mask.y
X.Motion.Advance(.21)
assert(reflection:IsShown() and (mask.x ~= startX or mask.y ~= startY), "arrival kindles along the bevel")
local visits, lastX, lastY = {}, mask.x, mask.y
local otherwise = b.icon.texture
for _ = 1, 90 do
    X.Motion.Advance(.035)
    assert(raisedRim:IsShown() and reflection:IsShown() and mask.anchor == b.twichSocket)
    local x, y = mask.x, mask.y
    if math.abs(x) > 12 and math.abs(y) < 4 then visits[x > 0 and "right" or "left"] = true end
    if math.abs(y) > 12 and math.abs(x) < 4 then visits[y > 0 and "top" or "bottom"] = true end
    assert((x - lastX)^2 + (y - lastY)^2 < 48, "the reflection advances without a corner or loop jump")
    lastX, lastY = x, y
end
assert(visits.top and visits.right and visits.bottom and visits.left and b.icon.texture == otherwise)
local started = X.Motion.stats.started
D.Request("procs", b, Style("living-metal"))
D.Refresh(b)
assert(X.Motion.stats.started == started and D.made == 1)
X.Motion.Advance(4)
local tuning = Style("living-metal")
tuning.halo, tuning.tint = 0, "ff54b0ff"
D.Request("procs", b, tuning)
assert(not overlay.halo:IsShown() and not overlay.radiance:IsShown() and raisedRim:IsShown())
local xBefore, yBefore = mask.x, mask.y
X.Motion.Advance(.2)
assert(reflection:IsShown() and (mask.x ~= xBefore or mask.y ~= yBefore), "the halo dial does not stop the metal reflection")
tuning.halo = 85
D.Request("procs", b, tuning)
assert(overlay.halo:IsShown() and overlay.highlight.specular:IsShown())
started = X.Motion.stats.started
tuning.halo, tuning.tint = 90, "ff5caaff"
D.Request("procs", b, tuning)
assert(X.Motion.stats.started == started, "live strength and tint do not restart the animation")
assert(raisedRim:IsShown() and raisedRim:GetAlpha() == 1 and select(2, X.Motion.Count()) == 1)

D.Request("barGlows", b, arcane)
D.Request("reminders", b, blue)
assert(D.WinnerOf(b) == "reminders" and overlay.marker:IsShown() and raisedRim.texture:match("_forged$"))
assert(not reflection:IsShown(), "other recipes keep their existing motion")
D.Release("reminders", b)
assert(D.WinnerOf(b) == "barGlows" and not overlay.marker:IsShown() and raisedRim:IsShown())
D.Release("barGlows", b)
assert(D.WinnerOf(b) == "procs" and raisedRim:IsShown())
D.Release("procs", b)
assert(not raisedRim:IsShown() and overlay:IsShown() and not reflection:IsShown())
X.Motion.Advance(.25)
assert(not overlay:IsShown() and X.Motion.Count() == 0)

D.Request("procs", b, gold)
D.Release("procs", b)
D.Request("procs", b, arcane)
X.Motion.Advance(.25)
assert(D.WinnerOf(b) == "procs" and raisedRim:IsShown() and overlay:IsShown(), "new activation cancels stale expiry")
b:SetAlpha(0)
D.FadeChanged(b)
assert(X.Motion.Count() == 0 and not overlay.halo:IsShown() and raisedRim:IsShown())
b:SetAlpha(1)
D.FadeChanged(b)
X.Motion.Advance(.25)
assert(select(2, X.Motion.Count()) == 1)
X.Set("reducedMotion", true)
assert(X.Motion.Count() == 0 and raisedRim:IsShown())
D.Release("procs", b)
assert(not overlay:IsShown(), "reduced motion expires immediately")
X.Set("reducedMotion", false)
D.Request("procs", b, Style("living-metal", "still"))
assert(raisedRim:IsShown() and not reflection:IsShown() and X.Motion.Count() == 0)
D.Request("procs", b, gold)
assert(reflection:IsShown())
for _, fn in ipairs(watched) do fn("content", { button = b }) end
assert(not D.WinnerOf(b) and not overlay:IsShown() and X.Motion.Count() == 0)

local active = {}
for i = 1, 12 do
    active[i] = Button(true)
    D.Request("reminders", active[i], gold)
end
X.Motion.Advance(.5)
assert(select(2, X.Motion.Count()) == X.Resolve().loops and X.Motion.stats.refused > 0)
for _, button in ipairs(active) do assert(D.IsShown(button), "decorative budget preserves every functional rim") end
D.Sync("reminders", {}, true)
assert(D.shown == 0 and X.Motion.Count() == 0)

local native = Button(nil)
D.Request("barGlows", native, blue)
assert(D.IsShown(native) and not builds[#builds - 1].highlight, "external bars use the legacy renderer")
delegated[native] = true
D.Refresh(native)
assert(builds[#builds - 1].highlight.highlight:IsShown(), "acquiring the proc renderer upgrades a live claim")
local unsupported = Button(false)
D.Request("procs", unsupported, gold)
assert(not D.IsShown(unsupported), "the external library retains responsibility for the proc")
local bare = Button(true)
bare.twichSocketKind, bare.twichSocketVariant = "none", nil
D.Request("procs", bare, gold)
assert(D.IsShown(bare), "owned buttons without metal use the native-looking fallback")
-- A live test borrows the real renderer without changing action state.
local events, locks, timers = {}, false, {}
function R:On(event, handler) events[event] = handler end
InCombatLockdown = function() return locks end
C_Timer = { NewTimer = function(_, fn)
    local timer = { fire = fn, Cancel = function(self) self.cancelled = true end }
    timers[#timers + 1] = timer
    return timer
end }
local testButton = Button(true)
local record = { id = "bar1.2", bar = "bar1", index = 2, button = testButton }
R.ActionButtons.live, R.ActionButtons.list = true, { record }
R.ActionButtons.Bar = function(bar) return bar == "bar1" and { record } or {} end
R.ActionButtons.Action = function() return { id = 123, spell = 123 } end
Load("glows/TestHighlight.lua")
local T, owner, ended = R.HighlightTest, {}, 0
assert(not T.Start(owner, gold, { spell = 999 }))
assert(T.Start(owner, gold, { bar = "bar1", spell = 123 }, function() ended = ended + 1 end))
assert(D.WinnerOf(testButton) == "highlightPreviewLive" and not D.HasOther("barGlows", testButton))
D.Request("procs", testButton, blue)
assert(D.WinnerOf(testButton) == "procs", "the genuine proc wins while the test is active")
D.Release("procs", testButton)
assert(D.WinnerOf(testButton) == "highlightPreviewLive")
timers[#timers].fire()
assert(not D.WinnerOf(testButton) and ended == 1)
assert(T.Start(owner, gold))
local firstTimer = timers[#timers]
assert(T.Start(owner, blue))
firstTimer.fire()
assert(D.WinnerOf(testButton) == "highlightPreviewLive", "expired callbacks cannot stop a newer test")
for _, fn in ipairs(watched) do fn("content", record) end
assert(not D.WinnerOf(testButton), "a rebound action drops the temporary claim")
assert(T.Start(owner, gold))
events.PLAYER_REGEN_DISABLED()
assert(not D.WinnerOf(testButton))
locks = true
assert(not T.Start(owner, gold))

-- The production ribbon also uses the same budget on real-button scratch claims.
D.ReleaseOwner("barGlows", true)
D.ReleaseOwner("procs", true)
local recipe = G.ByID[G.METAL]
local v2 = G.Scratch()
locks = false
assert(T.Start(owner, v2))
local activeOverlay
for _, part in ipairs(testButton.parts) do
    if part.ribbonLight then activeOverlay = part; break end
end
assert(activeOverlay and activeOverlay.highlight.highlight:IsShown())
local light = activeOverlay.ribbonLight
local function VisibleAlpha(a, b) return light[a]:GetAlpha() + light[b]:GetAlpha() end
local frame = light.frame
X.Motion.Advance(.2)
assert(light.frame ~= frame and VisibleAlpha(1, 2) > .75 and VisibleAlpha(3, 4) > .75, "the arrival lights both sheets")
X.Motion.Advance(.8)
frame = light.frame
X.Motion.Advance(.1)
local _, loops = X.Motion.Count()
assert(light.frame ~= frame and loops == 1, ("sustained atlas travel: frame %s to %s with %d loops"):format(frame, light.frame, loops))
local phase, starts = light.turn, X.Motion.stats.started
v2.speed, v2.halo, v2.trail = 50, 0, 50
T.Update(owner, v2)
assert(light.turn == phase and X.Motion.stats.started == starts, "tuning preserves the current phase")
assert(not activeOverlay.halo:IsShown() and VisibleAlpha(3, 4) > 0, "the wake remains visible without the halo")
X.Motion.Advance(.1)
local slow = (light.turn - phase) % 1
phase = light.turn
v2.speed, v2.trail = 150, 0
T.Update(owner, v2)
assert(VisibleAlpha(1, 2) > .70 and VisibleAlpha(3, 4) == 0, "zero trail keeps the moving ribbon")
assert(activeOverlay.highlight.highlight:IsShown(), "tuning leaves the underlying rim illuminated")
X.Motion.Advance(.1)
assert(math.abs((light.turn - phase) % 1 - 3 * slow) < .001 and X.Motion.stats.started == starts,
    "the live speed control changes the rate without restarting the track")

local ribbon = recipe.ribbon
local pose = { ribbonLight = {} }
local epsilon = .0001
local function Read(effect, p)
    local halo = effect(pose, p)
    return pose.ribbonLight.turn, pose.ribbonLight.gain, pose.ribbonLight.wake, halo
end
local approaching = Read(ribbon.Kindle, 1 - epsilon)
local exit, hot, soft, halo = Read(ribbon.Kindle, 1)
local entry, nextHot, nextSoft, nextHalo = Read(ribbon.Sustain, 0)
local departing = Read(ribbon.Sustain, epsilon)
assert(math.abs(exit - entry) < epsilon and math.abs(hot - nextHot) < epsilon
    and math.abs(soft - nextSoft) < epsilon and math.abs(halo - nextHalo) < epsilon)
local arrivalRate = (exit - approaching) / (ribbon.Arrival * epsilon)
local loopRate = (departing - entry) / (ribbon.Cycle * epsilon)
assert(math.abs(arrivalRate - loopRate) < .001, "arrival joins the loop at the same velocity")
exit, hot, soft, halo = Read(ribbon.Sustain, 1)
assert(math.abs(exit - entry - 2) < epsilon and math.abs(hot - nextHot) < epsilon
    and math.abs(soft - nextSoft) < epsilon and math.abs(halo - nextHalo) < epsilon, "loop joins are seamless")

X.Set("reducedMotion", true)
assert(VisibleAlpha(1, 2) == 0 and activeOverlay.highlight.highlight:IsShown() and X.Motion.Count() == 0)
X.Set("reducedMotion", false)
D.Request("procs", testButton, blue)
assert(VisibleAlpha(1, 2) == 0 and D.WinnerOf(testButton) == "procs")
D.Release("procs", testButton)
assert(VisibleAlpha(1, 2) > 0 and D.WinnerOf(testButton) == "highlightPreviewLive")
T.Stop(owner)
assert(VisibleAlpha(1, 2) == 0 and X.Motion.Count() == 0 and not activeOverlay:IsShown())

local simultaneous = {}
for i = 1, 12 do
    simultaneous[i] = Button(true)
    D.Request("procs", simultaneous[i], v2)
end
local animating = 0
for _, button in ipairs(simultaneous) do
    assert(D.IsShown(button), "the motion budget preserves every rim")
    for _, part in ipairs(button.parts) do
        if part.ribbonLight and part.ribbonLight[1] then animating = animating + 1 end
    end
end
assert(animating == X.Resolve().loops and X.Motion.Count() == animating, "starts and texture allocation respect the shared quota")
X.Motion.Advance(.8)
assert(select(2, X.Motion.Count()) == animating)
local one = simultaneous[1]
D.Request("barGlows", one, BG.Style("proc"))
D.Request("reminders", one, RM.ReadGlow({ opacity = 65 }))
assert(D.WinnerOf(one) == "reminders" and select(2, X.Motion.Count()) == animating)
D.Release("reminders", one)
assert(D.WinnerOf(one) == "barGlows" and select(2, X.Motion.Count()) == animating)
D.Release("barGlows", one)
assert(D.WinnerOf(one) == "procs" and select(2, X.Motion.Count()) == animating)
D.ReleaseOwner("procs", true)
assert(D.shown == 0 and X.Motion.Count() == 0)
print("PASSED Living Highlights: style validation, persistent material, ownership, reuse, effects budget, expiry and fallback")
