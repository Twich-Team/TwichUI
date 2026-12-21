-- Settings Center home and feature directory. The Kit registry remains the
-- authority for available pages, their categories, descriptors and deep links.
local R = TwichUI
local D = R.SettingsDiscovery
local K, Wg, M, I = R.SettingsKit, R.SettingsWidgets, R.SettingsMaterial, R.Interact
local Q, C = R.QuietForged, R.DesignComponents
local Home = {}
R.SettingsHome = Home

local GAP, ROW_H, CARD_H, CHANGED_SHOWN = 16, 42, 108, 40

local function Text(parent, kind)
    if Q and C then
        local roles = {heading="sectionTitle", body="body", small="supporting", meta="supporting"}
        return C.Text(Q.Context(parent), parent, roles[kind] or "body", "", kind == "heading" and "accentText" or nil)
    end
    return Wg.Text(parent, kind)
end

local function Icon(parent, id, size)
    local t = parent:CreateTexture(nil, "ARTWORK", nil, 2)
    t:SetSize(size, size)
    if R.Icons and id then R.Icons.Apply(t, id, size) else t:Hide() end
    return t
end

local function Button(parent, label, width, click)
    if Q and C then return C.Button(Q.Context(parent), parent, label, width, "secondary", click, 28) end
    return Wg.Button(parent, label, width, "secondary", click)
end

local function SetLabel(button, text)
    if button.SetLabel then button:SetLabel(text) elseif button.text then button.text:SetText(text) else button:SetText(text) end
end

local function Row(parent, width, height, click, card)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, height)
    if Q and C then
        if card then
            Q.Panel(b)
            R.SettingsDesign.Outline(b)
        end
        b.selection = Q.Row(b, {variant="navigation"})
        if not card then
            local line = C.Fill(Q.Context(b), b, "separator", .25, "ARTWORK")
            line:ClearAllPoints(); line:SetPoint("BOTTOMLEFT", 3, 0); line:SetPoint("BOTTOMRIGHT", -3, 0); line:SetHeight(1)
        end
        b:SetScript("OnClick", function(self) if R.UIFeedback then R.UIFeedback.Play("select") end; click(self) end)
    else
        if card then M.PanelFace(b, "card") end
        M.MaterialHover(b)
        b:SetScript("OnClick", click)
    end
    return b
end

local function Card(parent, width, click)
    local b = Row(parent, width, CARD_H, click, true)
    b.title = Text(b, "heading"); b.title:SetPoint("TOPLEFT", 16, -12)
    b.title:SetWordWrap(true)
    b.line = Text(b, "body"); b.line:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3); b.line:SetWordWrap(true)
    b.action = Text(b, "small"); b.action:SetPoint("BOTTOMLEFT", 16, 12)
    b.icon = Icon(b, nil, 44); b.icon:SetPoint("RIGHT", -14, 0)
    return b
end

local function FeatureRow(parent, page, width, select)
    local cell = Row(parent, width, 140, function() select(page) end, true)
    cell.page = page
    cell.icon = Icon(cell, page.def.icon, 64); cell.icon:SetPoint("TOP",0,-6)
    cell.name = Text(cell, "heading"); cell.name:SetPoint("TOPLEFT", 10, -73); cell.name:SetText(page.nav)
    cell.name:SetWordWrap(true);cell.name:SetHeight(40)
    cell.status = Text(cell, "small"); cell.status:SetPoint("BOTTOMLEFT", 10, 8); cell.status:SetWordWrap(false)
    cell.arrow = Text(cell, "body"); cell.arrow:SetPoint("BOTTOMRIGHT", -7, 8); cell.arrow:SetText("›")
    I.Tip(cell, page.name, page.def.overview and page.def.overview.tip or page.def.description)
    return cell
end

local function Plain(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function Recent()
    local qa = R.SettingsQuick
    local recent = {}
    for key, record in pairs(qa and qa.Records() or {}) do
        local page = K.pages[key]
        if page and not page.parent and not page.failed and qa.Eligible(page) and type(record) == "table"
            and type(record.t) == "number" and record.t == record.t then
            recent[#recent+1]={page=page,at=record.t}
        end
    end
    table.sort(recent,function(a,b)
        return a.at>b.at or (a.at==b.at and a.page.key<b.page.key)
    end)
    return recent
end

function Home.Build(parent, width, env, mode)
    mode = type(mode) == "string" and mode or "home"
    local hero = {views={}, shown=mode, mode=mode, grid={}, groups={}, changedRows={}, env=env, query="", changedPage=1}
    local frame = CreateFrame("Frame", nil, parent); frame:SetWidth(width); hero.frame = frame
    local function Mode(mode)
        if mode == "explore" or mode == "whatsNew" then env.Navigate(mode); return end
        if mode == "appearance" then env.Navigate("globalAppearance"); return end
        hero.shown = hero.shown == mode and "home" or mode; hero.changedPage = 1; hero.query = ""
        if hero.find:GetText() ~= "" then hero.find:SetText("") else env.Relayout() end
    end
    hero.recentHeading=Text(frame,"heading");hero.recentHeading:SetText("Recently edited")
    hero.nextHeading=Text(frame,"heading");hero.nextHeading:SetText("Continue customizing");hero.nextHeading:Hide()
    hero.recentRows={}
    if mode=="home" then
        for i=1,3 do
            local row=Row(frame,width,ROW_H,function(self) env.Navigate(self.page and self.page.key or "explore") end)
            row.icon=Icon(row,nil,24);row.icon:SetPoint("LEFT",8,0)
            row.name=Text(row,"body");row.name:SetPoint("LEFT",42,0);row.name:SetWordWrap(false)
            row.chevron=Text(row,"body");row.chevron:SetPoint("RIGHT",-8,0);row.chevron:SetText("›")
            hero.recentRows[i]=row
        end
    end
    hero.layout = Card(frame, width, function()
        if K.OpenLayoutSetup then K.OpenLayoutSetup() end
    end)
    hero.layout.title:SetText("Interface layout")
    hero.layout.line:SetText("Set up your interface for this screen.")
    hero.layout.action:SetText("Open layout setup  ›")
    if R.Icons then R.Icons.Apply(hero.layout.icon, "settingsLayout", 44); hero.layout.icon:Show() end
    hero.views.changed = Button(frame,"Changed settings",160,function() Mode("changed") end)
    hero.views.utilities = Button(frame,"General & help",160,function() hero.utilities=not hero.utilities;env.Relayout() end)
    hero.heading = Text(frame, "heading")
    hero.help = Text(frame, "small"); hero.help:SetWordWrap(true)
    hero.find = Wg.EditBox(frame, 210, 28)
    M.SearchDecoration(hero.find, mode=="explore" and "Find a feature…" or "Find a changed setting…")
    if Q then Q.Input(hero.find) end
    hero.find:SetScript("OnTextChanged", function(self)
        hero.query = self:GetText():lower():gsub("^%s+", ""):gsub("%s+$", "")
        hero.changedPage = 1; hero.selected=nil; env.Relayout()
    end)
    hero.find:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    hero.all = Button(frame, "Back to Home", 170, function() env.Navigate("overview") end)
    local directory=K.SidebarOrder()
    if mode=="explore" then
        hero.inspector=Card(frame,width,function() if hero.selected then env.Navigate(hero.selected.key) end end)
        hero.inspector.icon:ClearAllPoints();hero.inspector.icon:SetPoint("LEFT",12,0);hero.inspector.icon:SetSize(64,64)
        hero.inspector.title:ClearAllPoints();hero.inspector.title:SetPoint("TOPLEFT",88,-10);hero.inspector:SetHeight(108)
        hero.inspector.action:ClearAllPoints();hero.inspector.action:SetPoint("BOTTOMLEFT",88,10)
        local function Select(page) hero.selected=page;env.Relayout();if env.Reveal then env.Reveal(hero.inspector) end end
        hero.Select=Select
    end
    hero.filter="all";hero.filters={}
    local function Filter(key,label)
        local button=Button(frame,label,160,function() hero.filter=key;hero.selected=nil;env.Relayout() end)
        hero.filters[#hero.filters+1]={key=key,button=button}
    end
    if mode=="explore" then Filter("all","All features"); Filter("new","New & updated") end
    for _, group in ipairs(K.GROUPS) do
        if mode == "explore" and group.key ~= "home" then
            local section = {key=group.key, heading=Text(frame, "heading"), rows={}}
            section.heading:SetText(group.label or group.key)
            hero.groups[#hero.groups+1] = section
            for _, page in ipairs(directory) do
                if page.group == group.key and not page.failed then
                    local cell = FeatureRow(frame, page, width, hero.Select)
                    hero.grid[#hero.grid+1] = cell; section.rows[#section.rows+1] = cell
                end
            end
            if #section.rows>0 then Filter(group.key,group.label) end
        end
    end
    hero.empty = Text(frame, "small"); hero.more = Text(frame, "meta")
    hero.previous = Button(frame, "Previous", 90, function() hero.changedPage = math.max(1, hero.changedPage-1); env.Relayout() end)
    hero.next = Button(frame, "Next", 90, function() hero.changedPage = hero.changedPage+1; env.Relayout() end)
    hero.profile = Card(frame,width,function() env.Navigate("profiles") end)
    hero.profile.title:SetText("Active profile"); hero.profile.action:SetText("Manage profiles  ›")
    if R.Icons then R.Icons.Apply(hero.profile.icon,"profiles",44);hero.profile.icon:Show() end
    hero.editorial={}
    if mode=="home" then
        for _, spec in ipairs({{"appearance","Customize","settingsCustomize"},{"explore","Explore TwichUI","settingsExplore"},{"whatsNew","What's New","settingsWhatsNew"}}) do
            local card=Row(frame,width,155,function() Mode(spec[1]) end,true)
            card.art=card:CreateTexture(nil,"ARTWORK")
            card.art:SetPoint("TOPLEFT",8,-8);card.art:SetPoint("TOPRIGHT",-8,-8)
            R.Icons.Apply(card.art,spec[3])
            card.title=Text(card,"heading");card.title:SetText(spec[2])
            card.title:SetPoint("TOPLEFT",card.art,"BOTTOMLEFT",5,-8);card.title:SetWordWrap(true)
            if Q then Q.Font(card.title,"sectionTitle",22) end
            card.action=Text(card,"small");card.action:SetPoint("TOPLEFT",card.title,"BOTTOMLEFT",0,-3)
            card.action:SetText("Open  ›")
            hero.editorial[#hero.editorial+1]=card
        end
    end
    hero.newsRows={}
    hero.mark=Button(frame,"Mark all as seen",170,function()
        if R.SettingsUI and R.SettingsUI.ReviewPrivacy() then return end
        if D then D.MarkAll() end
        if env.RefreshDiscovery then env.RefreshDiscovery() end
        env.Relayout()
    end)
    if mode=="whatsNew" then
        for _,entry in ipairs(D and D.Entries() or {}) do
            local card=Card(frame,width,function() env.Navigate(entry.page,entry.row) end)
            card.entry=entry;card.title:SetText(entry.title);card.line:SetText(entry.description)
            card.icon:Hide()
            card.art=card:CreateTexture(nil,"ARTWORK");R.Icons.Apply(card.art,entry.art or entry.icon)
            card.art:SetPoint("TOPLEFT",6,-6);card.art:SetPoint("BOTTOMLEFT",6,6)
            card.title:ClearAllPoints();card.action:ClearAllPoints()
            hero.newsRows[#hero.newsRows+1]=card
        end
    end
    setmetatable(hero, {__index=Home}); return hero
end

local function FitCell(cell, width)
    cell:SetWidth(width); cell.name:SetWidth(width-18); cell.status:SetWidth(width-25)
end

local function ChangedRow(hero, i, width)
    local row = hero.changedRows[i]
    if row then return row end
    row = Row(hero.frame, width, ROW_H+6, function(self)
        if self.item then hero.env.Navigate(self.item.page.key, self.item.row.id) end
    end)
    row.label = Text(row, "body"); row.label:SetPoint("TOPLEFT", 8, -5); row.label:SetWordWrap(false)
    row.context = Text(row, "small"); row.context:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -2); row.context:SetWordWrap(false)
    row.now = Text(row, "body"); row.now:SetPoint("TOPRIGHT", -8, -5); row.now:SetJustifyH("RIGHT"); row.now:SetWordWrap(false)
    row.default = Text(row, "small"); row.default:SetPoint("TOPRIGHT", row.now, "BOTTOMRIGHT", 0, -2); row.default:SetJustifyH("RIGHT"); row.default:SetWordWrap(false)
    hero.changedRows[i] = row; return row
end

function Home:Resize(width)
    self.frame:SetWidth(width)
end

function Home:Layout(y)
    self.y = y
    local frame, width = self.frame, self.frame:GetWidth()
    frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", frame:GetParent(), "TOPLEFT", 0, -y)
    local h = 0
    local function Place(item,x,y,w)
        item:ClearAllPoints();item:SetPoint("TOPLEFT",x,-y)
        if w then item:SetWidth(w) end
    end
    local function FitCard(card,w)
        card.title:SetWidth(w-80);card.line:SetWidth(w-80)
    end
    local isHome=self.shown=="home"
    self.recentHeading:SetShown(isHome); for _,row in ipairs(self.recentRows) do row:Hide() end
    self.layout:SetShown(isHome and R.LayoutsLauncher~=nil)
    self.profile:SetHeight(66)
    self.profile:SetShown(isHome)
    for _,card in ipairs(self.editorial) do card:SetShown(isHome) end
    self.views.changed:Hide();self.views.utilities:Hide();self.nextHeading:Hide()
    if self.inspector then self.inspector:Hide() end
    self.heading:Hide();self.help:Hide();self.find:Hide();self.all:Hide()
    self.empty:Hide();self.more:Hide();self.previous:Hide();self.next:Hide();self.mark:Hide()
    for _,row in ipairs(self.changedRows) do row:Hide() end
    for _,group in ipairs(self.groups) do group.heading:Hide();for _,cell in ipairs(group.rows) do cell:Hide() end end
    if isHome then
        local profile=R.Profiles and R.Profiles.Current()
        local ui=R.SettingsUI
        if profile and ui and ui.ReviewLabel then profile=ui.ReviewLabel("profile",profile) end
        local w=width
        self.profile.title:SetText("Active profile  ·  "..(profile or "Unavailable"))
        local appearance=R.DesignTheme and R.DesignTheme.Appearance
        self.profile.line:SetText(appearance and next(appearance.Overrides()) and "Quiet Forged · Customized" or "Quiet Forged")
        self.profile.action:SetText("Manage ›");self.profile.action:ClearAllPoints();self.profile.action:SetPoint("RIGHT",self.profile.icon,"LEFT",-10,0)
        self.profile.action:Show()
        Place(self.profile,0,0,w);FitCard(self.profile,w);self.profile.title:SetWidth(w-160);self.profile.title:SetWordWrap(false);self.profile.line:SetWidth(w-160)
        h=58+GAP
        local cols=width>=600 and 3 or width>=360 and 2 or 1
        w=math.floor((width-(cols-1)*GAP)/cols)
        local artworkH=math.min(120,math.floor((w-10)/2))
        local height=artworkH+70
        local unread=D and D.UnreadCount() or 0
        self.editorial[3].action:SetText(unread>0 and (unread.." unread changes  ›") or "View release changes  ›")
        local customized=appearance and next(appearance.Overrides())
        self.editorial[1].action:SetText(customized and "Quiet Forged · Customized  ›" or "Quiet Forged theme  ›")
        self.editorial[2].action:SetText("Browse features  ›")
        for i,card in ipairs(self.editorial) do
            Place(card,((i-1)%cols)*(w+GAP),h+math.floor((i-1)/cols)*(height+GAP),w)
            card:SetHeight(height);card.art:SetHeight(artworkH)
            local fraction=2*artworkH/(w-16)
            if fraction<1 then card.art:SetTexCoord(0,1,(1-fraction)/2,(1+fraction)/2)
            else card.art:SetTexCoord(0,1,0,1) end
            card.title:SetWidth(w-24);card.action:SetWidth(w-24)
        end
        h=h+math.ceil(#self.editorial/cols)*(height+GAP)
        local side=R.LayoutsLauncher and width>=560
        local left=side and math.floor((width-GAP)*.56) or width
        Place(self.recentHeading,0,h,left);h=h+28
        local recent=Recent()
        local recentTop=h
        for i,row in ipairs(self.recentRows) do
            row.page=recent[i] and recent[i].page or nil
            if row.page or (i==1 and #recent==0) then
                row:Show();Place(row,0,h,left)
                row.name:SetWidth(left-68)
                row.name:SetText(row.page and row.page.nav or "Choose a feature to customize")
                R.Icons.Apply(row.icon,row.page and row.page.def.icon or "settingsDiscover",24);row.icon:Show()
                h=h+ROW_H
            end
        end
        if R.LayoutsLauncher then
            local pending=R.LayoutsLauncher.Pending and R.LayoutsLauncher.Pending()
            self.layout.line:SetText(pending and "A layout change is in progress." or "Set up your interface for this screen.")
            self.nextHeading:Show()
            if side then
                local right=width-left-GAP
                Place(self.nextHeading,left+GAP,recentTop-28,right)
                Place(self.layout,left+GAP,recentTop,right);FitCard(self.layout,right)
                h=math.max(h,recentTop+CARD_H)
            else
                Place(self.nextHeading,0,h+GAP,width);h=h+GAP+28
                Place(self.layout,0,h,width);FitCard(self.layout,width);h=h+CARD_H
            end
        end
        h=h+GAP
        self.views.changed:Show();Place(self.views.changed,0,h,160);SetLabel(self.views.changed,"Changed settings")
        self.views.utilities:Show();Place(self.views.utilities,174,h,160)
        SetLabel(self.views.utilities,self.utilities and "Hide general & help" or "General & help")
        h=h+42
        frame:SetHeight(h);return h
    elseif self.mode=="whatsNew" then
        self.heading:SetText("Version "..(D and D.RELEASE or "2.5"));self.heading:Show();Place(self.heading,0,0)
        self.help:SetText(("%d unread release changes"):format(D and D.UnreadCount() or 0));self.help:Show();Place(self.help,0,24)
        self.mark:Show();self.mark:SetEnabled(D and D.UnreadCount()>0 and not (R.SettingsUI and R.SettingsUI.ReviewPrivacy()));Place(self.mark,math.max(0,width-170),0,170);h=58
        for i,card in ipairs(self.newsRows) do
            local entry=card.entry
            local featured=i==1
            local cols=width>=720 and 2 or 1
            local w=featured and width or math.floor((width-(cols-1)*GAP)/cols)
            local height=featured and 164 or 132
            local artW=featured and math.floor(w*.42) or 112
            card.art:SetWidth(artW)
            if entry.art then
                local ratio=artW/(height-12)/2
                if ratio<1 then card.art:SetTexCoord((1-ratio)/2,(1+ratio)/2,0,1) else card.art:SetTexCoord(0,1,(1-1/ratio)/2,(1+1/ratio)/2) end
            else
                card.art:ClearAllPoints();card.art:SetSize(72,72);card.art:SetPoint("LEFT",10,0)
            end
            card.title:SetPoint("TOPLEFT",artW+18,-12);card.title:SetWidth(w-artW-28)
            card.line:SetWidth(w-artW-28);card.action:SetPoint("BOTTOMLEFT",artW+18,12)
            card.action:SetText(entry.kind..(D.IsSeen(entry.id) and " · Seen" or " · Unread").."   View ›")
            card:SetHeight(height)
            if featured then Place(card,0,h,w);h=h+height+GAP
            else
                local col=(i-2)%cols
                Place(card,col*(w+GAP),h,w)
                if col==cols-1 or i==#self.newsRows then h=h+height+GAP end
            end
        end
        self.all:Show();Place(self.all,0,h,170);h=h+42
        frame:SetHeight(h);return h
    elseif self.mode=="explore" then
        self.find:Show();Place(self.find,0,0,math.min(310,width));h=38
        local filterCols=math.max(1,math.floor((width+6)/160))
        local filterW=math.floor((width-(filterCols-1)*6)/filterCols)
        for i,filter in ipairs(self.filters) do
            Place(filter.button,((i-1)%filterCols)*(filterW+6),h+math.floor((i-1)/filterCols)*34,filterW)
            if filter.button.SetSelected then filter.button:SetSelected(self.filter==filter.key) end
        end
        h=h+math.ceil(#self.filters/filterCols)*34+10
        local cols=math.max(2,math.min(5,math.floor(width/165)))
        local w=math.floor((width-(cols-1)*GAP)/cols)
        local shown=0
        if self.selected then
            local page=self.selected
            self.inspector:Show();Place(self.inspector,0,h,width)
            self.inspector.title:SetWidth(width-108);self.inspector.title:SetText(page.name)
            self.inspector.line:SetWidth(width-108);self.inspector.line:SetText(page.def.description or "")
            self.inspector.action:SetText("Open settings   ›")
            R.Icons.Apply(self.inspector.icon,page.def.icon,64);self.inspector.icon:Show()
            h=h+self.inspector:GetHeight()+GAP
        end
        for _,group in ipairs(self.groups) do
            local matches={}
            for _,cell in ipairs(group.rows) do
                local page=cell.page
                local badge=D and D.Badge(page.key)
                local match=(self.filter=="all" or self.filter==group.key or (self.filter=="new" and badge))
                    and (self.query=="" or (page.name.." "..(page.def.keywords or "")):lower():find(self.query,1,true))
                if match then
                    cell:Show();matches[#matches+1]=cell
                    if cell.selection and cell.selection.SetSelected then cell.selection:SetSelected(self.selected==page) end
                    local getter=page.def.overview and page.def.overview.status
                    local ok,status=false,nil;if getter then ok,status=pcall(getter) end
                    cell.status:SetText((badge and badge.."  ·  " or "")..
                        (ok and type(status)=="string" and status~="" and status.."  ·  " or "").."Configure")
                end
            end
            if #matches>0 then
                group.heading:Show();Place(group.heading,0,h);h=h+26
                for i,cell in ipairs(matches) do
                    FitCell(cell,w);Place(cell,((i-1)%cols)*(w+GAP),h+math.floor((i-1)/cols)*148)
                end
                shown=shown+#matches;h=h+math.ceil(#matches/cols)*148+GAP
            end
        end
        if shown==0 then self.empty:SetText("No features match your search.");self.empty:Show();Place(self.empty,0,h,width);h=h+32 end
        self.all:Show();Place(self.all,0,h,170);h=h+42
        frame:SetHeight(h);return h
    end
    self.views.changed:Show();Place(self.views.changed,0,0,170);SetLabel(self.views.changed,"Back to Home")
    self.heading:SetText("Changed settings");self.heading:Show();Place(self.heading,0,42)
    self.find:Show();Place(self.find,math.max(0,width-220),0,math.min(220,math.floor(width*.38)))
    h=74
    self.help:SetWidth(width);self.help:Show()
    self.help:SetText("Current values compared with their defaults. Select a setting to edit it.")
    Place(self.help,0,h);h=h+self.help:GetStringHeight()+10

    local matches = {}
    if self.shown=="changed" then
        for _, item in ipairs(K.Changed()) do
            if self.query=="" or (item.setting.name.." "..item.page.name):lower():find(self.query,1,true) then matches[#matches+1]=item end
        end
        self.changedPage=math.min(self.changedPage,math.max(1,math.ceil(#matches/CHANGED_SHOWN)))
    end
    local offset=(self.changedPage-1)*CHANGED_SHOWN
    local n=math.max(0,math.min(#matches-offset,CHANGED_SHOWN))
    for i=1,n do
        local item=matches[offset+i]
        local row=ChangedRow(self,i,width);row.item=item;row:Show()
        row:SetWidth(width);row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-h)
        local valueWidth=math.min(240,math.floor(width*.40))
        row.label:SetWidth(width-valueWidth-26);row.context:SetWidth(width-valueWidth-26)
        row.now:SetWidth(valueWidth);row.default:SetWidth(valueWidth)
        row.label:SetText(Plain(item.setting.name))
        local section=item.row.section and item.row.section:GetName()
        row.context:SetText(item.page.name .. (section and "  ·  "..section or ""))
        row.now:SetText("Now: "..Plain(K.ValueText(item.setting)))
        row.default:SetText("Default: "..Plain(K.ValueText(item.setting,item.setting.default)))
        h=h+ROW_H+6
    end
    for i=n+1,#self.changedRows do self.changedRows[i]:Hide(); self.changedRows[i].item=nil end
    local paged=self.shown=="changed" and #matches>CHANGED_SHOWN
    self.previous:SetShown(paged);self.next:SetShown(paged);self.more:SetShown(paged)
    if paged then
        self.previous:SetEnabled(self.changedPage>1);self.next:SetEnabled(offset+n<#matches)
        self.previous:ClearAllPoints();self.previous:SetPoint("TOPLEFT",0,-h)
        self.next:ClearAllPoints();self.next:SetPoint("TOPRIGHT",0,-h)
        self.more:SetText(("%d–%d of %d"):format(offset+1,offset+n,#matches));self.more:ClearAllPoints();self.more:SetPoint("TOP",0,-h-5)
        h=h+40
    end
    local empty=(self.shown=="changed" and #matches==0)
    self.empty:SetShown(empty)
    if empty then
        self.empty:SetText(self.shown=="changed" and "No changed settings match." or "No features match your search.")
        self.empty:SetWidth(width);self.empty:ClearAllPoints();self.empty:SetPoint("TOPLEFT",0,-h);h=h+24
    end
    frame:SetHeight(h);return h
end
