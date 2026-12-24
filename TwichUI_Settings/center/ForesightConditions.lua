-- Foresight's condition types, words and operations for the shared condition editor (RuleConditions.lua).
-- All paths and mutations belong to the reminder controller.
local R = TwichUI
local U = R.SettingsCenter.Components
local RM, Pl = R.Reminders, R.RemindersPlain
local E = U.RuleEditor
local F = {GroupTitle=E.GroupTitle}
U.ForesightConditions = F

local TITLES = {weaponEnchant="Temporary enchant", equipment="Equipment slot",
    ammunition="Ammunition", aura="Buff", ["aura:harmful"]="Debuff", class="Class", talent="Specialization",
    ["player:dungeon"]="In a dungeon", ["player:raid"]="In a raid", ["player:combat"]="Combat state",
    ["player:dead"]="Alive or dead", ["player:ghost"]="Ghost", ["player:mounted"]="Mount state",
    ["player:resting"]="Resting", ["player:moving"]="Movement", ["player:taxi"]="Flight path",
    wellFed="Well Fed", itemCount="Item count", bagSpace="Bag space", durability="Equipment durability",
    power="Resource", spellKnown="Known spell", form="Form or stance", level="Level", cooldown="Spell cooldown",
    target="Target", realLoot="Undermine Real", groupType="Group type", zone="Location"}
local CATEGORIES = {"Equipment", "Character", "Combat", "Buffs", "Supplies", "Places and group", "Other"}
local FIRST = {weaponEnchant=1,equipment=2,aura=3,["player:dungeon"]=4,["player:combat"]=5,class=6}
local BRIEFS = {weaponEnchant="Weapon enchant state", equipment="Equipped item state", aura="Aura presence, time or stacks",
    ["aura:harmful"]="Harmful aura presence", ["player:dungeon"]="Player location", ["player:raid"]="Player location",
    ["player:combat"]="In or out of combat", ["player:dead"]="Life or death state", ["player:ghost"]="Released spirit",
    ["player:mounted"]="Mounted or on foot", ["player:resting"]="Rested area", ["player:moving"]="Moving or still",
    ["player:taxi"]="On a flight path", class="Character class", talent="Highest talent tree", wellFed="Food buff presence",
    ammunition="Ranged ammunition state", itemCount="Quantity in your bags", bagSpace="Free general bag slots",
    durability="Item wear or breakage", power="Mana, rage or energy", spellKnown="Spell learned or unknown",
    form="Active form or stance", level="Character level", cooldown="Ready or cooling down", target="Target state or reaction",
    realLoot="Boss currency waiting to loot", groupType="Solo, party or raid", zone="Zone, city or instance"}

local function LibraryTitle(entry) return TITLES[entry.key] or entry.name end
local LABELS = {subject="Subject",op="Comparison",value="Condition",amount="Amount"}

local function Art(texture, cond, size)
    if cond then Pl.ApplyArt(texture,cond,size) else R.Icons.Apply(texture,"reminders",size) end
end
local function Title(entry)
    local cond=entry.cond
    if not cond then return "Condition needs attention" end
    if cond.type=="player" then
        local words=(Pl.Sentence(entry) or ""):gsub("^You are ","")
        if words~="" then return words:sub(1,1):upper()..words:sub(2) end
    end
    return Pl.CardTitle(cond) or Pl.Sentence(entry)
end

-- env: the workspace's draft (view, identity, change, history, step, status, canMove) and verdicts, the inspector's
-- last example results by condition path.
function F.Adapter(env)
    local entries
    local function Set(entry,nextCond)
        if not nextCond then return false end
        return env.change(RM.SetCondition,entry.path,nextCond,true)
    end
    local function Fields(entry)
        local cond,out=entry.cond,{}
        for _,field in ipairs(Pl.CardFields(cond)) do
            local spec=field
            out[#out+1]={kind=spec.kind=="number" and "number" or "choice",label=LABELS[spec.key] or spec.key,
                choices=spec.choices,value=spec.value,min=spec.min,max=spec.max,
                set=function(value) return Set(entry,Pl.WithCardField(cond,spec,value)) end,
                setNumber=function(n) return Set(entry,Pl.WithNumber(cond,spec.field,n)) end}
        end
        local kind=Pl.NeedsId(cond)
        if kind then
            -- The shared item and spell selector: search, a pasted link or ID, or a drop. A buff accepts several
            -- spells, so it gets one selector for each and one more to add the next.
            local function Pick(label,value,set,clear)
                out[#out+1]={kind="entity",entity=kind,label=label,value=value,set=set,clear=clear}
            end
            if cond.type=="aura" then
                local ids=cond.spells or {}
                local function With(list) return Set(entry,Pl.WithIds(cond,list)) end
                local function Copy() local list={} for n,id in ipairs(ids) do list[n]=id end return list end
                local function Listed(id) for _,other in ipairs(ids) do if other==id then return true end end end
                local noun=cond.harmful and "Debuff" or "Buff"
                for n,id in ipairs(ids) do
                    Pick(n==1 and noun or "Or",id,function(newId)
                        if Listed(newId) then return false,"That spell is already in the list." end
                        local list=Copy();list[n]=newId;return With(list)
                    end,#ids>1 and function() local list=Copy();table.remove(list,n);return With(list) end or nil)
                end
                if #ids<R.ReminderAuras.MAX_SPELLS then
                    Pick(#ids==0 and noun or "Or any of",nil,function(newId)
                        if Listed(newId) then return false,"That spell is already in the list." end
                        local list=Copy();list[#list+1]=newId;return With(list)
                    end)
                end
            else
                local value
                if kind=="item" then value=cond.item else value=cond.spell end
                Pick(kind=="item" and "Item" or "Spell",value,function(id) return Set(entry,Pl.WithIds(cond,{id})) end)
            end
        end
        return out
    end
    return {
        words={root="Show when",empty="Select a reminder to edit its conditions."},
        view=env.view,identity=env.identity,history=env.history,step=env.step,status=env.status,hostHistory=env.hostHistory,
        title=Title,sentence=Pl.Sentence,fields=Fields,
        art=function(texture,entry,size) Art(texture,entry.cond,size) end,
        help=function(entry) return Pl.Help(entry.cond) end,
        incomplete=function(entry) return entry.cond and Pl.NeedsId(entry.cond) and not Pl.HasId(entry.cond) end,
        verdict=function(entry)
            local found=env.verdicts and env.verdicts[E.Key(entry.path)]
            if found then return found.state,found.words end
        end,
        summary=function(view) return Pl.RuleSummary(view) end,
        -- A flat rule reads as its trigger, then the restrictions on it.
        sections=function(view)
            local count=#view.conditions
            if count<2 or not Pl.Basic(view) then return nil end
            return {{title="Show when",from=1,to=1,add="Add condition"},{title="Only while",from=2,to=count,add="Add restriction"}}
        end,
        categories=CATEGORIES,quickCategories={"Equipment","Character"},
        entries=function()
            if not entries then
                entries={}
                local order={}
                for i,entry in ipairs(Pl.Entries()) do entries[i]=entry;order[entry]=(FIRST[entry.key] or 100)*1000+i end
                table.sort(entries,function(a,b) return order[a]<order[b] end)
            end
            return entries
        end,
        entryTitle=LibraryTitle,
        entryBrief=function(entry) return BRIEFS[entry.key] or entry.category end,
        entryArt=function(texture,entry,size) Art(texture,entry.make(),size) end,
        entryMatches=function(entry,query)
            return Pl.Matches(entry,query) or (LibraryTitle(entry).." "..entry.key):lower():find(query,1,true)~=nil
        end,
        add=function(path,entry,index) return env.change(RM.AddCondition,entry.kind,path,entry.make(),index) end,
        replace=function(path,entry) return env.change(RM.SetCondition,path,entry.make()) end,
        setMatch=function(path,value) return env.change(RM.SetMatch,value,path) end,
        addGroup=function(path) return env.change(RM.AddGroup,path) end,
        move=function(path,group,index) return env.change(RM.MoveNode,path,group,index) end,
        canMove=env.canMove,
        canAdd=function(path)
            local view=env.view()
            if not view or #path+1>RM.MAX_DEPTH or view.counts.conditions>=RM.MAX_CONDITIONS then return false,"No room in this group" end
            return true
        end,
        duplicate=function(path) return env.change(RM.DuplicateNode,path) end,
        remove=function(path) return env.change(RM.RemoveNode,path) end,
    }
end

function F.Build(parent, width, height, env)
    return E.Conditions(parent,width,height,F.Adapter(env))
end
