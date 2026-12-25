-- Settings Center: Layout Studio (saved layouts, feature presets) and Interface ownership. All reading and writing is
-- done by unlock/Studio.lua and unlock/Ownership.lua; these are only their pages.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components

local function Combat()
    if InCombatLockdown and InCombatLockdown() then R.Print("That has to wait until you're out of combat.") return true end
end
local WHY = { combat = "Wait until you're out of combat.", editing = "Leave Unlock Mode first.", full = "You have 20 already; delete one first.",
    profile = "The profile changed. Nothing was saved.", failed = "Something couldn't be saved." }
local function Why(code) return WHY[code] or "That couldn't be done." end

local function SwitchName(key)
    if key == "foodDrink" then return "Food & Drink" end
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
    { id = "unitFrames", name = "Unit frames", addons = { { "ElvUI", "ElvUI" }, { "EllesmereUIUnitFrames", "EllesmereUI" },
        { "ShadowedUnitFrames", "Shadowed Unit Frames" } } },
    { id = "nameplates", name = "Nameplates", addons = { { "ElvUI", "ElvUI" }, { "EllesmereUINameplates", "EllesmereUI" },
        { "Plater", "Plater" }, { "Kui_Nameplates", "KuiNameplates" } } },
}
-- Action bars while they aren't TwichUI's.
local ACTION_BARS = { addons = { { "ElvUI", "ElvUI" }, { "EllesmereUIActionBars", "EllesmereUI" },
    { "Bartender4", "Bartender4" }, { "Dominos", "Dominos" } } }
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
        Area(x, y, w, h, name, ELSEWHERE[1])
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
    Area(0, -sh / 2 + 75, 12 * 46 + 8, 92, "Action bars", ACTION_BARS)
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
local function Scene(parent, ctx, plain, sw, sh)
    if not sw then sw, sh = ScreenSize() end
    local frame = CreateFrame("Frame", nil, parent)
    if frame.SetClipsChildren then frame:SetClipsChildren(true) end
    local rim = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    rim:SetAllPoints()
    rim:SetColorTexture(0, 0, 0, 1)
    local art = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
    art:SetPoint("TOPLEFT", 1, -1)
    art:SetPoint("BOTTOMRIGHT", -1, 1)
    art:SetTexture(R.PATH .. [[media\adventure\scene-hyjal]])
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
            -- a card that only passes through (a level-up, an error) is not part of the standing screen
            local v = not spec.passing and draft.values[spec.id]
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

local FINISHES = { { "charcoal_panel", "Charcoal", "A cool dark grey. The original." },
    { "charcoal_leather", "Leather", "The darkest, close to black." }, { "worked_iron", "Worked Iron", "A neutral grey, between the others." },
    { "warm_charcoal_bronze", "Warm Bronze", "Brown-tinted, and the lightest." } }
-- the layouts that ship with TwichUI, then the player's own
local function AllLayouts()
    local out = {}
    for _, p in ipairs(R.ShippedLayouts or {}) do
        local copy = R.Unlock.Copy(p)
        copy.bundled = true
        out[#out + 1] = copy
    end
    for _, p in ipairs(R.LayoutStudio.List("layout")) do out[#out + 1] = p end
    return out
end

-- the features' own card art, one for each shipped preset in turn
local PRESET_ART = { "markers", "navigation", "workshop" }

-- what a preset turns on, in words
local function Includes(preset)
    local names = {}
    for key, on in pairs(preset.switches) do if on then names[#names + 1] = SwitchName(key) end end
    table.sort(names)
    if #names == 0 then return "Turns features off." end
    local more = #names - 2
    if more > 0 then
        for i = #names, 3, -1 do names[i] = nil end
        return table.concat(names, ", ") .. " and " .. more .. " more"
    end
    return table.concat(names, ", ")
end

-- the release flow (LayoutRelease.lua) draws with the same pictures
S.LayoutPictures = { Scene = Scene, Stage = Stage, SceneCard = SceneCard, Deaden = Deaden, SwitchName = SwitchName }

---------------------------------------------------------------------------
-- The setup assistant: the screen the choices would give, large, then one step's choices at a time under it. Each step
-- is optional and shows what is picked; nothing changes until Apply setup.
---------------------------------------------------------------------------
local function Assistant(w, width, top, height, done, expand)
    local Studio, ctx = R.LayoutStudio, w.ctx
    local sw, sh = ScreenSize()
    local pick, step, first = {}, 1, 0
    local root = CreateFrame("Frame", nil, w)
    U.Place(root, w, 0, top, width, height - top)
    local SLOTS, CARD = 4, 96
    local CW = math.floor((width - 2 * 34 - (SLOTS - 1) * 10) / SLOTS)
    local PH = math.min(height - top - 14 - 56 - 44 - CARD, math.floor((width - 68) * sh / sw))
    local PW = math.floor(PH * sw / sh)
    local X0 = math.floor((width - math.max(PW, width - 68)) / 2)
    local COL = width - 2 * X0
    local INFO = PH + 14
    local STEPS, STRIP = INFO + 56, INFO + 100
    local stage = CreateFrame("Frame", nil, root)
    U.Place(stage, root, math.floor((width - PW) / 2), 0, PW, PH)
    local mini = Scene(stage, ctx)
    mini.Size(PW)
    mini.frame:SetPoint("CENTER")
    local shown, shownOpts
    Stage(ctx, mini, function() expand(shown, shownOpts, "Live preview") end)
    local heading = U.Text(root, "Live preview", "heading", X0, INFO, COL - 360)
    local changes = U.Text(root, "", "muted", X0, INFO + 24, COL - 360)
    changes:SetMaxLines(2)
    local clear, apply, Refresh

    local tabs = {}
    local TW = math.floor((COL - 2 * 8) / 3)
    for i = 1, 3 do
        tabs[i] = U.Button(root, "", X0 + (i - 1) * (TW + 8), STEPS, TW, function() step, first = i, 0 Refresh() end, "secondary", 34)
    end

    local strip = CreateFrame("Frame", nil, root)
    U.Place(strip, root, 0, STRIP, width, CARD)
    local function Page(by) first = first + by * SLOTS Refresh() end
    local prev = U.Button(strip, "<", 0, math.floor(CARD / 2) - 16, 28, function() Page(-1) end, "secondary", 32)
    local nxt = U.Button(strip, ">", width - 28, math.floor(CARD / 2) - 16, 28, function() Page(1) end, "secondary", 32)
    strip:EnableMouseWheel(true)
    strip:SetScript("OnMouseWheel", function(_, delta) Page(delta > 0 and -1 or 1) end)

    -- one card shape for all three steps: a picture, a name and what it does
    local PW2, PH2 = 84, 56
    local cards = {}
    local function Choice(slot)
        if cards[slot] then return cards[slot] end
        local card = U.Card(strip, 34 + (slot - 1) * (CW + 10), 0, CW, CARD, function(self)
            pick[step] = self.value or nil
            Refresh()
        end)
        card.art = card:CreateTexture(nil, "ARTWORK")
        card.art:SetPoint("LEFT", 10, 0)
        card.scene = Scene(card, ctx, true)
        card.scene.Size(PW2)
        card.scene.frame:SetPoint("LEFT", 10, 0)
        card.scene.frame:SetFrameLevel(card:GetFrameLevel() + 1)
        card.name = C.Text(ctx, card, "body", "", "titleText")
        card.name:SetPoint("TOPLEFT", PW2 + 20, -12)
        card.name:SetWidth(CW - PW2 - 26)
        card.name:SetJustifyH("LEFT")
        card.name:SetWordWrap(false)
        card.detail = C.Text(ctx, card, "supporting", "", "supportText")
        card.detail:SetPoint("TOPLEFT", PW2 + 20, -34)
        card.detail:SetWidth(CW - PW2 - 30)
        card.detail:SetJustifyH("LEFT")
        card.detail:SetJustifyV("TOP")
        card.detail:SetMaxLines(3)
        card:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.name:GetText())
            GameTooltip:AddLine(self.tip, 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end)
        card:HookScript("OnLeave", function() GameTooltip:Hide() end)
        cards[slot] = card
        return card
    end

    local function Choices()
        local out = {}
        if step == 1 then
            out[1] = { name = "Keep mine", detail = "Your features stay as they are.", art = "profiles" }
            local bundled = 0
            local function Add(p)
                local art = "reminders"
                if p.bundled then bundled = bundled + 1 art = PRESET_ART[(bundled - 1) % #PRESET_ART + 1] end
                out[#out + 1] = { value = p, name = p.name, detail = Includes(p), tip = p.hint, art = art }
            end
            for _, p in ipairs(Studio.BundledPresets()) do Add(p) end
            for _, p in ipairs(Studio.List("preset")) do Add(p) end
        elseif step == 2 then
            out[1] = { name = "Keep mine", detail = "Everything stays where it is.", layout = false }
            for _, p in ipairs(AllLayouts()) do
                local moved = #(Studio.LayoutChanges(p))
                out[#out + 1] = { value = p, name = p.name, layout = p, tip = p.hint,
                    detail = moved == 0 and "Matches your screen now." or moved == 1 and "Moves 1 element." or ("Moves %d elements."):format(moved) }
            end
            if #out == 1 then out[1].detail = "Save a layout on the Layouts tab to choose it here." end
        else
            for _, f in ipairs(FINISHES) do out[#out + 1] = { value = f[1], name = f[2], detail = f[3], material = f[1] } end
        end
        return out
    end

    local function Lines()
        local lines = {}
        if pick[1] then
            local on, off = Studio.PresetChanges(pick[1])
            for _, key in ipairs(on) do lines[#lines + 1] = "turns on " .. SwitchName(key) end
            for _, key in ipairs(off) do lines[#lines + 1] = "turns off " .. SwitchName(key) end
        end
        if pick[2] then
            for _, line in ipairs((Studio.LayoutChanges(pick[2]))) do lines[#lines + 1] = line end
        end
        if pick[3] then
            for _, f in ipairs(FINISHES) do if f[1] == pick[3] then lines[#lines + 1] = "window finish: " .. f[2] end end
        end
        if #lines == 0 then return "Choose below. Nothing changes until you press Apply setup, and you can undo it." end
        return "Applying changes: " .. table.concat(lines, "; ")
    end

    function Refresh()
        local current = R.DesignAppearance and (R.DesignAppearance.Get("material.window"):gsub("^Materials/", ""))
        local finish
        for _, f in ipairs(FINISHES) do if f[1] == (pick[3] or current) then finish = f[2] end end
        local picked = { pick[1] and pick[1].name or "Keep mine", pick[2] and pick[2].name or "Keep mine", finish or "Keep mine" }
        for i, title in ipairs({ "1  Features", "2  Layout", "3  Window finish" }) do
            tabs[i]:SetLabel(title .. ":  " .. picked[i])
            tabs[i]:SetSelected(step == i)
        end

        local list = Choices()
        first = math.max(0, math.min(first, math.floor((#list - 1) / SLOTS) * SLOTS))
        for slot = 1, SLOTS do
            local c = list[first + slot]
            if not c then
                if cards[slot] then cards[slot]:Hide() end
            else
                local card = Choice(slot)
                card:Show()
                card.value = c.value
                card.name:SetText(c.name)
                card.detail:SetText(c.detail)
                card.tip = c.tip or c.detail
                card.scene.frame:SetShown(c.layout ~= nil)
                card.art:SetShown(c.layout == nil)
                if c.layout ~= nil then
                    local draft, marked
                    if c.layout then local _, d = Studio.LayoutChanges(c.layout) draft, marked = d, { against = d.original }
                    else draft = CurrentDraft() end
                    card.scene.Draw(draft, marked)
                    Deaden(card.scene.frame)
                elseif c.material then
                    -- the materials are all close to black: brightened here so they can be told apart
                    card.art:SetSize(PW2, PH2)
                    card.art:SetTexture(R.DesignTheme.Asset("Materials/" .. c.material))
                    card.art:SetVertexColor(2.6, 2.6, 2.6)
                else
                    card.art:SetSize(PW2, PW2 / 2)
                    card.art:SetTexture(R.DesignTheme.Root .. "Cards\\" .. c.art)
                    card.art:SetVertexColor(1, 1, 1)
                end
                if step == 3 then card:SetSelected((pick[3] or current) == c.value)
                else card:SetSelected(pick[step] == nil and c.value == nil
                    or pick[step] ~= nil and c.value ~= nil and (c.value == pick[step] or step == 1 and c.value.name == pick[step].name
                        or c.value.id ~= nil and c.value.id == pick[step].id)) end
            end
        end
        prev:SetShown(#list > SLOTS) nxt:SetShown(#list > SLOTS)
        prev:SetEnabled(first > 0) nxt:SetEnabled(first + SLOTS < #list)

        changes:SetText(Lines())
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
    end

    apply = U.Button(root, "Apply setup", X0 + COL - 200, INFO + 6, 200, function()
        if Combat() then return end
        U.Arm(apply, "setup", "Apply setup", "Apply now", function() heading:SetText("Press again to apply. You can undo it.") end, function()
            local ok, why = Studio.ApplySetup(pick[1], pick[2], pick[3])
            local message = ok and "Applied. Use Undo to put things back." or Why(why)
            if ok then pick = {} end
            heading:SetText("Live preview")
            done(message)
        end)
    end, "primary", 34)
    clear = U.Button(root, "Start over", X0 + COL - 200 - 128, INFO + 6, 120, function() pick = {} Refresh() end, "secondary", 34)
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
        tabs[key] = U.Button(w, label, x, 0, 124, function() mode, chosen, notice = key, 0, "" Refresh() end, "secondary", 34)
    end
    Tab("layout", "Layouts", 0)
    Tab("preset", "Presets", 130)
    Tab("setup", "Guided setup", 260)
    Tab("release", "Release", 390)   -- only with /tui layout author
    U.Button(w, "Open Unlock Mode", width - 220, 0, 220, function() if not Combat() then R.Unlock.Open() end end, "primary", 34)
    local undo = U.Button(w, "Undo", width - 220 - 268, 0, 260, function()
        local ok, why = Studio.Undo()
        notice = ok and "Put back." or Why(why)
        Refresh()
    end, "secondary", 34)

    -- The page is one height, whatever the screen: the window is scaled as a whole. The picture takes what the
    -- row of cards and the actions under it leave.
    local TOP, HEIGHT, SLOTS = 46, 726, 5
    -- the picture, what is picked and the cards share one column; the paging arrows sit just outside it
    local COL, CW, CH = width - 68, 0, 0
    for _ = 1, 3 do
        CW = math.floor((COL - (SLOTS - 1) * 10) / SLOTS)
        CH = math.floor((CW - 8) * sh / sw) + 36
        COL = math.min(width - 68, math.floor((HEIGHT - TOP - 76 - CH) * sw / sh))
    end
    CW = math.floor((COL - (SLOTS - 1) * 10) / SLOTS)
    CH = math.floor((CW - 8) * sh / sw) + 36
    local X0 = math.floor((width - COL) / 2)
    local PW, PH = COL, math.floor(COL * sh / sw)
    local INFO, STRIP = TOP + PH + 14, TOP + PH + 76

    local page = CreateFrame("Frame", nil, w)
    U.Place(page, w, 0, 0, width, HEIGHT)
    local stage = CreateFrame("Frame", nil, page)   -- no panel behind it: the picture has its own frame
    U.Place(stage, page, X0, TOP, PW, PH)
    local mini = Scene(stage, ctx)
    mini.Size(PW)
    mini.frame:SetPoint("CENTER")
    local expand = Expander(w)
    local shown, shownOpts, shownName
    Stage(ctx, mini, function() expand(shown, shownOpts, shownName) end)
    local title = U.Text(page, "", "heading", X0, INFO, 440)
    title:SetWordWrap(false)
    local hint = U.Text(page, "", "muted", X0, INFO + 24, 440)
    hint:SetMaxLines(2)

    -- one small box for the one thing that needs typing: a name
    local ask = C.Floating(ctx, page)
    ask:SetSize(600, 112)
    ask:SetPoint("BOTTOM", page, "TOPLEFT", width / 2, -(STRIP - 6))
    ask:SetFrameStrata("FULLSCREEN_DIALOG")
    ask:EnableMouse(true)
    ask:Hide()
    local askTitle = U.Text(ask, "", "body", 18, 14, 560)
    local field = C.Input(ctx, ask, 564, "", function() end)
    field:SetMaxLetters(48)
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
            entry, why = Studio.Keep("preset", { name = text ~= "" and text or "My features", switches = switches })
        end
        notice = entry and ("Saved \"" .. entry.name .. "\".") or Why(why)
        chosen = 0
        ask:Hide()
        Refresh()
    end
    -- your screen as it is, then the saved ones
    local function Entries()
        local out = {}
        if mode == "preset" then
            for _, p in ipairs(Studio.BundledPresets()) do out[#out + 1] = { entry = p } end
        else
            for _, p in ipairs(AllLayouts()) do
                if p.bundled then out[#out + 1] = { entry = p } end
            end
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
            local good, why
            if mode == "preset" then good, why = Studio.ApplyPreset(entry)
            elseif entry.switches then good, why = Studio.ApplySetup(nil, entry, nil, entry.name)
            else good, why = Studio.ApplyLayout(entry) end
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
    share = Action("Share", "secondary", function()
        local entry = Chosen()
        if not entry then return end
        S.ShareDialog(mode == "layout" and { feature = "unlockLayouts", layout = entry.name }
            or { feature = "unlockPresets", saved = entry.name })
    end)
    delete = Action("Delete", "destructive", function()
        local entry, index = Chosen()
        if not index then return end
        U.Arm(delete, entry, "Delete", "Delete now", function() notice = "Press again to delete it." Refresh() end, function()
            Studio.Delete(mode, index) chosen, notice = 0, "Deleted." Refresh()
        end)
    end)

    -- the row of cards: what there is to pick from pages by the arrows; saving follows the last one
    local first = 0
    local strip = CreateFrame("Frame", nil, page)
    U.Place(strip, page, 0, STRIP, width, CH)
    local cards = {}
    local function Page(step) first = first + step * (SLOTS - 1) Refresh() end
    local prev = U.Button(strip, "<", X0 - 34, math.floor(CH / 2) - 16, 28, function() Page(-1) end, "secondary", 32)
    local nxt = U.Button(strip, ">", X0 + COL + 6, math.floor(CH / 2) - 16, 28, function() Page(1) end, "secondary", 32)
    strip:EnableMouseWheel(true)
    strip:SetScript("OnMouseWheel", function(_, delta) Page(delta > 0 and -1 or 1) end)
    local function Slot(i) return X0 + (i - 1) * (CW + 10) end
    local function Special(slot, icon, label, click)
        local card = Card(strip, ctx, click)
        card:SetSize(CW, CH)
        card:SetPoint("TOPLEFT", Slot(slot), 0)
        local size = math.min(48, CH - 42)
        local art = card:CreateTexture(nil, "ARTWORK")
        R.Icons.Apply(art, icon, size)
        art:SetSize(size, size)
        art:SetPoint("CENTER", 0, 12)
        card.label:SetText(label)
        card.label:SetPoint("BOTTOMRIGHT", -6, 8)
        return card
    end
    local saveCard = Special(SLOTS, "settingsLayout", "Save current layout", function()
        Ask(mode == "layout" and "Name this layout" or "Name these features", "", "Save", Save)
    end)
    local assistant, repaint = Assistant(w, width, TOP, HEIGHT, function(message) notice = message mode = "layout" Refresh() end, expand)
    local release, repaintRelease   -- built only for the person who releases layouts

    function Refresh()
        if not Studio then return end
        if Studio.openMode then mode, chosen, notice, Studio.openMode = Studio.openMode, 0, "", nil end
        local author = R.LayoutRelease and R.LayoutRelease.Author() or false
        if mode == "release" and not author then mode = "layout" end
        tabs.release:SetShown(author)
        for key, tab in pairs(tabs) do tab:SetSelected(mode == key) end
        local setup, releasing = mode == "setup", mode == "release"
        assistant:SetShown(setup) page:SetShown(not setup and not releasing)
        if releasing and not release then release, repaintRelease = S.LayoutRelease(w, width, TOP, HEIGHT) end
        if release then release:SetShown(releasing) end
        local back = Studio.UndoLabel()
        undo:SetShown(back ~= nil)
        if back then undo:SetLabel("Undo \"" .. back:sub(1, 22) .. "\"") end
        if setup then repaint() return end
        if releasing then repaintRelease() return end
        saveCard.label:SetText(mode == "layout" and "Save current layout" or "Save current features")
        local entries = Entries()
        if chosen > #entries then chosen = 0 end
        local total, room = #entries + 1, SLOTS - 1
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
        saveCard:ClearAllPoints()
        saveCard:SetPoint("TOPLEFT", Slot(math.min(room, total - first) + 1), 0)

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
            local names = {}
            for i = 1, math.min(3, #lines) do names[i] = lines[i]:match("^(.-):") end
            says = entry and (#names == 0 and lines[1] or "Apply moves " .. table.concat(names, ", ")
                .. (#lines > 3 and (" and %d more"):format(#lines - 3) or "") .. ".")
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
            list = index and { apply, rename, copy, delete } or { apply, copy }
            if index then table.insert(list, 4, share) end   -- the shipped presets are everyone's already
        end
        for _, b in ipairs({ apply, rename, copy, share, delete }) do b:Hide() end
        local x = X0 + COL
        for i = #list, 1, -1 do
            x = x - list[i]:GetWidth()
            U.Place(list[i], page, x, INFO + 6)
            list[i]:Show()
            x = x - 8
        end
        title:SetWidth(x - X0 - 8)
        hint:SetWidth(x - X0 - 8)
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
local SCENE, MAP = [[media\adventure\scene-hyjal]], [[media\adventure\cartography\hyjal-summit.blp]]
local PICTURES = {
    actionBars = {
        twichui = function(box, width)
            if not R.ActionBarLook then return end
            local holder = CreateFrame("Frame", nil, box)
            local v = { size = 40, spacing = 4, buttons = 12, perLine = 6, empties = true }
            holder:SetSize(R.ActionBarLook.Sample(holder, "bar1"):Update(v))
            holder:SetScale(math.min(1, (width - 16) / holder:GetWidth()))
            holder:SetPoint("CENTER")
        end,
        game = function(box)
            for i, icon in ipairs({ "Spell_Holy_FlashHeal", "Spell_Holy_Renew", "Spell_Holy_PowerWordShield",
                "Spell_Fire_FlameBolt", "Spell_Frost_FrostBolt02", "Ability_Rogue_Sprint" }) do
                Picture(box, [[Interface\Buttons\UI-Quickslot2]], 66, 66, (i - 3.5) * 44, 0)
                GameIcon(box, icon, 36, (i - 3.5) * 44, 0)
            end
        end,
    },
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
    -- what choosing "game" leaves in place, where another addon would step in
    local function GameLabel(m) return m.gameLabel and m.gameLabel() or LABEL.game end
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
            if ok and m.get() == value then last = { module = m, value = before }
            elseif not ok then R.Print(Why(why)) end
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
            { label = GameLabel(m), value = "game" } }, m.get(), function(value) Choose(m, value) end)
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
        card.label = label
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
            choices.game.label:SetText(GameLabel(selected))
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
