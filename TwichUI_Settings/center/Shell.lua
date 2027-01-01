-- Independent Settings Center shell. The prior renderer is available via explicit fallback.
local R = TwichUI
local S, K, C, Q = R.SettingsCenter, R.SettingsKit, R.DesignComponents, R.QuietForged
local U, Search = S.Components, R.SettingsSearch
local win, ctx, viewport, content, search, overlay, resultScroll, resultContent, detail, footer
local views, nav, results, resultRows, selected = {}, {}, {}, {}, 1
local current, currentKey
local ownTitle={overview=true,explore=true,whatsNew=true,profiles=true,sharing=true,reminders=true,ammoCustom=true}
local function HasHeader(key) return K.pages[key] and not ownTitle[key] end
local headerOffset = 0
local pageTitle, pageIcon, pageDescription, pageHeader, pageShare
local settingQuery=false
local refreshTimer,textReflowTimer,lastTextReflow
local backButton, contextText, fallbackButton, fallbackRow, focusedRow, focusedFrame, clearFocus, backDestination
local WIDTH, HEIGHT, SIDEBAR = 1502, 940, 282   -- the workspace keeps WIDTH - SIDEBAR - 57
local FORESIGHT_SIDE, FORESIGHT_WIDTH, FORESIGHT_HEIGHT = 262, 1208, 814
local navScroll,navBody,navGroup
local navGuides,childTop={},{}
local navOpen={}   -- categories the player opened or closed since moving to the current one
local side,sideRule,layoutButton,layoutRule,layoutHint,doneButton,foresightFooter,workspaceBar
local childLists={interface={},combat={},alerts={},adventure={},economy={}}
-- settings shown somewhere other than the page that declares them
local MOVED={gearHints="tooltips",gearReveal="tooltips",adventureRatingTooltips="tooltips"}
S.movedSettings=MOVED
local function IsForesight(key) return key=="reminders" or key=="ammoCustom" end
-- Rule Studio pages need the same three columns: a wider page beside a narrower sidebar, keeping their own header.
local function IsWide(key) return IsForesight(key) or key=="junkMarking" or key=="lootRules" or key=="magicInventory" or key=="hazardRules" end
local function Presentation(key)
    if key=="ammoCustom" then return "reminders" end
    if key=="refreshmentShares" then return "mage" end
    if key=="restockItems" then return "restock" end
    if key=="adventureTrackerLook" then return "adventureTracker" end
    if key=="classBarsLayout" or key=="classBarsLook" or key=="classBarsEffects" then return "classBars" end
    return key
end
local function QueueTextReflow()
    if textReflowTimer then textReflowTimer:Cancel() end
    textReflowTimer=C_Timer.NewTimer(0,function()
        textReflowTimer=nil
        if not (win and win:IsShown()) then return end
        local count,invalid=ctx:ReflowVisibleText(win)
        lastTextReflow={count=count,invalid=invalid}
    end)
end
function S.ReflowText()
    if win and win:IsShown() then QueueTextReflow() end
end
local SEARCH_WIDTH, SEARCH_HEIGHT, RESULT_WIDTH = 900, 594, 532
local SEARCH_ROW = 52
local function GroupLabel(key)
    for _,group in ipairs(S.categories) do if group.key==key then return group.label end end
    return "Home"
end
local function IconPath(id, size) return id and R.Icons.Path(id, size) end

function S.CanOpen(key)
    return key == nil or key=="foresight" or S.pages[key] ~= nil
end
function S.Frame() return win end
function S.IsShown() return win ~= nil and win:IsShown() end
function S.Selected() return currentKey end
function S.Workspace() return current end

local function Group(key)
    if key == "overview" or key == "explore" or key == "whatsNew" then return "home" end
    local page = K.pages[key]
    return page and page.group or (key and key:match("^category:(.+)$"))
end
local function RouteLabel(key)
    if key=="overview" then return "Home" elseif key=="explore" then return "Explore" elseif key=="whatsNew" then return "What's New" end
    local page=key and K.pages[key]
    return page and page.name or GroupLabel(Group(key))
end
-- A category holding one page is that page: no screen with a single card in front of it.
local function Only(key)
    local group=key and key:match("^category:(.+)$")
    if not group then return nil end
    if group=="profiles" or group=="sharing" then return group end
    local found
    for _,page in ipairs(K.GroupPages(group)) do
        if not page.failed then
            if found then return nil end
            found=page.key
        end
    end
    return found
end
local function BackRoute(key, prior)
    if key=="overview" then return nil end
    -- a workspace goes back to where its feature came from, never to its sibling workspace
    local feature=S.WorkspaceOf(key)
    if feature then
        if prior=="explore" or prior=="category:"..tostring(Group(feature)) then return prior end
        return "category:"..tostring(Group(feature))
    end
    if key=="sharing" then return "overview" end
    local page=K.pages[key]
    if page and page.parent and S.pages[page.parent] and key~="adventureTrackerLook" then return page.parent end
    if key=="explore" or key=="whatsNew" or key:match("^category:") or key=="profiles" then return "overview" end
    if prior=="explore" or prior=="category:"..tostring(Group(key)) then return prior end
    if Group(key)=="home" or Only("category:"..tostring(Group(key)))==key then return "overview" end
    return "category:"..tostring(Group(key))
end
local function NavPaint()
    local group = Group(currentKey)
    local compact=IsWide(currentKey)
    local sw=compact and FORESIGHT_SIDE or SIDEBAR
    U.Place(side,win,8,68,sw-8,HEIGHT-116)
    U.Place(sideRule,win,sw,68,1,HEIGHT-118)
    if navGroup~=group then navGroup=group; wipe(navOpen) end
    local inner=sw-32   -- the rows end before the scrollbar, whether or not it shows
    U.Place(navScroll,side,8,8,inner,HEIGHT-210)
    navBody:SetWidth(inner)
    local D=R.SettingsDiscovery
    local y, chosenY=0
    local root=K.Root(currentKey)
    for _,category in ipairs(S.categories) do
        local button=nav[category.key]
        if button then
            U.Place(button,navBody,0,y,inner)
            button:SetLabel(category.key=="alerts" and "Alerts" or compact and category.key=="economy" and "Inventory" or category.label)
            local list=childLists[category.key] or {}
            local guide=navGuides[category.key]
            if guide then guide:Hide() end
            local open=navOpen[category.key]
            if open==nil then open=group==category.key end
            button:SetExpanded(open)
            button:SetSelected(group==category.key and (#list==0 or currentKey=="category:"..category.key))
            -- a closed category says something inside it is new; open, its pages say which
            local inside=D and not open and D.GroupBadge(category.key)
            button:SetBadge(inside or nil, inside and D.GroupSummary(category.key))
            if button:IsShown() and group==category.key then chosenY=y end
            y=y+S.NAV_HEIGHT.category+2
            childTop[category.key]=y
            for _,child in ipairs(list) do
                local chosen=root and root.key==child.route or IsForesight(currentKey) and child.route=="reminders" or false
                child:SetShown(open)
                child:SetSelected(chosen)
                if open then
                    U.Place(child,navBody,26,y,inner-26)
                    if chosen then chosenY=y end
                    y=y+S.NAV_HEIGHT.feature+1
                end
                local badge=D and D.Badge(child.route)
                child:SetBadge(badge, badge and D.Summary(child.route))
            end
            -- one hairline under the category's art ties its pages to it
            if open and guide and #list>0 then
                local first=childTop[category.key]
                guide:Show();U.Place(guide,navBody,16,first,2,y-first-3)
            end
            if open and #list>0 then y=y+6 end
        end
    end
    navBody:SetHeight(math.max(1,y))
    navScroll:RefreshLayout()
    -- the page being read stays in view
    if chosenY then
        local tall,at=HEIGHT-210,navScroll:GetVerticalScroll()
        if chosenY<at then at=chosenY elseif chosenY+S.NAV_HEIGHT.category>at+tall then at=chosenY+S.NAV_HEIGHT.category-tall end
        navScroll:SetVerticalScroll(math.max(0,math.min(math.max(0,y-tall),at)))
    end
    U.Place(layoutRule,side,12,HEIGHT-195,sw-32,1)
    U.Place(layoutButton,side,12,HEIGHT-181,sw-32,38)
    U.Place(layoutHint,side,16,HEIGHT-139,sw-40)
    layoutHint:Hide()
    for key, button in pairs(nav) do
        local badge=R.SettingsDiscovery and R.SettingsDiscovery.GroupBadge(key)
        button:SetBadge(badge, badge and R.SettingsDiscovery.GroupSummary(key))
    end
    if backButton then
        backButton:SetShown(backDestination~=nil and not compact)
        if backDestination then backButton:SetLabel("‹ "..RouteLabel(backDestination)) end
        -- The back destination and the persistent feature title already
        -- describe the hierarchy; avoid repeating the same parent or title.
        contextText:SetText("")
    end
end
local function DismissSearch()
    if overlay then overlay:Hide() end
    if search then search:ClearFocus() end
end
local function GoResult(index)
    local hit = results[index]
    if not hit then return end
    local e = hit.entry
    DismissSearch()
    search:SetText("")
    S.Open(e.page, e.destination or (e.row and e.row.id))
end
-- "Overview" is where a page's settings are by default, so results leave it out of their path
local function ShortPath(path)
    return path and (path:gsub(Search.SEP .. "Overview", ""))
end
local function SelectResult(index, reveal)
    selected=math.max(1,math.min(#results,index))
    for i,row in ipairs(resultRows) do row:SetSelected(i==selected and results[i]~=nil) end
    local hit=results[selected]; local e=hit and hit.entry
    detail.title:SetText(e and e.label or "No matching settings")
    detail.path:SetText(e and ShortPath(e.breadcrumb) or "")
    detail.desc:SetText(e and (e.desc or e.tip or "") or "Try a feature name or setting.")
    detail.action:SetEnabled(e~=nil)
    local root=e and K.Root(e.page)
    local pageKey=root and root.key or e and e.page
    local hasPreview=U.FeaturePreview(detail.preview,pageKey,detail.preview:GetWidth(),detail.preview:GetHeight())
    detail.icon:SetShown(e~=nil and not hasPreview)
    detail.preview:SetShown(e~=nil)
    if e then
        R.Icons.Apply(detail.icon,e.icon or "workspaceSystem",72)
        if S.CanOpen(e.page) then
            detail.action:SetLabel((e.row or e.destination) and "Open setting" or "Open workspace")
            detail.status:SetText((e.row or e.destination) and "Open the setting in its feature workspace." or "Open the feature's configuration.")
        else
            detail.action:SetLabel("Open previous settings")
            detail.status:SetText("This feature is available in the previous settings window.")
        end
    else detail.status:SetText("") end
    if reveal and resultRows[selected] then
        local y=resultRows[selected].offset or 0
        local pos=resultScroll:GetVerticalScroll()
        if y<pos then resultScroll:SetVerticalScroll(y)
        elseif y+SEARCH_ROW>pos+resultScroll:GetHeight() then resultScroll:SetVerticalScroll(math.max(0,y+SEARCH_ROW-resultScroll:GetHeight())) end
    end
end
local function DrawSearch(query)
    if not win:IsShown() then return end
    if query:gsub("%s", "") == "" then overlay:Hide(); return end
    local hits = Search.Run(query)
    results={}
    local y, last, n = 0, nil, 0
    local groups=Search.Groups(hits,true)
    local order={Features=1,Settings=2,Related=3}
    table.sort(groups,function(a,b) return order[a.name]<order[b.name] end)
    for _, group in ipairs(groups) do
        for _, hit in ipairs(group.results) do
            n=n+1; results[n]=hit
            local row=resultRows[n]
            if not row then
                row=C.Button(ctx,resultContent,"",resultContent:GetWidth(),"nav",function() GoResult(row.index) end,SEARCH_ROW)
                row.text:Hide(); row.title=C.Text(ctx,row,"controlLabel"); row.title:SetPoint("TOPLEFT",46,-6); row.title:SetWidth(RESULT_WIDTH-58); row.title:SetWordWrap(false)
                row.path=C.Text(ctx,row,"supporting","","supportText"); row.path:SetPoint("TOPLEFT",46,-28); row.path:SetWidth(RESULT_WIDTH-58); row.path:SetWordWrap(false)
                row.icon=U.Icon(row,"workspaceSystem",8,9,34)
                row.group=C.Text(ctx,resultContent,"sectionTitle","","accentText")
                resultRows[n]=row
            end
            if last~=group.name then
                row.group:SetText(group.name); U.Place(row.group,resultContent,4,y,resultContent:GetWidth()-8); row.group:Show(); y=y+34
            else row.group:Hide() end
            last=group.name
            row.index=n; row.offset=y; U.Place(row,resultContent,0,y,resultContent:GetWidth(),SEARCH_ROW)
            row.title:SetText(Search.Highlight(hit.entry.label,query)); row.path:SetText(ShortPath(hit.entry.breadcrumb) or hit.entry.context or "")
            R.Icons.Apply(row.icon,hit.entry.icon or "workspaceSystem",34); row:Show(); y=y+SEARCH_ROW+4
        end
    end
    for i=n+1,#resultRows do resultRows[i]:Hide(); resultRows[i].group:Hide() end
    resultContent:SetHeight(math.max(1,y)); resultScroll:SetVerticalScroll(0); resultScroll:RequestLayout()
    overlay.heading:SetText("Search  ·  "..query)
    overlay:Show(); SelectResult(1)
end
function S.Search(query)
    if not S.IsShown() then S.Open("overview") end
    -- Programmatic EditBox events can be deferred by the native client.
    -- Populate the index synchronously before selecting an exact hit.
    settingQuery=true; search:SetText(query); settingQuery=false
    DrawSearch(query)
    if not (InCombatLockdown and InCombatLockdown()) then search:SetFocus() end
end

local function BuildSearch()
    search=C.Input(ctx,win,350,"",function(text) if overlay and not settingQuery then DrawSearch(text) end end)
    search:SetPoint("TOPRIGHT",-57,-17)
    local placeholder=C.Text(ctx,search,"supporting","Search settings","supportText"); placeholder:SetPoint("LEFT",12,0)
    search:HookScript("OnTextChanged",function(self) placeholder:SetShown(self:GetText()=="") end)
    search:SetScript("OnEscapePressed",function() search:SetText(""); DismissSearch() end)
    search:SetScript("OnEnterPressed",function() GoResult(selected) end)
    search:SetScript("OnArrowPressed",function(_,key)
        if overlay:IsShown() then SelectResult(selected+(key=="DOWN" and 1 or key=="UP" and -1 or 0),true) end
    end)
    overlay=C.Floating(ctx,win); overlay:SetSize(SEARCH_WIDTH,SEARCH_HEIGHT); overlay:SetPoint("TOPRIGHT",win,"TOPRIGHT",-56,-62)
    overlay:SetFrameStrata("FULLSCREEN_DIALOG"); overlay:SetFrameLevel(win:GetFrameLevel()+40); overlay:EnableMouse(true); overlay:Hide()
    ctx.popups[#ctx.popups+1]=overlay
    overlay.heading=U.Text(overlay,"Search","sectionTitle",20,13,800)
    local close=C.CloseButton(ctx,overlay,function() search:SetText(""); DismissSearch() end,29); close:SetPoint("TOPRIGHT",-12,-12)
    local divider=C.Divider(ctx,overlay); divider:SetPoint("TOPLEFT",14,-50); divider:SetPoint("TOPRIGHT",-14,-50)
    resultScroll,resultContent=C.Scroll(ctx,overlay); resultScroll:SetPoint("TOPLEFT",16,-62); resultScroll:SetSize(RESULT_WIDTH,SEARCH_HEIGHT-79); resultContent:SetWidth(RESULT_WIDTH)
    local detailWidth=SEARCH_WIDTH-RESULT_WIDTH-54
    detail=U.Panel(overlay,RESULT_WIDTH+40,62,detailWidth,SEARCH_HEIGHT-79,"worked_iron")
    detail.title=U.Text(detail,"","sectionTitle",15,14,detailWidth-30); detail.title:SetMaxLines(2)
    detail.path=U.Text(detail,"","supporting",15,65,detailWidth-30); detail.path:SetMaxLines(2)
    detail.preview=U.Panel(detail,15,110,detailWidth-30,144,"charcoal_panel")
    detail.icon=U.Icon(detail.preview,"workspaceSystem",(detailWidth-30-72)/2,36,72)
    detail.desc=U.Text(detail,"","body",15,270,detailWidth-30); detail.desc:SetMaxLines(7)
    detail.status=U.Text(detail,"","supporting",15,SEARCH_HEIGHT-186,detailWidth-30); detail.status:SetMaxLines(2)
    detail.action=U.Button(detail,"Open setting",15,SEARCH_HEIGHT-128,detailWidth-30,function() GoResult(selected) end,"primary",36)
    -- the words and the button follow the description, whatever its length
    detail.status:ClearAllPoints(); detail.status:SetPoint("TOPLEFT",detail.desc,"BOTTOMLEFT",0,-14); detail.status:SetWidth(detailWidth-30)
    detail.action:ClearAllPoints(); detail.action:SetPoint("TOPLEFT",detail.status,"BOTTOMLEFT",0,-12)
end

local function Build()
    if win then return end
    win=CreateFrame("Frame","TwichUISettingsCenterWindow",UIParent); win:SetSize(WIDTH,HEIGHT); win:SetPoint("CENTER"); win:SetFrameStrata("DIALOG"); win:SetClampedToScreen(true); win:EnableMouse(true); win:SetMovable(true); win:Hide()
    -- Controls are the Design Studio's, unchanged. The window keeps only its own shell tone and underlined tabs.
    ctx=Q.Context(win); ctx.fill = S.Fill; ctx.quietTabs = true
    -- the window wears the Design Studio's background; the panels inside it stay smooth
    ctx.materialStrength = { panel = .08 }
    -- secondary words a step brighter than the shared default, while the theme's own color is unchanged
    local hex = ctx.Hex
    function ctx:Hex(role)
        local value = hex(self, role)
        if role == "supportText" and tostring(value):lower() == "#a4a39f" then return "#BAB7B0" end
        return value
    end
    Q.Window(win)
    C.HeaderSurface(ctx,win,6,61,7)
    local brand=win:CreateTexture(nil,"ARTWORK"); brand:SetTexture(R.ICON); U.Place(brand,win,19,10,46,46)
    U.Text(win,"TwichUI","windowTitle",77,15,146)
    U.Text(win,"Settings Center","navigation",235,21,176)
    local grip=CreateFrame("Frame",nil,win); U.Place(grip,win,8,6,WIDTH-16,59)
    -- The shell itself receives mouse input; the title hit region must be
    -- above it. Raise only the actual header controls above this region.
    grip:SetFrameLevel(win:GetFrameLevel()+5);grip:EnableMouse(true);grip:RegisterForDrag("LeftButton")
    local moving,moveGeneration,startX,startY
    local function StartMovement(_,button)
        if moving or button and button~="LeftButton" then return end
        moving=true;moveGeneration=R.Profiles.Generation();startX,startY=win:GetCenter();win:StartMoving()
    end
    grip:SetScript("OnMouseDown",StartMovement)
    grip:SetScript("OnDragStart",StartMovement)
    local function StopMovement()
        if not moving then return end
        moving=false;win:StopMovingOrSizing()
        R.SettingsUI.ClampWindowPlace(win)
        local x,y=win:GetCenter()
        if not S.reviewPrivacy and moveGeneration==R.Profiles.Generation() and x and y and startX and startY
            and (math.abs(x-startX)>1 or math.abs(y-startY)>1) then
            R.SettingsUI.SaveWindowPlace(win,false,true)
            S.lastTitleDrag={dx=x-startX,dy=y-startY}
        end
    end
    grip:SetScript("OnDragStop",StopMovement)
    grip:SetScript("OnMouseUp",StopMovement)
    backButton=U.Button(win,"‹ Home",426,17,214,function() if backDestination then S.Open(backDestination) end end,"secondary",32)
    contextText=U.Text(win,"","supporting",657,24,WIDTH-1085); contextText:SetMaxLines(1)
    local close=C.CloseButton(ctx,win,S.Close,32); close:SetPoint("TOPRIGHT",-15,-16)
    -- no box around the navigation: one quiet rule separates it from the page
    side=C.Frame(ctx,"Frame",win); U.Place(side,win,8,68,SIDEBAR-8,HEIGHT-116)
    sideRule=C.Divider(ctx,win); sideRule:SetWidth(1); sideRule:SetHeight(HEIGHT-118); sideRule:SetPoint("TOPLEFT",SIDEBAR,-68)
    navScroll,navBody=C.Scroll(ctx,side,"compact")
    -- inside the panel and clear of its divider
    navScroll.ScrollBar:ClearAllPoints()
    navScroll.ScrollBar:SetPoint("TOPLEFT",navScroll,"TOPRIGHT",2,0)
    navScroll.ScrollBar:SetPoint("BOTTOMLEFT",navScroll,"BOTTOMRIGHT",2,0)
    for _,group in ipairs(S.categories) do
        local key=group.key
        local route=key=="home" and "overview" or (key=="profiles" or key=="sharing") and key or "category:"..key
        local guide=C.Fill(ctx,navBody,"accentText",.28,"ARTWORK")
        guide:ClearAllPoints();guide:Hide();navGuides[key]=guide
        nav[key]=S.NavRow(ctx,navBody,"category",group.label,group.utility and R.DesignTheme.Utility(group.utility,"brass",64) or IconPath(group.icon,64),function() navOpen[key]=nil; S.Open(route) end)
    end
    local labels={actionBars="Action Bars",personalVitals="Personal Vitals",healerWatch="Healer Watch",buffBack="Return the Favor",classBars="Class Resources",barGlows="Action Bar Glows",executeRange="Execute Range",echoesOfFaith="Echoes of Faith",auraweave="Auraweave",timeflow="Timeflow",mage="Mage",
        magicInventory="Magic Inventory",junkMarking="Junk marking",lootRolls="Loot rolls",restock="Vendor Restocking",workshop="Workshop",goldLedger="Gold Ledger",gear="Gear Comparison",
        adventure="Adventure Center",chronicle="Journey Chronicle",navigation="Navigation",fishing="Fishing",pins="Pins & Pings",npcs="Vendors & Trainers",guildLocations="Guild Locations",restedxp="RestedXP",
        adventureTracker="Dungeon Tracker",camping="Camping",cozyBag="Cozy Sleeping Bag",reminders="Foresight",notifications="Notifications",hazard="Hazard Alerts",
        tooltips="Tooltips",worldMap="World Map",mapToolbar="Map Toolbar",chatClean="Chat Cleaning",targetArt="Target Portrait",classPortrait="Player Portrait",markers="Markers",livingForge="Living Forge"}
    for groupKey,list in pairs(childLists) do
        for _,page in ipairs(K.GroupPages(groupKey)) do
            local route=page.key
            local button=S.NavRow(ctx,navBody,"feature",labels[route] or page.nav,nil,function() S.Open(route) end)
            button.route=route;button:Hide();list[#list+1]=button
        end
    end
    for key,list in pairs(childLists) do
        local button=nav[key]
        if button and #list>0 then
            button:SetExpander(function()
                local open=navOpen[key]
                if open==nil then open=navGroup==key end
                navOpen[key]=not open
                NavPaint()
            end)
        end
    end
    layoutRule=C.Divider(ctx,side)
    layoutButton=U.Button(side,"Unlock & Layout",12,HEIGHT-181,SIDEBAR-32,function() S.Open("layoutStudio") end,"primary",38)
    layoutButton:SetIcon(IconPath("settingsLayout",32))
    layoutHint=U.Text(side,"Arrange interface elements", "supporting",16,HEIGHT-139,SIDEBAR-40)
    viewport,content=C.Scroll(ctx,win); viewport:SetPoint("TOPLEFT",SIDEBAR+24,-84); viewport:SetSize(WIDTH-SIDEBAR-57,HEIGHT-136)
    content:SetWidth(WIDTH-SIDEBAR-57)
    pageHeader=C.Frame(ctx,"Frame",win); U.Place(pageHeader,win,SIDEBAR+24,84,WIDTH-SIDEBAR-57,65)
    pageIcon=U.Icon(pageHeader,"workspaceSystem",0,0,47)
    pageTitle=U.Text(pageHeader,"","windowTitle",60,0,WIDTH-SIDEBAR-120)
    pageDescription=U.Text(pageHeader,"","supporting",60,36,WIDTH-SIDEBAR-120); pageDescription:SetMaxLines(1)
    local pageRule=C.Divider(ctx,pageHeader); U.Place(pageRule,pageHeader,0,59,WIDTH-SIDEBAR-57,1)
    pageRule:ClearAllPoints();pageRule:SetPoint("TOPLEFT",0,-59);pageRule:SetPoint("TOPRIGHT",0,-59)   -- as wide as the page
    pageHeader:Hide()
    local bottom=C.Divider(ctx,win); bottom:SetPoint("BOTTOMLEFT",10,45); bottom:SetPoint("BOTTOMRIGHT",-10,45)
    footer=C.Text(ctx,win,"supporting","Changes are saved as you configure.","supportText"); footer:SetPoint("BOTTOMLEFT",18,16); footer:SetWidth(WIDTH-550); footer:SetMaxLines(1)
    fallbackButton=U.Button(win,"Open in previous settings",WIDTH-506,HEIGHT-38,230,function() if fallbackRow then U.Legacy(currentKey,fallbackRow) end end,"secondary",30); fallbackButton:Hide()
    doneButton=U.Button(win,"Done",WIDTH-104,HEIGHT-38,88,S.Close,"primary",30)
    foresightFooter=C.Frame(ctx,"Frame",win);U.Place(foresightFooter,win,10,HEIGHT-43,WIDTH-20,40);foresightFooter:Hide()
    BuildSearch()
    for _,control in ipairs({backButton,close,search}) do control:SetFrameLevel(grip:GetFrameLevel()+1) end
    win:SetScript("OnShow",function() R.FitToScreen(win);R.SettingsUI.RestoreWindowPlace(win,0) end)
    win:HookScript("OnHide",function()
        StopMovement()
        if refreshTimer then refreshTimer:Cancel(); refreshTimer=nil end
        if textReflowTimer then textReflowTimer:Cancel();textReflowTimer=nil end
        DismissSearch(); if clearFocus then clearFocus(); clearFocus=nil end; if current then current:Hide() end; R.SettingsLauncher.Closed()
    end)
    -- The shell uses the supported Escape registration path; anchored overlays close first.
    if UISpecialFrames then
        local escape={}
        function escape:IsShown() return S.IsShown() end
        function escape:Hide()
            if R.SettingsArtworkPicker and R.SettingsArtworkPicker.Shown() then R.SettingsArtworkPicker.Cancel()
            elseif overlay:IsShown() then search:SetText(""); DismissSearch()
            else
                for i=#ctx.popups,1,-1 do local popup=ctx.popups[i]; if popup:IsShown() then ctx:ClosePopovers(); return end end
                S.Close()
            end
        end
        _G.TwichUISettingsCenterEsc=escape; table.insert(UISpecialFrames,"TwichUISettingsCenterEsc")
    end
end

local function View(key)
    key=Presentation(key)
    local w=views[key]
    if w then return w end
    w=C.Frame(ctx,"Frame",content); w:SetPoint("TOPLEFT"); w:SetWidth(IsWide(key) and FORESIGHT_WIDTH or WIDTH-SIDEBAR-57); w:SetHeight(1); w:Hide()
    w.centerWorkspace=true; w.width=w:GetWidth(); w.page=key; w.ctx=ctx; w.refreshers={}; w.focus={}; w.review={}
    if key=="reminders" then w.height=FORESIGHT_HEIGHT;w.footer=foresightFooter end
    function w:Refresh()
        for _,fn in ipairs(self.refreshers) do fn() end
    end
    w:HookScript("OnSizeChanged",function(self)
        if current==self then content:SetHeight(self:GetHeight()); viewport:RequestLayout() end
    end)
    S.pages[key](w)
    w.review.compact=w.review.compact or function() return S.ReviewForesight1080() end
    if K.pages[key] and not w.hasWorkspace and not w.appendedDetails and key~="explore" and key~="whatsNew" and key~="profiles" then U.AppendDetails(w) end
    views[key]=w
    return w
end
-- The selector under a feature's title, showing which of its workspaces is on screen.
function S.PaintWorkspaces()
    if not (workspaceBar and workspaceBar:IsShown()) then return end
    workspaceBar:Paint(function(item)
        if item.route~=(S.ROUTE_ALIAS[currentKey] or currentKey) then return false end
        return not item.state or (current and current.workspaceState and current.workspaceState()==item.state) or false
    end)
end
local function ChooseWorkspace(item)
    if item.route~=currentKey then S.Open(item.route) end
    if item.state and current and current.SetWorkspace and currentKey==item.route then current.SetWorkspace(item.state) end
    S.PaintWorkspaces()
end
function S.Open(key,rowId)
    K.Describe()
    key=key or currentKey or "overview"
    key=Only(key) or key
    if key=="auction" then key="goldLedger" end   -- the old Auction House route
    -- Markers has no landing page of its own: it opens straight on a workspace.
    if key=="markers" then
        local name=rowId and K.rowsById[rowId] and K.rowsById[rowId]:GetName()
        key=name=="World markers" and "markersWorld" or name=="Marker bar" and "markersBar" or "markersTarget"
        rowId=nil
    end
    if key=="foresight" then key="reminders" end
    if rowId and S.pages.tooltips and K.pages.tooltips then
        local row=K.rowsById[rowId]
        if MOVED[rowId] or row and row:GetName()=="Tooltip Designer" then key="tooltips" end
    end
    local sameWorkspace=currentKey~=nil and Presentation(currentKey)==Presentation(key)
    if S.IsShown() and currentKey~=key and not sameWorkspace and current and current.RequestLeave and not S.reviewPrivacy then
        if not current:RequestLeave(function() S.Open(key,rowId) end) then return true end
    end
    if not S.pages[key] or (not K.pages[key] and not key:match("^category:")) then return R:OpenLegacySettings(key,rowId) end
    if R.SettingsUI and R.SettingsUI.IsShown() then R.SettingsUI.Close() end
    Build(); DismissSearch(); search:SetText(""); ctx:ClosePopovers()
    if R.SettingsArtworkPicker and R.SettingsArtworkPicker.Shown() then R.SettingsArtworkPicker.Cancel() end
    if clearFocus then clearFocus(); clearFocus=nil end
    fallbackRow,focusedRow,focusedFrame=nil,nil,nil; fallbackButton:Hide(); footer:SetText(({junkMarking=1,lootRules=1,magicInventory=1,hazardRules=1,chatCleanRules=1,reminders=1,tooltips=1,workshop=1})[key] and "Drafts with a Save button wait for Save. Other changes save as you configure." or "Changes are saved as you configure.")
    local prior=currentKey
    if current and prior~=key and not sameWorkspace then current:Hide() end
    if key~=prior or not backDestination then backDestination=BackRoute(key,prior) end
    currentKey=key
    local page=K.pages[key]
    if page and page.def.onShow and (key=="fishing" or key=="troubleshooting") then page.def.onShow() end
    -- The window is shown before a page is built: a page built on the first open, while the window was still
    -- hidden, drew nothing in the client for the rest of the session (Vendor restocking opened by capture or link).
    win:Show()
    current=View(key)
    if current.SetRoute then current:SetRoute(key) end
    if current.combatTabByRoute and prior~=key then current:SelectCombatTab(current.combatTabByRoute[key]) end
    local feature=S.WorkspaceOf(key)
    headerOffset=HasHeader(key) and (feature and 128 or 67) or 0
    pageHeader:SetShown(headerOffset>0)
    if headerOffset>0 then
        local displayed=feature and K.pages[feature] or K.pages[Presentation(key)] or page
        R.Icons.Apply(pageIcon,displayed.def.icon or page.def.icon or (K.Root(key) and K.Root(key).def.icon) or "workspaceSystem",47)
        pageTitle:SetText(displayed.def.cardName or displayed.name); pageDescription:SetText(displayed.def.description or "")
    end
    -- A feature the sharing format carries has one Share button, in the same place on every page.
    local group=headerOffset>0 and R:Enabled("setupSharing") and S.ShareGroup and S.ShareGroup(key)
    if group and not pageShare then
        pageShare=S.Canvas.ToolButton(ctx,pageHeader,"share",function()
            if not S.reviewPrivacy and pageShare.group then S.ShareDialog({feature=pageShare.group}) end
        end,{label="Share this feature"})
        U.Place(pageShare,pageHeader,WIDTH-SIDEBAR-95,6)
    end
    if pageShare then pageShare.group=group;pageShare:SetShown(group and true or false) end
    local full=IsForesight(key)
    local narrow=IsWide(key)
    local x=narrow and FORESIGHT_SIDE+12 or SIDEBAR+24
    U.Place(viewport,win,x,full and 68 or 84+headerOffset,current.width,full and FORESIGHT_HEIGHT or HEIGHT-136-headerOffset)
    local headerHeight=feature and 124 or 65
    if narrow and not full then U.Place(pageHeader,win,x,84,current.width,headerHeight) else U.Place(pageHeader,win,SIDEBAR+24,84,WIDTH-SIDEBAR-57,headerHeight) end
    if feature and not workspaceBar then
        workspaceBar=S.WorkspaceBar(ctx,pageHeader,WIDTH-SIDEBAR-57,ChooseWorkspace); S.workspaceBar=workspaceBar
        U.Place(workspaceBar,pageHeader,0,64)
    end
    if workspaceBar then
        workspaceBar:SetShown(feature~=nil)
        if feature then workspaceBar:Set(feature) end
    end
    content:SetWidth(current.width)
    foresightFooter:SetShown(full);footer:SetShown(not full);doneButton:SetShown(not full)
    U.Place(current,content,0,0); content:SetHeight(current:GetHeight()); viewport:SetVerticalScroll(0)
    win:Show(); current:Show()
    if not S.reviewPrivacy then
        if R.SettingsDiscovery then R.SettingsDiscovery.Visit(key,rowId) end
        local root=K.Root(key)
        if root and R.SettingsQuick and R.SettingsQuick.Eligible(root) then R.SettingsQuick.Visit(root.key) end
    end
    ctx:Refresh(current); current:Refresh(); viewport:RefreshLayout()
    S.PaintWorkspaces()
    if rowId then
        if current.selectRow then current.selectRow(rowId) end
        local f=current.focus[rowId]
        if not (f and f:IsVisible()) then
            for _,candidate in ipairs(current.focusCandidates and current.focusCandidates[rowId] or {}) do
                if candidate:IsVisible() then f=candidate; break end
            end
        end
        if f and f:IsVisible() then
            if current.RevealSetting then current:RevealSetting(f) end
            viewport:RefreshLayout(); local top,target=content:GetTop(),f:GetTop()
            if top and target then viewport:SetVerticalScroll(math.max(0,math.min(content:GetHeight()-viewport:GetHeight(),top-target-34))) end
            local control=f.control or f
            if control.SetFocused then control:SetFocused(true); clearFocus=function() control:SetFocused(false) end
            else
                local paint=f.centerSearchFocus or C.FocusOutline(ctx,f,"Controls/button_neutral"); f.centerSearchFocus=paint
                paint(true); clearFocus=function() paint(false) end
            end
            focusedRow,focusedFrame=rowId,f
            local row=K.rowsById[rowId]; footer:SetText(row and ("Selected setting · "..row:GetName()) or "Selected setting")
        else
            fallbackRow=rowId   -- no hand-off to the previous settings window
            local row=K.rowsById[rowId]; footer:SetText((row and row:GetName() or "This setting").." isn't shown on this page.")
        end
    end
    NavPaint(); win:Raise(); QueueTextReflow()
    U.Settle(current)
    return true
end
function S.Close()
    if current and S.IsShown() and current.RequestLeave and not S.reviewPrivacy and not current:RequestLeave(S.Close) then return end
    if win then win:Hide() end
end
function S.RestoreReviewRoute(key)
    if S.IsShown() then S.Close() end
    currentKey=key; backDestination=nil
end
function S.ReviewForesight1080()
    if not (S.reviewPrivacy and win and currentKey) then return false end
    local pw,ph=GetPhysicalScreenSize()
    local logicalWidth,logicalHeight=UIParent:GetWidth(),UIParent:GetHeight()
    if not pw or not ph or pw<=0 or ph<=0 then return false end
    local fit=R.FitScale(WIDTH,HEIGHT,logicalWidth*1920/pw,logicalHeight*1080/ph)
    win:SetScale(math.min(win:GetScale(),fit))
    R.SettingsUI.ClampWindowPlace(win)
    return true
end
-- The height a category directory has before it scrolls (a directory has no page header).
function S.DirectoryHeight() return HEIGHT - 136 end
function S.ScrollToTop() if current then viewport:SetVerticalScroll(0) end end
function S.Reveal(frame)
    if not (current and frame and frame:IsVisible()) then return end
    if current.RevealSetting then current:RevealSetting(frame) end
    viewport:RefreshLayout()
    local top,target=content:GetTop(),frame:GetTop()
    if not top or not target then return end
    local y,pos=top-target,viewport:GetVerticalScroll()
    local last=math.max(0,content:GetHeight()-viewport:GetHeight())
    if y<pos then viewport:SetVerticalScroll(math.min(last,math.max(0,y-12)))
    elseif y+frame:GetHeight()>pos+viewport:GetHeight() then viewport:SetVerticalScroll(math.min(last,math.max(0,y+frame:GetHeight()-viewport:GetHeight()+12))) end
end
function S.ScrollToBottom()
    if current then viewport:SetVerticalScroll(math.max(0,content:GetHeight()-viewport:GetHeight())) end
end
function S.Refresh()
    if S.IsShown() and current then current:Refresh(); NavPaint() end
end
-- the current page's review answer as it is (a table, a key), where ReviewState only says yes or no
function S.ReviewValue(state, ...)
    if current and current.review and current.review[state] then return current.review[state](...) end
end
function S.ReviewState(state, ...)
    if current and current.review and current.review[state] then return current.review[state](...) ~= false end
    return false
end
function S.ReviewSelectResult(page,rowId,activate)
    for i,hit in ipairs(results) do
        local e=hit.entry
        if e.page==page and ((not rowId and not e.row and not e.destination) or (e.destination==rowId and rowId~=nil) or (e.row and e.row.id==rowId)) then
            SelectResult(i,true)
            if activate then GoResult(i) end
            return true
        end
    end
    return false
end
function S.ReviewOpenControl(id)
    if not current then return false end
    local ids={}
    if id then ids[1]=id else for rowId in pairs(current.focus) do ids[#ids+1]=rowId end; table.sort(ids) end
    for _,rowId in ipairs(ids) do
        if id and current.selectRow then current.selectRow(rowId) end
        local f=current.focus[rowId]; local control=f and f.control
        if f and f:IsVisible() and control and (not control.IsEnabled or control:IsEnabled()) and (control.OpenMenu or control.Open) then
            S.Reveal(f)
            if control.OpenMenu then control:OpenMenu() else control:Open() end
            return true
        end
    end
    return false
end
function S.ReviewDiagnostics()
    local popups=0
    for _,popup in ipairs(ctx and ctx.popups or {}) do if popup:IsVisible() then popups=popups+1 end end
    return { titleDrag=S.lastTitleDrag, textReflow=lastTextReflow, combat=current and current.CombatReviewDetails and current:CombatReviewDetails(), openPopups=popups, inline=current and current.toolInline, focusedVisible=focusedFrame and C.InScrollViewport(focusedFrame,true)==true or false, foresight=current and current.ForesightReviewDetails and current:ForesightReviewDetails(), tracker=current and current.TrackerReviewDetails and current:TrackerReviewDetails(), transfer=current and current.TransferReviewDetails and current:TransferReviewDetails(), reorder=current and current.ReorderReviewDetails and current:ReorderReviewDetails(), focusedRow=focusedRow, fallbackRow=fallbackRow, page=currentKey, width=win and win:GetWidth(), height=win and win:GetHeight(), scale=win and win:GetEffectiveScale(), fonts=ctx and ctx:FontAudit(), frames=ctx and ctx.frames, active=ctx and ctx:Active(), contentHeight=current and current:GetHeight(), search=overlay and overlay:IsShown() }
end
-- Profile application can notify hundreds of settings in one transaction. Paint once
-- after the transaction and cancel the pending callback on window dismissal.
local function RequestRefresh()
    if not S.IsShown() or refreshTimer then return end
    refreshTimer=C_Timer.NewTimer(0,function() refreshTimer=nil; S.Refresh() end)
end
local oldChanged,oldRefresh=K.onSettingChanged,K.onRefresh
K.onSettingChanged=function(setting) if oldChanged then oldChanged(setting) end; RequestRefresh() end
K.onRefresh=function() if oldRefresh then oldRefresh() end; RequestRefresh() end
R.Switches.OnChange(RequestRefresh)
R.Profiles.OnChange(RequestRefresh)
R:On("PLAYER_REGEN_DISABLED",S.Refresh); R:On("PLAYER_REGEN_ENABLED",S.Refresh)
local function Refit()
    if S.IsShown() then R.FitToScreen(win);R.SettingsUI.ClampWindowPlace(win);QueueTextReflow() end
end
R:On("UI_SCALE_CHANGED",Refit)
R:On("DISPLAY_SIZE_CHANGED",Refit)
