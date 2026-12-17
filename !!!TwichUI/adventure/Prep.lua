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
    ready = { UI.DONE, UI.GREEN },
    withdraw = { UI.TODO, UI.GOLD },
    acquire = { UI.TODO, UI.AMBER },
    unknown = { UI.TODO, UI.MUTED },
}

-- The profile on show: a saved one (for the instance asked about, else the active one), or the suggestion for this
-- character's level and class (id nil, suggested true) until the player keeps or replaces it.
local function Active()
    return Y.Current(P.forInstance)
end

local function SelectProfile(id)
    P.forInstance, P.editing, P.focusItem, P.confirmDelete, P.listKind = nil, false, nil, nil, nil
    P.delete:SetText("Delete")
    Y.SetActive(id)
    W.Render({ profile = true })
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
    if row.unconfirmed then return "Item unconfirmed" end
    if row.status == "ready" then return "Ready" end
    if row.status == "withdraw" then return "Withdraw " .. row.withdraw end
    if row.status == "acquire" then return "Acquire " .. row.deficit .. (row.withdraw and (" (+" .. row.withdraw .. " in bank)") or "") end
    if row.deficit then return row.bankPartial and ("Check bank · up to " .. row.deficit .. " short") or ("Short " .. row.deficit .. " · bank unknown") end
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
    P.listKind = P.listMode ~= kind and kind or false
    if P.listKind then P.editing = false end
    W.Render({ list = true })
end

local SUPPLY_ROW = 52
local function Action(parent, label, y, width, icon, action, primary)
    local b = UI.Button(parent, label, 0, y, width, 40, action, primary and "confirmation" or nil)
    local art = b:CreateTexture(nil, "OVERLAY", nil, 5)
    art:SetSize(29, 29); art:SetPoint("LEFT", 9, 0); UI.Icon(art, icon, 29)
    b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 47, 0); b.text:SetPoint("RIGHT", -7, 0)
    b.text:SetJustifyH("LEFT"); R.CraftLook.Font(b.text, 16, true, "serif")
    return b
end

local function Build(host)
    HookLinks()
    local contentW, gap = W.CONTENT_W, 14
    local summaryW, actionW = 565, 278
    local profileW, supplyW = contentW - summaryW - gap, contentW - actionW - gap
    local panelY, workY = 94, 329

    local hero = UI.Panel(host, "chestnut"); hero:SetPoint("TOPLEFT"); hero:SetSize(contentW, 82)
    local image = UI.Banner(hero); image:SetPoint("TOPLEFT", 3, -3); image:SetPoint("BOTTOMRIGHT", -3, 3)
    P.heroArt = image
    local shade = hero:CreateTexture(nil, "ARTWORK", nil, 2); shade:SetAllPoints(image)
    R.Look.Fade(shade, { .075, .040, .025 }, .97, .05, "HORIZONTAL")
    local emblem = hero:CreateTexture(nil, "OVERLAY"); emblem:SetPoint("LEFT", 14, 0); emblem:SetSize(61, 61)
    emblem:SetTexture(UI.Emblem("readiness"))
    local title = UI.Text(hero, 32, true); title:SetDrawLayer("OVERLAY", 3); title:SetPoint("TOPLEFT", 85, -8); title:SetText("Adventure Readiness")
    P.heroLine = UI.Text(hero, 14, false, UI.IVORY, true); P.heroLine:SetDrawLayer("OVERLAY", 3)
    P.heroLine:SetPoint("TOPLEFT", 88, -46); P.heroLine:SetSize(520, 32); P.heroLine:SetJustifyV("TOP")

    local identity = UI.Card(host, "Active profile", nil, nil, nil, true)
    identity:SetPoint("TOPLEFT", summaryW + gap, -panelY); identity:SetSize(profileW, 221)
    local identityBody = identity.body
    local portraitRim = UI.Panel(identityBody, "espresso")
    portraitRim:SetPoint("TOPLEFT", 0, 0); portraitRim:SetSize(125, 125)
    P.portrait = portraitRim:CreateTexture(nil, "ARTWORK"); P.portrait:SetPoint("TOPLEFT", 4, -4)
    P.portrait:SetPoint("BOTTOMRIGHT", -4, 4)
    P.classBadge = portraitRim:CreateTexture(nil, "OVERLAY"); P.classBadge:SetPoint("BOTTOMRIGHT", 3, -3); P.classBadge:SetSize(36, 36)
    P.whoName = UI.Text(identityBody, 24, true); P.whoName:SetPoint("TOPLEFT", 140, 0); P.whoName:SetWidth(profileW - 164)
    P.whoMeta = UI.Text(identityBody, 13, false, UI.MUTED); P.whoMeta:SetPoint("TOPLEFT", 141, -31); P.whoMeta:SetWidth(profileW - 164)

    P.profile = UI.Dropdown(identityBody, 140, 56, profileW - 164, function()
        local _, profile = Active()
        return profile and profile.name or "No profile"
    end, function()
        local activeID = Y.Active()
        local e = { { text = "Automatic for this character", checked = not P.forInstance and not activeID, action = function() SelectProfile(nil) end } }
        for _, entry in ipairs(Y.Profiles()) do
            e[#e + 1] = { text = entry.profile.name, checked = not P.forInstance and entry.id == activeID, action = function() SelectProfile(entry.id) end }
        end
        return e
    end, "Profile for this character")
    P.template = UI.Dropdown(identityBody, 140, 93, 103, function() return "New" end, function()
        local e = { { text = "Empty profile", action = function()
            local id = Y.Save(nil, { name = "New profile", items = {}, durability = 50, freeSlots = 4 })
            if id then SelectProfile(id); P.editing = true; W.Render({}) end
        end }, { text = "Endgame templates", header = true } }
        for i, t in ipairs(Y.TEMPLATES) do
            e[#e + 1] = { text = t.name, action = function()
                local id, why = Y.AddTemplate(i)
                if id then SelectProfile(id) elseif why then R.Print("%s", why) end
            end }
        end
        return e
    end, "Start a profile")
    UI.Tip(P.template, "New profile", "Create an empty profile or choose a template.")
    P.edit = UI.Segment(identityBody, "Edit profile", 249, 93, 78, function()
        P.editing = not P.editing
        if P.editing then P.listKind = nil end
        W.Render({})
    end)
    P.delete = UI.Button(identityBody, "Delete", 332, 93, 48, 26, function()
        local id, profile = Active()
        if not id then return end
        if P.confirmDelete ~= id then P.confirmDelete = id; P.delete:SetText("Confirm"); return end
        P.confirmDelete = nil; P.delete:SetText("Delete")
        Y.Delete(id)
        R.Print("Removed the readiness profile %s.", UI.Plain(profile.name))
    end, "danger")
    P.keep = UI.Button(identityBody, "Keep as my profile", 250, 93, 130, 26, function()
        local _, profile, suggested = Active()
        if not suggested then return end
        local id, why = Y.KeepSuggestion(profile)
        if id then P.forInstance = nil; P.editing = true; W.Render({}) elseif why then R.Print("%s", why) end
    end, "confirmation")
    P.returnProfile = UI.Button(identityBody, "Return to my profile", 140, 130, 162, 26, function()
        P.forInstance, P.editing, P.focusItem = nil, false, nil
        W.Render({ profile = true })
    end)
    UI.Tip(P.keep, "Keep as my profile", "Saves this suggestion so you can change the counts, add items or remove what you do not use.")
    UI.Tip(P.delete, "Delete this profile", "Click twice. Profiles are shared by your characters; each character picks its own.")
    local status = UI.Card(host, "Preparation status", "readiness", nil, nil, true)
    status:SetPoint("TOPLEFT", 0, -panelY); status:SetSize(summaryW, 221)
    local statusBody = status.body
    P.dial = UI.ReadinessDial(statusBody, 188); P.dial:SetPoint("TOPLEFT", 0, 10)
    P.dial:EnableMouse(true)
    UI.Tip(P.dial, "Readiness score", "The share of required checks that are ready. The score appears when all required checks can be evaluated.")
    P.headline = UI.Text(statusBody, 22, true); P.headline:SetPoint("TOPLEFT", 199, 0); P.headline:SetWidth(332)
    P.subline = UI.Text(statusBody, 13, false, UI.MUTED, true)
    P.subline:SetPoint("TOPLEFT", 200, -29); P.subline:SetSize(331, 34); P.subline:SetJustifyV("TOP")
    UI.Rule(statusBody, 199, 65, 334)
    P.checkList = UI.List(statusBody, 199, 70, 341, 4 * 24 + 4, {
        rowHeight = 24,
        build = function(row)
            row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(18, 18); row.icon:SetPoint("LEFT", 4, 0)
            row.name = UI.Text(row, 14); row.name:SetPoint("LEFT", 29, 0); row.name:SetPoint("RIGHT", -74, 0)
            row.result = UI.Text(row, 12, false, UI.MUTED); row.result:SetPoint("RIGHT", -7, 0)
            UI.Tip(row, function(self) return self.data and self.data.label end,
                function(self) return self.data and self.data.detail end)
        end,
        paint = function(row, check)
            local ready = check.ok and not check.info and not check.unknown
            local color = check.info and UI.GOLD or check.unknown and UI.MUTED or ready and UI.GREEN or UI.AMBER
            row.icon:SetTexture(ready and UI.DONE or UI.TODO)
            row.icon:SetAlpha(check.unknown and .55 or 1)
            UI.Set(row.name, check.label)
            row.result:SetText(check.info and "Info" or check.unknown and "Unknown" or ready and "Ready" or "Check")
            row.result:SetTextColor(unpack(color))
        end,
    })

    local actions = UI.Card(host, "Quick actions", "supplies", nil, nil, true)
    actions:SetPoint("TOPLEFT", supplyW + gap, -workY); actions:SetSize(actionW, 218)
    local actionsBody, actionInner = actions.body, actionW - 24
    P.withdrawBtn = Action(actionsBody, "Bank supplies", 0, actionInner, "supplies", function() ShowList("withdraw") end)
    UI.Tip(P.withdrawBtn, "Withdrawal list", "See what to take from your bank based on its last reading.")
    P.shopBtn = Action(actionsBody, "Shopping list", 46, actionInner, "loot", function() ShowList("shop") end, true)
    UI.Tip(P.shopBtn, "Shopping list", function()
        local e = P.eval
        if e then return e.shoppingRequired .. " required and " .. e.shoppingOptional .. " optional item types. Each row shows the quantity." end
    end)
    P.ahBtn = Action(actionsBody, "Search Auction House", 92, actionInner, "workshop", function()
        local item = P.focusItem or (P.eval and P.eval.shop[1] and P.eval.shop[1].item)
        if not item then R.Print("Nothing to buy for this profile."); return end
        local ok, why = Y.SearchAuction(item)
        if not ok then R.Print("%s", why) end
    end)
    UI.Tip(P.ahBtn, "Search at Auction House", "Fills the search box when the Auction House is open. You choose whether to search or buy.")
    P.bankLine = UI.Text(actionsBody, 12, false, UI.MUTED, true); P.bankLine:SetPoint("TOPLEFT", 1, -140)
    P.bankLine:SetSize(actionInner - 2, 32); P.bankLine:SetJustifyV("TOP")

    P.requirements = UI.Card(host, "Supplies", "supplies", nil, nil, true)
    P.requirements:SetPoint("TOPLEFT", 0, -workY); P.requirements:SetSize(supplyW, 300)
    local supplies = P.requirements.body
    local width = supplyW - 24
    P.settings = CreateFrame("Frame", nil, supplies); P.settings:SetPoint("TOPLEFT"); P.settings:SetSize(width, 64)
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
        for _, inst in ipairs(A.Content.Available()) do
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
    local needX = math.floor(width * .45)
    local statusX = needX + 143
    P.heads = CreateFrame("Frame", nil, supplies); P.heads:SetSize(width, 17)
    local heads = { { "Requirement", 58 }, { "Need", needX }, { "Bags", needX + 44 }, { "Bank", needX + 88 }, { "Status", statusX } }
    for _, h in ipairs(heads) do local t = UI.Text(P.heads, 12, false, UI.GOLD); t:SetPoint("LEFT", h[2], 0); t:SetText(h[1]) end
    P.table = UI.List(supplies, 0, 24, width, 5 * SUPPLY_ROW + 4, { rowHeight = SUPPLY_ROW,
        build = function(row)
            row.icon = UI.ItemIcon(row, 42); row.icon:SetPoint("LEFT", 6, 0)
            row.name = UI.Text(row, 16, true); row.name:SetPoint("TOPLEFT", 58, -5); row.name:SetWidth(needX - 67)
            row.kind = UI.Text(row, 12, false, UI.MUTED); row.kind:SetPoint("BOTTOMLEFT", 59, 8); row.kind:SetWidth(needX - 67)
            row.need = UI.Text(row, 16); row.need:SetPoint("LEFT", needX - 2, 0); row.need:SetWidth(42)
            row.bags = UI.Text(row, 16); row.bags:SetPoint("LEFT", needX + 42, 0); row.bags:SetWidth(42)
            row.bank = UI.Text(row, 13); row.bank:SetPoint("LEFT", needX + 86, 0); row.bank:SetWidth(52)
            row.statusIcon = row:CreateTexture(nil, "ARTWORK"); row.statusIcon:SetSize(18, 18); row.statusIcon:SetPoint("LEFT", statusX - 2, 0)
            row.status = UI.Text(row, 13, false, nil, true); row.status:SetPoint("LEFT", statusX + 21, 0); row.status:SetSize(width - statusX - 62, 39)
            row.status:SetJustifyV("MIDDLE")
            row.countBox = UI.Edit(row, nil, nil, 38, nil, nil, true, 4); row.countBox:SetPoint("LEFT", needX - 5, 0); row.countBox:SetHeight(24)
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
            row.needBtn:SetPoint("BOTTOMLEFT", 58, 3); row.needBtn:SetSize(72, 19)
            UI.Tip(row.needBtn, "Required or recommended", "Required items count toward your readiness; recommended ones are listed but do not hold you back.")
            row.remove = R.FrameLook.Close(row, function() local pid = Active(); if pid and row.data then Y.SetItem(pid, row.data.item, 0) end end)
            row.remove:SetSize(20, 20); row.remove:SetPoint("RIGHT", -8, 0)
            row.swap = UI.IconButton(row, UI.Art("supplies"), 19, function(self)
                if not row.data then return end
                local pid, profile = Active()
                if not pid then return end
                local current, used, entries = row.data.item, {}, {}
                for _, req in ipairs(profile.items) do used[req.item] = true end
                for _, option in ipairs(Y.Alternatives(current)) do
                    if not used[option.item] and #entries < 10 then
                        entries[#entries + 1] = { text = option.name .. (option.bags and option.bags > 0 and (" · " .. option.bags .. " in bags") or ""),
                            action = function() Y.ReplaceSupply(pid, current, option.item) end }
                    end
                end
                if #entries == 0 then entries[1] = { text = "No verified alternatives ready", disabled = true } end
                UI.Menu(self, "Replace this supply", entries, 280)
            end, "Choose a substitute", "Use a verified item from the same supply category. The quantity and required status are kept.")
            row.swap:SetPoint("RIGHT", -32, 0)
            row.ah = UI.IconButton(row, R.PATH .. [[media\textures\npc-auctioneer]], 18, function()
                if row.data then local ok, why = Y.SearchAuction(row.data.item); if not ok then R.Print("%s", why) end end
            end, "Search at Auction House", "Puts this item's name into the open Auction House search box.")
            row.ah:SetPoint("RIGHT", -10, 0)
            row:HookScript("OnEnter", function(self)
                local d = self.data
                if not d or not GameTooltip then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(UI.Plain(UI.ItemName(d.item, d.name)), 1, .94, .80)
                GameTooltip:AddLine(d.need and "Required for the readiness score." or "Optional. This supply does not affect the readiness score.", .85, .80, .70, true)
                local options = Y.Alternatives(d.item)
                if #options > 0 then
                    GameTooltip:AddLine("Edit a saved profile to pick a substitute, such as " .. options[1].name .. ".", .85, .80, .70, true)
                end
                GameTooltip:AddLine("In bags now: " .. (d.bags or "unknown"), .85, .80, .70)
                if d.bank then
                    GameTooltip:AddLine("In bank: " .. d.bank .. " (read " .. UI.Ago(time() - (d.bankAge or 0)) .. (d.bankStale and ", may be out of date" or "") .. ")", .85, .80, .70)
                elseif d.bankPartial then GameTooltip:AddLine("Bank: some tabs were unavailable. Open your bank to refresh the list.", .85, .80, .70, true)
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
            row.swap:SetShown(P.editing and #Y.Alternatives(d.item) > 0)
            row.kind:SetTextColor(unpack(d.need and UI.GOLD or UI.MUTED))
            row.need:SetText(tostring(d.count))
            row.bags:SetText(d.bags and tostring(d.bags) or "?")
            row.bags:SetTextColor(unpack(d.status == "ready" and UI.GREEN or d.need and d.bags and UI.AMBER or UI.MUTED))
            row.bank:SetText(d.bank and (d.bank .. (d.bankStale and " old" or "")) or "?")
            row.bank:SetTextColor(unpack(d.bankStale and UI.AMBER or d.bank and UI.IVORY or UI.MUTED))
            local s = STATUS[d.status] or STATUS.unknown
            row.statusIcon:SetTexture(s[1]); row.status:SetText(StatusText(d)); row.status:SetTextColor(unpack(s[2]))
            row.need:SetShown(not P.editing); row.countBox:SetShown(P.editing); row.needBtn:SetShown(P.editing); row.remove:SetShown(P.editing)
            row.ah:SetShown(not P.editing and not d.unconfirmed and (d.status == "acquire" or d.status == "unknown"))
            if P.editing and not row.countBox:HasFocus() then row.countBox:SetText(tostring(d.count)) end
            -- the word says the state (never the highlight alone)
            (row.needBtn.text or row.needBtn):SetText(d.need and "Required" or "Optional")
            if row.needBtn.SetSelected then row.needBtn:SetSelected(d.need == true) end
            row.kind:SetShown(not P.editing)
        end,
        selected = function(d) return P.focusItem == d.item end,
        click = function(d) P.focusItem = not d.unconfirmed and P.focusItem ~= d.item and d.item or nil; W.Render({ selected = true }) end })
    P.lists = UI.Card(host, "", "supplies"); P.lists:SetPoint("TOPLEFT", actions, "BOTTOMLEFT", 0, -10); P.lists:SetSize(actionW, 130)
    P.listText = UI.Text(P.lists.body, 13, false, UI.MUTED, true); P.listText:SetPoint("TOPLEFT"); P.listText:SetSize(actionInner, 33)
    P.listText:SetJustifyV("TOP")
    P.list = UI.List(P.lists.body, 0, 36, actionInner, 62, { rowHeight = 29,
        build = function(row)
            row.icon = UI.ItemIcon(row, 24); row.icon:SetPoint("LEFT", 6, 0)
            row.name = UI.Text(row, 13, true); row.name:SetPoint("LEFT", 38, 0); row.name:SetWidth(actionInner - 53)
            UI.Tip(row, function(self) return self.data and UI.ItemName(self.data.item, self.data.name) end,
                function(self) return self.market end)
        end,
        paint = function(row, data)
            row.icon:SetItem(data.item, data.count, data.name)
            UI.Set(row.name, (data.upTo and "Up to " or "") .. data.count .. " × " .. UI.ItemName(data.item, data.name))
            if P.listMode == "shop" then
                local unit = Y.Estimate(data.item)
                row.market = (data.need and "Required" or "Optional")
                    .. (unit and (" · About " .. UI.Money(unit * data.count)) or "")
                    .. (data.upTo and "\nRefresh the bank reading for an exact shopping quantity." or "")
            else row.market = data.stale and "Older bank reading" or nil end
        end,
        selected = function(data) return data.item == P.focusItem end,
        click = function(data) P.focusItem = data.item; W.Render({ list = true }) end })
end

local function PaintList(e)
    P.lists:SetShown(P.listMode and true or false)
    if not P.listMode then return end
    local rows, description
    if P.listMode == "withdraw" then
        P.lists:SetTitle("Take from your bank")
        rows = e.withdraw
        description = #rows > 0 and "Take these items from your bank. The list updates as your bags change."
            or Y.Bank().known and "There are no recorded withdrawals for this profile." or "Open the bank to see which supplies you can withdraw."
    else
        P.lists:SetTitle("Buy or make")
        rows = e.shop
        local total, _, missing = Y.ShoppingCost(e.shop)
        if #rows == 0 then
            description = e.unknown > 0 and "Some item counts are unavailable." or "No purchases are indicated for this profile."
        else
            description = e.shoppingRequired .. " required · " .. e.shoppingOptional .. " optional"
            if total then
                description = description .. "\nMarket estimate: about " .. UI.Money(total) .. (missing > 0 and (" (" .. missing .. " unpriced)") or "")
            end
        end
    end
    UI.Set(P.listText, description)
    P.list:SetData(rows)
    P.list:SetShown(#rows > 0)
    P.lists:SetHeight(#rows > 0 and (86 + math.min(#rows, 2) * 29) or 78)
end

local function Render(dirty)
    local id, profile, suggested = Active()
    if suggested then P.editing = false end
    P.profile:Refresh()
    P.edit:Select(P.editing); P.edit:SetShown(id ~= nil); P.delete:SetShown(id ~= nil); P.keep:SetShown(suggested == true)
    P.returnProfile:SetShown(P.forInstance ~= nil)
    if P.confirmDelete and P.confirmDelete ~= id then P.confirmDelete = nil; P.delete:SetText("Delete") end
    P.settings:SetShown(P.editing)
    P.heads:ClearAllPoints(); P.heads:SetPoint("TOPLEFT", P.requirements.body, "TOPLEFT", 0, P.editing and -72 or 0)
    P.table:ClearAllPoints(); P.table:SetPoint("TOPLEFT", P.heads, "BOTTOMLEFT", 0, -4)
    local who = W.Who()
    local inst = P.forInstance or (profile.instance and A.Content.Instance(profile.instance))
    P.heroArt:SetInstance(inst)
    if not inst then P.heroArt:SetPainting(UI.Scene("camp"), 2, .48) end
    local preview = P.forInstance and ("Preparing for " .. P.forInstance.name .. " · preview")
    if P.forInstance and P.forInstance.levels and who.level and who.level < P.forInstance.levels[1] then
        preview = preview .. "\nRecommended from level " .. P.forInstance.levels[1]
    end
    UI.Set(P.heroLine, preview or suggested and "Supplies suggested for your level and class." or "Check your gear, bag space and supplies before leaving.")
    UI.Set(P.whoName, who.name)
    P.whoName:SetTextColor(unpack(UI.ClassColor(who.class)))
    UI.Set(P.whoMeta, (who.level and ("Level " .. who.level) or "") .. (who.className and (" " .. who.className) or ""))
    P.classBadge:SetTexture(UI.ClassBadge(who.class) or UI.Emblem("readiness"))
    if P.portraitCharacter ~= who.name or P.portraitRevision ~= A.portraitRevision then
        UI.CharacterPortrait(P.portrait, who)
        P.portraitCharacter, P.portraitRevision = who.name, A.portraitRevision
    end
    if P.editing then
        P.where:Refresh(); P.role:Refresh()
        if not P.nameBox:HasFocus() then P.nameBox:SetText(profile.name or "") end
        if not P.durBox:HasFocus() then P.durBox:SetText(profile.durability and tostring(profile.durability) or "") end
        if not P.slotBox:HasFocus() then P.slotBox:SetText(profile.freeSlots and tostring(profile.freeSlots) or "") end
    end
    local e = Y.Evaluate(profile)
    P.eval = e
    for _, row in ipairs(e.rows) do if row.item == P.focusItem and row.unconfirmed then P.focusItem = nil; break end end
    P.listMode = not P.editing and P.listKind
    if not P.editing and P.listKind == nil then
        P.listMode = #e.shop > 0 and "shop" or #e.withdraw > 0 and "withdraw" or nil
    end
    local counts = math.max(1, math.min(P.editing and 4 or 5, #e.rows))
    P.table:SetVisibleRows(counts)
    P.requirements:SetHeight(76 + counts * SUPPLY_ROW + (P.editing and 72 or 0))
    P.table:SetData(e.rows, P.editing and "Add supplies in the profile settings." or "This profile lists no supplies.")

    local headline, tone, percent = UI.ReadinessState(e)
    P.headline:SetText(headline); P.headline:SetTextColor(unpack(tone))
    P.dial:SetScore(percent, tone)
    local unknown = e.unknownRequired or 0
    local known = e.required - unknown
    local score = known > 0 and (e.met .. " of " .. known .. " checked requirements ready") or "No scored requirements"
    local detail = {}
    if unknown > 0 then detail[#detail + 1] = unknown .. " required unavailable" end
    if e.recommended > 0 then detail[#detail + 1] = e.recommendedMet .. " of " .. e.recommended .. " optional ready" end
    if #detail > 0 then score = score .. "\n" .. table.concat(detail, " · ") end
    P.subline:SetText(score)
    local checks, needed, missing, unreadable = {}, 0, 0, 0
    for _, row in ipairs(e.rows) do
        if row.need then
            needed = needed + 1
            if row.bags == nil or row.unconfirmed then unreadable = unreadable + 1
            elseif row.status ~= "ready" then missing = missing + 1 end
        end
    end
    if needed > 0 then
        local label = missing > 0 and (missing .. (missing == 1 and " required supply still needed" or " required supplies still needed"))
            or unreadable > 0 and "Supply check pending" or "Required supplies packed"
        checks[1] = { label = label, ok = missing == 0 and unreadable == 0, unknown = missing == 0 and unreadable > 0,
            detail = (needed - missing - unreadable) .. " of " .. needed .. " required supplies confirmed in your bags."
                .. (unreadable > 0 and (" " .. unreadable .. " could not be checked.") or "") }
    end
    for _, check in ipairs(e.checks) do checks[#checks + 1] = check end
    P.checkList:SetData(checks, "No individual checks configured.")
    -- Bank freshness
    local bank = Y.Bank()
    if not bank.known then
        P.bankLine:SetText("Open your bank to see which supplies it holds.")
        P.bankLine:SetTextColor(unpack(UI.AMBER))
    else
        P.bankLine:SetText(bank.pending and "Reading bank supplies…" or "Bank read " .. UI.Ago(time() - bank.age)
            .. (bank.partial and " · some tabs unread" or "") .. (bank.stale and ". Open your bank to refresh it." or "."))
        P.bankLine:SetTextColor(unpack(bank.stale and UI.AMBER or UI.MUTED))
    end
    P.ahBtn:SetEnabled(P.focusItem ~= nil or #e.shop > 0)
    P.withdrawBtn:SetText("Bank supplies" .. (#e.withdraw > 0 and (" (" .. #e.withdraw .. ")") or ""))
    P.shopBtn:SetText("Shopping list" .. (#e.shop > 0 and (" (" .. #e.shop .. " types)") or ""))
    PaintList(e)
end

W.Register("readiness", { label = "Readiness", icon = "reminderShow",
    tip = "What to bring: your bags, the bank as last seen, durability, bag space, keys and lockouts, against a profile you edit.",
    Build = Build, Render = Render,
    Shown = function(arg)
        P.forInstance = type(arg) == "table" and arg.instance and A.Content.Instance(arg.instance) or nil
        P.editing, P.focusItem, P.listKind = false, nil, nil
    end,
    Hidden = function() P.confirmDelete = nil; if P.delete then P.delete:SetText("Delete") end end })
