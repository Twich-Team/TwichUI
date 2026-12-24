-- Foresight's side of Rule Studio: the condition adapter (ForesightConditions.lua) plus its outcome, exclusions,
-- grouping, scenarios and preview. The reminder controller and engine stay authoritative: every change goes through
-- the open draft, and a simulation is E.Simulate over made-up facts.
local R = TwichUI
local U = R.SettingsCenter.Components
local RM, Pl, D, E = R.Reminders, R.RemindersPlain, R.ReminderDisplay, R.ReminderEval
local RE = U.RuleEditor
local F = {}
U.ForesightStudio = F

local STATE = { match = "success", nomatch = "failure", unknown = "unknown", invalid = "unknown" }
local ANSWER = { match = "True", nomatch = "Not true", unknown = "Not known", invalid = "Cannot be checked" }

local function ChoiceLabel(input, scenario)
    if input.entry.cond.type == "weaponEnchant" then
        if scenario.key == "bare" then return "No temporary enchant" end
        if scenario.key == "enchanted" then return "Has a temporary enchant" end
    end
    return scenario.label
end

-- The game's own pictures for what a condition asks about. Anything without one keeps TwichUI's condition art.
local ICON = "Interface\\Icons\\"
local GAME = {
    dungeon = "Spell_Arcane_PortalStormWind", raid = "INV_BannerPVP_01", combat = "Ability_DualWield",
    dead = "INV_Misc_Bone_HumanSkull_01", ghost = "Spell_Holy_Resurrection", mounted = "Ability_Mount_RidingHorse",
    resting = "Spell_Nature_Sleep", moving = "Ability_Rogue_Sprint", taxi = "Ability_Mount_Gryphon_01",
    wellFed = "Spell_Misc_Food", weaponEnchant = "INV_Potion_105", ammunition = "INV_Ammo_Arrow_01",
    class = "Ability_Marksmanship", talent = "Ability_Marksmanship", itemCount = "INV_Misc_Bag_10",
    bagSpace = "INV_Misc_Bag_08", durability = "Trade_BlackSmithing", power = "INV_Potion_76",
    spellKnown = "INV_Misc_Book_09", form = "Ability_Racial_BearForm", level = "INV_Misc_Note_01",
    cooldown = "INV_Misc_PocketWatch_01", target = "Ability_Hunter_SniperShot", realLoot = "INV_Misc_Coin_01",
    groupType = "Spell_Holy_PrayerOfFortitude", zone = "INV_Misc_Map_01", aura = "Spell_Holy_WordFortitude",
    equipment = "INV_Chest_Plate01", shield = "INV_Shield_04", weapon = "INV_Sword_04",
}
local function Usable(v) return v and not (issecretvalue and issecretvalue(v)) and v or nil end
local function GameIcon(cond)
    if not cond then return nil end
    if cond.item and C_Item and C_Item.GetItemIconByID then
        local icon = Usable(C_Item.GetItemIconByID(cond.item))
        if icon then return icon end
    end
    local spell = cond.spell or cond.spells and cond.spells[1]
    if spell and C_Spell and C_Spell.GetSpellTexture then
        local icon = Usable(C_Spell.GetSpellTexture(spell))
        if icon then return icon end
    end
    local key = cond.type == "player" and cond.state or cond.type
    if cond.type == "equipment" then key = cond.what == "shield" and "shield" or cond.what == "weapon" and "weapon" or "equipment" end
    return GAME[key] and ICON .. GAME[key] or nil
end
local function PaintIcon(framed, cond)
    if not framed:Game(GameIcon(cond)) then
        framed:Paint(function(texture, size)
            if cond then Pl.ApplyArt(texture, cond, size) else R.Icons.Apply(texture, "reminders", size) end
        end)
    end
end

-- A condition in a few words, for one line: "In a dungeon", "Missing Well Fed".
local function Short(entry)
    local cond = entry.cond
    if not cond then return "Needs attention" end
    if cond.type == "wellFed" then return cond.what == "missing" and "Missing Well Fed" or "Has Well Fed" end
    local words = Pl.Sentence(entry) or "Condition"
    words = words:gsub("^You are ", ""):gsub("^Your ", ""):gsub("%.$", "")
    return (words:gsub("^%l", string.upper))
end

local function InputKey(input) return input.subject or E.Summary(input.entry) end

local function Inputs(view)
    local out = {}
    for i, input in ipairs(E.SimInputs(view)) do
        local choices = {}
        for _, s in ipairs(input.scenarios) do choices[#choices + 1] = { value = s.key, label = ChoiceLabel(input, s) } end
        local label = input.label or Pl.CardTitle(input.entry.cond) or E.Summary(input.entry)
        if input.entry.cond.type == "weaponEnchant" then
            label = (input.entry.cond.hand == "offHand" and "Off hand" or "Main hand") .. " enchant"
        end
        out[i] = { key = InputKey(input), label = label, choices = choices }
    end
    return out
end

-- Why the answer is what it is, from the engine's own nodes: the first thing that decided it.
local function Why(view, result, path)
    if result == "success" then
        return view.match == "any" and "At least one condition is true." or "Everything it asks for is true."
    end
    local want = result == "failure" and "failure" or "unknown"
    if view.match == "any" and result == "failure" then return "None of its conditions is true." end
    for _, node in ipairs(path) do
        if node.depth == 0 and node.state == want then
            return (result == "failure" and "Stopped by: " or "Waiting on: ") .. node.text .. "."
        end
    end
end

-- Whether the game would actually show it, which also depends on switches and on who is playing.
local function Visible(view, result)
    local function No(words) return { state = "failure", words = words } end
    if not view.valid then return No("Would not show: it is not finished yet.") end
    if not R:Enabled("reminders") then return No("Would not show: Foresight is turned off.") end
    if not view.enabled then return No("Would not show: this reminder is turned off.") end
    local class = UnitClassBase and UnitClassBase("player")
    local me = RM.CharacterKey()
    local applies, why = E.Applies(view, { character = me, class = class, isMe = R.Profiles.IsThisCharacter })
    if applies == R.ReminderConditions.NOMATCH then
        -- "Only Veylen" shown to Veylen explains nothing: say which saved names it has and what this one is
        if view.scope.who == "characters" and me then
            why = ("It is for %s, and this character is %s."):format(RE.Safe(table.concat(view.scope.characters, ", ")), RE.Safe(me))
        end
        return No("Would not show: " .. (why or "it is not for this character."))
    end
    if applies == R.ReminderConditions.UNKNOWN then return { state = "unknown", words = why or "Who is playing is not known yet." } end
    if result == "success" then
        local delay = view.display.delay or 0
        return { state = "success", words = delay > 0 and ("Would show after %d seconds."):format(delay) or "Would show on this character." }
    end
    return No(result == "unknown" and "Would stay hidden until the game says." or "Would stay hidden.")
end

-- A decision in the shape Rule Studio draws: out is the engine's, for made-up or for current observations.
local function Shape(view, inputs, out)
    local keys = {}
    for _, input in ipairs(inputs) do
        for _, leaf in ipairs(input.leaves) do keys[table.concat(leaf.path, ".")] = InputKey(input) end
    end
    local path = {}
    for _, node in ipairs(out.nodes) do
        local entry = node.entry
        local detail = ANSWER[node.result] or "Not known"
        if node.observed and node.observed ~= "" then detail = detail .. ". " .. node.observed end
        if node.reason and node.reason ~= "" then detail = detail .. ". " .. node.reason end
        local state = STATE[node.result] or "unknown"
        path[#path + 1] = { depth = (node.depth or 0) - (out.nodes[1].depth or 0), group = node.group, state = state, detail = detail,
            at = entry and entry.path and table.concat(entry.path, ".") or nil,
            observed = node.observed ~= "" and node.observed or nil,
            text = node.group and (node.match == "any" and "Any of these" or "All of these") or entry and Short(entry) or "Condition",
            input = entry and entry.path and keys[table.concat(entry.path, ".")],
            paint = not node.group and function(framed) PaintIcon(framed, entry and entry.cond) end or nil }
    end
    local result = STATE[out.result] or "unknown"
    return { result = result, words = out.result == "invalid" and "Not finished yet" or ({ success = "Matches", failure = "Does not match", unknown = "Not known yet" })[result], why = Why(view, result, path), path = path, visible = Visible(view, result) }
end

local function Run(view, picks)
    local inputs, chosen = E.SimInputs(view), {}
    for i, input in ipairs(inputs) do chosen[i] = picks[InputKey(input)] end
    return Shape(view, inputs, E.Simulate(view, chosen))
end

-- The same decision on what the game says right now. ST.Peek reads into a table of its own: nothing is listened for,
-- asked for or changed, and what the game hides stays unknown. Switches and scope are left to Visible.
local function Now(view)
    local sim = setmetatable({ enabled = true }, { __index = view })
    return Shape(view, E.SimInputs(view), E.Run(sim, R.ReminderState.Peek(view), { simulated = true }))
end

-- env: the Foresight workspace's draft (see Foresight.lua). owner: the frame that shows the on-screen sample.
function F.Adapter(env, owner)
    local a = U.ForesightConditions.Adapter(env)
    a.canEdit = env.canEdit
    a.short = Short
    a.entryIcon = function(entry)
        local ok, cond = pcall(entry.make)
        return ok and cond and GameIcon(cond) or nil
    end
    a.icon = function(framed, entry) PaintIcon(framed, entry.cond) end
    a.outcome = {
        title = function() return "Show reminder" end,
        detail = function(view)
            local text = view.display.text
            return text and text ~= "" and ("\"%s\""):format(RE.Safe(text)) or "Change how it looks on the Appearance tab"
        end,
        paint = function(texture, size) R.Icons.Apply(texture, "workspaceAlerts", size); texture:SetSize(size, size) end,
        open = function() env.showAppearance("text") end,
        tip = "What happens when the conditions are met. Click to change how it looks, sounds and where it sits.",
    }
    a.exclude = {
        get = function(entry)
            if not (entry.cond and Pl.HasOperator(entry.cond)) then return nil end
            return entry.cond.negate == true
        end,
        set = function(entry, on)
            local nextCond = Pl.WithNegate(entry.cond, on)
            if not nextCond then return false, "This condition has no opposite." end
            return env.change(RM.SetCondition, entry.path, nextCond, true)
        end,
    }
    -- Both are built from the reminder's own operations, inside one change, so each is one undo step.
    a.group = function(path)
        local moved
        local ok, why = env.change(function(handle)
            local parent, index = RE.Parent(path), path[#path]
            local made, group = RM.AddGroup(handle, parent)
            if not made then return false, group end
            local did, at = RM.MoveNode(handle, path, group, 1)
            if not did then return false, at end
            local groupNow = RE.Parent(at)
            local placed, where = RM.MoveNode(handle, groupNow, parent, index)
            if not placed then return false, where end
            moved = where
            return true
        end)
        return ok, ok and moved or why
    end
    a.ungroup = function(path)
        local ok, why = env.change(function(handle)
            local parent, index = RE.Parent(path), path[#path]
            local view = RM.RuleEditView(handle)
            local node = view and RM.Node(view, path)
            if not (node and node.group) then return false, "That group is gone." end
            for i = 1, #node.children do
                local did, at = RM.MoveNode(handle, RE.At(path, 1), parent, index + i)
                if not did then return false, at end
            end
            local gone, reason = RM.RemoveNode(handle, path)
            return gone and true or false, reason
        end)
        return ok, why
    end
    a.scenario = { inputs = Inputs, run = Run, now = R.ReminderState and Now or nil }
    local screen = U.ForesightAppearance.ScreenPreview(owner, env)
    a.preview = {
        surface = function(parent) return D.NewSurface(parent) end,
        draw = function(surface, view, maxW, maxH)
            D.DrawSurface(surface, view, maxW, maxH, UIParent:GetEffectiveScale() / surface:GetParent():GetEffectiveScale())
            surface:Show()
        end,
        screen = function() screen:Open(false) end,
    }
    return a
end
