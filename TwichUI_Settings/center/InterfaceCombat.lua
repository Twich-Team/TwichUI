-- Map and combat workspaces. Settings are routed through their canonical row
-- descriptors; examples have their own frames and never acquire live units.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local function Register(key, spec)
    S.Register(key, function(w) U.Workspace(w, spec) end)
end
local function Section(name)
    return function(row) return row.section and row.section:GetName() == name end
end

-- Select an appearance part either on the sample or from the inspector.
-- Keep every canonical control on a stable, searchable tab, including resets.
local function Studio(key,spec)
    S.Register(key,function(w)
        local page=K.pages[key]; w.hasWorkspace=true
        local width=w.width
        local left=math.floor((width-14)*.56)
        local right=width-left-14
        local top=0
        local used={}
        local function Add(parent,id,x,y,fw)
            if not K.rowsById[id] or used[id] then return 0 end
            local f,h=U.Field(parent,id,x,y,fw)
            if f then used[id]=true; return h+7,f end
            return 0
        end
        for i,id in ipairs(spec.quick or {}) do
            local fw=(width-12*(#spec.quick-1))/#spec.quick
            Add(w,id,(i-1)*(fw+12),4,fw)
            top=48
        end
        if page.children and #page.children>0 then
            local bw=math.min(200,(width-12*(#page.children-1))/#page.children)
            for i,child in ipairs(page.children) do
                local route=child.key
                U.Button(w,child.nav or child.name,(i-1)*(bw+12),top,bw,function() U.Go(route) end)
            end
            top=top+43
        end
        local canvas=U.Panel(w,0,top,left,372)
        U.Section(canvas,spec.previewTitle or "Preview",14,12,left-28)
        local viewport=U.Panel(canvas,12,45,left-24,314,"worked_iron")
        local inspector=U.Panel(w,left+14,top,right,372)
        U.Section(inspector,"Appearance inspector",14,12,right-28)
        local tabs,byId={},{}
        local all={}
        for _,group in ipairs(type(spec.groups)=="function" and spec.groups() or spec.groups or {}) do
            local tab={title=group.title,rows={}}
            for _,id in ipairs(group.rows) do
                if type(id)=="string" and id:sub(1,1)~="~" then tab.rows[#tab.rows+1]=id
                else
                    for _,row in ipairs(page.rows) do
                        if type(id)=="function" and id(row) or type(id)=="string" and row.id:lower():find(id:sub(2):lower(),1,true) then
                            tab.rows[#tab.rows+1]=row.id
                        end
                    end
                end
            end
            all[#all+1]=tab
        end
        local tabUsed={}
        for _,tab in ipairs(all) do for _,id in ipairs(tab.rows) do tabUsed[id]=true end end
        local extra={title="More settings",rows={}}
        for _,row in ipairs(page.rows) do
            if not used[row.id] and not tabUsed[row.id] and ({checkbox=true,dropdown=true,slider=true,swatch=true,button=true,status=true,link=true})[row.kind] then
                extra.rows[#extra.rows+1]=row.id
            end
        end
        if #extra.rows>0 then all[#all+1]=extra end
        local active=1
        local collection,bodyY
        local function Layout()
            local tab=tabs[active]
            local y=0
            for i,t in ipairs(tabs) do
                t.button:SetSelected(i==active)
                if t.body then t.body:SetShown(i==active) end
            end
            if tab then
                for _,entry in ipairs(tab.fields) do
                    local visible=entry.row:Shown()
                    entry.frame:SetShown(visible)
                    if visible then U.Place(entry.frame,tab.body,0,y); y=y+entry.height end
                end
                tab.body:SetHeight(math.max(1,y))
            end
            local panelH=math.max(372,(bodyY or 118)+y+14)
            inspector:SetHeight(panelH)
            local bottom=top+panelH+12
            if collection then U.Place(collection,w,0,bottom); bottom=bottom+collection:GetHeight()+12 end
            w:SetHeight(bottom)
        end
        local function Select(i)
            if not tabs[i] then return false end
            active=i; Layout(); return true
        end
        for i,tab in ipairs(all) do
            local fields={}
            local body=CreateFrame("Frame",nil,inspector)
            U.Place(body,inspector,14,118,right-28,1)
            for _,id in ipairs(tab.rows) do
                local h,f=Add(body,id,0,0,right-28)
                if f then
                    byId[id]=#tabs+1
                    fields[#fields+1]={frame=f,row=K.rowsById[id],height=h}
                end
            end
            if #fields>0 then
                local n=#tabs+1
                local bw=(right-38)/2
                local button=U.Button(inspector,tab.title,14+((n-1)%2)*(bw+10),42+math.floor((n-1)/2)*34,bw,function() Select(n) end,"secondary",30)
                tabs[n]={body=body,fields=fields,button=button}
            end
        end
        bodyY=50+math.ceil(#tabs/2)*34
        for _,tab in ipairs(tabs) do U.Place(tab.body,inspector,14,bodyY,right-28) end
        w.hasAppearanceInspector=true
        w.selectRow=function(id) if byId[id] then Select(byId[id]) end end
        w.review.selectInspector=function(i) return Select(tonumber(i) or 1) end
        spec.preview(viewport,left-24,314,w)
        if spec.collection then
            collection=CreateFrame("Frame",nil,w); collection:SetSize(width,1)
            spec.collection(collection,width,w)
        end
        U.OnRefresh(w,Layout); Layout()
    end)
end

Register("mapToolbar", {
    intro = "Choose the tools that appear along the top of the world map.",
    quick = { "pinsToolbar" },
    groups = {
        { title = "Find a vendor or trainer", rows = { "pinsNpcSearch", "pinsNpcFilter" }, description = "The search and filters share your collected NPC knowledge." },
    },
    previewTitle = "Map tools", preview = function(parent, width, height, w)
        local tools = { {"mapPins", "Personal pin"}, {"profilesSharing", "Group pin"}, {"mapToolbar", "Group ping"}, {"mapsNavigation", "Navigate"}, {"vendors", "NPC search"} }
        local tileWidth = (width - 24) / #tools
        local labels = {}
        for i, tool in ipairs(tools) do
            local x = 12 + (i - 1) * tileWidth
            local icon = U.Icon(parent, tool[1], x + tileWidth / 2 - 16, 14, 32)
            local label = U.Text(parent, tool[2], "caption", x, 55, tileWidth)
            label:SetJustifyH("CENTER")
            labels[i] = { icon, label }
        end
        U.OnRefresh(parent, function()
            local PL = R.PinsLook
            local bar = R:Enabled("partyPins") and PL.Pref("toolbar")
            for i, parts in ipairs(labels) do
                local shown = bar and (i ~= 5 or (R:Enabled("npcMap") and PL.Pref("npcSearch")))
                for _, part in ipairs(parts) do part:SetAlpha(shown and 1 or .25) end
            end
        end)
    end,
})
Register("worldMap", {
    intro = "Experimental seamless map exploration. Switch it off to restore the game's world map.",
    quick = { "mapExplore", "worldMap:status", "mapExploreMaxZoom" },
    groups = {
        { title = "Control zoom and movement", rows = { "mapExploreWheelStep", "mapExploreSmooth", "mapExploreControls", "worldMap:current-view" } },
        { title = "Reveal terrain", rows = { "mapExploreUnexplored", "mapExploreDetail", "mapExploreDetailStrength" } },
    },
    collection = function(parent,width)
        U.Tile(parent,0,0,width,76,"Choose places on the map","Dungeon entrances, caves and transport docks", "mapPins", function() U.Go("worldMapPlaces") end)
        return 76
    end,
})
Register("worldMapPlaces", {
    intro = "Choose the built-in places to explore. Clicking a marker on the real map inspects its destination.",
    quick = { "mapExploreDungeons", "mapExploreCaves", "mapExploreTravel" },
    groups = {
        { title = "Recognize a place at a glance", rows = { "mapExploreLabels", "mapExploreIconSize", "mapExploreIconOpacity" } },
        { title = "Use the map", rows = { "worldMapPlaces:map-exploration", "~worldMapPlaces:built-in-coverage", "worldMapPlaces:inspect-a-place", "worldMapPlaces:pin-or-navigate", "worldMapPlaces:cave-markers" } },
    },
})

local function TargetPreview(parent, width, height, w)
    local TA, D = R.TargetArt, R.TargetArtDisplay
    parent:SetClipsChildren(true)
    local sample = CreateFrame("Frame", nil, parent)
    sample:SetSize(140, 44)
    sample:SetPoint("CENTER", parent, "CENTER", 0, 0)
    sample:SetScale(math.min(2.6,(width-40)/200))
    local back = sample:CreateTexture(nil, "BORDER")
    back:SetAllPoints(); back:SetColorTexture(.10,.10,.11,1)
    local health = sample:CreateTexture(nil,"ARTWORK")
    health:SetPoint("TOPLEFT", 2, -2); health:SetSize(112, 24); health:SetColorTexture(.35,.12,.13,1)
    U.Text(sample,"Enemy target", "bodySmall", 7, 6, 120)
    local portrait = sample:CreateTexture(nil,"ARTWORK")
    portrait:SetTexture([[Interface\Icons\INV_Misc_Head_Dragon_01]])
    portrait:SetPoint("RIGHT", -2, 0); portrait:SetSize(40, 40)
    local art = sample:CreateTexture(nil,"OVERLAY")
    local selectorWidth = math.min(136, math.floor(width * .35))
    local function Choices()
        local choices = {}
        for _, id in ipairs(TA.ART_ORDER) do
            if TA.Get("style") == "legacy" or TA.MODERN[id] then
                choices[#choices+1] = { value=id,label=TA.ART[id].label }
            end
        end
        return choices
    end
    local picker = C.Dropdown(w.ctx,parent,selectorWidth,Choices,D.PreviewArt(),function(id) D.SetPreviewArt(id); w:Refresh() end,{maxRows=7})
    U.Place(picker,parent,12,12)
    local live = U.Button(parent,"On my target",width-selectorWidth-12,height-42,selectorWidth,function()
        if D.PreviewActive() then D.PreviewStop() else D.PreviewStart() end
        w:Refresh()
    end)
    local hit=CreateFrame("Button",nil,sample); hit:SetAllPoints(); hit:SetFrameLevel(sample:GetFrameLevel()+9)
    local cue=U.PreviewCue(hit,w.ctx); cue(true)
    hit:SetScript("OnClick",function() w.selectRow("targetArtTuneX") end)
    R.Interact.Tip(hit,"Decorated target","Click to adjust the selected artwork.")
    U.OnRefresh(parent,function()
        local modern = TA.Get("style") == "modern"
        local id = D.PreviewArt()
        if modern and not TA.MODERN[id] then id = "boss"; D.SetPreviewArt(id) end
        picker:SetValue(id); picker:SetLabel(TA.ART[id].label)
        local p = modern and TA.ModernPlacement(id,40,40,{}) or TA.Placement(id,44,nil,{})
        art:SetTexture((modern and TA.MODERN[id] or TA.ART[id]).path)
        art:SetTexCoord(p.l,p.r,p.t,p.b); art:SetSize(p.w,p.h); art:ClearAllPoints()
        if modern then art:SetPoint("CENTER",portrait,"CENTER",p.x,p.y)
        else art:SetPoint(p.point,sample,p.relPoint,p.x,p.y) end
        art:SetAlpha(modern and 1 or TA.Get("opacity") / 100)
        art:SetDrawLayer(not modern and TA.Get("layer") == "behind" and "BACKGROUND" or "OVERLAY", 1)
        portrait:SetShown(modern)
        live:SetEnabled(R:Enabled("targetArt") and not InCombatLockdown())
        live:SetLabel(D.PreviewActive() and "Stop preview" or "On my target")
    end)
    w.review.selectRare = function() D.SetPreviewArt("rare"); w:Refresh(); return true end
end
local function TargetGallery(parent,width,w)
    local TA,D = R.TargetArt,R.TargetArtDisplay
    U.Section(parent,"Choose the artwork to preview and fine-tune",0,0,width)
    local columns,tileWidth = 3,math.floor((width-24)/3)
    local tiles = {}
    for i,id in ipairs(TA.ART_ORDER) do
        local tile = U.Card(parent,0,0,tileWidth,76,function()
            if D.SetPreviewArt(id) then w:Refresh() end
        end,function() return D.PreviewArt()==id end)
        local tex=tile:CreateTexture(nil,"ARTWORK"); tex:SetPoint("LEFT",14,0)
        U.Text(tile,TA.ART[id].label,"controlLabel",86,25,tileWidth-112)
        tiles[i]={id=id,tile=tile,tex=tex}
    end
    local function Draw()
        local modern = TA.Get("style")=="modern"
        local count=0
        for _,entry in ipairs(tiles) do
            local art = modern and TA.MODERN[entry.id] or TA.ART[entry.id]
            local visible = not modern or TA.MODERN[entry.id]~=nil
            entry.tile:SetShown(visible)
            if visible and art then
                U.Place(entry.tile,parent,(count%columns)*(tileWidth+12),30+math.floor(count/columns)*84,tileWidth,76)
                entry.tex:SetTexture(art.path)
                if modern then entry.tex:SetTexCoord(0,1,0,1); entry.tex:SetSize(60,60)
                else
                    entry.tex:SetTexCoord(0,art.width/TA.TEXTURE_SIZE,0,art.height/TA.TEXTURE_SIZE)
                    local scale=math.min(60/art.width,60/art.height)
                    entry.tex:SetSize(art.width*scale,art.height*scale)
                end
                entry.tile:SetSelected(entry.id==D.PreviewArt()); count=count+1
            end
        end
        parent:SetHeight(30+math.ceil(count/columns)*84)
    end
    U.OnRefresh(parent,Draw); Draw()
end
Studio("targetArt", {
    quick = { "targetArt", "targetArtStyle", "targetArt:automatic-fit" },
    previewTitle = "Target artwork sample", preview = TargetPreview, collection=TargetGallery, fallback=false,
    groups = {
        {title = "Enemy types", rows = {"targetArtMapBoss","targetArtMapWorldboss","targetArtMapRareelite","targetArtMapElite","targetArtMapRare"}},
        {title = "Frame fit",rows={"targetArtOpacity","targetArtScale","targetArtFramePoint","targetArtArtPoint","targetArtX","targetArtY","targetArtMirror","targetArtLayer","targetArtHideEllesmere"}},
        {title = "Artwork tuning",rows={"targetArtTuneX","targetArtTuneY","targetArtTuneScale","targetArt:put-this-artwork-back"}},
    },
})
Studio("classPortrait", {
    quick = {"classPortraitenabled","classPortraitartwork","classPortraitautomatic"},
    previewTitle = "Player portrait sample", preview = function(parent,width,height,w)
        local frame = CreateFrame("Frame",nil,parent); frame:SetSize(44,44); frame:SetPoint("CENTER",0,28); frame:SetScale(math.min(1.65,(width-30)/150))
        local portrait = frame:CreateTexture(nil,"ARTWORK")
        portrait:SetAllPoints(); portrait:SetTexture([[Interface\Icons\Spell_Holy_MagicalSentry]])
        local art = frame:CreateTexture(nil,"OVERLAY")
        local hit=CreateFrame("Button",nil,frame); hit:SetAllPoints(); hit:SetFrameLevel(frame:GetFrameLevel()+8)
        local cue=U.PreviewCue(hit,w.ctx); cue(true)
        hit:SetScript("OnClick",function() w.selectRow("classPortraitsize") end)
        R.Interact.Tip(hit,"Player portrait","Click to adjust size and position.")
        local styles={}
        local D=R.ClassPortrait
        local class=select(2,UnitClass("player"))
        local bw=math.min(200,(width-36)/2)
        for i,choice in ipairs(D.CHOICES.artwork) do
            local id=choice[1]
            local card=U.Card(parent,(width-2*bw-10)/2+(i-1)*(bw+10),height-75,bw,65,function()
                local row=K.rowsById.classPortraitartwork
                if not S.reviewPrivacy and row:Enabled() and row:Shown() then row:GetSetting():SetValue(id); w:Refresh() end
            end)
            local texture=card:CreateTexture(nil,"ARTWORK")
            texture:SetSize(55,55); texture:SetPoint("LEFT",10,0)
            texture:SetTexture(R.PATH.."media\\classportrait\\"..(id=="slim" and "slim\\" or "")..(class or ""))
            U.Text(card,choice[2],"controlLabel",70,23,bw-95)
            styles[id]=card
        end
        U.OnRefresh(parent,function()
            local D = R.ClassPortrait
            local class = select(2,UnitClass("player"))
            for id,card in pairs(styles) do card:SetSelected(D.Get("artwork")==id) end
            local size,x,y = D.Placement(class,44,44)
            art:SetShown(size ~= nil)
            if size then
                art:SetTexture(D.TexturePath(class)); art:SetSize(size,size); art:ClearAllPoints()
                art:SetPoint("CENTER",frame,"CENTER",x,y)
                art:SetDrawLayer(D.Get("above") and "OVERLAY" or "BACKGROUND")
            end
        end)
    end,
    groups = {
        {title = "Fit and align", rows={"classPortraitsize","classPortraitx","classPortraity","classPortrait:reset-to-automatic"}},
        {title = "Layer and preview", rows={"classPortraitabove","classPortraitstrata","classPortrait:show-decoration-preview","classPortrait:ellesmereui","classPortrait:player-class"}},
    },
})
Register("executeRange", {
    quick = { "executeRange", "executeRangeThreshold", "executeRangeAppearance" },
    previewTitle = "Health threshold sample", fallback=false, preview = function(parent,width,height)
        local samples = {}
        local barWidth = math.floor((width - 40) / 3)
        for i, name in ipairs({ "Higher health", "At threshold", "Below threshold" }) do
            local x = 10 + (i - 1) * (barWidth + 10)
            local label = U.Text(parent,name,"caption",x,13,barWidth); label:SetJustifyH("CENTER")
            local bar = CreateFrame("Frame",nil,parent); U.Place(bar,parent,x,42,barWidth,21)
            local back = bar:CreateTexture(nil,"BACKGROUND"); back:SetAllPoints(); back:SetColorTexture(.10,.07,.06,1)
            local health = bar:CreateTexture(nil,"BORDER"); health:SetPoint("BOTTOMLEFT"); health:SetHeight(21); health:SetColorTexture(.34,.15,.12,1)
            samples[i] = { health=health, decoration=R.ExecuteRangeDisplay.CreateDecoration(bar), label=label, name=name }
        end
        U.OnRefresh(parent,function()
            local t = R.ExecuteRange.Get("threshold") / 100
            local values = { math.min(1,t+.15), t, t/2 }
            for i, sample in ipairs(samples) do
                sample.health:SetWidth(barWidth * values[i]); sample.label:SetText(("%s %g%%"):format(sample.name,values[i] * 100))
                R.ExecuteRangeDisplay.Preview(sample.decoration,barWidth,21,values[i])
            end
        end)
    end,
    groups = {
        {title = "Where to mark execute range", rows={"executeRangeTarget","executeRangeNameplates","executeRange:ellesmereui-health-bars"}},
        {title = "Readability of the indicator", rows={"executeRangeColor","executeRangeOpacity","executeRangeTexture"}},
    },
})
Register("buffBack", {
    quick = {"buffBack","buffBackDuration","buffBackMaxRows","buffBackAnyBuff"},
    groups = {
        {title = "Keep the list quiet",rows={"buffBackHideDungeon","buffBackHideRaid","buffBackHidePvP","buffBackHideResting","buffBackHideCombat"}},
        {title = "Thank someone who buffs you",rows={"buffBackThank","buffBackThankEmote","buffBackThankDelay","buffBackThankAfterReturn"}},
        {title = "Arrange and move the list",rows={"buffBack:sample","buffBackGrowth","buffBackWidth","buffBackRowHeight","buffBackSpacing","buffBackIconSize","buffBackScale","buffBackOpacity","buffBackUnlockMode","buffBack:position"}},
        {title = "Names, buff and return spell",rows={"buffBackFont","buffBackTextSize","buffBackOutline","buffBackClassColor","buffBackNameColor","buffBackShowSpellName","buffBackTextColor","buffBackShowReturn","~buffBackRow"}},
    },
})
Register("mage", {
    quick = {"mageTravel","mageConjure","mageRefreshments"},
    groups = {
        {title="Travel and conjure from the data bar",rows={"mageTravelText","mageConjureText"}},
        {title="Supply the party or raid",rows={"mage:refreshments-panel","refreshmentsText","mageRefreshmentsTrade","mageRefreshmentsAutoFill","refreshmentsTradeGives","mage:refreshment-shares"}},
        {title="Handle ordinary food and drink",rows={"mageSell","mageSellMode","mageSellDryRun","mageSellFood","mageSellDrink","mage:ellesmereui-marking-status","mage:eligible-items-and-never-sell-list"}},
        {title="Launcher menu style",rows={"~brokerMenu"}},
        {title="Refreshments and trade strip style",rows={"~refreshmentsPanel"}},
    },
})

S.Register("refreshmentShares", function(w)
    local RF = R.Refreshments
    U.Workspace(w, { fallback=false, intro = "Items per person. The reserve is added to the group's shares, at your own best rank.", collection = function(parent,width)
        local editors = {}
        local context, columns = "party", {"water","food"}
        local panel = U.Panel(parent,0,0,width,440)
        U.Section(panel,"Plan for a group",14,12,width-28)
        local toggles = {}
        local function Refresh()
            for _, editor in ipairs(editors) do
                if not editor.box:HasFocus() then editor.box:SetText(tostring(editor.read())) end
            end
            for key,button in pairs(toggles) do button:SetSelected(key == context) end
        end
        for i, key in ipairs({"party", "raid"}) do
            local label = key == "party" and "Party" or "Raid"
            toggles[key] = U.Button(panel,label,14+(i-1)*114,45,106,function() for _,editor in ipairs(editors) do if editor.box:HasFocus() then editor.box:ClearFocus() end end; context=key; Refresh() end)
        end
        local function Amount(parent,x,y,read,write,label)
            local function Valid(text)
                local n = tonumber(text)
                return n ~= nil and n >= 0 and n <= RF.MAX and n == math.floor(n)
            end
            local b = C.Input(w.ctx,parent,92,tostring(read()),nil,Valid)
            U.Place(b,parent,x,y); b:SetMaxLetters(3); b:SetNumeric(true)
            b:SetScript("OnEscapePressed",function(self) self:SetText(tostring(read())); self:ClearFocus() end)
            b:SetScript("OnEditFocusLost",function(self)
                local text = self:GetText()
                if Valid(text) then write(tonumber(text)) end
                self:SetText(tostring(read()))
            end)
            R.Interact.Tip(b,label,"Enter a whole number from 0 to "..RF.MAX..". Enter to save; Escape to restore.")
            editors[#editors+1] = {box=b,read=read}
        end
        local x1,x2 = width-232,width-122
        U.Text(panel,"Water","controlLabel",x1,80,92)
        U.Text(panel,"Food","controlLabel",x2,80,92)
        for i,class in ipairs(RF.CLASSES) do
            local y = 99 + (i-1)*36
            local name = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
            local row = U.Text(panel,name,"body",20,y+7,x1-34)
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            if color then row:SetTextColor(color.r,color.g,color.b) end
            for col,kind in ipairs(columns) do
                Amount(panel,col == 1 and x1 or x2,y,function() return RF.Share(context,class,kind) end,
                    function(v) return RF.SetShare(context,class,kind,v) end,name.." "..kind)
            end
        end
        local reserve = U.Panel(parent,0,452,width,100)
        U.Section(reserve,"Your reserve",14,12,width-28)
        U.Text(reserve,"Keep for yourself", "body",20,58,width-260)
        for col,kind in ipairs(columns) do
            local x = col == 1 and x1 or x2
            U.Text(reserve,RF.KIND_LABEL[kind],"caption",x,28,92)
            Amount(reserve,x,48,function() return RF.Reserve(kind) end,function(v) return RF.SetReserve(kind,v) end,"Reserve "..kind)
        end
        U.Button(parent,"Reset shares and reserve",0,564,244,function()
            for _,editor in ipairs(editors) do if editor.box:HasFocus() then editor.box:SetText(tostring(editor.read())); editor.box:ClearFocus() end end
            R.Interact.Confirm("TWICHUI_REFRESHMENT_SHARES_RESET","Put every class's share and what you keep back to TwichUI's starting amounts?",function() RF.ResetShares(); Refresh() end,{combat=true})
        end,"destructive")
        w.review.showRaid=function() context="raid"; Refresh(); return true end
        w.review.showParty=function() context="party"; Refresh(); return true end
        U.OnRefresh(parent,Refresh); Refresh()
        return 600
    end })
end)

local function ClassBarsPreview(parent,width,height,w)
    local CB, Resources = R.ClassBars, R.ClassBarResources
    local group = CreateFrame("Frame",nil,parent); group:SetPoint("CENTER",0,0)
    local class = select(2,UnitClass("player"))
    local bars = {}
    for _, slot in ipairs(CB.SlotsFor(class)) do bars[#bars+1] = R.ClassBarFrame.New(group,slot) end
    local value = .7
    local choices = {}
    local selected = "primary"
    local hits = {}
    local function Select(slot, reveal)
        selected = slot
        for name,hit in pairs(hits) do hit.cue(name==slot) end
        if not reveal then return end
        local part = slot:sub(1,1):upper()..slot:sub(2)
        local row = "classBars"..part..(w.page=="classBarsLook" and "Text" or "Width")
        if w.page=="classBarsLayout" or w.page=="classBarsLook" then
            if w.page=="classBarsLook" then
                local key=slot=="secondary" and "COMBO_POINTS" or slot=="tertiary" and "MANA" or Resources.Plain(select(2,UnitPowerType("player"))) or "MANA"
                local override="classBarsOv"..key:gsub("_","").."Source"
                if K.rowsById[override] then row=override end
            end
            if w.selectRow then w.selectRow(row) end
            local field = w.focus[row]
            if field and not w.hasAppearanceInspector then S.Reveal(field) end
        else U.Go("classBarsLayout",row) end
    end
    for _,bar in ipairs(bars) do
        local slot = bar.slot
        local hit = CreateFrame("Button",nil,bar.frame)
        hit:SetAllPoints(); hit:SetFrameLevel(bar.frame:GetFrameLevel()+10)
        hit.cue=U.PreviewCue(hit,w.ctx)
        hit:SetScript("OnClick",function() Select(slot,true) end)
        R.Interact.Tip(hit,slot=="primary" and "Main resource" or slot=="secondary" and "Secondary resource" or "Tertiary resource", "Click to select this bar’s controls.")
        hits[slot]=hit
    end
    local move, preview, effect
    local function Draw()
        local placement = CB.Get("placement")
        local maxW, totalH, gap = 1,0,CB.Get("gap")
        for i=1,#bars do
            local bar = bars[placement == "above" and (#bars+1-i) or i]
            local kind = bar.slot == "secondary" and "segmented" or "continuous"
            local key = bar.slot == "secondary" and "COMBO_POINTS" or bar.slot == "tertiary" and "MANA" or Resources.Plain(select(2,UnitPowerType("player"))) or "MANA"
            bar:Configure(CB.Style(bar.slot,{key=key,kind=kind},class))
            local maximum = kind == "segmented" and 5 or 100
            bar:SetState(math.floor(value*maximum+.01),maximum,true)
            local shown = CB.Get(bar.slot.."On"); bar:SetShown(shown)
            if shown then
                if placement == "separate" and i == 2 and totalH > 0 then totalH = totalH + 18 end
                bar.frame:ClearAllPoints(); bar.frame:SetPoint("TOP",group,"TOP",0,-totalH)
                maxW = math.max(maxW,bar.frame:GetWidth()); totalH = totalH + bar.frame:GetHeight() + gap
            end
        end
        totalH = math.max(1,totalH-gap)
        group:SetSize(maxW,totalH)
        group:SetScale(math.min(2*CB.Get("scale")/100,(width-26)/maxW,math.max(25,height-86)/totalH))
        group:SetAlpha(CB.Get("opacity")/100)
        for n,b in pairs(choices) do b:SetSelected(n == value) end
        for name,hit in pairs(hits) do hit.cue(name==selected and hit:IsShown()) end
        local can = CB.Running() and not InCombatLockdown()
        move:SetEnabled(can); move:SetLabel(CB.PositioningActive() and "Finish moving" or "Move on screen")
        preview:SetEnabled(can); preview:SetLabel(CB.PreviewActive() and "Hide preview" or "Show on screen")
        if effect then effect:SetEnabled(can and CB.Get("effects")) end
    end
    for i, sample in ipairs({{0,"Empty"},{.7,"Partial"},{1,"Full"}}) do
        choices[sample[1]] = U.Button(parent,sample[2],8+(i-1)*72,5,68,function()
            value=sample[1]
            if CB.PreviewActive() then CB.PreviewSet(math.floor(value*100+.5),math.floor(value*5+.01)) end
            w:Refresh()
        end,nil,26)
    end
    local actionWidth = math.floor((width-30)/3)
    move=U.Button(parent,"Move on screen",8,height-33,actionWidth,function()
        if CB.PositioningActive() then CB.PositionEnd() else CB.PositionStart() end
        if CB.PreviewActive() then CB.PreviewSet(math.floor(value*100+.5),math.floor(value*5+.01)) end
        w:Refresh()
    end,nil,28)
    preview=U.Button(parent,"Show on screen",18+actionWidth,height-33,actionWidth,function()
        if CB.PreviewActive() then CB.PreviewStop()
        elseif CB.PreviewStart() then CB.PreviewSet(math.floor(value*100+.5),math.floor(value*5+.01)) end
        w:Refresh()
    end,nil,28)
    if w.page=="classBarsEffects" then
        effect=U.Button(parent,"Try effects",28+2*actionWidth,height-33,actionWidth,function() CB.TestEffect(); Draw() end,nil,28)
    end
    U.OnRefresh(parent,Draw)
    w.review.selectPrimary = function() Select("primary",w.hasAppearanceInspector); return true end
    w.review.selectSecondary = function() if not hits.secondary then return false end; Select("secondary",w.hasAppearanceInspector); return true end
    w.review.full = function() value=1; Draw(); return true end
    w.review.empty = function() value=0; Draw(); return true end
end
Register("classBars", {
    quick={"classBars","classBarsShow","classBars:preview","classBars:move-the-bars"},
    previewTitle="Class resource sample",preview=ClassBarsPreview,
    groups={
        {title="Visibility in and out of combat",rows={"classBarsFadeIdle","classBarsHideDead","classBarsHideMounted","classBarsHideVehicle"}},
        {title="Test and place your bars",rows={"classBarsSampleLevel","classBarsSamplePoints","classBars:reset-position","classBars:showing-now"}},
    },
})
Studio("classBarsLayout", {
    quick={"classBarsScale","classBarsOpacity","classBarsPlacement"},
    previewTitle="Resource bar arrangement",preview=ClassBarsPreview,
    intro="Select a sample bar to reach its size controls. Move on screen opens the real draggable handles.",
    groups={
        {title="Main resource",rows={"classBarsPrimaryOn","classBarsPrimaryWidth","classBarsPrimaryHeight"}},
        {title="Secondary",rows={"~classBarsSecondary","classBarsSegmentGap","classBarsGap"}},{title="Tertiary",rows={"~classBarsTertiary"}},
    },
})
Studio("classBarsLook", {
    quick={"classBarsTexture","classBarsFillStyle","classBarsColorSource"},
    previewTitle="Resource bar style",preview=ClassBarsPreview,
    groups=function()
        local groups={
            {title="Fill",rows={"classBarsColor","classBarsColor2","classBarsGradientDir","classBarsShade","classBarsSmoothing"}},
            {title="Text",rows={"classBarsPrimaryText","classBarsSecondaryText","classBarsTertiaryText","classBarsFont","classBarsFontSize","classBarsFontOutline","classBarsTextColor","classBarsTextPlace"}},
            {title="Background",rows={"~classBarsLookBg","~classBarsLookBorder"}},
        }
        local class=select(2,UnitClass("player"))
        for _,resource in ipairs(R.ClassBarResources.Offered(class)) do
            local prefix="classBarsOv"..resource.key:gsub("_","")
            groups[#groups+1]={title=resource.label,rows={"~"..prefix}}
        end
        return groups
    end,
})
Studio("classBarsEffects", {
    quick={"classBarsEffects","classBarsEffectsThreshold","classBarsEffectsReducedMotion"},
    previewTitle="Resource threshold sample",preview=ClassBarsPreview,
    groups={{title="Choose the threshold effects",rows={"classBarsEffectsAccent","classBarsEffectsClass","classBarsEffectsPoison","classBarsEffects:test-the-effects"}}},
})
Register("barGlows", {
    quick={"barGlows","barGlowsQuietInTowns","barGlows:spells-and-looks"},
    groups={
        {title="Message cards",rows={"barGlowsNoticeIcon","barGlowsNoticeFade","barGlowsNoticeSeconds","barGlows:sample-message"}},
        {title="Buffs for party and raid",rows={"barGlowsPartyBuffs","barGlowsPartyGroupFrom","barGlowsRaidBuffs","barGlowsRaidGroupFrom"}},
        {title="Cooldowns, weapon buffs and low supplies",rows={"barGlowsCooldownsAtFightStart","barGlowsWeaponMain","barGlowsWeaponOff","barGlowsReagentBelow","barGlowsStockBelow"}},
        {title="Choose bars to highlight",rows={Section("Bars that glow")}},
        {title="Fade inactive action buttons",rows={Section("Faded until they glow")}},
    },
})
Register("barGlowsSpells", {
    intro="Choose which spells or supplies glow, customize when they alert you, and change their look.",
    fallback="Open the full spell and item rule editor (previous settings)",
    collection=function(parent,width,w)
        local BG, Cat = R.BarGlows, R.BarGlowCatalog
        if not (BG and Cat and Cat.LIST_ORDER) then return 0 end
        local tileWidth = math.floor((width-24)/3)
        local category, selected = Cat.LIST_ORDER[1], nil
        local selectCategory
        for i,key in ipairs(Cat.LIST_ORDER) do
            local x,y = (i-1)%3*(tileWidth+12),math.floor((i-1)/3)*48
            local info = Cat.TYPE_INFO[key]
            local tile = U.Card(parent,x,y,tileWidth,42,function() selectCategory(key) end,function() return category==key end)
            U.Text(tile,info.label,"controlLabel",12,11,tileWidth-100)
            local check = C.Check(w.ctx,tile,"",BG.TypeEnabled(key),function(v) if not S.reviewPrivacy then BG.SetTypeEnabled(key,v); w:Refresh() end end,true,{compact=true,width=42,height=24})
            U.Place(check,tile,tileWidth-81,9)
            U.OnRefresh(parent,function() check:SetValue(BG.TypeEnabled(key)) end)
        end
        local y = math.ceil(#Cat.LIST_ORDER/3)*48
        local panel = U.Panel(parent,0,y,width,584)
        U.Section(panel,"Choose an individual reminder",14,12,width-28)
        local categoryChoices = {}
        for _,key in ipairs(Cat.LIST_ORDER) do categoryChoices[#categoryChoices+1] = {value=key,label=Cat.TYPE_INFO[key].label} end
        local function EntryChoices()
            local list,seen = {},{}
            local function Add(key,label)
                if not seen[key] then list[#list+1]={value=key,label=label or key}; seen[key]=true end
            end
            if category == "oldRank" then
                for _,entry in ipairs(R.BarGlowState.Ranks() or {}) do Add(entry.key,entry.display) end
                for _,key in ipairs(BG.StoredKeys(category)) do Add(key,key) end
            else
                for _,entry in ipairs(Cat.For(category,select(2,UnitClass("player")))) do Add(entry.key,entry.label) end
                for _,entry in ipairs(BG.Added()) do
                    if entry.kind==category then
                        local label=entry.spell and (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(entry.spell)) or (entry.item and C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(entry.item))
                        Add(BG.AddedKey(entry),label)
                    end
                end
            end
            return list
        end
        local dw=math.floor((width-42)/2)
        local entryPicker,enabled,lookPicker,motionPicker,whenPicker
        local byEntry=false
        local defaultsButton,entryButton,reset,styleLabel
        local sample = CreateFrame("Frame",nil,panel)
        sample:SetSize(76,76); sample:SetPoint("TOPRIGHT",-91,-231)
        local icon=sample:CreateTexture(nil,"ARTWORK"); icon:SetAllPoints()
        local glow=R.BarGlowDraw
        local owner="settingsCenterGlowPreview"
        local extras={}
        local selectedName=U.Text(panel,"","sectionTitle",width-272,355,252)
        selectedName:SetJustifyH("CENTER")
        local hit=CreateFrame("Button",nil,sample)
        hit:SetAllPoints(); hit:SetFrameLevel(sample:GetFrameLevel()+20)
        local activeCue=U.PreviewCue(hit,w.ctx); activeCue(true)
        hit:SetScript("OnClick",function() if selected then byEntry=true; w:Refresh() end end)
        R.Interact.Tip(hit,"Action button sample","Click to edit this individual reminder.")

        local function ReadStyle(field)
            if byEntry and selected then return BG.Style(category,selected)[field] end
            return BG.TypeField(category,field)
        end
        local function SetStyle(field,value)
            if S.reviewPrivacy or (R.Profiles and not R.Profiles.Available()) then return end
            if byEntry and selected then BG.SetSpellField(category,selected,field,value)
            else BG.SetTypeField(category,field,value) end
            w:Refresh()
        end
        local function Draw()
            local list=EntryChoices(); local found=false
            for _,entry in ipairs(list) do if entry.value==selected then found=true end end
            if not found then selected=list[1] and list[1].value end
            entryPicker:SetValue(selected); entryPicker:SetEnabled(#list>0)
            if selected then for _,entry in ipairs(list) do if entry.value==selected then entryPicker:SetLabel(entry.label); break end end else entryPicker:SetLabel("No reminders for this class") end
            enabled:SetEnabled(selected~=nil)
            enabled:SetValue(selected~=nil and BG.SpellEnabled(category,selected))
            if not selected then byEntry=false end
            defaultsButton:SetSelected(not byEntry); entryButton:SetSelected(byEntry); entryButton:SetEnabled(selected~=nil)
            styleLabel:SetText(byEntry and (BG.SpellHasOwnLook(category,selected) and "This reminder has its own style." or "This reminder follows its category defaults.") or "Style shared by reminders in this category.")
            lookPicker:SetValue(ReadStyle("look")); motionPicker:SetValue(ReadStyle("motion")); whenPicker:SetValue(ReadStyle("when"))
            reset:SetLabel(byEntry and "Use category defaults" or "Reset category style")
            local entry=selected and Cat.Find(category,selected)
            local added=selected and BG.FindAdded(category,selected)
            local spell=entry and (entry.spell or (entry.spells and entry.spells[1])) or added and added.spell
            local item=entry and (entry.reagent or (entry.items and entry.items[1])) or added and added.item
            local texture=spell and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell)
            if not texture and item and C_Item and C_Item.GetItemIconByID then texture=C_Item.GetItemIconByID(item) end
            icon:SetTexture(texture or 134400)
            for _,entryChoice in ipairs(list) do
                if entryChoice.value==selected then selectedName:SetText(entryChoice.label); break end
            end
            if not selected then selectedName:SetText(Cat.TYPE_INFO[category].label) end
            for field,control in pairs(extras) do
                if field=="color" then
                    local hex=ReadStyle("color")
                    local a,r,g,b=hex:match("^(%x%x)(%x%x)(%x%x)(%x%x)$")
                    control:SetValue(tonumber(r,16)/255,tonumber(g,16)/255,tonumber(b,16)/255,tonumber(a,16)/255)
                elseif field=="below" then
                    control:SetEnabled(byEntry and selected~=nil and (category=="lowReagent" or category=="lowStock"))
                    control:SetValue(selected and BG.Below(category,selected) or 0)
                else control:SetValue(ReadStyle(field)) end
            end
            if panel:IsVisible() then
                local style={}; for _,field in ipairs(BG.STYLE_ORDER) do style[field]=ReadStyle(field) end
                glow.Request(owner,sample,style)
            end
        end
        local kinds=C.Dropdown(w.ctx,panel,dw,categoryChoices,category,function(key) selectCategory(key) end,{maxRows=7})
        selectCategory=function(key) category=key; selected=nil; kinds:SetValue(key); w:Refresh(); S.Reveal(panel) end
        U.Place(kinds,panel,14,42)
        entryPicker=C.Dropdown(w.ctx,panel,dw,function() return EntryChoices() end,nil,function(key) selected=key; Draw() end,{searchable=true,maxRows=7})
        U.Place(entryPicker,panel,dw+28,42)
        U.Text(panel,"Enable selected reminder", "body",dw+28,88,dw-56)
        enabled=C.Check(w.ctx,panel,"",false,function(v) if selected and not S.reviewPrivacy then BG.SetSpellEnabled(category,selected,v); Draw() end end,true,{compact=true,width=42,height=24})
        U.Place(enabled,panel,width-64,84)
        defaultsButton=U.Button(panel,"Category defaults",14,87,146,function() byEntry=false; Draw() end,nil,28)
        entryButton=U.Button(panel,"Selected reminder",168,87,146,function() if selected then byEntry=true; Draw() end end,nil,28)
        styleLabel=U.Text(panel,"","caption",14,123,width-28)
        local function Choices(options,allowed)
            local result={}
            for _,option in ipairs(options) do if not allowed or allowed(option[1]) then result[#result+1]={value=option[1],label=option[2],tooltip=option[3]} end end
            return result
        end
        local controlWidth=math.floor((width-316)/2)-12
        U.Text(panel,"Glow artwork","caption",14,153,controlWidth)
        lookPicker=C.Dropdown(w.ctx,panel,controlWidth,Choices(BG.LOOKS),nil,function(v) SetStyle("look",v) end,{maxRows=7})
        U.Place(lookPicker,panel,14,175)
        U.Text(panel,"Motion","caption",26+controlWidth,153,controlWidth)
        motionPicker=C.Dropdown(w.ctx,panel,controlWidth,Choices(BG.MOTIONS),nil,function(v) SetStyle("motion",v) end,{maxRows=7})
        U.Place(motionPicker,panel,26+controlWidth,175)
        U.Text(panel,"When to glow","caption",14,357,controlWidth)
        whenPicker=C.Dropdown(w.ctx,panel,controlWidth,function() return Choices(BG.WHENS,function(v) return BG.WhenFits(category,v) end) end,nil,function(v) SetStyle("when",v) end,{maxRows=7})
        U.Place(whenPicker,panel,14,379)
        local function Slider(field,label,x,y,min,max,step)
            U.Text(panel,label,"caption",x,y,controlWidth)
            local control=C.NumericSlider(w.ctx,panel,controlWidth,min,max,step,ReadStyle(field),function(v) SetStyle(field,v) end)
            U.Place(control,panel,x,y+20)
            extras[field]=control
        end
        local x2=26+controlWidth
        Slider("opacity","Strength %",14,220,10,100,5)
        Slider("size","Size %",x2,220,70,170,5)
        Slider("speed","Speed %",14,288,25,300,5)
        Slider("thickness","Pixel thickness",x2,288,1,6,1)
        U.Text(panel,"Glow color","caption",x2,357,controlWidth)
        extras.color=C.ColorPicker(w.ctx,panel,controlWidth,{value={1,1,1,1},commit=function(r,g,b,a)
            SetStyle("color",("%02x%02x%02x%02x"):format(math.floor(a*255+.5),math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5)))
        end})
        U.Place(extras.color,panel,x2,379)
        local function Seconds(values,zero)
            local list={}
            for _,v in ipairs(values) do list[#list+1]={value=v,label=v==0 and zero or tostring(v).." sec"} end
            return list
        end
        local function DropStyle(field,label,x,y,values)
            U.Text(panel,label,"caption",x,y,controlWidth)
            extras[field]=C.Dropdown(w.ctx,panel,controlWidth,values,ReadStyle(field),function(v) SetStyle(field,v) end,{maxRows=7})
            U.Place(extras[field],panel,x,y+20)
        end
        DropStyle("glowTime","Glow duration",14,424,Seconds(BG.GLOW_TIMES,"Until done"))
        DropStyle("repeat","Repeat",x2,424,Seconds(BG.REPEATS,"Off"))
        DropStyle("sound","Alert sound",14,490,function()
            local list={{value=BG.NO_SOUND,label="None"}}
            for _,entry in ipairs(R:SoundChoices(ReadStyle("sound"))) do list[#list+1]={value=entry[1],label=entry[2]} end
            return list
        end)
        extras.message=C.Check(w.ctx,panel,"Show a message",ReadStyle("message"),function(v) SetStyle("message",v) end)
        U.Place(extras.message,panel,x2,513,controlWidth,30)
        U.Text(panel,"Low quantity (selected item)","caption",width-272,424,244)
        extras.below=C.NumericSlider(w.ctx,panel,244,0,1000,1,0,function(v)
            if not S.reviewPrivacy and byEntry and selected then BG.SetBelow(category,selected,v); Draw() end
        end)
        U.Place(extras.below,panel,width-272,444)
        reset=U.Button(panel,"Reset style",width-272,514,244,function()
            if S.reviewPrivacy then return end
            if byEntry and selected then BG.ResetSpell(category,selected) else BG.ResetType(category) end
            Draw()
        end,nil,31)
        panel:HookScript("OnHide",function() glow.Release(owner,sample) end)
        panel:HookScript("OnShow",Draw)
        U.OnRefresh(parent,Draw); Draw()
        w.review.showEntryStyle=function() if not selected then return false end; byEntry=true; Draw(); return true end
        w.review.showCategoryStyle=function() byEntry=false; Draw(); return true end
        return y+594
    end,
})
Studio("echoesOfFaith", {
    quick={"echoesOfFaith","echoesNativeDisplay","echoesSlotDisplay","echoesTheme"},
    previewTitle="Prayer of Mending charges", preview=function(parent,width,height,w)
        local D, cfg = R.EchoesDawn, R.EchoesConfig
        local ornament = CreateFrame("Frame",nil,parent); ornament:SetSize(112,112); ornament:SetPoint("CENTER",-26,0); ornament:SetScale(math.min(2,(height-24)/112))
        local border = ornament:CreateTexture(nil,"ARTWORK"); border:SetAllPoints()
        local gems = {}; for i=1,5 do gems[i] = ornament:CreateTexture(nil,"OVERLAY") end
        local icon = ornament:CreateTexture(nil,"ARTWORK"); icon:SetTexture(R.EchoesSpell.FALLBACK_ICON); icon:SetSize(48,48); icon:SetPoint("CENTER")
        local count = U.Text(parent,"","controlLabel",width-122,102,116)
        local charges, choices = 3, {}
        local hit=CreateFrame("Button",nil,ornament); hit:SetAllPoints(); hit:SetFrameLevel(ornament:GetFrameLevel()+8)
        local cue=U.PreviewCue(hit,w.ctx); cue(true)
        hit:SetScript("OnClick",function() w.selectRow("echoesVfx") end)
        R.Interact.Tip(hit,"Prayer tracker","Click to adjust the light and charge effects.")
        local function Draw()
            local dawn = D and cfg.Get("theme") == "dawnweaver"
            icon:SetShown(not dawn); border:SetShown(dawn)
            if dawn then
                border:SetTexture(D.Path("border",112*D.Ppu(ornament)))
                local g = D.G
                for i,gem in ipairs(gems) do
                    local point, size = g.pips[i],g.gem*112/g.canvas
                    gem:SetSize(size,size); gem:ClearAllPoints(); gem:SetPoint("CENTER",ornament,"TOPLEFT",point[1]*112/g.canvas,-point[2]*112/g.canvas)
                    gem:SetTexture(D.Path("gem",size*D.Ppu(ornament)))
                    gem:SetShown(i<=charges)
                end
            else for _,gem in ipairs(gems) do gem:Hide() end end
            count:SetText(charges.." sample charges")
            for n,b in pairs(choices) do b:SetSelected(n==charges) end
        end
        for i,n in ipairs({5,3,1}) do choices[n]=U.Button(parent,tostring(n).." charges",width-122,8+(i-1)*30,110,function() charges=n; Draw() end,nil,27) end
        U.OnRefresh(parent,Draw)
        w.review.lastCharge=function() charges=1; Draw(); return true end
    end,
    groups={
        {title="Light and charges",rows={"echoesVfx","echoesVfxIntensity","echoesVfxAmbient","echoesVfxDust","echoesVfxCast","echoesVfxBurst","echoesVfxFinal","echoesVfxReady","echoesReducedMotion","echoesOfFaith:dawnweaver-preview","echoesOfFaith:holy-light-effects"}},
        {title="Visibility and position",rows={"echoesVisibility","echoesHideIdle","echoesDebug","echoesUnlocked","echoesScale","echoesOpacity","echoesOfFaith:tracker-position","echoesOfFaith:tracking-now"}},
        {title="Simulate events",rows={Section("Simulated preview")}},
    },
})
