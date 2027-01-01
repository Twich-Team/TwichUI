-- TwichUI key bindings (bindings/): what may be saved, what a key is turned into, what is reported as impossible, and
-- that nothing is bound in combat or before quick bind is saved. Frames and the client are stand-ins; whether a press
-- casts needs the game.
local checks = 0
local function Check(cond, msg)
  checks = checks + 1
  if not cond then error("FAILED: " .. msg, 2) end
end

local combat = false
InCombatLockdown = function() return combat end
issecretvalue = function() return false end
IsShiftKeyDown, IsControlKeyDown, IsAltKeyDown = function() return false end, function() return false end, function() return false end
UnitClass = function() return "Priest", "PRIEST" end
UnitName = function() return "Tester" end
GetRealmName = function() return "Realm" end
wipe = function(t) for k in pairs(t) do t[k] = nil end end
TwichUIDB = { ui = {} }
local R = { Fault = function(_, e) error(e) end, Print = function() end }
TwichUI = R
local events = {}
function R:On(event, fn) events[event] = fn end
function R:Off(event) events[event] = nil end
local function Load(file) assert(loadfile(ROOT .. "bindings/" .. file))() end
Load("Config.lua")
Load("Compile.lua")
local Bind, C = R.Bindings, R.BindingCompiler

Check(Bind.Key("shift-ctrl-f") == "CTRL-SHIFT-F", "modifiers in the game's order")
Check(Bind.Key("BUTTON1") == nil and Bind.Key("SHIFT-BUTTON1") == "SHIFT-BUTTON1", "bare mouse buttons stay the game's")
Check(Bind.Key("ESCAPE") == nil and Bind.Key("LSHIFT") == nil and Bind.Key("-") == "-", "keys that can't be bound")
Check(Bind.Clean({ kind = "script", value = 1 }) == nil, "a closed vocabulary")
local clean = Bind.Clean({ kind = "spell", value = 139, name = "Renew] /quit;\n[", targets = { "target", "target", "boss1" }, form = 99 })
Check(clean.name == "Renew /quit" and #clean.targets == 1 and clean.form == nil, "names can't add clauses or lines")

local function Put(one) return assert(Bind.Put(one)) end
local a = Put({ kind = "spell", value = 139, name = "Renew", key = "SHIFT-F", targets = { "mouseover", "player" }, react = "help", life = "alive" })
local b = Put({ kind = "spell", value = 585, name = "Smite", key = "SHIFT-F", targets = { "target" }, react = "harm" })
local keys, problems = C.Keys(Bind.List(), Bind.Me())
Check(#keys == 1 and keys[1].macrotext == "/cast [@mouseover,help,nodead] Renew; [@target,harm] Smite; [@player] Renew"
    and not problems[b], "priorities become clauses, and one binding's Self step doesn't hide the next")
Bind.Move(b, -1)
keys = C.Keys(Bind.List(), Bind.Me())
Check(keys[1].macrotext == "/cast [@target,harm] Smite; [@mouseover,help,nodead] Renew; [@player] Renew", "order decides")
Check(Bind.Undo() and Bind.List()[1].id == a, "the move is taken back")
Put({ id = a, kind = "spell", value = 139, name = "Renew", key = "F", rank = "Rank 2", form = 0, combat = "in", load = { class = "DRUID" } })
keys = C.Keys(Bind.List(), Bind.Me())
Check(#keys == 1 and keys[1].macrotext == "/cast [@target,harm] Smite", "another class's binding doesn't load")
Put({ id = a, kind = "spell", value = 139, name = "Renew", key = "F", rank = "Rank 2", form = 0, combat = "in" })
keys = C.Keys(Bind.List(), Bind.Me())
Check(keys[1].macrotext == "/cast [form:0,combat] Renew(Rank 2)", "a rank and conditions")
local i = Put({ kind = "item", value = 2455, name = "Potion", key = "F" })
keys = C.Keys(Bind.List(), Bind.Me())
Check(keys[1].macrotext == "/cast [form:0,combat] Renew(Rank 2); Potion", "a fallback after a condition")

-- a target that may be missing has to be there before the next one is passed over
local function Line(kind, targets, react)
    local one = Bind.Clean({ kind = kind, value = 17, name = "Shield", key = "Q", targets = targets, react = react })
    one.id = 1
    return C.Keys({ one }, Bind.Me())[1].macrotext
end
Check(Line("spell", { "target", "player" }) == "/cast [@target,exists] Shield; [@player] Shield", "target, then myself")
Check(Line("item", { "target", "player" }) == "/use [@target,exists] Shield; [@player] Shield", "items too")
Check(Line("spell", { "mouseover", "focus", "targettarget", "target", "player" }) == "/cast [@mouseover,exists] Shield; "
    .. "[@focus,exists] Shield; [@targettarget,exists] Shield; [@target,exists] Shield; [@player] Shield", "each in turn")
Check(Line("spell", { "target" }) == "/cast [@target] Shield", "a lone target stays the usual target")
C_Spell = { IsSpellHelpful = function() return true end, IsSpellHarmful = function() return false end }
Check(Line("spell", { "target", "player" }) == "/cast [@target,help] Shield; [@player] Shield", "a heal passes an enemy by")
Check(Line("spell", { "target", "player" }, "harm") == "/cast [@target,harm] Shield; [@player] Shield", "what was chosen wins")
C_Spell.IsSpellHarmful = function() return true end
Check(Line("spell", { "target", "player" }) == "/cast [@target,exists] Shield; [@player] Shield", "a spell that goes both ways")
C_Spell = nil

-- on a shared key the one before must not swallow the press
local function Shared(...)
    local list = {}
    for i, one in ipairs({ ... }) do
        one = Bind.Clean(one) one.id = i list[i] = one
    end
    return C.Keys(list, Bind.Me())
end
local shield = { kind = "spell", value = 17, name = "Shield", key = "Q", targets = { "target" } }
local mine = { kind = "spell", value = 139, name = "Renew", key = "Q", targets = { "player" } }
Check(Shared(shield, mine)[1].macrotext == "/cast [@target,exists] Shield; [@player] Renew", "the next binding is reached")
shield.combat = "in"
Check(Shared(shield, mine)[1].macrotext == "/cast [@target,exists,combat] Shield; [@player] Renew", "with a condition too")
Check(Line("spell", { "player", "target" }) == "/cast [@player] Shield", "nothing is written after myself")

-- one key, two spells, told apart by who the target is, with no target list chosen
local dispel = { kind = "spell", value = 527, name = "Dispel Magic", key = "BUTTON3", react = "help", life = "alive" }
local raise = { kind = "spell", value = 2006, name = "Resurrection", key = "BUTTON3", react = "help", life = "dead" }
local both, clash = Shared(dispel, raise)
Check(both[1].macrotext == "/cast [help,nodead] Dispel Magic; [help,dead] Resurrection" and not next(clash), "alive and dead share a key")
dispel.life = nil
both, clash = Shared(dispel, raise)
Check(both[1].macrotext == "/cast [help,dead] Resurrection; [help] Dispel Magic" and not next(clash), "the narrower one first")
both, clash = Shared(dispel, { kind = "spell", value = 528, name = "Cure", key = "BUTTON3", react = "help" })
Check(both[1].macrotext == "/cast [help] Dispel Magic" and clash[2][1]:find("Never happens"), "a real clash is still reported")

-- the same pair with a target list ending in Self, whether or not Dispel says Alive
dispel.targets, raise.targets = { "mouseover", "target", "player" }, { "mouseover", "target", "player" }
both, clash = Shared(dispel, raise)
Check(not next(clash) and both[1].macrotext == "/cast [@mouseover,help,dead] Resurrection; [@mouseover,help] Dispel Magic; "
    .. "[@target,help,dead] Resurrection; [@target,help] Dispel Magic; [@player] Dispel Magic", "merged target by target")
dispel.life = "alive"
both, clash = Shared(dispel, raise)
Check(not next(clash) and both[1].macrotext == "/cast [@mouseover,help,nodead] Dispel Magic; [@mouseover,help,dead] Resurrection; "
    .. "[@target,help,nodead] Dispel Magic; [@target,help,dead] Resurrection; [@player] Dispel Magic", "alive and dead on each target")

-- a wand keeps shooting only at your target, so a pointed-at enemy is targeted first
local wand = { kind = "spell", value = 5019, name = "Shoot", key = "V", targets = { "mouseover", "target" }, react = "harm" }
Check(Shared(wand)[1].macrotext == "/target [@mouseover,harm,nodead]\n/cast [@mouseover,harm] !Shoot; [@target,harm] !Shoot",
    "mouseover shooting targets the enemy and stays on")
wand.targets = { "target", "mouseover" }
Check(Shared(wand)[1].macrotext == "/target [@target,harm,nodead][@mouseover,harm,nodead]\n/cast [@target,harm] !Shoot; "
    .. "[@mouseover,harm] !Shoot", "target-first keeps a target you already have")
wand.targets = { "target" }
Check(Shared(wand)[1].macrotext == "/cast [@target,harm] !Shoot", "on your target it only stays on")

-- the game allows 255 characters: a long name with every target still fits
local long = { kind = "spell", value = 1, name = "Greater Blessing of Sanctuary", rank = "Rank 2", key = "Q",
    targets = { "mouseover", "focus", "targettarget", "target", "player" } }
local packed = Shared(long)[1].macrotext
Check(#packed <= 255 and packed == "/cast [@mouseover,exists][@focus,exists][@targettarget,exists][@target,exists][@player] "
    .. "Greater Blessing of Sanctuary(Rank 2)", "conditions share one name when they must")
long.name = ("x"):rep(80)
long.targets = { "mouseover", "focus", "targettarget", "target" }
long.targets[5] = "player"
long.form, long.stealth, long.combat = 1, true, "out"
local none, why = Shared(long)
Check(#none == 0 and why[1][1]:find("Too much"), "what can't fit leaves the key alone")
C_Spell = nil

---------------------------------------------------------------------------
-- Engine and click-casting
---------------------------------------------------------------------------
local bound, made = {}, {}
UIParent = {}
CreateFrame = function(_, name)
  local f = { attributes = {}, name = name }
  function f:SetAttribute(k, v) self.attributes[k] = v end
  function f:GetAttribute(k) return self.attributes[k] end
  function f:GetName() return self.name end
  function f:RegisterForClicks() end
  function f:IsProtected() return true end
  if name then made[name] = f end
  return f
end
ClearOverrideBindings = function() bound = {} end
SetOverrideBindingClick = function(_, priority, key, name) Check(priority, "wins over the bars' keys") bound[key] = name end
C_AddOns = { IsAddOnLoaded = function() return false end }
Load("Engine.lua")
Load("Clicks.lua")
events.PLAYER_LOGIN()
Check(bound.F and bound["SHIFT-F"] and R.BindingEngine.status == "active", "keys are given")
local frame = CreateFrame("Button", "Unit")
frame:SetAttribute("type2", "togglemenu")
Put({ kind = "spell", value = 139, name = "Renew", key = "SHIFT-BUTTON2", targets = { "mouseover" }, react = "help" })
Check(R.BindingClicks.Register(frame), "a frame registers")
Check(frame.attributes["shift-macrotext2"] == "/cast [@mouseover,help] Renew" and frame.attributes.type2 == "togglemenu", "its clicks cast")
R.BindingClicks.Unregister(frame)
Check(frame.attributes["shift-type2"] == nil and frame.attributes.type2 == "togglemenu", "and are given back")
-- the contract for unit frames (2.8): nothing in combat, others' writes are kept, a later frame gets what is current
combat = true
Check(not R.BindingClicks.Register(frame), "no registering in combat")
combat = false
R.BindingClicks.Register(frame)
combat = true
Check(not R.BindingClicks.Unregister(frame), "nor taking back")
combat = false
frame:SetAttribute("shift-macrotext2", "theirs")
R.BindingClicks.Unregister(frame)
Check(frame.attributes["shift-macrotext2"] == "theirs" and frame.attributes["shift-type2"] == nil,
    "what another add-on wrote over ours stays")
frame:SetAttribute("shift-macrotext2", nil)
Check(not R.BindingClicks.Register({}), "only a protected unit button")
combat = true
local before = bound
Put({ kind = "spell", value = 17, name = "Shield", key = "G" })
Check(bound == before and not bound.G and R.BindingEngine.status == "waiting", "nothing changes in combat")
combat = false
events.PLAYER_REGEN_ENABLED()
Check(bound.G, "it applies afterwards")
-- what TwichUI's bars ask: which key casts what a button holds, and whether a slot's own key still reaches it
local E = R.BindingEngine
Check(E.KeyFor({ kind = "spell", spell = 17, name = "Shield" }) == "G", "a spell's key")
Check(E.KeyFor({ kind = "spell", spell = 592, name = "Shield" }) == "G", "for any rank, as the highest is cast")
Check(not E.KeyFor({ kind = "spell", spell = 5, name = "Nothing" }) and not E.KeyFor({ kind = "macro", spell = 17, name = "Shield", text = "Mine" }),
    "nothing for another spell, or for a macro that only looks like it")
Check(E.KeyFor({ kind = "item", item = 2455 }) == "F" and E.Takes("G") and not E.Takes("CTRL-G"), "an item's key; a key is taken as it is bound")
C_Spell = { GetSpellSubtext = function(id) return id == 17 and "Rank 1" or "Rank 2" end }
Put({ kind = "spell", value = 17, name = "Barrier", rank = "Rank 1", key = "CTRL-G" })
Put({ kind = "macro", value = "Mine", key = "ALT-G" })
Check(E.KeyFor({ kind = "spell", spell = 17, name = "Barrier" }) == "G" and not E.KeyFor({ kind = "spell", spell = 18, name = "Barrier" }),
    "a chosen rank is that rank only")
Check(E.KeyFor({ kind = "macro", text = "Mine" }) == "ALT-G", "a macro by its name")
C_Spell = nil
combat = true
Bind.Delete(Bind.List()[#Bind.List()].id)
Check(E.KeyFor({ kind = "macro", text = "Mine" }) == "ALT-G", "in combat it says what the keys still do")
combat = false
events.PLAYER_REGEN_ENABLED()
Check(not E.KeyFor({ kind = "macro", text = "Mine" }), "and then what they do now")
Bind.SetFlag("off", true)
Check(next(bound) == nil, "off gives every key back")
Check(not E.KeyFor({ kind = "spell", spell = 17, name = "Shield" }) and not E.Takes("G"), "and the bars show none")

---------------------------------------------------------------------------
-- Groups, unknown spells, sharing and bad imports
---------------------------------------------------------------------------
Bind.SetFlag("off", false)
for _, one in ipairs(Bind.List()) do Bind.Delete(one.id) end
Put({ kind = "spell", value = 139, name = "Renew", key = "F", group = "Healing" })
Check(bound.F, "bound")
Bind.SetGroup("Healing", false)
Check(not bound.F and Bind.List()[1].off == nil, "a group gives its keys back and keeps its bindings")
Bind.SetGroup("Healing", true)
Check(bound.F, "and takes them again")
C_SpellBook = { IsSpellKnown = function(id) return id == 139 end }
Check(E.Missing(Bind.List()[1]) == nil, "a learned spell")
Check(E.Missing({ kind = "spell", value = 999, name = "Nope" }) == "You haven't learned this spell.", "an unlearned one is said")

Load("Share.lua")
local SH = R.BindingShare
Put({ kind = "text", value = "/run print(1)", key = "G" })
Put({ kind = "macro", value = "Mine", key = "H" })
Put({ kind = "spell", value = 17, name = "Shield", key = "J", private = true })
Put({ kind = "spell", value = 18, name = "Own", key = "K", load = { character = "Tester - Realm" } })
local sent = SH.export()
Check(SH.count() == 1 and #sent.list == 1 and sent.list[1].value == 139 and sent.list[1].id == nil,
  "only spells and items, never macros, private or one character's")
Check(SH.clean({ list = { { kind = "text", value = "/run x", key = "F" } } }) == nil, "a macro from someone is refused")
Check(SH.clean({ list = { { kind = "spell", value = "Renew", key = "F" } } }) == nil and SH.clean({ list = {} }) == nil
  and SH.clean("x") == nil and SH.clean({ list = { { kind = "spell", value = 1 } } }) == nil, "malformed imports")
local clean = SH.clean({ list = { sent.list[1],
  { kind = "spell", value = 585, name = "Smite", key = "F" },
  { kind = "item", value = 2455, name = "Potion", key = "SHIFT-P" } } })
GetBindingAction = function() return "" end
local rows, same = SH.review(clean)
Check(same == 1 and #rows == 2 and rows[1].new == "added, turned off" and rows[1].old:find("Renew"), "conflicts are shown first")
local count = #Bind.List()
local records = SH.apply(clean, SH.plan(clean))
local list = Bind.List()
Check(#list == count + 2 and list[count + 1].off and not list[count + 2].off and list[1].value == 139, "added, nothing replaced")
Check(E.keys.F.macrotext == "/cast Renew", "your key still does what it did")
Check(SH.restore(records) == 2 and #Bind.List() == count, "undo takes back exactly what came")

---------------------------------------------------------------------------
-- Radial menu
---------------------------------------------------------------------------
local wrapped
SecureHandlerSetFrameRef = function(button, name, frame) button.refs = { [name] = frame } end
SecureHandlerWrapScript = function(_, _, _, body) wrapped = body end
R.DesignTheme = { New = function() return {} end }
local function Stub()
  local f = {}
  setmetatable(f, { __index = function() return function() return f end end })
  return f
end
R.DesignComponents = { Text = Stub, Frame = Stub, Icon = Stub, Art = Stub }
R.Icons = { Path = function() return "icon" end }
local made0 = CreateFrame
CreateFrame = function(kind, name, ...)
  local f = made0(kind, name, ...)
  setmetatable(f, { __index = function() return function() end end })
  return f
end
Load("../radial/Radial.lua")
local M = R.Radial
events.PLAYER_LOGIN()
Check(M.status == "off" and not made.TwichUIRadialKey, "nothing is made until it is turned on")
Check(M.Pick(0.5, 0.9, 4, 340, 34) == 1 and M.Pick(0.9, 0.5, 4, 340, 34) == 2 and M.Pick(0.5, 0.1, 4, 340, 34) == 3
  and M.Pick(0.1, 0.5, 4, 340, 34) == 4, "up, right, down, left")
Check(M.Pick(0.5, 0.52, 4, 340, 34) == nil and M.Pick(nil, nil, 4, 340, 34) == nil, "the middle and outside cancel")
M.SetOn(true)
Check(M.status == "empty", "nothing is chosen for the player")
M.SetSlot(3, { kind = "spell", value = 139, name = "Renew" })
M.SetSlot(5, { kind = "item", value = 2455, name = "Potion" })
Check(M.SetSlot(9, { kind = "spell", value = 1 }) == false and M.Get().slots[1] == nil, "eight places")
M.SetSlot(6, { kind = "text", value = "/run x" })
Check(M.Get().slots[6] == nil, "no macro text on the ring")
M.SetKey("F")
Check(M.status == "taken", "a binding keeps its key")
M.SetKey("CTRL-G")
local ringFrame = made.TwichUIRadialRing
Check(M.status == "ready" and bound["CTRL-G"] == "TwichUIRadialKey" and ringFrame.attributes.count == 2, "two choices")
Check(ringFrame.attributes.text1 == "/cast Renew" and ringFrame.attributes.text2 == "/use Potion", "each uses its own")
combat = true
M.SetSlot(3, nil)
Check(M.status == "waiting" and ringFrame.attributes.count == 2, "the ring waits for combat to end")
combat = false
events.PLAYER_REGEN_ENABLED()
Check(ringFrame.attributes.count == 1, "then changes")

-- the restricted snippet agrees with the drawing
local ran = assert(loadstring("local self, down = ... " .. wrapped))
for n = 1, 8 do
  for i = 1, n do
    local dx, dy = M.Point(i, n, 110)
    local attributes = {}
    local ring = { ClearAllPoints = function() end, SetPoint = function() end, Show = function() end, Hide = function() end,
      IsShown = function() return true end, GetMousePosition = function() return 0.5 + dx / 340, 0.5 + dy / 340 end,
      GetAttribute = function(_, k) return ({ count = n, size = 340, dead = 34, ["text" .. i] = "slot " .. i })[k] end }
    ran({ GetFrameRef = function() return ring end, SetAttribute = function(_, k, v) attributes[k] = v end }, false)
    Check(attributes.macrotext == "slot " .. i, "the pointer on place " .. i .. " of " .. n)
  end
end
M.SetOn(false)
Check(M.status == "off" and not bound["CTRL-G"], "off gives the key back")

---------------------------------------------------------------------------
-- Quick bind
---------------------------------------------------------------------------
local game, saves = { ["1"] = "ACTIONBUTTON1", ["Q"] = "STRAFELEFT" }, 0
GetBindingKey = function(command) local out = {} for k, c in pairs(game) do if c == command then out[#out + 1] = k end end return unpack(out) end
GetBindingAction = function(key) return game[key] or "" end
SetBinding = function(key, command) game[key] = command return true end
SaveBindings = function() saves = saves + 1 end
GetCurrentBindingSet = function() return 2 end
Load("Quick.lua")
local Q = R.QuickBind
Q.open = true
local one, two = { command = "ACTIONBUTTON1" }, { command = "ACTIONBUTTON2" }
R.ActionButtons = { Each = function() end }
Q.Press(two, "Q")
Check(not Q.Dirty(), "a taken key waits for an answer")
Q.Replace(false)
Check(not Q.Dirty(), "keeping changes nothing")
Q.Press(two, "Q") Q.Replace(true)
Check(Q.Keys("ACTIONBUTTON2")[1] == "Q" and game.Q == "STRAFELEFT" and saves == 0, "a draft until saved")
Q.Undo()
Check(not Q.Dirty(), "undo")
Q.Press(two, "Q") Q.Replace(true)
combat = true
Check(not Q.Save() and game.Q == "STRAFELEFT", "no saving in combat")
combat = false
Q.Close = function() Q.open = false end
Check(Q.Save() and game.Q == "ACTIONBUTTON2" and game["1"] == "ACTIONBUTTON1" and saves == 1, "saved to the game's bindings")

-- the game refuses one key: nothing of the draft stays, and nothing is saved
Q.open = true
local three = { command = "ACTIONBUTTON3" }
SetBinding = function(key, command) if key == "F9" and command then return false end game[key] = command return true end
Q.Press(three, "Q") Q.Replace(true)
Q.Press(one, "F9")
local ok, why = Q.Save()
Check(not ok and why == "refused" and game.Q == "ACTIONBUTTON2" and game["1"] == "ACTIONBUTTON1" and game.F9 == nil
    and saves == 1 and Q.open and Q.Dirty(), "a refused key puts everything back")

-- a field filled for one list never writes into another profile's
TwichUIDB.ui.bindings = { list = {} }
local mine = R.Bindings.Put({ kind = "text", key = "F1", value = "/dance" })
local stamp = R.Bindings.Stamp()
TwichUIDB.ui.bindings = { list = { { id = mine, kind = "text", key = "F2", value = "/wave" } } }
Check(R.Bindings.Edit(mine, { value = "/cheer" }, stamp) == nil and R.Bindings.List()[1].value == "/wave",
    "a profile switch drops the typed field")
Check(R.Bindings.Edit(mine + 1, { group = "x" }) == nil and #R.Bindings.List() == 1, "a deleted binding is not remade")
Check(R.Bindings.Edit(mine, { group = "x" }, R.Bindings.Stamp()) == mine and R.Bindings.List()[1].group == "x", "edit")

-- an import past the limit says so instead of losing rows quietly
TwichUIDB.ui.bindings = { list = {} }
for i = 1, R.Bindings.MAX - 1 do TwichUIDB.ui.bindings.list[i] = { id = i, kind = "text", key = "F1", value = "/sit" } end
local incoming = R.BindingShare.clean({ list = { { kind = "spell", value = 5, key = "F5", name = "A" },
    { kind = "spell", value = 6, key = "F6", name = "B" } } })
local rows = R.BindingShare.review(incoming)
Check(#rows == 2 and not rows[1].new:find("full") and rows[2].new:find("full") ~= nil, "no room is reported")

-- a modifier the first bar pages on
local action = GetBindingAction
GetBindingAction = function(key) return key == "1" and "ACTIONBUTTON1" or "" end
R.ActionBars = { Get = function(_, key) return key == "turnShift" and "bar2" or "none" end }
R.ActionButtons = { live = true }
local paged = R.BindingEngine.PagedBar
Check(paged("SHIFT-1") == "Shift" and not paged("CTRL-1") and not paged("SHIFT-2") and not paged("1")
    and not paged("CTRL-SHIFT-1"), "a binding over a paged bar key is noticed")
R.ActionButtons = { live = false }
Check(not paged("SHIFT-1"), "not while the bars are off")
GetBindingAction = action

-- beside Clicked: stands aside unless the player says, never takes its unit frames, and the map says who wants what
TwichUIDB.ui.bindings = { list = {} }
local loaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "Clicked" end
local Engine, action, override = R.BindingEngine, GetBindingAction, false
GetBindingAction = function(key, all)
    if all then return key == "F" and "CLICK ClickedButton:x" or "" end
    return key == "F" and "JUMP" or ""
end
R.Bindings.Put({ kind = "spell", value = 139, name = "Renew", key = "F" })
R.Bindings.Put({ kind = "spell", value = 17, name = "Shield", key = "SHIFT-BUTTON3", targets = { "mouseover" },
    frames = true })
Engine.Refresh()
Check(Engine.status == "other" and Engine.other == "Clicked" and not Engine.keys.F, "stands aside by default")
R.Bindings.SetFlag("beside", true)
Check(Engine.status == "active" and Engine.keys.F and Engine.theirs.F == "Clicked", "used together when chosen")
C_ClickBindings = { GetProfileInfo = function() return { { button = "MiddleButton", modifiers = 1, type = 1 } } end }
GetStringFromModifiers = function() return "SHIFT" end
Enum = Enum or {}
Enum.ClickBindingType = { None = 0, Spell = 1, Macro = 2, Interaction = 3 }
local map = Engine.Map()
Check(map[1].key == "F" and map[1].uses[1] and table.concat(map[1].notes, " "):find("JUMP")
    and table.concat(map[1].notes, " "):find("Clicked uses it too"), "the map names both clashes")
Check(#map == 2 and not table.concat(map[2].notes, " "):find("click casting"), "unit frames are Clicked's, so no note")
C_AddOns.IsAddOnLoaded = loaded
Engine.Refresh()
Check(table.concat(Engine.Map()[2].notes, " "):find("game's click casting") ~= nil, "the game's own click casting is named")
C_ClickBindings, GetBindingAction = nil, action

-- the old switch over every under-pointer mouse binding is now each binding's own choice
TwichUIDB.ui.bindings = { unitFrames = true, list = {
    { id = 1, kind = "spell", value = 139, name = "Renew", key = "SHIFT-BUTTON3", targets = { "mouseover" } },
    { id = 2, kind = "spell", value = 17, name = "Shield", key = "F", targets = { "mouseover" } },
    { id = 3, kind = "spell", value = 585, name = "Smite", key = "CTRL-BUTTON1", targets = { "target" } } } }
local moved = R.Bindings.List()
Check(moved[1].frames and not moved[2].frames and not moved[3].frames and TwichUIDB.ui.bindings.unitFrames == nil,
    "who was click-cast on the game's frames still is")
R.Bindings.Edit(1, { frames = false })
Check(not R.Bindings.ForFrames(), "no binding asking, no game frame")
R.Bindings.Edit(3, { frames = true })
Check(R.Bindings.ForFrames(), "any mouse binding can ask, wherever it aims")

-- a class, and a specialization within it: the tree with strictly the most points
local points = { { 613, 5 }, { 56, 12 }, { 78, 0 } }
R.GearData = { TalentSpent = function() return points end }
local me = R.Bindings.Me()
local holy = R.Bindings.Clean({ kind = "spell", value = 139, load = { class = "PRIEST", tree = 56 } })
Check(me.tree == 56 and R.Bindings.Loads(holy, me), "loads for its specialization")
points = { { 613, 8 }, { 56, 8 }, { 78, 0 } }
Check(R.Bindings.Me().tree == nil and not R.Bindings.Loads(holy, R.Bindings.Me()), "tied trees are no specialization")
Check(R.Bindings.Loads(R.Bindings.Clean({ kind = "spell", value = 139, load = { class = "PRIEST" } }), R.Bindings.Me()),
    "a class binding needs no specialization")
Check(R.Bindings.Clean({ kind = "spell", value = 139, load = { tree = 56 } }).load == nil, "a specialization names its class")
R.GearData = nil

-- warnings never show another add-on's internal button name
C_AddOns.GetNumAddOns = function() return 1 end
C_AddOns.GetAddOnInfo = function() return "Polestar" end
local Words = R.BindingEngine.ActionWords
Check(Words("CLICK PolestarStepButton:RightButton") == "Polestar" and Words("CLICK OtherThing:x") == "another add-on's button"
    and Words("SPELL Renew") == "Renew", "a game binding in plain words")
C_AddOns.GetNumAddOns, C_AddOns.GetAddOnInfo = nil, nil

-- every frame the game shows a group on
TwichUIDB.ui.bindings = nil
R.Bindings.Put({ kind = "spell", value = 17, name = "Shield", key = "SHIFT-BUTTON3", targets = { "mouseover" }, frames = true })
local portrait, grouped = CreateFrame("Button"), CreateFrame("Button")
PartyFrame = { PartyMemberFramePool = { EnumerateActive = function() return next, { [portrait] = true } end } }
_G.CompactRaidGroup2Member3 = grouped
R.BindingClicks.Apply(R.Bindings.List())
Check(portrait:GetAttribute("shift-type3") == "macro" and grouped:GetAttribute("shift-type3") == "macro",
    "portrait party frames and a grouped raid are click-cast on")
PartyFrame, _G.CompactRaidGroup2Member3 = nil, nil

-- Presentation consumes the same engine verdict as the keyboard map.
do
    local engine, native = R.BindingEngine, GetBindingAction
    local keys, problems, theirs = engine.keys, engine.problems, engine.theirs
    R.SettingsCenter = { Components = {} }
    assert(loadfile(ROOT .. "../TwichUI_Settings/center/BindingMap.lua"))()
    local state = R.SettingsCenter.BindingRowState
    local entry = { id = 300, key = "F" }
    engine.keys, engine.problems, engine.theirs = {}, {}, {}
    Check(state(entry) == "disabled", "an inactive assignment is not marked as competing")
    engine.problems[300] = { "The game hasn't named it yet." }
    Check(state(entry) == "disabled", "an unavailable action remains inactive")
    engine.problems[300] = { "Never happens: same conditions as one above." }
    Check(state(entry) == "conflict", "the compiler can prove competing conditions")
    engine.problems[300] = nil
    engine.keys.F = { ids = { 300 } }
    GetBindingAction = function() return "" end
    Check(state(entry) == "twichui", "an active TwichUI command is shown as such")
    GetBindingAction = function() return "ACTIONBUTTON1" end
    Check(state(entry) == "override", "a native action retained underneath is an intentional override")
    local second = { id = 301, key = "F", kind = "macro", value = "Travel" }
    engine.problems[301] = { "Never happens: same conditions as one above." }
    local inspect = R.SettingsCenter.BindingKeyStates({ entry, second })
    Check(state(entry, inspect) == "conflict" and state(second, inspect) == "conflict" and inspect("F").state == "conflict",
        "a competing key has the same verdict in both active rows and the map")
    engine.problems[301] = nil
    GetBindingAction = function(_, effective)
        return effective and "CLICK AnotherProvider:LeftButton" or "ACTIONBUTTON1"
    end
    inspect = R.SettingsCenter.BindingKeyStates({ entry })
    Check(state(entry, inspect) == "conflict" and inspect("F").state == "conflict",
        "an effective third-party override competes for the engine's active key")
    local format = R.SettingsCenter.BindingKeyText
    Check(format("CTRL-SHIFT-F") == "Ctrl+Shift+F" and format("ALT-CTRL--") == "Ctrl+Alt+-",
        "settings display readable modifiers without changing the native punctuation identifier")
    engine.keys, engine.problems, engine.theirs, GetBindingAction = keys, problems, theirs, native
end

-- Two spells on middle mouse told apart by alive or dead, as saved and judged by the page (rows and key map).
do
    local engine, native = R.BindingEngine, GetBindingAction
    TwichUIDB.ui.bindings = nil
    R.Bindings.Put({ kind = "spell", value = 527, name = "Dispel Magic", key = "BUTTON3", react = "help", life = "alive", frames = true })
    R.Bindings.Put({ kind = "spell", value = 2006, name = "Resurrection", key = "BUTTON3", react = "help", life = "dead", frames = true })
    for _, game in ipairs({ "", "TOGGLEAUTORUN" }) do
        GetBindingAction = function(_, effective) return effective and "CLICK TwichUIBindKey1:LeftButton" or game end
        engine.Refresh()
        local inspect = R.SettingsCenter.BindingKeyStates(R.Bindings.List())
        Check(not next(engine.problems) and inspect("BUTTON3").state == (game == "" and "twichui" or "override")
            and engine.keys.BUTTON3.macrotext == "/cast [help,nodead] Dispel Magic; [help,dead] Resurrection",
            "no clash on the page; a game command underneath is only an override")
    end
    GetBindingAction = native
end

print("test_bindings: " .. checks .. " checks PASSED")
