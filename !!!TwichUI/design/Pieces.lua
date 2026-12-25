-- Design Studio pieces that gameplay frames share too: the text shadow, the screen map and the cooldown flash. Nothing
-- is made on load.
local R = TwichUI
R.DesignComponents = R.DesignComponents or {}
local C = R.DesignComponents

-- A hard shadow that keeps lettering readable on a bright icon. far = how far it falls; 0 takes it off.
function C.TextShadow(target, far)
    local color = R.DesignTheme.Tokens.textShadow
    target:SetShadowOffset(far, -far)
    target:SetShadowColor(color[1], color[2], color[3], far > 0 and 1 or 0)
end

-- Blocks drawn on a small picture of the screen, on a surface the caller made. The returned function takes the blocks
-- to show: { x, y, width, height } in the surface's units, x and y from its middle.
function C.ScreenMap(ctx, surface)
    local made = {}
    return function(blocks)
        for i, at in ipairs(blocks) do
            local block = made[i]
            if not block then block = C.Fill(ctx, surface, "accentText", .75, "ARTWORK"); made[i] = block end
            block:ClearAllPoints()
            block:SetSize(at[3], at[4])
            block:SetPoint("CENTER", surface, "CENTER", at[1], at[2])
            block:Show()
        end
        for i = #blocks + 1, #made do made[i]:Hide() end
    end
end

local SHIMMER = [[media\auraweave\fx\edge_shimmer.tga]]
local MASK = "Gameplay/highlight_mask"

-- A cooldown that ended, over `region` of a button: a band of light across it ("shimmer") or a soft flash ("flash").
-- Play(sweeps, size, again) starts it, repeating when again; Stop() ends it.
function C.CooldownFlash(button, region)
    local f = CreateFrame("Frame", nil, button)
    f:SetAllPoints(region)
    f:SetClipsChildren(true)
    f:SetFrameLevel(button:GetFrameLevel() + 3)
    f:Hide()
    f.wash = f:CreateTexture(nil, "ARTWORK")
    f.wash:SetAllPoints()
    f.wash:SetTexture(R.DesignTheme.Asset(MASK))
    f.wash:SetBlendMode("ADD")
    -- a frame of its own, because only a frame's children are clipped while they move
    f.beam = CreateFrame("Frame", nil, f)
    local art = f.beam:CreateTexture(nil, "ARTWORK")
    art:SetAllPoints()
    art:SetTexture(R.PATH .. SHIMMER)
    art:SetBlendMode("ADD")
    art:SetRotation(math.rad(-60))
    local function Done() f:Hide() end
    f.sweep = f.beam:CreateAnimationGroup()
    f.move = f.sweep:CreateAnimation("Translation")
    f.move:SetDuration(0.45)
    f.move:SetSmoothing("IN_OUT")
    f.sweep:SetScript("OnFinished", Done)
    f.pulse = f.wash:CreateAnimationGroup()
    local fade = f.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetDuration(0.5)
    fade:SetSmoothing("OUT")
    f.pulse:SetScript("OnFinished", Done)
    function f:Stop()
        self.sweep:Stop()
        self.pulse:Stop()
        self:Hide()
    end
    function f:Play(sweeps, size, again)
        self.sweep:Stop()
        self.pulse:Stop()
        self.beam:SetShown(sweeps)
        self.wash:SetShown(not sweeps)
        if sweeps then
            self.beam:SetSize(size * 2, size * 0.7)
            self.beam:ClearAllPoints()
            self.beam:SetPoint("CENTER", self, "CENTER", -size, 0)
            self.move:SetOffset(size * 2, 0)
        end
        local group = sweeps and self.sweep or self.pulse
        group:SetLooping(again and "REPEAT" or "NONE")
        if sweeps then self.move:SetEndDelay(again and 0.9 or 0) end
        self:Show()
        group:Play()
    end
    return f
end
