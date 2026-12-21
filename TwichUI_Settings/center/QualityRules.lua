-- Settings Center workspaces for everyday automation and rules.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local function Register(key, spec)
    for _,group in ipairs(spec.groups or {}) do
        for i,selector in ipairs(group.rows) do
            if type(selector)=="string" and selector:sub(1,2)=="~^" then
                local prefix=selector:sub(3)
                group.rows[i]=function(row) return row.id:sub(1,#prefix)==prefix end
            end
        end
    end
    S.Register(key, function(w) U.Workspace(w, spec) end)
end

local function Group(title, rows)
    return { title=title, rows=rows }
end

local function Report(ok, why)
    if ok == false and why then R.Print("%s", tostring(why)) end
    S.Refresh()
end

local function Confirm(key, text, action, accept)
    local generation=R.Profiles.Generation()
    R.Interact.Confirm("TWICHUI_CENTER_" .. key, text, function()
        if not S.reviewPrivacy and generation==R.Profiles.Generation() then action() end
    end, { accept=accept or "Remove" })
end

local function Input(parent, w, x, y, width, value)
    return U.Place(C.Input(w.ctx, parent, width, value or ""), parent, x, y)
end

local function Choice(parent, w, x, y, width, list, value, changed)
    local options = {}
    for _, entry in ipairs(list) do
        options[#options+1] = { value=entry[1], label=entry[2] }
    end
    return U.Place(C.Dropdown(w.ctx,parent,width,options,value,changed),parent,x,y)
end

-- ReorderList reports the proposed single move as a new sequence. Recover the
-- moved identity by replaying the two possible moves at the first difference.
local function FindMove(before, after)
    local first
    for i,item in ipairs(before) do
        if not after[i] or item.id~=after[i].id then first=i; break end
    end
    if not first or #before~=#after then return end
    local function Matches(from,to)
        local copy={}
        for i,item in ipairs(before) do copy[i]=item.id end
        table.insert(copy,to,table.remove(copy,from))
        for i,id in ipairs(copy) do if id~=after[i].id then return false end end
        return true
    end
    for i=first+1,#before do
        if after[i].id==before[first].id and Matches(first,i) then return first,i end
        if before[i].id==after[first].id and Matches(i,first) then return i,first end
    end
end

-- A review can show the ghost and insertion marker without committing a move.
local function ReviewDrag(w,list)
    w.review.drag=function()
        if #list:GetEntries()<2 then return false end
        S.Reveal(list.rows[1])
        if not list:BeginDrag(1) then return false end
        return list:MoveDrag(2,true)
    end
    w.review.dragClear=function() list:EndDrag(false); return true end
    function w:ReorderReviewDetails() return list:ReviewDetails() end
end

-- Reusable paged collection, with a selection independent of profile writes.
local function Listing(parent, width, w, top, config)
    local count, perPage, page = 0, 4, 1
    local rows, selected, items = {}, nil, {}
    local profile
    local info = U.Text(parent,"","muted",0,top,width-172)
    local back = U.Button(parent,"Previous",width-164,top-5,80,function() page=page-1; S.Refresh() end)
    local nextPage = U.Button(parent,"Next",width-78,top-5,78,function() page=page+1; S.Refresh() end)
    for i=1,perPage do
        local p = U.Card(parent,0,top+35+(i-1)*66,width,60,function()
            local index=(page-1)*perPage+i
            selected=items[index] and items[index].id
            if config.select then config.select(selected) end
            S.Refresh()
        end)
        local title=U.Text(p,"","body",12,8,width-122)
        local detail=U.Text(p,"","muted",12,29,width-122)
        title:SetMaxLines(1); detail:SetMaxLines(1)
        local action=U.Button(p,"",width-100,13,88,function()
            local entry=items[(page-1)*perPage+i]
            if entry and config.action then config.action(entry) end
            S.Refresh()
        end)
        rows[i]={panel=p,title=title,detail=detail,action=action}
        if not config.action then action:Hide() end
    end
    local empty=U.Text(parent,config.empty or "Nothing has been added yet.","muted",12,top+54,width-24)
    local function Refresh()
        local currentProfile=R.Profiles and R.Profiles.Current()
        if profile~=currentProfile then
            selected=nil; page=1; profile=currentProfile
        end
        items=config.list()
        count=#items
        page=math.min(math.max(page,1),math.max(1,math.ceil(count/perPage)))
        local found
        for _, item in ipairs(items) do if item.id==selected then found=item end end
        if not found then selected=items[1] and items[1].id end
        info:SetText(("%d %s · Page %d of %d"):format(count,config.noun or "entries",page,math.max(1,math.ceil(count/perPage))))
        back:SetEnabled(page>1); nextPage:SetEnabled(page*perPage<count)
        empty:SetShown(count==0)
        for i,row in ipairs(rows) do
            local item=items[(page-1)*perPage+i]
            row.panel:SetShown(item~=nil)
            if item then
                row.title:SetText(config.title(item)); row.detail:SetText(config.detail and config.detail(item) or "")
                row.panel:SetSelected(item.id==selected)
                if config.action then row.action:SetLabel(config.actionLabel(item)) end
            end
        end
        if config.paint then config.paint(selected) end
    end
    U.OnRefresh(parent,Refresh)
    return function() return selected end, function(id)
        selected=id
        for i,item in ipairs(config.list()) do if item.id==id then page=math.ceil(i/perPage); break end end
        S.Refresh()
    end, top+35+perPage*66
end

local function MarkerCollection(kind)
    return function(parent,width,w)
        local M,B=R.Markers,R.MarkerBar
        local bar=kind=="bar"
        local cycle=bar and "target" or kind
        U.Section(parent,bar and "Markers on the bar" or "Cycle order",0,0,width)
        if not bar then
            U.Text(parent,"Drag the handle or use the arrows to change the cycle.", "muted",0,27,width)
            local list
            local signature
            local function Refresh()
                local entries,parts={},{}
                for i,id in ipairs(M.Order(cycle)) do
                    local on=M.IsOn(cycle,id)
                    entries[i]={id=id,label=M.Name(cycle,id),icon=M.Texture(cycle,id),on=on}
                    parts[i]=id..":"..tostring(on)
                end
                local nextSignature=table.concat(parts,",")
                if nextSignature~=signature then signature=nextSignature; list:SetEntries(entries) end
            end
            list=C.ReorderList(w.ctx,parent,width,{},function(entries)
                if S.reviewPrivacy then signature=nil; Refresh(); return end
                local ids={}
                for i,item in ipairs(entries) do ids[i]=item.id end
                Report(M.SetOrder(cycle,ids))
                signature=nil; Refresh()
            end,{
                editorWidth=110,
                createEditor=function(cell)
                    cell.check=U.Place(C.Check(w.ctx,cell,"Included",false,function(on)
                        if cell.item then Report(M.SetOn(cycle,cell.item.id,on)) end
                    end,true,{externalState=true}),cell,1,3,108,28)
                end,
                bindEditor=function(cell,item)
                    cell.item=item; cell.check:SetValue(item.on)
                end,
            })
            U.Place(list,parent,0,50,width)
            U.OnRefresh(parent,Refresh)
            ReviewDrag(w,list)
            U.Button(parent,"Reset cycle order",0,361,150,function()
                Confirm("MARKER_ORDER_"..cycle,"Restore the default marker order?",function() M.ResetOrder(cycle); S.Refresh() end,"Reset")
            end)
            return 402
        end
        local gap=5
        local tileWidth=math.floor((width-gap*7)/8)
        for i=1,8 do
            local x=(i-1)*(tileWidth+gap)
            local function ID() return M.Order(cycle)[i] end
            local tile=U.Card(parent,x,30,tileWidth,85,function()
                local id=ID()
                B.Set("show"..id,not B.Get("show"..id))
                S.Refresh()
            end)
            local icon=tile:CreateTexture(nil,"ARTWORK"); U.Place(icon,tile,(tileWidth-32)/2,10,32,32)
            local label=U.Text(tile,"","muted",3,48,tileWidth-6); label:SetJustifyH("CENTER")
            local num=U.Text(tile,"","caption",3,65,tileWidth-6); num:SetJustifyH("CENTER")
            U.OnRefresh(parent,function()
                local id=ID(); local on=B.Get("show"..id)
                icon:SetTexture(M.Texture(cycle,id)); icon:SetDesaturated(not on)
                label:SetText(M.Name(cycle,id)); num:SetText(on and "Included" or "Skipped"); tile:SetSelected(on)
            end)
        end
        return 124
    end
end

Register("markersTarget",{ quick={"markersTarget"},collection=MarkerCollection("target"),groups={Group("Cycling and keys",{"~^markersTarget","~key"})},fallback="Open the marker key editor for advanced key capture." })
Register("markersWorld",{ quick={"markersWorld"},collection=MarkerCollection("world"),groups={Group("Cycling and keys",{"~^markersWorld","~key"})},fallback="Open the world-marker key editor for advanced key capture." })
Register("markersBar",{ quick={"markersBar","markerBarModifier"},collection=MarkerCollection("bar"),groups={Group("Placement",{"markerBarWhere","markerBarCombat","markerBarSide","markerBarOffsetY","markerBarOffsetX"}),Group("Size and appearance",{"~^markerBar"})} })
Register("markers",{groups={Group("Marker features",{"~target","~world","~bar"})},previewTitle="Target markers",preview=function(parent,width,height)
    for id=1,8 do
        local icon=parent:CreateTexture(nil,"ARTWORK")
        local size=math.min(48,(width-24)/8)
        U.Place(icon,parent,12+(id-1)*size,(height-size)/2,size,size)
        icon:SetTexture(R.Markers.Texture("target",id))
    end
end})

Register("gear",{quick={"gearHints","gearTree"},groups={
    Group("Upgrade estimates",{"gearPossible","gearFuture","gearStrictness","gearReveal"}),
    Group("Bag and loot markings",{"gearBagIcons","gearBagStyle","gearRollIcons"}),
}, previewTitle="Upgrade hint",preview=function(parent,width,height)
    local card=U.Panel(parent,10,math.max(4,(height-106)/2),width-20,106)
    U.Text(card,"Sample item tooltip","muted",12,10,width-44)
    U.Text(card,"Knight's Longsword","heading",12,32,width-44)
    U.Text(card,"Likely upgrade","body",12,60,width-44):SetTextColor(.38,.88,.54)
    U.Text(card,"Hold Shift to see stat changes","muted",12,81,width-44)
end})

Register("statWeights",{
    collection=U.CollectionEditors.stats,
    fallback="Full stat priority assignment",
})

Register("notifications",{
    quick={"arrival","trainingNotice","friendLogin","partyDeath"},
    groups={Group("Zone and travel",{"arrivalSubzones","arrivalDungeons","arrivalHold","arrivalReducedMotion"}),Group("Training",{"trainingStyle"}),Group("Notification sounds",{"friendLoginSound","~^friendLogin","partyDeathSound","previewSounds"}),Group("Test notification cards",{"~preview","~sequence"})},
    previewTitle="Notification card", preview=function(parent,width,height)
        U.Text(parent,"Stormwind City","title",12,math.max(8,height/2-45),width-24):SetJustifyH("CENTER")
        U.Text(parent,"Elwynn Forest · Alliance Territory","muted",12,math.max(42,height/2),width-24):SetJustifyH("CENTER")
    end,
})
local function NotificationPreview(parent,width,height,w)
    local L,A=R.NotifyLook,R.Arrival
    local card=CreateFrame("Frame",nil,parent)
    U.Place(card,parent,16,30,width-32,height-60)
    local title=U.Text(card,"","title",8,0,width-48)
    local detail=U.Text(card,"","body",8,65,width-48)
    title:SetJustifyH("CENTER");detail:SetJustifyH("CENTER")
    local accent=CreateFrame("Frame",nil,card)
    U.Place(accent,card,24,54,width-80,2)
    accent.parts={{texture=accent:CreateTexture(nil,"ARTWORK"),tone="line",alpha=1}}
    accent.parts[1].texture:SetAllPoints()
    local samples={arrival={"Stormwind City","Elwynn Forest · Alliance Territory"},training={"New training available","Visit your class trainer"},friend={"Friend online","Your friend has entered the world"},welcome={"Welcome back","Continue your adventure"}}
    local function Paint()
        local scope=L.Scope()
        local kind=scope=="shared" and "arrival" or scope
        if scope=="shared" then
            for _,candidate in ipairs(L.KINDS) do if not L.Own(candidate) then kind=candidate;break end end
        end
        local sample=samples[kind] or samples.arrival
        title:SetText(sample[1]);detail:SetText(sample[2])
        L.Style(kind,title,{role="title",path=A.FONT_TITLE,size=28,fallback="ZoneTextFont"})
        L.Style(kind,detail,{role="detail",path=A.FONT_LINE,size=17,fallback="SubZoneTextFont"})
        L.PaintRule(kind,accent,1)
        L.Fit(kind,card,{top=title,bottom=detail,width=width-78})
    end
    local function Hit(target,id)
        local hit=CreateFrame("Button",nil,card)
        hit:SetAllPoints(target)
        local cue=U.PreviewCue(hit,w.ctx)
        hit:SetScript("OnEnter",function() cue(true) end)
        hit:SetScript("OnLeave",function() cue(false) end)
        hit:SetScript("OnClick",function() U.Go(w.page,id) end)
    end
    Hit(title,"notifyLookTitleFont");Hit(detail,"notifyLookTextFont");Hit(accent,"notifyDivider")
    U.OnRefresh(parent,Paint);Paint()
end

Register("notificationsLook",{
    previewTitle="Live appearance sample",preview=NotificationPreview,previewHeight=276,
    quick={"notifyLookScope","notifyLookOwn","notifyLookTextScale","notifyDivider"},
    groups={Group("Typography",{"~^notifyLookTitle","~^notifyLookText","notifyLookOutline","notifyLookBodyColor","notifyLookDetailColor"}),
        Group("Backdrop and divider",{"~^notifyLookAccent","~^notifyLookBg","notifyLookPadding"}),Group("Show and hide actual previews",{"~preview","~card"})},
})
Register("qol",{
    groups={
        Group("Summons",{"qolSummons","qolSummonsFrom","qolSummonsWait"}),
        Group("Resurrections and releases",{"qolResurrect","qolResurrectCombat","qolReleasePvP","qolReleaseWait"}),
        Group("Duels",{"qolDuels","qolDuelsFrom","qolDuelsToDeath"}),
        Group("Group invitations",{"qolInvites","qolInvitesFrom","qolDeclineInvites","qolDeclineInvitesFrom"}),
        Group("Interface conveniences",{"qolQuickKeybind","qolGroupFinderZones","qolHideErrors","qolHideErrorSpeech"}),
        Group("Gathering",{"qolLootSparkles","qolHerbSparkles","qolOreSparkles"}),
    },
})

Register("chatClean",{quick={"chatClean"},groups={Group("Filtering",{"~channel","~rule","~live","~status"})}})
Register("chatCleanChannels",{
    collection=function(parent,width,w)
        local CC=R.ChatClean
        local selected
        local flags={{"on","Clean this channel"},{"spam","Spam"},{"repeats","Repeats"},{"recruit","Recruitment"},{"politics","Politics"},{"lgbt","LGBT"},{"olympus","Olympus"}}
        local checks={}
        local _,_,bottom=Listing(parent,width,w,0,{
            noun="channels",list=function()
                local list=CC.KnownChannels()
                for _,v in ipairs(list) do v.id=v.key end
                return list
            end,
            title=function(ch) return ch.label end,
            detail=function(ch) return ch.joined and "Joined" or "Saved channel" end,
            actionLabel=function(ch) return ch.choice and ch.choice.on and "Disable" or "Enable" end,
            action=function(ch) Report(CC.SetChannel(ch.key,"on",not(ch.choice and ch.choice.on),ch.label)) end,
            paint=function(id)
                selected=id
                local choice=CC.Channels()[id] or {}
                for key,check in pairs(checks) do check:SetValue(choice[key]==true); check:SetEnabled(id~=nil) end
            end,
        })
        U.Section(parent,"Filters for selected channel",0,bottom+6,width)
        for i,flag in ipairs(flags) do
            local key,label=flag[1],flag[2]
            local column=(i-1)%2
            local row=math.floor((i-1)/2)
            local field=C.Check(w.ctx,parent,label,false,function(on)
                if selected then Report(CC.SetChannel(selected,key,on,CC.ChannelLabel(selected))) end
            end,true,{externalState=true})
            U.Place(field,parent,column*(width/2),bottom+34+row*36,width/2-10,32)
            checks[key]=field
        end
        U.Button(parent,"Restore recommended channels",0,bottom+184,width,function()
            Confirm("CHAT_CHANNEL_RESET","Restore the recommended channel filters?",function() CC.ResetChannels(); S.Refresh() end,"Restore")
        end)
        return bottom+222
    end,
})

Register("chatCleanRules",{
    collection=function(parent,width,w)
        local CC=R.ChatClean
        local editor, selected, mode, name, pattern, matchCase, all, status
        local profile=R.Profiles and R.Profiles.Current()
        local getSelected, select, bottom
        local function Load(id)
            selected=id
            local rule=id and CC.Rule(id)
            mode=rule and rule.mode or "contains"
            name:SetText(rule and rule.name or "")
            pattern:SetText(rule and rule.text or "")
            matchCase:SetValue(rule and rule.case)
            all:SetValue(not rule or rule.all)
            editor.mode:SetValue(mode)
            status:SetText(rule and "Editing selected rule" or "Adding a new rule")
        end
        local page,perPage=1,5
        local list,entries,signature,reviewSample,savedPage
        local caption=U.Text(parent,"","muted",0,0,width-176)
        local previous=U.Button(parent,"Previous",width-164,-5,80,function() page=page-1; S.Refresh() end)
        local nextPage=U.Button(parent,"Next",width-78,-5,78,function() page=page+1; S.Refresh() end)
        local empty=U.Text(parent,"No custom filters yet. Add a rule below.","muted",12,49,width-24)
        local function Render()
            local allRules=CC.Rules()
            if reviewSample then
                allRules={
                    {id="review-lfg",name="Group finder advertisements",mode="contains",text="boost",enabled=true,sample=true},
                    {id="review-guild",name="Guild recruitment",mode="wildcard",text="Guild * recruiting",enabled=true,sample=true},
                    {id="review-spam",name="Repeated sale offers",mode="contains",text="WTS",enabled=false,sample=true},
                }
            end
            local count=#allRules
            page=math.max(1,math.min(page,math.max(1,math.ceil(count/perPage))))
            previous:SetEnabled(not reviewSample and page>1); nextPage:SetEnabled(not reviewSample and page*perPage<count)
            caption:SetText(reviewSample and "Sample filters · Review only" or ("%d rules · Page %d of %d"):format(count,page,math.max(1,math.ceil(count/perPage))))
            empty:SetShown(count==0)
            local nextEntries,parts={},{}
            for i=(page-1)*perPage+1,math.min(page*perPage,count) do
                local rule=allRules[i]
                local label=CC.RuleName(rule).." · "..rule.mode
                nextEntries[#nextEntries+1]={id=rule.id,label=label,enabled=rule.enabled,sample=rule.sample}
                parts[#parts+1]=rule.id..":"..label..":"..tostring(rule.enabled)
            end
            parts[#parts+1]=tostring(selected)
            local nextSignature=table.concat(parts,"|")
            if nextSignature~=signature then signature=nextSignature; entries=nextEntries; list:SetEntries(entries) end
        end
        getSelected=function() return selected end
        select=function(id)
            for i,rule in ipairs(CC.Rules()) do if rule.id==id then page=math.ceil(i/perPage); break end end
            Load(id); S.Refresh()
        end
        list=C.ReorderList(w.ctx,parent,width,{},function(proposed)
            local from,to=FindMove(entries or {},proposed)
            if from and not S.reviewPrivacy and not reviewSample then
                local id=entries[from].id
                local dir=to>from and 1 or -1
                -- The chat controller writes validated adjacent swaps. A drag
                -- commits only after release, without touching the other rule data.
                for _=1,math.abs(to-from) do if not CC.MoveRule(id,dir) then break end end
            end
            signature=nil; S.Refresh()
        end,{
            editorWidth=154,
            createEditor=function(cell)
                cell.edit=U.Button(cell,"Edit",0,4,65,function()
                    if cell.item and not cell.item.sample and not S.reviewPrivacy then Load(cell.item.id); S.Refresh() end
                end,nil,25)
                cell.toggle=U.Button(cell,"",71,4,82,function()
                    if cell.item and not cell.item.sample and not S.reviewPrivacy then Report(CC.SetRuleEnabled(cell.item.id,not cell.item.enabled)) end
                end,nil,25)
            end,
            bindEditor=function(cell,item)
                cell.item=item
                cell.edit:SetLabel(item.id==selected and "Editing" or "Edit")
                cell.toggle:SetLabel(item.enabled and "Disable" or "Enable")
                cell.edit:SetEnabled(not item.sample); cell.toggle:SetEnabled(not item.sample)
            end,
        })
        U.Place(list,parent,0,35,width)
        U.OnRefresh(parent,Render)
        local function ClearReview()
            list:EndDrag(false)
            if reviewSample then page=savedPage or 1; reviewSample=nil;savedPage=nil;signature=nil;Render() end
            return true
        end
        w.review.drag=function()
            if #list:GetEntries()<2 or S.reviewPrivacy then
                savedPage=page;reviewSample=true;page=1;signature=nil;Render()
            end
            S.Reveal(list.rows[1])
            if not list:BeginDrag(1) then return false end
            return list:MoveDrag(2,true)
        end
        w.review.dragClear=ClearReview
        w:HookScript("OnHide",ClearReview)
        function w:ReorderReviewDetails()
            local details=list:ReviewDetails()
            details.sample=reviewSample==true
            local ids={}
            for i,rule in ipairs(CC.Rules()) do ids[i]=tostring(rule.id) end
            details.savedOrder=table.concat(ids,",")
            return details
        end
        bottom=35+perPage*38
        editor=U.Panel(parent,0,bottom+5,width,249)
        U.Section(editor,"Build a filter",12,9,width-24)
        status=U.Text(editor,"New custom filter","muted",12,31,width-24)
        name=Input(editor,w,12,54,width-24,"")
        name:SetTextInsets(10,10,0,0)
        pattern=Input(editor,w,12,91,width-24,"")
        editor.mode=Choice(editor,w,12,128,width-24,{{"contains","Contains the text"},{"wildcard","Wildcard"},{"pattern","Lua pattern"}},"contains",function(value) mode=value end)
        matchCase=U.Place(C.Check(w.ctx,editor,"Match case",false,nil,true),editor,12,166,width/2-12,27)
        all=U.Place(C.Check(w.ctx,editor,"All cleaned channels",true,nil,true),editor,width/2,166,width/2-12,27)
        mode="contains"
        local function Save(force)
            if reviewSample or S.reviewPrivacy then return end
            local old=selected and CC.Rule(selected)
            local fields={ name=name:GetText(), text=pattern:GetText(), mode=mode, case=matchCase:GetValue(),
                enabled=not old or old.enabled, all=all:GetValue(), channels=old and old.channels }
            local ok,id,warning
            if old then ok,id,warning=CC.UpdateRule(old.id,fields,force)
            else ok,id,warning=CC.AddRule(fields,force) end
            if ok then select(id)
            elseif warning and not force then
                Confirm("CHAT_RULE_WARNING",id,function() Save(true) end,"Save rule")
            else Report(ok,id) end
        end
        U.Button(editor,"Save rule",12,205,94,function() Save(false) end,"primary")
        U.Button(editor,"New",114,205,68,function() Load(nil) end)
        U.Button(editor,"Remove",190,205,80,function()
            if reviewSample or S.reviewPrivacy then return end
            local id=getSelected()
            if id then Confirm("CHAT_RULE_REMOVE","Remove the selected chat rule?",function() CC.RemoveRule(id); Load(nil); S.Refresh() end) end
        end)
        local function MoveSelected(delta)
            if reviewSample or S.reviewPrivacy then return end
            local id=getSelected()
            if id and CC.MoveRule(id,delta) then
                for i,rule in ipairs(CC.Rules()) do if rule.id==id then page=math.ceil(i/perPage); break end end
                S.Refresh()
            end
        end
        U.Button(editor,"Move up",278,205,76,function() MoveSelected(-1) end)
        U.Button(editor,"Move down",362,205,88,function() MoveSelected(1) end)
        U.OnRefresh(parent,function()
            local current=R.Profiles and R.Profiles.Current()
            if current~=profile then profile=current; Load(nil); Render() end
        end)
        return bottom+260
    end,
    fallback="Open the full filter editor to set individual channel scopes and preview rule matches.",
})
Register("chatCleanLive",{
    collection=function(parent,width,w)
        local CC=R.ChatClean
        local selected
        local options={}
        for _,v in ipairs(CC.KnownChannels()) do
            options[#options+1]={v.key,v.label}
            if not selected and v.choice and v.choice.on then selected=v.key end
        end
        selected=selected or (options[1] and options[1][1])
        if selected then
            Choice(parent,w,0,0,width,options,selected,function(value) selected=value end)
            local input=Input(parent,w,0,42,width-98,"")
            local result=U.Text(parent,"Enter a message to test the configured filters.","muted",0,88,width)
            U.Button(parent,"Test",width-90,42,90,function()
                local answer=CC.Test(input:GetText(),selected)
                result:SetText(answer.hidden and ("Would hide · ".. tostring(answer.reason)) or (answer.cleaned and "Would allow this message" or "This channel is not being cleaned"))
            end,"primary")
        else U.Text(parent,"No known channels to test.","muted",0,0,width) end
        local stats=U.Text(parent,"","body",0,122,width)
        U.OnRefresh(parent,function()
            local v=CC.Stats()
            stats:SetText(("%d checked · %d hidden this session"):format(v.checked or 0,v.hidden or 0))
        end)
        U.Section(parent,"Messages filtered while this page is open",0,165,width)
        local entries,paused,sequence={},false,0
        local pause
        local function Capture(entry)
            if paused or S.reviewPrivacy or S.Selected()~="chatCleanLive" or not S.IsShown() then return end
            local plain=R.ChatCleanMatch.Plain
            sequence=sequence+1
            table.insert(entries,1,{id=sequence, text=plain(entry.text or ""), channel=plain(entry.channel or ""),
                reason=plain(entry.reason or ""), sender=plain(entry.sender or "")})
            if #entries>100 then table.remove(entries) end
            S.Refresh()
        end
        local function EnableCapture()
            if not paused and not S.reviewPrivacy then CC.SetCapture(Capture) end
        end
        pause=U.Button(parent,"Pause",width-184,191,90,function()
            paused=not paused
            if paused then CC.SetCapture(nil) else EnableCapture() end
            pause:SetLabel(paused and "Resume" or "Pause")
        end)
        U.Button(parent,"Clear",width-86,191,86,function() wipe(entries); S.Refresh() end)
        local _,_,bottom=Listing(parent,width,w,235,{
            noun="filtered messages", list=function() return entries end,
            title=function(v) return v.channel.." · "..v.sender.." · "..v.reason end,
            detail=function(v) return v.text end,
            empty="No filtered messages have arrived during this visit.",
        })
        w:HookScript("OnShow",EnableCapture)
        w:HookScript("OnHide",function() CC.SetCapture(nil); wipe(entries) end)
        return bottom
    end,
})

Register("camping",{quick={"campingBar"},groups={Group("Camping supplies",{"~campingFood","~campingBag","~campingFire","~campingMount"}),Group("Arrangement",{"~campingLayout","~campingScale","~campingSize","~campingSpacing","~campingTexture"}),Group("Appearance",{"~campingBorder","~campingOpacity","~campingMouse","~campingCount"})}})
Register("campingRest",{quick={"campingRest","campingRestWidth","campingRestHeight"},groups={Group("Progress and fill",{"campingRestSmooth","campingRestIcon","campingRestTexture","campingRestFill","campingRestDone","campingRestBack","campingRestOpacity"}),
    Group("Notches and borders",{"~^campingRestNotch","~^campingRestBorder"}),Group("Text and timer",{"~^campingRestFont","~^campingRestOutline","~^campingRestLabel","~^campingRestText","~^campingRestTimer"}),Group("After resting",{"campingRestLinger"})}})
Register("hazard",{quick={"hazardAlerts"},groups={Group("Alerts and sounds",{"~sound","~channel","~On"}),Group("Included hazard rules",{"~builtin","~rule"})}})
Register("hazardRules",{
    collection=U.CollectionEditors.hazard,
})

Register("cozyBag",{quick={"cozyBagNotice","cozyBagButton"},groups={Group("Guide window",{"~guide","~position"}),Group("Guide button",{"~^cozyBagButton"})}})
