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
    words:SetFrameLevel(frame:GetFrameLevel() + 1)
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
