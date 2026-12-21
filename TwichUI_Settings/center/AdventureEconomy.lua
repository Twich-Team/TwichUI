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

local function LootSample(kind)
    return function(parent,width,height)
        local cards = R.LootCards
        local card = cards.NewCard(parent,{preview=true})
        card:SetPoint("CENTER")
        local function Paint()
            local h = cards.Draw(card,cards.SampleView(kind))
            card:SetScale(math.min((width-12)/card:GetWidth(),(height-12)/h,R.LootRolls.Get("scale")/100))
            card.body:EnableMouse(false); card.iconHit:EnableMouse(false); card.close:EnableMouse(false); card.toggle:EnableMouse(false)
            for _, button in pairs(card.buttons) do button:EnableMouse(false) end
        end
        U.OnRefresh(parent,Paint); Paint()
    end
end

-- Safe examples of how configuration affects the map's marker and name.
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

Register("lootRolls",{
    previewTitle="Sample loot roll",preview=LootSample("manual"),
    quick={"lootRolls","lootRolls:preview-a-sample-roll","lootRolls:place-the-cards","lootRollsScale"},
    groups={Group("Card details","What a card shows","Size and place"),Group("Countdown appearance","Countdown bar"),Group("Winning a roll","Victory Celebration")},
})
Register("restock",{
    intro="Keep your chosen supplies at their target quantities when you visit a merchant.",
    quick={"restock","restockMode","restock:restock-items","restock:on-your-list"},
    groups={Group("Purchasing limits and confirmation","Vendor restocking"),Group("Purchase review appearance","Question window appearance")},
})
Register("junkMarking",{
    quick={"workshopVendorJunk","junkMarking:item-advisor-service"},
    collection=U.RuleEditors.junk,
    fallback="Rule management and item test tools",
    groups={Group("Marking rules","Marking rules"),Group("Protected items","Protections")},
})
Register("workshop",{
    quick={"workshopEnabled","workshop:workshop-window","workshop:workshop-options","workshopLoadOnLogin"},
    groups={Group("Estimates","Price preferences"),Group("Sell drafts","Auction House"),Group("Market observations","Market Data"),Group("Crafting plans","Crafting & Shopping")},
    fallback="Tooltip Designer",
})
Register("auction",{
    intro="Choose how TwichUI assists when selling items and collecting gold from mail.",
    quick={"auctionPosting","mailGoldSummary"},
    groups={Group("Price and mail totals","Pricing and totals explained")},
})

-- Priority lists can be inspected, reordered and paused here. Detailed editors remain
-- available through their explicit link for condition and destination changes.
-- The transfer controller accepts a single move to an absolute priority. Recover
-- that move from ReorderList's proposed sequence and validate the saved order.
local function FindPriorityMove(previous, proposed)
    if #previous ~= #proposed then return end
    local first
    for index,item in ipairs(previous) do
        if item.id ~= proposed[index].id then first=index;break end
    end
    if not first then return end
    local function Matches(from,to)
        local ids={}
        for i,item in ipairs(previous) do ids[i]=item.id end
        table.insert(ids,to,table.remove(ids,from))
        for i,id in ipairs(ids) do if id~=proposed[i].id then return false end end
        return true
    end
    for i=first+1,#previous do
        if previous[first].id==proposed[i].id and Matches(first,i) then return first,i end
        if previous[i].id==proposed[first].id and Matches(i,first) then return i,first end
    end
end

local function TransferCollection(parent,width,w,editRules)
    local MI=R.MagicInventory
    local panel=U.Panel(parent,0,0,width,316)
    U.Section(panel,"Transfer rules by priority",14,12,width-28)
    local status=U.Text(panel,"","supporting",14,39,width-28)
    local start,perPage=1,5
    local list,refresh,current,signature,profile,reviewSample
    local modelOrder
    local function Order(rules)
        local ids={}
        for i,rule in ipairs(rules) do ids[i]=rule.id end
        return table.concat(ids,",")
    end
    local function Generation()
        return R.Profiles and R.Profiles.Generation() or 0
    end
    local function Commit(id,position)
        if not S.reviewPrivacy and not reviewSample and profile==Generation() and modelOrder==Order(MI.Rules()) then
            MI.MoveRuleTo(id,position)
        end
        signature=nil;refresh()
    end

    list=C.ReorderList(w.ctx,panel,width-28,{},function(proposed)
        local from,to=FindPriorityMove(current or {},proposed)
        if from then Commit(current[from].id,start+to-1)
        else signature=nil;refresh() end
    end,{
        editorWidth=150,
        createEditor=function(cell)
            cell.toggle=U.Place(C.Check(w.ctx,cell,"Enabled",false,function(value)
                local item=cell.item
                if item and not item.sample and not S.reviewPrivacy and profile==Generation() then
                    local ok,why=MI.SetRuleEnabled(item.id,value)
                    if not ok and why then R.Print("%s",why) end
                end
                signature=nil;refresh()
            end,true,{externalState=true}),cell,0,3,148,28)
        end,
        bindEditor=function(cell,item)
            cell.item=item
            cell.toggle:SetValue(item.enabled)
            cell.toggle:SetEnabled(not item.sample)
        end,
    })
    U.Place(list,panel,14,62,width-28)
    local back=U.Button(panel,"Previous",width-212,273,96,function()
        list:EndDrag(false);reviewSample=nil
        start=math.max(1,start-(perPage-1));signature=nil;refresh()
    end,"secondary",30)
    local nextPage=U.Button(panel,"Next",width-108,273,94,function()
        list:EndDrag(false);reviewSample=nil
        start=start+perPage-1;signature=nil;refresh()
    end,"secondary",30)
    U.Button(panel,"Edit transfer rules",14,273,width-240,editRules,"primary",30)
    refresh=function()
        local rules=MI.Rules()
        local actualOrder=Order(rules)
        local actualProfile=Generation()
        if profile~=actualProfile then start,reviewSample=1,nil end
        profile,modelOrder=actualProfile,actualOrder
        if reviewSample then
            rules={
                {id="review-mail",name="Mail cloth to an alt",enabled=true,sample=true},
                {id="review-bank",name="Deposit herbs in bank",enabled=true,sample=true},
                {id="review-guild",name="Store ore in guild bank",enabled=false,sample=true},
            }
        end
        start=math.max(1,math.min(start,math.max(1,#rules-perPage+1)))
        local entries,parts={},{}
        for i=start,math.min(start+perPage-1,#rules) do
            local rule=rules[i]
            local label=i..". "..rule.name
            entries[#entries+1]={id=rule.id,label=label,enabled=rule.enabled,sample=rule.sample,
                icon=[[Interface\Icons\INV_Misc_Bag_08]]}
            parts[#parts+1]=rule.id..":"..label..":"..tostring(rule.enabled)
        end
        local key=actualProfile.."|"..actualOrder.."|"..tostring(reviewSample).."|"..table.concat(parts,"|")
        if key~=signature then
            signature,current=key,entries
            list:SetEntries(entries)
        end
        status:SetText(reviewSample and "Review example · changes are not saved." or (#rules>0 and
            ("%d–%d of %d · Drag handles or use arrows to set priority."):format(start,math.min(start+perPage-1,#rules),#rules)
            or "No rules are configured. Open the rule editor to create one."))
        back:SetEnabled(not reviewSample and start>1)
        nextPage:SetEnabled(not reviewSample and start+perPage-1<#rules)
        -- At a page boundary the arrow still makes the adjacent absolute move.
        -- Interior arrows use the collection's normal one-move proposal.
        for i,item in ipairs(current) do
            local row=list.rows[i]
            local function Arrow(delta)
                local index=i+delta
                if index>=1 and index<=#current then list:Move(i,delta)
                elseif start+i-1+delta>=1 and start+i-1+delta<=#rules then
                    Commit(item.id,start+i-1+delta)
                end
            end
            if not row.transferRefreshHook then
                row.transferRefreshHook=true
                row.handle:HookScript("OnDragStop",function() refresh() end)
            end
            row.up:SetEnabled(i>1 or start>1)
            row.down:SetEnabled(i<#current or start+i-1<#rules)
            row.up:SetScript("OnClick",function() Arrow(-1) end)
            row.down:SetScript("OnClick",function() Arrow(1) end)
        end
    end
    U.OnRefresh(parent,refresh);refresh()
    w.review.drag=function()
        if #list:GetEntries()<2 or S.reviewPrivacy then
            reviewSample=true;start=1;signature=nil;refresh()
        end
        S.Reveal(list.rows[1])
        if not list:BeginDrag(1) then return false end
        return list:MoveDrag(2,true)
    end
    w.review.dragClear=function()
        list:EndDrag(false)
        reviewSample=nil;signature=nil;refresh()
        return true
    end
    w:HookScript("OnHide",function()
        if reviewSample then list:EndDrag(false);reviewSample=nil;signature=nil;refresh() end
    end)
    function w:TransferReviewDetails()
        local details=list:ReviewDetails()
        details.savedOrder=Order(MI.Rules())
        details.sample=reviewSample==true
        return details
    end
    return 316
end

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

Register("restockItems",{
    intro="Add a carried item, enter its target quantity, and put the most important supplies first.",
    collection=function(...) return U.CollectionEditors.restock(...) end,
})
Register("lootRules",{
    intro="Rules are checked in order. Automatic decisions are shown on a countdown that you can stop.",
    previewTitle="Sample automatic countdown", preview=LootSample("auto"),
    quick={"lootRollsAuto","lootRollsPaused","lootRollsAutoNeed","lootRollsAutoUpgrade"},
    collection=U.RuleEditors.loot,
    fallback="Rule templates and complete rule management",
})
Register("magicInventory",{
    intro="Review proposed mail, bank and guild bank moves in-game before taking action.",
    quick={"magicInventory"},collection=function(parent,width,w)
        local editor
        local priority=TransferCollection(parent,width,w,function() if editor then S.Reveal(editor) end end)
        editor=CreateFrame("Frame",nil,parent)
        U.Place(editor,parent,0,priority+12,width,1)
        local height=U.RuleEditors.transferDetails(editor,width,w)
        editor:SetHeight(height)
        w.review.transferEditor=function()
            if w.review.sampleTransferDraft and not w.review.sampleTransferDraft() then return false end
            S.Reveal(editor);return true
        end
        return priority+12+height
    end,
    fallback="New destinations and guild bank arrangement",
})
Register("npcsKnowledge",{
    intro="Search the vendors, trainers and services you have recorded or received from other users.",
    collection=KnowledgeCollection,
    fallback="Area and service filters, record sharing and removal",
})
