-- Magic Inventory configuration uses the inventory model, never its transfer executor. Its rules are an adapter for
-- the shared rule editor (RuleEditor.lua); destinations, safeguards, the guild arrangement and sharing are its own.
local R=TwichUI
local S,C=R.SettingsCenter,R.DesignComponents
local U,MI=S.Components,R.MagicInventory
local E=U.RuleEditor

local function Options(order,labels)
    local out={}
    for _,v in ipairs(order) do out[#out+1]={value=v,label=labels[v]} end
    return out
end
local function Keys(set)
    local out={}
    for id,on in pairs(set) do if on then out[#out+1]=id end end
    table.sort(out)
    return out
end
local ICON={mail=133467,guild=133131,bank=133633,keep=133637,never=132294}
local EQUIP=Options({"any","equipment","other"},{any="Any item",equipment="Equipment",other="Other items"})
local BIND=Options({"any","boe","nobind"},{any="Any binding",boe="Unbound bind-on-equip",nobind="Unbound items"})

-- What a transfer rule can check, in the fixed order it is read. The model has one filter of each kind, all of them
-- required, then two item lists that override them; there are no groups and no order to change.
local KINDS={
    {key="cats",name="Category",brief="The kinds you choose",icon="INV_Misc_Bag_10",scope="filter"},
    {key="qualities",name="Quality",brief="The rarities you choose",icon="INV_Misc_Gem_Emerald_02",scope="filter"},
    {key="equip",name="Equipment",brief="Gear or not gear",icon="INV_Chest_Plate01",scope="filter"},
    {key="bind",name="Binding",brief="How the item binds",icon="INV_Misc_Key_03",scope="filter"},
    {key="include",name="Specific items",brief="The exact items you pick",icon="INV_Misc_Bag_08",scope="items"},
    {key="exclude",name="Never include",brief="These items never match",icon="INV_Misc_Note_01",scope="exception"},
}
local BY_KEY={}
for _,kind in ipairs(KINDS) do BY_KEY[kind.key]=kind end
local function Used(rule,key)
    if key=="cats" then return #rule.cats>0 end
    if key=="equip" or key=="bind" then return rule[key]~="any" end
    return next(rule[key])~=nil
end
local function Label(options,value) for _,option in ipairs(options) do if option.value==value then return option.label end end end
local function ItemName(id) local facts=MI.ItemFacts(id);return facts and facts.name or "Item "..id end
local function Words(rule,key)
    local names={}
    if key=="cats" then for _,cat in ipairs(rule.cats) do names[#names+1]=MI.CategoryName(cat) or cat end
    elseif key=="qualities" then for _,q in ipairs(Keys(rule.qualities)) do names[#names+1]=MI.QualityName(q) end
    elseif key=="equip" then names[1]=Label(EQUIP,rule.equip)
    elseif key=="bind" then names[1]=Label(BIND,rule.bind)
    else for _,id in ipairs(Keys(rule[key])) do names[#names+1]=ItemName(id) end end
    if #names==0 then return "Nothing chosen yet" end
    return table.concat(names,", ")
end
local function Summary(rule)
    local parts={}
    for _,kind in ipairs(KINDS) do
        if kind.scope=="filter" and rule[kind.key]~="any" and Used(rule,kind.key) then parts[#parts+1]=kind.name:lower().." is "..Words(rule,kind.key):gsub(", "," or ") end
    end
    local text=#parts>0 and "Items whose "..table.concat(parts," and ") or nil
    if Used(rule,"include") then text=(text and text..", and always " or "Only ")..Words(rule,"include") end
    if not text then return "Add a filter or list items. A rule with neither matches nothing." end
    if Used(rule,"exclude") then text=text..". Never "..Words(rule,"exclude") end
    return text.."."
end

local function RulesPanel(w,parent,width,height,env)
    local session,ws
    local testId,testBound=nil,false
    local function Value() return session:Value() end
    local function Rule() local value=Value();return value and value.rule end
    local function Design() local rule=Rule();return rule~=nil and rule.design==true end
    local function List() return env.rules() end
    local function Load(id)
        for _,rule in ipairs(List()) do
            if rule.id==id then
                local clean=MI.CleanRule(rule)
                return clean and {rule=clean,recipient={},shown={}}
            end
        end
    end
    local function Invalid(value)
        if value.keepText then return "Enter a whole quantity from 0 to "..MI.MAX_KEEP.."." end
        if value.stackText then return "Enter a whole stack size from 0 to "..MI.MAX_STACK.."." end
    end
    session=E.Session(w,{noun="transfer rule",writable=env.writable,load=Load,
        first=function() local rule=List()[1];return rule and rule.id end,
        store=function(id,value,base,isNew)
            local why=Invalid(value)
            if why then return false,why end
            if not isNew then
                local now=Load(id)
                if not now or not E.Same(now.rule,base.rule) then return false,"This rule changed elsewhere. Discard, then edit it again." end
            end
            local saved,problem=MI.SaveRuleDraft(value.rule,value.recipient,id)
            if not saved then return false,problem end
            return true,saved
        end})
    local function Can() return session:Editable() and not Design() end
    -- Edits the rule itself; fn may refuse with false and a reason.
    local function Edit(fn,tag) return session:Edit(function(value) return fn(value.rule,value) end,tag) end
    local function Get(field) return function() local rule=Rule();return rule and rule[field] end end
    local function Set(field) return function(value) Edit(function(rule) rule[field]=value end) end end
    local function Saved(ok,why) return session:Say(ok and true or false,why) end
    local function Icon(rule) return ICON[rule.kind] end
    local function Problem()
        local value=Value()
        if not value or S.reviewPrivacy then return nil end
        local bad=Invalid(value)
        if bad then return bad end
        if value.rule.design then return nil end
        local code,why=MI.DraftProblem(value.rule,value.recipient)
        return code and why or nil
    end
    local function Toggle(on)
        if Design() then
            if env.writable() then Saved(MI.SetRuleEnabled(session:Id(),on)) end
            return
        end
        Edit(function(rule,value)
            if on then
                local code,why=MI.DraftProblem(rule,value.recipient)
                if code then return false,why end
            end
            rule.enabled=on
        end)
    end
    local function Duplicate()
        local id=session:Id()
        session:Navigate(function()
            if not env.writable() then return end
            local copy,why=MI.DuplicateRule(id)
            if copy then session:Open(copy) end
            Saved(copy,why)
        end)
    end
    local function Remove()
        local id=session:Id()
        U.Confirm(w,"Delete this saved transfer rule?",function()
            if not env.writable() or session:Id()~=id then return end
            session:Close();Saved(MI.DeleteRule(id))
        end,{title="Delete rule",accept="Delete"})
    end
    local function Menu()
        local can=env.writable() and session:Id()~=nil
        return {{label="Duplicate",disabled=not can or Design(),action=Duplicate},{label="Delete rule",destructive=true,disabled=not can,action=Remove}}
    end
    local function New(template)
        session:Navigate(function()
            local rule,label=MI.FromTemplate(template)
            if not rule then return end
            -- a rule for specific items opens on the item picker
            local items=template=="custom"
            session:OpenNew({rule=rule,recipient={label=label},shown={include=items or nil}})
            if items and ws then local studio=ws.conditions.studio;studio:Sync();studio:Select({1}) end
        end)
    end
    local create={}
    for _,option in ipairs(Options({"custom","cloth","herbs","ore","boe"},{custom="Specific items",cloth="Cloth to bank alt",herbs="Herbs to bank",ore="Ore to bank",boe="Uncommon BoE gear"})) do
        create[#create+1]={label=option.label,action=function() if not S.reviewPrivacy then New(option.value) end end}
    end

    -- The present filters, then the present item lists, as one flat list of conditions.
    local function Present()
        local value,nodes,filters=Value(),{},0
        for _,kind in ipairs(KINDS) do
            if value.shown[kind.key] or Used(value.rule,kind.key) then
                nodes[#nodes+1]={type=kind.key}
                if kind.scope=="filter" then filters=filters+1 end
            end
        end
        return nodes,filters
    end
    local function Missing(scope)
        local value,out=Value(),{}
        for _,kind in ipairs(KINDS) do
            if (not scope or kind.scope==scope) and not value.shown[kind.key] and not Used(value.rule,kind.key) then out[#out+1]=kind end
        end
        return out
    end
    local function SetItem(key,id,on)
        local other=key=="include" and "exclude" or "include"
        return Edit(function(rule)
            if on and not rule[key][id] and #Keys(rule[key])>=MI.MAX_IDS then return false,"Item limit reached." end
            rule[key][id]=on and true or nil
            if on then rule[other][id]=nil end
        end)
    end
    local function FromBags(key)
        if not Can() then return false end
        local revision=session.draft:Revision()
        MI.Picker.Open({purpose=BY_KEY[key].name,selected=Rule()[key],onDone=function(chosen)
            if not Can() or revision~=session.draft:Revision() or not w:IsVisible() then return end
            Edit(function(rule)
                local set,count={},0
                for id,on in pairs(chosen) do if on then set[id]=true;count=count+1 end end
                if count>MI.MAX_IDS then return false,"Item limit reached." end
                local other=key=="include" and "exclude" or "include"
                for id in pairs(set) do rule[other][id]=nil end
                rule[key]=set
            end)
        end})
        return false
    end
    local function Fields(entry)
        local key,rule=entry.cond.type,Rule()
        if key=="equip" or key=="bind" then
            return {{kind="choice",label=BY_KEY[key].name,choices=key=="equip" and EQUIP or BIND,value=rule[key],
                set=function(value) return Edit(function(r) r[key]=value end) end}}
        end
        local chips={}
        if key=="qualities" then
            for q=0,7 do
                local on=rule.qualities[q]==true
                chips[#chips+1]={label=MI.QualityName(q),on=on,click=function() return Edit(function(r) r.qualities[q]=not on and true or nil end) end}
            end
            return {{kind="toggles",label="Any of these qualities",chips=chips}}
        end
        if key=="cats" then
            local known={}
            local function Put(cat,label,group)
                local at
                for i,chosen in ipairs(rule.cats) do if chosen==cat then at=i end end
                chips[#chips+1]={label=label,group=group,on=at~=nil,click=function()
                    return Edit(function(r)
                        if at then table.remove(r.cats,at);return end
                        if #r.cats>=MI.MAX_CATS then return false,"Category limit reached." end
                        r.cats[#r.cats+1]=cat
                    end)
                end}
            end
            for _,cat in ipairs(MI.Categories()) do known[cat.key]=true;Put(cat.key,cat.label,cat.group) end
            for _,cat in ipairs(rule.cats) do if not known[cat] then Put(cat,MI.CategoryName(cat) or cat,"Other selected") end end
            return {{kind="toggles",label="Any of these categories",chips=chips}}
        end
        for _,id in ipairs(Keys(rule[key])) do
            local facts=MI.ItemFacts(id)
            chips[#chips+1]={label=ItemName(id),icon=facts and facts.icon,on=true,hint="Item "..id..". Click to remove it.",
                click=function() return SetItem(key,id,false) end}
        end
        chips[#chips+1]={label="From bags…",hint="Pick several kinds of item from what you carry. Nothing moves.",click=function() return FromBags(key) end}
        return {{kind="entity",entity="item",label=key=="include" and "Add an item (search, link, ID or drop)" or "Add an item",set=function(id) return SetItem(key,id,true) end},
            {kind="toggles",label=#chips>1 and "Listed items" or nil,chips=chips}}
    end
    -- The item chosen on the Test tab, read by the same match the transfer planner uses.
    local function Facts()
        local id=testId or S.reviewPrivacy and 2589
        return id and MI.ItemFacts(id) or nil
    end
    local function Judge(key,facts,bound)
        local rule=Rule()
        if not facts then return nil end
        if key=="include" then if rule.include[facts.id] then return "success","This item is listed." end;return nil end
        if key=="exclude" then
            if rule.exclude[facts.id] then return "failure","This item is on the never include list." end
            return "success","This item is not excluded."
        end
        if not Used(rule,key) then return nil end
        local only={cats={},qualities={},equip="any",bind="any",include={},exclude={}}
        only[key]=rule[key]
        return MI.Match(only,facts,{bound=bound}) and "success" or "failure",facts.name
    end
    local function Verdict(key) return Judge(key,Facts(),testBound) end
    local RESULT={included="One of the specific items",excluded="On the Never include list",matched="Meets every filter"}

    -- Rule Studio's test column: a made-up item built from the rule's own choices, or a real one. Every answer is
    -- MI.Match, the read the transfer planner uses; nothing moves.
    local BOUND={boe={bindType=2,bound=false,label="Binds when equipped, unbound"},bound={bindType=2,bound=true,label="Already soulbound"},
        nobind={bindType=0,bound=false,label="Does not bind"},pickup={bindType=1,bound=true,label="Binds when picked up"}}
    local function Choices(kind)
        local rule,out=Rule(),{}
        local function Add(value,label) out[#out+1]={value=value,label=label} end
        if kind=="cats" then
            for _,cat in ipairs(rule.cats) do Add(cat,MI.CategoryName(cat) or cat) end
            Add("other","Something else")
        elseif kind=="qualities" then
            for _,q in ipairs(Keys(rule.qualities)) do Add(tostring(q),MI.QualityName(q)) end
            for q=0,7 do if not rule.qualities[q] then Add(tostring(q),MI.QualityName(q)) end end
        elseif kind=="equip" then
            if rule.equip=="other" then Add("other","Not equipment");Add("equipment","Equipment") else Add("equipment","Equipment");Add("other","Not equipment") end
        elseif kind=="bind" then
            for _,key in ipairs(rule.bind=="nobind" and {"nobind","boe","bound","pickup"} or {"boe","bound","pickup","nobind"}) do Add(key,BOUND[key].label) end
        elseif kind=="include" then Add("yes","It is on the list");Add("no","It is not on the list")
        elseif kind=="exclude" then Add("no","It is not on the list");Add("yes","It is on the list") end
        return out
    end
    local function Inputs(view)
        local out={}
        for _,entry in ipairs(view.leaves) do
            local kind=entry.cond.type
            out[#out+1]={key=kind,label=BY_KEY[kind].name,choices=Choices(kind)}
        end
        return out
    end
    local function Made(view,picks)
        local rule=Rule()
        local facts,bound={id=1,quality=1,bindType=0,equipment=false},false
        local listed
        for _,input in ipairs(Inputs(view)) do
            local v=picks and picks[input.key] or input.choices[1] and input.choices[1].value
            if input.key=="cats" then
                if v==MI.WAYLAID_CATEGORY then facts.id=248549
                elseif v==MI.WRITS_CATEGORY then facts.id=248206
                elseif v~="other" then
                    local class,sub=tostring(v):match("^(%d+):?(%d*)$")
                    facts.classID,facts.subclassID=tonumber(class),tonumber(sub)
                end
            elseif input.key=="qualities" then facts.quality=tonumber(v)
            elseif input.key=="equip" then facts.equipment=v=="equipment"
            elseif input.key=="bind" then local b=BOUND[v] or BOUND.boe;facts.bindType,bound=b.bindType,b.bound
            elseif v=="yes" then listed=Keys(rule[input.key])[1] or listed end
        end
        if listed then facts.id=listed end
        facts.name="This item"
        return facts,bound
    end
    local function Run(view,facts,bound,observed)
        local path={}
        for _,entry in ipairs(view.leaves) do
            local kind=entry.cond.type
            local state=Judge(kind,facts,bound)
            path[#path+1]={at=table.concat(entry.path,"."),depth=1,input=kind,text=BY_KEY[kind].name,
                state=state or (not facts and "unknown" or nil),detail=Words(Rule(),kind),
                observed=observed and facts and (state=="success" and "Passes" or state=="failure" and "Does not pass" or "Not on the list") or nil,
                paint=function(icon) icon:Paint(function(texture,size) E.Texture(texture,"Interface\\Icons\\"..BY_KEY[kind].icon,size) end) end}
        end
        local match=facts and MI.Match(Rule(),facts,{bound=bound})
        local result=not facts and "unknown" or (match=="included" or match=="matched") and "success" or "failure"
        return {result=result,path=path,
            words=result=="success" and "Item matches" or result=="failure" and "Item is left alone" or "Choose an item",
            why=match and RESULT[match] or nil}
    end
    local scenario={
        inputs=Inputs,
        run=function(view,picks) local facts,bound=Made(view,picks);return Run(view,facts,bound) end,
        nowLabel="A real item",live=false,
        extra=function(host,pw,changed)
            local box=C.Frame(w.ctx,"Frame",host)
            local _,h=E.ItemPicker(box,w,0,0,pw,{prompt="Choose an item to test",
                onSelect=function(entity) testId=entity and entity.id or nil;changed() end,
                onClear=function() testId=nil;changed() end})
            U.Text(box,"The item is soulbound","body",0,h+14,pw-E.SWITCH_W-10)
            local bound=U.Place(E.Switch(box,w.ctx,function(on) testBound=on;changed() end,{on="Soulbound",off="Not soulbound"}),
                box,pw-E.SWITCH_W,h+10,E.SWITCH_W,E.SWITCH_H)
            box:SetScript("OnShow",function() bound:SetValue(testBound) end)
            box:SetSize(pw,h+44)
            return box
        end,
        now=function(view)
            local out=Run(view,Facts(),testBound,true)
            if not Facts() and testId then out.words="Item data is loading" end
            return out
        end,
    }

    ws=U.RuleStudio.Workspace(parent,width,height,w,{noun="rule",empty="Choose a transfer rule, or create one to begin.",
        present=function() return Rule()~=nil end,
        shelf={title="Rule priority",noun="rule",details=true,create={label="+ New transfer rule",choices=create},
            empty="No transfer rules yet. Create one to begin.",
            items=function()
                local out={}
                for _,saved in ipairs(List()) do
                    local mine=saved.id==session:Id()
                    local rule=mine and Rule() or saved
                    local problem=not S.reviewPrivacy and MI.Problem(saved,false)
                    out[#out+1]={id=saved.id,name=rule.name,enabled=rule.enabled==true,selected=mine,locked=not env.writable(),
                        detail=problem and "Needs attention" or MI.KIND_LABEL[rule.kind],tone=problem and "warning" or nil,
                        paint=function(texture,size) E.Artwork(texture,rule.artwork,size,Icon(rule)) end}
                end
                local rule=Rule()
                if rule and session.draft:IsNew() then
                    out[#out+1]={id="draft",name=rule.name or "New rule",enabled=rule.enabled==true,selected=true,locked=true,fixed=true,
                        detail="Unsaved draft",tone="accentText",paint=function(texture,size) E.Artwork(texture,rule.artwork,size,Icon(rule)) end}
                end
                return out
            end,
            select=function(id) session:Choose(id) end,
            toggle=function(id,on)
                if id==session:Id() then Toggle(on) elseif env.writable() then Saved(MI.SetRuleEnabled(id,on)) end
            end,
            menu=Menu,
            prepareMenu=function(id,open)
                if id==session:Id() then open() else session:Navigate(function() session:Open(id);w:Refresh();open() end) end
            end,
            -- A draft being created has no priority yet.
            canMove=function() return env.writable() and not (Rule() and session.draft:IsNew()) end,
            move=function(id,position) if env.writable() then Saved(MI.MoveRuleTo(id,position)) end end},
        header={noun="rule",maxLetters=MI.MAX_NAME,name=function() local rule=Rule();return rule and (rule.name or "New rule") end,
            detail=function()
                local rule=Rule()
                if rule.design then return "Part of a saved guild bank arrangement" end
                local dest=not S.reviewPrivacy and rule.dest and MI.Dest(rule.dest)
                return MI.KIND_LABEL[rule.kind]..(dest and " · "..dest.label or "")
            end,
            paint=function(texture,size) local rule=Rule();E.Artwork(texture,rule.artwork,size,Icon(rule)) end,
            openArtwork=function()
                E.OpenArtwork(w,{key=function() return tostring(session:Id() or "new") end,selection=Get("artwork"),
                    current=function() return Can()==true end,automatic=function() return Icon(Rule()) end,
                    apply=function(ref)
                        local art=ref and R.Artwork.Check(ref)
                        if ref and not art then return false,"That icon isn't valid." end
                        if art and art.kind=="automatic" then art=nil end
                        return Edit(function(rule) rule.artwork=art end)
                    end})
            end,
            rename=function(text)
                return Edit(function(rule)
                    if not text:find("%S") then return false,"A rule needs a name." end
                    rule.name=text
                end)
            end,
            enabled=Get("enabled"),toggle=Toggle,canEdit=Can,canToggle=function() return env.writable() end,menu=Menu},
        tabShown=function(key) return (key=="arrangement")==Design() end,
        conditions={
            words={root="Move an item when",empty="Choose a rule to edit its conditions.",reaches="Item matches",stops="Item is left alone"},
            outcome={title=function()
                    local rule=Rule()
                    local dest=not S.reviewPrivacy and rule.dest and MI.Dest(rule.dest)
                    return MI.KIND_LABEL[rule.kind]..(dest and " · "..dest.label or "")
                end,
                detail=function() return "What happens to a matching item" end,tip="Click to choose the destination and quantity.",
                open=function() ws:ReviewTab("destination") end,
                paint=function(texture,size) E.Texture(texture,Icon(Rule()),size) end},
            scenario=scenario,
            short=function(entry) return BY_KEY[entry.cond.type].name..": "..Words(Rule(),entry.cond.type) end,
            view=function()
                if not Rule() or Design() then return nil end
                local root={conditions=Present()}
                return E.View(root,tostring(session:Id() or "new"),{children=function(node) return node.conditions end,match=function() return "all" end})
            end,
            history=function() return session.draft:History() end,
            step=function(redo) return session:Step(redo) end,status=function(words) session:Note(words) end,
            title=function(entry) return BY_KEY[entry.cond.type].name end,
            sentence=function(entry) return Words(Rule(),entry.cond.type) end,
            art=function(texture,entry,size)
                local key=entry.cond.type
                local listed=(key=="include" or key=="exclude") and Keys(Rule()[key]) or {}
                local own=#listed==1 and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(listed[1])
                E.Texture(texture,own or "Interface\\Icons\\"..BY_KEY[key].icon,size)
            end,
            help=function(entry) return BY_KEY[entry.cond.type].scope~="filter" and "Specific items move even when no filter fits them. Never include wins over everything." or
                "An item must meet every filter. Within one filter, any chosen value is enough." end,
            fields=Fields,incomplete=function() return true end, -- a new filter opens so its values can be chosen
            verdict=function(entry) return Verdict(entry.cond.type) end,
            -- led by what the rule does, as the other rule summaries are
            summary=function()
                local rule=Rule()
                local words,does=Summary(rule),MI.KIND_LABEL[rule.kind]
                if not does or words:find("^Add a filter") then return words end
                return does..": "..words:sub(1,1):lower()..words:sub(2)
            end,
            shape=function()
                local nodes,filters=Present()
                local listed=nodes[filters+1] and nodes[filters+1].type=="include" and filters+1 or filters
                return {{title="Match all of these",from=1,to=filters,add=#Missing("filter")>0 and "Add filter" or nil,scope="filter",
                        empty="No filters. Only the specific items below move."},
                    {title=filters>0 and "Or any of these specific items" or "Specific items",from=filters+1,to=listed,
                        add=listed==filters and "Add specific items" or nil,scope="items",empty="None picked.",
                        -- no list to choose from here: straight to the item picker beside the rule
                        click=function() ws.conditions.studio:Add(BY_KEY.include) end},
                    {title="Exceptions",from=listed+1,to=#nodes,add=#Missing("exception")>0 and "Add exception" or nil,scope="exception",
                        empty="No exceptions."}}
            end,
            entries=function(scope) return Missing(scope) end,entryTitle=function(entry) return entry.name end,
            entryBrief=function(entry) return entry.brief end,entryBlurb=function(entry) return entry.brief end,
            entryArt=function(texture,entry,size) E.Texture(texture,"Interface\\Icons\\"..entry.icon,size) end,
            entryMatches=function(entry,query) return (entry.name.." "..entry.brief):lower():find(query,1,true)~=nil end,
            add=function(_,entry)
                local ok,why=Edit(function(rule,value)
                    value.shown[entry.key]=true
                    if entry.key=="equip" then rule.equip="equipment" elseif entry.key=="bind" then rule.bind="boe" end
                end)
                if not ok then return false,why end
                for i,node in ipairs((Present())) do if node.type==entry.key then return true,i end end
                return true
            end,
            remove=function(path)
                local node=Present()[path[#path]]
                if not node then return false end
                return Edit(function(rule,value)
                    value.shown[node.type]=nil
                    if node.type=="equip" or node.type=="bind" then rule[node.type]="any" else rule[node.type]={} end
                end)
            end,
        },
        panels={
            {key="destination",label="Destination",build=function(host,pw,ph)
                local form=E.Form(host,pw,ph)
                local function Is(kind) return function() return Rule().kind==kind end end
                local function Recipient(field) return function(value) session:Edit(function(v) v.recipient[field]=value end,field=="text" and "recipient" or nil) end end
                local function Quantity(field,textField,limit)
                    return function() local v=Value();return v[textField] or v.rule[field] end,function(text)
                        session:Edit(function(v)
                            local n=text:match("^%s*%d+%s*$") and tonumber(text)
                            if n and n<=limit then v.rule[field]=n;v[textField]=nil else v[textField]=text end
                        end,field)
                    end
                end
                form:Heading("Where matching items go")
                form:Choice("Action",Options(MI.KIND_ORDER,MI.KIND_LABEL),Get("kind"),function(kind)
                    session:Edit(function(v)
                        if v.rule.kind==kind then return end
                        v.rule.kind,v.rule.dest,v.recipient=kind,nil,{}
                    end)
                end,{enabled=Can})
                form:Choice("Saved destination",function() return env.destinations(Rule() and Rule().kind) end,function() return Rule().dest or "" end,function(dest)
                    session:Edit(function(v) v.rule.dest=dest~="" and dest or nil;v.recipient={} end)
                end,{enabled=Can,shown=function() return MI.NEEDS_DEST[Rule().kind]==true end})
                form:Input("Recipient character",function()
                    local v=Value()
                    local resolved=not S.reviewPrivacy and v.rule.dest and MI.Resolve(v.rule.dest)
                    return v.recipient.text or resolved and resolved.recipient or ""
                end,Recipient("text"),{enabled=Can,shown=Is("mail")})
                form:Switch("Use for all my characters",function() return Value().recipient.allChars==true end,Recipient("allChars"),{enabled=Can,shown=Is("mail")})
                form:Switch("Also change other rules using it",function() return Value().recipient.updateShared==true end,Recipient("updateShared"),{enabled=Can,shown=Is("mail")})
                form:Choice("Transfer direction",Options(MI.FLOW_ORDER,MI.FLOW_LABEL),function() return Rule().flow or "deposit" end,Set("flow"),
                    {enabled=Can,shown=function() return MI.HAS_FLOW[Rule().kind]==true end})
                form:Heading("Quantity")
                local get,set=Quantity("keep","keepText",MI.MAX_KEEP)
                form:Input("Keep this many of each item",get,set,{enabled=Can,tip="This many stay in your bags. When withdrawing, bags are filled up to this number."})
                local getStack,setStack=Quantity("stack","stackText",MI.MAX_STACK)
                form:Input("Target stack size",getStack,setStack,{enabled=Can,shown=Is("guild"),tip="0 uses each item's full stack."})
                form:Note("Nothing moves until you review the transfer and confirm it at the mailbox or bank.")
                return form
            end},
            {key="arrangement",label="Arrangement",build=function(host,pw,ph)
                local form=E.Form(host,pw,ph)
                form:Heading("Guild bank arrangement")
                form:Note("This rule keeps the items of a saved guild bank arrangement in their places. Edit the arrangement to change what it covers.")
                form:Block(U.Button(form.content,"Edit arrangement",0,0,170,function() env.openGuild() end,"primary",32),32)
                return form
            end},
        },
        history=function() return session.draft:History() end,
        save=function() session:Save() end,discard=function() session:Discard() end,
        canSave=function() return Can() and not Invalid(Value()) end,
        status=function() return session:Status(Problem()) end,
    })
    session.commit=function() ws:Commit() end
    ws.session,ws.New=session,New
    function ws:Sync() session:Sync() end
    return ws
end

S.Register("magicInventory",function(w)
    w.hasWorkspace=true
    local width,height=w.width,w.height or 730
    local editorW=width-20
    local editorH=height-52
    local mode="rules"
    local generation,fixture,notice,privacy
    local design,designRevision,designTab,designContext
    local guildSave,guildDiscard
    local refresh,build,tab,ws
    local formX=0
    local chosenId,chosenSlot,chosenCount,sourceSlot
    local function Profile() return R.Profiles.Generation() end
    local function Writable() return not S.reviewPrivacy and R.Profiles.Available() and generation==Profile() end
    local function DesignDirty() return design~=nil and MI.Design.Dirty(design) end
    local function Tell(text) notice=text;if refresh then refresh() end end
    local function Result(ok,why)
        Tell(ok and "Saved." or (why or "The change was refused."))
        return ok
    end
    local function WithWrite(fn)
        if not Writable() then return end
        local ok,why=fn()
        Result(ok,why)
        if ok then build() end
    end
    local function Rules()
        if not S.reviewPrivacy then return MI.Rules() end
        if not fixture then
            fixture={}
            for i,name in ipairs({"Cloth to bank alt","Herbs to bank","Ore to guild bank"}) do
                local rule=MI.FromTemplate("custom");rule.id="review"..i;rule.name=name;rule.kind=i==1 and "mail" or i==2 and "bank" or "guild";rule.include={[2589]=true};rule.enabled=i~=3
                if i==1 then rule.qualities={[1]=true,[2]=true};rule.cats={"7"};rule.keep=20 end
                fixture[i]=rule
            end
        end
        return fixture
    end
    local function DestChoices(kind)
        local out={{value="",label="Choose destination"}}
        if not S.reviewPrivacy then
            for _,d in ipairs(MI.Dests()) do if d.kind==kind then out[#out+1]={value=d.id,label=d.label} end end
        end
        return out
    end
    ws=RulesPanel(w,w,width,height-44,{rules=Rules,writable=Writable,destinations=DestChoices,openGuild=function() tab("guild") end})
    U.Place(ws,w,0,44)
    -- Rule edits and an unsaved guild arrangement both hold the page until they are saved or dropped.
    local function Request(action)
        if DesignDirty() and not S.reviewPrivacy then
            local gen=Profile()
            U.Confirm(w,"Discard your unsaved guild bank arrangement?",function()
                if gen==Profile() and w:IsVisible() then design=nil;action() end
            end,{title="Unsaved changes",accept="Discard",cancel="Keep editing"})
            return false
        end
        return ws.session:Request(action)
    end
    function w:RequestLeave(action) return Request(action) end
    U.Field(w,"magicInventory",width-210,0,210,{label="Enable transfers"})
    local choices={}
    for i,entry in ipairs({{"rules","Rules"},{"destinations","Destinations"},{"protect","Safeguards"},{"guild","Guild bank"},{"share","Sharing"}}) do
        choices[i]={value=entry[1],label=entry[2]}
    end
    -- the same underlined tabs as the other rule pages, beside the transfer switch
    local tabs=C.Tabs(w.ctx,w,width-228,choices,mode,function(value) tab(value) end,{height=34})
    U.Place(tabs,w,0,0)
    local scroll,content=C.Scroll(w.ctx,w)
    U.Place(scroll,w,0,44,editorW,editorH-33)
    content:SetWidth(editorW)
    local status=U.Text(w,"","supporting",0,height-31,editorW)
    guildSave=U.Button(w,"Save arrangement",width-148,height-35,148,function()
        local D=MI.Design
        if not design or not Writable() or designRevision~=MI.Generation() or design.guild~=D.GuildNow() then Tell("Guild or rules changed. Reopen the arrangement.");return end
        local ok,why=D.Save(design)
        if ok then design=nil;chosenSlot,sourceSlot=nil,nil;build() end
        Tell(ok and "Arrangement saved." or why)
    end,"primary",30)
    guildDiscard=U.Button(w,"Discard",width-238,height-35,82,function()
        design=nil;chosenSlot,sourceSlot=nil,nil;notice=nil;build();refresh()
    end,"secondary",30)
    local root=C.Frame(w.ctx,"Frame",content)
    root:SetWidth(editorW);root:SetPoint("TOPLEFT")
    local y,epoch=0,0
    local pools,used={},{}
    local function Acquire(kind,create)
        local pool=pools[kind]
        if not pool then pool={};pools[kind]=pool end
        local index=(used[kind] or 0)+1
        used[kind]=index
        local record=pool[index]
        if not record then record={};record.frame=create(record);pool[index]=record end
        record.frame:Show()
        return record
    end
    local function Text(text,role,x,py,ww)
        local record=Acquire("text:"..role,function()
            return role=="section" and U.Section(root,"",x,py,ww) or U.Text(root,"",role,x,py,ww)
        end)
        U.Place(record.frame,root,formX+x,py,ww)
        record.frame:SetText(text)
        return record.frame
    end
    local function Title(text) Text(text,"section",0,y,editorW);y=y+30 end
    local function Note(text)
        local fs=Text(text,"body",0,y,editorW)
        y=y+math.max(28,fs:GetStringHeight()+12)
    end
    local function Action(text,x,py,ww,callback,variant,h)
        local record=Acquire("button:"..(variant or "secondary")..":"..h,function(r)
            return U.Button(root,"",x,py,ww,function() if r.callback then r.callback() end end,variant,h)
        end)
        record.callback=callback
        local b=U.Place(record.frame,root,formX+x,py,ww,h)
        b:SetLabel(text);if b.SetSelected then b:SetSelected(false) end
        return b
    end
    local function Button(text,callback,variant)
        local b=Action(text,0,y,math.min(editorW,350),callback,variant,31)
        y=y+38;return b
    end
    local function Input(label,value,onChange)
        Text(label,"controlLabel",0,y,editorW)
        local record=Acquire("input",function(r)
            return C.Input(w.ctx,root,editorW,"",function(text,_,user)
                if user and r.callback then r.callback(text) end
            end)
        end)
        record.callback=onChange
        local b=U.Place(record.frame,root,formX,y+24,editorW,30)
        b:ClearFocus();b:SetText(tostring(value or ""))
        y=y+62;return b
    end
    local function Drop(label,options,value,onChange)
        Text(label,"controlLabel",0,y,editorW)
        local record=Acquire("drop",function(r)
            r.options={}
            return C.Dropdown(w.ctx,root,editorW,function() return r.options or {} end,nil,function(v)
                if r.callback then r.callback(v) end
            end,{searchable=true,emptyLabel="Choose an option"})
        end)
        record.callback=onChange;record.options=options
        local d=U.Place(record.frame,root,formX,y+24,editorW,30)
        d:CloseMenu();d:Refresh();d:SetValue(value)
        y=y+62;return d
    end
    local function Check(label,value,onChange)
        local record=Acquire("check:"..label,function(r)
            local f=C.Frame(w.ctx,"Frame",root);f:SetSize(editorW,30)
            r.switch=U.Place(E.Switch(f,w.ctx,function(v) if r.callback then r.callback(v) end end,{on=label,off=label}),f,0,3,E.SWITCH_W,E.SWITCH_H)
            U.Text(f,label,"body",E.SWITCH_W+12,7,math.max(120,editorW-E.SWITCH_W-12))
            return f
        end)
        record.callback=onChange
        U.Place(record.frame,root,formX,y,editorW,30)
        record.switch:SetValue(value==true)
        y=y+38
    end
    -- Toggle chips show the whole selection at a glance and change it in place.
    local function Chips(chips)
        local columns=math.max(2,math.floor(editorW/188))
        local cw=math.floor((editorW-(columns-1)*6)/columns)
        for i,chip in ipairs(chips) do
            local record=Acquire("chip",function(r)
                local b=U.Button(root,"",0,0,cw,function() if r.callback then r.callback() end end,"secondary",28)
                C.Tooltip(w.ctx,b,{title=function() return r.title end,text=function() return r.hint end})
                return b
            end)
            record.callback,record.title,record.hint=chip.click,chip.title or chip.label,chip.hint
            local b=U.Place(record.frame,root,formX+((i-1)%columns)*(cw+6),y+math.floor((i-1)/columns)*32,cw,28)
            b:SetLabel(chip.label);b:SetIcon(chip.icon);b:SetSelected(chip.on==true)
        end
        if #chips>0 then y=y+math.ceil(#chips/columns)*32+6 end
    end
    local function CategoryChips(selectedKeys,add,remove)
        local chosen={}
        for _,key in ipairs(selectedKeys) do chosen[key]=true end
        local groups,order={},{}
        local function Put(group,key,label)
            if not groups[group] then groups[group]={};order[#order+1]=group end
            local on=chosen[key]==true
            table.insert(groups[group],{label=label,on=on,hint=on and "Selected · click to remove" or "Click to select",
                click=function() if on then remove(key) else add(key) end end})
        end
        local known={}
        for _,cat in ipairs(MI.Categories()) do known[cat.key]=true;Put(cat.group,cat.key,cat.label) end
        for _,key in ipairs(selectedKeys) do if not known[key] then Put("Other selected",key,MI.CategoryName(key) or key) end end
        for _,group in ipairs(order) do
            Text(group,"controlLabel",0,y,editorW);y=y+24
            Chips(groups[group])
        end
    end
    local function ItemPicker(key,value,onSelect,onClear)
        local record=Acquire("picker:"..key,function(r)
            return (E.ItemPicker(root,w,0,0,editorW,{prompt="Search, paste or drop an item",
                onSelect=function(entity) if entity and r.callback then r.callback(entity.id) end end,
                onClear=function() if r.clear then r.clear() end end}))
        end)
        record.callback,record.clear=onSelect,onClear
        U.Place(record.frame,root,formX,y,editorW)
        record.frame:SetValue(E.Entity(value))
        y=y+math.max(30,record.frame:GetHeight())+8
    end
    local function EditSet(label,set,change,inventory)
        Title(label)
        local ids=Keys(set)
        local chips={}
        for _,id in ipairs(ids) do
            local facts=MI.ItemFacts(id)
            local name=facts and facts.name or ("Item "..id)
            chips[#chips+1]={label="× "..name,title=name,icon=facts and facts.icon,hint="Item "..id.." · click to remove",
                click=function() change(id,false) end}
        end
        Note(#ids==0 and "No items yet. Add one below." or (#ids.." selected · click an item to remove it"))
        Chips(chips)
        ItemPicker(label,nil,function(id) change(id,true) end)
        if inventory then Button("Choose from bags",function()
            if not Writable() then return end
            local gen,viewEpoch=Profile(),epoch
            MI.Picker.Open({purpose=label,selected=set,onDone=function(chosen)
                if not Writable() or gen~=Profile() or viewEpoch~=epoch or not root:IsVisible() then return end
                for id in pairs(set) do if not chosen[id] then change(id,false,true) end end
                for id in pairs(chosen) do change(id,true,true) end
                build();refresh()
            end})
        end) end
    end
    local function Destinations()
        Title("Named destinations")
        Note("Mail recipients belong to the current character unless you explicitly set an account-wide recipient. Guild tabs are character-specific.")
        if S.reviewPrivacy then Note("Example: Bank alt · recipient designated on this character.");return end
        local kind="mail"
        Drop("New destination type",{{value="mail",label="Mail recipient"},{value="guild",label="Guild bank tab"}},kind,function(v) kind=v end)
        local name=Input("Destination name","")
        Button("Add destination",function() WithWrite(function() return MI.AddDest(kind,name:GetText()) end) end,"primary")
        for _,d in ipairs(MI.Dests()) do
            Title(d.label)
            local where=MI.Resolve(d.id)
            Note(#MI.RulesUsing(d.id).." rules use this destination.")
            local rename=Input("Label",d.label)
            Button("Rename",function() WithWrite(function() return MI.RenameDest(d.id,rename:GetText()) end) end)
            if d.kind=="mail" then
                local box=Input("Recipient",where and where.recipient or "")
                local shared=where and where.shared or false
                Check("All my characters",shared,function(v) shared=v end)
                Button("Save recipient",function() WithWrite(function() return MI.SetRecipient(d.id,box:GetText(),shared) end) end)
                Button("Clear character recipient",function() WithWrite(function() return MI.ClearRecipient(d.id,"char") end) end)
                local _,hasShared=MI.RecipientSource(d.id)
                if hasShared then Button("Stop account-wide recipient",function()
                    if Writable() then local gen=Profile();U.Confirm(w,"Clear this account-wide recipient?",function()
                        if gen~=Profile() then return end
                        WithWrite(function() return MI.ClearRecipient(d.id,"shared") end)
                    end) end
                end) end
            else
                Note(where and (where.guild.." · tab "..where.tab.." "..(where.tabName or "")) or "Choose a tab on this character.")
                local guild=MI.Design.GuildNow()
                local opts={}
                if guild then for i,t in pairs(MI.GuildTabsSeen(guild)) do opts[#opts+1]={value=i,label=i.." · "..t.name} end end
                table.sort(opts,function(a,b) return a.value<b.value end)
                Drop("Known guild tabs",opts,where and where.tab,function(v)
                    WithWrite(function()
                        local t=MI.GuildTabsSeen(guild)[v]
                        if t and guild==MI.Design.GuildNow() then return MI.SetGuildTab(d.id,guild,v,t.name,t.icon) end
                        return false,"Guild changed."
                    end)
                end)
                Button("Use currently open tab",function() WithWrite(function()
                    if not MI.Run.IsOpen("guild") or not guild or guild~=MI.Design.GuildNow() then return false,"Open the guild bank first." end
                    local i=MI.Plain(GetCurrentGuildBankTab())
                    if not i then return false,"Tab is unavailable." end
                    local name,icon=GetGuildBankTabInfo(i)
                    return MI.SetGuildTab(d.id,guild,i,MI.Plain(name),MI.Plain(icon))
                end) end)
                Button("Clear guild tab",function() WithWrite(function() return MI.SetGuildTab(d.id,nil) end) end)
            end
            Button("Delete destination",function()
                if not Writable() then return end
                local gen=Profile()
                U.Confirm(w,"Delete this destination? Rules using it will need a destination.",function()
                    if gen==Profile() then WithWrite(function() return MI.DeleteDest(d.id) end) end
                end)
            end,"danger")
        end
    end
    local function Protect()
        Title("Transfer safeguards")
        Note("Every transfer requires a review and an explicit action at the mailbox, bank or guild bank. Sent mail and deposits cannot be undone. No money or C.O.D. is sent.")
        Note("Quest, conjured, equipment-set, locked and uncertain items are protected. Soulbound items cannot be mailed or deposited into a guild bank.")
        local set={}
        if not S.reviewPrivacy then for _,id in ipairs(MI.NeverList()) do set[id]=true end end
        EditSet("Account-wide Never transfer",set,function(id,on,quiet)
            if not Writable() then return end
            local ok,why=MI.SetNever(id,on)
            if not ok then Tell(why) elseif not quiet then build();Tell("Protection updated.") end
        end,true)
    end
    local function Guild()
        Note("Arrange reserved stacks. Actual contents, permissions and transfers are reviewed at the guild bank.")
        local D=MI.Design
        local guild=not S.reviewPrivacy and D.GuildNow()
        local names=guild and MI.GuildTabsSeen(guild) or {}
        if S.reviewPrivacy then
            guild="Example guild";names={[1]={name="Materials"},[2]={name="Consumables"}}
        end
        if not guild then
            Note("Join a guild and visit its bank to identify its tabs.")
        elseif not next(names) then
            Note("Open your guild bank once so the tab names are available.")
        else
            if not design or design.guild~=guild then
                designContext={guild=guild,names=names,resolve=MI.Resolve,facts=MI.ItemFacts}
                design=S.reviewPrivacy and D.New(guild,names) or D.Load(MI.Rules(),designContext)
                designRevision=MI.Generation()
                if S.reviewPrivacy then
                    design.tabs[1]={items={[2589]=true},slots={[1]={id=2589,count=20},[15]={id=2589,count=20}},cats={},rest={[2589]=true},sizes={},layout="packed"}
                    design.saved=D.Digest(design)
                end
            end
            local opts={}
            for i,name in pairs(names) do opts[#opts+1]={value=i,label=i.." · "..name.name} end
            table.sort(opts,function(a,b) return a.value<b.value end)
            if not names[designTab] then designTab=opts[1].value end
            local function Edit(fn,...)
                if not Writable() and not S.reviewPrivacy then return end
                local ok,why=fn(design,designContext,...)
                if ok then build() end
                Tell(why)
            end
            local fullW=editorW
            local cellSize=math.floor(math.min((fullW*.45)/7,(editorH-140)/14,41))
            local gridWidth=cellSize*7
            editorW=gridWidth
            Drop("Guild tab",opts,designTab,function(v) designTab=v;chosenSlot,sourceSlot=nil,nil;notice=nil;build();refresh() end)
            local t=design.tabs[designTab]
            local gridY=y
            local selectedName=t and chosenSlot and t.slots[chosenSlot]
            local function SlotName(pos)
                local facts=pos and MI.ItemFacts(pos.id)
                return pos and (facts and facts.name or ("Item "..pos.id)) or "Empty slot"
            end
            for col=1,7 do
                for row=1,14 do
                    local slot=(col-1)*14+row
                    local pos=t and t.slots[slot]
                    local record=Acquire("slot",function(r)
                        local face=U.QuietCard(root,0,0,cellSize-2,cellSize-2,function() if r.callback then r.callback() end end)
                        r.art=face:CreateTexture(nil,"ARTWORK");r.art:SetPoint("TOPLEFT",2,-2);r.art:SetPoint("BOTTOMRIGHT",-2,2)
                        r.count=U.Text(face,"","supporting",2,cellSize-17,cellSize-4)
                        r.count:SetJustifyH("RIGHT")
                        C.Tooltip(w.ctx,face,{title=function() return r.slotLabel end,text=function() return r.slotHint end})
                        return face
                    end)
                    local button=U.Place(record.frame,root,(col-1)*cellSize,gridY+(row-1)*cellSize,cellSize-2,cellSize-2)
                    record.callback=function()
                        if not Writable() and not S.reviewPrivacy then return end
                        if sourceSlot and sourceSlot~=slot then
                            local from=sourceSlot
                            local ok,why=D.MoveStack(design,designContext,designTab,from,designTab,slot)
                            if ok then sourceSlot,chosenSlot=nil,slot;build() end
                            Tell(why)
                        elseif pos then
                            if sourceSlot==slot then sourceSlot=nil else sourceSlot=slot end;chosenSlot=slot;build()
                        elseif chosenId then
                            chosenSlot=slot;Edit(D.PlaceSlot,chosenId,designTab,slot,chosenCount)
                        else
                            chosenSlot=slot;build()
                        end
                    end
                    if pos then
                        local facts=MI.ItemFacts(pos.id)
                        record.art:SetTexture(facts and facts.icon or 133633)
                        record.count:SetText(tostring(pos.count))
                    end
                    record.slotLabel="Slot "..slot.." · "..SlotName(pos)
                    record.slotHint=pos and ("Reserved quantity: "..pos.count) or "Select an item to reserve a stack here."
                    button:SetSelected(chosenSlot==slot)
                    record.art:SetShown(pos~=nil);record.count:SetShown(pos~=nil)
                end
            end
            local gridBottom=y+cellSize*14+10
            formX=gridWidth+22;editorW=fullW-formX; y=gridY-62
            Title("Reserved stacks")
            Note("Select an occupied slot to move it. Click an empty slot after choosing an item to reserve a stack.")
            Text("Item to reserve","controlLabel",0,y,editorW);y=y+24
            ItemPicker("guild",chosenId,function(id) chosenId=id;sourceSlot=nil end,function() chosenId,sourceSlot=nil,nil end)
            Input("Stack quantity (empty uses full stack)",chosenCount or "",function(v) chosenCount=tonumber(v) end)
            Button("Place item automatically",function() if chosenId then Edit(D.AssignTab,chosenId,designTab) end end)
            Text(chosenSlot and ("Slot "..chosenSlot.." · "..SlotName(selectedName)) or "Select a slot","controlLabel",0,y,editorW)
            y=y+30
            if selectedName then
                local bw=math.floor(editorW/2)-4
                Action("Unreserve",0,y,bw,function() local slot=chosenSlot;sourceSlot,chosenSlot=nil,nil;Edit(D.Unreserve,designTab,slot) end,"secondary",30)
                Action("Remove stack",bw+8,y,bw,function() local slot=chosenSlot;sourceSlot,chosenSlot=nil,nil;Edit(D.RemoveStack,designTab,slot) end,"secondary",30)
                y=y+38
            end
            Drop("Automatic placement layout",Options(MI.LAYOUT_ORDER,MI.LAYOUTS),t and t.layout or "packed",function(v)
                if not Writable() and not S.reviewPrivacy then return end
                local ok,why=D.SetLayout(design,designTab,v)
                if ok then build() end;Tell(why)
            end)
            Note("Categories kept on this tab")
            CategoryChips(t and t.cats or {},function(v) Edit(D.AddCategory,designTab,v) end,
                function(v) Edit(D.RemoveCategory,designTab,v) end)
            if t then
                local items={}
                for _,id in ipairs(Keys(t.items)) do
                    local facts=MI.ItemFacts(id)
                    items[#items+1]={value=id,label=facts and facts.name or tostring(id)}
                end
                if #items>0 then
                    Drop("Remove item from tab",items,nil,function(v) Edit(D.RemoveItem,designTab,v) end)
                    Drop("Place extras of this item here",items,nil,function(v) Edit(D.SetExtras,designTab,v) end)
                    local target,size
                    Drop("Item for automatic stack size",items,nil,function(v) target=v end)
                    Input("Automatic stack quantity","",function(v) size=tonumber(v) end)
                    Button("Set automatic stack quantity",function() if target and size then Edit(D.SetSize,designTab,target,size) end end)
                end
            end
            if #design.advanced>0 then
                Title("Independent guild rules")
                for _,entry in ipairs(design.advanced) do Note(entry.rule.name.." · "..entry.why) end
            end
            y=math.max(y,gridBottom);formX=0;editorW=fullW
        end
        Button("Open full guild bank tools",function()
            if Writable() then Request(function() U.Legacy("magicInventory");R.MagicInventoryPage.SetTask("guild") end) end
        end)
    end
    local function Share()
        Title("Configuration sharing")
        Note("Configuration shares include rules and destination labels. Recipient identities, guild assignments and the account-wide Never transfer list remain local.")
        Button("Open configuration sharing",function() if not S.reviewPrivacy then S.Open("sharing") end end,"primary")
    end
    build=function()
        epoch=epoch+1;used={};y=0
        formX=0
        local rules=mode=="rules"
        ws:SetShown(rules);scroll:SetShown(not rules);status:SetShown(not rules)
        editorW=width-20
        U.Place(status,w,0,height-31,mode=="guild" and editorW-240 or editorW);content:SetWidth(editorW);root:SetWidth(editorW)
        if mode=="destinations" then Destinations() elseif mode=="protect" then Protect() elseif mode=="guild" then Guild() elseif mode=="share" then Share() end
        for kind,pool in pairs(pools) do
            for i=(used[kind] or 0)+1,#pool do
                local record=pool[i]
                record.callback=nil;record.options=nil;if record.frame.CloseMenu then record.frame:CloseMenu() end;record.frame:Hide()
            end
        end
        root:SetHeight(math.max(1,y));content:SetHeight(math.max(1,y));scroll:RefreshLayout()
        tabs:SetValue(mode)
    end
    tab=function(key)
        if key==mode then return end
        local function Show()
            design,notice=nil,nil;chosenId,chosenSlot,chosenCount,sourceSlot=nil,nil,nil,nil;mode=key;scroll:SetVerticalScroll(0);build();refresh()
            if S.ReflowText then S.ReflowText() end
        end
        if Request(Show) then Show() else tabs:SetValue(mode) end   -- a draft is asking first
    end
    refresh=function()
        if generation~=Profile() or privacy~=S.reviewPrivacy then
            generation=Profile();privacy=S.reviewPrivacy;fixture=nil;design=nil;designTab=nil;notice=nil
            chosenId,chosenSlot,chosenCount,sourceSlot=nil,nil,nil,nil;build()
        end
        ws:Sync()
        if mode=="rules" then ws:Refresh() end
        guildSave:SetShown(mode=="guild" and design~=nil);guildDiscard:SetShown(mode=="guild" and design~=nil)
        guildSave:SetEnabled(Writable() and design~=nil and designRevision==MI.Generation());guildDiscard:SetEnabled(DesignDirty())
        status:SetText(notice or "")
    end
    U.OnRefresh(w,refresh);w:SetHeight(height);refresh()
    local function Fixture()
        if not S.reviewPrivacy then return false end
        if privacy~=S.reviewPrivacy then refresh() end
        return true
    end
    local function ShowRules(id)
        if not Fixture() then return false end
        mode="rules";build()
        if id then ws.session:Open(id) end
        ws:ReviewTab("conditions");refresh()
        return true
    end
    w.review.drag=function() return ShowRules() and ws.shelf:ReviewDrag() end
    w.review.dragClear=function() return ws.shelf:ClearDrag() end
    function w:ReorderReviewDetails()
        local details=ws.shelf:ReviewDetails()
        local saved={}
        for i,rule in ipairs(MI.Rules()) do saved[i]=rule.id end
        details.savedOrder=table.concat(saved,",")
        details.sample=S.reviewPrivacy==true
        return details
    end
    w.review.rules=function() return ShowRules("review1") end
    w.review.edit=w.review.rules
    w.review.transferEditor=w.review.rules
    -- testing sits beside the rule now: this shows it against a real item
    w.review.test=function()
        if not (ShowRules("review1") and ws:ReviewTab("conditions")) then return false end
        local studio=ws.conditions.studio
        studio.preset="now";studio:Changed();return true
    end
    w.review.ruleStudio=function() return ws.conditions.studio end
    w.review.destination=function() return ShowRules("review1") and ws:ReviewTab("destination") end
    w.review.templates=function()
        if not ShowRules() then return false end
        ws.New("custom");return true
    end
    for _,key in ipairs({"destinations","protect","guild","share"}) do
        w.review[key]=function() if not Fixture() then return false end;mode=key;design=nil;designTab=nil;chosenSlot,sourceSlot=nil,nil;notice=nil;scroll:SetVerticalScroll(0);build();refresh();return true end
    end
end)
