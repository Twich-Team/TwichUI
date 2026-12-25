-- Food and Drink buttons: the choice (level, stack, usable, class gate, unloaded items), the
-- secure attributes, nothing changed in combat and caught up after it, the listeners only while
-- on, the buttons shown or hidden, the Edit Mode place, and the data's shape.
dofile(TESTS .. "harness.lua")
local c = MakeClient("Rich", {"!!!TwichUI"})

local frames = {}
local function Fake(o)
  o = o or {}
  o.shown, o.scripts, o.hooks, o.events, o.attrs = false, {}, {}, {}, {}
  table.insert(frames, o)
  return setmetatable(o, {__index = function(t, k)
    if k == "Show" then return function(s) s.shown = true end end
    if k == "Hide" then return function(s) s.shown = false end end
    if k == "IsShown" then return function(s) return s.shown end end
    if k == "SetShown" then return function(s, v) s.shown = v and true or false end end
    if k == "SetScript" then return function(s, n, fn) s.scripts[n] = fn end end
    if k == "HookScript" then return function(s, n, fn) s.hooks[n] = s.hooks[n] or {}; table.insert(s.hooks[n], fn) end end
    if k == "SetAttribute" then return function(s, n, v) s.attrs[n] = v end end
    if k == "GetAttribute" then return function(s, n) return s.attrs[n] end end
    if k == "SetText" then return function(s, v) s.text = v end end
    if k == "SetTexture" then return function(s, v) s.texture = v end end
    if k == "SetAlpha" then return function(s, v) s.alpha = v end end
    if k == "SetPoint" then return function(s, ...) s.point = {...} end end
    if k == "ClearAllPoints" then return function(s) s.point = nil end end
    if k == "CreateAnimationGroup" then return function(s)
      local g = Fake({ plays = 0, stops = 0 })
      g.Play = function(self) self.plays = self.plays + 1; self.playing = true end
      g.Stop = function(self) self.stops = self.stops + 1; self.playing = false end
      g.CreateAnimation = function(_, kind)
        local a = Fake({ kind = kind })
        a.SetFromAlpha = function(self, v) self.from = v end
        a.SetToAlpha = function(self, v) self.to = v end
        a.SetDuration = function(self, v) self.duration = v end
        a.SetSmoothing = function() end
        s.anim = a
        return a
      end
      s.group = g
      return g
    end end
    if k == "SetBackdrop" then return function(s, v) s.backdrop = v end end
    if k == "SetBackdropBorderColor" then return function(s, ...) s.bcolor = {...} end end
    if k == "SetHeight" then return function(s, v) s.h = v end end
    if k == "SetWidth" then return function(s, v) s.w = v end end
    if k == "SetColorTexture" then return function(s, ...) s.color = {...} end end
    if k == "SetTexCoord" then return function(s, ...) s.texcoord = {...} end end
    if k == "SetSize" then return function(s, w, h) if w then s.w, s.h = w, h end end end
    if k == "GetSize" then return function(s) return s.w or 0, s.h or 0 end end
    if k == "GetCenter" then return function(s) return s.cx, s.cy end end
    if k == "CreateFontString" or k == "CreateTexture" then return function() return Fake() end end
    return function() end
  end})
end
c.CreateFrame = function() return Fake() end
c.UIParent = Fake()
c.UIParent.cx, c.UIParent.cy = 512, 384
c.EDITING = false
c.EventRegistry = { callbacks = {} }
function c.EventRegistry:RegisterCallback(event, fn, owner) assert(owner, "registered with an owner"); self.callbacks[event] = fn end
c.EditModeManagerFrame = { IsEditModeActive = function() return c.EDITING end }
c.GameTooltip = Fake()

c.LEVEL, c.COMBAT = 30, false
c.BAGS = {}      -- [bag] = { [slot] = itemID }
c.ITEMS = {}     -- [id] = { class, sub, name, minLevel, usable, count, icon, spell, text }
c.UNCACHED, c.REQUESTED, c.SPELL_UNLOADED, c.SPELL_REQUESTED = {}, {}, {}, {}
c.NUM_BAG_SLOTS = 4
c.HEALTH, c.MANA = "Health", "Mana"
c.UnitLevel = function() return c.LEVEL end
c.InCombatLockdown = function() return c.COMBAT end
c.C_Container = {
  GetContainerNumSlots = function(bag) local b = c.BAGS[bag]; return b and 20 or 0 end,
  GetContainerItemInfo = function(bag, slot) local id = c.BAGS[bag] and c.BAGS[bag][slot]; return id and { itemID = id } end,
}
c.C_Item = {
  GetItemInfoInstant = function(id) local i = c.ITEMS[id]; if not i then return end return id, "", "", "", i.icon or 1, i.class, i.sub end,
  GetItemInfo = function(id) local i = c.ITEMS[id]; if not i or c.UNCACHED[id] then return end return i.name, "link", 1, 1, i.minLevel end,
  GetItemSpell = function(id) local i = c.ITEMS[id]; if i and i.spell then return i.spellName, i.spell end end,
  IsUsableItem = function(id) return c.ITEMS[id].usable ~= false, false end,
  GetItemCount = function(id) return c.ITEMS[id].count end,
  RequestLoadItemDataByID = function(id) c.REQUESTED[id] = true end,
}
-- The game's plain use-spells, as seen with /tui probe: 434 "Food", 431 "Drink". Items here have
-- spells of their own (any ID) so each can have its own text; only the names matter.
c.C_Spell = {
  GetSpellName = function(id) return ({ [434] = "Food", [431] = "Drink" })[id] end,
  GetSpellDescription = function(id)
    if c.SPELL_UNLOADED[id] then return "" end
    for _, i in pairs(c.ITEMS) do if i.spell == id then return i.text end end
  end,
  RequestLoadSpellData = function(id) c.SPELL_REQUESTED[id] = true end,
}
local EAT, DRINK = "Restores %d health over 21 sec.  Must remain seated while eating.", "Restores %d mana over 21 sec.  Must remain seated while drinking."
local function Item(id, name, minLevel, count, extra)
  c.ITEMS[id] = { class = 0, sub = 5, name = name, minLevel = minLevel, count = count, icon = 100 + id,
    spell = 10000 + id, spellName = "Food", text = EAT:format(234) }
  for k, v in pairs(extra or {}) do c.ITEMS[id][k] = v end
end
local function Drink(id, name, minLevel, count, amount, extra)
  Item(id, name, minLevel, count, extra)
  c.ITEMS[id].spellName, c.ITEMS[id].text = "Drink", DRINK:format(amount)
  for k, v in pairs(extra or {}) do c.ITEMS[id][k] = v end
end
local function Bags(list) c.BAGS = { [0] = {} }; for i, id in ipairs(list) do c.BAGS[0][i] = id end end

for _, f in ipairs({"chronicle/Style.lua", "modules/Borders.lua", "modules/FoodDrink.lua", "modules/FoodDrinkProbe.lua"}) do
  local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, c); chunk("!!!TwichUI", {})
end
c.TwichUIDB = { modules = { foodDrink = true } }
c.LOADED["!!!TwichUI"] = true; c.FireEvent("ADDON_LOADED", "!!!TwichUI")
local R = c.TwichUI
local F = R.FoodDrink
local M = c.TwichUIDB.modules
local events = R.frame.events

-- Pick: the most restored, then the smaller stack, then the lower ID.
do
  assert(F.Pick({}) == nil)
  local pick = F.Pick({ { id = 5, amount = 234, count = 20 }, { id = 6, amount = 420, count = 40 }, { id = 7, amount = 420, count = 3 } })
  assert(pick.id == 7, "most restored, then the part stack")
  assert(F.Pick({ { id = 9, amount = 5, count = 2 }, { id = 8, amount = 5, count = 2 } }).id == 8, "then the lower ID")
end

-- Classify, on the texts the game gave (probe output) and what it must refuse.
do
  local names, words = { food = "Food", drink = "Drink" }, { health = "Health", mana = "Mana" }
  local function Kinds(spell, text)
    local kinds, amount = F.Classify(spell, text, names, words)
    if not kinds then return nil end
    return (kinds.food and "F" or "") .. (kinds.drink and "D" or ""), amount
  end
  local k, n = Kinds("Drink", "Restores 420 mana over 21 sec.  Must remain seated while drinking.")
  assert(k == "D" and n == 420, "plain drink")
  for _, sample in ipairs({ { "1,344", 1344 }, { "1,992", 1992 }, { "2,934", 2934 }, { "1,234,567", 1234567 } }) do
    k, n = Kinds("Drink", "Restores " .. sample[1] .. " mana over 30 sec. Must remain seated while drinking.")
    assert(k == "D" and n == sample[2], "grouped mana amount: " .. sample[1])
  end
  k, n = Kinds("Food", "Restores 2,148 health over 30 sec. Must remain seated while eating.")
  assert(k == "F" and n == 2148, "grouped health amount")
  k, n = Kinds("Food", "Restores 1,344 health and 1,344 mana over 30 sec.")
  assert(k == "FD" and n == 1344, "grouped combined restore")
  for _, sep in ipairs({ ".", " ", "\194\160", "\226\128\175" }) do
    local kinds, amount = F.Classify("Drink", "Restores 1" .. sep .. "344 mana over 30 sec.", names,
      { health = "Health", mana = "Mana", separator = sep })
    assert(kinds and kinds.drink and amount == 1344, "locale separator")
  end
  for _, number in ipairs({ "1,34", "12,3456", "1,234,56" }) do
    assert(Kinds("Drink", "Restores " .. number .. " mana over 30 sec.") == nil, "malformed grouping")
  end
  assert(Kinds("Drink", "Restores 1,344 mana over 30 sec. Gain 8 Spirit for 15 min.") == nil,
    "grouped water with a buff is still excluded by default")
  k, n = Kinds("Food", "Restores 234 health over 21 sec.  Must remain seated while eating.")
  assert(k == "F" and n == 234, "plain food")
  k, n = Kinds("Food", "Restores 282 health and 282 mana over 21 sec. Must remain seated while eating.")
  assert(k == "FD" and n == 282, "restores both: counts for both buttons")
  assert(Kinds("Minor Discolored Healing Potion", "Restores 150 to 170 health instantly.") == nil, "not the plain spells")
  assert(Kinds("Food", "Restores 234 health over 21 sec.  Must remain seated while eating. If you spend at least 10 seconds eating you will become Well Fed and gain 8 Stamina for 15 min.") == nil, "buff food is left out")
  assert(Kinds("Food", "Restores 234 health over 21 sec.\n\nAnd more.") == nil, "a second paragraph is left out")
  assert(Kinds("Food", "Restores 1 to 2 health over 21 sec.") == nil, "an unexpected shape is left out")
  assert(Kinds("Food", "") == nil and Kinds(nil, "Restores 5 health over 6 sec.") == nil and Kinds("Food", nil) == nil)
  -- three numbers need the game's words for health and mana; without them it can't tell
  assert(F.Classify("Food", "Restores 282 health and 282 mana over 21 sec.", names, {}) == nil, "no words, no guess")
  assert(F.Classify("Food", "Restores 282 salud y 282 man\195\161 en 21 s.", names, words) == nil, "another language it can't read is skipped")
  assert(F.Classify("Food", "Restores 5 health over 6 sec.", {}, words) == nil, "spell names unknown: nothing classified")
end

local function Look() FlushTimers() end
local function Buttons()
  local food, drink
  for _, f in ipairs(frames) do
    if f.label == "Food" then food = f elseif f.label == "Drink" then drink = f end
  end
  return food, drink
end

assert(events.BAG_UPDATE_DELAYED and events.PLAYER_REGEN_ENABLED and events.SPELL_TEXT_UPDATE, "listens while on")
Item(2287, "Haunch of Meat", 5, 10)                                   -- 234
Item(4605, "Red-speckled Mushroom", 5, 20, { text = EAT:format(300) }) -- the most food
Drink(1179, "Ice Cold Milk", 5, 15, 420)
Drink(1205, "Melon Juice", 15, 5, 700)                                  -- more, but level 15 is fine at 30
Item(15, "Buff Food", 5, 5, { text = EAT:format(300) .. " Well Fed: gain 8 Stamina for 15 min." })
Drink(4601, "Too High", 35, 5, 9000)                                     -- above level 30
Item(4542, "Unusable Now", 5, 5, { usable = false, text = EAT:format(100) })   -- as while dead: still eligible
Item(211780, "Scroll", 1, 1, { sub = 4, spell = nil })                  -- class 0 but not Food & Drink
Item(3448, "Senggin Root", 1, 3, { spellName = "Food", spell = 2639, text = "Restores 100 health and 100 mana over 21 sec. Must remain seated while eating." })
Bags({ 2287, 4605, 1179, 1205, 15, 4601, 4542, 211780, 3448 })
-- Before the first loading screen ends there is no world to look at: the start-up look and a bag event
-- build nothing, and say why. Entering the world asks again.
Look(); c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(select(1, Buttons()) == nil, "nothing is built before the world is entered")
assert(R.Life.Snapshot().notes["waiting-for-world"] >= 1, "the wait is counted under a stable code")
c.FireEvent("PLAYER_ENTERING_WORLD", true, false); Look()
local food, drink = Buttons()
assert(food and drink, "both buttons are made")
assert(food.attrs.type == "item" and food.attrs.item == "Red-speckled Mushroom", "most food restored: " .. tostring(food.attrs.item))
assert(drink.attrs.type == "item" and drink.attrs.item == "Melon Juice", "most drink restored: " .. tostring(drink.attrs.item))
assert(food.itemID == 4605 and food.count.text == 20)
assert(food.name.shown == false and food.icon.shown == true)

-- Grouped high-rank water must fill an empty button and outrank lower water. Its
-- real amount also drives ranking when buff food is enabled, rather than becoming a buff.
Drink(1645, "Moonberry Juice", 25, 8, 1704, { text = "Restores 1,704 mana over 30 sec. Must remain seated while drinking." })
Drink(1708, "Sweet Nectar", 15, 20, 1344, { text = "Restores 1,344 mana over 30 sec. Must remain seated while drinking." })
Bags({ 1708 }); c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(drink.attrs.type == "item" and drink.attrs.item == "Sweet Nectar" and drink.choice.amount == 1344,
  "grouped water fills an otherwise empty button")
Bags({ 1205, 1645, 1708 }); c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(drink.attrs.item == "Moonberry Juice" and drink.count.text == 8, "best grouped water wins")
F.Set("useBuffFood", true); Look()
assert(drink.attrs.item == "Moonberry Juice" and not drink.choice.buff, "grouping is not a buff")
F.Set("useBuffFood", false); Look()

-- An item that restores both can win either button.
Bags({ 3448, 2287 })
c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(food.attrs.item == "Haunch of Meat", "234 beats 100")
assert(drink.attrs.item == "Senggin Root", "the only thing that restores mana")

-- The class gate: an item the game doesn't call Food & Drink is never offered.
Bags({ 4605, 2287 })
c.ITEMS[4605].sub = 1
c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(food.attrs.item == "Haunch of Meat", "falls to the next: " .. tostring(food.attrs.item))
c.ITEMS[4605].sub = 5

-- Nothing usable: an empty, labelled button with no action.
Bags({ 15 })
c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(food.attrs.type == nil and food.attrs.item == nil and drink.attrs.item == nil, "empty means no action")
assert(food.name.shown == true and food.icon.shown == false and food.count.text == "")

-- An item the game hasn't loaded: asked for, then picked once it arrives.
Bags({ 2287 })
c.UNCACHED[2287] = true
c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(c.REQUESTED[2287] and food.attrs.item == nil, "asked the game for it, nothing chosen yet")
c.UNCACHED[2287] = nil
c.FireEvent("GET_ITEM_INFO_RECEIVED", 2287, true); Look()
assert(food.attrs.item == "Haunch of Meat", "chosen once loaded")

-- Spell text that isn't loaded: asked for, then picked when SPELL_TEXT_UPDATE arrives.
c.SPELL_UNLOADED[12287] = true
c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(c.SPELL_REQUESTED[12287] and food.attrs.item == "Haunch of Meat", "text it can't read: the current choice is kept")
c.SPELL_UNLOADED[12287] = nil
c.FireEvent("SPELL_TEXT_UPDATE", 12287); Look()
assert(food.attrs.item == "Haunch of Meat", "chosen once the text arrives")

-- Dead or a ghost: the game says nothing is usable, but the choice and its count stay.
c.ITEMS[2287].usable = false; c.ITEMS[4605].usable = false
c.ITEMS[2287].count = 7
c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(food.attrs.item == "Haunch of Meat" and food.icon.shown and food.count.text == 7, "kept while unusable")
c.ITEMS[2287].usable, c.ITEMS[4605].usable = nil, nil

-- Unloaded data keeps a valid choice (with a current count) only while the item is in the bags.
c.UNCACHED[2287] = true
c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(food.attrs.item == "Haunch of Meat" and food.count.text == 7, "kept while its data is unloaded")
c.ITEMS[2287].count = 0; Bags({})
c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(food.attrs.item == nil and food.name.shown, "an item that is gone is not kept")
c.UNCACHED[2287] = nil; c.ITEMS[2287].count = 20
Bags({ 2287 })
c.FireEvent("BAG_UPDATE_DELAYED"); Look()

-- Combat: nothing is changed; the look is made when combat ends.
Bags({ 2287, 4605 })
c.COMBAT = true
c.FireEvent("BAG_UPDATE_DELAYED"); Look()
assert(food.attrs.item == "Haunch of Meat", "attributes untouched in combat")
c.COMBAT = false
c.FireEvent("PLAYER_REGEN_ENABLED"); Look()
assert(food.attrs.item == "Red-speckled Mushroom", "caught up after combat")
c.FireEvent("PLAYER_REGEN_ENABLED"); Look()   -- nothing waiting: nothing to do

-- One of the buttons off: it is hidden and the other takes its place.
M.foodDrinkDrink = false; F.Refresh(); Look()
assert(drink.shown == false and food.shown == true)
M.foodDrinkDrink = true; F.Refresh(); Look()
assert(drink.shown == true)

-- Troubleshooting report (diag/Food.lua): a read-only look at the buttons and the bags, and a trace of
-- the events that matter (death, resurrection, combat) with the buttons' state beside each.
do
  for _, f in ipairs({"diag/Diagnostics.lua", "diag/Food.lua"}) do
    local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, c); chunk("!!!TwichUI", {})
  end
  local D = R.Diag
  local function Has(text, needle) return text:find(needle, 1, true) ~= nil end
  local function Section() local r = D.Build(); local from = r:find("== Food and water buttons ==", 1, true); return r:sub(from, r:find("\n== ", from + 5, true) or #r) end
  local function Count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

  Item(15, "Elixir", 10, 1, { sub = 1, spell = nil })
  Bags({ 2287, 4605, 15 })
  c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  local requested, spellRequested = Count(c.REQUESTED), Count(c.SPELL_REQUESTED)
  local sec = Section()
  assert(Has(sec, "Food and water buttons: configured on, initialized yes, ready"), sec)
  assert(Has(sec, "buttons: on; built=yes, on screen=yes") and Has(sec, "listening for: BAG_UPDATE_DELAYED"), sec)
  assert(Has(sec, "left out: not-food-and-drink x1"), sec)
  assert(Has(sec, "food: showing item 4605") and Has(sec, "a fresh look would choose item 4605; secure action matches what is shown: yes"), sec)
  assert(Has(sec, "candidate item 4605") and Has(sec, "candidate item 2287"), "candidates are summarized by ID and amount")
  assert(Has(sec, "prefer Mage-conjured: off") and Has(sec, "Classic-era game; not read from the Forever client"), sec)
  assert(not Has(sec, "Haunch") and not Has(sec, "Mushroom") and not Has(sec, "Elixir"), "item IDs and counts only, no names")

  -- Item data still loading: reported, and the report itself asks the game for nothing.
  c.UNCACHED[2287] = true
  sec = Section()
  assert(Has(sec, "item-data-pending x1"), sec)
  assert(Count(c.REQUESTED) == requested and Count(c.SPELL_REQUESTED) == spellRequested, "building a report requests no item or spell data")
  c.UNCACHED[2287] = nil

  -- A change made in combat waits; the report says so, and that the display and a fresh look differ.
  Bags({ 2287 })
  c.COMBAT = true
  c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  sec = Section()
  assert(Has(sec, "deferred update waiting for combat to end: yes") and Has(sec, "in combat now: yes"), sec)
  assert(Has(sec, "waiting (deferred-until-combat-ends)") and Has(sec, "food: showing item 4605 (count 20); a fresh look would choose item 2287"), sec)
  c.COMBAT = false
  c.FireEvent("PLAYER_REGEN_ENABLED"); Look()
  sec = Section()
  assert(Has(sec, "deferred update waiting for combat to end: no") and Has(sec, ", ready"), sec)

  -- A display that does not match the secure action is a fault, not a wait.
  local foodButton = food
  local actual = foodButton.attrs.item
  foodButton.attrs.item = "Something Else"
  sec = Section()
  assert(Has(sec, "secure action matches what is shown: no") and Has(sec, "unavailable (secure-action-differs-from-display)"), sec)
  foodButton.attrs.item = actual

  -- Death and resurrection, followed with the trace: the choice is kept through both, and the trace shows it.
  Bags({ 2287, 4605 }); c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  local tracer
  D.Start()
  for _, f in ipairs(frames) do if f.scripts.OnEvent and f ~= R.frame then tracer = f end end
  assert(tracer, "the service listens on its own frame, only while tracing")
  local function Real(event, ...) tracer.scripts.OnEvent(tracer, event, ...) end
  Real("PLAYER_DEAD"); Real("PLAYER_ALIVE"); Real("PLAYER_UNGHOST")
  c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  Real("GET_ITEM_INFO_RECEIVED", 2287)         -- nothing is loading: not interesting
  local r = D.Build()
  assert(Has(r, "food PLAYER_DEAD (food=4605 drink=") and Has(r, "food PLAYER_ALIVE (") and Has(r, "food PLAYER_UNGHOST ("), r)
  assert(Has(r, "deferred=false loading=false combat=false"), r)
  assert(Has(r, "food updated (food=4605 drink="), "each choice made is traced")
  assert(not Has(r, "food GET_ITEM_INFO_RECEIVED"), "item data events are traced only while the buttons wait for them")
  c.UNCACHED[2287] = true; Bags({ 2287, 4605 }); c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  Real("GET_ITEM_INFO_RECEIVED", 2287)
  assert(Has(D.Build(), "food GET_ITEM_INFO_RECEIVED (") and Has(D.Build(), "loading=true"), "and then they are")
  c.UNCACHED[2287] = nil
  c.COMBAT = true; c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  assert(Has(D.Build(), "food deferred (in combat; buttons keep their last choice until it ends)"), "a deferral is traced")
  c.COMBAT = false; c.FireEvent("PLAYER_REGEN_ENABLED"); Look()
  assert(Has(D.Build(), "food combat-ended (running the deferred look)"))
  D.Stop("manual"); D.Clear()

  -- Disabled, and without the item APIs.
  local oldItem = c.C_Item
  c.C_Item = nil
  assert(Has(Section(), "unavailable (item-api-missing)"), "a missing API is reported, not assumed")
  c.C_Item = oldItem
  M.foodDrink = false; F.Refresh()
  sec = Section()
  assert(Has(sec, "configured off") and not Has(sec, ", ready") and not Has(sec, "candidate"), sec)
  M.foodDrink = true; F.Refresh(); Look()
end

-- Prefer Mage-conjured food and water: a preference among eligible items, food and drink apart.
do
  local MUFFIN, SWEET_ROLL, CONJ_WATER, SPARKLING = 5349, 8076, 5350, 8078   -- IDs in F.CONJURED
  for _, id in ipairs({ MUFFIN, SWEET_ROLL, CONJ_WATER, SPARKLING }) do assert(F.CONJURED[id], id .. " is listed") end
  assert(not F.CONJURED[2287] and not F.CONJURED[4605] and not F.CONJURED[3448], "ordinary items are not")
  assert(F.Get("preferConjured") == false and F.DEFAULTS.preferConjured == false, "off by default")
  assert(F.Set("preferConjured", "yes") == false and F.Set("preferConjured", 1) == false, "only a boolean")

  -- Pick on its own
  local plain, conj = { id = 1, amount = 900, count = 5 }, { id = 2, amount = 10, count = 5, conjured = true }
  assert(F.Pick({ plain, conj }).id == 1 and F.Pick({ plain, conj }, false).id == 1, "off: the conjured flag is ignored")
  assert(F.Pick({ plain, conj }, true).id == 2, "on: conjured beats stronger ordinary")
  assert(F.Pick({ plain }, true).id == 1 and F.Pick({}, true) == nil, "on, none conjured: as before")
  local better = { id = 3, amount = 50, count = 20, conjured = true }
  assert(F.Pick({ plain, conj, better }, true).id == 3, "among conjured, the usual ranking")

  Item(MUFFIN, "Conjured Muffin", 1, 20, { text = EAT:format(61) })
  Item(SWEET_ROLL, "Conjured Sweet Roll", 1, 20, { text = EAT:format(100) })
  Drink(CONJ_WATER, "Conjured Water", 1, 20, 151)
  Drink(SPARKLING, "Conjured Sparkling Water", 1, 20, 700)
  local function Chosen() return food.attrs.item, drink.attrs.item end
  local function Pref(on) assert(F.Set("preferConjured", on) == true); Look() end
  local ordinary = { 2287, 4605, 1179, 1205 }   -- best ordinary: Red-speckled Mushroom (300), Melon Juice (700)
  local function BagsWith(...)
    local list = { unpack(ordinary) }
    for _, id in ipairs({ ... }) do table.insert(list, id) end
    Bags(list)
    c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  end

  -- 1. disabled: unchanged
  BagsWith(MUFFIN, CONJ_WATER)
  local f, dr = Chosen()
  assert(f == "Red-speckled Mushroom" and dr == "Melon Juice", "off: " .. tostring(f) .. ", " .. tostring(dr))

  -- 2 and 3. enabled with both kinds: a weaker conjured item beats a stronger ordinary one
  Pref(true)
  f, dr = Chosen()
  assert(f == "Conjured Muffin" and dr == "Conjured Water", "on: " .. tostring(f) .. ", " .. tostring(dr))
  assert(food.itemID == MUFFIN and food.preferred == true and drink.preferred == true, "the tooltip can say why")
  BagsWith(MUFFIN, SWEET_ROLL, CONJ_WATER, SPARKLING)
  f, dr = Chosen()
  assert(f == "Conjured Sweet Roll" and dr == "Conjured Sparkling Water", "best conjured by the usual ranking")

  -- 4. only conjured food, or only conjured water: the other kind falls back on its own
  BagsWith(MUFFIN)
  f, dr = Chosen()
  assert(f == "Conjured Muffin" and dr == "Melon Juice" and rawget(drink, "preferred") == nil, "only food: " .. tostring(f) .. ", " .. tostring(dr))
  BagsWith(CONJ_WATER)
  f, dr = Chosen()
  assert(f == "Red-speckled Mushroom" and dr == "Conjured Water" and rawget(food, "preferred") == nil, "only water: " .. tostring(f) .. ", " .. tostring(dr))

  -- 5. none: the normal choice
  BagsWith()
  f, dr = Chosen()
  assert(f == "Red-speckled Mushroom" and dr == "Melon Juice" and rawget(food, "preferred") == nil, "none: normal choice")

  -- 6. conjured items the rules leave out stay out
  c.ITEMS[SPARKLING].minLevel = 35
  c.ITEMS[SWEET_ROLL].text = EAT:format(100) .. " Well Fed: gain 8 Stamina for 15 min."
  BagsWith(MUFFIN, SWEET_ROLL, SPARKLING, CONJ_WATER)
  f, dr = Chosen()
  assert(f == "Conjured Muffin", "buff conjured roll skipped, the plain muffin kept: " .. tostring(f))
  assert(dr == "Conjured Water", "a too-high conjured water skipped, the usable one kept: " .. tostring(dr))
  c.ITEMS[SPARKLING].minLevel = 1
  c.ITEMS[SWEET_ROLL].text = EAT:format(100)

  -- conjured item restoring both: counts for both buttons, as any such item does
  Item(SWEET_ROLL, "Conjured Sweet Roll", 1, 20, { text = "Restores 100 health and 100 mana over 21 sec. Must remain seated while eating." })
  BagsWith(SWEET_ROLL)
  f, dr = Chosen()
  assert(f == "Conjured Sweet Roll" and dr == "Conjured Sweet Roll", "both: " .. tostring(f) .. ", " .. tostring(dr))
  Item(SWEET_ROLL, "Conjured Sweet Roll", 1, 20, { text = EAT:format(100) })

  -- 8. consumed (the stack is gone), then removed from the bags
  BagsWith(MUFFIN, CONJ_WATER)
  c.ITEMS[MUFFIN].count = 0
  c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  f, dr = Chosen()
  assert(f == "Red-speckled Mushroom" and dr == "Conjured Water", "a used-up stack falls back: " .. tostring(f))
  c.ITEMS[MUFFIN].count = 20
  BagsWith(MUFFIN, CONJ_WATER)
  assert(food.attrs.item == "Conjured Muffin")
  BagsWith()
  f, dr = Chosen()
  assert(f == "Red-speckled Mushroom" and dr == "Melon Juice" and rawget(food, "preferred") == nil, "removed: the normal choice")

  -- an item the game hasn't loaded is asked for and not chosen until it arrives
  c.UNCACHED[MUFFIN] = true
  BagsWith(MUFFIN)
  assert(c.REQUESTED[MUFFIN] and food.attrs.item == "Red-speckled Mushroom", "ordinary meanwhile")
  c.UNCACHED[MUFFIN] = nil
  c.FireEvent("GET_ITEM_INFO_RECEIVED", MUFFIN, true); Look()
  assert(food.attrs.item == "Conjured Muffin", "chosen once loaded")

  -- 9. changed in combat: nothing is touched until combat ends
  Pref(false)
  assert(food.attrs.item == "Red-speckled Mushroom")
  c.COMBAT = true
  assert(F.Set("preferConjured", true)); Look()
  assert(food.attrs.item == "Red-speckled Mushroom" and food.itemID == 4605 and food.count.text == 20, "attributes, icon data and count untouched in combat")
  c.COMBAT = false
  c.FireEvent("PLAYER_REGEN_ENABLED"); Look()
  assert(food.attrs.item == "Conjured Muffin" and food.itemID == MUFFIN and food.preferred, "applied when combat ends")
  c.COMBAT = true
  assert(F.Set("preferConjured", false)); Look()
  assert(food.attrs.item == "Conjured Muffin", "turned off in combat: still untouched")
  c.COMBAT = false
  c.FireEvent("PLAYER_REGEN_ENABLED"); Look()
  assert(food.attrs.item == "Red-speckled Mushroom" and rawget(food, "preferred") == nil, "and applied after")

  -- 10. saved settings: stored with the look, other values kept, a bad saved value reads as off
  assert(F.Set("size", 40) and F.Set("preferConjured", true))
  assert(c.TwichUIDB.ui.foodDrink.preferConjured == true and c.TwichUIDB.ui.foodDrink.size == 40)
  c.TwichUIDB.ui.foodDrink.preferConjured = "yes"
  assert(F.Get("preferConjured") == false, "an invalid saved value is off")
  c.TwichUIDB.ui.foodDrink = { size = 40 }   -- as saved before this setting existed (or another profile's)
  assert(F.Get("preferConjured") == false and F.Get("size") == 40, "older saved data reads as off")
  c.TwichUIDB.ui.foodDrink = { preferConjured = true }   -- switched to a profile that has it on
  F.Refresh(); Look()
  assert(food.attrs.item == "Conjured Muffin", "a switched-in profile's value is used")
  c.TwichUIDB.ui.foodDrink = nil
  F.Refresh(); Look()
  BagsWith()
  assert(F.Get("size") == F.DEFAULTS.size and F.Get("preferConjured") == false)
  f, dr = Chosen()
  assert(f == "Red-speckled Mushroom" and dr == "Melon Juice", "back to the normal choice")
end

-- Use buff food: food and drink whose text goes on to a buff are allowed and preferred, only when asked.
do
  local WELL_FED = " If you spend at least 10 seconds eating you will become Well Fed and gain 8 Stamina for 15 min."
  local names, words = { food = "Food", drink = "Drink" }, { health = "Health", mana = "Mana" }
  assert(F.Get("useBuffFood") == false and F.DEFAULTS.useBuffFood == false, "off by default")
  assert(F.Set("useBuffFood", "yes") == false and F.Set("useBuffFood", 1) == false, "only a boolean")

  -- Classify
  local text = EAT:format(234) .. WELL_FED
  assert(F.Classify("Food", text, names, words) == nil and F.Classify("Food", text, names, words, false) == nil, "off: left out")
  local kinds, amount, buff = F.Classify("Food", text, names, words, true)
  assert(kinds and kinds.food and not kinds.drink and amount == 234 and buff == true, "on: food, amount is the restore")
  kinds, amount, buff = F.Classify("Drink", "Restores 420 mana over 21 sec. Gain 8 Agility for 15 min. Lasts 10 min.", names, words, true)
  assert(kinds and kinds.drink and amount == 420 and buff == true, "on: a buff drink")
  kinds, amount, buff = F.Classify("Food", EAT:format(234), names, words, true)
  assert(kinds and amount == 234 and not buff, "on: plain food is still plain")
  kinds, amount, buff = F.Classify("Food", "Restores 282 health and 282 mana over 21 sec.", names, words, true)
  assert(kinds and kinds.food and kinds.drink and not buff, "on: health and mana is not a buff")
  assert(F.Classify("Food", EAT:format(234) .. " Gain 8 Stamina.", names, words, true) == nil, "one extra number is not enough to call it a buff")
  assert(F.Classify("Food", text .. "\n\nAnd more.", names, words, true) == nil, "a second paragraph is still left out")
  -- buff food's use-spell needn't be the plain one: the game's word for health or mana in the restore clause decides
  local SMALLFISH = "Restores 58 health over 18 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 2 Attack Power for 15 min. Additionally, experience gained from kills is increased by 5%."
  kinds, amount, buff = F.Classify("Brilliant Smallfish", SMALLFISH, names, words, true)
  assert(kinds and kinds.food and not kinds.drink and amount == 58 and buff == true, "another spell name: food from the word health")
  assert(F.Classify("Brilliant Smallfish", SMALLFISH, names, words) == nil, "off: only the plain spells")
  kinds, amount, buff = F.Classify("Mystic Tea", "Restores 300 mana over 18 sec. Must remain seated while drinking. If you spend at least 10 sec drinking, you will gain 8 Spirit for 15 min.", names, words, true)
  assert(kinds and kinds.drink and not kinds.food and amount == 300 and buff == true, "another spell name: drink from the word mana")
  kinds = F.Classify("Mystic Tea", "Restores 300 mana over 18 sec. If you spend at least 10 sec drinking, you gain 8 Spirit and 10 mana per 5 sec.", names, words, true)
  assert(kinds and kinds.drink and not kinds.food, "a resource word after the clause doesn't count")
  assert(F.Classify("Mystic Tea", SMALLFISH, names, {}, true) == nil, "no words and not the plain spell: can't tell")
  assert(F.Classify("Mystic Tea", "Increases your strength by 20 for 15 min after 10 sec of eating 5 times.", names, words, true) == nil, "no health or mana restore: left out")

  -- Pick
  local plain = { id = 1, amount = 900, count = 5 }
  local stew = { id = 2, amount = 100, count = 5, buff = true }
  local conj = { id = 3, amount = 50, count = 5, conjured = true }
  local conjStew = { id = 4, amount = 20, count = 5, buff = true, conjured = true }
  assert(F.Pick({ plain, stew }).id == 1 and F.Pick({ plain, stew }, true, false).id == 1, "off: the flag is ignored")
  assert(F.Pick({ plain, stew }, false, true).id == 2, "on: buff beats stronger plain")
  assert(F.Pick({ plain }, false, true).id == 1 and F.Pick({}, false, true) == nil, "on, none buffed: as before")
  assert(F.Pick({ plain, conj, stew }, true, true).id == 2, "buff is considered before conjured")
  assert(F.Pick({ plain, conj, stew, conjStew }, true, true).id == 4, "conjured breaks the choice among buff food")
  assert(F.Pick({ plain, conj, stew }, true, false).id == 3, "buff off: conjured as before")

  -- on the buttons
  Item(16, "Stamina Stew", 5, 5, { spellName = "Stamina Stew", text = EAT:format(100) .. WELL_FED })
  Item(17, "Agility Tea", 5, 5, { spellName = "Agility Tea", text = DRINK:format(50) .. " Gain 8 Agility for 15 min. Lasts 10 min." })
  Item(18, "Odd Soup", 5, 5, { text = EAT:format(900) .. "\n\nSomething else." })
  local function BagsNow(...)
    local list = { 2287, 4605, 1179, 1205 }
    for _, id in ipairs({ ... }) do table.insert(list, id) end
    Bags(list)
    c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  end
  BagsNow(16, 17, 18)
  assert(food.attrs.item == "Red-speckled Mushroom" and drink.attrs.item == "Melon Juice", "off: buff items are not chosen")
  assert(F.Set("useBuffFood", true) == true); Look()
  assert(food.attrs.item == "Stamina Stew" and food.itemID == 16 and food.buffed == true, "on: the buff food, and the tooltip can say why")
  assert(drink.attrs.item == "Agility Tea" and drink.buffed == true, "on: the buff drink")
  BagsNow(18)
  assert(food.attrs.item == "Red-speckled Mushroom" and drink.attrs.item == "Melon Juice" and rawget(food, "buffed") == nil,
    "no buff items (a second paragraph stays out): the normal choice")
  BagsNow(16)
  assert(food.attrs.item == "Stamina Stew" and drink.attrs.item == "Melon Juice", "kinds are chosen apart")

  -- changed in combat: nothing is touched until combat ends
  assert(F.Set("useBuffFood", false)); Look()
  assert(food.attrs.item == "Red-speckled Mushroom")
  c.COMBAT = true
  assert(F.Set("useBuffFood", true)); Look()
  assert(food.attrs.item == "Red-speckled Mushroom" and food.itemID == 4605, "untouched in combat")
  c.COMBAT = false
  c.FireEvent("PLAYER_REGEN_ENABLED"); Look()
  assert(food.attrs.item == "Stamina Stew", "applied when combat ends")

  -- Reset keeps the choice; the saved value is validated
  F.ResetLook()
  assert(F.Get("useBuffFood") == true, "the look reset keeps it")
  c.TwichUIDB.ui.foodDrink.useBuffFood = "yes"
  assert(F.Get("useBuffFood") == false, "an invalid saved value is off")
  c.TwichUIDB.ui.foodDrink = nil
  F.Refresh(); BagsNow()
  assert(F.Snapshot().useBuffFood == false)
end

-- Appearance: ranges, refusing bad values, and each setting reaching the buttons.
do
  local D = F.DEFAULTS
  assert(F.Get("size") == D.size and F.Get("layout") == "horizontal", "defaults")
  assert(F.Set("size", 99) == false and F.Set("size", 30.5) == false and F.Set("layout", "diagonal") == false
    and F.Set("borderColor", "red") == false and F.Set("showCount", "yes") == false and F.Set("nonsense", 1) == false, "bad values are refused")
  assert(F.Get("size") == D.size, "and change nothing")
  c.TwichUIDB.ui = { foodDrink = { size = "big", zoom = -3, borderClass = 1 } }
  assert(F.Get("size") == D.size and F.Get("zoom") == D.zoom and F.Get("borderClass") == D.borderClass, "bad saved values are ignored")
  c.TwichUIDB.ui = nil
  local r, g, b, a = F.ParseColor("ff8c6e38")
  assert(math.abs(r - 0.549) < 0.01 and math.abs(g - 0.431) < 0.01 and math.abs(b - 0.22) < 0.01 and a == 1, "bronze")
  assert(F.ParseColor("nope") == nil)

  Bags({ 2287, 1179 })
  assert(F.Set("size", 40) and F.Set("spacing", 6) and F.Set("layout", "vertical")); Look()
  assert(food.w == 40 and drink.h == 40, "size")
  assert(food.point[1] == "TOPLEFT" and food.point[4] == 0 and food.point[5] == 0, "stacked: first on top")
  assert(drink.point[4] == 0 and drink.point[5] == -46, "stacked: the second a button and a gap below")
  assert(F.Set("layout", "horizontal")); Look()
  assert(drink.point[4] == 46 and drink.point[5] == 0, "side by side: the second a button and a gap across")

  assert(F.Set("borderSize", 3) and F.Set("borderColor", "ff102030")); Look()
  assert(food.rim.top.h == 3 and food.rim.left.w == 3 and food.rim.top.shown, "border thickness")
  assert(food.icon.point[2] == -3 or food.icon.point[3] == -3, "the icon sits inside the border")
  assert(math.abs(food.rim.top.color[1] - 16 / 255) < 0.001 and food.rim.top.color[4] == 1, "border colour")
  assert(F.Set("borderSize", 0)); Look()
  assert(food.rim.top.shown == false, "no border at 0")
  F.Set("borderSize", 1)

  c.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
  c.UnitClass = function() return "Mage", "MAGE" end
  assert(F.Set("borderClass", true)); Look()
  assert(food.rim.top.color[1] == 0.25 and food.rim.top.color[3] == 0.92, "class colour wins over the colour")
  F.Set("borderClass", false)

  assert(F.Set("zoom", 10)); Look()
  assert(math.abs(food.icon.texcoord[1] - 0.1) < 1e-9 and math.abs(food.icon.texcoord[2] - 0.9) < 1e-9, "icon zoom")
  assert(food.count.text ~= nil)
  Bags({ 2287 }); c.ITEMS[2287].count = 12
  c.FireEvent("BAG_UPDATE_DELAYED"); Look()   -- the game says when the bags change
  F.Set("showCount", true); Look()
  assert(food.count.text == 12)
  assert(F.Set("showCount", false)); Look()
  assert(food.count.text == "", "count hidden")

  -- A change redraws only what it changes: the border is restyled without a new look at the bags; the same
  -- value again does nothing; the size is a whole new look. In combat the look waits until it ends.
  do
    local scans, slots = 0, c.C_Container.GetContainerNumSlots
    c.C_Container.GetContainerNumSlots = function(...) scans = scans + 1; return slots(...) end
    assert(F.Set("borderColor", "ff203040")); Look()
    assert(scans == 0 and math.abs(food.rim.top.color[1] - 32 / 255) < 0.001, "border color: restyled, no bag scan")
    assert(F.Set("borderColor", "ff203040")); Look()
    assert(scans == 0, "the same value again: nothing")
    assert(F.Set("size", 38)); Look()
    assert(scans > 0 and food.w == 38, "size: a whole new look")
    local combat = c.InCombatLockdown
    c.InCombatLockdown = function() return true end
    assert(F.Set("borderColor", "ff304050")); Look()
    assert(math.abs(food.rim.top.color[1] - 32 / 255) < 0.001, "in combat the look waits")
    c.InCombatLockdown = function() return false end
    c.FireEvent("PLAYER_REGEN_ENABLED"); Look()
    assert(math.abs(food.rim.top.color[1] - 48 / 255) < 0.001, "and is drawn once combat ends")
    c.InCombatLockdown = combat
    c.C_Container.GetContainerNumSlots = slots
  end

  for key, v in pairs(D) do F.Set(key, v) end
  Look()
  assert(F.Get("size") == D.size and F.Get("showCount") == true)
  c.ITEMS[2287].count = 10
end

-- Border texture and opacity.
do
  local LSM = c.LibStub("LibSharedMedia-3.0")
  LSM:Register("border", "Test Edge", "Interface\\Test\\Edge")
  local function Backdrops()
    local list = {}
    for _, f in ipairs(frames) do local b = rawget(f, "backdrop"); if type(b) == "table" and b.edgeFile then list[#list + 1] = f end end
    return list
  end
  assert(F.Get("borderTexture") == "solid" and F.Get("borderOpacity") == 100, "defaults")
  assert(F.Set("borderTexture", "") == false and F.Set("borderTexture", ("x"):rep(101)) == false
    and F.Set("borderTexture", "bad|name") == false and F.Set("borderOpacity", 101) == false and F.Set("borderOpacity", -1) == false, "bad values are refused")
  local names = {}
  for _, choice in ipairs(F.TextureChoices()) do names[choice[1]] = choice[2] end
  assert(names.solid == "Solid" and names["Test Edge"] == "Test Edge" and names["Blizzard Tooltip"] and not names.None, "choices: Solid and the shared borders")

  -- choosing a texture seeds a thickness it can be drawn at, and draws it
  assert(F.Get("borderSize") == 1)
  assert(F.Set("borderTexture", "Test Edge")); Look()
  assert(F.Get("borderSize") == 12, "a texture is given room")
  local drawn = Backdrops()
  assert(#drawn == 2, "one backdrop on each button")
  assert(drawn[1].backdrop.edgeFile == "Interface\\Test\\Edge" and drawn[1].backdrop.edgeSize == 12, "the chosen edge file at that size")
  assert(food.rim.top.shown == false, "the plain line is hidden")
  assert(drawn[1].shown and drawn[1].bcolor[4] == 1, "tinted at full opacity")
  -- a choice the user already made stays
  assert(F.Set("borderSize", 9) and F.Set("borderTexture", "Blizzard Tooltip")); assert(F.Get("borderSize") == 9, "a thickness that already fits is kept")
  assert(F.Set("borderTexture", "Test Edge"))

  -- opacity applies to the colour and to the class colour
  assert(F.Set("borderOpacity", 40)); Look()
  assert(math.abs(Backdrops()[1].bcolor[4] - 0.4) < 1e-9, "opacity")
  c.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
  c.UnitClass = function() return "Mage", "MAGE" end
  assert(F.Set("borderClass", true)); Look()
  local bc = Backdrops()[1].bcolor
  assert(bc[1] == 0.25 and bc[3] == 0.92 and math.abs(bc[4] - 0.4) < 1e-9, "class colour at that opacity")
  F.Set("borderClass", false)
  assert(F.Set("borderTexture", "solid")); Look()
  assert(F.Get("borderSize") == 1, "back to a plain line puts the thickness back")
  assert(food.rim.top.shown and math.abs(food.rim.top.color[4] - 0.4) < 1e-9, "the plain line takes the opacity too")
  for _, f in ipairs(Backdrops()) do assert(not f.shown, "texture frames hidden for the plain line") end

  -- a texture whose addon has gone falls back to the plain line, and stays listed
  assert(F.Set("borderTexture", "Gone Edge")); Look()
  assert(food.rim.top.shown, "falls back to the plain line")
  local listed
  for _, choice in ipairs(F.TextureChoices()) do if choice[1] == "Gone Edge" then listed = choice[2] end end
  assert(listed and listed:find("not available"), "still listed, marked")
  F.Set("borderTexture", "solid"); F.Set("borderOpacity", 100); F.Set("borderSize", 1); Look()
  -- the action bars' sockets are a choice here too: they keep the thickness, and the icon stops at their metal
  local offered = {}
  for _, choice in ipairs(F.TextureChoices()) do offered[choice[1]] = choice[2] end
  assert(offered["socket:forged"] == "Action bar look: Forged steel", "the sockets are offered")
  assert(F.Set("borderTexture", "socket:forged") and F.Get("borderSize") == 1, "a socket leaves the thickness alone")
  assert(R.Borders.SocketInset("socket:forged", 40) == 5 and R.Borders.SocketInset("socket:minimal", 64) == 6
    and R.Borders.SocketInset("solid", 40) == 0, "how far a socket reaches in")
  local plain = {}
  for _, choice in ipairs(R.Borders.Choices("solid")) do plain[choice[1]] = true end
  assert(not plain["socket:forged"], "frames that are not icon buttons are not offered one")
  assert(F.Set("borderTexture", "solid")); Look()
end

-- EllesmereUI's own border textures: listed and drawn through its API only while it is installed.
do
  local LSM = c.LibStub("LibSharedMedia-3.0")
  LSM:Register("border", "Blizzard Dialog", "Interface\\DialogFrame\\UI-DialogBox-Border")
  Bags({ 2287, 1179 })   -- both buttons filled, so both are drawn at full strength
  c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  local calls, fail = {}, false
  c.EllesmereUI = {
    PP = {},
    GetBorderTextureList = function()
      return { { key = "solid", name = "Solid" }, { key = "glow", name = "Glow" }, { key = "shadow", name = "Shadow" },
        { key = "pixels-textured", name = "Pixels Textured" }, { key = "dialog", name = "Blizzard Dialog" },
        { key = "sm:Test Edge", name = "Test Edge" } }
    end,
    ResolveBorderTexture = function(k) return ({ glow = "g", ["pixels-textured"] = "p", dialog = "d" })[k] end,
    BorderPxStep = function() return 2 end,
    BorderLegacyPx = function() return 16 end,
    GetBorderDefaultSize = function(_, key) return key == "pixels-textured" and 2 or nil end,
    GetBorderStyleSelectDefaults = function(key) if key == "pixels-textured" then return { r = 1, g = 1, b = 1 } end return { r = 0, g = 0, b = 0 } end,
    ApplyBorderStyle = function(frame, step, r, g, b, a, key, ...)
      if fail then error("boom") end
      calls[#calls + 1] = { frame = frame, step = step, r = r, g = g, b = b, a = a, key = key, extra = select("#", ...), normalize = select(7, ...), edge = select(8, ...) }
    end,
  }
  local labels, count = {}, {}
  for _, choice in ipairs(F.TextureChoices()) do labels[choice[1]] = choice[2]; count[choice[2]] = (count[choice[2]] or 0) + 1 end
  assert(labels["eui:pixels-textured"] == "Pixels Textured" and labels["eui:glow"] == "Glow", "EllesmereUI's textures are listed")
  assert(labels["eui:shadow"] == nil and labels["eui:solid"] == nil and labels["eui:sm:Test Edge"] == nil, "not shadow, not its own Solid, not the shared ones twice")
  assert(count["Blizzard Dialog"] == 1 and labels["eui:dialog"], "a name EllesmereUI lists is not listed twice")
  assert(labels["Test Edge"] == "Test Edge", "the shared borders are still there")

  -- picking one: a thickness and a colour that suit it, drawn through ApplyBorderStyle at the exact pixels
  assert(F.Get("borderColor") == F.DEFAULTS.borderColor and F.Get("borderSize") == 1)
  assert(F.Set("borderTexture", "eui:pixels-textured")); Look()
  assert(F.Get("borderSize") == 16 and F.Get("borderColor") == "ffffffff", "seeded: its default size, tinted white")
  assert(#calls == 2, "one call for each button: " .. #calls)
  local call = calls[#calls]
  assert(call.key == "pixels-textured" and call.step == 2 and call.edge == 16 and call.extra == 8, "its key, step and exact edge")
  assert(call.normalize == nil, "and it grows and shrinks with the button, as before")
  assert(call.r == 1 and call.g == 1 and call.b == 1 and call.a == 1, "the colour and opacity")
  assert(call.frame ~= food and call.frame.shown, "drawn on a frame of ours, not on the secure button")
  assert(food.rim.top.shown == false, "the plain line is hidden")
  assert(F.Set("borderOpacity", 50)); Look()
  assert(calls[#calls].a == 0.5, "opacity reaches it")
  F.Set("borderOpacity", 100)

  -- the player's own colour is kept when the texture changes
  assert(F.Set("borderColor", "ff102030")); F.Set("borderTexture", "eui:glow")
  assert(F.Get("borderColor") == "ff102030", "a colour the player chose stays")

  -- back to the plain line: hidden frames, thickness and (unchosen) colour back
  F.Set("borderColor", "ffffffff"); F.Set("borderTexture", "eui:pixels-textured"); Look()
  local euiFrame = calls[#calls].frame
  assert(F.Set("borderTexture", "solid")); Look()
  assert(not euiFrame.shown and food.rim.top.shown, "the plain line again")
  assert(F.Get("borderSize") == 1 and F.Get("borderColor") == F.DEFAULTS.borderColor, "its own thickness and colour back")

  -- an error in EllesmereUI's call falls back to the line
  fail = true; assert(F.Set("borderTexture", "eui:glow")); Look()   -- a look change is drawn at once
  assert(food.rim.top.shown, "falls back when the call fails")
  fail = false

  -- EllesmereUI gone: the saved choice draws the plain line and stays listed
  c.EllesmereUI = nil; Look()
  assert(food.rim.top.shown and not euiFrame.shown, "falls back to the plain line")
  local listed
  for _, choice in ipairs(F.TextureChoices()) do if choice[1] == "eui:glow" then listed = choice[2] end end
  assert(listed == "glow (not available)", "still listed, marked: " .. tostring(listed))
  assert(F.Get("borderTexture") == "eui:glow", "the choice is kept for when it comes back")
  F.Set("borderTexture", "solid"); F.Set("borderSize", 1); F.Set("borderColor", F.DEFAULTS.borderColor); Look()
end

-- Button opacity, and the mouseover fade.
do
  local D = F.DEFAULTS
  local function ContainerAlpha()
    for _, f in ipairs(frames) do
      local a = rawget(f, "alpha")
      if type(a) == "number" then return a end
    end
  end
  local function Mouse(over)   -- over: the frame the mouse is on, or nil
    for _, f in ipairs(frames) do rawset(f, "IsMouseOver", function(self) return self == over end) end
  end
  Mouse(nil)
  Bags({ 2287, 1179 }); Look()
  assert(D.buttonOpacity == 100 and D.mouseover == false and D.idleOpacity == 30, "defaults")
  assert(ContainerAlpha() == 1, "fully solid by default")
  assert(F.Set("buttonOpacity", 101) == false and F.Set("idleOpacity", -1) == false and F.Set("mouseover", "yes") == false, "bad values are refused")
  assert(F.Set("buttonOpacity", 60)); assert(ContainerAlpha() == 0.6, "button opacity, at once")

  -- mouseover: idle opacity until a button is hovered, then the button opacity
  assert(F.Set("idleOpacity", 20) and F.Set("mouseover", true))
  assert(math.abs(ContainerAlpha() - 0.2) < 1e-9, "idle while the mouse is away")
  Mouse(food); food.scripts.OnEnter(food)
  assert(ContainerAlpha() == 0.6, "button opacity under the mouse")
  Mouse(nil); food.scripts.OnLeave(food); FlushTimers()
  assert(math.abs(ContainerAlpha() - 0.2) < 1e-9, "idle again when it leaves")
  Mouse(drink); food.scripts.OnLeave(food); FlushTimers()
  assert(ContainerAlpha() == 0.6, "moving to the other button is not leaving")
  Mouse(nil); drink.scripts.OnLeave(drink); FlushTimers()
  assert(math.abs(ContainerAlpha() - 0.2) < 1e-9)

  -- changes land at once in combat (a plain frame's alpha), while the item choice waits
  c.COMBAT = true
  assert(F.Set("idleOpacity", 40)); assert(math.abs(ContainerAlpha() - 0.4) < 1e-9, "opacity changes in combat")
  c.COMBAT = false; Look()

  -- Edit Mode shows them at full strength, and the fade returns after
  c.EDITING = true; c.EventRegistry.callbacks["EditMode.Enter"]()
  assert(ContainerAlpha() == 0.6, "full strength in Edit Mode")
  c.EDITING = false; c.EventRegistry.callbacks["EditMode.Exit"]()
  assert(math.abs(ContainerAlpha() - 0.4) < 1e-9, "faded again after Edit Mode")

  -- the fade off: the button opacity always
  assert(F.Set("mouseover", false)); assert(ContainerAlpha() == 0.6)
  assert(F.Set("buttonOpacity", 0)); assert(ContainerAlpha() == 0, "0 is allowed")
  for key, v in pairs(D) do F.Set(key, v) end
  Look()
  assert(ContainerAlpha() == 1)
end

-- The fade: the mouse coming and going plays a brief alpha animation to the new opacity; a
-- setting changed in the options is instant; the final alpha is the target either way.
do
  local container
  for _, f in ipairs(frames) do if rawget(f, "group") then container = f end end
  assert(container and container.group and container.anim, "the container has an alpha animation")
  local group, anim = container.group, container.anim
  assert(anim.kind == "Alpha")
  local function Mouse(over)
    for _, f in ipairs(frames) do rawset(f, "IsMouseOver", function(self) return self == over end) end
  end
  Mouse(nil)
  assert(F.Set("buttonOpacity", 80)); assert(F.Set("idleOpacity", 20))
  local plays = group.plays
  assert(F.Set("mouseover", true))
  assert(group.plays == plays and math.abs(container.alpha - 0.2) < 1e-9, "from the options: instant")
  Look()   -- let the redraw the options asked for happen first
  Mouse(food); food.scripts.OnEnter(food)
  assert(group.plays == plays + 1 and math.abs(anim.from - 0.2) < 1e-9 and anim.to == 0.8, "fades in from idle to full")
  assert(anim.duration == 0.12 and container.alpha == 0.8, "quickly, and ends at the target")
  Mouse(nil); food.scripts.OnLeave(food); FlushTimers()
  assert(group.plays == plays + 2 and anim.from == 0.8 and math.abs(anim.to - 0.2) < 1e-9, "fades out when the mouse leaves")
  assert(anim.duration == 0.25 and math.abs(container.alpha - 0.2) < 1e-9, "more slowly")
  -- nothing to fade when nothing changes
  Mouse(nil); drink.scripts.OnLeave(drink); FlushTimers()
  assert(group.plays == plays + 2, "no animation when the opacity is already there")
  -- a new fade first stops the one running
  local stops = group.stops
  Mouse(food); food.scripts.OnEnter(food)
  assert(group.stops > stops and group.playing, "an earlier fade is stopped before the next")
  Mouse(nil); food.scripts.OnLeave(food); FlushTimers()
  for key, v in pairs(F.DEFAULTS) do F.Set(key, v) end
  Look()
end

-- The tooltip under the pointer follows the choice: it says how to use the item, is redrawn when the
-- choice changes, says when a change is waiting for combat, and goes when its button hides.
do
  local tip = { lines = {} }
  function tip:SetOwner(o) self.owner, self.lines, self.item = o, {}, nil end
  function tip:GetOwner() return self.owner end
  function tip:SetItemByID(id) self.item = id end
  function tip:SetText(t) self.lines[#self.lines + 1] = t end
  function tip:AddLine(t) self.lines[#self.lines + 1] = t end
  function tip:Show() self.shown = true end
  function tip:Hide() self.shown = false; self.owner = nil end
  function tip:Has(text) for _, l in ipairs(self.lines) do if l:find(text, 1, true) then return true end end end
  c.GameTooltip = tip
  local function Mouse(over)
    for _, f in ipairs(frames) do rawset(f, "IsMouseOver", function(self) return self == over end) end
  end
  Mouse(food)
  Bags({ 2287 }); Look()
  food.scripts.OnEnter(food)
  assert(tip.shown and tip.owner == food and tip.item == 2287 and tip:Has("Click to eat it."), "the item, and what a click does")
  assert(not tip:Has("updates when combat ends"), "nothing waiting")
  -- the choice changes under the pointer (bags changed out of combat): redrawn for the new item
  Bags({ 2287, 4605 }); c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  assert(tip.shown and tip.owner == food and tip.item == 4605, "tooltip follows the new choice")
  -- bags change in combat: the button keeps its choice, and the tooltip says an update is waiting
  c.COMBAT = true
  Bags({ 2287 }); c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  assert(food.itemID == 4605 and tip.shown and tip:Has("updates when combat ends"), "the wait is explained")
  c.COMBAT = false; c.FireEvent("PLAYER_REGEN_ENABLED"); Look()
  assert(food.itemID == 2287 and tip.item == 2287 and not tip:Has("updates when combat ends"), "caught up after combat")
  -- a button turned off under the pointer takes its tooltip with it; someone else's tooltip stays
  food.scripts.OnLeave(food); FlushTimers()
  tip.owner, tip.shown = {}, true
  food.hooks.OnHide[1](food)
  assert(tip.shown, "another frame's tooltip is not touched")
  tip.owner = food
  food.hooks.OnHide[1](food)
  assert(not tip.shown, "hiding the button hides its tooltip")
  Mouse(nil)
  Bags({ 2287, 1179 }); Look()
end

-- Edit Mode: an outline over the buttons; dragging saves the place, right-click clears it.
do
  assert(c.EventRegistry.callbacks["EditMode.Enter"], "hooks Edit Mode")
  c.EDITING = true
  c.EventRegistry.callbacks["EditMode.Enter"]()
  local mover
  for _, f in ipairs(frames) do if f.scripts.OnDragStop then mover = f end end
  assert(mover and mover.shown, "outline shown in Edit Mode")
  mover.cx, mover.cy = 612, 304
  mover.scripts.OnDragStop(mover)
  local saved = c.TwichUIDB.ui.foodDrinkPosition
  assert(saved and saved.x == 100 and saved.y == -80, "place kept as an offset from the centre")
  local x, y = F.Position(); assert(x == 100 and y == -80)
  mover.scripts.OnMouseUp(mover, "RightButton")
  assert(c.TwichUIDB.ui.foodDrinkPosition == nil)
  x, y = F.Position(); assert(x == 0 and y == -220, "default again")
  c.COMBAT = true
  mover.scripts.OnDragStart(mover)   -- no move in combat (StartMoving is a no-op stub; must not error)
  c.COMBAT = false
  c.EDITING = false
  c.EventRegistry.callbacks["EditMode.Exit"]()
  assert(not mover.shown, "outline gone when Edit Mode closes")
  c.TwichUIDB.ui.foodDrinkPosition = { x = 1e9, y = 0 }
  x, y = F.Position(); assert(x == 0 and y == -220, "a bad saved place is ignored")
end

-- A loading screen is not a world: no look runs during it, and the one that follows the loading screen is fresh.
do
  Bags({ 2287 }); Look()
  c.FireEvent("PLAYER_LEAVING_WORLD")
  Bags({ 4605 }); c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  assert(food.itemID == 2287, "no look during a loading screen: " .. tostring(food.itemID))
  c.FireEvent("PLAYER_ENTERING_WORLD", false, false); Look()
  assert(food.itemID == 4605, "looked again as soon as the world was entered")
  Bags({ 2287, 1179 }); c.FireEvent("BAG_UPDATE_DELAYED"); Look()
end

-- A place saved while combat holds the buttons still is put into effect when combat ends, not left for the next bag event.
do
  c.EDITING = true; c.EventRegistry.callbacks["EditMode.Enter"]()
  local mover, container
  for _, f in ipairs(frames) do
    if f.scripts.OnDragStop then mover = f
    elseif type(rawget(f, "point")) == "table" and f.point[1] == "CENTER" and f.point[5] ~= nil and not rawget(f, "label") then container = f end
  end
  assert(mover and container, "found the outline and the buttons' parent")
  local before = container.point[5]
  c.COMBAT = true
  mover.cx, mover.cy = 700, 400
  mover.scripts.OnDragStop(mover)
  assert(container.point[5] == before, "the buttons' parent is not moved in combat")
  assert(c.TwichUIDB.ui.foodDrinkPosition, "but the place is saved")
  c.COMBAT = false; c.FireEvent("PLAYER_REGEN_ENABLED"); Look()
  assert(container.point[5] ~= before and container.point[5] == c.TwichUIDB.ui.foodDrinkPosition.y, "moved once combat ended: " .. tostring(before) .. " -> " .. tostring(container.point[5]) .. " saved " .. tostring(c.TwichUIDB.ui.foodDrinkPosition and c.TwichUIDB.ui.foodDrinkPosition.y))
  mover.scripts.OnMouseUp(mover, "RightButton")
  c.EDITING = false; c.EventRegistry.callbacks["EditMode.Exit"]()
end

-- Mage with nothing in the bags: the button casts the highest Conjure rank known, once the option is on.
do
  for _, f in ipairs({"modules/MenuStyle.lua", "modules/SpellMenu.lua", "modules/MageConjure.lua"}) do
    local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, c); chunk("!!!TwichUI", {})
  end
  local MC = R.MageConjure
  local known = {}
  c.C_SpellBook = { IsSpellKnown = function(id) return known[id] == true end }
  c.C_Spell.GetSpellName = function(id)
    return ({ [434] = "Food", [431] = "Drink", [597] = "Conjure Food", [5505] = "Conjure Water" })[id]
  end
  c.C_Spell.GetSpellTexture = function(id) return 900000 + id end
  c.UnitClass = function() return "Mage", "MAGE" end
  M.foodDrink = true; M.qolMageConjureFoodDrink = false; F.Refresh()
  Bags({})
  known[587], known[597], known[5504], known[5505] = true, true, true, true
  c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  local food, drink = Buttons()
  assert(food.attrs.type == nil and drink.attrs.type == nil, "off: empty buttons, as before")

  M.qolMageConjureFoodDrink = true; F.Refresh(); Look()
  assert(food.attrs.type == "spell" and food.attrs.spell == 597, "highest known Conjure Food rank: " .. tostring(food.attrs.spell))
  assert(drink.attrs.type == "spell" and drink.attrs.spell == 5505, "highest known Conjure Water rank: " .. tostring(drink.attrs.spell))
  assert(food.attrs.item == nil and rawget(food, "itemID") == nil and rawget(food, "spellID") == 597)
  assert(food.icon.texture == 900597, "shows the spell's icon")

  -- Food arrives for one kind only: that button goes back to the item, the other keeps casting.
  Item(2287, "Haunch of Meat", 5, 10)
  Bags({ 2287 }); c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  assert(food.attrs.type == "item" and food.attrs.item == "Haunch of Meat" and food.attrs.spell == nil, "food in bags wins")
  assert(drink.attrs.type == "spell" and drink.attrs.spell == 5505, "drink still conjures")

  -- A rank not learned yet is never offered; with none learned the button stays empty.
  Bags({})
  known[587], known[597], known[5504], known[5505] = nil, nil, nil, nil
  c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  assert(food.attrs.type == nil and drink.attrs.type == nil and rawget(food, "spellID") == nil, "no spell known: empty")

  -- Not a Mage: never.
  known[597], known[5505] = true, true
  c.UnitClass = function() return "Warrior", "WARRIOR" end
  c.FireEvent("BAG_UPDATE_DELAYED"); Look()
  assert(food.attrs.type == nil and drink.attrs.type == nil, "only for a Mage")
  c.UnitClass = nil
  M.qolMageConjureFoodDrink = false
end

-- Off: nothing listened for, nothing shown.
M.foodDrink = false; F.Refresh()
assert(not events.BAG_UPDATE_DELAYED and not events.PLAYER_REGEN_ENABLED and not events.GET_ITEM_INFO_RECEIVED and not events.SPELL_TEXT_UPDATE, "no listeners when off")
c.FireEvent("BAG_UPDATE_DELAYED"); Look()   -- nothing happens, nothing errors

-- The probe (/tui probe, /tui diagnostics probe): prints consumables only, changes nothing, says so when text isn't loaded.
do
  local out = {}
  c.print = function(s) table.insert(out, s) end
  c.NUM_TOTAL_EQUIPPED_BAG_SLOTS = 4
  c.C_TooltipInfo = { GetBagItem = function() return { lines = { { type = 44, leftText = "Use: Restores 234 health" } } } end }
  Item(15, "Elixir", 10, 1, { sub = 1, spell = nil })
  Bags({ 2287, 15 })
  local before = {}
  for _, f in ipairs(frames) do before[f] = f.attrs and f.attrs.item end
  c.SlashCmdList.TWICHUI("probe")
  local text = table.concat(out, "\n")
  assert(text:find("Haunch of Meat", 1, true) and text:find("Restores 234 health", 1, true), text)
  assert(text:find("Elixir", 1, true), "any consumable is listed, not only food")
  assert(text:find("use-spell: Food (12287)", 1, true) and text:find("tooltip %[44%]"), text)
  for _, f in ipairs(frames) do assert(before[f] == (f.attrs and f.attrs.item), "the probe changes nothing") end
end

-- Off by default.
local d = MakeClient("Pat", {"!!!TwichUI"})
d.LOADED["!!!TwichUI"] = true; d.FireEvent("ADDON_LOADED", "!!!TwichUI")
assert(d.TwichUIDB.modules.foodDrink == false, "opt-in")
assert(d.TwichUIDB.modules.foodDrinkFood == true and d.TwichUIDB.modules.foodDrinkDrink == true)

print("FOOD DRINK TEST PASSED")
