-- Magic Inventory configuration uses the inventory model, never its transfer executor.
local R=TwichUI
local S,C=R.SettingsCenter,R.DesignComponents
local U,MI=S.Components,R.MagicInventory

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
local function Move(before,after)
    if #before~=#after then return end
    for from,a in ipairs(before) do
        for to,b in ipairs(after) do
            if from~=to and a.id==b.id then
                local ids={}
                for i,item in ipairs(before) do ids[i]=item.id end
                table.insert(ids,to,table.remove(ids,from))
                local same=true
                for i,id in ipairs(ids) do if id~=after[i].id then same=false;break end end
                if same then return a.id,to end
            end
        end
    end
end

S.Register("magicInventory",function(w)
    w.hasWorkspace=true
    local width,height=w.width,w.height or 654
    local shelfW=math.min(410,math.floor(width*.37))
    local editorW=width-shelfW-36
    local editorH=height-126
    local mode,selected,draft,recipient,dirty="rules",nil,nil,nil,false
    local generation,revision,fixture,notice,privacy
    local design,designRevision,designTab,designContext
    local keepValid,stackValid=true,true
    local rulePane="criteria"
    local refresh,build,select,tab
    local current,signature,list
    local function Profile() return R.Profiles.Generation() end
    local function Writable() return not S.reviewPrivacy and R.Profiles.Available() and generation==Profile() end
    local function LiveDraft() return Writable() and revision==MI.Generation() and keepValid and stackValid end
    local function IsDirty() return dirty or not keepValid or not stackValid or (design~=nil and MI.Design.Dirty(design)) end
    local function Tell(text) notice=text;if refresh then refresh() end end
    local function Result(ok,why)
        Tell(ok and "Saved." or (why or "The change was refused."))
        return ok
    end
    local function WithWrite(fn)
        if not Writable() then return end
        local ok,why=fn();signature=nil
        Result(ok,why)
        if ok then build() end
    end
    local function Rules()
        if S.reviewPrivacy then return fixture or {} end
        return MI.Rules()
    end
    local function Start(id,template)
        selected=id
        if id then
            draft=nil
            for _,rule in ipairs(Rules()) do if rule.id==id then draft=MI.CleanRule(rule);break end end
        else
            local label;draft,label=MI.FromTemplate(template or "custom")
            recipient={label=label}
        end
        if id then recipient={} end
        revision=MI.Generation();dirty=false;keepValid,stackValid=true,true;notice=nil;rulePane="criteria"
    end
    local function Request(action)
        if IsDirty() and not S.reviewPrivacy then
            local gen=Profile()
            R.Interact.Confirm("TWICHUI_CENTER_MI_DISCARD","Discard your unsaved transfer rule changes?",function()
                if gen==Profile() and w:IsVisible() then dirty=false;keepValid,stackValid=true,true;design=nil;draft=nil;action() end
            end)
            return false
        end
        action();return true
    end
    function w:RequestLeave(action)
        if not IsDirty() then return true end
        Request(action);return false
    end
    U.Text(w,"Magic Inventory","title",0,0,width-300)
    U.Text(w,"Prepare transfers, set priorities and protect your items.","body",0,39,width-300)
    U.Field(w,"magicInventory",width-275,0,270)
    local tabs={}
    local choices={{"rules","Rules"},{"destinations","Destinations"},{"protect","Safeguards"},{"guild","Guild bank"},{"share","Sharing"}}
    for i,entry in ipairs(choices) do
        tabs[entry[1]]=U.Button(w,entry[2],(i-1)*120,73,114,function() tab(entry[1]) end,"nav",32)
    end
    local shelf=U.Panel(w,0,114,shelfW,editorH-10)
    U.Section(shelf,"Rule priority",12,10,shelfW-24)
    U.Text(shelf,"Drag to set which rule is considered first.","supporting",12,38,shelfW-24)
    local function New()
        Request(function() Start(nil,"custom");mode="rules";build();refresh() end)
    end
    U.Button(shelf,"+ New rule",12,70,110,New,"primary",30)
    local templates=Options({"custom","cloth","herbs","ore","boe"},{custom="Custom items",cloth="Cloth to bank alt",herbs="Herbs to bank",ore="Ore to bank",boe="Uncommon BoE gear"})
    U.Place(C.Dropdown(w.ctx,shelf,shelfW-150,templates,"custom",function(v)
        Request(function() Start(nil,v);mode="rules";build();refresh() end)
    end),shelf,134,70,shelfW-146,30)
    local function Commit(id,to)
        if not Writable() then signature=nil;refresh();return end
        if Writable() and not IsDirty() and signature and revision==MI.Generation() then
            local ok,why=MI.MoveRuleTo(id,to);revision=MI.Generation();Result(ok,why)
        elseif Writable() and IsDirty() then Tell("Save or discard the draft before changing priority.") end
        signature=nil;refresh()
    end
    local shelfScroll,shelfContent=C.Scroll(w.ctx,shelf)
    U.Place(shelfScroll,shelf,12,110,shelfW-44,editorH-152)
    shelfContent:SetWidth(shelfW-44)
    list=C.ReorderList(w.ctx,shelfContent,shelfW-44,{},function(proposed)
        local id,to=Move(current or {},proposed)
        if id then Commit(id,to) else signature=nil;refresh() end
    end,{editorWidth=118,createEditor=function(cell)
        cell.edit=U.Button(cell,"Edit",0,4,58,function() select(cell.item.id) end,nil,25)
        cell.toggle=U.Button(cell,"Off",62,4,53,function()
            local item=cell.item
            if not Writable() or IsDirty() then return end
            local ok,why=MI.SetRuleEnabled(item.id,not item.enabled)
            if ok then
                Start(selected);if not selected then draft=nil end
                revision=MI.Generation();signature=nil;build()
            end
            Result(ok,why)
        end,nil,25)
    end,bindEditor=function(cell,item)
        cell.item=item;cell.edit:SetLabel(selected==item.id and "Editing" or "Edit")
        cell.toggle:SetLabel(item.enabled and "On" or "Off")
        cell.toggle:SetEnabled(not S.reviewPrivacy and not IsDirty())
    end})
    U.Place(list,shelfContent,0,0,shelfW-44)
    local pageLabel=U.Text(shelf,"","supporting",12,editorH-35,shelfW-24)
    local scroll,content=C.Scroll(w.ctx,w)
    U.Place(scroll,w,shelfW+16,114,editorW,editorH-42)
    content:SetWidth(editorW)
    local status=U.Text(w,"","supporting",shelfW+16,height-45,editorW)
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
        U.Place(record.frame,root,x,py,ww)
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
        local b=U.Place(record.frame,root,x,py,ww,h)
        b:SetLabel(text);if b.SetSelected then b:SetSelected(false) end
        return b
    end
    local function Button(text,callback,variant)
        local b=Action(text,0,y,math.min(editorW,260),callback,variant,31)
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
        local b=U.Place(record.frame,root,0,y+24,editorW,30)
        b:ClearFocus();b:SetText(tostring(value or ""))
        y=y+62;return b
    end
    local function Drop(label,options,value,onChange)
        Text(label,"controlLabel",0,y,editorW)
        local record=Acquire("drop",function(r)
            r.options={}
            return C.Dropdown(w.ctx,root,editorW,function() return r.options or {} end,nil,function(v)
                if r.callback then r.callback(v) end
            end,{searchable=true})
        end)
        record.callback=onChange;record.options=options
        local d=U.Place(record.frame,root,0,y+24,editorW,30)
        d:CloseMenu();d:Refresh();d:SetValue(value)
        y=y+62;return d
    end
    local function Check(label,value,onChange)
        local record=Acquire("check:"..label,function(r)
            return C.Check(w.ctx,root,label,false,function(v) if r.callback then r.callback(v) end end,true)
        end)
        record.callback=onChange
        local b=U.Place(record.frame,root,0,y,editorW,30)
        b:SetValue(value==true)
        y=y+38;return b
    end
    local function Change(key,value)
        if not draft then return end
        draft[key]=value;dirty=true;notice=nil;refresh()
    end
    local function EditSet(label,set,change,inventory)
        Title(label)
        local ids=Keys(set)
        local choices={}
        for _,id in ipairs(ids) do
            local facts=MI.ItemFacts(id)
            choices[#choices+1]={value=id,label=(facts and facts.name or "Item").." ("..id..")"}
        end
        Note(#ids.." items selected")
        if #choices>0 then Drop("Remove an item",choices,nil,function(id) change(id,false) end) end
        local box=Input("Item ID or link","")
        Button("Add item",function()
            local id=MI.ParseItem(box:GetText())
            if id then change(id,true) else Tell("Enter a valid item ID or link.") end
        end)
        if inventory then Button("Choose from bags",function()
            if not Writable() then return end
            local gen,rule,viewEpoch=Profile(),draft,epoch
            MI.Picker.Open({purpose=label,selected=set,onDone=function(chosen)
                if not Writable() or gen~=Profile() or rule~=draft or viewEpoch~=epoch or not root:IsVisible() then return end
                for id in pairs(set) do if not chosen[id] then change(id,false,true) end end
                for id in pairs(chosen) do change(id,true,true) end
                build();refresh()
            end})
        end) end
    end
    local function DestChoices(kind)
        local out={{value="",label="Choose destination"}}
        if not S.reviewPrivacy then
            for _,d in ipairs(MI.Dests()) do if d.kind==kind then out[#out+1]={value=d.id,label=d.label} end end
        end
        return out
    end
    local function EditRule()
        if not draft then Title("Choose a rule");Note("Create a rule or choose one from the priority list.");return end
        if draft.design then
            Title(draft.name)
            Note("This rule belongs to a saved guild bank arrangement.")
            Button("Edit arrangement",function() tab("guild") end,"primary")
            if selected then Check("Rule enabled",draft.enabled,function(v)
                if Writable() then Result(MI.SetRuleEnabled(selected,v));Start(selected);build();refresh() end
            end) end
            return
        end
        Title(draft.id and "Edit transfer rule" or "New transfer rule")
        Action("Save rule",editorW-230,0,108,function()
            if not LiveDraft() then Tell("Check the quantity fields or discard and reopen a changed rule.");return end
            local id,why=MI.SaveRuleDraft(draft,recipient,selected)
            if id then Start(id);signature=nil;build();Tell("Rule saved.") else Tell(why) end
        end,"primary",27)
        Action("Discard",editorW-116,0,116,function() Start(selected);build();refresh() end,"secondary",27)
        Input("Rule name",draft.name,function(v) Change("name",v) end)
        Check("Rule enabled",draft.enabled,function(v) Change("enabled",v) end)
        local panes={{"criteria","Criteria"},{"destination","Destination"},{"test","Test & manage"}}
        for i,entry in ipairs(panes) do
            local bw=math.floor(editorW/3)-4
            local b=Action(entry[2],(i-1)*(bw+4),y,bw,function() if keepValid and stackValid then rulePane=entry[1];build() else Tell("Correct the quantity before leaving this panel.") end end,"nav",30)
            b:SetSelected(rulePane==entry[1])
        end
        y=y+40
        if rulePane=="criteria" then
        Title("Item criteria")
        Note("All configured filter types must match. Categories and qualities match any selected option. Included items override filters; exclusions take precedence.")
        local categories={}
        for _,cat in ipairs(MI.Categories()) do categories[#categories+1]={value=cat.key,label=cat.group.." / "..cat.label} end
        Drop("Add category",categories,nil,function(v)
            for _,cat in ipairs(draft.cats) do if cat==v then return end end
            if #draft.cats>=MI.MAX_CATS then Tell("Category limit reached.");return end
            draft.cats[#draft.cats+1]=v;dirty=true;build();refresh()
        end)
        if #draft.cats>0 then
            local opts={}
            for _,cat in ipairs(draft.cats) do opts[#opts+1]={value=cat,label=MI.CategoryName(cat) or cat} end
            Drop("Selected categories · remove",opts,nil,function(v)
                for i,cat in ipairs(draft.cats) do if cat==v then table.remove(draft.cats,i);break end end
                dirty=true;build();refresh()
            end)
        end
        local qualities={}
        for i=0,7 do qualities[#qualities+1]={value=i,label=MI.QualityName(i)} end
        for _,quality in ipairs(qualities) do
            Check(quality.label,draft.qualities[quality.value],function(v)
                draft.qualities[quality.value]=v and true or nil;dirty=true;refresh()
            end)
        end
        Drop("Equipment",Options({"any","equipment","other"},{any="Any item",equipment="Equipment",other="Other items"}),draft.equip,function(v) Change("equip",v) end)
        Drop("Binding",Options({"any","boe","nobind"},{any="Any binding",boe="Unbound bind-on-equip",nobind="Unbound items"}),draft.bind,function(v) Change("bind",v) end)
        local function Set(key,other,id,on,quiet)
            if on and not draft[key][id] and #Keys(draft[key])>=MI.MAX_IDS then Tell("Item limit reached.");return end
            draft[key][id]=on and true or nil
            if on then draft[other][id]=nil end
            dirty=true;if not quiet then build();refresh() end
        end
        EditSet("Also include",draft.include,function(id,on,quiet) Set("include","exclude",id,on,quiet) end,true)
        EditSet("Never include",draft.exclude,function(id,on,quiet) Set("exclude","include",id,on,quiet) end,true)
        elseif rulePane=="destination" then
        Title("Destination and quantity")
        Drop("Action",Options(MI.KIND_ORDER,MI.KIND_LABEL),draft.kind,function(v)
            if draft.design then Tell("Edit the arrangement in Guild bank.");return end
            if draft.kind~=v then draft.dest=nil;recipient={};Change("kind",v);build() end
        end)
        if MI.NEEDS_DEST[draft.kind] then
            Drop("Saved destination",DestChoices(draft.kind),draft.dest or "",function(v) recipient={};Change("dest",v~="" and v or nil);build() end)
        end
        if draft.kind=="mail" then
            local resolved=not S.reviewPrivacy and draft.dest and MI.Resolve(draft.dest)
            Input("Recipient character",recipient.text or (resolved and resolved.recipient),function(v) recipient.text=v;dirty=true;refresh() end)
            Check("All my characters",recipient.allChars==true,function(v) recipient.allChars=v;dirty=true;refresh() end)
            Check("Update other rules using this destination",recipient.updateShared==true,function(v) recipient.updateShared=v;dirty=true;refresh() end)
        end
        if MI.HAS_FLOW[draft.kind] then Drop("Transfer direction",Options(MI.FLOW_ORDER,MI.FLOW_LABEL),draft.flow or "deposit",function(v) Change("flow",v) end) end
        Input("Keep or replenish this many of each item",draft.keep,function(v)
            local n=tonumber(v);keepValid=n and n==math.floor(n) and n>=0 and n<=MI.MAX_KEEP; if keepValid then Change("keep",n) else Tell("Enter a whole quantity from 0 to "..MI.MAX_KEEP) end
        end)
        if draft.kind=="guild" then Input("Target stack size (0 uses default)",draft.stack,function(v)
            local n=tonumber(v);stackValid=n and n==math.floor(n) and n>=0 and n<=MI.MAX_STACK;if stackValid then Change("stack",n) else Tell("Enter a valid stack size.") end
        end) end
        else
        Title("Test item criteria")
        local test=Input("Sample item ID or link","")
        local bound=false
        Check("Sample is soulbound",bound,function(v) bound=v end)
        Button("Evaluate sample item",function()
            local id=MI.ParseItem(test:GetText());local facts=id and MI.ItemFacts(id)
            if not facts then Tell("Sample item data is unavailable.");return end
            local match=MI.Match(draft,facts,{bound=bound})
            Tell("Criteria result: "..(match or "no match")..". Transfer safety and priority are evaluated at review.")
        end)
        if selected then
            Button("Duplicate saved rule",function() Request(function()
                if Writable() then local id,why=MI.DuplicateRule(selected);if id then Start(id);build();signature=nil;refresh() else Tell(why) end end
            end) end)
            Button("Delete saved rule",function()
                if not Writable() then return end
                local id,gen=selected,Profile()
                R.Interact.Confirm("TWICHUI_CENTER_MI_DELETE","Delete this saved transfer rule?",function()
                    if Writable() and gen==Profile() and id==selected then
                        if MI.DeleteRule(id) then Start(nil);draft=nil;signature=nil;build();refresh() end
                    end
                end)
            end,"danger")
        end
        end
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
                    if Writable() then local gen=Profile();R.Interact.Confirm("TWICHUI_CENTER_MI_UNSHARE","Clear this account-wide recipient?",function()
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
                R.Interact.Confirm("TWICHUI_CENTER_MI_DEST_DELETE","Delete this destination? Rules using it will need a destination.",function()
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
        Title("Guild bank arrangement")
        Note("Design the arrangement of saved rules. Actual contents, tab permissions and item movements are reviewed at the guild bank.")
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
            Drop("Guild tab",opts,designTab,function(v) designTab=v;build() end)
            local t=design.tabs[designTab]
            local chosenId,chosenSlot,chosenCount,sourceSlot
            local cellSize=math.floor(math.min((editorW-12)/7,30))
            Title("Reserved stacks")
            Note("Select an item and click an empty slot to reserve it. Select an occupied slot, then a new slot to move it.")
            Input("Item ID or link","",function(v) chosenId=MI.ParseItem(v) end)
            Input("Stack quantity (empty uses full stack)","",function(v) chosenCount=tonumber(v) end)
            Button("Automatically place item in this tab",function() if chosenId then Edit(D.AssignTab,chosenId,designTab) end end)
            local slotStatus=Text("No reserved slot selected","supporting",0,y,editorW)
            y=y+26
            local gridY=y
            for col=1,7 do
                for row=1,14 do
                    local slot=(col-1)*14+row
                    local pos=t and t.slots[slot]
                    local record=Acquire("slot",function(r)
                        local face=U.QuietCard(root,0,0,cellSize-2,cellSize-2,function() if r.callback then r.callback() end end)
                        r.art=face:CreateTexture(nil,"ARTWORK");r.art:SetAllPoints(face)
                        r.count=U.Text(face,"","supporting",2,cellSize-17,cellSize-4)
                        return face
                    end)
                    local button=U.Place(record.frame,root,(col-1)*cellSize,gridY+(row-1)*cellSize,cellSize-2,cellSize-2)
                    record.callback=function()
                        if not Writable() and not S.reviewPrivacy then return end
                        if sourceSlot and sourceSlot~=slot then
                            Edit(D.MoveStack,designTab,sourceSlot,designTab,slot)
                        elseif pos then
                            sourceSlot=slot;chosenSlot=slot
                            slotStatus:SetText("Slot "..slot.." · item "..pos.id.." × "..pos.count)
                        elseif chosenId then
                            Edit(D.PlaceSlot,chosenId,designTab,slot,chosenCount)
                        end
                    end
                    if pos then
                        local facts=MI.ItemFacts(pos.id)
                        record.art:SetTexture(facts and facts.icon or 134400)
                        record.count:SetText(tostring(pos.count))
                    end
                    record.art:SetShown(pos~=nil);record.count:SetShown(pos~=nil)
                end
            end
            y=y+cellSize*14+10
            Button("Unreserve selected stack",function() if chosenSlot then Edit(D.Unreserve,designTab,chosenSlot) end end)
            Button("Remove selected stack",function() if chosenSlot then Edit(D.RemoveStack,designTab,chosenSlot) end end)
            Drop("Automatic placement layout",Options(MI.LAYOUT_ORDER,MI.LAYOUTS),t and t.layout or "packed",function(v)
                if not Writable() and not S.reviewPrivacy then return end
                local ok,why=D.SetLayout(design,designTab,v)
                if ok then build() end;Tell(why)
            end)
            local cats={}
            for _,cat in ipairs(MI.Categories()) do cats[#cats+1]={value=cat.key,label=cat.label} end
            Drop("Assign category",cats,nil,function(v) Edit(D.AddCategory,designTab,v) end)
            if t then
                local remove={}
                for _,cat in ipairs(t.cats) do remove[#remove+1]={value=cat,label=MI.CategoryName(cat) or cat} end
                if #remove>0 then Drop("Remove category",remove,nil,function(v) Edit(D.RemoveCategory,designTab,v) end) end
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
            Button("Save arrangement",function()
                if not Writable() or designRevision~=MI.Generation() or guild~=D.GuildNow() then Tell("Guild or rules changed. Reopen the arrangement.");return end
                local ok,why=D.Save(design)
                if ok then design=nil;revision=MI.Generation();build() end
                Tell(ok and "Arrangement saved." or why)
            end,"primary")
            Button("Discard arrangement draft",function() design=nil;build();refresh() end)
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
        if mode=="rules" then EditRule() elseif mode=="destinations" then Destinations() elseif mode=="protect" then Protect() elseif mode=="guild" then Guild() else Share() end
        for kind,pool in pairs(pools) do
            for i=(used[kind] or 0)+1,#pool do
                local record=pool[i]
                record.callback=nil;record.options=nil;if record.frame.CloseMenu then record.frame:CloseMenu() end;record.frame:Hide()
            end
        end
        root:SetHeight(math.max(1,y));content:SetHeight(math.max(1,y));scroll:RefreshLayout()
        for key,b in pairs(tabs) do b:SetSelected(key==mode) end
    end
    select=function(id) Request(function() Start(id);mode="rules";scroll:SetVerticalScroll(0);build();refresh() end) end
    tab=function(key)
        if key==mode then return end
        Request(function() if mode=="rules" then Start(selected);if not selected then draft=nil end end;dirty=false;mode=key;scroll:SetVerticalScroll(0);build();refresh() end)
    end
    refresh=function()
        if generation~=Profile() or privacy~=S.reviewPrivacy then
            generation=Profile();privacy=S.reviewPrivacy;revision=MI.Generation();shelfScroll:SetVerticalScroll(0);selected=nil;draft=nil;design=nil;dirty=false;keepValid,stackValid=true,true;signature=nil;build()
        end
        local rules=Rules()
        if not draft and not design then revision=MI.Generation() end
        local entries,parts={},{}
        for i=1,#rules do
            local rule=rules[i]
            local label=i..". "..rule.name..(rule.enabled and "" or " (Off)")
            entries[#entries+1]={id=rule.id,enabled=rule.enabled,label=label,icon=rule.kind=="mail" and 133467 or rule.kind=="guild" and 133131 or 133633}
            parts[#parts+1]=rule.id..label
        end
        local key=table.concat(parts,"|")..tostring(selected)..tostring(IsDirty())
        if key~=signature then
            signature=key;current=entries;list:SetEntries(entries)
            shelfContent:SetHeight(math.max(1,#rules*38))
            shelfScroll:RefreshLayout()
        end
        if mode~="rules" then revision=MI.Generation() end
        if mode=="rules" and not IsDirty() and selected and (not draft or revision~=MI.Generation()) then
            Start(selected);if not draft then selected=nil end;build()
        end
        pageLabel:SetText(#rules==0 and "No saved rules" or ("%d rules · drag or use arrows"):format(#rules))
        local message=notice
        if not message and draft and mode=="rules" then
            local _,why=MI.DraftProblem(draft,recipient)
            message=why or (dirty and "Unsaved draft" or "Ready to configure")
        end
        status:SetText(message or "")
    end
    U.OnRefresh(w,refresh);w:SetHeight(height);refresh()
    local function Fixture()
        if not S.reviewPrivacy then return false end
        if privacy~=S.reviewPrivacy then refresh() end
        fixture={}
        for i,name in ipairs({"Cloth to bank alt","Herbs to bank","Ore to guild bank"}) do
            local rule=MI.FromTemplate("custom");rule.id="review"..i;rule.name=name;rule.kind=i==1 and "mail" or i==2 and "bank" or "guild";rule.include={[2589]=true};rule.enabled=i~=3
            fixture[i]=rule
        end
        return true
    end
    w.review.drag=function()
        if not Fixture() then return false end
        shelfScroll:SetVerticalScroll(0);signature=nil;refresh();return list:BeginDrag(1) and list:MoveDrag(2,true)
    end
    w.review.dragClear=function() list:EndDrag(false);signature=nil;refresh();return true end
    function w:ReorderReviewDetails()
        local details=list:ReviewDetails()
        local saved={}
        for i,rule in ipairs(MI.Rules()) do saved[i]=rule.id end
        details.savedOrder=table.concat(saved,",")
        details.sample=S.reviewPrivacy==true and fixture~=nil
        return details
    end
    w.review.rules=function() if not Fixture() then return false end;shelfScroll:SetVerticalScroll(0);Start("review1");mode="rules";build();refresh();return true end
    w.review.edit=w.review.rules
    w.review.transferEditor=w.review.rules
    w.review.test=function() if not w.review.rules() then return false end;rulePane="test";build();return true end
    w.review.destination=function() if not w.review.rules() then return false end;rulePane="destination";build();return true end
    w.review.templates=function() if not Fixture() then return false end;Start(nil,"custom");mode="rules";build();refresh();return true end
    for _,key in ipairs({"destinations","protect","guild","share"}) do
        w.review[key]=function() if not Fixture() then return false end;mode=key;design=nil;build();refresh();return true end
    end
end)
