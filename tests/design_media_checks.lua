-- Shared harness checks invoked by test_design_studio.lua, not a standalone test module.
return function(c, C, ctx)
    local R = c.TwichUI
    local createFrame = c.CreateFrame
    c.CreateFrame = function(...)
        local frame = createFrame(...)
        -- The shared synthetic frame returns its assigned stratum through
        -- GetFrameStrata; represent the setter for popup-layer checks here.
        frame.SetFrameStrata = function(self, value) self.strata = value end
        return frame
    end
    local commits = {}
    local function Choose(value) commits[#commits + 1] = value end
    local function Same(actual, expected, label)
        assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
    end
    local fonts = {}
    for i = 1, 18 do fonts[i] = { id = "test-font-" .. i, name = "A " .. i, path = c.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF" } end
    local restricted = C.MediaEntries("font", { entries = fonts, allowed = { headingMedium = true, ["test-font-2"] = true } })
    Same(#restricted, 2, "feature allowlist limits media choices")
    assert(restricted[1].id == "test-font-2" and restricted[2].id == "headingMedium")
    local font = C.MediaSelector(ctx, c.UIParent, 240, "font", "bodyRegular", Choose, { entries = fonts })
    Same(font:ReviewDetails().pool, 0, "font browser starts lazy")
    font:OpenMenu()
    local open = font:ReviewDetails()
    assert(open.shown and open.previewAssigned and open.actualFont:find("SourceSans3", 1, true))
    assert(open.selectionVisible and open.scroll > 0, "selected font is revealed beyond first viewport")
    font:ReviewSearch("Alegreya Medium")
    Same(font:ReviewDetails().matches, 1, "filter actual font names")
    assert(font:ReviewDetails().popupHeight < open.popupHeight, "few font matches shrink browser")
    Same(#commits, 0, "search does not commit")
    assert(font:ReviewChoose("headingMedium"))
    Same(commits[1], "headingMedium", "font token identity")
    assert(font:ReviewDetails().actualFont:find("Alegreya", 1, true))
    assert(not font:SetValue("Missing font"))
    Same(font:Selected(), "Missing font", "unavailable saved ID is retained")
    assert(font:ReviewDetails().fallback, "missing font has fallback")
    font:SetValue("headingMedium")
    local frames = ctx.frames
    font:CloseMenu(); font:OpenMenu()
    Same(ctx.frames, frames, "reuse existing font browser")
    local edge = c.CreateFrame("Frame", nil, c.UIParent)
    edge.GetBottom, edge.GetTop = function() return 3 end, function() return 35 end
    assert(font:ReviewOpenAt(edge))
    Same(font:ReviewDetails().placement, "above", "near-bottom anchor opens above")
    font:Hide()
    Same(font:ReviewDetails().shown, false, "hide closes browser")

    local oldSounds, oldResolver, oldPlay, oldStop, oldTime = R.MediaSounds, R.ResolveSound, c.PlaySoundFile, c.StopSound, c.GetTime
    local oldSoundAPI, oldTimer = c.C_Sound, c.C_Timer
    R.MediaSounds = { ["Test chime"] = "chime.ogg", ["Test bell"] = "bell.ogg" }
    R.ResolveSound = function(_, name) return R.MediaSounds[name] end
    local started, stopped, clock = 0, 0, 100
    c.GetTime = function() return clock end
    c.PlaySoundFile = function() started = started + 1; return true, started end
    c.StopSound = function() stopped = stopped + 1 end
    local ticker, ticking, playing = nil, false, true
    c.C_Sound = { IsPlaying = function() return playing end }
    c.C_Timer = { NewTicker = function(_, fn)
        ticker, ticking = fn, true
        return { Cancel = function() ticking = false end }
    end }
    local sound = C.MediaSelector(ctx, c.UIParent, 240, "sound", "None", Choose)
    sound:OpenMenu()
    local popup = ctx.popups[#ctx.popups]
    local function Audition(frame, id)
        if frame.entry and frame.entry.id == id and frame.audition then return frame.audition end
        for _, child in ipairs(frame.children or {}) do
            local result = Audition(child, id)
            if result then return result end
        end
    end
    local bell = assert(Audition(popup, "Test bell"))
    bell:Fire("OnClick")
    Same(started, 1, "native audio starts once")
    Same(sound:ReviewDetails().audition, "Test bell", "audition is independent")
    Same(sound:Selected(), "None", "audition never changes selection")
    Same(#commits, 1, "audition never calls commit")
    assert(Audition(popup, "Test chime")):Fire("OnClick")
    Same(started, 1, "repeat audition is rate limited")
    clock = 101
    assert(Audition(popup, "Test chime")):Fire("OnClick")
    Same(stopped, 1, "previous audition stopped")
    sound:Hide()
    Same(stopped, 2, "close stops active audition")
    Same(ticking, false, "sound watcher cancels on close")
    sound:Show(); sound:OpenMenu(); clock = 102
    assert(Audition(popup, "Test bell")):Fire("OnClick")
    playing = false; ticker()
    Same(sound:ReviewDetails().audition, "", "native finish clears audition indicator")
    Same(ticking, false, "sound watcher cancels on finish")
    sound:Hide()
    R.MediaSounds, R.ResolveSound, c.PlaySoundFile, c.StopSound, c.GetTime = oldSounds, oldResolver, oldPlay, oldStop, oldTime
    c.C_Sound, c.C_Timer = oldSoundAPI, oldTimer

    local texture = C.MediaSelector(ctx, c.UIParent, 240, "texture", "Materials/charcoal_panel", Choose)
    texture:OpenMenu(); local textureHeight = texture:ReviewDetails().popupHeight
    texture:ReviewCategory("Status fills")
    Same(texture:ReviewDetails().matches, 2, "role-specific status fills")
    assert(texture:ReviewDetails().popupHeight < textureHeight, "two status fills use compact popup")
    assert(texture:ReviewChoose("Gameplay/status_fill_neutral"))
    Same(commits[2], "Gameplay/status_fill_neutral", "texture uses stable registry identity")
    assert(texture:ReviewDetails().selectedPath:find("status_fill_neutral", 1, true))
    texture:Hide()

    local oldArtwork, oldItem, oldSpell = R.Artwork, c.C_Item, c.C_Spell
    local entries = {}
    for i = 1, 75 do entries[i] = { name = "Art " .. i, ref = { kind = "art", id = "example-" .. i }, category = "General" } end
    R.Artwork = {
        Entries = function() return entries end,
        Draw = function(tex, ref, size) tex:SetTexture("test/" .. tostring(ref.id)); tex:SetSize(size, size); return true end,
    }
    c.C_Item = { GetItemIconByID = function() return 123 end }
    c.C_Spell = { GetSpellTexture = function() return 456 end }
    local artwork = C.MediaSelector(ctx, c.UIParent, 240, "artwork", nil, Choose)
    artwork:OpenMenu()
    assert(artwork:ReviewDetails().pool <= 12 and artwork:ReviewDetails().count > 75, "artwork grid is bounded and pooled")
    artwork:ReviewCategory("Game icons")
    Same(artwork:ReviewDetails().matches, 12, "native item and spell icons are separate from artwork")
    assert(artwork:ReviewChoose({ kind = "item", id = 6948 }))
    assert(artwork:ReviewDetails().selectionVisible and artwork:ReviewDetails().thumbnail, "artwork selection is visible and has a closed thumbnail")
    assert(artwork:ReviewTooltip({ kind = "item", id = 6948 }))
    local layers = artwork:ReviewDetails()
    Same(layers.popupStrata, "FULLSCREEN_DIALOG", "picker uses shared popup hierarchy")
    assert(layers.tooltipShown and layers.tooltipStrata == "TOOLTIP", "artwork tooltip is above browser")
    Same(layers.tooltipEntry, "item:6948", "tooltip identifies actual visible entry")
    assert(layers.tooltipAnchorVisible,"tooltip anchor is in picker viewport")
    local picker, tip
    for _, floating in ipairs(ctx.popups) do
        if floating:IsShown() and floating.designFloatingKind == "popup" then picker = floating end
        if floating:IsShown() and floating.designFloatingKind == "tooltip" then tip = floating end
    end
    assert(picker and tip and tip.designFloatingOwner == picker, "tooltip retains the browser as its owner")
    local function FindTile(frame)
        if frame.entry and frame.entry.id=="item:6948" and frame.tip then return frame end
        for _, child in ipairs(frame.children or {}) do local tile=FindTile(child); if tile then return tile end end
    end
    local tile=assert(FindTile(picker)); local viewport=tile:GetParent()
    while viewport and viewport.designScroll~=true do viewport=viewport:GetParent() end
    assert(viewport)
    -- The renderer may still have stale native rectangles after reanchoring;
    -- never open a tooltip against a geometrically clipped tile in that moment.
    local tileRect, viewportRect=tile.GetRect,viewport.GetRect
    viewport.GetRect=function() return 0,0,300,324 end
    tile.GetRect=function() return 0,400,100,100 end
    tip:Close()
    assert(artwork:PrepareReviewTooltip({kind="item",id=6948}))
    assert(not artwork:CompleteReviewTooltip(),"tooltip refuses clipped native anchor")
    tile.GetRect=function() return 0,100,100,100 end
    assert(artwork:PrepareReviewTooltip({kind="item",id=6948}) and artwork:CompleteReviewTooltip())
    tile.GetRect,viewport.GetRect=tileRect,viewportRect
    artwork:ReviewSearch("Fireball")
    assert(not artwork:ReviewDetails().tooltipShown,"filter clears recycled tile tooltip")
    assert(not artwork:ReviewTooltip({kind="item",id=6948}),"filtered-out artwork cannot own tooltip")
    artwork:ReviewSearch("")
    assert(artwork:ReviewTooltip() and artwork:ReviewDetails().tooltipEntry=="item:6948","default review tooltip belongs to selected visible artwork after filtering")
    Same(commits[3].kind, "item", "native item reference identity")
    Same(commits[3].id, 6948, "native item reference ID")
    commits[3].id = 1
    Same(artwork:Selected().id, 6948, "selection references are copied")
    artwork:Hide()
    Same(artwork:ReviewDetails().tooltipShown, false, "artwork tooltip closes with picker")
    R.Artwork, c.C_Item, c.C_Spell = oldArtwork, oldItem, oldSpell
    c.CreateFrame = createFrame
end
