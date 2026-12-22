local R = TwichUI
local K, S = R.SettingsKit, R.SettingsCenter
local U, C = S.Components, R.DesignComponents

local function Section(...)
    local names = {}
    for _, name in ipairs({...}) do names[name] = true end
    return function(row) return row.section and names[row.section:GetName()] == true end
end

local function Group(title, ...)
    return {title=title, rows=Section(...)}
end

local function Register(key, spec)
    S.Register(key, function(w) U.Workspace(w, spec) end)
end

local function FishingSample(parent, width, height)
    local row = K.rowsById.fishingMode
    if not row or not row.choicePreview then return end
    local tileWidth = math.floor((width - 16) / 3)
    for i, mode in ipairs({{"immersive","Immersive"},{"compact","Compact"},{"classic","Classic"}}) do
        local value = mode[1]
        local card = U.Card(parent, (i-1)*(tileWidth+8), 0, tileWidth, height, function()
            if row:Enabled() and row:Shown() then row:GetSetting():SetValue(value) end
        end, function() return row:GetSetting():GetValue() == value end)
        U.Text(card,mode[2],"controlLabel",10,8,tileWidth-32)
        local resize = row.choicePreview(card,value)
        if resize then resize(tileWidth,height) end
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
        marker:SetColorTexture(spot[4],spot[5],spot[6],1)
        marker:SetPoint("CENTER",panel,"TOPLEFT",width*spot[2],-height*spot[3])
        marker:SetSize(10,10)
        if kind ~= "npc" then marker:SetRotation(math.pi/4) end
        local label = U.Text(panel,spot[1],"controlLabel",width*spot[2]+9,height*spot[3]-10,math.max(80,width*(1-spot[2])-18))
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
end

local function PinSample(parent,width,height) MapSample(parent,width,height,"pin") end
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
    local NF=R.NavFrame
    if not NF then return end
    local preview=NF.New(true,"TwichUISettingsCenterNavigationSample"..w.page)
    local f=preview.f
    f:SetParent(parent)
    f:SetClampedToScreen(false)
    f:SetPoint("CENTER",parent,"CENTER")
    local function Paint()
        preview:Style()
        preview:Update(NF.SAMPLE)
        f:SetScale(math.min(f:GetScale(),(width-12)/f:GetWidth(),(height-12)/f:GetHeight()))
        preview:Show()
    end
    U.OnRefresh(parent,Paint);Paint()
end

Register("fishing",{
    intro="Choose how a fishing session looks and what your Fishing key prepares.",
    previewTitle="Compare fishing modes",preview=FishingSample,
    groups={
        {title="Start fishing",rows={"fishingEnabled","fishing:try-fishing-mode","fishing:key-bindings","fishing:fishing-journal"}},
        Group("Session and shortcuts","Fishing keys","Fishing session","Fishing Mode"),
        Group("Equipment and catches","Fishing assistance","Lures and containers"),
        Group("On-screen information","Fishing HUD","HUD sizing and placement"),
        Group("Camera and interface","Camera","Presentation effects","Interface fading","Interface integrations"),
        Group("Catch valuation","Estimated values"),
    },
})
Register("chronicle",{
    previewTitle="Sample Chronicle entry",preview=ChronicleSample,
    quick={"chronicle","chronicle:journey-chronicle","welcomeBack","chronicle:chronicle-appearance"},
    groups={Group("Moments to remember","Automatic entries")},
})
Register("chronicleLook",{
    previewTitle="Sample Chronicle entry",preview=ChronicleSample,
    quick={"chronicleLook:chronicle-window","chronicleFont","chronicleTitleColor","chronicleWindowOpacity"},
    groups={Group("Journal surface","Background","Border"),Group("Text and spacing","Typography"),Group("Entry details","Controls and accents")},
})
Register("pins",{
    previewTitle="Sample map pins",preview=PinSample,
    quick={"partyPins","pins:your-pins","pinsWayAlso"},
    groups={Group("Place and find pins","Placing and showing","Waypoint commands"),Group("Data bar and alerts","Data bar","Sound"),Group("Pin window","Appearance")},
})
Register("pings",{
    previewTitle="Sample group map marker",preview=PingSample,
    quick={"mapPings","pinsPingGesture","pings:ping-the-map"},
    groups={Group("Sending and receiving","Map pings"),Group("Incoming alert","Marker and sound"),Group("Recent activity","Recent pings","Try and reset")},
})
Register("pinsLook",{
    previewTitle="Sample map labels",preview=PinSample,
    quick={"pinsMapFont","pinsMapSize","pinsMapColor"},
    groups={Group("Map names","Map text"),Group("Pin manager","Window appearance"),Group("Create and rename pins","New pin window appearance"),Group("Data bar menu","Data bar menu appearance")},
})
Register("navigation",{
    intro="Guide your travel using map pins, a waypoint or a coordinate.",
    previewTitle="Sample route instruction",preview=NavigationSample,
    quick={"navigation","navigationAutoStart","navigation:walking-maps"},
    groups={Group("On-screen guidance","What it shows"),Group("Travel options","Getting there"),Group("Flight behavior","Flights"),Group("Arrival and rerouting","Arriving and leaving the route")},
})
Register("navigationLook",{
    intro="Use the in-game sample to see the arrow, frame and trail together.",
    previewTitle="Sample navigation frame",preview=NavigationSample,
    quick={"navigationLook:preview","navigationFrameScale","navigationArrowScale","navigationArrowColor"},
    groups={Group("Frame placement","Frame and arrow"),Group("Instruction and destination","Text"),Group("Map trail","The trail"),Group("Guide surface","Frame theme","Frame background and border")},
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
