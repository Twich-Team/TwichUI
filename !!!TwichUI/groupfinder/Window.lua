-- Compact native-listing browser. Frames own input; the controller owns queries,
-- identity, party eligibility and saved filters. No search is initiated by drawing.
local R = TwichUI
local Controller, W = R.GroupFinder, {}
local GF = Controller
GF.Window = W
local WIDTH, HEIGHT, ROW_H, VISIBLE = 920, 548, 42, 8
local EMBEDDED_ROW_H = 46
local EMBEDDED_LIST_TOP, EMBEDDED_DETAIL_H, LISTING_NOTE_H = 193, 414, 44
local ROLE_BADGE_SIZE = 26
local LIST_W, DETAIL_W = 584, 302
local ROLES = { "TANK", "HEALER", "DAMAGER" }
local ROLE_NAME = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" }
local ROLE_ART = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }
local GROUP_ROLE_ART = { TANK = "tank", HEALER = "healer", DAMAGER = "damage" }
local ROLE_ATLAS = { TANK = "groupfinder-icon-role-large-tank", HEALER = "groupfinder-icon-role-large-heal", DAMAGER = "groupfinder-icon-role-large-dps" }
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local IVORY, MUTED, GREEN = { .97, .91, .78 }, { .68, .63, .54 }, { .63, .80, .47 }
local f, popup, painting, offset, lastMode = nil, nil, false, 0, nil
local embedded = nil   -- the Adventure Center page hosting the browser, or nil for the standalone window
local review, EndReview
local rows, pickerSearch, visible = {}, "", VISIBLE
local widthExtra, viewport, layoutHost = 0, 357, nil
local ActivitiesMenu, ListingActivitiesMenu, MoreMenu, PresetsMenu, LevelMenu
local function L() return R.Look end
local function CL() return R.CraftLook end
-- Game text is shown literally (pipes doubled) except Blizzard's own protected-name tokens |K...|k, which the client resolves
-- itself when a FontString renders them. They are passed through untouched, never decoded; a token cut off by truncation is
-- omitted so no raw fragment shows, and all other text, including the player's own wording, is kept.
local function Plain(v)
    if type(v) ~= "string" then return v == nil and "" or tostring(v) end
    v = v:gsub("[\1\2]", ""):gsub("|K([^|]*)|k", "\1%1\2")
    v = v:gsub("|[Kk][^|\1\2]*$", ""):gsub("|[Kk]", "")
    return (v:gsub("|", "||"):gsub("\1", "|K"):gsub("\2", "|k"))
end
W.DisplayText = Plain
local function Text(parent, size, serif, color)
    local t = L().Text(parent, "body")
    CL().Font(t, size, true, serif and "serif" or nil)
    t:SetTextColor(unpack(color or IVORY)); t:SetJustifyH("LEFT"); t:SetJustifyV("MIDDLE"); t:SetWordWrap(false)
    return t
end
local function SetText(t, v) t:SetText(Plain(v)) end
local function PlaceAt(frame, x, y)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", x, -y)
end
local function Tip(host, title, body)
    if host.SetMotionScriptsWhileDisabled then host:SetMotionScriptsWhileDisabled(true) end
    host:HookScript("OnEnter", function(self)
        if review then return end
        local a, b = title, body
        if type(a) == "function" then a = a() end
        if type(b) == "function" then b = b() end
        if not GameTooltip or not (a or b) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(Plain(a or "Group Finder"), 1, .94, .80)
        if b and b ~= "" then GameTooltip:AddLine(Plain(b), .85, .80, .70, true) end
        GameTooltip:Show()
    end)
    host:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
local function Rule(parent, x, y, width)
    local t = L().Solid(parent, "BORDER", { .43, .33, .23 }, .55)
    t:SetPoint("TOPLEFT", x, -y); t:SetSize(width, 1); return t
end
local function Button(parent, label, x, y, width, height, action, kind)
    local b = R.FrameLook.Button(parent, label, width, kind == "confirmation" and "primary" or "secondary", function(...)
        if not review and action then return action(...) end
    end)
    b:SetPoint("TOPLEFT", x, -y); b:SetHeight(height or 27)
    CL().Control(b, kind); CL().Font(b.text, 14, true, kind == "confirmation" and "strong" or "functional")
    return b
end
local function Edit(parent, x, y, width, text, changed, numeric)
    local b = L().EditBox(parent, width, 27)
    b:SetPoint("TOPLEFT", x, -y); CL().Dress(b, "field"); CL().Font(b, 13, true)
    b:SetAutoFocus(false); b:SetMaxLetters(numeric and 3 or 128)
    if numeric then b:SetNumeric(true) end
    b:SetText(text or "")
    b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    b:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    b:SetScript("OnTextChanged", function(self, user) if user and not painting and not review then changed(self:GetText()) end end)
    return b
end
local function Filters() return GF.filters or {} end
local function Change(key, value) GF.ChangeFilter(key, value) end
local function Activities() return GF.GetActivities() end
local function Activity(id)
    for _, a in ipairs(Activities()) do if a.id == id then return a end end
    return { id = id, name = "Unavailable dungeon (" .. tostring(id) .. ")", icon = R.PATH .. [[media\textures\place-dungeon]] }
end
local function Adventure()
    local adventure = R.Adventure
    return embedded and adventure and adventure.active and adventure or nil
end
local function ToggleSet(key, value)
    local set = {}; for k, v in pairs(Filters()[key] or {}) do if v then set[k] = true end end
    set[value] = not set[value] or nil; Change(key, set)
end
local function SetActivities(set, none) GF.SetActivities(set, none) end
local function ToggleActivity(id)
    local set, filters = {}, Filters()
    if not filters.activitiesNone and not next(filters.activities or {}) then
        for _, a in ipairs(Activities()) do set[a.id] = true end
    else for k, on in pairs(filters.activities or {}) do if on then set[k] = true end end end
    set[id] = not set[id] or nil
    SetActivities(set, next(set) == nil)
end
local function RoleText(values, openings)
    local labels, known = {}, 0
    for _, role in ipairs(ROLES) do
        local v = values and values[role]
        if v ~= nil then known = known + 1 end
        if openings and type(v) == "number" and v > 0 or not openings and v then labels[#labels + 1] = ROLE_NAME[role] end
    end
    if #labels > 0 then return table.concat(labels, " + ") end
    return openings and (known == #ROLES and "No open roles" or "Open roles unknown") or "Roles unknown"
end
local hasAtlas = {}
local function RoleIcon(host, role, x, y, size)
    local t = host:CreateTexture(nil, "OVERLAY")
    t:SetSize(size or 18, size or 18); t:SetPoint("TOPLEFT", x, -y)
    function t:SetRole(value)
        if not ROLE_ART[value] then self.finderRole = nil; self:Hide(); return end
        if self.finderRole == value then self:Show(); return end
        self.finderRole = value
        local path = R.PATH .. [[media\groupfinder\role-]] .. GROUP_ROLE_ART[value] .. ".tga"
        local rendered = self:SetTexture(path)
        if rendered == false or not self:GetTexture() then
            local atlas = ROLE_ATLAS[value]
            if hasAtlas[atlas] == nil then hasAtlas[atlas] = self.SetAtlas and GF.Data.Call(C_Texture and C_Texture.GetAtlasInfo, atlas) ~= nil or false end
            if hasAtlas[atlas] then self:SetAtlas(atlas, false)
            else self:SetTexture(R.PATH .. [[media\partydeath\role-]] .. ROLE_ART[value]) end
            self.finderArt = hasAtlas[atlas] and "atlas" or "legacy"
        else
            self.finderArt = "painted"
        end
        if not self.GetAtlas or not self:GetAtlas() then self:SetTexCoord(0, 1, 0, 1) end
        self:Show()
    end
    t:SetRole(role); return t
end

local function RoleStrip(parent, size)
    local space = size + 3
    local strip = CreateFrame("Frame", nil, parent); strip:SetSize(5 * space - 3, size)
    strip.badgeSize = size
    strip.slots = {}
    for i = 1, 5 do
        local slot = CreateFrame("Frame", nil, strip); slot:SetSize(size, size)
        slot.icon = RoleIcon(slot, nil, 0, 0, size)
        slot.open = Text(slot, 15, false, { 1, .89, .60 }); slot.open:SetPoint("BOTTOMRIGHT", 1, -2); slot.open:SetText("+")
        CL().Font(slot.open, 15, false, "strong")
        strip.slots[i] = slot
    end
    function strip:Paint(record, players)
        local entries, complete = GF.Model.RoleSlots(record, players)
        self.entries, self.complete = entries, complete
        for i, slot in ipairs(self.slots) do
            local entry = entries[i]
            slot:SetShown(entry ~= nil)
            if entry then
                slot:ClearAllPoints(); slot:SetPoint("RIGHT", -(#entries - i) * space, 0)
                slot.icon:SetRole(entry.role)
                slot.icon:SetDesaturated(entry.open == true)
                slot.icon:SetAlpha(entry.open and .52 or 1)
                slot.open:SetShown(entry.open == true)
            end
        end
        self:SetShown(#entries > 0)
        return #entries > 0, complete
    end
    return strip
end

local function Attention(texture)
    if not texture.CreateAnimationGroup then return nil end
    local group = texture:CreateAnimationGroup()
    local rise = group:CreateAnimation("Alpha"); rise:SetOrder(1); rise:SetFromAlpha(.25); rise:SetToAlpha(1); rise:SetDuration(.24)
    local settle = group:CreateAnimation("Alpha"); settle:SetOrder(2); settle:SetFromAlpha(1); settle:SetToAlpha(.45); settle:SetDuration(.54)
    return group
end

local function MotionEnabled()
    return not R:Enabled("arrivalReducedMotion") and not (L().Motion and L().Motion.Enabled and not L().Motion.Enabled())
end

function W.MemberTooltip(member, demo)
    if not member then return nil end
    if member.open then return "Open position · " .. (ROLE_NAME[member.role] or "Role unavailable") end
    local lines = {}
    if member.className or member.class then lines[#lines + 1] = member.className or member.class end
    if member.specName then lines[#lines + 1] = "Specialization · " .. member.specName end
    if member.role then lines[#lines + 1] = "Role · " .. (ROLE_NAME[member.role] or member.role) end
    local a = R.Adventure
    local found = demo or (not review and a and a.active and a.Players and a.Players.Lookup(member.name, nil))
    if found and found.record then
        if found.rating then lines[#lines + 1] = "Your private rating · " .. found.rating .. "/5" end
        if found.record.note then lines[#lines + 1] = "Your note · " .. found.record.note end
        if found.runs then lines[#lines + 1] = tostring(found.runs) .. (found.runs == 1 and " shared run" or " shared runs") end
    end
    return #lines > 0 and table.concat(lines, "\n") or nil
end
-- Listing type (Relaxed, Competitive...) from the client's own playstyle string, with the private rating and note
-- you keep of the person (Adventure Center only). Returns { style, rating, mine, text } where each part may be nil.
local STYLE_FALLBACK = { "Learning", "Relaxed", "Competitive", "Carry offered" }
function W.ListingInfo(r, players)
    if not r then return {} end
    local info = {}
    local v = r.playstyle
    if type(v) == "number" and v > 0 then
        local ok, label = pcall(function() return GetGeneralPlaystyleString and GetGeneralPlaystyleString(v) end)
        if ok and type(label) == "string" and label ~= "" then info.style = label else info.style = STYLE_FALLBACK[v] end
    end
    local a = R.Adventure
    local found = not review and type(r.leader) == "string" and a and a.active and a.Players and a.Players.Lookup(r.leader, nil)
    if found and found.record then
        if found.rating then info.rating = found.rating end
        info.runs = found.runs
        info.mine = found.record.note
    end
    -- Group note = the listing's comment field; the title is separate and only a tooltip line.
    info.text = r.listingNote
    info.title = r.listingTitle
    return info
end
local function InfoLines(info, players)
    local lines = {}
    if info.style then lines[#lines + 1] = "Listing type · " .. info.style end
    if info.rating then lines[#lines + 1] = "Your private rating · " .. info.rating .. "/5"
    elseif info.runs then lines[#lines + 1] = "Met before · " .. info.runs .. (info.runs == 1 and " run" or " runs") .. ", not rated" end
    if info.mine then lines[#lines + 1] = "Your note · " .. info.mine end
    if info.title then lines[#lines + 1] = "Listing title · " .. info.title end
    return lines
end
local function InfoSummary(info)
    local head = {}
    if info.style then head[#head + 1] = info.style end
    if info.rating then head[#head + 1] = "My rating " .. info.rating .. "/5" end
    local out = table.concat(head, " · ")
    if info.text then out = (out ~= "" and (out .. "\n") or "") .. "Group note: " .. info.text end
    return out ~= "" and out or nil
end
-- Real CheckButtons with illustrated marks. Their parent row owns the whole hit
-- region; keyboard/controller clients still see a checked control, not punctuation.
local function Indicator(parent)
    local c = CreateFrame("CheckButton", nil, parent)
    c:SetSize(17, 17); c:EnableMouse(false)
    if R.QuietForged then
        c.sharedCheck = R.DesignComponents.Check(R.QuietForged.Context(c), c, "", false, nil, false,
            { compact = true, width = 17, height = 17 })
        c.sharedCheck:SetAllPoints()
        c.sharedCheck:EnableMouse(false)
    else
        c.face = CL().Sheet(c, "field", { layer = "ARTWORK", corner = 4 })
        c.tick = c:CreateTexture(nil, "OVERLAY"); c.tick:SetAllPoints(); c.tick:SetTexture(R.PATH .. [[media\loot\check-small]])
        c.mixed = L().Solid(c, "OVERLAY", { .95, .69, .28 }, 1); c.mixed:SetSize(9, 2); c.mixed:SetPoint("CENTER")
    end
    c.circle = c:CreateTexture(nil, "OVERLAY"); c.circle:SetAllPoints(); c.circle:SetTexture(R.PATH .. [[media\style-v2\switch-thumb.tga]])
    c.circle:SetVertexColor(.56, .47, .31)
    c.dot = c:CreateTexture(nil, "OVERLAY"); c.dot:SetSize(8, 8); c.dot:SetPoint("CENTER"); c.dot:SetTexture(R.PATH .. [[media\style-v2\switch-thumb.tga]])
    c.dot:SetVertexColor(1, .74, .26)
    function c:Paint(checked, radio, mixed)
        self:SetChecked(checked == true)
        if self.sharedCheck then
            self.sharedCheck:SetShown(not radio)
            self.sharedCheck:SetEnabled(not parent.IsEnabled or parent:IsEnabled())
            self.sharedCheck:SetValue(checked == true)
            self.sharedCheck:SetMixed(mixed == true)
        else
            self.face:SetShown(not radio)
            self.tick:SetShown(not radio and checked == true and not mixed)
            self.mixed:SetShown(mixed == true)
        end
        self.circle:SetShown(radio == true)
        self.dot:SetShown(radio == true and checked == true)
    end
    return c
end
local function ClosePopup() if popup then popup:Hide() end end
local function NewOption(parent)
    local b = CreateFrame("Button", nil, parent)
    if not R.QuietForged then
        b.hover = L().Solid(b, "BACKGROUND", { .27, .22, .15 }, .55); b.hover:SetAllPoints(); b.hover:Hide()
        b.selected = L().Solid(b, "BACKGROUND", { .055, .20, .16 }, .65); b.selected:SetAllPoints(); b.selected:Hide()
    end
    b.icon = b:CreateTexture(nil, "OVERLAY"); b.icon:SetSize(26, 26)
    b.mark = Indicator(b)
    b.text = Text(b, 13); b.secondary = Text(b, 11, false, MUTED)
    b.input = Edit(parent, 0, 0, 100, "", function(value) if b.entry then b.entry.value = value end end)
    b:SetScript("OnClick", function(self)
        if review then return end
        local e = self.entry
        if e and e.action then e.action(); if e.close then ClosePopup() end end
    end)
    if not R.QuietForged then
        b:HookScript("OnEnter", function(self) if self:IsEnabled() then self.hover:Show() end end)
        b:HookScript("OnLeave", function(self) self.hover:Hide() end)
    end
    Tip(b, function() return b.entry and b.entry.text end, function() return b.entry and b.entry.tip end)
    return b
end
-- All small menus share their row style and one reusable frame/control pool.
-- Picker and filter sections supply layout; they do not issue queries while painting.
local function Menu(anchor, title, kind, entries, width, height, options)
    options = options or {}
    if not popup then
        popup = CreateFrame("Frame", nil, f); W.popup = popup
        popup:SetFrameStrata("FULLSCREEN_DIALOG"); popup:SetFrameLevel(f:GetFrameLevel() + 40); popup:EnableMouse(true); popup:SetClampedToScreen(true)
        if R.QuietForged then R.DesignComponents.Floating(R.QuietForged.Context(popup), f, popup) else CL().PanelFace(popup, "walnut") end
        popup.title = Text(popup, 18, true); popup.title:SetPoint("TOPLEFT", 13, -9)
        popup.close = R.FrameLook.Close(popup, ClosePopup); popup.close:SetPoint("TOPRIGHT", -8, -8); popup.close:SetSize(24, 24)
        popup.search = Edit(popup, 12, 41, 340, "", function(value)
            pickerSearch = value
            if W.menuKind == "listing-dungeons" then ListingActivitiesMenu(true) else ActivitiesMenu(true) end
        end)
        popup.searchHint = CL().SearchDecoration(popup.search, "Find a dungeon")
        popup.search:HookScript("OnTextChanged", function(box)
            popup.searchHint:SetShown(not box:HasFocus() and box:GetText() == "")
        end)
        popup.scroll = CreateFrame("ScrollFrame", nil, popup, "UIPanelScrollFrameTemplate")
        popup.content = CreateFrame("Frame", nil, popup.scroll); popup.content:SetSize(100, 1); popup.scroll:SetScrollChild(popup.content)
        popup.items = {}
        if R.QuietForged then R.QuietForged.Scroll(popup.scroll, { shared = true }) else CL().ScrollRail(popup.scroll) end
        popup.action = Button(popup, "", 12, 0, 100, 29, function()
            if popup.options and popup.options.action then popup.options.action() end
        end, "confirmation")
        popup.hint = Text(popup, 11, false, MUTED)
        popup.hint:SetPoint("BOTTOMLEFT", 13, 45)
    end
    local same, oldScroll = W.menuKind == kind and popup:IsShown(), popup.scroll:GetVerticalScroll()
    W.menuKind, W.controls, popup.options = kind, {}, options
    popup:ClearAllPoints(); popup:SetSize(width, height)
    popup:SetPoint(options.anchorLeft and "TOPLEFT" or "TOPRIGHT", anchor, options.anchorLeft and "BOTTOMLEFT" or "BOTTOMRIGHT", 0, -4)
    popup.title:SetWidth(width - 54); SetText(popup.title, title)
    local top = options.search and 76 or 39
    popup.search:SetShown(options.search == true); popup.search:SetWidth(width - 24)
    if options.search and popup.search:GetText() ~= pickerSearch then popup.search:SetText(pickerSearch) end
    popup.searchHint:SetShown(options.search == true and not popup.search:HasFocus() and popup.search:GetText() == "")
    W.controls["picker-search"] = popup.search
    popup.scroll:ClearAllPoints(); popup.scroll:SetPoint("TOPLEFT", 10, -top)
    popup.scroll:SetPoint("BOTTOMRIGHT", -28, options.action and 67 or 12)
    local contentWidth, fullHeight = width - 40, 1
    popup.content:SetWidth(contentWidth)
    for i, entry in ipairs(entries) do
        local item = popup.items[i]
        if not item then item = NewOption(popup.content); popup.items[i] = item end
        item.entry = entry
        local x, y, w, h = entry.x or 0, entry.y or (i - 1) * 29, entry.width or contentWidth, entry.height or 28
        item:ClearAllPoints(); item:SetPoint("TOPLEFT", x, -y); item:SetSize(w, h)
        item.input:ClearAllPoints(); item.input:SetPoint("TOPLEFT", x, -y); item.input:SetSize(w, h)
        if R.QuietForged then
            item.sharedRow = item.sharedRow or R.QuietForged.Row(item, { variant = "dropdown" })
            item.sharedRow:SetSelected((entry.checked == true or entry.mixed == true) and not entry.header)
            item.sharedRow:SyncPointer()
        else
            item.hover:Hide(); item.selected:SetShown(entry.checked == true and not entry.header)
        end
        if entry.input then
            item:Hide(); item.input:Show(); item.input:SetText(entry.value or "")
            if entry.id then W.controls[entry.id] = item.input end
        else
            item:Show(); item.input:Hide(); item:SetEnabled(not entry.disabled and not entry.header)
            item.icon:ClearAllPoints(); item.icon:SetPoint("LEFT", 5, 0); item.icon:SetSize(entry.iconSize or 25, entry.iconSize or 25)
            item.icon:SetShown(entry.icon ~= nil); if entry.icon then item.icon:SetTexture(entry.icon) end
            item.mark:ClearAllPoints(); item.mark:SetPoint("RIGHT", -5, 0)
            item.mark:SetShown(entry.checked ~= nil); item.mark:Paint(entry.checked, entry.radio, entry.mixed)
            local inset = entry.icon and (entry.iconSize or 25) + 12 or 7
            item.text:ClearAllPoints(); item.text:SetPoint("LEFT", inset, entry.secondary and 7 or 0)
            item.text:SetSize(math.max(20, w - inset - (entry.checked ~= nil and 29 or 9)), entry.secondary and 19 or h)
            SetText(item.text, entry.text); item.text:SetTextColor(unpack(entry.header and { .83, .68, .44 } or entry.disabled and MUTED or IVORY))
            CL().Font(item.text, entry.header and 14 or 13, true, entry.header and "serif" or nil)
            item.secondary:ClearAllPoints(); item.secondary:SetPoint("LEFT", inset, -9); item.secondary:SetSize(w - inset - 29, 15)
            SetText(item.secondary, entry.secondary); item.secondary:SetShown(entry.secondary ~= nil)
            if entry.id then W.controls[entry.id] = item end
        end
        fullHeight = math.max(fullHeight, y + h)
    end
    for i = #entries + 1, #popup.items do popup.items[i]:Hide(); popup.items[i].input:Hide() end
    popup.content:SetHeight(fullHeight)
    popup.scroll:SetVerticalScroll(same and options.keepScroll and oldScroll or 0)
    popup.action:SetShown(options.action ~= nil); popup.hint:SetShown(options.action ~= nil)
    if options.action then
        popup.action:ClearAllPoints(); popup.action:SetPoint("BOTTOMLEFT", 12, 10); popup.action:SetWidth(width - 24)
        popup.action.text:SetText(options.actionText or "Done"); popup.action:SetEnabled(options.enabled ~= false)
        popup.hint:SetWidth(width - 26); SetText(popup.hint, options.hint)
        W.controls[options.actionID or "menu-action"] = popup.action
    end
    popup:Show()
end
ListingActivitiesMenu = function(keep)
    local view, query, entries = GF.Listing.Get(), pickerSearch:lower(), {}
    local ids = {}
    for _, a in ipairs(Activities()) do
        ids[a.id] = true
        if query == "" or a.name:lower():find(query, 1, true) then
            local id = a.id
            entries[#entries + 1] = { id = "list-dungeon-" .. id, text = a.name, icon = a.iconSmall or a.icon,
                checked = view.selected[id] == true, disabled = not view.canEdit,
                action = function() GF.Listing.ToggleActivity(id); ListingActivitiesMenu(true) end }
        end
    end
    for id in pairs(view.selected) do
        if not ids[id] and query == "" then
            entries[#entries + 1] = { text = Activity(id).name, checked = true, disabled = not view.canEdit,
                action = function() GF.Listing.ToggleActivity(id); ListingActivitiesMenu(true) end }
        end
    end
    if #entries == 0 then entries[1] = { text = "No matching dungeons", header = true } end
    Menu(f.listing.dungeons, "Listing dungeons", "listing-dungeons", entries, 408, 328, {
        anchorLeft = true, search = true, keepScroll = keep, action = ClosePopup,
        hint = "Choose one or more dungeons for the same listing." })
end
ActivitiesMenu = function(keep)
    local filters, all, entries = Filters(), Activities(), {}
    local selected = filters.activities or {}
    local implicitAll = not filters.activitiesNone and not next(selected)
    local level = review and review.level or GF.Data.Plain(UnitLevel and UnitLevel("player"))
    local suggested, matched, selectedCount = {}, 0, 0
    for _, a in ipairs(all) do
        if a.minLevel and a.maxLevel and type(level) == "number" and level >= a.minLevel and level <= a.maxLevel then suggested[a.id] = true; matched = matched + 1 end
        if implicitAll or selected[a.id] then selectedCount = selectedCount + 1 end
    end
    local allSelected = #all > 0 and selectedCount == #all
    entries[1] = { id = "dungeon-all", text = "All dungeons", secondary = "Select the full available dungeon list", checked = allSelected,
        mixed = selectedCount > 0 and not allSelected, height = 38, y = 0,
        action = function() SetActivities({}, false); ActivitiesMenu(true) end }
    local n, overlap = 0, 0
    for id in pairs(suggested) do n = n + 1; if implicitAll or selected[id] then overlap = overlap + 1 end end
    local exact = n > 0 and overlap == n and selectedCount == n
    entries[2] = { id = "dungeon-level", text = "Dungeons for my level", secondary = matched > 0 and "Select verified suggested activity ranges" or "No verified ranges match your level",
        checked = exact, mixed = not exact and overlap > 0, disabled = matched == 0, height = 38, y = 39,
        action = function() if next(suggested) then SetActivities(suggested, false); ActivitiesMenu(true) end end }
    local query, y = pickerSearch:lower(), 82
    local known = {}
    for _, a in ipairs(all) do
        known[a.id] = true
        if query == "" or a.name:lower():find(query, 1, true) then
            local id = a.id
            entries[#entries + 1] = { id = "dungeon-" .. id, text = a.name, icon = a.iconSmall or a.icon,
                secondary = (a.minLevel and a.maxLevel and ("Suggested level " .. a.minLevel .. "–" .. a.maxLevel)
                    or "Suggested levels unavailable") .. (a.capacity and a.capacity > 5 and (" · %d players"):format(a.capacity) or ""),
                checked = implicitAll or selected[id] == true, y = y, height = 36,
                action = function() ToggleActivity(id); ActivitiesMenu(true) end }
            y = y + 37
        end
    end
    for id in pairs(selected) do
        if not known[id] then
            local missing = id
            entries[#entries + 1] = { text = Activity(id).name .. " · remove", checked = true, y = y, height = 30,
                action = function() ToggleActivity(missing); ActivitiesMenu(true) end }; y = y + 31
        end
    end
    if #entries == 2 then entries[#entries + 1] = { text = "No dungeons match this search", disabled = true, y = y, height = 30 } end
    Menu(f.activities, "Choose dungeons", "dungeons", entries, 372, 430, {
        search = true, anchorLeft = true, keepScroll = keep, actionText = "Search selected dungeons", actionID = "picker-search-action",
        enabled = not filters.activitiesNone and GF.state ~= "searching", hint = "Checkboxes filter loaded results immediately.",
        action = function() f.search:ClearFocus(); if GF.Refresh() then ClosePopup() end end,
    })
end
local function Header(entries, label, icon, x, y, width)
    entries[#entries + 1] = { header = true, text = label, icon = R.PATH .. [[media\icons\]] .. icon .. "-small", iconSize = 20, x = x, y = y, width = width, height = 24 }
end
MoreMenu = function()
    local entries, filters, players = {}, Filters(), GF.mode == "players"
    local y, width, col = 0, 446, 197
    if players then
        Header(entries, "Class", "classResources", 0, 0, 400)
        for i, token in ipairs(CLASSES) do
            local class = token
            entries[#entries + 1] = { id = "class-" .. class, text = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class,
                icon = R.PATH .. [[media\guildloc\class-]] .. class .. "-small", iconSize = 19,
                checked = filters.classes and filters.classes[class] == true,
                x = ((i - 1) % 3) * 134, y = 26 + math.floor((i - 1) / 3) * 29, width = 132, height = 28,
                action = function() ToggleSet("classes", class); MoreMenu() end }
        end
        y = 119
    end
    if embedded then
        Header(entries, players and "Player roles" or "Open roles", "classResources", 0, y, 400)
        for i, role in ipairs(ROLES) do
            local key = role
            entries[#entries + 1] = { id = "role-" .. key, text = ROLE_NAME[role], checked = filters.roles and filters.roles[key] == true,
                x = (i - 1) * 134, y = y + 26, width = 132, height = 28, action = function() ToggleSet("roles", key); MoreMenu() end }
        end
        y = y + 62
    end
    Header(entries, "Playstyle", "profiles", 0, y, col)
    local styles = {}; for _, row in ipairs(GF.snapshot or {}) do if row.playstyle and row.playstyle > 0 then styles[row.playstyle] = true end end
    if filters.playstyle then styles[filters.playstyle] = true end
    local ordered = {}; for style in pairs(styles) do ordered[#ordered + 1] = style end; table.sort(ordered)
    local styleY = y + 25
    entries[#entries + 1] = { id = "style-any", text = "Any playstyle", checked = not filters.playstyle, radio = true, x = 0, y = styleY, width = col, height = 25,
        action = function() Change("playstyle", nil); MoreMenu() end }
    styleY = styleY + 26
    for _, style in ipairs(ordered) do
        local value = style
        local label = GetGeneralPlaystyleString and GetGeneralPlaystyleString(value)
        if label and label ~= "" then
            entries[#entries + 1] = { id = "style-" .. value, text = label, checked = filters.playstyle == value, radio = true, x = 0, y = styleY, width = col, height = 25,
                action = function() Change("playstyle", value); MoreMenu() end }; styleY = styleY + 26
        end
    end
    if #ordered == 0 then entries[#entries + 1] = { text = "No advertised preferences", disabled = true, x = 0, y = styleY, width = col, height = 24 }; styleY = styleY + 25 end
    Header(entries, "Listing age", "reminderWhen", 209, y, col)
    for i, choice in ipairs({ { "Any age", false }, { "Within 5 minutes", 300 }, { "Within 15 minutes", 900 } }) do
        local value = choice[2]
        entries[#entries + 1] = { id = "age-" .. tostring(value or "any"), text = choice[1], checked = (filters.maxAge or false) == value, radio = true,
            x = 209, y = y + 25 + (i - 1) * 26, width = col, height = 25,
            action = function() Change("maxAge", value or nil); MoreMenu() end }
    end
    local bottom = math.max(styleY, y + 107) + 7
    Header(entries, "Social", "profilesSharing", 0, bottom, col)
    for i, choice in ipairs({ { "Friends in listing", "friendsOnly", "friends" }, { "Guild members", "guildOnly", "guild" } }) do
        local key = choice[2]
        entries[#entries + 1] = { id = "social-" .. choice[3], text = choice[1], checked = filters[key] == true,
            x = 0, y = bottom + 25 + (i - 1) * 26, width = col, height = 25,
            action = function() Change(key, not Filters()[key]); MoreMenu() end }
    end
    Header(entries, "Sort by", "reviewChanges", 209, bottom, col)
    for i, choice in ipairs({ { "Recommended", "default" }, { "Newest first", "newest" }, { "Activity name", "activity" } }) do
        local value = choice[2]
        entries[#entries + 1] = { id = "sort-" .. value, text = choice[1], checked = (filters.sort or "default") == value, radio = true,
            x = 209, y = bottom + 25 + (i - 1) * 26, width = col, height = 25,
            action = function() Change("sort", value); MoreMenu() end }
    end
    Menu(f.more, "More filters", "filters", entries, width, math.min(472, bottom + 218), {
        actionText = "Clear local filters", actionID = "clear-local", hint = "Keeps selected dungeons. Resets search, roles and levels too.",
        action = function() GF.ClearFilters(); MoreMenu() end,
    })
end
LevelMenu = function()
    local filters = Filters()
    local lo, hi = { id = "level-min", input = true, value = filters.minLevel and tostring(filters.minLevel) or "", y = 25, height = 27 },
        { id = "level-max", input = true, value = filters.maxLevel and tostring(filters.maxLevel) or "", y = 83, height = 27 }
    Menu(f.level, "Player level", "level", {
        { text = "Minimum (blank = any)", header = true, y = 0, height = 24 }, lo,
        { text = "Maximum (blank = any)", header = true, y = 58, height = 24 }, hi,
        { id = "level-any", text = "Any player level", y = 119, height = 27, action = function() Change("minLevel", nil); Change("maxLevel", nil); ClosePopup() end },
    }, 276, 255, { actionText = "Apply level range", actionID = "level-apply", hint = "Character levels, separate from dungeon suggestions.", action = function()
        local a, b = tonumber(lo.value), tonumber(hi.value)
        if a then a = math.max(1, math.min(255, math.floor(a))) end
        if b then b = math.max(1, math.min(255, math.floor(b))) end
        if a and b and a > b then a, b = b, a end
        Change("minLevel", a); Change("maxLevel", b); ClosePopup()
    end })
end
PresetsMenu = function()
    local name = { id = "preset-name", input = true, value = "", y = 25, height = 27 }
    local entries = { { text = "Save current filters as", header = true, y = 0, height = 24 }, name,
        { id = "preset-save", text = "Save preset", y = 57, height = 28, action = function()
            if GF.SavePreset(name.value) then PresetsMenu() end
        end } }
    local y = 92
    for _, value in ipairs(GF.GetPresets()) do
        local key = value
        entries[#entries + 1] = { id = "preset-load-" .. key, text = key, icon = R.PATH .. [[media\icons\profiles-small]], y = y, height = 28, width = 228,
            tip = "Load the saved filters. Refresh if its dungeon scope differs.", close = true, action = function() GF.LoadPreset(key) end }
        entries[#entries + 1] = { id = "preset-remove-" .. key, text = "Remove", x = 231, y = y, width = 76, height = 28,
            action = function() GF.DeletePreset(key); PresetsMenu() end }; y = y + 30
    end
    Menu(f.presets, "Presets", "presets", entries, 350, math.min(370, y + 54))
end
local function Selected(button, selected)
    selected = selected == true
    if button.twichSelected == selected then return end
    button.twichSelected = selected
    if button.twichCraft then button.twichCraft:SetSkin(selected and "selection" or "segment") end
    if button.roleChip and button.twichCraft then button.twichCraft:SetTint(selected and .42 or 1, selected and .83 or 1, selected and .73 or 1) end
    if button.pick then button.pick:SetShown(selected == true) end
    if button.finderTab or button.myRole then
        CL().Font(button.text, button.finderTab and 18 or 14, true, selected and "strong" or "body")
        button.text:SetTextColor(unpack(selected and { 1, .84, .49 } or IVORY))
    end
end
function W.ActiveFilterText(filters, players)
    local parts = {}
    local roles = {}
    for _, role in ipairs(ROLES) do if filters.roles and filters.roles[role] then roles[#roles + 1] = ROLE_NAME[role] end end
    if #roles > 0 then parts[#parts + 1] = (players and "Roles: " or "Open roles: ") .. table.concat(roles, "/") end
    local classes = 0; for _ in pairs(filters.classes or {}) do classes = classes + 1 end
    if players and classes > 0 then parts[#parts + 1] = classes .. (classes == 1 and " class" or " classes") end
    if filters.playstyle then
        local label = GetGeneralPlaystyleString and GetGeneralPlaystyleString(filters.playstyle)
        parts[#parts + 1] = label and label ~= "" and label or "Playstyle"
    end
    if filters.maxAge then parts[#parts + 1] = "Under " .. math.floor(filters.maxAge / 60) .. " min" end
    if filters.friendsOnly then parts[#parts + 1] = "Friends" end
    if filters.guildOnly then parts[#parts + 1] = "Guild" end
    if filters.sort and filters.sort ~= "default" then parts[#parts + 1] = "Sort: " .. (filters.sort == "newest" and "newest" or "activity") end
    return table.concat(parts, " · ")
end
local function Row(index)
    local row = CreateFrame("Button", nil, f.list)
    row:SetPoint("TOPLEFT", 8, -8 - (index - 1) * ROW_H); row:SetSize(LIST_W - (R.QuietForged and 26 or 20), ROW_H)
    if R.QuietForged then
        row.sharedRow = R.QuietForged.Row(row)
        row.sharedRow:SetStripe(index % 2 == 0)
    else
        row.background = L().Solid(row, "BACKGROUND", { .14, .105, .076 }, index % 2 == 0 and .2 or .06); row.background:SetAllPoints()
        row.selection = R.CraftLook.Sheet(row, "selection", { layer = "BACKGROUND", sub = 3, corner = 8, inset = { 1, 1, 1, 1 } })
        row.hover = R.CraftLook.Sheet(row, "selection-hot", { layer = "BACKGROUND", sub = 2, corner = 8, inset = { 1, 1, 1, 1 } }); row.hover:SetAlpha(.6); row.hover:Hide()
    end
    row.recruitEdge = L().Solid(row, "OVERLAY", { .96, .71, .29 }, 1)
    row.recruitEdge:SetPoint("TOPLEFT", 1, -3); row.recruitEdge:SetPoint("BOTTOMLEFT", 1, 3); row.recruitEdge:SetWidth(2); row.recruitEdge:Hide()
    row.recruitMotion = Attention(row.recruitEdge)
    row.rail = { SetShown = function() end }
    row.rule = Rule(row, 4, ROW_H - 1, LIST_W - 29)
    row.icon = row:CreateTexture(nil, "OVERLAY"); row.icon:SetSize(34, 34); row.icon:SetPoint("LEFT", 8, 0)
    row.title = Text(row, 17, true); row.title:SetPoint("TOPLEFT", 50, -1); row.title:SetSize(313, 22)
    row.meta = Text(row, 13, false, MUTED); row.meta:SetPoint("TOPLEFT", 50, -23); row.meta:SetSize(303, 16)
    row.count = Text(row, 12, false, MUTED); row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -158, -6); row.count:SetSize(150, 16); row.count:SetJustifyH("RIGHT")
    row.composition = RoleStrip(row, ROLE_BADGE_SIZE); row.composition:SetPoint("RIGHT", -9, 0)
    row.roles = Text(row, 13, false, MUTED); row.roles:SetPoint("RIGHT", -9, 0); row.roles:SetSize(143, 19); row.roles:SetJustifyH("RIGHT")
    row.leader = Text(row, 15, false)
    row.leaderMeta = Text(row, 13, false, MUTED)
    -- Optional Adventure Center badges (wishlist drops in the listed dungeons; your private note of the leader).
    -- Each pairs an icon with text, so neither relies on colour; hidden unless turned on in its settings.
    row.badges = CreateFrame("Frame", nil, row); row.badges:SetSize(120, 18)
    row.wishIcon = row.badges:CreateTexture(nil, "OVERLAY"); row.wishIcon:SetSize(14, 14)
    row.wishIcon:SetTexture([[Interface\Common\ReputationStar]]); row.wishIcon:SetTexCoord(0, .5, 0, .5)
    row.wishText = Text(row.badges, 12, false, { .95, .80, .42 })
    row.metText = Text(row.badges, 12, false, { .80, .86, .70 })
    row.metStar = row.badges:CreateTexture(nil, "OVERLAY"); row.metStar:SetSize(13, 13)
    row.metStar:SetTexture([[Interface\Common\ReputationStar]]); row.metStar:SetTexCoord(0, .5, 0, .5)
    row:SetScript("OnClick", function(self) if review then return end; ClosePopup(); if self.result then GF.Select(self.result.id) end end)
    if not R.QuietForged then row:SetScript("OnEnter", function() row.hover:Show() end); row:SetScript("OnLeave", function() row.hover:Hide() end) end
    Tip(row, function() return row.result and (GF.mode == "players" and row.result.leader or row.result.activityName) end, function()
        local r = row.result; if not r then return end
        return (r.leader or "Unknown leader") .. "\nLevel " .. (r.level or "?") .. " " .. (r.className or "") .. " · " .. (r.zone or "Location unknown")
            .. "\n" .. RoleText(GF.mode == "players" and r.roles or r.openings, GF.mode ~= "players")
            .. (GF.mode == "players" and r.specName and ("\nSpecialization · " .. r.specName) or "")
            .. (function() local info = W.ListingInfo(r, GF.mode == "players"); if row.badgeTip and info.rating then info.rating, info.runs = nil, nil end
                local l = InfoLines(info); return #l > 0 and "\n" .. table.concat(l, "\n") or "" end)()
            .. (r.listingNote and "\nGroup note: " .. r.listingNote or "")
            .. (row.sumTip and "\n" .. row.sumTip or "")
            .. (row.fitTip and "\n" .. row.fitTip or "")
            .. (r.recruitMatch and "\n" .. r.recruitMatch or "")
            .. (r.contacted and "\n" .. r.contacted .. " this session" or "")
            .. (row.badgeTip and "\n" .. row.badgeTip or "")
    end)
    rows[index] = row
end
-- Badges come from the Adventure Center only while it is on; the listing's own activity IDs and leader name are the
-- only inputs, so a badge never claims an activity or a person the client did not give.
function W.PaintBadges(row, r, players)
    local AC = R.Adventure
    local b = not review and AC and AC.active and AC.Badges and AC.Badges(r, players, GF.GetActivities())
    row.badgeTip = b and b.tip or nil
    if not b or (not b.wish and not b.met) then row.badges:Hide(); return 0 end
    row.badges:Show(); row.badges:ClearAllPoints()
    row.badges:SetPoint("TOPRIGHT", row, "TOPRIGHT", -158, -25)
    local x = 0
    row.metText:SetShown(b.met ~= nil); row.metStar:SetShown(false)
    if b.met then
        local stars = b.met:match("^(%d)/5$")
        row.metStar:SetShown(stars ~= nil)
        SetText(row.metText, stars or b.met); row.metText:ClearAllPoints(); row.metText:SetPoint("RIGHT", row.badges, "RIGHT", 0, 0)
        row.metText:SetWidth(math.min(90, row.metText:GetStringWidth() + 2)); row.metText:SetJustifyH("RIGHT")
        x = row.metText:GetWidth() + 8
        if stars then
            row.metStar:ClearAllPoints(); row.metStar:SetPoint("RIGHT", row.metText, "LEFT", -2, 0)
            x = x + 15
        end
    end
    row.wishIcon:SetShown(b.wish ~= nil); row.wishText:SetShown(b.wish ~= nil)
    if b.wish then
        local star = AC.UI and AC.UI.Emblem and AC.UI.Emblem("wishlist", 18)
        row.wishIcon:SetTexture(star or [[Interface\Common\ReputationStar]])
        row.wishIcon:SetTexCoord(0, star and 1 or .5, 0, star and 1 or .5)
        SetText(row.wishText, b.wish); row.wishText:ClearAllPoints(); row.wishText:SetPoint("RIGHT", row.badges, "RIGHT", -x, 0)
        row.wishText:SetWidth(math.min(40, row.wishText:GetStringWidth() + 2)); row.wishText:SetJustifyH("RIGHT")
        row.wishIcon:ClearAllPoints(); row.wishIcon:SetPoint("RIGHT", row.wishText, "LEFT", -2, 0)
        x = x + row.wishText:GetWidth() + 18
    end
    return x
end
local function SetBrowseHidden(hidden)
    for _, region in ipairs(f.browseRegions) do
        if hidden then
            if f.browseVisibility[region] == nil then f.browseVisibility[region] = region:IsShown() == true end
            region:Hide()
        elseif f.browseVisibility[region] ~= nil then
            region:SetShown(f.browseVisibility[region])
            f.browseVisibility[region] = nil
        end
    end
end

local function Build()
    if f then return end
    f = CreateFrame("Frame", "TwichUIGroupFinder", UIParent); W.frame = f
    f:SetSize(WIDTH, HEIGHT); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not embedded then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:Hide()
    -- The standalone window's shell and title strip; the Adventure Center draws its own around an embedded browser.
    local header = CreateFrame("Frame", nil, f); header:SetAllPoints(); header:SetFrameLevel(f:GetFrameLevel() + 2); f.header = header
    f.crest = header:CreateTexture(nil, "OVERLAY"); f.crest:SetTexture(R.PATH .. [[media\icon]]); f.crest:SetSize(38, 38); f.crest:SetPoint("TOPLEFT", 14, -3)
    f.title = Text(header, 23, true); f.title:SetPoint("TOPLEFT", 59, -6); f.title:SetSize(530, 32); f.title:SetText("TwichUI Group Finder")
    f.native = Button(header, "Blizzard Browse", 730, 9, 142, 25, function() GF.ReturnToNative() end)
    f.close = R.FrameLook.Close(header, function() if review then W.HideReview() else GF.Close() end end); f.close:SetPoint("TOPRIGHT", -13, -10); f.close:SetSize(24, 24)
    f.filterFace = CreateFrame("Frame", nil, f)
    f.filterFace:SetFrameLevel(f:GetFrameLevel())
    CL().PanelFace(f.filterFace, "walnut")
    f.tabs = {}
    f.tabs.groups = Button(f, "Find a Group", 18, 43, 154, 31, function() W.CloseListing(); ClosePopup(); GF.SetMode("groups") end, "segment")
    f.tabs.players = Button(f, "Recruit Players", 178, 43, 161, 31, function() W.CloseListing(); ClosePopup(); GF.SetMode("players") end, "segment")
    f.tabs.listing = Button(f, "List Myself", 300, 43, 110, 31, function() W.OpenListing() end, "segment")
    for mode, tab in pairs(f.tabs) do
        tab.finderTab = true; tab.text:SetHeight(24)
        tab.icon = tab:CreateTexture(nil, "OVERLAY"); tab.icon:SetPoint("LEFT", 14, 0); tab.icon:SetSize(29, 29)
        tab.icon:SetTexture(R.PATH .. [[media\adventure\emblem-]] .. (mode == "groups" and "company"
            or mode == "listing" and "wayfinder" or "pennant") .. ".tga")
    end
    local myRoleTitle = Text(f, 15, false); CL().Font(myRoleTitle, 15, true, "strong")
    myRoleTitle:SetPoint("TOPLEFT", 355, -43); myRoleTitle:SetSize(64, 19); myRoleTitle:SetText("My role")
    f.myRoleTitle = myRoleTitle
    f.myRoleSource = Text(f, 11, false, MUTED); f.myRoleSource:SetPoint("TOPLEFT", 355, -61); f.myRoleSource:SetSize(64, 13)
    f.myRoles = {}
    for i, role in ipairs(ROLES) do
        local key = role
        local b = Button(f, ROLE_NAME[role], 419 + (i - 1) * 77, 43, 73, 31, function() GF.SetOption("myRole", key) end, "segment")
        b.myRole = true; b.art = RoleIcon(b, role, 5, 5, 21)
        b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 27, 0); b.text:SetPoint("RIGHT", -2, 0); b.text:SetJustifyH("LEFT")
        b.gameRole = L().Solid(b, "OVERLAY", { .97, .79, .39 }, .85); b.gameRole:SetPoint("BOTTOMLEFT", 6, 3); b.gameRole:SetSize(19, 2)
        Tip(b, role == "DAMAGER" and "Damage dealer" or ROLE_NAME[role], "Use this role for local group matching and solo recruitment planning. Your Blizzard listing is unchanged.")
        f.myRoles[role] = b
        b.pick = L().Solid(b, "OVERLAY", { 1, .78, .30 }, 1); b.pick:SetPoint("BOTTOMLEFT", 4, 2); b.pick:SetPoint("BOTTOMRIGHT", -4, 2); b.pick:SetHeight(3); b.pick:Hide()
    end
    f.myRoles.auto = Button(f, "Auto", 650, 43, 59, 31, function() GF.SetOption("myRole", "auto") end, "segment")
    f.myRoles.auto.myRole = true
    f.myRoles.auto.pick = L().Solid(f.myRoles.auto, "OVERLAY", { 1, .78, .30 }, 1); f.myRoles.auto.pick:SetPoint("BOTTOMLEFT", 4, 2); f.myRoles.auto.pick:SetPoint("BOTTOMRIGHT", -4, 2); f.myRoles.auto.pick:SetHeight(3); f.myRoles.auto.pick:Hide()
    f.myRoles.auto.art = f.myRoles.auto:CreateTexture(nil, "OVERLAY")
    f.myRoles.auto.art:SetTexture(R.PATH .. [[media\adventure\emblem-wayfinder.tga]])
    Tip(f.myRoles.auto, "Use game roles", function()
        local roles, source = GF.Model.SearchRoles(GF.party, "auto")
        if source == "unknown" then return "The game reported no selected or assigned role." end
        return RoleText(roles) .. (source == "advertised" and " · role advertised through the game." or " · role assigned by the game.")
    end)
    f.back = Button(f, "Restore browse filters", 338, 45, 160, 23, function() ClosePopup(); GF.ClearContext() end)
    f.back:Hide()
    Tip(f.back, "Temporary adventure search", "Restore the browsing mode and filters you were using before you opened this adventure.")
    f.filterRule = Rule(f, 12, 76, WIDTH - 24)
    f.activities = Button(f, "Dungeons · All", 18, 84, 240, 28, function() pickerSearch = ""; ActivitiesMenu() end, "dropdown")
    f.activityLabel = Text(f, 15, false, IVORY); f.activityLabel:SetText("Dungeon scope")
    f.searchLabel = Text(f, 15, false, IVORY); f.searchLabel:SetText("Find in results")
    L().Chevron(f.activities, f.activities, "RIGHT", -12, 0, true, IVORY)
    Tip(f.activities, "Selected dungeons", function()
        local filters, names = Filters(), {}
        if filters.activitiesNone then return "No dungeons selected. Open the picker to choose." end
        if not next(filters.activities or {}) then return "All available dungeon activities. Click to choose a narrower scope." end
        for _, a in ipairs(Activities()) do if filters.activities[a.id] then names[#names + 1] = a.name end end
        return table.concat(names, "\n") .. (GF.queryDirty and "\nSearch selected dungeons to fetch this scope." or "")
    end)
    f.roleLabel = Text(f, 11, false, MUTED); f.roleLabel:SetPoint("TOPLEFT", 274, -79); f.roleLabel:SetSize(240, 15)
    f.roles = {}
    for i, role in ipairs(ROLES) do
        local key = role
        local b = Button(f, "   " .. ROLE_NAME[role], 273 + (i - 1) * 80, 96, 77, 26, function() ToggleSet("roles", key) end, "segment")
        b.roleChip = true; RoleIcon(b, role, 6, 5, 16); CL().Font(b.text, 12, true); f.roles[role] = b
        Tip(b, "Match any selected role", "Several chips use OR: a listing can match any selected role. No selected chips means all roles. The party toggle adds its own condition.")
    end
    f.needs = Button(f, "", 526, 91, 211, 28, function() Change("needsRole", not Filters().needsRole) end)
    f.check = Indicator(f.needs); f.check:SetPoint("LEFT", 7, 0)
    f.needs.text:ClearAllPoints(); f.needs.text:SetPoint("LEFT", 31, 0); f.needs.text:SetPoint("RIGHT", -6, 0); CL().Font(f.needs.text, 13, true)
    Tip(f.needs, "Role matching", function()
        if GF.mode == "players" then
            local openings, planned = GF.Model.RecruitOpenings(GF.party, GF.Model.GetOption("myRole"))
            if planned then return "Find candidates for a planned five-player party with your selected role. Confirm actual party roles when you group up." end
            if openings then return "Match the openings in your current party. Selected player role chips narrow this further." end
            if GF.party and GF.party.solo then return "Choose Tank, Healer or DPS under My Role to plan the remaining roles for a solo group." end
            return GF.party and GF.party.reason or "Party roles are unavailable. Manual role chips remain usable."
        end
        return "Match openings for My Role. Open Roles chips narrow this further. " .. (W.roleSourceTip or "")
    end)
    f.more = Button(f, "More filters", 752, 91, 150, 28, MoreMenu)
    f.activeNote = Text(f, 12, false, { .94, .79, .43 }); f.activeNote:SetSize(370, 16); f.activeNote:SetJustifyH("LEFT"); f.activeNote:Hide()
    f.search = Edit(f, 18, 124, 494, "", function(value) Change("search", value) end)
    f.searchHint = CL().SearchDecoration(f.search, "Search groups")
    f.level = Button(f, "Any level", 359, 124, 153, 27, LevelMenu, "dropdown"); L().Chevron(f.level, f.level, "RIGHT", -12, 0, true, IVORY)
    f.presets = Button(f, "Presets", 526, 124, 143, 27, PresetsMenu, "dropdown"); L().Chevron(f.presets, f.presets, "RIGHT", -12, 0, true, IVORY)
    f.refresh = Button(f, "Refresh", 680, 124, 222, 27, function() ClosePopup(); f.search:ClearFocus(); GF.Refresh() end, "confirmation")
    Tip(f.refresh, "Refresh groups", "Searches the selected dungeons. Only this click, the picker Search button, or the refresh key starts a native query. Local filters never search.")
    f.list = CreateFrame("Frame", nil, f); f.list:SetPoint("TOPLEFT", 13, -158); f.list:SetSize(LIST_W, 357); CL().PanelFace(f.list, "espresso")
    f.list.heading = Text(f.list, 15, true); f.list.heading:SetPoint("TOPLEFT", 13, -5); f.list.heading:SetHeight(23)
    f.list.columns = Text(f.list, 12, false, MUTED); f.list.columns:SetPoint("TOPRIGHT", -18, -8); f.list.columns:SetHeight(19)
    f.list.leader = Text(f.list, 13, false, MUTED); f.list.leader:SetHeight(19); f.list.leader:SetText("Leader")
    f.detail = CreateFrame("Frame", nil, f); f.detail:SetPoint("TOPLEFT", 605, -158); f.detail:SetSize(DETAIL_W, 357); CL().PanelFace(f.detail, "walnut")
    local function ScrollValue(_, value)
        if not painting then offset = math.floor(value + .5); W.Render() end
    end
    if R.QuietForged then
        f.slider = R.DesignComponents.Scrollbar(R.QuietForged.Context(f.list), f.list, function(value) ScrollValue(nil, value) end, 1, 1)
        f.slider:SetPoint("TOPRIGHT", -4, -9); f.slider:SetHeight(337)
        f.list.ScrollBar = f.slider
    else
        f.slider = CreateFrame("Slider", nil, f.list); f.slider:SetPoint("TOPRIGHT", -4, -9); f.slider:SetSize(10, 337)
        f.slider:SetOrientation("VERTICAL"); f.slider:SetMinMaxValues(0, 0); f.slider:SetValueStep(1)
        f.slider:SetThumbTexture(R.PATH .. [[media\style-v2\craft\slider-thumb.tga]])
        local thumb = f.slider:GetThumbTexture(); thumb:SetSize(5, 24)
        f.list.ScrollBar = f.slider; CL().ScrollRail(f.list)
        f.slider:SetScript("OnValueChanged", ScrollValue)
    end
    f.list:EnableMouseWheel(true); f.list:SetScript("OnMouseWheel", function(_, delta)
        offset = math.max(0, math.min(math.max(0, #(GF.rows or {}) - visible), offset - delta)); W.Render()
    end)
    for i = 1, VISIBLE do Row(i) end
    f.emptyArt = f.list:CreateTexture(nil, "ARTWORK"); f.emptyArt:SetSize(48, 48); f.emptyArt:SetPoint("TOP", 0, -41)
    f.empty = Text(f.list, 16, true, MUTED); f.empty:SetPoint("CENTER", 0, 15); f.empty:SetSize(500, 78); f.empty:SetWordWrap(true); f.empty:SetJustifyH("CENTER")
    f.clear = Button(f.list, "Clear local filters", 190, 219, 200, 28, function() GF.ClearFilters() end); f.clear:Hide()
    local d = f.detail
    d.hero = d:CreateTexture(nil, "ARTWORK"); d.hero:SetPoint("TOPLEFT", 4, -4); d.hero:SetPoint("TOPRIGHT", -4, -4); d.hero:SetHeight(103); d.hero:Hide()
    d.shade = L().Solid(d, "ARTWORK", { .06, .045, .033 }, 1); d.shade:SetDrawLayer("ARTWORK", 1); d.shade:SetAllPoints(d.hero); d.shade:Hide()
    L().Fade(d.shade, { .06, .045, .033 }, .05, .92, "VERTICAL")
    d.emblem = d:CreateTexture(nil, "ARTWORK"); d.emblem:SetPoint("TOP", 0, -84); d.emblem:SetSize(54, 54); d.emblem:Hide()
    d.title = Text(d, 21, true); d.title:SetPoint("TOPLEFT", 13, -10); d.title:SetSize(276, 43); d.title:SetWordWrap(true); d.title:SetJustifyV("TOP")
    if d.title.SetMaxLines then d.title:SetMaxLines(2) end
    if d.title.SetNonSpaceWrap then d.title:SetNonSpaceWrap(true) end
    d.titleArea = CreateFrame("Frame", nil, d); d.titleArea:SetAllPoints(d.title); d.titleArea:EnableMouse(true)
    Tip(d.titleArea, function()
        local listing = GF.selected or d.candidate
        return listing and (GF.mode == "players" and listing.leader or listing.activityName)
    end)
    d.meta = Text(d, 13); d.meta:SetPoint("TOPLEFT", 13, -53); d.meta:SetSize(276, 20)
    d.zone = Text(d, 12, false, GREEN); d.zone:SetPoint("TOPLEFT", 13, -76); d.zone:SetSize(276, 19)
    d.rule = Rule(d, 12, 101, 278)
    d.summary = Text(d, 14, false, IVORY); d.summary:SetSize(276, 20); d.summary:SetJustifyH("LEFT"); d.summary:Hide()
    d.vacant = Text(d, 12, false, MUTED); d.vacant:SetSize(276, 16); d.vacant:SetJustifyH("LEFT"); d.vacant:Hide()
    d.section = Text(d, 16, true); d.section:SetPoint("TOPLEFT", 13, -105); d.section:SetSize(276, 23)
    d.slots = {}
    for i = 1, 5 do
        local slot = CreateFrame("Button", nil, d)
        slot:SetSize(276, 24)
        if i == 1 then slot:SetPoint("TOPLEFT", d.section, "BOTTOMLEFT", 0, -2)
        else slot:SetPoint("TOPLEFT", d.slots[i - 1], "BOTTOMLEFT", 0, -1) end
        if R.QuietForged then
            slot.sharedRow = R.QuietForged.Row(slot)
            slot.sharedRow:SetStripe(i % 2 == 0)
        else
            slot.face = CL().Sheet(slot, "field", { layer = "BACKGROUND", corner = 5 })
        end
        slot.icon = RoleIcon(slot, nil, 6, 3, 18)
        slot.classIcon = slot:CreateTexture(nil, "ARTWORK"); slot.classIcon:SetPoint("RIGHT", -7, 0); slot.classIcon:SetSize(19, 19)
        slot.text = Text(slot, 13); slot.text:SetPoint("LEFT", 32, 0); slot.text:SetWidth(209)
        slot.stars = {}
        for k = 1, 5 do
            local star = slot:CreateTexture(nil, "OVERLAY"); star:SetSize(11, 11); star:Hide()
            star:SetTexture([[Interface\Common\ReputationStar]]); star:SetTexCoord(0, .5, 0, .5)
            star:SetPoint("RIGHT", slot, "RIGHT", -31 - (k - 1) * 11, 0)
            slot.stars[k] = star
        end
        slot:SetScript("OnClick", function(self)
            if review then return end
            if self.more and d.roster then
                local entries = {}
                for j, member in ipairs(d.roster) do
                    entries[j] = { text = member.name or "Member name unavailable", secondary = ROLE_NAME[member.role],
                        disabled = true, y = (j - 1) * 36, height = 35 }
                end
                Menu(self, "Full roster", "party-roster", entries, 300, math.min(390, 54 + #entries * 36))
                return
            end
            if GF.mode ~= "players" or not GF.selected then return end
            local entries = {}; for j, id in ipairs(GF.selected.activities or {}) do
                local a = Activity(id); entries[#entries + 1] = { text = a.name, icon = a.iconSmall or a.icon, disabled = true, y = (j - 1) * 31, height = 30 }
            end
            Menu(self, "Listed dungeons", "listed", entries, 350, math.min(380, 54 + #entries * 31))
        end)
        Tip(slot, function() return slot.fullName end, function()
            if GF.mode == "players" then return "Click to see every listed dungeon." end
            return slot.more and "Click to see every reported party member." or W.MemberTooltip(slot.member)
        end)
        d.slots[i] = slot
    end
    d.partyTitle = Text(d, 16, true); d.partyTitle:SetPoint("TOPLEFT", 13, -214); d.partyTitle:SetSize(276, 23); d.partyTitle:SetText("Your party")
    d.partyInfo = Text(d, 13); d.partyInfo:SetPoint("TOPLEFT", 13, -240); d.partyInfo:SetSize(276, 32); d.partyInfo:SetWordWrap(true)
    d.matches = Text(d, 12, false, { .94, .79, .43 }); d.matches:SetPoint("TOPLEFT", 14, -257); d.matches:SetSize(273, 19)
    d.note = Text(d, 13, false, IVORY); d.note:SetSize(270, 42); d.note:SetWordWrap(true); d.note:Hide()
    local noteArea = CreateFrame("Frame", nil, d); noteArea:SetAllPoints(d.note); noteArea:EnableMouse(true); noteArea:Hide()
    d.noteArea = noteArea
    Tip(noteArea, "Listing details", function() return d.noteFull end)
    d.whisper = Button(d, "Whisper leader", 13, 280, 276, 31, function() GF.Contact("whisper") end, "confirmation")
    d.invite = Button(d, "Invite", 152, 280, 137, 31, function() GF.Contact("invite") end, "confirmation")
    d.select = Button(d, "Select this listing", 13, 280, 276, 31, function()
        local candidate = d.candidate
        if not candidate then return end
        for i, row in ipairs(GF.rows) do
            if row == candidate then
                W.RevealRow(i)
                GF.Select(candidate.id)
                break
            end
        end
    end, "confirmation")
    d.select:Hide()
    Tip(d.select, "Select this listing", "Review its contact options. Selecting does not send a message or an invite.")
    Tip(d.whisper, "Whisper", function() return GF.ContactReason("whisper") end); Tip(d.invite, "Invite", function() return GF.ContactReason("invite") end)
    d.reason = Text(d, 11, false, MUTED); d.reason:SetPoint("TOPLEFT", 13, -317); d.reason:SetSize(276, 31); d.reason:SetWordWrap(true)
    d.reasonArea = CreateFrame("Frame", nil, d); d.reasonArea:SetAllPoints(d.reason); d.reasonArea:EnableMouse(true)
    Tip(d.reasonArea, "Contact availability", function() return W.actionReason end)
    d.journal = Button(d, "Adventure Journal", 13, 320, 142, 26, function()
        local a = Adventure()
        if a and d.activity then a.Window.Open("journal", { instance = d.activity.id }) end
    end)
    d.prep = Button(d, "Check readiness", 161, 320, 128, 26, function()
        local a = Adventure()
        if a and d.activity then a.Window.Open("readiness", { instance = d.activity.id }) end
    end)
    d.empty = Text(d, 14, false, MUTED); d.empty:SetPoint("TOPLEFT", 13, -76); d.empty:SetSize(276, 90); d.empty:SetWordWrap(true)
    d.empty:SetText("Select a result to see its party, dungeons and available actions.")
    f.bottomRule = Rule(f, 12, 521, WIDTH - 24)
    f.count = Text(f, 13); f.count:SetPoint("BOTTOMLEFT", 18, 9); f.count:SetSize(284, 20)
    f.recruitNotice = Button(f, "", 0, 0, 208, 26, function(self)
        local count = GF.RecruitUnread()
        if count <= 1 then GF.OpenRecruitMatch(); return end
        local matches = {}
        for _, row in ipairs(GF.rows) do
            if row.recruitMatch and row.recruitUnread then
                local identity = row.identity
                matches[#matches + 1] = { text = (row.leader or "Recruit") .. " · " .. row.recruitMatch,
                    id = "recruit-result-" .. row.id, close = true, action = function() GF.OpenRecruitMatch(identity) end,
                    y = #matches * 31, height = 30 }
            end
        end
        Menu(self, "New recruitment matches", "recruits", matches, 330, math.min(357, 54 + #matches * 31))
    end, "confirmation")
    Tip(f.recruitNotice, "New recruits", "Review the current candidates who match your filters. Reviewing a listing does not contact anyone.")
    f.status = Text(f, 13, false, MUTED); f.status:SetPoint("TOPRIGHT", -18, -43); f.status:SetSize(188, 22); f.status:SetJustifyH("RIGHT")
    f.statusArea = CreateFrame("Frame", nil, f); f.statusArea:SetAllPoints(f.status); f.statusArea:EnableMouse(true)
    Tip(f.statusArea, "Search status", function() return W.statusDetail end)
    f.live = Text(f, 12, false, GREEN); f.live:SetPoint("TOPRIGHT", -18, -64); f.live:SetHeight(14); f.live:SetJustifyH("RIGHT")
    f.browseRegions = { f.filterRule, f.filterFace, f.activityLabel, f.searchLabel, f.activities, f.roleLabel,
        f.needs, f.more, f.search, f.level, f.presets, f.refresh, f.list, f.detail, f.bottomRule, f.count, f.back,
        f.recruitNotice, f.status, f.statusArea, f.live, f.myRoleTitle, f.myRoleSource, f.activeNote }
    for _, buttons in ipairs({ f.roles, f.myRoles }) do
        for _, button in pairs(buttons) do f.browseRegions[#f.browseRegions + 1] = button end
    end
    f.browseVisibility = {}
    f:SetScript("OnHide", function()
        ClosePopup(); f.search:ClearFocus()
        if f.listing then f.listing:Hide() end
        SetBrowseHidden(false)
        if review then EndReview() else GF.OnWindowHidden() end
    end)
end

local function ScopedDungeon(adventure, players, filters)
    if not adventure or players or filters.activitiesNone then return end
    local scope
    for id in pairs(filters.activities or {}) do
        local inst = adventure.Recommend.ForActivity(Activity(id))
        if not inst or scope and inst ~= scope then return end
        scope = inst
    end
    return scope
end

local function EmbeddedDetail(d, r, players, scope)
    local a = Adventure()
    local inst, fit, rank = scope
    if a and r then inst, fit, rank = a.GroupLevelFit(r, a.Recommend.Level()) end
    d.activity = inst
    local shortcuts = inst and not players
    d.hero:SetShown(inst ~= nil); d.shade:SetShown(inst ~= nil)
    if inst then
        d.hero:SetTexture(a.UI.BannerPath(inst)); d.hero:SetTexCoord(0, 1, .14, .86)
    end
    d.emblem:SetShown(a ~= nil and r == nil and not scope)
    if a and not r and not scope then d.emblem:SetTexture(a.UI.Art("groupFinder")) end
    d.journal:SetShown(shortcuts == true); d.prep:SetShown(shortcuts == true)
    d.matches:SetShown(false)
    if not (a and r and not players and inst) then return end
    local _, complete = GF.Model.RoleSlots(r, false)
    d.zone:SetText(fit or "Suggested levels unavailable")
    d.zone:SetTextColor(unpack(rank == 1 and GREEN or rank == 4 and { .96, .74, .30 } or MUTED))
    local quests = a.Recommend.Quests()[a.Content.Normalize(inst.name)]
    local count = quests and quests.count - quests.complete or 0
    local wished = a.Loot.WishedCount(inst.id)
    if count > 0 or wished > 0 or r.newPlayerFriendly then
        local matches = {}
        if r.newPlayerFriendly then matches[#matches + 1] = "New-player friendly" end
        if count > 0 then matches[#matches + 1] = count .. (count == 1 and " quest in your log" or " quests in your log") end
        if wished > 0 then matches[#matches + 1] = wished .. (wished == 1 and " wished reward" or " wished rewards") end
        SetText(d.matches, table.concat(matches, "  ·  ")); d.matches:Show()
    end
end

local function DetailLayout(d, hero, empty, scope)
    local extraHero = hero and (viewport >= 375 and 20 or -12) or 0
    local extraNote = embedded and not scope and d.noteText and viewport >= 425 and LISTING_NOTE_H or 0
    local groups = GF.mode ~= "players"
    local style = (scope and "scope" or hero and "landscape" or empty and "empty" or "standard") .. extraHero .. "/" .. extraNote .. (groups and "g" or "p")
    d.note:SetShown(extraNote > 0); d.noteArea:SetShown(extraNote > 0)
    if extraNote > 0 then SetText(d.note, d.noteText) end
    if d.layout == style then return end
    d.layout = style
    d.hero:SetHeight(hero and 106 + extraHero or 103)
    PlaceAt(d.title, 13, hero and 46 + extraHero or empty and 146 or 10)
    d.title:SetHeight(hero and 37 or 43)
    PlaceAt(d.meta, 13, hero and 110 + extraHero or 53)
    PlaceAt(d.zone, 13, hero and 86 + extraHero or 76)
    PlaceAt(d.rule, 12, hero and 131 + extraHero or 101)
    PlaceAt(d.section, 13, hero and 134 + extraHero or 105)
    for _, slot in ipairs(d.slots) do slot:SetHeight(hero and 21 or 24) end
    PlaceAt(d.note, 14, hero and 270 + extraHero or 276)
    PlaceAt(d.matches, 14, hero and 270 + extraHero + extraNote or 257)
    PlaceAt(d.whisper, 13, (hero and 292 + extraHero or 280) + extraNote)
    PlaceAt(d.select, 13, (hero and 292 + extraHero or 280) + extraNote)
    PlaceAt(d.reason, 13, (hero and 325 + extraHero or 317) + extraNote)
    d.whisper:SetHeight(hero and 30 or 31)
    PlaceAt(d.journal, 13, scope and 197 or (hero and 357 + extraHero or 320) + extraNote)
    PlaceAt(d.prep, 161, scope and 197 or (hero and 357 + extraHero or 320) + extraNote)
    PlaceAt(d.empty, 13, scope and 113 + extraHero or empty and 183 or 76)
    d.empty:SetHeight(scope and 58 or 90)
    if groups and not scope and not empty then
        -- Actionable order: banner, summary, primary action, then roster.
        d.sumY = hero and 134 + extraHero or 99
        d.whisperY = d.sumY + 22
        PlaceAt(d.summary, 13, d.sumY)
        PlaceAt(d.whisper, 13, d.whisperY); PlaceAt(d.select, 13, d.whisperY)
        d.whisper:SetWidth(276); d.select:SetWidth(276)
    end
end

local function Details(scope, candidate)
    local d, r, players = f.detail, GF.selected or candidate, GF.mode == "players"
    local adventure = Adventure()
    d.candidate = candidate
    local info = W.ListingInfo(r, players)
    d.noteText = r and InfoSummary(info)
    d.noteFull = r and table.concat(InfoLines(info, players), "\n") .. (info.text and ("\nGroup note\n" .. info.text) or "")
    d.select:SetShown(candidate ~= nil)
    SetText(d.title, r and (players and r.leader or r.activityName) or scope and scope.name or (players and "Select a player" or "Select a group"))
    local titleSize = players and 18 or 21
    if d.titleSize ~= titleSize then CL().Font(d.title, titleSize, true, "serif"); d.titleSize = titleSize end
    d.titleArea:SetShown(r ~= nil)
    d.empty:SetShown(not r)
    for _, part in ipairs({ d.meta, d.zone, d.rule, d.section, d.whisper, d.reason, d.reasonArea }) do part:SetShown(r ~= nil) end
    d.invite:SetShown(GF.selected ~= nil and players); d.partyTitle:SetShown(r ~= nil and players); d.partyInfo:SetShown(r ~= nil and players)
    d.whisper:SetShown(GF.selected ~= nil)
    if not r then
        EmbeddedDetail(d, nil, players, scope)
        DetailLayout(d, scope ~= nil, adventure ~= nil, scope)
        d.zone:SetShown(scope ~= nil)
        if scope then
            SetText(d.zone, adventure.Window.LevelText(scope) .. (scope.zone and " · " .. scope.zone or ""))
            d.zone:SetTextColor(unpack(IVORY))
        end
        SetText(d.empty, scope and "Select a result to review its party and contact the leader."
            or "Select a result to see its party, dungeons and available actions.")
        for _, slot in ipairs(d.slots) do slot:Hide() end
        d.summary:Hide(); d.vacant:Hide()
        return
    end
    local identity = players and ("Level " .. (r.level or "?") .. " " .. (r.className or r.class or "Player"))
        or ((r.leader or "Unknown leader") .. " · Level " .. (r.level or "?"))
    SetText(d.meta, players and r.specName and (identity .. " · " .. r.specName) or identity)
    local near = not review and r.zone and R.QoLGroupFinderZones and R.QoLGroupFinderZones.Nearby(r.zone)
    SetText(d.zone, (r.zone or "Location unknown") .. (near and " · Same area" or "")); d.zone:SetTextColor(unpack(r.zone and GREEN or MUTED))
    SetText(d.section, players and "Listed for" or "Party")
    EmbeddedDetail(d, r, players)
    DetailLayout(d, d.activity ~= nil and not players)
    local roster = {}
    if not players then
        for _, role in ipairs(ROLES) do
            for _, member in ipairs(r.roster or {}) do if member.role == role then roster[#roster + 1] = member end end
        end
        for _, member in ipairs(r.roster or {}) do if not ROLE_ART[member.role] then roster[#roster + 1] = member end end
        for _ = #roster + 1, r.numMembers or 0 do roster[#roster + 1] = { name = "Member details unavailable" } end
    end
    d.roster = roster
    for i, slot in ipairs(d.slots) do
        slot.more = nil
        local name, role, icon, class, member
        if players then
            local id = r.activities and r.activities[i]
            if id and i <= 3 then local a = Activity(id); name, icon = a.name, a.iconSmall or a.icon end
        else
            member = roster[i]
            name, role, class = member and member.name, member and member.role, member and member.class
            if not name and i <= (r.numMembers or 0) then name = "Member name unavailable" end
            if i == #d.slots and #roster > i then
                name, role, class, member = ("+%d more members"):format(#roster - i + 1), nil, nil, nil
                slot.more = true
            end
        end
        slot:SetShown(name ~= nil); slot.fullName, slot.member = name, member
        if name then
            SetText(slot.text, name .. (players and i == 3 and #r.activities > 3 and (" +" .. (#r.activities - 3)) or ""))
            slot.icon:SetRole(role)
            slot.icon:SetDesaturated(member and member.open == true or false)
            slot.icon:SetAlpha(member and member.open and .46 or 1)
            if icon then slot.icon:SetTexture(icon); slot.icon:SetTexCoord(0, 1, 0, 1); slot.icon:Show() end
            local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            slot.classIcon:SetShown(adventure ~= nil and cc ~= nil)
            if cc then slot.classIcon:SetTexture(R.PATH .. [[media\guildloc\class-]] .. class .. "-small") end
            local ac = R.Adventure
            local found = not review and member and member.name and ac and ac.active and ac.Players and ac.Players.Lookup(member.name, nil)
            local rating = found and found.rating or 0
            for k, star in ipairs(slot.stars) do star:SetShown(k <= rating) end
            slot.text:SetWidth(209 - (rating > 0 and rating * 11 + 4 or 0))
            slot.text:SetTextColor(cc and cc.r or IVORY[1], cc and cc.g or IVORY[2], cc and cc.b or IVORY[3])
        end
    end
    local p = GF.party or {}
    if players then
        local partyY = 130 + math.min(3, #(r.activities or {})) * 25 + 12
        d.partyTitle:ClearAllPoints(); d.partyTitle:SetPoint("TOPLEFT", 13, -partyY)
        d.partyInfo:ClearAllPoints(); d.partyInfo:SetPoint("TOPLEFT", 13, -(partyY + 25))
    end
    local openings, planned = GF.Model.RecruitOpenings(p, GF.Model.GetOption("myRole"))
    SetText(d.partyInfo, planned and ("Solo plan · " .. RoleText(openings, true) .. " needed")
        or p.known and ((p.count or "?") .. " / 5 · " .. (p.count == 5 and "Party full" or RoleText(openings, true) .. " needed")) or p.reason or "Party roles unavailable")
    d.whisper:SetWidth(players and 130 or 276); d.whisper.text:SetText(players and "Whisper" or "Whisper leader")
    CL().Control(d.whisper, players and "secondary" or "confirmation")
    local whyWhisper, whyInvite
    if not candidate then
        whyWhisper = GF.ContactReason("whisper", r)
        if players then whyInvite = GF.ContactReason("invite", r) end
    end
    d.whisper:SetEnabled(whyWhisper == nil); d.invite:SetEnabled(whyInvite == nil)
    local reasons = {}
    if whyWhisper then reasons[#reasons + 1] = "Whisper: " .. whyWhisper end
    if players and whyInvite then reasons[#reasons + 1] = "Invite: " .. whyInvite end
    W.actionReason = #reasons > 0 and table.concat(reasons, "\n") or nil
    SetText(d.reason, W.actionReason or (r.contacted and r.contacted .. " this session" or ""))
    d.reason:SetShown(not candidate and (W.actionReason ~= nil or r.contacted ~= nil))
    d.reasonArea:SetShown(d.reason:IsShown())
    if not players and not scope and d.whisperY then
        local sum = GF.Model.Summary(r, (GF.Model.SearchRoles(GF.party, GF.Model.GetOption("myRole"))))
        d.summary:SetShown(true); SetText(d.summary, sum and sum.long or "Open roles not reported")
        d.summary:SetTextColor(unpack(sum and sum.mine and GREEN or IVORY))
        local top = d.whisperY + 34
        d.reason:ClearAllPoints(); d.reasonArea:ClearAllPoints(); d.reasonArea:SetAllPoints(d.reason)
        d.reason:SetPoint("TOPLEFT", 13, -top); d.reason:SetHeight(28)
        if d.reason:IsShown() then top = top + 30 end
        PlaceAt(d.rule, 12, top + 2); PlaceAt(d.section, 13, top + 6)
        local last, shown = d.section, 0
        for _, slot in ipairs(d.slots) do if slot:IsShown() then last = slot end end
        local prev = last
        local vacantText = sum and sum.openText
        if vacantText and sum.long and sum.long:find(vacantText, 1, true) then vacantText = nil end
        d.vacant:SetShown(vacantText ~= nil)
        if vacantText then
            SetText(d.vacant, vacantText); d.vacant:ClearAllPoints(); d.vacant:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 1, -5)
            d.vacant:SetTextColor(unpack(sum.mine and GREEN or MUTED)); prev = d.vacant
        end
        d.matches:ClearAllPoints(); d.matches:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 1, -4)
        if d.matches:IsShown() then prev = d.matches end
        d.note:ClearAllPoints(); d.note:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 1, -4)
    else
        d.summary:Hide(); d.vacant:Hide()
    end
end
local function ListingText(parent, x, y, size, color, height, wrap)
    local text = Text(parent, size, size >= 19, color)
    text:SetPoint("TOPLEFT", x, -y); text:SetPoint("RIGHT", -20, 0); text:SetHeight(height)
    text:SetWordWrap(wrap == true); text:SetJustifyV("TOP")
    return text
end

local function BuildListing()
    local p = CreateFrame("Frame", nil, f)
    f.listing = p
    p:SetPoint("TOPLEFT", 13, -83); p:SetPoint("BOTTOMRIGHT", -13, 14)
    p:EnableMouse(true)
    local backdrop = L().Solid(p, "BACKGROUND", { .09, .065, .04 }, 1); backdrop:SetAllPoints()
    CL().PanelFace(p, "walnut")
    local left = CreateFrame("Frame", nil, p)
    left:SetPoint("TOPLEFT", 10, -10); left:SetPoint("BOTTOMLEFT", 10, 10); left:SetWidth(421)
    CL().PanelFace(left, "espresso")
    local right = CreateFrame("Frame", nil, p)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, 0); right:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -10, 10)
    CL().PanelFace(right, "espresso")
    ListingText(left, 19, 17, 23, IVORY, 30):SetText("Your dungeon listing")
    ListingText(left, 20, 64, 16, IVORY, 22):SetText("Dungeons")
    p.dungeons = Button(left, "Choose dungeons", 19, 89, 382, 32, function()
        pickerSearch = ""; ListingActivitiesMenu(false)
    end, "dropdown")
    L().Chevron(p.dungeons, p.dungeons, "RIGHT", -13, 0, true, IVORY)
    p.chosen = ListingText(left, 20, 129, 14, MUTED, 39, true)
    ListingText(left, 20, 176, 16, IVORY, 22):SetText("Advertised roles")
    p.roles = {}
    for i, role in ipairs(ROLES) do
        local button = Button(left, "   " .. ROLE_NAME[role], 19 + (i - 1) * 128, 202, 120, 34,
            function() GF.Listing.ToggleRole(role) end, "segment")
        button.roleChip = true
        RoleIcon(button, role, 8, 7, 20)
        p.roles[role] = button
    end
    ListingText(left, 20, 252, 16, IVORY, 22):SetText("Playstyle")
    p.style = Button(left, "Choose a playstyle", 157, 244, 244, 32, function()
        local view, entries = GF.Listing.Get(), {}
        for _, style in ipairs(view.styles) do
            local id = style.id
            entries[#entries + 1] = { id = "list-style-" .. id, text = style.label, checked = id == view.style,
                radio = true, close = true, action = function() GF.Listing.SetStyle(id) end }
        end
        if #entries > 0 then Menu(p.style, "Playstyle", "listing-style", entries, 258, 165) end
    end, "dropdown")
    L().Chevron(p.style, p.style, "RIGHT", -13, 0, true, IVORY)
    p.feedback = ListingText(left, 20, 282, 14, MUTED, 48, true)
    p.publish = Button(left, "Publish listing", 19, 338, 185, 36, function() ClosePopup(); GF.Listing.Publish() end, "confirmation")
    p.reset = Button(left, "Reset draft", 214, 338, 187, 36, function() ClosePopup(); GF.Listing.Reset() end)
    p.state = ListingText(right, 19, 17, 23, IVORY, 29)
    p.elapsed = ListingText(right, 20, 51, 14, GREEN, 20)
    p.posted = ListingText(right, 20, 80, 14, IVORY, 37, true)
    p.advertised = ListingText(right, 20, 121, 14, MUTED, 20)
    ListingText(right, 20, 146, 16, IVORY, 23):SetText("Party activity")
    p.party = ListingText(right, 20, 173, 14, MUTED, 43, true)
    ListingText(right, 20, 221, 16, IVORY, 23):SetText("Listing notes")
    p.note = ListingText(right, 20, 249, 14, MUTED, 67, true)
    p.notesButton = Button(right, "Edit notes in Blizzard", 19, 338, 176, 36, function()
        ClosePopup()
        if not GF.OpenNativeListing() then SetText(p.feedback, "Open Blizzard Group Finder to edit and submit your notes.") end
    end)
    Tip(p.notesButton, "Blizzard listing editor", "Type and save your notes using the game’s secure listing controls.")
    p.remove = Button(right, "Remove listing", 205, 338, 162, 36, function() ClosePopup(); GF.Listing.Remove() end)
    p:Hide()
end

local function ListingNames(list)
    local first, count = {}, 0
    for _, id in ipairs(list) do
        count = count + 1
        if count <= 4 then first[count] = Activity(id).name end
    end
    return table.concat(first, " · ") .. (count > 4 and (" · +%d more"):format(count - 4) or "")
end

local function ListingCapacity(ids)
    local capacity
    for _, id in ipairs(ids) do
        local seats = Activity(id).capacity
        if not seats or (capacity and capacity ~= seats) then return end
        capacity = seats
    end
    return capacity
end

local function ListingClock(entry)
    if not entry or not entry.elapsed then return "" end
    local elapsed = math.floor(entry.elapsed)
    local time = elapsed >= 3600 and ("%dh %02dm"):format(math.floor(elapsed / 3600), math.floor(elapsed / 60) % 60)
        or ("%d:%02d"):format(math.floor(elapsed / 60), elapsed % 60)
    return (entry.ownsClock and "Listed for " or "Observed for ") .. time
end

function W.RenderListing()
    local p = f and f.listing
    if not p or not p:IsVisible() then return end
    local view = GF.Listing.Get()
    local entry = view.listing
    Selected(f.tabs.groups, false); Selected(f.tabs.players, false); Selected(f.tabs.listing, true)
    local ids = {}
    for id in pairs(view.selected) do ids[#ids + 1] = id end
    table.sort(ids)
    SetText(p.chosen, #ids == 0 and "Choose where you want to play." or ListingNames(ids))
    SetText(p.dungeons.text, #ids == 0 and "Choose dungeons" or ("%d selected"):format(#ids))
    p.dungeons:SetEnabled(view.canEdit == true)
    for role, button in pairs(p.roles) do
        Selected(button, view.roles[role] == true)
        button:SetEnabled(view.canEdit == true)
    end
    local styleLabel = entry and "Managed in Blizzard" or "Choose a playstyle"
    for _, style in ipairs(view.styles or {}) do
        if style.id == view.style then styleLabel = style.label; break end
    end
    SetText(p.style.text, styleLabel)
    p.style:SetEnabled(view.canEdit == true and entry == nil and #(view.styles or {}) > 0)
    SetText(p.feedback, view.message or view.actionReason or "")
    SetText(p.state, entry and "Listing active" or view.status == "empty" and "No active listing" or "Listing status unavailable")
    SetText(p.elapsed, ListingClock(entry))
    SetText(p.posted, entry and ListingNames(entry.activities) or "Your Blizzard listing appears here when published.")
    SetText(p.advertised, entry and next(entry.roles) and "Advertised: " .. RoleText(entry.roles) or "")
    local party = view.party or {}
    local capacity = ListingCapacity(entry and entry.activities or ids)
    local activity = "Group information unavailable"
    if party.solo then
        activity = "Playing solo"
    elseif party.count then
        activity = party.raid and ("%d in raid"):format(party.count) or ("%d in party"):format(party.count)
        if capacity and party.count >= capacity then
            activity = activity .. " · Listing full"
        elseif capacity == 5 and party.known then
            activity = activity .. " · " .. RoleText(party.openings, true)
        end
    end
    SetText(p.party, activity)
    local note = entry and entry.note
    local noteHelp = "Use Blizzard’s listing editor to type and submit notes."
    if view.dirty then
        noteHelp = entry and "Save or reset this draft before editing notes in Blizzard."
            or "Publish this draft first, then add notes in Blizzard."
    elseif entry then
        noteHelp = note == "" and "No published notes." or "Notes are available in Blizzard’s editor."
    end
    SetText(p.note, note and note ~= "" and note or noteHelp)
    p.notesButton:SetEnabled(view.timedOut or (not view.pending and not view.dirty))
    p.notesButton.text:SetText(view.timedOut and "Check in Blizzard" or entry and "Edit notes in Blizzard" or "Blizzard listing editor")
    p.publish.text:SetText(view.pending and "Working…" or entry and "Save changes" or "Publish listing")
    p.publish:SetEnabled(view.canPublish == true)
    p.remove:SetShown(entry ~= nil)
    p.remove:SetEnabled(view.canRemove == true)
    p.reset:SetEnabled(view.dirty == true and not view.pending)
end

function W.CloseListing()
    if not f or not f.listing or not f.listing:IsShown() then return end
    ClosePopup()
    f.listing:Hide()
    SetBrowseHidden(false)
    W.Render()
end

function W.IsListingShown()
    return f ~= nil and f.listing ~= nil and f.listing:IsVisible()
end

function W.OpenListing()
    if not W.IsShown() then return false end
    ClosePopup(); f.search:ClearFocus()
    if not f.listing then BuildListing() end
    f.listing:SetFrameLevel(f:GetFrameLevel() + 20)
    SetBrowseHidden(true)
    f.listing:Show()
    W.RenderListing()
    return true
end

function W.Render()
    if not f then return end
    if f.listing and f.listing:IsShown() then W.RenderListing(); return end
    painting = true
    local players, filters, list = GF.mode == "players", Filters(), GF.rows or {}
    local adventure = Adventure()
    local level = adventure and adventure.Recommend.Level()
    local contextual = adventure and GF.HasContext()
    local candidate = nil  -- never preview or target a listing the player has not clicked
    local scope = not (GF.selected or candidate) and ScopedDungeon(adventure, players, filters) or nil
    local compact = adventure ~= nil and #list == 0 and not scope
    if f.compact ~= compact then
        f.compact = compact
        f.list:SetWidth((compact and WIDTH - 26 or LIST_W) + widthExtra)
        f.detail:SetShown(not compact)
        f.empty:ClearAllPoints(); f.empty:SetPoint("CENTER", 0, compact and -17 or 15)
        f.clear:ClearAllPoints(); f.clear:SetPoint("CENTER", 0, compact and -72 or -54)
        f.bottomRule:ClearAllPoints(); f.bottomRule:SetPoint("TOPLEFT", f.list, "BOTTOMLEFT", 0, -5)
        f.count:ClearAllPoints(); f.count:SetPoint("TOPLEFT", f.bottomRule, "BOTTOMLEFT", 5, -3)
    end
    local listHeight = adventure and (#list == 0 and 221 or math.min(viewport, 36 + #list * EMBEDDED_ROW_H)) or 357
    if f.list:GetHeight() ~= listHeight then f.list:SetHeight(listHeight) end
    local listing = GF.selected or candidate
    local taller = listing and viewport >= 425 and InfoSummary(W.ListingInfo(listing, players)) ~= nil
    f.detail:SetHeight(scope and 235 or adventure and math.min(EMBEDDED_DETAIL_H + (taller and LISTING_NOTE_H or 0), viewport + 30) or 357)
    f.bottomRule:SetWidth(adventure and f.list:GetWidth() or WIDTH - 24)
    f.emptyArt:SetShown(compact)
    if compact then f.emptyArt:SetTexture(adventure.UI.Emblem("groupFinder")) end
    f.back:SetShown(contextual == true)
    f.back:ClearAllPoints(); f.back:SetPoint("TOP", f.bottomRule, "BOTTOM", 0, -2)
    f.status:SetWidth(f.statusMaxWidth or ((adventure and 160 or 188) + widthExtra))
    f.list.heading:SetText(players and "Recruitment listings" or "Available groups")
    f.list.leader:SetShown(adventure ~= nil and not players and #list > 0)
    f.list.leader:SetText("Listing")
    f.list.columns:SetText(players and "Advertised roles" or "Party · + Open roles")
    if lastMode ~= GF.mode then offset, lastMode = 0, GF.mode end
    Selected(f.tabs.groups, not players); Selected(f.tabs.players, players)
    Selected(f.tabs.listing, false)
    local preference = GF.Model.GetOption("myRole")
    local effectiveRoles, roleSource = GF.Model.SearchRoles(GF.party, preference)
    local sourceLabel = { preferred = "Saved role", advertised = "Game role", assigned = "Party role", unknown = "Unset" }
    SetText(f.myRoleSource, sourceLabel[roleSource])
    W.roleSourceTip = roleSource == "unknown" and "The game reported no role. Choose Tank, Healer or DPS to filter by a role."
        or RoleText(effectiveRoles) .. (roleSource == "preferred" and " · selected preference." or roleSource == "advertised" and " · role advertised through the game." or " · role assigned by the game.")
    for key, button in pairs(f.myRoles) do
        Selected(button, key == preference)
        if button.gameRole then button.gameRole:SetShown(preference == "auto" and effectiveRoles[key] == true) end
    end
    for _, role in ipairs(ROLES) do Selected(f.roles[role], filters.roles and filters.roles[role] == true) end
    f.roleLabel:SetText(players and "PLAYER ROLES" or "OPEN ROLES")
    f.needs.text:SetText(players and "Fill missing roles" or "Needs my role")
    f.check:Paint(filters.needsRole, false, false)
    f.needs:SetEnabled(not players or filters.needsRole or GF.Model.RecruitOpenings(GF.party, preference) ~= nil)
    local n, named = 0, nil; for id in pairs(filters.activities or {}) do n, named = n + 1, id end
    local scopeText = n == 0 and "All dungeons" or n == 1 and Plain(Activity(named).name) or n .. " dungeons selected"
    f.activities.text:SetText(filters.activitiesNone and "No dungeons selected" or scopeText)
    f.search:SetWidth((adventure and (players and 255 or 381) or (players and 330 or 494)) + widthExtra)
    if f.search:GetText() ~= (filters.search or "") then f.search:SetText(filters.search or "") end
    f.searchHint:SetText(players and "Search players" or "Search groups"); f.searchHint:SetShown(f.search:GetText() == "" and not f.search:HasFocus())
    f.level:SetShown(players); f.level.text:SetText("Any level")
    if filters.minLevel or filters.maxLevel then f.level.text:SetText("Level " .. (filters.minLevel or 1) .. "–" .. (filters.maxLevel or "any")) end
    local roleCount = 0; if adventure then for _ in pairs(filters.roles or {}) do roleCount = roleCount + 1 end end
    local hidden = GF.HiddenFilterCount() + roleCount; f.more.text:SetText("More filters" .. (hidden > 0 and (" · " .. hidden) or ""))
    f.activeNote:SetShown(adventure ~= nil and hidden > 0)
    if adventure and hidden > 0 then f.activeNote:SetText(Plain(W.ActiveFilterText(filters, players))) end
    f.refresh:SetEnabled(GF.state ~= "searching" and (not adventure or not filters.activitiesNone and #Activities() > 0))
    f.refresh.text:SetText(GF.state == "searching" and "Searching…" or GF.queryDirty and (adventure and "Search" or "Search selected dungeons") or "Refresh")
    CL().Control(f.refresh, GF.queryDirty and "confirmation" or "secondary")
    offset = math.max(0, math.min(math.max(0, #list - visible), offset))
    if R.QuietForged then f.slider:SetMetrics(#list, visible, offset)
    else f.slider:SetMinMaxValues(0, math.max(0, #list - visible)); f.slider:SetValue(offset); f.slider:SetShown(#list > visible) end
    if f.list.materialRail then
        local totalH = adventure and (36 + #list * EMBEDDED_ROW_H) or (16 + #list * ROW_H)
        f.list.materialRail.Fit(totalH)
    end
    W.visibleRows = 0
    for i, row in ipairs(rows) do
        local r = i <= visible and list[offset + i] or nil
        if row.recruitMotion and row.result ~= r then row.recruitMotion:Stop() end
        row.result = r; row:SetShown(r ~= nil)
        if r then
            W.visibleRows = W.visibleRows + 1
            local selected = GF.selected and GF.selected.id == r.id and GF.selected.identity == r.identity
            if row.sharedRow then row.sharedRow:SetSelected(selected) else row.selection:SetShown(selected); row.rail:SetShown(selected) end
            local inst, fit, rank, native
            if adventure and not players then inst, fit, rank, native = adventure.GroupLevelFit(r, level) end
            if adventure and inst then adventure.UI.SetInstanceIcon(row.icon, inst)
            else
                if R.Adventure and R.Adventure.UI then R.Adventure.UI.FrameInstanceIcon(row.icon, false) end
                row.icon:SetTexture(players and r.class and R.PATH .. [[media\guildloc\class-]] .. r.class .. "-small" or r.icon)
            end
            SetText(row.title, players and r.leader or r.activityName)
            local cc = players and r.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.class]
            if cc then row.title:SetTextColor(cc.r, cc.g, cc.b) else row.title:SetTextColor(.97, .91, .78) end
            row.fitTip = fit and (fit .. (native and " · game suggestion" or " · Adventure Journal reference")) or nil
            if fit then fit = fit:gsub("Fits your level", "In range") end
            local split = adventure ~= nil and not players
            row.leader:SetShown(split); row.leaderMeta:SetShown(split)
            if split then
                SetText(row.leader, r.leader or "Unknown leader")
                local extra = r.listingTitle or r.listingNote
                SetText(row.leaderMeta, table.concat({ r.level and ("Level " .. r.level) or r.zone or "", extra or "" }, extra and (r.level or r.zone) and " · " or ""))
            end
            SetText(row.meta, players and ((r.recruitMatch and (r.recruitMatch .. " · ") or "") .. "Level " .. (r.level or "?") .. " " .. (r.className or r.class or "Player") .. " · " .. (r.zone or "Location unknown"))
                or (split and (fit or r.zone or "Suggested levels unavailable")
                    or ((r.leader or "Unknown leader") .. " · " .. (fit or r.zone or "Location unknown"))))
            local highlighted = players and r.recruitMatch and GF.Model.GetOption("recruitHighlight")
            row.meta:SetTextColor(unpack((highlighted or rank == 4) and { .96, .74, .30 } or rank == 1 and GREEN or MUTED))
            row.recruitEdge:SetShown(highlighted == true)
            row.recruitEdge:SetAlpha(r.recruitUnread and 1 or .52)
            if highlighted and r.recruitPulse and row.recruitPulse ~= r.recruitPulse then
                row.recruitPulse = r.recruitPulse
                if row.recruitMotion and GetTime() - r.recruitTime < 2 and GF.Model.GetOption("recruitMotion") and MotionEnabled() then row.recruitMotion:Play() end
            end
            local composed, complete = row.composition:Paint(r, players)
            local sum = not players and GF.Model.Summary(r, effectiveRoles) or nil
            local showCount = sum ~= nil and sum.short ~= nil
            SetText(row.count, sum and sum.short or "")
            row.count:SetTextColor(unpack(sum and sum.mine and GREEN or MUTED))
            row.count:SetShown(showCount)
            row.sumTip = sum and (sum.mine and ("Has an open " .. ROLE_NAME[sum.mine] .. " spot, your selected role.") or sum.openText) or nil
            row.roles:SetShown(not composed)
            SetText(row.roles, RoleText(players and r.roles or r.openings, not players))
            local textWidth = row:GetWidth() - (adventure and 57 or 50) - 158
            local badges = W.PaintBadges(row, r, players)
            local reserve = showCount and math.ceil(row.count:GetStringWidth()) + 14 or 0
            row.title:SetWidth(split and row.activityWidth or textWidth - reserve)
            row.meta:SetWidth(split and row.activityWidth or textWidth - badges)
            if split then
                row.leader:SetWidth(row.leaderWidth - reserve)
                row.leaderMeta:SetWidth(row.leaderWidth - badges - 6)
            end
        end
    end
    f.empty:SetShown(#list == 0)
    f.clear:SetShown(#list == 0 and (GF.availableCount or 0) > 0 and GF.state == "ready" and not filters.activitiesNone)
    local empty
    if adventure and #Activities() == 0 then empty = "This client did not report any dungeon listing activities."
    elseif filters.activitiesNone then empty = "Choose at least one dungeon to search."
    elseif GF.state == "searching" then empty = "Searching selected dungeons…"
    elseif GF.state == "idle" then empty = "Choose dungeons, then Search selected dungeons."
    elseif GF.state == "failed" then empty = "Search failed. Use Refresh to try again."
    elseif GF.queryDirty then empty = "Dungeon selection changed. Search selected dungeons."
    elseif GF.state == "stale" then empty = "Results are stale. Refresh to search again."
    elseif GF.availableCount == 0 then empty = players and "No solo players found for these dungeons." or "No groups found for these dungeons."
    elseif not players and filters.needsRole and roleSource == "unknown" then empty = "Choose My Role or clear Needs my role to see these groups."
    else
        empty = "No matches with these filters."
        local mine = filters.needsRole and not players and roleSource ~= "unknown" and #list == 0
        if mine then empty = "No loaded group has an open spot for your role. Try widening Dungeon scope, turning off Needs my role, or Refresh." end
        if not mine and (next(filters.roles or {}) or filters.search ~= "" or hidden > 0 or filters.needsRole) then
            empty = "No matches with these filters. Try clearing a filter or widening Dungeon scope."
        end
    end
    SetText(f.empty, empty)
    local countText = W.ResultCountText(#list, players, GF.state, GF.queryDirty, filters.activitiesNone, GF.lastSuccess ~= nil)
    SetText(f.count, countText)
    f.count:SetShown(countText ~= "")
    local notice = W.RecruitNoticeText(GF.RecruitUnread())
    f.recruitNotice:SetShown(notice ~= nil)
    f.recruitNotice.text:SetText(notice or "")
    W.UpdateStatus(); Details(scope, candidate); painting = false
end

function W.RecruitNoticeText(count)
    if count == 1 then return "Review 1 new recruit" end
    if count > 1 then return "Review " .. count .. " new recruits" end
end
-- A count is meaningful once this scope has returned results. Keep a nonempty previous list visible on refresh.
function W.ResultCountText(count, players, state, dirty, noActivities, hasResults)
    if state == "idle" or noActivities or not hasResults then return "" end
    if count == 0 and (state ~= "ready" or dirty) then return "" end
    local noun = players and (count == 1 and " player" or " players") or (count == 1 and " group" or " groups")
    return count .. (state == "ready" and not dirty and " matching" or " previous") .. noun
end

function W.UpdateStatus()
    if not f then return end
    if W.IsListingShown() then
        W.RenderListing()
        return
    end
    local short, detail = GF.GetStatus()
    W.statusText, W.statusDetail = short, detail
    SetText(f.status, short)
    local live = GF.GetLiveStatus()
    f.live:SetShown(live ~= nil)
    SetText(f.live, live)
    f.live:SetTextColor(unpack(live == "Live updates" and GREEN or MUTED))
end

function W.ScrollAnchor()
    if review then return end
    local top = offset > 0 and rows[1] and rows[1].result
    return top and top.identity or nil
end
function W.RestoreScroll(identity, data)
    if review then return end
    for i, row in ipairs(data) do if row.identity == identity then offset = i - 1; return end end
end
function W.RevealRow(index)
    if review then return end
    if index <= offset then offset = index - 1
    elseif index > offset + visible then offset = index - visible end
end
local function SpecialFrame(on)
    if not UISpecialFrames then return end
    for i = #UISpecialFrames, 1, -1 do if UISpecialFrames[i] == "TwichUIGroupFinder" then table.remove(UISpecialFrames, i) end end
    if on then UISpecialFrames[#UISpecialFrames + 1] = "TwichUIGroupFinder" end
end
-- Standalone: its own movable window (shell built the first time it is needed). Embedded: a page of the Adventure
-- Center with no shell or title strip, its tabs starting at the host's top edge; input and lifecycle are unchanged.
function W.Resize(force)
    local host = embedded
    local extra = host and math.max(0, host:GetWidth() - WIDTH) or 0
    local height = host and math.max(306, host:GetHeight() - EMBEDDED_LIST_TOP + 13) or 357
    if not force and layoutHost == host and widthExtra == extra and viewport == height then return end
    layoutHost, widthExtra, viewport = host, extra, height
    visible = host and math.min(12, math.floor((height - 35) / EMBEDDED_ROW_H)) or VISIBLE
    for i = #rows + 1, visible do Row(i) end
    f:SetSize(WIDTH + extra, host and host:GetHeight() + 43 or HEIGHT)
    f.list:SetWidth((f.compact and WIDTH - 26 or LIST_W) + extra)
    local listTop = host and EMBEDDED_LIST_TOP or 158
    PlaceAt(f.list, 13, listTop); PlaceAt(f.detail, 605 + extra, listTop)
    f.detail:SetHeight(host and EMBEDDED_DETAIL_H or 357)
    for i, tab in ipairs({ f.tabs.groups, f.tabs.players }) do
        PlaceAt(tab, host and (18 + (i - 1) * 223) or (i == 1 and 18 or 155), 43)
        tab:SetSize(host and 215 or (i == 1 and 132 or 140), host and 36 or 31)
        tab.icon:SetShown(host ~= nil)
        tab.text:ClearAllPoints(); tab.text:SetPoint("CENTER", host and 13 or 0, 0)
    end
    local listing = f.tabs.listing
    PlaceAt(listing, host and 464 or 300, 43)
    listing:SetSize(host and 167 or 110, host and 36 or 31)
    listing.icon:SetShown(host ~= nil)
    listing.text:ClearAllPoints(); listing.text:SetPoint("CENTER", host and 13 or 0, 0)
    f.filterRule:SetShown(not host)
    f.filterFace:SetShown(host ~= nil); PlaceAt(f.filterFace, 13, 83); f.filterFace:SetSize(WIDTH - 26 + extra, 104)
    PlaceAt(f.myRoleTitle, host and 21 or 418, host and 88 or 43)
    PlaceAt(f.myRoleSource, host and 88 or 418, host and 91 or 61)
    local roleX = 478
    local roleOrder = host and { "auto", "TANK", "HEALER", "DAMAGER" } or { "TANK", "HEALER", "DAMAGER", "auto" }
    for i, role in ipairs(roleOrder) do
        local b = f.myRoles[role]
        local minimum = role == "auto" and 47 or role == "HEALER" and 76 or role == "DAMAGER" and 54 or 59
        local textWidth = R.DesignComponents and R.DesignComponents.TextWidth(b.text) or b.text:GetStringWidth()
        local width = math.max(minimum, textWidth + (role == "auto" and 12 or 30))
        PlaceAt(b, host and (20 + (i - 1) * 67) or roleX, host and 108 or 43)
        b:SetSize(host and 64 or width, host and 45 or 31)
        if not host then roleX = roleX + width + 4 end
        b.art:ClearAllPoints(); b.text:ClearAllPoints()
        if host then
            b.art:SetPoint("TOP", 0, -3); b.art:SetSize(26, 26)
            b.text:SetPoint("BOTTOM", 0, 1); b.text:SetJustifyH("CENTER"); b.text:SetHeight(17)
        elseif role == "auto" then
            b.text:SetPoint("CENTER"); b.text:SetHeight(24)
        else
            b.art:SetPoint("TOPLEFT", 4, -6); b.art:SetSize(18, 18)
            b.text:SetPoint("LEFT", 22, 0); b.text:SetPoint("RIGHT", -2, 0); b.text:SetJustifyH("LEFT"); b.text:SetHeight(24)
        end
    end
    f.myRoles.auto.art:SetShown(host ~= nil)
    f.statusMaxWidth = not host and math.max(80, WIDTH + extra - 18 - roleX - 4) or nil
    f.activityLabel:SetShown(host ~= nil); PlaceAt(f.activityLabel, 300, 88)
    f.searchLabel:SetShown(host ~= nil); PlaceAt(f.searchLabel, 520, 88)
    PlaceAt(f.activities, host and 299 or 18, host and 108 or 84); f.activities:SetWidth(host and 209 or 240)
    PlaceAt(f.search, host and 520 or 18, host and 108 or 124)
    PlaceAt(f.level, host and 784 + extra or 359 + extra, host and 108 or 124); f.level:SetWidth(host and 118 or 153)
    f.roleLabel:SetShown(host == nil)
    PlaceAt(f.roleLabel, host and 21 or 274, host and 162 or 79)
    for i, role in ipairs(ROLES) do
        PlaceAt(f.roles[role], host and (108 + (i - 1) * 70) or (273 + (i - 1) * 80), host and 155 or 96)
        f.roles[role]:SetWidth(host and 66 or 77); f.roles[role]:SetShown(host == nil)
    end
    PlaceAt(f.needs, host and 21 or 526, host and 155 or 91); f.needs:SetWidth(host and 200 or 211 + extra)
    PlaceAt(f.more, host and 229 or 752 + extra, host and 155 or 91); f.more:SetWidth(host and 150 or 150)
    PlaceAt(f.activeNote, 526, 161)
    PlaceAt(f.presets, host and 387 or 526 + extra, host and 155 or 124); f.presets:SetWidth(host and 130 or 143)
    PlaceAt(f.refresh, host and (WIDTH + extra - 90) or 680 + extra, host and 45 or 124); f.refresh:SetWidth(host and 72 or 222); f.refresh:SetHeight(host and 34 or 27)
    f.status:ClearAllPoints(); f.status:SetPoint("TOPRIGHT", host and -96 or -18, -43)
    f.live:ClearAllPoints(); f.live:SetPoint("TOPRIGHT", host and -96 or -18, -64)
    f.list.heading:SetShown(host ~= nil); f.list.columns:SetShown(host ~= nil)
    f.recruitNotice:ClearAllPoints()
    -- Above the tabs: beside them the notice ran under the search status text.
    if host then f.recruitNotice:SetPoint("BOTTOMRIGHT", f.tabs.listing, "TOPRIGHT", 0, 5)
    else f.recruitNotice:SetPoint("TOPRIGHT", f.bottomRule, "BOTTOMRIGHT", -2, -2) end
    f.slider:ClearAllPoints(); f.slider:SetPoint("TOPRIGHT", -4, host and -30 or -9); f.slider:SetHeight(host and height - 38 or 337)
    local rowHeight = host and EMBEDDED_ROW_H or ROW_H
    local activityWidth = math.floor((LIST_W + extra - 218) * .48)
    local leaderX = 57 + activityWidth + 8
    PlaceAt(f.list.leader, leaderX + 8, 8)
    for i, row in ipairs(rows) do
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", 8, -(host and 30 or 8) - (i - 1) * rowHeight)
        row:SetSize(LIST_W - (R.QuietForged and 26 or 20) + extra, rowHeight)
        row.title:SetWidth(313 + extra); row.meta:SetWidth(303 + extra); row.rule:SetWidth(LIST_W - 29 + extra)
        row.rule:ClearAllPoints(); row.rule:SetPoint("TOPLEFT", 4, -(rowHeight - 1))
        row.icon:SetSize(host and 40 or 34, host and 40 or 34)
        row.title:ClearAllPoints(); row.title:SetPoint("TOPLEFT", host and 57 or 50, host and -3 or -1)
        row.meta:ClearAllPoints(); row.meta:SetPoint("TOPLEFT", host and 57 or 50, host and -25 or -23)
        row.activityWidth, row.leaderWidth = activityWidth, LIST_W + extra - leaderX - 178
        PlaceAt(row.leader, leaderX, 3); row.leader:SetHeight(22)
        PlaceAt(row.leaderMeta, leaderX, 25); row.leaderMeta:SetHeight(16)
    end
    if W.IsListingShown() then SetBrowseHidden(true) end
end
local function Place(host)
    embedded = host
    W.Resize(true)
    if host then
        f:SetParent(host); f:SetFrameStrata(host:GetFrameStrata()); f:SetFrameLevel(host:GetFrameLevel() + 1)
        f:ClearAllPoints(); f:SetPoint("TOPLEFT", host, "TOPLEFT", -12, 43); f:SetScale(1)
        if f.shell then f.shell:Hide() end
        f.header:Hide(); f:EnableMouse(false)
        SpecialFrame(false)
    else
        f:SetParent(UIParent); f:SetFrameStrata("DIALOG"); f:ClearAllPoints(); f:SetPoint("CENTER")
        if not f.shell then f.shell = R.FrameLook.Shell(f); CL().Window(f, f.shell, { header = 41 }) end
        f.shell:Show(); f.header:Show(); f:EnableMouse(true)
        SpecialFrame(true)
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        f:SetScale(math.max(.55, math.min(1, (width - 28) / WIDTH, (height - 28) / HEIGHT)))
    end
end
function W.Show(host)
    if review then W.HideReview() end
    Build()
    Place(host)
    f:Show(); W.Render()
end
function W.Hide() if review then W.HideReview() elseif f then f:Hide() end end
function W.IsShown()
    if review then return false end -- the controller never searches, ticks or refilters the fixture
    if not f then return false end
    if embedded then return f:IsVisible() and true or false end
    return f:IsShown() and true or false
end
function W.IsEmbedded() return embedded ~= nil end
function W.RowCount() return visible end
function W.Metrics()
    return { width = f and f:GetWidth() or WIDTH, height = f and f:GetHeight() or HEIGHT,
        rowHeight = rows[1] and rows[1]:GetHeight() or ROW_H, visibleRows = visible }
end

-- Development review uses the complete standalone browser with its normal
-- renderers. Only this window sees the synthetic view model; the controller,
-- native listing APIs and persisted filters are never called or replaced.
EndReview = function()
    if not review then return end
    local prior = review
    review, GF = nil, Controller
    offset, lastMode = prior.offset, prior.mode
    if prior.existed then Place(prior.host) else SpecialFrame(false) end
end

function W.HideReview()
    if not review then return end
    f:Hide()
    EndReview()
end

function W.ReviewActive()
    return review ~= nil and f:IsVisible()
end

function W.ShowReview(fixture, interaction)
    if not R.TestLab or InCombatLockdown() or review or W.IsShown() then return nil end
    if type(fixture) ~= "table" or type(fixture.rows) ~= "table" or #fixture.rows == 0 or type(fixture.activities) ~= "table" then return nil end
    local prior = { existed = f ~= nil, host = embedded, offset = offset, mode = lastMode, level = fixture.level or 60 }
    Build()
    review = prior
    GF = {
        Data = Controller.Data,
        Model = setmetatable({ GetOption = function(key) return key == "myRole" and "HEALER" or Controller.Model.OPTION_DEFAULTS[key] end },
            { __index = Controller.Model }),
        mode = "groups", filters = Controller.Model.Defaults(), rows = fixture.rows, selected = fixture.rows[1],
        state = "ready", queryDirty = false, availableCount = #fixture.rows, lastSuccess = true,
        party = { solo = true, known = true, count = 1 },
        GetActivities = function() return fixture.activities end,
        HiddenFilterCount = function() return 0 end,
        RecruitUnread = function() return 0 end,
        GetStatus = function() return "Sample listings", "Synthetic review listings" end,
        GetLiveStatus = function() return nil end,
        ContactReason = function() return "Contact disabled in review" end,
    }
    offset, lastMode = 0, nil
    Place(nil)
    if f.listing then f.listing:Hide(); SetBrowseHidden(false) end
    f:Show()
    W.Render()
    if interaction == "dropdown" then
        pickerSearch = ""; ActivitiesMenu()
    elseif interaction == "focused-input" then
        f.search:SetFocus()
    end
    return f
end

-- Shared Settings and Test Lab preview. The samples never enter the controller or Player Journal.
local demo
local samples = {
    { name = "Sample warrior", class = "WARRIOR", className = "Warrior", specName = "Protection", role = "TANK", rating = 5, runs = 3 },
    { name = "Sample priest", class = "PRIEST", className = "Priest", specName = "Holy", role = "HEALER", rating = 2, runs = 1 },
    { name = "Sample mage", class = "MAGE", className = "Mage", role = "DAMAGER" },
}

function W.ShowPreview()
    if not demo then
        local p = CreateFrame("Frame", "TwichUIGroupFinderPreview", UIParent)
        p:SetSize(542, 298); p:SetPoint("CENTER"); p:SetFrameStrata("FULLSCREEN_DIALOG"); p:SetClampedToScreen(true); p:EnableMouse(true)
        local title = Text(p, 21, true); title:SetPoint("TOPLEFT", 17, -11); title:SetText("Group Finder preview")
        local shell = R.FrameLook.Shell(p); CL().Window(p, shell, { header = 42, title = title })
        local close = R.FrameLook.Close(p, function() p:Hide() end); close:SetPoint("TOPRIGHT", -12, -10); close:SetSize(23, 23)
        local help = Text(p, 13, false, MUTED); help:SetPoint("TOPLEFT", 17, -50); help:SetText("Choose a role to preview a matching candidate and their party tooltip.")
        local card = CreateFrame("Frame", nil, p); card:SetPoint("TOPLEFT", 16, -113); card:SetSize(510, 102); CL().PanelFace(card, "walnut")
        local edge = L().Solid(card, "OVERLAY", { .96, .71, .29 }, 1); edge:SetPoint("TOPLEFT", 3, -4); edge:SetPoint("BOTTOMLEFT", 3, 4); edge:SetWidth(2)
        p.pulse = Attention(edge)
        local candidate = CreateFrame("Button", nil, card); candidate:SetPoint("TOPLEFT", 9, -8); candidate:SetSize(286, 84)
        local classIcon = candidate:CreateTexture(nil, "ARTWORK"); classIcon:SetSize(39, 39); classIcon:SetPoint("TOPLEFT", 1, 0)
        local member = Text(candidate, 16, true); member:SetPoint("TOPLEFT", 48, -1)
        local match = Text(candidate, 13, false, { .98, .81, .44 }); match:SetPoint("TOPLEFT", 48, -25)
        local rating = Text(candidate, 13, false, MUTED); rating:SetPoint("TOPLEFT", 48, -48)
        local suffix = Text(card, 13, false, MUTED); suffix:SetPoint("TOPRIGHT", -12, -11); suffix:SetText("Party · + Open roles")
        p.composition = RoleStrip(card, 34); p.composition:SetPoint("TOPRIGHT", -12, -37)
        p.composition:Paint({ capacity = 5, numMembers = 3, filled = { TANK = 1, DAMAGER = 2 }, openings = { TANK = 0, HEALER = 1, DAMAGER = 1 } })
        local function Cue()
            if p.pulse and MotionEnabled() then p.pulse:Stop(); p.pulse:Play() end
        end
        p.role = {}
        local function Choose(i)
            local sample = samples[i]
            p.sample = sample
            for j, button in ipairs(p.role) do Selected(button, i == j) end
            classIcon:SetTexture(R.PATH .. [[media\guildloc\class-]] .. sample.class .. "-small")
            SetText(member, sample.name); SetText(match, "Matches " .. ROLE_NAME[sample.role])
            SetText(rating, sample.rating and ("Your private rating · " .. sample.rating .. "/5") or "No prior runs")
            rating:SetTextColor(unpack(sample.rating and (sample.rating >= 4 and GREEN or { .90, .55, .47 }) or MUTED))
            Cue()
        end
        for i, sample in ipairs(samples) do
            local index = i
            p.role[i] = Button(p, ROLE_NAME[sample.role], 16 + (i - 1) * 172, 75, 166, 28, function() Choose(index) end, "segment")
            p.role[i].myRole = true
            RoleIcon(p.role[i], sample.role, 8, 3, 22)
        end
        Tip(candidate, function() return p.sample and p.sample.name end, function()
            return W.MemberTooltip(p.sample, p.sample and { record = true, rating = p.sample.rating, runs = p.sample.runs })
        end)
        p.indicator = Text(p, 13, false, GREEN); p.indicator:SetPoint("TOPLEFT", 17, -226); p.indicator:SetText("Live updates")
        p.notice = Button(p, W.RecruitNoticeText(1), 317, 220, 209, 25, function()
            p.notice:Hide()
            p.indicator:SetText("Sample recruit reviewed")
        end, "confirmation")
        p.notice:Hide()
        local function EndRefresh()
            p.refreshTimer = nil
            p.indicator:SetText("Updated just now")
            p.notice:Show()
            Cue()
        end
        p.refresh = Button(p, "Preview update", 16, 251, 163, 29, function()
            if p.refreshTimer then p.refreshTimer:Cancel() end
            p.notice:Hide()
            p.indicator:SetText("Updating…")
            if C_Timer and C_Timer.NewTimer then p.refreshTimer = C_Timer.NewTimer(.8, EndRefresh) else EndRefresh() end
        end)
        p.animate = Button(p, "Preview highlight", 189, 251, 163, 29, Cue)
        p.sound = Button(p, "Play notification", 362, 251, 163, 29, function()
            local sound = GF.Model.GetOption("recruitSound")
            GF.PlayRecruitSound(sound == "off" and "chime" or sound)
        end)
        p:SetScript("OnHide", function()
            if p.refreshTimer then p.refreshTimer:Cancel(); p.refreshTimer = nil end
            if p.pulse then p.pulse:Stop() end
            p.notice:Hide()
            p.indicator:SetText("Live updates")
        end)
        tinsert(UISpecialFrames, "TwichUIGroupFinderPreview")
        demo = p
        Choose(1)
    end
    demo:Show()
    return demo
end
