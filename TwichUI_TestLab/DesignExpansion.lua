-- Developer-only representative compositions for the additive shared component vocabulary.
local R = TwichUI
local C, D = R.DesignComponents, R.DesignTheme
local E = {}
R.TestLab.DesignExpansion = E

local function At(f, parent, x, y)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    return f
end
local function Label(ctx, parent, text, x, y, role, color, width)
    local t = At(C.Text(ctx, parent, role or "body", text, color), parent, x, y)
    t:SetWordWrap(false)
    if width then t:SetWidth(width) else t:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -y) end
    return t
end
local function Heading(ctx, parent, label, y)
    Label(ctx, parent, label, 0, y, "sectionTitle", "titleText")
    local rule = At(C.Divider(ctx,parent),parent,0,y+31); rule:SetPoint("RIGHT",parent,"RIGHT"); rule:SetAlpha(.55)
end
local function Button(ctx,p,label,x,y,w,action,kind)
    return At(C.Button(ctx,p,label,w,kind or "secondary",action),p,x,y)
end
local function Art(name)
    return R.PATH..[[media\]]..name
end

-- Sections share a two-column layout at comfortable widths and stack at smaller viewports.
local function Sections(ctx, page, specs)
    local sections = {}
    for i,spec in ipairs(specs) do
        local f=C.Frame(ctx,"Frame",page); f:SetHeight(spec[2]); Heading(ctx,f,spec[1],0)
        sections[i]=f
    end
    local function Layout()
        local w=page:GetWidth()
        if w<=0 then return end
        local paired=w>=800
        local width=paired and (w-20)/2 or w
        local y=0
        for i,f in ipairs(sections) do
            local col=paired and (i-1)%2 or 0
            f:ClearAllPoints(); At(f,page,col*(width+20),y); f:SetWidth(width); f.galleryY=y
            if not paired then y=y+specs[i][2]+20
            elseif col==1 or i==#sections then y=y+math.max(specs[i][2],specs[i-col][2])+20 end
        end
        if page:GetHeight()~=y then page:SetHeight(y) end
    end
    page:HookScript("OnSizeChanged",Layout); Layout()
    return sections,Layout
end

local function Interactions(ctx,p,review)
    local sections,reflow=Sections(ctx,p,{{"Chips and tags",220},{"Tabs and segments",176},{"Floating surfaces",310},{"Precision controls",258},{"Drag and reorder",238},{"Utility and illustrated choice",340},{"Destructive buttons",214},{"Adding and removing in a list",250},{"Keys and longer text",200},{"Action bar pieces",200},{"Settings tabs, panels and cards",200}})
    local a,b,c,d,e,f,danger,adding,typed,pieces,surfaces=unpack(sections)
    local result=Label(ctx,a,"Filters: Dungeon, Raid",0,182,"supporting","supportText")
    local removable=C.ChipStrip(ctx,a,380,{{label="Dungeon",value="Dungeon",width=108},{label="Raid",value="Raid",width=92}}, {kind="removable",onRemove=function() result:SetText("Filter removed") end})
    At(removable,a,0,44)
    local info=C.Chip(ctx,a,112,"Deposit",{kind="info",icon=Art([[auction\categories\trade-metal-stone]])}); At(info,a,0,91)
    local selected=C.Chip(ctx,a,112,"Bank",{kind="selectable",selected=true,icon=Art([[auction\categories\trade-metal-stone]]),onSelect=function(v) result:SetText(v and "Bank selected" or "Bank cleared") end}); At(selected,a,118,91)
    At(C.Chip(ctx,a,116,"Keep 20",{kind="info",icon=Art([[auction\categories\misc-reagents]])}),a,236,91)
    local filters=At(C.ChipStrip(ctx,a,275,{{label="Rare",width=84,selected=true},{label="Epic",width=84},{label="Quest",width=84,disabled=true}}, {kind="selectable",multi=true,onSelect=function(v,on) result:SetText(v..(on and " selected" or " cleared")) end}),a,0,134)
    Button(ctx,a,"Clear",286,132,84,function() filters:Clear(); result:SetText("Filters cleared") end)
    local tabs=At(C.Tabs(ctx,b,378,{"General","Appearance","Visibility"},"Appearance",function(v) result:SetText("Tab: "..v) end),b,0,44)
    local segments=At(C.Segmented(ctx,b,378,{{label="Icon",value="Icon"},{label="Bar",value="Bar"},{label="Text",value="Text"}},"Bar",function(v) result:SetText("Display: "..v) end),b,0,91)
    At(C.Segmented(ctx,b,378,{{label="Defensive",icon=132110},{label="Healing",icon=135940},{label="Offensive",icon=132223,disabled=true}},"Healing"),b,0,133)

    local menuButton,menu
    menuButton=Button(ctx,c,"Context menu",0,48,168,function() menu:OpenMenu() end)
    local confirmation
    local deleteButton=Button(ctx,c,"Remove specimen",0,96,168,function() confirmation:Open() end)
    confirmation=C.Popover(ctx,deleteButton,{title="Remove sample?",text="This only removes the scratch specimen.",actionLabel="Remove",destructive=true,width=285,onAction=function() result:SetText("Specimen removed") end,onCancel=function() result:SetText("Removal cancelled") end})
    menu=C.ContextMenu(ctx,menuButton,238,{{label="Copy",icon=134939,shortcut="Ctrl+C",action=function() result:SetText("Copied sample") end},{label="Duplicate",icon=Art([[auction\categories\consumable-scroll]]),illustrated=true,action=function() result:SetText("Duplicated sample") end},{label="Move to…",children={{label="First",action=function() result:SetText("Moved first") end},{label="Last",action=function() result:SetText("Moved last") end}}},{label="Keep pinned",checked=true,action=function(on) result:SetText(on and "Pinned" or "Unpinned") end},{separator=true},{label="Remove",destructive=true,action=function() confirmation:Open() end},{label="Reset",disabled=true}},{maxRows=7})
    local tipTarget=Button(ctx,c,"Item details",184,48,166,nil)
    local quality=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[2]
    local tip=C.Tooltip(ctx,tipTarget,{title="Verdant Piercer",text="A finely balanced ranged weapon.",secondary="Item level 441",icon=135641,color=quality and {quality.r,quality.g,quality.b} or {.12,1,0},width=285})
    At(C.Status(ctx,c,"success","Match · condition met"),c,0,150)
    At(C.Status(ctx,c,"error","No match · condition unmet"),c,0,178)
    At(C.Status(ctx,c,"pending","Pending · checking"),c,0,206)
    At(C.Status(ctx,c,"unknown","Unknown · no data"),c,0,230)
    local host=p
    while host:GetParent() and host:GetParent()~=UIParent do host=host:GetParent() end
    local modal=C.Modal(ctx,host,440,266,{onDismiss=function() result:SetText("Review dismissed") end})
    local modalTitle=C.Text(ctx,modal,"sectionTitle","Review posting"); modalTitle:SetPoint("TOPLEFT",18,-16)
    local modalClose=C.CloseButton(ctx,modal,function() modal:Dismiss() end,32);modalClose:SetPoint("TOPRIGHT",-10,-10)
    local sampleIcon=C.Icon(ctx,modal,44,132400);sampleIcon:SetPoint("TOPLEFT",18,-56)
    local item=C.Text(ctx,modal,"controlLabel","Iron axe");item:SetPoint("TOPLEFT",72,-60)
    local itemNote=C.Text(ctx,modal,"supporting","Quantity 2 · 24 hours");itemNote:SetPoint("TOPLEFT",72,-83)
    local total=C.Text(ctx,modal,"body","Gross if sold    2 gold 50 silver");total:SetPoint("TOPLEFT",18,-120)
    local note=C.Text(ctx,modal,"supporting","A visual sample only. No transaction will be sent.");note:SetPoint("TOPLEFT",18,-158);note:SetPoint("RIGHT",-18,0);note:SetWordWrap(true)
    local cancel=C.Button(ctx,modal,"Cancel",190,"secondary",function() modal:Dismiss() end);cancel:SetPoint("BOTTOMLEFT",18,15)
    local accept=C.Button(ctx,modal,"Confirm posting",190,"primary",function() modal:Close();result:SetText("Sample reviewed") end);accept:SetPoint("BOTTOMRIGHT",-18,15)
    local modalButton=Button(ctx,c,"Review posting",0,264,184,function() modal:Open() end)
    p:HookScript("OnHide",function() modal:Close() end)
    Label(ctx,d,"Icon size",0,44,"controlLabel")
    local size=At(C.NumericSlider(ctx,d,375,16,64,1,36,function(v) result:SetText("Size saved: "..v) end,nil,"px"),d,0,67)
    Label(ctx,d,"Level range",0,109,"controlLabel")
    local range=At(C.RangeSlider(ctx,d,375,1,60,1,45,60,function(lo,hi) result:SetText("Levels: "..lo.."–"..hi) end),d,0,132)
    Label(ctx,d,"Quantity",0,185,"controlLabel")
    local step=At(C.Stepper(ctx,d,168,1,20,1,4,function(v) result:SetText("Count: "..v) end),d,0,208)
    local rows={{id="primary",label="Primary rule",icon=132223},{id="secondary",label="Secondary rule",icon=135810},{id="tertiary",label="Tertiary rule",icon=134829}}
    local reorder=At(C.ReorderList(ctx,e,375,rows,function() result:SetText("Order updated") end),e,0,44)
    do
        local all={{id="target",label="Target"},{id="self",label="Myself"},{id="focus",label="Focus"},{id="pointer",label="Under pointer"}}
        local used,list,spare={all[1],all[2]},nil,{}
        local function Paint()
            list:SetEntries(used)
            local y,n=44+math.max(1,#used)*38+28,0
            for _,entry in ipairs(all) do
                local held=false; for _,u in ipairs(used) do if u.id==entry.id then held=true end end
                local button=spare[entry.id]; button:SetShown(not held)
                if not held then button:ClearAllPoints(); At(button,adding,(n%3)*128,y+math.floor(n/3)*36); n=n+1 end
            end
        end
        local function Add(item,position)
            for _,u in ipairs(used) do if u.id==item.id then return end end
            table.insert(used,math.min(position or #used+1,#used+1),item); Paint()
        end
        list=At(C.ReorderList(ctx,adding,375,used,function(order) used=order end,{add=Add,
            remove=function(_,position) table.remove(used,position); Paint() end}),adding,0,44)
        for _,entry in ipairs(all) do
            local button=Button(ctx,adding,entry.label,0,0,120,function() Add(entry) end)
            button:RegisterForDrag("LeftButton")
            button:SetScript("OnDragStart",function() list:BeginAdd(entry,true) end)
            button:SetScript("OnDragStop",function() list:Drop() end)
            spare[entry.id]=button
        end
        Paint()
    end
    do
        Label(ctx,typed,"Key",0,44,"controlLabel",nil,80)
        local capture
        capture=At(C.KeyCapture(ctx,typed,260,{read=function(input) return tostring(input):upper() end,
            set=function(key) capture:SetKey(key) end}),typed,90,38)
        Label(ctx,typed,"Text",0,88,"controlLabel",nil,80)
        At(C.TextArea(ctx,typed,285,80,"",nil,"/cast [@mouseover,help] Renew; Renew"),typed,90,82)
    end
    do
        Label(ctx,pieces,"Screen map",0,44,"controlLabel",nil,150)
        local screen=At(C.Panel(ctx,pieces,false,"worked_iron","panel"),pieces,0,66); screen:SetSize(152,86)
        C.ScreenMap(ctx,screen)({{0,-34,62,6},{0,-25,62,6},{68,0,5,42}})
        Label(ctx,pieces,"Text shadow",170,44,"controlLabel",nil,100)
        local icon=At(C.Icon(ctx,pieces,44,135940),pieces,170,66)
        local key=C.Text(ctx,icon,"gameplayValue","F","titleText"); key:SetPoint("TOPRIGHT",-3,-3); C.TextShadow(key,2)
        Label(ctx,pieces,"Cooldown ended",275,44,"controlLabel",nil,130)
        local ready=At(C.Icon(ctx,pieces,44,135810),pieces,275,66)
        local flash
        local function Play(sweeps) flash=flash or C.CooldownFlash(ready,ready); flash:Play(sweeps,44) end
        Button(ctx,pieces,"Sweep",275,116,100,function() Play(R.Look.Motion.Enabled()) end)
        Button(ctx,pieces,"Flash",275,154,100,function() Play(false) end)
    end
    do
        -- the Settings Center's own tabs, panels and cards, from the factories it uses
        if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn,"TwichUI_Settings") end
        local center=R.SettingsCenter
        local settings=setmetatable({quietTabs=true,materialStrength={panel=.08},fill=center and center.Fill},{__index=ctx})
        At(C.Tabs(settings,surfaces,378,{"Overview","Design","Behavior"},"Overview",function() end),surfaces,0,44)
        if center and center.Surface then
            local panel=At(C.Panel(settings,surfaces,false,"charcoal_panel","panel"),surfaces,0,91); panel:SetSize(183,96)
            center.Surface(panel,"rim","BORDER",0):SetAlpha(.55)
            Label(ctx,panel,"Panel",12,10,"controlLabel",nil,150)
            local card=At(C.Frame(ctx,"Frame",surfaces),surfaces,195,91); card:SetSize(183,96)
            center.Surface(card,"raised","BACKGROUND",-4)
            Label(ctx,card,"Card",12,10,"controlLabel",nil,150)
        end
    end
    local utilityIcons={{Art([[textures\maptool-help]]),"Help"},{Art([[textures\maptool-filter]]),"Filter"},{Art([[textures\maptool-pin]]),"Pin"},{Art([[textures\nav-arrow-bronze]]),"Navigate"}}
    for i,s in ipairs(utilityIcons) do At(C.IconButton(ctx,f,38,s[1],s[2],function() result:SetText(s[2]) end),f,(i-1)*49,44) end
    local disclosureBody=C.Frame(ctx,"Frame",f); At(disclosureBody,f,0,132); disclosureBody:SetSize(378,110)
    local disclosure=At(C.Disclosure(ctx,f,378,"Advanced options",true,function(on) disclosureBody:SetShown(on) end),f,0,94)
    local choices={{label="Readiness",icon=Art([[adventure\emblem-readiness-small]]),illustrated=true},{label="Magic",icon=135810},{label="Supplies",icon=Art([[auction\categories\consumable-flask]]),illustrated=true},{label="Navigation",icon=Art([[textures\maptool-navigate]]),illustrated=true}}
    local tiles={}
    for i,entry in ipairs(choices) do
        entry.selected=i==2
        tiles[i]=At(C.ChoiceTile(ctx,disclosureBody,84,84,entry,function() for j,tile in ipairs(tiles) do tile:SetSelected(i==j) end end),disclosureBody,(i-1)*93,4)
    end
    local resize=At(C.Floating(ctx,f),f,0,246); resize:SetSize(178,60); resize:SetResizable(true); resize:SetClampedToScreen(true)
    if resize.SetDontSavePosition then resize:SetDontSavePosition(true) end
    if resize.SetResizeBounds then resize:SetResizeBounds(152,52,330,82) end
    Label(ctx,resize,"Resizable panel",10,8,"controlLabel","titleText",146)
    local dimensions=Label(ctx,resize,"",10,30,"supporting","supportText",150)
    local function ResizeLabel() dimensions:SetText(string.format("%.0f × %.0f",resize:GetWidth(),resize:GetHeight())) end
    resize:HookScript("OnSizeChanged",ResizeLabel); ResizeLabel()
    function resize:ReviewDetails() return {width=self:GetWidth(),height=self:GetHeight(),dimensions=dimensions:GetText()} end
    local resizing=false
    local grip=C.ResizeGrip(ctx,resize,function(on)
        if on and resize.StartSizing then resizing=true; resize:StartSizing("BOTTOMRIGHT")
        elseif resizing then resizing=false; resize:StopMovingOrSizing(); resize:ClearAllPoints(); At(resize,f,0,246) end
    end); grip:SetPoint("BOTTOMRIGHT",-3,3)
    local destructive = {}
    for i, state in ipairs({"Default","Hover","Pressed","Focused","Disabled"}) do
        local x, y = ((i - 1) % 3) * 125, 45 + math.floor((i - 1) / 3) * 77
        Label(ctx,danger,state,x,y,"supporting","supportText",116)
        destructive[i] = Button(ctx,danger,"Remove",x,y+23,116,nil,"destructive")
    end
    local function DestructiveStates()
        for _,button in ipairs(destructive) do button:Enable(); button:GetScript("OnLeave")(button); button:SetFocused(false) end
        destructive[2]:GetScript("OnEnter")(destructive[2])
        destructive[3]:GetScript("OnEnter")(destructive[3]); destructive[3]:GetScript("OnMouseDown")(destructive[3],"LeftButton")
        destructive[4]:SetFocused(true)
        destructive[5]:Disable()
    end
    danger:HookScript("OnShow",DestructiveStates)
    DestructiveStates()
    p:HookScript("OnHide",function() tip:Close(); confirmation:Close(); reorder:EndDrag(false) end)
    review.interaction={ctx=ctx,sections=sections,tabs=tabs,segments=segments,menu=menu,tip=tip,confirmation=confirmation,modal=modal,modalButton=modalButton,slider=size,range=range,stepper=step,reorder=reorder,disclosure=disclosure,tiles=tiles,filters=filters,resize=resize,destructive=destructive,destructiveStates=DestructiveStates}
    reflow(); return p:GetHeight()
end

local function Media(ctx,p,review)
    local sections,reflow=Sections(ctx,p,{{"Font selector",148},{"Sound selector",148},{"Texture selector",148},{"Icon and artwork selector",148},{"Color picker",230},{"Item and spell selector",440}})
    local font,sound,texture,artwork,color,entity=unpack(sections)
    local previews={}
    local function Select(section,kind,initial,options)
        local note=Label(ctx,section,"Choose a sample asset",0,92,"supporting","supportText")
        local selector=At(C.MediaSelector(ctx,section,374,kind,initial,function(value) note:SetText(type(value)=="table" and tostring(value.id) or tostring(value)) end,options),section,0,45)
        previews[kind]=selector; return selector
    end
    Select(font,"font","bodyRegular",{sample="Auraweave 12.5s",size=20})
    Select(sound,"sound","TwichUI Success",{})
    Select(texture,"texture","Materials/charcoal_panel",{tint={.50,.62,.34}})
    Select(artwork,"artwork",{kind="art",id="shield"},{})
    local applied={ctx:Color("moonlitSlate")}; applied[4]=1
    local label=Label(ctx,color,"Applied sample",0,44,"controlLabel")
    local sample=At(C.Panel(ctx,color,false,"charcoal_panel"),color,0,78); sample:SetSize(374,74)
    At(C.Socket(ctx,sample,48,135940),sample,10,13)
    Label(ctx,sample,"Low health reminder",72,9,"gameplayName","bodyText",285)
    local swatch=C.Art(ctx,sample,"Gameplay/status_fill_neutral","ARTWORK"); swatch:SetPoint("TOPLEFT",72,-39); swatch:SetSize(268,18)
    local state=Label(ctx,color,"Preview changes are reversible",0,164,"supporting","supportText")
    local function Paint(r,g,b,a) swatch:SetVertexColor(r,g,b,a); label:SetText(("Live color · #%02X%02X%02X%02X"):format(math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5),math.floor(a*255+.5))) end
    local picker=At(C.ColorPicker(ctx,color,205,{value=applied,default={.56,.45,.31,1},alpha=true,previewAnchor=sample,preview=Paint,commit=function(r,g,b,a) Paint(r,g,b,a); state:SetText("Applied to scratch sample") end}),color,0,188)
    local edgeHost=p; while edgeHost:GetParent() and edgeHost:GetParent()~=UIParent do edgeHost=edgeHost:GetParent() end
    local edgeAnchor=C.Button(ctx,edgeHost,"Artwork selector",180,"secondary",nil)
    edgeAnchor:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",-18,30); edgeAnchor:Hide()
    p:HookScript("OnHide",function() edgeAnchor:Hide() end)
    -- Selector states: empty per kind, combined with suggestions, chosen, rejected and a reference with no record.
    local entities={}
    local function Entity(y,label,options)
        Label(ctx,entity,label,0,y,"supporting","supportText")
        options.ctx,options.width,options.onClear=ctx,374,function() end
        if C.EntitySelector then entities[#entities+1]=At(C.EntitySelector(entity,options),entity,0,y+20) end
    end
    local function Suggestions() return {{title="Suggestions",entries={{kind="item",id=17031,note="Sample"},{kind="spell",id=1459,note="Sample"}}}} end
    Entity(36,"Item only",{kinds={"item"}})
    Entity(114,"Spell only",{kinds={"spell"}})
    Entity(192,"Item or spell",{kinds={"item","spell"},suggestions=Suggestions})
    Entity(270,"Chosen, rejected by the caller",{kinds={"item"},value={kind="item",id=6948},validate=function() return false,"Sample: not usable here." end})
    Entity(348,"Unavailable reference",{kinds={"item"},value={kind="item",id=2147483000}})
    Paint(unpack(applied)); review.media={sections=sections,entities=entities,selectors=previews,picker=picker,preview=sample,edgeAnchor=edgeAnchor,reset=function()
        picker:ResetReview(); state:SetText("Preview changes are reversible")
        previews.font:SetValue("bodyRegular"); previews.sound:SetValue("TwichUI Success")
        previews.texture:SetValue("Materials/charcoal_panel"); previews.artwork:SetValue({kind="art",id="shield"})
    end}
    reflow(); return p:GetHeight()
end

-- Build a synthetic view using the real reminder condition providers and evaluator. The live
-- RuleEdit transaction requires a persisted reminder ID; this gallery never opens that session.
local function CopyDraft(d)
    local copy={}; for k,v in pairs(d) do copy[k]=v end; return copy
end
local function RuleResult(d,obs)
    local providers, evaluator=R.ReminderConditions,R.ReminderEval
    if not providers or not evaluator then return "unknown","Reminder evaluator unavailable" end
    local function Leaf(raw)
        local condition,why,provider=providers.Check(raw)
        return {cond=condition,why=why,provider=provider}
    end
    local function Group(match,children) return {group=true,match=match,children=children,why=#children==0 and "Empty condition group" or nil} end
    local locations={}
    if d.dungeon then locations[#locations+1]=Leaf({type="player",state="dungeon"}) end
    if d.raid then locations[#locations+1]=Leaf({type="player",state="raid"}) end
    local nested={Leaf({type="player",state=d.playerState or "combat",negate=d.negate})}
    if d.extra then
        local extra=Leaf({type="player",state=d.extra})
        if d.reverse then table.insert(nested,1,extra) else nested[#nested+1]=extra end
    end
    local view={valid=true,enabled=d.enabled,match="all",problems={},conditions={Group(d.match,{Leaf({type="wellFed",what=d.buff})}),Group("all",{Group(d.locationMatch,locations),Group(d.nestedMatch,nested)})}}
    local answer=evaluator.Run(view,obs,{simulated=true})
    return answer.status,answer.reason or answer.explain
end

local function Editor(ctx,p,review)
    Heading(ctx,p,"Rule builder · scratch reminder",0)
    local host=At(C.Panel(ctx,p,false,"charcoal_panel"),p,0,42); host:SetPoint("RIGHT",p,"RIGHT"); host:SetHeight(590)
    local catalog=C.Frame(ctx,"Frame",host); catalog:SetWidth(176); catalog:SetHeight(260)
    local body=C.Frame(ctx,"Frame",host); body:SetHeight(458)
    local footer=C.Panel(ctx,host,false,"charcoal_panel"); footer:SetHeight(96); C.Fill(ctx,footer,"inputBackground",.45,"ARTWORK")
    local initial={enabled=true,match="all",buff="missing",locationMatch="any",dungeon=true,raid=true,nestedMatch="any",playerState="combat",negate=false,extra="mounted"}
    local baseline,draft=CopyDraft(initial),CopyDraft(initial)
    local undo,redo={},{}
    local observation={wellFed=false,place="none",combat=false,mounted=false,resting=false}
    local state,reason,undoButton,redoButton,enabled,buff,match,locationMatch,nestedMatch,dungeon,raid,reorder,addCondition
    local evaluation,explanation
    local repainting=false
    local function Render()
        repainting=true
        enabled:SetValue(draft.enabled); buff:SetValue(draft.buff); match:SetValue(draft.match); locationMatch:SetValue(draft.locationMatch); nestedMatch:SetValue(draft.nestedMatch)
        dungeon:SetSelected(draft.dungeon); raid:SetSelected(draft.raid)
        local function Row(id,state,negate)
            return {id=id,label=id=="player" and "Player" or "Additional",value=state,negate=negate,icon=state=="mounted" and 132252 or state=="resting" and 134018 or 132223}
        end
        local rows={Row("player",draft.playerState,draft.negate)}
        if draft.extra then
            local second=Row("extra",draft.extra)
            if draft.reverse then table.insert(rows,1,second) else rows[#rows+1]=second end
        end
        reorder:SetEntries(rows); addCondition:SetEnabled(not draft.extra)
        local result,why=RuleResult(draft,observation)
        evaluation,explanation=result,why
        local words={showing="Shown",hidden="Not shown",waiting="Unavailable",disabled="Disabled",invalid="Invalid",unknown="Unavailable"}
        state:SetStatus(result=="showing" and "success" or result=="hidden" and "error" or "pending",words[result] or result)
        reason:SetText(why or "No observation available")
        undoButton:SetEnabled(#undo>0); redoButton:SetEnabled(#redo>0)
        repainting=false
    end
    local function Change(key,value)
        if repainting or draft[key]==value then return end
        undo[#undo+1]=CopyDraft(draft); if #undo>32 then table.remove(undo,1) end; redo={}; draft[key]=value; Render()
    end
    local function Step(source,destination)
        if #source==0 then return end
        destination[#destination+1]=CopyDraft(draft); draft=table.remove(source); Render()
    end
    Label(ctx,catalog,"Condition catalog",0,0,"controlLabel")
    local search=At(C.Input(ctx,catalog,172,"",nil),catalog,0,25)
    local searchHint=C.Text(ctx,search,"supporting","Search conditions","supportText"); searchHint:SetPoint("LEFT",10,0)
    local catalogRows={}
    local wellFed=R.ReminderConditions and R.ReminderConditions.Get("wellFed")
    local catalogEntries={{label=wellFed and wellFed.label or "Well Fed",icon=134021,kind="wellFed"},{label="Location",icon=Art([[textures\maptool-pin]]),kind="player",state="dungeon"},{label="Player state",icon=135994,kind="player",state="combat"},{label="Mounted",icon=132252,kind="player",state="mounted"},{label="Resting",icon=134018,kind="player",state="resting"}}
    for _,entry in ipairs(catalogEntries) do
        local button=C.Button(ctx,catalog,entry.label,164,"nav",function() if entry.kind=="wellFed" then Change("buff","missing") elseif entry.state=="dungeon" then Change("dungeon",true) else Change("extra",entry.state) end end)
        button:SetIcon(entry.icon); catalogRows[#catalogRows+1]={button=button,entry=entry}
    end
    local function Filter()
        local query=(search:GetText() or ""):lower(); local visible=0; searchHint:SetShown(query=="")
        for _,row in ipairs(catalogRows) do
            local shown=row.entry.label:lower():find(query,1,true)~=nil
            row.button:SetShown(shown); if shown then row.button:ClearAllPoints(); At(row.button,catalog,0,65+visible*38); visible=visible+1 end
        end
    end
    search:HookScript("OnTextChanged",Filter); Filter()
    local function Right(control,parent,y,inset)
        control:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-(inset or 0),-y); return control
    end
    local function Surface(parent,y,height,inset)
        local panel=At(C.Frame(ctx,"Frame",parent),parent,inset or 0,y); panel:SetPoint("TOPRIGHT",parent,"TOPRIGHT",0,-y); panel:SetHeight(height)
        C.Fill(ctx,panel,"inputBackground",.42); local rule=C.Divider(ctx,panel); rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT"); rule:SetAlpha(.6)
        return panel
    end
    Label(ctx,body,"When",0,0,"sectionTitle")
    enabled=At(C.Check(ctx,body,"Enabled",draft.enabled,function(v) Change("enabled",v) end,true),body,0,35); enabled:SetWidth(160)
    local logic={{label="All (AND)",value="all"},{label="Any (OR)",value="any"}}
    match=Right(C.Segmented(ctx,body,186,logic,draft.match,function(v) Change("match",v) end),body,35)
    local when=Surface(body,75,46)
    local buffIcon=when:CreateTexture(nil,"ARTWORK"); buffIcon:SetTexture(134021); buffIcon:SetSize(28,28); buffIcon:SetPoint("LEFT",8,0)
    Label(ctx,when,"Well Fed buff",45,14,"controlLabel","bodyText",140)
    buff=Right(C.Dropdown(ctx,when,164,{{label="Missing",value="missing"},{label="Present",value="applied"}},draft.buff,function(v) Change("buff",v) end),when,7,8)
    Heading(ctx,body,"Only while",131)
    local groupLogic=C.Text(ctx,body,"supporting","All groups (AND)","supportText"); groupLogic:SetPoint("TOPRIGHT",body,"TOPRIGHT",0,-137)
    local location=Surface(body,174,76,12)
    Label(ctx,location,"Location group",10,9,"controlLabel","titleText",136)
    locationMatch=Right(C.Segmented(ctx,location,184,logic,draft.locationMatch,function(v) Change("locationMatch",v) end),location,5,7)
    Label(ctx,location,"Location is",10,49,"supporting","supportText",105)
    dungeon=At(C.Chip(ctx,location,100,"Dungeon",{kind="selectable",selected=true,onSelect=function(v) Change("dungeon",v) end}),location,116,42)
    raid=At(C.Chip(ctx,location,78,"Raid",{kind="selectable",selected=true,onSelect=function(v) Change("raid",v) end}),location,222,42)
    local nested=Surface(body,256,150,26)
    Label(ctx,nested,"Player state group",10,8,"controlLabel","titleText",160)
    nestedMatch=Right(C.Segmented(ctx,nested,184,logic,draft.nestedMatch,function(v) Change("nestedMatch",v) end),nested,5,7)
    local guide=C.Frame(ctx,"Frame",body); guide:SetSize(1,236); At(guide,body,4,170); C.Fill(ctx,guide,"separator",.95)
    local nestedGuide=C.Frame(ctx,"Frame",body); nestedGuide:SetSize(1,146); At(nestedGuide,body,16,258); C.Fill(ctx,nestedGuide,"frameAccent",.55)
    local options={{label="In combat",value="combat"},{label="Mounted",value="mounted"},{label="Resting",value="resting"}}
    reorder=At(C.ReorderList(ctx,nested,330,{},function(order) Change("reverse",order[1] and order[1].id=="extra" or false) end,{
        editorWidth=180,
        createEditor=function(editor)
            editor.parameter=At(C.Dropdown(ctx,editor,120,options,"combat",function(v) Change(editor.itemId=="player" and "playerState" or "extra",v) end),editor,0,1)
            editor.negation=At(C.Chip(ctx,editor,54,"Not",{kind="selectable",onSelect=function(v) Change("negate",v) end}),editor,124,3)
            editor.remove=Button(ctx,editor,"×",124,1,44,function() Change("extra",nil) end); C.Tooltip(ctx,editor.remove,{title="Remove condition"})
        end,
        bindEditor=function(editor,item)
            editor.itemId=item.id; editor.parameter:SetValue(item.value); editor.negation:SetSelected(item.negate==true)
            editor.negation:SetShown(item.id=="player"); editor.remove:SetShown(item.id=="extra")
        end,
    }),nested,8,42)
    addCondition=Button(ctx,nested,"+ Add condition",8,117,170,function() Change("extra","mounted") end)
    Label(ctx,body,"Synthetic scenario",0,422,"supporting","supportText",165)
    local scene=Right(C.Dropdown(ctx,body,170,{"Outside","Dungeon","Raid","Unavailable"},"Outside",function(v)
        if v=="Unavailable" then observation.place=nil elseif v=="Outside" then observation.place="none" else observation.place=v:lower() end
        observation.combat=v~="Outside" and v~="Unavailable"; if v=="Unavailable" then observation.combat=nil end; Render()
    end),body,413)
    Label(ctx,footer,"Evaluation",10,8,"sectionTitle","titleText",130)
    state=At(C.Status(ctx,footer,"error","Not shown"),footer,146,11); state:SetWidth(180)
    reason=Label(ctx,footer,"",12,36,"supporting","supportText")
    undoButton=Button(ctx,footer,"Undo",10,60,78,function() Step(undo,redo) end)
    redoButton=Button(ctx,footer,"Redo",94,60,78,function() Step(redo,undo) end)
    Right(C.Button(ctx,footer,"Cancel",84,"secondary",function() draft=CopyDraft(baseline); undo,redo={},{}; Render() end),footer,60,100)
    Right(C.Button(ctx,footer,"Save",84,"primary",function() baseline=CopyDraft(draft); undo,redo={},{}; Render() end),footer,60,10)
    local layingOut=false
    local function LayoutRule()
        if layingOut then return end; layingOut=true
        local width=host:GetWidth(); local side=width>=640
        catalog:ClearAllPoints(); At(catalog,host,12,12)
        local left,top=side and 204 or 12,side and 14 or 270
        local contentWidth=math.max(1,width-left-12)
        body:ClearAllPoints(); At(body,host,left,top); body:SetWidth(contentWidth); body:SetHeight(448)
        reorder:SetWidth(math.max(1,contentWidth-42))
        footer:ClearAllPoints(); At(footer,host,left,top+450); footer:SetWidth(contentWidth)
        local height=top+554; if host:GetHeight()~=height then host:SetHeight(height) end
        layingOut=false
    end
    host:HookScript("OnSizeChanged",LayoutRule); LayoutRule(); Render()
    function host:ReviewDetails()
        return {status=evaluation,reason=explanation,match=draft.match,locationMatch=draft.locationMatch,nestedMatch=draft.nestedMatch,
            condition=draft.buff,location=observation.place or "unknown",reverse=draft.reverse==true,undo=#undo,redo=#redo}
    end
    local inspector=At(C.Frame(ctx,"Frame",p),p,0,642); inspector:SetHeight(310); inspector:SetPoint("RIGHT",p,"RIGHT")
    Heading(ctx,inspector,"Master–detail inspector",0)
    local list=C.Frame(ctx,"Frame",inspector); At(list,inspector,0,45); list:SetSize(180,145)
    local settings=C.Frame(ctx,"Frame",inspector); settings:SetHeight(180)
    local nav,selected={},1
    local widths={320,260,180}; local styles={"Rounded","Rounded","Rounded"}; local defaults={{.39,.70,.21,1},{.15,.38,.74,1},{.76,.67,.49,1}}; local colors={defaults[1],defaults[2],defaults[3]}
    local preview=C.Panel(ctx,inspector,false,"charcoal_panel"); preview:SetHeight(100)
    C.Fill(ctx,preview,"inputBackground",.45,"ARTWORK")
    local previewRule=C.Divider(ctx,preview); previewRule:SetPoint("TOPLEFT"); previewRule:SetPoint("TOPRIGHT"); previewRule:SetAlpha(.75)
    local bar,fill,value=C.Progress(ctx,preview,320,26,colors[1],78,"478,960 / 614,000"); At(bar,preview,12,44)
    local compactBar,compactFill,compactValue=C.Progress(ctx,preview,320,18,colors[1],78,"478,960 / 614,000"); At(compactBar,preview,12,48); compactBar:Hide()
    local name=Label(ctx,preview,"Live preview",12,10,"controlLabel")
    local previewWidth=C.Text(ctx,preview,"supporting","","supportText"); previewWidth:SetPoint("TOPRIGHT",-12,-10)
    local widthSlider,stylePicker,colorPicker
    local function PaintInspector()
        for i,b in ipairs(nav) do b:SetSelected(i==selected) end
        name:SetText((({"Health bar","Power bar","Name"})[selected]).." · Live preview")
        local w=math.min(widths[selected],math.max(100,preview:GetWidth()-24))
        local text=selected==1 and "478,960 / 614,000" or selected==2 and "250 / 450" or "Arielinde"
        bar:SetWidth(w); compactBar:SetWidth(w)
        previewWidth:SetText(string.format("Width %.0f px",w))
        fill:SetStatusBarColor(unpack(colors[selected])); compactFill:SetStatusBarColor(unpack(colors[selected])); value:SetText(text); compactValue:SetText(text)
        bar:SetShown(styles[selected]~="Compact"); compactBar:SetShown(styles[selected]=="Compact")
    end
    for i,entry in ipairs({{"Health bar",135940},{"Power bar",135810},{"Name",134939}}) do
        nav[i]=At(C.Button(ctx,list,entry[1],174,"nav",function()
            local picker=colorPicker and colorPicker:Picker()
            if picker and picker:Owns(colorPicker) then picker:Cancel() end
            selected=i; widthSlider:SetValue(widths[i]); stylePicker:SetValue(styles[i]); colorPicker:SetValue(unpack(colors[i])); PaintInspector()
        end),list,0,(i-1)*38); nav[i]:SetIcon(entry[2])
    end
    local split=At(C.Splitter(ctx,inspector,136,140,245,180,function(v) list:SetWidth(v); settings:ClearAllPoints(); settings:SetPoint("TOPLEFT",list,"TOPRIGHT",18,0); settings:SetWidth(math.max(1,inspector:GetWidth()-v-18)); if widthSlider then widthSlider:SetWidth(math.max(220,math.min(490,settings:GetWidth()-12))) end end),inspector,181,47)
    Label(ctx,settings,"Width",0,0,"controlLabel")
    widthSlider=At(C.NumericSlider(ctx,settings,330,100,390,5,320,function(v) widths[selected]=v; PaintInspector() end,function(v) widths[selected]=v; PaintInspector() end,"px"),settings,0,22)
    Label(ctx,settings,"Style",0,62,"controlLabel")
    stylePicker=At(C.Dropdown(ctx,settings,178,{"Rounded","Compact"},"Rounded",function(v) styles[selected]=v; PaintInspector() end),settings,65,60)
    Label(ctx,settings,"Color",0,101,"controlLabel")
    local function Tint(r,g,b,a) colors[selected]={r,g,b,a}; PaintInspector() end
    colorPicker=At(C.ColorPicker(ctx,settings,178,{value=colors[1],default={.39,.70,.21,1},alpha=true,preview=Tint,commit=Tint}),settings,65,95)
    local toggle=At(C.Check(ctx,settings,"Live preview",true,function(v) preview:SetShown(v) end,true),settings,0,136)
    Button(ctx,settings,"Reset",230,136,90,function()
        widths[selected]=({320,260,180})[selected]; widthSlider:SetValue(widths[selected]); styles[selected]="Rounded"; stylePicker:SetValue("Rounded")
        colorPicker:SetValue(unpack(defaults[selected])); colors[selected]=defaults[selected]; PaintInspector()
    end)
    local inspectorLayout=false
    local function LayoutInspector()
        if inspectorLayout then return end; inspectorLayout=true
        local wide=inspector:GetWidth()>=550
        local y=wide and 228 or 374
        list:ClearAllPoints(); At(list,inspector,0,45)
        settings:ClearAllPoints(); At(settings,inspector,wide and list:GetWidth()+18 or 0,wide and 45 or 178); settings:SetWidth(inspector:GetWidth()-(wide and list:GetWidth()+18 or 0))
        split:ClearAllPoints(); split:SetPoint("TOPLEFT",list,"TOPRIGHT",0,0); split:SetShown(wide)
        widthSlider:SetWidth(math.max(220,math.min(490,settings:GetWidth()-12)))
        preview:ClearAllPoints(); At(preview,inspector,0,y); preview:SetWidth(inspector:GetWidth()); if inspector:GetHeight()~=y+112 then inspector:SetHeight(y+112) end; PaintInspector()
        inspectorLayout=false
    end
    inspector:HookScript("OnSizeChanged",LayoutInspector)
    function inspector:ReviewDetails() return {property=widths[selected],previewWidth=(styles[selected]=="Compact" and compactBar or bar):GetWidth(),widthText=widthSlider.field:GetText(),visible=preview:IsShown()} end
    local patterns=At(C.Frame(ctx,"Frame",p),p,0,960); patterns:SetPoint("RIGHT",p,"RIGHT"); patterns:SetHeight(360)
    Heading(ctx,patterns,"Artwork and progress",0)
    local banner=At(C.Panel(ctx,patterns,false,"charcoal_panel"),patterns,0,42); banner:SetHeight(72); banner:SetPoint("RIGHT",patterns,"RIGHT")
    local sceneArt=banner:CreateTexture(nil,"ARTWORK"); sceneArt:SetTexture(Art([[adventure\scene-progression]])); sceneArt:SetPoint("TOPRIGHT"); sceneArt:SetPoint("BOTTOMRIGHT"); sceneArt:SetWidth(270); sceneArt:SetTexCoord(0,1,.30,.70); sceneArt:SetAlpha(.75)
    Label(ctx,banner,"Adventure readiness",14,23,"windowTitle","titleText",250)
    At(C.Tabs(ctx,patterns,378,{{label="Overview",icon=Art([[adventure\emblem-readiness-small]])},{label="Rules",icon=134939},{label="Display",icon=132110}},"Overview"),patterns,0,127)
    local radial
    if R.Adventure and R.Adventure.UI and R.Adventure.UI.ReadinessDial then
        radial=At(R.Adventure.UI.ReadinessDial(patterns,98),patterns,0,186); radial:SetScore(88,{ctx:Color("agedBrass")}); ctx:Font(radial.percent,"sectionTitle")
    end
    local progress,progressBar,progressValue=C.Progress(ctx,patterns,245,24,{.53,.40,.25},88,"44 / 50"); At(progress,patterns,110,196)
    local progressNote=Label(ctx,patterns,"44 checks met · 6 remaining",110,230,"supporting","supportText",260)
    local currentScore=44
    local function Progress(count)
        currentScore=count
        local pct=count and count*2 or nil
        if radial then radial:SetScore(pct,{ctx:Color("agedBrass")}) end
        progressBar:SetValue(pct or 0); progressValue:SetText(count and (count.." / 50") or "Unavailable")
        progressNote:SetText(count and (count.." checks met · "..(50-count).." remaining") or "Checks unavailable")
    end
    for i,label in ipairs({"0%","88%","100%","Unknown"}) do
        Button(ctx,patterns,label,(i-1)*90,300,i==4 and 104 or 84,function() Progress(({0,44,50})[i]) end)
    end
    local drop=C.DropSlot(ctx,patterns,180,100,"Drop artwork here")
    local function AcceptArt() drop:SetState("valid","Artwork accepted"); drop:SetArtwork({kind="art",id="shield"}) end
    local accept=C.Button(ctx,patterns,"Accept art",104,"secondary",AcceptArt)
    local reject=C.Button(ctx,patterns,"Reject item",104,"secondary",function() drop:SetState("invalid","Unsupported item") end)
    local clear=C.Button(ctx,patterns,"Clear",80,"secondary",function() drop:SetState("empty") end)
    local function LayoutPatterns()
        local wide=patterns:GetWidth()>=760
        local x,y=wide and 430 or 0,wide and 180 or 347
        for _,f in ipairs({drop,accept,reject,clear}) do f:ClearAllPoints() end
        At(drop,patterns,x,y); At(accept,patterns,x,y+106); At(reject,patterns,x+112,y+106); At(clear,patterns,x+224,y+106)
        local h=wide and 340 or 491; if patterns:GetHeight()~=h then patterns:SetHeight(h) end
    end
    function patterns:ReviewDetails() return {count=currentScore or "unknown",percent=currentScore and currentScore*2 or "unknown",text=progressValue:GetText(),radialVisible=radial and radial:IsShown() or false} end
    local reflowing=false
    local function Reflow()
        if reflowing then return end; reflowing=true
        host:SetWidth(p:GetWidth()); LayoutRule()
        inspector:ClearAllPoints(); At(inspector,p,0,42+host:GetHeight()+30); inspector:SetWidth(p:GetWidth()); LayoutInspector()
        patterns:ClearAllPoints(); At(patterns,p,0,42+host:GetHeight()+30+inspector:GetHeight()+24); patterns:SetWidth(p:GetWidth()); patterns.galleryY=42+host:GetHeight()+30+inspector:GetHeight()+24
        LayoutPatterns()
        inspector.galleryY=42+host:GetHeight()+30; local height=patterns.galleryY+patterns:GetHeight()+20; if p:GetHeight()~=height then p:SetHeight(height) end
        reflowing=false
    end
    p:HookScript("OnSizeChanged",Reflow); Reflow()
    review.editor={host=host,inspector=inspector,patterns=patterns,state=state,scene=scene,match=match,buff=buff,width=widthSlider,split=split,drop=drop,progress=progress,reorder=reorder,setProgress=Progress,acceptArt=AcceptArt,
        scenario=function(v) observation.place=v; observation.combat=v=="dungeon" or v=="raid"; scene:SetValue(v=="dungeon" and "Dungeon" or v=="raid" and "Raid" or "Outside"); Render() end,
        inspectorWidth=function(v) widths[selected]=v; widthSlider:SetValue(v); PaintInspector() end,
        change=Change,undo=function() Step(undo,redo) end,redo=function() Step(redo,undo) end,
        reset=function() draft=CopyDraft(initial); baseline=CopyDraft(initial); undo,redo={},{}; observation={wellFed=false,place="none",combat=false,mounted=false,resting=false}; scene:SetValue("Outside"); drop:SetState("empty"); Progress(44); Render() end}
    return p:GetHeight()
end

function E.Build(page,ctx,p,review)
    if page=="Interaction" then return Interactions(ctx,p,review)
    elseif page=="Media & Color" then return Media(ctx,p,review)
    elseif page=="Editor Patterns" then return Editor(ctx,p,review) end
end

function E.Reset(review)
    if review.interaction then
        local r=review.interaction; r.reorder:EndDrag(false); r.tabs:SetValue("Appearance"); r.segments:SetValue("Bar"); r.slider:SetValue(36); r.range:SetValues(45,60); r.stepper:SetValue(4); r.resize:SetSize(178,60)
    end
    if review.editor then review.editor.reset() end
    if review.media then review.media.reset() end
end

function E.Pose(review,pose,scroll)
    local kind=pose.expansion
    local function Show(section)
        scroll:SetVerticalScroll(math.max(0,math.min(section.galleryY or 0,scroll:GetVerticalScrollRange())))
    end
    if pose.page=="Interaction" then
        local r=review.interaction
        local section=r.sections[pose.section or 1]; Show(section)
        if kind=="tabs" then r.tabs:ReviewChoose(3); r.segments:ReviewChoose(3); return {r.tabs,r.segments}
        elseif kind=="context" or kind=="context-submenu" or kind=="context-tooltip" then
            r.menu:OpenMenu()
            if kind=="context-submenu" then r.menu:ReviewChoose(3)
            elseif kind=="context-tooltip" then
                local row=r.menu:ReviewRow(2)
                if row then
                    if not r.menuTooltip then r.menuTooltip=C.Tooltip(r.ctx,row,{title="Duplicate",text="Create another copy of the scratch entry.",width=264}) end
                    return {r.menu,r.menuTooltip}
                end
            end
            return {r.menu}
        elseif kind=="tooltip" then return {r.tip}
        elseif kind=="confirm" then r.confirmation:Open(); return {r.confirmation}
        elseif kind=="slider-states" then
            r.slider:ResetThumbFeedback(); r.range:ResetThumbFeedback()
            r.range:SetValues(pose.overlap and 50 or 25, pose.overlap and 50 or 48)
            r.slider.slider:ReviewThumbState(pose.single)
            r.range:ReviewThumbState(pose.handle,pose.state)
            return {r.slider,r.range}
        elseif kind=="destructive-states" then r.destructiveStates(); return r.destructive
        elseif kind=="precision" then r.slider:ReviewPreview(48); r.slider:ReviewAccept(); r.range:ReviewPreview(55,60); r.range:ReviewAccept(); r.stepper:SetValue(20); return {r.slider,r.range,r.stepper}
        elseif kind=="drag-valid" or kind=="drag-invalid" then r.reorder:BeginDrag(2); r.reorder:MoveDrag(3,kind=="drag-valid"); return {r.reorder}
        elseif kind=="utility" then r.disclosure:SetExpanded(true); r.resize:SetSize(250,75); return {r.disclosure,r.tiles[2],r.resize}
        else return {r.tabs,r.segments} end
    elseif pose.page=="Media & Color" then
        local r=review.media
        if kind=="media" then
            local selector=r.selectors[pose.media]; Show(r.sections[pose.section]); r.edgeAnchor:Hide()
            if pose.edge then r.edgeAnchor:Show(); selector:ReviewOpenAt(r.edgeAnchor) else selector:OpenMenu() end
            if pose.category then selector:ReviewCategory(pose.category) end
            if pose.choose then selector:ReviewChoose(pose.choose) end
            if pose.query then selector:ReviewSearch(pose.query) end
            if pose.tooltip then selector:PrepareReviewTooltip() end
            return {selector}
        end
        Show(r.sections[5]); local picker=r.picker:Open()
        if kind~="color-expanded" then picker:SetExpanded(false) end
        if kind=="color-open" then picker:SetCollection("TwichUI")
        elseif kind=="color-expanded" then picker:SetExpanded(true)
        elseif kind=="color-repositioned" then picker:SetHex("#AC795A80")
        elseif kind=="color-hex" then picker:SetHex("#AC795A80")
        elseif kind=="color-favorite-save" then picker:SetHex("#AC795A80"); picker:SaveFavorite("Warm copper")
        elseif kind=="color-palette" then picker:SelectPalette("moonlitSlate")
        elseif kind=="color-favorite-select" then picker:SelectFavorite(1)
        elseif kind=="color-recent" then picker:SelectFavorite(1); picker:AcceptColor(); picker=r.picker:Open(); picker:SelectRecent(1)
        elseif kind=="color-favorite-remove" then picker:RemoveFavorite(1)
        elseif kind=="color-hsv" then picker:SetHSV(pose.hue,pose.saturation,pose.value); picker:SetOpacity(pose.opacity)
        elseif kind=="color-cancel" then picker:SetHex("#B8447FFF"); picker:Cancel(); return {r.picker} end
        return {r.picker}
    elseif pose.page=="Editor Patterns" then
        local r=review.editor
        if kind=="rule-match" then r.scenario("dungeon"); scroll:SetVerticalScroll(math.max(0,math.min(42+r.host:GetHeight()-scroll:GetHeight(),scroll:GetVerticalScrollRange()))); return {r.host}
        elseif kind=="rule-undo" then r.reorder:Move(2,-1); r.undo(); scroll:SetVerticalScroll(math.max(0,math.min(42+r.host:GetHeight()-scroll:GetHeight(),scroll:GetVerticalScrollRange()))); return {r.host,r.reorder}
        elseif kind=="inspector" then Show(r.inspector); r.inspectorWidth(265); return {r.inspector,r.width,r.split}
        elseif kind=="patterns" then Show(r.patterns); r.setProgress(pose.score); r.acceptArt(); return {r.patterns,r.drop,r.progress}
        else return {r.host} end
    end
end
