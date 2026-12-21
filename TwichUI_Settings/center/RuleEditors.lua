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
    return U.Place(C.Dropdown(w.ctx,p,width,choices,value,change,{searchable=true}),p,x,y,width,30)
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
    local list,refresh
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
    local header=U.Section(panel,"When these conditions match",12,10,body)
    local groupName=U.Text(panel,"","body",12,39,body-98)
    local up=U.Button(panel,"Parent group",width-116,33,104,function()
        table.remove(groupPath); selected=nil; signature=nil; inspectorKey=nil; S.Refresh()
    end)
    local match=Drop(panel,w,12,69,body-132,MATCH,"all",function(value) Apply(adapter.match,groupPath,value) end)
    local all=U.Button(panel,"+ ALL",width-120,69,50,function() Apply(adapter.addGroup,groupPath,"all") end)
    local any=U.Button(panel,"+ ANY",width-66,69,54,function() Apply(adapter.addGroup,groupPath,"any") end)
    local empty=U.Text(panel,"No conditions here yet. Choose one from the library.","muted",12,104,body)
    list=C.ReorderList(w.ctx,panel,body,{},function(proposed)
        if not adapter.move then return end
        local from,to=Move(entries,proposed)
        if from and to then
            selected=nil
            Apply(adapter.move,Path(groupPath,from),groupPath,to)
        end
        signature=nil; S.Refresh()
    end,{
        editorWidth=116,
        createEditor=function(cell)
            cell.pick=U.Button(cell,"Edit",0,4,57,function()
                if not Node(Current(),cell.item.path) then return end
                selected=Copy(cell.item.path)
                inspectorKey=nil; signature=nil; S.Refresh()
            end,nil,25)
            cell.open=U.Button(cell,"Open",62,4,53,function()
                groupPath=Copy(cell.item.path);selected=nil;signature=nil;inspectorKey=nil;S.Refresh()
            end,nil,25)
        end,
        bindEditor=function(cell,item)
            cell.item=item
            cell.pick:SetLabel(selected and Key(item.path)==Key(selected) and "Editing" or "Edit")
            cell.open:SetShown(item.group)
        end,
    })
    U.Place(list,panel,12,104,body)
    local library=CreateFrame("Frame",nil,panel); library:SetWidth(body)
    U.Section(library,"Condition library",0,0,body)
    local catalogue=adapter.library()
    local searchText=""
    local filtered={}
    local start=1
    local libraryRows={}
    local libStatus=U.Text(library,"","muted",0,132,body-132)
    local filter
    Input(library,w,0,27,body-142,""):SetScript("OnTextChanged",function(self)
        searchText=self:GetText():lower(); start=1
        if filter then filter() end
    end)
    U.Button(library,"Previous",body-130,27,66,function() start=math.max(1,start-3); filter() end)
    U.Button(library,"Next",body-60,27,60,function() start=start+3; filter() end)
    for i=1,3 do
        local row=U.Card(library,(i-1)*(body/3),65,body/3-5,62,function()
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
        local icon=row:CreateTexture(nil,"ARTWORK"); U.Place(icon,row,8,17,28,28)
        local title=U.Text(row,"","body",42,8,body/3-53); title:SetMaxLines(2)
        local category=U.Text(row,"","muted",42,42,body/3-53); category:SetMaxLines(1)
        libraryRows[i]={row=row,icon=icon,title=title,category=category}
    end
    filter=function()
        filtered={}
        for _,item in ipairs(catalogue) do
            if (item.name.." "..(item.category or "").." "..(item.blurb or "")):lower():find(searchText,1,true) then filtered[#filtered+1]=item end
        end
        start=math.min(start,math.max(1,math.floor((#filtered-1)/3)*3+1))
        for i,cell in ipairs(libraryRows) do
            local item=filtered[start+i-1]
            cell.row:SetShown(item~=nil)
            if item then
                cell.title:SetText(item.name); cell.category:SetText(item.category or "Condition")
                if item.art then item.art(cell.icon) else cell.icon:SetTexture(item.icon or 134400) end
            end
        end
        libStatus:SetText(#filtered==0 and "No matching conditions" or ("%d–%d of %d · Click to add"):format(start,math.min(start+2,#filtered),#filtered))
    end
    filter()
    library:SetHeight(151)
    local detail=CreateFrame("Frame",nil,panel); detail:SetWidth(body)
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
            nextEntries[i]={id=Key(path),path=path,label=label,icon=icon,group=adapter.isGroup(node),disabled=not alive or not adapter.move}
            parts[i]=Key(path)..label
        end
        local key=table.concat(parts,"|")..tostring(alive)..tostring(selected and Key(selected))
        if key~=signature then signature=key;entries=nextEntries;list:SetEntries(entries) end
        empty:SetShown(#nextEntries==0)
        y=104+math.max(38,list:GetHeight())+10
        U.Place(library,panel,12,y,body,151); y=y+157
        local node=selected and Node(view,selected)
        local rev=adapter.revision and adapter.revision() or key
        local k=tostring(rev)..":"..tostring(selected and Key(selected))..":"..tostring(alive)
        if k~=inspectorKey then inspectorKey=k;detail._height=Inspect(node,view) end
        U.Place(detail,panel,12,y,body,math.max(1,detail._height or 0));y=y+(detail._height or 0)
        notice:SetText(adapter.summary(view) or "")
        U.Place(notice,panel,12,y+4,body);y=y+math.max(36,notice:GetStringHeight()+12)
        height=y+8;panel:SetHeight(height)
        return height
    end
    function panel:RefreshTree() return refresh() end
    function panel:RevealLibrary() S.Reveal(library);return true end
    function panel:CurrentHeight() return height end
    function panel:ReviewDrag()
        if #list:GetEntries()<2 or not adapter.move then return false end
        S.Reveal(list.rows[1]); if not list:BeginDrag(1) then return false end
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

function E.loot(parent,width,w)
    local LR,Ru=R.LootRolls,R.LootRules
    local selected,profile,tree
    local sample={id="review-loot",name="Example · greed on uncommon gear",enabled=false,action="greed",display="expanded",match="all",delay=3,result=true,
        conditions={{type="quality",op="is",value=2},{type="class",value="equipment"}}}
    sample.summary=Ru.Summary(sample)
    local function Get() if S.reviewPrivacy then return sample end;return selected and LR.Rule(selected) end
    local function Apply(method,...)
        if not S.reviewPrivacy and selected then return method(selected,...) end
    end
    local function Do(method,...) Show(Apply(method,...));S.Refresh() end
    local picker=RuleSelect(parent,w,width-246,function() return S.reviewPrivacy and {sample} or LR.List() end,function(id) selected=id;S.Refresh() end)
    local templates={{value="new",label="New rule…"}}
    for _,template in ipairs(LR.TEMPLATES) do templates[#templates+1]={value=template.key,label=template.label} end
    local create
    create=Drop(parent,w,width-238,0,238,templates,"new",function(kind)
        if kind~="new" and not S.reviewPrivacy then
            local ok,id=LR.Create(kind);Show(ok,id);if ok then selected=id;S.Refresh() end
        end
        create:SetValue("new")
    end)
    local name=Input(parent,w,0,40,width-96,"")
    U.Button(parent,"Save name",width-90,40,90,function() Do(LR.SetName,name:GetText()) end)
    local action=Drop(parent,w,0,80,width/2-5,MapChoices({"none","need","greed","pass"},Ru.ACTION_LABEL),"none",function(v) Do(LR.SetAction,v) end)
    local display=Drop(parent,w,width/2+5,80,width/2-5,MapChoices({"none","expanded","collapsed"},Ru.DISPLAY_LABEL),"none",function(v) Do(LR.SetDisplay,v) end)
    local enabled=U.Place(C.Check(w.ctx,parent,"Enabled",false,function(v) Do(LR.SetEnabled,v) end,true,{externalState=true}),parent,0,118,104,30)
    U.Button(parent,"Move earlier",110,118,105,function() Do(LR.Move,-1) end)
    U.Button(parent,"Move later",221,118,92,function() Do(LR.Move,1) end)
    U.Button(parent,"Copy",319,118,65,function()
        local ok,id=Apply(LR.Duplicate);Show(ok,id);if ok then selected=id;S.Refresh() end
    end)
    U.Button(parent,"Remove",390,118,76,function()
        local id,generation=selected,R.Profiles.Generation()
        if id then R.Interact.Confirm("TWICHUI_CENTER_LOOT_RULE_DELETE","Remove this loot rule?",function()
            if generation==R.Profiles.Generation() and id==selected then Do(LR.Delete) end
        end,{accept="Remove"}) end
    end)
    local result=U.Text(parent,"","body",0,156,width)
    U.Button(parent,"Test sample item",0,198,138,function()
        local v=Get()
        if v then
            local status=Ru.EvalRule(v,{quality=2,classID=4,subClassID=1,equipLoc="INVTYPE_CHEST",equippable=true,bindType=2,context={instanceType="party"}},{allowUpgrade=false})
            result:SetText("Sample uncommon cloth chest · "..tostring(status))
        end
    end)
    local delay=Input(parent,w,150,198,62,"")
    U.Button(parent,"Save delay (s)",218,198,112,function() Do(LR.SetDelay,tonumber(delay:GetText())) end)
    local showResult=U.Place(C.Check(w.ctx,parent,"Show result",true,function(v) Do(LR.SetShowResult,v) end,true,{externalState=true}),parent,338,198,width-338,30)
    local function Fields(c)
        local choices=({quality=QualityNames(),class=Ru.CLASS_CHOICES,armor=Ru.ARMOR_CHOICES,equip=Ru.EQUIP_CHOICES,family=Ru.FAMILY_CHOICES,
            bind=Ru.BIND_CHOICES,context=Ru.CONTEXT_CHOICES,equippable={{true,"Can equip"},{false,"Cannot equip"}},upgrade={{true,"Potential upgrade"},{false,"Not an upgrade"}}})[c.type]
        local out={Field("negate","Negate",c.negate==true,{{false,"Matches"},{true,"Does not match"}})}
        if choices then out[#out+1]=Field("value","Value",c.value,choices) end
        if c.type=="quality" then out[#out+1]=Field("op","Comparison",c.op,Ru.QUALITY_OPS) end
        if c.type=="recipe" then out[#out+1]=Field("mode","Recipe",c.mode,Ru.RECIPE_CHOICES) end
        if c.type=="item" then
            local f=Field("id","Item ID or link",c.id)
            f.receive=function(kind,id) if kind=="item" then return tostring(id) end end
            out[#out+1]=f
        end
        return out
    end
    tree=E.Tree(parent,width,w,{
        view=Get,id=function(v) return v.id end,children=function(v) return v.conditions or {} end,isGroup=function(v) return v.conditions~=nil end,mode=function(v) return v.match end,
        label=function(v)
            if v.conditions then return (v.match=="any" and "ANY" or "ALL").." · "..#v.conditions.." conditions" end
            local t=Ru.TYPES[v.type]
            if not t or Ru.CheckCondition(v) then return t and t.label or "Unsupported condition" end
            return (v.negate and "Not: " or "")..t.phrase(v)
        end,
        problem=function(v) return not v.conditions and Ru.CheckCondition(v) or nil end,
        summary=function(v) return v.summary end,revision=LR.Rev,fields=Fields,
        library=function()
            local out={}
            for _,kind in ipairs(Ru.ORDER) do local t=Ru.TYPES[kind];out[#out+1]={name=t.label,key=kind,category="Item rule",icon=134400} end
            return out
        end,
        match=function(path,v) return Apply(LR.SetMatch,v,path) end,
        add=function(path,item) return Apply(LR.AddCondition,item.key,path) end,
        addGroup=function(path,v) return Apply(LR.AddGroup,path,v) end,
        remove=function(path) return Apply(LR.RemoveCondition,path) end,
        edit=function(path,f,v)
            if f.key=="id" then
                v=R.Reminders.ParseItem(v)
                if not v then return false,"Enter a valid item." end
                local itemName=GetItemInfo and GetItemInfo(v)
                return Apply(LR.SetCondition,path,{id=v,name=itemName or ""})
            end
            return Apply(LR.SetCondition,path,{[f.key]=v})
        end,
    })
    U.Place(tree,parent,0,240,width)
    local last
    U.OnRefresh(parent,function()
        local generation=R.Profiles and R.Profiles.Generation()
        if generation~=profile then profile=generation;selected=nil;last=nil end
        local v=Get()
        if S.reviewPrivacy then selected=sample.id
        elseif not v then local rows=LR.List();selected=rows[1] and rows[1].id;v=Get() end
        picker:Refresh();picker:SetValue(selected)
        if v then
            if last~=selected then name:SetText(v.name);delay:SetText(tostring(v.delay));last=selected end
            action:SetValue(v.action);display:SetValue(v.display);enabled:SetValue(v.enabled);showResult:SetValue(v.result)
            result:SetText(type(v.incomplete)=="string" and v.incomplete or v.summary or "")
        else
            name:SetText("");result:SetText("Create a roll rule to begin.")
        end
        parent:SetHeight(240+tree:RefreshTree())
    end)
    w.review.ruleLibrary=function() return tree:RevealLibrary() end
    return 240
end

function E.junk(parent,width,w)
    local JS,T=R.JunkSession,R.WorkshopLauncher.JunkTree
    local tree,selected,profile,owned
    local sample={type="group",match="all",children={
        {type="kind",value="gear"},
        {type="quality",min=0,max=1},
        {type="group",match="any",children={{type="vendor",value=true},{type="upgrade",value=false}}},
    }}
    local function Read()
        local out={}
        for _,v in ipairs(JS.Rows()) do out[#out+1]={id=v.index,name=v.name} end
        return out
    end
    local function Open(id)
        if JS.Active() and not owned then R.Print("Finish the open junk rule designer first.");return end
        local function Begin()
            if owned then JS.Cancel() end
            if id then owned=JS.Begin(id) else owned=JS.BeginNew() end
            selected=id;S.Refresh()
        end
        if owned and JS.Active() and JS.Dirty() then
            R.Interact.Confirm("TWICHUI_CENTER_JUNK_DRAFT","Discard the unsaved junk rule edits?",Begin,{accept="Discard"})
        else Begin() end
    end
    local picker=RuleSelect(parent,w,width-114,Read,Open)
    U.Button(parent,"New rule",width-106,0,106,function() Open(nil) end,"primary")
    local name=Input(parent,w,0,40,width-96,"")
    U.Button(parent,"Set name",width-90,40,90,function()
        if not S.reviewPrivacy and owned and JS.Active() then Show(JS.SetName(name:GetText()));S.Refresh() end
    end)
    local function Do(method,...)
        if S.reviewPrivacy or not owned or not JS.Active() then return end
        Show(method(...));S.Refresh()
    end
    local enabled=U.Place(C.Check(w.ctx,parent,"Enabled",false,function(v) Do(JS.SetOn,v) end,true,{externalState=true}),parent,0,80,110,30)
    U.Button(parent,"Undo",116,80,62,function() Do(JS.Undo) end)
    U.Button(parent,"Redo",184,80,62,function() Do(JS.Redo) end)
    U.Button(parent,"Save rule",252,80,95,function()
        if not S.reviewPrivacy and owned and JS.Active() then
            local ok,why=JS.Save();Show(ok,why);if ok then selected=JS.Index() end;S.Refresh()
        end
    end,"primary")
    U.Button(parent,"Copy draft",353,80,96,function() Do(JS.BeginCopy);selected=nil;S.Refresh() end)
    local status=U.Text(parent,"","body",0,118,width)
    local function Node(path)
        local n=JS.Tree()
        for _,i in ipairs(path) do n=n and n.children and n.children[i] end
        return n
    end
    local kinds={{"kind","Item type"},{"quality","Quality"},{"armor","Armor type"},{"vendor","Vendor recommendation"},{"wearable","Can equip"},
        {"upgrade","Upgrade"},{"classReagent","Class reagent"},{"profession","Profession"},{"unlearnedRecipe","Unlearned recipe"},
        {"professionMaterial","Profession material"},{"tool","Tool"},{"camping","Camping gear"},{"mageScroll","Mage scroll"}}
    local function Fields(n)
        if n.type=="quality" then return {Field("min","Minimum quality",n.min,QualityNames()),Field("max","Maximum quality",n.max,QualityNames())} end
        if n.type=="armor" then return {Field("value","Armor",n.value,{{"cloth","Cloth"},{"leather","Leather"},{"mail","Mail"},{"plate","Plate"},{"shield","Shield"},{"other","Other"}})} end
        if n.type=="kind" then return {Field("value","Type",n.value,{{"gear","Gear"},{"materials","Materials"},{"recipes","Recipes"},{"consumables","Consumables"},{"other","Other"},{"fish","Fish"},{"meat","Meat"}})} end
        if type(n.value)=="boolean" then return {Field("value","Matches",n.value,{{true,"Yes"},{false,"No"}})} end
        return {}
    end
    tree=E.Tree(parent,width,w,{
        view=function() return S.reviewPrivacy and sample or owned and JS.Tree() end,
        id=function(v) return v==sample and "review-sample" or tostring(JS.Index())..":"..tostring(JS.IsNew()) end,
        children=function(v) return v.children or {} end,isGroup=function(v) return v.type=="group" end,mode=function(v) return v.match end,
        label=function(v) return v.type=="group" and ((v.match=="all" and "ALL" or "ANY").." · "..#v.children.." conditions") or T.Phrase(v) end,
        identity=function(v) return v end,summary=function(v) return T.Summary(v) end,revision=JS.Revision,fields=Fields,
        library=function()
            local out={}
            for _,row in ipairs(kinds) do out[#out+1]={key=row[1],name=row[2],category="Item rule",icon=134400} end
            return out
        end,
        match=function(path,v) return JS.SetMatch(Node(path),v) end,
        add=function(path,item) return JS.Add(item.key,Node(path)) end,
        addGroup=function(path,v) return JS.Add(v,Node(path)) end,
        remove=function(path) return JS.Remove(Node(path)) end,
        duplicate=function(path) return JS.Duplicate(Node(path)) end,
        move=function(path,dest,pos)
            local from={unpack(path,1,#path-1)}
            if Key(from)==Key(dest) and path[#path]<pos then pos=pos+1 end
            return JS.Move(Node(path),Node(dest),pos)
        end,
        edit=function(path,field,v) return JS.Set(Node(path),field.key,v) end,
    })
    U.Place(tree,parent,0,165,width)
    local last
    U.OnRefresh(parent,function()
        local gen=R.Profiles and R.Profiles.Generation()
        if profile~=gen then
            if owned then JS.Cancel() end
            profile=gen;owned=nil;last=nil;selected=nil
        end
        if not JS.Active() and not S.reviewPrivacy then
            local rows=Read();selected=rows[1] and rows[1].id
            if selected then owned=JS.Begin(selected) end
        end
        picker:Refresh();picker:SetValue(selected)
        if owned and JS.Active() then
            local id=tostring(JS.Index())..tostring(JS.IsNew())
            if id~=last then name:SetText(JS.Name() or "");last=id end
            enabled:SetValue(JS.On())
            local probs=JS.Problems()
            status:SetText(probs[1] and probs[1].text or (JS.Dirty() and "Unsaved changes" or "Ready"))
        else status:SetText(S.reviewPrivacy and "Sample junk rule · Review only" or (JS.Active() and "Finish the open rule designer first." or "Create a rule to begin.")) end
        parent:SetHeight(165+tree:RefreshTree())
    end)
    w:HookScript("OnHide",function()
        if owned then JS.Cancel();owned=nil;selected=nil;last=nil end
    end)
    w.review.drag=function() return tree:ReviewDrag() end
    w.review.dragClear=function() return tree:ClearDrag() end
    w.review.ruleLibrary=function() return tree:RevealLibrary() end
    function w:ReorderReviewDetails() return tree:DragDetails() end
    return 165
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
