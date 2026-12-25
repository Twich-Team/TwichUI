-- TwichUI Developer Lab: what a Priest would see, drawn by the production renderers from the simulated state:
-- the tracking state (ui/EchoesPanel.lua), the portrait icon (echoes/Native.lua) and the Dawnweaver art
-- (echoes/Dawnweaver.lua's textures and placement numbers).
local R = TwichUI
local DL = R.DevLab
local UI = DL.UI

local function Label(stage, text, anchor)
    local fs = UI.Text(stage, text, "supporting", "supportText")
    fs:SetPoint("TOP", anchor, "BOTTOM", 0, -8)
    fs:SetWidth(150)
    fs:SetJustifyH("CENTER")
    return fs
end

local function Ornament(parent, size)
    local D = R.EchoesDawn
    if not D then return nil end
    local G = D.G
    local k = size / G.canvas
    local f = UI.Frame(parent)
    f:SetSize(size, size)
    local portrait = f:CreateTexture(nil, "BACKGROUND")
    portrait:SetSize(G.reg.size * k, G.reg.size * k)
    portrait:SetPoint("TOPLEFT", G.reg.x * k, -G.reg.y * k)
    portrait:SetTexture("Interface\\Icons\\Spell_Holy_PrayerOfMending")
    portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if f.CreateMaskTexture then
        local mask = f:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(portrait)
        portrait:AddMaskTexture(mask)
    end
    local border = f:CreateTexture(nil, "ARTWORK")
    border:SetAllPoints()
    border:SetTexture(D.Path("border", size))
    f.gems = {}
    for i, pt in ipairs(G.pips) do
        local g = f:CreateTexture(nil, "OVERLAY")
        g:SetSize(G.gem * k, G.gem * k)
        g:SetPoint("CENTER", f, "TOPLEFT", pt[1] * k, -pt[2] * k)
        g:SetTexture(D.Path("gem", G.gem * k))
        f.gems[i] = g
    end
    f.portrait = portrait
    return f
end

UI.Stage("echoes", {
    build = function(parent)
        local stage = UI.Frame(parent)
        stage:SetAllPoints()
        stage.party = UI.Party.Create(stage, stage:GetParent():GetWidth() - 24, 62, 5)
        stage.party:SetPoint("TOP", 0, -12)

        stage.art = Ornament(stage, 230)
        if stage.art then
            stage.art:SetPoint("TOPLEFT", 14, -92)
            Label(stage, "Dawnweaver art", stage.art)
        end

        stage.panel = R.DevLabEchoesPanel.Create(stage)
        stage.panel:SetPoint("TOP", stage, "TOP", 20, -130)
        stage.panel:SetScale(1.15)
        Label(stage, "Tracking state", stage.panel)

        stage.icon = R.EchoesNative.Create(stage)
        stage.icon:SetScale(2)
        stage.icon:SetPoint("TOPRIGHT", stage, "TOPRIGHT", -44, -72)
        Label(stage, "Portrait icon", stage.icon.note)
        return stage
    end,
    render = function(stage, run)
        local view = run:State()
        local world = run.world
        UI.Party.Render(stage.party, world, function(token)
            local mine = world:FindAura(token, "mending", true)
            if mine then return "Prayer · " .. (mine.charges or "?"), true end
            if world:FindAura(token, "mending", false) then return "Another's prayer", false end
        end)

        local cfg = R.EchoesConfig.Snapshot()
        cfg.debug = true
        R.DevLabEchoesPanel.Render(stage.panel, view, cfg)

        local active = view.status == "active"
        local verified = view.confidence == "verified"
        if stage.art then
            for i, g in ipairs(stage.art.gems) do
                g:SetShown(active and view.charges ~= nil and i <= view.charges)
                g:SetAlpha(verified and 1 or 0.5)
            end
            stage.art.portrait:SetDesaturated(not active)
        end

        local f = stage.icon
        f.icon:SetTexture(R.EchoesSpell.Icon())
        f.icon:SetDesaturated(not active or not verified)
        f:SetAlpha(active and 1 or 0.35)
        f.count:SetText(active and view.charges and tostring(view.charges) or "")
        f.note:SetText(active and (view.recipient and view.recipient.name or "?") or "")
        if active and view.remaining and view.duration and view.duration > 0 then
            -- held still while paused: the swipe shows the simulated time, not the wall clock
            f.cd:SetCooldown(GetTime() - (view.duration - view.remaining), view.duration)
            if f.cd.Pause and not run.playing then f.cd:Pause() elseif f.cd.Resume and run.playing then f.cd:Resume() end
        else
            f.cd:Clear()
        end
    end,
})
