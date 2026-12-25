-- Loot roll and junk marking rules: adapters for the shared rule editor (RuleEditor.lua), with their card preview,
-- bag tests and protections.
local R=TwichUI
local S,K,C=R.SettingsCenter,R.SettingsKit,R.DesignComponents
local U,E=S.Components,S.Components.RuleEditor
local icons={
    group="INV_Misc_Note_01",quality="INV_Misc_Gem_Emerald_02",class="INV_Chest_Cloth_21",
    kind="INV_Misc_Bag_10",armor="INV_Chest_Plate01",equip="INV_Sword_04",family="INV_Misc_Box_01",
    bind="INV_Misc_Key_03",context="INV_Misc_Map_01",equippable="INV_Chest_Cloth_08",
    wearable="INV_Chest_Cloth_08",upgrade="INV_Jewelry_Ring_03",item="INV_Misc_Bag_08",
    recipe="INV_Scroll_03",unlearnedRecipe="INV_Scroll_03",vendor="INV_Misc_Coin_01",
    classReagent="INV_Misc_Dust_02",profession="Trade_BlackSmithing",professionMaterial="INV_Ingot_03",
    tool="INV_Hammer_20",camping="INV_Misc_Campfire",mageScroll="INV_Scroll_05",
}
-- cond: a specific item shows its own picture rather than the kind's.
-- What each kind of condition looks at, for the condition library's second line. The full sentence is its tooltip.
local ABOUT={
    quality="How rare the item is",class="Weapon, armor and so on",armor="Cloth, leather, mail or plate",
    equippable="Whether you can wear it",equip="Where it is worn",recipe="Known or unlearned",item="One item you name",
    family="A group of related items",bind="How it binds to you",upgrade="Better than your gear",context="Where the drop happens",
    kind="Gear, materials and so on",vendor="Workshop's advice",wearable="Whether you can wear it",classReagent="Your class's reagents",
    profession="Used by your recipes",unlearnedRecipe="A recipe you can learn",professionMaterial="Your professions' materials",
    tool="Profession tools",camping="Camping supplies",mageScroll="Scrolls mages can use",
}
local function ConditionIcon(kind,cond)
    local id=kind=="item" and cond and tonumber(cond.id)
    local own=id and id>0 and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    return own or "Interface\\Icons\\"..(icons[kind] or "INV_Misc_Note_01")
end
local lootSampleFacts={quality=2,classID=4,subClassID=1,equipLoc="INVTYPE_CHEST",equippable=true,bindType=2,context={instanceType="party"}}
local junkSampleFacts={kind="gear",quality=0,vendor=true,wearable=true,upgrade=false}
local function LootVerdict(v)
    if v==true or v==R.LootRules.MATCH then return "success" end
    if v==false or v==R.LootRules.NO then return "failure" end
    return "unknown"
end
local function JunkVerdict(v) return v==nil and "unknown" or v and "success" or "failure" end


local function Options(rows)
    local out={}
    for _,row in ipairs(rows) do out[#out+1]={value=row[1],label=row[2]} end
    return out
end
local function Drop(p,w,x,y,width,choices,value,change,emptyLabel)
    return U.Place(C.Dropdown(w.ctx,p,width,choices,value,change,{searchable=true,emptyLabel=emptyLabel or "Choose…"}),p,x,y,width,30)
end
local function Label(p,name,x,y,width)
    return U.Text(p,name,"controlLabel",x,y,width)
end
local function Show(ok,why)
    if not ok and why then R.Print("%s",tostring(why)) end
    if not ok and not why then R.Print("This change was refused by the rule model.") end
end

local function QualityNames()
    local out={}
    for i=0,5 do out[#out+1]={i,R.LootRules.QualityName(i)} end
    return out
end
local function MapChoices(order,names)
    local out={}
    for _,key in ipairs(order) do out[#out+1]={key,names[key]} end
    return Options(out)
end


local function Generation() return R.Profiles.Generation() end
local function Writable(profile) return not S.reviewPrivacy and profile==Generation() end
local function RulesFor(section) return function(row) return row.section and row.section:GetName()==section end end

local STUDIO_HEIGHT,LOOT_HEIGHT=668,612   -- a Rule Studio page inside a tab (loot rules have a taller page header)
local function Capital(text) return (tostring(text or ""):gsub("^%l",string.upper)) end

local function LootPanel(parent,width,w)
    local LR,Ru=R.LootRolls,R.LootRules
    local samples={
        {id="review-loot",name="Greed on uncommon equipment",enabled=false,action="greed",display="expanded",match="all",delay=3,result=true,
            conditions={{type="quality",op="is",value=2},{type="group",match="any",conditions={{type="class",value="equipment"},{type="quality",op="is",value=3}}}}},
        {id="review-loot-2",name="Pass on known recipes",enabled=false,action="pass",display="none",match="all",delay=3,result=true,conditions={{type="recipe",mode="known"}}},
    }
    local function List() return S.reviewPrivacy and samples or LR.List() end
    local function Find(id) for _,rule in ipairs(List()) do if rule.id==id then return rule end end end
    -- The fields the editor owns; what LR.Rule derives from them is worked out again for the draft.
    local function Editable(rule)
        if not rule then return nil end
        return {id=rule.id,name=rule.name,enabled=rule.enabled,action=rule.action,display=rule.display,match=rule.match,delay=rule.delay,
            result=rule.result,artwork=rule.artwork,conditions=rule.conditions}
    end
    local session,ws
    local function Draft() return session:Value() end
    session=E.Session(w,{noun="loot rule",
        first=function() local rule=List()[1];return rule and rule.id end,
        load=function(id) return Editable(Find(id)) end,
        store=function(id,value,base) return LR.SaveRule(id,value,base) end,
        -- The card preview shows the rule as it is being edited.
        changed=function()
            local draft=Draft()
            local shown=draft and E.Copy(draft)
            if shown then shown.summary,shown.incomplete=Ru.Summary(shown),Ru.Incomplete(shown) end
            w.currentLootRule=shown
        end})
    local function Set(field,tag) return function(value) session:Edit(function(rule) rule[field]=value end,tag) end end
    local function Get(field) return function() local rule=Draft();return rule and rule[field] end end
    local ICON={need="lootNeed",greed="lootGreed",pass="lootPass"}
    local function Icon(rule) return R.Icons.Path(ICON[rule.action] or "lootRolls",24) end
    local function Saved(fn,...)
        if S.reviewPrivacy or not R.Profiles.Available() then return end
        return session:Say(fn(...))
    end
    local function Duplicate()
        local id=session:Id()
        session:Navigate(function()
            local ok,copy=LR.Duplicate(id)
            if ok then session:Open(copy) end
            session:Say(ok,copy)
        end)
    end
    local function Remove()
        local id=session:Id()
        U.Confirm(w,"Remove this loot rule?",function()
            if session:Id()~=id then return end
            session:Close();session:Say(LR.Delete(id))
        end,{title="Remove rule",accept="Remove"})
    end
    local function Menu()
        local can=session:Editable()
        return {{label="Duplicate",disabled=not can,action=Duplicate},{label="Remove rule",destructive=true,disabled=not can,action=Remove}}
    end
    local create={}
    for _,template in ipairs(LR.TEMPLATES) do
        local key=template.key
        create[#create+1]={label=template.label,action=function()
            if S.reviewPrivacy then return end
            session:Navigate(function()
                local ok,id=LR.Create(key)
                if ok then session:Open(id) end
                session:Say(ok,id)
            end)
        end}
    end

    local ops=E.TreeOps({root=Draft,key="conditions",edit=function(fn) return session:Edit(fn) end,
        limits={conditions=Ru.MAX_CONDITIONS,groups=Ru.MAX_GROUPS,depth=Ru.MAX_DEPTH}})
    local function Problem(node) return node.type~="group" and Ru.CheckCondition(node) or nil end
    local function Phrase(node)
        local kind=Ru.TYPES[node.type]
        if not kind then return "Unsupported condition" end
        if Problem(node) then return "Choose what this checks" end
        local words=(node.type=="context" and "" or "the item ")..kind.phrase(node)
        return node.negate and "Not when "..words or Capital(words)
    end
    local function Fields(entry)
        local c,path=entry.cond,entry.path
        local function Change(key) return function(value)
            return ops.set(path,function(node)
                node[key]=value
                if key~="negate" and Ru.CheckCondition(node) then return false,Ru.CheckCondition(node) end
            end)
        end end
        local out={{kind="choice",label="Match",choices={{value=false,label="Matches"},{value=true,label="Does not match"}},value=c.negate==true,set=Change("negate")}}
        local function Choice(label,key,choices) out[#out+1]={kind="choice",label=label,choices=Options(choices),value=c[key],set=Change(key)} end
        if c.type=="quality" then Choice("Comparison","op",Ru.QUALITY_OPS) end
        if c.type=="recipe" then Choice("Recipe","mode",Ru.RECIPE_CHOICES) end
        local values=({quality=QualityNames(),class=Ru.CLASS_CHOICES,armor=Ru.ARMOR_CHOICES,equip=Ru.EQUIP_CHOICES,family=Ru.FAMILY_CHOICES,
            bind=Ru.BIND_CHOICES,context=Ru.CONTEXT_CHOICES,equippable={{true,"Can equip"},{false,"Cannot equip"}},upgrade={{true,"Potential upgrade"},{false,"Not an upgrade"}}})[c.type]
        if values then Choice("Value","value",values) end
        if c.type=="item" then
            out[#out+1]={kind="entity",entity="item",label="Item",value=c.id,set=function(id)
                return ops.set(path,function(node) node.id=id;node.name=GetItemInfo and GetItemInfo(id) or "" end)
            end}
        end
        return out
    end
    local library={}
    for _,kind in ipairs(Ru.ORDER) do library[#library+1]={key=kind,name=Ru.TYPES[kind].label,brief=ABOUT[kind],blurb=Phrase(Ru.NewCondition(kind))} end
    local function SampleOptions() return {allowUpgrade=LR.Get("autoUpgrade")} end

    -- Rule Studio's test column: the draft against a made-up drop, or against a real item's facts. Every answer is
    -- Ru.EvalCondition / Ru.EvalRule, the ones a roll uses; nothing is rolled.
    local scenarioItem
    local FACT={quality="Item quality",class="Item type",armor="Armor type",equippable="Can I equip it",equip="Equipment slot",
        recipe="Profession recipe",item="Which item",family="Item family",bind="Binding",upgrade="Upgrade",context="Where you are"}
    local FAMILY_SAMPLE={none=1,["waylaid-crates"]=248549,["craftsmans-writs"]=248206}
    local RECIPE={none="Not a recipe",learnable="Mine, can learn now",known="Mine, already known",other="Another profession's"}
    local PLACE={none="Out in the world",party="In a dungeon",raid="In a raid"}
    local function Choices(kind,view)
        local out={}
        local function Add(value,label) out[#out+1]={value=value,label=label} end
        -- the sample drop's value comes first: it is what an untouched choice shows
        local function Listed(list,typical,skip)
            for _,c in ipairs(list) do if c[1]==typical then Add(tostring(c[1]),c[2]) end end
            for _,c in ipairs(list) do if c[1]~=typical and c[1]~=skip then Add(tostring(c[1]),c[2]) end end
        end
        if kind=="quality" then
            local names={};for i=0,5 do names[#names+1]={i,Ru.QualityName(i)} end
            Listed(names,lootSampleFacts.quality)
        elseif kind=="class" then Listed(Ru.CLASS_CHOICES,lootSampleFacts.classID,"equipment")
        elseif kind=="armor" then Listed(Ru.ARMOR_CHOICES,lootSampleFacts.subClassID);Add("none","Not armor")
        elseif kind=="equip" then Listed(Ru.EQUIP_CHOICES,lootSampleFacts.equipLoc)
        elseif kind=="equippable" then Add("yes","I can equip it");Add("no","I can't equip it")
        elseif kind=="recipe" then for _,k in ipairs({"none","learnable","known","other"}) do Add(k,RECIPE[k]) end
        elseif kind=="item" then
            Add("1","Some other item")
            for _,entry in ipairs(view.leaves) do
                local c=entry.cond
                if c.type=="item" and type(c.id)=="number" and c.id>0 then Add(tostring(c.id),(c.name and c.name~="") and c.name or "Item #"..c.id) end
            end
        elseif kind=="family" then Add("none","Neither");for _,c in ipairs(Ru.FAMILY_CHOICES) do Add(c[1],c[2]) end
        elseif kind=="bind" then Add("2","Binds when equipped");Add("1","Binds when picked up")
        elseif kind=="upgrade" then Add("no","Not an upgrade");Add("yes","A potential upgrade")
        elseif kind=="context" then for _,k in ipairs({"party","none","raid"}) do Add(k,PLACE[k]) end end
        Add("unknown","Game has not said")
        return out
    end
    local function Facts(picks)
        local f=E.Copy(lootSampleFacts)
        f.itemID,f.recipe,f.upgrade=1,{isRecipe=false},false
        -- a kind of item first, so that an armor choice can then say it is armor
        for _,kind in ipairs({"class","quality","armor","equip","equippable","recipe","family","item","bind","upgrade","context"}) do
            local v=picks and picks[kind]
            if v then
                local gone=v=="unknown"
                if kind=="quality" then f.quality=tonumber(v)
                elseif kind=="class" then
                    f.classID=tonumber(v)
                    if f.classID~=2 and f.classID~=4 then f.equipLoc,f.equippable="",false end
                    if f.classID==9 then f.recipe={isRecipe=true,profession=true,known=false,canLearn=true} end
                elseif kind=="armor" then
                    if gone then f.subClassID=nil elseif v=="none" then if f.classID==4 then f.classID=0 end
                    else f.classID,f.subClassID=4,tonumber(v) end
                elseif kind=="equip" then f.equipLoc=not gone and v or nil
                elseif kind=="equippable" then if gone then f.equippable=nil else f.equippable=v=="yes" end
                elseif kind=="recipe" then
                    if gone then f.recipe=nil elseif v=="none" then f.recipe={isRecipe=false}
                    else f.classID,f.recipe=9,{isRecipe=true,profession=v~="other",known=v=="known",canLearn=v=="learnable"} end
                elseif kind=="family" or kind=="item" then
                    if gone then f.itemID=nil elseif kind=="family" then f.itemID=FAMILY_SAMPLE[v]
                    elseif v~="1" or not (picks.family and picks.family~="none") then f.itemID=tonumber(v) end
                elseif kind=="bind" then f.bindType=tonumber(v)
                elseif kind=="upgrade" then if gone then f.upgrade=nil else f.upgrade=v=="yes" end
                elseif kind=="context" then f.context=not gone and {instanceType=v} or nil end
            end
        end
        return f
    end
    local function Said(kind,obs)
        local function Listed(list,value) for _,c in ipairs(list) do if c[1]==value then return c[2] end end end
        if kind=="quality" then return obs.quality and Ru.QualityName(obs.quality)
        elseif kind=="class" then return obs.classID and Ru.ClassName(obs.classID)
        elseif kind=="armor" then return obs.classID and (obs.classID==4 and obs.subClassID and Ru.ArmorName(obs.subClassID) or "Not armor")
        elseif kind=="equip" then return obs.equipLoc and (Listed(Ru.EQUIP_CHOICES,obs.equipLoc=="INVTYPE_ROBE" and "INVTYPE_CHEST" or obs.equipLoc) or "No slot")
        elseif kind=="equippable" then if obs.equippable~=nil then return obs.equippable and "I can equip it" or "I can't equip it" end
        elseif kind=="recipe" then
            local r=obs.recipe;if not r then return nil end
            if not r.isRecipe then return RECIPE.none end
            if r.known then return RECIPE.known end
            return r.profession==false and RECIPE.other or r.canLearn and RECIPE.learnable or "A recipe"
        elseif kind=="item" then return obs.name
        elseif kind=="family" then return obs.itemID and "Read from the item"
        elseif kind=="bind" then return obs.bindType and (obs.bindType==1 and "Binds when picked up" or obs.bindType==2 and "Binds when equipped" or "Does not bind")
        elseif kind=="upgrade" then if obs.upgrade~=nil then return obs.upgrade and "A potential upgrade" or "Not an upgrade" end
        elseif kind=="context" then return obs.context and (PLACE[obs.context.instanceType] or "Out in the world") end
    end
    local function Answer(v) if v==true or v==Ru.MATCH then return "success" end;if v==false or v==Ru.NO then return "failure" end;return "unknown" end
    local function Run(view,obs,observed)
        local opts=SampleOptions()
        local path={}
        local function Walk(list,depth)
            for _,entry in ipairs(list) do
                local node={at=table.concat(entry.path,"."),depth=depth,group=entry.group==true,
                    state=Answer(Ru.EvalCondition(entry.raw,obs,opts))}
                if not entry.group then
                    local c=entry.cond
                    node.input,node.text=c.type,FACT[c.type]
                    node.detail=Phrase(c)
                    node.observed=observed and Said(c.type,obs) or nil
                    if c.type=="upgrade" and not opts.allowUpgrade then node.detail="Upgrades only count once Automatic rolling is allowed to use them." end
                    node.paint=function(icon) icon:Paint(function(texture,size) E.Texture(texture,ConditionIcon(c.type,c),size) end) end
                end
                path[#path+1]=node
                if entry.children then Walk(entry.children,depth+1) end
            end
        end
        Walk(view.conditions,1)
        local rule=Draft()
        local result=Answer(rule and Ru.EvalRule(rule,obs,opts))
        local out={result=result,path=path,
            words=result=="success" and "Rule applies" or result=="failure" and "Rule does not apply" or "Cannot be decided",
            why=result=="unknown" and (rule and Ru.Incomplete(rule) or "A part of the drop is not known, so no roll is made.") or nil}
        -- rules are tried from the top: an earlier one may take the item first
        if result=="success" then
            for _,saved in ipairs(List()) do
                if saved.id==session:Id() then break end
                if saved.enabled==true and saved.action~="none" and not Ru.Incomplete(saved) and Ru.EvalRule(saved,obs,opts)~=Ru.NO then
                    out.visible={state="failure",words="An earlier rule comes first: "..saved.name}
                    break
                end
            end
        end
        return out
    end
    local scenario={
        inputs=function(view)
            local out,seen={},{}
            for _,entry in ipairs(view.leaves) do
                local kind=entry.cond.type
                if FACT[kind] and not seen[kind] then
                    seen[kind]=true
                    out[#out+1]={key=kind,label=FACT[kind],choices=Choices(kind,view)}
                end
            end
            return out
        end,
        run=function(view,picks) return Run(view,Facts(picks)) end,
        nowLabel="A real item",live=false,
        extra=function(host,pw,changed)
            local box=C.Frame(w.ctx,"Frame",host)
            local _,h=E.ItemPicker(box,w,0,0,pw,{prompt="Search, paste or drop an item",
                onSelect=function(entity) scenarioItem=entity and entity.id;changed() end,
                onClear=function() scenarioItem=nil;changed() end})
            box:SetSize(pw,h)
            return box
        end,
        now=function(view)
            local obs=not S.reviewPrivacy and scenarioItem and R.LootRoll and R.LootRoll.ObserveItem(scenarioItem)
            local out=Run(view,obs or {},true)
            if not obs then out.result,out.words,out.why="unknown",scenarioItem and "The game has not sent this item yet" or "Choose an item",nil end
            return out
        end,
    }
    -- the roll card as this rule would show it
    local sample="auto"
    local preview={height=180,
        surface=function(host)
            local box=C.Frame(w.ctx,"Frame",host);box:SetSize(1,1)
            box.card=R.LootCards.NewCard(box,{preview=true})
            box.card.body:EnableMouse(false);box.card.iconHit:EnableMouse(false);box.card.close:EnableMouse(false);box.card.toggle:EnableMouse(false)
            for _,button in pairs(box.card.buttons) do button:EnableMouse(false) end
            -- the card's other moments: waiting, rolled, a manual roll and so on
            box.pick=Drop(box,w,0,0,200,Options(R.LootCards.SAMPLES),sample,function(value)
                sample=value;box.Paint()
            end)
            return box
        end,
        draw=function(box,_,maxW,maxH)
            box:SetSize(maxW,maxH+12);U.Place(box.pick,box,0,0,maxW)
            box.Paint=function()
                local h=R.LootCards.Draw(box.card,R.LootCards.SampleView(sample,w.currentLootRule))
                local scale=math.min(1,maxW/box.card:GetWidth(),(maxH-30)/h)
                box.card:SetScale(scale);box.card:ClearAllPoints();box.card:SetPoint("TOP",box,"TOP",0,-42/scale)
            end
            box.Paint()
        end}

    ws=U.RuleStudio.Workspace(parent,width,LOOT_HEIGHT,w,{noun="rule",
        empty="Choose a loot rule, or create one to begin.",
        present=function() return Draft()~=nil end,
        shelf={title="Rule priority",noun="rule",create={label="+ New loot rule",choices=create},
            empty="No loot rules yet. Create one to begin.",
            items=function()
                local out={}
                for _,saved in ipairs(List()) do
                    local mine=saved.id==session:Id()
                    local rule=mine and Draft() or saved
                    local problem=Ru.Incomplete(rule)
                    out[#out+1]={id=saved.id,name=rule.name,enabled=rule.enabled,selected=mine,locked=S.reviewPrivacy==true,
                        detail=problem and "Needs attention" or rule.action~="none" and "Rolls "..Ru.ACTION_LABEL[rule.action] or "Card only",
                        tone=problem and "warning" or nil,
                        paint=function(texture,size) E.Artwork(texture,rule.artwork,size,Icon(rule)) end}
                end
                return out
            end,
            select=function(id) session:Choose(id) end,
            toggle=function(id,on)
                if id==session:Id() then Set("enabled")(on) else Saved(LR.SetEnabled,id,on) end
            end,
            menu=Menu,
            prepareMenu=function(id,open)
                if id==session:Id() then open() else session:Navigate(function() session:Open(id);w:Refresh();open() end) end
            end,
            details=true,move=function(id,position) Saved(LR.MoveTo,id,position) end},
        header={noun="rule",maxLetters=Ru.MAX_NAME,name=Get("name"),
            detail=function()
                local rule=Draft()
                if rule.action=="none" then return "Never rolls · "..Ru.DISPLAY_LABEL[rule.display].." card" end
                return ("Chooses %s after %s seconds"):format(Ru.ACTION_LABEL[rule.action] or "nothing",tostring(rule.delay))
            end,
            paint=function(texture,size) local rule=Draft();E.Artwork(texture,rule.artwork,size,Icon(rule)) end,
            openArtwork=function()
                E.OpenArtwork(w,{key=function() return session:Id() end,selection=Get("artwork"),current=function() return session:Editable() end,
                    automatic=function() return Icon(Draft()) end,
                    apply=function(ref)
                        local art=ref and R.Artwork.Check(ref)
                        if ref and not art then return false,"That icon isn't valid." end
                        if art and art.kind=="automatic" then art=nil end
                        return session:Edit(function(rule) rule.artwork=art end)
                    end})
            end,
            rename=function(text)
                return session:Edit(function(rule)
                    text=text:gsub("^%s+",""):gsub("%s+$","")
                    if text=="" or #text>Ru.MAX_NAME or text:find("[%c|]") then return false,("A name is 1 to %d characters."):format(Ru.MAX_NAME) end
                    rule.name=text
                end)
            end,
            enabled=Get("enabled"),toggle=Set("enabled"),canEdit=function() return session:Editable() end,menu=Menu},
        conditions={
            words={root="When an item drops",empty="Choose a loot rule to edit its conditions.",
                emptyConditions="No conditions yet. Add one to say which drops this rule is for.",reaches="Rule applies",stops="Next rule is tried"},
            outcome={title=function()
                    local rule=Draft()
                    if rule.action~="none" then return "Roll "..Ru.ACTION_LABEL[rule.action] end
                    return rule.display=="collapsed" and "Collapse the card" or rule.display=="expanded" and "Expand the card" or "Choose what happens"
                end,
                detail=function() return "What this rule does" end,tip="Click to change the roll and the card.",
                open=function() ws:ReviewTab("roll") end,
                paint=function(texture,size) E.Texture(texture,Icon(Draft()),size) end},
            scenario=scenario,preview=preview,
            -- "does not match" is this feature's exclude: the badge says it, so the phrase stays positive
            exclude={get=function(entry) return entry.cond.negate==true end,
                set=function(entry,on) return ops.set(entry.path,function(node) node.negate=on or nil end) end},
            short=function(entry)
                local positive=E.Copy(entry.cond);positive.negate=nil
                return Phrase(positive)
            end,
            view=function()
                local rule=Draft()
                if not rule then return nil end
                return E.View(rule,rule.id,{match=function(node) return node.match end,why=Problem,
                    children=function(node) if node==rule or node.type=="group" then return node.conditions or {} end end})
            end,
            identity=function() return session:Id() end,history=function() return session.draft:History() end,
            step=function(redo) return session:Step(redo) end,status=function(words) session:Note(words) end,
            title=function(entry) local kind=Ru.TYPES[entry.cond.type];return kind and kind.label or "Unsupported condition" end,
            sentence=function(entry) return Phrase(entry.cond) end,
            art=function(texture,entry,size) E.Texture(texture,ConditionIcon(entry.cond.type,entry.cond),size) end,
            fields=Fields,incomplete=function(entry) return entry.cond and Problem(entry.cond)~=nil end,
            verdict=function(entry) return LootVerdict(Ru.EvalCondition(entry.raw,lootSampleFacts,SampleOptions())) end,
            summary=function() return Ru.Summary(Draft()) end,
            entries=function() return library end,entryTitle=function(entry) return entry.name end,
            entryBrief=function(entry) return entry.brief end,entryBlurb=function(entry) return entry.blurb or entry.brief end,
            entryArt=function(texture,entry,size) E.Texture(texture,ConditionIcon(entry.key),size) end,
            entryIcon=function(entry) return ConditionIcon(entry.key) end,
            entryMatches=function(entry,query) return (entry.name.." "..entry.brief.." "..(entry.blurb or "")):lower():find(query,1,true)~=nil end,
            add=function(path,entry,index) return ops.add(path,Ru.NewCondition(entry.key),index) end,
            replace=function(path,entry)
                return ops.set(path,function(node)
                    local made=Ru.NewCondition(entry.key);made.negate=node.negate
                    wipe(node);for key,value in pairs(made) do node[key]=value end
                    return true
                end)
            end,
            setMatch=ops.setMatch,addGroup=ops.addGroup,move=ops.move,canMove=ops.canMove,canAdd=ops.canAdd,
            duplicate=ops.duplicate,remove=ops.remove,
        },
        panels={{key="roll",label="Roll & card",build=function(host,pw,ph)
            local form=E.Form(host,pw,ph)
            local function Can() return session:Editable() end
            form:Heading("When this rule matches")
            form:Choice("Automatic choice",MapChoices({"none","need","greed","pass"},Ru.ACTION_LABEL),Get("action"),Set("action"),{enabled=Can})
            form:Choice("Card presentation",MapChoices({"none","expanded","collapsed"},Ru.DISPLAY_LABEL),Get("display"),Set("display"),{enabled=Can})
            form:Stepper("Roll delay in seconds",1,15,.1,Get("delay"),Set("delay","delay"),{enabled=Can,
                tip="How long the card waits before the choice is made. You can always stop it."})
            form:Switch("Show result on card",Get("result"),Set("result"),{enabled=Can})
            form:Note("Automatic rolling also needs its own switches under Automatic rolling. An unknown result never makes a roll.")
            return form
        end}},
        history=function() return session.draft:History() end,
        save=function() session:Save() end,discard=function() session:Discard() end,
        canSave=function() return session:Editable() end,
        status=function() local rule=Draft();return session:Status(rule and Ru.Incomplete(rule)) end,
    })
    U.Place(ws,parent,0,0)
    session.commit=function() ws:Commit() end
    local function Refresh() session:Sync();ws:Refresh();parent:SetHeight(LOOT_HEIGHT) end
    U.OnRefresh(parent,Refresh);Refresh()
    w.review.drag=function() return ws.shelf:ReviewDrag() end
    w.review.dragClear=function() ws.conditions:ClearDrag();return ws.shelf:ClearDrag() end
    function w:ReorderReviewDetails() return ws.shelf:ReviewDetails() end
    w.review.ruleStudio=function() return ws.conditions.studio end
    w.review.ruleLibrary=function() ws:ReviewTab("conditions");return ws.conditions:Review("library") end
    w.review.selectedCondition=function(index) ws:ReviewTab("conditions");return ws.conditions:Review("edit",index) end
    return parent:GetHeight()
end

local function JunkPanel(parent,width,w)
    local JS,L=R.JunkSession,R.WorkshopLauncher
    local T=L.JunkTree
    local profile,owned,lastId,lastTest,surveying,testItem,notice,ws
    local function CancelSurvey()
        if surveying and R.Workshop and R.Workshop.Junk then R.Workshop.Junk.CancelSurvey();surveying=nil end
    end
    local sample={type="group",match="all",children={{type="kind",value="gear"},{type="quality",min=0,max=1},
        {type="group",match="any",children={{type="vendor",value=true},{type="upgrade",value=false}}}}}
    local sampleRows={{index=1,name="Poor-quality gear",on=false,kind="armor"},{index=2,name="Vendor materials",on=false,kind="professionMaterial"}}
    local function Tree() if S.reviewPrivacy then return sample end;return owned and JS.Tree() or nil end
    local function CanEdit() return Writable(profile) and owned and JS.Active() end
    local function Dirty() return CanEdit() and (JS.Dirty() or JS.IsNew()) end
    local function Say(ok,why)
        notice=not ok and (why or "This change was refused.") or nil
        S.Refresh()
        return ok
    end
    -- One edit of the session's draft. Its operations return a node or true, or false and the reason.
    local function Do(fn,...)
        if not CanEdit() then return false end
        local ok,why=fn(...)
        Say(ok,why)
        return ok
    end
    local function Count(node)
        if type(node)~="table" then return 0 end
        if node.type~="group" then return 1 end
        local n=0
        for _,child in ipairs(node.children or {}) do n=n+Count(child) end
        return n
    end
    local function Rows()
        local out={}
        local saved=not S.reviewPrivacy and L.JunkRules()
        local kindIcons={gear="armor",materials="professionMaterial",recipes="recipe",consumables="kind"}
        for _,r in ipairs(S.reviewPrivacy and sampleRows or JS.Rows()) do
            local rule=saved and saved[r.index]
            local kind=r.kind or rule and kindIcons[rule.kind] or "vendor"
            if rule and rule.free and rule.tree then
                local first=rule.tree.children and rule.tree.children[1]
                if first then kind=first.type=="kind" and (kindIcons[first.value] or "kind") or first.type end
            end
            out[#out+1]={id=r.index,name=r.name,enabled=r.on==true,artwork=r.artwork,icon=ConditionIcon(kind),count=Count(rule and T.Effective(rule) or sample)}
        end
        return out
    end
    local function Selected() if S.reviewPrivacy then return 1 end;if owned and JS.Active() and not JS.IsNew() then return JS.Index() end end
    local function AutomaticIcon()
        for _,row in ipairs(Rows()) do if row.id==Selected() then return row.icon end end
        return ConditionIcon("vendor")
    end
    local function Paint(texture,size) E.Artwork(texture,not S.reviewPrivacy and JS.Artwork() or nil,size,AutomaticIcon()) end
    local function SaveDraft()
        if ws then ws:Commit() end
        if not CanEdit() then return false end
        local ok,why=JS.Save()
        if ok then lastId=JS.Index() end
        return Say(ok,why)
    end
    -- Edits are saved, discarded or kept before anything else opens, only while the same draft is still open.
    local function Request(action)
        ws:Commit()
        if not Dirty() then return true end
        local gen,index,rev=profile,JS.Index(),JS.Revision()
        local function Current() return CanEdit() and profile==gen and JS.Index()==index and JS.Revision()==rev end
        E.ConfirmLeave(w,"junk rule",function() return Current() and SaveDraft() end,
            function() if Current() then JS.Cancel();owned=nil end end,function() if not Dirty() then action() end end)
        return false
    end
    local function Navigate(action) if Request(action) then action() end end
    local function Open(id,template)
        if not Writable(profile) then return end
        if JS.Active() and not owned then Say(false,"Finish the open junk rule designer first.");return end
        if id and id==Selected() then return end
        local gen=profile
        Navigate(function()
            if not Writable(gen) then return end
            if owned then JS.Cancel() end
            local ok,why
            if id then owned=JS.Begin(id);lastId=id;ok=owned
            else
                owned=JS.BeginNew();ok=owned;why="No more rules can be added."
                if owned and template then ok,why=JS.Template(template) end
            end
            Say(ok,why)
        end)
    end
    local function Copy() if CanEdit() then ws:Commit();Say(JS.BeginCopy()) end end
    local function Remove()
        if not CanEdit() then return end
        local gen,index,revision=profile,JS.Index(),JS.Revision()
        U.Confirm(w,"Remove this rule?",function()
            if CanEdit() and gen==profile and index==JS.Index() and revision==JS.Revision() then
                local ok,why=JS.Delete()
                if ok then owned=nil;lastId=nil end
                Say(ok,why)
            end
        end,{title="Remove rule",accept="Remove"})
    end
    local function Menu()
        return {{label="Duplicate as new draft",disabled=not CanEdit(),action=Copy},{label="Remove rule",destructive=true,disabled=not CanEdit(),action=Remove}}
    end
    local create={{label="New custom rule",action=function() Open(nil) end}}
    for _,template in ipairs(JS.TEMPLATES) do
        local key=template.key
        create[#create+1]={label=template.name,action=function() Open(nil,key) end}
    end

    local function Children(node) return node.type=="group" and node.children or nil end
    local function Node(path)
        local node=Tree()
        for _,i in ipairs(path) do node=node and node.children and node.children[i] end
        return node
    end
    local function PathOf(node) return E.PathOf(Tree(),node,Children) end
    -- The tree model takes a place counted before the node is lifted out.
    local function Slot(path,group,index)
        if index and E.Key(E.Parent(path))==E.Key(group) and index>path[#path] then return index+1 end
        return index
    end
    local kinds={{"kind","Item type"},{"quality","Quality"},{"armor","Armor type"},{"vendor","Vendor recommendation"},{"wearable","Can equip"},
        {"upgrade","Upgrade"},{"classReagent","Class reagent"},{"profession","Profession"},{"unlearnedRecipe","Unlearned recipe"},
        {"professionMaterial","Profession material"},{"tool","Tool"},{"camping","Camping gear"},{"mageScroll","Mage scroll"}}
    local names,library={},{}
    for _,row in ipairs(kinds) do
        names[row[1]]=row[2]
        local example=Capital(T.Phrase(JS.Make(row[1])))
        library[#library+1]={key=row[1],name=row[2],brief=ABOUT[row[1]] or example,blurb=example}
    end
    local function Fields(entry)
        local n,path,out=entry.cond,entry.path,{}
        local function Add(label,key,choices)
            out[#out+1]={kind="choice",label=label,choices=Options(choices),value=n[key],set=function(value) return Do(JS.Set,Node(path),key,value) end}
        end
        if n.type=="quality" then Add("Minimum","min",QualityNames());Add("Maximum","max",QualityNames())
        elseif n.type=="armor" then Add("Armor","value",{{"cloth","Cloth"},{"leather","Leather"},{"mail","Mail"},{"plate","Plate"},{"shield","Shield"},{"other","Other"}})
        elseif n.type=="kind" then Add("Type","value",{{"gear","Gear"},{"materials","Materials"},{"recipes","Recipes"},{"consumables","Consumables"},{"other","Other"},{"fish","Fish"},{"meat","Meat"}})
        elseif type(n.value)=="boolean" then Add("Match","value",{{true,"Is"},{false,"Is not"}}) end
        return out
    end

    -- Tests the draft against real bag items. Nothing is marked.
    local test,picker
    local function Inspect()
        if not CanEdit() or not testItem then return end
        local junk=R.Workshop and R.Workshop.Junk
        local at=junk and junk.Find(testItem)
        if not at then test:SetText(junk and "Choose an item in your bags." or "Load Item Advisor to test bag items.");return end
        local res=junk.Inspect(at.bag,at.slot,JS.TestRule())
        local outcome=res and (res.verdict or res.state) or "unknown"
        local detail=res and (res.why or res.block)
        if not detail and res and (res.reserved or 0)>0 then detail="reserved for crafting" end
        if not detail and res and res.touched then detail="manually unmarked in this session" end
        test:SetText("Draft test · "..tostring(outcome)..(detail and (" · "..detail) or ""))
    end
    local function BuildTesting(host,pw)
        local testing=C.Frame(w.ctx,"Frame",host)
        U.Section(testing,"Test a carried item",0,0,pw)
        local pickerHeight
        picker,pickerHeight=E.ItemPicker(testing,w,0,28,pw,{prompt="Choose a carried item",
            onSelect=function(entity) testItem=entity and entity.id;test:SetText("");Inspect() end,
            onClear=function() testItem=nil;test:SetText("") end})
        local y=28+pickerHeight+8
        local inspect=U.Button(testing,"Inspect again",0,y,110,Inspect,nil,30)
        E.Fit(inspect,110)
        local survey=U.Button(testing,"Survey bags",0,y,110,function()
            if not CanEdit() or not (R.Workshop and R.Workshop.Junk) then test:SetText("Load Item Advisor to survey bags.");return end
            local gen,rev,index=profile,JS.Revision(),JS.Index()
            test:SetText("Surveying carried items…");surveying=true
            R.Workshop.Junk.Survey(JS.TestRule(),function(res)
                surveying=nil
                if CanEdit() and gen==profile and rev==JS.Revision() and index==JS.Index() and testing:IsVisible() then
                    test:SetText(res.unavailable and "Bag survey unavailable" or ("Bag survey · %d match · %d unknown · %d protected · %d blocked"):format(res.match,res.unknown,res.protected,res.blocked))
                end
            end)
        end,nil,30)
        E.Fit(survey,110);U.Place(survey,testing,inspect:GetWidth()+8,y)
        test=U.Text(testing,"","body",0,y+42,pw)
        U.Text(testing,"The test reads this draft as if it were enabled, with the Never mark list and every item protection applied. It marks nothing.","supporting",0,y+92,pw)
        function testing:Refresh() inspect:SetEnabled(CanEdit()==true);survey:SetEnabled(CanEdit()==true) end
        return testing
    end

    -- Rule Studio's test column: the draft against made-up item facts, or against one item in the bags. The answers
    -- come from the same JunkTree.Eval and Junk.Inspect that marking uses; nothing is marked.
    local scenarioItem,scenarioRead
    local function Answer(v) return v==nil and "unknown" or v and "success" or "failure" end
    local function FactChoices(kind)
        local out={}
        local function Add(value,label) out[#out+1]={value=value,label=label} end
        -- the typical item's value comes first: it is what an untouched choice shows
        local typical=junkSampleFacts[kind]
        if kind=="quality" then for i,name in ipairs(T.QUALITY) do Add(tostring(i-1),name) end
        elseif kind=="kind" then for _,k in ipairs(T.KINDS) do Add(k[1],k[2]) end
        elseif kind=="armor" then Add("none","Not armor");for _,k in ipairs(T.ARMOR) do Add(k[1],k[2]) end
        elseif typical==false then Add("no","No");Add("yes","Yes")
        else Add("yes","Yes");Add("no","No") end
        Add("unknown","Game has not said")
        return out
    end
    local function Facts(picks)
        local facts={food="none",armor="none"}
        for key,value in pairs(junkSampleFacts) do facts[key]=value end
        for kind,value in pairs(picks or {}) do
            if kind=="quality" then facts.quality=tonumber(value)
            elseif kind=="kind" then
                if value=="fish" or value=="meat" then facts.kind,facts.food="materials",value
                elseif value=="unknown" then facts.kind,facts.food=nil,nil
                else facts.kind=value end
            elseif kind=="armor" then facts.armor=value~="unknown" and value or nil
            elseif value=="unknown" then facts[kind]=nil
            else facts[kind]=value=="yes" end
        end
        return facts
    end
    local function Said(kind,facts)
        if kind=="quality" then return facts.quality and T.QUALITY[facts.quality+1] end
        if kind=="kind" or kind=="armor" then
            local value=kind=="kind" and (facts.food=="fish" or facts.food=="meat") and facts.food or facts[kind]
            if value=="none" then return "Not armor" end
            for _,k in ipairs(kind=="kind" and T.KINDS or T.ARMOR) do if k[1]==value then return k[2] end end
            return nil
        end
        if type(facts[kind])=="boolean" then return facts[kind] and "Yes" or "No" end
    end
    -- One pass over the draft as drawn: the answer of every condition and group, named by its place in the rule.
    local function Run(view,facts,observed)
        local trace={}
        local result=Answer(T.Eval(view.raw,facts,trace))
        local path={}
        local function Walk(list,depth)
            for _,entry in ipairs(list) do
                local node={at=table.concat(entry.path,"."),depth=depth,group=entry.group==true,
                    state=Answer(({yes=true,no=false})[trace[entry.raw]])}
                if not entry.group then
                    local cond=entry.cond
                    node.input,node.text=cond.type,names[cond.type]
                    node.detail=Capital(T.Phrase(cond))
                    node.observed=observed and Said(cond.type,facts) or nil
                    node.paint=function(icon) icon:Paint(function(texture,size) E.Texture(texture,ConditionIcon(cond.type,cond),size) end) end
                end
                path[#path+1]=node
                if entry.children then Walk(entry.children,depth+1) end
            end
        end
        Walk(view.conditions,1)
        return {result=result,path=path,
            words=result=="success" and "Marked as junk" or result=="failure" and "Kept" or "Kept: not known yet",
            why=result=="unknown" and "A part of the situation is not known, and an unknown item is never marked." or nil}
    end
    local WHY={protected="Protected: never marked",blocked="Not safe to mark right now",class="This kind of item is never marked"}
    local scenario={
        inputs=function(view)
            local out,seen={},{}
            for _,entry in ipairs(view.leaves) do
                local kind=entry.cond.type
                if names[kind] and not seen[kind] then
                    seen[kind]=true
                    out[#out+1]={key=kind,label=names[kind],choices=FactChoices(kind)}
                end
            end
            return out
        end,
        run=function(view,picks) return Run(view,Facts(picks)) end,
        nowLabel="An item in your bags",live=false,
        extra=function(host,pw,changed)
            local box=C.Frame(w.ctx,"Frame",host)
            local _,h=E.ItemPicker(box,w,0,0,pw,{prompt="Choose a carried item",
                onSelect=function(entity) scenarioItem=entity and entity.id;scenarioRead=nil;changed() end,
                onClear=function() scenarioItem,scenarioRead=nil,nil;changed() end})
            box:SetSize(pw,h)
            return box
        end,
        now=function(view)
            local junk=not S.reviewPrivacy and R.Workshop and R.Workshop.Junk
            local at=junk and scenarioItem and junk.Find(scenarioItem)
            if not at then
                local out=Run(view,{},true)
                out.result,out.words="unknown",junk and "Choose an item in your bags" or "Load Item Advisor to test bag items"
                out.why=nil
                return out
            end
            local key=tostring(scenarioItem)..":"..tostring(JS.Revision())..":"..at.bag..":"..at.slot
            if not scenarioRead or scenarioRead.key~=key then
                scenarioRead={key=key,res=junk.Inspect(at.bag,at.slot,JS.TestRule())}
            end
            local res=scenarioRead.res or {}
            local out=Run(view,res.facts or {},true)
            local verdict=res.verdict
            out.result=verdict=="match" and "success" or verdict=="unknown" and "unknown" or verdict and "failure" or "unknown"
            out.words=verdict=="match" and "Would be marked as junk" or WHY[verdict] or verdict=="nomatch" and "Kept" or "Cannot tell yet"
            out.why=res.why or res.block
            out.visible=WHY[verdict] and {state="success",words=WHY[verdict].." · the rule cannot override this."} or nil
            return out
        end,
    }

    ws=U.RuleStudio.Workspace(parent,width,STUDIO_HEIGHT,w,{noun="rule",
        empty="Create a marking rule to begin. If a junk rule designer is open elsewhere, finish it first.",
        present=function() return Tree()~=nil end,
        shelf={title="Marking rules",noun="rule",create={label="+ New marking rule",choices=create},
            empty="No marking rules yet. Create one to begin.",
            items=function()
                local out,selected=Rows(),Selected()
                for _,item in ipairs(out) do
                    item.selected=item.id==selected;item.locked=S.reviewPrivacy==true
                    local artwork,icon=item.artwork,item.icon
                    if item.selected and not S.reviewPrivacy then
                        item.name,item.enabled,artwork=JS.Name() or item.name,JS.On()==true,JS.Artwork()
                        item.count=Count(JS.Tree())
                        if #JS.Problems()>0 then item.detail,item.tone="Needs attention","warning" end
                    end
                    item.detail=item.detail or item.count==1 and "1 condition" or item.count.." conditions"
                    item.paint=function(texture,size) E.Artwork(texture,artwork,size,icon) end
                end
                if not S.reviewPrivacy and owned and JS.IsNew() then
                    out[#out+1]={id="draft",name=JS.Name() or "New rule",enabled=JS.On()==true,selected=true,locked=true,fixed=true,
                        detail="Unsaved draft",tone="accentText",paint=Paint}
                end
                return out
            end,
            select=function(id) Open(id) end,
            toggle=function(id,on)
                if id==Selected() then Do(JS.SetOn,on)
                elseif Writable(profile) and (not JS.Active() or owned) then Say(JS.ToggleSaved(id,on)) end
            end,
            menu=Menu,
            prepareMenu=function(id,open)
                if id==Selected() then open()
                elseif Writable(profile) and (not JS.Active() or owned) then
                    Navigate(function() if owned then JS.Cancel() end;owned=JS.Begin(id);lastId=id;Say(owned);open() end)
                end
            end},
        header={noun="rule",maxLetters=60,
            name=function()
                if S.reviewPrivacy then return "Poor-quality gear" end
                if JS.Name() then return JS.Name() end
                -- a rule saved without a name goes by what the list calls it
                for _,row in ipairs(Rows()) do if row.id==Selected() then return row.name end end
                return "New rule"
            end,
            detail=function() return "Marks matching items in your bags as junk" end,
            paint=Paint,
            openArtwork=function()
                E.OpenArtwork(w,{key=function() return CanEdit() and tostring(JS.Index())..":"..tostring(JS.IsNew()) or nil end,
                    selection=JS.Artwork,current=function() return CanEdit()==true end,automatic=AutomaticIcon,
                    apply=function(ref) return Do(JS.SetArtwork,ref) end})
            end,
            rename=function(text)
                if text:gsub("%s","")=="" then return Say(false,"A rule needs a name.") end
                return Do(JS.SetName,text)
            end,
            enabled=function() return not S.reviewPrivacy and JS.On()==true end,toggle=function(on) Do(JS.SetOn,on) end,
            canEdit=function() return CanEdit()==true end,menu=Menu},
        conditions={
            words={root="Mark as junk when",empty="Choose a marking rule to edit its conditions.",
                emptyConditions="No conditions yet. Add one to say which items to mark.",reaches="Marked as junk",stops="Item is kept"},
            outcome={title=function() return "Mark as junk" end,detail=function() return "What happens to a matching item" end,
                tip="A matching item in your bags is marked as junk. Protected items are never marked.",
                paint=function(texture,size) E.Artwork(texture,nil,size,R.Icons.Path("junkMarking",size)) end},
            scenario=scenario,
            view=function()
                local root=Tree()
                return root and E.View(root,S.reviewPrivacy and "sample" or tostring(JS.Index())..":"..tostring(JS.IsNew()),
                    {children=Children,match=function(node) return node.match end,why=function(node) return node.type~="group" and T.Never(node) or nil end})
            end,
            history=function() return Dirty()==true,CanEdit() and JS.CanUndo(),CanEdit() and JS.CanRedo() end,
            step=function(redo) return Do(redo and JS.Redo or JS.Undo) end,
            status=function(words) Say(false,words) end,
            title=function(entry) return names[entry.cond.type] or "Unsupported condition" end,
            sentence=function(entry) return Capital(T.Phrase(entry.cond)) end,
            art=function(texture,entry,size) E.Texture(texture,ConditionIcon(entry.cond.type,entry.cond),size) end,
            fields=Fields,
            verdict=function(entry) return JunkVerdict(T.Eval(entry.raw,junkSampleFacts)) end,
            summary=function() return T.Summary(Tree()) end,
            entries=function() return library end,entryTitle=function(entry) return entry.name end,
            entryBrief=function(entry) return entry.brief end,entryBlurb=function(entry) return entry.blurb or entry.brief end,
            entryArt=function(texture,entry,size) E.Texture(texture,ConditionIcon(entry.key),size) end,
            entryIcon=function(entry) return ConditionIcon(entry.key) end,
            entryMatches=function(entry,query) return (entry.name.." "..entry.brief.." "..(entry.blurb or "")):lower():find(query,1,true)~=nil end,
            add=function(path,entry,index)
                local node=Do(JS.Add,entry.key,Node(path),index)
                if not node then return false end
                local at=PathOf(node)
                return true,at and at[#at]
            end,
            replace=function(path,entry) return Do(JS.Replace,Node(path),entry.key) and true or false end,
            setMatch=function(path,value) return Do(JS.SetMatch,Node(path),value) end,
            addGroup=function(path)
                local parentNode=Node(path)
                local node=parentNode and Do(JS.Add,parentNode.match=="any" and "all" or "any",parentNode)
                if not node then return false end
                return true,PathOf(node)
            end,
            move=function(path,group,index)
                local node=Node(path)
                if not Do(JS.Move,node,Node(group),Slot(path,group,index)) then return false end
                return true,PathOf(node)
            end,
            canMove=function(path,group,index)
                local root,node,target=Tree(),Node(path),Node(group)
                if node and target and T.Move(root,node,target,Slot(path,group,index),false) then return true end
                return false,"Invalid destination"
            end,
            canAdd=function(path)
                local group=Node(path)
                if not group or group.type~="group" then return false,"Invalid destination" end
                group.children[#group.children+1]={type="vendor",value=true}
                local fits=T.Copy(Tree())~=nil
                table.remove(group.children)
                return fits,not fits and "This rule is full" or nil
            end,
            duplicate=function(path) return Do(JS.Duplicate,Node(path)) and true or false end,
            remove=function(path) return Do(JS.Remove,Node(path)) end,
        },
        panels={{key="test",label="Test items",build=BuildTesting}},
        history=function() return Dirty()==true end,
        save=SaveDraft,
        discard=function()
            if not CanEdit() then return end
            local id=not JS.IsNew() and JS.Index() or lastId
            JS.Cancel();owned=id and JS.Begin(id) or nil
            notice=nil;S.Refresh()
        end,
        canSave=function() return CanEdit()==true end,
        status=function()
            if S.reviewPrivacy then return "Sample data" end
            local problem=JS.Problems()[1]
            if notice or problem then return notice or problem.text,"warning" end
            if JS.IsNew() then return "New rule · not saved","accentText" end
        end,
    })
    U.Place(ws,parent,0,0)
    w.focus["junkMarking:marking-rules"]=ws.shelf.create
    w.focus["junkMarking:marking-rules-2"]=ws.shelf.create
    local function Refresh()
        if profile~=Generation() then
            if owned then JS.Cancel() end
            owned=nil;profile=Generation();lastId=nil;notice=nil
        end
        if not S.reviewPrivacy and not JS.Active() then
            owned=nil
            local rows=Rows()
            local id=lastId and rows[lastId] and lastId or rows[1] and rows[1].id
            if id then owned=JS.Begin(id);lastId=id end
        end
        local key=tostring(Generation())..":"..tostring(JS.Index())..":"..tostring(JS.IsNew())
        local testKey=key..":"..tostring(JS.Revision())
        if testKey~=lastTest then
            if not lastTest or lastTest:sub(1,#key+1)~=key..":" then testItem=nil;picker:SetValue(nil) end
            lastTest=testKey;test:SetText("");CancelSurvey()
        end
        ws:Refresh();parent:SetHeight(STUDIO_HEIGHT)
    end
    U.OnRefresh(parent,Refresh);Refresh()
    function w:RequestLeave(action)
        return Request(function() if owned then JS.Cancel();owned=nil end;action() end)
    end
    w:HookScript("OnHide",function() if owned then JS.Cancel();owned=nil end;lastId=nil;notice=nil;CancelSurvey() end)
    w.review.ruleLibrary=function() ws:ReviewTab("conditions");return ws.conditions:Review("library") end
    w.review.ruleStudio=function() return ws.conditions.studio end
    w.review.selectedCondition=function(index) ws:ReviewTab("conditions");return ws.conditions:Review("edit",index) end
    w.review.drag=function() ws:ReviewTab("conditions");return ws.conditions:Review("drag") end
    w.review.dragClear=function() return ws.conditions:ClearDrag() end
    function w:ReorderReviewDetails() return ws.conditions:DragDetails() end
    return parent:GetHeight()
end

local function Protections(parent,width,w)
    local L=R.WorkshopLauncher
    width=math.min(width,840)
    U.Text(parent,"Quest items, keys and the Cozy Sleeping Bag are always protected, as is anything on your Never mark list. Unmark items in your bags.","body",0,0,width)
    Label(parent,"Add an item to Never mark",0,54,width)
    local input,pickerHeight
    input,pickerHeight=E.ItemPicker(parent,w,0,76,width,{prompt="Search, paste or drop an item",
        validate=function(entity)
            if S.reviewPrivacy then return false,"Sample view." end
            if entity.id==211527 then return false,"The Cozy Sleeping Bag is always protected." end
            if L.JunkIgnored(entity.id) then return false,"Already on the Never mark list." end
            return true
        end,
        onSelect=function(entity)
            if S.reviewPrivacy or not entity then return end
            Show(L.SetJunkIgnored(entity.id,true));input:SetValue(nil);S.Refresh()
        end})
    local tableY=76+pickerHeight+14
    local selected
    local remove
    local list=C.Table(w.ctx,parent,{{key="name",label="Protected item",fraction=3,min=130},{key="item",label="Item ID",fraction=1,min=60}},8,function(row) selected=row and row.id;if remove then remove:SetEnabled(not S.reviewPrivacy and selected~=nil) end end)
    U.Place(list,parent,0,tableY,width)
    remove=U.Button(parent,"Remove protection",0,tableY+list:GetHeight()+12,156,function()
        local id=selected
        if S.reviewPrivacy or not id then return end
        U.Confirm(w,"Remove this item from the Never mark list?",function()
            if not S.reviewPrivacy and selected==id then Show(L.SetJunkIgnored(id,false));S.Refresh() end
        end,{accept="Remove"})
    end)
    E.Fit(remove,156)
    U.OnRefresh(parent,function()
        local rows={}
        local entries=S.reviewPrivacy and {{id=6948,name="Example hearthstone"},{id=117,name="Example food"}} or R.WorkshopJunkSettings.Entries("ignored","")
        for _,e in ipairs(entries) do rows[#rows+1]={id=e.id,name=e.name,item=e.id} end
        list:SetItems(rows);remove:SetEnabled(not S.reviewPrivacy and selected~=nil)
    end)
    w.focus["junkMarking:never-mark-items"]=input
    return tableY+list:GetHeight()+52
end

local function LootSample(parent,width,height,w)
    local cards,LR,V=R.LootCards,R.LootRolls,R.LootVictory
    local kind=w.page=="lootRules" and "auto" or "manual"
    local card=cards.NewCard(parent,{preview=true})
    card:SetPoint("TOP",parent,"TOP",0,-52)
    local choices=Options(cards.SAMPLES)
    -- one card by default; the stack is its own choice, to judge spacing and growth
    if w.page=="lootRolls" then choices[#choices+1]={value="stack",label="Stack of cards"} end
    local picker
    local stack={}
    local lastVictory
    local function PreviewSetting(id,default)
        local row=K.rowsById[id]
        return row and row:GetSetting():GetValue() or default
    end
    local function Paint()
        local victory=w.page=="lootRolls" and w.currentCombatTab=="victory"
        picker:SetShown(not victory and w.currentCombatTab~="countdown")
        local view
        if victory then
            local choice=PreviewSetting("lootRollsVictoryPreviewChoice","need")
            local quality=PreviewSetting("lootRollsVictoryPreviewQuality",2)
            local key=choice..":"..tostring(quality)..":"..tostring(LR.Get("showUpgrade"))
            if not lastVictory or lastVictory.key~=key then
                view=cards.SampleView("manual")
                view.victory,view.state,view.choice,view.value=true,"resolved",choice,87
                view.quality,view.intensity,view.motion,view.total=quality,"off",false,3600
                local item=({[3]={"Shieldward Battleplate","Chest","INV_Chest_Plate16"},
                    [4]={"Stormrend Titanblade","Two-Handed Sword","INV_Sword_62"},
                    [5]={"Dawnfire Mantle","Shoulder","INV_Shoulder_23"}})[quality]
                if item then view.name,view.typeText,view.icon=item[1],item[2],"Interface\\Icons\\"..item[3] end
                view.sounded=true
                view.key=key;lastVictory=view
            end
            view=lastVictory
        else
            lastVictory=nil
            local sample=w.currentCombatTab=="countdown" and "auto" or kind=="stack" and "manual" or kind
            view=cards.SampleView(sample,w.currentLootRule)
        end
        local h=cards.Draw(card,view)
        if victory and card.victory and card.victory.timer then
            card.victory.timer:Cancel();card.victory.timer=nil
        end
        -- the rule page is about the rule, so its sample is drawn large enough to read whatever the card size is set to
        -- on the roll cards page the sample is drawn large, with the stack as the settings would build it
        local large=w.page=="lootRolls"
        local scale=large and math.min((width-12)/card:GetWidth(),1.3*LR.Get("scale")/100)
            or math.min((width-12)/card:GetWidth(),(height-84)/h,kind=="auto" and w.page=="lootRules" and 1.3 or LR.Get("scale")/100)
        card:SetScale(scale)
        local shown=large and kind=="stack" and w.currentCombatTab=="cards" and math.min(3,LR.Get("maxCards")) or 1
        local up,gap=LR.Get("growth")=="up",LR.Get("spacing")
        local list,heights={card},{h}
        for i=2,3 do
            local other=stack[i]
            if i<=shown then
                if not other then
                    other=cards.NewCard(parent,{preview=true});stack[i]=other
                    other.body:EnableMouse(false);other.iconHit:EnableMouse(false);other.close:EnableMouse(false);other.toggle:EnableMouse(false)
                    for _,button in pairs(other.buttons) do button:EnableMouse(false) end
                end
                other:SetScale(scale);other:Show()
                list[i],heights[i]=other,cards.Draw(other,cards.SampleView(i==2 and "auto" or "sent",w.currentLootRule))
            elseif other then other:Hide() end
        end
        -- the first roll sits at the top, or at the bottom when the stack grows upwards
        local y=52/scale
        for i=1,#list do
            local at=up and #list-i+1 or i
            list[at]:ClearAllPoints();list[at]:SetPoint("TOP",parent,"TOP",0,-y)
            y=y+heights[at]+gap
        end
        card.body:EnableMouse(false);card.iconHit:EnableMouse(false);card.close:EnableMouse(false);card.toggle:EnableMouse(false)
        for _,button in pairs(card.buttons) do button:EnableMouse(false) end
    end
    picker=Drop(parent,w,0,0,width,choices,kind,function(v) kind=v;Paint() end)
    function w:OnPreviewTabChanged(key) Paint() end
    parent:HookScript("OnHide",function() lastVictory=nil;if V then V.ClearCard(card) end end)
    parent:HookScript("OnShow",Paint)
    U.OnRefresh(parent,Paint);Paint()
    w.review.sample=function(v) for _,option in ipairs(choices) do if v==option.value then kind=v;Paint();return true end end return false end
end

S.Register("lootRolls",function(w)
    U.CombatWorkspace(w,{previewTitle="Card appearance sample",preview=LootSample,previewHeight=580,previewWidth=470,pages={"lootRolls"},
        tabs={
            {key="cards",label="Roll Cards",groups={
                {title="Roll cards",rows={"lootRolls",RulesFor("Loot cards")}},
                {title="Size and place",rows={RulesFor("Size and place")}},
                {title="On your screen",description="Try a sample roll, or move the stack of cards to where you want it.",
                    rows={"lootRolls:preview-a-sample-roll","lootRolls:place-the-cards","lootRolls:position"}},
            }},
            {key="details",label="Card Details",groups={{title="What a card shows",rows={RulesFor("What a card shows")}}}},
            {key="countdown",label="Countdown",groups={{title="Countdown bar",rows={RulesFor("Countdown bar")}}}},
            {key="victory",label="Win Notifications",groups={{title="Winning a roll",rows={RulesFor("Victory Celebration")}}}},
        }})
end)
S.Register("lootRules",function(w)
    U.CombatWorkspace(w,{previewTitle="Selected rule sample",preview=LootSample,previewWidth=392,height=676,tabs={
        {key="rules",label="Rules",build=LootPanel,full=true},
        {key="automation",label="Automatic rolling",groups={{title="Automatic rolling",description="Rules are tried in order, and only while the roll card is counting down.",
            rows={function() return true end}}}},
    }})
end)
S.Register("junkMarking",function(w)
    U.CombatWorkspace(w,{height=730,tabs={
        {key="rules",label="Rules",build=JunkPanel,ids={"junkMarking:marking-rules","junkMarking:marking-rules-2"}},
        {key="service",label="Marking & service",groups={{title="Marking items",rows={"workshopVendorJunk",RulesFor("Junk marking"),function(row)return row.kind=="status" and row:GetName()=="Your rules" end}}}},
        {key="protections",label="Protections",build=Protections,ids={"junkMarking:never-mark-items"},groups={{title="Protection status",rows={function(row)return row.kind=="status" and row:GetName()=="Never mark list" end}}}},
    }})
end)
