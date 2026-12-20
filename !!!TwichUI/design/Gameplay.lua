-- Compact shared artwork for existing gameplay surfaces. The host owns its
-- geometry, visibility, secure actions and colors; these primitives create
-- textures only and install no event handlers, animations or theme bindings.
local R = TwichUI
local D, C = R.DesignTheme, R.DesignComponents
local G = {}
R.GameplayLook = G
local context
local function Context()
    if not context then context = D.New() end
    return context
end

function G.Art(parent, key, layer, sub)
    return C.Art(Context(), parent, key, layer, sub)
end

-- A small tiled grain over an existing optional colored background. Callers
-- use their own opacity and anchors (which may follow text rather than a frame).
function G.Grain(parent, anchor)
    local art = G.Art(parent, "Materials/charcoal_panel", "BACKGROUND", 1)
    art:SetTexture(D.Asset("Materials/charcoal_panel"), "REPEAT", "REPEAT")
    art:SetHorizTile(true)
    art:SetVertTile(true)
    art:SetAllPoints(anchor or parent)
    return art
end

-- Existing overlays resize their own controls and tracks. Keep the authored
-- caps proportional without introducing OnSizeChanged or frame-level work.
function G.Slice(parent, key, height, layer)
    return C.Slice(Context(), parent, key, height, layer)
end

-- For secure action icons: no scripts, frame creation or attributes. The host
-- retains the icon and selected marker/border and sets the texture's opacity.
function G.Highlight(parent, layer)
    local art = G.Art(parent, "Gameplay/highlight_mask", layer)
    art:SetAllPoints()
    return art
end
