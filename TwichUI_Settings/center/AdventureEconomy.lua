local R = TwichUI
local K, S = R.SettingsKit, R.SettingsCenter
local U, C = S.Components, R.DesignComponents

local function Section(...)
    local names = {}
    for _, name in ipairs({...}) do names[name] = true end
    return function(row) return row.section and names[row.section:GetName()] == true end
end

local function Group(title, ...)
    return {title=title, rows={Section(...)}}
end

local function Register(key, spec)
    S.Register(key, function(w) U.Workspace(w, spec) end)
end

local function FishingSample(parent, width, height, w)
    local row = K.rowsById.fishingMode
    if not row or not row.choicePreview then return end
    local tileHeight=math.floor((height-16)/3)
    for i, mode in ipairs({{"immersive","Immersive"},{"compact","Compact"},{"classic","Classic"}}) do
        local value = mode[1]
        local card = U.Card(parent, 0, (i-1)*(tileHeight+8), width, tileHeight, function()
            if not S.reviewPrivacy and row:Enabled() and row:Shown() then row:GetSetting():SetValue(value); w:Refresh() end
        end, function() return row:GetSetting():GetValue() == value end)
        U.Text(card,mode[2],"controlLabel",12,8,width-30)
        local resize = row.choicePreview(card,value)
        if resize then resize(width,tileHeight) end
    end
end

local function MapSample(parent,width,height,kind)
    local panel = U.Panel(parent,0,0,width,height,"worked_iron")
    local material = panel:CreateTexture(nil,"ARTWORK")
    material:SetAllPoints(); material:SetTexture([[Interface\WorldMap\Elwynn\Elwynn1]])
    material:SetVertexColor(.65,.58,.46); material:SetAlpha(.5)
    local locations = {
        {"Crossroads",.25,.35,0.9,.72,.24},
        {"Training",.68,.59,.35,.76,.76},
        {"Meeting point",.44,.72,.93,.72,.39},
    }
    if kind == "guild" then
        locations={{"Arcanebloom",.25,.35,.36,.72,.92},{"Stoneshield",.68,.59,.36,.72,.92},{"Briarfang",.44,.72,.36,.72,.92}}
    elseif kind == "ping" then
        locations={{"Group ping",.52,.49,.93,.72,.39}}
    end
    local markers = {}
    for i, spot in ipairs(locations) do
        local marker = panel:CreateTexture(nil,"OVERLAY")
        if kind=="pin" and R.PinsLook and R.PinsLook.PIN_TEXTURE then
            marker:SetTexture(R.PinsLook.PIN_TEXTURE)
            marker:SetVertexColor(spot[4],spot[5],spot[6]);marker:SetSize(24,24)
        elseif kind=="ping" then
            marker:SetTexture(R.PATH..[[media\textures\map-pin.tga]])
            marker:SetVertexColor(spot[4],spot[5],spot[6]);marker:SetSize(30,30)
        else
            marker:SetColorTexture(spot[4],spot[5],spot[6],1);marker:SetSize(12,12)
        end
        marker:SetPoint("CENTER",panel,"TOPLEFT",width*spot[2],-height*spot[3])
        local label = U.Text(panel,spot[1],"controlLabel",math.max(4,math.min(width-138,width*spot[2]-65)),height*spot[3]+15,134)
        label:SetJustifyH("CENTER")
        markers[i] = {marker=marker,label=label}
    end
    local function Paint()
        if kind == "npc" and R.NpcPrefs then
            for _, item in ipairs(markers) do
                local size = (tonumber(R.NpcPrefs.Get("iconSize")) or 100)*.1
                item.marker:SetSize(size,size)
            end
        elseif kind == "pin" and R.PinsLook and R.PinsLook.MapText then
            for _, item in ipairs(markers) do R.PinsLook.MapText.Apply(item.label) end
        end
    end
    U.OnRefresh(parent,Paint); Paint()
    return panel
end

local function PinSample(parent,width,height,w)
    local map=MapSample(parent,width,math.min(280,height),"pin")
    if w.page=="pins" then
        U.Button(parent,"Map pings",0,294,width,function() U.Go("pings") end,"secondary",34)
        U.Button(parent,"Pin appearance",0,336,width,function() U.Go("pinsLook") end,"secondary",34)
    elseif w.page=="pinsLook" then
        local PL=R.PinsLook
        local panel=CreateFrame("Frame",nil,parent,"BackdropTemplate")
        U.Place(panel,parent,8,10,width-16,250)
        local texts={}
        for i,role in ipairs({"title","name","meta","name","meta","name","meta"}) do
            texts[i]=PL.Text(panel,"GameFontNormal",role)
        end
        local selected="map"
        local function Paint()
            if selected=="map" then return end
            local look=selected=="manager" and PL.Look or selected=="new" and PL.EditorLook or PL.MenuLook
            local inset=math.max(12,PL.Surface(look,panel)+5)
            local data=selected=="new" and {"New pin","Meeting point","Name","Elwynn Forest","Location","Personal pin","Color"}
                or selected=="broker" and {"Map Pins","Crossroads","Elwynn Forest","Training","Stormwind City","Meeting point","Group pin"}
                or {"Your pins","Crossroads","Elwynn Forest","Training","Stormwind City","Meeting point","Group pin"}
            local rowHeight=math.max(30,PL.RowHeight())
            local y=inset
            for i,text in ipairs(texts) do
                text:SetText(data[i]);U.Place(text,panel,inset,y,width-16-2*inset)
                y=y+(i==1 and rowHeight+8 or i%2==0 and rowHeight*.54 or rowHeight*.8)
            end
        end
        function w:OnPreviewTabChanged(key)
            selected=key;map:SetShown(key=="map");panel:SetShown(key~="map");Paint()
        end
        U.OnRefresh(parent,Paint);w:OnPreviewTabChanged("map")
    end
end
local function NpcSample(parent,width,height) MapSample(parent,width,height,"npc") end
local function PingSample(parent,width,height) MapSample(parent,width,height,"ping") end
local function GuildSample(parent,width,height) MapSample(parent,width,height,"guild") end

local function ChronicleSample(parent,width,height)
    local A, style = R.ChronicleAppearance, R.ChronicleStyle
    if not (A and style) then return end
    A.Prepare()
    local palette=A.palette
    local page=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    U.Place(page,parent,12,0,width-24,height)
    style.Frame(page,width-24,height,palette)
    local function Label(template,role,color,text)
        local fs=A.Text(page,template,role,color)
        fs:SetText(text);fs:SetWordWrap(true)
        return fs
    end
    local heading=Label("GameFontNormalLarge","title",palette.titleText,"Journey Chronicle")
    local day=Label("GameFontHighlightSmall","meta",palette.stone,"Today · 3:45 PM")
    local entry=Label("GameFontNormal","heading",palette.text,"Arrived in a new zone")
    local note=Label("GameFontHighlightSmall","body",palette.textDim,"A quiet entry for your character.")
    local function Paint()
        A.Sync(); A.Prepare()
        local inset = A.Surface(page)
        local inner = math.max(40,width-24-2*inset)
        local y=inset
        for _,text in ipairs({heading,day,entry,note}) do
            U.Place(text,page,inset,y,inner)
            y=y+text:GetStringHeight()+8
        end
    end
    U.OnRefresh(parent,Paint); Paint()
end

local function NavigationSample(parent,width,height,w)
    local NF,NP=R.NavFrame,R.NavPrefs
    if not (NF and NP) then return end
    local preview=NF.New(true,"TwichUISettingsCenterNavigationSample"..w.page)
    local f=preview.f
    f:SetParent(parent);f:SetClampedToScreen(false)
    f:ClearAllPoints();f:SetPoint("CENTER",parent,"CENTER",0,52)
    local arrow=parent:CreateTexture(nil,"ARTWORK")
    arrow:SetTexture(R.PATH..[[media\textures\nav-arrow-bronze]])
    local distance=U.Text(parent,"40 yd","body",(width-80)/2,250,80)
    distance:SetJustifyH("CENTER")
    local trail=U.Panel(parent,0,0,width,220,"worked_iron")
    local painter=R.NavPaint.New(trail)
    U.Text(trail,"Sample route shape","sectionTitle",12,12,width-24)
    local mode="overview"
    local function Paint()
        local showTrail=mode=="trail"
        trail:SetShown(showTrail);f:SetShown(not showTrail);arrow:SetShown(not showTrail);distance:SetShown(not showTrail)
        if showTrail then
            local xs,ys={},{}
            for i,p in ipairs({{.09,.72},{.24,.38},{.45,.6},{.67,.29},{.83,.68},{.92,.47}}) do xs[i],ys[i]=width*p[1],-220*p[2] end
            local r,g,b=NP.Rgb(NP.Get("trailColor"));local a=NP.Get("trailOpacity")/100;local thickness=NP.Get("trailWidth")
            painter:Begin()
            if NP.Get("trailStyle")=="dots" then
                local dx,dy={},{}
                local n=R.NavPaint.Ants(xs,ys,#xs,12,0,200,dx,dy)
                for i=1,n do painter:Dot(dx[i],dy[i],thickness+3,r,g,b,a) end
            else
                for i=1,#xs-1 do painter:Line(xs[i],ys[i],xs[i+1],ys[i+1],r,g,b,a,thickness) end
            end
            painter:End()
        else
            preview:Style();preview:Update(NF.SAMPLE)
            f:SetScale(math.min(f:GetScale(),(width-12)/f:GetWidth(),(height-90)/f:GetHeight()))
            local size=math.min(76,40*NP.Get("arrowScale")/100)
            arrow:SetSize(size,size);arrow:SetPoint("CENTER",parent,"CENTER",0,-67)
            arrow:SetRotation(math.rad(35));arrow:SetVertexColor(NP.Rgb(NP.Get("arrowColor")))
            preview:Show()
        end
    end
    function w:OnPreviewTabChanged(key) mode=key;Paint() end
    U.OnRefresh(parent,Paint);Paint()
    if w.page=="navigation" and K.pages.navigationLook then
        U.Button(parent,"Navigation appearance",0,height+10,width,function() U.Go("navigationLook") end,"secondary",34)
    end
end

-- Adventure features keep their original route identity and dedicate the left
-- inspector to a single task while the adjacent gameplay sample stays visible.
local function Tab(key,label,...)
    return {key=key,label=label,groups={...}}
end
local function Rows(title,...)
    return {title=title,rows={...}}
end
local function AdventurePage(key,spec)
    S.Register(key,function(w)
        U.ConfigurationWorkspace(w,spec)
    end)
end

AdventurePage("fishing",{
    previewTitle="Fishing Mode · choose your view",preview=FishingSample,previewHeight=570,
    tabs={
        Tab("overview","Overview",Group("Start fishing","Fishing","Fishing Mode"),Group("Your session","Fishing session","Fishing keys")),
        Tab("assistance","Assistance",Group("Equipment and catches","Fishing assistance","Lures and containers"),Group("Catch estimates","Estimated values")),
        Tab("presentation","Presentation",Group("Camera and transitions","Camera","Presentation effects"),Group("Interface fading","Interface fading","Interface integrations")),
        Tab("hud","HUD",Group("On-screen information","Fishing HUD","HUD sizing and placement")),
    },
})
AdventurePage("chronicle",{
    previewTitle="Your private journal · sample entry",preview=ChronicleSample,previewHeight=420,
    tabs={
        Tab("overview","Overview",Rows("Your Chronicle","chronicle","chronicle:journey-chronicle","welcomeBack","chronicleClock")),
        Tab("recording","Recording",Group("Moments to remember","Automatic entries")),
        Tab("appearance","Appearance",Group("Customize the journal","Appearance")),
    },
})
AdventurePage("chronicleLook",{
    previewTitle="Sample Chronicle entry",preview=ChronicleSample,previewHeight=420,
    tabs={
        Tab("surface","Surface",Group("Journal surface","The Chronicle window","Background","Border")),
        Tab("type","Typography",Group("Text and spacing","Typography")),
        Tab("details","Accents",Group("Entry details","Controls and accents")),
    },
})
AdventurePage("pins",{
    previewTitle="Sample personal and group pins",preview=PinSample,previewHeight=380,
    tabs={
        Tab("overview","Overview",Group("Your pins","Party pins","Waypoint commands"),Group("Place and find pins","Placing and showing")),
        Tab("alerts","Alerts",Group("Data bar and alerts","Data bar","Sound")),
        Tab("appearance","Appearance",Group("Pin window","Appearance")),
    },
})
AdventurePage("pings",{
    previewTitle="Sample group map marker",preview=PingSample,previewHeight=300,
    tabs={
        Tab("sending","Sending",Group("Sending and receiving","Map pings")),
        Tab("alerts","Alerts",Group("Incoming alert","Marker and sound")),
        Tab("activity","Activity",Group("Recent activity","Recent pings","Try and reset")),
    },
})
AdventurePage("pinsLook",{
    previewTitle="Pin appearance preview",preview=PinSample,previewHeight=300,
    tabs={
        Tab("map","Map names",Group("Map names","Map text")),
        Tab("manager","Pin window",Group("Pin manager","Window appearance")),
        Tab("new","New pin",Group("Create and rename pins","New pin window appearance")),
        Tab("broker","Data bar",Group("Data bar menu","Data bar menu appearance")),
    },
})
AdventurePage("navigation",{
    previewTitle="Sample route instruction",preview=NavigationSample,previewHeight=330,
    tabs={
        Tab("overview","Overview",Group("Start navigating","Navigation","How to start"),Group("On-screen guidance","What it shows")),
        Tab("travel","Travel",Group("Travel options","Getting there"),Group("Flight behavior","Flights")),
        Tab("arrival","Arrival",Group("Arrival and rerouting","Arriving and leaving the route")),
    },
})
AdventurePage("navigationLook",{
    previewTitle="Navigation appearance preview",preview=NavigationSample,previewHeight=330,
    tabs={
        Tab("placement","Placement",Group("Frame placement","Preview","Frame and arrow")),
        Tab("type","Text",Group("Instruction and destination","Text")),
        Tab("trail","Trail",Group("Map trail","The trail")),
        Tab("surface","Surface",Group("Guide surface","Frame theme","Frame background and border")),
    },
})
Register("npcs",{
    previewTitle="Sample vendor and trainer markers",preview=NpcSample,
    quick={"npcMap","npcs:your-list","npcMapIconSize","npcMapReports"},
    groups={Group("Marker presentation","How they show"),{title="Services on the map",rows=function(row) return row.id:match("^npcMapShow") ~= nil or row.id == "npcMapTrainerClass" end}},
})
Register("npcsList",{
    quick={"npcsList:in-your-list","npcMapReceive"},
    groups={Group("Manage who receives records","Sharing"),Group("Debug and remove","Checking what the game reports","Remove")},
})
Register("guildLocations",{
    intro="Choose what guildmates can see and how often your position updates.",
    previewTitle="Example guild map markers",preview=GuildSample,
    quick={"guildLocationsState","guildLocationsInterval"},
    groups={Group("Connection and current status","Right now")},
})
Register("restedxp",{
    intro="Customize the installed RestedXP guide and its waypoint arrow.",
    quick={"restedxpSkin","restedxp:restedxp-availability","restedxp:guide-window-look","restedxp:twichui-look-in-restedxp"},
    groups={Group("Guide and quest tracker visibility","Map waypoint","Show and hide automatically","EllesmereUI quest tracker"),
        Group("Reading the guide","Text","Current step","Header and footer","Text size","Spacing","Scroll bar"),
        Group("Guide window","Window background and border"),Group("Waypoint","Waypoint arrow"),
        Group("Timers","Timer bars","Timer bar background and border")},
})

local function KnowledgeCollection(parent,width,w)
    local KN=R.NpcKnowledge
    local panel=U.Panel(parent,0,0,width,352)
    local query=""
    local start,refresh=1,nil
    local search=C.Input(w.ctx,panel,width-28,"",function(value) query=value;start=1;if refresh then refresh() end end)
    U.Place(search,panel,14,12,width-28,32)
    U.Text(panel,"Name and location","controlLabel",14,53,width*.53)
    U.Text(panel,"Service","controlLabel",width*.57,53,width*.24)
    U.Text(panel,"Source","controlLabel",width-92,53,80)
    local rows={}
    for i=1,5 do
        local row=CreateFrame("Frame",nil,panel)
        U.Place(row,panel,14,78+(i-1)*42,width-28,39)
        local name=U.Text(row,"","body",0,2,width*.51)
        local zone=U.Text(row,"","supporting",0,21,width*.51)
        local service=U.Text(row,"","body",width*.57-14,8,width*.24)
        local source=U.Text(row,"","supporting",width-106,9,80)
        rows[i]=function(value)
            row:SetShown(value~=nil)
            if value then name:SetText(value.name);zone:SetText(value.zone);service:SetText(value.role);source:SetText(KN.SourceWord(value)) end
        end
    end
    local summary=U.Text(panel,"","supporting",14,292,width-220)
    local prev=U.Button(panel,"Previous",width-212,284,96,function() start=math.max(1,start-5);refresh() end,"secondary",28)
    local more=U.Button(panel,"Next",width-108,284,94,function() start=start+5;refresh() end,"secondary",28)
    U.Button(panel,"Manage records and sharing",14,317,width-28,function() U.Legacy(w.page) end,"secondary",27)
    refresh=function()
        local list=KN.Filter({text=query})
        start=math.min(start,math.max(1,math.floor((#list-1)/5)*5+1))
        for i,paint in ipairs(rows) do paint(list[start+i-1]) end
        summary:SetText(#list>0 and ("%d–%d of %d"):format(start,math.min(start+4,#list),#list) or "No matching NPCs.")
        prev:SetEnabled(start>1);more:SetEnabled(start+4<#list)
    end
    U.OnRefresh(parent,refresh);refresh()
    return 352
end

Register("npcsKnowledge",{
    intro="Search the vendors, trainers and services you have recorded or received from other users.",
    collection=KnowledgeCollection,
    fallback="Area and service filters, record sharing and removal",
})
