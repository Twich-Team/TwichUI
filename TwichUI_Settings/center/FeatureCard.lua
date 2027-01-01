-- The one illustrated card: full-bleed art, one fine rim, live words on the art's dark lower band. Feature
-- directories and the Sharing Center draw with it. Art is chosen by page key, never by a label or a position.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

-- media/design-v1/Cards/<page key> (2:1). A page without art keeps a plain panel.
local ART = {}
for key in ([[actionBars adventure adventureTracker auraweave barGlows bindings buffBack camping chatClean chronicle classBars classPortrait databars
    cozyBag echoesOfFaith interfaceOwnership layoutStudio livingForge executeRange fishing food gear globalAppearance goldLedger guildLocations hazard healerWatch junkMarking personalVitals
    lootRolls mage magicInventory mapToolbar markers navigation notifications npcs pins profiles qol radial reminders restedxp
    restock sharing skins support targetArt timeflow tooltips troubleshooting workshop worldMap]]):gmatch("%S+") do ART[key] = true end

function S.CardArt(key)
    return ART[key] and (R.DesignTheme.Root .. "Cards\\" .. key) or nil
end

-- Fills a box with 2:1 art without stretching it. A wider box trims the sky and keeps the dark lower band; a
-- taller one trims both sides evenly.
function S.CoverArt(texture, width, height)
    local ratio = width / height
    if ratio >= 2 then texture:SetTexCoord(0, 1, 1 - 2 / ratio, 1)
    else texture:SetTexCoord((1 - ratio / 2) / 2, (1 + ratio / 2) / 2, 0, 1) end
end

-- The card's surface and rim. Returns the frame; SetArtPath, SetSelected and Resize keep it consistent.
function S.CardFrame(parent, x, y, width, height, click)
    local ctx = parent.ctx or U.Context(parent)
    local card = C.Frame(ctx, "Button", parent)
    card.ctx = ctx
    U.Place(card, parent, x, y, width, height)
    local back = C.Fill(ctx, card, "panelBackground", 1, "BACKGROUND")
    back:SetDrawLayer("BACKGROUND", -4)
    local art = card:CreateTexture(nil, "BACKGROUND", nil, 1)
    art:SetPoint("TOPLEFT", 1, -1); art:SetPoint("BOTTOMRIGHT", -1, 1); art:Hide()
    card.art = art
    -- one continuous fall into the dark, so words sit on the art without a caption box
    local shade = card:CreateTexture(nil, "BACKGROUND", nil, 2)
    shade:SetPoint("BOTTOMLEFT", 1, 1); shade:SetPoint("BOTTOMRIGHT", -1, 1)
    local rim = S.Surface(card, "rim", "BORDER", 0, nil, true)
    local hover, chosen = false, false
    local function Paint()
        rim:SetKind(chosen and "rim_selected" or hover and "rim_hover" or "rim")
        S.Shade(shade, "bottom", .96)
        shade:SetHeight(math.max(1, card:GetHeight() * .62))
        local n = hover and 1 or .9
        if card.dim then n = n * card.dim end
        art:SetVertexColor(n, n, n)
    end
    local function Cover() S.CoverArt(art, math.max(1, card:GetWidth() - 2), math.max(1, card:GetHeight() - 2)) end
    function card:SetArtPath(path)
        art:SetShown(path ~= nil)
        if path then art:SetTexture(path); Cover() end
    end
    function card:SetSelected(on) chosen = on == true; Paint() end
    card:HookScript("OnSizeChanged", function() if art:IsShown() then Cover() end; Paint() end)
    card:SetScript("OnEnter", function() if card:IsEnabled() and click then hover = true; Paint() end end)
    card:SetScript("OnLeave", function() hover = false; Paint() end)
    card:HookScript("OnHide", function() hover = false; Paint() end)
    if click then
        card:SetScript("OnClick", function(self)
            if self:IsEnabled() then if R.UIFeedback then R.UIFeedback.Play("select") end; click(self) end
        end)
    else
        card:EnableMouse(false)
    end
    ctx:Bind(card, Paint)
    return card
end

-- A page's status in the card's words: the text, and "success" or "unknown" for on or off (nil for neither).
local function Status(text)
    local function Lead(on) return (K.OnOff(on, "\1", "\1"):match("^(.-)\1")) end
    local state
    local on, off = Lead(true), Lead(false)
    if text:sub(1, #on) == on then state = "success" elseif text:sub(1, #off) == off then state = "unknown" end
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if plain == "On" then plain = "Enabled" elseif plain == "Off" then plain = "Disabled" end
    return plain, state
end

-- Cards use the same words as the sidebar where the page's own title differs.
local CARD_NAMES = { camping = "Camping", npcs = "Vendors & Trainers", pins = "Pins & Pings", chatClean = "Chat Cleaning",
    worldMap = "World Map", mapToolbar = "Map Toolbar" }

-- A directory card for one page. status() returns the page's own status string.
function S.FeatureCard(parent, x, y, width, height, page, status, click)
    local card = S.CardFrame(parent, x, y, width, height, click)
    local ctx = card.ctx
    card.dim = page.key == "classBars" and .8 or nil
    card:SetArtPath(S.CardArt(page.key))
    card:SetSelected(false)
    local title = U.Text(card, CARD_NAMES[page.key] or page.def.cardName or page.name, "heading", 16, 0, width - 32)
    title:ClearAllPoints(); title:SetPoint("BOTTOMLEFT", 16, 32); title:SetPoint("BOTTOMRIGHT", -16, 32)
    title:SetJustifyH("LEFT"); title:SetMaxLines(2)
    title:SetShadowColor(0, 0, 0, 1); title:SetShadowOffset(1, -1)
    local icon = C.StatusIcon(ctx, card, "unknown", 14)
    icon:SetPoint("BOTTOMLEFT", 16, 11)
    local state = U.Text(card, "", "muted", 36, 0, width - 80)
    state:ClearAllPoints(); state:SetPoint("BOTTOMLEFT", 36, 11); state:SetPoint("BOTTOMRIGHT", -34, 11)
    state:SetJustifyH("LEFT"); state:SetMaxLines(1)
    state:SetShadowColor(0, 0, 0, 1); state:SetShadowOffset(1, -1)
    local arrow = U.Text(card, "›", "heading", 0, 0, 14)
    arrow:ClearAllPoints(); arrow:SetPoint("BOTTOMRIGHT", -14, 9)
    local function Refresh()
        local text, kind = Status(status(page))
        -- "unknown" draws a question mark, which reads as doubt beside a feature that is simply off
        if kind == "unknown" then kind = nil end
        icon:SetShown(kind ~= nil)
        if kind then icon:SetStatus(kind) end
        state:ClearAllPoints(); state:SetPoint("BOTTOMLEFT", kind and 36 or 16, 11); state:SetPoint("BOTTOMRIGHT", -34, 11)
        state:SetText(text)
    end
    U.OnRefresh(card, Refresh)
    Refresh()
    return card
end
