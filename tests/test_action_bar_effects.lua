-- Effects on TwichUI's action bars (actionbars/Effects.lua): the game's procs share the buttons' one glow with the
-- player's own reminders, a cooldown that ends is told from the global one, hidden values never decide anything, and
-- stopping leaves nothing behind. Drawing is a stand-in; how it looks is for the simulator and the game.
local checks = 0
local function Check(cond, msg)
  checks = checks + 1
  if not cond then error("FAILED: " .. msg, 2) end
end

local now, motion, events, sounds = 100, true, {}, 0
GetTime = function() return now end
issecretvalue = function(v) return v == "SECRET" end
issecrettable = function(v) return type(v) == "table" and v.hasSecretFields end
wipe = function(t) for k in pairs(t) do t[k] = nil end end
UnitClass = function() return "Mage", "MAGE" end
RAID_CLASS_COLORS = { MAGE = { r = 0, g = 0.5, b = 1 } }
PlaySoundFile = function() sounds = sounds + 1 end
local overlayed, cooldowns, charges = {}, {}, {}
C_SpellActivationOverlay = { IsSpellOverlayed = function(id) return overlayed[id] or false end }
C_ActionBar = {
  GetActionCooldown = function(slot) return cooldowns[slot] or { isActive = false, isEnabled = true, isOnGCD = false } end,
  GetActionCharges = function(slot) return charges[slot] end,
}

-- A frame that remembers its scripts, whether it shows and what plays.
local function Region()
  local r = { shown = true, scripts = {}, groups = {} }
  function r:Show() self.shown = true end
  function r:Hide() self.shown = false end
  function r:SetShown(on) self.shown = on end
  function r:IsShown() return self.shown end
  function r:IsVisible() return self.shown end
  function r:GetFrameLevel() return 1 end
  function r:GetParent() return self.parent end
  function r:GetAlpha() return 1 end
  function r:GetWidth() return 40 end
  function r:GetHeight() return 40 end
  function r:EnableMouse() end
  function r:SetScript(name, fn) self.scripts[name] = fn end
  function r:HookScript(name, fn) assert(not self.scripts[name], "hooked once") self.scripts[name] = fn end
  function r:Play() self.playing = true end
  function r:Stop() self.playing = false end
  function r:CreateTexture() return Region() end
  function r:CreateAnimation() return Region() end
  function r:CreateAnimationGroup() local g = Region() self.groups[#self.groups + 1] = g return g end
  return setmetatable(r, { __index = function(_, key) if key:find("^Set") or key == "ClearAllPoints" then return function() end end end })
end
local made = {}
CreateFrame = function() local f = Region() made[#made + 1] = f return f end

local records, byButton, changed = {}, {}, nil
local spells = { 10, 20, 10 }
for i, spell in ipairs(spells) do
  local button = Region()
  button.icon, button.cooldown = Region(), Region()
  button.cooldown.parent = button
  records[i] = { id = "bar1." .. i, bar = "bar1", button = button, held = spell, kind = "spell", spell = spell, slot = i }
  byButton[button] = records[i]
end
local R = { Perf = {}, PATH = "", Look = { Motion = { Enabled = function() return motion end } }, DesignTheme = { Asset = function(k) return k end } }
TwichUI = R
function R:On(event, fn) events[event] = fn end
function R:Off(event) events[event] = nil end
function R:ResolveSound(name) return name end
R.ActionButtons = { Each = function(fn) for _, record in ipairs(records) do fn(record) end end, Of = function(b) return byButton[b] end,
  Slot = function(record) return record.slot end, Action = function(record) return record.spell and { spell = record.spell, kind = record.kind } or nil end,
  DirectSpell = function(slot) for _, record in ipairs(records) do if record.slot == slot and record.kind == "spell" then return record.spell end end end,
  Bar = function() return records end, OnChange = function(fn) changed = fn end }
TwichUIDB = { ui = {} }
UIParent = { GetWidth = function() return 1920 end, GetHeight = function() return 1080 end }
assert(loadfile(ROOT .. "actionbars/Config.lua"))()
assert(loadfile(ROOT .. "glows/Draw.lua"))()
assert(loadfile(ROOT .. "design/Pieces.lua"))()
assert(loadfile(ROOT .. "experience/Config.lua"))()
assert(loadfile(ROOT .. "experience/Audio.lua"))()
local diamonds, rekindles, activeRekindles = {}, 0, {}
R.GameplayLook = { Art = function(parent, key)
  local t = Region()
  t.parent = parent
  function t:SetTexture(path) self.path = path end
  function t:SetSize(w, h) self.width, self.height = w, h end
  function t:SetPoint(a, frame, b, x, y) self.anchor, self.x, self.y = frame, x, y end
  function t:SetAlpha(alpha) self.alpha = alpha end
  t:SetTexture(key)
  diamonds[#diamonds + 1] = t
  return t
end }
R.Experience.Motion = { Cancel = function(owner) activeRekindles[owner] = nil end, Play = function(owner, _, spec)
  rekindles = rekindles + 1
  activeRekindles[owner] = spec
  return true
end }
assert(loadfile(ROOT .. "actionbars/ChargeEmbers.lua"))()
local lit = {}   -- what Effects.lua tells the Living Forge side (actionbars/Light.lua has its own test)
local cold = {}
R.ActionBarLight = { Cooling = function(record, on) cold[record.id] = on and true or false end, Proc = function() end, Press = function(record) lit[#lit + 1] = record.id end,
  Ready = function(record, _, charge) lit[#lit + 1] = charge and "charge" or record.id end }
assert(loadfile(ROOT .. "actionbars/Effects.lua"))()
local signals, clears, reserved = {}, {}, {}
R.Spellcraft = {
  Cue = function(record, trigger, busy)
    signals[#signals + 1] = record.id .. "." .. trigger
    reserved[record.id] = busy
  end,
  Clear = function(record) if record then clears[record.id] = true end end,
}
local swipes = {}
R.ActionBarLook = { Swipe = function(button, _, shared) swipes[#swipes + 1] = shared end, Quality = function() end }
local A, D, E = R.ActionBars, R.BarGlowDraw, R.ActionBarEffects
local one, two, three = records[1].button, records[2].button, records[3].button
two.chargeCooldown = Region()
two.chargeCooldown.parent = two
local function Beams() local n = 0 for _, f in ipairs(made) do if f.sweep and (f.sweep.playing or f.pulse.playing) and f.shown then n = n + 1 end end return n end
local function Still() for _, f in ipairs(made) do if f.sweep then f.sweep:Stop() f.pulse:Stop() f:Hide() end end end

-- procs
Check(next(events) == nil, "nothing is listened to before the bars run")
overlayed[20] = true
E.Start()
Check(D.WinnerOf(two) == "procs" and D.WinnerOf(one) == nil, "a proc already there shows at once")
A.Set("all", "procSound", "Bell")
clears["bar1.1"] = nil
events.SPELL_ACTIVATION_OVERLAY_GLOW_SHOW(10)
Check(D.WinnerOf(one) == "procs" and D.WinnerOf(three) == "procs" and sounds == 1, "every button with the spell lights, with one sound")
events.SPELL_ACTIVATION_OVERLAY_GLOW_SHOW("SECRET")
events.SPELL_ACTIVATION_OVERLAY_GLOW_SHOW(10)
Check(reserved["bar1.1"] and reserved["bar1.3"] and clears["bar1.1"], "proc claims its rim before a decorative cue")
Check(#signals == 2 and signals[1] == "bar1.1.proc" and signals[2] == "bar1.3.proc", "matching proc edges only")
events.SPELL_ACTIVATION_OVERLAY_GLOW_HIDE(20)
Check(D.WinnerOf(two) == nil, "it goes when the game says so")
events.SPELL_ACTIVATION_OVERLAY_GLOW_SHOW(20)
Check(sounds == 1, "sounds keep their distance")

-- owners
local mine = { look = "pixel", color = "ffff0000" }
D.Request("reminders", one, mine)
Check(D.WinnerOf(one) == "reminders", "the player's own reminder shows in its place")
events.SPELL_ACTIVATION_OVERLAY_GLOW_HIDE(10)
Check(D.WinnerOf(one) == "reminders" and D.WinnerOf(three) == nil, "a proc that ends leaves it")
events.SPELL_ACTIVATION_OVERLAY_GLOW_SHOW(10)
D.Release("reminders", one)
Check(D.WinnerOf(one) == "procs", "and the proc is there when the reminder lets go")

-- settings
A.Set("bar1", "proc", "ants")
Check(D.Owned("procs")[one].look == "ants", "a change shows on a proc already lit")
A.Set("bar1", "procTint", "class")
Check(D.Owned("procs")[one].color == "ff007fff", "in the class color")
A.Set("bar1", "proc", "none")
Check(D.WinnerOf(one) == nil, "or not at all")
A.Set("bar1", "proc", "proc")
Check(D.WinnerOf(one) == "procs", "and back")
motion = false
Check(E.Style(A.Values("bar1")).motion == "still", "reduced motion keeps the proc and stops it moving")
motion = true

-- what a button holds changes
records[1].spell = 30
changed("content", records[1])
Check(D.WinnerOf(one) == nil and D.WinnerOf(three) == "procs", "another spell on the button does not inherit the glow")

-- cooldowns
wipe(signals)
local function Tick() now = now + 0.1 events.SPELL_UPDATE_COOLDOWN() end
local function Active(gcd)
  return { isActive = true, isEnabled = true, isOnGCD = gcd, startTime = "SECRET", duration = "SECRET", hasSecretFields = true }
end
cooldowns[2] = Active(true)
Tick()
cooldowns[2] = nil
Tick()
Check(Beams() == 0 and #swipes == 1 and swipes[1] == true, "the global cooldown looks different and ends in silence")
Check(#signals == 0, "no GCD imbuement")
Check(cold["bar1.2"] == false, "the global cooldown never chills a border")
clears["bar1.2"] = nil
cooldowns[2] = Active(false)
Tick()
Check(cold["bar1.2"] == true, "its own cooldown does")
Check(clears["bar1.2"], "a new own cooldown releases any running rim wash")
cooldowns[2] = Active(true)
Tick()
Check(Beams() == 0 and swipes[#swipes] == true, "a covering global cooldown is not proof that an own cooldown ended")
cooldowns[2] = Active(false) Tick()
cooldowns[2] = nil Tick()
Check(Beams() == 1, "a confirmed inactive spell shows a real completion with its times hidden")
Still()
cooldowns[2] = Active(false)
Tick()
cooldowns[2] = nil
two.cooldown.scripts.OnCooldownDone(two.cooldown)
Check(Beams() == 1, "and when no event says so")
Tick()
Still()
Tick()
Check(Beams() == 0, "once")
for _, unresolved in ipairs({ "SECRET", Active("SECRET"), { isActive = false, isEnabled = false } }) do
  cooldowns[2] = Active(false) Tick()
  cooldowns[2] = unresolved Tick()
  cooldowns[2] = nil Tick()
  Check(Beams() == 0, "unknown and held cooldowns discard the pending completion")
end
two:Hide()
cooldowns[2] = Active(false) Tick()
cooldowns[2] = nil Tick()
Check(Beams() == 0, "nothing plays out of sight")
two:Show()
cooldowns[2] = Active(false) Tick()
two:Hide() Tick()
cooldowns[2] = nil
two:Show() Tick()
Check(Beams() == 0, "nor is it caught up on when the bar returns")
cooldowns[2] = Active(false) Tick()
changed("content", records[2])
cooldowns[2] = nil Tick()
Check(Beams() == 0, "a page turn is not a cooldown that ended")

Check(#signals == 2 and signals[1] == "bar1.2.ready" and signals[2] == signals[1],
  "one signal per verified own completion, none for hidden, restricted or paged actions")
wipe(signals)
wipe(clears)
two.scripts.OnHide(two)
Check(clears["bar1.2"], "hidden button clears live imbuement")
wipe(clears)
A.Notify("config", "bar1")
Check(clears["bar1.2"], "bar layout resets live imbuement")
-- Charge events and the native completion callback can describe the same increment.
local function Charges(current, maximum) charges[2] = { currentCharges = current, maxCharges = maximum }; events.SPELL_UPDATE_CHARGES() end
A.Set("all", "chargeEmbers", true)
Charges(1, 2)
Check(Beams() == 0 and #diamonds == 2 and diamonds[1].path:find("diamond_lit", 1, true)
  and diamonds[2].path:find("diamond_empty", 1, true), "the first readable count seeds one lit and one empty pip")
Charges(0, 2)
Check(diamonds[1].path:find("diamond_empty", 1, true) and rekindles == 0, "a spend extinguishes its own pip")
Charges(1, 2)
Check(diamonds[1].path:find("diamond_lit", 1, true) and lit[#lit] == "charge" and rekindles == 1
  and Beams() == 1, "one readable increment rekindles one pip and notifies ready feedback")
local cuesBefore = #lit
two.chargeCooldown.scripts.OnCooldownDone(two.chargeCooldown)
Check(#signals == 1 and signals[1] == "bar1.2.charge", "only one cue for a verified charge return")
Check(#lit == cuesBefore and rekindles == 1, "the duplicate sweep callback cannot announce the same increment")
Still()
Charges("SECRET", 2)
Check(not diamonds[1].parent:IsShown(), "unreadable counts hide the custom diamonds")
Charges(2, 2)
Check(Beams() == 0 and rekindles == 1 and #lit == cuesBefore, "restored readability cannot be mistaken for a charge return")
Charges(1, 2)
two.scripts.OnHide(two)
Charges(2, 2)
Check(Beams() == 0 and rekindles == 1, "the first observation after a hide is only a new baseline")
A.Set("all", "chargeEmbers", false)

-- Staged review uses the same sizes, dark settings and return pulse as gameplay.
local H = R.ActionBarCharges
local fixture, first = Region(), #diamonds + 1
Check(H.Pose(fixture, 2, 3, 28), "three smaller pips remain readable on a 28-unit button")
local firstPip, secondPip, lastPip = diamonds[first], diamonds[first + 1], diamonds[first + 2]
Check(firstPip.anchor == fixture and firstPip.width >= 6.5 and lastPip.x + lastPip.width <= 20,
    "the lower rim keeps room for the native numeral")
Check(H.Pose(fixture, 2, 3, 32) and firstPip.width > 7, "32-unit charge settings use the expanded shape")
Check(H.Pose(fixture, 1, 3, 40, 2) and firstPip.width >= 10 and secondPip.path:find("diamond_empty", 1, true),
    "depletion reveals only the spent pip's recess and can be compared at 40 units")
Check(H.Pose(fixture, 2, 3, 40, 1, .24), "the same return animation is sampled at peak without running a tween")
local staged = diamonds[first + 3]
Check(staged.x == secondPip.x and staged.alpha == 1 and staged:IsShown() and not activeRekindles[staged],
    "only the returned charge is brightly rekindled in the frozen pose")
Check(H.Pose(fixture, 2, 3, 40, 1) and activeRekindles[staged] and #diamonds == first + 3,
    "replaying uses the same pip and restarts its shared motion")
R.Experience.Set("reducedMotion", true)
Check(not activeRekindles[staged] and not staged:IsShown() and H.Visible(fixture),
    "a motion preference change stops the cue and keeps the readable state")
H.Pose(fixture, 2, 3, 40, 1, .24)
Check(not staged:IsShown(), "the staged return also honors reduced motion")
R.Experience.Set("reducedMotion", false)
Check(not H.Pose(fixture, 4, 5, 40) and not H.Visible(fixture), "high charge counts use native text without partial pips")
Check(not H.Pose(fixture, 3, 4, 28) and not H.Visible(fixture), "a dense compact button yields to native text")
Check(not H.Pose(fixture, 1, 2, 40, nil, nil, { keyCorner = "BOTTOMLEFT" }),
    "custom lower keybinds have priority over decorative pips")
H.Clear(fixture)

-- A wand shot marks a spell as cooling down and calls it its own: only a spell you cast is announced.
Still()
local function Cast(spell, unit) events.UNIT_SPELLCAST_SUCCEEDED(unit or "player", "guid", spell) end
local function Run() cooldowns[2] = Active(false) Tick() cooldowns[2] = nil Tick() end
Cast(5019)
Run()
Check(Beams() == 0, "a wand shot ends in silence on a spell you did not cast")
Cast(20, "party1")
Run()
Check(Beams() == 0, "nor does another unit's cast count")
Cast(20)
Run()
Check(Beams() == 1, "your own cast announces its cooldown's end")
Still()
Run()
Check(Beams() == 0, "once: the next wand shot is silent again")
Cast(20)
cooldowns[2] = Active(false) Tick()
cooldowns[2] = Active(true) Tick()
Check(Beams() == 0, "covered by the global cooldown, it waits")
cooldowns[2] = nil Tick()
Check(Beams() == 1, "and shows when that ends")
Still()
Cast("SECRET")
Run()
Check(Beams() == 1, "with casts hidden a completion still shows")
Still()

-- presses
wipe(signals)
one.scripts.PostClick(one, "LeftButton", true)
Check(#signals == 0, "press is never an Imbuement trigger")
Check(one.icon.groups[1].playing, "a press moves the picture")
one.icon.groups[1]:Stop()
A.Set("all", "press", "none")
one.scripts.PostClick(one, "LeftButton", true)
Check(not one.icon.groups[1].playing, "unless the player does not want it")

-- stopping
E.Stop()
Check(next(events) == nil and next(D.Owned("procs")) == nil and E.Snapshot().lit == 0, "stopping lets go of everything")
one.scripts.PostClick(one, "LeftButton", true)
E.Start()
Check(D.WinnerOf(two) == "procs", "and it starts again, hooking nothing twice")

-- The trims (actionbars/Look.lua): the metal is the button's edge, so at spacing 0 neighbours touch at any size.
local kept = { R.DesignTheme, R.DesignComponents }
local ppu = 1.2
R.DesignTheme = { New = function() return {} end, PixelsPerUnit = function() return ppu end, Asset = function(key) return key end,
  SnapLength = function(value, per) return math.floor(value * per + 0.5) / per end }
R.DesignTheme.Font, R.DesignTheme.Tokens = function() return "face" end, { typography = { gameplayValue = { font = "x", size = 13 } } }
R.DesignComponents = { SquareArt = function() end }
assert(loadfile(ROOT .. "design/Illumination.lua"))()
local function Look(size, trim, edge, keyEdge)
  local v = { frame = trim, size = size, zoom = 8, hover = "soft", font = "default", outline = edge }
  for _, label in ipairs({ "key", "count", "name" }) do
    v[label .. "Size"], v[label .. "Corner"], v[label .. "Color"], v[label .. "X"], v[label .. "Y"] = 100, "TOP", "ffffffff", 0, 0
    v[label .. "Font"], v[label .. "Outline"] = "bar", "bar"
  end
  v.keyOutline = keyEdge or "bar"
  return v
end
R.GameplayLook = { Art = function(_, key, layer)
  local t = Region()
  t.key, t.layer = key, layer
  function t:SetAllPoints(anchor) self.anchor = anchor end
  return t
end }
assert(loadfile(ROOT .. "actionbars/Look.lua"))()
local function Trimmed(left, size, trim, variant, weight)
  local function Texture()
    local t = { SetShown = function() end, SetAllPoints = function() end }
    function t:ClearAllPoints() self.at = {} end
    function t:SetPoint(point, _, _, x) self.at[point] = x end
    function t:SetTexCoord(...) self.cut = { ... } end
    function t:SetTexture(path) self.path = path end
    return t
  end
  local frame = { icon = Texture(), twichBed = Texture(), twichSocket = Texture() }
  function frame:GetLeft() return left end function frame:GetRight() return left + size end
  function frame:GetBottom() return 10.3 end function frame:GetTop() return 10.3 + size end
  local v = Look(size, trim, "OUTLINE")
  v.trimWeight = weight
  R.ActionBarLook.Fit(frame, v, variant)
  return left + frame.twichSocket.at.BOTTOMLEFT, left + size + frame.twichSocket.at.TOPRIGHT, frame.twichSocket.cut, frame
end
for _, trim in ipairs({ "iron", "brass", "minimal" }) do
  for size = 24, 64 do
    local gaps, last, cut = 0, nil, nil
    for n = 0, 11 do
      local from, to, shown = Trimmed(100.37 + n * size, size, trim)
      if last and math.abs(from - last) > 0.001 then gaps = gaps + 1 end
      last, cut = to, shown
    end
    if gaps > 0 or cut[1] ~= 2 / 64 or cut[2] ~= 62 / 64 then Check(false, trim .. " leaves a gap at size " .. size) end
  end
end
Check(true, "no trim leaves a gap at spacing 0")
local left, right, cut, candidate = Trimmed(100.37, 40, "minimal", "spellcraft")
local originalLeft, originalRight, _, original = Trimmed(100.37, 40, "minimal")
Check(candidate.twichSocket.path == "Light/Spellcraft/minimal_slim_neutral" and candidate.twichSocketVariant == "spellcraft",
  "the shared fit explicitly selects candidate art")
Check(left == originalLeft and right == originalRight and cut[1] == 2 / 64 and cut[2] == 62 / 64,
  "candidate art uses the same socket extent and crop")
Check(candidate.icon.at.TOPLEFT < original.icon.at.TOPLEFT and candidate.twichBed.at.TOPLEFT >= 40 * 2.6 / 60,
  "the thinner candidate fits more icon art while the bed stays behind its chamfer")
local refinedLeft, refinedRight, refinedCut, refined = Trimmed(100.37, 40, "minimal", "spellcraft-refined")
Check(refined.twichSocket.path == "Light/Spellcraft/Refined/minimal_slim_neutral", "the refined rim is resolved through the shared registry")
Check(refinedLeft == left and refinedRight == right and refinedCut[1] == cut[1] and refinedCut[2] == cut[2]
    and refined.icon.at.TOPLEFT == candidate.icon.at.TOPLEFT, "refined art preserves the rim crop and icon inset")
local contact = refined.twichContactShadow
Check(contact and contact.shown and contact.anchor == refined.icon and contact.layer == "ARTWORK",
  "the shadow follows the icon between its face and the upper layers")
refined.cooldown = setmetatable({}, { __index = function() error("socket restyle touched the cooldown widget") end })
R.ActionBarLook.FitSocket(refined, Look(40, "minimal", "OUTLINE"), "spellcraft")
Check(not contact.shown and refined.twichSocket.path == candidate.twichSocket.path, "the previous art restores without resetting cooldown")
R.ActionBarLook.FitSocket(refined, Look(40, "minimal", "OUTLINE"), "spellcraft-refined")
Check(refined.twichContactShadow == contact and contact.shown, "reapplying the refined art reuses its single shadow")
R.ActionBarLook.FitSocket(refined, Look(40, "minimal", "OUTLINE"), "spellcraft-r3")
Check(not contact.shown and refined.twichSocket.path == "Light/Spellcraft/R3/minimal_slim_neutral",
  "R3 uses its own metal lip while retaining the existing cooldown widget")
local wideLeft, wideRight, wideUV, wide = Trimmed(100.37, 40, "iron", "spellcraft-refined", "broad")
local r3Left, r3Right, r3UV, r3 = Trimmed(100.37, 40, "iron", "spellcraft-r3", "broad")
Check(r3Left == wideLeft and r3Right == wideRight and r3UV[1] == wideUV[1] and r3UV[2] == wideUV[2],
  "R3 leaves the outside fit and native swipe crop where they were")
Check(r3.icon.at.TOPLEFT == 4 / ppu and r3.icon.at.TOPLEFT < wide.icon.at.TOPLEFT,
  "the icon begins just below the contracted R3 metal lip at the actual snapped size")
Check(r3.twichBed.at.TOPLEFT >= math.ceil(48 * 2.6 / 60) / ppu and not r3.twichContactShadow,
  "R3 keeps the icon bed inside the miter without a second shadow")
R.ActionBarLook.Fit(candidate, Look(40, "minimal", "OUTLINE"))
Check(candidate.twichSocketVariant == nil and candidate.icon.at.TOPLEFT == original.icon.at.TOPLEFT,
  "omitting the variant restores the original geometry")
-- Outline, shadow, both or neither, for the whole bar and for one label.
local function Edge(edge, keyEdge)
  local key, count = R.ActionBarLook.Text(Look(40, "iron", edge, keyEdge))
  return key.font.flags, key.shadow, count.font.flags, count.shadow
end
local flags, far, countFlags, countFar = Edge("OUTLINE")
Check(flags == "OUTLINE" and far == 1, "the usual outline is as it was")
flags, far = Edge("SHADOW")
Check(flags == "" and far > 1, "a shadow in place of the outline, wide enough to see")
flags, far = Edge("OUTLINESHADOW")
Check(flags == "OUTLINE" and far > 1, "both")
flags, far = Edge("NONE")
Check(flags == "" and far == 0, "none is none")
flags, far, countFlags, countFar = Edge("THICKOUTLINE", "SHADOW")
Check(flags == "" and far > 1 and countFlags == "THICKOUTLINE" and countFar == 1, "one label can have its own")
R.DesignTheme, R.DesignComponents = unpack(kept)
print("test_action_bar_effects: " .. checks .. " checks PASSED")
