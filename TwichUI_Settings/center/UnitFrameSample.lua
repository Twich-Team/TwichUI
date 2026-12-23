-- A representative unit frame for the portrait previews: a square portrait beside health and power bars with the
-- size of EllesmereUI's default frame. It is a private drawing: no unit frame is read, moved or created.
local R = TwichUI
local S = R.SettingsCenter
local U = S.Components

local FLAT = [[Interface\Buttons\WHITE8X8]]   -- tinted: a colour texture comes out lighter in the client
local WIDTH, HEIGHT = 181, 52   -- TargetArt.FALLBACK_FRAME_HEIGHT and its frame's width
U.UNIT_PORTRAIT = HEIGHT

-- The enemies the target samples show, with their creature displays (adventure/data/EncounterPortraits.lua).
U.SAMPLE_ENEMIES = {
    boss = { name = "Archmage Arugal", level = "??", display = 2353, icon = [[Interface\Icons\Spell_Shadow_Charm]] },
    elite = { name = "Hamhock", level = "28+", display = 3250, icon = [[Interface\Icons\INV_Misc_Head_Orc_01]] },
    rare = { name = "Fenrus the Devourer", level = "25", display = 2352, icon = [[Interface\Icons\Ability_Hunter_Pet_Wolf]] },
}

-- A portrait texture from the game's circle: the square inside it, so a square frame has no empty corners.
local function Square(texture) texture:SetTexCoord(.146, .854, .146, .854) end

function U.PlayerPortraitTexture(texture)
    SetPortraitTexture(texture, "player")
    Square(texture)
end

function U.EnemyPortraitTexture(texture, kind)
    local enemy = U.SAMPLE_ENEMIES[kind] or U.SAMPLE_ENEMIES.boss
    local set = SetPortraitTextureFromCreatureDisplayID
    local ok = set and pcall(set, texture, enemy.display)
    if ok then Square(texture) else texture:SetTexture(enemy.icon); texture:SetTexCoord(.08, .92, .08, .92) end
end

-- The painted part of each portrait decoration, as fractions of its texture: left, top, right, bottom. Thumbnails
-- and samples are centred on what can be seen, not on the canvas the art was painted on.
local INK = {
    ["class/DRUID"] = { 18, 77, 502, 447 }, ["class/HUNTER"] = { 4, 56, 508, 454 }, ["class/MAGE"] = { 43, 57, 504, 459 },
    ["class/PALADIN"] = { 17, 66, 499, 451 }, ["class/PRIEST"] = { 12, 53, 503, 458 }, ["class/ROGUE"] = { 32, 38, 495, 454 },
    ["class/SHAMAN"] = { 24, 29, 500, 485 }, ["class/WARLOCK"] = { 27, 65, 502, 459 }, ["class/WARRIOR"] = { 9, 64, 508, 450 },
    ["slim/DRUID"] = { 62, 110, 457, 412 }, ["slim/HUNTER"] = { 82, 63, 424, 410 }, ["slim/MAGE"] = { 82, 93, 458, 421 },
    ["slim/PALADIN"] = { 60, 102, 446, 384 }, ["slim/PRIEST"] = { 68, 97, 434, 378 }, ["slim/ROGUE"] = { 70, 79, 435, 414 },
    ["slim/SHAMAN"] = { 58, 88, 445, 423 }, ["slim/WARLOCK"] = { 69, 100, 457, 422 }, ["slim/WARRIOR"] = { 90, 100, 421, 391 },
    ["modern/boss"] = { 6, 55, 507, 429 }, ["modern/elite"] = { 6, 40, 509, 430 }, ["modern/rare"] = { 6, 54, 507, 429 },
}
--- The visible box of a decoration drawn w by h, as left, right, bottom, top from the texture's centre.
function U.PortraitArtBox(key, w, h)
    local b = INK[key]
    if not b then return -w / 2, w / 2, -h / 2, h / 2 end
    return (b[1] / 512 - .5) * w, (b[3] / 512 - .5) * w, (.5 - b[4] / 512) * h, (.5 - b[2] / 512) * h
end
--- Places a sample and its decoration so that what is seen (the frame and the art together) is centred in `parent`,
--- as large as fits up to `most`. ax, ay are the art's centre from the frame's centre; `top` and `foot` are kept free.
function U.FitPortraitSample(sample, parent, width, height, most, top, foot, ax, ay, l, r, b, t)
    local left, right = math.min(-WIDTH / 2, ax + l), math.max(WIDTH / 2, ax + r)
    local bottom, up = math.min(-HEIGHT / 2, ay + b), math.max(HEIGHT / 2, ay + t)
    local scale = math.max(.5, math.min(most, (width - 24) / (right - left), (height - top - foot) / (up - bottom)))
    sample:SetScale(scale)
    sample:ClearAllPoints()
    sample:SetPoint("CENTER", parent, "CENTER", -(left + right) / 2, (foot - top) / 2 / scale - (bottom + up) / 2)
end

--- side: which end the portrait sits on ("LEFT" for the player, "RIGHT" for the target). Returns the frame;
--- .portrait is the square, .name and .level the words, .health and .power the bars.
function U.UnitFrameSample(parent, side)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(WIDTH, HEIGHT)
    local right = side == "RIGHT"
    local back = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    back:SetAllPoints(); back:SetColorTexture(.04, .04, .05, .95)
    frame.portrait = frame:CreateTexture(nil, "ARTWORK")
    frame.portrait:SetSize(HEIGHT, HEIGHT)
    frame.portrait:SetPoint(side, frame, side)
    local barW = WIDTH - HEIGHT - 2
    local function Bar(y, h)
        local bar = frame:CreateTexture(nil, "ARTWORK")
        bar:SetTexture(FLAT); bar:SetSize(barW, h)
        bar:SetPoint("TOPLEFT", frame, "TOPLEFT", right and 1 or HEIGHT + 1, -y)
        -- a flat fill with a lit top edge and a shaded foot: a stretched bar texture shows its pixels at this size
        for _, edge in ipairs({ { "TOP", 1, 1, .16 }, { "BOTTOM", 0, h * .3, .22 } }) do
            local line = frame:CreateTexture(nil, "ARTWORK", nil, 1)
            line:SetTexture(FLAT); line:SetVertexColor(edge[2], edge[2], edge[2], edge[4]); line:SetHeight(math.max(1, edge[3]))
            line:SetPoint(edge[1] .. "LEFT", bar); line:SetPoint(edge[1] .. "RIGHT", bar)
        end
        return bar
    end
    frame.health = Bar(1, 41)
    frame.power = Bar(44, 7)
    local words = CreateFrame("Frame", nil, frame)
    words:SetPoint("TOPLEFT", frame.health); words:SetPoint("BOTTOMRIGHT", frame.health)
    words:SetFrameLevel(frame:GetFrameLevel() + 5)   -- names and levels stay over a portrait decoration, as live
    frame.name = words:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
    frame.level = words:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
    for _, text in ipairs({ frame.name, frame.level }) do
        text:SetShadowColor(0, 0, 0, 1); text:SetShadowOffset(1, -1)
    end
    frame.name:SetPoint("LEFT", 5, 0); frame.name:SetWidth(barW - 36); frame.name:SetWordWrap(false); frame.name:SetJustifyH("LEFT")
    frame.level:SetPoint("RIGHT", -5, 0)
    function frame:Set(name, level, r, g, b, pr, pg, pb)
        self.name:SetText(name); self.level:SetText(level)
        self.health:SetVertexColor(r, g, b)
        self.power:SetVertexColor(pr, pg, pb)
    end
    return frame
end
