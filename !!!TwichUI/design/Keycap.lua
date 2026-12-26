-- Shared keyboard and mouse keycap for settings, maps and input help.
local R = TwichUI
local C = R.DesignComponents
local ART = "Settings/keycaps/"
local CUTS = { 0, 13 / 64, 51 / 64, 1 }
local SLICE = { x = CUTS, y = CUTS }
local STATES = {
    neutral = { "Available", "bodyText" }, game = { "Game binding", "bodyText" },
    twichui = { "TwichUI binding", "bodyText" }, override = { "Intentional override", "accentText" },
    conflict = { "Competing binding", "warning" }, disabled = { "Inactive or unavailable", "disabledForeground" },
}

function C.Keycap(ctx, parent, width, height, click)
    local cap = C.Frame(ctx, click and "Button" or "Frame", parent)
    cap:SetSize(width, height)
    local function Corner(frame)
        return math.min(frame:GetWidth(), frame:GetHeight()) * 13 / 64
    end
    local fallback = C.Fill(ctx, cap, "separator", 1, "BACKGROUND")
    local skin = R.DesignTheme.Asset(ART .. "neutral") and C.Nine(ctx, cap, ART .. "neutral", Corner, "ARTWORK", 0, SLICE)
    local label = C.Text(ctx, cap, "controlLabel", "")
    label:SetPoint("LEFT", cap, "LEFT", 4, 0)
    label:SetPoint("RIGHT", cap, "RIGHT", -4, 0)
    label:SetWordWrap(false)
    label:SetJustifyH("CENTER")
    local state, selected, focused, over, down, overlay, art = "neutral"
    local function Paint()
        local path = ART .. state
        if skin and path ~= art then skin:SetArt(path); art = path end
        local ready = skin ~= nil and ctx.assets[path] ~= "rejected"
        if skin then skin:SetShown(ready) end
        fallback:SetShown(not ready)
        label:SetTextColor(ctx:Color(STATES[state][2]))
        local nextOverlay = state ~= "disabled" and (down and "pressed" or focused and "focus"
            or selected and "selected" or over and "hover") or nil
        if nextOverlay and skin then
            if not overlay then overlay = C.Nine(ctx, cap, ART .. nextOverlay, Corner, "ARTWORK", 1, SLICE)
            else overlay:SetArt(ART .. nextOverlay) end
        end
        if overlay then overlay:SetShown(ready and nextOverlay ~= nil) end
    end
    function cap:SetKeycap(text, value, description)
        state = STATES[value] and value or "disabled"
        self.description = STATES[state][1] .. (description and description ~= "" and (" · " .. description) or "")
        self.state = state
        label:SetText(text)
        Paint()
    end
    function cap:SetSelected(on) selected = on; Paint() end
    function cap:SetFocused(on) focused = on; Paint() end
    if click then
        cap:SetScript("OnClick", click)
        cap:HookScript("OnEnter", function() over = true; Paint() end)
        cap:HookScript("OnLeave", function() over, down = false, false; Paint() end)
        cap:HookScript("OnMouseDown", function() down = true; Paint() end)
        cap:HookScript("OnMouseUp", function() down = false; Paint() end)
        cap:HookScript("OnHide", function() over, down, focused = false, false, false; Paint() end)
        if R.Interact then R.Interact.Tip(cap, nil, function() return cap.description end) end
    end
    ctx:Bind(cap, Paint)
    return cap
end
