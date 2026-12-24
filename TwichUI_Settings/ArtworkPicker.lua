-- Shared Settings artwork chooser.
-- Open stages copied refs; only OnApply accepts a change. No feature store is read here.
local R = TwichUI
local IP = {}
R.SettingsArtworkPicker = IP

local WIDTH, HEIGHT, PAD, GAP = 512, 668, 16, 8
local SIDEBAR_W = 144
local TILE, THUMB, COLS = 94, 74, 3
local GRID_W = COLS * TILE + (COLS - 1) * GAP
local PANE_TOP, PANE_H = 122, 362
local NAME = "TwichUIArtworkPicker"

-- A small picture standing for each category in the sidebar (catalog ids), so the list reads at a glance.
local CATEGORY_ART = {
    ["Equipment"] = "reminder-lion-shield", ["Buffs & Effects"] = "reminder-arcane-sigil", ["Supplies"] = "reminder-health-potion",
    ["Character"] = "reminder-low-health", ["Adventure"] = "reminder-marked-map", ["General"] = "reminder-bronze-bell",
}

local f, session
local C, Q = R.DesignComponents, R.QuietForged
local function Wg() return R.SettingsWidgets end
local function Text(parent, kind, size)
    if C then
        local role = ({ heading = "sectionTitle", title = "windowTitle", small = "supporting" })[kind] or "body"
        local color = (kind == "title" or kind == "heading") and "titleText" or kind == "small" and "supportText" or "bodyText"
        local ctx = Q.Context(parent)
        local text = C.Text(ctx, parent, role, "", color)
        if size then ctx:Bind(parent, function() ctx:Font(text, role, color, size) end) end
        return text
    end
    local text = Wg().Text(parent, kind == "title" and "heading" or kind)
    if size then R.SettingsMaterial.ReminderFont(text, size, kind == "heading" or kind == "title") end
    return text
end

local function Button(parent, label, width, kind, click, height)
    if C then
        if kind == "tab" then return C.Tab(Q.Context(parent), parent, label, width, click, height) end
        return C.Button(Q.Context(parent), parent, label, width, kind, click, height)
    end
    local W, M = Wg(), R.SettingsMaterial
    local b = kind == "tab" and M.Segment(parent, label, width, click)
        or W.Button(parent, label, width, kind, click)
    if kind ~= "tab" then M.ReminderControl(b, kind == "primary" and "confirmation" or "action") end
    b:SetHeight(height)
    return b
end

local function Tip(owner, title, body)
    if C then
        return C.Tooltip(Q.Context(owner), owner, { title = title, text = body })
    end
    R.Interact.Tip(owner, title, body, "ANCHOR_TOP")
end

local function Panel(frame, kind)
    if Q then Q.Panel(frame, kind) else R.SettingsMaterial.PanelFace(frame, kind == "well" and "espresso" or "card") end
end
local function G() return R.Artwork end
local function Same(a, b) return a and b and a.kind == b.kind and a.id == b.id end
local function Ref(entry) return entry and (entry.ref or entry) end

function IP.Shown() return f ~= nil and f:IsShown() end
function IP.Frame() return f end
function IP.State(owner)
    if not session or (owner and session.owner ~= owner) then return nil end
    local c = session.candidate
    return { owner = session.owner, key = session.key, token = session.token, candidate = c and { kind = c.kind, id = c.id }, source = session.source, category = session.category, query = f and f.search:GetText() or "" }
end
function IP.Candidate() local s = IP.State(); return s and s.candidate end
function IP.Source() return session and session.source end

---------------------------------------------------------------------------
-- Pictures
---------------------------------------------------------------------------
-- A catalog entry or an item drawn into `tex` at `size` units (the art keeps its aspect; an item's icon is a square).
local function Draw(tex, candidate, size)
    local ok
    if candidate and candidate.kind == "automatic" and session and session.opts.automatic then
        session.opts.automatic.Draw(tex, size)
        return
    end
    if candidate then ok = G().Draw(tex, Ref(candidate), size) end
    if not ok and candidate and session then
        local fallback = session.opts.fallback or session.opts.automatic
        if fallback then fallback.Draw(tex, size); return false end
    end
    if not ok then
        if not G().Draw(tex, { kind = "art", id = "reminder-breastplate" }, size) then
            R.Icons.Apply(tex, "reminders", size)
        end
        tex:SetAlpha(candidate and 1 or .55)
    end
    return ok
end
IP.Draw = Draw

---------------------------------------------------------------------------
-- The details strip: what the candidate is, and where it comes from
---------------------------------------------------------------------------
local requested = {}
local function Plain(v) if v == nil or (issecretvalue and issecretvalue(v)) then return nil end return v end
local function ItemInfo(id)
    if not id or not C_Item then return nil, "loading" end
    local name = C_Item.GetItemNameByID and Plain(C_Item.GetItemNameByID(id))
    if type(name) == "string" and name ~= "" then return name, "ok" end
    if C_Item.GetItemInfoInstant and Plain((C_Item.GetItemInfoInstant(id))) == nil and (requested[id] or 0) >= 2 then return nil, "missing" end
    if (requested[id] or 0) < 2 and C_Item.RequestLoadItemDataByID then
        requested[id] = (requested[id] or 0) + 1; C_Item.RequestLoadItemDataByID(id)
    end
    return nil, "loading"
end
local function Details()
    local d, c = f.details, session and session.candidate
    local ready = Draw(d.thumb, c, 64)
    local entry = c and G().Get(c)
    if not c then
        d.name:SetText("Nothing chosen")
        d.line:SetText(session and session.source == "game" and "Name an item to use its icon." or "Choose a picture from the list.")
        d.source:SetText("")
    elseif c.kind == "automatic" then
        d.name:SetText(session.opts.automatic.name); d.line:SetText(""); d.source:SetText("Automatic")
    elseif c.kind == "item" then
        local name, state = ItemInfo(c.id)
        d.name:SetText(name or ("Item " .. c.id))
        d.line:SetText(state == "ok" and ("Item " .. c.id) or state == "missing" and "The game has no such item. Check the number." or "Loading the item's details...")
        d.source:SetText("Game icon")
    elseif entry and ready then
        d.name:SetText(entry.name); d.line:SetText(entry.description or ""); d.source:SetText(entry.category .. " · TwichUI artwork")
    else
        local fallback = session.opts.fallback or session.opts.automatic
        d.name:SetText(fallback and ("Artwork unavailable — showing " .. fallback.name) or "Artwork unavailable")
        d.line:SetText("Choose another picture to replace it."); d.source:SetText("TwichUI artwork")
    end
    f.apply:SetEnabled(c ~= nil and (c.kind == "item" or c.kind == "automatic" or (entry ~= nil and ready)))
end

---------------------------------------------------------------------------
-- The artwork pane: categories, search and the grid
---------------------------------------------------------------------------
local function SelectTile(tile)
    if not (session and tile.entry) then return end
    session.candidate = G().Check(tile.entry.ref)
    for _, t in ipairs(f.tiles) do t:SetSelected(t.entry ~= nil and t:IsShown() and Same(Ref(t.entry), session.candidate) == true) end
    Details()
end

local function Tile(i)
    if f.tiles[i] then return f.tiles[i] end
    local t
    if C and R.SettingsCenter and R.SettingsCenter.Components then
        t = R.SettingsCenter.Components.QuietCard(f.content, 0, 0, TILE, TILE, SelectTile)
    else
        t = Button(f.content, "", TILE, "tab", SelectTile, TILE)
    end
    t.thumb = t:CreateTexture(nil, "ARTWORK")
    t.thumb:SetPoint("CENTER", 0, 0)
    if C then
        Tip(t, function(self) return self.entry and self.entry.name end,
            function(self) return self.entry and self.entry.description end)
    else
        Tip(t, nil, function(self) return self.entry and self.entry.description end)
    end
    f.tiles[i] = t
    return t
end

local function Fill()
    if not session then return end
    local list = G().Search(f.search:GetText(), session.category)
    f.count = #list
    f.empty:SetShown(#list == 0)
    f.showAll:SetShown(#list == 0)
    f.content:SetHeight(#list == 0 and 102 or math.ceil(#list / COLS) * (TILE + GAP) - GAP + 4)
    for i, entry in ipairs(list) do
        local t = Tile(i)
        t.entry = entry
        if t.twichuiTip then t.twichuiTip.title = entry.name end
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", f.content, "TOPLEFT", 2 + col * (TILE + GAP), -2 - row * (TILE + GAP))
        Draw(t.thumb, entry.ref, THUMB)
        t:SetSelected(session.candidate ~= nil and Same(entry.ref, session.candidate))
        t:Show()
    end
    for i = #list + 1, #f.tiles do
        f.tiles[i].entry = nil
        f.tiles[i]:SetSelected(false)
        f.tiles[i]:Hide()
    end
    if f.fitRail then f.fitRail(f.content:GetHeight()) end
    if f.scroll.RequestLayout then f.scroll:RequestLayout() end
end

local function Categories()
    for _, b in ipairs(f.cats) do
        b:SetSelected(session ~= nil and b.category == session.category)
    end
end

local function Query()
    f.searchHint:SetShown(f.search:GetText() == "" and not f.search:HasFocus())
end

function IP.SetCategory(category)
    if not session then return end
    session.category = category
    Categories()
    Fill()
    f.scroll:SetVerticalScroll(0)
end

function IP.SetQuery(text)
    if not f then return end
    f.search:SetText(text or "")
    Query()
    Fill()
    f.scroll:SetVerticalScroll(0)
end

---------------------------------------------------------------------------
-- The game icons pane
---------------------------------------------------------------------------
local function TakeItem(text)
    local id = type(text) == "string" and tonumber(text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$"))
    local ref = id and G().Check({ kind = "item", id = id })
    id = ref and ref.id
    if not id then
        IP.Say("That isn't an item ID. Type the number from the item's link, paste the link, or drop the item on the box.", "warn")
        return
    end
    IP.Say("")
    f.itemBox:SetText("")
    f.itemBox:ClearFocus()
    if session then session.candidate = ref end
    IP.Refresh()
end
IP.TakeItem = TakeItem

local function ItemPane()
    local c = session and session.candidate
    local item = c and c.kind == "item" and c
    Draw(f.itemThumb, item, 64)
    local line, tone = "No item chosen yet.", "quiet"
    if item then
        local name, state = ItemInfo(item.id)
        if state == "ok" then line, tone = ("%s (item %d)"):format(name, item.id), "ok"
        elseif state == "missing" then line, tone = ("The game has no item %d. Check the number."):format(item.id), "warn"
        else line, tone = ("Item %d: loading its details..."):format(item.id), nil end
    end
    f.itemInfo:SetText(line)
    if Q then
        local role = tone == "warn" and "error" or tone == "ok" and "success" or "supportText"
        f.itemInfo:SetTextColor(Q.Context(f):Color(role))
    else
        local W = Wg(); W.Color(f.itemInfo, tone == "warn" and W.pal.danger.text or (tone == "ok" and W.pal.sage or (tone == "quiet" and W.pal.stone or W.pal.textDim)))
    end
end

---------------------------------------------------------------------------
-- Source tabs
---------------------------------------------------------------------------
function IP.SetSource(source)
    if not (f and session) then return end
    session.source = source
    if f.tabs then f.tabs:SetValue(source)
    else f.tabArt:SetSelected(source == "art"); f.tabGame:SetSelected(source == "game") end
    f.artPane:SetShown(source == "art")
    f.gamePane:SetShown(source == "game")
    if source == "art" then Fill() end
    IP.Refresh()
end

function IP.Refresh()
    if not (f and session) then return end
    Details()
    if session.source == "game" then ItemPane() end
    if session.source == "art" then
        for _, t in ipairs(f.tiles) do
            if t:IsShown() then t:SetSelected(t.entry ~= nil and session.candidate ~= nil and Same(Ref(t.entry), session.candidate)) end
        end
    end
end

function IP.Say(text, tone)
    if not f then return end
    f.say:SetText(text or "")
    if Q then
        f.say:SetTextColor(Q.Context(f):Color(tone == "warn" and "error" or "supportText"))
    else
        local W = Wg()
        W.Color(f.say, tone == "warn" and W.pal.danger.text or W.pal.textDim)
    end
end

---------------------------------------------------------------------------
-- Choosing and closing
---------------------------------------------------------------------------
-- Away, writing nothing. The page draws its preview again (the companion place is the picker's until then).
local closingReason, notifying
local function FinishClose(reason)
    local old = session
    session, closingReason, requested = nil, nil, {}
    if f then
        f.search:ClearFocus(); f.itemBox:ClearFocus()
        f:UnregisterEvent("GET_ITEM_INFO_RECEIVED"); f:UnregisterEvent("ITEM_DATA_LOAD_RESULT")
        f:UnregisterEvent("DISPLAY_SIZE_CHANGED"); f:UnregisterEvent("UI_SCALE_CHANGED")
    end
    if not old then return end
    if not C then R.SettingsMaterial.RestoreCompanionAnchor() end
    if old.opts.OnClosed then
        notifying = true
        local ok, err = pcall(old.opts.OnClosed, reason)
        notifying = nil
        if not ok and R.Fault then R.Fault("settings artwork picker close", err) end
    end
end
local function Current(current)
    if not current.owner:IsVisible() then return false end
    local ok, valid = pcall(current.opts.IsCurrent)
    if not ok and R.Fault then R.Fault("settings artwork picker owner", valid) end
    return ok and valid == true
end
function IP.Close(owner, reason)
    if not session or (owner and session.owner ~= owner) then return false end
    closingReason = reason or "cancelled"
    if IP.Shown() then f:Hide() else FinishClose(closingReason) end
    return true
end
function IP.Cancel() return IP.Close(nil, "cancelled") end
function IP.Apply(owner)
    if not (IP.Shown() and session and session.candidate) or (owner and owner ~= session.owner) then return false, "not_open" end
    if session.applying then return false, "refused" end
    local current = session
    if not Current(current) then IP.Close(current.owner, "invalidated"); return false, "stale_owner" end
    local candidate = G().Check(current.candidate)
    if not candidate then IP.Say("Please choose a picture.", "warn"); return false, "invalid_ref" end
    if candidate.kind ~= "item" and candidate.kind ~= "automatic" then
        local ready = G().Get(candidate) and G().Draw(f.details.thumb, candidate, 64)
        if not ready then IP.Refresh(); IP.Say("Artwork unavailable.", "warn"); return false, "invalid_ref" end
    end
    current.applying = true
    local called, accepted, why = pcall(current.opts.OnApply, candidate)
    current.applying = false
    if not called and R.Fault then R.Fault("settings artwork picker", accepted) end
    if session ~= current then return called and accepted == true end
    if not called or accepted ~= true then IP.Say(called and (why or "Could not apply this picture.") or "Could not apply this picture.", "warn"); return false, "refused" end
    IP.Close(current.owner, "applied")
    return true
end

-- Keep the complete logical layout (including the details and footer) and
-- fit the whole surface to the available screen. Dock only when the side
-- fits at the resulting scale; a centred overlay is always reachable.
local function Place()
    if not C then R.SettingsMaterial.PlaceCompanion(f); return end
    local anchor = R.SettingsAnchor and R.SettingsAnchor()
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local parentScale = UIParent:GetEffectiveScale()
    local scale = anchor and anchor:GetEffectiveScale() / parentScale or 1
    f:SetScale(math.min(scale, math.max(1, sw-24)/WIDTH, math.max(1, sh-24)/HEIGHT))
    if anchor and type(anchor:GetLeft()) == "number" and type(anchor:GetRight()) == "number" then
        local _, _, _, _, left, right = C.FloatingSpace(f, anchor, 12)
        if right >= WIDTH then f.placement = C.PlaceFloating(f, anchor, "right", 12); return end
        if left >= WIDTH then f.placement = C.PlaceFloating(f, anchor, "left", 12); return end
    end
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER")
    f.placement = "overlay"
end

local function Build()
    local W, M = Wg(), R.SettingsMaterial
    f = CreateFrame("Frame", NAME, UIParent)
    f.companionHeight = HEIGHT
    f:SetSize(WIDTH, HEIGHT)
    f:SetFrameStrata(C and "FULLSCREEN_DIALOG" or "HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:Hide()
    if C then
        C.Floating(Q.Context(f), UIParent, f)
        local divider = C.Divider(Q.Context(f), f)
        divider:SetPoint("TOPLEFT", PAD, -72)
        divider:SetPoint("TOPRIGHT", -PAD, -72)
        divider:SetHeight(1)
    else
        M.Companion(f)
        M.HeaderBand(f, 72)
    end
    f:SetScript("OnShow", function(self)
        self:RegisterEvent("GET_ITEM_INFO_RECEIVED"); self:RegisterEvent("ITEM_DATA_LOAD_RESULT")
        self:RegisterEvent("DISPLAY_SIZE_CHANGED"); self:RegisterEvent("UI_SCALE_CHANGED")
    end)
    f:SetScript("OnEvent", function(_, event, id)
        if event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then Place(); return end
        id = Plain(id)
        if session and session.candidate and session.candidate.kind == "item" and id == session.candidate.id then
            if Current(session) then IP.Refresh() else IP.Close(session.owner, "invalidated") end
        end
    end)
    f:SetScript("OnHide", function() FinishClose(closingReason or "cancelled") end)

    f.title = Text(f, "title", 21)
    f.title:SetPoint("TOPLEFT", PAD, -14)
    f.title:SetText("Choose an image")
    f.sub = Text(f, "small", 14)
    f.sub:SetPoint("TOPLEFT", PAD, -44)
    f.sub:SetText("Select an illustration for your reminder.")
    f.close = Button(f, "×", 32, "secondary", IP.Cancel, 30)
    f.close:SetPoint("TOPRIGHT", -12, -12)

    -- sources
    local tabW = (WIDTH - PAD * 2 - GAP) / 2
    if C then
        -- the design gallery's tabs
        f.tabs = C.Tabs(Q.Context(f), f, WIDTH - PAD * 2, {
            { value = "art", label = "TwichUI artwork", tooltip = "Bundled TwichUI pictures, by kind." },
            { value = "game", label = "Game icons", tooltip = "The icon of any item, by its ID or link. The item doesn't need to be carried or equipped." },
        }, "art", function(value) IP.SetSource(value) end, { height = 34 })
        f.tabs:SetPoint("TOPLEFT", PAD, -78)
    else
        f.tabArt = Button(f, "TwichUI artwork", tabW, "tab", function() IP.SetSource("art") end, 34)
        f.tabArt:SetPoint("TOPLEFT", PAD, -78)
        f.tabGame = Button(f, "Game icons", tabW, "tab", function() IP.SetSource("game") end, 34)
        f.tabGame:SetPoint("TOPLEFT", PAD + tabW + GAP, -78)
        Tip(f.tabArt, "TwichUI artwork", "Bundled TwichUI pictures, by kind.")
        Tip(f.tabGame, "Game icons", "The icon of any item, by its ID or link. The item doesn't need to be carried or equipped.")
    end

    ---------------- artwork pane
    f.artPane = CreateFrame("Frame", nil, f)
    f.artPane:SetPoint("TOPLEFT", PAD, -PANE_TOP)
    f.artPane:SetSize(WIDTH - PAD * 2, PANE_H)
    f.search = C and C.Input(Q.Context(f.artPane),f.artPane,WIDTH-PAD*2,"") or W.EditBox(f.artPane, WIDTH - PAD * 2, 27)
    f.search:SetPoint("TOPLEFT", 0, 0)
    f.search:SetMaxLetters(60)
    if C then
        f.searchHint=C.Text(Q.Context(f.search),f.search,"supporting","Search artwork…","supportText")
        f.searchHint:SetPoint("LEFT",12,0)
    else M.ReminderControl(f.search,"field");f.searchHint=M.SearchDecoration(f.search,"Search artwork...") end
    f.search:HookScript("OnTextChanged", function() Query(); Fill(); if f.scroll then f.scroll:SetVerticalScroll(0) end end)
    f.search:HookScript("OnEditFocusGained", Query)
    f.search:HookScript("OnEditFocusLost", Query)
    f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    f.cats = {}
    local names = G().Categories()
    for i, category in ipairs(names) do
        local b = Button(f.artPane, category, SIDEBAR_W, C and "nav" or "tab", function() IP.SetCategory(category) end, 30)
        b.category = category
        b:SetPoint("TOPLEFT", 0, -(35 + (i - 1) * 34))
        if C then
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT", 32, 0)
            b.text:SetPoint("RIGHT", -6, 0)
            local ctx = Q.Context(b)
            ctx:Bind(b, function() ctx:Font(b.text, "controlLabel", nil, 13) end)
            b.text:SetJustifyH("LEFT")
        else b.craftLabelInset = 32 end
        local art = CATEGORY_ART[category]
        if art and G().Get({ kind = "art", id = art }) then
            local icon = b:CreateTexture(nil, "OVERLAY")
            icon:SetPoint("LEFT", 8, 0)
            icon:SetSize(20, 20)
            G().Draw(icon, { kind = "art", id = art }, 20)
        else
            -- All has no picture of its own: four small squares
            for q = 0, 3 do
                local sq = W.Solid(b, "OVERLAY", W.pal.bronzeText, 0.95)
                sq:SetSize(7, 7)
                sq:SetPoint("LEFT", 10 + (q % 2) * 9, (q < 2) and 5 or -5)
            end
        end
        if b.twichCraft and b.twichCraft.Refresh then b.twichCraft.Refresh() end
        f.cats[i] = b
    end

    if C then
        f.scroll, f.content = C.Scroll(Q.Context(f), f.artPane)
    else
        f.scroll, f.content = W.Scroll(f.artPane, GRID_W)
        f.fitRail = M.ScrollRail(f.scroll)
    end
    f.scroll:SetPoint("TOPLEFT", SIDEBAR_W + GAP, -35)
    f.scroll:SetPoint("BOTTOMRIGHT", -22, 0)
    f.empty = Text(f.content, "body")
    f.empty:SetWidth(GRID_W - 16)
    f.empty:SetPoint("TOPLEFT", 8, -12)
    f.empty:SetText("No picture matches. Try another word, or show everything again.")
    f.showAll = Button(f.content, "Show all pictures", 160, "secondary", function() IP.SetQuery(""); IP.SetCategory("All") end, 30)
    f.showAll:SetPoint("TOPLEFT", 8, -64)
    f.tiles = {}

    ---------------- game icons pane
    f.gamePane = CreateFrame("Frame", nil, f)
    f.gamePane:SetPoint("TOPLEFT", PAD, -PANE_TOP)
    f.gamePane:SetSize(WIDTH - PAD * 2, PANE_H)
    f.gamePane:Hide()
    local box = CreateFrame("Frame", nil, f.gamePane)
    box:SetAllPoints()
    Panel(box, "well")
    f.itemLabel = Text(box, "heading", 16)
    f.itemLabel:SetPoint("TOPLEFT", 16, -16)
    f.itemLabel:SetText("Use an item's icon")
    f.itemHelp = Text(box, "body", 14)
    f.itemHelp:SetPoint("TOPLEFT", 16, -44)
    f.itemHelp:SetWidth(WIDTH - PAD * 2 - 32)
    f.itemHelp:SetText("Enter an item ID or link, or drag an item from your bags into the field.")
    f.itemBox = C and C.Input(Q.Context(box),box,WIDTH-PAD*2-32,"") or W.EditBox(box, WIDTH - PAD * 2 - 32, 28)
    f.itemBox:SetPoint("TOPLEFT", 16, -88)
    f.itemBox:SetMaxLetters(200)
    if not C then M.ReminderControl(f.itemBox, "field") end
    f.itemBox:SetScript("OnEnterPressed", function(self) TakeItem(self:GetText()) end)
    f.itemBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.itemBox:SetScript("OnReceiveDrag", function()
        local kind, id = GetCursorInfo()
        if kind ~= "item" then return end
        ClearCursor()   -- the item goes straight back where it came from; only its ID is noted
        if issecretvalue and issecretvalue(id) then return end
        TakeItem(tostring(id or ""))
    end)
    Tip(f.itemBox, "Item", "Type its item ID, paste its link, or drop it here from your bags (it goes straight back). Press Enter.")
    f.itemThumb = box:CreateTexture(nil, "ARTWORK")
    f.itemThumb:SetPoint("TOPLEFT", 16, -138)
    f.itemInfo = Text(box, "body", 14)
    f.itemInfo:SetPoint("TOPLEFT", f.itemThumb, "TOPRIGHT", 12, -4)
    f.itemInfo:SetWidth(WIDTH - PAD * 2 - 32 - 76)

    ---------------- details strip, Apply, Cancel
    local d = CreateFrame("Frame", nil, f)
    d:SetPoint("TOPLEFT", PAD, -(PANE_TOP + PANE_H + 8))
    d:SetSize(WIDTH - PAD * 2, 92)
    Panel(d, "well")
    d.thumb = d:CreateTexture(nil, "ARTWORK")
    d.thumb:SetPoint("LEFT", 14, 0)
    d.name = Text(d, "heading", 15)
    d.name:SetPoint("TOPLEFT", 90, -14)
    d.name:SetWidth(WIDTH - PAD * 2 - 106)
    d.name:SetMaxLines(1)
    d.line = Text(d, "body", 14)
    d.line:SetPoint("TOPLEFT", 90, -38)
    d.line:SetWidth(WIDTH - PAD * 2 - 106)
    d.line:SetMaxLines(2)
    d.source = Text(d, "small")
    d.source:SetPoint("BOTTOMLEFT", 90, 10)
    d.source:SetWidth(WIDTH - PAD * 2 - 106)
    f.details = d

    -- the same footer buttons as the When designer's: Cancel quiet, Apply the gold confirmation
    f.cancel = Button(f, "Cancel", 104, "secondary", IP.Cancel, 38)
    f.cancel:SetPoint("BOTTOMRIGHT", -PAD, 36)
    f.apply = Button(f, "Apply", 116, "primary", function() IP.Apply() end, 38)
    f.apply:SetPoint("RIGHT", f.cancel, "LEFT", -GAP, 0)
    Tip(f.apply, "Apply", "Use this picture. Nothing changes until you do.")
    f.automatic = Button(f, "Use automatic icon", 160, "secondary", function()
        if session and session.opts.automatic then session.candidate = { kind = "automatic" }; IP.Refresh() end
    end, 38)
    f.automatic:SetPoint("BOTTOMLEFT", PAD, 36)
    f.say = Text(f, "small")
    f.say:SetPoint("BOTTOMLEFT", PAD, 14)
    f.say:SetWidth(WIDTH - PAD * 2)
end

local hooked = setmetatable({}, { __mode = "k" })
function IP.Open(owner, opts)
    if notifying then return false, "invalid_options" end
    local ownerType = type(owner)
    if (issecretvalue and issecretvalue(owner)) or (ownerType ~= "table" and ownerType ~= "userdata") then return false, "invalid_owner" end
    local readable, visible, hook = pcall(function() return owner.IsVisible, owner.HookScript end)
    if not readable or type(visible) ~= "function" or type(hook) ~= "function" then return false, "invalid_owner" end
    if type(opts) ~= "table" or opts.key == nil or type(opts.IsCurrent) ~= "function" or type(opts.OnApply) ~= "function"
        or (opts.OnClosed ~= nil and type(opts.OnClosed) ~= "function") then return false, "invalid_options" end
    if opts.fallback ~= nil and (type(opts.fallback) ~= "table" or type(opts.fallback.name) ~= "string" or type(opts.fallback.Draw) ~= "function") then return false, "invalid_options" end
    if opts.automatic ~= nil and (type(opts.automatic) ~= "table" or type(opts.automatic.label) ~= "string"
        or type(opts.automatic.name) ~= "string" or type(opts.automatic.Draw) ~= "function") then return false, "invalid_options" end
    local hasSelection = opts.selection ~= nil
    local start = hasSelection and G().Check(opts.selection) or nil
    if hasSelection and not start then return false, "invalid_ref" end
    if start and start.kind == "automatic" and not opts.automatic then return false, "invalid_ref" end
    if not Current({owner=owner,opts=opts}) then return false, "stale_owner" end
    if session and session.owner == owner and session.key == opts.key then IP.Close(owner); return false, "toggled" end
    if session then IP.Close(nil, "replaced") end
    if not f then Build() end
    if not hooked[owner] then
        owner:HookScript("OnHide", function() if session and session.owner == owner then IP.Close(owner, "owner_hidden") end end)
        hooked[owner] = true
    end
    start = start or (opts.automatic and { kind = "automatic" } or nil)
    local token = {}
    session = { owner = owner, key = opts.key, opts = opts, token = token, candidate = start, category = "All", source = start and start.kind == "item" and "game" or "art" }
    f.sub:SetText(opts.subtitle or "Select an illustration.")
    f.automatic:SetShown(opts.automatic ~= nil)
    if opts.automatic then f.automatic.text:SetText(opts.automatic.label) end
    f.search:SetText(""); f.itemBox:SetText(""); Query(); IP.Say("")
    Place()
    if C then
        Q.Context(owner):ClosePopovers(owner)
        C.OpenFloating(Q.Context(f), f, owner, "popup")
    else
        f:Show()
    end
    Categories(); IP.SetSource(session.source); f.scroll:SetVerticalScroll(0)
    if session.source == "art" and start then
        if f.scroll.RefreshLayout then f.scroll:RefreshLayout() end
        for i, e in ipairs(G().Search("", session.category)) do
            if Same(e.ref, start) then
                local row = math.floor((i - 1) / COLS)
                f.scroll:SetVerticalScroll(math.max(0, math.min(row * (TILE + GAP) - (TILE + GAP), f.content:GetHeight() - PANE_H + 35)))
                break
            end
        end
    end
    return true, token
end

if R.OnSettingsClosed then R.OnSettingsClosed(function() IP.Close(nil, "settings_closed") end) end
if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("views", "settings-artwork-picker", function() IP.Close(nil, "invalidated") end)
end

-- Duplication can switch the live profile without running apply phases. No old
-- candidate may cross that identity change, even when the live tables are reused.
if R.Profiles and R.Profiles.OnChange then
    R.Profiles.OnChange(function() IP.Close(nil, "invalidated") end)
end
