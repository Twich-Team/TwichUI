-- In-window Foresight condition editor. All paths and mutations belong to the reminder controller.
local R = TwichUI
local U, C = R.SettingsCenter.Components, R.DesignComponents
local RM, Pl = R.Reminders, R.RemindersPlain
local F = {}
U.ForesightConditions = F

function F.GroupTitle(entry,match)
    local name=entry and entry.raw and entry.raw.name
    if type(name)=="string" and name:match("%S") then return (name:gsub("[%c]"," "):gsub("|","||")) end
    return (match or entry and entry.match)=="any" and "Any of these conditions" or "All of these conditions"
end

local function Key(path) return table.concat(path or {}, ".") end
local function At(path, index)
    local result = { unpack(path) }
    result[#result + 1] = index
    return result
end
local function Parent(path) return { unpack(path, 1, #path - 1) } end
local function Owner(frame)
    while frame and not frame.centerWorkspace do frame = frame:GetParent() end
    return frame
end
local function TextColor(text, ctx, role) text:SetTextColor(ctx:Color(role)) end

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

function F.Build(parent, width, height, env)
    local owner = Owner(parent)
    local ctx = owner and owner.ctx or R.QuietForged.Context(parent)
    local frame = C.Frame(ctx, "Frame", parent)
    frame:SetSize(width, height)
    local scroll, content = C.Scroll(ctx, frame)
    U.Place(scroll, frame, 0, 0, width-14, height-41)
    local w = width-14
    content:SetWidth(w)
    local toolbar = C.Frame(ctx, "Frame", frame)
    U.Place(toolbar, frame, 0, height-34, w, 32)
    local destination, selected, mode = {}, nil, "tree"
    local query, category, treeScroll = "", nil, 0
    local activeView, drag, targets, widgets = nil, nil, {}, {}
    local cursor = 0
    local function Begin()
        cursor = 0
        targets = {}
    end
    local function Take(kind, make)
        cursor = cursor + 1
        local slot = widgets[cursor]
        if not slot then slot={}; widgets[cursor]=slot end
        for typeName, widget in pairs(slot) do if typeName~=kind then widget:Hide() end end
        if not slot[kind] then slot[kind] = make() end
        local widget = slot[kind]
        widget:Show()
        return widget
    end
    local function Finish(y)
        for i = cursor+1, #widgets do
            for _, widget in pairs(widgets[i]) do widget:Hide() end
        end
        content:SetHeight(math.max(1, y+4))
        scroll:RefreshLayout()
    end
    local function Label(label, role, x, y, rw)
        local t = Take("label", function() return U.Text(content, "", role, 0, 0, rw) end)
        -- Keep typography consistent when a recycled slot changes from heading to supporting text.
        ctx:Font(t, role=="heading" and "sectionTitle" or role=="caption" and "supporting" or "body")
        TextColor(t, ctx, role=="caption" and "supportText" or "bodyText")
        t:SetMaxLines(0)
        t:SetText(label)
        U.Place(t, content, x, y, math.max(30,rw))
        return t
    end
    local function Action(label, x, y, rw, callback, enabled, selectedState)
        local b = Take("action", function()
            return U.Button(content, "", 0, 0, rw, function(self) if self.go then self.go() end end, "secondary", 30)
        end)
        U.Place(b, content, x, y, rw, 30); b:SetLabel(label); b.go=callback
        b:SetEnabled(enabled~=false)
        b:RegisterForDrag()
        b:SetScript("OnDragStart",nil); b:SetScript("OnDragStop",nil)
        if b.SetSelected then b:SetSelected(selectedState==true) end
        return b
    end
    local function CurrentGroup(path)
        if #path == 0 then return activeView and activeView.conditions, activeView and activeView.match end
        local entry = activeView and RM.Node(activeView, path)
        if entry and entry.group then return entry.children, entry.match end
    end
    local function GroupLabel(path)
        local _, match = CurrentGroup(path)
        local operator = match=="any" and "ANY" or "ALL"
        if #path==0 then return "Whole rule · "..operator end
        local entry=activeView and RM.Node(activeView,path)
        local title=F.GroupTitle(entry,match)
        -- Paths distinguish destinations with identical logic in move menus.
        if activeView and #activeView.groups>1 then return title.." ("..Key(path)..")" end
        return title
    end
    local function Status(words) if env.status then env.status(words) end end
    local function Change(method, ...)
        return env.change(method, ...)
    end
    local function SetMode(nextMode)
        if mode=="tree" then treeScroll=scroll:GetVerticalScroll() end
        mode=nextMode
        frame:Refresh()
        scroll:SetVerticalScroll(mode=="tree" and treeScroll or 0)
    end
    local function OpenLibrary(path)
        destination=path
        query, category = "", nil
        SetMode("library")
    end
    local function InsertAction(label, path, x, y)
        local b = Take("insert", function()
            return C.InsertionButton(ctx,content,160,"",function(self) self.go() end)
        end)
        b:SetLabel(label)
        b.go=function() OpenLibrary(path) end
        U.Place(b,content,x,y,math.min(w-x,b:PreferredWidth()))
        return y+b:GetHeight()+8
    end
    local function Edit(path)
        selected=path
        SetMode("edit")
    end
    local function Move(path, group, index)
        local ok, nextPath = Change(RM.MoveNode, path, group, index)
        if ok then
            selected=type(nextPath)=="table" and nextPath or nil
            destination=selected and Parent(selected) or {}
            frame:Refresh()
        end
        return ok
    end
    local function CanMove(path, group, index)
        if not env.canMove then return false, "Destination unavailable" end
        return env.canMove(path, group, index)
    end
    local function MenuChoices(entry, list)
        local choices={}
        local path=entry.path
        local from=Parent(path)
        local index=path[#path]
        local function Put(label, fn, enabled)
            choices[#choices+1]={label=label, value=#choices+1, action=fn, disabled=enabled==false}
        end
        Put("Move earlier", function() Move(path, from, index-1) end, index>1)
        Put("Move later", function() Move(path, from, index+1) end, index<#list)
        if #from>0 then
            Put("Move out of group", function() Move(path, Parent(from), from[#from]+1) end,
                CanMove(path, Parent(from), from[#from]+1))
        end
        for _, group in ipairs(activeView.groups or {}) do
            if Key(group.path)~=Key(from) then
                local enabled=CanMove(path,group.path,#group.children+1)
                local target=group.path
                Put("Move into "..GroupLabel(target), function() Move(path,target,nil) end, enabled)
            end
        end
        Put("Duplicate", function() Change(RM.DuplicateNode,path) end)
        Put(entry.group and "Remove group" or "Remove condition",function()
            if Change(RM.RemoveNode,path) then selected=nil; destination={}; frame:Refresh() end
        end)
        return choices
    end

    local ghost = C.Floating(ctx,frame)
    ghost:SetSize(math.min(w-12,232),46)
    ghost:EnableMouse(false)
    local ghostRail=C.Fill(ctx,ghost,"frameAccent",.9,"OVERLAY")
    ghostRail:ClearAllPoints();ghostRail:SetPoint("TOPLEFT",4,-5);ghostRail:SetPoint("BOTTOMLEFT",4,5);ghostRail:SetWidth(2)
    local ghostText = U.Text(ghost,"","controlLabel",13,6,ghost:GetWidth()-24)
    local ghostDestination = U.Text(ghost,"","caption",13,25,ghost:GetWidth()-24)
    for _,text in ipairs({ghostText,ghostDestination}) do
        text:SetWordWrap(false); text:SetMaxLines(1)
    end
    local function PaintGhost(message,role)
        ghostText:SetText(drag.label)
        ghostDestination:SetText(message or "Choose an insertion point")
        TextColor(ghostDestination,ctx,role or "supportText")
    end
    ghost:Hide()
    local marker = C.Frame(ctx,"Frame",content)
    marker:SetFrameLevel(content:GetFrameLevel()+12)
    marker:EnableMouse(false)
    marker:SetHeight(3)
    local line=C.Fill(ctx,marker,"accentText")
    local tip=C.Art(ctx,marker,"Controls/dropdown_chevron","OVERLAY")
    tip:SetSize(11,8);tip:SetPoint("BOTTOMLEFT",marker,"TOPLEFT",0,-1)
    marker:Hide()
    local function Pointer(f)
        local x,y=GetCursorPosition()
        return x/f:GetEffectiveScale(),y/f:GetEffectiveScale()
    end
    local function UpdateDrag(review)
        if not drag then return end
        local x,y
        if review then
            local t
            for _,candidate in ipairs(targets) do
                if #candidate.group>0 and CanMove(drag.path,candidate.group,candidate.index) then t=candidate;break end
            end
            t=t or targets[math.min(2,#targets)]
            if not t then return end
            x=(scroll:GetLeft() or 0)+24
            y=(content:GetTop() or 0)-t.y
        else x,y=Pointer(content) end
        drag.target=nil; marker:Hide()
        if not scroll:GetLeft() or not content:GetTop() then ghost:Hide();return end
        if not review and (x<scroll:GetLeft() or x>scroll:GetRight() or y<scroll:GetBottom() or y>scroll:GetTop()) then
            ghost:Hide(); return
        end
        local fx,fy=Pointer(frame)
        if review then fx=(frame:GetLeft() or 0)+w*.55; fy=(frame:GetTop() or 0)-80 end
        local px=fx-(frame:GetLeft() or fx)
        local py=(frame:GetTop() or fy)-fy
        local gx=px+14
        if gx+ghost:GetWidth()>w then gx=px-ghost:GetWidth()-14 end
        local gy=py-ghost:GetHeight()-12
        if gy<0 then gy=py+12 end
        U.Place(ghost,frame,math.max(0,math.min(w-ghost:GetWidth(),gx)),
            math.max(0,math.min(height-ghost:GetHeight(),gy)))
        if not ghost:IsShown() then C.OpenFloating(ctx,ghost,frame,"drag") end
        PaintGhost()
        local localY=content:GetTop()-y
        local best, distance
        for _, t in ipairs(targets) do
            local d=math.abs(t.y-localY)
            if not distance or d<distance then best,distance=t,d end
        end
        if not best or distance>34 then return end
        local index=best.index
        if drag.path and Key(Parent(drag.path))==Key(best.group) and drag.path[#drag.path]<index then index=index-1 end
        local valid,why
        if drag.path then valid,why=CanMove(drag.path,best.group,index)
        else valid=#best.group+1<=RM.MAX_DEPTH and activeView.counts.conditions<RM.MAX_CONDITIONS end
        drag.target=valid and {group=best.group,index=index} or nil
        U.Place(marker,content,best.x,best.y,w-best.x,3)
        local color=valid and "success" or "error"
        line:SetColorTexture(ctx:Color(color));tip:SetVertexColor(ctx:Color(color))
        marker:Show()
        PaintGhost(valid and ("Drop in "..GroupLabel(best.group)) or (why or "Invalid destination"),color)
    end
    local function StartDrag(path,label)
        if mode~="tree" then return end
        drag={path=path,label=label}
        UpdateDrag()
        frame:SetScript("OnUpdate",function() UpdateDrag() end)
    end
    local function StopDrag()
        if not drag then return end
        local d=drag
        drag=nil; marker:Hide(); ghost:Hide(); frame:SetScript("OnUpdate",nil)
        if d.target and not d.review then
            if d.path then Move(d.path,d.target.group,d.target.index)
            elseif d.entry then
                destination=d.target.group
                local ok,index=Change(RM.AddCondition,d.entry.kind,destination,d.entry.make(),d.target.index)
                if ok then
                    selected=At(destination,type(index)=="number" and index or d.target.index)
                    local node=RM.Node(env.view(),selected)
                    if node and node.cond and Pl.NeedsId(node.cond) and not Pl.HasId(node.cond) then SetMode("edit") end
                end
            end
        end
    end
    frame:HookScript("OnHide",function()
        drag=nil; marker:Hide();ghost:Hide();frame:SetScript("OnUpdate",nil)
    end)
    local function Target(path,index,x,y) targets[#targets+1]={group=path,index=index,x=x,y=y} end

    local function Row(entry,list,x,y)
        local row=Take("row",function()
            local p=U.QuietCard(content,0,0,w,53)
            p:SetScript("OnClick",function() if p.entry then selected=p.entry.path;destination=Parent(selected);frame:Refresh() end end)
            p.grip=C.DragHandle(ctx,p,27)
            p.grip:SetPoint("LEFT",3,0)
            p.grip:RegisterForDrag("LeftButton")
            p.grip:SetScript("OnDragStart",function() if p.entry then StartDrag(p.entry.path,p.title:GetText()) end end)
            C.Tooltip(ctx,p.grip,{title="Move condition",text="Drag to an insertion line, or use the Actions menu."})
            p.grip:SetScript("OnDragStop",StopDrag)
            p.icon=p:CreateTexture(nil,"ARTWORK")
            p.title=U.Text(p,"","controlLabel",69,8,100)
            p.title:SetMaxLines(1)
            p.sub=U.Text(p,"","caption",69,30,100); p.sub:SetMaxLines(1)
            p.edit=U.Button(p,"Edit",0,0,57,function() if p.entry then Edit(p.entry.path) end end,"secondary",28)
            p.menu=C.Dropdown(ctx,p,28,function() return p.choices or {} end,nil,nil,{context=true,overflow=true,maxRows=8,height=28,alignRight=true})
            C.Tooltip(ctx,p,{title=function() return p.title:GetText() end,text=function() return p.entry and (p.entry.why or Pl.Sentence(p.entry)) end,
                canOpen=function() return not drag end})
            return p
        end)
        row.entry=entry
        row.visualState:SetSelected(selected~=nil and Key(selected)==Key(entry.path))
        row.choices=MenuChoices(entry,list)
        local rw=w-x
        U.Place(row,content,x,y,rw,53)
        row.icon:ClearAllPoints();row.icon:SetPoint("CENTER",row,"LEFT",48,0)
        if entry.cond then Pl.ApplyArt(row.icon,entry.cond,29)
        else R.Icons.Apply(row.icon,"reminders",29) end
        local title=entry.cond and Pl.CardTitle(entry.cond) or "Condition needs attention"
        if entry.cond and entry.cond.type=="player" then title=Pl.Sentence(entry):gsub("^You are ","") end
        if title then title=title:gsub("^%l",string.upper) end
        row.title:SetText(title or Pl.Sentence(entry)); row.title:SetWidth(math.max(45,rw-164))
        row.sub:SetText(entry.why or Pl.Sentence(entry)); row.sub:SetWidth(math.max(45,rw-164))
        row.edit:SetEnabled(entry.cond~=nil)
        U.Place(row.edit,row,rw-93,12,54,28); U.Place(row.menu,row,rw-33,12,28,28)
    end

    local function GroupHeading(path,match,x,y,root,entry,list,title)
        local grip
        if not root then
            grip=Take("groupgrip",function()
                local handle=C.DragHandle(ctx,content,27)
                handle:RegisterForDrag("LeftButton")
                handle:SetScript("OnDragStop",StopDrag)
                C.Tooltip(ctx,handle,{title="Move or select group",text="Click to select this group, or drag to move it."})
                return handle
            end)
            U.Place(grip,content,x,y,27,30)
            grip:SetScript("OnClick",function() destination=path;selected=nil;frame:Refresh() end)
            grip:SetScript("OnDragStart",function() StartDrag(path,GroupLabel(path)) end)
        end
        local right=entry and w-34 or w
        local strip=Take("groupmatch",function()
            local segmented
            segmented=C.Segmented(ctx,content,128,{
                {label="ALL",value="all",tooltip="Every child condition must match."},
                {label="ANY",value="any",tooltip="At least one child condition must match."},
            },
                "all",function(value) Change(RM.SetMatch,value,segmented.path) end,{height=28})
            return segmented
        end)
        strip.path=path
        strip:SetValue(match)
        U.Place(strip,content,right-128,y+1,128)
        local left=x+(root and 0 or 30)
        local heading=Label(title or (root and "Show when" or F.GroupTitle(entry,match)),
            "heading",left,y+4,right-136-left)
        heading:SetMaxLines(1)
        if not root then TextColor(heading,ctx,"accentText") end
        if entry then
            local menu=Take("groupmenu",function()
                local dropdown
                dropdown=C.Dropdown(ctx,content,28,function() return dropdown and dropdown.choices or {} end,nil,nil,
                    {context=true,overflow=true,maxRows=8,height=28,alignRight=true})
                return dropdown
            end)
            menu.choices=MenuChoices(entry,list)
            U.Place(menu,content,w-28,y+1,28,28)
        end
        return y+math.max(38,strip:GetHeight()+9)
    end

    -- A rail and branch connectors identify nesting without a separate filled card.
    local function GroupSurface(path,x,y)
        local group=Take("groupsurface",function()
            local p=C.Frame(ctx,"Frame",content)
            p:SetFrameLevel(content:GetFrameLevel()+1)
            p:EnableMouse(false)
            p.rail=p:CreateTexture(nil,"BACKGROUND",nil,1)
            p.rail:SetPoint("TOPLEFT",0,0);p.rail:SetPoint("BOTTOMLEFT",0,0);p.rail:SetWidth(1)
            return p
        end)
        group.rail:SetColorTexture(ctx:Color(Key(destination)==Key(path) and "focus" or "frameAccent"))
        U.Place(group,content,x,y,w-x,30)
        return group
    end
    local TreeList
    local function DrawGroup(entry,list,x,y)
        local gx=x+math.min(8,math.max(0,w-x-286))
        local surface=GroupSurface(entry.path,gx,y)
        local top=y
        local label=F.GroupTitle(entry)
        y=GroupHeading(entry.path,entry.match,gx+3,y,false,entry,list,label)
        y=TreeList(entry.children,entry.path,entry.match,gx+18,y,false)
        surface:SetHeight(y-top-11)
        return y+5
    end
    local function Branch(x,y)
        local p=Take("branch",function()
            local line=C.Frame(ctx,"Frame",content)
            line:EnableMouse(false)
            C.Fill(ctx,line,"frameAccent",.55)
            return line
        end)
        U.Place(p,content,x-18,y,15,1)
    end
    TreeList=function(list,path,match,x,y,header,title)
        if header then y=GroupHeading(path,match,x,y,#path==0,nil,nil,title) end
        for i,entry in ipairs(list) do
            Target(path,i,x,y-3)
            if #path>0 then Branch(x,y+(entry.group and 15 or 26)) end
            if entry.group then y=DrawGroup(entry,list,x,y)
            else Row(entry,list,x,y);y=y+59 end
        end
        Target(path,#list+1,x,y-3)
        if #path>0 then Branch(x,y+14) end
        return InsertAction(#path==0 and "Add condition" or "Add to group",path,x,y)
    end
    local function DrawTree()
        local y=0
        if not activeView then Label("Select a reminder to edit its conditions.","caption",0,8,w);return 42 end
        if Pl.Basic(activeView) and #activeView.conditions>1 then
            y=GroupHeading({},activeView.match,0,y,true,nil,nil,"Show when")
            local first=activeView.conditions[1]
            Target({},1,0,y-3);Row(first,activeView.conditions,0,y);y=y+59
            y=InsertAction("Add condition",{},0,y)+5
            Label("Only while","heading",0,y+3,w);y=y+34
            for i=2,#activeView.conditions do
                local entry=activeView.conditions[i]
                Target({},i,0,y-2)
                if entry.group then
                    y=DrawGroup(entry,activeView.conditions,0,y)
                else Row(entry,activeView.conditions,0,y);y=y+59 end
            end
            Target({},#activeView.conditions+1,0,y-2)
            y=InsertAction("Add restriction",{},0,y)
        else
            y=TreeList(activeView.conditions,{},activeView.match,0,y,true,"Show when")
        end
        local panel=Take("summary",function()
            local p=U.Panel(content,0,0,w,68)
            C.Fill(ctx,p,"selectionBackground",.35,"ARTWORK")
            local rail=C.Fill(ctx,p,"frameAccent",.9,"ARTWORK")
            rail:ClearAllPoints();rail:SetPoint("TOPLEFT",0,0);rail:SetPoint("BOTTOMLEFT",0,0);rail:SetWidth(2)
            p.label=U.Text(p,"Rule summary","caption",10,8,w-20)
            TextColor(p.label,ctx,"accentText")
            p.words=U.Text(p,"","body",10,27,w-20)
            return p
        end)
        panel.words:SetText(Pl.RuleSummary(activeView))
        local ph=math.max(64,37+(panel.words:GetStringHeight() or 20))
        U.Place(panel,content,0,y,w,ph)
        return y+ph+6
    end

    local function AddEntry(entry)
        local list=CurrentGroup(destination)
        if not list then Status("Choose an existing group.");return end
        local to=destination
        local ok,index=Change(RM.AddCondition,entry.kind,to,entry.make())
        if ok then
            selected=At(to,type(index)=="number" and index or #list+1)
            local added=env.view() and RM.Node(env.view(),selected)
            SetMode(added and added.cond and Pl.NeedsId(added.cond) and not Pl.HasId(added.cond) and "edit" or "tree")
        end
    end
    local function LibraryCard(entry,x,y,cw)
        local card=Take("library",function()
            local b=U.QuietCard(content,0,0,cw,64)
            b:SetScript("OnClick",function(self) if self.entry then AddEntry(self.entry) end end)
            b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("CENTER",b,"LEFT",26,0)
            b.title=U.Text(b,"","heading",48,9,cw-60);b.title:SetMaxLines(1)
            b.detail=U.Text(b,"","caption",48,33,cw-60);b.detail:SetMaxLines(1)
            b.title:SetWordWrap(false);b.detail:SetWordWrap(false)
            C.Tooltip(ctx,b,{title=function() return b.entry and LibraryTitle(b.entry) end,
                text=function() return b.entry and b.entry.blurb end,
                secondary=function() return b.entry and (b.entry.note or "Click to add, or drag to an insertion point.") end})
            b:RegisterForDrag("LeftButton")
            b:SetScript("OnDragStart",function()
                local picked=b.entry
                SetMode("tree")
                drag={entry=picked,label=LibraryTitle(picked)}
                UpdateDrag()
                frame:SetScript("OnUpdate",function()
                    UpdateDrag()
                    if not IsMouseButtonDown("LeftButton") then StopDrag() end
                end)
            end)
            return b
        end)
        card.entry=entry;U.Place(card,content,x,y,cw,64)
        Pl.ApplyArt(card.icon,entry.make(),30)
        card.title:SetWidth(cw-56);card.detail:SetWidth(cw-56)
        card.title:SetText(LibraryTitle(entry))
        card.detail:SetText(entry.note and "Unavailable on this client" or BRIEFS[entry.key] or entry.category)
        TextColor(card.detail,ctx,entry.note and "warning" or "supportText")
    end
    local search
    local function DrawLibrary()
        Label("Add a condition","heading",0,4,w-90)
        Action("Back",w-74,0,74,function() SetMode("tree") end)
        search=Take("search",function()
            local input=C.Input(ctx,content,w,"",function(text,valid,user)
                if user and query~=text then query=text; frame:Refresh() end
            end)
            input:SetMaxLetters(80)
            input.placeholder=U.Text(input,"Search conditions","caption",10,7,w-20)
            local function PaintPlaceholder() input.placeholder:SetShown(input:GetText()=="" and not input:HasFocus()) end
            input:HookScript("OnTextChanged",PaintPlaceholder)
            input:HookScript("OnEditFocusGained",PaintPlaceholder)
            input:HookScript("OnEditFocusLost",PaintPlaceholder)
            PaintPlaceholder()
            return input
        end)
        U.Place(search,content,0,38,w,30)
        if search:GetText()~=query then search:SetText(query) end
        local y=77
        local fw=(w-15)/4
        local filters={"All","Equipment","Character"}
        for i,name in ipairs(filters) do
            local value=name ~= "All" and name or nil
            Action(name,(i-1)*(fw+5),y,fw,function()
                category=value; frame:Refresh()
            end,true,(category or "All")==name)
        end
        local more=Take("category",function()
            local options={}
            for _,name in ipairs(CATEGORIES) do options[#options+1]={value=name,label=name} end
            return C.Dropdown(ctx,content,fw,options,nil,function(value) category=value;frame:Refresh() end,
                {height=30,maxRows=7})
        end)
        more:SetValue(category)
        if not category or category=="Equipment" or category=="Character" then more:SetLabel("More") end
        U.Place(more,content,3*(fw+5),y,fw,30)
        y=y+40
        if #activeView.groups>0 then
            Label("Add to", "caption",0,y+6,62)
            local picker=Take("destination",function()
                return C.Dropdown(ctx,content,w,function() return frame.destChoices or {} end,nil,function(value)
                    destination=frame.destChoices[value].path;frame:Refresh()
                end,{maxRows=7,height=30})
            end)
            frame.destChoices={{value=1,label=GroupLabel({}),path={}}}
            local chosen=1
            for _,g in ipairs(activeView.groups) do
                local index=#frame.destChoices+1
                frame.destChoices[index]={value=index,label=GroupLabel(g.path),path=g.path}
                if Key(destination)==Key(g.path) then chosen=index end
            end
            picker:Refresh();picker:SetValue(chosen); U.Place(picker,content,67,y,w-67,30);y=y+37
        end
        local entries=Pl.Entries()
        local order={}
        for i,e in ipairs(entries) do order[e.key]=i end
        table.sort(entries,function(a,b)
            return (FIRST[a.key] or 100+order[a.key]) < (FIRST[b.key] or 100+order[b.key])
        end)
        local n=0
        local cw=(w-8)/2
        for _,entry in ipairs(entries) do
            if (not category or entry.category==category) and (Pl.Matches(entry,query) or LibraryTitle(entry):lower():find(query:lower(),1,true) or entry.key:lower():find(query:lower(),1,true)) then
                LibraryCard(entry,(n%2)*(cw+8),y+math.floor(n/2)*72,cw)
                n=n+1
            end
        end
        if n==0 then
            Label("No matching conditions.","body",0,y,w)
            Action("Clear search",0,y+26,116,function() query=""; category=nil; frame:Refresh() end)
            return y+65
        end
        return y+math.ceil(n/2)*72
    end

    local function DrawEdit()
        local entry=selected and RM.Node(activeView,selected)
        if not (entry and entry.cond) then mode="tree";return DrawTree() end
        local cond=entry.cond
        Label(Pl.CardTitle(cond) or "Edit condition","heading",0,4,w-88)
        Action("Back",w-74,0,74,function() SetMode("tree") end)
        Label(Pl.Sentence(entry),"body",0,42,w)
        local y=73
        if entry.why then Label(entry.why,"caption",0,y,w);y=y+40 end
        Label("In "..GroupLabel(Parent(entry.path)),"caption",0,y,w);y=y+24
        for _,field in ipairs(Pl.CardFields(cond)) do
            local spec=field
            Label(({subject="Subject",op="Comparison",value="Condition",amount="Amount"})[field.key] or field.key,"body",0,y+5,100)
            local control=Take("field",function()
                local dropdown
                dropdown=C.Dropdown(ctx,content,w-105,function() return dropdown and dropdown.choices or {} end,nil,function(value)
                    if dropdown.apply then dropdown.apply(value) end
                end,{height=30,maxRows=8,searchable=true})
                return dropdown
            end)
            control.choices=field.choices
            control.apply=function(value)
                local nextCond=Pl.WithCardField(cond,spec,value)
                if nextCond then Change(RM.SetCondition,entry.path,nextCond,true) end
            end
            control:Refresh();control:SetValue(field.value)
            U.Place(control,content,105,y,w-105,30)
            y=y+38
            if field.kind=="number" then
                local amount=Take("amount",function() return C.Input(ctx,content,w-105,"") end)
                U.Place(amount,content,105,y,w-105,30);amount:SetText(tostring(field.value or ""));amount:SetNumeric(true)
                amount:SetScript("OnEnterPressed",function(self)
                    local n=tonumber(self:GetText())
                    if n and n%1==0 and n>=spec.min and n<=spec.max then
                        self:ClearFocus();Change(RM.SetCondition,entry.path,Pl.WithNumber(cond,spec.field,n),true)
                    else Status(("Enter a whole number from %d to %d."):format(spec.min,spec.max)) end
                end)
                Label("Custom amount","caption",0,y+7,100);y=y+38
            end
        end
        local idKind=Pl.NeedsId(cond)
        if idKind then
            Label(idKind=="item" and "Item ID or link" or "Spell ID or link","body",0,y+6,114)
            local edit=Take("id",function() return C.Input(ctx,content,w-120,"") end)
            U.Place(edit,content,120,y,w-120,30);edit:SetText(Pl.IdText(cond));edit:SetMaxLetters(200)
            local function SetIds()
                local nextCond
                if idKind=="item" then
                    local id=RM.ParseItem(edit:GetText())
                    if id then nextCond=Pl.WithItem(cond,id) end
                else
                    local ids=Pl.ParseSpells(edit:GetText(),cond.type=="aura" and R.ReminderAuras.MAX_SPELLS or 1)
                    if ids then nextCond=Pl.WithIds(cond,ids) end
                end
                if nextCond then edit:ClearFocus();Change(RM.SetCondition,entry.path,nextCond,true)
                else Status("Enter a valid "..idKind.." ID or link, then press Enter.") end
            end
            edit:SetScript("OnEnterPressed",SetIds)
            edit:SetScript("OnReceiveDrag",function()
                local nextCond,why=Pl.Drop(cond,GetCursorInfo())
                if nextCond and Change(RM.SetCondition,entry.path,nextCond,true) then ClearCursor() end
                if why then Status(why) end
            end)
            y=y+36
            Label("Press Enter, or drop from "..(idKind=="item" and "your bags." or "your spellbook."),"caption",0,y,w);y=y+26
        end
        local help=Label(Pl.Help(cond),"caption",0,y,w)
        return y+math.max(28,help:GetStringHeight()+9)
    end

    local group = U.Button(toolbar,"+ Group",0,0,100,function()
        local path=CurrentGroup(destination) and destination or {}
        local ok,newPath=Change(RM.AddGroup,path)
        if ok then destination=type(newPath)=="table" and newPath or path; frame:Refresh() end
    end,"secondary",30)
    local undo=U.Button(toolbar,"Undo",108,0,70,function() env.step(false) end,"secondary",30)
    local redo=U.Button(toolbar,"Redo",186,0,70,function() env.step(true) end,"secondary",30)
    local target=U.Text(toolbar,"","caption",264,6,math.max(40,w-264))
    target:SetWordWrap(false);target:SetMaxLines(1)
    local identity
    function frame:Refresh()
        local previous=activeView
        activeView=env.view()
        local nextIdentity=env.identity and env.identity() or activeView and activeView.id
        if not activeView or nextIdentity~=identity or (previous and previous.id~=activeView.id) then
            mode,selected,destination,treeScroll="tree",nil,{},0
        end
        identity=nextIdentity
        if not CurrentGroup(destination) then destination={} end
        Begin()
        local y
        if mode=="library" and activeView then y=DrawLibrary()
        elseif mode=="edit" and activeView then y=DrawEdit()
        else y=DrawTree() end
        Finish(y)
        local _,canUndo,canRedo=env.history()
        group:SetEnabled(activeView~=nil and mode=="tree")
        undo:SetEnabled(canUndo==true);redo:SetEnabled(canRedo==true)
        target:SetText(activeView and mode=="tree" and GroupLabel(destination) or "")
        toolbar:SetShown(mode=="tree")
    end
    function frame:Review(state,arg)
        if not env.view() then return false end
        drag=nil;marker:Hide();ghost:Hide();frame:SetScript("OnUpdate",nil)
        selected=nil;destination={}
        if state=="library" then
            local view=env.view()
            if view.groups and view.groups[1] then destination=view.groups[1].path end
            OpenLibrary(destination)
        elseif state=="edit" then
            local leaf=env.view().leaves[1]
            if leaf then Edit(leaf.path) end
        elseif state=="drag" then
            mode="tree";frame:Refresh()
            local leaf=env.view().leaves[1]
            if leaf then drag={path=leaf.path,label=leaf.cond and Pl.CardTitle(leaf.cond) or "Condition",review=true};UpdateDrag(true) end
        else mode="tree";frame:Refresh() end
        return true
    end
    function frame:ReviewDetails()
        local matchControls, truncatedMatchLabels = 0, 0
        for _,slot in ipairs(widgets) do
            local strip=slot.groupmatch
            if strip and strip:IsShown() then
                matchControls=matchControls+1
                for _,button in ipairs(strip.buttons) do
                    if button.label:IsTruncated() then truncatedMatchLabels=truncatedMatchLabels+1 end
                end
            end
        end
        return {matchControls=matchControls,truncatedMatchLabels=truncatedMatchLabels,mode=mode,group=Key(destination),selected=Key(selected),targetCount=#targets,
            drag=drag~=nil,validDrop=drag and drag.target~=nil or false}
    end
    frame:Refresh()
    return frame
end
