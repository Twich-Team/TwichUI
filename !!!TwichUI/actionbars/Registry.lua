-- TwichUI action bars: the buttons TwichUI owns, by a name that never changes, and what each one holds now.
-- Glows, Foresight and anything else that wants to decorate or read a button asks here; nothing outside actionbars/
-- needs a frame's name or the library behind it. Reading only: a button's protected attributes are Bars.lua's.
--
--   B.Get("bar1.3")     the record { id, bar, index, button, command, reads }; "stance.1" and "pet.1" are there too
--   B.Of(button)        the record of a frame, or nil
--   B.Bar("bar1")       a bar's records in order
--   B.Each(fn)          fn(record) for every one
--   B.Slot(record)      the action slot it shows now (a paged bar's changes), or nil
--   B.DirectSpell(slot) a readable direct spell ID, never a macro's inferred spell
--   B.Action(record)    { slot, kind = "spell"|"macro"|"item"|..., id, spell, item, name, text = a macro's name }, or nil
--                       when it is empty
--   B.Holds(slot)       the same for an action slot
--   B.OnChange(fn)      fn(what, record): "added", "content" (what it holds or shows changed), "gone" (all, no record)

local R = TwichUI
local B = { list = {}, byId = {}, byButton = {}, byBar = {} }
R.ActionButtons = B

local listeners = {}
function B.OnChange(fn)
    for _, known in ipairs(listeners) do if known == fn then return end end
    listeners[#listeners + 1] = fn
end
local function Notify(what, record)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, what, record)
        if not ok then R.Fault("action button registry", err) end
    end
end

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

-- reads: for a button that is not an action slot, a function returning its kind ("stance", "pet") and spell.
function B.Add(bar, index, button, command, reads)
    local id = bar .. "." .. index
    assert(not B.byId[id], "duplicate button " .. id)
    local record = { id = id, bar = bar, index = index, button = button, command = command, reads = reads }
    B.list[#B.list + 1] = record
    B.byId[id], B.byButton[button] = record, record
    B.byBar[bar] = B.byBar[bar] or {}
    B.byBar[bar][index] = record
    Notify("added", record)
    return record
end

function B.Get(id) return B.byId[id] end
function B.Of(button) return B.byButton[button] end
function B.Bar(bar) return B.byBar[bar] or {} end
function B.Each(fn) for _, record in ipairs(B.list) do fn(record) end end

-- Buttons can't be destroyed, so while TwichUI's bars are off the registry only says it has none in use.
B.live = false
function B.SetLive(on)
    on = on and true or false
    if B.live == on then return end
    B.live = on
    Notify(on and "content" or "gone")
end

function B.Slot(record)
    local slot = Plain(record.button.action)
    return type(slot) == "number" and slot > 0 and slot or nil
end

function B.DirectSpell(slot)
    slot = Plain(slot)
    if type(slot) ~= "number" or slot <= 0 or slot % 1 ~= 0 or not GetActionInfo then return nil end
    local kind, id = GetActionInfo(slot)
    if Plain(kind) ~= "spell" then return nil end
    id = Plain(id)
    return type(id) == "number" and id > 0 and id % 1 == 0 and id or nil
end

local function Named(out)
    if out.spell and C_Spell and C_Spell.GetSpellName then out.name = Plain(C_Spell.GetSpellName(out.spell)) end
    return out
end
function B.Action(record)
    if record.reads then
        local kind, spell = record.reads()
        return kind and Named({ kind = kind, id = Plain(spell), spell = Plain(spell) }) or nil
    end
    return B.Holds(B.Slot(record))
end
function B.Holds(slot)
    if not (slot and GetActionInfo) then return nil end
    local kind, id = GetActionInfo(slot)
    kind, id = Plain(kind), Plain(id)
    if not kind then return nil end
    local out = { slot = slot, kind = kind, id = id }
    if kind == "spell" then
        out.spell = id
    elseif kind == "item" then
        out.item = id
    elseif kind == "macro" and id then
        out.spell = GetMacroSpell and Plain((GetMacroSpell(id))) or nil
        out.text = C_ActionBar and C_ActionBar.GetActionText and Plain(C_ActionBar.GetActionText(slot)) or nil
    end
    return Named(out)
end

-- Called after a button redrew itself, which is often: only a real change of what it shows is passed on.
function B.Refreshed(button)
    local record = B.byButton[button]
    if not record then return end
    local slot = B.Slot(record)
    local kind, id
    if record.reads then
        kind, id = record.reads()
    elseif slot and GetActionInfo then kind, id = GetActionInfo(slot) end
    kind, id = Plain(kind), Plain(id)
    if record.slot == slot and record.kind == kind and record.held == id then return end
    record.slot, record.kind, record.held = slot, kind, id
    Notify("content", record)
end
