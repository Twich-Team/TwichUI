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
    local header=U.Section(panel,"Conditions",12,10,body)
    local groupName=U.Text(panel,"","body",12,39,body-104)
    local up=U.Button(panel,"Parent group",width-116,33,104,function()
        table.remove(groupPath); selected=nil; signature=nil; inspectorKey=nil; S.Refresh()
    end)
    local match=Drop(panel,w,12,69,body,MATCH,"all",function(value) Apply(adapter.match,groupPath,value) end)
    local function AddGroup(mode)
        local at=Group()
        local path=at and Path(groupPath,#adapter.children(at)+1)
        if path and Apply(adapter.addGroup,groupPath,mode) then
            groupPath=path;selected=nil;signature=nil;inspectorKey=nil;S.Refresh()
        end
    end
    local empty=U.Text(panel,"Choose a condition or group from the library.","muted",12,104,body)
    list=C.ReorderList(w.ctx,panel,body,{},function(proposed)
        if not adapter.move then return end
        local from,to=Move(entries,proposed)
        if from and to then
            selected=nil
            Apply(adapter.move,Path(groupPath,from),groupPath,to)
        end
        signature=nil; S.Refresh()
    end,{
        onSelect=function(item)
            if not Node(Current(),item.path) then return end
            selected=Copy(item.path);inspectorKey=nil;signature=nil;S.Refresh()
            if parent.Reveal then parent:Reveal(detail) end
        end,
    })
    U.Place(list,panel,12,104,body)
    local library=CreateFrame("Frame",nil,panel); library:SetWidth(body)
    U.Section(library,"Add to this group",0,0,body)
    local half=(body-6)/2
    local all=U.Button(library,"+ AND group",0,26,half,function() AddGroup("all") end)
    local any=U.Button(library,"+ OR group",half+6,26,half,function() AddGroup("any") end)
    local catalogue=adapter.library()
    local searchText=""
    local filtered={}
    local start=1
    local libraryRows={}
    local libStatus=U.Text(library,"","muted",0,219,body)
    local filter
    Input(library,w,0,64,body-124,""):SetScript("OnTextChanged",function(self)
        searchText=self:GetText():lower(); start=1
        if filter then filter() end
    end)
    U.Button(library,"Previous",body-118,64,60,function() start=math.max(1,start-4); filter() end)
    U.Button(library,"Next",body-54,64,54,function() start=start+4; filter() end)
    for i=1,4 do
        local row=U.Card(library,((i-1)%2)*(half+6),102+math.floor((i-1)/2)*56,half,50,function()
            local item=filtered[start+i-1]
            if item then
                local group=Group()
                local n=group and #adapter.children(group)
                if n then
                    selected=Path(groupPath,n+1)
                    if not Apply(adapter.add,groupPath,item) then selected=nil end
                end
            end
        end)
        local icon=row:CreateTexture(nil,"ARTWORK"); U.Place(icon,row,8,11,28,28)
        local title=U.Text(row,"","body",42,8,half-48); title:SetMaxLines(2)
        libraryRows[i]={row=row,icon=icon,title=title}
    end
    filter=function()
        filtered={}
        for _,item in ipairs(catalogue) do
            if (item.name.." "..(item.category or "").." "..(item.blurb or "")):lower():find(searchText,1,true) then filtered[#filtered+1]=item end
        end
        start=math.min(start,math.max(1,math.floor((#filtered-1)/4)*4+1))
        for i,cell in ipairs(libraryRows) do
            local item=filtered[start+i-1]
            cell.row:SetShown(item~=nil)
            if item then
                cell.title:SetText(item.name)
                if item.art then item.art(cell.icon) else cell.icon:SetTexture(item.icon or 134400) end
            end
        end
        libStatus:SetText(#filtered==0 and "No matching conditions" or ("%d–%d of %d · Click to add"):format(start,math.min(start+3,#filtered),#filtered))
    end
    filter()
    library:SetHeight(240)
    detail=CreateFrame("Frame",nil,panel); detail:SetWidth(body)
    local detailRoot
    local notice=U.Text(panel,"","muted",12,0,body)
    local function Inspect(node,view)
        if detailRoot then detailRoot:Hide() end
        detailRoot=CreateFrame("Frame",nil,detail); detailRoot:SetAllPoints()
        local h=0
        if not node then detailRoot:Hide(); return 0 end
        local path=Copy(selected)
        U.Section(detailRoot,"Selected condition",0,h,body); h=h+30
        local title=U.Text(detailRoot,adapter.label(node),"body",0,h,body)
        title:SetMaxLines(2); h=h+38
        local problem=adapter.problem and adapter.problem(node)
        if problem then U.Text(detailRoot,problem,"muted",0,h,body); h=h+42 end
        local fields=not adapter.isGroup(node) and adapter.fields and adapter.fields(node) or {}
        if adapter.isGroup(node) then
            Label(detailRoot,"Group operator",0,h,body*.39)
            Drop(detailRoot,w,body*.4,h-4,body*.6,MATCH,adapter.mode(node),function(value) Apply(adapter.match,path,value) end)
            h=h+36
            U.Button(detailRoot,"Open group",0,h,body,function()
                groupPath=path;selected=nil;signature=nil;inspectorKey=nil;S.Refresh()
            end)
            h=h+38
        end
        for _,field in ipairs(fields) do
            Label(detailRoot,field.label or field.key,0,h,body*.39)
            if field.choices then
                Drop(detailRoot,w,body*.4,h-4,body*.6,field.choices,field.value,function(v)
                    Apply(adapter.edit,path,field,v)
                end)
            else
                local box=Input(detailRoot,w,body*.4,h-4,body*.6-72,tostring(field.value or ""))
                local function Save() box:ClearFocus(); Apply(adapter.edit,path,field,box:GetText()) end
                U.Button(detailRoot,"Apply",body-66,h-4,66,Save)
                box:SetScript("OnEnterPressed",Save)
                if field.receive then box:SetScript("OnReceiveDrag",function()
                    if not S.reviewPrivacy then
                        local v=field.receive(GetCursorInfo())
                        if v then box:SetText(v); ClearCursor(); Save() end
                    end
                end) end
            end
            h=h+36
        end
        if adapter.move then
            local locations={}
            local function Scan(g,p)
                if Key(p)~=Key(path) and Key(p):sub(1,#Key(path)+1)~=Key(path).."." then
                    locations[#locations+1]={value=Key(p),label=GroupLabel(p),path=p,count=#adapter.children(g)}
                    for i,n in ipairs(adapter.children(g)) do if adapter.isGroup(n) then Scan(n,Path(p,i)) end end
                end
            end
            Scan(view,{})
            Label(detailRoot,"Move to group",0,h,body*.39)
            Drop(detailRoot,w,body*.4,h-4,body*.6,locations,Key(groupPath),function(v)
                for _,option in ipairs(locations) do
                    if option.value==v and v~=Key(groupPath) then
                        if Apply(adapter.move,path,option.path,option.count+1) then groupPath=Copy(option.path);selected=nil;S.Refresh() end
                        break
                    end
                end
            end)
            h=h+36
        end
        if adapter.duplicate then
            U.Button(detailRoot,"Duplicate",0,h,96,function() Apply(adapter.duplicate,path) end)
        end
        U.Button(detailRoot,"Remove condition",adapter.duplicate and 104 or 0,h,134,function()
            local generation=R.Profiles.Generation()
            R.Interact.Confirm("TWICHUI_CENTER_CONDITION_REMOVE","Remove this condition?",function()
                if S.reviewPrivacy or generation~=R.Profiles.Generation() then return end
                local same=Current() and Node(Current(),path)
                if same and (adapter.identity and adapter.identity(same)==adapter.identity(node) or not adapter.identity and adapter.label(same)==adapter.label(node)) then
                    selected=nil; Apply(adapter.remove,path)
                end
            end,{accept="Remove"})
        end)
        return h+37
    end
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
        groupName:SetText(GroupLabel(groupPath).."  ·  "..#adapter.children(group).." conditions")
        up:SetEnabled(#groupPath>0)
        match:SetValue(adapter.mode(group)); match:SetEnabled(alive); all:SetEnabled(alive);any:SetEnabled(alive)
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
        empty:SetShown(#nextEntries==0)
        y=104+math.max(38,list:GetHeight())+10
        local node=selected and Node(view,selected)
        local rev=adapter.revision and adapter.revision() or key
        local k=tostring(rev)..":"..tostring(selected and Key(selected))..":"..tostring(alive)
        if k~=inspectorKey then inspectorKey=k;detail._height=Inspect(node,view) end
        U.Place(detail,panel,12,y,body,math.max(1,detail._height or 0));y=y+(detail._height or 0)
        U.Place(library,panel,12,y,body,240);y=y+246
        notice:SetText(adapter.summary(view) or "")
        U.Place(notice,panel,12,y+4,body);y=y+math.max(36,notice:GetStringHeight()+12)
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
