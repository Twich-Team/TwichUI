-- Collection editors share the client-backed picker and a compact paged list.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local E = {}
U.CollectionEditors = E
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local function Plain(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

local function Generation()
    return R.Profiles and R.Profiles.Generation() or 0
end

local requestedItems={}
local function Item(id,bagInfo)
    local name = C_Item and C_Item.GetItemNameByID and Plain(C_Item.GetItemNameByID(id))
    if not name or name=="" then
        local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
        name = getInfo and Plain(getInfo(id))
    end
    local icon = bagInfo and Plain(bagInfo.iconFileID) or C_Item and C_Item.GetItemIconByID and Plain(C_Item.GetItemIconByID(id))
    if not icon and C_Item and C_Item.GetItemInfoInstant then
        local _,_,_,_,instantIcon=C_Item.GetItemInfoInstant(id)
        icon=Plain(instantIcon)
    end
    if (not name or name=="") and bagInfo then
        local link = Plain(bagInfo.hyperlink)
        if type(link)=="string" then name=link:match("|h%[(.-)%]|h") end
    end
    if name=="" then name=nil end
    if (not name or not icon) and not requestedItems[id] and C_Item and C_Item.RequestLoadItemDataByID then
        requestedItems[id]=true;C_Item.RequestLoadItemDataByID(id)
    end
    if not name then
        name=C_Item and C_Item.GetItemInfoInstant and Plain(C_Item.GetItemInfoInstant(id))==nil
            and ("Unavailable item "..id) or "Loading item..."
    end
    return name, icon or R.Icons.Path("gearComparison",36)
end

local function Spell(id)
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
    if info then return Plain(info.name) or ("Spell "..id), Plain(info.iconID) or QUESTION end
    return "Spell "..id, QUESTION
end

local function Choice(parent,w,x,y,width,options,value,change)
    local entries={}
    for _,option in ipairs(options) do entries[#entries+1]={value=option[1],label=option[2]} end
    return U.Place(C.Dropdown(w.ctx,parent,width,entries,value,change),parent,x,y)
end

-- The shared item and spell selector behind the {get,set,open} shape these editors use.
local function Picker(parent,width,w,config)
    local generation=Generation()
    local kind=config.kind or "item"
    local id
    local function Changed(entity)
        id=entity and entity.id or nil
        if config.select then config.select(id) end
    end
    local selector=U.Place(C.EntitySelector(parent,{
        ctx=w.ctx,kinds={kind},width=width,prompt=config.prompt,suggestions=config.suggestions,
        onSelect=Changed,onClear=function() Changed(nil) end,
    }),parent,0,0,width)
    local function Set(value)
        id=value
        selector:SetValue(value and {kind=kind,id=value} or nil)
        if config.select then config.select(id) end
    end
    U.OnRefresh(parent,function()
        if generation~=Generation() then generation=Generation();Set(nil) end
        if selector:IsVisible() then selector:Refresh() end
    end)
    local function OpenPicker()
        if not selector:IsVisible() then return false end
        S.Reveal(selector)
        return selector:Open()
    end
    if config.reviewRegistration~=false then w.review.openPicker=OpenPicker end
    return {get=function() return id end,set=Set,open=OpenPicker,selector=selector}
end

local function Report(message,ok,why)
    message:SetText(ok and "Changes saved." or tostring(why or "Could not make that change."))
end

-- A bounded viewport over ReorderList supports every stored entry. For a list
-- whose controller has no ordering semantics, use illustrated cards instead.
local function Ordered(parent,width,w,top,config)
    local perPage=config.scroll and 60 or 5
    local first=1
    local viewport, listParent
    if config.scroll then
        viewport,listParent=C.Scroll(w.ctx,parent)
        U.Place(viewport,parent,0,top+26,width-20,config.scroll)
        listParent:SetWidth(width-20)
    else listParent=parent end
    local list, entries, signature, generation, sample
    local summary=U.Text(parent,"","supporting",0,top,width-176)
    local function Refresh()
        local gen=Generation()
        if generation~=gen then generation=gen;first=1;sample=nil end
        local all=sample or config.list()
        if config.prepare then config.prepare(all,sample~=nil) end
        first=math.max(1,math.min(first,math.max(1,#all-perPage+1)))
        local shown,parts={},{}
        for index=first,math.min(#all,first+perPage-1) do
            local entry=config.entry(all[index],index)
            entry.sample=sample~=nil
            shown[#shown+1]=entry
            parts[#parts+1]=tostring(entry.id)..":"..entry.label..":"..tostring(entry.target)..":"..tostring(entry.enabled)..":"..tostring(entry.detail)
        end
        local key=gen.."/"..first.."/"..tostring(sample).."/"..table.concat(parts,"|")
        if key~=signature then signature=key;entries=shown;list:SetEntries(shown) end
        if config.shown then config.shown(all,sample~=nil) end
        summary:SetText(sample and "Sample data for review" or (#all>0 and ("%d–%d of %d"):format(first,math.min(first+perPage-1,#all),#all) or config.empty))
        if viewport then
            listParent:SetHeight(list:GetHeight());viewport:RequestLayout()
        else
            list.back:SetShown(#all>perPage);list.more:SetShown(#all>perPage)
            list.back:SetEnabled(not sample and first>1)
            list.more:SetEnabled(not sample and first+perPage-1<#all)
        end
        for i,item in ipairs(entries) do
            local row=list.rows[i]
            local function Move(delta)
                if sample or S.reviewPrivacy or generation~=Generation() then return end
                local position=first+i-1
                if position+delta>=1 and position+delta<=#all then config.move(item.id,delta);signature=nil;Refresh() end
            end
            row.up:SetEnabled(not sample and first+i-1>1)
            row.down:SetEnabled(not sample and first+i-1<#all)
            row.up:SetScript("OnClick",function() Move(-1) end)
            row.down:SetScript("OnClick",function() Move(1) end)
        end
    end
    list=C.ReorderList(w.ctx,listParent,viewport and width-20 or width,{},function(proposed)
        if not sample and not S.reviewPrivacy and generation==Generation() then
            local current=config.list()
            local valid=true
            for i,item in ipairs(entries or {}) do
                if not current[first+i-1] or config.entry(current[first+i-1]).id~=item.id then valid=false;break end
            end
            if valid then
                local before={}
                for i,item in ipairs(entries) do before[i]=item.id end
                local firstDifference
                for i,item in ipairs(proposed) do
                    if item.id~=before[i] then firstDifference=i;break end
                end
                local function Matches(from,to)
                    local order={}
                    for i,id in ipairs(before) do order[i]=id end
                    table.insert(order,to,table.remove(order,from))
                    for i,id in ipairs(order) do if id~=proposed[i].id then return false end end
                    return true
                end
                if firstDifference then
                    local from,to
                    for i=firstDifference+1,#before do
                        if Matches(firstDifference,i) then from,to=firstDifference,i;break end
                        if Matches(i,firstDifference) then from,to=i,firstDifference;break end
                    end
                    if from then
                        local delta=to>from and 1 or -1
                        for _=1,math.abs(to-from) do
                            if not config.move(before[from],delta) then break end
                        end
                    end
                end
            end
        end
        signature=nil; Refresh()
    end,{
        editorWidth=config.editorWidth,
        createEditor=function(cell) config.createEditor(cell,function() signature=nil;Refresh() end) end,
        bindEditor=function(cell,item) config.bindEditor(cell,item) end,
    })
    if viewport then U.Place(list,listParent,0,0,width-20)
    else
        U.Place(list,parent,0,top+34,width)
        list.back=U.Button(parent,"Previous",width-168,top-5,80,function()
        list:EndDrag(false);first=math.max(1,first-perPage+1);Refresh()
    end)
    list.more=U.Button(parent,"Next",width-80,top-5,80,function()
        list:EndDrag(false);first=first+perPage-1;Refresh()
    end)
    end
    U.OnRefresh(parent,Refresh);Refresh()
    if config.sample then
        w.review.collectionSample=function()
            if not S.reviewPrivacy then return false end
            sample=config.sample();first=1;signature=nil;Refresh();return true
        end
    end
    w.review.drag=function()
        if S.reviewPrivacy or #list:GetEntries()<2 then
            sample=config.sample and config.sample()
            first=1;signature=nil;Refresh()
        end
        if #list:GetEntries()<2 then return false end
        S.Reveal(list.rows[1])
        return list:BeginDrag(1) and list:MoveDrag(2,true)
    end
    w.review.dragClear=function()
        list:EndDrag(false);sample=nil;signature=nil;Refresh();return true
    end
    if config.onFocus then parent:HookScript("OnHide",w.review.dragClear)
    else w:HookScript("OnHide",w.review.dragClear) end
    function w:ReorderReviewDetails()
        local details=list:ReviewDetails()
        local saved={}
        for i,value in ipairs(config.list()) do saved[i]=tostring(config.entry(value,i).id) end
        details.savedOrder=table.concat(saved,",")
        details.sample=sample~=nil
        return details
    end
    if config.onFocus then
        config.onFocus(function(id)
            local all=config.list()
            for i,rule in ipairs(all) do
                if rule.id==id then
                    first=math.max(1,math.min(i,#all-perPage+1));signature=nil;Refresh()
                    local row=list.rows[i-first+1]
                    if row then
                        if viewport then viewport:RefreshLayout();viewport:SetVerticalScroll(math.max(0,(i-1)*38)) end
                        S.Reveal(row)
                        if row.editor and row.editor.target then
                            row.editor.target:SetFocus();row.editor.target:HighlightText()
                        end
                    end
                    return
                end
            end
        end)
    end
    return top+(viewport and config.scroll+26 or 34+perPage*38)
end

local function ItemPicker(parent,width,w,config)
    -- Item names can arrive after their icons and IDs. Refresh the visible
    -- editor when the client resolves those records.
    local function Start(self)
        self:RegisterEvent("GET_ITEM_INFO_RECEIVED");self:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    end
    parent:HookScript("OnShow",Start)
    parent:HookScript("OnHide",function(self)
        self:UnregisterEvent("GET_ITEM_INFO_RECEIVED");self:UnregisterEvent("ITEM_DATA_LOAD_RESULT")
    end)
    if parent:IsVisible() then Start(parent) end
    parent:SetScript("OnEvent",function(_,_,id)
        id=Plain(id)
        if id and requestedItems[id] and parent:IsVisible() then S.Refresh() end
    end)
    return Picker(parent,width,w,config)
end

function E.restock(parent,width,w)
    local RS=R.Restock
    local class=RS.PlayerClass()
    local mine=class
    local classes,seen={},{}
    local function ClassName(value)
        return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[value]) or (value:sub(1,1)..value:sub(2):lower())
    end
    local function ClassOption(value)
        if not value or seen[value] then return end
        seen[value]=true
        classes[#classes+1]={value,ClassName(value)..(value==mine and " (your class)" or "")}
    end
    ClassOption(mine)
    for _,value in ipairs(RS.SUGGESTION_CLASSES) do ClassOption(value) end
    local picker,focusItem
    local function SuggestedTarget(id)
        for _,entry in ipairs(RS.Suggestions(class)) do if entry.id==id then return entry.target end end
    end

    U.Section(parent,"Add a supply",0,0,width)
    local status
    picker=ItemPicker(U.Place(CreateFrame("Frame",nil,parent),parent,0,30,width-176,54),width-176,w,{
        prompt="Choose an item to keep stocked",
        suggestions=function()
            local entries={}
            for _,entry in ipairs(RS.Suggestions(class)) do
                entries[#entries+1]={kind="item",id=entry.id,note=(entry.listed and "On your list" or "Suggested, not added").." · "..entry.use}
            end
            return {{title="Class reagent suggestions",entries=entries}}
        end,
    })
    local function Added(id,ok,why,result)
        Report(status,ok,why)
        if not ok then return end
        status:SetText(result=="exists" and "Already on your list. Adjust its target below." or "Added. Adjust its target below.")
        S.Refresh()
        if focusItem then focusItem(id) end
    end
    U.Button(parent,"Add to supply list",width-164,41,164,function()
        if S.reviewPrivacy then return end
        local id=picker.get()
        if not id then status:SetText("Choose an item first.");return end
        local ok,why,result=RS.Add(id,SuggestedTarget(id))
        if ok then picker.set(nil) end
        Added(id,ok,why,result)
    end,"primary")
    status=U.Text(parent,"","supporting",0,90,width)

    -- Class reagents, always in view. Listing them adds and buys nothing.
    local shelf=C.Frame(w.ctx,"Frame",parent)
    local shelfTitle=U.Section(parent,"Class reagent suggestions",0,116,width-190)
    Choice(parent,w,width-180,112,180,classes,class,function(value) class=value;S.Refresh() end)
    local shelfNote=U.Text(parent,"","supporting",0,146,width)
    local columns=math.max(1,math.min(3,math.floor((width+8)/330)))
    local cardWidth=math.floor((width-(columns-1)*8)/columns)
    local cards={}
    local function Card(i)
        if cards[i] then return cards[i] end
        local card=U.Panel(shelf,((i-1)%columns)*(cardWidth+8),math.floor((i-1)/columns)*56,cardWidth,50)
        card.icon=card:CreateTexture(nil,"ARTWORK");U.Place(card.icon,card,8,9,32,32)
        card.name=U.Text(card,"","body",48,6,cardWidth-146);card.name:SetMaxLines(1)
        card.use=U.Text(card,"","supporting",48,27,cardWidth-146);card.use:SetMaxLines(1)
        card.action=U.Button(card,"Add",cardWidth-92,10,84,function()
            local entry=card.entry
            if not entry or S.reviewPrivacy then return end
            if entry.listed then if focusItem then focusItem(entry.id) end;return end
            Added(entry.id,RS.AddSuggestion(class,entry.id))
        end,"secondary",30)
        card:EnableMouse(true)
        card:SetScript("OnEnter",function(self)
            if not (GameTooltip and self.entry) then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.entry.id) end
            GameTooltip:AddLine(("For %s. Suggested target: %d."):format(self.entry.use,self.entry.target),0.8,0.8,0.8,true)
            GameTooltip:Show()
        end)
        card:SetScript("OnLeave",function(self) if GameTooltip and GameTooltip:GetOwner()==self then GameTooltip:Hide() end end)
        cards[i]=card
        return card
    end

    local listTop=C.Frame(w.ctx,"Frame",parent)
    U.Section(listTop,"Your supply list",0,0,width-280)
    local total=U.Text(listTop,"","supporting",width-280,5,280);total:SetJustifyH("RIGHT")
    U.Text(listTop,"Higher supplies are purchased first when money or the visit limit is short. Carried counts come from your bags now.","supporting",0,30,width)
    local function ColumnTitle(text,x,span)
        local label=U.Text(listTop,text,"supporting",x,66,span);label:SetJustifyH("CENTER")
    end
    ColumnTitle("Carried",width-506,80)
    ColumnTitle("Short",width-426,80)
    ColumnTitle("Target",width-322,58)
    ColumnTitle("Enabled",width-270,64)
    local body=C.Frame(w.ctx,"Frame",parent)
    local scan,listHeight
    local function Arrange()
        local suggestions=class and RS.Suggestions(class) or {}
        for i,entry in ipairs(suggestions) do
            local card=Card(i)
            local name,icon=Item(entry.id)
            card.entry=entry;card.icon:SetTexture(icon);card.name:SetText(name)
            card.use:SetText(entry.use.." · keep "..entry.target)
            card.action:SetLabel(entry.listed and "On list" or "Add")
            card:Show()
        end
        for i=#suggestions+1,#cards do cards[i].entry=nil;cards[i]:Hide() end
        shelfTitle:SetText(class and (ClassName(class)..(class==mine and " reagents (your class)" or " reagents")) or "Class reagent suggestions")
        shelfNote:SetText(#suggestions>0 and "Suggestions, not your bags or your list. Nothing is added or bought until you choose Add."
            or "No vendor reagents to suggest for this class. Choose another class, or add any item above.")
        local top=146+math.max(18,shelfNote:GetStringHeight() or 18)+8
        local shelfHeight=math.max(1,math.ceil(#suggestions/columns)*56)
        U.Place(shelf,parent,0,top,width,shelfHeight)
        U.Place(listTop,parent,0,top+shelfHeight+12,width,86)
        U.Place(body,parent,0,top+shelfHeight+98,width,listHeight or 300)
        parent:SetHeight(top+shelfHeight+98+(listHeight or 300)+8)
    end
    listHeight=Ordered(body,width,w,0,{
        list=RS.Rules, move=RS.Move,empty="No supplies yet. Choose an item or add a suggestion above.",scroll=252,
        shown=function(all,sample)
            total:SetText(sample and ("Sample data · %d supplies, not your list"):format(#all)
                or ("%d of %d supplies"):format(#all,RS.MAX_ITEMS))
        end,
        prepare=function(rules,sample)
            scan=nil
            if sample then
                scan={counts={[17031]=8,[17032]=10,[6948]=1},unknown={}};return
            end
            if S.reviewPrivacy or not parent:IsVisible() then return end
            local wanted={}
            for _,rule in ipairs(rules) do wanted[rule.id]=true end
            scan=RS.ScanBags(wanted)
        end,
        entry=function(rule)
            local name,icon=Item(rule.id)
            local count=scan and not scan.unknown[rule.id] and scan.counts[rule.id]
            local carried=count and tostring(count) or "—"
            local short=count and tostring(math.max(0,rule.target-count)) or "—"
            return {id=rule.id,label=name,icon=icon,target=rule.target,enabled=rule.enabled,
                detail=carried..":"..short,carried=carried,short=short}
        end,
        editorWidth=420,
        createEditor=function(cell,refresh)
            cell.carried=U.Text(cell,"","body",0,7,80);cell.carried:SetJustifyH("CENTER")
            cell.short=U.Text(cell,"","body",80,7,80);cell.short:SetJustifyH("CENTER")
            cell.target=U.Place(C.Input(w.ctx,cell,58,""),cell,184,2,58,29)
            cell.target:SetNumeric(true);cell.target:SetMaxLetters(4)
            cell.target:HookScript("OnEditFocusGained",function(self)
                self.editingId=cell.item and cell.item.id
                self.editingGeneration=Generation()
            end)
            cell.target:HookScript("OnEditFocusLost",function(self)
                local id,generation=self.editingId,self.editingGeneration
                self.editingId=nil
                if cell.item and cell.item.id==id and generation==Generation() and parent:IsVisible()
                    and not cell.item.sample and not S.reviewPrivacy then
                    local rule=RS.Rule(id)
                    local value=tonumber(self:GetText())
                    if rule and value~=rule.target then Report(status,RS.SetTarget(id,value));refresh() end
                end
            end)
            cell.target:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
            cell.target:SetScript("OnEscapePressed",function(self)
                self.editingId=nil
                if cell.item then self:SetText(tostring(cell.item.target)) end
                self:ClearFocus()
            end)
            cell.enabled=U.Place(C.Check(w.ctx,cell,"",false,function(value)
                if cell.item and not cell.item.sample and not S.reviewPrivacy then Report(status,RS.SetRuleEnabled(cell.item.id,value));refresh() end
            end,true,{compact=true,width=35,externalState=true}),cell,250,6)
            cell.remove=U.Button(cell,"Remove",288,3,80,function()
                if cell.item and not cell.item.sample and not S.reviewPrivacy then Report(status,RS.Remove(cell.item.id));refresh() end
            end,nil,28)
        end,
        bindEditor=function(cell,item)
            if cell.target:HasFocus() and cell.item and cell.item.id~=item.id then
                cell.target.editingId=nil;cell.target:ClearFocus()
            end
            cell.item=item;cell.carried:SetText(item.carried);cell.short:SetText(item.short)
            cell.short:SetTextColor(w.ctx:Color(tonumber(item.short) and tonumber(item.short)>0 and "warning" or "bodyText"))
            if not cell.target:HasFocus() then cell.target:SetText(tostring(item.target)) end
            cell.target:EnableMouse(not item.sample);cell.enabled:SetValue(item.enabled)
            cell.enabled:SetEnabled(not item.sample);cell.remove:SetEnabled(not item.sample)
        end,
        onFocus=function(fn) focusItem=fn end,
        sample=function() return {{id=17031,target=20,enabled=true},{id=17032,target=10,enabled=true},{id=6948,target=1,enabled=false}} end,
    })
    local events={"BAG_UPDATE_DELAYED","GET_ITEM_INFO_RECEIVED","ITEM_DATA_LOAD_RESULT"}
    local queued
    local function Listen(self) for _,event in ipairs(events) do self:RegisterEvent(event) end end
    parent:HookScript("OnShow",function(self) Listen(self);S.Refresh() end)
    parent:HookScript("OnHide",function(self)
        for _,event in ipairs(events) do self:UnregisterEvent(event) end
        if queued then queued:Cancel();queued=nil end
    end)
    -- A burst of bag updates and late item records is one redraw.
    parent:SetScript("OnEvent",function(self,event,id)
        if queued or not self:IsVisible() or event~="BAG_UPDATE_DELAYED" and not requestedItems[Plain(id) or 0] then return end
        queued=C_Timer.NewTimer(0.1,function() queued=nil;if self:IsVisible() then S.Refresh() end end)
    end)
    if parent:IsVisible() then Listen(parent) end
    U.OnRefresh(parent,Arrange);Arrange()
    w.review.restockAdd=function(id) picker.set(RS.ParseItem(id));return true end
    w.review.restockQuery=function(text) return picker.selector:SetQuery(text) end
    return parent:GetHeight()
end

local function Cards(parent,width,w,top,config)
    local selected, first, generation, refresh = nil,1,nil,nil
    local rows={}
    local summary=U.Text(parent,"","supporting",0,top,width-170)
    local prev=U.Button(parent,"Previous",width-168,top-4,80,function() first=math.max(1,first-4);refresh() end)
    local nextPage=U.Button(parent,"Next",width-80,top-4,80,function() first=first+4;refresh() end)
    for i=1,4 do
        local item
        local card=U.Card(parent,0,top+32+(i-1)*58,width,54,function()
            if item then selected=item.id;config.select(item);refresh() end
        end)
        local icon=card:CreateTexture(nil,"ARTWORK");U.Place(icon,card,9,10,32,32)
        local title=U.Text(card,"","body",50,7,width-182);title:SetMaxLines(1)
        local detail=U.Text(card,"","supporting",50,28,width-182);detail:SetMaxLines(1)
        local action=U.Button(card,"",width-118,12,104,function()
            if item and not S.reviewPrivacy then config.action(item);refresh() end
        end,nil,30)
        rows[i]=function(value)
            item=value;card:SetShown(value~=nil)
            if value then
                local label,texture,description=config.describe(value)
                icon:SetTexture(texture);title:SetText(label);detail:SetText(description)
                action:SetLabel(config.actionLabel(value));card:SetSelected(value.id==selected)
            end
        end
    end
    refresh=function()
        if generation~=Generation() then generation=Generation();first=1;selected=nil;config.select(nil) end
        local items=config.list()
        first=math.max(1,math.min(first,math.max(1,math.floor((#items-1)/4)*4+1)))
        summary:SetText(#items>0 and ("%d–%d of %d"):format(first,math.min(first+3,#items),#items) or config.empty)
        prev:SetEnabled(first>1);nextPage:SetEnabled(first+3<#items)
        for i,paint in ipairs(rows) do paint(items[first+i-1]) end
    end
    U.OnRefresh(parent,refresh);refresh()
    return top+32+4*58, function(id)
        selected=id
        for i,item in ipairs(config.list()) do if item.id==id then first=math.floor((i-1)/4)*4+1;break end end
        refresh()
    end
end

-- Known ammunition is a subordinate Foresight workspace. Registrations remain
-- the bounded controller list, and the browsing/registration UI never fabricates items.
function E.ammoWorkspace(parent,width,height,w,env)
    local A=R.AmmoItems
    local frame=C.Frame(w.ctx,"Frame",parent)
    frame:SetSize(width,height)
    local function CanWrite()
        return not S.reviewPrivacy and R.Profiles.Available()
    end
    local generation=Generation()
    local kind="auto"
    U.Icon(frame,"ammunition",0,0,40)
    U.Text(frame,"Known ammunition","heading",50,0,width-230)
    U.Text(frame,"Register server-specific ammunition for Foresight’s ranged weapon reminders.","caption",50,25,width-230)
    U.Button(frame,"‹ Back to reminders",width-164,4,164,env.back,"secondary",32)

    local gap=14
    local formWidth=math.min(410,math.floor(width*.41))
    local listWidth=width-formWidth-gap
    local form=U.Panel(frame,0,60,formWidth,232)
    local inner=formWidth-24
    U.Text(form,"Register ammunition","heading",12,10,inner)
    U.Text(form,"Choose an item from your bags or enter its reference.","caption",12,38,inner)
    local picker,register,classification
    local function PaintRegistration()
        if not register then return end
        local id=picker.get()
        local clientKind=id and A.Classify(id)
        if id and kind=="auto" then
            classification:SetText(A.ValidKind(clientKind) and ("Client recognizes "..A.KindLabel(clientKind):lower()..".")
                or "Automatic will register this item as arrows.")
        elseif id then classification:SetText("Register this item as "..A.KindLabel(kind):lower()..".")
        else classification:SetText("") end
        register:SetEnabled(id~=nil and CanWrite())
    end
    picker=ItemPicker(U.Place(CreateFrame("Frame",nil,form),form,12,63,inner,54),inner,w,{
        prompt="Choose ammunition",reviewRegistration=false,
        select=PaintRegistration,
    })
    U.Text(form,"Ammunition type","caption",12,129,inner)
    local kinds={{"auto","Automatic"}}
    for _,item in ipairs(A.KINDS) do kinds[#kinds+1]=item end
    local choice=Choice(form,w,12,149,inner-116,kinds,kind,function(value) kind=value;PaintRegistration() end)
    C.Tooltip(w.ctx,choice,{title="Ammunition type",text="Automatic uses the client's ammunition classification when available and defaults to arrows. A registered type takes precedence over the client's classification."})
    register=U.Button(form,"Register",formWidth-120,149,108,function()
        if not CanWrite() or generation~=Generation() then return end
        local id=picker.get()
        local ok,why,savedKind=A.Add(id,kind~="auto" and kind or nil)
        if ok then
            frame.message:SetText(why=="exists" and ("Already registered as "..A.KindLabel(savedKind):lower()..".")
                or ("Registered as "..A.KindLabel(savedKind):lower().."."))
            picker.set(nil)
        else frame.message:SetText(tostring(why or "Could not register this item.")) end
        frame:Refresh(); S.Refresh()
    end,"primary",32)
    classification=U.Text(form,"","caption",12,190,inner)
    classification:SetMaxLines(2)

    local infoTip
    local info=U.Button(frame,"About registrations",0,306,160,function() infoTip:Open() end,"secondary",28)
    infoTip=C.Tooltip(w.ctx,info,{title="How reminders use this list",text="Registrations tell Foresight how to recognize ammunition by item ID. They take precedence over the client's classification. Your bags and equipment are unaffected."})
    frame.message=U.Text(frame,"","body",0,348,formWidth)
    frame.message:SetMaxLines(3)

    local bottom=height-48
    local listHeight=bottom-60
    local list=U.Panel(frame,formWidth+gap,60,listWidth,listHeight)
    U.Text(list,"Registered ammunition","heading",12,10,listWidth-112)
    local count=U.Text(list,"","caption",listWidth-102,15,90)
    count:SetJustifyH("RIGHT")
    local scroll,content=C.Scroll(w.ctx,list)
    local rowWidth=listWidth-39
    U.Place(scroll,list,12,72,rowWidth,listHeight-84)
    content:SetWidth(rowWidth)
    local itemHeading=U.Text(list,"Item","caption",22,48,rowWidth-230)
    local kindHeading=U.Text(list,"Ammunition type","caption",rowWidth-188,48,130)
    local tableLine=C.Divider(w.ctx,list)
    U.Place(tableLine,list,12,67,rowWidth,1)
    local empty=C.Frame(w.ctx,"Frame",list)
    U.Place(empty,list,12,65,rowWidth,156)
    U.Icon(empty,"ammunition",(rowWidth-52)/2,11,52)
    local emptyTitle=U.Text(empty,"No registered ammunition","controlLabel",0,70,rowWidth)
    emptyTitle:SetJustifyH("CENTER")
    local emptyWords=U.Text(empty,"Register your first item to get started.","caption",14,96,rowWidth-28)
    emptyWords:SetJustifyH("CENTER")
    local rows={}
    local function Mutate(id,newKind)
        if not id or not CanWrite() or generation~=Generation() then return end
        local ok,why
        if newKind then ok,why=A.SetKind(id,newKind) else ok=A.Remove(id) end
        frame.message:SetText(ok and (newKind and "Ammunition type updated." or "Registration removed.") or tostring(why or "Could not change the registration."))
        frame:Refresh();S.Refresh()
    end
    local function Row()
        local row=C.Frame(w.ctx,"Button",content)
        row:SetSize(rowWidth,55)
        local border=C.Fill(w.ctx,row,"separator");border:SetDrawLayer("BACKGROUND",-4)
        local interior=C.Fill(w.ctx,row,"overlayBackground");interior:SetDrawLayer("BACKGROUND",-3)
        interior:ClearAllPoints();interior:SetPoint("TOPLEFT",1,-1);interior:SetPoint("BOTTOMRIGHT",-1,1)
        C.RowState(w.ctx,row,{variant="category"})
        row.icon=row:CreateTexture(nil,"ARTWORK");U.Place(row.icon,row,10,11,32,32)
        row.label=U.Text(row,"","controlLabel",51,7,rowWidth-258)
        row.ref=U.Text(row,"","caption",51,30,rowWidth-258)
        row.label:SetMaxLines(1);row.ref:SetMaxLines(1)
        row.kind=Choice(row,w,rowWidth-201,12,110,A.KINDS,"arrow",function(value)
            if row.item then Mutate(row.item.id,value) end
        end)
        row.remove=U.Button(row,"Remove",rowWidth-83,12,74,function()
            if row.item then Mutate(row.item.id) end
        end,"secondary",30)
        C.Tooltip(w.ctx,row,{title=function() return row.label:GetText() end,text=function()
            return row.item and ("Item ID "..row.item.id.." · "..A.KindLabel(row.item.kind))
        end})
        return row
    end
    U.Button(frame,"Configuration sharing",width-196,height-38,196,env.share,"secondary",32)
    U.Text(frame,"Registrations are saved immediately.","caption",0,height-30,width-212)

    function frame:Refresh()
        if generation~=Generation() then
            generation=Generation()
            kind="auto";choice:SetValue(kind);picker.set(nil)
            self.message:SetText("")
            scroll:SetVerticalScroll(0)
        end
        local items=A.List()
        count:SetText(("%d / %d"):format(#items,A.MAX))
        local hasItems=#items>0
        itemHeading:SetShown(hasItems);kindHeading:SetShown(hasItems);tableLine:SetShown(hasItems)
        empty:SetShown(not hasItems);scroll:SetShown(hasItems)
        for i,item in ipairs(items) do
            local row=rows[i]
            if not row then row=Row();rows[i]=row end
            local previous=row.item
            row.item=item
            local label,icon=Item(item.id)
            row.icon:SetTexture(icon);row.label:SetText(label);row.ref:SetText("Item ID "..item.id)
            if not previous or previous.id~=item.id or previous.kind~=item.kind then row.kind:SetValue(item.kind) end
            row.kind:SetEnabled(CanWrite());row.remove:SetEnabled(CanWrite())
            U.Place(row,content,0,(i-1)*61,rowWidth,55);row:Show()
        end
        for i=#items+1,#rows do rows[i].item=nil;rows[i]:Hide() end
        content:SetHeight(math.max(1,#items*61))
        scroll:RefreshLayout()
        PaintRegistration()
    end
    function frame:OpenPicker() return picker.open() end
    frame:HookScript("OnShow",function() frame:Refresh() end)
    U.OnRefresh(frame,function() if frame:IsVisible() then frame:Refresh() end end)
    frame:Refresh()
    return frame
end

-- Compatibility for the previous standalone route, sharing the workspace implementation.
function E.ammo(parent,width,w)
    local height=600
    local frame=E.ammoWorkspace(parent,width,height,w,{
        back=function() S.Open("reminders") end,
        share=function() S.Open("sharing") end,
    })
    U.Place(frame,parent,0,0,width,height)
    w.review.openPicker=function() return frame:OpenPicker() end
    return height
end

function E.stats(parent,width,w)
    local D,P,W,GE=R.GearData,R.GearPrefs,R.GearWeights,R.GearEval
    local trees,class,auto=D.Trees()
    if not trees or #trees==0 then U.Text(parent,"Talent data is currently unavailable.","supporting",0,0,width);return 46 end
    local tree=(auto or trees[1])
    local selected=tree.skillLine
    local choices,stats={},{}
    for _,v in ipairs(trees) do choices[#choices+1]={v.skillLine,v.name} end
    for _,group in ipairs(W.EDITOR) do for _,id in ipairs(group[2]) do stats[#stats+1]=id end end
    local list, signature
    local mode=Choice(parent,w,0,43,width,{{false,"Numeric weights"},{true,"Stat ranking"}},P.UsesPriority(class,selected),function(value)
        if not S.reviewPrivacy then P.SetUsesPriority(class,selected,value);S.Refresh() end
    end)
    Choice(parent,w,0,0,width,choices,selected,function(value)
        selected=value
        for _,v in ipairs(trees) do if v.skillLine==value then tree=v;break end end
        if list then list:EndDrag(false) end
        signature=nil;S.Refresh()
    end)
    local explanation=U.Text(parent,"","body",0,84,width);explanation:SetMaxLines(3)
    U.Button(parent,"Rank from class weights",0,142,180,function()
        if not S.reviewPrivacy then
            local who=D.Character()
            P.SetPriority(class,selected,W.PriorityFromWeights(D.BaseWeights(class,tree.def),who and who.ratingScale));S.Refresh()
        end
    end)
    U.Button(parent,"Clear ranking",188,142,132,function()
        local key,gen=selected,Generation()
        R.Interact.Confirm("TWICHUI_CENTER_CLEAR_STAT_RANKING","Clear this talent tree's ranking?",function()
            if not S.reviewPrivacy and gen==Generation() then P.SetPriority(class,key,nil);S.Refresh() end
        end,{accept="Clear"})
    end)
    local available
    local function Priority()
        local result={}
        for i,id in ipairs(P.Priority(class,selected) or {}) do result[i]=id end
        return result
    end
    local function Add(id,position)
        if not id or not W.ITEM_POINT[id] or S.reviewPrivacy then return end
        local order=Priority()
        for _,existing in ipairs(order) do if existing==id then return end end
        table.insert(order,math.min(position or #order+1,#order+1),id);P.SetPriority(class,selected,order);S.Refresh()
    end
    available=U.Place(C.Dropdown(w.ctx,parent,width-158,function()
        local out={{value="",label="Search available rankable stats"}}
        local ranked={}
        for _,id in ipairs(Priority()) do ranked[id]=true end
        for _,id in ipairs(stats) do
            if W.ITEM_POINT[id] and not ranked[id] then out[#out+1]={value=id,label=GE.Label(id)} end
        end
        return out
    end,"",function(value) available.stat=value end,{searchable=true}),parent,0,182)
    local handle=U.Place(C.DragHandle(w.ctx,parent,34),parent,width-154,182,34,32)
    C.Tooltip(w.ctx,handle,{title="Drag chosen stat into ranking",width=220})
    U.Button(parent,"Add to rank",width-110,182,110,function() Add(available.stat);available.stat=nil;available:SetValue("") end,"primary")
    U.Section(parent,"Ranked stats",0,230,width)
    local empty=U.Text(parent,"Add a ranked stat to get started.","supporting",0,260,width)
    local generation, renderedTree, reviewSample
    local panel=U.Place(CreateFrame("Frame",nil,parent),parent,0,257,width,1)
    list=C.ReorderList(w.ctx,panel,width,{},function(entries)
        if not S.reviewPrivacy and not reviewSample and generation==Generation() and selected==renderedTree then
            local order={}
            for _,item in ipairs(entries) do order[#order+1]=item.id end
            P.SetPriority(class,selected,order)
        end
        signature=nil;S.Refresh()
    end,{
        editorWidth=150,
        createEditor=function(cell)
            cell.value=U.Text(cell,"","supporting",0,8,70)
            cell.remove=U.Button(cell,"Unrank",74,3,74,function()
                if reviewSample or S.reviewPrivacy or not cell.item then return end
                local order=Priority()
                for i,id in ipairs(order) do if id==cell.item.id then table.remove(order,i);break end end
                P.SetPriority(class,selected,order);S.Refresh()
            end,nil,28)
        end,
        bindEditor=function(cell,item)
            cell.item=item
            cell.value:SetText(item.weight)
            cell.remove:SetEnabled(not reviewSample)
        end,
    })
    U.Place(list,panel,0,0,width)
    -- Drag a selected library entry to the desired insertion point. Keep the
    -- pending identity local until release and cancel on a profile/tree change.
    local host=parent
    while host:GetParent() and host:GetParent()~=UIParent do host=host:GetParent() end
    local ghost=C.Floating(w.ctx,host);ghost:SetSize(184,34);ghost:EnableMouse(false);ghost:Hide()
    local ghostText=U.Place(C.Text(w.ctx,ghost,"body",""),ghost,8,7,168)
    local marker=C.Frame(w.ctx,"Frame",panel);marker:SetHeight(3);marker:SetWidth(width);C.Fill(w.ctx,marker,"accentText");marker:Hide()
    local dragID,dragGeneration,dragTree,position
    local function Clear()
        dragID,position=nil,nil;ghost:SetScript("OnUpdate",nil);ghost:EnableKeyboard(false);ghost:Hide();marker:Hide()
    end
    local function Follow()
        local px,py=GetCursorPosition()
        if not dragID or not panel:IsVisible() or dragGeneration~=Generation() or dragTree~=selected then Clear();return end
        local gs=ghost:GetEffectiveScale()
        ghost:ClearAllPoints();ghost:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",px/gs+10,py/gs+10)
        local scale=panel:GetEffectiveScale()
        local x,y=px/scale,py/scale
        local l,r,t=panel:GetLeft(),panel:GetRight(),panel:GetTop()
        local size=#Priority()
        local height=math.max(40,list:GetHeight())
        position=nil
        if l and r and t and x>=l and x<=r and y<=t+8 and y>=t-height-10 then
            position=math.max(1,math.min(size+1,math.floor((t-y+19)/38)+1))
            marker:ClearAllPoints();marker:SetPoint("TOPLEFT",panel,"TOPLEFT",0,-(position-1)*38+1)
        end
        marker:SetShown(position~=nil)
    end
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart",function()
        if S.reviewPrivacy or not W.ITEM_POINT[available.stat] then return end
        dragID,dragGeneration,dragTree=available.stat,Generation(),selected
        ghostText:SetText(GE.Label(dragID))
        C.OpenFloating(w.ctx,ghost,handle,"drag")
        ghost:EnableKeyboard(true)
        ghost:SetScript("OnUpdate",Follow);Follow()
    end)
    handle:SetScript("OnDragStop",function()
        if not dragID then return end
        Follow()
        local id,target=dragID,position
        local valid=dragGeneration==Generation() and dragTree==selected
        Clear()
        if id and target and valid then Add(id,target);available.stat=nil;available:SetValue("") end
    end)
    ghost:HookScript("OnHide",function() if dragID then Clear() end end)
    ghost:SetScript("OnKeyDown",function(self,key)
        if not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(key~="ESCAPE") end
        if key=="ESCAPE" then Clear() end
    end)
    handle:HookScript("OnHide",Clear)
    local weights=U.Place(CreateFrame("Frame",nil,parent),parent,0,310,width,1)
    U.Section(weights,"Numeric weights",0,0,width)
    local page=1
    local rows={}
    local count=U.Text(weights,"","supporting",0,29,width-172)
    local prev=U.Button(weights,"Previous",width-168,24,80,function() page=page-1;S.Refresh() end)
    local more=U.Button(weights,"Next",width-80,24,80,function() page=page+1;S.Refresh() end)
    local message=U.Text(weights,"Enter saves a value from 0 to 1000.","supporting",0,323,width)
    for i=1,7 do
        local id
        local row=U.Place(CreateFrame("Frame",nil,weights),weights,0,62+(i-1)*36,width,32)
        local label=U.Text(row,"","body",0,7,width-226)
        local input=U.Place(C.Input(w.ctx,row,92,""),row,width-218,0,92,30)
        input:SetScript("OnEnterPressed",function(self)
            local value=tonumber(self:GetText());self:ClearFocus()
            if id and not S.reviewPrivacy and value and value>=0 and value<=1000 then
                P.SetWeight(class,selected,id,value~=(tree.def.weights[id] or 0) and value or nil)
                message:SetText("Weight saved.")
            elseif not S.reviewPrivacy then message:SetText("Enter a number from 0 to 1000.") end
            S.Refresh()
        end)
        U.Button(row,"Reset",width-118,0,116,function()
            if id and not S.reviewPrivacy then P.SetWeight(class,selected,id,nil);S.Refresh() end
        end,nil,30)
        rows[i]=function(stat,base)
            id=stat;row:SetShown(stat~=nil)
            if stat then
                label:SetText(GE.Label(stat)..(W.RATINGS[stat] and (W.PER_SKILL_POINT[stat] and " / skill" or " / %") or ""))
                if not input:HasFocus() then input:SetText(tostring(base[stat] or 0)) end
            end
        end
    end
    U.Button(weights,"Reset all numeric weights",0,349,width,function()
        local key,gen=selected,Generation()
        R.Interact.Confirm("TWICHUI_CENTER_RESET_STAT_WEIGHTS","Restore all numeric weights for this talent tree?",function()
            if not S.reviewPrivacy and gen==Generation() then P.ResetWeights(class,key);S.Refresh() end
        end,{accept="Reset"})
    end)
    U.OnRefresh(parent,function()
        if generation~=Generation() or renderedTree~=selected then page=1;reviewSample=nil;signature=nil;generation=Generation();renderedTree=selected end
        local priority=reviewSample or Priority()
        local rankMode=P.UsesPriority(class,selected)
        mode:SetValue(rankMode)
        explanation:SetText(rankMode and "Rank stats in guide order. Each rank is worth 80% of the previous rank; unranked eligible stats count zero." or "Assign a value per stat point. For example, 2 points at weight 1.5 contribute 3 upgrade points.")
        local key=selected..":"..tostring(reviewSample)..":"..table.concat(priority,",")
        local base=D.BaseWeights(class,tree.def)
        local derived=W.FromPriority(priority,base)
        if signature~=key then
            signature=key;local entries={}
            for i,id in ipairs(priority) do entries[i]={id=id,label=i..". "..GE.Label(id),weight=("%.2f"):format(derived[id] or 0)} end
            list:SetEntries(entries)
        end
        empty:SetShown(#priority==0)
        local top=257+math.max(39,list:GetHeight())+24
        U.Place(weights,parent,0,top,width,389)
        local shown={}
        for _,id in ipairs(stats) do if not rankMode or not W.ITEM_POINT[id] then shown[#shown+1]=id end end
        page=math.max(1,math.min(page,math.max(1,math.ceil(#shown/7))))
        count:SetText(rankMode and "Weights for unrankable stats" or ("Page %d of %d"):format(page,math.max(1,math.ceil(#shown/7))))
        prev:SetEnabled(page>1);more:SetEnabled(page*7<#shown)
        for i,paint in ipairs(rows) do paint(shown[(page-1)*7+i],base) end
        parent:SetHeight(top+389)
    end)
    w.review.drag=function()
        if S.reviewPrivacy or #list:GetEntries()<2 then reviewSample={"STR","AGI","STA"};signature=nil;S.Refresh() end
        S.Reveal(list.rows[1]);return list:BeginDrag(1) and list:MoveDrag(2,true)
    end
    w.review.dragClear=function() list:EndDrag(false);reviewSample=nil;signature=nil;S.Refresh();return true end
    function w:ReorderReviewDetails()
        local details=list:ReviewDetails()
        details.savedOrder=table.concat(Priority(),",")
        details.sample=reviewSample~=nil
        return details
    end
    return 710
end

-- Spells that already have alerts; the selector searches the spellbook itself.
local function SpellSuggestions()
    local entries,seen={},{}
    local function Add(id,note)
        if id and not seen[id] then seen[id]=true;entries[#entries+1]={kind="spell",id=id,note=note} end
    end
    for _,rule in ipairs(R.Hazard.List()) do Add(rule.spell,"On your alerts") end
    for _,rule in ipairs(R.HazardRules and R.HazardRules.Builtin() or {}) do Add(rule.spell,"Built-in hazard") end
    return {{title="Hazard spells",entries=entries}}
end

function E.hazard(parent,width,w)
    local H=R.Hazard
    local selected,picker,name,trigger,category,throttle,triggerChoice,categoryChoice,throttleChoice,message,enabled
    local function Load(rule)
        selected=rule and rule.id
        if not picker then return end
        picker.set(rule and rule.spell)
        name:SetText(rule and rule.name or "")
        trigger=rule and rule.trigger or "applied"
        category=rule and rule.category or "low"
        throttle=rule and rule.throttle or H.THROTTLE_DEFAULT
        triggerChoice:SetValue(trigger);categoryChoice:SetValue(category);throttleChoice:SetValue(throttle)
        enabled:SetValue(not rule or rule.enabled)
    end
    local bottom,select=Cards(parent,width,w,0,{
        list=H.List,empty="No custom aura alerts",select=Load,
        describe=function(rule)
            local spell,icon=Spell(rule.spell)
            return rule.name,icon,spell.." · "..(H.TRIGGER[rule.trigger] and H.TRIGGER[rule.trigger][2] or rule.trigger)
        end,
        actionLabel=function(rule) return rule.enabled and "Disable" or "Enable" end,
        action=function(rule)
            Report(message,H.SetRuleEnabled(rule.id,not rule.enabled))
            if selected==rule.id then Load(H.Find(selected)) end
        end,
    })
    local editor=U.Place(CreateFrame("Frame",nil,parent),parent,0,bottom+8,width,282)
    U.Section(editor,"Aura alert",0,0,width)
    picker=Picker(U.Place(CreateFrame("Frame",nil,editor),editor,0,30,width,54),width,w,{
        kind="spell",prompt="Choose a spell",suggestions=SpellSuggestions,
    })
    U.Text(editor,"Alert name","supporting",0,99,100)
    name=U.Place(C.Input(w.ctx,editor,width-108,""),editor,108,92)
    trigger,category,throttle="applied","low",H.THROTTLE_DEFAULT
    triggerChoice=Choice(editor,w,0,132,math.floor((width-8)/2),H.TRIGGERS,trigger,function(value) trigger=value end)
    categoryChoice=Choice(editor,w,math.floor((width-8)/2)+8,132,math.floor((width-8)/2),H.CATEGORIES,category,function(value) category=value end)
    local choices={}
    for value=H.THROTTLE[1],H.THROTTLE[2] do choices[#choices+1]={value,value.." sec cooldown"} end
    throttleChoice=Choice(editor,w,0,172,width-164,choices,throttle,function(value) throttle=value end)
    enabled=U.Place(C.Check(w.ctx,editor,"Enabled",true,nil,true),editor,width-154,174,150,28)
    message=U.Text(editor,"Choose an aura and when its sound should play.","supporting",0,214,width);message:SetMaxLines(2)
    local function Failure(reason,twin)
        local errors={duplicate="An alert for this aura and trigger already exists.",spell="Choose a valid spell.",name="Enter an alert name.",full="The custom alert list is full."}
        message:SetText(errors[reason] or tostring(reason or "Could not save the alert."))
        if twin then message:SetText("Overlaps with "..twin.name..". Choose a different trigger.") end
    end
    U.Button(editor,"Save alert",0,258,100,function()
        if S.reviewPrivacy then return end
        local spell=picker.get()
        local label=name:GetText()
        if label=="" and spell then label=Spell(spell) end
        local fields={spell=spell,name=label,trigger=trigger,category=category,throttle=throttle,enabled=enabled:GetValue()}
        local ok,id,twin
        if selected then ok,id=H.Update(selected,fields);if ok then id=selected end else ok,id,twin=H.Add(fields) end
        if ok then select(id);Load(H.Find(id));message:SetText("Alert saved.");S.Refresh() else Failure(id,twin) end
    end,"primary")
    U.Button(editor,"New",108,258,72,function() Load(nil);select(nil) end)
    U.Button(editor,"Remove",188,258,80,function()
        if selected and not S.reviewPrivacy then
            local id,gen=selected,Generation()
            R.Interact.Confirm("TWICHUI_CENTER_HAZARD_REMOVE","Remove this custom alert?",function()
                if gen==Generation() then H.Remove(id);Load(nil);select(nil);S.Refresh() end
            end,{accept="Remove"})
        end
    end)
    U.Button(editor,"Duplicate",276,258,86,function()
        if selected and not S.reviewPrivacy then
            local ok,id=H.DuplicateRule(selected)
            if ok then select(id);Load(H.Find(id));S.Refresh() else Failure(id) end
        end
    end)
    U.Button(editor,"Test sound",370,258,100,function() if R.HazardAlerts then R.HazardAlerts.TestSound(category) end end)
    Load(nil)
    return bottom+312
end
