-- Discovery and directory pages for the Settings Center. Page identities,
-- current status and release information come from the existing registry.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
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
    if S.reviewPrivacy then return "Profile name hidden in captures" end
    return (name:gsub("[%c]", "?"):gsub("|", "||"))
end

local HERO_H = 224
local function Editorial(parent, x, y, width, title, description, artKey, click)
    local card = S.CardFrame(parent, x, y, width, HERO_H, click)
    R.Icons.Apply(card.art, artKey)
    S.CoverArt(card.art, width - 2, HERO_H - 2); card.art:Show()
    U.IllustratedShade(card, 1, 1, width - 2, 100, "VERTICAL", .72, true):SetDrawLayer("BACKGROUND", 3)
    local heading = U.Text(card, title, "title", 18, 17, width-56)
    heading:SetShadowColor(0,0,0,1); heading:SetShadowOffset(1,-1)
    local caption = U.Text(card, description, "body", 18, 191, width-48)
    caption:SetShadowColor(0,0,0,1); caption:SetShadowOffset(1,-1)
    U.Text(card, "›", "heading", width-28, 188, 18)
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
        themeLabel:SetText("Active profile · " .. (appearance and next(appearance.Overrides()) and "Quiet Forged, customized" or "Quiet Forged"))
    end
    U.OnRefresh(w, RefreshBanner)
    RefreshBanner()
    U.Button(header, "Manage profiles ›", width-174, 13, 160, function() U.Go("profiles") end, "secondary", 36)

    local cardW = math.floor((width-GAP*2)/3)
    Editorial(w, 0, 137, cardW, "Customize\ninterface", "Layout, elements, and style", "settingsCustomize", function() U.Go("category:interface") end)
    Editorial(w, cardW+GAP, 137, cardW, "Explore\nfeatures", "Browse and set up features", "settingsExplore", function() U.Go("explore") end)
    local _, newsCaption = Editorial(w, (cardW+GAP)*2, 137, cardW, "What's New", "", "settingsWhatsNew", function() U.Go("whatsNew") end)
    local function RefreshNews()
        local unread = D and D.UnreadCount() or 0
        newsCaption:SetText(unread > 0 and (unread .. " unread changes") or "Recent additions and updates")
    end
    U.OnRefresh(w, RefreshNews)
    RefreshNews()

    -- "Customize interface" above is the one way in to customizing: below it is only what was last worked on.
    local divider = R.DesignComponents.Divider(w.ctx, w)
    U.Place(divider, w, 0, 382, width, 1)
    -- recent work on the left, the next useful step on the right
    local listW = math.floor((width-GAP)*.6)
    local sideW = width-listW-GAP
    U.Section(w, "Recently edited", 0, 400, listW)
    U.Section(w, "Next step", listW+GAP, 400, sideW)
    local rows = {}
    for i = 1, 3 do
        local row
        row = U.Card(w, 0, 436+(i-1)*66, listW, 56, function()
            U.Go(row.pageKey or "explore")
        end)
        -- a quieter rim than a feature card: these are a list of places, not a gallery
        for _, piece in ipairs(row.surfaceBorder or {}) do piece.art:SetAlpha(.6) end
        row.icon = U.Icon(row, "settingsDiscover", 16, 9, 36)
        row.nameText = U.Text(row, "", "controlLabel", 68, 7, listW-110)
        row.statusText = U.Text(row, "", "muted", 68, 29, listW-110)
        U.Text(row, "›", "heading", listW-28, 15, 18)
        rows[i] = row
    end
    local nextH = 178
    local nextCard = S.CardFrame(w, listW+GAP, 436, sideW, nextH)
    local function NextArt(key)
        local path = S.CardArt(key)
        if path then nextCard.art:SetTexture(path) else R.Icons.Apply(nextCard.art, "settingsCustomize") end
        -- this card is read from its picture's middle: the usual crop would keep only the dark foot
        local ratio = (sideW-2)/(nextH-2)
        if ratio >= 2 then nextCard.art:SetTexCoord(0, 1, .5-1/ratio, .5+1/ratio)
        else S.CoverArt(nextCard.art, sideW-2, nextH-2) end
        nextCard.art:Show()
    end
    -- the art fills the card and falls off in one sweep behind the words, with no seam
    U.IllustratedShade(nextCard, 1, 1, sideW-2, nextH-2, "HORIZONTAL", .93):SetDrawLayer("BACKGROUND", 3)
    -- and a second, local one under the words only, so bright art never competes with them
    U.IllustratedShade(nextCard, 1, 1, math.floor(sideW*.7), nextH-2, "HORIZONTAL", .72):SetDrawLayer("BACKGROUND", 4)
    local nextTitle = U.Text(nextCard, "", "sectionTitle", 20, 24, sideW-40)
    local nextText = U.Text(nextCard, "", "body", 20, 56, math.floor(sideW*.62))
    for _, words in ipairs({ nextTitle, nextText }) do words:SetShadowColor(0,0,0,1); words:SetShadowOffset(1,-1) end
    local target
    local nextButton = U.Button(nextCard, "Open", 20, nextH-52, 200, function() if target then U.Go(target) end end, "primary", 34)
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
        -- only real activity suggests a step: the feature last worked on, otherwise the look of the interface
        local last = recent[1] and recent[1].page
        target = last and last.key or "globalAppearance"
        NextArt(target)
        nextTitle:SetText(last and "Continue your setup" or "Make it yours")
        nextText:SetText(last and ("Pick up where you left off in " .. last.name .. ".") or "Choose a finish, colors and fonts for TwichUI.")
        nextButton:SetLabel(last and "Continue" or "Global appearance")
    end
    U.OnRefresh(w, RefreshRecent)
    RefreshRecent()
    w:SetHeight(654)   -- three rows end at 624; the utility below them keeps its own breathing room
    -- general settings stay reachable as a quiet utility under the recent work
    U.AppendDetails(w,{detailLabel="General settings & help",detailWidth=260,fallback=false})
end)

local function GroupLabel(key)
    if key == "alerts" then return "Alerts" end   -- the sidebar's word
    for _, group in ipairs(K.GROUPS) do if group.key == key then return group.label end end
    return key
end

-- The unseen-change mark in a card's top corner, with what changed in its tooltip.
local function CardMark(ctx, cell, page)
    local mark = S.ReleaseMark(ctx, cell, 18)
    mark:SetPoint("TOPRIGHT", -8, -8)
    local disc = mark:CreateTexture(nil, "BACKGROUND")
    disc:SetPoint("TOPLEFT", -4, 4); disc:SetPoint("BOTTOMRIGHT", 4, -4)
    S.Fill(ctx, disc, "panelBackground", .9)
    local function Refresh()
        local badge = D and D.Badge(page.key)
        mark:Set(badge, badge and D.Summary(page.key))
    end
    cell.RefreshMark = Refresh
    U.OnRefresh(cell, Refresh); Refresh()
end

-- The pages a category leads with, drawn larger.
local FEATURED={adventure=1,adventureTracker=2}
local FOUR_MIN=250   -- the narrowest card that still holds the longest title and its art

local function FeatureTile(parent, x, y, width, height, page, selected, click)
    local cell=S.FeatureCard(parent,x,y,width,height,page,PageStatus,click)
    cell:SetSelected(selected)
    CardMark(parent.ctx,cell,page)
    return cell
end

local function DrawDirectory(w, initialGroup)
    local width=w.width
    local selected,group,news=nil,initialGroup,false
    local tiles,headers={},{}
    local title=initialGroup and GroupLabel(initialGroup) or "Explore TwichUI"
    U.Text(w,title,"title",0,0,width)
    local yStart=42
    local Draw
    -- One row of filters: what to show on the left, which workspace on the right.
    local show,pick
    if not initialGroup then
        local options={{value="all",label="All categories"}}
        for _,category in ipairs(K.GROUPS) do if category.key~="home" then options[#options+1]={value=category.key,label=category.label} end end
        show=C.Segmented(w.ctx,w,300,{{value="all",label="All features"},{value="new",label="New & updated"}},"all",
            function(value) news=value=="new"; selected=nil; Draw(); if S.ScrollToTop then S.ScrollToTop() end end)
        U.Place(show,w,0,yStart)
        pick=C.Dropdown(w.ctx,w,220,options,"all",function(value)
            group=value~="all" and value or nil; selected=nil; Draw(); if S.ScrollToTop then S.ScrollToTop() end
        end,{maxRows=12})
        U.Place(pick,w,width-220,yStart,220,32)
        yStart=yStart+46
    end
    local cols=width>=900 and 3 or width>=560 and 2 or 1
    -- One category that would scroll at three across takes four, when the pane is wide enough for full titles and art
    -- and four across really does fit; otherwise it keeps three and scrolls.
    if initialGroup and cols==3 and (width-3*GAP)/4>=FOUR_MIN and S.DirectoryHeight then
        local lead,rest=0,0
        for _,page in ipairs(K.GroupPages(initialGroup)) do
            if not page.failed then if FEATURED[page.key] then lead=lead+1 else rest=rest+1 end end
        end
        local function Tall(across)
            local featured=math.floor(math.floor((width-GAP)/2)/2.7)
            return yStart+math.ceil(lead/2)*(featured+GAP)
                +math.ceil(rest/across)*(math.floor(math.floor((width-(across-1)*GAP)/across)/2.2)+GAP)
        end
        if Tall(3)>S.DirectoryHeight() and Tall(4)<=S.DirectoryHeight() then cols=4 end
    end
    local cellW=math.floor((width-(cols-1)*GAP)/cols)
    local cellH=math.floor(cellW/2.2)
    local featuredW=cols>1 and math.floor((width-GAP)/2) or width
    local featuredH=math.floor(featuredW/2.7)
    local empty=U.Text(w,"You're caught up. New and updated features appear here after an update.","muted",0,yStart,width); empty:Hide()
    local lastNews
    local emptyIcon=U.Icon(w,"settingsDiscover",math.floor(width/2)-24,yStart+40,48); emptyIcon:Hide()
    local emptyBrowse=U.Button(w,"Browse all features",math.floor(width/2)-100,yStart+134,200,function()
        news,group=false,nil; if show then show:SetValue("all") end; if pick then pick:SetValue("all") end; Draw()
    end,"primary",32); emptyBrowse:Hide()
    local function NewsSignature()
        local keys={}
        for _,page in ipairs(K.SidebarOrder()) do if D and D.Badge(page.key) then keys[#keys+1]=page.key end end
        return table.concat(keys,",")
    end
    Draw=function()
        for _,cell in pairs(tiles) do cell:Hide() end
        for _,header in pairs(headers) do header:Hide() end
        if show then show:SetValue(news and "new" or "all"); pick:SetValue(group or "all") end
        lastNews=news and NewsSignature() or nil
        if news and selected and not (D and D.Badge(selected.key)) then selected=nil end
        local y,found=yStart,0
        local function Cell(page,x,cy,cw,ch)
            if not tiles[page.key] then
                local chosen=page
                tiles[page.key]=FeatureTile(w,x,cy,cw,ch,page,selected==page,function()
                    U.Go(chosen.key)
                end)
            end
            local cell=tiles[page.key]; U.Place(cell,w,x,cy,cw,ch); cell:SetSelected(selected==page); cell:Show()
            cell.RefreshMark()
        end
        if news then
            local pages={}
            for _,category in ipairs(K.GROUPS) do
                if category.key~="home" and (not group or group==category.key) then
                    for _,page in ipairs(K.GroupPages(category.key)) do
                        if not page.failed and D and D.Badge(page.key) then pages[#pages+1]=page end
                    end
                end
            end
            for i,page in ipairs(pages) do
                Cell(page,((i-1)%cols)*(cellW+GAP),y+math.floor((i-1)/cols)*(cellH+GAP),cellW,cellH)
            end
            y=y+math.ceil(#pages/cols)*(cellH+GAP); found=#pages
        else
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
                    local lead,rest={},{}
                    for _,page in ipairs(pages) do
                        if FEATURED[page.key] then lead[#lead+1]=page else rest[#rest+1]=page end
                    end
                    table.sort(lead,function(a,b) return (FEATURED[a.key] or 9)<(FEATURED[b.key] or 9) end)
                    local per=math.min(cols,2)
                    for i,page in ipairs(lead) do
                        local cw=#lead==1 and width or featuredW
                        Cell(page,((i-1)%per)*(featuredW+GAP),y+math.floor((i-1)/per)*(featuredH+GAP),cw,featuredH)
                    end
                    if #lead>0 then y=y+math.ceil(#lead/per)*(featuredH+GAP) end
                    for i,page in ipairs(rest) do
                        Cell(page,((i-1)%cols)*(cellW+GAP),y+math.floor((i-1)/cols)*(cellH+GAP),cellW,cellH)
                    end
                    y=y+math.ceil(#rest/cols)*(cellH+GAP)+GAP; found=found+#pages
                end
            end
        end
        end
        empty:SetShown(found==0)
        empty:ClearAllPoints(); U.Place(empty,w,0,yStart+104,width); empty:SetJustifyH("CENTER")
        emptyIcon:SetShown(found==0); emptyBrowse:SetShown(found==0 and news)
        if found==0 then y=y+190 end
        w:SetHeight(y+30)
    end
    w.review=w.review or {}
    w.review.selected=function() selected=K.pages.healerWatch or K.pages.globalAppearance; group=selected and selected.group or nil; news=false; Draw() end
    w.review.combat=function() group="combat"; news=false; selected=nil; Draw() end
    w.review.new=function() if D then D.reviewSample=S.reviewPrivacy==true end; group=nil; news=true; selected=nil; Draw() end
    w:HookScript("OnHide",function() if D then D.reviewSample=nil end end)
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
    local col=0
    for i, entry in ipairs(entries) do   -- newest first, and the newest leads
        local featured = i == 1
        local cardW, cardH = featured and width or rowW, featured and 255 or 152
        local x = featured and 0 or col*(rowW+GAP)
        local card = U.Panel(w,x,y,cardW,cardH)
        local artW = featured and math.floor(cardW*.40) or 150
        local own=S.CardArt(entry.page)
        local art=Art(card,entry.art or "settingsCustomize", 4,4,artW,cardH-8)
        if own then art:SetTexture(own); S.CoverArt(art,artW,cardH-8) end
        art:SetVertexColor(featured and 1 or .85,featured and 1 or .85,featured and 1 or .85)
        if own then
            -- the feature's own art says what it is; nothing is drawn over it
        elseif featured then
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
            if col==0 or i==#entries then y=y+cardH+GAP end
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
