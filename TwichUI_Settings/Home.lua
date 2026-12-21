-- Settings Center home and feature directory. The Kit registry remains the
-- authority for available pages, their categories, descriptors and deep links.
local R = TwichUI
local K, Wg, M, I = R.SettingsKit, R.SettingsWidgets, R.SettingsMaterial, R.Interact
local Q, C = R.QuietForged, R.DesignComponents
local Home = {}
R.SettingsHome = Home

local GAP, ROW_H, CARD_H, CHANGED_SHOWN = 14, 38, 96, 40
local FEATURED = {notifications=true, reminders=true, healerWatch=true, qol=true,
    magicInventory=true, auction=true, chronicle=true, adventure=true, navigation=true,
    fishing=true, workshop=true, skins=true, profiles=true, globalAppearance=true,
    classBars=true, troubleshooting=true}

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
            local ctx=Q.Context(b)
            for _,edge in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
                local t=C.Fill(ctx,b,"separator",.9,"ARTWORK");t:ClearAllPoints()
                if edge=="TOP" or edge=="BOTTOM" then
                    t:SetHeight(1);t:SetPoint(edge.."LEFT");t:SetPoint(edge.."RIGHT")
                else
                    t:SetWidth(1);t:SetPoint("TOP"..edge);t:SetPoint("BOTTOM"..edge)
                end
            end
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
    b.title = Text(b, "heading"); b.title:SetPoint("TOPLEFT", 14, -10)
    b.title:SetWordWrap(true)
    b.line = Text(b, "body"); b.line:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3); b.line:SetWordWrap(true)
    b.action = Text(b, "small"); b.action:SetPoint("BOTTOMLEFT", 14, 10)
    b.icon = Icon(b, nil, 44); b.icon:SetPoint("RIGHT", -14, 0)
    return b
end

local function FeatureRow(parent, page, width, env)
    local cell = Row(parent, width, ROW_H, function() env.Navigate(page.key) end)
    cell.page = page
    cell.icon = Icon(cell, page.def.icon, 22); cell.icon:SetPoint("LEFT", 6, 0)
    cell.name = Text(cell, "body"); cell.name:SetPoint("TOPLEFT", 36, -5); cell.name:SetText(page.nav)
    cell.name:SetWordWrap(false)
    cell.status = Text(cell, "small"); cell.status:SetPoint("TOPLEFT", cell.name, "BOTTOMLEFT", 0, -1); cell.status:SetWordWrap(false)
    cell.arrow = Text(cell, "body"); cell.arrow:SetPoint("RIGHT", -8, 0); cell.arrow:SetSize(16,22);cell.arrow:SetJustifyH("CENTER");cell.arrow:SetText("›")
    I.Tip(cell, page.name, page.def.overview and page.def.overview.tip or page.def.description)
    return cell
end

local function Plain(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function Recent()
    local qa = R.SettingsQuick
    local best, latest
    for key, record in pairs(qa and qa.Records() or {}) do
        local page = K.pages[key]
        if page and not page.parent and not page.failed and type(record) == "table" and type(record.t) == "number"
            and (not latest or record.t > latest or (record.t == latest and (page.def.order or 0) < (best.def.order or 0))) then
            best, latest = page, record.t
        end
    end
    return best
end

function Home.Build(parent, width, env)
    local hero = {views={}, shown="home", grid={}, groups={}, looks={}, changedRows={}, env=env, query="", changedPage=1}
    local frame = CreateFrame("Frame", nil, parent); frame:SetWidth(width); hero.frame = frame
    local function Mode(mode)
        hero.shown = mode; hero.changedPage = 1; hero.query = ""
        if hero.find:GetText() ~= "" then hero.find:SetText("") else env.Relayout() end
    end
    hero.recent = Card(frame, width, function()
        if hero.recent.page then env.Navigate(hero.recent.page.key) else Mode("explore") end
    end)
    hero.layout = Card(frame, width, function()
        if R.LayoutsLauncher then K.CloseOptions(); R.LayoutsLauncher.OpenWizard() end
    end)
    hero.layout.title:SetText("Interface layout")
    hero.layout.line:SetText("Set up your interface for this screen.")
    hero.layout.action:SetText("Open layout setup  ›")
    if R.Icons then R.Icons.Apply(hero.layout.icon, "appearance", 44); hero.layout.icon:Show() end
    for i, spec in ipairs({{"explore","Explore features"},{"appearance","Appearance"},{"changed","Changed settings"}}) do
        local key, title = spec[1], spec[2]
        local button = Button(frame, title, 140, function() Mode(key) end)
        button.index = i; hero.views[key] = button
    end
    hero.heading = Text(frame, "heading")
    hero.help = Text(frame, "small"); hero.help:SetWordWrap(true)
    hero.find = Wg.EditBox(frame, 210, 28)
    M.SearchDecoration(hero.find, "Find a setting or feature…")
    if Q then Q.Input(hero.find) end
    hero.find:SetScript("OnTextChanged", function(self)
        hero.query = self:GetText():lower():gsub("^%s+", ""):gsub("%s+$", "")
        hero.changedPage = 1; env.Relayout()
    end)
    hero.find:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    hero.all = Button(frame, "All features", 170, function() Mode(hero.shown == "home" and "explore" or "home") end)
    local directory=K.SidebarOrder()
    for _, group in ipairs(K.GROUPS) do
        if group.key ~= "home" then
            local section = {key=group.key, heading=Text(frame, "heading"), rows={}}
            section.heading:SetText(group.label or group.key)
            hero.groups[#hero.groups+1] = section
            for _, page in ipairs(directory) do
                if page.group == group.key then
                    local cell = FeatureRow(frame, page, width, env)
                    hero.grid[#hero.grid+1] = cell; section.rows[#section.rows+1] = cell
                end
            end
        end
    end
    for _, page in ipairs(K.NavOrder()) do
        if page.group == "appearance" or page.nav == "Appearance" or page.key == "targetArt" or page.key == "classPortrait" then
            local row = FeatureRow(frame, page, width, env)
            if page.parent then row.name:SetText(K.Root(page.key).name .. "  ›  " .. K.TabLabel(page)) end
            row.status:SetText("Edit appearance")
            hero.looks[#hero.looks+1] = row
        end
    end
    hero.empty = Text(frame, "small"); hero.more = Text(frame, "meta")
    hero.previous = Button(frame, "Previous", 90, function() hero.changedPage = math.max(1, hero.changedPage-1); env.Relayout() end)
    hero.next = Button(frame, "Next", 90, function() hero.changedPage = hero.changedPage+1; env.Relayout() end)
    setmetatable(hero, {__index=Home}); return hero
end

local function FitCell(cell, width)
    cell:SetWidth(width); cell.name:SetWidth(width-60); cell.status:SetWidth(width-60)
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
    local browsing = self.shown == "home" or self.shown == "explore"
    local showCards = self.shown == "home" and self.query == ""
    local h = 0
    self.recent:SetShown(showCards); self.layout:SetShown(showCards and R.LayoutsLauncher ~= nil)
    if showCards then
        local recent = Recent()
        self.recent.page = recent
        self.recent.title:SetText("Continue customizing")
        self.recent.line:SetText(recent and recent.nav or "Choose a feature to customize.")
        self.recent.action:SetText(recent and "Open editor  ›" or "Explore features  ›")
        if recent and recent.def.icon and R.Icons then R.Icons.Apply(self.recent.icon, recent.def.icon, 44); self.recent.icon:Show() else self.recent.icon:Hide() end
        local cardWidth = R.LayoutsLauncher and math.floor((width-GAP)/2) or width
        for i, card in ipairs({self.recent,self.layout}) do
            card:SetWidth(cardWidth); card:ClearAllPoints(); card:SetPoint("TOPLEFT", (i-1)*(cardWidth+GAP), 0)
            card.title:SetWidth(cardWidth-80); card.line:SetWidth(cardWidth-80)
        end
        h = CARD_H+GAP
    end
    local tabWidth = math.floor((width-12)/3)
    for key, button in pairs(self.views) do
        button:SetWidth(tabWidth); button:ClearAllPoints(); button:SetPoint("TOPLEFT", (button.index-1)*(tabWidth+6), -h)
        if button.SetSelected then button:SetSelected(key==self.shown) end
    end
    h = h+42
    local heading = self.shown=="changed" and "Changed settings" or self.shown=="appearance" and "Adjust appearance" or "Explore features"
    self.heading:SetText(heading); self.heading:ClearAllPoints(); self.heading:SetPoint("TOPLEFT", 0, -h)
    self.find:ClearAllPoints(); self.find:SetPoint("TOPRIGHT", 0, -h+2); self.find:SetWidth(math.min(220, math.floor(width*.38)))
    self.find:SetShown(self.shown~="appearance")
    h = h+36
    self.help:SetShown(self.shown=="changed")
    if self.shown=="changed" then
        self.help:SetWidth(width); self.help:SetText("Current values compared with their defaults. Select a setting to edit it.")
        self.help:ClearAllPoints(); self.help:SetPoint("TOPLEFT",0,-h); h=h+self.help:GetStringHeight()+10
    end

    -- Fit complete categories into the shorter column. The single-column
    -- fallback preserves the same registry order at narrow window widths.
    local cols = width >= 580 and 2 or 1
    local colWidth = math.floor((width-(cols-1)*GAP)/cols)
    local bottoms = {h,h}
    local shown = 0
    for _, group in ipairs(self.groups) do
        local rows = {}
        for _, cell in ipairs(group.rows) do
            local match = self.query=="" or (cell.page.name.." "..(cell.page.def.keywords or "")):lower():find(self.query,1,true)
            local visible = browsing and match and (self.shown=="explore" or self.query~="" or FEATURED[cell.page.key])
            cell:SetShown(visible and true or false)
            if visible then rows[#rows+1]=cell end
        end
        group.heading:SetShown(#rows>0)
        if #rows>0 then
            local col = cols==2 and bottoms[2]<bottoms[1] and 2 or 1
            local x, top = (col-1)*(colWidth+GAP),bottoms[col]
            group.heading:ClearAllPoints(); group.heading:SetPoint("TOPLEFT",x,-top)
            top=top+28
            for _, cell in ipairs(rows) do
                FitCell(cell,colWidth); cell:ClearAllPoints(); cell:SetPoint("TOPLEFT",x,-top)
                local status=cell.page.def.overview and cell.page.def.overview.status
                local ok,value=true,nil; if status then ok,value=pcall(status) end
                cell.status:SetText(ok and type(value)=="string" and value or "")
                top=top+ROW_H; shown=shown+1
            end
            bottoms[col]=top+GAP
        end
    end
    h=math.max(bottoms[1],bottoms[2])
    self.all:SetShown(browsing)
    if browsing then
        SetLabel(self.all,self.shown=="home" and "All features" or "Back to Home")
        self.all:ClearAllPoints();self.all:SetPoint("TOPLEFT",0,-h); h=h+42
    end
    for _, row in ipairs(self.looks) do
        row:SetShown(self.shown=="appearance")
        if self.shown=="appearance" then FitCell(row,width);row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-h);h=h+ROW_H end
    end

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
    local empty=(browsing and shown==0) or (self.shown=="changed" and #matches==0)
    self.empty:SetShown(empty)
    if empty then
        self.empty:SetText(self.shown=="changed" and "No changed settings match." or "No features match your search.")
        self.empty:SetWidth(width);self.empty:ClearAllPoints();self.empty:SetPoint("TOPLEFT",0,-h);h=h+24
    end
    frame:SetHeight(h);return h
end
