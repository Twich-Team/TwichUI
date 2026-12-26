-- Connect verified action-button cues and isolated previews to the same recipes.
local R = TwichUI
local X, B, W, Config = R.Experience, R.ActionButtons, R.Spellcraft, R.SpellcraftConfig
local F, N = X.Effects, X.Anchors
local OWNER = "spellcraft.actionbars"
local live, previews = {}, {}
local previewNumber = 0

function W.Clear(record)
    if record then
        local handle = live[record]
        live[record] = nil
        if handle then F.Cancel(handle) end
    else
        F.CancelOwner(OWNER)
        wipe(live)
    end
end

-- The first two layers are the stationary washes in each release. Leave
-- those out when a functional light is using the rim, retaining dimmer motes.
local NO_WASH = { true, true }
function W.Cue(record, trigger, reserved)
    if not B.live or record.reads or not record.button:IsVisible() then return false end
    local spell = B.DirectSpell(B.Slot(record))
    local assignment = spell and Config.Get(spell)
    local choice = assignment and assignment.trigger == trigger and W.ByID[assignment.recipe]
    if not choice then return false end
    local intensity, alpha = Config.Intensity(), record.button:GetEffectiveAlpha()
    if intensity <= 0 or (issecretvalue and issecretvalue(alpha)) or alpha <= .12
        or X.Resolve("actionbars").illumination <= 0 then return false end
    -- Repeated notifications must not hold a burst at its opening frame.
    if live[record] then return true end
    if reserved then alpha = alpha * .5 end
    local sample = R.Perf and R.Perf.on and R.Perf.Start("actionbars.imbuement")
    local handle = F.Play(choice.recipe, { at = "actionbar.button." .. record.id, owner = OWNER, module = "actionbars",
        key = "spellcraft.button." .. record.id, without = reserved and NO_WASH or nil,
        color = choice.color, intensity = intensity, alpha = alpha, silent = true,
        onDone = function() live[record] = nil end })
    if sample then R.Perf.Stop(sample) end
    live[record] = handle
    return handle ~= nil
end

function W.StopPreview(owner)
    local preview = previews[owner]
    if not preview then return end
    previews[owner] = nil
    N.Unregister(preview.id)
    if preview.handle then F.Cancel(preview.handle) end
end

function W.Preview(frame, id, owner, intensity, options)
    owner = owner or frame
    W.StopPreview(owner)
    -- Test Lab can supply its frozen comparison choice for an isolated preview.
    local choice = type(id) == "table" and id or W.ByID[id]
    intensity = intensity or Config.Intensity()
    if not choice or intensity <= 0 or X.Resolve("actionbars").illumination <= 0 then return nil, "off" end
    previewNumber = previewNumber + 1
    local preview = { id = "spellcraft.preview." .. previewNumber }
    previews[owner] = preview
    N.Register(preview.id, { owner = owner, frame = frame })
    local reserved = W.ByID[id] and (frame.twichAwakeningRest or frame.twichSocketRestArt
        or (R.BarGlowDraw and R.BarGlowDraw.WinnerOf(frame)))
    local handle, reason = F.Play(choice.recipe, { at = preview.id, owner = owner, module = "actionbars", preview = true,
        color = choice.color, intensity = math.min(1, intensity), silent = true,
        without = reserved and NO_WASH or nil, alpha = reserved and .5 or 1,
        previewTime = options and options.time, previewReduced = options and options.reduced,
        onDone = function() if previews[owner] == preview then W.StopPreview(owner) end end })
    preview.handle = handle
    if not handle then W.StopPreview(owner) end
    return handle, reason
end

B.OnChange(function(what, record)
    if what == "content" or what == "gone" then W.Clear(record) end
end)
R.ActionBars.OnChange(function(what, bar)
    if what == "position" then
        for record in pairs(live) do
            if not bar or record.bar == bar then W.Clear(record) end
        end
    end
end)
Config.OnChange(function()
    W.Clear()
    for owner in pairs(previews) do W.StopPreview(owner) end
end)
X.OnChange(function() W.Clear() end)
