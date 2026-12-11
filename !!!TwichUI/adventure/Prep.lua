-- Adventure Center: Readiness. Editable profiles (what to carry for an activity and role) checked against your bags, the
-- bank as you last saw it, durability, bag space, keys and lockouts. On hand, bank, deficit and unknown are separate
-- columns and words; a stale bank reading says so. Withdrawal and shopping lists are lists: you move and buy items
-- yourself. The Auction House button only fills an open search box, on your click.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window
local Y = A.Readiness

local P = { editing = false }
local STATUS = {
    ready = { "Ready", UI.DONE, UI.GREEN },
    withdraw = { "Withdraw", UI.TODO, UI.GOLD },
    acquire = { "Acquire", UI.FAILED, UI.RED },
    unknown = { "Unknown", UI.TODO, UI.MUTED },
}

-- The profile on show: a saved one (for the instance asked about, else the active one), or the suggestion for this
-- character's level and class (id nil, suggested true) until the player keeps or replaces it.
local function Active()
    if P.forInstance then
        for _, entry in ipairs(Y.Profiles()) do if entry.profile.instance == P.forInstance then return entry.id, entry.profile, false end end
        return nil, Y.Suggest(A.Content.Instance(P.forInstance)), true
    end
    return Y.Current()
end
local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end
local function Edit(fn)
    local id, profile = Active()
    if not id then return end
    local copy = Copy(profile)
    fn(copy)
    local ok, why = Y.Save(id, copy)
    if not ok and why then R.Print("%s", why) end
end

local function StatusText(row)
    if row.status == "ready" then return "Ready" end
    if row.status == "withdraw" then return "Withdraw " .. row.withdraw end
    if row.status == "acquire" then return "Acquire " .. row.deficit .. (row.withdraw and (" (+" .. row.withdraw .. " in bank)") or "") end
    if row.deficit then return "Short " .. row.deficit .. " · bank unknown" end
    return "Unknown"
end

-- The item an edit box names: an item link, "item:123", or a plain number.
local function ParseItem(text)
    if type(text) ~= "string" then return nil end
    local id = text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$")
    id = tonumber(id)
    if id and id >= 1 and id < 2 ^ 31 then return id end
end
local linkHooked = false
local function HookLinks()
    if linkHooked or not hooksecurefunc or not _G.ChatEdit_InsertLink then return end
    linkHooked = true
    hooksecurefunc("ChatEdit_InsertLink", function(link)
        if P.add and P.add:IsVisible() and P.add:HasFocus() and type(link) == "string" then P.add:SetText(link) end
    end)
end

local function ShowList(kind)
    P.listKind = P.listKind ~= kind and kind or nil
    W.Render({ list = true })
end

local function Build(host)
    HookLinks()
    -- Profile bar
    P.profile = UI.Dropdown(host, 0, 0, 260, function()
        local _, profile = Active()
        return profile and profile.name or "No profile"
    end, function()
        local e, activeID = {}, Active()
        for _, entry in ipairs(Y.Profiles()) do
            e[#e + 1] = { text = entry.profile.name, checked = entry.id == activeID, action = function() Y.SetActive(entry.id) end }
        end
        if #e == 0 then e[1] = { text = "No profiles yet", disabled = true } end
        return e
    end, "Profile for this character")
    P.template = UI.Dropdown(host, 268, 0, 180, function() return "New profile" end, function()
        local e = { { text = "Empty profile", action = function()
            local id = Y.Save(nil, { name = "New profile", items = {}, durability = 50, freeSlots = 4 })
            if id then Y.SetActive(id); P.editing = true end
        end }, { text = "Starting points", header = true } }
        for i, t in ipairs(Y.TEMPLATES) do
            e[#e + 1] = { text = t.name, action = function()
                local id, why = Y.AddTemplate(i)
                if id then Y.SetActive(id) elseif why then R.Print("%s", why) end
            end }
        end
        return e
    end, "Start a profile")
    P.edit = UI.Segment(host, "Edit profile", 456, 0, 120, function() P.editing = not P.editing; W.Render({}) end)
    P.delete = UI.Button(host, "Delete", 584, 0, 80, 26, function()
        local id, profile = Active()
        if not id then return end
        if P.confirmDelete ~= id then P.confirmDelete = id; P.delete:SetText("Confirm"); return end
        P.confirmDelete = nil; P.delete:SetText("Delete")
        Y.Delete(id)
        R.Print("Removed the readiness profile %s.", UI.Plain(profile.name))
    end, "danger")
    P.keep = UI.Button(host, "Keep as my profile", 584, 0, 160, 26, function()
        local _, profile, suggested = Active()
        if not suggested then return end
        local id, why = Y.KeepSuggestion(profile)
        if id then P.forInstance = nil; P.editing = true; W.Render({}) elseif why then R.Print("%s", why) end
    end, "confirmation")
    UI.Tip(P.keep, "Keep as my profile", "Saves this suggestion so you can change the counts, add items or remove what you do not use.")
    UI.Tip(P.delete, "Delete this profile", "Click twice. Profiles are shared by your characters; each character picks its own.")
    -- Summary (left)
    local left = UI.Panel(host, "espresso"); left:SetPoint("TOPLEFT", 0, -36); left:SetSize(300, W.CONTENT_H - 36); P.left = left
    P.percent = UI.Text(left, 40, true); P.percent:SetPoint("TOPLEFT", 16, -12); P.percent:SetSize(130, 48)
    P.headline = UI.Text(left, 15, true); P.headline:SetPoint("TOPLEFT", 140, -16); P.headline:SetSize(150, 20)
    P.subline = UI.Text(left, 12, false, UI.MUTED, true); P.subline:SetPoint("TOPLEFT", 140, -38); P.subline:SetSize(150, 44); P.subline:SetJustifyV("TOP")
    P.barBack = R.Look.Solid(left, "ARTWORK", { .09, .07, .05 }, 1); P.barBack:SetPoint("TOPLEFT", 16, -70); P.barBack:SetSize(268, 8)
    P.bar = R.Look.Solid(left, "OVERLAY", { .86, .70, .40 }, 1); P.bar:SetPoint("TOPLEFT", 16, -70); P.bar:SetSize(1, 8)
    P.checks = {}
    for i = 1, 8 do
        local c = CreateFrame("Frame", nil, left); c:SetSize(272, 34); c:SetPoint("TOPLEFT", 12, -88 - (i - 1) * 36)
        c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(16, 16); c.icon:SetPoint("TOPLEFT", 2, -2)
        c.label = UI.Text(c, 13, true); c.label:SetPoint("TOPLEFT", 24, 0); c.label:SetSize(246, 16)
        c.detail = UI.Text(c, 11, false, UI.MUTED); c.detail:SetPoint("TOPLEFT", 24, -17); c.detail:SetSize(246, 14)
        c:EnableMouse(true)
        UI.Tip(c, function(self) return self.title end, function(self) return self.body end)
        P.checks[i] = c
    end
    P.bankLine = UI.Text(left, 12, false, UI.MUTED, true); P.bankLine:SetPoint("BOTTOMLEFT", 14, 128); P.bankLine:SetSize(272, 44); P.bankLine:SetJustifyV("BOTTOM")
    P.withdrawBtn = UI.Segment(left, "Withdrawal list", 12, W.CONTENT_H - 36 - 118, 134, function() ShowList("withdraw") end)
    UI.Tip(P.withdrawBtn, "Withdrawal list", "What to take from your bank, from your last bank reading. TwichUI never moves items for you.")
    P.shopBtn = UI.Segment(left, "Shopping list", 152, W.CONTENT_H - 36 - 118, 134, function() ShowList("shop") end)
    UI.Tip(P.shopBtn, "Shopping list", "What you are short after your bags and bank. Prices appear only as estimates from the Workshop's Market data, when it is open.")
    P.ahBtn = UI.Button(left, "Search at Auction House", 12, W.CONTENT_H - 36 - 86, 274, 26, function()
        local item = P.focusItem or (P.eval and P.eval.shop[1] and P.eval.shop[1].item)
        if not item then R.Print("Nothing to buy for this profile."); return end
        local ok, why = Y.SearchAuction(item)
        if not ok then R.Print("%s", why) end
    end)
    UI.Tip(P.ahBtn, "Search at Auction House", "With the Auction House open, puts the selected (or first missing) item's name into its search box. You press Search and buy yourself.")
    P.bankBtn = UI.Button(left, "How to refresh the bank", 12, W.CONTENT_H - 36 - 54, 274, 26, function()
        R.Print("Open your bank once: TwichUI reads what it shows and remembers it for this character.")
    end)
    -- Requirements (right)
    local x, width = 312, W.CONTENT_W - 312
    P.x, P.width = x, width
    P.settings = CreateFrame("Frame", nil, host); P.settings:SetPoint("TOPLEFT", x, -36); P.settings:SetSize(width, 64)
    P.nameBox = UI.Edit(P.settings, 0, 0, 220, nil, nil, false, 40)
    P.nameBox.onEnter = function(text) Edit(function(p) p.name = text ~= "" and text or p.name end) end
    P.nameBox:HookScript("OnEditFocusLost", function(self) Edit(function(p) local t = self:GetText(); p.name = t ~= "" and t or p.name end) end)
    UI.Tip(P.nameBox, "Profile name")
    P.where = UI.Dropdown(P.settings, 228, 0, 200, function()
        local _, p = Active()
        if not p then return "" end
        local inst = p.instance and A.Content.Instance(p.instance)
        return inst and inst.name or p.activity == "raid" and "Any raid" or p.activity == "dungeon" and "Any dungeon" or "Any activity"
    end, function()
        local e = {}
        for _, a in ipairs({ { "any", "Any activity" }, { "dungeon", "Any dungeon" }, { "raid", "Any raid" } }) do
            e[#e + 1] = { text = a[2], action = function() Edit(function(p) p.activity, p.instance = a[1], nil end) end }
        end
        e[#e + 1] = { text = "One instance (checks its keys and lockout)", header = true }
        for _, inst in ipairs(A.Content.All()) do
            e[#e + 1] = { text = inst.name, action = function() Edit(function(p) p.activity, p.instance = inst.kind, inst.id end) end }
        end
        return e
    end, "Activity")
    P.role = UI.Dropdown(P.settings, 436, 0, 110, function() local _, p = Active(); return p and p.role or "Any" end, function()
        local e = {}
        for _, role in ipairs(Y.ROLES) do e[#e + 1] = { text = role, action = function() Edit(function(p) p.role = role end) end } end
        return e
    end, "Role")
    local function NumberBox(xx, label, key, max)
        local t = UI.Text(P.settings, 11, false, UI.MUTED); t:SetPoint("TOPLEFT", xx, -38); t:SetText(label)
        local b = UI.Edit(P.settings, xx + t:GetStringWidth() + 6, 32, 48, nil, nil, true, 3)
        local function Commit() Edit(function(p) local n = tonumber(b:GetText()); p[key] = n and math.min(n, max) or nil end) end
        b.onEnter = Commit; b:HookScript("OnEditFocusLost", Commit)
        return b
    end
    P.durBox = NumberBox(0, "Lowest durability %", "durability", 100)
    P.slotBox = NumberBox(180, "Free bag slots", "freeSlots", 200)
    UI.Tip(P.durBox, "Durability", "Every equipped item at or above this percentage. Empty: not checked.")
    UI.Tip(P.slotBox, "Bag space", "At least this many free slots in your bags. Empty: not checked.")
    P.add = UI.Edit(P.settings, 330, 32, 150, "Item ID or link", nil, false, 255)
    UI.Tip(P.add, "Add an item", "Shift-click an item while this box has focus, or type its item ID.")
    P.addCount = UI.Edit(P.settings, 486, 32, 44, nil, nil, true, 4); P.addCount:SetText("1")
    P.addBtn = UI.Button(P.settings, "Add", 536, 32, 60, 26, function()
        local id, count = ParseItem(P.add:GetText()), tonumber(P.addCount:GetText()) or 1
        if not id then R.Print("Type an item ID or shift-click an item into the box."); return end
        local pid = Active()
        if pid and Y.SetItem(pid, id, math.max(1, count), true) then P.add:SetText(""); P.add:ClearFocus() end
    end, "confirmation")
    -- Table heads
    P.heads = CreateFrame("Frame", nil, host); P.heads:SetSize(width, 16)
    local heads = { { "Requirement", 38 }, { "Need", 272 }, { "Bags", 318 }, { "Bank", 364 }, { "Status", 430 } }
    for _, h in ipairs(heads) do local t = UI.Text(P.heads, 11, false, UI.GOLD); t:SetPoint("LEFT", h[2], 0); t:SetText(h[1]:upper()) end
    P.table = UI.List(host, x, 120, width, 300, { rowHeight = 34,
        build = function(row)
            row.icon = UI.ItemIcon(row, 24); row.icon:SetPoint("LEFT", 6, 0)
            row.name = UI.Text(row, 13); row.name:SetPoint("LEFT", 38, 0); row.name:SetWidth(154)
            row.kind = UI.Text(row, 11, false, UI.MUTED); row.kind:SetPoint("LEFT", 200, 0); row.kind:SetWidth(66)
            row.need = UI.Text(row, 13); row.need:SetPoint("LEFT", 272, 0); row.need:SetWidth(42)
            row.bags = UI.Text(row, 13); row.bags:SetPoint("LEFT", 318, 0); row.bags:SetWidth(42)
            row.bank = UI.Text(row, 13); row.bank:SetPoint("LEFT", 364, 0); row.bank:SetWidth(62)
            row.statusIcon = row:CreateTexture(nil, "ARTWORK"); row.statusIcon:SetSize(14, 14); row.statusIcon:SetPoint("LEFT", 428, 0)
            -- two lines when needed ("Acquire 3 (+2 in bank)"), clear of the Auction House button at the right
            row.status = UI.Text(row, 12, false, nil, true); row.status:SetPoint("LEFT", 446, 0); row.status:SetSize(width - 446 - 34, 32)
            row.status:SetJustifyV("MIDDLE")
            row.countBox = UI.Edit(row, nil, nil, 44, nil, nil, true, 4); row.countBox:SetPoint("LEFT", 268, 0); row.countBox:SetHeight(24)
            local function Commit()
                local n = tonumber(row.countBox:GetText())
                local pid = Active()
                if pid and row.data and n then Y.SetItem(pid, row.data.item, n) end
            end
            row.countBox.onEnter = Commit; row.countBox:HookScript("OnEditFocusLost", Commit)
            row.needBtn = UI.Button(row, "Required", nil, nil, 74, 24, function()
                local pid = Active()
                if pid and row.data then Y.SetItem(pid, row.data.item, nil, not row.data.need) end
            end, "segment")
            row.needBtn:SetPoint("LEFT", 196, 0); row.needBtn:SetWidth(72)
            UI.Tip(row.needBtn, "Required or recommended", "Required items count toward your readiness; recommended ones are listed but do not hold you back.")
            row.remove = R.FrameLook.Close(row, function() local pid = Active(); if pid and row.data then Y.SetItem(pid, row.data.item, 0) end end)
            row.remove:SetSize(20, 20); row.remove:SetPoint("RIGHT", -8, 0)
            row.ah = UI.IconButton(row, R.PATH .. [[media\textures\npc-auctioneer]], 18, function()
                if row.data then local ok, why = Y.SearchAuction(row.data.item); if not ok then R.Print("%s", why) end end
            end, "Search at Auction House", "Puts this item's name into the open Auction House search box.")
            row.ah:SetPoint("RIGHT", -10, 0)
            row:HookScript("OnEnter", function(self)
                local d = self.data
                if not d or not GameTooltip then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(UI.Plain(UI.ItemName(d.item, d.name)), 1, .94, .80)
                GameTooltip:AddLine(d.need and "Required" or "Recommended", .85, .80, .70)
                GameTooltip:AddLine("In bags now: " .. (d.bags or "unknown"), .85, .80, .70)
                if d.bank then
                    GameTooltip:AddLine("In bank: " .. d.bank .. " (read " .. UI.Ago(time() - (d.bankAge or 0)) .. (d.bankStale and ", may be out of date" or "") .. ")", .85, .80, .70)
                else GameTooltip:AddLine("Bank: not read on this character yet. Open your bank once.", .85, .80, .70) end
                GameTooltip:Show()
            end)
            row:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        end,
        paint = function(row, d)
            row.icon:SetItem(d.item, nil, d.name)
            local name, color = UI.ItemName(d.item, d.name)
            row.name:SetText(UI.Plain(name)); row.name:SetTextColor(unpack(color))
            row.kind:SetText(d.need and "Required" or "Optional")
            row.need:SetText(tostring(d.count))
            row.bags:SetText(d.bags and tostring(d.bags) or "?")
            row.bank:SetText(d.bank and (d.bank .. (d.bankStale and " old" or "")) or "?")
            row.bank:SetTextColor(unpack(d.bankStale and UI.AMBER or d.bank and UI.IVORY or UI.MUTED))
            local s = STATUS[d.status] or STATUS.unknown
            row.statusIcon:SetTexture(s[2]); row.status:SetText(StatusText(d)); row.status:SetTextColor(unpack(s[3]))
            row.need:SetShown(not P.editing); row.countBox:SetShown(P.editing); row.needBtn:SetShown(P.editing); row.remove:SetShown(P.editing)
            row.ah:SetShown(not P.editing and (d.status == "acquire" or d.status == "unknown"))
            if P.editing and not row.countBox:HasFocus() then row.countBox:SetText(tostring(d.count)) end
            -- the word says the state (never the highlight alone)
            (row.needBtn.text or row.needBtn):SetText(d.need and "Required" or "Optional")
            if row.needBtn.SetSelected then row.needBtn:SetSelected(d.need == true) end
            row.kind:SetShown(not P.editing)
        end,
        selected = function(d) return P.focusItem == d.item end,
        click = function(d) P.focusItem = P.focusItem ~= d.item and d.item or nil; P.table:Paint() end })
    -- Lists and notes (bottom right)
    P.lists = UI.Panel(host, "espresso"); P.lists:SetPoint("TOPLEFT", x, -430); P.lists:SetSize(width, W.CONTENT_H - 430)
    P.listTitle = UI.Text(P.lists, 15, true); P.listTitle:SetPoint("TOPLEFT", 12, -10); P.listTitle:SetSize(width - 24, 18)
    P.listText = UI.Text(P.lists, 12, false, UI.IVORY, true); P.listText:SetPoint("TOPLEFT", 12, -32); P.listText:SetSize(width - 24, W.CONTENT_H - 430 - 40)
    P.listText:SetJustifyV("TOP")
    P.empty = UI.Text(host, 15, true, UI.MUTED, true); P.empty:SetPoint("TOPLEFT", x + 20, -140); P.empty:SetSize(width - 40, 80); P.empty:SetJustifyH("CENTER")
end

local function ListText(e)
    if P.listKind == "withdraw" then
        P.listTitle:SetText("Take from your bank")
        if #e.withdraw == 0 then return "Nothing to withdraw." end
        local lines = {}
        for _, w in ipairs(e.withdraw) do
            lines[#lines + 1] = w.count .. " × " .. UI.Plain(UI.ItemName(w.item)) .. (w.stale and " (bank reading may be out of date)" or "")
        end
        lines[#lines + 1] = "\nOpen your bank and move these yourself; the list updates as your bags change."
        return table.concat(lines, "\n")
    elseif P.listKind == "shop" then
        P.listTitle:SetText("Buy or make")
        if #e.shop == 0 then return "Nothing to buy: your bags and bank cover this profile." end
        local lines = {}
        for _, s in ipairs(e.shop) do
            local unit, label = Y.Estimate(s.item)
            lines[#lines + 1] = (s.upTo and "up to " or "") .. s.count .. " × " .. UI.Plain(UI.ItemName(s.item))
                .. (unit and (" · about " .. UI.Money(unit * s.count) .. " (" .. UI.Plain(label) .. ", estimate)") or "")
        end
        local total, _, missing = Y.ShoppingCost(e.shop)
        if total then lines[#lines + 1] = "\nEstimated total: about " .. UI.Money(total) .. (missing > 0 and (" (" .. missing .. " without a price)") or "") .. ". Prices are estimates, never measured."
        else lines[#lines + 1] = "\n" .. select(2, Y.Estimate(e.shop[1].item)) end
        return table.concat(lines, "\n")
    end
    P.listTitle:SetText("How this works")
    return "Bags are read live. The bank is read when you open it and remembered for this character; readings older than "
        .. math.floor(Y.STALE / 86400) .. " days are marked old. Keys and lockouts come from the client; keys are reference data until confirmed on Forever.\n\n"
        .. "Click a row to choose it for the Auction House button. Edit profile changes counts, required items, durability and bag space."
end

local function Render()
    local id, profile, suggested = Active()
    if suggested then P.editing = false end
    P.profile:Refresh()
    P.edit:Select(P.editing); P.edit:SetEnabled(id ~= nil); P.delete:SetShown(id ~= nil); P.keep:SetShown(suggested == true)
    if P.confirmDelete and P.confirmDelete ~= id then P.confirmDelete = nil; P.delete:SetText("Delete") end
    P.left:SetShown(profile ~= nil); P.table:SetShown(profile ~= nil); P.lists:SetShown(profile ~= nil); P.heads:SetShown(profile ~= nil)
    P.settings:SetShown(profile ~= nil and P.editing)
    P.empty:SetShown(profile == nil)
    if not profile then
        P.empty:SetText("No readiness profile yet. Use New profile to start from an empty list or a starting point, then edit the items and counts.")
        return
    end
    P.heads:ClearAllPoints(); P.heads:SetPoint("TOPLEFT", P.x, P.editing and -104 or -40)
    P.table:ClearAllPoints(); P.table:SetPoint("TOPLEFT", P.x, P.editing and -120 or -58)
    if P.editing then
        P.where:Refresh(); P.role:Refresh()
        if not P.nameBox:HasFocus() then P.nameBox:SetText(profile.name or "") end
        if not P.durBox:HasFocus() then P.durBox:SetText(profile.durability and tostring(profile.durability) or "") end
        if not P.slotBox:HasFocus() then P.slotBox:SetText(profile.freeSlots and tostring(profile.freeSlots) or "") end
    end
    local e = Y.Evaluate(profile)
    P.eval = e
    P.table:SetData(e.rows, P.editing and "Add items below the profile settings." or "This profile lists no items. Use Edit profile to add some.")
    -- Summary
    if e.percent then
        P.percent:SetText(e.percent .. "%")
        local known = e.required - (e.unknownRequired or 0)
        local short = known - e.met
        P.headline:SetText(short == 0 and (e.unknown > 0 and "Ready so far" or "Ready") or "Preparation needed")
        P.headline:SetTextColor(unpack(short == 0 and UI.GREEN or UI.GOLD))
        -- At most three short lines: what is ready, what could not be checked, optional items.
        local lines = { e.met .. " of " .. known .. " requirements ready" }
        if (e.unknownRequired or 0) > 0 then lines[#lines + 1] = e.unknownRequired .. " could not be checked" end
        if e.recommended > 0 then lines[#lines + 1] = e.recommendedMet .. " of " .. e.recommended .. " optional" end
        P.subline:SetText(table.concat(lines, "\n"))
        P.bar:SetWidth(math.max(1, 268 * e.met / math.max(1, known)))
    else
        P.percent:SetText("—"); P.headline:SetText("Nothing required"); P.headline:SetTextColor(unpack(UI.MUTED))
        P.subline:SetText("Add required items or checks."); P.bar:SetWidth(1)
    end
    -- Checklist: the checks, then a line for items
    local lines = {}
    for _, c in ipairs(e.checks) do lines[#lines + 1] = c end
    local missing = 0
    for _, row in ipairs(e.rows) do if row.need and row.status ~= "ready" then missing = missing + 1 end end
    local needed = 0
    for _, row in ipairs(e.rows) do if row.need then needed = needed + 1 end end
    if needed > 0 then lines[#lines + 1] = { label = "Required items", ok = missing == 0, detail = missing == 0 and "All in your bags" or (missing .. " of " .. needed .. " not in your bags yet") } end
    for i, c in ipairs(P.checks) do
        local l = lines[i]
        c:SetShown(l ~= nil)
        if l then
            c.icon:SetTexture(l.info and UI.TODO or l.unknown and UI.TODO or l.ok and UI.DONE or UI.FAILED)
            c.icon:SetAlpha(l.unknown and .5 or 1)
            UI.Set(c.label, l.label)
            c.label:SetTextColor(unpack(l.unknown and UI.MUTED or UI.IVORY))
            UI.Set(c.detail, (l.unknown and "Unknown · " or l.optional and "Optional · " or "") .. (l.detail or ""))
            c.title, c.body = l.label, (l.detail or "") .. (l.unknown and "\nThe client did not give this, so it is not counted as done." or "")
        end
    end
    -- Bank freshness
    local bank = A.Store.Char().bank
    if not bank then
        P.bankLine:SetText("Bank: not read on this character yet. Open your bank once and the Bank column fills in.")
        P.bankLine:SetTextColor(unpack(UI.AMBER))
    else
        local age = time() - (bank.t or 0)
        local stale = age > Y.STALE or bank.partial
        P.bankLine:SetText("Bank read " .. UI.Ago(bank.t) .. (bank.partial and " (incomplete: the bank closed before every tab was read)" or "") .. (stale and ". Open your bank to refresh it." or "."))
        P.bankLine:SetTextColor(unpack(stale and UI.AMBER or UI.MUTED))
    end
    P.bankBtn:SetShown(not bank or (time() - (bank.t or 0)) > Y.STALE or bank.partial == true)
    P.withdrawBtn:SetText("Withdrawal list" .. (#e.withdraw > 0 and (" (" .. #e.withdraw .. ")") or ""))
    P.shopBtn:SetText("Shopping list" .. (#e.shop > 0 and (" (" .. #e.shop .. ")") or ""))
    P.withdrawBtn:Select(P.listKind == "withdraw"); P.shopBtn:Select(P.listKind == "shop")
    P.listText:SetText(ListText(e))
end

W.Register("readiness", { label = "Readiness", icon = "reminderShow",
    tip = "What to bring: your bags, the bank as last seen, durability, bag space, keys and lockouts, against a profile you edit.",
    Build = Build, Render = Render,
    Shown = function(arg)
        -- An instance asked about (Journal, Overview card): its saved profile, else a suggestion made for it.
        P.forInstance = type(arg) == "table" and arg.instance or nil
        if P.forInstance then
            for _, entry in ipairs(Y.Profiles()) do if entry.profile.instance == P.forInstance then Y.SetActive(entry.id); P.forInstance = nil break end end
        end
    end,
    Hidden = function() P.confirmDelete = nil; if P.delete then P.delete:SetText("Delete") end end })
