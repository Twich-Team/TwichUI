-- Heart Forge recipes. Native gameplay values only reach the explicitly documented sink.
local R = TwichUI
local X = R.Experience
local M = X and X.Motion
local E = { wardAlpha = .65 }
R.TestLab.HeartForgeEffects = E

local echo, ward, soul, cast = "heart-forge-echo", "heart-forge-ward", "heart-forge-soul", "heart-forge-cast"

local function Decorates(reduced)
    return not reduced and not X.Reduced() and X.Resolve().decorative
end

function E.LastStand(view, alpha)
    -- alpha can be restricted. Keep its evaluation inside the client's native sinks.
    view.critical:SetAlpha(alpha)
    view.rim:SetAlpha(alpha)
end

local function SoulAlpha(view, alpha)
    view.soulAlpha = alpha
    view.awake:SetAlpha(alpha)
end

function E.Soul(view, inCombat, reduced, instant)
    M.Cancel(view, soul)
    local decorative = X.Resolve().decorative
    local allowed = decorative and not reduced and not X.Reduced()
    local target = decorative and inCombat and (allowed and .22 or .12) or 0
    if instant or not allowed then SoulAlpha(view, target); return end
    if not M.Play(view, soul, { duration = inCombat and .35 or .55, from = view.soulAlpha or 0, to = target,
        budgeted = true, apply = SoulAlpha }) then SoulAlpha(view, target) end
end

local function WardAlpha(view, alpha)
    view.shield:SetAlpha(alpha)
end

function E.ResetWard(view)
    M.Cancel(view, ward)
    WardAlpha(view, view.wardAlpha or E.wardAlpha)
end

function E.Ward(view, reduced)
    -- A native absorb-change notification supplies no direction. The fill remains authoritative.
    if not Decorates(reduced) or M.Running(view, ward) then return end
    M.Play(view, ward, { duration = .36, from = .86, to = view.wardAlpha or E.wardAlpha, budgeted = true, apply = WardAlpha })
end

local function HideEcho(view)
    view.echo:Hide()
end

function E.ClearEcho(view)
    if not view.echo then return end
    M.Cancel(view, echo)
    HideEcho(view)
end

function E.PreviewDamage(view, before, after, reduced)
    -- Only authored playback fractions enter this function. There is no live call site.
    E.ClearEcho(view)
    if not Decorates(reduced) or after >= before then return end
    local ghost, width = view.echo, view.layout.fillWidth
    ghost:ClearAllPoints()
    ghost:SetPoint("LEFT", view.health, "LEFT", width * after, 0)
    ghost:SetWidth(width * (before - after))
    ghost:Show()
    local played = M.Play(view, echo, { delay = .16, duration = .39, from = .4, to = 0, budgeted = true,
        apply = function(_, alpha) ghost:SetAlpha(alpha) end, done = HideEcho })
    if not played then HideEcho(view) end
end

function E.ResetVitals(view)
    E.ClearEcho(view)
    E.ResetWard(view)
    M.Cancel(view, soul)
    SoulAlpha(view, 0)
end

function E.ClearCast(view)
    M.Cancel(view, cast)
    if view.flowEdge then view.flowEdge:Hide() end
    view.flow:Hide()
end

function E.CastEdge(view, enabled, reduced)
    if view.flowEdge then view.flowEdge:SetShown(enabled == true and Decorates(reduced)) end
end

local function HideCast(view)
    view.flow:Hide()
    view:Hide()
end

function E.EndCast(view, settle, reduced)
    E.ClearCast(view)
    view.bar:Hide()
    view:Hide()
    if not settle or not Decorates(reduced) then return end
    view:Show()
    view.flow:Show()
    local played = M.Play(view, cast, { duration = .22, from = .28, to = 0, budgeted = true,
        apply = function(_, alpha) view.flow:SetAlpha(alpha) end, done = HideCast })
    if not played then HideCast(view) end
end
