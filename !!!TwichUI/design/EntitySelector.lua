-- Shared item and spell selector. A compact card shows the current choice; search and results open as an overlay.
--   C.EntitySelector(parent, { kinds={"item","spell"}, width, prompt, value, onSelect(entity), onClear(),
--       suggestions() -> { {title, entries={ {kind,id,note} }} }, validate(entity) -> ok, reason, ctx })
--   entity = { kind="item"|"spell", id, name, link, icon, quality }  (loading=true while the game has no name yet)
-- Name search covers only a bounded set: suggestions, carried bags, the spellbook and entities resolved earlier this
-- session (plus whatever the client answers for an exact name). There is no catalog scan; anything else is found by
-- its ID or link. It never uses, buys, moves or saves anything: a dragged item goes straight back.
local R = TwichUI
local C, D = R.DesignComponents, R.DesignTheme

local HEIGHT, ROW_H, HEAD_H, VISIBLE = 54, 38, 24, 7
local MAX_RESULTS, MAX_SEEN, MAX_ID = 60, 100, 2147483647
local KIND_LABEL = { item = "Item", spell = "Spell" }
local EVENTS = { "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT", "SPELL_DATA_LOAD_RESULT" }

local requested, answered, missing = {}, {}, {}
local seen, seenOrder = {}, {}

local function Plain(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end
local function Text(v)
    v = Plain(v)
    if type(v) == "string" and v ~= "" then return v end
end
local function ValidID(id) return type(id) == "number" and id % 1 == 0 and id >= 1 and id <= MAX_ID end

-- Asked once per record. Returns false when the client offers no way to ask.
local function Request(kind, id)
    local api
    if kind == "item" then api = C_Item and C_Item.RequestLoadItemDataByID
    else api = C_Spell and C_Spell.RequestLoadSpellData end
    if not api then return false end
    if not requested[kind .. id] then requested[kind .. id] = true; api(id) end
    return true
end

-- false only when the game positively says there is no such record.
local function Exists(kind, id)
    if missing[kind .. id] then return false end
    if kind == "item" then
        if C_Item and C_Item.GetItemInfoInstant then return Plain(C_Item.GetItemInfoInstant(id)) ~= nil end
    elseif C_Spell and C_Spell.DoesSpellExist then
        return Plain(C_Spell.DoesSpellExist(id)) ~= false
    end
    return true
end

local function Remember(kind, id)
    local key = kind .. id
    if seen[key] then return end
    seen[key] = true
    seenOrder[#seenOrder + 1] = { kind = kind, id = id }
    if #seenOrder > MAX_SEEN then
        local old = table.remove(seenOrder, 1)
        seen[old.kind .. old.id] = nil
    end
end

-- What the game says now. state: "ok" | "loading" | "unavailable" | "unresolved" (answered without a name).
-- hint may carry name, link, icon already read from the bags or the spellbook.
local function Resolve(kind, id, hint)
    local e = { kind = kind, id = id }
    local name, link, icon, quality
    if kind == "item" then
        name = C_Item and C_Item.GetItemNameByID and Text(C_Item.GetItemNameByID(id))
        if C_Item and C_Item.GetItemInfo then
            local n, l = C_Item.GetItemInfo(id)
            name, link = name or Text(n), Text(l)
        end
        icon = C_Item and C_Item.GetItemIconByID and Plain(C_Item.GetItemIconByID(id))
        if not icon and C_Item and C_Item.GetItemInfoInstant then
            local _, _, _, _, instant = C_Item.GetItemInfoInstant(id)
            icon = Plain(instant)
        end
        quality = C_Item and C_Item.GetItemQualityByID and Plain(C_Item.GetItemQualityByID(id))
    else
        local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
        if info then name, icon = Text(info.name), Plain(info.iconID) end
        name = name or C_Spell and C_Spell.GetSpellName and Text(C_Spell.GetSpellName(id))
        icon = icon or C_Spell and C_Spell.GetSpellTexture and Plain(C_Spell.GetSpellTexture(id))
        link = C_Spell and C_Spell.GetSpellLink and Text(C_Spell.GetSpellLink(id))
        e.rank = C_Spell and C_Spell.GetSpellSubtext and Text(C_Spell.GetSpellSubtext(id))
    end
    if hint then
        link = link or Text(hint.link)
        name = name or not hint.placeholder and Text(hint.name) or link and link:match("|h%[(.-)%]|h")
        icon = icon or Plain(hint.icon)
    end
    e.link, e.icon, e.quality = link, icon or R.Icons.Path("gearComparison", 36), quality
    if name then
        e.name = name
        return e, "ok"
    end
    local state = "loading"
    if not Exists(kind, id) then state = "unavailable"
    elseif answered[kind .. id] or not Request(kind, id) then state = "unresolved" end
    e.loading, e.placeholder = state == "loading" or nil, true
    e.name = (state == "unavailable" and "Unavailable " or "Unloaded ") .. kind .. " " .. id
    return e, state
end

local function StateText(state, kind, id)
    if state == "loading" then return "Loading " .. kind .. " details..." end
    if state == "unavailable" then return ("The game has no %s with ID %d."):format(kind, id) end
    if state == "unresolved" then return ("The game sent no details for %s %d."):format(kind, id) end
end

local function QualityColor(quality)
    if type(quality) ~= "number" or not (C_Item and C_Item.GetItemQualityColor) then return end
    local r, g, b = C_Item.GetItemQualityColor(quality)
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then return r, g, b end
end

local function ShowTip(owner, entity)
    if not (GameTooltip and entity and entity.id) then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if entity.kind == "item" and GameTooltip.SetItemByID then GameTooltip:SetItemByID(entity.id)
    elseif entity.kind == "spell" and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(entity.id)
    else GameTooltip:SetText(entity.name or "", 1, 1, 1) end
    GameTooltip:Show()
end
local function HideTip(owner)
    if GameTooltip and GameTooltip:GetOwner() == owner then GameTooltip:Hide() end
end

local function ScanBags(out)
    if not (C_Container and C_Container.GetContainerItemInfo) then return end
    local have = {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and Plain(info.itemID)
            if id and not have[id] then
                have[id] = true
                out[#out + 1] = { kind = "item", id = id, note = "In your bags",
                    hint = { link = info.hyperlink, icon = info.iconFileID } }
            end
        end
    end
end

local function ScanSpellbook(out)
    local SB = C_SpellBook
    if not (SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo) then return end
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local have, count = {}, 0
    for line = 1, Plain(SB.GetNumSpellBookSkillLines()) or 0 do
        local info = SB.GetSpellBookSkillLineInfo(line)
        local offset, n = info and Plain(info.itemIndexOffset), info and Plain(info.numSpellBookItems)
        if offset and n then
            for index = offset + 1, offset + n do
                local entry = SB.GetSpellBookItemInfo(index, bank)
                local id = entry and Plain(entry.spellID)
                if id and not have[id] and count < 600 then
                    have[id], count = true, count + 1
                    out[#out + 1] = { kind = "spell", id = id, note = "In your spellbook",
                        hint = { name = entry.name, icon = entry.iconID } }
                end
            end
        end
    end
end

-- One shared hook: a shift-clicked link lands in the focused selector search box.
local focusedSearch, linkHooked
local function HookLinks()
    if linkHooked or not hooksecurefunc or not _G.ChatEdit_InsertLink then return end
    linkHooked = true
    hooksecurefunc("ChatEdit_InsertLink", function(link)
        link = Text(link)
        if link and focusedSearch and focusedSearch:IsVisible() and focusedSearch:HasFocus() then focusedSearch:SetText(link) end
    end)
end

local function Context(parent, opts)
    if opts.ctx then return opts.ctx end
    local f = parent
    while f do
        if f.centerWorkspace and f.ctx then return f.ctx end
        f = f:GetParent()
    end
    return R.QuietForged.Context(parent)
end

function C.EntitySelector(parent, opts)
    opts = opts or {}
    local ctx = Context(parent, opts)
    local accepts, kinds = {}, opts.kinds or { "item" }
    for _, kind in ipairs(kinds) do accepts[kind] = true end
    local noun = accepts.item and accepts.spell and "item or spell" or accepts.spell and "spell" or "item"
    local article = noun == "spell" and "a " or "an "
    local prompt = opts.prompt or ("Choose " .. article .. noun)
    local width = opts.width or 360

    local value, valueState
    local frame = C.Frame(ctx, "Button", parent)
    frame:SetSize(width, HEIGHT)
    -- a field sits among cards, so it wears their surface; the floating rim is kept for its popup
    if ctx.surface then ctx.surface(frame, "raised", "BACKGROUND", -4) else C.Floating(ctx, parent, frame) end
    frame:RegisterForClicks("LeftButtonUp")

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36); icon:SetPoint("LEFT", 10, 0)
    local title = C.Text(ctx, frame, "body", "")
    local detail = C.Text(ctx, frame, "supporting", "", "supportText")
    title:SetWordWrap(false); detail:SetWordWrap(false)

    local popup, search, status, scroll, content
    local rows, results = {}, {}
    local bagCache, spellCache
    local index, highlighted = 0, false
    local debounce, eventTimer
    local Paint, PaintResults, Build

    local function Cancel()
        if debounce then debounce:Cancel(); debounce = nil end
        if eventTimer then eventTimer:Cancel(); eventTimer = nil end
    end
    local function Close() if popup then popup:Hide() end end

    local function Valid(entity)
        if not opts.validate then return true end
        local ok, reason = opts.validate(entity)
        if ok == false then return false, reason or "This can't be used here." end
        return true
    end

    local change, clear
    -- in a narrow column the buttons shrink so the name keeps its room
    local narrow = width < 320
    local changeW, clearW = narrow and 70 or 88, narrow and 30 or 68
    change = C.Button(ctx, frame, "Choose", changeW, "secondary", function() frame:Open() end, 30)
    clear = C.Button(ctx, frame, narrow and "×" or "Clear", clearW, "secondary", function()
        value, valueState = nil, nil
        Close(); Paint()
        if opts.onClear then opts.onClear() end
    end, 30)

    Paint = function()
        local clearable = value ~= nil and opts.onClear ~= nil
        change:ClearAllPoints(); clear:ClearAllPoints()
        if clearable then
            clear:SetPoint("RIGHT", -10, 0); change:SetPoint("RIGHT", clear, "LEFT", -6, 0)
        else change:SetPoint("RIGHT", -10, 0) end
        clear:SetShown(clearable)
        change:SetLabel(value and "Change" or "Choose")
        local right = 10 + changeW + (clearable and clearW + 6 or 0) + 8
        title:ClearAllPoints(); title:SetPoint("TOPLEFT", 54, -9); title:SetPoint("RIGHT", -right, 0)
        detail:ClearAllPoints(); detail:SetPoint("TOPLEFT", 54, -30); detail:SetPoint("RIGHT", -right, 0)
        local text, tone = nil, "supportText"
        if value then
            local entity, state = Resolve(value.kind, value.id, value)
            value, valueState = entity, state
            icon:SetTexture(entity.icon)
            title:SetText(state == "loading" and "Loading..." or entity.name)
            local r, g, b = QualityColor(entity.quality)
            if r then title:SetTextColor(r, g, b) else title:SetTextColor(ctx:Color("bodyText")) end
            text = StateText(state, entity.kind, entity.id)
            if state == "unavailable" then tone = "error" end
            if not text then
                local ok, reason = Valid(entity)
                if not ok then text, tone = reason, "warning"
                else text = KIND_LABEL[entity.kind] .. (entity.rank and (" · " .. entity.rank) or "") .. " · ID " .. entity.id end
            end
        else
            icon:SetTexture(R.Icons.Path("gearComparison", 36))
            title:SetText(prompt); title:SetTextColor(ctx:Color("bodyText"))
            local room = (frame:GetWidth() or 0) - 54 - right   -- a narrow panel gets the short form, not a cut sentence
            text = room > 0 and room < 260 and "Name, link, ID or drop" or "Search by name, paste a link or ID, or drop one here"
        end
        detail:SetText(text); detail:SetTextColor(ctx:Color(tone))
    end

    local function Choose(entry)
        if not entry or not entry.entity or entry.state == "unavailable" then return end
        local ok, reason = Valid(entry.entity)
        if not ok then status:SetText(reason); status:SetTextColor(ctx:Color("warning")); return end
        value = entry.entity
        Remember(value.kind, value.id)
        Close(); Paint()
        if R.UIFeedback then R.UIFeedback.Play("select") end
        if opts.onSelect then opts.onSelect(value) end
    end

    -- Returns true when the cursor held something (whether or not it could be used).
    local function TakeCursor()
        if not GetCursorInfo then return false end
        local what, a, b, c = GetCursorInfo()
        if not what then return false end
        local kind, id, link
        if what == "item" then kind, id, link = "item", Plain(a), Plain(b)
        elseif what == "spell" then kind, id = "spell", Plain(c) end
        if not (kind and accepts[kind] and ValidID(id)) then
            detail:SetText("That can't be used here. Drop " .. article .. noun .. ".")
            detail:SetTextColor(ctx:Color("warning"))
            if status then status:SetText(detail:GetText()); status:SetTextColor(ctx:Color("warning")) end
            return true
        end
        ClearCursor()
        local entity, state = Resolve(kind, id, { link = link })
        local ok, reason = Valid(entity)
        if not ok then
            detail:SetText(reason); detail:SetTextColor(ctx:Color("warning"))
            return true
        end
        if not status then Build() end
        Choose({ entity = entity, state = state })
        return true
    end

    local function Suggested()
        return opts.suggestions and opts.suggestions() or {}
    end

    -- ID, link, or name. Returns a list of { header } / { entity, state, note } and a status line.
    local function Query(text)
        local out, count, listed = {}, 0, {}
        local function Add(kind, id, note, hint, header)
            local key = kind .. id
            if count >= MAX_RESULTS or listed[key] or not accepts[kind] or not ValidID(id) then return end
            listed[key] = true
            if header and header.pending then out[#out + 1] = { header = header.title }; header.pending = false end
            local entity, state = Resolve(kind, id, hint)
            out[#out + 1] = { entity = entity, state = state, note = note }
            count = count + 1
        end
        local function Source(kind)
            if kind == "item" then
                if not bagCache then bagCache = {}; ScanBags(bagCache) end
                return bagCache
            end
            if not spellCache then spellCache = {}; ScanSpellbook(spellCache) end
            return spellCache
        end

        if text == "" then
            for _, section in ipairs(Suggested()) do
                local header = { title = section.title, pending = true }
                for _, e in ipairs(section.entries or {}) do Add(e.kind, e.id, e.note, nil, header) end
            end
            for _, kind in ipairs(kinds) do
                local header = { title = kind == "item" and "In your bags" or "In your spellbook", pending = true }
                for _, e in ipairs(Source(kind)) do Add(e.kind, e.id, e.note, e.hint, header) end
            end
            return out, count == 0 and ("Nothing to list yet. Paste " .. article .. noun .. " link or ID.")
                or "Type to search. Uncarried items need an ID or link."
        end

        local linkKind, linkID
        linkID = tonumber(text:match("|Hitem:(%d+)") or text:match("^item:(%d+)"))
        if linkID then linkKind = "item"
        else
            linkID = tonumber(text:match("|Hspell:(%d+)") or text:match("^spell:(%d+)"))
            if linkID then linkKind = "spell" end
        end
        if linkKind then
            if not accepts[linkKind] then return out, "That is " .. (linkKind == "item" and "an item" or "a spell") .. " link; choose " .. article .. noun .. "." end
            Add(linkKind, linkID, "From the link")
            return out, out[1] and StateText(out[1].state, linkKind, linkID) or "Press Enter to use it."
        end
        local number = tonumber(text:match("^(%d+)$"))
        if number then
            if not ValidID(number) then return out, "That number is not a valid ID." end
            for _, kind in ipairs(kinds) do
                if Exists(kind, number) then Add(kind, number, "Matches ID " .. number) end
            end
            if count == 0 then return out, "Unavailable: nothing has ID " .. number .. "." end
            if count > 1 then return out, "That ID is both an item and a spell. Choose which you mean.", true end
            return out, StateText(out[1].state, out[1].entity.kind, number) or "Press Enter to use it."
        end

        local needle = text:lower()
        local names = {}
        local function Match(kind, id, note, hint)
            if not accepts[kind] or listed[kind .. id] or count >= MAX_RESULTS then return end
            -- the bag link or spellbook name rules most candidates out without asking the client
            local early = hint and (Text(hint.name) or Text(hint.link) and Plain(hint.link):match("|h%[(.-)%]|h"))
            if early and not early:lower():find(needle, 1, true) then return end
            local entity, state = Resolve(kind, id, hint)
            if state == "ok" and entity.name:lower():find(needle, 1, true) then
                Add(kind, id, note, hint)
                local key = entity.name:lower()
                names[key] = (names[key] or 0) + 1
            end
        end
        for _, section in ipairs(Suggested()) do
            for _, e in ipairs(section.entries or {}) do Match(e.kind, e.id, e.note) end
        end
        for _, kind in ipairs(kinds) do
            for _, e in ipairs(Source(kind)) do Match(e.kind, e.id, e.note, e.hint) end
        end
        for _, e in ipairs(seenOrder) do Match(e.kind, e.id, "Used earlier") end
        -- an exact name the client itself can answer (it knows only what it has loaded)
        if accepts.item and C_Item and C_Item.GetItemInfo then
            local _, link = C_Item.GetItemInfo(text)
            local id = Text(link) and tonumber(Plain(link):match("item:(%d+)"))
            if id then Match("item", id, "Known item", { link = link }) end
        end
        if accepts.spell and C_Spell and C_Spell.GetSpellInfo then
            local info = C_Spell.GetSpellInfo(text)
            local id = info and Plain(info.spellID)
            if id then Match("spell", id, "Known spell") end
        end
        if count == 0 then
            return out, accepts.item and "No match. Uncarried items are found only by ID or link."
                or "No match among your spells. Try a spell ID or link."
        end
        for _, n in pairs(names) do
            if n > 1 then return out, "Several share a name (ranks or variants). Check before choosing." end
        end
        return out, count >= MAX_RESULTS and "Showing the first matches; type more to narrow them." or (count == 1 and "1 match" or count .. " matches")
    end

    local function PaintHighlight()
        for _, row in ipairs(rows) do
            if row:IsShown() and row.skin then row.skin:SetSelected(highlighted and row.index == index) end
        end
    end

    local function Row(i)
        if rows[i] then return rows[i] end
        local row = C.Frame(ctx, "Button", content)
        row.skin = C.RowState(ctx, row, {})
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(28, 28); row.icon:SetPoint("LEFT", 8, 0)
        row.name = C.Text(ctx, row, "body", "")
        row.name:SetPoint("TOPLEFT", 44, -3); row.name:SetPoint("RIGHT", -66, 0); row.name:SetWordWrap(false)
        row.note = C.Text(ctx, row, "supporting", "", "supportText")
        row.note:SetPoint("TOPLEFT", 44, -20); row.note:SetPoint("RIGHT", -8, 0); row.note:SetWordWrap(false)
        row.kind = C.Text(ctx, row, "supporting", "", "supportText"); row.kind:SetPoint("TOPRIGHT", -10, -4)
        row.header = C.Text(ctx, row, "controlLabel", "", "accentText"); row.header:SetPoint("BOTTOMLEFT", 8, 4)
        row:SetScript("OnClick", function(self) Choose(self.entry) end)
        row:HookScript("OnEnter", function(self) if self.entry and self.entry.entity then ShowTip(self, self.entry.entity) end end)
        row:HookScript("OnLeave", HideTip)
        row:HookScript("OnHide", HideTip)
        rows[i] = row
        return row
    end

    PaintResults = function(reset)
        if not (popup and popup:IsShown()) then return end
        local text = (search:GetText() or ""):match("^%s*(.-)%s*$")
        local message, ambiguous
        results, message, ambiguous = Query(text)
        local rowWidth = popup:GetWidth() - 28
        local y = 0
        for i, entry in ipairs(results) do
            local row = Row(i)
            local head = entry.header ~= nil
            local h = head and HEAD_H or ROW_H
            row.entry, row.index = entry, i
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -y); row:SetSize(rowWidth, h)
            row:EnableMouse(not head)
            row.header:SetShown(head); row.icon:SetShown(not head); row.name:SetShown(not head)
            row.note:SetShown(not head); row.kind:SetShown(not head)
            if head then
                row.header:SetText(entry.header)
            else
                local entity = entry.entity
                row.icon:SetTexture(entity.icon)
                row.name:SetText(entry.state == "loading" and "Loading..." or entity.name)
                local ok, reason = Valid(entity)
                local r, g, b = QualityColor(entity.quality)
                if entry.state == "unavailable" or not ok then row.name:SetTextColor(ctx:Color("disabledForeground"))
                elseif r then row.name:SetTextColor(r, g, b)
                else row.name:SetTextColor(ctx:Color("bodyText")) end
                local note = not ok and reason or StateText(entry.state, entity.kind, entity.id) or entry.note or ""
                if entity.rank then note = entity.rank .. (note ~= "" and (" · " .. note) or "") end
                row.note:SetText(note)
                row.note:SetTextColor(ctx:Color(ok and "supportText" or "warning"))
                row.kind:SetText(#kinds > 1 and KIND_LABEL[entity.kind] or "")
            end
            row:Show()
            y = y + h
        end
        for i = #results + 1, #rows do rows[i].entry = nil; rows[i]:Hide() end
        content:SetSize(rowWidth, math.max(1, y))
        status:SetText(message); status:SetTextColor(ctx:Color("supportText"))
        if reset then
            index, highlighted = 0, false
            for i, entry in ipairs(results) do if entry.entity then index = i; break end end
            if ambiguous then index = 0 end -- Enter must not pick one of two meanings
            highlighted = text ~= "" and index > 0
            scroll:SetVerticalScroll(0)
            local view = math.max(ROW_H * 2, math.min(ROW_H * VISIBLE, y))
            scroll:SetHeight(view)
            popup:SetHeight(78 + view + 8)
            C.PlaceFloating(popup, frame)
        end
        scroll:RequestLayout()
        PaintHighlight()
    end

    local function Step(delta)
        local at = index + delta
        while results[at] and not results[at].entity do at = at + delta end
        if not results[at] then return end
        index, highlighted = at, true
        local y = 0
        for i = 1, at - 1 do y = y + (results[i].header and HEAD_H or ROW_H) end
        local offset, view = scroll:GetVerticalScroll(), scroll:GetHeight()
        if y < offset then scroll:SetVerticalScroll(y)
        elseif y + ROW_H > offset + view then scroll:SetVerticalScroll(y + ROW_H - view) end
        PaintHighlight()
    end

    -- Item and spell records arrive late: one coalesced repaint, only while something visible waits for them.
    local function DataArrived(event, id, success)
        id = Plain(id)
        local kind = event == "ITEM_DATA_LOAD_RESULT" and "item" or event == "SPELL_DATA_LOAD_RESULT" and "spell"
        if kind and id then
            if success == false then missing[kind .. id] = true else answered[kind .. id] = true end
        end
        if eventTimer or not (C_Timer and C_Timer.NewTimer) then return end
        eventTimer = C_Timer.NewTimer(0.1, function()
            eventTimer = nil
            if not frame:IsVisible() then return end
            Paint()
            if popup and popup:IsShown() then PaintResults(false) end
        end)
    end

    Build = function()
        if popup then return end
        local host = parent
        while host:GetParent() and host:GetParent() ~= UIParent do host = host:GetParent() end
        popup = C.Floating(ctx, host)
        popup:SetWidth(math.max(360, math.min(520, width)))
        popup:SetHeight(78 + ROW_H * VISIBLE + 8)
        popup:EnableMouse(true); popup:SetClampedToScreen(true); popup:Hide()
        ctx.popups[#ctx.popups + 1] = popup
        local inner = popup:GetWidth() - 16
        search = C.Input(ctx, popup, inner, "", function(_, _, user)
            if debounce then debounce:Cancel(); debounce = nil end
            if user and C_Timer and C_Timer.NewTimer then
                debounce = C_Timer.NewTimer(0.15, function() debounce = nil; PaintResults(true) end)
            else PaintResults(true) end
        end)
        search:SetPoint("TOPLEFT", 8, -8)
        search:SetMaxLetters(512)
        local hint = C.Text(ctx, search, "body", "Name, link or ID", "supportText")
        hint:SetPoint("LEFT", 10, 0)
        search:HookScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)
        search:HookScript("OnEditFocusGained", function(self) focusedSearch = self end)
        search:HookScript("OnEditFocusLost", function(self) if focusedSearch == self then focusedSearch = nil end end)
        search:SetScript("OnArrowPressed", function(_, key)
            if key == "UP" then Step(-1) elseif key == "DOWN" then Step(1) end
        end)
        search:SetScript("OnEnterPressed", function()
            if debounce then debounce:Cancel(); debounce = nil; PaintResults(true) end
            if results[index] then Choose(results[index]) end
        end)
        search:SetScript("OnEscapePressed", Close)
        search:SetScript("OnReceiveDrag", TakeCursor)
        search:HookScript("OnMouseDown", function() if GetCursorInfo and GetCursorInfo() then TakeCursor() end end)
        status = C.Text(ctx, popup, "supporting", "", "supportText")
        status:SetPoint("TOPLEFT", 10, -44); status:SetWidth(inner - 4); status:SetWordWrap(true)
        status:SetMaxLines(2); status:SetJustifyV("TOP")
        scroll, content = C.Scroll(ctx, popup)
        scroll:SetPoint("TOPLEFT", 8, -78)
        scroll:SetSize(popup:GetWidth() - 28, ROW_H * VISIBLE)
        -- set before the dismissal hook below, which layers on top of it
        popup:SetScript("OnEvent", function(_, event, id, success)
            if event == "GLOBAL_MOUSE_DOWN" then return end
            if event == "BAG_UPDATE_DELAYED" then bagCache = nil end
            DataArrived(event, id, success)
        end)
        C.BindFloatingDismissal(ctx, popup, frame, Close)
        popup:HookScript("OnShow", function(self)
            for _, event in ipairs(EVENTS) do pcall(self.RegisterEvent, self, event) end
            pcall(self.RegisterEvent, self, "BAG_UPDATE_DELAYED")
        end)
        popup:HookScript("OnHide", function(self)
            for _, event in ipairs(EVENTS) do pcall(self.UnregisterEvent, self, event) end
            pcall(self.UnregisterEvent, self, "BAG_UPDATE_DELAYED")
            Cancel(); bagCache, spellCache = nil, nil
            if search then search:ClearFocus() end
        end)
    end

    function frame:Open()
        Build()
        if popup:IsShown() then return true end
        if not self:IsVisible() then return false end
        HookLinks()
        search:SetText("")
        C.PlaceFloating(popup, self)
        C.OpenFloating(ctx, popup, self, "popup"); ctx:Refresh(popup)
        PaintResults(true)
        search:SetFocus()
        return true
    end
    function frame:Close() Close() end
    function frame:SetValue(entity)
        if entity and accepts[entity.kind] and ValidID(entity.id) then
            value = { kind = entity.kind, id = entity.id, name = not entity.placeholder and entity.name or nil, link = entity.link, icon = entity.icon }
        else value = nil end
        valueState = nil
        Paint()
    end
    function frame:GetValue() return value, valueState end
    function frame:Refresh()
        Paint()
        if popup and popup:IsShown() then PaintResults(false) end
    end
    function frame:SetQuery(text)
        if not self:Open() then return false end
        search:SetText(text or "")
        if debounce then debounce:Cancel(); debounce = nil end
        PaintResults(true)
        return true
    end
    function frame:ReviewDetails()
        local count = 0
        for _, entry in ipairs(results) do if entry.entity then count = count + 1 end end
        return { open = popup ~= nil and popup:IsShown(), query = search and search:GetText() or "", results = count,
            status = status and status:GetText() or "", state = valueState or "empty", id = value and value.id }
    end

    frame:SetScript("OnClick", function(self) if not TakeCursor() then self:Open() end end)
    frame:SetScript("OnReceiveDrag", TakeCursor)
    frame:HookScript("OnEnter", function(self) if value and valueState == "ok" then ShowTip(self, value) end end)
    frame:HookScript("OnLeave", HideTip)
    frame:SetScript("OnEvent", function(_, event, id, success) DataArrived(event, id, success) end)
    frame:HookScript("OnShow", function(self)
        for _, event in ipairs(EVENTS) do pcall(self.RegisterEvent, self, event) end
        Paint()
    end)
    frame:HookScript("OnHide", function(self)
        for _, event in ipairs(EVENTS) do pcall(self.UnregisterEvent, self, event) end
        HideTip(self); Cancel(); Close()
    end)
    if frame:IsVisible() then
        for _, event in ipairs(EVENTS) do pcall(frame.RegisterEvent, frame, event) end
    end
    ctx:Bind(frame, Paint)
    if opts.value then frame:SetValue(opts.value) else Paint() end
    return frame
end
