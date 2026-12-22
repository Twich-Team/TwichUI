-- Collection workspaces for saved loot rules and transactional junk marking drafts.
local R=TwichUI
local S,K,C=R.SettingsCenter,R.SettingsKit,R.DesignComponents
local U,E=S.Components,S.Components.RuleEditors
local function Key(path) return table.concat(path,".") end
local icons={
    group="INV_Misc_Note_01",quality="INV_Misc_Gem_Emerald_02",class="INV_Chest_Cloth_21",
    kind="INV_Misc_Bag_10",armor="INV_Chest_Plate01",equip="INV_Sword_04",family="INV_Misc_Box_01",
    bind="INV_Misc_Key_03",context="INV_Misc_Map_01",equippable="INV_Chest_Cloth_08",
    wearable="INV_Chest_Cloth_08",upgrade="INV_Jewelry_Ring_03",item="INV_Misc_Bag_08",
    recipe="INV_Scroll_03",unlearnedRecipe="INV_Scroll_03",vendor="INV_Misc_Coin_01",
    classReagent="INV_Misc_Dust_02",profession="Trade_BlackSmithing",professionMaterial="INV_Ingot_03",
    tool="INV_Hammer_20",camping="INV_Misc_Campfire",mageScroll="INV_Scroll_05",
}
local function ConditionIcon(kind) return "Interface\\Icons\\"..(icons[kind] or "INV_Misc_Note_01") end
local lootSampleFacts={quality=2,classID=4,subClassID=1,equipLoc="INVTYPE_CHEST",equippable=true,bindType=2,context={instanceType="party"}}
local junkSampleFacts={kind="gear",quality=0,vendor=true,wearable=true,upgrade=false}
local function LootVerdict(v)
    if v==true or v==R.LootRules.MATCH then return "success" end
    if v==false or v==R.LootRules.NO then return "error" end
    return "unknown"
end
local function JunkVerdict(v) return v==nil and "unknown" or v and "success" or "error" end


local function Options(rows)
    local out={}
    for _,row in ipairs(rows) do out[#out+1]={value=row[1],label=row[2]} end
    return out
end
local function Drop(p,w,x,y,width,choices,value,change,emptyLabel)
    return U.Place(C.Dropdown(w.ctx,p,width,choices,value,change,{searchable=true,emptyLabel=emptyLabel or "Choose…"}),p,x,y,width,30)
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

local function QualityNames()
    local out={}
    for i=0,5 do out[#out+1]={i,R.LootRules.QualityName(i)} end
    return out
end
local function Field(key,label,value,choices)
    return {key=key,label=label,value=value,choices=choices and Options(choices) or nil}
end
local function MapChoices(order,names)
    local out={}
    for _,key in ipairs(order) do out[#out+1]={key,names[key]} end
    return Options(out)
end


local function LootTree(parent,width,w,Get,Apply)
    local LR,Ru=R.LootRolls,R.LootRules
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
    local tree=E.Tree(parent,width,w,{
        view=Get,id=function(v) return v.id end,children=function(v) return v.conditions or {} end,isGroup=function(v) return v.conditions~=nil end,mode=function(v) return v.match end,
        label=function(v)
            if v.conditions then return (v.match=="any" and "ANY" or "ALL").." · "..#v.conditions.." conditions" end
            local t=Ru.TYPES[v.type]
            if not t or Ru.CheckCondition(v) then return t and t.label or "Unsupported condition" end
            return (v.negate and "Not: " or "")..t.phrase(v)
        end,
        problem=function(v) return not v.conditions and Ru.CheckCondition(v) or nil end,
        summary=function(v) return v.summary end,revision=LR.Rev,fields=Fields,
        icon=function(v) return ConditionIcon(v.conditions and "group" or v.type) end,
        verdict=function(v) return LootVerdict(Ru.EvalCondition(v,lootSampleFacts,{allowUpgrade=LR.Get("autoUpgrade")})) end,
        library=function()
            local out={}
            for _,kind in ipairs(Ru.ORDER) do local t=Ru.TYPES[kind];out[#out+1]={name=t.label,key=kind,category="Item rule",icon=ConditionIcon(kind)} end
            return out
        end,
        match=function(path,v) return Apply(LR.SetMatch,v,path) end,
        add=function(path,item) return Apply(LR.AddCondition,item.key,path) end,
        addGroup=function(path,v) return Apply(LR.AddGroup,path,v) end,
        move=function(path,dest,pos) return Apply(LR.MoveCondition,path,dest,pos) end,
        writable=function() return not S.reviewPrivacy end,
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
    return tree
end
local function JunkTree(parent,width,w,JS,T,Get)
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
    local tree=E.Tree(parent,width,w,{
        view=Get,
        id=function(v) return S.reviewPrivacy and "review-sample" or tostring(JS.Index())..":"..tostring(JS.IsNew()) end,
        children=function(v) return v.children or {} end,isGroup=function(v) return v.type=="group" end,mode=function(v) return v.match end,
        label=function(v) return v.type=="group" and ((v.match=="all" and "ALL" or "ANY").." · "..#v.children.." conditions") or T.Phrase(v) end,
        identity=function(v) return v end,summary=function(v) return T.Summary(v) end,revision=JS.Revision,fields=Fields,
        icon=function(v) return ConditionIcon(v.type) end,
        verdict=function(v) return JunkVerdict(T.Eval(v,junkSampleFacts)) end,
        writable=function() return JS.Active() end,
        library=function()
            local out={}
            for _,row in ipairs(kinds) do out[#out+1]={key=row[1],name=row[2],category="Item rule",icon=ConditionIcon(row[1])} end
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
    return tree
end

local function Generation() return R.Profiles.Generation() end
local function Writable(profile) return not S.reviewPrivacy and profile==Generation() end
local function RulesFor(section) return function(row) return row.section and row.section:GetName()==section end end

-- The list uses real priority order. Filtering disables reordering since
-- moving in a partial sequence cannot specify the saved priority.
local function Shelf(parent,width,w,read,choose,toggle,move)
    local search=Input(parent,w,0,0,width,"")
    local list,entries,key,modelKey
    local scroll,content=C.Scroll(w.ctx,parent)
    U.Place(scroll,parent,0,42,width-16,450);content:SetWidth(width-16)
    list=C.ReorderList(w.ctx,content,width-16,{},function(proposed)
        if move and search:GetText()=="" and not S.reviewPrivacy and modelKey==read(true) then
            for i,item in ipairs(proposed) do
                if item.id~=entries[i].id then
                    -- Apply a single absolute move, identified by the moved row.
                    for from,old in ipairs(entries) do
                        for to,now in ipairs(proposed) do
                            if old.id==now.id and from~=to then
                                local ids={};for n,r in ipairs(entries) do ids[n]=r.id end
                                table.insert(ids,to,table.remove(ids,from))
                                local same=true;for n,id in ipairs(ids) do if id~=proposed[n].id then same=false;break end end
                                if same then Show(move(old.id,to-from));key=nil;S.Refresh();return end
                            end
                        end
                    end
                    break
                end
            end
        end
        key=nil;S.Refresh()
    end,{editorWidth=30,hideReorder=not move,onSelect=function(item) choose(item.id) end,createEditor=function(cell)
        cell.on=U.Place(C.Check(w.ctx,cell,"",false,function(v) toggle(cell.item.id,v) end,true,{externalState=true,compact=true,width=26,height=22}),cell,0,5,26,22)
    end,bindEditor=function(cell,item)
        cell.item=item;cell.on:SetValue(item.on);cell.on:SetEnabled(not S.reviewPrivacy)
        local icon=cell:GetParent().icon
        if not (item.artwork and R.Artwork and R.Artwork.Draw(icon,item.artwork,24)) then
            icon:SetTexture(item.icon);icon:SetTexCoord(0,1,0,1);icon:SetSize(24,24)
        end
    end})
    U.Place(list,content,0,0,width-16)
    local empty=U.Text(content,"No rules found. Create a rule or change your search.","muted",4,3,width-26)
    local function Refresh(selected)
        local rows=read();local needle=search:GetText():lower()
        local nextKey=read(true)..":"..needle..":"..tostring(selected)..":"..tostring(S.reviewPrivacy)
        if nextKey==key then return end
        key=nextKey;modelKey=read(true);entries={}
        for _,r in ipairs(rows) do
            if r.name:lower():find(needle,1,true) then
                entries[#entries+1]={id=r.id,label=r.name,on=r.on,icon=r.icon,artwork=r.artwork,selected=selected==r.id,enabled=r.on,
                    disabled=not move or needle~=""}
            end
        end
        -- Keep a model fingerprint for drag validation independent of selection.
        list:SetEntries(entries);empty:SetShown(#entries==0)
        content:SetHeight(math.max(64,list:GetHeight()));scroll:RequestLayout()
    end
    local last
    search:SetScript("OnTextChanged",function() key=nil;Refresh(last) end)
    function parent:RefreshShelf(id) last=id;Refresh(id) end
    function parent:ReviewDrag()
        if #list:GetEntries()<2 or not move then return false end
        return list:BeginDrag(1) and list:MoveDrag(2,true)
    end
    function parent:ClearDrag() list:EndDrag(false);return true end
    function parent:DragDetails() return list:ReviewDetails() end
    return parent
end

local function Fingerprint(rows)
    local out={}
    for i,r in ipairs(rows) do out[i]=tostring(r.id).."|"..r.name.."|"..tostring(r.on).."|"..tostring(r.artwork and r.artwork.id).."|"..tostring(r.icon) end
    return tostring(Generation())..table.concat(out,";")
end

local function Art(parent,width,w,get,apply)
    return U.Button(parent,"Choose icon",0,0,width,function()
        local r=get()
        if not r or S.reviewPrivacy or not R.SettingsArtworkPicker then return end
        local gen,id=Generation(),r.id
        R.SettingsArtworkPicker.Open(w,{key=id,selection=r.artwork,subtitle="Choose an icon for this rule.",
            automatic={label="Use automatic icon",name="Automatic rule icon",Draw=function(tex,size) R.Icons.Apply(tex,w.page=="lootRules" and "lootRolls" or "vendors",size) end},
            IsCurrent=function() local v=get();return Writable(gen) and w:IsVisible() and v and v.id==id end,
            OnApply=function(ref) local v=get();if Writable(gen) and w:IsVisible() and v and v.id==id then
                local ok,why=apply(ref);S.Refresh();return ok,why
            end;return false,"The rule has changed." end})
    end)
end


-- The rule shelf stays visible while the selected rule independently scrolls.
local WORKSPACE_HEIGHT=574
local function RulePane(parent,w,x,width)
    local scroll,panel=C.Scroll(w.ctx,parent)
    U.Place(scroll,parent,x,0,width-16,WORKSPACE_HEIGHT)
    panel:SetWidth(width-16)
    function panel:Fit(height)
        self:SetHeight(math.max(height,WORKSPACE_HEIGHT))
        scroll:RequestLayout()
    end
    function panel:Reveal(frame)
        scroll:RefreshLayout()
        local top,target=self:GetTop(),frame:GetTop()
        if top and target then
            local pos=scroll:GetVerticalScroll()
            local y=top-target
            if y<pos or y+frame:GetHeight()>pos+scroll:GetHeight() then
                scroll:SetVerticalScroll(math.max(0,math.min(self:GetHeight()-scroll:GetHeight(),y-8)))
            end
        end
    end
    function panel:Reset() scroll:SetVerticalScroll(0) end
    return panel,width-16
end

local function LootPanel(parent,width,w)
    local LR,Ru=R.LootRolls,R.LootRules
    local selected,profile,refresh
    local sample={id="review-loot",name="Greed on uncommon equipment",enabled=false,action="greed",display="expanded",match="all",delay=3,result=true,
        conditions={{type="quality",op="is",value=2},{type="group",match="any",conditions={{type="class",value="equipment"},{type="quality",op="is",value=3}}}}}
    sample.summary=Ru.Summary(sample)
    local sample2={id="review-loot-2",name="Pass on known recipes",enabled=false,action="pass",display="none",match="all",delay=3,result=true,conditions={{type="recipe",mode="known"}}}
    sample2.summary=Ru.Summary(sample2)
    local function Get() if S.reviewPrivacy then return selected==sample2.id and sample2 or sample end;return selected and LR.Rule(selected) end
    local function Apply(method,...)
        if Writable(profile) and selected and LR.Rule(selected) then return method(selected,...) end
        return false
    end
    local function Do(method,...) Show(Apply(method,...));S.Refresh() end
    local function Read(fingerprint)
        local rows={}
        for _,r in ipairs(S.reviewPrivacy and {sample,sample2} or LR.List()) do
            local icon=({need="lootNeed",greed="lootGreed",pass="lootPass"})[r.action] or "lootRolls"
            rows[#rows+1]={id=r.id,name=r.name,on=r.enabled,icon=R.Icons.Path(icon,24),artwork=r.artwork}
        end
        return fingerprint and Fingerprint(rows) or rows
    end
    local shelfWidth=math.min(352,math.max(244,math.floor(width*.42)))
    local body=width-shelfWidth-16
    local shelf=C.Frame(w.ctx,"Frame",parent);U.Place(shelf,parent,0,48,shelfWidth,500)
    U.Section(parent,"Rule priority",0,5,shelfWidth)
    local templates={}
    for _,t in ipairs(LR.TEMPLATES) do templates[#templates+1]={value=t.key,label=t.label} end
    local creator
    creator=Drop(parent,w,0,24,shelfWidth,templates,nil,function(kind)
        if Writable(profile) then local ok,id=LR.Create(kind);Show(ok,id);if ok then selected=id end;S.Refresh() end
        creator:SetValue(nil)
    end,"New loot rule")
    shelf:ClearAllPoints();U.Place(shelf,parent,0,64,shelfWidth,500)
    Shelf(shelf,shelfWidth,w,Read,function(id) selected=id;S.Refresh() end,function(id,on)
        if Writable(profile) then Show(LR.SetEnabled(id,on));S.Refresh() end
    end,function(id,delta)
        if not Writable(profile) then return false end
        local rule=LR.Rule(id)
        return rule and LR.MoveTo(id,rule.index+delta)
    end)
    local panel;panel,body=RulePane(parent,w,shelfWidth+16,body)
    local title=U.Section(panel,"Selected rule",0,0,body)
    local name=Input(panel,w,0,32,body-80,"")
    U.Button(panel,"Rename",body-76,32,76,function() Do(LR.SetName,name:GetText()) end)
    name:SetScript("OnEnterPressed",function(self) self:ClearFocus();Do(LR.SetName,self:GetText()) end)
    Label(panel,"Automatic choice",0,72,body/2-4);Label(panel,"Card presentation",body/2+4,72,body/2-4)
    local action=Drop(panel,w,0,92,body/2-4,MapChoices({"none","need","greed","pass"},Ru.ACTION_LABEL),"none",function(v) Do(LR.SetAction,v) end)
    local display=Drop(panel,w,body/2+4,92,body/2-4,MapChoices({"none","expanded","collapsed"},Ru.DISPLAY_LABEL),"none",function(v) Do(LR.SetDisplay,v) end)
    local delay=Input(panel,w,0,132,48,"")
    U.Button(panel,"Set delay",54,132,80,function() Do(LR.SetDelay,tonumber(delay:GetText())) end)
    local resultFlag=U.Place(C.Check(w.ctx,panel,"Show result",true,function(v) Do(LR.SetShowResult,v) end,true,{externalState=true}),panel,142,132,body-142,30)
    local third=math.floor((body-12)/3)
    local art=Art(panel,third,w,Get,function(ref) return Apply(LR.SetArtwork,ref) end);U.Place(art,panel,0,172,third)
    U.Button(panel,"Duplicate",third+6,172,third,function()
        local ok,id=Apply(LR.Duplicate);Show(ok,id);if ok then selected=id;S.Refresh() end
    end)
    U.Button(panel,"Remove",2*(third+6),172,third,function()
        local gen,id=profile,selected
        U.Confirm(w,"Remove this loot rule?",function()
            if Writable(gen) and selected==id then Do(LR.Delete) end
        end,{accept="Remove"})
    end)
    local status=U.Text(panel,"","muted",0,212,body);status:SetMaxLines(1)
    local result=U.Place(C.Status(w.ctx,panel,"unknown"),panel,0,241,body,24)
    result:EnableMouse(true)
    R.Interact.Tip(result,"Example evaluation","Synthetic uncommon cloth chest. Rule enablement is ignored; unknown conditions cannot make a roll.")
    local tree=LootTree(panel,body,w,Get,Apply)
    U.Place(tree,panel,0,277,body)
    local last
    refresh=function()
        if profile~=Generation() then profile=Generation();selected=nil;last=nil end
        if S.reviewPrivacy then selected=selected or sample.id
        elseif not Get() then local r=LR.List()[1];selected=r and r.id end
        local r=Get()
        w.currentLootRule=r
        shelf:RefreshShelf(selected)
        panel:SetShown(r~=nil)
        if r then
            if last~=selected then name:SetText(r.name or "");delay:SetText(tostring(r.delay or 0));last=selected;panel:Reset() end
            title:SetText("Rule details · saved")
            action:SetValue(r.action);display:SetValue(r.display);resultFlag:SetValue(r.result)
            status:SetText(r.incomplete or "Example · uncommon cloth chest")
            result:SetStatus(LootVerdict(Ru.EvalRule(r,lootSampleFacts,{allowUpgrade=LR.Get("autoUpgrade")})))
        end
        local h=277+tree:RefreshTree()
        panel:Fit(h);parent:SetHeight(WORKSPACE_HEIGHT)
    end
    U.OnRefresh(parent,refresh);refresh()
    w.review.drag=function() return shelf:ReviewDrag() end
    w.review.dragClear=function() return shelf:ClearDrag() end
    function w:ReorderReviewDetails() return shelf:DragDetails() end
    w.review.ruleLibrary=function() return tree:RevealLibrary() end
    w.review.selectedCondition=function(index) return tree:RevealCondition(index) end
    return parent:GetHeight()
end

local function BagChoices()
    local rows={}
    if not S.reviewPrivacy then
        for _,e in ipairs(R.WorkshopJunkSettings.Entries("bags","")) do
            rows[#rows+1]={value=tostring(e.id),label=e.name,icon=e.icon}
        end
    end
    return rows
end

local function JunkPanel(parent,width,w)
    local JS,L=R.JunkSession,R.WorkshopLauncher
    local T=L.JunkTree
    local profile,owned,selected,last,name,lastTest,surveying
    local function CancelSurvey()
        if surveying and R.Workshop and R.Workshop.Junk then R.Workshop.Junk.CancelSurvey();surveying=nil end
    end
    local sample={type="group",match="all",children={{type="kind",value="gear"},{type="quality",min=0,max=1},
        {type="group",match="any",children={{type="vendor",value=true},{type="upgrade",value=false}}}}}
    local function Get() return S.reviewPrivacy and sample or owned and JS.Tree() end
    local function CanEdit() return Writable(profile) and owned and JS.Active() end
    local function Do(fn,...)
        if CanEdit() then Show(fn(...));S.Refresh() end
    end
    local function Read(fingerprint)
        local rows={}
        local saved=not S.reviewPrivacy and L.JunkRules()
        local kindIcons={gear="armor",materials="professionMaterial",recipes="recipe",consumables="kind"}
        for _,r in ipairs(S.reviewPrivacy and {{index=1,name="Poor-quality gear",on=false,kind="armor"},{index=2,name="Vendor materials",on=false,kind="professionMaterial"}} or JS.Rows()) do
            local rule=saved and saved[r.index]
            local kind=r.kind or rule and kindIcons[rule.kind] or "vendor"
            if rule and rule.free and rule.tree then
                local first=rule.tree.children and rule.tree.children[1]
                if first then kind=first.type=="kind" and (kindIcons[first.value] or "kind") or first.type end
            end
            rows[#rows+1]={id=r.index,name=r.name,on=r.on,icon=ConditionIcon(kind),artwork=r.artwork}
        end
        return fingerprint and Fingerprint(rows) or rows
    end
    local function Open(id,template)
        if S.reviewPrivacy or id and owned and JS.Active() and not JS.IsNew() and id==selected then return end
        if not Writable(profile) then return end
        if JS.Active() and not owned then R.Print("Finish the open junk rule designer first.");return end
        local gen=profile
        local function Begin()
            if not Writable(gen) then return end
            if owned then JS.Cancel() end
            if id then owned=JS.Begin(id)
            else owned=JS.BeginNew();if owned and template then Show(JS.Template(template)) end end
            selected=id;last=nil;S.Refresh()
        end
        if owned and JS.Active() and (JS.Dirty() or JS.IsNew() or name and name:GetText()~=JS.Name()) then
            U.Confirm(w,"Discard the unsaved junk rule edits?",Begin,{accept="Discard"})
        else Begin() end
    end
    local shelfWidth=math.min(310,math.max(214,math.floor(width*.38)))
    local body=width-shelfWidth-16
    U.Section(parent,"Marking rules",0,5,shelfWidth)
    local templates={{value="custom",label="New custom rule"}}
    for _,t in ipairs(JS.TEMPLATES) do templates[#templates+1]={value=t.key,label=t.name} end
    local creator
    creator=Drop(parent,w,0,24,shelfWidth,templates,nil,function(kind)
        Open(nil,kind~="custom" and kind or nil);creator:SetValue(nil)
    end,"New marking rule")
    w.focus["junkMarking:marking-rules"]=creator
    w.focus["junkMarking:marking-rules-2"]=creator
    local shelf=C.Frame(w.ctx,"Frame",parent);U.Place(shelf,parent,0,64,shelfWidth,500)
    Shelf(shelf,shelfWidth,w,Read,Open,function(id,on)
        if Writable(profile) and (not JS.Active() or owned) then Show(JS.ToggleSaved(id,on));S.Refresh() end
    end)
    local panel;panel,body=RulePane(parent,w,shelfWidth+16,body)
    local title=U.Section(panel,"Edit rule",0,0,body)
    name=Input(panel,w,0,32,body-84,"")
    local function Rename() if name:GetText()~=JS.Name() then Do(JS.SetName,name:GetText()) end end
    U.Button(panel,"Set name",body-80,32,80,Rename)
    name:SetScript("OnEnterPressed",function(self) self:ClearFocus();Rename() end)
    local enabled=U.Place(C.Check(w.ctx,panel,"Enabled",false,function(v) Do(JS.SetOn,v) end,true,{externalState=true}),panel,0,70,110,30)
    local function History(fn) if CanEdit() then local before=JS.Name();local entered=name:GetText();Do(fn);if entered==before then name:SetText(JS.Name() or "") end end end
    local undo=U.Button(panel,"Undo",114,70,60,function() History(JS.Undo) end)
    local redo=U.Button(panel,"Redo",180,70,60,function() History(JS.Redo) end)
    local third=math.floor((body-12)/3)
    local art=Art(panel,third,w,function() if CanEdit() then return {id=JS.Index(),artwork=JS.Artwork()} end end,function(ref) return JS.SetArtwork(ref) end)
    U.Place(art,panel,0,108,third)
    U.Button(panel,"Copy draft",third+6,108,third,function() if CanEdit() then
        local ok,why=JS.BeginCopy();Show(ok,why);if ok then selected=nil;last=nil end;S.Refresh()
    end end)
    U.Button(panel,"Remove",2*(third+6),108,third,function()
        local gen,index,revision=profile,JS.Index(),JS.Revision()
        U.Confirm(w,"Remove this rule?",function()
            if CanEdit() and gen==profile and index==JS.Index() and revision==JS.Revision() then
                local ok,why=JS.Delete();Show(ok,why);if ok then owned=nil;selected=nil;last=nil end;S.Refresh()
            end
        end,{accept="Remove"})
    end)
    local save=U.Button(panel,"Save rule",0,146,112,function()
        if CanEdit() then
            if name:GetText()~=JS.Name() then local ok,why=JS.SetName(name:GetText());Show(ok,why);if not ok then return end end
            local ok,why=JS.Save();Show(ok,why);if ok then selected=JS.Index() end;S.Refresh()
        end
    end,"primary")
    name:HookScript("OnTextChanged",function() save:SetEnabled(CanEdit() and (JS.Dirty() or JS.IsNew() or name:GetText()~=JS.Name())) end)
    U.Button(panel,"Discard",118,146,86,function() if CanEdit() then
        local id=not JS.IsNew() and JS.Index()
        JS.Cancel();owned=nil;last=nil
        if id then owned=JS.Begin(id);selected=id end;S.Refresh()
    end end)
    local status=U.Text(panel,"","body",0,185,body);status:SetMaxLines(1)
    local verdict=U.Place(C.Status(w.ctx,panel,"unknown"),panel,0,215,body,24)
    verdict:EnableMouse(true)
    R.Interact.Tip(verdict,"Synthetic poor-quality gear","Tests the draft only. Actual bag marking additionally checks the Never mark list and all item protections.")
    local testing=C.Frame(w.ctx,"Frame",panel);testing:SetWidth(body)
    Label(testing,"Test an item carried in your bags",0,0,body)
    local item=Input(testing,w,0,22,body-94,"")
    item:SetScript("OnReceiveDrag",function(self)
        local kind,id=GetCursorInfo()
        if kind=="item" and id then self:SetText(tostring(id));ClearCursor() end
    end)
    local test=U.Text(testing,"","muted",0,88,body)
    local bags=Drop(testing,w,0,54,body,BagChoices,nil,function(v) item:SetText(v) end,"Choose a carried item")
    U.Button(testing,"Inspect",body-88,22,88,function()
        if not CanEdit() then return end
        local junk=R.Workshop and R.Workshop.Junk
        local id=R.Reminders.ParseItem(item:GetText())
        local at=junk and id and junk.Find(id)
        if not at then test:SetText(junk and "Choose an item in your bags." or "Load Item Advisor to test bag items.");return end
        local res=junk.Inspect(at.bag,at.slot,JS.TestRule())
        local verdict=res and (res.verdict or res.state) or "unknown"
        local detail=res and (res.why or res.block)
        if not detail and res and (res.reserved or 0)>0 then detail="reserved for crafting" end
        if not detail and res and res.touched then detail="manually unmarked in this session" end
        test:SetText("Draft test · "..tostring(verdict)..(detail and (" · "..detail) or ""))
    end)
    U.Button(testing,"Survey bags",0,134,112,function()
        if not CanEdit() or not (R.Workshop and R.Workshop.Junk) then test:SetText("Load Item Advisor to survey bags.");return end
        local gen,rev,index=profile,JS.Revision(),JS.Index()
        test:SetText("Surveying carried items…");surveying=true
        R.Workshop.Junk.Survey(JS.TestRule(),function(res)
            surveying=nil
            if CanEdit() and gen==profile and rev==JS.Revision() and index==JS.Index() and panel:IsVisible() then
                test:SetText(res.unavailable and "Bag survey unavailable" or ("Bag survey · %d match · %d unknown · %d protected · %d blocked"):format(res.match,res.unknown,res.protected,res.blocked))
            end
        end)
    end)
    local tree=JunkTree(panel,body,w,JS,T,Get)
    U.Place(tree,panel,0,246,body)
    local notice=U.Text(parent,"","muted",shelfWidth+16,0,body)
    local function Refresh()
        if profile~=Generation() then
            if owned then JS.Cancel() end
            owned=nil;profile=Generation();selected=nil;last=nil
        end
        if not S.reviewPrivacy and not JS.Active() then
            local rows=Read()
            selected=rows[1] and rows[1].id
            if selected then owned=JS.Begin(selected) end
        end
        shelf:RefreshShelf(S.reviewPrivacy and 1 or selected)
        local testRevision=tostring(Generation())..":"..tostring(JS.Index())..":"..tostring(JS.Revision())
        if testRevision~=lastTest then lastTest=testRevision;test:SetText("");CancelSurvey() end
        local shown=Get()~=nil
        panel:SetShown(shown);notice:SetShown(not shown)
        notice:SetText(JS.Active() and "Finish the open rule designer first." or "Create a new rule to begin.")
        if shown then
            local id=S.reviewPrivacy and "sample" or tostring(JS.Index())..":"..tostring(JS.IsNew())
            if id~=last then name:SetText(S.reviewPrivacy and "Poor-quality gear" or JS.Name());last=id;panel:Reset() end
            enabled:SetValue(not S.reviewPrivacy and JS.On() or false)
            undo:SetEnabled(CanEdit() and JS.CanUndo());redo:SetEnabled(CanEdit() and JS.CanRedo())
            save:SetEnabled(CanEdit() and (JS.Dirty() or JS.IsNew() or name:GetText()~=JS.Name()))
            title:SetText(S.reviewPrivacy and "Example rule" or (JS.IsNew() and "New draft" or "Rule draft"))
            local probs=JS.Problems()
            status:SetText(S.reviewPrivacy and "Review sample" or (probs[1] and probs[1].text or JS.Dirty() and "Unsaved changes" or "Ready"))
        end
        local h=246+tree:RefreshTree()
        U.Place(testing,panel,0,h+14,body,170)
        if shown then local state=JunkVerdict(T.Eval(Get(),junkSampleFacts));verdict:SetStatus(state,({success="Poor-quality gear · matches",error="Poor-quality gear · no match",unknown="Poor-quality gear · unknown"})[state]) end
        panel:Fit(h+184);parent:SetHeight(WORKSPACE_HEIGHT)
    end
    U.OnRefresh(parent,Refresh);Refresh()
    function w:RequestLeave(action)
        if not CanEdit() or not (JS.Dirty() or JS.IsNew() or name:GetText()~=JS.Name()) then return true end
        local gen,index,rev=profile,JS.Index(),JS.Revision()
        local function Current() return CanEdit() and profile==gen and JS.Index()==index and JS.Revision()==rev end
        local function Finish() JS.Cancel();owned=nil;selected=nil;last=nil;action() end
        U.Confirm(w,"Save or discard your unsaved junk rule before leaving?",function()
            if Current() then Finish() end
        end,{accept="Discard",cancel="Stay",alt="Save and leave",onAlt=function()
            if Current() then
                if name:GetText()~=JS.Name() and not JS.SetName(name:GetText()) then return end
                local ok,why=JS.Save();Show(ok,why);if ok then Finish() end
            end
        end})
        return false
    end
    w:HookScript("OnHide",function() if owned then JS.Cancel();owned=nil;selected=nil;last=nil end;CancelSurvey() end)
    w.review.ruleLibrary=function() return tree:RevealLibrary() end
    w.review.selectedCondition=function(index) return tree:RevealCondition(index) end
    w.review.drag=function() return tree:ReviewDrag() end
    w.review.dragClear=function() return tree:ClearDrag() end
    function w:ReorderReviewDetails() return tree:DragDetails() end
    return parent:GetHeight()
end

local function Protections(parent,width,w)
    local L=R.WorkshopLauncher
    U.Text(parent,"Quest items, keys and the Cozy Sleeping Bag are always protected. The account-wide Never mark list applies to every copy of an item. Remove existing junk marks from the bags themselves.","body",0,0,width)
    local input=Input(parent,w,0,78,width-130,"")
    input:SetScript("OnReceiveDrag",function(self)
        if S.reviewPrivacy then return end
        local kind,id=GetCursorInfo()
        if kind=="item" and id then self:SetText(tostring(id));ClearCursor() end
    end)
    U.Button(parent,"Never mark",width-122,78,122,function()
        if S.reviewPrivacy then return end
        local id=R.Reminders.ParseItem(input:GetText())
        if id then Show(L.SetJunkIgnored(id,true));input:SetText("");S.Refresh() else R.Print("Enter an item ID or link.") end
    end,"primary")
    Drop(parent,w,0,112,width,BagChoices,nil,function(v) input:SetText(v) end,"Choose a carried item")
    local selected
    local remove
    local list=C.Table(w.ctx,parent,{{key="name",label="Protected item",fraction=3,min=130},{key="item",label="Item ID",fraction=1,min=60}},8,function(row) selected=row and row.id;if remove then remove:SetEnabled(not S.reviewPrivacy and selected~=nil) end end)
    U.Place(list,parent,0,154,width)
    remove=U.Button(parent,"Remove protection",0,154+list:GetHeight()+12,156,function()
        local id=selected
        if S.reviewPrivacy or not id then return end
        U.Confirm(w,"Remove this item from the Never mark list?",function()
            if not S.reviewPrivacy and selected==id then Show(L.SetJunkIgnored(id,false));S.Refresh() end
        end,{accept="Remove"})
    end)
    U.OnRefresh(parent,function()
        local rows={}
        local entries=S.reviewPrivacy and {{id=6948,name="Example hearthstone"},{id=117,name="Example food"}} or R.WorkshopJunkSettings.Entries("ignored","")
        for _,e in ipairs(entries) do rows[#rows+1]={id=e.id,name=e.name,item=e.id} end
        list:SetItems(rows);remove:SetEnabled(not S.reviewPrivacy and selected~=nil)
    end)
    w.focus["junkMarking:never-mark-items"]=input
    return 154+list:GetHeight()+52
end

local function LootSample(parent,width,height,w)
    local cards,LR,V=R.LootCards,R.LootRolls,R.LootVictory
    local kind=w.page=="lootRules" and "auto" or "manual"
    local card=cards.NewCard(parent,{preview=true})
    card:SetPoint("TOP",parent,"TOP",0,-52)
    local choices=Options(cards.SAMPLES)
    local picker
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
            local sample=w.currentCombatTab=="countdown" and "auto" or kind
            view=cards.SampleView(sample,w.currentLootRule)
        end
        local h=cards.Draw(card,view)
        if victory and card.victory and card.victory.timer then
            card.victory.timer:Cancel();card.victory.timer=nil
        end
        card:SetScale(math.min((width-12)/card:GetWidth(),(height-84)/h,LR.Get("scale")/100))
        card.body:EnableMouse(false);card.iconHit:EnableMouse(false);card.close:EnableMouse(false);card.toggle:EnableMouse(false)
        for _,button in pairs(card.buttons) do button:EnableMouse(false) end
    end
    local linkText=w.page=="lootRules" and "Loot card appearance" or "Edit loot rules"
    local target=w.page=="lootRules" and "lootRolls" or "lootRules"
    U.Button(parent,linkText,0,height-34,width,function() U.Go(target) end)
    picker=Drop(parent,w,0,0,width,choices,kind,function(v) kind=v;Paint() end)
    function w:OnPreviewTabChanged(key) Paint() end
    parent:HookScript("OnHide",function() lastVictory=nil;if V then V.ClearCard(card) end end)
    parent:HookScript("OnShow",Paint)
    U.OnRefresh(parent,Paint);Paint()
    w.review.sample=function(v) for _,option in ipairs(choices) do if v==option.value then kind=v;Paint();return true end end return false end
end

S.Register("lootRolls",function(w)
    U.CombatWorkspace(w,{previewTitle="Card appearance sample",preview=LootSample,pages={"lootRolls"},
        tabs={
            {key="cards",label="Cards",groups={{title="Roll cards",rows={"lootRolls",RulesFor("Size and place"),RulesFor("What a card shows"),RulesFor("Loot cards")}}}},
            {key="countdown",label="Countdown",groups={{title="Countdown bar",rows={RulesFor("Countdown bar")}}}},
            {key="victory",label="Victory",groups={{title="Winning a roll",rows={RulesFor("Victory Celebration")}}}},
        }})
end)
S.Register("lootRules",function(w)
    U.CombatWorkspace(w,{previewTitle="Selected rule sample",preview=LootSample,previewWidth=280,tabs={
        {key="rules",label="Rules",build=LootPanel},
        {key="automation",label="Automatic rolling",groups={{title="Automatic rolling",description="A rule can act only through an available card with a visible countdown. Rule order matters; incomplete or unknown conditions cannot choose a roll.",
            rows={function() return true end}}}},
    }})
end)
S.Register("junkMarking",function(w)
    U.CombatWorkspace(w,{tabs={
        {key="rules",label="Rules",build=JunkPanel,ids={"junkMarking:marking-rules","junkMarking:marking-rules-2"}},
        {key="service",label="Marking & service",groups={{title="Marking items",rows={"workshopVendorJunk",RulesFor("Junk marking"),function(row)return row.kind=="status" and row:GetName()=="Your rules" end}}}},
        {key="protections",label="Protections",build=Protections,ids={"junkMarking:never-mark-items"},groups={{title="Protection status",rows={function(row)return row.kind=="status" and row:GetName()=="Never mark list" end}}}},
    }})
end)
