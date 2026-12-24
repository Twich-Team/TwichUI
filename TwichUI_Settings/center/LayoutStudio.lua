-- Settings Center: Layout Studio (saved layouts, feature presets) and Interface ownership. All reading and writing is
-- done by unlock/Studio.lua and unlock/Ownership.lua; these are only their pages.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components

local function Combat()
    if InCombatLockdown and InCombatLockdown() then R.Print("That has to wait until you're out of combat.") return true end
end
local WHY = { combat = "Wait until you're out of combat.", editing = "Leave Unlock Mode first.", full = "You have 20 already; delete one first.",
    ["not-a-code"] = "That isn't a TwichUI layout or preset code.", damaged = "That code is damaged or incomplete.",
    profile = "The profile changed. Nothing was saved.", failed = "Something couldn't be saved." }
local function Why(code) return WHY[code] or "That couldn't be done." end

local function SwitchName(key)
    local page = R.SettingsKit.pages[key]
    return page and page.name or (key:gsub("(%l)(%u)", "%1 %2"):gsub("^%l", string.upper):gsub(" (%u)", function(c) return " " .. c:lower() end))
end

local function Deaden(frame)
    if frame.EnableMouse then frame:EnableMouse(false) end
    for _, child in ipairs({ frame:GetChildren() }) do Deaden(child) end
end

local function Round(v) return math.floor(v + 0.5) end
local function ScreenSize() return UIParent:GetWidth(), UIParent:GetHeight() end
local function CurrentDraft() return R.Unlock.NewDraft(ScreenSize()) end

local function Fill(parent, x, y, w, h, r, g, b, a, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetSize(w, h)
    t:SetPoint("CENTER", parent, "CENTER", x, y)
    t:SetColorTexture(r, g, b, a)
    return t
end

-- The game's own frames, sketched dimly where the game puts them so the picture reads as a screen. Not elements:
-- nothing here can be picked or moved.
local function Context(screen, sw, sh)
    local layer = CreateFrame("Frame", nil, screen)
    layer:SetAllPoints()
    layer:SetAlpha(0.72)
    local function Icon(x, y, size, path, round)
        Fill(layer, x, y, size + 4, size + 4, 0.02, 0.02, 0.02, 0.9, "BORDER")
        local t = layer:CreateTexture(nil, "ARTWORK")
        t:SetSize(size, size)
        t:SetPoint("CENTER", layer, "CENTER", x, y)
        t:SetTexture(path)
        t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        t:SetVertexColor(0.8, 0.8, 0.8)
    end
    local ICONS = [[Interface\Icons\]]
    local function Unit(x, y, face, health, power, scale)
        local w, h = 230 * scale, 62 * scale
        Fill(layer, x, y, w, h, 0.04, 0.04, 0.05, 0.85, "BACKGROUND")
        Icon(x - w / 2 + h / 2, y, h - 10 * scale, ICONS .. face)
        local left = x - w / 2 + h
        local long = w - h - 8 * scale
        Fill(layer, left + long / 2, y + 9 * scale, long, 22 * scale, health[1], health[2], health[3], 1)
        Fill(layer, left + long * power / 2, y - 13 * scale, long * power, 14 * scale, 0.16, 0.34, 0.66, 1)
    end
    Unit(-410, -sh / 2 + 360, "INV_Misc_Head_Human_01", { 0.22, 0.55, 0.2 }, 0.8, 1.25)
    Unit(410, -sh / 2 + 360, "Ability_Hunter_Pet_Wolf", { 0.62, 0.16, 0.14 }, 1, 1.25)
    local party = { "INV_Misc_Head_Dwarf_01", "INV_Misc_Head_Elf_02", "INV_Misc_Head_Gnome_01" }
    for i, face in ipairs(party) do Unit(-sw / 2 + 160, 190 - i * 76, face, { 0.22, 0.55, 0.2 }, 0.6, 0.9) end
    local bar = { "Spell_Holy_FlashHeal", "Spell_Holy_Renew", "Spell_Holy_PowerWordShield", "Spell_Holy_HolyBolt",
        "Spell_Fire_FlameBolt", "Spell_Frost_FrostBolt02", "Ability_Warrior_Charge", "Spell_Nature_Lightning",
        "Spell_Holy_GreaterHeal", "Spell_Nature_Regeneration", "Ability_Rogue_Sprint", "Spell_Shadow_ShadowWordPain" }
    for row = 0, 1 do
        Fill(layer, 0, -sh / 2 + 52 + row * 46, 12 * 46 + 8, 46, 0.03, 0.03, 0.03, 0.6, "BACKGROUND")
        for i = 1, 12 do
            Icon((i - 6.5) * 46, -sh / 2 + 52 + row * 46, 38, ICONS .. bar[(i + row * 5 - 1) % #bar + 1])
        end
    end
    local map = layer:CreateTexture(nil, "ARTWORK")
    map:SetSize(190, 190)
    map:SetPoint("CENTER", layer, "CENTER", sw / 2 - 125, sh / 2 - 135)
    map:SetTexture([[Interface\Icons\INV_Misc_Map_01]])
    map:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if layer.CreateMaskTexture then
        local mask = layer:CreateMaskTexture()
        mask:SetAllPoints(map)
        mask:SetTexture([[Interface\CharacterFrame\TempPortraitAlphaMask]], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        map:AddMaskTexture(mask)
    end
    return layer
end

-- Your screen in small: a scene, the game's frames for scale, and every element drawn by its own renderer where a
-- draft puts it. Draw(draft, { show = function(spec), against = draft }) marks what differs from `against`.
local function Scene(parent, ctx, plain)
    local sw, sh = ScreenSize()
    local frame = CreateFrame("Frame", nil, parent)
    if frame.SetClipsChildren then frame:SetClipsChildren(true) end
    local rim = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    rim:SetAllPoints()
    rim:SetColorTexture(0, 0, 0, 1)
    local art = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    art:SetPoint("TOPLEFT", 1, -1)
    art:SetPoint("BOTTOMRIGHT", -1, 1)
    art:SetTexture(R.PATH .. [[media\adventure\scene-hyjal.tga]])
    local aspect = sw / sh
    if aspect < 2 then art:SetTexCoord((1 - aspect / 2) / 2, 1 - (1 - aspect / 2) / 2, 0, 1)
    else art:SetTexCoord(0, 1, (1 - 2 / aspect) / 2, 1 - (1 - 2 / aspect) / 2) end
    art:SetVertexColor(0.72, 0.72, 0.72)
    local screen = CreateFrame("Frame", nil, frame)
    screen:SetSize(sw, sh)
    screen:SetPoint("CENTER")
    if not plain then Context(screen, sw, sh) end
    local marks = CreateFrame("Frame", nil, frame)
    marks:SetAllPoints()
    marks:SetFrameLevel(frame:GetFrameLevel() + 40)
    local k, items, pool = 1, {}, {}

    local function Item(spec)
        local item = items[spec.id]
        if item then return item end
        item = CreateFrame("Frame", nil, screen)
        item:SetFrameLevel(screen:GetFrameLevel() + 5)
        item.art = CreateFrame("Frame", nil, item)
        item.art:SetPoint("TOPLEFT")
        item.art:SetSize(1, 1)
        if spec.preview then
            local ok, sample = pcall(spec.preview, item.art)
            item.sample = ok and sample or nil
        end
        item.box = item:CreateTexture(nil, "ARTWORK")
        item.box:SetAllPoints()
        items[spec.id] = item
        return item
    end

    -- outlines, ghosts, lines and names over the picture, in the picture's own units
    local used = { tex = 0, text = 0, line = 0 }
    local function Take(kind, make)
        used[kind] = used[kind] + 1
        pool[kind] = pool[kind] or {}
        local piece = pool[kind][used[kind]] or make()
        pool[kind][used[kind]] = piece
        piece:Show()
        return piece
    end
    local function Texture() return Take("tex", function() return marks:CreateTexture(nil, "OVERLAY") end) end
    local function Outline(v, r, g, b, a, thick)
        local w, h = math.max(12, v.w * k + 6), math.max(12, v.h * k + 6)
        for _, side in ipairs({ { 0, h / 2, w + thick, thick }, { 0, -h / 2, w + thick, thick },
            { -w / 2, 0, thick, h }, { w / 2, 0, thick, h } }) do
            local t = Texture()
            t:ClearAllPoints()
            t:SetPoint("CENTER", marks, "CENTER", v.x * k + side[1], v.y * k + side[2])
            t:SetSize(side[3], side[4])
            t:SetColorTexture(r, g, b, a)
        end
        return h
    end
    local function Name(v, text, role, lift)
        if plain then return end
        local fs = Take("text", function() return C.Text(ctx, marks, "supporting", "", "titleText") end)
        fs:SetText(text)
        fs:SetTextColor(ctx:Color(role))
        fs:SetShadowOffset(1, -1)
        fs:SetShadowColor(0, 0, 0, 1)
        fs:ClearAllPoints()
        fs:SetPoint("BOTTOM", marks, "CENTER", v.x * k, v.y * k + lift / 2 + 2)
    end

    local function Draw(draft, opts)
        opts = opts or {}
        for _, item in pairs(items) do item:Hide() end
        for kind, list in pairs(pool) do
            for _, piece in ipairs(list) do piece:Hide() end
            used[kind] = 0
        end
        for _, spec in ipairs(R.Unlock.Elements()) do
            local v = draft.values[spec.id]
            local now = not spec.enabled or spec.enabled()
            local show = now
            if opts.show then show = opts.show(spec) end
            local old = opts.against and opts.against.values[spec.id]
            if v and show then
                local item = Item(spec)
                item:SetSize(v.w, v.h)
                item:ClearAllPoints()
                item:SetPoint("CENTER", screen, "CENTER", v.x, v.y)
                item:Show()
                local drawn = item.sample and pcall(item.sample.Update, item.sample, v)
                if drawn then Deaden(item.art) end
                item.art:SetShown(drawn and true or false)
                local r, g, b = ctx:Color("agedBrass")
                item.box:SetColorTexture(r, g, b, drawn and 0 or 0.8)
                local changed = old and (Round(v.x) ~= Round(old.x) or Round(v.y) ~= Round(old.y))
                if old and not changed then
                    for _, f in ipairs(spec.fields) do changed = changed or v[f.key] ~= old[f.key] end
                end
                if changed or (opts.show and not now) then
                    local r2, g2, b2 = ctx:Color("focus")
                    if old and (Round(v.x) ~= Round(old.x) or Round(v.y) ~= Round(old.y)) then
                        Outline(old, 1, 1, 1, 0.35, 1)
                        if marks.CreateLine then
                            local line = Take("line", function() return marks:CreateLine(nil, "OVERLAY") end)
                            line:SetThickness(2)
                            line:SetColorTexture(r2, g2, b2, 0.8)
                            line:SetStartPoint("CENTER", marks, old.x * k, old.y * k)
                            line:SetEndPoint("CENTER", marks, v.x * k, v.y * k)
                        end
                    end
                    local h = Outline(v, r2, g2, b2, 1, 2)
                    Name(v, changed and spec.name or spec.name .. " (turns on)", "focus", h)
                end
            elseif v and now and opts.show then
                local r, g, b = ctx:Color("error")
                local h = Outline(v, r, g, b, 0.9, 1)
                Name(v, spec.name .. " (turns off)", "error", h)
            end
        end
        if U.Settle then U.Settle(frame) end
    end

    local scene = { frame = frame, Draw = Draw }
    function scene.Size(width)
        k = width / sw
        frame:SetSize(math.floor(width), math.floor(sh * k))
        screen:SetScale(k)
    end
    return scene
end

-- Which elements a preset would leave on: its switches are read as if set, then put straight back. Nothing is told.
local function Under(preset)
    local shown, was = {}, {}
    local modules = TwichUIDB.modules
    for key, value in pairs(preset.switches) do
        if modules[key] ~= nil and type(value) == "boolean" then was[key] = modules[key] modules[key] = value end
    end
    for _, spec in ipairs(R.Unlock.Elements()) do
        local ok, on = pcall(function() return not spec.enabled or spec.enabled() end)
        shown[spec.id] = ok and on and true or false
    end
    for key, value in pairs(was) do modules[key] = value end
    return function(spec) return shown[spec.id] end
end

-- A choice with its picture: a small scene, a swatch or an icon, a name, and a mark when chosen.
local function Card(parent, ctx, click)
    local b = CreateFrame("Button", nil, parent)
    local function Edge(point1, point2, w, h)
        local t = b:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetPoint(point1) t:SetPoint(point2)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
        return t
    end
    local edges = { Edge("TOPLEFT", "TOPRIGHT", nil, 2), Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2),
        Edge("TOPLEFT", "BOTTOMLEFT", 2), Edge("TOPRIGHT", "BOTTOMRIGHT", 2) }
    local back = b:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.055, 0.058, 0.062, 1)
    b.label = C.Text(ctx, b, "supporting", "", "titleText")
    b.label:SetPoint("BOTTOMLEFT", 10, 8)
    b.label:SetPoint("BOTTOMRIGHT", -24, 8)
    b.label:SetWordWrap(false)
    b.tick = b:CreateTexture(nil, "OVERLAY", nil, 7)
    b.tick:SetSize(16, 16)
    b.tick:SetPoint("BOTTOMRIGHT", -6, 7)
    b.tick:SetTexture([[Interface\Buttons\UI-CheckBox-Check]])
    local over = false
    local function Paint()
        local r, g, bl = ctx:Color(b.chosen and "focus" or over and "titleText" or "agedBrass")
        for _, t in ipairs(edges) do t:SetColorTexture(r, g, bl, b.chosen and 1 or over and 0.7 or 0.3) end
        b.tick:SetShown(b.chosen == true)
    end
    function b:SetChosen(on) self.chosen = on and true or false Paint() end
    b:SetScript("OnEnter", function() over = true Paint() if b.tip then GameTooltip:SetOwner(b, "ANCHOR_TOP") GameTooltip:SetText(b.label:GetText()) GameTooltip:AddLine(b.tip, 1, 1, 1, true) GameTooltip:Show() end end)
    b:SetScript("OnLeave", function() over = false Paint() if b.tip then GameTooltip:Hide() end end)
    b:SetScript("OnClick", function() click(b) end)
    Paint()
    return b
end

-- A card whose picture is a small scene.
local function SceneCard(parent, ctx, width, click)
    local sw, sh = ScreenSize()
    local card = Card(parent, ctx, click)
    local scene = Scene(card, ctx, true)
    scene.Size(width - 8)
    scene.frame:SetPoint("TOP", 0, -4)
    scene.frame:SetFrameLevel(card:GetFrameLevel() + 1)
    card:SetSize(width, math.floor((width - 8) * sh / sw) + 36)
    card.scene = scene
    function card:Draw(draft, opts) scene.Draw(draft, opts) Deaden(scene.frame) end
    return card
end

local FINISHES = { { "charcoal_panel", "Charcoal", "The original, a cool dark grey." },
    { "charcoal_leather", "Leather", "The darkest, close to black." }, { "worked_iron", "Worked Iron", "Neutral, between the two above." },
    { "warm_charcoal_bronze", "Warm Bronze", "Brown-tinted, the lightest." } }
local PRESET_ICON = { [1] = [[Interface\Icons\INV_Misc_Note_01]], [2] = [[Interface\Icons\INV_Misc_Map_01]],
    [3] = [[Interface\Icons\INV_Misc_Gem_Variety_01]] }

---------------------------------------------------------------------------
-- The setup assistant: features, layout and window finish on the left, each optional; the screen they would give on
-- the right, with the list of what changes.
---------------------------------------------------------------------------
local function Assistant(w, width, top, done)
    local Studio, ctx = R.LayoutStudio, w.ctx
    local sw, sh = ScreenSize()
    local pick = {}
    local root = CreateFrame("Frame", nil, w)
    U.Place(root, w, 0, top, width, 700)
    local LEFT = 392
    local RIGHT = width - LEFT - 12
    local scroll, inner = C.Scroll(ctx, root, "compact")
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetSize(LEFT - 32, 640)
    inner:SetWidth(LEFT - 32)
    local heads = {}
    for i, name in ipairs({ "Features", "Layout", "Window finish" }) do
        local head = CreateFrame("Frame", nil, inner)
        head:SetSize(LEFT - 32, 26)
        head.number = C.Text(ctx, head, "sectionTitle", tostring(i), "agedBrass")
        head.number:SetPoint("LEFT", 2, 0)
        head.name = C.Text(ctx, head, "sectionTitle", name, "titleText")
        head.name:SetPoint("LEFT", 24, 0)
        heads[i] = head
    end
    local mini = Scene(root, ctx)
    mini.Size(RIGHT)
    mini.frame:SetPoint("TOPLEFT", width - RIGHT, 0)
    local below = math.floor(RIGHT * sh / sw) + 12
    local heading = U.Text(root, "Live preview", "heading", LEFT, below, RIGHT - 260)
    local changes = U.Text(root, "", "body", LEFT, below + 30, RIGHT - 250)
    local status = U.Text(root, "", "muted", LEFT, 648, RIGHT - 250)
    local clear, apply, Refresh

    local CW = math.floor((LEFT - 32 - 8) / 2)
    local features, layouts, finishes = {}, {}, {}
    local function Grid(cards, i, y, height)
        cards[i]:ClearAllPoints()
        cards[i]:SetPoint("TOPLEFT", inner, "TOPLEFT", (i - 1) % 2 * (CW + 8), -(y + math.floor((i - 1) / 2) * (height + 8)))
        cards[i]:Show()
    end

    local function Lines()
        local lines = {}
        if pick[1] then
            local on, off = Studio.PresetChanges(pick[1])
            for _, key in ipairs(on) do lines[#lines + 1] = "Turns on " .. SwitchName(key) end
            for _, key in ipairs(off) do lines[#lines + 1] = "Turns off " .. SwitchName(key) end
        end
        if pick[2] then
            for _, line in ipairs((Studio.LayoutChanges(pick[2]))) do lines[#lines + 1] = line end
        end
        if pick[3] then
            for _, f in ipairs(FINISHES) do if f[1] == pick[3] then lines[#lines + 1] = "Window finish: " .. f[2] end end
        end
        if #lines == 0 then lines[1] = "Pick on the left. Nothing changes until you press Apply setup, and you can undo it." end
        return lines
    end

    function Refresh()
        local y = 0
        local function Head(i)
            heads[i]:ClearAllPoints()
            heads[i]:SetPoint("TOPLEFT", inner, "TOPLEFT", 0, -y)
            y = y + 32
        end
        -- features
        Head(1)
        local presets = { false }
        for _, p in ipairs(Studio.BundledPresets()) do presets[#presets + 1] = p end
        for _, p in ipairs(Studio.List("preset")) do presets[#presets + 1] = p end
        for i = 1, math.max(#presets, #features) do
            local card = features[i]
            local p = presets[i]
            if p == nil then card:Hide() else
                if not card then
                    card = Card(inner, ctx, function(self) pick[1] = self.value or nil Refresh() end)
                    card:SetSize(CW, 74)
                    card.icon = card:CreateTexture(nil, "ARTWORK")
                    card.icon:SetSize(34, 34)
                    card.icon:SetPoint("TOP", 0, -8)
                    features[i] = card
                end
                card.value = p or nil
                card.label:SetText(p and p.name or "Keep mine")
                card.tip = p and (p.hint or "Your own preset.") or "Features stay as they are."
                card.icon:SetTexture(not p and [[Interface\Icons\INV_Misc_Key_03]] or p.bundled and PRESET_ICON[(i - 2) % 3 + 1]
                    or [[Interface\Icons\INV_Misc_Book_09]])
                card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                card:SetChosen(p and pick[1] and pick[1].name == p.name or not p and not pick[1])
                Grid(features, i, y, 74)
            end
        end
        y = y + math.ceil(#presets / 2) * 82 + 8
        -- layout
        Head(2)
        local saved = { false }
        for _, p in ipairs(Studio.List("layout")) do saved[#saved + 1] = p end
        local ch = math.floor((CW - 8) * sh / sw) + 36
        for i = 1, math.max(#saved, #layouts) do
            local card = layouts[i]
            local p = saved[i]
            if p == nil then card:Hide() else
                if not card then
                    card = SceneCard(inner, ctx, CW, function(self) pick[2] = self.value or nil Refresh() end)
                    layouts[i] = card
                end
                card.value = p or nil
                card.label:SetText(p and p.name or "Keep mine")
                local draft
                local marked
                if p then local _, d = Studio.LayoutChanges(p) draft, marked = d, { against = d.original } else draft = CurrentDraft() end
                card:Draw(draft, marked)
                card:SetChosen(p and pick[2] == p or not p and not pick[2])
                Grid(layouts, i, y, ch)
            end
        end
        y = y + math.ceil(#saved / 2) * (ch + 8)
        if #saved == 1 then
            heads.none = heads.none or C.Text(ctx, inner, "supporting", "Save a layout on the Layouts tab to choose it here.", "supportText")
            heads.none:ClearAllPoints()
            heads.none:SetPoint("TOPLEFT", inner, "TOPLEFT", 2, -(y - 2))
            heads.none:Show()
            y = y + 22
        elseif heads.none then heads.none:Hide() end
        y = y + 8
        -- window finish
        Head(3)
        local current = R.DesignAppearance and (R.DesignAppearance.Get("material.window"):gsub("^Materials/", ""))
        for i, f in ipairs(FINISHES) do
            local card = finishes[i]
            if not card then
                card = Card(inner, ctx, function(self) pick[3] = self.value Refresh() end)
                card:SetSize(CW, 92)
                local swatch = card:CreateTexture(nil, "ARTWORK")
                swatch:SetPoint("TOPLEFT", 4, -4)
                swatch:SetPoint("TOPRIGHT", -4, -4)
                swatch:SetHeight(56)
                swatch:SetTexture(R.DesignTheme.Asset("Materials/" .. f[1]))
                swatch:SetVertexColor(1.6, 1.6, 1.6)
                card.value = f[1]
                card.label:SetText(f[2])
                card.tip = f[3]
                finishes[i] = card
            end
            card:SetChosen((pick[3] or current) == f[1])
            Grid(finishes, i, y, 92)
        end
        y = y + 2 * 100
        inner:SetHeight(y)
        scroll:RefreshLayout()

        local lines = Lines()
        if #lines > 8 then
            local more = #lines - 7
            while #lines > 7 do table.remove(lines) end
            lines[8] = "and " .. more .. " more"
        end
        changes:SetText(table.concat(lines, "\n"))
        local draft, opts = nil, {}
        if pick[2] then
            local _, d = Studio.LayoutChanges(pick[2])
            draft, opts.against = d, d.original
        else draft = CurrentDraft() end
        if pick[1] then opts.show = Under(pick[1]) end
        mini.Draw(draft, opts)
        local any = pick[1] ~= nil or pick[2] ~= nil or pick[3] ~= nil
        apply:SetEnabled(any)
        clear:SetEnabled(any)
        status:SetText("")
    end

    apply = U.Button(root, "Apply setup", width - 200, below, 200, function()
        if Combat() then return end
        U.Arm(apply, "setup", "Apply setup", "Apply now", function() status:SetText("Press again to apply. You can undo it.") end, function()
            local ok, why = Studio.ApplySetup(pick[1], pick[2], pick[3])
            local message = ok and "Applied. Use Undo to put things back." or Why(why)
            if ok then pick = {} end
            done(message)
        end)
    end, "primary", 40)
    clear = U.Button(root, "Start over", width - 200, below + 48, 200, function() pick = {} Refresh() end, "secondary", 32)
    return root, Refresh
end

S.Register("layoutStudio", function(w)
    local Studio, width, ctx = R.LayoutStudio, w.width, w.ctx
    local mode, chosen, notice = "layout", 0, ""
    local Refresh
    local sw, sh = ScreenSize()
    local wide = sw / sh >= 2.1   -- a wide screen's picture takes the page's width, with the saved ones under it

    local tabs = {}
    local function Tab(key, label, x)
        tabs[key] = U.Button(w, label, x, 0, 148, function() mode, chosen, notice = key, 0, "" Refresh() end, "secondary", 34)
    end
    Tab("layout", "Layouts", 0)
    Tab("preset", "Presets", 154)
    Tab("setup", "Guided setup", 308)
    U.Button(w, "Open Unlock Mode", width - 220, 0, 220, function() if not Combat() then R.Unlock.Open() end end, "primary", 34)
    local undo = U.Button(w, "Undo", width - 220 - 268, 0, 260, function()
        local ok, why = Studio.Undo()
        notice = ok and "Put back." or Why(why)
        Refresh()
    end, "secondary", 34)

    local TOP = 46
    local COL = 290
    local PW = wide and math.min(width, math.floor(360 * sw / sh)) or math.min(width - COL - 14, math.floor(520 * sw / sh))
    local PH = math.floor(PW * sh / sw)
    local detail = CreateFrame("Frame", nil, w)
    U.Place(detail, w, wide and math.floor((width - PW) / 2) or 0, TOP, PW, PH + 150)
    local mini = Scene(detail, ctx)
    mini.Size(PW)
    mini.frame:SetPoint("TOPLEFT", 0, 0)
    local title = U.Text(detail, "", "heading", 0, PH + 10, PW)
    local hint = U.Text(detail, "", "muted", 0, PH + 36, PW)
    hint:SetWordWrap(false)

    local LX = wide and 0 or PW + 14
    local LY = wide and TOP + PH + 94 or TOP
    local LW = wide and width or width - PW - 14
    local list = CreateFrame("Frame", nil, w)
    local LH = wide and 200 or math.max(560, PH + 190)
    U.Place(list, w, LX, LY, LW, LH)
    local name = C.Input(ctx, list, wide and 320 or LW, "", function() end)
    U.Place(name, list, 0, wide and LH - 34 or 0)
    local nameHint = U.Hint(name, "Name")
    local save = U.Button(list, "Save current layout", wide and 328 or 0, wide and LH - 34 or 38, wide and 220 or LW, function()
        if Combat() then return end
        local entry, why
        if mode == "layout" then
            entry, why = Studio.SaveCurrentLayout(name:GetText())
        else
            -- the switches the shipped presets manage, as they are now
            local switches = {}
            for _, p in ipairs(Studio.BundledPresets()) do
                for key in pairs(p.switches) do switches[key] = R:Enabled(key) and true or false end
            end
            entry, why = Studio.Duplicate("preset", { name = name:GetText() ~= "" and name:GetText() or "My features", switches = switches })
        end
        notice = entry and ("Saved \"" .. entry.name .. "\".") or Why(why)
        name:SetText("")
        chosen = 0
        Refresh()
    end, "secondary", 32)
    local listTop = wide and 0 or 80
    local listHeight = wide and LH - 40 or LH - listTop
    local scroll, inner = C.Scroll(ctx, list, "compact")
    scroll:SetPoint("TOPLEFT", 0, -listTop)
    scroll:SetSize(LW - 14, listHeight)
    inner:SetWidth(LW - 14)
    local columns = wide and 5 or 1
    local CW = math.floor((LW - 14 - (columns - 1) * 10) / columns)
    local cards = {}

    local IY = wide and PH + 94 + LH + 8 or PH + 96
    local status = U.Text(detail, "", "muted", 0, wide and PH + 92 - 2 or PH + 132, PW)
    local code = C.Input(ctx, detail, PW - 130, "", function() end)
    code:SetMaxLetters(20000)
    U.Place(code, detail, 0, IY)
    local codeHint = U.Hint(code, "Paste a layout or preset code here")
    U.Button(detail, "Import", PW - 122, IY, 122, function()
        local ok, kind, entry = Studio.Import(code:GetText())
        if ok then mode, chosen, notice = kind, 0, "Imported \"" .. entry.name .. "\"." code:SetText("")
        else notice = Why(kind) end
        Refresh()
    end, "secondary", 32)

    -- what's on the right: your screen as it is, then the saved ones
    local function Entries()
        local out = {}
        if mode == "preset" then
            for _, p in ipairs(Studio.BundledPresets()) do out[#out + 1] = { entry = p } end
        end
        for i, e in ipairs(Studio.List(mode)) do out[#out + 1] = { entry = e, index = i } end
        return out
    end
    local function Chosen() local e = Entries()[chosen] return e and e.entry, e and e.index end

    local BW = math.floor((math.min(PW, 700) - 4 * 8) / 5)
    local function Action(i, label, variant, click)
        return U.Button(detail, label, (i - 1) * (BW + 8), PH + 58, BW, click, variant, 32)
    end
    local apply, rename, copy, share, delete
    apply = Action(1, "Apply", "primary", function()
        local entry = Chosen()
        if not entry or Combat() then return end
        U.Arm(apply, entry, "Apply", "Apply now", function() notice = "Press again to apply. You can undo it." Refresh() end, function()
            local ok, why = (mode == "layout" and Studio.ApplyLayout or Studio.ApplyPreset)(entry)
            notice = ok and "Applied. Use Undo to put things back." or Why(why)
            Refresh()
        end)
    end)
    rename = Action(2, "Rename", "secondary", function()
        local _, index = Chosen()
        if index and Studio.Rename(mode, index, name:GetText()) then name:SetText("") notice = "Renamed." else notice = "Type the new name in the Name box first." end
        Refresh()
    end)
    copy = Action(3, "Duplicate", "secondary", function()
        local entry = Chosen()
        if not entry then return end
        local made, why = Studio.Duplicate(mode, entry)
        notice = made and ("Made \"" .. made.name .. "\".") or Why(why)
        Refresh()
    end)
    share = Action(4, "Share code", "secondary", function()
        local entry = Chosen()
        local text = entry and Studio.Export(mode, entry)
        if not text then return end
        code:SetText(text) code:SetFocus() code:HighlightText()
        notice = "Press Ctrl+C to copy the code, then send it to someone."
        Refresh()
    end)
    delete = Action(5, "Delete", "destructive", function()
        local entry, index = Chosen()
        if not index then return end
        U.Arm(delete, entry, "Delete", "Delete now", function() notice = "Press again to delete it." Refresh() end, function()
            Studio.Delete(mode, index) chosen, notice = 0, "Deleted." Refresh()
        end)
    end)

    local assistant, repaint = Assistant(w, width, TOP, function(message) notice = message mode = "layout" Refresh() end)

    function Refresh()
        if not Studio then return end
        for key, tab in pairs(tabs) do tab:SetSelected(mode == key) end
        local setup = mode == "setup"
        assistant:SetShown(setup) list:SetShown(not setup) detail:SetShown(not setup)
        local back = Studio.UndoLabel()
        undo:SetShown(back ~= nil)
        if back then undo:SetLabel("Undo \"" .. back:sub(1, 22) .. "\"") end
        if setup then repaint() return end
        save:SetLabel(mode == "layout" and "Save current layout" or "Save current features")
        local entries = Entries()
        if chosen > #entries then chosen = 0 end
        local ch = math.floor((CW - 8) * sh / sw) + 36
        for i = 1, math.max(#entries + 1, #cards) do
            local card = cards[i]
            if i > #entries + 1 then card:Hide() else
                if not card then
                    card = SceneCard(inner, ctx, CW, function(self) chosen, notice = self.index, "" Refresh() end)
                    cards[i] = card
                end
                local e = entries[i - 1]
                card.index = i - 1
                card.label:SetText(e and (e.entry.name .. (e.entry.bundled and "  (included)" or "")) or "Your screen now")
                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", (i - 1) % columns * (CW + 10), -math.floor((i - 1) / columns) * (ch + 10))
                card:Show()
                local draft, opts = CurrentDraft(), nil
                if e and mode == "layout" then
                    local _, d = Studio.LayoutChanges(e.entry)
                    draft, opts = d, { against = d.original }
                elseif e then opts = { show = Under(e.entry) } end
                card:Draw(draft, opts)
                card:SetChosen(chosen == i - 1)
            end
        end
        inner:SetHeight(math.max(1, math.ceil((#entries + 1) / columns) * (ch + 10)))
        scroll:RefreshLayout()

        local entry, index = Chosen()
        title:SetText(entry and entry.name or "Your screen now")
        local draft, opts, lines = CurrentDraft(), {}, {}
        if mode == "layout" then
            if entry then
                lines, draft = Studio.LayoutChanges(entry)
                opts.against = draft.original
                if #lines == 0 then lines = { "Matches your screen now." } end
            end
            hint:SetText(entry and "Applying changes: " .. table.concat(lines, "; ") or "Pick a saved layout to see what applying it would change.")
        else
            if entry then
                local on, off = Studio.PresetChanges(entry)
                for _, key in ipairs(on) do lines[#lines + 1] = "turns on " .. SwitchName(key) end
                for _, key in ipairs(off) do lines[#lines + 1] = "turns off " .. SwitchName(key) end
                opts.show = Under(entry)
                if #lines == 0 then lines[1] = next(entry.switches) and "nothing, it matches what you have" or "nothing" end
                hint:SetText("Applying changes: " .. table.concat(lines, "; "))
            else
                hint:SetText("A preset turns features on or off. Pick one to see it on your screen.")
            end
        end
        mini.Draw(draft, opts)
        apply:SetEnabled(entry ~= nil)
        copy:SetEnabled(entry ~= nil)
        share:SetEnabled(entry ~= nil)
        rename:SetShown(index ~= nil)
        delete:SetShown(index ~= nil)
        status:SetText(notice)
    end
    w.hasWorkspace = true
    local assistantHeight = TOP + 680
    w.height = math.max(assistantHeight, wide and TOP + IY + 60 or TOP + LH)
    w:SetHeight(w.height)
    w.refreshers[#w.refreshers + 1] = Refresh
    w:HookScript("OnShow", Refresh)
    Refresh()
end)

S.Register("interfaceOwnership", function(w)
    local O, width, ctx = R.Ownership, w.width, w.ctx
    local rows, Refresh = {}, nil
    local notice
    local y = 0
    local function Heading(text, sub)
        U.Text(w, text, "heading", 0, y, width)
        U.Text(w, sub, "muted", 0, y + 28, width)
        y = y + 58
    end
    local function Row(module)
        local panel = U.Panel(w, 0, y, width, 52)
        U.Text(panel, module.name, "body", 16, 8, 330)
        if module.note then U.Text(panel, module.note, "muted", 16, 29, width - 640) end
        local options = {}
        for _, p in ipairs(module.providers) do options[#options + 1] = { value = p[1], label = p[2] } end
        local drop = C.Dropdown(ctx, panel, 190, options, module.get(), function(value)
            if Combat() then Refresh() return end
            local ok, why = module.set(value)
            notice:SetText(ok and "Changed. It applies now." or Why(why))
            Refresh()
        end)
        U.Place(drop, panel, width - 360, 10)
        local state = U.Text(panel, "", "muted", width - 150, 17, 134)
        rows[#rows + 1] = { module = module, drop = drop, state = state }
        y = y + 56
    end
    Heading("Who draws it", "TwichUI's own versions of pieces the game already has.")
    for _, m in ipairs(O.Modules()) do if m.replaces then Row(m) end end
    y = y + 8
    local master = U.Panel(w, 0, y, width, 72)
    U.Text(master, "Use the game's own windows", "body", 16, 12, width - 320)
    U.Text(master, "Turns off every TwichUI version above that's on, and remembers which. Your other features stay.", "muted", 16, 38, width - 320)
    local toggle = U.Button(master, "", width - 280, 20, 264, function()
        local ok, why
        if O.Suspended() then ok, why = O.Resume() else ok, why = O.Suspend() end
        notice:SetText(ok and "Done." or Why(why))
        Refresh()
    end, "secondary", 32)
    y = y + 82
    notice = U.Text(w, "", "muted", 0, y, width)
    U.Text(w, O.NotReplaced(), "muted", 0, y + 24, width)
    y = y + 56

    function Refresh()
        for _, r in ipairs(rows) do
            local value = r.module.get()
            r.drop:SetValue(value)
            r.state:SetText(value == "twichui" and "TwichUI" or "Game's own")
        end
        toggle:SetLabel(O.Suspended() and "Turn TwichUI's back on" or "Use the game's own")
    end
    w.hasWorkspace = true
    w.height = y
    w:SetHeight(y)
    w.refreshers[#w.refreshers + 1] = Refresh
    w:HookScript("OnShow", Refresh)
    Refresh()
end)
