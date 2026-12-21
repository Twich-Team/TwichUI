-- Evidence of the actual owner-selected interface, using shared native capture.
local R = TwichUI
local TL = R.TestLab
local M = {}
TL.Modernization = M
local session
local function Surface()
    if session.surface == "auction" then
        local a = R.Workshop and R.Workshop.AuctionUI
        return a and a.IsShown() and a.Frame()
    end
    local d = R.RemindersDesigner
    if d and d.Shown() then return d.Frame() end
    local ui = R.SettingsUI
    if ui and ui.IsShown() and ui.IsPageActive("reminders") then return ui.Frame() end
end
local function Rect(frame)
    if not frame or not frame.GetRect then return "unavailable" end
    local x,y,w,h=frame:GetRect()
    return x and string.format("%.2f,%.2f,%.2f,%.2f",x,y,w,h) or "unavailable"
end
local function Measure(t,key)
    t:Fact(key..".fps",GetFramerate and string.format("%.1f",GetFramerate()) or "unavailable")
    if UpdateAddOnMemoryUsage and GetAddOnMemoryUsage then
        UpdateAddOnMemoryUsage()
        for _,addon in ipairs({"!!!TwichUI","TwichUI_Workshop","TwichUI_Settings","TwichUI_TestLab"}) do
            t:Fact(key..".memory."..addon,GetAddOnMemoryUsage(addon))
        end
    end
    local a=R.Workshop and R.Workshop.AuctionUI
    local d=R.ReminderDisplay
    local values=session.surface=="auction" and a and a.Snapshot() or d and d.Snapshot()
    for k,v in pairs(values or {}) do if type(v)=="number" or type(v)=="boolean" then t:Fact(key.."."..k,v) end end
end
-- Offline review uses the same Browse factories, with bounded synthetic rows
-- local to this run. No mock client resolutions or Auction House responses.
local function ReviewTree()
    local tree,byID={},{}
    local function Add(parent,class,sub,name,depth)
        local key="review:"..class..(sub and ":"..sub or "")
        local row={key=key,name=name,depth=depth,filters={{classID=class,subClassID=sub}},children={}}
        parent[#parent+1]=row;byID[key]=row;return row
    end
    for _,c in ipairs({{2,"Weapons"},{4,"Armor"},{1,"Containers"},{0,"Consumables"},{3,"Gems"},{7,"Trade Goods"},
        {9,"Recipes"},{6,"Projectiles"},{11,"Quivers"},{15,"Miscellaneous"},{16,"Glyphs"},{17,"Battle Pets"},{19,"Profession Equipment"}}) do
        local root=Add(tree,c[1],nil,c[2],0)
        local children=c[1]==2 and {{0,"One-Handed Axes"},{1,"Two-Handed Axes"},{2,"Bows"},{7,"One-Handed Swords"},{8,"Two-Handed Swords"},{10,"Staves"},{15,"Daggers"}}
            or c[1]==4 and {{1,"Cloth"},{2,"Leather"},{3,"Mail"},{4,"Plate"},{6,"Shields"}}
        for _,child in ipairs(children or {}) do Add(root.children,c[1],child[1],child[2],1) end
    end
    return tree,byID
end
local icons={[0]="INV_Potion_54",[1]="INV_Misc_Bag_08",[2]="INV_Sword_04",[3]="INV_Misc_Gem_Ruby_01",
    [4]="INV_Chest_Chain_04",[6]="INV_Ammo_Arrow_01",[7]="INV_Fabric_Linen_01",[9]="INV_Scroll_03",[11]="INV_Misc_Quiver_01"}
local function Rows(category)
    local rows={}
    local filter=category.filter or {}
    for i=1,32 do
        local class=filter.classID or (i%2==0 and 2 or 4)
        local item=910000+i
        local price=i*2137+107
        rows[i]={item=item,qty=i*3,unit=price,source="live",liveKind="browse",
            info={item=item,known=true,name=category.name.." sample "..i,category=category.name,classID=class,subClassID=filter.subClassID,
            quality=(i%4)+1,requiredLevel=10+i,itemLevel=16+i*2,icon="Interface\\Icons\\"..(icons[class] or "INV_Misc_QuestionMark")}}
    end
    return rows
end
local function Slug(value) return value:lower():gsub("[^%w]+","-"):gsub("%-$","") end
function M.AuctionPlan(tree)
    local categories={{key="all",name="All Categories",path={}}}
    for _,node in ipairs(tree) do
        local class=node.filters[1] and node.filters[1].classID
        if class==2 or class==4 then
            categories[#categories+1]={key=node.key,name=node.name,path={node.key},filter=node.filters[1]}
        end
    end
    local poses={}
    local function Browse(label,category,extra)
        local spec=extra or {};spec.category=category;spec.rows=Rows(category)
        if spec.variant then
            for i,row in ipairs(spec.rows) do
                row.item=910001;row.info.item=910001
                row.itemKey={itemID=910001,itemLevel=row.info.itemLevel,itemSuffix=i}
                row.reviewStats={{key="Stamina",text="+"..(5+i).." Stamina"},{key="Strength",text="+"..(2+i).." Strength"},
                    {key="Intellect",text="+"..(3+i).." Intellect"}}
            end
        end
        spec.rows[2].reviewListNames={"Synthetic supplies"}
        if spec.sort=="PriceDesc" then spec.rows[#spec.rows-1].reviewListNames={"Synthetic supplies"} end
        poses[#poses+1]={label=label,spec=spec}
    end
    local all=categories[1]
    local weapons=categories[2] or all
    for _,category in ipairs(categories) do if category.filter and category.filter.classID==2 then weapons=category end end
    Browse("browse-stats-sort-asc",weapons,{sort="Price",variant=true,scroll=88})
    Browse("browse-selected-offers-sort-desc",weapons,{sort="PriceDesc",select=2,hover=3,inspect=true})
    local offers=poses[#poses].spec.rows
    for i,row in ipairs(offers) do
        row.item=910001;row.info.item=910001;row.info.name="Synthetic selected-item offers";row.info.quality=2
        row.liveKind="item";row.auctionID=920000+i;row.total=row.unit;row.priceEach=true;row.purchaseQty=1
        row.itemKey={itemID=910001,itemLevel=0,itemSuffix=0}
    end
    Browse("browse-manage-lists-submenu",all,{contextLists=true})
    Browse("browse-chart-loading",all,{inspect=true,chartLoading=true,select=1})
    Browse("browse-category-dropdown",all,{dropdown=true})
    poses[#poses+1]={label="studio-category-dropdown",studio="category-dropdown"}
    poses[#poses+1]={label="lists-toolbar-sidebar",page="lists",lists=true}
    poses[#poses+1]={label="sell-empty",page="sell",sell="empty"}
    poses[#poses+1]={label="sell-filled-form",page="sell",sell="filled"}
    poses[#poses+1]={label="sell-review-tooltip",page="sell",sell="filled",modal="post",tooltip=true}
    poses[#poses+1]={label="owned-real-availability",page="owned",owned="real"}
    poses[#poses+1]={label="owned-active-context",page="owned",owned="active",menu=true}
    poses[#poses+1]={label="owned-sold-estimate",page="owned",owned="sold"}
    return poses
end
local function SaveSellDraft(saved,sell)
    if saved.sellDraft or not (sell and sell.money) then return end
    local fields={}
    for _,key in ipairs({"selected","durationIndex","priceOrigin","matched","request","autoPrice","filledPrice","filledFields","settingDraft","autoFillIdentity"}) do fields[key]={value=sell[key]} end
    saved.sellDraft={page=sell,fields=fields,quantity=sell.quantity:GetText(),
        money={sell.money.gold:GetText(),sell.money.silver:GetText(),sell.money.copper:GetText()},
        scroll=sell.list.scroll:GetVerticalScroll(),formScroll=sell.formScroll and sell.formScroll:GetVerticalScroll(),
        marketScroll=sell.marketScroll and sell.marketScroll:GetVerticalScroll(),visualReview=sell.visualReview}
end
local function BeginAuction(a)
    if not (a.Context and a.Context()=="preview") then return nil,"Open the independent Auction House preview first." end
    local frame=a.Frame()
    local active=a.Page(a.Mode())
    if active and (active.job or active.planState=="planning") then return nil,"Wait for the current preview operation to finish." end
    local original=a.Page("browse")
    local function Key(row) return row.item end
    local view=original and (original.pendingView or original.viewport or a.Capture(original.list,Key))
    local saved={a=a,mode=a.Mode(),width=frame:GetWidth(),height=frame:GetHeight(),view=view,fields={}}
    if frame.GetPoint then saved.point={frame:GetPoint(1)} end
    saved.pageReviews={}
    for _,key in ipairs({"browse","sell","owned","shopping","lists"}) do
        local page=a.Page(key)
        if page then saved.pageReviews[key]={page=page,value=page.visualReview} end
    end
    local lists=a.Page("lists")
    if lists then saved.listSelected=lists.selected;saved.listPage=lists end
    local owned=a.Page("owned")
    if owned then
        saved.owned={page=owned,query=owned.query,filter=owned.filter,sortKey=owned.sortKey,descending=owned.descending,
            selected=owned.selected,text=owned.search:GetText(),scroll=owned.list.scroll:GetVerticalScroll()}
    end
    SaveSellDraft(saved,a.Page("sell"))
    local fields={"visualReview","liveMode","researchSaved","rows","market","stamp","catalog","known","dirty","state","sourceKey",
        "error","capped","query","quality","exact","auctionable","usable","uncollected","forceItem","minrequiredLevel","maxrequiredLevel","minitemLevel","maxitemLevel","liveSnapshot","liveRows","liveKnown","liveDirty","liveRequested","variantGroup","statFilter",
        "inspecting","returnBrowse","showBrowseCache","scrollTopOnce","pendingView","viewport","moreStats","stripSig","historyRow","historyVariant","pendingHistory","researchMarketKey","inspectItem","inspectedRow","offerOnly","offerAvailability","offerCommodity"}
    if original then
        for _,key in ipairs(fields) do saved.fields[key]={value=original[key]} end
    end
    session.auction=saved
    if not a.Go("browse") then return nil,"Browse unavailable" end
    local p=a.Page("browse")
    saved.p=p
    saved.category,saved.expanded,saved.sort,saved.selected=p.category,p.expanded,p.sort,p.selected
    saved.tree,saved.byID,saved.ready,saved.choices=p.categoryTree,p.nativeByID,p.nativeReady,p.categoryChoices
    saved.categoryScroll=p.categoryList.scroll:GetVerticalScroll()
    saved.detailScroll=p.detail and p.detail.scroll:GetVerticalScroll() or 0
    local tree,byID=R.Workshop.AuctionCategories.Tree()
    local source="loaded-client-category-tree"
    if #tree==0 then tree,byID=ReviewTree();source="synthetic-category-tree-client-unavailable" end
    local equipment={}
    for _,node in ipairs(tree) do
        local class=node.filters[1] and node.filters[1].classID
        if class then equipment[class]=true end
    end
    if not (equipment[2] and equipment[4]) then tree,byID=ReviewTree();source="synthetic-category-tree-client-incomplete" end
    saved.reviewTree,saved.reviewByID=tree,byID
    saved.source=source
    return M.AuctionPlan(tree)
end
local function CloseDropdown()
    if session.auction and session.auction.dropdown then
        local auction=session.auction.a
        if auction.CloseDropdown then auction.CloseDropdown() end
        session.auction.dropdown=nil
    end
end
local CloseReviewOverlays
local function EndAuction(t)
    local saved=session and session.auction
    if not saved then return end
    if saved.a.Context()~="preview" then
        if saved.studio then saved.studio.Close();saved.a.Frame():SetAlpha(saved.previousAlpha or 1) end
        session.auction=nil
        return -- owner changed context: do not overwrite the real auctioneer state
    end
    if CloseReviewOverlays then CloseReviewOverlays(saved) end
    local a,p=saved.a,saved.p
    if saved.studio then saved.studio.Close();a.Frame():SetAlpha(saved.previousAlpha or 1) end
    if t and a.IsShown() and a.Context()=="preview" then
        a.Hide()
        Measure(t,"closed")
        local context=R.QuietForged and R.QuietForged.Context(a.Frame())
        local animations,loaders,overlays=0,0,0
        if context then
            animations=context:Active()
            for _,group in ipairs(context.loadingGroups or {}) do if group:IsPlaying() then loaders=loaders+1 end end
            for _,popup in ipairs(context.popups or {}) do if popup:IsVisible() then overlays=overlays+1 end end
        end
        t:Fact("closed.animations",animations);t:Fact("closed.loaders",loaders);t:Fact("closed.overlays",overlays)
        t:Check(animations==0 and loaders==0 and overlays==0,"closed preview releases animations/loaders/overlay blockers")
        a.Show()
    end
    if p then
        if p.job and p.job.Cancel then p.job:Cancel() end
        p.token=(p.token or 0)+1;p.job=nil
        p.visualReview=nil
        p.category,p.expanded,p.sort,p.selected=saved.category,saved.expanded,saved.sort,saved.selected
        p.categoryTree,p.nativeByID,p.nativeReady,p.categoryChoices=saved.tree,saved.byID,saved.ready,saved.choices
        p.RefreshCategories();p.categoryList.scroll:SetVerticalScroll(saved.categoryScroll)
        p.rows=nil;p.list:SetData({});p.market,p.stamp,p.catalog,p.known=nil,nil,nil,nil
        for key,value in pairs(saved.fields) do p[key]=value.value end
        -- Fixture geometry cannot certify the restored feature's layout cache.
        p.stripSig=nil;p.detailsShown=nil
        p.pendingView,p.viewport=saved.view,saved.view
        if saved.mode=="browse" then p.list:SetData(p.rows or {}) end
        if p.detail then p.detail.cached=nil end
        p.submit:SetEnabled(true);p.live:SetEnabled(true)
    end
    if a.IsShown() and a.Context()=="preview" then
        a.Resize(saved.width,saved.height)
        if saved.point and saved.point[1] then
            a.Frame():ClearAllPoints();a.Frame():SetPoint(unpack(saved.point,1,5))
        end
        for _,review in pairs(saved.pageReviews or {}) do review.page.visualReview=review.value end
        if saved.owned then
            local o=saved.owned;local page=o.page
            page.query,page.filter,page.sortKey,page.descending,page.selected=o.query,o.filter,o.sortKey,o.descending,o.selected
            page.search:SetText(o.text or "");page.list.scroll:SetVerticalScroll(o.scroll or 0)
        end
        if saved.listPage then saved.listPage.selected=saved.listSelected end
        a.Go(saved.mode)
        if p and p.detail then p.detail.scroll:SetVerticalScroll(saved.detailScroll or 0) end
        if saved.sellDraft then
            local draft=saved.sellDraft;local sell=draft.page
            sell.settingDraft=true
            sell.quantity:SetText(draft.quantity)
            for i,box in ipairs(sell.money.fields) do box:SetText(draft.money[i] or "") end
            for key,value in pairs(draft.fields) do sell[key]=value.value end
            sell.visualReview=draft.visualReview
            if sell.formScroll then sell.formScroll:SetVerticalScroll(draft.formScroll or 0) end
            if sell.marketScroll then sell.marketScroll:SetVerticalScroll(draft.marketScroll or 0) end
            sell.duration:Refresh();sell.list.scroll:SetVerticalScroll(draft.scroll);sell.list:Layout()
            if saved.mode=="sell" then a.Render() end
        end
        if saved.mode=="browse" and saved.view then a.Restore(p.list,saved.view,function(row) return row.item end) end
    end
    session.auction=nil
end
local function SetHot(button,on)
    if not button then return end
    local script=button:GetScript(on and "OnEnter" or "OnLeave")
    if script then script(button) end
end
CloseReviewOverlays=function(saved)
    CloseDropdown()
    if saved.a.CloseSaveMenu then saved.a.CloseSaveMenu() end
    if saved.a.CloseActionMenu then saved.a.CloseActionMenu() end
    if saved.a.ClosePreviewReview then saved.a.ClosePreviewReview() end
    if saved.tooltip then
        if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner()==saved.tooltip then GameTooltip:Hide() end
        saved.tooltip=nil
    end
    if saved.closeHover then SetHot(saved.a.Frame().close,false);saved.closeHover=nil end
    if saved.marker then saved.marker:DismissTooltip();saved.marker=nil end
    local browse=saved.a.Page("browse")
    for _,row in ipairs(browse and browse.list and browse.list.rows or {}) do if row.contextMenu then row.contextMenu:CloseMenu() end end
    local owned=saved.a.Page("owned")
    for _,row in ipairs(owned and owned.list and owned.list.rows or {}) do if row.menu then row.menu:CloseMenu() end end
end
local function OwnedRows(sold)
    local rows={}
    for i=1,7 do
        local quantity=i%5+1
        local item=i==1 and 13446 or 910000+i
        rows[i]={auctionID=930000+i,item=item,itemKey={itemID=item,itemLevel=0,itemSuffix=0},
            qty=quantity,total=275*i*quantity,unit=275*i,status=sold and 1 or 0,seconds=1200+i*1800,
            reviewInfo={name=i==1 and "Synthetic potion listing" or "Synthetic auction "..i,known=true,quality=i%4+1,icon="Interface\\Icons\\"..((i==1 or i%2==0) and "INV_Potion_54" or "INV_Sword_04")}}
    end
    return rows
end
local function PrepareSell(saved,pose,t)
    local a=saved.a;local sell=a.Page("sell")
    SaveSellDraft(saved,sell)
    if pose.sell=="empty" then
        sell.visualReview={empty=true};a.Render()
        t:Fact("sell.empty","synthetic no-selection presentation; inventory remains actual local data")
        return true
    end
    if not saved.sell then
        local rows={}
        for i,item in ipairs({{13446,"Major Healing Potion","INV_Potion_54",12,1000},
            {13444,"Major Mana Potion","INV_Potion_76",9,1500},
            {13463,"Dreamfoil","INV_Misc_Herb_07",20,100},
            {14047,"Runecloth","INV_Fabric_PurpleFire_01",16,400},
            {12365,"Dense Stone","INV_Stone_13",10,100}}) do
            rows[i]={item=item[1],key="review:"..i,identity="review:"..i,qty=item[4],available=item[4],
                reserved=0,bound=false,identityKnown=true,copper=true,
                info={name=item[2],known=true,quality=1,icon="Interface\\Icons\\"..item[3],sell=item[5]}}
        end
        -- The sample has no native bag locations or eligibility proof. All
        -- pricing observations and the fee quote are isolated to this preview.
        local chosen=rows[1]
        local quantity,price=5,12275
        local gross=quantity*price
        local quote=R.Workshop.Fees.Quote({house={kind="faction",source="synthetic-review"},gross=gross,quantity=quantity,nativeDeposit=240,
            listingCount=1,listingGross=gross})
        quote.depositSource="synthetic-quote";quote.depositConfidence="synthetic"
        local tiers={}
        for i,unit in ipairs({12275,12500,12730,13700,14500}) do
            tiers[i]={key=i,qty=5+i*3,unit=unit,copy=true}
        end
        local points={}
        for i,unit in ipairs({14000,14500,13720,14200,14700,13850,12640,12930,13150,12100,12800,12975,12500,12275}) do
            points[i]={day=20000+i,price=unit,kind="day",provenance="Synthetic market observation"}
        end
        saved.sellReview={row=chosen,rows=rows,economics=quote,competition={source="saved",complete=true,rows=tiers},
            suggestion={state="ok",price=price,source="saved"},recommendation={text="Suggested: Auction",action="auction",reasons={"Synthetic comparable market evidence for visual review."}},
            history={state="chart",key="review-history",series={from=20001,to=20014,points=points}}}
        saved.sell={kind="postCommodity",item=chosen.item,quantity=quantity,unit=price,total=gross,deposit=240,
            duration=1,state="review",economics=quote}
        t:Fact("sell.background","synthetic inventory and market observations; no player data modified")
        t:Fact("sell.quote","explicit synthetic faction example, 12275 copper/item, 240 copper deposit; no native quote")
    end
    sell.visualReview=saved.sellReview
    a.Render() -- render the isolated non-executable review inventory
    sell.settingDraft=true;sell.quantity:SetText(tostring(saved.sell.quantity));sell.money:SetCopper(saved.sell.unit);sell.settingDraft=false
    sell.priceOrigin="Visual quote sample · recommended unit price"
    sell.quantity:GetScript("OnTextChanged")(sell.quantity)
    t:Fact("sell.background.rows",#sell.list.data)
    t:Fact("sell.form.unit",sell.money:GetCopper() or "unavailable")
    t:Fact("sell.form.gross",sell.draft and sell.draft.gross or "unavailable")
    t:Fact("sell.form.net",sell.draft and sell.draft.net or "unavailable")
    if pose.modal then
        if not a.ReviewPreview or not a.ReviewPreview(saved.sell) then return false end
        pose.component=a.ReviewFrame and a.ReviewFrame()
        if not pose.component or not pose.component:IsShown() then return false end
        if pose.tooltip and pose.component.item then
            SetHot(pose.component.item,true);saved.tooltip=pose.component.item
            t:Fact("sell.review.tooltip",GameTooltip and GameTooltip:IsShown() and "native tooltip requested" or "native tooltip unavailable")
        end
    end
    return true
end
local function SetupAuction(pose,t)
    local saved=session.auction
    local a,p=saved.a,saved.p
    if a.Context()~="preview" then return false end
    CloseReviewOverlays(saved)
    if saved.studio and not pose.studio then
        saved.studio.Close();a.Frame():SetAlpha(saved.previousAlpha or 1);saved.studio=nil
    end
    if pose.real then
        if p.visualReview then
            pose.realAvailable=false;pose.label="browse-preexisting-fixture"
            t:Fact("real.browse","unavailable: pre-existing synthetic preview")
            return a.IsShown() and a.Mode()=="browse"
        end
        local function Visible() return a.IsShown() and a.Context()=="preview" and a.Mode()=="browse" end
        local settled=TL.Live.Settle(t,{seconds=.5,frames=3,timeout=5,visible=Visible,
            ready=function() return not p.job end,signature=function() return #p.list.data..":"..p.status:GetText() end})
        local count=#p.list.data
        pose.realAvailable=settled and count>0
        t:Fact("real.browse",pose.realAvailable and "stored local observations" or "unavailable/empty; fixture follows")
        t:Fact("real.browse.rows",count)
        if not pose.realAvailable then pose.label="browse-local-data-unavailable" end
        return Visible()
    end
    if pose.studio then
        if not saved.studio then
            saved.studio=TL.DesignComparison
            if not saved.studio then return false end
            saved.previousAlpha=a.Frame():GetAlpha();a.Frame():SetAlpha(0)
        end
        if not saved.studio then return false end
        local frame,component,prepare=saved.studio.Open(pose.studio)
        pose.frame,pose.component=frame,component
        if frame and prepare then
            TL.Live.Settle(t,{seconds=.25,frames=3,timeout=2,visible=function() return frame:IsVisible() and a.IsShown() end,
                signature=function() return Rect(frame)..":"..Rect(component) end})
            prepare()
        end
        return frame~=nil and component~=nil
    end
    if pose.page then
        p.visualReview=nil
        if a.Mode()~=pose.page and not a.Go(pose.page) then return false end
        if pose.sell then return PrepareSell(saved,pose,t) end
        if pose.lists then
            local list=a.Page("lists")
            local model=R.Workshop.AuctionLists
            for _,entry in ipairs(model.Lists()) do
                if #model.Items(entry.id)>0 then list.selected=entry.id;break end
            end
            a.Render()
            t:Fact("lists.record","owner's local list names and items; read-only native preview")
            local row=list.pick.rows[1]
            if not row or not row.data then
                t:Fact("lists.sidebar","unavailable; no existing lists")
                pose.label="lists-empty"
                return true
            end
            row:GetScript("OnClick")(row,"RightButton")
            pose.menu=row.listOptionsMenu;pose.component=pose.menu and pose.menu:PopupFrame()
            if not pose.component or not pose.component:IsVisible() then return false end
            -- This owner-started sweep displays the real context menu but
            -- invokes no menu action or persistent list mutation.
            return true
        end
        if pose.owned then
            local owned=a.Page("owned")
            if pose.owned=="real" then
                owned.visualReview=nil;a.Render()
                t:Fact("owned.real",#owned.list.data>0 and "real native snapshot" or "unavailable outside auctioneer; synthetic examples follow")
                return true
            end
            local rows=OwnedRows(pose.owned=="sold")
            owned.visualReview={rows=rows,complete=true,at=GetTime(),label="Synthetic review",house={kind="faction",source="synthetic-review"}}
            owned.filter=pose.owned=="sold" and "sold" or "active";owned.query="";owned.selected=rows[1].auctionID
            a.Render()
            if pose.menu then
                local first=owned.list.rows[1]
                local click=first and first.more and first.more:GetScript("OnClick")
                if not click then return false end
                click(first.more,"LeftButton");pose.menu=first.menu
                pose.component=first.menu and first.menu:ReviewRow(1)
                if not pose.component or not pose.component:IsVisible() then return false end
            elseif pose.modal then
                local spec={kind="cancel",item=rows[1].item,quantity=rows[1].qty,total=0,state="review",depositLoss=1}
                if not a.ReviewPreview(spec) then return false end
                pose.component=a.ReviewFrame()
            end
        end
        return true
    end
    if not saved.fixture then
        if p.job and p.job.Cancel then p.job:Cancel() end
        p.token=p.token+1;p.job=nil;p.pendingView=nil
        p.expanded={};p.SetCategoryTree(saved.reviewTree,saved.reviewByID)
        p.statFilter={};p.moreStats=nil;p.stripSig=nil
        saved.fixture=true
    end
    local spec=pose.spec
    p.visualReview=spec;p.category=spec.category.key;p.expanded={};p.sort=spec.sort or "Price"
    for _,key in ipairs(spec.category.path) do p.expanded[key]=true end
    p.RefreshCategories();p.categoryList:ScrollTop()
    for i,node in ipairs(p.categoryList.data) do
        if node.key==p.category then
            a.Restore(p.categoryList,{pixel=math.max(0,(i-2)*p.categoryList.rowH)},function(n) return n.key end);break
        end
    end
    if not a.Go("browse") then return false end
    if spec.chooser or spec.dropdown or spec.markers or spec.closeHover or spec.contextLists then
        local ok=TL.Live.Settle(t,{seconds=.25,frames=3,timeout=2,visible=function() return a.IsShown() and a.Mode()=="browse" end,
            signature=function() return Rect(p.list.box)..":"..tostring(#p.list.data) end})
        if not ok then t:Fact("fixture.pre-overlay.settle","timeout");end
    end
    if spec.closeHover then SetHot(a.Frame().close,true);saved.closeHover=true end
    if spec.markers then
        for _,row in ipairs(p.list.rows) do
            if row:IsShown() and row.mark and row.mark.SetReviewState then
                local listed=row.data and row.data.reviewListNames
                if listed or row.hovered then row.mark:SetMarkerVisible(true) end
                if listed and row.selected then
                    row.mark:SetReviewState("hover")
                    saved.marker=row.mark
                end
            end
        end
    end
    if spec.contextLists then
        local row=p.list.rows[1]
        local click=row and row:GetScript("OnClick")
        if not click then return false end
        click(row,"RightButton")
        if not row.contextMenu then return false end
        row.contextEntries[3].disabled=false -- open only; all fixture children stay disabled
        row.contextMenu:CloseMenu();row.contextMenu:OpenMenu();row.contextMenu:ReviewChoose(3)
        pose.menu=row.contextMenu;pose.component=row.contextMenu:ReviewRow(1)
        t:Fact("lists.submenu.evidence","Real saved list names; synthetic item identity; all mutations disabled")
        if not pose.component or not pose.component:IsVisible() then return false end
    end
    if spec.chooser then
        local row=p.list.rows[2] or p.list.rows[1]
        if not row or not row.mark or not a.OpenReviewSaveMenu then return false end
        a.OpenReviewSaveMenu(row.mark,{names={"Synthetic supplies","Crafting"},members={true,false},label="Review fixture"})
        pose.component=a.SaveMenu and a.SaveMenu()
        if not pose.component or not pose.component:IsShown() then return false end
    end
    if spec.dropdown then
        local handler=p.categoryDrop:GetScript("OnClick")
        if not handler then return false end
        handler(p.categoryDrop,"LeftButton");saved.dropdown=true
        pose.component=p.categoryDrop:PopupFrame()
    end
    return true
end
local function AuctionSignature(frame,pose)
    local saved=session.auction
    local a,p=saved.a,saved.p
    local s=Rect(frame)..":"..a.Mode()
    if pose.spec and p.visualReview then
        local row=p.list.rows[1];local first=row and row.data
        s=s..":"..table.concat({p.category,#p.list.data,p.list.scroll:GetVerticalScroll(),p.status:GetText(),first and first.item or 0,
            pose.spec.dropdown and tostring(p.categoryDrop:IsMenuOpen()) or "closed"},":")
    end
    return s
end
TL.Category{id="visual-modernization",label="Quiet Forged production review",optin=true}
TL.Case{id="visual-modernization.current",cat="visual-modernization",class="owned",budget=60,run=function(t)
    if not session then t:Skip("Start with /tuilab modern capture auction or reminders") end
    local frame=Surface()
    if not frame then t:Skip("Open the requested migrated interface first") end
    local poses
    if session.surface=="auction" then
        local why
        if session.passive then
            poses={{label="live-current-"..R.Workshop.AuctionUI.Mode(),passive=true}}
            t:Fact("live.surface",R.Workshop.AuctionUI.Mode())
            t:Fact("live.behavior","passive owner-opened native AH; no requests, clicks, navigation or closure")
        else
            poses,why=BeginAuction(R.Workshop.AuctionUI)
            if not poses then t:Skip(why) end
        end
        if session.auction then t:Fact("fixture.category.source",session.auction.source) end
        if not session.passive then
        t:Fact("fixture.browse","synthetic rows; simulated hover/selection; offline")
        t:Fact("fixture.other-pages","actual local data and offline empty states")
        t:Fact("fixture.native.resolution","actual client only; no simulated resolution claims")
        t:Fact("fixture.sell","synthetic inventory, market history and fee quote; confirmation disabled")
        end
        t:Fact("pointer.evidence","automated poses never prove physical hover/focus; use the separate guided pointer run")
        t:Fact("performance.scope","capture setup/diagnostics only; not steady-state game performance")
    else
        poses={{label="1"},{label="2"},{label="3"}}
    end
    t:Fact("evidence.kind","native-client-screenshot"); t:Fact("capture.expected",#poses); t:Fact("capture.mode","focused")
    t:Fact("capture.surface",session.surface); t:Fact("capture.phase",session.phase)
    local metadata=C_AddOns and C_AddOns.GetAddOnMetadata
    t:Fact("source.revision",metadata and metadata("TwichUI_TestLab","X-TwichUI-Revision") or "unavailable")
    local width,height=GetPhysicalScreenSize()
    t:Fact("physical.width",width); t:Fact("physical.height",height); t:Fact("effective.scale",UIParent:GetEffectiveScale())
    local ctx=R.QuietForged and R.QuietForged.Context(frame)
    if ctx then
        for role,row in pairs(ctx:FontAudit()) do
            t:Fact("font."..role..".requested",row.requested)
            t:Fact("font."..role..".mismatch",row.failed)
        end
        local fonts={}
        for text,record in pairs(ctx.fontRegions) do
            local status,file,size=ctx:FontStatus(text)
            local value=(file and file:match("[^/\\]+$") or "unavailable")..","..tostring(size)..","..tostring(status)
            local key=record.role..":"..value
            if not fonts[key] then fonts[key]=true; t:Fact("font.actual."..record.role,value) end
        end
        for key,value in pairs(ctx.assets) do t:Fact("asset."..key,value) end
        for role in pairs(R.DesignTokens.semantic) do t:Fact("theme."..role,ctx:Hex(role)) end
    end
    Measure(t,"before")
    for i,pose in ipairs(poses) do
        local started=TL.Runner.Now and TL.Runner.Now() or GetTime()
        if session.auction and not SetupAuction(pose,t) then t:Check(false,"could not prepare "..pose.label);return end
        local prepared=TL.Runner.Now and TL.Runner.Now() or GetTime()
        t:Fact(("p%02d.setup.wall.ms"):format(i),string.format("%.2f",(prepared-started)*1000))
        if t.Yield then t:Yield() end
        local loader=session.auction and pose.spec and pose.spec.chartLoading and session.auction.p.detail.spinner
        local loaderBefore=loader and loader.ReviewDetails and loader:ReviewDetails()
        local captureFrame=pose.frame or frame
        local function Visible() return captureFrame:IsVisible() and Surface()==frame and (not session.auction or session.auction.a.Context()=="preview") end
        local function Signature()
            if pose.passive then
                local a=R.Workshop.AuctionUI;local page=a.Page(a.Mode())
                local rows=page and page.list and page.list.data or {}
                local first=rows[1]
                return table.concat({Rect(frame),a.Mode(),#rows,first and (first.auctionID or first.item) or 0,
                    page and page.status and page.status:GetText() or "",R.Workshop.AuctionReads.Pending()},":")
            end
            local overlay=pose.component and (tostring(pose.component:IsShown())..":"..Rect(pose.component)) or ""
            if pose.studio then return Rect(captureFrame)..":"..overlay end
            return (session.auction and AuctionSignature(frame,pose) or Rect(frame))..":"..overlay
        end
        local prefix=("p%02d"):format(i)
        if session.auction then
            local origin=pose.passive and "live-owner-data" or pose.lists and "owner-data" or pose.owned=="real" and "owner-data-availability" or "synthetic-fixture"
            t:Fact(prefix..".origin",origin)
        end
        local label=session.surface.."-"..session.phase.."-"..pose.label..((pose.spec or pose.modal or pose.studio or pose.sell or pose.owned and pose.owned~="real") and "-fixture" or "")
        if TL.Live.Capture(t,i,label,nil,Visible,true,function()
            local clipped,fonts,textures,timing=TL.Live.Layout(t,captureFrame,captureFrame,prefix,nil,true)
            t:Fact(prefix..".lab.layout.ms",("%.2f,%.2f,%.2f"):format(timing.wall*1000,timing.work*1000,timing.peak*1000))
            t:Fact(prefix..".rect",Rect(captureFrame));t:Fact(prefix..".scale",captureFrame:GetEffectiveScale())
            if pose.component then
                t:Check(pose.component:IsVisible(),"requested overlay/component visible")
                t:Fact(prefix..".component",Rect(pose.component))
                if pose.component.GetFrameStrata then t:Fact(prefix..".component.strata",pose.component:GetFrameStrata()) end
                if pose.component.ReviewDetails then
                    for key,value in pairs(pose.component:ReviewDetails() or {}) do
                        if type(value)=="boolean" or type(value)=="number" or type(value)=="string" then t:Fact(prefix..".component."..key,value) end
                    end
                end
                if pose.menu and pose.menu.ReviewDetails then
                    for key,value in pairs(pose.menu:ReviewDetails()) do if type(value)~="table" then t:Fact(prefix..".menu."..key,value) end end
                end
                if pose.modal or pose.lists or pose.spec and (pose.spec.dropdown or pose.spec.chooser or pose.spec.contextLists) or pose.studio=="modal" or pose.studio=="category-dropdown" then
                    local overlay=pose.menu and pose.menu:PopupFrame() or pose.component
                    TL.Live.Layout(t,overlay,overlay,prefix..".overlay",nil,true)
                end
            end
            if clipped then t:Fact(prefix..".layout",table.concat({clipped,fonts,textures},",")) end
            if pose.studio and pose.component and pose.component.GetSort then
                local key,ascending=pose.component:GetSort()
                if key then t:Fact(prefix..".sort",key..":"..tostring(ascending)) end
                local row=pose.component.rows and pose.component.rows[3]
                if row and row.visualState then
                    local state=row.visualState:ReviewDetails();t:Fact(prefix..".row.hover",state.hover);t:Fact(prefix..".row.opacity",state.opacity)
                end
            end
            if pose.modal=="post" then
                for i,line in ipairs(pose.component.postLines) do
                    t:Check(line:IsVisible() and line.value:IsVisible() and line.value:GetText()~="","posting financial line visible")
                    t:Check(not line.value:IsTruncated(),"posting financial value fits its row")
                    t:Fact(prefix..".posting.line."..i,line.value:GetText())
                end
            end
            if pose.tooltip then
                local tip=GameTooltip and GameTooltip.GetOwner and GameTooltip:IsShown() and GameTooltip:GetOwner()==(pose.component and pose.component.item)
                t:Fact(prefix..".native-tooltip",tip and "visible owned tooltip" or "unavailable after settle")
                if tip then t:Fact(prefix..".native-tooltip.rect",Rect(GameTooltip));t:Fact(prefix..".native-tooltip.strata",GameTooltip:GetFrameStrata()) end
            end
            if pose.spec then
                local p=session.auction.p
                if p.ReviewDetails then for key,value in pairs(p:ReviewDetails()) do t:Fact(prefix..".browse."..key,value) end end
                t:Fact(prefix..".category",pose.spec.category.name)
                t:Fact(prefix..".rows",#p.list.data);t:Fact(prefix..".scroll",p.list.scroll:GetVerticalScroll())
                t:Fact(prefix..".sort",p.sort)
                if pose.spec.hover then
                    local row=p.list.rows[pose.spec.hover]
                    if row and row.quietForgedRow then
                        local state=row.quietForgedRow:ReviewDetails()
                        t:Fact(prefix..".row.hover",state.hover);t:Fact(prefix..".row.opacity",state.opacity)
                    end
                end
                t:Check(#p.list.data==#pose.spec.rows,"expected synthetic row count")
                if pose.spec.scroll then t:Check(p.list.scroll:GetVerticalScroll()>0,"scrolled viewport") end
                if pose.spec.select then t:Check(p.list.rows[pose.spec.select].selected,"selected row") end
                if pose.spec.hover then t:Check(p.list.rows[pose.spec.hover].hovered,"scripted hover row") end
                if pose.spec.dropdown then t:Check(p.categoryDrop:IsMenuOpen(),"category dropdown shown") end
                if pose.spec.variant then
                    t:Check(p.statStrip and p.statStrip:IsShown(),"variant stat strip shown")
                    t:Fact(prefix..".strip",Rect(p.statStrip));t:Fact(prefix..".table",Rect(p.list.box))
                elseif p.statStrip then t:Check(not p.statStrip:IsShown(),"no stale variant strip") end
                if pose.spec.inspect then t:Check(p.detail:IsShown() and not p.filters:IsShown(),"selected-item offers have a dedicated inspector and collapsed categories") end
                if pose.spec.chartLoading then
                    t:Check(p.detail:IsShown() and p.detail.spinner:IsShown(),"actual chart loading indicator shown")
                    if p.detail.spinner.ReviewDetails then
                        local now=p.detail.spinner:ReviewDetails() or {}
                        for key,value in pairs(now) do if type(value)~="table" then t:Fact(prefix..".loader."..key,value) end end
                        if loaderBefore and now.animation=="elapsed" and not now.reduced then
                            local advanced=now.phase~=loaderBefore.phase or now.elapsed~=loaderBefore.elapsed
                            t:Fact(prefix..".loader.lifecycle",advanced and "elapsed/phase advanced across native settle" or "no advancement observed")
                            t:Check(advanced,"visible loader advances between native frames")
                        else t:Fact(prefix..".loader.lifecycle",now.reduced and "reduced motion" or "continuous phase unavailable") end
                    end
                end
                if pose.spec.markers then
                    local row=p.list.rows[pose.spec.select or 2]
                    if row and row.mark and row.mark.ReviewDetails then
                        for key,value in pairs(row.mark:ReviewDetails() or {}) do if type(value)~="table" then t:Fact(prefix..".marker."..key,value) end end
                    end
                end
                if pose.spec.closeHover and frame.close and frame.close.ReviewDetails then
                    for key,value in pairs(frame.close:ReviewDetails() or {}) do if type(value)~="table" then t:Fact(prefix..".close."..key,value) end end
                end
            end
            if pose.lists then
                local list=R.Workshop.AuctionUI.Page("lists")
                for index,button in ipairs({list.options,list.addItems,list.refresh}) do
                    if button:IsVisible() then
                        t:Fact(prefix..".lists.toolbar."..index,button:GetWidth())
                        t:Fact(prefix..".lists.preferred."..index,button:PreferredWidth())
                        t:Fact(prefix..".lists.scale."..index,button:GetEffectiveScale())
                        t:Check(button:GetWidth()>=button:PreferredWidth(),"visible list toolbar label fits measured width")
                    end
                end
                if pose.menu then t:Check(pose.menu:IsMenuOpen(),"sidebar uses shared context menu") end
            end
            if pose.sell then
                local sell=R.Workshop.AuctionUI.Page("sell")
                t:Fact(prefix..".sell.empty",sell.emptyState:IsShown());t:Fact(prefix..".sell.form",Rect(sell.formCard));t:Fact(prefix..".sell.market",Rect(sell.marketCard))
                t:Check(not sell.post:IsEnabled(),"capture posting action disabled")
                if pose.sell=="filled" then
                    t:Check(#sell.list.data>=5 and sell.chosen and sell.list.rows[1].selected,"populated synthetic inventory and selected row")
                    t:Check(sell.suggestion and sell.suggestion.price==session.auction.sell.unit,"recommended synthetic price present")
                    t:Check(sell.chart:IsVisible() and #sell.competition.rows>0,"representative synthetic history and competition visible")
                    local list=sell.competitionList
                    t:Fact(prefix..".sell.tiers.visible",list:RowCount())
                    t:Check(list.completeRows and list:RowCount()>0,"competition list displays complete actionable tiers")
                    t:Check(sell.draft and sell.draft.net~=nil,"calculated proceeds visible")
                end
                if pose.sell=="empty" then t:Check(not sell.formCard:IsShown() and not sell.marketCard:IsShown(),"empty Sell hides inactive controls") end
                if sell.draft and sell.draft.economics then
                    for key,value in pairs(sell.draft.economics) do if type(value)~="table" then t:Fact(prefix..".economics."..key,value) end end
                end
            elseif pose.owned then
                local owned=R.Workshop.AuctionUI.Page("owned")
                if owned.ReviewDetails then for key,value in pairs(owned:ReviewDetails()) do if type(value)~="table" then t:Fact(prefix..".owned."..key,value) end end end
                t:Check(not owned.cancel:IsEnabled() and not owned.repost:IsEnabled(),"capture management actions disabled")
                if pose.owned~="real" then t:Check(owned.detail:IsShown() and #owned.list.data>0,"fixture table and action dock visible") end
            end
            if not session.auction then Measure(t,"p"..i) end
        end,prefix,{seconds=.5,frames=4,timeout=4,signature=Signature,
            ready=function() return (not pose.component or pose.component:IsVisible()) and (not pose.passive or R.Workshop.AuctionReads.Pending()==0) end,report=true})==false then return end
    end
    EndAuction(t)
    if session.passive then t:Fact("closed.lifecycle","not measured: passive live evidence preserves the owner-opened auctioneer") end
    Measure(t,"after"); TL.Live.Diagnostics(t)
end}
function M.Start(surface,phase)
    if session or TL.Runner.Active() then return false end
    if surface~="auction" and surface~="reminders" then R.Print("Use /tuilab modern capture auction or reminders [baseline|candidate]."); return false end
    session={surface=surface,phase=phase=="baseline" and "baseline" or phase=="live" and "live" or "candidate",passive=surface=="auction" and phase=="live"}
    if session.passive then
        local a=R.Workshop and R.Workshop.AuctionUI
        if not (a and a.Context()=="auctioneer" and a.IsShown()) then session=nil;R.Print("For passive live evidence, open TwichUI at an auctioneer first.");return false end
        if R.Workshop.AuctionActions.Review() then session=nil;R.Print("Close the current transaction review before passive capture.");return false end
    end
    if not session.passive and surface=="auction" and R.Workshop and R.Workshop.AuctionUI and (not R.Workshop.AuctionUI.Context or R.Workshop.AuctionUI.Context()~="preview") then session=nil; R.Print("Open the independent Auction House preview before this offline review."); return false end
    if not Surface() then session=nil; R.Print("Open the Auction House preview, Reminders page or rule builder first."); return false end
    if not TL.Live.Begin("MODERN") then session=nil; return false end
    local lab=TL.Window.Frame(); local shown=lab and lab:IsShown(); if shown then lab:Hide() end
    local function Done(summary)
        local clean,why=pcall(EndAuction)
        if not clean and R.Fault then R.Fault("auction visual review cleanup",why) end
        TL.Live.End(); session=nil
        if summary then TL.Window.OnDone(summary) end
        if shown then lab:Show() end
        R.Print("Production capture ended. Use /reload, then package the latest run.")
    end
    local ok=TL.Runner.Start(TL.SelectCase and TL.SelectCase("visual-modernization.current",{["visual-modernization"]=true}) or TL.Select({["visual-modernization"]=true}),{cats={"visual-modernization"},onDone=Done})
    if not ok then Done() end
    return ok
end
