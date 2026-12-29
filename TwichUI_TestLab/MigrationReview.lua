-- Owner-started native review of the migrated production interfaces. The
-- individual feature sweeps remain available for deeper focused recaptures.
local R, TL = TwichUI, TwichUI.TestLab
local M = {}
TL.MigrationReview = M
local selection, cleanup, count, workshopReview, workshopLists
local catalogOriginal, catalogOriginalDestination
local cleanOriginal
-- "acceptance" or one of its batches, "acceptance1" and on.
local BATCH=30
local function IsAcceptance(group) return type(group)=="string" and group:match("^acceptance%d?$")~=nil end
local function IsCleanReview(group)
    return IsAcceptance(group) or group=="auraweave" or group=="settingsclean" or group=="settingseditors" or group=="foresight" or group=="combatsettings" or group=="economysettings" or group=="adventuresettings" or group=="qolsettings" or group=="canvasrefine" or group=="finishing" or group=="databardesigner"
end
local function IsSettingsCatalog(group)
    return group=="settingsall" or group=="settingsreview" or group=="settingspolish" or group=="settingsexperience" or IsCleanReview(group)
end
local function IsSettingsReview(group)
    return group=="settingscenter" or IsSettingsCatalog(group)
end
local function Rect(frame)
    local x,y,w,h=frame:GetRect()
    return x and y and w and h and ("%.2f,%.2f,%.2f,%.2f"):format(x,y,w,h) or "unavailable"
end
local function Signature(frame)
    local root=Rect(frame)
    if root=="unavailable" or frame:GetWidth()<=0 or frame:GetHeight()<=0 then return nil end
    local values={root};local nodes={frame};local cursor=1
    while cursor<=#nodes and cursor<=64 do
        local node=nodes[cursor];cursor=cursor+1
        if node:IsVisible() then
            values[#values+1]=Rect(node)
            for _,region in ipairs({node:GetRegions()}) do
                if region:IsVisible() and region:IsObjectType("FontString") then values[#values+1]=region:GetText() or "" end
            end
            for _,child in ipairs({node:GetChildren()}) do nodes[#nodes+1]=child end
        end
    end
    return table.concat(values,"\031")
end
local function Close()
    if not cleanup then return end
    local close=cleanup;cleanup=nil;close()
end
local function FinderFixture()
    local art=R.GroupFinder.Art
    local names={"Blackrock Depths","Scholomance","Stratholme","Dire Maul (East)","Upper Blackrock Spire","Maraudon","Uldaman","Sunken Temple","Scarlet Monastery Cathedral","Zul'Farrak"}
    local leaders={"Sample Stoneward","Sample Dawnmend","Sample Gloamwatch","Sample Bracken","Sample Ironhelm","Sample Ember","Sample Moonleaf","Sample Thornbow","Sample Oakheart","Sample Silverwing"}
    local activities,rows={},{}
    for i,name in ipairs(names) do
        local activity={id=i,name=name,minLevel=45,maxLevel=60,capacity=5}
        activity.icon=art.ForActivity(activity);activity.iconSmall=art.ForActivity(activity,64)
        activities[i]=activity
        local damage=i%3+1
        local filled={TANK=1,HEALER=i%2,DAMAGER=damage}
        local roster={{name=leaders[i],class="WARRIOR",role="TANK"}}
        if filled.HEALER==1 then roster[#roster+1]={name="Sample Lightweaver",class="PRIEST",role="HEALER"} end
        for n=1,damage do roster[#roster+1]={name=({"Sample Raven","Sample Frost","Sample Ash"})[n],class=({"ROGUE","MAGE","HUNTER"})[n],role="DAMAGER"} end
        rows[i]={id=i,identity="sample-"..i,activities={i},activityName=name,icon=activity.iconSmall,
            leader=leaders[i],level=60,zone=i%2==0 and "Western Plaguelands" or "Burning Steppes",capacity=5,numMembers=#roster,
            filled=filled,openings={TANK=0,HEALER=1-filled.HEALER,DAMAGER=3-damage},roster=roster,
            playstyle=2,listingTitle="Dungeon run",listingNote="A representative synthetic listing."}
    end
    return {activities=activities,rows=rows,level=60}
end
local function GroupFinder(interaction)
    local w=R.GroupFinder and R.GroupFinder.Window
    if not (w and w.ShowReview) or w.IsShown() or (TwichUIGroupFinderPreview and TwichUIGroupFinderPreview:IsShown()) then
        return nil,nil,"close Group Finder before review"
    end
    cleanup=w.HideReview
    local frame=w.ShowReview(FinderFixture(),interaction)
    if not frame then return nil,nil,"full Group Finder unavailable" end
    return frame,"synthetic-fixture",nil,{visible=w.ReviewActive,verify=function(t) t:Check(w.visibleRows>0,"full Group Finder has representative listing rows") end}
end
local function Settings(page, designer)
    if R.SettingsUI and R.SettingsUI.IsShown() then return nil,nil,"close Settings before automated review" end
    local original=R.SettingsUI and R.SettingsUI.Selected()
    local timing={readOnly=true,now=TL.Runner.Now,record=function() end}
    R:OpenLegacySettings(page,nil,timing)
    local ui=R.SettingsUI
    if ui and ui.IsShown() then
        cleanup=function()
            -- Restore the original route once after a catalog, not after every image.
            if original and not IsSettingsCatalog(selection) then ui.Open(original,nil,timing) end
            ui.Close()
        end
    end
    if not (ui and ui.IsPageActive(page)) then return nil,nil,"Settings page unavailable" end
    if designer then
        local d=R.RemindersDesigner
        if not d then return nil,nil,"rule builder unavailable" end
        d.Open()
        if not d.Shown() then return nil,nil,"no rule builder available for current profile" end
        return d.Frame(),"owner-profile",nil
    end
    return ui.Frame(),"owner-profile",nil
end
local function Adventure(page, arg)
    local a=R.Adventure
    local w=a and a.Window
    if not (a and a.active and w) then return nil,nil,"Adventure Center unavailable" end
    if w.IsShown() then return nil,nil,"close Adventure Center before review" end
    local prior,argument=w.page,w.argument
    if not w.Open(page,arg,true) then return nil,nil,"page unavailable" end
    cleanup=function()
        w.Hide()
        if prior and prior~=page and w.pages[page].host then w.pages[page].host:Hide() end
        if prior then w.page,w.argument=prior,argument end
    end
    return w.Frame(),"owner-data",nil
end
local function Workshop(page)
    if not (R.WorkshopLauncher and R.WorkshopLauncher.Enabled() and R.WorkshopLauncher.Load()) then
        return nil,nil,"Workshop experimental consent or addon required"
    end
    local win=R.Workshop.Window
    if R.Workshop.Compact and R.Workshop.Compact.IsShown() then return nil,nil,"close Workshop Compact before review" end
    if MerchantFrame and MerchantFrame:IsShown() or TradeSkillFrame and TradeSkillFrame:IsShown() then
        return nil,nil,"close profession and merchant windows before review"
    end
    if not workshopReview then
        if win.IsShown() then return nil,nil,"close Workshop before review" end
        local original=win.Mode()
        cleanup=function() workshopReview=nil;win.Hide();win.SetMode(original) end
        workshopReview=win
        win.SetMode(page)
        win.Show()
    elseif win.IsShown() then
        win.SetMode(page)
    end
    if not win.IsShown() then return nil,nil,"Workshop window unavailable" end
    local opportunity=page=="overview" or page=="opps"
    local first=win.ReviewState()
    local function Ready()
        local state=win.ReviewState()
        if state.mode~=page then return false,"page changed" end
        if state.ready~=nil then return state.ready,state.readyWhy end
        if state.fillPending then return false,"recipe batches" end
        if opportunity and (state.opportunityRunning or state.opportunityPending>0) then return false,"opportunity calculation" end
        if opportunity and state.opportunityWaiting>0 then return false,"waiting for item or market references" end
        if opportunity and state.opportunityRefreshing then return false,"ranking publication" end
        if state.scheduled then return false,"scheduled render" end
        return true
    end
    local function Verify(t,key)
        local last=win.ReviewState()
        t:Fact(key..".workshop.redraw",("%d,%d"):format(last.renders-first.renders,last.flushes-first.flushes))
        t:Fact(key..".workshop.ready",("%s,%s,%d,%d,%s,%s"):format(tostring(last.scheduled),tostring(last.fillPending),last.opportunityPending,last.opportunityWaiting,tostring(last.opportunityRunning),tostring(last.opportunityRefreshing)))
        local lists=win.Lists()
        local function RecordList(id)
            local list=lists[id]
            if list and list.box:IsVisible() then
                local n=#(list.data or {})
                t:Fact(key..".workshop.rows."..id,n)
                workshopLists[n>0 and "populated" or "empty"]=true
            end
        end
        if page=="craft" then RecordList("recipes");RecordList("queue");RecordList("mats") else RecordList(page) end
        if opportunity then
            t:Fact(key..".workshop.progress",("%d,%d,%d,%d"):format(first.opportunitySettled,first.opportunityKnown,last.opportunitySettled,last.opportunityKnown))
            t:Fact(key..".workshop.batches",("%d,%d,%.2f"):format(last.opportunityBatches-first.opportunityBatches,last.opportunityInvalidations-first.opportunityInvalidations,last.opportunityWorstBatch))
        end
        local ready,why=Ready()
        local data=ready and "settled" or ("provisional: "..(why or "feature busy"))
        t:Fact(key..".workshop.data",data)
        if last.strategyState then t:Fact(key..".workshop.strategy",tostring(last.strategyState)..","..tostring(last.strategyPending or 0)..","..tostring(last.estimatePending or 0)) end
        t:Check(ready,"Workshop page data is fully ready for capture")
    end
    -- Cold opportunity work in the prior native run completed only 75 of 211
    -- recipes in 10 s. Give its real work a bounded preflight window separate
    -- from the unchanged visual-settle interval; retain failures if it expires.
    local dataWait=opportunity and 45 or 20
    return win.Frame(),"owner-data",nil,{ready=Ready,verify=Verify,dataWait=dataWait}
end

-- Pure fixture inputs feed the production renderer through its existing read
-- providers. A Lab-owned mouse shield prevents actions on synthetic rows.
local function ShoppingFixture()
    Close()
    local frame,origin,why,review=Workshop("shop")
    if not frame then return nil,origin,why end
    local W=R.Workshop
    local win,session=W.Window,W.Session
    local function Empty() end
    local function Have() return 0 end
    local function Stock() return 0,0 end
    local now=time()
    local entries={{crafts=1,mats={{item=14344,qty=7},{item=7078,qty=11}}}}
    local rows,summary=W.Materials.Rows(entries,Have,Stock)
    local prices={[14344]=1234567,[7078]=459782}
    local plan=W.Shopping.Plan{rows=rows,have=Have,stock=Stock,auction=function(item)
        local price=prices[item]
        return price and {price=price,qty=50,total=50,at=now,complete=true}
    end,vendor=Empty,sells=Empty,recipes=function() return {} end,picks={}}
    local context={summary=summary,sellers={},source={},now=now,engine="fixture",
        stock={bank={seen=true,counted=false,items={},age={}},guild={enabled=false}}}
    local fn,needed,picks=session.ShoppingPlan,session.NeededFor,session.picks
    local shield=CreateFrame("Frame",nil,UIParent)
    shield:SetAllPoints(frame);shield:SetFrameStrata("TOOLTIP");shield:EnableMouse(true);shield:EnableMouseWheel(true)
    local prior=cleanup
    cleanup=function()
        session.ShoppingPlan,session.NeededFor,session.picks=fn,needed,picks
        shield:Hide()
        prior()
    end
    local function FixtureActive() return win.IsShown() and win.Mode()=="shop" end
    local function ReadPlan()
        if FixtureActive() then return plan,context,"ready" end
        return fn()
    end
    session.ShoppingPlan=ReadPlan
    session.NeededFor=function(item)
        if FixtureActive() then return {},{{name="Sample crafting recipe"}} end
        return needed(item)
    end
    session.picks={}
    shield:Show()
    win.Render()
    local verify=review.verify
    review.visible=function() return FixtureActive() and shield:IsShown() and session.ShoppingPlan==ReadPlan end
    review.prepare=function(t)
        t:Wait(.05)
        local detail=win.Shop().detail
        detail.scroll:SetVerticalScroll(detail.scroll:GetVerticalScrollRange())
    end
    review.verify=function(t,key)
        verify(t,key)
        local shop=win.Shop()
        local currency=W.UI.Money
        local function CheckMoney(fs,amount,label)
            local text=fs and fs:GetText() or ""
            t:Fact(key..".fixture."..label,text)
            t:Check(fs and fs:IsVisible() and (fs.exact==amount or text:find(currency(amount),1,true)) and not (fs.IsTruncated and fs:IsTruncated()),
                label.." retains its full currency value")
        end
        t:Fact(key..".workshop.fixture","synthetic material quantities, market prices and storage using production renderer")
        t:Check(#(shop.list.data or {})==#plan.rows and #plan.rows==2,"two isolated shopping materials are rendered")
        local shown=0
        for _,row in ipairs(shop.list.rows) do
            if row:IsVisible() and row.data and prices[row.data.item] then
                shown=shown+1
                CheckMoney(row.spend.a,row.data.cash,"row-"..row.data.item)
            end
        end
        t:Check(shown==2,"both fixture currencies are visible")
        CheckMoney(shop.total,plan.totals.cash,"total")
        if shop.detail.data then
            local scroll,fs=shop.detail.scroll,shop.detail.cost
            CheckMoney(fs,shop.detail.data.cash,"detail")
            t:Fact(key..".fixture.detail.scroll",("%.1f,%.1f"):format(scroll:GetVerticalScrollRange(),scroll:GetVerticalScroll()))
            t:Check(fs:GetBottom()>=scroll:GetBottom()-1 and fs:GetTop()<=scroll:GetTop()+1,"detail currency is fully within the scrolled viewport")
        else t:Check(false,"the fixture has selected material details") end
    end
    return frame,"synthetic-fixture",nil,review
end

local function ChronicleDefault()
    local w=R.ChronicleWindow
    if not (w and w.ShowDefaultReview and w.HideDefaultReview and w.IsDefaultReview) then return nil,nil,"default Chronicle review unavailable" end
    cleanup=function() w:HideDefaultReview() end
    local frame=w:ShowDefaultReview()
    if not frame then return nil,nil,"close Chronicle and its appearance editor before review" end
    return frame,"default-appearance-preview",nil,{visible=function() return w:IsDefaultReview() end,verify=function(t,key)
        t:Check(w:IsDefaultReview(),"Chronicle is rendering the isolated default appearance")
        t:Fact(key..".chronicle.appearance","isolated default presentation of owner data with preferences preserved")
        t:Check(frame.chronicleMaterial:IsShown() and frame.commonHeader.band:IsShown() and frame.box.commonWell:IsShown(),"default shell, title and list surfaces use shared materials")
        t:Check(frame.new.commonControl:IsShown() and frame.filter.commonControl:IsShown(),"default buttons and filters use shared controls")
    end}
end
local function Fishing(page)
    if not (R.FishingLauncher and R.FishingLauncher.Load()) then return nil,nil,"Fishing addon unavailable" end
    local journal=R.Fishing.JournalUI
    if journal.Shown() then return nil,nil,"close Fishing Journal before review" end
    local original=journal.Page();journal.Open(page)
    cleanup=function() journal.Close();journal.Show(original) end
    return journal.Frame(),"owner-data",nil
end
function M.Plan()
    local poses={}
    local function Add(group,id,open,artOnly)
        poses[#poses+1]={category=group,id=id,open=open,artOnly=artOnly}
    end
    Add("settings","reminders",function() return Settings("reminders") end)
    Add("settings","rule-builder",function() return Settings("reminders",true) end)
    Add("settings","notification-controls",function() return Settings("notifications") end)
    Add("windows","magic-inventory",function()
        local w=R.MagicInventory and R.MagicInventory.Window
        if not w or w.IsShown() then return nil,nil,"close Magic Inventory or enable the feature" end
        w.Show(true);cleanup=w.Hide
        local frame=TwichUIMagicInventory
        if selection~="stabilization" or not frame then return frame,"owner-readonly-preview",nil end
        local scroll=frame.content and frame.content:GetParent()
        local initial=scroll and scroll:GetVerticalScroll()
        if scroll then cleanup=function() scroll:SetVerticalScroll(initial);w.Hide() end end
        return frame,"owner-readonly-preview",nil,{prepare=function(t)
            -- The game resolves the native scroll range during its layout pass.
            t:Wait(.05)
            if scroll then scroll:SetVerticalScroll(scroll:GetVerticalScrollRange()) end
        end,verify=function(t,key)
            if not scroll then t:Check(false,"Magic Inventory scroll viewport exists");return end
            local range,offset=scroll:GetVerticalScrollRange(),scroll:GetVerticalScroll()
            t:Fact(key..".inventory.scroll",("%.1f,%.1f"):format(range,offset))
            t:Check(math.abs(range-offset)<=1,"the bottom of the Magic Inventory content is reachable")
            local bottom,top=frame.content:GetBottom(),scroll:GetTop()
            t:Check(bottom and top and bottom>=scroll:GetBottom()-1 and bottom<=top+1,"last content edge fits within the viewport")
            for _,button in ipairs({frame.stop,frame.manage,frame.again}) do
                if button:IsVisible() then
                    local x,y,width,height=button:GetRect()
                    local l,b,w,h=frame:GetRect()
                    t:Check(x and l and x>=l-1 and y>=b-1 and x+width<=l+w+1 and y+height<=b+h+1,
                        "visible footer action fits its window")
                end
            end
        end}
    end)
    for _,page in ipairs({"overview","opps","craft","shop","advisor","ledger"}) do
        local id=page
        Add("workshop",id,function() return Workshop(id) end)
    end
    for _,page in ipairs({"overview","loot","readiness","players","history","progression","reputation"}) do
        local id=page
        Add("adventure",id,function() return Adventure(id) end)
    end
    for _,name in ipairs({"overview","bosses","loot","quests","prep","history","map"}) do
        local tab=name
        Add("adventure","journal-"..tab,function() return Adventure("journal",{instance=389,tab=tab}) end)
    end
    Add("windows","journey-chronicle",function()
        local w=R.ChronicleWindow
        if not w or TwichUIChronicle and TwichUIChronicle:IsShown() then return nil,nil,"close Chronicle before review" end
        w:Show();cleanup=function() w:Hide() end
        return TwichUIChronicle,"owner-data",nil,{verify=function(t,key)
            local a=R.ChronicleAppearance
            if a and a.HasCustomBackground and a.HasCustomLook and a.HasCustomAppearance then
                t:Fact(key..".chronicle.custom.background",a.HasCustomBackground())
                t:Fact(key..".chronicle.custom.border",a.HasCustomLook("borderTexture","borderColor","borderOpacity","borderSize"))
                t:Fact(key..".chronicle.custom.surfaces",a.HasCustomAppearance("headerColor","listColor","worn","accentColor","buttonStyle"))
                t:Fact(key..".chronicle.custom.type",a.HasCustomAppearance("font","headingFont","outline","customSizes","titleColor","headingColor","bodyColor","metaColor"))
            end
        end}
    end)
    Add("windows","group-finder-populated",function() return GroupFinder() end)
    Add("windows","group-finder-dungeons-dropdown",function() return GroupFinder("dropdown") end)
    Add("windows","group-finder-focused-search",function() return GroupFinder("focused-input") end)
    for _,page in ipairs({"overview","sessions","collections","locations","treasures"}) do
        local id=page
        Add("fishing",id,function() return Fishing(id) end)
    end
    Add("gameplay","marker-preview",function()
        local bar=R.MarkerBar
        if not bar or bar.Previewing() then return nil,nil,"marker preview unavailable or already open" end
        if not bar.ShowPreview(true) then return nil,nil,"marker preview unavailable" end
        cleanup=function() bar.ShowPreview(false) end
        local _,preview=bar.Bars()
        return preview.root,"synthetic-fixture",nil
    end,true)
    Add("gameplay","healer-watch-preview",function()
        local w=R.HealerWatcher
        if not (w and not w.PreviewActive() and w.PreviewStart(false)) then return nil,nil,"Healer Watch disabled or already previewing" end
        cleanup=w.PreviewStop
        return R.HealerDisplay.Frame(),"synthetic-fixture",nil
    end)
    Add("gameplay","fishing-cast-preview",function()
        if not (R.FishingLauncher and R.FishingLauncher.Load()) then return nil,nil,"Fishing unavailable" end
        local cast=R.Fishing.CastBar
        if not cast or cast.Shown() or R.Fishing.Action.LineOut() then return nil,nil,"Fishing cast bar is active" end
        cast.Preview(true,false);cleanup=function() cast.Preview(false,false);cast.Hide() end
        return cast.Frame(),"synthetic-fixture",nil
    end)
    Add("gameplay","active-dungeon-tracker",function()
        local frame=TwichUIAdventureTracker
        if not (frame and frame:IsVisible()) then return nil,nil,"manual active dungeon run required" end
        return frame,"live-owner-gameplay",nil
    end)
    return poses
end

-- The owner saw a clipped tooltip on the Specialization palette row. Require
-- the same explanatory text, a visible popup and physical pointer state. No
-- handler or tooltip-open method is called by the Lab.
local function RuleBuilderTooltip(t,frame)
    local function Read()
        local ctx=R.QuietForged.Context(frame)
        local popup=ctx.activeTooltip
        if not (popup and popup:IsVisible()) then return nil end
        local anchor=popup.designTooltipAnchor
        if not anchor then local _,relative=popup:GetPoint(1);anchor=relative end
        if not (anchor and anchor.IsMouseOver and anchor:IsMouseOver()) then return nil end
        local title,body
        for _,region in ipairs({popup:GetRegions()}) do
            if region:IsVisible() and region:IsObjectType("FontString") then
                local text=region:GetText() or ""
                if text=="Condition palette" then title=region end
                if text:find("Your talent specialization",1,true) and text:find("Equal highest totals count as tied.",1,true) then body=region end
            end
        end
        if title and body then return popup,title,body end
    end
    local function Ready()
        if Read() then return true end
        return false,"physical Specialization tooltip"
    end
    local function Observed(source)
        TL.Guided.End()
        t:Fact("guided.tooltip.input",source)
        R.Print("Hold the Specialization pointer in place until the screenshot is captured.")
        return {ready=Ready,signature=function() local p=Read();return p and Signature(p) end,
            verify=function(ctx,key)
                local popup,title,body=Read()
                ctx:Check(popup~=nil,"physical Specialization explanatory tooltip remains visible")
                if not popup then return end
                local clipped=TL.Live.Layout(ctx,popup,popup,key..".tooltip",nil,true)
                ctx:Fact(key..".tooltip.clipping",clipped)
                ctx:Fact(key..".tooltip.bounds",Rect(popup))
                ctx:Fact(key..".tooltip.body.height",body:GetHeight())
                ctx:Fact(key..".tooltip.input",source)
                ctx:Check(clipped==0 and not (title.IsTruncated and title:IsTruncated()) and not (body.IsTruncated and body:IsTruncated()),"tooltip title and complete wrapped explanation fit")
            end}
    end
    if not TL.Guided.Begin{title="Reminders Builder tooltip",lines={
        "Move to Specialization under Character in the Add a condition palette. Do not click or edit the rule.",
        "Hold the real tooltip open for the automatic native sample, or press F9 while hovering."},
        capture=function(source) return {source=source,observed=Ready()} end} then return nil end
    local deadline=TL.Runner.Now()+45
    local previous,heldAt,invalid=nil,nil,0
    while frame:IsVisible() and not InCombatLockdown() and TL.Runner.Now()<deadline do
        TL.Guided.Poll()
        local status,sample=TL.Guided.Status()
        if status=="sample" then
            if sample and sample.source~="button" and sample.observed then return Observed(sample.source) end
            invalid=invalid+1
            if not TL.Guided.Retry("Hover Specialization and hold for the native sample.") then break end
        elseif status=="failed" or status=="skipped" or status=="idle" then break end
        local popup=Read()
        if popup~=previous then previous,heldAt=popup,TL.Runner.Now() end
        if popup and TL.Runner.Now()-heldAt>=.75 then return Observed("pointer-hold") end
        t:Wait(.05)
    end
    t:Fact("guided.tooltip.invalid.samples",invalid)
    t:Fact("guided.tooltip.status",TL.Guided.Status())
    TL.Guided.End()
end

function M.StabilizationPlan()
    local all={}
    for _,pose in ipairs(M.Plan()) do all[pose.category.."."..pose.id]=pose end
    local poses={all["settings.rule-builder"],all["adventure.journal-overview"],
        all["windows.group-finder-populated"],all["windows.group-finder-dungeons-dropdown"],all["windows.group-finder-focused-search"],
        all["windows.journey-chronicle"],all["windows.magic-inventory"],
        all["workshop.overview"],all["workshop.opps"],all["workshop.craft"],all["workshop.shop"],all["workshop.advisor"]}
    poses[1]={category="settings",id="rule-builder-tooltip",open=poses[1].open,guided=RuleBuilderTooltip}
    return poses
end

local function QualifiedWorkshop(page)
    local frame,origin,why,review=Workshop(page)
    if not frame then return frame,origin,why,review end
    local win=R.Workshop.Window
    local original=review.verify
    review.verify=function(t,key)
        original(t,key)
        local inspected,clipped=0,0
        local function Fit(fs)
            if not (fs and fs:IsVisible() and (fs:GetText() or "")~="") then return end
            inspected=inspected+1
            if fs.IsTruncated and fs:IsTruncated() then clipped=clipped+1 end
        end
        if page=="opps" then
            local list=win.Lists().opps
            for _,row in ipairs(list.rows) do
                if row:IsVisible() then
                    for _,cell in ipairs({row.cost,row.sell,row.profit}) do Fit(cell.a);Fit(cell.b) end
                end
            end
            local detail=win.Opps().detail
            Fit(detail.cost);Fit(detail.sell);Fit(detail.sellUpper);Fit(detail.profit);Fit(detail.profitUpper)
            for _,mat in ipairs(detail.mats or {}) do Fit(mat.value) end
            local head=win.Heads().cost;Fit(head and head.text)
        elseif page=="craft" then
            local craft=win.Craft()
            for _,chip in ipairs(craft.professionChips or {}) do Fit(chip.text) end
        end
        t:Fact(key..".workshop.required.text",("%d,%d"):format(inspected,clipped))
        t:Check(inspected>0 and clipped==0,"qualification text fields are readable")
    end
    return frame,origin,why,review
end
function M.QualificationPlan()
    return {
        {category="settings",id="rule-builder-tooltip",open=function() return Settings("reminders",true) end,guided=RuleBuilderTooltip},
        {category="windows",id="journey-chronicle-default",open=ChronicleDefault},
        {category="workshop",id="opps",open=function() return QualifiedWorkshop("opps") end},
        {category="workshop",id="craft",open=function() return QualifiedWorkshop("craft") end},
        {category="workshop",id="shop-populated",open=ShoppingFixture},
    }
end

TL.Category{id="migration-review",label="V2.4 migrated production surfaces",optin=true}
local function AwaitReadiness(t,review,visible,key)
    local start=TL.Runner.Now()
    local deadline=start+review.dataWait
    local work,peak,samples=0,0,0
    local function Sample()
        local began=TL.Runner.Now()
        local ready,why=review.ready()
        local elapsed=TL.Runner.Now()-began
        work,peak,samples=work+elapsed,math.max(peak,elapsed),samples+1
        return ready,why
    end
    local ready,why=Sample()
    while not ready and visible() and TL.Runner.Now()<deadline do
        t:Wait(.2)
        ready,why=Sample()
    end
    t:Fact(key..".lab.readiness.sample.ms",("%.2f,%.2f,%d"):format(work*1000,peak*1000,samples))
    t:Fact(key..".feature.readiness",ready and "settled" or ("pending: "..(why or "feature busy")))
    t:Fact(key..".feature.wait.ms",("%.0f"):format((TL.Runner.Now()-start)*1000))
end

local function Short(fn,...)
    local ok,a,b,c,d=pcall(fn,...)
    if not ok or a==nil then return "none" end
    if type(a)=="number" then
        return b and ("%.0f/%.0f/%.0f/%.0f"):format(a,b,c or 0,d or 0) or ("%.2f"):format(a)
    end
    return tostring(a)
end

-- A page that drew nothing: what each frame under it reports, parents first, so the next capture says where it broke.
local function RecordBlankPage(t,key,root)
    local queue,i={{root,"page"}},1
    while queue[i] and i<=60 do
        local node,path=queue[i][1],queue[i][2];i=i+1
        local points={}
        for n=1,math.min(node:GetNumPoints(),4) do
            local point,to,relative,x,y=node:GetPoint(n)
            points[#points+1]=("%s>%s.%s(%.0f;%.0f)"):format(point,to==nil and "screen" or to==node:GetParent() and "parent" or "other",
                tostring(relative),x or 0,y or 0)
        end
        -- The report cuts long values, so anchors are their own short facts: the top frames, and any anchor
        -- that reaches past the parent.
        if i<=4 or table.concat(points):find(">other",1,true) then
            t:Fact(key..".anchor."..path,#points.." "..table.concat(points,"+"))
            t:Fact(key..".valid."..path,Short(node.IsRectValid,node))
        end
        t:Fact(key..".blank."..path,table.concat({
            node:GetObjectType(),"shown="..tostring(node:IsShown()),"visible="..tostring(node:IsVisible()),
            "rect="..Short(node.GetRect,node),"size="..Short(node.GetSize,node),
            "alpha="..Short(node.GetEffectiveAlpha,node),"scale="..Short(node.GetEffectiveScale,node),
            "level="..Short(node.GetFrameLevel,node),
            "scroll="..(node:GetObjectType()=="ScrollFrame" and Short(node.GetVerticalScroll,node) or "-"),
            "points="..table.concat(points,"+")},"|"))
        for n,child in ipairs({node:GetChildren()}) do
            if child:IsShown() and #queue<60 then queue[#queue+1]={child,path.."."..n} end
        end
    end
end

local function Photograph(t,pose)
    local name=pose.category.."-"..pose.id
    if (selection=="settingsexperience" or IsCleanReview(selection)) then
        local earlier=TL.Live.Obstruction()
        if earlier then
            t:Check(false,"a problem appeared between this screen and the one before: "..earlier)
            TL.Live.Record(t); TL.Live.Clear()
        end
    end
    local openedAt=TL.Runner.Now()
    local ok,frame,origin,why,review=xpcall(pose.open,function(err)
        return tostring(err).." | "..tostring(debugstack and debugstack(2) or debug.traceback())
    end)
    local prepareMs=(TL.Runner.Now()-openedAt)*1000
    if not ok then
        t:Check(false,"could not prepare "..name);t:Fact("coverage."..name,"error preparing interface")
        t:Note("error: "..tostring(frame):sub(1,390))
        if #tostring(frame)>390 then t:Note("error (more): "..tostring(frame):sub(391,780)) end
        R.Fault("migration review "..name,frame)
    elseif not frame or not frame:IsVisible() then
        t:Fact("coverage."..name,"pending: "..(why or "interface did not become visible"))
    else
        if pose.guided then
            review=pose.guided(t,frame)
            if not review then
                t:Fact("coverage."..name,"pending: native pointer observation unavailable")
                Close();t:Skip("native pointer observation unavailable")
            end
            origin="owner-profile-native-pointer"
        end
        if review and review.prepare then review.prepare(t) end
        -- A route that redirects or a page that closed itself costs this one screen, not the rest of the run.
        if review and review.visible and not InCombatLockdown() and not review.visible() then
            t:Fact("coverage."..name,"pending: page did not stay open")
            t:Check(false,"page did not stay open: "..name)
            return
        end
        count=count+1
        local key=("p%02d"):format(count)
        t:Fact(key..".feature.prepare.ms",("%.2f"):format(prepareMs))
        local function Visible() return frame:IsVisible() and not InCombatLockdown() and (not review or not review.visible or review.visible()) end
        t:Fact(key..".category",pose.category);t:Fact(key..".origin",origin)
        if (selection=="stabilization" or selection=="qualification") and review and review.dataWait then AwaitReadiness(t,review,Visible,key) end
        local failedBefore=t.failed or 0
        local label=name.."-"..origin
        if IsSettingsReview(selection) then
            label=name:gsub("(%l)(%u)","%1-%2"):lower()
            if pose.page then t:Fact(key..".page",pose.page) end
        end
        if TL.Live.Capture(t,count,label,nil,Visible,true,function()
            local clipped,fonts,textures,timing=TL.Live.Layout(t,frame,frame,key,nil,true,pose.artOnly)
            if IsSettingsReview(selection) then
                local l,b,w,h=frame:GetRect()
                if l and b and w and h then t:Fact(key..".bounds",("%.1f,%.1f,%.1f,%.1f"):format(l,b,w,h)) end
                t:Fact(key..".scale",frame:GetEffectiveScale())
            end
            t:Fact(key..".layout",table.concat({clipped,fonts,textures},","))
            t:Fact(key..".lab.layout.ms",("%.2f,%.2f,%.2f"):format(timing.wall*1000,timing.work*1000,timing.peak*1000))
            if review and review.verify then review.verify(t,key) end
            -- An opened route is not a drawn page: the page's own text must have a place inside the window.
            local center=R.SettingsCenter
            if center and center.Frame and frame==center.Frame() then
                local page,placed,queue,i,absent=center.Workspace(),0,{},1,false
                queue[1]=page
                local left,bottom,width,height=frame:GetRect()
                while queue[i] and i<=1000 do
                    local node=queue[i];i=i+1
                    if node:IsVisible() then
                        for _,region in ipairs({node:GetRegions()}) do
                            if region:IsVisible() and region:IsObjectType("FontString") and (region:GetText() or "")~="" then
                                local x,y,w,h=region:GetRect()
                                if x and y and w and h and w>0 and h>0 and left and x+w>left and x<left+width and y+h>bottom and y<bottom+height then
                                    placed=placed+1
                                    if region:GetText():find("not installed",1,true) then absent=true end
                                end
                            end
                        end
                        for _,child in ipairs({node:GetChildren()}) do queue[#queue+1]=child end
                    end
                end
                t:Fact(key..".page.placed.text",placed)
                if page.layoutRepair then t:Fact(key..".page.repair",page.layoutRepair) end
                if placed<5 and not (absent and pose.page=="restedxp") then RecordBlankPage(t,key,page) end
                if absent and pose.page=="restedxp" then
                    t:Fact(key..".page.state","provider not installed; its notice is on screen")
                else t:Check(placed>=5,"settings page content is on screen, not only its title and tabs") end
                -- A setting shown away from the page that declares it must be on its destination.
                if pose.page=="tooltips" then
                    for id,destination in pairs(center.movedSettings or {}) do
                        if destination=="tooltips" and R.SettingsKit.rowsById[id] then t:Check(page.focus[id]~=nil,"Tooltips shows "..id) end
                    end
                end
            end
        end,key,{seconds=.75,frames=4,timeout=5,signature=review and review.signature or function() return Signature(frame) end,ready=review and review.ready,report=true,
            requireUnobstructed=(selection=="settingsexperience" or IsCleanReview(selection)),
            keepGoing=(selection=="settingsexperience" or IsCleanReview(selection))})==false then
            if (selection=="settingsexperience" or IsCleanReview(selection)) then
                count=count-1
                t:Fact("coverage."..name,"pending: "..(TL.Live.Obstruction() or "this screen could not be photographed"))
            end
            return false
        end
        t:Fact("coverage."..name,((t.failed or 0)>failedBefore and "captured with exceptions: " or "captured: ")..origin)
    end
end
-- One screen, with any error it raised written against it.
local function RunPose(t,pose)
    local result=Photograph(t,pose)
    if (selection=="settingsexperience" or IsCleanReview(selection)) and TL.Live.Record(t)>0 then
        t:Check(false,"a Lua error was raised on this screen")
        TL.Live.Clear()
    end
    return result
end
local function RunCategory(t,group)
    if not selection then t:Skip("Start /tuilab migration capture [category]") end
    Close()
    if group=="workshop" then workshopLists={} end
    for _,pose in ipairs(M.Plan()) do
        if group==pose.category then
            if RunPose(t,pose)==false then return end
            if group~="workshop" then Close() end
            if t.Yield then t:Yield() end
        end
    end
    Close()
    if group=="workshop" then
        for _,kind in ipairs({"populated","empty"}) do
            t:Fact("coverage.workshop-state-"..kind,workshopLists[kind] and "captured: owner-data" or "pending: no visible owner-data state")
        end
        workshopLists=nil
    end
end
local categories={"settings","windows","workshop","adventure","fishing","gameplay"}
for _,name in ipairs(categories) do
    local group=name
    TL.Case{id="migration-review."..group,cat="migration-review",class="owned",budget=60,run=function(t) RunCategory(t,group) end}
end
local function RegisterFocused(group,plan)
    for i,pose in ipairs(plan) do
        local item,index=pose,i
        TL.Case{id="migration-review."..group.."-"..pose.category.."-"..pose.id,cat="migration-review",class=pose.guided and "guided" or "owned",budget=60,run=function(t)
            if selection~=group and not (selection=="tooltip" and group=="qualification" and item.guided) then t:Skip("Start /tuilab migration capture "..group) end
            if item.category=="workshop" then workshopLists=workshopLists or {} else Close() end
            RunPose(t,item)
            if item.category~="workshop" or index==#plan then Close();workshopLists=nil end
        end}
    end
end
RegisterFocused("stabilization",M.StabilizationPlan())
RegisterFocused("qualification",M.QualificationPlan())

-- The Settings Center review uses its real workspace, read-only page routes
-- and transient preview controls. Names in the profile workspace are aliased.
local function SettingsReviewUI()
    local ui=R.SettingsUI
    if not ui or ui.VisualReviewProtocol~=5 then return nil end
    for _, method in ipairs({"IsShown","Selected","Open","Close","Frame","IsPageActive","Navigate","Layout","View","Stats","SetReviewPrivacy","ReviewPrivacy"}) do
        if type(ui[method])~="function" then return nil end
    end
    return ui
end
local function Center(page, prepare, designer)
    local ui=SettingsReviewUI()
    if not ui then return nil,nil,"Settings Center development build does not match Test Lab" end
    if ui.IsShown() then return nil,nil,"close Settings before automated review" end
    if not ui.SetReviewPrivacy(true) then return nil,nil,"Settings review privacy could not be enabled" end
    local opened,frame,origin,why=pcall(Settings,page,designer)
    local previous=cleanup
    local restore
    cleanup=function()
        local ok,err=true,nil
        if restore then ok,err=pcall(restore) end
        local closed,why=true,nil
        if previous then closed,why=pcall(previous) end
        ui.SetReviewPrivacy(false)
        if not ok then R.Fault("restore settings visual pose",err) end
        if not closed then R.Fault("close settings visual pose",why) end
    end
    if not opened then error(frame,0) end
    if not frame then return frame,origin,why end
    local review
    if prepare then review,restore=prepare(ui,frame) end
    review=review or {}
    local verify=review.verify
    review.verify=function(t,key)
        local stats=ui.Stats()
        t:Fact(key..".settings.described",stats.described)
        t:Fact(key..".settings.drawn",stats.drawn)
        t:Fact(key..".settings.search-index",stats.searchIndex)
        local function Font(role,field)
            if not field or not field.GetFont then return end
            local file,size=field:GetFont()
            if type(file)=="string" and type(size)=="number" then
                t:Fact(key..".font."..role,("%s,%.1f"):format(file:match("[^/\\]+$") or file,size))
            end
        end
        local window=ui.Frame()
        local view=ui.View(page)
        Font("window",window.craftElements and window.craftElements.brand)
        Font("heading",view and view.title)
        if view and view.experience then t:Fact(key..".settings.destination",view.task or "single page") end
        if R.SettingsPreviews then t:Fact(key..".preview.playing",R.SettingsPreviews.Playing()) end
        if R.SettingsCompanion then t:Fact(key..".preview.scenes",R.SettingsCompanion.SceneCount()) end
        if verify then verify(t,key) end
    end
    return frame, "native-owner-config-preview", nil, review
end
function M.SettingsCenterPlan()
    local function Pose(id,page,prepare,designer)
        return {category="settingscenter",id=id,page=page,open=function() return Center(page,prepare,designer) end}
    end
    local function Home(mode)
        return function(ui)
            local view=ui.View("overview");local hero=view.hero
            local old,query=hero.shown,hero.find:GetText()
            hero.shown=mode;hero.find:SetText("");ui.Layout(view)
            return nil,function() hero.shown=old;hero.find:SetText(query);ui.Layout(view) end
        end
    end
    local function Control(id,open,verify)
        return function(ui)
            ui.Navigate("globalAppearance",id)
            local v=ui.View("globalAppearance").rows[id]
            return {prepare=function(t)
                t:Wait(.25) -- the existing reveal may scroll again on its next frame
                if v and v.control then open(v) end
            end,verify=function(t) t:Check(v and v.control and verify(v),"shared editor popup opened") end,
            signature=function()
                local signature=Signature(ui.Frame())
                return signature and signature..":"..tostring(v and v.control and verify(v)) or nil
            end}
        end
    end
    return {
        Pose("home","overview"),
        Pose("directory","explore"),
        Pose("whats-new","whatsNew"),
        Pose("search","overview",function(ui)
            local search=ui.Frame().craftElements and ui.Frame().craftElements.search
            if search then search:SetText("mana") else ui.SetQuery("mana") end
        end),
        Pose("search-portal","overview",function(ui)
            local search=ui.Frame().craftElements and ui.Frame().craftElements.search
            if search then search:SetText("porta") else ui.SetQuery("porta") end
        end),
        Pose("changed","overview",Home("changed")),
        Pose("healer-selection","healerWatch",function(ui)
            local c=R.SettingsCompanion;local watcher=R.HealerWatcher
            local old,scenario=c.SelectedPart(),watcher.Scenario()
            local reopen=c.Active()~="healerWatch"
            if reopen then c.Toggle(ui.View("healerWatch")) end
            watcher.SetScenario("low");c.Refresh()
            local selected=c.SelectPart("healerWatch.bar")
            return {verify=function(t)
                t:Check(selected and c.SelectedPart()=="healerWatch.bar","semantic mana-bar selection reached the inspector")
                local f=c.Frame();if f and f:IsVisible() then TL.Live.Layout(t,f,f,"healer-preview",nil,true) end
            end},function()
                watcher.SetScenario(scenario);c.Refresh()
                if old then c.SelectPart(old) end
                if reopen and c.Active()=="healerWatch" then c.Toggle(ui.View("healerWatch")) end
            end
        end),
        Pose("reminders-collection","reminders"),
        Pose("reminders-builder","reminders",nil,true),
        Pose("inventory-rules","magicInventory"),
        Pose("sharing","sharing"),
        Pose("profiles","profiles"),
        Pose("appearance","globalAppearance"),
        Pose("font-browser","globalAppearance",Control("themeHeadingFont",function(v) v.control:OpenMenu() end,
            function(v) return v.control.ReviewDetails and v.control:ReviewDetails().shown or R.SettingsWidgets.MenuShown() end)),
        Pose("color-picker","globalAppearance",Control("themeAccent",function(v)
            R.SettingsWidgets.ColorPicker.Open(v.control,v.row:GetSetting():GetValue(),function() end)
        end,function() return R.SettingsWidgets.ColorPicker.Shown() end)),
    }
end
RegisterFocused("settingscenter",M.SettingsCenterPlan())
local catalogRequested
function M.SettingsCatalogPlan()
    local plan = {}
    for _, page in ipairs(R.SettingsKit.NavOrder()) do
        local key = page.key
        plan[#plan+1] = {category="settings-"..page.group,id=key,page=key,open=function() return Center(key) end}
    end
    return plan
end
-- Representative interaction states and the actual page catalog share one report.
function M.SettingsReviewPlan()
    local plan, covered = {}, {}
    local primary = { home=true, directory=true, ["whats-new"]=true,
        ["reminders-collection"]=true, ["inventory-rules"]=true,
        sharing=true,profiles=true,appearance=true }
    for _, pose in ipairs(M.SettingsCenterPlan()) do
        local page=R.SettingsKit.pages[pose.page]
        if page then
            pose.category="settings-"..page.group
            plan[#plan+1]=pose
            if primary[pose.id] then covered[pose.page]=true end
        end
    end
    local function Advanced()
        return Center("healerWatch",function(ui)
            local v=ui.View("healerWatch")
            local target="healerWatchBarTexture"
            ui.Navigate("healerWatch",target)
            return {verify=function(t) t:Check(v.task=="Overview" and v.rows[target].frame:IsVisible(),"exact setting opens its directly accessible destination") end}
        end)
    end
    if R.SettingsKit.pages.healerWatch then
        plan[#plan+1]={category="settings-combat",id="healer-advanced",page="healerWatch",open=Advanced}
    end
    local fixtures=TL.SettingsReviewFixtures
    if fixtures then
        local function Fixture(id,open)
            plan[#plan+1]={category="settings-profiles",id=id,open=function()
                local f,o,w,r,c=open();cleanup=c;return f,o,w,r
            end}
        end
        Fixture("recovery-review",fixtures.ProfileRecovery)
        Fixture("sharing-scope",fixtures.Sharing)
    end
    for _, pose in ipairs(M.SettingsCatalogPlan()) do
        if not covered[pose.page] then plan[#plan+1]=pose end
    end
    local grouped={}
    for _, group in ipairs(R.SettingsKit.GROUPS or {}) do
        local category="settings-"..group.key
        for _, pose in ipairs(plan) do if pose.category==category then grouped[#grouped+1]=pose end end
    end
    if #grouped==#plan then return grouped end
    return plan
end

-- Final UX polish deliberately samples only changed areas and real open
-- overlays. The established catalog and representative commands remain usable.
function M.SettingsPolishPlan()
    local plan, existing = {}, {}
    for _, pose in ipairs(M.SettingsCenterPlan()) do existing[pose.id]=pose end
    local function Reuse(id,category)
        local pose=existing[id]
        pose.category="settings-"..category
        plan[#plan+1]=pose
    end
    local function Page(id,category,key,prepare)
        plan[#plan+1]={category="settings-"..category,id=id,page=key,
            open=function() return Center(key,prepare) end}
    end
    Reuse("home","home")
    Reuse("directory","home")
    Reuse("search","home")
    Page("search-exact-setting","home","overview",function(ui)
        local search=ui.Frame().craftElements and ui.Frame().craftElements.search
        if search then search:SetText("Show the Food button") else ui.SetQuery("Show the Food button") end
    end)
    Reuse("healer-selection","combat")
    Page("healer-docked-actual","combat","healerWatch",function(ui)
        local c=R.SettingsCompanion
        local view=ui.View("healerWatch")
        local reopen=c.Active()~="healerWatch"
        if reopen then c.Toggle(view) end
        local sample=c.Frame()
        local oldZoom=sample and sample.zoom and sample.zoom.value
        local moved=false
        if sample and sample.placement=="inline" and view.canDock and sample.dock:IsShown() then
            sample.dock:Click();moved=true
        end
        if sample and sample.zoom and sample.zoom.onPick then sample.zoom.onPick("actual") end
        return {verify=function(t,key)
            t:Check(sample and sample:IsVisible() and sample.zoom.value=="actual","actual-size preview remains visible")
            if sample and sample:IsVisible() then
                t:Fact(key..".preview.placement",sample.placement)
                t:Fact(key..".preview.docking",view.canDock and "supported" or "inline or overlay fallback")
                if view.canDock then t:Check(sample.placement=="right" or sample.placement=="left","preview docked beside Settings") end
                TL.Live.Layout(t,sample,sample,"healer-docked-preview",nil,true)
            end
        end,signature=function()
            local signature=Signature(ui.Frame())
            local previewSignature=sample and sample:IsVisible() and Signature(sample)
            return signature and previewSignature and signature..":"..previewSignature..":"..tostring(sample.placement)..":"..tostring(sample.zoom and sample.zoom.value) or nil
        end},function()
            if sample and oldZoom then sample.zoom.onPick(oldZoom) end
            if moved and sample and sample.placement~="inline" then sample.dock:Click() end
            if reopen and c.Active()=="healerWatch" then c.Toggle(view) end
        end
    end)
    Page("bar-glows","combat","barGlows")
    Page("fishing","adventure","fishing")
    Page("adventure","adventure","adventure")
    Page("workshop","economy","workshop")
    Page("notifications-look","qol","notificationsLook")
    Page("food","qol","food")
    Reuse("font-browser","appearance")
    Reuse("color-picker","appearance")
    plan[#plan+1]={category="settings-profiles",id="sharing-scope",open=function()
        local fixture=TL.SettingsReviewFixtures
        if not fixture then return nil,nil,"sharing review helper unavailable" end
        local frame,origin,why,review,close=fixture.Sharing()
        cleanup=close
        return frame,origin,why,review
    end}
    return plan
end

-- Six representative experiences, their real navigation, visual choices and
-- transient editor states. The walkthrough never clicks a persisted choice,
-- starts fishing, runs a protected action, saves a reminder or applies a theme.
function M.SettingsExperiencePlan()
    local plan, existing = {}, {}
    for _, pose in ipairs(M.SettingsCenterPlan()) do existing[pose.id]=pose end
    local function Reuse(id, category)
        local pose=existing[id]
        pose.category="settings-"..category
        plan[#plan+1]=pose
    end
    local function Page(id, category, key, destination, extra, designer, synthetic)
        plan[#plan+1]={category="settings-"..category,id=id,page=key,open=function()
            local frame,origin,why,details=Center(key,function(ui,frame)
                if destination then ui.Navigate(key,nil,destination) end
                local review,restore
                if extra then review,restore=extra(ui,frame) end
                review=review or {}
                local verify=review.verify
                review.verify=function(t,tag)
                    local view=ui.View(key)
                    if destination then t:Check(view and view.task==destination and ui.Selected()==key,"canonical destination selected") end
                    if verify then verify(t,tag) end
                end
                return review,restore
            end,designer)
            return frame,synthetic and "synthetic-fixture" or origin,why,details
        end}
    end
    local function Choice(rowId, selector)
        return function(ui)
            local page=ui.Selected()
            ui.Navigate(page,rowId)
            local row=ui.View(page).rows[rowId]
            return {prepare=function(t)
                t:Wait(.25)
                if row and row.control and selector and row.control.OpenMenu then row.control:OpenMenu() end
            end,verify=function(t)
                t:Check(row and row.frame:IsVisible(),"registered control revealed")
                if selector then t:Check(row and row.control and (R.SettingsWidgets.MenuShown() or row.control.ReviewDetails and row.control:ReviewDetails().shown),"registered selector open") end
            end}
        end
    end
    local function Healer(part, scenario, rowId)
        return function(ui)
            local c,watcher=R.SettingsCompanion,R.HealerWatcher
            local view=ui.View("healerWatch")
            local reopen=c.Active()~="healerWatch"
            if reopen then c.Toggle(view) end
            local sample=c.Frame()
            local oldPart,oldScenario=c.SelectedPart(),watcher.Scenario()
            local oldZoom=sample and sample.zoom and sample.zoom.value
            local moved=sample and sample.placement~="inline" and sample.dock:IsShown()
            if moved then sample.dock:Click() end
            if sample and sample.zoom and sample.zoom.onPick then sample.zoom.onPick("fit") end
            watcher.SetScenario(scenario or "normal");c.Refresh()
            if part then c.SelectPart("healerWatch."..part) end
            if rowId then ui.Navigate("healerWatch",rowId) end
            return {verify=function(t,key)
                t:Check(sample and sample:IsVisible(),"configured gameplay preview visible")
                if part then t:Check(c.SelectedPart()=="healerWatch."..part,"semantic component selected") end
                local inspector=view.inspector
                if view.w>=780 and view.task=="Overview" then
                    t:Check(inspector and inspector.card:IsVisible() and #inspector.rows>0,"existing setting controls displayed in contextual inspector")
                end
                if sample then TL.Live.Layout(t,sample,sample,"healer-preview",nil,true) end
                if c.ComparisonCount then
                    local count=c.ComparisonCount()
                    t:Fact(key..".preview.state-comparison",count)
                    if sample and sample.canvas:GetWidth()>=666 then t:Check(count==3,"normal, low and critical examples displayed") end
                end
            end},function()
                watcher.SetScenario(oldScenario);c.Refresh()
                if oldPart then c.SelectPart(oldPart) end
                if oldZoom and sample then sample.zoom.onPick(oldZoom) end
                if moved and sample and sample.placement=="inline" then sample.dock:Click() end
                if reopen and c.Active()=="healerWatch" then c.Toggle(view) end
            end
        end
    end
    Page("healer-overview","combat","healerWatch","Overview",Healer("bar","normal"))
    Page("healer-selection","combat","healerWatch","Overview",Healer("name","low"))
    Page("healer-layout-choices","combat","healerWatch","Overview",Healer("panel","normal","healerWatchPreset"))
    Page("healer-behavior","combat","healerWatch","Behavior")
    Page("healer-visibility","combat","healerWatch","Visibility")
    Page("fishing-mode-choices","adventure","fishing","Overview",Choice("fishingMode"))
    Page("fishing-assistance","adventure","fishing","Assistance",Choice("fishingLure",true))
    Page("fishing-presentation","adventure","fishing","Presentation")
    Page("adventure-overview","adventure","adventure","Overview")
    Page("adventure-tracker-selection","adventure","adventureTracker","Dungeon Tracker",function()
        local editor=R.AdventureTrackerDesigner
        local demo=editor.BeginDemo()
        local selected=demo and editor.SelectComponent("portraits")
        if demo and not selected then
            local layout=editor.Layout()
            selected=layout.items[1] and editor.SelectComponent(layout.items[1].id)
        end
        return {verify=function(t) t:Check(demo and selected,"isolated tracker component selected for inspector") end},function() if demo then editor.EndDemo() end end
    end,nil,true)
    Page("adventure-appearance","adventure","adventureTrackerLook","Tracker appearance")
    Page("adventure-group-finder","adventure","adventure","Group Finder")
    Page("food-overview-choices","qol","food","Overview",function(ui)
        local rows=ui.View("food").rows
        return {verify=function(t) t:Check(rows.foodDrinkFood and rows.foodDrinkFood.visualToggle and rows.foodDrinkDrink and rows.foodDrinkDrink.visualToggle and rows.foodDrinkLayout and rows.foodDrinkLayout.strip,"independent display and real layout choices use registered settings") end}
    end)
    Page("food-layout-preview","qol","food","Overview",Choice("foodDrinkLayout"))
    Page("food-appearance-selector","qol","food","Overview",Choice("foodDrinkBorderTexture",true))
    Page("reminders-collection","qol","reminders","Overview",function()
        local page=R.RemindersPage
        local previous=page.Destination()
        page.ShowDestination(1)
        return {verify=function(t) t:Check(page.Parts().frame:IsVisible(),"reminder collection prepared") end},function() page.ShowDestination(previous) end
    end)
    Page("reminders-placement","qol","reminders","Overview",function()
        local page=R.RemindersPage
        local previous=page.Destination()
        page.ShowDestination(3)
        return {verify=function(t) t:Check(page.Selected()~=nil and page.Destination()==3,"existing reminder placement editor selected") end},function() page.ShowDestination(previous) end
    end)
    Page("reminders-guided-rules","qol","reminders",nil,function()
        local designer=R.RemindersDesigner
        return {prepare=function(t)
            t:Wait(.2)
            local draft=designer.DraftView()
            if draft and draft.conditions and draft.conditions[1] then designer.SelectPath({1}) end
        end,verify=function(t) t:Check(designer.Shown() and designer.DraftView()~=nil,"existing reminder condition draft shown without saving") end}
    end,true)
    Page("reminders-grouped-rules","qol","reminders",nil,function()
        local designer=R.RemindersDesigner
        designer.SetAdvanced(true)
        return {verify=function(t) t:Check(designer.Shown() and designer.DraftView()~=nil,"condition groups shown in unsaved draft") end}
    end,true)
    Page("theme-overview","appearance","globalAppearance","Theme")
    Reuse("color-picker","appearance")
    Reuse("font-browser","appearance")
    Page("theme-texture-browser","appearance","globalAppearance","Theme",Choice("themeWindowMaterial",true))
    Page("theme-sounds","appearance","globalAppearance","Sounds & motion")
    return plan
end

-- The owner controls this real recovery surface. Capture its current step
-- without choosing a profile or confirming an association on their behalf.
TL.Case{id="migration-review.profile",cat="migration-review",class="owned",budget=15,run=function(t)
    if selection~="profile" then t:Skip("Start /tuilab migration capture profile") end
    local guide=R.ProfileRecoveryUI
    local frame=guide and guide.Frame()
    if not frame or not guide.IsShown() then t:Skip("Open the profile recovery guide first") end
    local function Visible() return guide.IsShown() and not InCombatLockdown() end
    count=count+1
    t:Fact("p01.category","profile");t:Fact("p01.origin","owner-profile-native")
    TL.Live.Capture(t,count,"profile-recovery-guide",nil,Visible,true,function()
        local clipped=TL.Live.Layout(t,frame,frame,"p01",nil,true)
        t:Check(clipped==0,"recovery guide text is readable")
    end,"p01",{seconds=.55,frames=3,timeout=5,signature=function() return Signature(frame) end,report=true})
end}
TL.Case{id="migration-review.diagnostics",cat="migration-review",class="owned",run=function(t)
    if not selection then t:Skip("Start /tuilab migration capture [category]") end
    local designer=selection=="databardesigner"
    t:Fact("capture.surface","migration");t:Fact("capture.mode",designer and selection or "focused");t:Fact("capture.phase","candidate")
    t:Fact("capture.selection",selection);t:Fact("evidence.kind","native-client-screenshot")
    local width,height=GetPhysicalScreenSize()
    t:Fact("physical.width",width);t:Fact("physical.height",height);t:Fact("effective.scale",UIParent:GetEffectiveScale())
    t:Fact("ui.width",UIParent:GetWidth());t:Fact("ui.height",UIParent:GetHeight())
    local meta=C_AddOns and C_AddOns.GetAddOnMetadata
    local revision=meta and meta(designer and R.ADDON or "TwichUI_TestLab",designer and "X-Build" or "X-TwichUI-Revision")
    t:Fact("source.revision",revision or "unavailable")
    t:Fact("source.base",meta and meta("TwichUI_TestLab","X-TwichUI-Source-Base") or "unavailable")
    t:Fact("capture.expected",count)
    if selection=="combatsettings" then
        local available,unavailable={},{}
        for _,key in ipairs({"healerWatch","buffBack","classBars","classBarsLayout","classBarsLook","classBarsEffects","barGlows","barGlowsSpells","executeRange","echoesOfFaith","mage","refreshmentShares"}) do
            local list=R.SettingsKit.pages[key] and available or unavailable
            list[#list+1]=key
        end
        t:Fact("combat.available",table.concat(available,","));t:Fact("combat.unavailable",table.concat(unavailable,","))
    end
    if selection=="economysettings" or selection=="adventuresettings" or selection=="qolsettings" or IsAcceptance(selection) or selection=="canvasrefine" then
        for _,key in ipairs({"healerWatch","buffBack","classBars","barGlows","barGlowsSpells","executeRange","echoesOfFaith","mage","refreshmentShares","magicInventory","junkMarking","lootRolls","lootRules","workshop","goldLedger","restock","restockItems","adventure","adventureTracker","adventureTrackerLook","chronicle","chronicleLook","navigation","navigationLook","pins","pings","pinsLook","fishing","npcs","npcsList","guildLocations","restedxp","npcsKnowledge","markersTarget","markersBar","chatCleanRules","chatCleanChannels","chatCleanLive","camping","campingRest","qol","notifications","notificationsLook","hazard","hazardRules","food","cozyBag","gear","statWeights"}) do
            t:Fact("workspace.available."..key,R.SettingsKit.pages[key]~=nil)
        end
    end
    local requested=selection=="stabilization" and #M.StabilizationPlan() or selection=="qualification" and #M.QualificationPlan()
        or selection=="settingscenter" and #M.SettingsCenterPlan() or IsSettingsCatalog(selection) and catalogRequested or (selection=="tooltip" or selection=="profile") and 1
    if requested then
        t:Fact("capture.requested",requested)
        t:Check(count==requested,"all requested focused poses captured")
    end
    TL.Live.Diagnostics(t)
end}
-- Clean-sheet framework: read-only poses using the actual replacement presentation.
function M.SettingsCleanPlan(focused)
    local plan={}
    local function Pose(category,id,page,state,query,bottom,exact,arg)
        plan[#plan+1]={category="settings-"..category,id=id,page=page,open=function()
            local ui=R.SettingsCenter
            local reminderRevision,reminderCount,profileGeneration
            if category=="combat" or category=="economy" or category=="adventure" or category=="quality" then profileGeneration=R.Profiles.Generation() end
            if category=="foresight" then reminderRevision=R.Reminders.Rev();reminderCount=R.Reminders.Count();profileGeneration=R.Profiles.Generation() end
            cleanup=function() ui.Close() end
            if not ui.Open(exact and "overview" or page) then return nil,nil,"new Settings Center route unavailable" end
            if bottom then ui.ScrollToBottom() end
            local before=ui.ReviewDiagnostics()
            if state then
                if state=="openControl" then
                    if not ui.ReviewOpenControl(arg) then return nil,nil,"native control unavailable" end
                else
                    local workspace=ui.Workspace()
                    if not (workspace.review and workspace.review[state]) then return nil,nil,"review state unavailable: "..state end
                    if not ui.ReviewState(state,arg) then return nil,nil,"review state could not open: "..state end
                end
            end
            if query then ui.Search(query) end
            if exact and not ui.ReviewSelectResult(page,exact,true) then return nil,nil,"exact search result unavailable" end
            local dragPose=state and state:find("^drag")
            local synthetic=category=="combat" or category=="quality" or category=="adventure" or category=="appearance" or category=="economy" or (category=="foresight" and page=="reminders") or page=="databarDesigner" or page=="databarPresets" or page=="databars" and state~=nil
            local origin=state=="compact" and "native-simulated-1080-canvas" or state=="sampleSnapshots" and "native-synthetic-recovery-preview" or dragPose and "native-isolated-drag-preview" or page=="ammoCustom" and "native-owner-ammunition-isolated-reminder-shelf" or synthetic and "native-isolated-preview" or "native-owner-config-preview"
            return ui.Frame(),origin,nil,{
                visible=function() return ui.IsShown() and ui.Selected()==page end,
                verify=function(t,key)
                    local d=ui.ReviewDiagnostics()
                    t:Fact(key..".center.page",d.page)
                    t:Fact(key..".center.frames",d.frames or 0)
                    t:Fact(key..".center.active",d.active or 0)
                    t:Fact(key..".center.content-height",d.contentHeight or 0)
                    t:Check(d.page==page,"replacement presentation route displayed")
                    -- The packaged run status sums every "font.*.mismatch" fact; without one it reads "unavailable".
                    if d.fonts then
                        local failed=0
                        for _,row in pairs(d.fonts) do failed=failed+row.failed end
                        t:Fact("font."..key..".mismatch",failed)
                    end
                    t:Fact(key..".center.open-popups",d.openPopups or 0)
                    if d.textReflow then
                        t:Fact(key..".center.text-reflow-count",d.textReflow.count)
                        t:Fact(key..".center.text-reflow-invalid",d.textReflow.invalid)
                    end
                    if d.titleDrag then
                        t:Fact(key..".center.owner-title-drag-dx",d.titleDrag.dx)
                        t:Fact(key..".center.owner-title-drag-dy",d.titleDrag.dy)
                    end
                    if category=="foresight" then
                        t:Check(reminderRevision==R.Reminders.Rev() and reminderCount==R.Reminders.Count() and profileGeneration==R.Profiles.Generation(),"review did not change saved reminders or profile generation")
                    end
                    if category=="combat" or category=="economy" or category=="adventure" or category=="quality" then
                        t:Check(profileGeneration==R.Profiles.Generation(),"workspace review preserved profile generation")
                        if d.combat then
                            for _,field in ipairs({"tab","focused","focusedVisible","mapped","tabs","unmapped"}) do t:Fact(key..".combat."..field,tostring(d.combat[field])) end
                            t:Check(d.combat.unmapped=="","all applicable descriptor controls mapped")
                        end
                        if state=="compact" then t:Fact(key..".viewport.simulated","1920x1080 canvas; native physical resolution unchanged") end
                    end
                    if d.foresight then
                        local f=d.foresight
                        for _,field in ipairs({"mode","fixture","shelf","conditions","valid","dirty","drag","drop","treeMode","group","scenario","artworkOpen","ammoRoundTrip","matchControls","truncatedMatchLabels"}) do
                            t:Fact(key..".foresight."..field,tostring(f[field]))
                        end
                        if f.truncatedMatchLabels then t:Check(f.truncatedMatchLabels==0,"ALL/ANY labels fit their shared control") end
                        t:Fact(key..".foresight.scale",d.scale)
                        t:Check(f.fixture,"isolated native reminder draft")
                        if before.foresight then t:Check(f.revision==before.foresight.revision and f.generation==before.foresight.generation and f.saved==before.foresight.saved,"saved reminder collection and profile preserved") end
                        if dragPose then t:Check(f.drag and f.drop,"synthetic drag shows valid insertion target") end
                        if state=="artwork" then t:Check(f.artworkOpen,"canonical artwork picker opened") end
                        if state=="ammoPicker" then t:Check(f.ammoRoundTrip and d.openPopups>0,"ammunition route preserved reminder draft and opened the item picker") end
                        if state=="scenarioMatch" then t:Check(f.scenario=="showing","sample rule matched") end
                        if state=="scenarioMiss" then t:Check(f.scenario=="hidden","sample rule did not match") end
                        if state=="scenarioUnknown" then t:Check(f.scenario=="waiting","sample rule cannot be decided") end
                        if state=="compact" then t:Fact(key..".viewport.simulated","1920x1080 canvas; native physical resolution unchanged") end
                    end
                    if exact then
                        t:Fact(key..".center.focused-setting",d.focusedRow or "unavailable")
                        t:Check(d.focusedRow==exact and d.focusedVisible and not d.fallbackRow and not d.search,"exact result focused the visible new workspace control")
                    elseif query then t:Check(d.search==true,"native search overlay open") end
                    if state=="openTool" and d.inline then
                        -- a small group of settings has no panel of its own: it is read in the inspector
                        t:Fact(key..".center.inspector-settings",d.inline)
                        t:Check(d.inline>0,"requested settings shown in the inspector")
                    elseif state and state:find("^open") then t:Check(d.openPopups>0,"requested native selector open") end
                    if d.tracker then
                        for _,field in ipairs({"surface","selected","undo","redo","dragging","source","ghost","insertion","destination"}) do
                            t:Fact(key..".tracker."..field,tostring(d.tracker[field]))
                        end
                        if dragPose then
                            t:Check(d.tracker.dragging and d.tracker.ghost and before.tracker and d.tracker.layoutSignature==before.tracker.layoutSignature,"transient native drag feedback with saved layout preserved")
                        end
                    end
                    if dragPose and d.transfer then
                        t:Fact(key..".transfer.dragging",tostring(d.transfer.dragging)); t:Fact(key..".transfer.fixture",tostring(d.transfer.sample))
                        t:Check(d.transfer.dragging and d.transfer.insertionVisible and before.transfer and d.transfer.savedOrder==before.transfer.savedOrder,"transfer drag feedback without changing saved priorities")
                    end
                    if dragPose and d.reorder then
                        t:Fact(key..".collection.sample",tostring(d.reorder.sample==true)); t:Fact(key..".collection.dragging",tostring(d.reorder.dragging)); t:Fact(key..".collection.insertion",tostring(d.reorder.insertionVisible))
                        t:Check(d.reorder.dragging and d.reorder.insertionVisible and before.reorder and (d.reorder.savedOrder or d.reorder.order)==(before.reorder.savedOrder or before.reorder.order),"collection drag feedback without committing a reorder")
                    end
                    for role, info in pairs(d.fonts or {}) do
                        local files={}; for file in pairs(info.actual or {}) do files[#files+1]=file end; table.sort(files)
                        t:Fact(key..".center.font."..role,table.concat(files,","))
                        t:Fact(key..".center.font."..role..".failed",info.failed or 0)
                    end
                end}
        end}
    end
    if focused=="economysettings" or focused=="adventuresettings" then
        local function Editor(category,id,page,state,arg)
            if R.SettingsKit.pages[page] and R.SettingsCenter.CanOpen(page) then Pose(category,id,page,state,nil,nil,nil,arg) end
        end
        local function Combat(id,page,state,arg) Editor("combat",id,page,state,arg) end
        local function Economy(id,page,state,arg) Editor("economy",id,page,state,arg) end
        if focused=="economysettings" then
        Pose("home","combat-directory","category:combat")
        Combat("healer-toolbar","healerWatch","critical")
        Combat("healer-scenario-menu","healerWatch","openScenario")
        Pose("combat","search-mana-bar","healerWatch",nil,"Mana bar texture",nil,"healerWatchBarTexture")
        Combat("favor-preview","buffBack","returnSpell")
        Combat("resources-appearance","classBarsLook","selectPrimary")
        Combat("glow-category","barGlowsSpells","showCategoryStyle")
        Combat("glow-overrides","barGlowsSpells","showEntryStyle")
        Combat("execute-locations","executeRange")
        Combat("echoes-sample","echoesOfFaith","lastCharge")
        Combat("echoes-effects","echoesOfFaith","combatTab","appearance")
        Combat("mage-configuration","mage")
        Combat("mage-shares","refreshmentShares","showRaid")
        end
        Pose("home","inventory-directory","category:economy")
        Economy("transfer-rules","magicInventory","rules")
        Economy("transfer-test","magicInventory","test")
        Economy("transfer-drag","magicInventory","drag")
        Economy("transfer-routing","magicInventory","destination")
        Economy("transfer-protections","magicInventory","protect")
        Economy("guild-arrangement","magicInventory","guild")
        Economy("junk-rules","junkMarking")
        Economy("junk-conditions","junkMarking","ruleLibrary")
        Economy("junk-condition-edit","junkMarking","selectedCondition")
        Economy("junk-drag","junkMarking","drag")
        Economy("junk-protections","junkMarking","combatTab","protections")
        Economy("loot-card","lootRolls","sample","manual")
        Economy("loot-card-stack","lootRolls","sample","stack")
        Economy("loot-victory","lootRolls","combatTab","victory")
        Economy("loot-rules","lootRules")
        Economy("loot-conditions","lootRules","ruleLibrary")
        Economy("loot-condition-edit","lootRules","selectedCondition")
        Economy("loot-priority-drag","lootRules","drag")
        Economy("restock-overview","restock")
        Economy("restock-items","restockItems","restockSample")
        Economy("restock-picker","restockItems","openPicker")
        Economy("workshop-overview","workshop")
        Economy("tooltips-settings","tooltips")
        Economy("workshop-tooltip","tooltips","combatTab","tooltip")
        Economy("workshop-tooltip-shift","tooltips","tooltipMode","shift")
        Economy("workshop-market","workshop","combatTab","market")
        Economy("gold-ledger-settings","goldLedger")
        Economy("restock-priority-drag","restockItems","drag")
        Economy("compact-restock","restockItems","compact")
        if focused=="adventuresettings" then
            local function Adventure(id,page,state,arg) Editor("adventure",id,page,state,arg) end
            Pose("home","adventure-directory","category:adventure")
            Adventure("adventure-overview","adventure","combatTab","overview")
            Adventure("adventure-group","adventure","combatTab","group")
            Adventure("tank-assist","adventure","combatTab","tank")
            Adventure("tracker-editor","adventureTracker","selectPortraits")
            Adventure("tracker-complete","adventureTracker","sampleComplete")
            Adventure("tracker-drag","adventureTracker","dragComponent")
            Adventure("tracker-detail","adventureTracker","zoomDetail")
            Adventure("tracker-presets","adventureTracker","trackerView","presets")
            Adventure("tracker-row-assign","adventureTracker","dragToRow")
            Adventure("tracker-visibility","adventureTracker","trackerView","visibility")
            Adventure("tracker-appearance","adventureTrackerLook","selectText")
            Adventure("chronicle-overview","chronicle")
            Adventure("chronicle-appearance","chronicleLook","combatTab","surface")
            Adventure("navigation-overview","navigation")
            Adventure("navigation-trail","navigationLook","combatTab","trail")
            Adventure("pins-overview","pins")
            Adventure("pings","pings","combatTab","sending")
            Adventure("pins-appearance","pinsLook","combatTab","map")
            Adventure("fishing-overview","fishing")
            Adventure("fishing-hud","fishing","combatTab","hud")
            Adventure("compact-adventure","fishing","compact")
            Adventure("npc-settings","npcs")
            Adventure("npc-list","npcsList")
            Adventure("npc-knowledge","npcsKnowledge")
            Adventure("guild-locations","guildLocations")
            Adventure("restedxp","restedxp")
            Pose("combat","search-mana-bar","healerWatch",nil,"Mana bar texture",nil,"healerWatchBarTexture")
        end
        return plan
    end
    if focused=="auraweave" then
        local function View(id,state,arg)
            Pose("combat","auraweave-"..id,"auraweave",state,nil,nil,nil,arg)
        end
        View("target","auraGroup","tracking:target")
        View("player","auraGroup","tracking:player")
        View("appearance","designScene","mixed:fill:1")
        View("text","designScene","helpful:name:1")
        View("spells","auraCustom")
        View("visibility","auraRules")
        View("position","auraGroup","placement:target")
        View("player-position","auraGroup","placement:player")
        Pose("combat","auraweave-search","auraweave",nil,"Custom spell appearance",nil,R.AuraweaveSettings.customAppearance)
        return plan
    end
    -- Two views for visual approval of the Canvas panel surfaces: a tall library and inspector, and a full inspector.
    if focused=="databardesigner" then
        Pose("interface", "databars-settings-card", "category:interface")
        Pose("interface", "instrument-designer", "databarDesigner", "selectWholeBar")
        Pose("interface", "instrument-inspector", "databarDesigner", "selectInstrument")
        Pose("interface", "instrument-drop-preview", "databarDesigner", "dragToCenter")
        Pose("interface", "instrument-center-group", "databarDesigner", "multiInstrumentCenter")
        Pose("interface", "instrument-position-at-1080", "databarDesigner", "positionedLayout", nil, nil, nil, 1920)
        Pose("interface", "instrument-position-at-ultrawide", "databarDesigner", "positionedLayout", nil, nil, nil, 3440)
        Pose("interface", "instrument-cluster-inspector", "databarDesigner", "positionedCluster")
        Pose("interface", "instrument-item-selector", "databarDesigner", "itemPicker")
        Pose("interface", "instrument-currency-selector", "databarDesigner", "currencyPicker")
        Pose("interface", "instrument-behavior", "databars", "behaviorWorkspace")
        Pose("interface", "instrument-attention", "databars", "instrumentBehavior")
        Pose("interface", "instrument-presets", "databarPresets", "presetLibrary")
        Pose("interface", "instrument-presets-ultrawide", "databarPresets", "presetLibrary", nil, nil, nil, "ultrawide")
        return plan
    end
    if focused=="canvasrefine" then
        local function Page(id,page,state,arg)
            if R.SettingsKit.pages[page] and R.SettingsCenter.CanOpen(page) then Pose("quality",id,page,state,nil,nil,nil,arg) end
        end
        Page("canvas-tracker-element","adventureTracker","selectElement","portraits")
        Page("canvas-navigation-look","navigationLook","selectWhole")
        return plan
    end
    if IsAcceptance(focused) then
        local function Editor(category,id,page,state,arg)
            if R.SettingsKit.pages[page] and R.SettingsCenter.CanOpen(page) then Pose(category,id,page,state,nil,nil,nil,arg) end
        end
        -- The visual acceptance batch (docs/visual-acceptance-register.md): changed pages, pages not yet reviewed and
        -- open defects. Approved experiences are not repeated; the area selections still capture them all.
        local function Page(id,page,state,arg) Editor("quality",id,page,state,arg) end
        -- formatting panels and menus against the thing being edited
        Page("restock-canvas-fill","restock","restockFormat","background:fill")
        Page("restock-canvas-border","restock","restockFormat","border:border")
        Page("notifications-text","notificationsLook","openTool","part:text")
        Page("marker-bar-layout","markersBar","openTool","whole:layout")
        Page("food-border","food","openTool","border:border")
        Page("tracker-menu","adventureTracker","openMenu","time")
        -- feature cards: every directory, Explore with its filters, and the other card pages (the compact pose covers 1080p)
        Pose("quality","home","overview")
        Pose("quality","cards-interface","category:interface")
        Pose("quality","cards-combat","category:combat")
        Pose("quality","cards-adventure","category:adventure")
        Pose("quality","cards-alerts","category:alerts")
        Pose("quality","cards-economy","category:economy")
        Pose("quality","cards-qol","category:qol")
        Pose("quality","cards-appearance","category:appearance")
        Pose("quality","cards-explore","explore")
        Pose("quality","cards-explore-new","explore","new")
        -- redesigned experiences
        Page("tooltip-designer","tooltips","canvas")
        Page("tooltip-designer-line","tooltips","selectPart")
        Page("tooltip-designer-text","tooltips","selectText")
        Page("tooltip-designer-spell","tooltips","tooltipExample","spell:585")
        Page("tooltip-designer-shift","tooltips","tooltipMode",true)
        Page("tooltip-designer-clean","tooltips","tooltipClean")
        Page("fishing-hud-canvas","fishingHud","canvas")
        Page("fishing-hud-cast","fishingHud","selectPart","cast")
        Page("navigation-trail","navigationLook","selectPart","trail")
        Page("navigation-frame","navigationLook","selectPart","frame")
        Page("cozy-bag-guide","cozyBag")
        Page("cozy-bag-button","cozyBag","selectPart")
        Page("cozy-bag-notice","cozyBag","cozyTab","notice")
        Page("appearance-theme","globalAppearance")
        Page("appearance-color","globalAppearance","openColor")
        Page("profiles","profiles")
        Page("profiles-snapshots","profiles","sampleSnapshots")
        Page("profiles-backups","profiles","backups")
        Page("sharing-home","sharing","home")
        Page("sharing-activity","sharing","activity")
        Page("sharing-saved","sharing","saved")
        Page("sharing-send-what","sharing","send-what")
        Page("sharing-send-contents","sharing","send-contents")
        Page("sharing-send-features","sharing","send-features")
        Page("sharing-send-who","sharing","send-who")
        Page("sharing-send-review","sharing","send-review")
        Page("sharing-receive-invite","sharing","receive-invite")
        Page("sharing-receive-contents","sharing","receive-contents")
        Page("sharing-receive-download","sharing","receive-download")
        Page("sharing-receive-choose","sharing","receive-choose")
        Page("sharing-receive-apply","sharing","receive-apply")
        Page("sharing-receive-done","sharing","receive-done")
        Page("sharing-transfer","sharing","transfer")
        Page("sharing-trusted","sharing","trusted")
        Page("sharing-compat","sharing","compat")
        Page("sharing-preferences","sharing","preferences")
        Page("stat-weights","statWeights")
        Page("stat-priority-drag","statWeights","drag")
        -- not reviewed yet
        Page("adventure-tank","adventure","combatTab","tank")
        Page("adventure-find","adventure","combatTab","group")
        Page("adventure-recruit","adventure","combatTab","recruitment")
        Page("home","overview")
        Page("explore","explore")
        Page("whats-new","whatsNew")
        Pose("quality","search","overview",nil,"healer")
        Page("skins","skins")
        Page("tooltips","tooltips")
        Page("map-toolbar","mapToolbar")
        Page("map-toolbar-selected","mapToolbar","selectPart","tool:ping")
        Page("world-map","worldMap")
        Page("target-portrait","targetArt")
        Page("class-portrait","classPortrait")
        Page("chat-cleaning","chatClean")
        Page("healer-watch","healerWatch")
        Page("healer-design","healerWatch","selectFlask")
        Page("return-the-favor","buffBack")
        Page("favor-design","buffBack","design","name:1")
        Page("favor-design-clean","buffBack","designClean")
        Page("world-markers","markersWorld")
        Page("class-bars","classBars")
        Page("class-bars-design","classBars","design","primary")
        Page("class-bars-design-other","classBars","designScene","ROGUE:secondary")
        Page("class-bars-design-clean","classBars","designClean")
        Page("bar-glows","barGlows")
        Page("bar-glows-design","barGlows","design","glow")
        Page("bar-glows-design-clean","barGlows","designClean")
        Page("execute-range","executeRange")
        Page("execute-design","executeRange","design","bar:1")
        Page("execute-design-clean","executeRange","designClean")
        Page("action-bars","actionBars")
        Page("action-bars-design","actionBars","design","whole")
        Page("action-bars-design-cooldown","actionBars","designScene","cooldown:button:1")
        Page("timeflow","timeflow")
        Page("timeflow-abilities","timeflow","combatTab","abilities")
        Page("timeflow-design","timeflow","design","rail:1")
        Page("timeflow-design-clean","timeflow","designClean")
        Page("timeflow-effects","timeflow","combatTab","behavior")
        Page("timeflow-position","timeflow","combatTab","visibility")
        Page("timeflow-simulation","timeflow","combatTab","layout")
        Page("auraweave","auraweave")
        Page("auraweave-design","auraweave","design","fill:1")
        Page("auraweave-design-clean","auraweave","designClean")
        Page("auraweave-effects","auraweave","auraRules")
        Page("auraweave-player","auraweave","combatTab","player")
        Page("auraweave-spells","auraweave","auraCustom")
        Page("auraweave-position","auraweave","combatTab","visibility")
        Page("echoes","echoesOfFaith")
        Page("echoes-design","echoesOfFaith","design","gem:1")
        Page("echoes-design-clean","echoesOfFaith","designClean")
        Page("echoes-sprite","echoesOfFaith","combatTab","messenger")
        Page("foresight","reminders")
        -- feature workspaces (the tracker's two surfaces and both loot workspaces)
        Page("workspace-loot-rolls","lootRolls")
        Page("workspace-loot-stack","lootRolls","sample","stack")
        Page("workspace-loot-automatic","lootRules")
        Page("workspace-tracker-screen","adventureTracker","floating")
        Page("workspace-tracker-databar","adventureTracker","databar")
        Page("workspace-markers-target","markersTarget")
        Page("workspace-markers-world","markersWorld")
        Page("workspace-markers-bar","markersBar","canvas")
        Page("workspace-navigation","navigation")
        Page("workspace-navigation-look","navigationLook","canvas")
        Page("navigation","navigation")
        Page("guild-locations","guildLocations")
        Page("loot-rolls","lootRolls")
        Page("workshop","workshop")
        Page("troubleshooting","troubleshooting")
        Page("compact-cozy-bag","cozyBag","compact")
        -- the 2.5 experience audit: every destination not already photographed above, as a player first sees it
        for _,key in ipairs({"restock","restockItems","goldLedger","magicInventory","junkMarking","gear","qol","notifications",
            "hazard","hazardRules","food","markersBar","camping","campingRest","restedxp","npcs","npcsKnowledge",
            "adventure","fishing","chronicle","pins","pings","chatCleanLive","chatCleanChannels","barGlowsSpells","mage",
            "lootRolls","classBars","executeRange","globalAppearance","cozyBag",
            "chatCleanRules","npcsList","worldMapPlaces","ammoCustom","pinsLook","chronicleLook"}) do
            Page("audit-"..key:gsub("(%l)(%u)","%1-%2"):lower(),key)
        end
        -- a batch is a slice of the same list, so the batches together are exactly the full capture
        local batch=tonumber(focused:match("%d$"))
        if batch then
            local slice={}
            for n=(batch-1)*BATCH+1,math.min(#plan,batch*BATCH) do slice[#slice+1]=plan[n] end
            if #slice>0 then R.Print("Acceptance batch %d of %d.",batch,math.ceil(#plan/BATCH)) end
            return slice
        end
        return plan
    end
    -- The V2.5 finishing pass only: pages changed since the approved build 46561e0a, their interaction states and,
    -- last, the simulated 1920x1080 layout (it shrinks the window until /reload, so nothing follows it).
    if focused=="finishing" then
        local function Page(id,page,state,arg,category)
            if R.SettingsKit.pages[page] and R.SettingsCenter.CanOpen(page) then Pose(category or "quality",id,page,state,nil,nil,nil,arg) end
        end
        Page("home","overview")
        Page("whats-new","whatsNew")
        -- shared Canvas: selection labels, reset and remove, menus, covered backgrounds, clean previews
        Page("class-bars-part","classBars","design","primary")
        Page("class-bars-clean","classBars","designClean")
        Page("marker-bar-layout","markersBar","openTool","whole:layout")
        Page("food-border","food","openTool","border:border")
        Page("camping","camping")
        Page("tracker-screen","adventureTracker","floating")
        Page("tracker-databar","adventureTracker","databar")
        Page("tracker-menu","adventureTracker","openMenu","time")
        -- Tooltip Designer
        Page("tooltip-item","tooltips","selectText")
        Page("tooltip-spell","tooltips","tooltipExample","spell:585")
        Page("tooltip-clean","tooltips","tooltipClean")
        -- portraits
        Page("target-portrait","targetArt")
        Page("player-portrait","classPortrait")
        -- shared rule editor
        Page("junk-conditions","junkMarking","ruleLibrary",nil,"economy")
        Page("loot-condition-edit","lootRules","selectedCondition",nil,"economy")
        Page("transfer-rules","magicInventory","rules",nil,"economy")
        Page("foresight","reminders")
        -- sharing, sender then receiver
        for _,state in ipairs({"home","activity","saved","send-what","send-contents","send-features","send-who","send-review",
            "receive-invite","receive-contents","receive-download","receive-choose","receive-apply","receive-done",
            "transfer","compat"}) do
            Page("sharing-"..state,"sharing",state)
        end
        Page("profiles-backups","profiles","backups")
        -- feature pages
        Page("stat-priority-drag","statWeights","drag")
        Page("restock-items","restockItems")
        Page("loot-stack","lootRolls","sample","stack")
        Page("marker-picker","markersTarget")
        Page("qol-cards","category:qol")
        Page("vendors-trainers","npcs")
        Page("adventure-tank","adventure","combatTab","tank")
        -- 1920x1080
        local first=#plan+1
        Page("compact-home","overview")
        Page("compact-tooltip-designer","tooltips","selectText")
        Page("compact-class-bars","classBars","design","primary")
        Page("compact-tracker-databar","adventureTracker","databar")
        Page("compact-sharing-send","sharing","send-who")
        Page("compact-player-portrait","classPortrait")
        Page("compact-stat-priority","statWeights")
        Page("compact-food","food","openTool","border:border")
        for i=first,#plan do
            local open=plan[i].open
            plan[i].open=function()
                local frame,origin,why,review=open()
                if not frame then return frame,origin,why,review end
                if not R.SettingsCenter.ReviewForesight1080() then return nil,nil,"the 1920x1080 layout could not be applied" end
                return frame,"native-simulated-1080-canvas",why,review
            end
        end
        return plan
    end
    -- Only the newest batch and corrected findings, not a repeat of the earlier selections.
    if focused=="qolsettings" then
        local function Editor(category,id,page,state,arg)
            if R.SettingsKit.pages[page] and R.SettingsCenter.CanOpen(page) then Pose(category,id,page,state,nil,nil,nil,arg) end
        end
        local function Economy(id,page,state,arg) Editor("economy",id,page,state,arg) end
        local function Adventure(id,page,state,arg) Editor("adventure",id,page,state,arg) end
        local function Quality(id,page,state,arg) Editor("quality",id,page,state,arg) end
        Economy("restock-suggestions","restockItems","restockSample")
        Economy("restock-search","restockItems","restockQuery","rune")
        Economy("restock-search-empty","restockItems","restockQuery","999999999")
        Economy("restock-confirmation","restock","restockPreview")
        Economy("restock-confirmation-purchase","restock","restockPreviewButton","purchase")
        Economy("gold-ledger-settings","goldLedger")
        Economy("junk-rules","junkMarking")
        Economy("junk-conditions","junkMarking","ruleLibrary")
        Economy("junk-drag","junkMarking","drag")
        Economy("loot-rules","lootRules")
        Economy("loot-conditions","lootRules","ruleLibrary")
        Economy("loot-condition-edit","lootRules","selectedCondition")
        Economy("transfer-rules","magicInventory","rules")
        Economy("transfer-routing","magicInventory","destination")
        Economy("transfer-test","magicInventory","test")
        Adventure("tracker-background","adventureTrackerLook","selectBackground")
        Adventure("tracker-row","adventureTracker","selectRow",2)
        Adventure("tracker-element","adventureTracker","selectElement","portraits")
        Adventure("tracker-menu","adventureTracker","openMenu","time")
        Adventure("tracker-presets","adventureTracker","openPresets")
        Adventure("tracker-two-rows","adventureTracker","twoRows")
        Adventure("tracker-drag","adventureTracker","dragToRow")
        Adventure("tracker-preview","adventureTracker","previewMode")
        Adventure("tracker-unselected","adventureTracker","twoRows")
        Adventure("tracker-hover","adventureTracker","hoverElement")
        Adventure("tracker-background-format","adventureTracker","backgroundFormatting")
        Adventure("tracker-text-format","adventureTracker","textFormatting")
        Adventure("tracker-border","adventureTracker","borderFormatting")
        Adventure("tracker-actual-size","adventureTracker","zoomActual")
        Adventure("adventure-overview","adventure","combatTab","overview")
        Adventure("tank-assist","adventure","combatTab","tank")
        Adventure("fishing-hud","fishing","combatTab","hud")
        Adventure("npc-knowledge","npcsKnowledge","selectRecord")
        Adventure("restedxp","restedxp")
        Adventure("navigation-trail","navigationLook","combatTab","trail")
        Adventure("chronicle-overview","chronicle")
        Adventure("pins-overview","pins")
        Quality("marker-cycle-drag","markersTarget","drag")
        Quality("marker-bar","markersBar","selectPart")
        Quality("chat-rule-drag","chatCleanRules","drag")
        Quality("chat-channels","chatCleanChannels")
        Quality("chat-live","chatCleanLive")
        Quality("camping","camping")
        Quality("camping-rest","campingRest")
        Quality("qol","qol")
        Quality("notifications","notifications")
        Quality("notifications-look","notificationsLook")
        Quality("hazard","hazard")
        Quality("hazard-rules","hazardRules")
        Quality("food","food")
        Quality("cozy-bag","cozyBag")
        Quality("cozy-bag-notice","cozyBag","cozyTab","notice")
        Quality("gear","gear")
        Quality("stat-priority-drag","statWeights","drag")
        Quality("compact-qol","qol","compact")
        -- Canvas editors: formatting tools, the newer editors and their interaction states
        Economy("restock-canvas-fill","restock","restockFormat","background:fill")
        Economy("restock-canvas-border","restock","restockFormat","border:border")
        Quality("marker-bar-layout","markersBar","openTool","whole:layout")
        Quality("camping-part","camping","selectPart")
        Quality("food-border","food","openTool","border:border")
        Quality("notifications-text","notificationsLook","openTool","part:text")
        Adventure("fishing-hud-canvas","fishingHud","selectPart")
        Adventure("navigation-look","navigationLook","selectPart")
        Quality("cozy-bag-canvas","cozyBag","selectPart")
        Quality("stat-weights","statWeights")
        Quality("profiles","profiles")
        Quality("sharing","sharing")
        Quality("appearance","globalAppearance")
        return plan
    end
    if focused=="combatsettings" then
        local function Editor(id,page,state,arg)
            if R.SettingsKit.pages[page] and R.SettingsCenter.CanOpen(page) then Pose("combat",id,page,state,nil,nil,nil,arg) end
        end
        Pose("home","combat-directory","category:combat")
        Editor("healer-critical","healerWatch","critical")
        Editor("healer-appearance-selection","healerWatch","selectFlask")
        Editor("healer-scenario-menu","healerWatch","openScenario")
        Editor("healer-phrases","healerWatch","phrases")
        Editor("healer-diagnostics","healerWatch","diagnostics")
        Editor("favor-overview","buffBack")
        Editor("favor-return-spell","buffBack","returnSpell")
        Editor("class-resources-overview","classBars","full")
        Editor("class-resources-layout","classBarsLayout","selectPrimary")
        Editor("class-resources-appearance","classBarsLook","selectPrimary")
        Editor("class-resources-effects","classBarsEffects","combatTab","behavior")
        Editor("action-bar-glows","barGlows","barSample")
        Editor("glow-category-style","barGlowsSpells","showCategoryStyle")
        Editor("glow-entry-style","barGlowsSpells","showEntryStyle")
        Editor("glow-conditions","barGlowsSpells","showConditions")
        Editor("glow-custom-entry","barGlowsSpells","showAdd")
        Editor("execute-range","executeRange")
        Editor("execute-appearance","executeRange","combatTab","appearance")
        Editor("echoes-overview","echoesOfFaith","lastCharge")
        Editor("echoes-unavailable","echoesOfFaith","unknownCharge")
        Editor("echoes-appearance","echoesOfFaith","combatTab","appearance")
        Editor("mage-overview","mage")
        Editor("mage-shares","refreshmentShares","showRaid")
        Editor("mage-bag-review","mage","eligible")
        Pose("combat","search-exact-setting","healerWatch",nil,"Mana bar texture",nil,"healerWatchBarTexture")
        Editor("compact-healer","healerWatch","compact")
        return plan
    end
    if focused=="foresight" then
        local function Editor(id,state,arg) Pose("foresight",id,"reminders",state,nil,nil,nil,arg) end
        Editor("conditions-match","scenarioMatch")
        Editor("template-chooser","templates")
        Editor("template-draft","newDraft")
        Editor("condition-library","library")
        Editor("condition-drag","drag")
        Editor("condition-edit","edit")
        Editor("appearance","appearance")
        Editor("artwork-picker","artwork")
        Editor("conditions-unmatched","scenarioMiss")
        Editor("conditions-unknown","scenarioUnknown")
        if R.SettingsKit.pages.ammoCustom then
            Pose("foresight","known-ammunition","ammoCustom")
            Pose("foresight","ammunition-picker","ammoCustom","ammoPicker")
        end
        Pose("foresight","search-reminder-sound","reminders",nil,"Reminder sound",nil,"foresight:sound")
        Pose("home","illustrated-gradient","overview")
        Editor("1080-canvas","compact")
        return plan
    end
    if focused then
        local function Editor(category,id,page,state,arg)
            if R.SettingsKit.pages[page] and R.SettingsCenter.CanOpen(page) then Pose(category,id,page,state,nil,nil,nil,arg) end
        end
        Pose("home","discovery","explore","selected")
        Pose("combat","search-exact-setting","healerWatch",nil,"Mana bar texture",nil,"healerWatchBarTexture")
        Editor("adventure","tracker-layout","adventureTracker","zoomFit")
        Editor("adventure","tracker-zoom","adventureTracker","zoomDetail")
        Editor("adventure","tracker-drag-component","adventureTracker","dragComponent")
        Editor("adventure","tracker-drag-row","adventureTracker","dragToRow")
        Editor("adventure","tracker-appearance","adventureTrackerLook","selectText")
        Editor("quality","reminder-condition-library","reminders","ruleLibrary")
        Editor("quality","reminder-condition-drag","reminders","drag")
        Editor("economy","junk-condition-editor","junkMarking","ruleLibrary")
        Editor("economy","loot-condition-editor","lootRules","ruleLibrary")
        Editor("economy","transfer-rules","magicInventory","transferEditor")
        Editor("economy","transfer-priority-drag","magicInventory","drag")
        Editor("quality","chat-rule-editor","chatCleanRules")
        Editor("quality","chat-rule-drag","chatCleanRules","drag")
        Editor("economy","restock-collection","restockItems")
        Editor("economy","restock-item-entry","restockItems","restockAdd",117)
        Editor("economy","restock-item-browser","restockItems","openPicker")
        Editor("economy","restock-priority-drag","restockItems","drag")
        Editor("quality","ammunition-collection","ammoCustom")
        Editor("quality","hazard-collection","hazardRules")
        Editor("quality","hazard-spell-browser","hazardRules","openPicker")
        Editor("quality","stat-priority","statWeights")
        Editor("quality","stat-priority-drag","statWeights","drag")
        Editor("combat","target-portrait","targetArt","selectRare")
        Editor("combat","class-portrait","classPortrait")
        Editor("combat","class-bars-appearance","classBarsLook","selectPrimary")
        Editor("combat","bar-glow-selection","barGlowsSpells","showCategoryStyle")
        Editor("combat","echoes-last-charge","echoesOfFaith","lastCharge")
        Editor("quality","notification-appearance","notificationsLook")
        Editor("combat","healer-border-browser","healerWatch","openControl","healerWatchBarBorderTexture")
        Editor("appearance","theme","globalAppearance")
        Pose("appearance","sound-audition","globalAppearance","openSound")
        Editor("profiles","management","profiles","selected")
        Editor("profiles","sharing","sharing")
        return plan
    end
    Pose("home","home","overview")
    Pose("home","discovery","explore","selected")
    Pose("home","combat-directory","category:combat")
    Pose("home","search","overview",nil,"healer")
    Pose("combat","search-exact-setting","healerWatch",nil,"Mana bar texture",nil,"healerWatchBarTexture")
    Pose("home","whats-new","whatsNew")
    Pose("combat","healer-overview","healerWatch","selectBar")
    Pose("combat","healer-inspector","healerWatch","selectFlask")
    Pose("combat","healer-critical","healerWatch","critical")
    Pose("combat","healer-textures","healerWatch","openTexture")
    Pose("quality","food-choices","food","selectFood")
    Pose("quality","drink-choices","food","selectDrink")
    Pose("quality","food-texture-menu","food","openTexture")
    Pose("adventure","adventure-overview","adventure")
    Pose("adventure","tracker-editor","adventureTracker","selectPortraits")
    Pose("adventure","tracker-complete","adventureTracker","sampleComplete")
    Pose("adventure","tracker-detail","adventureTracker","zoomDetail")
    Pose("adventure","tracker-appearance","adventureTrackerLook")
    Pose("profiles","management","profiles","selected")
    Pose("profiles","snapshots","profiles","snapshots",nil,true)
    Pose("profiles","snapshot-fixture","profiles","sampleSnapshots",nil,true)
    Pose("appearance","theme","globalAppearance")
    Pose("appearance","color-picker","globalAppearance","openColor")
    Pose("appearance","font-browser","globalAppearance","openFont")
    Pose("appearance","material-browser","globalAppearance","openMaterial")
    Pose("appearance","sound-audition","globalAppearance","openSound",nil,true)
    -- All registered and available feature routes, including children, share
    -- the same capture pipeline. Conditional providers are enumerated natively.
    local covered={}
    for _,pose in ipairs(plan) do covered[pose.page]=true end
    for _,page in ipairs(R.SettingsKit.NavOrder()) do
        if not covered[page.key] and R.SettingsCenter.CanOpen(page.key) then
            local category=page.group=="qol" and "quality" or page.group
            Pose(category,"workspace-"..page.key,page.key)
        end
    end
    local function Extra(category,id,page,state,arg)
        if #plan<99 and R.SettingsKit.pages[page] and R.SettingsCenter.CanOpen(page) then Pose(category,id,page,state,nil,nil,nil,arg) end
    end
    Extra("adventure","tracker-drag-component","adventureTracker","dragComponent")
    Extra("adventure","tracker-drag-row","adventureTracker","dragToRow")
    Extra("combat","target-art-selection","targetArt","selectRare")
    Extra("combat","class-bars-selection","classBars","selectPrimary")
    Extra("combat","bar-glow-selection","barGlowsSpells","showCategoryStyle")
    Extra("combat","echoes-preview-state","echoesOfFaith","lastCharge")
    Extra("economy","transfer-priority-drag","magicInventory","drag")
    Extra("quality","marker-cycle-drag","markersTarget","drag")
    Extra("quality","reminder-condition-drag","reminders","drag")
    Extra("quality","chat-rule-drag","chatCleanRules","drag")
    Extra("quality","stat-priority-drag","statWeights","drag")
    Extra("economy","restock-item-entry","restockItems","restockAdd",117)
    Extra("combat","healer-border-browser","healerWatch","openControl","healerWatchBarBorderTexture")
    if #plan<99 then Pose("combat","search-detailed-setting","healerWatch",nil,"Mana bar border color",nil,"healerWatchBarBorderColor") end
    return plan
end
function M.Start(group)
    if InCombatLockdown() then R.Print("Review not started: you are in combat.");return false end
    if selection or TL.Runner.Active() then R.Print("Review not started: another Test Lab run is still going. /reload if it is stuck.");return false end
    group=group and group~="" and group or "all"
    if (group=="settingsexperience" or IsCleanReview(group)) and TL.Live.Obstruction() then
        R.Print("Close the visible error window before starting the review. Existing error records are preserved.");return false
    end
    if group~="all" and group~="settings" and group~="windows" and group~="workshop" and group~="adventure" and group~="fishing" and group~="gameplay" and group~="stabilization" and group~="qualification" and group~="tooltip" and group~="profile" and not IsSettingsReview(group) then
        R.Print("Use /tuilab migration capture [settings|windows|workshop|adventure|fishing|gameplay|stabilization|qualification|tooltip|profile|settingscenter|settingsall|settingsreview|settingspolish|settingsexperience|settingsclean|settingseditors|foresight|auraweave|combatsettings|economysettings|adventuresettings|qolsettings|acceptance|canvasrefine|finishing], or acceptance 1 to 4 for one batch.");return false
    end
    if group=="profile" and not (R.ProfileRecoveryUI and R.ProfileRecoveryUI.IsShown()) then
        R.Print("Open the profile recovery guide first.");return false
    end
    local catalog
    local settingsReview=IsSettingsReview(group)
    if settingsReview then
        if not R.SettingsLauncher or not R.SettingsLauncher.Load() then
            R.Print("Settings Center could not load for visual review. Redeploy the development build and /reload.");return false
        end
        local ui=SettingsReviewUI()
        if not ui or not R.SettingsKit then
            R.Print("Installed Settings Center does not match the development Test Lab. Redeploy TwichUI and /reload before capturing. Check whether an addon updater replaced the development files.");return false
        end
        if ui.IsShown() or (R.SettingsCenter and R.SettingsCenter.IsShown()) then R.Print("Close Settings before the automated review.");return false end
        if IsCleanReview(group) and (not R.SettingsCenter or R.SettingsCenter.ReviewProtocol~=8) then R.Print("Replacement Settings Center unavailable. Redeploy and reload.");return false end
    end
    if IsSettingsCatalog(group) then
        if not R.SettingsKit.described then R.SettingsKit.Describe() end
        catalog=IsCleanReview(group) and M.SettingsCleanPlan(group) or group=="settingsexperience" and M.SettingsExperiencePlan() or group=="settingspolish" and M.SettingsPolishPlan() or group=="settingsreview" and M.SettingsReviewPlan() or M.SettingsCatalogPlan()
        if not IsCleanReview(group) then
            catalogOriginal=R.SettingsUI and (R.SettingsUI.Selected() or "overview")
            local originalView=R.SettingsUI.View(catalogOriginal)
            catalogOriginalDestination=originalView and originalView.experience and originalView.task
        end
        catalogRequested=#catalog
        if catalogRequested==0 or catalogRequested>199 then
            R.Print(catalogRequested==0 and "Review not started: there is nothing in that batch." or "Review not started: it has %d poses and the limit is 199.",catalogRequested)
            catalogOriginal=nil;catalogOriginalDestination=nil;catalogRequested=nil;return false
        end
    end
    if not TL.Live.Begin("MIGRATION") then
        R.Print("Review not started: screenshots can't be taken right now. /reload and try again.")
        catalogOriginal=nil;catalogOriginalDestination=nil;catalogRequested=nil;return false
    end
    selection,count=group,0
    if IsCleanReview(group) then cleanOriginal=R.SettingsCenter.Selected(); R.SettingsCenter.reviewPrivacy=true end
    local function Done(summary)
        local ok,why=pcall(Close);if not ok then R.Fault("migration preview cleanup",why) end
        if catalogOriginal and R.SettingsUI then
            local ui=R.SettingsUI
            local restored,err=pcall(function()
                ui.Open(catalogOriginal,nil,{readOnly=true,destination=catalogOriginalDestination,now=TL.Runner.Now,record=function() end})
                ui.Close()
            end)
            if not restored then ok=false; R.Fault("restore settings review route",err) end
        end
        if IsCleanReview(group) then
            R.SettingsCenter.reviewPrivacy=false
            R.SettingsCenter.RestoreReviewRoute(cleanOriginal)
            cleanOriginal=nil
        end
        selection=nil;workshopLists=nil;catalogRequested=nil;catalogOriginal=nil;catalogOriginalDestination=nil
        local run = TL.Live.End()
        if run then run.cleanupFailed = not ok end
        if summary then TL.Live.Finish(summary, run) end
    end
    local cases={}
    for _,case in ipairs(TL.Select({["migration-review"]=true})) do
        local stabilization=case.id:find("migration-review.stabilization-",1,true)==1
        local qualification=case.id:find("migration-review.qualification-",1,true)==1
        local center=case.id:find("migration-review.settingscenter-",1,true)==1
        if case.id=="migration-review.diagnostics" or (group=="stabilization" and stabilization)
            or (group=="qualification" and qualification) or (group=="tooltip" and qualification and case.class=="guided")
            or (group=="settingscenter" and center)
            or (not stabilization and not qualification and not center and (group=="all" and case.id~="migration-review.profile" or case.id=="migration-review."..group)) then cases[#cases+1]=case end
    end
    if catalog then
        local diagnostics=table.remove(cases)
        for _, pose in ipairs(catalog) do
            local item=pose
            cases[#cases+1]={id="migration-review."..group.."-"..item.category.."-"..item.id,cat="migration-review",class="owned",budget=60,run=function(t)
                Close();RunPose(t,item);Close()
            end}
        end
        cases[#cases+1]=diagnostics
    end
    local ok,why=TL.Runner.Start(cases,{cats={"migration-review"},onDone=Done,cap=catalog and 600 or nil})
    if ok then R.Print("Review started: %d screenshots. Leave the screen alone until it says it ended.",catalog and #catalog or #cases)
    else R.Print("Review not started: the runner refused (%s).",tostring(why));Done() end
    return ok
end
