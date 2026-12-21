-- Owner-started native review of the migrated production interfaces. The
-- individual feature sweeps remain available for deeper focused recaptures.
local R, TL = TwichUI, TwichUI.TestLab
local M = {}
TL.MigrationReview = M
local selection, cleanup, count, workshopReview, workshopLists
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
    R:OpenSettings(page,nil,timing)
    local ui=R.SettingsUI
    if ui and ui.IsShown() then
        cleanup=function() if original then ui.Open(original,nil,timing) end;ui.Close() end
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

local function RunPose(t,pose)
    local name=pose.category.."-"..pose.id
    local openedAt=TL.Runner.Now()
    local ok,frame,origin,why,review=pcall(pose.open)
    local prepareMs=(TL.Runner.Now()-openedAt)*1000
    if not ok then
        t:Check(false,"could not prepare "..name);t:Fact("coverage."..name,"error preparing interface")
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
        count=count+1
        local key=("p%02d"):format(count)
        t:Fact(key..".feature.prepare.ms",("%.2f"):format(prepareMs))
        local function Visible() return frame:IsVisible() and not InCombatLockdown() and (not review or not review.visible or review.visible()) end
        t:Fact(key..".category",pose.category);t:Fact(key..".origin",origin)
        if (selection=="stabilization" or selection=="qualification") and review and review.dataWait then AwaitReadiness(t,review,Visible,key) end
        local failedBefore=t.failed or 0
        if TL.Live.Capture(t,count,name.."-"..origin,nil,Visible,true,function()
            local clipped,fonts,textures,timing=TL.Live.Layout(t,frame,frame,key,nil,true,pose.artOnly)
            t:Fact(key..".layout",table.concat({clipped,fonts,textures},","))
            t:Fact(key..".lab.layout.ms",("%.2f,%.2f,%.2f"):format(timing.wall*1000,timing.work*1000,timing.peak*1000))
            if review and review.verify then review.verify(t,key) end
        end,key,{seconds=.75,frames=4,timeout=5,signature=review and review.signature or function() return Signature(frame) end,ready=review and review.ready,report=true})==false then return false end
        t:Fact("coverage."..name,((t.failed or 0)>failedBefore and "captured with exceptions: " or "captured: ")..origin)
    end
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
local function Center(page, prepare, designer)
    local frame,origin,why=Settings(page,designer)
    if not frame then return frame,origin,why end
    local ui=R.SettingsUI
    local previous=cleanup
    ui.SetReviewPrivacy(true)
    local restore
    cleanup=function()
        if restore then restore() end
        ui.SetReviewPrivacy(false)
        if previous then previous() end
    end
    local review
    if prepare then review,restore=prepare(ui,frame) end
    review=review or {}
    local verify=review.verify
    review.verify=function(t,key)
        local stats=ui.Stats()
        t:Fact(key..".settings.described",stats.described)
        t:Fact(key..".settings.drawn",stats.drawn)
        t:Fact(key..".settings.search-index",stats.searchIndex)
        if R.SettingsPreviews then t:Fact(key..".preview.playing",R.SettingsPreviews.Playing()) end
        if R.SettingsCompanion then t:Fact(key..".preview.scenes",R.SettingsCompanion.SceneCount()) end
        if verify then verify(t,key) end
    end
    return frame, "native-owner-config-preview", nil, review
end
function M.SettingsCenterPlan()
    local function Pose(id,page,prepare,designer)
        return {category="settingscenter",id=id,open=function() return Center(page,prepare,designer) end}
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
        Pose("home","overview",Home("home")),
        Pose("directory","overview",Home("explore")),
        Pose("search","overview",function(ui)
            local search=ui.Frame().craftElements and ui.Frame().craftElements.search
            if search then search:SetText("mana") else ui.SetQuery("mana") end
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
    t:Fact("capture.surface","migration");t:Fact("capture.mode","focused");t:Fact("capture.phase","candidate")
    t:Fact("capture.selection",selection);t:Fact("evidence.kind","native-client-screenshot")
    local width,height=GetPhysicalScreenSize()
    t:Fact("physical.width",width);t:Fact("physical.height",height);t:Fact("effective.scale",UIParent:GetEffectiveScale())
    local meta=C_AddOns and C_AddOns.GetAddOnMetadata
    t:Fact("source.revision",meta and meta("TwichUI_TestLab","X-TwichUI-Revision") or "unavailable")
    t:Fact("capture.expected",count)
    local requested=selection=="stabilization" and #M.StabilizationPlan() or selection=="qualification" and #M.QualificationPlan()
        or selection=="settingscenter" and #M.SettingsCenterPlan() or (selection=="tooltip" or selection=="profile") and 1
    if requested then
        t:Fact("capture.requested",requested)
        t:Check(count==requested,"all requested focused poses captured")
    end
    TL.Live.Diagnostics(t)
end}
function M.Start(group)
    if selection or TL.Runner.Active() or InCombatLockdown() then return false end
    group=group and group~="" and group or "all"
    if group~="all" and group~="settings" and group~="windows" and group~="workshop" and group~="adventure" and group~="fishing" and group~="gameplay" and group~="stabilization" and group~="qualification" and group~="tooltip" and group~="profile" and group~="settingscenter" then
        R.Print("Use /tuilab migration capture [settings|windows|workshop|adventure|fishing|gameplay|stabilization|qualification|tooltip|profile|settingscenter].");return false
    end
    if group=="profile" and not (R.ProfileRecoveryUI and R.ProfileRecoveryUI.IsShown()) then
        R.Print("Open the profile recovery guide first.");return false
    end
    if not TL.Live.Begin("MIGRATION") then return false end
    selection,count=group,0
    local lab=TL.Window.Frame();local shown=lab and lab:IsShown()
    if shown then lab:Hide() end
    local function Done(summary)
        local ok,why=pcall(Close);if not ok then R.Fault("migration preview cleanup",why) end
        TL.Live.End();selection=nil;workshopLists=nil
        if summary then TL.Window.OnDone(summary) end
        if shown then lab:Show() end
        R.Print("Migration capture ended. Use /reload, then package the native review.")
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
    local ok=TL.Runner.Start(cases,{cats={"migration-review"},onDone=Done})
    if not ok then Done() end
    return ok
end
