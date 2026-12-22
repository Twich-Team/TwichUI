-- The Mage workspace uses the existing launcher, refreshments and selling controllers.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local function Shares(parent, width, w)
    local RF = R.Refreshments
    local editors, buttons = {}, {}
    local context = "party"
    local panel = U.Panel(parent, 0, 0, width, 442)
    U.Section(panel, "Items per person", 14, 12, width - 28)
    U.Text(panel, "Set the amount for each class, then keep your own reserve below.", "caption", 14, 42, width - 28)
    local function Refresh()
        for _, editor in ipairs(editors) do
            if not editor.box:HasFocus() then editor.box:SetText(tostring(editor.read())) end
        end
        for key, button in pairs(buttons) do button:SetSelected(key == context) end
        w.mageShareContext = context
    end
    local function Context(key)
        for _, editor in ipairs(editors) do if editor.box:HasFocus() then editor.box:ClearFocus() end end
        context = key
        Refresh()
        w:Refresh()
    end
    for i, key in ipairs({"party", "raid"}) do
        buttons[key] = U.Button(panel, key == "party" and "Party" or "Raid", 14 + (i - 1) * 114, 71, 106,
            function() Context(key) end)
    end
    local function Amount(owner, x, y, read, write, label)
        local function Valid(text) return RF.ValidAmount(tonumber(text)) end
        local b = C.Input(w.ctx, owner, 86, tostring(read()), nil, Valid)
        U.Place(b, owner, x, y)
        b:SetMaxLetters(3); b:SetNumeric(true)
        b:SetScript("OnEscapePressed", function(self)
            self:SetText(tostring(read())); self:ClearFocus()
        end)
        b:HookScript("OnEditFocusLost", function(self)
            local value = tonumber(self:GetText())
            if not S.reviewPrivacy and RF.ValidAmount(value) and value ~= read() then
                write(value); w:Refresh()
            end
            self:SetText(tostring(read()))
        end)
        C.Tooltip(w.ctx, b, {title = label, text = "Enter a whole number from 0 to " .. RF.MAX .. ". Enter to save; Escape to restore."})
        editors[#editors + 1] = {box = b, read = read}
        return b
    end
    local columns = {"water", "food"}
    local x1, x2 = width - 202, width - 100
    U.Text(panel, "Water", "controlLabel", x1, 112, 86)
    U.Text(panel, "Food", "controlLabel", x2, 112, 86)
    for i, class in ipairs(RF.CLASSES) do
        local y = 136 + (i - 1) * 33
        local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
        local label = U.Text(panel, name, "body", 20, y + 6, x1 - 30)
        local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if color then label:SetTextColor(color.r, color.g, color.b) end
        for col, kind in ipairs(columns) do
            Amount(panel, col == 1 and x1 or x2, y, function() return RF.Share(context, class, kind) end,
                function(value) RF.SetShare(context, class, kind, value) end, name .. " " .. kind)
        end
    end
    local reserve = U.Panel(parent, 0, 454, width, 93)
    U.Section(reserve, "Your reserve", 14, 12, width - 28)
    U.Text(reserve, "Keep for yourself", "body", 20, 53, x1 - 30)
    for col, kind in ipairs(columns) do
        local x = col == 1 and x1 or x2
        U.Text(reserve, RF.KIND_LABEL[kind], "caption", x, 30, 86)
        Amount(reserve, x, 48, function() return RF.Reserve(kind) end, function(value) RF.SetReserve(kind, value) end, "Reserve " .. kind)
    end
    U.Button(parent, "Reset shares and reserve", 0, 560, 244, function()
        if S.reviewPrivacy then return end
        for _, editor in ipairs(editors) do
            if editor.box:HasFocus() then editor.box:SetText(tostring(editor.read())); editor.box:ClearFocus() end
        end
        R.Interact.Confirm("TWICHUI_REFRESHMENT_SHARES_RESET",
            "Put every class's share and what you keep back to TwichUI's starting amounts?", function()
                RF.ResetShares(); w:Refresh()
            end, {combat = true})
    end, "destructive")
    w.focus["mage:refreshment-shares"] = panel
    w.review.showRaid = function() w:SelectCombatTab("shares"); Context("raid"); return true end
    w.review.showParty = function() w:SelectCombatTab("shares"); Context("party"); return true end
    U.OnRefresh(parent, Refresh)
    Refresh()
    return 606
end

local function Eligible(parent, width, w)
    local MS, MW = R.MageSell, R.MageSellWindow
    U.Section(parent, "Eligible items and never-sell list", 0, 0, width)
    w.focus["mage:eligible-items-and-never-sell-list"] = parent
    local summary = U.Text(parent, "", "caption", 0, 33, width)
    local operation = U.Text(parent, "", "body", 0, 0, width)
    local notice = U.Text(parent, "", "caption", 0, 0, width)
    local box, add, refresh, sell
    local rows, pending, scanned = {}, nil, nil

    local function SellBlock()
        if not MS.Enabled() then return "Enable selling first." end
        if MS.Mode() ~= "direct" then return "EllesmereUI handles sales in marking mode." end
        if MS.DryRun() then return "Dry run is on." end
        if MS.Running() then return "A sale is in progress." end
        if InCombatLockdown() then return "Available out of combat." end
        if not MS.MerchantOpen() then return "Open a merchant first." end
        if not scanned or scanned.stacks == 0 then return "No eligible items." end
    end
    local function Status()
        if not MS.Enabled() then return "Selling is off. These are the items the classifier would handle." end
        if MS.Mode() == "ellesmere" then
            local _, text = MS.MarkState()
            local how = MS.MarkSelling()
            return text .. (how == "auto" and " EllesmereUI sells marked items at merchants." or how == "button" and " Use EllesmereUI's Sell Junk button to sell marked items." or "")
        end
        if MS.DryRun() then return "Dry run is on. A merchant visit reports eligible items without selling them." end
        return ("Direct selling is on. Each visit sells at most %d stacks. Buyback has limited space."):format(MS.Limit())
    end
    local function Last()
        local last, mark = MS.Last(), MS.Marks() and MS.MarkLast()
        if mark then
            return mark.dry and ("Last dry run: would mark %d item types; %d already junk."):format(mark.would, mark.already)
                or ("Last scan: marked %d item types; %d already junk; %d filed elsewhere."):format(mark.marked, mark.already, mark.filed)
        elseif MS.Running() then return "Selling..."
        elseif last and last.dry then return ("Last dry run: %d eligible stacks."):format(last.eligible)
        elseif last and last.stacks > 0 then return ("Last visit: %d stacks sold, about %s."):format(last.stacks, MS.Money(last.value)) end
        return ""
    end
    local Paint
    local function Change(entry)
        if S.reviewPrivacy then return end
        if entry.kind == "excluded" then
            MS.Include(entry.id); notice:SetText("")
        else
            local ok, why = MS.Exclude(entry.id)
            notice:SetText(ok and "" or why)
        end
        Paint()
    end
    local function NewRow()
        local frame = C.Frame(w.ctx, "Frame", parent)
        frame:SetSize(width, 46)
        local rule = C.Divider(w.ctx, frame)
        rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT"); rule:SetHeight(1)
        local icon = frame:CreateTexture(nil, "ARTWORK")
        U.Place(icon, frame, 8, 9, 30, 30)
        icon:SetTexCoord(.08, .92, .08, .92)
        local name = U.Text(frame, "", "body", 47, 5, width - 225)
        local detail = U.Text(frame, "", "caption", 47, 25, width - 225)
        local value = U.Text(frame, "", "caption", width - 172, 12, 68)
        value:SetJustifyH("RIGHT")
        local row = {frame = frame, icon = icon, name = name, detail = detail, value = value}
        row.action = U.Button(frame, "Never sell", width - 99, 8, 91, function() if row.entry then Change(row.entry) end end)
        rows[#rows + 1] = row
        return row
    end
    local function Exclude(raw)
        if S.reviewPrivacy then return end
        local ok, why = MS.Exclude(raw)
        notice:SetText(ok and "" or why)
        if ok then box:SetText(""); box:ClearFocus() end
        Paint()
    end
    local function Drop()
        if S.reviewPrivacy then return end
        local kind, id = GetCursorInfo()
        if kind ~= "item" then return end
        Exclude(id)
        ClearCursor()
    end
    local drop = U.Panel(parent, 0, 0, width, 42, "worked_iron")
    drop:EnableMouse(true)
    drop:SetScript("OnReceiveDrag", Drop)
    drop:SetScript("OnMouseUp", Drop)
    box = C.Input(w.ctx, drop, width - 100, "")
    U.Place(box, drop, 5, 4); box:SetMaxLetters(256)
    box:SetScript("OnReceiveDrag", Drop)
    box:SetScript("OnEnterPressed", function() Exclude(box:GetText() or "") end)
    add = U.Button(drop, "Add", width - 85, 4, 80, function() Exclude(box:GetText() or "") end, "primary")
    local label = U.Text(parent, "Never sell an item · drop from bags or paste a link or item ID", "controlLabel", 0, 0, width)
    refresh = U.Button(parent, "Refresh bags", 0, 0, 133, function() Paint() end)
    w.focus["mage:eligible-items-and-never-sell-list"] = refresh
    sell = U.Button(parent, "Sell now", 139, 0, 133, function()
        if S.reviewPrivacy then return end
        scanned = MS.Scan(true)
        local why = SellBlock()
        if why then notice:SetText(why); Paint(); return end
        local ok, reason = MS.Begin(true)
        if not ok then notice:SetText(tostring(reason)) end
        Paint()
    end, "primary")
    C.Tooltip(w.ctx, sell, {title = "Sell now", text = function()
        return SellBlock() or ("Sell eligible stacks at the open merchant, up to %d. Older buyback entries can be pushed out."):format(MS.Limit())
    end})
    local fixture = {
        {kind = "header", text = "Would be sold at a merchant (2 stacks)", right = "about 16s"},
        {kind = "item", text = "Freshly Baked Bread x10", detail = "Ordinary food", icon = 133950, right = "8s", action = "Never sell"},
        {kind = "item", text = "Refreshing Spring Water x10", detail = "Ordinary drink", icon = 132794, right = "8s", action = "Never sell"},
        {kind = "header", text = "Kept (1 item)"},
        {kind = "kept", text = "Conjured Water x20", detail = "Conjured", icon = 132794},
        {kind = "header", text = "Never sell (1 item)"},
        {kind = "excluded", text = "Holiday Biscuit", detail = "Never sold", icon = 133953, action = "Remove"},
    }
    Paint = function()
        local entries
        if S.reviewPrivacy then
            scanned = nil
            entries = fixture
            summary:SetText("Sample bag scan for design review.")
            operation:SetText("")
        else
            scanned = MS.Scan(true)
            entries = MW.Rows(scanned)
            summary:SetText(Status())
            operation:SetText(Last())
        end
        local y = 33 + math.max(24, summary:GetStringHeight()) + 8
        U.Place(operation, parent, 0, y); y = y + math.max(16, operation:GetStringHeight()) + 8
        U.Place(refresh, parent, 0, y); U.Place(sell, parent, 139, y)
        sell:SetEnabled(not S.reviewPrivacy and SellBlock() == nil)
        y = y + 43
        U.Place(label, parent, 0, y); y = y + 24
        U.Place(drop, parent, 0, y); y = y + 46
        U.Place(notice, parent, 0, y); y = y + math.max(18, notice:GetStringHeight()) + 8
        for i, entry in ipairs(entries) do
            local row = rows[i] or NewRow()
            row.entry = entry
            local item = entry.kind ~= "header" and entry.kind ~= "note"
            row.icon:SetShown(item and entry.icon ~= nil)
            if entry.icon then row.icon:SetTexture(entry.icon) end
            local tx = item and 47 or 10
            U.Place(row.name, row.frame, tx, item and 5 or 9, item and width - 225 or width - 135)
            row.name:SetText(entry.text or "")
            row.name:SetTextColor(w.ctx:Color(entry.kind == "header" and "accentText" or "bodyText"))
            row.detail:SetShown(item); row.detail:SetText(entry.detail or "")
            row.value:SetText(entry.right or "")
            row.action:SetShown(item and entry.action ~= nil)
            row.action:SetEnabled(not S.reviewPrivacy)
            row.action:SetLabel(entry.action or "")
            local h = item and 47 or math.max(36, row.name:GetStringHeight() + 18)
            U.Place(row.frame, parent, 0, y, width, h); row.frame:Show()
            y = y + h + 4
        end
        for i = #entries + 1, #rows do rows[i].entry = nil; rows[i].frame:Hide() end
        parent:SetHeight(y + 8)
    end
    local events = CreateFrame("Frame", nil, parent)
    local eventNames = {"BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED"}
    events:SetScript("OnEvent", function()
        if pending or S.reviewPrivacy then return end
        pending = C_Timer.NewTimer(.2, function()
            pending = nil
            if parent:IsVisible() then Paint() end
        end)
    end)
    parent:HookScript("OnShow", function()
        for _, event in ipairs(eventNames) do events:RegisterEvent(event) end
        Paint()
    end)
    parent:HookScript("OnHide", function()
        events:UnregisterAllEvents()
        if pending then pending:Cancel(); pending = nil end
    end)
    U.OnRefresh(parent, function() if parent:IsVisible() then Paint() end end)
    return 400
end

local function SellStatus(parent, width, w)
    local field = U.Panel(parent, 0, 0, width, 96)
    U.Section(field, "EllesmereUI marking status", 14, 9, width - 28)
    local summary = U.Text(field, "", "caption", 14, 40, width - 180)
    local button = U.Button(field, "Review status", width - 146, 38, 132, function()
        if S.reviewPrivacy then return end
        local state = R.MageSell.MarkState()
        local row = K.rowsById["mage:ellesmereui-marking-status"]
        if state == "needs-ack" and row and row:Enabled() then row.click()
        else w:SelectCombatTab("eligible") end
    end)
    w.focus["mage:ellesmereui-marking-status"] = button
    U.OnRefresh(parent, function()
        local state, text = R.MageSell.MarkState()
        summary:SetText(text)
        button:SetEnabled(state == "needs-ack" or R.MageSellWindow ~= nil)
        button:SetLabel(state == "needs-ack" and "Confirm mode" or "Review items")
    end)
    return 108
end

local function Preview(parent, width, height, w)
    local inner = width - 28
    local menu = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    U.Place(menu, parent, 14, 12, inner, 165)
    U.Text(menu, "Mage travel · sample", "controlLabel", 16, 14, inner - 32)
    local spells = {
        {"Stormwind", 135763}, {"Ironforge", 135757}, {"Darnassus", 135758},
    }
    for i, entry in ipairs(spells) do
        local y = 44 + (i - 1) * 34
        local icon = menu:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(entry[2]); U.Place(icon, menu, 16, y, 25, 25)
        U.Text(menu, entry[1], "body", 49, y + 4, inner - 70)
    end
    U.Button(parent, "Menu appearance", 14, 187, inner, function()
        w:FocusSetting("brokerMenuBgTexture")
    end)
    local dataBar = U.Text(parent, "", "caption", 14, 222, inner)
    U.OnRefresh(parent, function()
        local status = R.DiagStatus
        dataBar:SetText(status and status.DataBarLibrary and not status.DataBarLibrary()
            and "No compatible data bar is loaded." or "")
    end)
    local RF, RP = R.Refreshments, R.RefreshmentsPanel
    if not (RF and RP and RP.Style) then
        U.OnRefresh(parent, function() R.MenuStyle.Apply(menu) end)
        return
    end
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    U.Place(panel, parent, 14, 239, inner, 256)
    U.Text(panel, "Refreshments · sample group", "controlLabel", 15, 15, inner - 30)
    local totals = U.Text(panel, "", "body", 15, 43, inner - 30)
    local members = {
        {guid = "sample-1", name = "Ari", class = "PRIEST", level = 60, connected = true},
        {guid = "sample-2", name = "Bryn", class = "WARRIOR", level = 60, connected = true},
        {guid = "sample-3", name = "Cerys", class = "DRUID", level = 60, connected = true},
    }
    local labels = {}
    for i, member in ipairs(members) do
        local y = 87 + (i - 1) * 43
        local name = U.Text(panel, member.name, "body", 15, y, inner - 30)
        local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[member.class]
        if color then name:SetTextColor(color.r, color.g, color.b) end
        labels[i] = U.Text(panel, "", "caption", 15, y + 21, inner - 30)
    end
    U.Text(panel, "No live group or trade actions.", "caption", 15, 225, inner - 30)
    U.Button(parent, "Refreshments appearance", 14, 505, inner, function()
        w:FocusSetting("refreshmentsPanelBgTexture")
    end)
    if K.pages.refreshmentShares then
        U.Button(parent, "Edit shares", 14, 546, inner, function() w:SelectCombatTab("shares") end)
    end
    local function Paint()
        R.MenuStyle.Apply(menu)
        RP.Style.Apply(panel)
        local known = { water = {}, food = {} }
        for _, kind in ipairs(RF.KINDS) do
            for rank = 1, #RF.USE_LEVEL do known[kind][rank] = true end
        end
        local context = w.mageShareContext or "party"
        local plan = RF.BuildPlan({
            context = context, members = members, myLevel = 60, known = known,
            share = RF.Share, reserve = {water = RF.Reserve("water"), food = RF.Reserve("food")},
            have = function() return 10 end,
        })
        totals:SetText(("Need %d water · %d food (%s)"):format(plan.totals.water.need, plan.totals.food.need, context))
        for i, row in ipairs(plan.rows) do
            labels[i]:SetText(("%d water · %d food"):format(row.want.water, row.want.food))
        end
    end
    U.OnRefresh(parent, Paint)
    Paint()
end

local function Build(w, child)
    w.combatTabByRoute={mage="launchers",refreshmentShares="shares"}
    local tabs = {
        {key = "launchers", label = "Launchers", groups = {
            {title = "Travel on the data bar", description = "Open teleports and portals from a compatible data bar addon.",
                rows = {"mageTravel", "mageTravelText"}},
            {title = "Conjuring on the data bar", description = "Open your learned food and water spells on a data bar.",
                rows = {"mageConjure", "mageConjureText"}},
        }},
    }
    if R.Refreshments then
        tabs[#tabs + 1] = {key = "refreshments", label = "Refreshments", groups = {
            {title = "Group refreshments", rows = {"mageRefreshments", "mage:refreshments-panel", "refreshmentsText"}},
            {title = "Trade assistance", rows = {"mageRefreshmentsTrade", "mageRefreshmentsAutoFill", "refreshmentsTradeGives"},
                description = "Trade filling follows the configured shares. Trade acceptance stays with the player."},
        }}
    end
    if K.pages.refreshmentShares then
        tabs[#tabs + 1] = {key = "shares", label = "Shares", ids = {"mage:refreshment-shares"}, build = Shares}
    end
    if R.MageSell then
        tabs[#tabs + 1] = {key = "selling", label = "Selling", ids = {"mage:ellesmereui-marking-status"}, build = SellStatus, groups = {
            {title = "Ordinary food and drink", rows = {"mageSell", "mageSellMode", "mageSellDryRun", "mageSellFood", "mageSellDrink"},
                description = "Conjured items, special food, quest items, locked items and anything on the never-sell list are kept."},
        }}
        if R.MageSellWindow then
            tabs[#tabs + 1] = {key = "eligible", label = "Bag review", ids = {"mage:eligible-items-and-never-sell-list"}, build = Eligible}
        end
    end
    tabs[#tabs + 1] = {key = "appearance", label = "Appearance", groups = {
        {title = "Launcher menu", rows = {"~^brokerMenu", "mage:preview", "mage:menu-appearance"}},
        {title = "Refreshments panel and trade strip", rows = {"~^refreshmentsPanel", "mage:preview-2", "mage:panel-appearance"}},
    }}
    U.CombatWorkspace(w, {pages = {"mage", "refreshmentShares"}, tabs = tabs, defaultTab = child and "shares" or "launchers",
        previewTitle = "Mage samples", preview = Preview})
    w.review.eligible = function() return w:SelectCombatTab("eligible") end
    w.review.selling = function() return w:SelectCombatTab("selling") end
    w.review.appearance = function() return w:SelectCombatTab("appearance") end
end

S.Register("mage", function(w) Build(w, false) end)
S.Register("refreshmentShares", function(w) Build(w, true) end)
