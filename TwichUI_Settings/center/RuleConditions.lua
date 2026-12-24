-- The shared condition tree editor, promoted from the owner-approved Foresight condition editor and used by it.
-- Groups, rows, the condition library, drag and menu ordering, the field editor and undo/redo live here once. An
-- adapter supplies the condition types, their words and art, and the operations on the feature's own draft.
--
-- Adapter (all paths are {index,...} from the top level; {} is the top level):
--   view()                      normalized tree (RuleEditor.lua E.View, or the Reminders view): id, match, conditions, groups, counts
--   identity(), history()       the open draft; dirty, canUndo, canRedo
--   step(redo), status(words)   undo or redo one edit; report why something was refused
--   hostHistory                 true when the workspace shows Undo and Redo itself (E.HistoryButtons)
--   title(entry), sentence(entry), art(texture,entry,size), fields(entry), help(entry)
--   incomplete(entry)           a new condition that opens in the editor at once
--   verdict(entry)              nil, or "success"|"failure"|"unknown" and words: an example evaluation, never "enabled"
--   summary(view), summaryTitle, words = {root,add,addGroup,empty,library}
--   sections(view)              optional {{title,from,to,add,scope,empty}}: top-level headings over one list
--   entries(scope), entryTitle, entryBrief, entryBlurb, entryArt(texture,entry,size), entryMatches(entry,query)
--   categories, quickCategories the library filters (nil: none)
--   add(path,entry,index), setMatch(path,value), addGroup(path), move(path,group,index), canMove(path,group,index),
--   canAdd(path), duplicate(path), remove(path), canRemove(entry)
-- An operation the feature's model has no meaning for is left out, and its controls are not drawn.
-- fields: {label,kind="choice"|"number"|"id"|"entity"|"toggles", ...}; see DrawEdit.
--   inspector() -> path          optional: draw only that condition's fields (Rule Studio's inspector)
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local E = U.RuleEditor
local Key, At, Parent = E.Key, E.At, E.Parent

function E.GroupTitle(entry,match)
    local name=entry and entry.raw and entry.raw.name
    if type(name)=="string" and name:match("%S") then return E.Safe(name) end
    return (match or entry and entry.match)=="any" and "Any of these conditions" or "All of these conditions"
end
local function TextColor(text, ctx, role) text:SetTextColor(ctx:Color(role)) end

function E.Conditions(parent, width, height, a)
    local ctx = E.Context(parent)
    local words = a.words or {}
    local frame = C.Frame(ctx, "Frame", parent)
    frame:SetSize(width, height)
    local scroll, content = C.Scroll(ctx, frame)
    -- the toolbar's room, unless this editor has nothing to put in it
    local footer = (a.inspector or a.hostHistory and not a.addGroup) and 0 or 41
    U.Place(scroll, frame, 0, 0, width-14, height-footer)
    local w = width-14
    content:SetWidth(w)
    local toolbar = C.Frame(ctx, "Frame", frame)
    U.Place(toolbar, frame, 0, height-34, w, 32)
    local ownHistory = not a.hostHistory
    local destination, selected, mode = {}, nil, "tree"
    local query, category, treeScroll = "", nil, 0
    local activeView, targets, widgets = nil, {}, {}
    local drawn = {} -- the kind shown in each widget slot
    local scope, drag
    local cursor = 0
    local function Begin()
        U.Place(scroll, frame, 0, 0, width-14, height-footer) -- the whole area again; a long summary takes its share below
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
        widget:Show();drawn[cursor]=kind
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
        local entry = activeView and E.Node(activeView, path)
        if entry and entry.group then return entry.children, entry.match end
    end
    local function GroupLabel(path)
        local _, match = CurrentGroup(path)
        local operator = match=="any" and "ANY" or "ALL"
        if #path==0 then return "Whole rule · "..operator end
        local entry=activeView and E.Node(activeView,path)
        local title=E.GroupTitle(entry,match)
        -- Paths distinguish destinations with identical logic in move menus.
        if activeView and #activeView.groups>1 then return title.." ("..Key(path)..")" end
        return title
    end
    local function Status(words) if a.status then a.status(words) end end
    local function SetMode(nextMode)
        if mode=="tree" then treeScroll=scroll:GetVerticalScroll() end
        mode=nextMode
        frame:Refresh()
        scroll:SetVerticalScroll(mode=="tree" and treeScroll or 0)
    end
    local function OpenLibrary(path,nextScope)
        destination,scope=path,nextScope
        query, category = "", nil
        SetMode("library")
    end
    local function InsertAction(label, path, x, y, nextScope)
        if not a.entries then return y end
        local b = Take("insert", function()
            return C.InsertionButton(ctx,content,160,"",function(self) self.go() end,true)
        end)
        b:SetLabel(label)
        b.go=function() OpenLibrary(path,nextScope) end
        U.Place(b,content,x,y,w-x); b:SetWidth(w-x)
        return y+b:GetHeight()+8
    end
    local function Edit(path)
        selected=path
        SetMode("edit")
    end
    local function Move(path, group, index)
        local ok, nextPath = a.move(path, group, index)
        if ok then
            selected=type(nextPath)=="table" and nextPath or nil
            destination=selected and Parent(selected) or {}
            frame:Refresh()
        end
        return ok
    end
    local function CanMove(path, group, index)
        if not a.canMove then return false, "Destination unavailable" end
        return a.canMove(path, group, index)
    end
    local function MenuChoices(entry, list)
        local choices={}
        local path=entry.path
        local from=Parent(path)
        local index=path[#path]
        local function Put(label, fn, enabled)
            choices[#choices+1]={label=label, value=#choices+1, action=fn, disabled=enabled==false}
        end
        if a.move then
        Put("Move earlier", function() Move(path, from, index-1) end, index>1)
        Put("Move later", function() Move(path, from, index+1) end, index<#list)
        if #from>0 then
            Put("Move out of group", function() Move(path, Parent(from), from[#from]+1) end,
                CanMove(path, Parent(from), from[#from]+1))
        end
        for _, group in ipairs(activeView.groups or {}) do
            if Key(group.path)~=Key(from) then -- the model decides whether the group can take it
                local enabled=CanMove(path,group.path,#group.children+1)
                local target=group.path
                Put("Move into "..GroupLabel(target), function() Move(path,target,nil) end, enabled)
            end
        end
        end
        if a.duplicate then Put("Duplicate", function() if a.duplicate(path) then frame:Refresh() end end) end
        if a.remove and (not a.canRemove or a.canRemove(entry)) then
            Put(entry.group and "Remove group" or "Remove condition",function()
                if a.remove(path) then selected=nil; destination={}; frame:Refresh() end
            end)
        end
        return choices
    end

    drag = E.Drag(ctx,frame,scroll,content,w,height,{
        targets=function() return targets end,
        resolve=function(payload,target)
            local index,valid,why=target.index,nil,nil
            if payload.path then
                if Key(Parent(payload.path))==Key(target.group) and payload.path[#payload.path]<index then index=index-1 end
                valid,why=CanMove(payload.path,target.group,index)
            else
                valid,why=true,nil
                if a.canAdd then valid,why=a.canAdd(target.group) end
            end
            if not valid then return nil,why end
            return {group=target.group,index=index},"Drop in "..GroupLabel(target.group)
        end,
        drop=function(payload,result)
            if payload.path then Move(payload.path,result.group,result.index)
            elseif payload.entry then
                destination=result.group
                local ok,index=a.add(destination,payload.entry,result.index)
                if ok then
                    selected=At(destination,type(index)=="number" and index or result.index)
                    local node=E.Node(a.view(),selected)
                    if node and a.incomplete and a.incomplete(node) then SetMode("edit") else frame:Refresh() end
                end
            end
        end,
    })
    local function StartDrag(path,label)
        if mode=="tree" and a.move then drag:Start({path=path,label=label}) end
    end
    local function StopDrag() drag:Stop() end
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
            p.grip:SetShown(a.move~=nil)
            p.verdict=E.Verdict(p,ctx,18)
            p.icon=p:CreateTexture(nil,"ARTWORK")
            p.title=U.Text(p,"","controlLabel",69,8,100)
            p.title:SetMaxLines(1)
            p.sub=U.Text(p,"","caption",69,30,100); p.sub:SetMaxLines(1)
            p.edit=U.Button(p,"Edit",0,0,57,function() if p.entry then Edit(p.entry.path) end end,"secondary",28)
            p.menu=C.Dropdown(ctx,p,28,function() return p.choices or {} end,nil,nil,{context=true,overflow=true,maxRows=8,height=28,alignRight=true})
            C.Tooltip(ctx,p,{title=function() return p.title:GetText() end,text=function() return p.entry and (p.entry.why or a.sentence(p.entry)) end,
                canOpen=function() return not drag:Active() end})
            return p
        end)
        row.entry=entry
        row.visualState:SetSelected(selected~=nil and Key(selected)==Key(entry.path))
        row.choices=MenuChoices(entry,list)
        local rw=w-x
        U.Place(row,content,x,y,rw,53)
        local left=a.move and 69 or 43
        row.icon:ClearAllPoints();row.icon:SetPoint("CENTER",row,"LEFT",left-21,0)
        a.art(row.icon,entry,29)
        frame:PaintVerdict(row)
        local textW=math.max(45,rw-left-95-(a.verdict and 26 or 0))
        U.Place(row.title,row,left,8,textW);U.Place(row.sub,row,left,30,textW)
        row.title:SetText(a.title(entry)); row.sub:SetText(entry.why or a.sentence(entry))
        TextColor(row.sub,ctx,entry.why and "warning" or "supportText")
        row.verdict:ClearAllPoints();row.verdict:SetPoint("RIGHT",row,"RIGHT",#row.choices>0 and -101 or -68,0)
        row.edit:SetEnabled(entry.cond~=nil);row.menu:SetShown(#row.choices>0)
        U.Place(row.edit,row,#row.choices>0 and rw-93 or rw-60,12,54,28); U.Place(row.menu,row,rw-33,12,28,28)
    end

    local function PaintMark(mark,entry)
        local state,detail
        if a.verdict and entry then state,detail=a.verdict(entry) end
        mark:SetShown(state~=nil)
        if state then mark:SetVerdict(state,detail) end
    end
    local function GroupHeading(path,match,x,y,root,entry,list,title)
        local grip
        if not root and a.move then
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
        local strip=a.setMatch and Take("groupmatch",function()
            local segmented
            segmented=C.Segmented(ctx,content,128,{
                {label="ALL",value="all",tooltip="Every child condition must match."},
                {label="ANY",value="any",tooltip="At least one child condition must match."},
            },
                "all",function(value) if a.setMatch(segmented.path,value) then frame:Refresh() end end,{height=28})
            return segmented
        end)
        if strip then
            strip.path=path
            strip:SetValue(match)
            U.Place(strip,content,right-128,y+1,128)
        end
        local left=x+(root and 0 or a.move and 30 or 4)
        local titleEnd=strip and right-136 or right
        if entry and a.verdict then
            local mark=Take("groupverdict",function() return E.Verdict(content,ctx,18) end)
            titleEnd=titleEnd-24
            mark.entry=entry
            PaintMark(mark,entry)
            U.Place(mark,content,titleEnd+2,y+6,18,18)
        end
        local heading=Label(title or (root and (words.root or "When") or E.GroupTitle(entry,match)),
            "heading",left,y+4,math.max(40,titleEnd-left))
        heading:SetMaxLines(1);heading:SetWordWrap(false)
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
        return y+math.max(38,(strip and strip:GetHeight() or 0)+9)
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
        local label=E.GroupTitle(entry)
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
        return InsertAction(#path==0 and (words.add or "Add condition") or "Add to group",path,x,y)
    end
    local function DrawTree()
        local y=0
        if not activeView then Label(words.empty or "Choose a rule to edit its conditions.","caption",0,8,w);return 42 end
        if a.summary then
        local panel=Take("summary",function()
            local p=U.Panel(content,0,0,w,68)
            C.Fill(ctx,p,"selectionBackground",.35,"ARTWORK")
            local rail=C.Fill(ctx,p,"frameAccent",.9,"ARTWORK")
            rail:ClearAllPoints();rail:SetPoint("TOPLEFT",0,0);rail:SetPoint("BOTTOMLEFT",0,0);rail:SetWidth(2)
            p.label=U.Text(p,a.summaryTitle or "Rule summary","caption",10,8,w-20)
            TextColor(p.label,ctx,"accentText")
            p.words=U.Text(p,"","body",10,27,w-20)
            return p
        end)
        panel.words:SetText(a.summary(activeView))
        local ph=math.max(64,37+(panel.words:GetStringHeight() or 20))
        -- The summary leads and scrolls with the conditions: it is read first and never covers a row.
        panel:SetParent(content)
        panel:SetFrameLevel(content:GetFrameLevel()+2)
        U.Place(panel,content,0,y,w,ph)
        y=ph+10
        end
        local list=activeView.conditions
        local sections=a.sections and a.sections(activeView)
        if sections then
            for number,section in ipairs(sections) do
                if number==1 and a.setMatch then y=GroupHeading({},activeView.match,0,y,true,nil,nil,section.title)
                else Label(section.title,"heading",0,y+3,w);y=y+34 end
                if section.to<section.from and section.empty then
                    local note=Label(section.empty,"caption",4,y,w-8);y=y+note:GetStringHeight()+8
                end
                for i=section.from,section.to do
                    local entry=list[i]
                    Target({},i,0,y-3)
                    if entry.group then y=DrawGroup(entry,list,0,y)
                    else Row(entry,list,0,y);y=y+59 end
                end
                if number==#sections then Target({},#list+1,0,y-2) end
                if section.add then y=InsertAction(section.add,{},0,y,section.scope) end
                if number<#sections then y=y+5 end
            end
        else
            y=TreeList(list,{},activeView.match,0,y,true,words.root)
        end
        return y
    end

    local function AddEntry(entry)
        local list=CurrentGroup(destination)
        if not list then Status("Choose an existing group.");return end
        local to=destination
        local ok,index=a.add(to,entry)
        if ok then
            selected=At(to,type(index)=="number" and index or #list+1)
            local added=E.Node(a.view(),selected)
            SetMode(added and a.incomplete and a.incomplete(added) and "edit" or "tree")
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
            C.Tooltip(ctx,b,{title=function() return b.entry and a.entryTitle(b.entry) end,
                text=function() return b.entry and (a.entryBlurb and a.entryBlurb(b.entry) or b.entry.blurb) end,
                secondary=function() return b.entry and (b.entry.note or (a.move and "Click to add, or drag to an insertion point." or "Click to add.")) end})
            b:RegisterForDrag("LeftButton")
            b:SetScript("OnDragStart",function()
                local picked=b.entry
                if not picked or not a.move then return end
                SetMode("tree")
                drag:Start({entry=picked,label=a.entryTitle(picked)},true)
            end)
            return b
        end)
        card.entry=entry;U.Place(card,content,x,y,cw,64)
        a.entryArt(card.icon,entry,30)
        card.title:SetWidth(cw-56);card.detail:SetWidth(cw-56)
        card.title:SetText(a.entryTitle(entry))
        card.detail:SetText(entry.note and "Unavailable on this client" or a.entryBrief and a.entryBrief(entry) or entry.category or "")
        TextColor(card.detail,ctx,entry.note and "warning" or "supportText")
    end
    local search
    local function DrawLibrary()
        Label(words.library or "Add a condition","heading",0,4,w-90)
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
        if a.categories then
        local quick=a.quickCategories or {}
        local count=#quick+2
        local fw=(w-(count-1)*5)/count
        for i=1,#quick+1 do
            local value=quick[i-1]
            Action(value or "All",(i-1)*(fw+5),y,fw,function() category=value; frame:Refresh() end,true,category==value)
        end
        local more=Take("category",function()
            local options={}
            for _,name in ipairs(a.categories) do options[#options+1]={value=name,label=name} end
            return C.Dropdown(ctx,content,fw,options,nil,function(value) category=value;frame:Refresh() end,
                {height=30,maxRows=7})
        end)
        more:SetValue(category)
        local isQuick=category==nil
        for _,name in ipairs(quick) do if name==category then isQuick=true end end
        if isQuick then more:SetLabel("More") end
        U.Place(more,content,(count-1)*(fw+5),y,fw,30)
        y=y+40
        end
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
        local entries=a.entries(scope)
        local n=0
        local cw=(w-8)/2
        for _,entry in ipairs(entries) do
            if (not category or entry.category==category) and (query=="" or a.entryMatches(entry,query:lower())) then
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
        local entry=selected and E.Node(activeView,selected)
        if not (entry and entry.cond) then
            if a.inspector then return 0 end
            mode="tree";return DrawTree()
        end
        -- an inspector has no Back button, so its name has the whole width; a long one takes a second line
        local heading=Label(a.title(entry) or "Edit condition","heading",0,4,a.inspector and w or w-88)
        if not a.inspector then Action("Back",w-74,0,74,function() SetMode("tree") end) end
        local y=math.max(42,4+heading:GetStringHeight()+10)
        y=y+math.max(18,Label(a.sentence(entry),"body",0,y,w):GetStringHeight())+13
        if entry.why then y=y+Label(entry.why,"caption",0,y,w):GetStringHeight()+10 end
        if #activeView.groups>0 then Label("In "..GroupLabel(Parent(entry.path)),"caption",0,y,w);y=y+24 end
        -- choice:  choices, value, set(value)
        -- number:  as choice (presets), plus min, max, setNumber(n); or without choices, only the amount
        -- id:      value (text), input(text) and drop(GetCursorInfo...) -> ok, why; hint
        -- entity:  entity ("item"|"spell"), value (id), set(id), clear(), prompt, suggestions
        -- toggles: chips = {{label,on,click,icon,hint,group}} chosen in place
        for _,field in ipairs(a.fields(entry)) do
            local spec=field
            if field.kind=="toggles" then
                if field.label then Label(field.label,"body",0,y+3,w);y=y+26 end
                local columns=math.max(2,math.floor((w+6)/176))
                local cw,column,group=math.floor((w-(columns-1)*6)/columns),0,nil
                for _,chip in ipairs(field.chips) do
                    if chip.group~=group then
                        if column>0 then y=y+34;column=0 end
                        group=chip.group
                        if group then Label(group,"caption",0,y+2,w);y=y+22 end
                    end
                    local data=chip
                    local b=Take("chip",function()
                        local button
                        button=U.Button(content,"",0,0,cw,function() if button.data and button.data.click() then frame:Refresh() end end,"secondary",28)
                        C.Tooltip(ctx,button,{title=function() return button.data and button.data.label end,
                            text=function() return button.data and (button.data.hint or (button.data.on and "Selected. Click to remove." or "Click to select.")) end})
                        return button
                    end)
                    b.data=data;b:SetLabel(chip.label);b:SetIcon(chip.icon);b:SetSelected(chip.on==true)
                    U.Place(b,content,column*(cw+6),y,cw,28)
                    column=column+1
                    if column==columns then column=0;y=y+34 end
                end
                if column>0 then y=y+34 end
                y=y+6
            elseif field.kind=="entity" then
                if field.label then Label(field.label,"body",0,y+3,w);y=y+26 end
                local entityKind=field.entity or "item"
                local clearable=field.clear~=nil
                local picker=Take("entity:"..entityKind..(clearable and ":clear" or ""),function()
                    local p
                    p=C.EntitySelector(content,{ctx=ctx,kinds={entityKind},width=w,prompt=entityKind=="spell" and "Choose a spell" or "Choose an item",
                        onClear=clearable and function()
                            p.bound=nil
                            if p.spec and p.spec.clear then p.spec.clear();frame:Refresh() end
                        end or nil,
                        suggestions=function() return p and p.spec and p.spec.suggestions and p.spec.suggestions() or {} end,
                        onSelect=function(entity)
                            p.bound=nil
                            if p.spec and entity then
                                local ok,why=p.spec.set(entity.id)
                                if ok==false and why then Status(why) end
                                frame:Refresh()
                            end
                        end})
                    return p
                end)
                picker.spec=spec
                if picker.bound~=(field.value or 0) or picker.boundPath~=Key(entry.path) then
                    picker.bound,picker.boundPath=field.value or 0,Key(entry.path)
                    picker:SetValue(field.value and {kind=entityKind,id=field.value} or nil)
                end
                U.Place(picker,content,0,y,w);y=y+picker:GetHeight()+8
            elseif field.kind=="id" then
                Label(field.label,"body",0,y+6,114)
                local edit=Take("id",function() return C.Input(ctx,content,w-120,"") end)
                U.Place(edit,content,120,y,w-120,30);edit:SetText(field.value or "");edit:SetMaxLetters(200)
                edit:SetScript("OnEnterPressed",function(self)
                    local ok,why=spec.input(self:GetText())
                    if ok then self:ClearFocus();frame:Refresh() elseif why then Status(why) end
                end)
                edit:SetScript("OnReceiveDrag",function()
                    local ok,why=spec.drop(GetCursorInfo())
                    if ok then ClearCursor();frame:Refresh() end
                    if why then Status(why) end
                end)
                y=y+36
                if field.hint then Label(field.hint,"caption",0,y,w);y=y+26 end
            else
                if field.choices then
                    Label(field.label,"body",0,y+5,100)
                    local control=Take("field",function()
                        local dropdown
                        dropdown=C.Dropdown(ctx,content,w-105,function() return dropdown and dropdown.choices or {} end,nil,function(value)
                            if dropdown.apply then dropdown.apply(value) end
                        end,{height=30,maxRows=8,searchable=true})
                        return dropdown
                    end)
                    control.choices=field.choices
                    control.apply=function(value) if spec.set(value) then frame:Refresh() end end
                    control:Refresh();control:SetValue(field.value)
                    U.Place(control,content,105,y,w-105,30)
                    y=y+38
                end
                if field.kind=="number" then
                    local amount=Take("amount",function() return C.Input(ctx,content,w-105,"") end)
                    U.Place(amount,content,105,y,w-105,30);amount:SetText(tostring(field.value or ""));amount:SetNumeric(true)
                    amount:SetScript("OnEnterPressed",function(self)
                        local n=tonumber(self:GetText())
                        if n and n%1==0 and n>=spec.min and n<=spec.max then
                            self:ClearFocus();if spec.setNumber(n) then frame:Refresh() end
                        else Status(("Enter a whole number from %d to %d."):format(spec.min,spec.max)) end
                    end)
                    Label(field.choices and "Custom amount" or field.label,"caption",0,y+7,100);y=y+38
                end
            end
        end
        local text=a.help and a.help(entry)
        if not text or text=="" then return y+8 end
        local help=Label(text,"caption",0,y,w)
        return y+math.max(28,help:GetStringHeight()+9)
    end

    -- A sample evaluation can finish after the tree is drawn; repaint only its marks.
    function frame:PaintVerdict(row) PaintMark(row.verdict,row.entry) end
    function frame:PaintVerdicts()
        for i=1,cursor do
            local kind,slot=drawn[i],widgets[i]
            if kind=="row" then self:PaintVerdict(slot.row)
            elseif kind=="groupverdict" then PaintMark(slot.groupverdict,slot.groupverdict.entry) end
        end
    end

    local group = U.Button(toolbar,"+ Group",0,0,100,function()
        local path=CurrentGroup(destination) and destination or {}
        local ok,newPath=a.addGroup(path)
        if ok then destination=type(newPath)=="table" and newPath or path; frame:Refresh() end
    end,"secondary",30)
    local undo=U.Button(toolbar,"Undo",w-148,0,70,function() a.step(false) end,"secondary",30)
    local redo=U.Button(toolbar,"Redo",w-70,0,70,function() a.step(true) end,"secondary",30)
    local target=U.Text(toolbar,"","caption",a.addGroup and 108 or 0,6,math.max(40,ownHistory and w-264 or w-116))
    group:SetShown(a.addGroup~=nil);target:SetShown(a.addGroup~=nil)
    undo:SetShown(ownHistory);redo:SetShown(ownHistory)
    target:SetWordWrap(false);target:SetMaxLines(1)
    local identity
    function frame:Refresh()
        local previous=activeView
        activeView=a.view()
        local nextIdentity=a.identity and a.identity() or activeView and activeView.id
        if not activeView or nextIdentity~=identity or (previous and previous.id~=activeView.id) then
            mode,selected,destination,scope,treeScroll="tree",nil,{},nil,0;scroll:SetVerticalScroll(0)
        end
        identity=nextIdentity
        if not CurrentGroup(destination) then destination={} end
        if a.inspector then mode,selected="edit",a.inspector() end
        Begin()
        local y
        if mode=="library" and activeView then y=DrawLibrary()
        elseif mode=="edit" and activeView then y=DrawEdit()
        else y=DrawTree() end
        Finish(y)
        local _,canUndo,canRedo=a.history()
        group:SetEnabled(activeView~=nil and mode=="tree")
        undo:SetEnabled(canUndo==true);redo:SetEnabled(canRedo==true)
        target:SetText(activeView and mode=="tree" and GroupLabel(destination) or "")
        toolbar:SetShown(mode=="tree" and footer>0)
    end
    function frame:Review(state,arg)
        local view=a.view()
        if not view then return false end
        drag:Cancel()
        selected=nil;destination={}
        if state=="library" then
            if view.groups and view.groups[1] then destination=view.groups[1].path end
            OpenLibrary(destination)
        elseif state=="edit" then
            local leaf=view.leaves[type(arg)=="number" and arg or 1]
            if not leaf then return false end
            Edit(leaf.path)
        elseif state=="drag" then
            mode="tree";frame:Refresh()
            local leaf=view.leaves[1]
            if not leaf or not a.move then return false end
            local target
            for _,candidate in ipairs(targets) do
                if #candidate.group>0 and CanMove(leaf.path,candidate.group,candidate.index) then target=candidate;break end
            end
            target=target or targets[math.min(3,#targets)]
            return drag:Review({path=leaf.path,label=a.title(leaf),source=1},target)
        else mode="tree";frame:Refresh() end
        return true
    end
    -- Opens the item or spell selector of the condition being edited.
    function frame:OpenPicker()
        for i=1,cursor do
            local kind=drawn[i]
            if kind and kind:find("^entity:") then return widgets[i][kind]:Open() end
        end
        return false
    end
    function frame:ClearDrag() drag:Cancel();return true end
    function frame:DragDetails()
        local d,ids=drag:Details(),{}
        for i,entry in ipairs(activeView and activeView.conditions or {}) do ids[i]=Key(entry.path)..(entry.cond and entry.cond.type or "group") end
        d.order=table.concat(ids,",")
        return d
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
            drag=drag:Active(),validDrop=drag:Details().valid}
    end
    frame:Refresh()
    return frame
end
