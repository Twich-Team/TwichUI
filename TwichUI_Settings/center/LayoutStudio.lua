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

local function Loaded(name) return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) and true or false end

-- Modules TwichUI can't provide: who does, as far as the addons TwichUI knows go.
local ELSEWHERE = {
    { id = "actionBars", name = "Action bars", addons = { { "ElvUI", "ElvUI" }, { "EllesmereUIActionBars", "EllesmereUI" },
        { "Bartender4", "Bartender4" }, { "Dominos", "Dominos" } } },
    { id = "unitFrames", name = "Unit frames", addons = { { "ElvUI", "ElvUI" }, { "EllesmereUIUnitFrames", "EllesmereUI" },
        { "ShadowedUnitFrames", "Shadowed Unit Frames" } } },
    { id = "nameplates", name = "Nameplates", addons = { { "ElvUI", "ElvUI" }, { "EllesmereUINameplates", "EllesmereUI" },
        { "Plater", "Plater" }, { "Kui_Nameplates", "KuiNameplates" } } },
}
local function Elsewhere(entry)
    for _, addon in ipairs(entry.addons) do
        if Loaded(addon[1]) then return addon[2] end
    end
    return "Game"
end

-- The game's own frames, sketched dimly where the game puts them so the picture reads as a screen. Not elements:
-- nothing here can be picked or moved.
local function Context(screen, sw, sh)
    local layer = CreateFrame("Frame", nil, screen)
    layer:SetAllPoints()
    layer:SetAlpha(0.72)
    local areas = {}
    local function Area(x, y, w, h, name, who)
        areas[#areas + 1] = { x = x, y = y, w = w, h = h, name = name, who = who }
    end
    local function Icon(x, y, size, path)
        Fill(layer, x, y, size + 4, size + 4, 0.02, 0.02, 0.02, 0.9, "BORDER")
        local t = layer:CreateTexture(nil, "ARTWORK")
        t:SetSize(size, size)
        t:SetPoint("CENTER", layer, "CENTER", x, y)
        t:SetTexture(path)
        t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        t:SetVertexColor(0.8, 0.8, 0.8)
    end
    local ICONS = [[Interface\Icons\]]
    local function Unit(x, y, face, health, power, scale, name)
        local w, h = 230 * scale, 62 * scale
        Fill(layer, x, y, w, h, 0.04, 0.04, 0.05, 0.85, "BACKGROUND")
        Icon(x - w / 2 + h / 2, y, h - 10 * scale, ICONS .. face)
        local left = x - w / 2 + h
        local long = w - h - 8 * scale
        Fill(layer, left + long / 2, y + 9 * scale, long, 22 * scale, health[1], health[2], health[3], 1)
        Fill(layer, left + long * power / 2, y - 13 * scale, long * power, 14 * scale, 0.16, 0.34, 0.66, 1)
        Area(x, y, w, h, name, ELSEWHERE[2])
    end
    Unit(-410, -sh / 2 + 360, "INV_Misc_Head_Human_01", { 0.22, 0.55, 0.2 }, 0.8, 1.25, "Player frame")
    Unit(410, -sh / 2 + 360, "Ability_Hunter_Pet_Wolf", { 0.62, 0.16, 0.14 }, 1, 1.25, "Target frame")
    local party = { "INV_Misc_Head_Dwarf_01", "INV_Misc_Head_Elf_02", "INV_Misc_Head_Gnome_01" }
    for i, face in ipairs(party) do
        Unit(-sw / 2 + 160, 190 - i * 76, face, { 0.22, 0.55, 0.2 }, 0.6, 0.9, "Party frame")
    end
    local bar = { "Spell_Holy_FlashHeal", "Spell_Holy_Renew", "Spell_Holy_PowerWordShield", "Spell_Holy_HolyBolt",
        "Spell_Fire_FlameBolt", "Spell_Frost_FrostBolt02", "Ability_Warrior_Charge", "Spell_Nature_Lightning",
        "Spell_Holy_GreaterHeal", "Spell_Nature_Regeneration", "Ability_Rogue_Sprint", "Spell_Shadow_ShadowWordPain" }
    for row = 0, 1 do
        Fill(layer, 0, -sh / 2 + 52 + row * 46, 12 * 46 + 8, 46, 0.03, 0.03, 0.03, 0.6, "BACKGROUND")
        for i = 1, 12 do
            Icon((i - 6.5) * 46, -sh / 2 + 52 + row * 46, 38, ICONS .. bar[(i + row * 5 - 1) % #bar + 1])
        end
    end
    Area(0, -sh / 2 + 75, 12 * 46 + 8, 92, "Action bars", ELSEWHERE[1])
    -- the minimap: a dark disc in a bronze ring, with the player's arrow and north
    local mx, my = sw / 2 - 125, sh / 2 - 135
    local function Disc(size, r, g, b, sub)
        local t = layer:CreateTexture(nil, "ARTWORK", nil, sub)
        t:SetSize(size, size)
        t:SetPoint("CENTER", layer, "CENTER", mx, my)
        t:SetColorTexture(r, g, b, 1)
        if layer.CreateMaskTexture then
            local mask = layer:CreateMaskTexture()
            mask:SetAllPoints(t)
            mask:SetTexture([[Interface\CharacterFrame\TempPortraitAlphaMask]], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            t:AddMaskTexture(mask)
        end
    end
    Disc(196, 0.42, 0.33, 0.18, 0)
    Disc(184, 0.05, 0.06, 0.06, 1)
    Disc(172, 0.11, 0.16, 0.13, 2)
    Disc(84, 0.13, 0.19, 0.16, 3)
    local arrow = layer:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(34, 34)
    arrow:SetPoint("CENTER", layer, "CENTER", mx, my)
    arrow:SetTexture([[Interface\Minimap\MinimapArrow]])
    local north = layer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    north:SetPoint("CENTER", layer, "CENTER", mx, my + 72)
    north:SetText("N")
    Area(mx, my, 196, 196, "Minimap")
    return layer, areas
end

local function AnchorText(draft, id)
    local a = draft.anchors and draft.anchors[id]
    if not a then return "Not anchored" end
    local _, _, name = R.Unlock.ScreenTarget(a.to)
    local spec = not name and R.Unlock.Get(a.to)
    return "Anchored to " .. (name or spec and spec.name or "a missing element")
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
    local art = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
    art:SetPoint("TOPLEFT", 1, -1)
    art:SetPoint("BOTTOMRIGHT", -1, 1)
    art:SetTexture(R.PATH .. [[media\adventure\scene-hyjal.tga]])
    local aspect = sw / sh
    if aspect < 2 then art:SetTexCoord((1 - aspect / 2) / 2, 1 - (1 - aspect / 2) / 2, 0, 1)
    else art:SetTexCoord(0, 1, (1 - 2 / aspect) / 2, 1 - (1 - 2 / aspect) / 2) end
    local shade = frame:CreateTexture(nil, "BACKGROUND", nil, -1)   -- darkens the scenery only, so what lies over it reads
    shade:SetPoint("TOPLEFT", art)
    shade:SetPoint("BOTTOMRIGHT", art)
    shade:SetColorTexture(0, 0, 0, 0.4)
    local screen = CreateFrame("Frame", nil, frame)
    screen:SetSize(sw, sh)
    screen:SetPoint("CENTER")
    local areas
    if not plain then areas = select(2, Context(screen, sw, sh)) end
    local marks = CreateFrame("Frame", nil, frame)
    marks:SetAllPoints()
    marks:SetFrameLevel(frame:GetFrameLevel() + 40)
    local k, items, pool = 1, {}, {}
    local scene = { frame = frame }

    -- what the pointer can find in the picture: a light outline and a tooltip; a click on an element goes to it
    local hits, hitsUsed = {}, 0
    local function Hit(x, y, w, h, title, lines, click)
        hitsUsed = hitsUsed + 1
        local b = hits[hitsUsed]
        if not b then
            b = CreateFrame("Button", nil, frame)
            local glow = {}
            for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMRIGHT" } }) do
                local t = b:CreateTexture(nil, "OVERLAY")
                t:SetPoint(side[1]) t:SetPoint(side[2])
                if i < 3 then t:SetHeight(1) elseif i < 5 then t:SetWidth(1) end
                t:SetColorTexture(1, 0.86, 0.5, i == 5 and 0.12 or 0.95)
                t:Hide()
                glow[i] = t
            end
            local function Glow(on) for _, t in ipairs(glow) do t:SetShown(on) end end
            b:SetScript("OnEnter", function(self)
                Glow(true)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.title)
                for _, line in ipairs(self.lines) do GameTooltip:AddLine(line, 0.85, 0.85, 0.85) end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() Glow(false) GameTooltip:Hide() end)
            b:SetScript("OnHide", function() Glow(false) end)
            b:SetScript("OnClick", function(self) if self.click then GameTooltip:Hide() self.click() end end)
            hits[hitsUsed] = b
        end
        b.title, b.lines, b.click = title, lines, click
        b:SetSize(math.max(14, w * k), math.max(14, h * k))
        b:ClearAllPoints()
        b:SetPoint("CENTER", frame, "CENTER", x * k, y * k)
        -- the smaller thing wins where two overlap
        local rank = math.max(1, 30 - math.floor(math.sqrt(math.max(1, w * h)) / 20))
        b:SetFrameLevel(frame:GetFrameLevel() + 45 + rank)
        b:Show()
    end
    if not plain then
        frame:EnableMouse(true)
        frame:SetScript("OnMouseUp", function() if scene.onClick then scene.onClick() end end)
    end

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
        for _, b in ipairs(hits) do b:Hide() end
        hitsUsed = 0
        for _, area in ipairs(areas or {}) do
            Hit(area.x, area.y, area.w, area.h, area.name, {
                "Provided by " .. (area.who and Elsewhere(area.who):gsub("^Game$", "the game") or "the game or your other addons") .. ".",
                "A stand-in for scale, not your real position." })
        end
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
                if not plain then
                    local id = spec.id
                    Hit(v.x, v.y, v.w, v.h, spec.name, {
                        ("Size %d x %d"):format(Round(v.w), Round(v.h)),
                        ("Position %d, %d from the middle of the screen"):format(Round(v.x), Round(v.y)),
                        AnchorText(draft, id), "Click to move it in Unlock Mode." }, function()
                            if not Combat() then R.Unlock.Open(id) end
                        end)
                end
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

    scene.Draw = Draw
    function scene.Size(width)
        k = width / sw
        frame:SetSize(math.floor(width), math.floor(sh * k))
        screen:SetScale(k)
    end
    return scene
end

-- The picture again over the whole screen, drawn at that size. Esc or Close puts it away.
local function Expander(w)
    local ctx = w.ctx
    local root, scene, caption
    local function Build()
        local sw, sh = ScreenSize()
        root = CreateFrame("Frame", nil, UIParent)
        root:SetAllPoints()
        root:SetFrameStrata("FULLSCREEN_DIALOG")
        root:EnableMouse(true)
        root:Hide()
        local shade = root:CreateTexture(nil, "BACKGROUND")
        shade:SetAllPoints()
        shade:SetColorTexture(0.01, 0.01, 0.012, 0.94)
        local width = math.floor(math.min(sw * 0.94, (sh - 130) * sw / sh))
        scene = Scene(root, ctx)
        scene.Size(width)
        scene.frame:SetPoint("CENTER", 0, -16)
        local lip = CreateFrame("Frame", nil, root)
        lip:SetPoint("TOPLEFT", scene.frame, -6, 6)
        lip:SetPoint("BOTTOMRIGHT", scene.frame, 6, -6)
        lip:SetFrameLevel(scene.frame:GetFrameLevel() + 90)
        C.Border(ctx, lip)
        caption = C.Text(ctx, root, "sectionTitle", "", "titleText")
        caption:SetPoint("BOTTOMLEFT", scene.frame, "TOPLEFT", 2, 16)
        local close = C.Button(ctx, root, "Close", 140, "primary", function() root:Hide() end, 34)
        close:SetPoint("BOTTOMRIGHT", scene.frame, "TOPRIGHT", 0, 10)
        root:EnableKeyboard(true)
        root:SetScript("OnKeyDown", function(self, key)
            if InCombatLockdown and InCombatLockdown() then return end
            self:SetPropagateKeyboardInput(key ~= "ESCAPE")
            if key == "ESCAPE" then self:Hide() end
        end)
        if R.On then R:On("PLAYER_REGEN_DISABLED", function() root:Hide() end) end
    end
    w:HookScript("OnHide", function() if root then root:Hide() end end)
    return function(draft, opts, name)
        if not root then Build() end
        caption:SetText(name)
        root:Show()
        scene.Draw(draft, opts)
    end
end

-- A frame around a picture, and the button that opens it larger.
local function Stage(ctx, scene, expand)
    local lip = CreateFrame("Frame", nil, scene.frame:GetParent())
    lip:SetPoint("TOPLEFT", scene.frame, -6, 6)
    lip:SetPoint("BOTTOMRIGHT", scene.frame, 6, -6)
    lip:SetFrameLevel(scene.frame:GetFrameLevel() + 90)
    C.Border(ctx, lip)
    local b = C.Button(ctx, lip, "Enlarge", 104, "secondary", expand, 28)
    b:SetPoint("BOTTOMRIGHT", scene.frame, -10, 10)
    scene.onClick = expand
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

-- A choice with its picture: the Design Studio's card (its rim, textured selection and checkmark) with a name.
local function Card(parent, ctx, click)
    local b = U.Card(parent, 0, 0, 100, 60, function(self) click(self) end)
    b.label = C.Text(ctx, b, "supporting", "", "titleText")
    b.label:SetPoint("BOTTOMLEFT", 10, 8)
    b.label:SetPoint("BOTTOMRIGHT", -10, 8)
    b.label:SetWordWrap(false)
    function b:SetChosen(on) self.chosen = on and true or false self:SetSelected(self.chosen) end
    b:HookScript("OnEnter", function(self)
        if self.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP") GameTooltip:SetText(self.label:GetText()) GameTooltip:AddLine(self.tip, 1, 1, 1, true) GameTooltip:Show() end
    end)
    b:HookScript("OnLeave", function(self) if self.tip then GameTooltip:Hide() end end)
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
    -- the card's checkmark again, above the picture, which would otherwise cover it
    local above = CreateFrame("Frame", nil, card)
    above:SetAllPoints()
    above:SetFrameLevel(card:GetFrameLevel() + 60)
    local mark = C.Art(ctx, above, "Controls/checkmark", "OVERLAY", 3)
    mark:SetPoint("BOTTOMRIGHT", -9, 7)   -- beside the name, where the picture cannot wash it out
    mark:SetSize(20, 20)
    mark:Hide()
    local choose = card.SetChosen
    function card:SetChosen(on)
        choose(self, on)
        mark:SetVertexColor(ctx:Color("accentText"))
        mark:SetShown(on and true or false)
    end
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
local function Assistant(w, width, top, done, expand)
    local Studio, ctx = R.LayoutStudio, w.ctx
    local sw, sh = ScreenSize()
    local pick = {}
    local root = CreateFrame("Frame", nil, w)
    U.Place(root, w, 0, top, width, 700)
    local LEFT = 392
    local RIGHT = width - LEFT
    local inner = CreateFrame("Frame", nil, root)
    inner:SetPoint("TOPLEFT", 0, 0)
    inner:SetSize(LEFT - 32, 640)
    local layoutPage = 0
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
    local stage = U.Panel(root, LEFT - 12, 0, RIGHT + 12, math.floor((RIGHT) * sh / sw) + 12)
    local mini = Scene(stage, ctx)
    mini.Size(RIGHT)
    mini.frame:SetPoint("CENTER")
    local shown, shownOpts
    Stage(ctx, mini, function() expand(shown, shownOpts, "Live preview") end)
    local below = math.floor(RIGHT * sh / sw) + 24
    local heading = U.Text(root, "Live preview", "heading", LEFT, below, RIGHT - 260)
    local changes = U.Text(root, "", "body", LEFT, below + 30, RIGHT - 250)
    local status = U.Text(root, "", "muted", LEFT, 648, RIGHT - 250)
    local clear, apply, Refresh

    local CW = math.floor((LEFT - 32 - 8) / 2)
    local prev = U.Button(inner, "<", 0, 0, 28, function() layoutPage = layoutPage - 2 Refresh() end, "secondary", 24)
    local nxt = U.Button(inner, ">", 0, 0, 28, function() layoutPage = layoutPage + 2 Refresh() end, "secondary", 24)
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
            y = y + 30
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
                    card:SetSize(CW, 54)
                    card.icon = card:CreateTexture(nil, "ARTWORK")
                    card.icon:SetSize(24, 24)
                    card.icon:SetPoint("LEFT", 10, 0)
                    card.label:ClearAllPoints()
                    card.label:SetPoint("LEFT", 42, 0)
                    card.label:SetPoint("RIGHT", -26, 0)
                    card.label:SetWordWrap(true)
                    features[i] = card
                end
                card.value = p or nil
                card.label:SetText(p and p.name or "Keep mine")
                card.tip = p and (p.hint or "Your own preset.") or "Features stay as they are."
                card.icon:SetTexture(not p and [[Interface\Icons\INV_Misc_Key_03]] or p.bundled and PRESET_ICON[(i - 2) % 3 + 1]
                    or [[Interface\Icons\INV_Misc_Book_09]])
                card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                card:SetChosen(p and pick[1] and pick[1].name == p.name or not p and not pick[1])
                Grid(features, i, y, 54)
            end
        end
        y = y + math.ceil(#presets / 2) * 62 + 8
        -- layout: two at a time, the arrows bring the others
        local saved = { false }
        for _, p in ipairs(Studio.List("layout")) do saved[#saved + 1] = p end
        layoutPage = math.max(0, math.min(layoutPage, math.floor((#saved - 1) / 2) * 2))
        prev:ClearAllPoints() prev:SetPoint("TOPRIGHT", inner, "TOPRIGHT", -34, -(y + 2))
        nxt:ClearAllPoints() nxt:SetPoint("TOPRIGHT", inner, "TOPRIGHT", 0, -(y + 2))
        prev:SetShown(#saved > 2) nxt:SetShown(#saved > 2)
        prev:SetEnabled(layoutPage > 0) nxt:SetEnabled(layoutPage + 2 < #saved)
        Head(2)
        local ch = math.floor((CW - 8) * sh / sw) + 36
        for slot = 1, 2 do
            local p = saved[layoutPage + slot]
            local card = layouts[slot]
            if p == nil then
                if card then card:Hide() end
            else
                if not card then
                    card = SceneCard(inner, ctx, CW, function(self) pick[2] = self.value or nil Refresh() end)
                    layouts[slot] = card
                end
                card.value = p or nil
                card.label:SetText(p and p.name or "Keep mine")
                local draft, marked
                if p then local _, d = Studio.LayoutChanges(p) draft, marked = d, { against = d.original } else draft = CurrentDraft() end
                card:Draw(draft, marked)
                card:SetChosen(p and pick[2] == p or not p and not pick[2])
                Grid(layouts, slot, y, ch)
            end
        end
        if #saved == 1 then
            heads.none = heads.none or C.Text(ctx, inner, "supporting", "", "supportText")
            heads.none:SetText("Save a layout on the Layouts tab to choose it here.")
            heads.none:SetWidth(CW)
            heads.none:ClearAllPoints()
            heads.none:SetPoint("TOPLEFT", inner, "TOPLEFT", CW + 14, -(y + 24))
            heads.none:Show()
        elseif heads.none then heads.none:Hide() end
        y = y + ch
        y = y + 8
        -- window finish
        Head(3)
        local current = R.DesignAppearance and (R.DesignAppearance.Get("material.window"):gsub("^Materials/", ""))
        for i, f in ipairs(FINISHES) do
            local card = finishes[i]
            if not card then
                card = Card(inner, ctx, function(self) pick[3] = self.value Refresh() end)
                card:SetSize(CW, 56)
                local swatch = card:CreateTexture(nil, "ARTWORK")
                swatch:SetPoint("TOPLEFT", 4, -4)
                swatch:SetPoint("TOPRIGHT", -4, -4)
                swatch:SetHeight(22)
                swatch:SetTexture(R.DesignTheme.Asset("Materials/" .. f[1]))
                swatch:SetVertexColor(1.6, 1.6, 1.6)
                card.value = f[1]
                card.label:SetText(f[2])
                card.tip = f[3]
                finishes[i] = card
            end
            card:SetChosen((pick[3] or current) == f[1])
            Grid(finishes, i, y, 56)
        end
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
        shown, shownOpts = draft, opts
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

    -- The page is one height, whatever the screen: the window is scaled as a whole. The picture takes what the
    -- row of cards and the actions under it leave.
    local TOP, HEIGHT, SLOTS = 46, 726, 6
    local CW = math.floor((width - 2 * 34 - (SLOTS - 1) * 10) / SLOTS)
    local CH = math.floor((CW - 8) * sh / sw) + 36
    local PH = math.min(HEIGHT - TOP - 16 - 68 - CH, math.floor((width - 24) * sh / sw))
    local PW = math.floor(PH * sw / sh)
    local INFO, STRIP = TOP + PH + 22, TOP + PH + 84

    local page = CreateFrame("Frame", nil, w)
    U.Place(page, w, 0, 0, width, HEIGHT)
    local stage = U.Panel(page, 0, TOP, width, PH + 16)
    local mini = Scene(stage, ctx)
    mini.Size(PW)
    mini.frame:SetPoint("CENTER")
    local expand = Expander(w)
    local shown, shownOpts, shownName
    Stage(ctx, mini, function() expand(shown, shownOpts, shownName) end)
    local title = U.Text(page, "", "heading", 0, INFO, 440)
    title:SetWordWrap(false)
    local hint = U.Text(page, "", "muted", 0, INFO + 24, 440)
    hint:SetMaxLines(2)

    -- one small box for the things that need typing: a name, or a code
    local ask = C.Floating(ctx, page)
    ask:SetSize(600, 112)
    ask:SetPoint("BOTTOM", page, "TOPLEFT", width / 2, -(STRIP - 6))
    ask:SetFrameStrata("FULLSCREEN_DIALOG")
    ask:EnableMouse(true)
    ask:Hide()
    local askTitle = U.Text(ask, "", "body", 18, 14, 560)
    local field = C.Input(ctx, ask, 564, "", function() end)
    field:SetMaxLetters(20000)
    U.Place(field, ask, 18, 36)
    local askGo
    local ok = U.Button(ask, "Save", 354, 72, 110, function() if askGo then askGo(field:GetText()) end end, "primary", 30)
    U.Button(ask, "Cancel", 472, 72, 110, function() ask:Hide() end, "secondary", 30)
    field:SetScript("OnEnterPressed", function() if askGo then askGo(field:GetText()) end end)
    field:SetScript("OnEscapePressed", function() ask:Hide() end)
    local function Ask(question, text, button, go)
        askGo = go
        askTitle:SetText(question)
        ok:SetLabel(button)
        ask:Show()
        field:SetText(text)
        field:SetFocus()
        field:HighlightText()
        U.Settle(ask)
    end

    local function Save(text)
        if Combat() then return end
        local entry, why
        if mode == "layout" then
            entry, why = Studio.SaveCurrentLayout(text)
        else
            -- the switches the shipped presets manage, as they are now
            local switches = {}
            for _, p in ipairs(Studio.BundledPresets()) do
                for key in pairs(p.switches) do switches[key] = R:Enabled(key) and true or false end
            end
            entry, why = Studio.Duplicate("preset", { name = text ~= "" and text or "My features", switches = switches })
        end
        notice = entry and ("Saved \"" .. entry.name .. "\".") or Why(why)
        chosen = 0
        ask:Hide()
        Refresh()
    end
    local function Import(text)
        local good, kind, entry = Studio.Import(text)
        if good then mode, chosen, notice = kind, 0, "Imported \"" .. entry.name .. "\"."
        else notice = Why(kind) end
        ask:Hide()
        Refresh()
    end

    -- your screen as it is, then the saved ones
    local function Entries()
        local out = {}
        if mode == "preset" then
            for _, p in ipairs(Studio.BundledPresets()) do out[#out + 1] = { entry = p } end
        end
        for i, e in ipairs(Studio.List(mode)) do out[#out + 1] = { entry = e, index = i } end
        return out
    end
    local function Chosen() local e = Entries()[chosen] return e and e.entry, e and e.index end

    local apply, rename, copy, share, delete
    local function Action(label, variant, click)
        return U.Button(page, label, 0, INFO + 6, 122, click, variant, 34)
    end
    apply = Action("Apply", "primary", function()
        local entry = Chosen()
        if not entry or Combat() then return end
        U.Arm(apply, entry, "Apply", "Apply now", function() notice = "Press again to apply. You can undo it." Refresh() end, function()
            local good, why = (mode == "layout" and Studio.ApplyLayout or Studio.ApplyPreset)(entry)
            notice = good and "Applied. Use Undo to put things back." or Why(why)
            Refresh()
        end)
    end)
    rename = Action("Rename", "secondary", function()
        local entry, index = Chosen()
        if not index then return end
        Ask("Rename \"" .. entry.name .. "\"", entry.name, "Rename", function(text)
            notice = Studio.Rename(mode, index, text) and "Renamed." or "That name couldn't be used."
            ask:Hide()
            Refresh()
        end)
    end)
    copy = Action("Duplicate", "secondary", function()
        local entry = Chosen()
        if not entry then return end
        local made, why = Studio.Duplicate(mode, entry)
        notice = made and ("Made \"" .. made.name .. "\".") or Why(why)
        Refresh()
    end)
    share = Action("Share code", "secondary", function()
        local entry = Chosen()
        local text = entry and Studio.Export(mode, entry)
        if not text then return end
        Ask("Press Ctrl+C to copy the code for \"" .. entry.name .. "\", then send it.", text, "Done", function() ask:Hide() end)
    end)
    delete = Action("Delete", "destructive", function()
        local entry, index = Chosen()
        if not index then return end
        U.Arm(delete, entry, "Delete", "Delete now", function() notice = "Press again to delete it." Refresh() end, function()
            Studio.Delete(mode, index) chosen, notice = 0, "Deleted." Refresh()
        end)
    end)

    -- the row of cards: what there is to pick from pages by the arrows; saving and importing stay at the end
    local first = 0
    local strip = CreateFrame("Frame", nil, page)
    U.Place(strip, page, 0, STRIP, width, CH)
    local cards = {}
    local function Page(step) first = first + step * (SLOTS - 2) Refresh() end
    local prev = U.Button(strip, "<", 0, math.floor(CH / 2) - 16, 28, function() Page(-1) end, "secondary", 32)
    local nxt = U.Button(strip, ">", width - 28, math.floor(CH / 2) - 16, 28, function() Page(1) end, "secondary", 32)
    strip:EnableMouseWheel(true)
    strip:SetScript("OnMouseWheel", function(_, delta) Page(delta > 0 and -1 or 1) end)
    local function Slot(i) return 34 + (i - 1) * (CW + 10) end
    local function Special(slot, icon, label, click)
        local card = Card(strip, ctx, click)
        card:SetSize(CW, CH)
        card:SetPoint("TOPLEFT", Slot(slot), 0)
        local size = math.min(48, CH - 42)
        local art
        if icon == "share" then   -- the Design Studio's share glyph, as on the Sharing tab
            art = card:CreateTexture(nil, "ARTWORK")
            art:SetTexture(R.DesignTheme.Utility("share", "brass", 64))
            size = 30
        else
            art = card:CreateTexture(nil, "ARTWORK")
            R.Icons.Apply(art, icon, size)
        end
        art:SetSize(size, size)
        art:SetPoint("CENTER", 0, 12)
        card.label:SetText(label)
        card.label:SetPoint("BOTTOMRIGHT", -6, 8)
        return card
    end
    local saveCard = Special(SLOTS - 1, "settingsLayout", "Save current layout", function()
        Ask(mode == "layout" and "Name this layout" or "Name these features", "", "Save", Save)
    end)
    Special(SLOTS, "share", "Import a code", function() Ask("Paste a layout or preset code", "", "Import", Import) end)

    local assistant, repaint = Assistant(w, width, TOP, function(message) notice = message mode = "layout" Refresh() end, expand)

    function Refresh()
        if not Studio then return end
        for key, tab in pairs(tabs) do tab:SetSelected(mode == key) end
        local setup = mode == "setup"
        assistant:SetShown(setup) page:SetShown(not setup)
        local back = Studio.UndoLabel()
        undo:SetShown(back ~= nil)
        if back then undo:SetLabel("Undo \"" .. back:sub(1, 22) .. "\"") end
        if setup then repaint() return end
        saveCard.label:SetText(mode == "layout" and "Save current layout" or "Save current features")
        local entries = Entries()
        if chosen > #entries then chosen = 0 end
        local total, room = #entries + 1, SLOTS - 2
        first = math.max(0, math.min(first, math.floor((total - 1) / room) * room))
        for slot = 1, room do
            local i = first + slot
            local card = cards[slot]
            if i > total then
                if card then card:Hide() end
            else
                if not card then
                    card = SceneCard(strip, ctx, CW, function(self) chosen, notice = self.index, "" Refresh() end)
                    card:SetPoint("TOPLEFT", Slot(slot), 0)
                    cards[slot] = card
                end
                local e = entries[i - 1]
                card.index = i - 1
                card.label:SetText(e and e.entry.name or "Your screen now")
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
        prev:SetShown(total > room) nxt:SetShown(total > room)
        prev:SetEnabled(first > 0) nxt:SetEnabled(first + room < total)

        local entry, index = Chosen()
        title:SetText(entry and entry.name or "Your screen now")
        local draft, opts, lines = CurrentDraft(), {}, {}
        local says
        if mode == "layout" then
            if entry then
                lines, draft = Studio.LayoutChanges(entry)
                opts.against = draft.original
                if #lines == 0 then lines = { "Matches your screen now." } end
            end
            says = entry and "Applying changes: " .. table.concat(lines, "; ")
                or "Point at anything in the picture. Pick a saved layout to compare."
        elseif entry then
            local on, off = Studio.PresetChanges(entry)
            for _, key in ipairs(on) do lines[#lines + 1] = "turns on " .. SwitchName(key) end
            for _, key in ipairs(off) do lines[#lines + 1] = "turns off " .. SwitchName(key) end
            opts.show = Under(entry)
            if #lines == 0 then lines[1] = next(entry.switches) and "nothing, it matches what you have" or "nothing" end
            says = "Applying changes: " .. table.concat(lines, "; ")
        else
            says = "A preset turns features on or off. Pick one to see it on your screen."
        end
        shown, shownOpts, shownName = draft, opts, title:GetText()
        mini.Draw(draft, opts)

        -- only the actions that mean something, packed against the right edge
        local list = {}
        if entry then
            list = index and { apply, rename, copy, share, delete } or { apply, copy, share }
        end
        for _, b in ipairs({ apply, rename, copy, share, delete }) do b:Hide() end
        local x = width
        for i = #list, 1, -1 do
            x = x - list[i]:GetWidth()
            U.Place(list[i], page, x, INFO + 6)
            list[i]:Show()
            x = x - 8
        end
        title:SetWidth(x - 8)
        hint:SetWidth(x - 8)
        hint:SetText(notice ~= "" and notice or says)
    end
    w.hasWorkspace = true
    w.height = HEIGHT
    w:SetHeight(HEIGHT)
    w.refreshers[#w.refreshers + 1] = Refresh
    w:HookScript("OnShow", Refresh)
    Refresh()
end)

---------------------------------------------------------------------------
-- Interface ownership: what provides each module, one at a time beside a picture of each choice.
---------------------------------------------------------------------------
local ICONDIR = [[Interface\Icons\]]

local function Picture(parent, path, w, h, x, y)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(w, h)
    t:SetPoint("CENTER", parent, "CENTER", x, y)
    t:SetTexture(path)
    return t
end

local function GameIcon(parent, name, size, x, y)
    local t = Picture(parent, ICONDIR .. name, size, size, x, y)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return t
end

-- The module's picture in the table. A module without artwork of its own gets a small drawing.
local ART = { lootRolls = "lootRolls", friendLogin = "notificationFriend", arrival = "notificationArrival",
    worldMap = "explore" }
local function ModuleArt(parent, id)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(44, 36)
    if ART[id] then
        local t = f:CreateTexture(nil, "ARTWORK")
        R.Icons.Apply(t, ART[id], 36)
        t:SetSize(36, 36)
        t:SetPoint("CENTER")
    elseif id == "actionBars" then
        GameIcon(f, "Spell_Fire_FlameBolt", 20, -11, 0)
        GameIcon(f, "Spell_Frost_FrostBolt02", 20, 11, 0)
    elseif id == "unitFrames" then
        GameIcon(f, "INV_Misc_Head_Human_01", 20, -12, 0)
        Fill(f, 11, 4, 22, 9, 0.22, 0.55, 0.2, 1)
        Fill(f, 11, -6, 22, 7, 0.16, 0.34, 0.66, 1)
    else
        Fill(f, 0, 0, 42, 11, 0.04, 0.02, 0.02, 1, "BORDER")
        Fill(f, -5, 0, 30, 7, 0.66, 0.14, 0.12, 1)
    end
    return f
end

local function SceneArt(box, path, shade)
    local art = box:CreateTexture(nil, "BACKGROUND", nil, 1)
    art:SetAllPoints()
    art:SetTexture(R.PATH .. path)
    art:SetVertexColor(shade, shade, shade)
    return art
end

-- A part of a zone map, filling the box: the art sheet is wider than the map drawn on it.
local function MapArt(box, path, shade)
    SceneArt(box, path, shade):SetTexCoord(0, 0.73, 0.22, 0.69)
end

-- One picture per module and provider. TwichUI's come from the features' own card code; the game's are sketched from
-- the game's art, since its frames can't be borrowed.
local SCENE, MAP = [[media\adventure\scene-hyjal.tga]], [[media\adventure\cartography\hyjal-summit.tga]]
local PICTURES = {
    lootRolls = {
        twichui = function(box, width)
            local LC = R.LootCards
            if not LC then return end
            local holder = CreateFrame("Frame", nil, box)
            local card = LC.NewCard(holder, { preview = true })
            card:ClearAllPoints()
            card:SetPoint("CENTER")
            LC.Draw(card, LC.SampleView("manual"))
            holder:SetSize(card:GetWidth(), card:GetHeight())
            holder:SetScale(math.min(1, (width - 16) / math.max(1, card:GetWidth())))
            holder:SetPoint("CENTER")
            Deaden(holder)
        end,
        game = function(box, _, ctx)
            Fill(box, 0, 0, 264, 76, 0.02, 0.02, 0.02, 0.92, "BORDER")
            GameIcon(box, "INV_Chest_Cloth_17", 44, -102, 6)
            local name = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            name:SetPoint("CENTER", -4, 20)
            name:SetText("Verdant Scholar's Mantle")
            name:SetTextColor(0.12, 1, 0)
            for i, button in ipairs({ "Dice", "Coin", "Pass" }) do
                Picture(box, [[Interface\Buttons\UI-GroupLoot-]] .. button .. "-Up", 26, 26, -56 + i * 36, -8)
            end
            Fill(box, -14, -30, 200, 7, 0.75, 0.55, 0.1, 1)
        end,
    },
    friendLogin = {
        twichui = function(box, width)
            local sample = R.FriendLogin and R.FriendLogin.CreateSample and R.FriendLogin.CreateSample(box)
            if not sample then return end
            -- its words start at its left edge, however wide the card is
            sample:ClearAllPoints()
            sample:SetPoint("LEFT", box, "LEFT", 22, 0)
            sample:SetScale(math.min(1, width / 300))
        end,
        game = function(box, _, ctx)
            Fill(box, 0, 0, 240, 52, 0.02, 0.02, 0.03, 0.92, "BORDER")
            Picture(box, [[Interface\FriendsFrame\StatusIcon-Online]], 16, 16, -96, 8)
            local a = C.Text(ctx, box, "body", "A Friend", "titleText")
            a:SetPoint("LEFT", box, "CENTER", -82, 8)
            a:SetTextColor(0.51, 0.77, 1)
            local b = C.Text(ctx, box, "supporting", "has come online.", "titleText")
            b:SetPoint("LEFT", box, "CENTER", -82, -10)
        end,
    },
    arrival = {
        twichui = function(box, width)
            if R.Arrival and R.Arrival.CreateSample then
                R.Arrival.CreateSample(box):SetScale(math.min(1, width / 360))
            end
        end,
        game = function(box)
            local zone = box:CreateFontString(nil, "OVERLAY", "ZoneTextFont")
            zone:SetPoint("CENTER", 0, 12)
            zone:SetText("Sample Vale")
            zone:SetTextColor(1, 0.82, 0)
            local sub = box:CreateFontString(nil, "OVERLAY", "SubZoneTextFont")
            sub:SetPoint("CENTER", 0, -22)
            sub:SetText("Sample Crossing")
        end,
    },
    worldMap = {
        twichui = function(box)
            MapArt(box, MAP, 1)
            for _, mark in ipairs({ { -80, 30, "INV_Misc_Map_01" }, { 10, -20, "INV_Misc_Gem_Variety_01" },
                { 70, 38, "INV_Misc_Note_01" }, { 46, -44, "Ability_Hunter_Pet_Wolf" } }) do
                Fill(box, mark[1], mark[2], 20, 20, 0.02, 0.02, 0.02, 0.9, "BORDER")
                GameIcon(box, mark[3], 16, mark[1], mark[2])
            end
        end,
        game = function(box) MapArt(box, MAP, 0.62) end,
    },
}

S.Register("interfaceOwnership", function(w)
    local O, width, ctx = R.Ownership, w.width, w.ctx
    local Refresh
    local SIDE, PAGE, FOOT = 400, 726, 72
    local T, tall = width - SIDE - 12, PAGE - FOOT - 12
    local COL_PROVIDER, COL_STATUS = 290, 540
    local modules = {}
    for _, m in ipairs(O.Modules()) do if m.replaces then modules[#modules + 1] = m end end
    local selected, picked, last = modules[1], nil, nil
    local rows, others = {}, {}
    local LABEL = { twichui = "TwichUI", game = "Game's own" }
    -- the rows share the panel's height between them
    local count = math.max(1, #modules + #ELSEWHERE)
    local RH = math.floor((tall - 40 - 36 - 8 - count * 6) / count)

    local function Tip(owner, heading, text)
        owner:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(heading)
            GameTooltip:AddLine(text, 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end)
        owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end

    -- one change at a time, applied at once, with the way back kept for Undo
    local function Choose(m, value)
        if Combat() then Refresh() return end
        local before = m.get()
        selected, picked = m, nil
        if value ~= before then
            local ok, why = m.set(value)
            if ok then last = { module = m, value = before }
            else R.Print(Why(why)) end
        end
        Refresh()
    end

    local list = U.Panel(w, 0, 0, T, tall)
    U.Text(list, "Module", "muted", 76, 12, 200)
    U.Text(list, "Active provider", "muted", COL_PROVIDER, 12, 180)
    U.Text(list, "Status", "muted", COL_STATUS, 12, 160)
    local y = 40
    local function Columns(row, id, name)
        ModuleArt(row, id):SetPoint("LEFT", 14, 0)
        local top = RH / 2 - 9
        U.Text(row, name, "body", 70, top, COL_PROVIDER - 86)
        local state = U.Text(row, "", "body", COL_STATUS + 16, top, T - COL_STATUS - 60)
        local icon = C.StatusIcon(ctx, row, "unknown", 16)
        icon:SetPoint("TOPLEFT", COL_STATUS - 8, -top)
        return state, icon
    end
    for _, m in ipairs(modules) do
        local row = U.Card(list, 8, y, T - 16, RH, function() selected, picked = m, nil Refresh() end)
        local state, icon = Columns(row, m.id, m.name)
        local drop = C.Dropdown(ctx, row, 190, { { label = LABEL.twichui, value = "twichui" },
            { label = LABEL.game, value = "game" } }, m.get(), function(value) Choose(m, value) end)
        drop:SetPoint("LEFT", row, "LEFT", COL_PROVIDER - 8, 0)
        rows[#rows + 1] = { row = row, module = m, drop = drop, state = state, icon = icon }
        y = y + RH + 6
    end
    local head = CreateFrame("Frame", nil, list)
    U.Place(head, list, 8, y + 6, T - 16, 24)
    head:EnableMouse(true)
    U.Text(head, "Not provided by TwichUI yet (read-only)", "muted", 8, 4, T - 32)
    Tip(head, "Read-only", "TwichUI does not replace these. It shows the addons it knows about; another one may be providing them.")
    y = y + 36
    for _, entry in ipairs(ELSEWHERE) do
        local row = U.Card(list, 8, y, T - 16, RH)
        local state, icon = Columns(row, entry.id, entry.name)
        local provider = U.Text(row, "", "body", COL_PROVIDER, RH / 2 - 9, COL_STATUS - COL_PROVIDER - 16)
        row:SetAlpha(0.6)
        Tip(row, entry.name, "Read-only: TwichUI does not replace this yet.")
        others[#others + 1] = { entry = entry, provider = provider, state = state, icon = icon }
        y = y + RH + 6
    end

    local side = U.Panel(w, T + 12, 0, SIDE, tall)
    local title = U.Text(side, "", "heading", 16, 14, SIDE - 32)
    local sub = U.Text(side, "", "muted", 16, 44, SIDE - 32)
    local choices = {}
    for i, choice in ipairs({ { "twichui", "emblem" }, { "game", "workspaceSystem" } }) do
        local value = choice[1]
        local card = U.Card(side, 16, 92 + (i - 1) * 62, SIDE - 32, 54, function() picked = value Refresh() end)
        local art = card:CreateTexture(nil, "ARTWORK")
        R.Icons.Apply(art, choice[2], 32)
        art:SetSize(32, 32)
        art:SetPoint("LEFT", 14, 0)
        local label = C.Text(ctx, card, "body", LABEL[value], "titleText")
        label:SetPoint("LEFT", 58, 0)
        -- picked: the Design Studio's box and checkmark at the right (it has no radio mark)
        local box = C.Art(ctx, card, "Controls/checkbox", "OVERLAY", 1)
        box:SetSize(22, 22)
        box:SetPoint("RIGHT", -14, 0)
        card.mark:ClearAllPoints()
        card.mark:SetPoint("CENTER", box)
        card.mark:SetSize(18, 18)
        choices[value] = card
    end
    U.Text(side, "Preview", "muted", 16, 222, SIDE - 32)
    local BW, BH = SIDE - 32, tall - 244 - 84
    local boxes = {}
    local function Box(m, value)
        local key = m.id .. value
        if boxes[key] then return boxes[key] end
        local box = CreateFrame("Frame", nil, side)
        box:SetSize(BW, BH)
        box:SetPoint("TOPLEFT", 16, -244)
        if box.SetClipsChildren then box:SetClipsChildren(true) end
        -- every preview sits on the same scenery inside the Design Studio's frame
        SceneArt(box, SCENE, 0.5)
        local lip = CreateFrame("Frame", nil, box)
        lip:SetAllPoints()
        lip:SetFrameLevel(box:GetFrameLevel() + 30)
        C.Border(ctx, lip)
        local draw = PICTURES[m.id] and PICTURES[m.id][value]
        if draw then
            local ok, err = pcall(draw, box, BW, ctx)
            if not ok then R.Fault("ownership preview " .. key, err) end
        end
        boxes[key] = box
        U.Settle(box)
        return box
    end
    -- confirms a choice made on the right; with nothing to confirm, takes back the last change
    local confirm = U.Button(side, "Confirm", 16, tall - 74, SIDE - 32, function()
        if not selected or Combat() then return end
        if picked and picked ~= selected.get() then Choose(selected, picked)
        elseif last and last.module == selected then
            Choose(last.module, last.value)
            last = nil
            Refresh()
        end
    end, "primary", 34)
    local hint = U.Text(side, "", "muted", 16, tall - 30, SIDE - 32)

    local master = U.Panel(w, 0, tall + 12, width, FOOT)
    local switch = C.Check(ctx, master, "", O.Suspended(), function()
        local ok, why
        if O.Suspended() then ok, why = O.Resume() else ok, why = O.Suspend() end
        picked, last = nil, nil
        Refresh()
        if not ok and why then R.Print(Why(why)) end
    end, true, { compact = true, width = 52, height = 26, externalState = true })
    switch:SetPoint("LEFT", 18, 0)
    U.Text(master, "Suspend UI replacement", "heading", 86, 12, width - 450)
    U.Text(master, "Stops TwichUI replacing the game's windows until you turn this off. Your other features stay.",
        "muted", 86, 42, width - 450)
    local alert = C.StatusIcon(ctx, master, "warning", 24)
    alert:SetPoint("LEFT", width - 340, 0)
    U.Text(master, "May change how some parts of the screen look.", "muted", width - 308, FOOT / 2 - 9, 292)

    function Refresh()
        for _, r in ipairs(rows) do
            local m = r.module
            local waits = R.Switches.IsPending(m.switch)
            r.row:SetSelected(m == selected)
            r.drop:SetValue(m.get())
            r.state:SetText(waits and "Reload required" or "Active")
            r.state:SetTextColor(ctx:Color(waits and "warning" or "success"))
            r.icon:SetStatus(waits and "warning" or "success")
        end
        for _, r in ipairs(others) do
            local who = Elsewhere(r.entry)
            r.provider:SetText(who == "Game" and "Game's own" or who)
            r.state:SetText("Read-only")
            r.icon:Hide()
        end
        if selected then
            local current = selected.get()
            local shown = picked or current
            title:SetText("Choose " .. selected.name:lower())
            sub:SetText(selected.note or "")
            for value, card in pairs(choices) do card:SetSelected(value == shown) end
            for _, box in pairs(boxes) do box:Hide() end
            Box(selected, shown):Show()
            local undo = shown == current and last and last.module == selected
            confirm:SetLabel(undo and "Undo" or "Confirm")
            confirm:SetEnabled(shown ~= current or undo and true or false)
            hint:SetText(shown ~= current and "Nothing changes until you confirm."
                or undo and "Changed. Undo takes it back." or "")
        end
        switch:SetValue(O.Suspended())
    end

    w.hasWorkspace = true
    w.height = PAGE
    w:SetHeight(w.height)
    w.refreshers[#w.refreshers + 1] = Refresh
    w:HookScript("OnShow", Refresh)
    Refresh()
    U.Settle(w)
end)
