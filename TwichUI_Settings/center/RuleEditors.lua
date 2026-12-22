-- Rule workspaces use each feature's model and share the condition library,
-- group navigation, ordering and contextual field presentation.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local E = {}
U.RuleEditors = E

local MATCH = {{value="all", label="All of these (AND)"}, {value="any", label="Any of these (OR)"}}
local function Path(parent,i)
    local out={unpack(parent)}
    out[#out+1]=i
    return out
end
local function Key(path) return table.concat(path,".") end
local function Copy(path) return {unpack(path)} end

local function Options(rows)
    local out={}
    for _,row in ipairs(rows) do out[#out+1]={value=row[1],label=row[2]} end
    return out
end
local function Drop(p,w,x,y,width,choices,value,change)
    return U.Place(C.Dropdown(w.ctx,p,width,choices,value,change,{searchable=true,emptyLabel="Choose…"}),p,x,y,width,30)
end
local function Input(p,w,x,y,width,value)
    return U.Place(C.Input(w.ctx,p,width,value or ""),p,x,y,width,30)
end
local function Label(p,name,x,y,width)
    return U.Text(p,name,"controlLabel",x,y,width)
end
local function Show(ok,why)
    if not ok and why then R.Print("%s",tostring(why)) end
    if not ok and not why then R.Print("This change was refused by the rule model.") end
end

-- Locate the moved entry even when the proposed order is an adjacent swap.
local function Move(before,after)
    for from,a in ipairs(before) do
        for to,b in ipairs(after) do
            if a.id==b.id and from~=to then
                local ids={}
                for i,item in ipairs(before) do ids[i]=item.id end
                table.insert(ids,to,table.remove(ids,from))
                local same=true
                for i,id in ipairs(ids) do if id~=after[i].id then same=false; break end end
                if same then return from,to end
            end
        end
    end
end

local function GroupLabel(path)
    return #path==0 and "Entire rule" or "Group "..Key(path)
end

-- Shared controls for rule workspaces (also used by Magic Inventory).
-- Buttons size to their label so no action is ever clipped.
function E.Fit(button,minimum)
    local width=math.max(minimum or 0,button.PreferredWidth and button:PreferredWidth() or 0)
    button:SetWidth(width)
    return width
end
function E.Switch(parent,ctx,changed)
    return C.Check(ctx,parent,"",false,changed,true,{compact=true,externalState=true,width=48,height=24})
end
function E.Entity(id)
    if not id then return nil end
    local facts=R.MagicInventory and R.MagicInventory.ItemFacts and R.MagicInventory.ItemFacts(id)
    return {kind="item",id=id,name=facts and facts.name,link=facts and facts.link,
        icon=facts and facts.icon,quality=facts and facts.quality}
end
-- The shared item selector. spec = {prompt, onSelect, onClear, validate}.
function E.ItemPicker(parent,w,x,y,width,spec)
    local picker
    if C.EntitySelector then
        picker=C.EntitySelector(parent,{kinds={"item"},width=width,prompt=spec.prompt,
            validate=spec.validate,onSelect=spec.onSelect,onClear=spec.onClear})
    else
        -- Load-order fallback: an ID or link, confirmed with Enter.
        picker=C.Input(w.ctx,parent,width,"")
        local function Commit(self)
            local id=R.Reminders.ParseItem(self:GetText())
            if not id then R.Print("Enter an item ID or link.");return end
            local entity=E.Entity(id)
            local ok,why=true
            if spec.validate then ok,why=spec.validate(entity) end
            if ok then self:ClearFocus();spec.onSelect(entity) else R.Print("%s",tostring(why)) end
        end
        picker:SetScript("OnEnterPressed",Commit)
        picker:SetScript("OnReceiveDrag",function(self)
            local kind,id=GetCursorInfo()
            if not S.reviewPrivacy and kind=="item" and id then self:SetText(tostring(id));ClearCursor();Commit(self) end
        end)
        function picker:SetValue(entity) self:SetText(entity and tostring(entity.id) or "") end
        function picker:Refresh() end
    end
    U.Place(picker,parent,x,y,width)
    return picker,math.max(30,picker:GetHeight() or 30)
end

-- Adapter exposes a native tree view, native operations, descriptions and
-- editable fields. Each edit is validated by the feature's own controller.
function E.Tree(parent,width,w,adapter)
    local panel=U.Panel(parent,0,0,width,1)
    local body=width-24
    local y=0
    local groupPath,selected={},nil
    local current,revision,signature,entries,inspectorKey,identity
    local list,refresh,detail
    local alive=false
    local function Current() return adapter.view() end
    local function Node(view,path)
        local node=view
        for _,i in ipairs(path) do
            node=node and adapter.children(node)[i]
        end
        return node
    end
    local function Group()
        return Current() and Node(Current(),groupPath)
    end
    local function Apply(fn,...)
        if S.reviewPrivacy or not alive then return false end
        local ok,why=fn(...)
        Show(ok,why)
        signature=nil; inspectorKey=nil
        S.Refresh()
        return ok
    end
    local function Redraw() signature=nil;inspectorKey=nil;S.Refresh() end
    local function Select(path)
        if not Node(Current(),path) then return end
        selected=Copy(path);Redraw()
        if parent.Reveal then parent:Reveal(detail) end
    end
    local function Open(path) groupPath=Copy(path);selected=nil;Redraw() end
    local function ConfirmRemove(path)
        local node=Node(Current(),path)
        if S.reviewPrivacy or not node then return end
        local generation=R.Profiles.Generation()
        R.Interact.Confirm("TWICHUI_CENTER_CONDITION_REMOVE","Remove this condition?",function()
            if S.reviewPrivacy or generation~=R.Profiles.Generation() then return end
            local same=Current() and Node(Current(),path)
            if same and (adapter.identity and adapter.identity(same)==adapter.identity(node) or not adapter.identity and adapter.label(same)==adapter.label(node)) then
                selected=nil; Apply(adapter.remove,path)
            end
        end,{accept="Remove"})
    end
    -- One contextual menu per condition holds every secondary action.
    local function Menu(path)
        local view=Current()
        local node=view and path and Node(view,path)
        if not node then return {} end
        local out={}
        local off=not alive or S.reviewPrivacy
        local function Put(label,action,disabled,destructive)
            out[#out+1]={label=label,value=#out+1,action=action,disabled=disabled,destructive=destructive}
        end
        Put("Edit condition",function() Select(path) end)
        if adapter.isGroup(node) then Put("Open group",function() Open(path) end) end
        if adapter.move then
            local from=Key({unpack(path,1,#path-1)})
            local own=Key(path)
            local function Scan(group,at)
                local key=Key(at)
                if key~=own and key:sub(1,#own+1)~=own.."." then
                    if key~=from then
                        local dest,count=Copy(at),#adapter.children(group)
                        Put("Move into "..GroupLabel(dest):gsub("^E","e"),function()
                            if Apply(adapter.move,path,dest,count+1) then selected=nil;Redraw() end
                        end,off)
                    end
                    for i,child in ipairs(adapter.children(group)) do
                        if adapter.isGroup(child) then Scan(child,Path(at,i)) end
                    end
                end
            end
            Scan(view,{})
        end
        if adapter.duplicate then Put("Duplicate",function() Apply(adapter.duplicate,path) end,off) end
        Put("Remove",function() ConfirmRemove(path) end,off,true)
        return out
    end
    local function Overflow(p)
        local menu
        menu=C.Dropdown(w.ctx,p,28,function() return Menu(menu and menu.path) end,nil,nil,
            {context=true,overflow=true,maxRows=8,height=28,alignRight=true,label="Condition actions"})
        return menu
    end

    U.Section(panel,"Conditions",12,11,body-150)
    local match=C.Segmented(w.ctx,panel,136,{
        {label="ALL",value="all",tooltip="Every condition in this group must match."},
        {label="ANY",value="any",tooltip="At least one condition in this group must match."},
    },"all",function(value) Apply(adapter.match,groupPath,value) end,{height=28})
    U.Place(match,panel,width-148,8,136)
    local groupName=U.Text(panel,"","supporting",12,46,body-170)
    local up=U.Button(panel,"Parent group",width-162,39,150,function()
        table.remove(groupPath); selected=nil; Redraw()
    end,nil,28)
    U.Place(up,panel,width-12-E.Fit(up,110),39)
    local empty=U.Text(panel,"No conditions yet. Choose one below.","muted",12,76,body)
    list=C.ReorderList(w.ctx,panel,body,{},function(proposed)
        if not adapter.move then return end
        local from,to=Move(entries,proposed)
        if from and to then
            selected=nil
            Apply(adapter.move,Path(groupPath,from),groupPath,to)
        end
        signature=nil; S.Refresh()
    end,{
        editorWidth=32,
        createEditor=function(cell)
            cell.menu=Overflow(cell)
            U.Place(cell.menu,cell,2,3,28,28)
        end,
        bindEditor=function(cell,item) cell.menu.path=item.path end,
        onSelect=function(item) Select(item.path) end,
    })
    U.Place(list,panel,12,74,body)
    local groups=CreateFrame("Frame",nil,panel); groups:SetSize(body,28)
    local function AddGroup(mode)
        local at=Group()
        local path=at and Path(groupPath,#adapter.children(at)+1)
        if path and Apply(adapter.addGroup,groupPath,mode) then
            groupPath=path;selected=nil;Redraw()
        end
    end
    local all=C.InsertionButton(w.ctx,groups,150,"ALL group",function() AddGroup("all") end)
    all:SetWidth(math.max(120,all:PreferredWidth()));U.Place(all,groups,0,0)
    local any=C.InsertionButton(w.ctx,groups,150,"ANY group",function() AddGroup("any") end)
    any:SetWidth(math.max(120,any:PreferredWidth()));U.Place(any,groups,all:GetWidth()+10,0)

    -- The selected condition's editor. Field widgets are pooled.
    detail=U.Panel(panel,12,0,body,1,"worked_iron")
    local heading=U.Text(detail,"","controlLabel",12,11,body-64)
    heading:SetMaxLines(2)
    local detailMenu=Overflow(detail)
    U.Place(detailMenu,detail,body-38,6,28,28)
    local problem=U.Text(detail,"","muted",12,44,body-24)
    local open=U.Button(detail,"Open group",12,0,130,function() if selected then Open(selected) end end,nil,28)
    E.Fit(open,130)
    local slots={}
    local labelWidth=math.floor((body-24)*.36)
    local valueWidth=body-24-labelWidth
    local function Slot(i)
        local slot=slots[i]
        if slot then return slot end
        slot={label=Label(detail,"",12,0,labelWidth-8)}
        slot.drop=Drop(detail,w,12+labelWidth,0,valueWidth,function() return slot.choices or {} end,nil,function(v)
            if slot.change then slot.change(v) end
        end)
        slot.input=Input(detail,w,12+labelWidth,0,valueWidth,"")
        slot.apply=U.Button(detail,"Apply",0,0,72,function() if slot.save then slot.save() end end,nil,30)
        slot.input:SetScript("OnEnterPressed",function() if slot.save then slot.save() end end)
        slot.input:SetScript("OnReceiveDrag",function(self)
            if S.reviewPrivacy or not slot.receive then return end
            local v=slot.receive(GetCursorInfo())
            if v then self:SetText(v);ClearCursor();slot.save() end
        end)
        slots[i]=slot
        return slot
    end
    local function Inspect(node)
        detail:SetShown(node~=nil)
        if not node then return 0 end
        local path=Copy(selected)
        heading:SetText(adapter.label(node));detailMenu.path=path
        local h=46
        local why=adapter.problem and adapter.problem(node)
        problem:SetShown(why~=nil)
        if why then problem:SetText(why);U.Place(problem,detail,12,h,body-24);h=h+problem:GetStringHeight()+8 end
        local isGroup=adapter.isGroup(node)
        local fields
        if isGroup then
            fields={{label="Group operator",choices=MATCH,value=adapter.mode(node),group=true}}
        else fields=adapter.fields and adapter.fields(node) or {} end
        for i,field in ipairs(fields) do
            local slot=Slot(i)
            slot.label:Show();slot.label:SetText(field.label or field.key);U.Place(slot.label,detail,12,h+8,labelWidth-8)
            local choices=field.choices~=nil
            slot.drop:SetShown(choices);slot.input:SetShown(not choices);slot.apply:SetShown(not choices)
            slot.receive=field.receive
            if choices then
                slot.choices=field.choices;slot.save=nil
                slot.change=function(v)
                    if field.group then Apply(adapter.match,path,v) else Apply(adapter.edit,path,field,v) end
                end
                U.Place(slot.drop,detail,12+labelWidth,h,valueWidth,30)
                slot.drop:Refresh();slot.drop:SetValue(field.value)
            else
                slot.change=nil
                slot.save=function() slot.input:ClearFocus();Apply(adapter.edit,path,field,slot.input:GetText()) end
                local applyWidth=E.Fit(slot.apply,72)
                U.Place(slot.input,detail,12+labelWidth,h,valueWidth-applyWidth-8,30)
                slot.input:ClearFocus();slot.input:SetText(tostring(field.value or ""))
                U.Place(slot.apply,detail,body-12-applyWidth,h)
            end
            h=h+36
        end
        for i=#fields+1,#slots do
            local slot=slots[i]
            slot.label:Hide();slot.drop:Hide();slot.input:Hide();slot.apply:Hide()
            slot.change,slot.save,slot.receive=nil,nil,nil
        end
        open:SetShown(isGroup)
        if isGroup then U.Place(open,detail,12,h);h=h+34 end
        return h+8
    end

    -- Every condition is visible at once; search narrows, nothing pages away.
    local library=CreateFrame("Frame",nil,panel); library:SetWidth(body)
    U.Section(library,"Add a condition",0,0,body)
    local catalogue=adapter.library()
    local searchText=""
    local columns=body>=600 and 3 or 2
    local tileWidth=math.floor((body-(columns-1)*6)/columns)
    local tiles={}
    local none=U.Text(library,"No matching conditions.","muted",0,68,body)
    local filter
    local search=Input(library,w,0,28,body,"")
    local hint=U.Text(search,"Search conditions","muted",10,8,body-20)
    search:SetScript("OnTextChanged",function(self)
        searchText=self:GetText():lower();hint:SetShown(searchText=="")
        if filter then filter();S.Refresh() end
    end)
    for i,item in ipairs(catalogue) do
        local tile=U.QuietCard(library,0,0,tileWidth,40,function()
            local group=Group()
            local n=group and #adapter.children(group)
            if n then
                selected=Path(groupPath,n+1)
                if not Apply(adapter.add,groupPath,item) then selected=nil end
            end
        end)
        local icon=tile:CreateTexture(nil,"ARTWORK"); U.Place(icon,tile,7,7,26,26)
        if item.art then item.art(icon) else icon:SetTexture(item.icon or 134400) end
        local title=U.Text(tile,item.name,"body",40,11,tileWidth-48); title:SetMaxLines(1)
        C.Tooltip(w.ctx,tile,{title=item.name,text=item.blurb or "Add to the group shown above."})
        tiles[i]={tile=tile,text=(item.name.." "..(item.category or "").." "..(item.blurb or "")):lower()}
    end
    filter=function()
        local shown=0
        for _,entry in ipairs(tiles) do
            local visible=entry.text:find(searchText,1,true)~=nil
            entry.tile:SetShown(visible)
            if visible then
                U.Place(entry.tile,library,(shown%columns)*(tileWidth+6),66+math.floor(shown/columns)*46)
                shown=shown+1
            end
        end
        none:SetShown(shown==0)
        library:SetHeight(66+math.max(1,math.ceil(shown/columns))*46)
    end
    filter()

    local summary=CreateFrame("Frame",nil,panel); summary:SetWidth(body)
    local rail=C.Fill(w.ctx,summary,"frameAccent",.8,"OVERLAY")
    rail:ClearAllPoints();rail:SetPoint("TOPLEFT",0,0);rail:SetPoint("BOTTOMLEFT",0,0);rail:SetWidth(2)
    U.Text(summary,"Rule summary","controlLabel",12,4,body-20)
    local notice=U.Text(summary,"","muted",12,24,body-20)

    local height=1
    refresh=function()
        local view=Current()
        alive=view~=nil and (not adapter.writable or adapter.writable(view))
        panel:SetShown(view~=nil)
        if not view then height=1;panel:SetHeight(1);return height end
        local id=adapter.id(view)
        if id~=identity then identity=id; groupPath={};selected=nil;inspectorKey=nil;signature=nil end
        local group=Node(view,groupPath)
        if not group or not adapter.isGroup(group) then groupPath={};group=view;selected=nil end
        local count=#adapter.children(group)
        groupName:SetText(("%s · %d condition%s · %s"):format(GroupLabel(groupPath),count,count==1 and "" or "s",
            adapter.mode(group)=="any" and "any one may match" or "all must match"))
        up:SetShown(#groupPath>0)
        match:SetValue(adapter.mode(group)); match:SetAlpha(alive and 1 or .6)
        all:SetEnabled(alive);any:SetEnabled(alive)
        local nextEntries,parts={},{}
        for i,node in ipairs(adapter.children(group)) do
            local path=Path(groupPath,i)
            local label=adapter.label(node)
            local icon=adapter.icon and adapter.icon(node)
            local verdict=adapter.verdict and adapter.verdict(node)
            if verdict=="error" then verdict="failure" end
            nextEntries[i]={id=Key(path),path=path,label=label,icon=icon,group=adapter.isGroup(node),selected=selected and Key(selected)==Key(path),
                verdict=verdict,disabled=not adapter.move or not alive and not S.reviewPrivacy}
            parts[i]=Key(path)..label..tostring(verdict)
        end
        local key=table.concat(parts,"|")..tostring(alive)..tostring(selected and Key(selected))
        if key~=signature then signature=key;entries=nextEntries;list:SetEntries(entries) end
        empty:SetShown(#nextEntries==0);list:SetShown(#nextEntries>0)
        y=74+math.max(36,#nextEntries>0 and list:GetHeight() or 0)+6
        U.Place(groups,panel,12,y,body,28);y=y+38
        local node=selected and Node(view,selected)
        local rev=adapter.revision and adapter.revision() or key
        local k=tostring(rev)..":"..tostring(selected and Key(selected))..":"..tostring(alive)
        if k~=inspectorKey then inspectorKey=k;detail._height=Inspect(node) end
        if node then U.Place(detail,panel,12,y,body,detail._height);y=y+detail._height+12 end
        U.Place(library,panel,12,y,body,library:GetHeight());y=y+library:GetHeight()+10
        local words=adapter.summary(view)
        summary:SetShown(words~=nil and words~="")
        if summary:IsShown() then
            notice:SetText(words)
            local h=math.max(48,notice:GetStringHeight()+32)
            U.Place(summary,panel,12,y,body,h);y=y+h+4
        end
        height=y+8;panel:SetHeight(height)
        return height
    end
    function panel:RefreshTree() return refresh() end
    function panel:RevealLibrary() if parent.Reveal then parent:Reveal(library) else S.Reveal(library) end;return true end
    function panel:RevealCondition(index)
        local group=Group()
        local path=Path(groupPath,index or 1)
        if not group or not Node(Current(),path) then return false end
        selected=path;signature=nil;inspectorKey=nil;S.Refresh()
        if parent.Reveal then parent:Reveal(detail) else S.Reveal(detail) end
        return true
    end
    function panel:CurrentHeight() return height end
    function panel:ReviewDrag()
        if #list:GetEntries()<2 or not adapter.move then return false end
        if parent.Reveal then parent:Reveal(list.rows[1]) else S.Reveal(list.rows[1]) end; if not list:BeginDrag(1) then return false end
        return list:MoveDrag(2,true)
    end
    function panel:ClearDrag() list:EndDrag(false);return true end
    function panel:DragDetails() return list:ReviewDetails() end
    return panel
end

function E.reminder(parent,width,w,get)
    local RM,P=R.Reminders,R.RemindersPlain
    local function ID() local v=get();return v and v.id end
    local function Apply(method,...)
        local id=ID();if id then return method(id,...) end
    end
    local function FieldList(node)
        local fields={}
        if not node.cond then return fields end
        for _,f in ipairs(P.CardFields(node.cond)) do
            if f.kind=="number" then
                fields[#fields+1]={key=f.key,label=({seconds="Seconds",percent="Percent",count="Count",stacks="Stacks",level="Level"})[f.field] or "Amount",value=f.value,change=function(c,v) return P.WithNumber(c,f.field,tonumber(v)) end}
            else
                fields[#fields+1]={key=f.key,label=({subject="Subject",op="Operator",value="Value"})[f.key] or f.key,
                    choices=f.choices,value=f.value,change=function(c,v) return P.WithCardField(c,f,v) end}
            end
        end
        if P.NeedsId(node.cond) then
            fields[#fields+1]={label=P.IdButton(node.cond),value=P.IdText(node.cond),
                receive=function(kind,id,_,spellID) return kind=="item" and tostring(id) or kind=="spell" and spellID and tostring(spellID) end,
                change=function(c,v)
                    if P.NeedsId(c)=="item" then local id=RM.ParseItem(v); if id then return P.WithIds(c,{id}) end
                    else local ids=P.ParseSpells(v); if ids then return P.WithIds(c,ids) end end
                end}
        end
        return fields
    end
    return E.Tree(parent,width,w,{
        view=get,id=function(v) return v.id end,
        children=function(v) return v.children or v.conditions or {} end,
        isGroup=function(v) return v.group or v.conditions~=nil end,
        mode=function(v) return v.match end,
        label=function(v) return P.Sentence(v) end,
        identity=function(v) return v.raw end,
        problem=P.Problem,fields=FieldList,revision=RM.Rev,
        summary=function(v) return P.RuleSummary(v) end,
        writable=function(v) return not v.broken and RM.Writable() end,
        library=function()
            local entries=P.Entries()
            for _,entry in ipairs(entries) do local e=entry;entry.art=function(t) P.ApplyArt(t,e.make(),28) end end
            return entries
        end,
        match=function(path,value) return Apply(RM.SetMatch,value,path) end,
        add=function(path,item) return Apply(RM.AddCondition,item.kind,path,item.make()) end,
        addGroup=function(path,value) return Apply(RM.AddGroup,path,value) end,
        move=function(path,dest,position) return Apply(RM.MoveNode,path,dest,position) end,
        duplicate=function(path) return Apply(RM.DuplicateNode,path) end,
        remove=function(path) return Apply(RM.RemoveCondition,path) end,
        edit=function(path,field,value)
            local node=RM.Node(get(),path)
            local cond=node and node.cond and field.change(node.cond,value)
            if not cond then return false,"Choose a valid value." end
            return Apply(RM.SetCondition,path,cond,true)
        end,
    })
end

local function QualityNames()
    local out={}
    for i=0,5 do out[#out+1]={i,R.LootRules.QualityName(i)} end
    return out
end
local function Field(key,label,value,choices)
    return {key=key,label=label,value=value,choices=choices and Options(choices) or nil}
end
local function RuleSelect(p,w,width,read,select)
    local function Choices()
        local out={}
        for _,r in ipairs(read()) do out[#out+1]={value=r.id,label=r.name} end
        return out
    end
    return Drop(p,w,0,0,width,Choices,nil,select)
end
local function MapChoices(order,names)
    local out={}
    for _,key in ipairs(order) do out[#out+1]={key,names[key]} end
    return Options(out)
end

-- Magic Inventory's match semantics are fixed: inclusion and exclusions
-- surround a conjunction of category, quality, equipment and binding filters.
-- Its arrangement rules retain their dedicated bank-slot editor.
function E.transferDetails(parent,width,w)
    local MI=R.MagicInventory
    local draft,baseline,profile,selected,dirty,modelGeneration
    local refresh
    local function New()
        draft=MI.FromTemplate("custom");baseline=nil;selected=nil;dirty=true;modelGeneration=MI.Generation()
    end
    local function Load(id)
        draft=MI.Rule(id);baseline=id;selected=id;dirty=false;modelGeneration=MI.Generation()
        if refresh then refresh() end
    end
    local function Choose(id)
        if dirty then R.Interact.Confirm("TWICHUI_CENTER_TRANSFER_DRAFT","Discard your unsaved transfer rule changes?",function()
            if id then Load(id) else New();refresh() end
        end,{accept="Discard"})
        elseif id then Load(id) else New();refresh() end
    end
    local picker=RuleSelect(parent,w,width-114,MI.Rules,Choose)
    U.Button(parent,"New draft",width-106,0,106,function() Choose(nil) end,"primary")
    local name=Input(parent,w,0,40,width-114,"")
    name:HookScript("OnTextChanged",function(self,user)
        if user and draft and not draft.design and not S.reviewPrivacy then draft.name=self:GetText();dirty=true end
    end)
    U.Button(parent,"Save draft",width-106,40,106,function()
        if S.reviewPrivacy or not draft or draft.design then return end
        if profile~=(R.Profiles and R.Profiles.Generation()) or (baseline and (not MI.Rule(baseline) or modelGeneration~=MI.Generation())) then
            R.Print("This rule changed profiles or was removed. Reopen it to edit.");return
        end
        draft.name=name:GetText()
        local id,why=MI.SaveRuleDraft(draft,nil,baseline)
        Show(id,why)
        if id then Load(id);S.Refresh() end
    end,"primary")
    local function Change(field,value)
        if draft and not draft.design and not S.reviewPrivacy then draft[field]=value;dirty=true;refresh() end
    end
    Label(parent,"Action",0,81,width*.25)
    local action=Drop(parent,w,width*.26,76,width*.74,MapChoices(MI.KIND_ORDER,MI.KIND_LABEL),"bank",function(v) Change("kind",v) end)
    Label(parent,"Equipment",0,121,width*.25)
    local equip=Drop(parent,w,width*.26,116,width*.74,Options({{"any","All items"},{"equipment","Equipment"},{"other","Other items"}}),"any",function(v) Change("equip",v) end)
    Label(parent,"Binding",0,161,width*.25)
    local bind=Drop(parent,w,width*.26,156,width*.74,Options({{"any","Any binding"},{"boe","Unbound bind-on-equip"},{"nobind","Does not bind"}}),"any",function(v) Change("bind",v) end)
    Label(parent,"Category filter",0,201,width*.25)
    local cat=Drop(parent,w,width*.26,196,width*.74,function()
        local out={}
        for _,c in ipairs(MI.Categories()) do
            local set=false
            if draft then for _,k in ipairs(draft.cats) do if k==c.key then set=true end end end
            out[#out+1]={value=c.key,label=(set and "✓ " or "+ ")..c.label}
        end
        return out
    end,nil,function(v)
        if draft and not draft.design and not S.reviewPrivacy then
            local found
            for i,k in ipairs(draft.cats) do if k==v then found=i;break end end
            if found then table.remove(draft.cats,found) elseif #draft.cats<MI.MAX_CATS then table.insert(draft.cats,v) end
            dirty=true;refresh()
        end
    end)
    local quality=Drop(parent,w,0,236,width/2-5,function()
        local out={}
        for _,q in ipairs(QualityNames()) do out[#out+1]={value=q[1],label=(draft and draft.qualities[q[1]] and "✓ " or "+ ")..q[2]} end
        return out
    end,nil,function(v)
        if draft and not draft.design and not S.reviewPrivacy then draft.qualities[v]=not draft.qualities[v] or nil;dirty=true;refresh() end
    end)
    local flow=Drop(parent,w,width/2+5,236,width/2-5,MapChoices(MI.FLOW_ORDER,MI.FLOW_LABEL),"deposit",function(v) Change("flow",v) end)
    local qty=Input(parent,w,0,274,width/2-102,"")
    U.Button(parent,"Items to keep",width/2-96,274,91,function() Change("keep",tonumber(qty:GetText())) end)
    local target=Drop(parent,w,width/2+5,274,width/2-5,function()
        local out={}
        for _,d in ipairs(MI.Dests()) do if draft and d.kind==draft.kind then out[#out+1]={value=d.id,label=d.label} end end
        return out
    end,nil,function(v) Change("dest",v) end)
    local item=Input(parent,w,0,312,width-190,"")
    item:SetScript("OnReceiveDrag",function(self)
        local kind,id=GetCursorInfo();if kind=="item" and id then self:SetText(tostring(id));ClearCursor() end
    end)
    local function ToggleItem(field)
        if not draft or draft.design or S.reviewPrivacy then return end
        local id=MI.ParseItem(item:GetText())
        if not id then R.Print("Enter an item ID or link.");return end
        draft[field][id]=not draft[field][id] or nil;dirty=true;item:SetText("");refresh()
    end
    U.Button(parent,"Include",width-181,312,83,function() ToggleItem("include") end)
    U.Button(parent,"Exclude",width-90,312,90,function() ToggleItem("exclude") end)
    local description=U.Text(parent,"","body",0,354,width)
    local function Count(set) local n=0;for _ in pairs(set) do n=n+1 end;return n end
    refresh=function()
        picker:Refresh();picker:SetValue(selected)
        if not draft then description:SetText("Choose a rule or create a draft.");return end
        if not name:HasFocus() then name:SetText(draft.name or "") end;action:SetValue(draft.kind);equip:SetValue(draft.equip);bind:SetValue(draft.bind)
        cat:Refresh();quality:Refresh();flow:SetValue(draft.flow or "deposit");qty:SetText(tostring(draft.keep or 0));target:Refresh();target:SetValue(draft.dest)
        local _,problem=MI.DraftProblem(draft,{})
        local status=draft.design and "Guild bank layout rules are edited by the arrangement editor." or (problem or "Ready to save")
        description:SetText(("%s · %d categories · %d qualities · %d included · %d excluded\n%s"):format(dirty and "Unsaved draft" or "Saved rule",#draft.cats,Count(draft.qualities),Count(draft.include),Count(draft.exclude),status))
    end
    U.OnRefresh(parent,function()
        local gen=R.Profiles and R.Profiles.Generation()
        if gen~=profile then profile=gen;draft=nil;baseline=nil;selected=nil;dirty=false end
        if not draft then local r=MI.Rules()[1]; if r then Load(r.id) end end
        refresh()
    end)
    w.review.sampleTransferDraft=function()
        if not S.reviewPrivacy then return false end
        draft=MI.FromTemplate("custom");baseline=nil;selected=nil;dirty=false
        if not draft then return false end
        draft.name="Example · bank crafting supplies"
        refresh();return true
    end
    w:HookScript("OnHide",function()
        if S.reviewPrivacy then draft=nil;baseline=nil;selected=nil;dirty=false end
    end)
    return 415
end
