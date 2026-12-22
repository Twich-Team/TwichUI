-- Discovery and directory pages for the Settings Center. Page identities,
-- current status and release information come from the existing registry.
local R = TwichUI
local S, K = R.SettingsCenter, R.SettingsKit
local U, D = S.Components, R.SettingsDiscovery
local GAP = 14

local function Art(parent, icon, x, y, width, height)
    local art = parent:CreateTexture(nil, "ARTWORK")
    art:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    art:SetSize(width, height)
    R.Icons.Apply(art, icon)
    local ratio = width / height / 2
    if ratio < 1 then art:SetTexCoord((1-ratio)/2, (1+ratio)/2, 0, 1)
    else art:SetTexCoord(0, 1, (1-1/ratio)/2, (1+1/ratio)/2) end
    return art
end

local function PageStatus(page)
    local overview = page.def.overview
    if not (overview and overview.status) or (S.reviewPrivacy and page.key == "profiles") then return "Configure" end
    local ok, status = pcall(overview.status)
    return ok and type(status) == "string" and status ~= "" and status or "Configure"
end

local function Recent()
    local result, qa = {}, R.SettingsQuick
    for key, record in pairs(qa and qa.Records() or {}) do
        local page = K.pages[key]
        if page and not page.failed and not page.parent and qa.Eligible(page) and type(record) == "table"
            and type(record.t) == "number" and record.t == record.t then
            result[#result+1] = { page = page, at = record.t }
        end
    end
    table.sort(result, function(a,b) return a.at > b.at or (a.at == b.at and a.page.key < b.page.key) end)
    return result
end

local function ProfileName()
    local P = R.Profiles
    local name = P and P.Current()
    if not name then return "Profile unavailable" end
    if S.reviewPrivacy then return "Active profile" end
    return (name:gsub("[%c]", "?"):gsub("|", "||"))
end

local function Editorial(parent, x, y, width, title, description, artKey, click)
    local card = U.Card(parent, x, y, width, 224, click)
    local art = Art(card, artKey, 4, 4, width-8, 169)
    art:SetVertexColor(.83, .83, .83)
    U.IllustratedShade(card,4,4,width-8,100,"VERTICAL",.72,true)
    local heading = U.Text(card, title, "title", 18, 17, width-56)
    heading:SetShadowColor(0,0,0,1); heading:SetShadowOffset(1,-1)
    local caption = U.Text(card, description, "body", 18, 187, width-48)
    U.Text(card, "›", "heading", width-28, 184, 18)
    return card, caption
end

S.Register("overview", function(w)
    local width = w.width
    U.Text(w, "Home", "title", 0, 0, width)
    local header = U.Panel(w, 0, 46, width, 70)
    U.Icon(header, "profiles", 15, 10, 42)
    local profileLabel = U.Text(header, "", "title", 70, 5, width-252)
    profileLabel:SetMaxLines(1)
    local themeLabel = U.Text(header, "", "muted", 70, 39, width-252)
    local function RefreshBanner()
        profileLabel:SetText(ProfileName())
        local appearance = R.DesignTheme and R.DesignTheme.Appearance
        themeLabel:SetText(appearance and next(appearance.Overrides()) and "Quiet Forged · Customized" or "Quiet Forged")
    end
    U.OnRefresh(w, RefreshBanner)
    RefreshBanner()
    U.Button(header, "Manage profiles ›", width-174, 13, 160, function() U.Go("profiles") end, "secondary", 36)

    local cardW = math.floor((width-GAP*2)/3)
    Editorial(w, 0, 137, cardW, "Customize\ninterface", "Layout, elements, and style", "settingsCustomize", function() U.Go("category:interface") end)
    Editorial(w, cardW+GAP, 137, cardW, "Explore\nfeatures", "Browse and configure modules", "settingsExplore", function() U.Go("explore") end)
    local _, newsCaption = Editorial(w, (cardW+GAP)*2, 137, cardW, "What's New", "", "settingsWhatsNew", function() U.Go("whatsNew") end)
    local function RefreshNews()
        local unread = D and D.UnreadCount() or 0
        newsCaption:SetText(unread > 0 and (unread .. " unread changes") or "Recent additions and updates")
    end
    U.OnRefresh(w, RefreshNews)
    RefreshNews()

    local leftW = math.floor((width-GAP)*.56)
    local rightX, rightW = leftW+GAP, width-leftW-GAP
    local divider = R.DesignComponents.Divider(w.ctx, w)
    U.Place(divider, w, 0, 382, width, 1)
    U.Section(w, "Recently edited", 0, 402, leftW)
    U.Section(w, "Next step", rightX, 402, rightW)
    local rows = {}
    for i = 1, 3 do
        local row
        row = U.QuietCard(w, 0, 440+(i-1)*64, leftW, 56, function()
            U.Go(row.pageKey or "explore")
        end)
        row.icon = U.Icon(row, "settingsDiscover", 12, 10, 36)
        row.nameText = U.Text(row, "", "controlLabel", 58, 8, leftW-88)
        row.statusText = U.Text(row, "", "muted", 58, 30, leftW-88)
        U.Text(row, "›", "heading", leftW-26, 16, 18)
        rows[i] = row
    end
    local function RefreshRecent()
        local recent = Recent()
        for i, row in ipairs(rows) do
            local page = recent[i] and recent[i].page
            row.pageKey = page and page.key
            row:SetShown(page ~= nil or (i == 1 and #recent == 0))
            row.nameText:SetText(page and page.name or "Choose a feature to customize")
            row.statusText:SetText(page and PageStatus(page) or "Explore the directory")
            R.Icons.Apply(row.icon, page and page.def.icon or "settingsDiscover", 36)
        end
    end
    U.OnRefresh(w, RefreshRecent)
    RefreshRecent()
    local nextStep = U.Card(w, rightX, 440, rightW, 211, function() U.Go("category:interface") end)
    local stepArt = Art(nextStep, "settingsCustomize", 4, 4, rightW-8, 203)
    stepArt:SetVertexColor(.88,.88,.88)
    U.IllustratedShade(nextStep,4,4,rightW-8,203,"HORIZONTAL",.93)
    U.Icon(nextStep, "settingsDiscover", 17, 13, 43)
    local heading = U.Text(nextStep, "Continue your setup", "heading", 20, 72, rightW-40)
    heading:SetShadowColor(0,0,0,1); heading:SetShadowOffset(1,-1)
    U.Text(nextStep, "Fine-tune your interface.", "body", 20, 108, rightW-40)
    U.Button(nextStep, "Open Interface ›", 20, 157, math.floor(rightW*.60), function() U.Go("category:interface") end, "primary", 34)
    w:SetHeight(676)
    U.AppendDetails(w,{detailLabel="General settings & help",fallback="Open classic settings",fallbackInDetails=true})
end)

local function GroupLabel(key)
    for _, group in ipairs(K.GROUPS) do if group.key == key then return group.label end end
    return key
end

-- Existing feature scenery only where thematically appropriate. Other cards
-- use their feature icon on a quiet material rather than unrelated map art.
local featureScenes={adventure="camp",chronicle="progression",gear="raid-gear",navigation="welcome",
    fishing="camp",npcs="players",guildLocations="alliance",workshop="potential-upgrades",restock="raid-gear"}
local function FeatureBackdrop(parent,page,x,y,width,height)
    local ctx=R.QuietForged.Context(parent)
    local scene=featureScenes[page.key]
    local texture
    if scene then
        texture=parent:CreateTexture(nil,"ARTWORK")
        texture:SetTexture(R.PATH..[[media\adventure\scene-]]..scene..".tga")
        texture:SetTexCoord(0,1,.23,.77); texture:SetVertexColor(.55,.55,.55)
    elseif page.key=="healerWatch" or page.key=="reminders" or page.key=="food" then
        texture=parent:CreateTexture(nil,"ARTWORK")
        texture:SetTexture(R.PATH..[[media\reminders\preview-landscape.tga]])
        texture:SetTexCoord(0,1,.18,.78); texture:SetVertexColor(.43,.43,.43)
    else
        texture=R.DesignComponents.Art(ctx,parent,page.group=="combat" and "Materials/worked_iron" or "Materials/charcoal_panel","ARTWORK")
        texture:SetVertexColor(.72,.72,.72)
    end
    U.Place(texture,parent,x,y,width,height)
    return texture
end

local combatPurpose={healerWatch="Follow healer mana",buffBack="Return helpful buffs",classBars="Track your resources",barGlows="Highlight action reminders",executeRange="Mark enemy health thresholds",echoesOfFaith="Track Prayer of Mending",mage="Travel and group supplies"}
-- The unseen-change mark in a card's top corner, with what changed in its tooltip.
local function CardMark(ctx, cell, page)
    local mark = S.ReleaseMark(ctx, cell, 18)
    mark:SetPoint("TOPRIGHT", -8, -8)
    local function Refresh()
        local badge = D and D.Badge(page.key)
        mark:Set(badge, badge and D.Summary(page.key))
    end
    U.OnRefresh(cell, Refresh); Refresh()
end

local function FeatureTile(parent, x, y, width, page, selected, click)
    if page.group=="combat" then
        local cell=U.QuietCard(parent,x,y,width,130,click)
        cell:SetSelected(selected)
        U.Icon(cell,page.def.icon,12,13,54)
        local title=U.Text(cell,page.name,"heading",76,11,width-88);title:SetMaxLines(2)
        local purpose=U.Text(cell,combatPurpose[page.key] or page.def.description or "","caption",76,57,width-88);purpose:SetMaxLines(2)
        U.Place(R.DesignComponents.Divider(parent.ctx,cell),cell,12,95,width-24,1)
        local status=U.Text(cell,"","muted",13,105,width-38);status:SetMaxLines(1)
        U.Text(cell,"›","heading",width-23,101,16)
        local function Refresh() status:SetText(PageStatus(page)) end
        U.OnRefresh(cell,Refresh);Refresh()
        CardMark(parent.ctx,cell,page)
        return cell
    end
    local cell = U.Card(parent, x, y, width, 130, click)
    cell:SetSelected(selected)
    FeatureBackdrop(cell,page,4,4,width-8,75)
    local icon = U.Icon(cell, page.def.icon, math.floor((width-72)/2), 5, 72)
    icon:SetDrawLayer("ARTWORK", 2)
    local title = U.Text(cell, page.name, "heading", 12, 85, width-32)
    title:SetMaxLines(1)
    local status = U.Text(cell, "", "muted", 12, 108, width-31)
    status:SetMaxLines(1)
    local function RefreshStatus() status:SetText(PageStatus(page)) end
    U.OnRefresh(cell, RefreshStatus)
    RefreshStatus()
    CardMark(parent.ctx, cell, page)
    U.Text(cell, "›", "heading", width-21, 103, 13)
    return cell
end

local quickRows = {
    healerWatch = {{"healerWatch", "Enabled"}, {"healerWatchPreset","Preset"}, {"healerWatchShowBar","Mana bar"}},
    food = {{"foodDrink", "Enabled"}, {"foodDrinkLayout", "Layout"}, {"foodDrinkShowCount", "Item count"}},
}

local function FeatureDetail(parent, width, y, page)
    local panel = U.Panel(parent, 0, y, width, 245)
    U.Icon(panel, page.def.icon, 14, 12, 54)
    U.Text(panel, page.name, "heading", 82, 13, width-276)
    local detailStatus = U.Text(panel, "", "muted", 82, 41, width-276)
    U.Button(panel, S.CanOpen(page.key) and "Open full settings ›" or "Open previous settings ›", width-230, 15, 212, function() U.Go(page.key) end, "primary", 36)
    local function RefreshStatus() detailStatus:SetText(PageStatus(page)) end
    U.OnRefresh(panel, RefreshStatus)
    RefreshStatus()
    local left = math.floor(width*.47)
    local stage = U.Panel(panel,14,75,left-14,153)
    FeatureBackdrop(stage,page,3,3,left-20,147)
    local holder=CreateFrame("Frame",nil,stage)
    U.Place(holder,stage,5,5,left-24,143)
    local available=U.FeaturePreview(holder,page.key,left-24,143)
    if available then
        U.OnRefresh(panel,function()
            if panel:IsVisible() then U.FeaturePreview(holder,page.key,left-24,143) end
        end)
    else U.Icon(holder,page.def.icon,math.floor((left-124)/2),23,100) end
    local rows=quickRows[page.key]
    local rightX,rightW=left+16,width-left-34
    if rows then
        U.Section(panel, "Quick settings", rightX, 77, rightW)
        for i, row in ipairs(rows) do
            U.Field(panel,row[1],rightX,105+(i-1)*39,rightW,{label=row[2]})
        end
    else
        U.Text(panel, page.def.description or (page.def.overview and page.def.overview.tip) or "", "body", rightX, 87, rightW)
    end
    return panel,259
end

local function DrawDirectory(w, initialGroup)
    local width=w.width
    local selected,group,news=nil,initialGroup,false
    local tiles,headers,details,filters={},{},{},{}
    local title=initialGroup and GroupLabel(initialGroup) or "Explore TwichUI"
    U.Text(w,title,"title",0,0,width)
    local yStart=42
    local Draw
    local function Filter(key)
        group=key~="new" and (key or nil) or nil; news=key=="new"; selected=nil
        Draw(); if S.ScrollToTop then S.ScrollToTop() end
    end
    if not initialGroup then
        local choices={{key=false,label="All features"},{key="new",label="New & updated"}}
        for _,category in ipairs(K.GROUPS) do if category.key~="home" then choices[#choices+1]=category end end
        local cols=math.max(2,math.min(5,math.floor(width/150)))
        local fw=math.floor((width-(cols-1)*6)/cols)
        for i,filter in ipairs(choices) do
            local key=filter.key
            local button=U.Button(w,filter.label,((i-1)%cols)*(fw+6),yStart+math.floor((i-1)/cols)*39,fw,function() Filter(key) end,"secondary",34)
            filters[#filters+1]={button=button,key=key}
        end
        yStart=yStart+math.ceil(#choices/cols)*39+12
    end
    local cols=math.max(2,math.min(4,math.floor(width/170)))
    local cellW=math.floor((width-(cols-1)*GAP)/cols)
    local empty=U.Text(w,"No matching features.","muted",0,yStart,width); empty:Hide()
    local lastNews
    local function NewsSignature()
        local keys={}
        for _,page in ipairs(K.SidebarOrder()) do if D and D.Badge(page.key) then keys[#keys+1]=page.key end end
        return table.concat(keys,",")
    end
    Draw=function()
        for _,cell in pairs(tiles) do cell:Hide() end
        for _,header in pairs(headers) do header:Hide() end
        for _,item in pairs(details) do item.frame:Hide() end
        for _,filter in ipairs(filters) do
            filter.button:SetSelected((news and filter.key=="new") or (not news and group==(filter.key or nil)))
        end
        lastNews=news and NewsSignature() or nil
        if news and selected and not (D and D.Badge(selected.key)) then selected=nil end
        local y,found=yStart,0
        for _,category in ipairs(K.GROUPS) do
            if category.key~="home" and (not group or group==category.key) then
                local pages={}
                for _,page in ipairs(K.GroupPages(category.key)) do
                    if not page.failed and (not news or (D and D.Badge(page.key))) then pages[#pages+1]=page end
                end
                if #pages>0 then
                    if not initialGroup then
                        if not headers[category.key] then headers[category.key]=U.Section(w,category.label,0,y,width) end
                        local header=headers[category.key]
                        U.Place(header,w,0,y,width); header:Show(); y=y+31
                    end
                    for i,page in ipairs(pages) do
                        local x,cy=((i-1)%cols)*(cellW+GAP),y+math.floor((i-1)/cols)*144
                        if not tiles[page.key] then
                            local chosen=page
                            tiles[page.key]=FeatureTile(w,x,cy,cellW,page,selected==page,function()
                                U.Go(chosen.key)
                            end)
                        end
                        local cell=tiles[page.key]; U.Place(cell,w,x,cy,cellW,130); cell:SetSelected(selected==page); cell:Show()
                    end
                    y=y+math.ceil(#pages/cols)*144+GAP; found=found+#pages
                    if selected and selected.group==category.key then
                        if not details[selected.key] then
                            local frame,height=FeatureDetail(w,width,y,selected)
                            details[selected.key]={frame=frame,height=height}
                        end
                        local item=details[selected.key]; U.Place(item.frame,w,0,y,width,245); item.frame:Show(); y=y+item.height
                    end
                end
            end
        end
        empty:SetShown(found==0)
        if found==0 then y=y+38 end
        w:SetHeight(y+30)
    end
    w.review=w.review or {}
    w.review.selected=function() selected=K.pages.healerWatch or K.pages.globalAppearance; group=selected and selected.group or nil; news=false; Draw() end
    w.review.combat=function() group="combat"; news=false; selected=nil; Draw() end
    w.review.new=function() group=nil; news=true; selected=nil; Draw() end
    U.OnRefresh(w,function() if news and lastNews~=NewsSignature() then Draw() end end)
    Draw()
end

S.Register("explore", function(w) DrawDirectory(w) end)
for _, category in ipairs(K.GROUPS) do
    local key = category.key
    S.Register("category:"..key, function(w) DrawDirectory(w, key) end)
end

S.Register("whatsNew", function(w)
    local width = w.width
    U.Text(w, "What's New in "..(D and D.RELEASE or "2.5"), "title", 0, 0, width-190)
    local mark = U.Button(w, "Mark all as seen", width-170, 0, 170, function()
        if not S.reviewPrivacy and D then D.MarkAll(); w:Refresh() end
    end, "secondary", 32)
    local statuses, marks = {}, {}
    local entries = D and D.Entries() or {}
    local unread = U.Text(w, "", "muted", 0, 40, width)
    local y, rowW = 75, math.floor((width-GAP)/2)
    local ordered = {}
    for _, entry in ipairs(entries) do if entry.page == "healerWatch" then ordered[#ordered+1]=entry end end
    for _, entry in ipairs(entries) do if entry.page ~= "healerWatch" then ordered[#ordered+1]=entry end end
    local col=0
    for i, entry in ipairs(ordered) do
        local featured = entry.page == "healerWatch"
        local cardW, cardH = featured and width or rowW, featured and 255 or 152
        local x = featured and 0 or col*(rowW+GAP)
        local card = U.Panel(w,x,y,cardW,cardH)
        local artW = featured and math.floor(cardW*.40) or 150
        local art=Art(card,entry.art or "settingsCustomize", 4,4,artW,cardH-8)
        art:SetVertexColor(.65,.65,.65)
        if featured then
            local holder=CreateFrame("Frame",nil,card)
            U.Place(holder,card,12,15,artW-16,cardH-30)
            if not U.FeaturePreview(holder,entry.page,artW-16,cardH-30) then
                U.Icon(holder,entry.icon,math.floor((artW-112)/2),60,96)
            end
        elseif entry.art == nil then
            U.Icon(card,entry.icon,36,40,82):SetDrawLayer("ARTWORK",2)
        end
        local textX=artW+24
        U.Text(card,entry.title,featured and "title" or "heading",textX,15,cardW-textX-40)
        U.Text(card,entry.description,"body",textX,featured and 62 or 45,cardW-textX-18)
        statuses[entry] = U.Text(card, "", "muted", textX, cardH-69, cardW-textX-18)
        local mark = S.ReleaseMark(w.ctx, card, 18)
        mark:SetPoint("TOPRIGHT", -10, -10)
        marks[entry] = mark
        U.Button(card,"View settings ›",textX,cardH-43,math.min(210,cardW-textX-15),function() U.Go(entry.page,entry.row) end,featured and "primary" or "secondary",32)
        if featured then y=y+cardH+GAP
        else
            col=(col+1)%2
            if col==0 or i==#ordered then y=y+cardH+GAP end
        end
    end
    local function Refresh()
        local count = D and D.UnreadCount() or 0
        mark:SetEnabled(not S.reviewPrivacy and count > 0)
        unread:SetText(count.." unread release changes")
        for entry, label in pairs(statuses) do
            local seen = D.IsSeen(entry.id)
            label:SetText(entry.kind.." · "..(seen and "Seen" or "Unread"))
            marks[entry]:Set(not seen and entry.kind or nil, entry.description)
        end
    end
    U.OnRefresh(w, Refresh)
    Refresh()
    w:SetHeight(y+14)
end)
