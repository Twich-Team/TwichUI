-- Shared media browser, backed by the existing TwichUI media/artwork registries.
-- The factory owns only transient selection and audition state. Consumers own commits.
local R = TwichUI
local D, C = R.DesignTheme, R.DesignComponents
local G = D.Tokens.geometry

local FONT_LABELS = {
    headingMedium = "Alegreya Medium", headingSemibold = "Alegreya Semibold",
    bodyRegular = "Source Sans 3 Regular", bodySemibold = "Source Sans 3 Semibold",
}
local GAME_ITEMS = {
    { 6948, "Hearthstone" }, { 117, "Tough Jerky" }, { 118, "Minor Healing Potion" },
    { 159, "Refreshing Spring Water" }, { 17031, "Rune of Teleportation" }, { 17032, "Rune of Portals" },
    { 19019, "Thunderfury" }, { 17182, "Sulfuras" },
}
local GAME_SPELLS = { { 133, "Fireball" }, { 116, "Frostbolt" }, { 17, "Power Word: Shield" }, { 774, "Rejuvenation" } }
local NATIVE_BAR = "Interface\\TargetingFrame\\UI-StatusBar"
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local TITLES = { font = "Choose font", sound = "Choose sound", texture = "Choose texture", artwork = "Choose artwork" }
-- Prevent rapid retrigger when the client cannot provide a stoppable sound handle.
local untrackedSoundUntil = 0

local function RefKey(value)
    return type(value) == "table" and value.kind and (value.kind .. ":" .. tostring(value.id or "")) or value
end

local function Copy(value)
    return type(value) == "table" and { kind = value.kind, id = value.id } or value
end

-- These are views of authoritative registries. Self-contained bundled names retain their
-- existing serialized identities, and arbitrary other addons are not enumerated.
local function MediaEntries(kind, options)
    options = options or {}
    local entries, known = {}, {}
    local function Add(value, label, path, category, ref)
        local key = RefKey(value)
        if not key or known[key] then return end
        known[key] = true
        entries[#entries + 1] = { id = key, value = value, name = label, path = path, category = category, ref = ref }
    end
    if options.onlyEntries then
        local supplied=type(options.entries)=="function" and options.entries() or options.entries or {}
        for _,entry in ipairs(supplied) do
            local count=#entries
            if type(entry.id)=="string" and type(entry.name)=="string" then
                Add(entry.id,entry.name,entry.path,entry.category or "Available")
                if #entries>count then entries[#entries].previewBorder=entry.previewBorder; entries[#entries].missing=entry.missing end
            end
        end
        table.sort(entries,function(a,b) return a.name:lower()<b.name:lower() end)
        return entries
    end
    if kind == "font" then
        for key, label in pairs(FONT_LABELS) do Add(key, label, D.Font(key), "Bundled") end
        for name, file in pairs(R.MediaFonts or {}) do Add(name, name, R.PATH .. [[media\fonts\]] .. file, "Bundled") end
        if type(STANDARD_TEXT_FONT) == "string" then Add("Friz Quadrata TT", "Game font", STANDARD_TEXT_FONT, "Game") end
    elseif kind == "sound" then
        Add("None", "None", nil, "Silent")
        for name in pairs(R.MediaSounds or {}) do
            local category=R.MediaFeedbackSounds and R.MediaFeedbackSounds[name] and "Interface" or "Bundled"
            Add(name, name, R.ResolveSound and R:ResolveSound(name), category)
        end
    elseif kind == "texture" then
        for material in pairs(D.Materials) do
            local id = "Materials/" .. material
            local pretty = material:gsub("_", " "):gsub("^%l", string.upper)
            Add(id, pretty, D.Asset(id), "Materials")
        end
        Add("Gameplay/status_fill_neutral", "Neutral tintable fill", D.Asset("Gameplay/status_fill_neutral"), "Status fills")
        local library = R.StatusBarMaterials
        for _, material in ipairs(library and library.materials or {}) do
            Add("twui.status." .. material[1], material[2], library.Path(material[1]), "Status fills")
        end
        Add("Blizzard", "Blizzard status fill", NATIVE_BAR, "Status fills")
        for name, file in pairs(R.MediaBorders or {}) do Add(name, name, R.PATH .. [[media\borders\]] .. file, "Borders") end
    elseif kind == "artwork" then
        if R.Artwork then
            for _, entry in ipairs(R.Artwork.Entries()) do
                Add(entry.ref, entry.name, nil, "TwichUI art", entry.ref)
                local row = entries[#entries]
                row.keywords = entry.haystack or entry.keywords
                row.artCategory = entry.category
            end
        end
        for _, item in ipairs(GAME_ITEMS) do
            local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item[1])
            if icon and not (issecretvalue and issecretvalue(icon)) then
                local ref = { kind = "item", id = item[1] }
                Add(ref, item[2], icon, "Game icons", ref)
            end
        end
        for _, spell in ipairs(GAME_SPELLS) do
            local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell[1])
            if icon and not (issecretvalue and issecretvalue(icon)) then
                -- This is an artwork-only spell reference, distinct from gameplay or an item reference.
                local ref = { kind = "spell", id = spell[1] }
                Add(ref, spell[2], icon, "Game icons", ref)
            end
        end
    end
    -- Installed media supplied explicitly by an authorized consumer may participate,
    -- preserving its stable ID instead of deriving identity from the current file path.
    if kind ~= "artwork" then
        for _, entry in ipairs(options.entries or {}) do
            if type(entry.id) == "string" and type(entry.name) == "string" and (type(entry.path) == "string" or (kind == "texture" and type(entry.path) == "number" and entry.path > 0)) then
                Add(entry.id, entry.name, entry.path, entry.category or "Other")
            end
        end
    end
    if kind == "texture" and options.role then
        local roleCategory = { statusbar = "Status fills", background = "Materials", border = "Borders" }
        local role = roleCategory[options.role] or options.role
        for i = #entries, 1, -1 do if entries[i].category ~= role then table.remove(entries, i) end end
    end
    if options.allowed then
        for i = #entries, 1, -1 do
            if not options.allowed[entries[i].id] then table.remove(entries, i) end
        end
    end
    table.sort(entries, function(a, b) return a.name:lower() < b.name:lower() end)
    return entries
end
C.MediaEntries = MediaEntries

local function Find(entries, value)
    local key = RefKey(value)
    for _, e in ipairs(entries) do if e.id == key then return e end end
end

local function FontSample(ctx, parent)
    -- Preview fonts are intentionally exempt from the theme-role font audit.
    -- They are assigned explicitly and report the actual file through ReviewDetails.
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetJustifyH("RIGHT"); fs:SetWordWrap(false); fs:SetTextColor(ctx:Color("bodyText"))
    return fs
end

local function SetFontSample(fs, entry, size, sample, outline)
    local expected = entry and entry.path
    local actual, currentSize, flags = fs:GetFont()
    local same = type(actual) == "string" and type(expected) == "string" and
        actual:gsub("/", "\\"):lower() == expected:gsub("/", "\\"):lower()
    if same and type(currentSize) == "number" and math.abs(currentSize - size) < .05 and (flags or "") == (outline or "") then
        fs:SetText(sample); return true
    end
    local okay, accepted = false, false
    if expected then okay, accepted = pcall(fs.SetFont, fs, expected, size, outline or "") end
    actual = fs:GetFont()
    same = type(actual) == "string" and type(expected) == "string" and actual:gsub("/", "\\"):lower() == expected:gsub("/", "\\"):lower()
    if not okay or accepted == false or not same then
        if STANDARD_TEXT_FONT then pcall(fs.SetFont, fs, STANDARD_TEXT_FONT, size, outline or "") end
    end
    fs:SetText(sample)
    return same and okay and accepted ~= false
end

local function ImagePreview(ctx, parent, width, height)
    local f = C.Frame(ctx, "Frame", parent, nil, "BackdropTemplate")
    f:SetSize(width, height)
    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    local borderStore={}
    local usedFrame=false
    local function Paint(entry, tint)
        f:SetBackdrop(nil)
        if R.Borders then R.Borders.Hide(borderStore) end
        if usedFrame then pcall(R.FrameLook.Frame,f,{Get=function() return nil end}); usedFrame=false end
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetHorizTile(false); tex:SetVertTile(false)
        tex:SetVertexColor(1, 1, 1, 1)
        if not entry then tex:SetTexture(nil); return false end
        local accepted
        if entry.previewBorder then
            tex:SetTexture(D.Asset("Materials/charcoal_panel")); tex:SetVertexColor(.65,.65,.65)
            if entry.value=="none" or entry.value=="None" then return true end
            local F=R.FrameLook
            if F and (entry.value==F.BORDER or entry.value==F.CRAFTED_BORDER or entry.value==F.QUIET_BORDER) then
                usedFrame=true; if f.SetClipsChildren then f:SetClipsChildren(true) end
                return pcall(F.Frame,f,{Get=function() return entry.value end})
            end
            local r,g,b=ctx:Color("accentText")
            local ok,mode=pcall(R.Borders.Draw,borderStore,f,entry.value,7,r,g,b,1,0,true)
            if ok and mode~="line" then return true end
            if entry.path and not entry.missing then
                return pcall(f.SetBackdrop,f,{edgeFile=entry.path,edgeSize=entry.value=="solid" and 2 or 7})
            end
            return false
        elseif entry.category == "Borders" then
            tex:SetTexture(nil)
            accepted = pcall(f.SetBackdrop, f, { edgeFile = entry.path, edgeSize = 10 })
            if not accepted then tex:SetTexture(D.Asset("Materials/charcoal_panel")) end
        elseif entry.category == "Materials" then
            accepted = tex:SetTexture(entry.path, "REPEAT", "REPEAT")
            if accepted == false then tex:SetTexture(D.Asset("Materials/charcoal_panel"), "REPEAT", "REPEAT") end
            tex:SetHorizTile(true); tex:SetVertTile(true)
            if tint then tex:SetVertexColor(unpack(tint)) end
        else
            accepted = tex:SetTexture(entry.path)
            if accepted == false then tex:SetTexture(NATIVE_BAR) end
            if tint then tex:SetVertexColor(unpack(tint)) end
        end
        return accepted ~= false
    end
    return f, Paint
end

local function ArtPreview(texture, entry, size)
    if entry and entry.ref.kind == "spell" then
        texture:SetSize(size, size); texture:SetTexCoord(.08, .92, .08, .92)
        return texture:SetTexture(entry.path) ~= false
    end
    if entry and R.Artwork and R.Artwork.Draw(texture, entry.ref, size) then return true end
    texture:SetSize(size, size)
    texture:SetTexCoord(.08, .92, .08, .92); texture:SetTexture(QUESTION)
    return false
end

function C.MediaSelector(ctx, parent, width, kind, initial, changed, options)
    options = options or {}
    assert(TITLES[kind], "unknown media selector")
    local entries = MediaEntries(kind, options)
    local defaults = {font = "bodyRegular", sound = "None", texture = "Materials/charcoal_panel"}
    local fallback = Find(entries, options.default or defaults[kind]) or entries[1]
    local chosen = Find(entries, initial) or (initial == nil and not options.allowClear and fallback or nil)
    local unavailable = initial ~= nil and not chosen
    local missingValue = unavailable and Copy(initial) or nil
    local b = C.Button(ctx, parent, "", width, "dropdown", function(self) self:OpenMenu() end)
    b.text:SetJustifyH("LEFT"); b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 10, 0); b.text:SetPoint("RIGHT", -28, 0)
    local chev = C.Art(ctx, b, "Controls/dropdown_chevron", "OVERLAY")
    chev:SetSize(16, 12); chev:SetPoint("RIGHT", -8, 0)
    local triggerIcon
    if kind == "artwork" then
        triggerIcon = b:CreateTexture(nil, "ARTWORK")
        triggerIcon:SetPoint("CENTER", b, "LEFT", 21, 0)
        b.text:SetPoint("LEFT", 40, 0)
    end

    local popup, search, placeholder, sf, content, preview, status, catButton
    local catTabs = {}
    local rows, filtered, category, query, keyIndex = {}, {}, "All", "", nil
    local audition, handle, soundStatus, lastSound, soundTicker = nil, nil, "", -100, nil
    local divider, previewImage, previewBar, headerHeight, footerHeight, layoutAnchor, placement, layoutMetrics
    local columns = kind == "artwork" and 3 or 1
    local rowHeight = kind == "artwork" and 108 or (kind == "texture" and 44 or 36)
    local maxLines = kind == "artwork" and 3 or 6
    local poolSize = (maxLines + 1) * columns
    local minimumWidth = kind == "artwork" and 414 or (kind == "font" and 430 or 356)
    local browserWidth = math.max(width, minimumWidth)
    local pad, visibleHeight, resetting = 10, rowHeight, false
    local tint = options.tint or { .65, .77, .48, 1 }
    local previewAssigned, previewEntry
    local categories = { "All" }
    local seen = { All = true }
    for _, e in ipairs(entries) do
        local cat = e.category
        if cat and not seen[cat] then categories[#categories + 1] = cat; seen[cat] = true end
    end
    table.sort(categories, function(a, b) if a == "All" then return b ~= "All" end; if b == "All" then return false end; return a < b end)
    local function Label()
        b:SetLabel(chosen and chosen.name or (unavailable and (tostring(RefKey(missingValue)) .. " (unavailable)") or TITLES[kind]))
        if triggerIcon then
            triggerIcon:SetShown(chosen ~= nil)
            b.text:SetPoint("LEFT", chosen and 40 or 10, 0)
            if chosen then ArtPreview(triggerIcon, chosen, 24) end
        end
    end
    Label()
    local function Active() return chosen or fallback end
    local function SetPreview()
        if not popup then return end
        local entry = Active()
        if kind == "font" then
            if previewEntry ~= entry or previewAssigned == nil then
                previewAssigned = SetFontSample(preview, entry, options.sampleSize or 19, options.sample or "Auraweave 12.5s", options.outline)
            end
            status:SetText(previewAssigned and ((unavailable and "Fallback: " or "Preview: ") .. (entry and entry.name or "")) or "Native font fallback")
        elseif kind == "sound" then
            status:SetText((entry and ("Selected: " .. entry.name) or "Silent") .. "\n" ..
                (soundStatus ~= "" and soundStatus or "Play a sound to audition it"))
        elseif kind == "texture" then
            if previewEntry ~= entry or previewAssigned == nil then previewAssigned = preview(entry, tint) end
            status:SetText(previewAssigned and "Tint / material preview" or "Texture unavailable · fallback")
        else
            if previewEntry ~= entry or previewAssigned == nil then previewAssigned = ArtPreview(preview, entry, 42) end
            status:SetText(previewAssigned and entry.name or entry and "Artwork unavailable · fallback" or "Choose artwork")
        end
        previewEntry = entry
    end
    local Repopulate, PaintRows, Fit, Reveal
    local pendingReviewTooltip, reviewTooltipPending
    local function TileInViewport(row, full)
        if not popup or not popup:IsShown() or not row:IsVisible() or not row.entry or not row.index then return false end
        local offset = sf:GetVerticalScroll() or 0
        local y = math.floor((row.index - 1) / columns) * rowHeight
        local bottom = y + row:GetHeight()
        if full then
            if y < offset - .5 or bottom > offset + visibleHeight + .5 then return false end
        elseif bottom <= offset or y >= offset + visibleHeight then return false end
        return C.InScrollViewport(row, full) ~= false
    end
    local function CancelSoundTicker()
        if soundTicker then soundTicker:Cancel(); soundTicker = nil end
    end
    local function CanStop() return handle ~= nil and type(StopSound) == "function" end
    local function Stop()
        CancelSoundTicker()
        local stopped = true
        if options.stopSound then
            stopped = options.stopSound(b)
        elseif handle then
            local ok, result
            if CanStop() then ok, result = pcall(StopSound, handle) end
            stopped = ok == true and result ~= false
            if not stopped then untrackedSoundUntil = math.max(untrackedSoundUntil, (GetTime and GetTime() or 0) + 12) end
        end
        audition, handle = nil, nil; return stopped
    end
    local function Finished()
        CancelSoundTicker(); audition, handle = nil, nil
        soundStatus = "Audition complete"; PaintRows(); SetPreview()
    end
    local function CheckSound()
        if handle and C_Sound and C_Sound.IsPlaying then
            local ok, playing = pcall(C_Sound.IsPlaying, handle)
            if ok and playing == false then Finished() end
        end
    end
    local function Play(entry)
        if not entry or not entry.path or not PlaySoundFile then return end
        CheckSound()
        if audition == entry.id then
            if not CanStop() then soundStatus = "Native stop unavailable; audio may finish naturally"; SetPreview(); return end
            soundStatus = Stop() and "Audition stopped" or "Native stop unavailable; audio may finish naturally"
            PaintRows(); SetPreview(); return
        end
        local now = GetTime and GetTime() or 0
        if now - lastSound < .25 then return end
        if not options.playSound and now < untrackedSoundUntil then
            soundStatus = "Previous sound may still be playing; native stop unavailable"; SetPreview(); return
        end
        if handle and not CanStop() and not options.stopSound then
            soundStatus = "Previous sound cannot be interrupted on this client"; SetPreview(); return
        end
        if not Stop() then soundStatus = "Previous sound cannot be interrupted on this client"; PaintRows(); SetPreview(); return end
        lastSound = now
        local okay, played, soundHandle
        if options.playSound then okay, played, soundHandle = pcall(options.playSound, entry.id, b)
        else okay, played, soundHandle = pcall(PlaySoundFile, entry.path, "SFX") end
        if okay and played then
            handle = type(soundHandle) == "number" and not (issecretvalue and issecretvalue(soundHandle)) and soundHandle or nil
            audition = entry.id
            soundStatus = CanStop() and ("Playing: " .. entry.name) or "Audition started; native stop unavailable"
            if handle and C_Sound and C_Sound.IsPlaying and C_Timer and C_Timer.NewTicker then
                -- A file sound need not emit a sound-kit finish callback. Inspect
                -- only a live controllable audition, and cancel immediately on hide.
                soundTicker = C_Timer.NewTicker(.25, CheckSound)
            elseif not handle then
                if not options.playSound then untrackedSoundUntil = now + 12 end
                if C_Timer and C_Timer.NewTimer then
                    soundTicker = C_Timer.NewTimer(12, function()
                        soundTicker, audition = nil, nil
                        soundStatus = "Native stop unavailable; audition delay elapsed"; PaintRows(); SetPreview()
                    end)
                end
            end
        else soundStatus = "Sound unavailable or muted" end
        PaintRows(); SetPreview()
    end
    local function Select(entry, commit)
        if not entry then return false end
        chosen, unavailable, missingValue = entry, false, nil
        Label()
        if popup and popup:IsShown() then SetPreview(); Reveal(entry); PaintRows() end
        if commit and changed then changed(Copy(entry.value)) end
        return true
    end
    PaintRows = function()
        if not popup then return end
        local scroll = sf:GetVerticalScroll() or 0
        local firstLine = math.floor(scroll / rowHeight)
        local availableWidth = sf:GetWidth()
        local cellWidth = (availableWidth - (columns - 1) * 5) / columns
        local visibleSlots = math.ceil((visibleHeight + scroll % rowHeight) / rowHeight) * columns
        local layoutChanged = false
        for slot, row in ipairs(rows) do
            local i = firstLine * columns + slot
            local entry = slot <= visibleSlots and filtered[i] or nil
            local newEntry = row.entry ~= entry
            if newEntry then
                layoutChanged = true
                if row.tip and row.tip:IsShown() then row.tip:Close() end
            end
            row.entry = entry
            if entry then
                local col, line = (i - 1) % columns, math.floor((i - 1) / columns)
                if row.index ~= i or row.cellWidth ~= cellWidth then
                    layoutChanged = true
                    if row.tip and row.tip:IsShown() then row.tip:Close() end
                    row.index, row.cellWidth = i, cellWidth
                    row:ClearAllPoints(); row:SetPoint("TOPLEFT", content, "TOPLEFT", col * (cellWidth + 5), -line * rowHeight)
                    row:SetSize(cellWidth, rowHeight - (columns > 1 and 4 or 2))
                end
                local selected = chosen ~= nil and chosen.id == entry.id
                if row.selected ~= selected then row.selected = selected; row:SetSelected(selected); row.mark:SetShown(selected) end
                row:SetFocused(i == keyIndex)
                if newEntry then
                    row.label:SetText(entry.name)
                    if kind == "font" then
                        if not SetFontSample(row.sample, entry, 18, "Aa 123", options.outline) then row.sample:SetText("Aa 123 · fallback") end
                    elseif kind == "texture" then row.paint(entry, entry.category == "Status fills" and tint or nil)
                    elseif kind == "artwork" then ArtPreview(row.icon, entry, 58) end
                end
                if kind == "sound" then
                    local playing = audition == entry.id
                    row.audition:SetShown(entry.path ~= nil)
                    row.audition:SetLabel(playing and (CanStop() and "Stop" or "Busy") or "Play")
                    row.audition:SetEnabled(PlaySoundFile ~= nil and entry.path ~= nil and (not playing or CanStop()))
                    if row.audition.playing ~= playing then row.audition.playing = playing; row.audition:SetSelected(playing) end
                end
            end
            -- Publish a recycled row only after its label, image and geometry
            -- belong to the new entry. A clipped hover must not survive recycling.
            row:SetShown(entry ~= nil)
            if row.tip and row.tip:IsShown() and not TileInViewport(row, false) then row.tip:Close() end
        end
        if layoutChanged then sf:RequestLayout() end
    end
    local function SourceIndex(entry)
        if not entry then return nil end
        for i, item in ipairs(filtered) do if item.id == entry.id then return i end end
    end
    local function RevealIndex(index)
        if not index then return end
        local line = math.floor((index - 1) / columns)
        local offset = sf:GetVerticalScroll() or 0
        local y = line * rowHeight
        if y < offset then sf:SetVerticalScroll(y)
        elseif y + rowHeight > offset + visibleHeight then
            sf:SetVerticalScroll(math.max(0, y + rowHeight - visibleHeight))
        end
    end
    Reveal = function(entry) RevealIndex(SourceIndex(entry)) end
    Fit = function(resetPlacement)
        local anchor = layoutAnchor or b
        local w, h, above, below = C.FloatingSpace(popup, anchor)
        local triggerWidth = b:GetWidth() * b:GetEffectiveScale() / popup:GetEffectiveScale()
        browserWidth = math.max(1, math.min(math.max(triggerWidth, minimumWidth), w - 12))
        local resultLines = math.max(1, math.ceil(#filtered / columns))
        local naturalHeight = math.min(maxLines, resultLines) * rowHeight
        local fixedHeight = headerHeight + footerHeight
        if resetPlacement or not placement then
            placement = below < fixedHeight + naturalHeight and above > below and "above" or "below"
        end
        local available = placement == "above" and above or below
        local other = placement == "above" and below or above
        if available < fixedHeight + rowHeight and other > available then
            placement = placement == "above" and "below" or "above"; available = other
        end
        -- Prefer a complete row, even if neither side can fit the minimum browser:
        -- the shared screen clamping can then overlap its trigger instead of losing
        -- the header or preview actions. Smaller viewports retain a partial row.
        local screenLimit = math.max(1, h - fixedHeight - 12)
        local rowSpace = math.max(math.min(rowHeight, screenLimit), available - fixedHeight)
        local wholeRows = math.floor(rowSpace / rowHeight)
        local rowLimit = wholeRows >= 1 and wholeRows * rowHeight or rowSpace
        visibleHeight = math.max(1, math.min(naturalHeight, screenLimit, rowLimit))
        local scrolling = resultLines * rowHeight > visibleHeight
        local gutter = scrolling and (G.scrollbarWidth + G.scrollbarGap) or 0
        if content:GetHeight() ~= resultLines * rowHeight then content:SetHeight(resultLines * rowHeight) end
        if layoutMetrics and layoutMetrics.width == browserWidth and layoutMetrics.height == visibleHeight and
            layoutMetrics.gutter == gutter and layoutMetrics.anchor == anchor and layoutMetrics.placement == placement then return end
        layoutMetrics = { width = browserWidth, height = visibleHeight, gutter = gutter, anchor = anchor, placement = placement }
        popup:SetSize(browserWidth, fixedHeight + visibleHeight)
        search:SetWidth(browserWidth - 2 * pad)
        if catButton then catButton:SetWidth(browserWidth - 2 * pad) end
        if #catTabs > 0 then
            local tabWidth = (browserWidth - 2 * pad - (#catTabs - 1) * 4) / #catTabs
            for i, tab in ipairs(catTabs) do
                tab:SetWidth(tabWidth); tab:ClearAllPoints()
                tab:SetPoint("TOPLEFT", pad + (i - 1) * (tabWidth + 4), -(headerHeight - 32))
            end
        end
        sf:SetSize(math.max(1, browserWidth - 2 * pad - gutter), visibleHeight)
        local footerY = headerHeight + visibleHeight + 15
        divider:ClearAllPoints(); divider:SetPoint("TOPLEFT", pad, -(footerY - 9)); divider:SetPoint("TOPRIGHT", -pad, -(footerY - 9))
        status:ClearAllPoints(); status:SetPoint("TOPLEFT", kind == "artwork" and pad + 58 or pad, -footerY)
        status:SetPoint("TOPRIGHT", -pad, -footerY)
        if kind == "font" then
            preview:ClearAllPoints(); preview:SetPoint("TOPLEFT", pad, -footerY - 22); preview:SetPoint("TOPRIGHT", -pad, -footerY - 22)
        elseif kind == "texture" then
            previewImage:ClearAllPoints(); previewImage:SetPoint("TOPLEFT", pad, -footerY - 22)
            previewImage:SetWidth(browserWidth - 2 * pad); previewBar:SetWidth(browserWidth - 2 * pad)
        elseif kind == "artwork" then
            preview:ClearAllPoints(); preview:SetPoint("TOPLEFT", pad, -footerY)
        end
        C.PlaceFloating(popup, anchor, placement)
    end
    Repopulate = function()
        if not popup then return end
        filtered = {}
        local needle = query:lower()
        for _, entry in ipairs(entries) do
            local matchCategory = category == "All" or category == entry.category or category == entry.artCategory
            local haystack = (entry.name .. " " .. (entry.category or "") .. " " .. (entry.keywords or "")):lower()
            if matchCategory and haystack:find(needle, 1, true) then filtered[#filtered + 1] = entry end
        end
        keyIndex = nil
        Fit(false)
        sf:SetVerticalScroll(0)
        Reveal(chosen)
        popup.empty:SetShown(#filtered == 0)
        PaintRows(); SetPreview()
    end
    local function SetCategory(value)
        category = value
        if catButton then catButton:SetLabel("Category: " .. category) end
        for _, tab in ipairs(catTabs) do
            local selected = tab.category == value
            if tab.selected ~= selected then tab.selected = selected; tab:SetSelected(selected) end
        end
        Repopulate()
    end
    local function Build()
        if popup then return end
        local host = parent
        while host:GetParent() and host:GetParent() ~= UIParent do host = host:GetParent() end
        popup = C.Floating(ctx, host)
        popup:SetClampedToScreen(true); popup:EnableMouse(true); popup:Hide()
        ctx.popups[#ctx.popups + 1] = popup
        local top = 50
        local title = C.Text(ctx, popup, "sectionTitle", TITLES[kind]); title:SetPoint("TOPLEFT", pad, -8)
        local close = C.Button(ctx, popup, "Close", 66, nil, function() b:CloseMenu() end, 26); close:SetPoint("TOPRIGHT", -pad, -7)
        if options.allowClear then
            local clear = C.Button(ctx, popup, "Clear", 62, nil, function()
                b:SetValue(nil)
                if changed then changed(nil) end
            end, 26)
            clear:SetPoint("RIGHT", close, "LEFT", -4, 0)
        end
        search = C.Input(ctx, popup, browserWidth - 2 * pad, "", function(value)
            query = value or ""
            if placeholder then placeholder:SetShown(query == "") end
            if sf and not resetting then Repopulate() end
        end)
        search:SetPoint("TOPLEFT", pad, -37); search:SetTextInsets(29, 8, 0, 0)
        local searchIcon = search:CreateTexture(nil, "ARTWORK")
        searchIcon:SetAtlas("common-search-magnifyingglass"); searchIcon:SetSize(16, 16); searchIcon:SetPoint("LEFT", 8, 0)
        searchIcon:SetVertexColor(ctx:Color("agedBrass"))
        placeholder = C.Text(ctx, search, "body", "Search " .. (kind == "artwork" and "artwork" or kind .. "s") .. "…", "supportText"); placeholder:SetPoint("LEFT", 29, 0)
        top = 37 + G.controlHeight + 6
        if #categories > 1 and #categories <= 4 then
            local tabWidth = (browserWidth - 2 * pad - (#categories - 1) * 4) / #categories
            for i, cat in ipairs(categories) do
                local tab = C.Button(ctx, popup, cat, tabWidth, "nav", function(self) SetCategory(self.category) end, 28)
                tab:SetSelected(true); tab:SetSelected(false)
                tab.category = cat; tab:SetPoint("TOPLEFT", pad + (i - 1) * (tabWidth + 4), -top)
                tab.text:ClearAllPoints(); tab.text:SetPoint("LEFT", 7, 0); tab.text:SetPoint("RIGHT", -4, 0)
                tab.text:SetJustifyH("CENTER")
                ctx:Bind(tab, function() ctx:Font(tab.text, "supporting") end)
                catTabs[i] = tab
            end
            top = top + 32
        elseif #categories > 4 then
            catButton = C.Button(ctx, popup, "Category: All", browserWidth - 2 * pad, "nav", function()
                local nextIndex = 1
                for i, cat in ipairs(categories) do
                    if cat == category then nextIndex = i % #categories + 1; break end
                end
                SetCategory(categories[nextIndex])
            end, 28)
            catButton:SetPoint("TOPLEFT", pad, -top); top = top + 32
        end
        headerHeight = top
        footerHeight = kind == "artwork" and 72 or (kind == "sound" and 64 or 72)
        sf, content = C.Scroll(ctx, popup); sf:SetPoint("TOPLEFT", pad, -top)
        sf:SetSize(browserWidth - 2 * pad - G.scrollbarWidth - G.scrollbarGap, rowHeight * maxLines)
        sf:HookScript("OnVerticalScroll", PaintRows)
        popup.empty = C.Text(ctx, sf, "supporting", "No matching media", "supportText"); popup.empty:SetPoint("TOPLEFT", 12, -8)
        for i = 1, poolSize do
            local row = C.Button(ctx, content, "", 100, "nav", function(self) Select(self.entry, true) end, rowHeight - 2)
            -- Allocate visual state once per pooled row instead of on its first selection/focus.
            row:SetSelected(true); row:SetSelected(false); row:SetFocused(true); row:SetFocused(false)
            row.text:Hide()
            row.mark = C.Art(ctx, row, "Controls/checkmark", "OVERLAY")
            row.mark:SetSize(G.iconSmall, G.iconSmall); row.mark:Hide()
            row.label = C.Text(ctx, row, "body", ""); row.label:SetWordWrap(false)
            if columns > 1 then
                local background = C.Fill(ctx, row, "inputBackground", .65)
                background:SetDrawLayer("BACKGROUND", -2)
                row.mark:SetPoint("TOPRIGHT", -5, -5)
                row.label:SetJustifyH("CENTER"); row.label:SetJustifyV("MIDDLE")
                row.label:SetWordWrap(true); row.label:SetMaxLines(2); row.label:SetHeight(34)
                row.label:SetPoint("BOTTOMLEFT", 6, 5); row.label:SetPoint("BOTTOMRIGHT", -6, 5)
            else
                row.mark:SetPoint("LEFT", 7, 0)
                row.label:SetPoint("LEFT", 29, 0); row.label:SetPoint("RIGHT", -80, 0); row.label:SetJustifyH("LEFT")
            end
            if kind == "font" then
                row.sample = FontSample(ctx, row)
                row.sample:SetPoint("RIGHT", -10, 0); row.sample:SetWidth(118)
                row.label:SetPoint("RIGHT", -134, 0)
            elseif kind == "sound" then
                row.audition = C.Button(ctx, row, "Play", 60, nil, function() Play(row.entry) end, 28)
                row.audition:SetSelected(true); row.audition:SetSelected(false)
                row.audition:SetPoint("RIGHT", -3, 0)
            elseif kind == "texture" then
                local image
                image, row.paint = ImagePreview(ctx, row, 84, 30); image:SetPoint("LEFT", 29, 0)
                row.label:SetPoint("LEFT", 122, 0); row.label:SetPoint("RIGHT", -8, 0)
            else
                row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetPoint("CENTER", 0, 18)
                if C.Tooltip then row.tip = C.Tooltip(ctx, row, {
                    title = function(self) return self.entry and self.entry.name end,
                    text = function(self) return self.entry and self.entry.category end,
                    canOpen = function(self) return TileInViewport(self, false) end,
                }) end
            end
            row:Hide()
            rows[i] = row
        end
        divider = C.Divider(ctx, popup)
        local previewY = top + rowHeight * maxLines + 15
        status = C.Text(ctx, popup, "body", "", "supportText"); status:SetPoint("TOPLEFT", pad, -previewY); status:SetPoint("TOPRIGHT", -pad, -previewY); status:SetWordWrap(true); status:SetJustifyV("TOP")
        status:SetHeight((kind == "sound" or kind == "artwork") and 42 or 21)
        if kind == "font" then
            preview = FontSample(ctx, popup); preview:SetPoint("TOPLEFT", pad, -previewY - 20); preview:SetPoint("TOPRIGHT", -pad, -previewY - 20); preview:SetJustifyH("LEFT")
        elseif kind == "texture" then
            local drawImage
            previewImage, drawImage = ImagePreview(ctx, popup, browserWidth - 2 * pad, 22)
            previewImage:SetPoint("TOPLEFT", pad, -previewY - 20)
            local progress, bar = C.Progress(ctx, popup, browserWidth - 2 * pad, 22, tint, 68, "68%")
            previewBar = progress
            progress:SetPoint("TOPLEFT", previewImage, "TOPLEFT")
            preview = function(entry, color)
                local isBar = entry and entry.category == "Status fills"
                progress:SetShown(isBar); previewImage:SetShown(not isBar)
                if isBar then
                    local accepted = bar:SetStatusBarTexture(entry.path)
                    if accepted == false then bar:SetStatusBarTexture(NATIVE_BAR) end
                    bar:SetStatusBarColor(unpack(color))
                    return accepted ~= false
                end
                return drawImage(entry, color)
            end
        elseif kind == "artwork" then
            preview = popup:CreateTexture(nil, "ARTWORK"); preview:SetPoint("TOPLEFT", pad, -previewY)
            status:ClearAllPoints(); status:SetPoint("TOPLEFT", pad + 58, -previewY - 5); status:SetPoint("TOPRIGHT", -pad, -previewY - 5)
        end
        popup:SetSize(browserWidth, headerHeight + visibleHeight + footerHeight)
        search:SetScript("OnArrowPressed", function(_, key)
            local delta = key == "UP" and -columns or (key == "DOWN" and columns or key == "LEFT" and -1 or key == "RIGHT" and 1)
            if not delta or #filtered == 0 then return end
            keyIndex = math.max(1, math.min(#filtered, keyIndex and keyIndex + delta or 1))
            RevealIndex(keyIndex)
            PaintRows()
        end)
        search:SetScript("OnEnterPressed", function() if keyIndex then Select(filtered[keyIndex], true) end end)
        search:SetScript("OnEscapePressed", function() b:CloseMenu() end)
        popup:SetScript("OnEvent", function(self, event, soundHandle)
            if event == "GLOBAL_MOUSE_DOWN" then
                if not C.MouseInFloating(ctx, self, layoutAnchor or b) then b:CloseMenu() end
            elseif event == "SOUNDKIT_FINISHED" and handle and soundHandle == handle then
                Finished()
            end
        end)
        popup:HookScript("OnShow", function(self)
            self:RegisterEvent("GLOBAL_MOUSE_DOWN")
            if kind == "sound" then self:RegisterEvent("SOUNDKIT_FINISHED") end
        end)
        popup:HookScript("OnHide", function(self)
            self:UnregisterAllEvents(); search:ClearFocus(); Stop(); soundStatus = ""
            reviewTooltipPending, pendingReviewTooltip = false, nil
            for _, row in ipairs(rows) do if row.tip then row.tip:Close() end end
        end)
    end
    local function OpenAt(anchor)
        if not b:IsEnabled() then return false end
        if popup and popup:IsShown() then popup:Hide() end
        layoutAnchor, placement = anchor or b, nil
        if options.onlyEntries and type(options.entries)=="function" then
            local current=chosen and chosen.value or missingValue
            entries=MediaEntries(kind,options)
            fallback=Find(entries,options.default or defaults[kind]) or entries[1]
            chosen=Find(entries,current); unavailable=current~=nil and not chosen; missingValue=unavailable and Copy(current) or nil
            Label()
        end
        Build()
        resetting = true; search:SetText(""); resetting = false; query = ""
        SetCategory("All")
        C.OpenFloating(ctx, popup, layoutAnchor, "popup")
        ctx:Refresh(popup); Reveal(chosen); PaintRows(); SetPreview(); search:SetFocus(); return true
    end
    function b:OpenMenu()
        if popup and popup:IsShown() then self:CloseMenu(); return end
        return OpenAt(self)
    end
    function b:CloseMenu() if popup then popup:Hide() end end
    function b:Selected() return Copy(chosen and chosen.value or missingValue) end
    function b:SetValue(value)
        local entry = Find(entries, value)
        if entry then return Select(entry, false) end
        chosen, unavailable, missingValue = nil, value ~= nil, Copy(value)
        Label()
        if popup and popup:IsShown() then SetPreview(); PaintRows() end
        return value == nil and options.allowClear == true
    end
    function b:ReviewChoose(value) return Select(Find(entries, value), true) end
    function b:ReviewSearch(value) if search and popup:IsShown() then search:SetText(value or "") end end
    function b:ReviewCategory(value) if popup and popup:IsShown() then SetCategory(value or "All") end end
    function b:ReviewOpenAt(anchor) return OpenAt(anchor) end
    function b:ReviewScroll(delta)
        if popup and popup:IsShown() then
            local offset = math.min(math.max(0, sf:GetVerticalScroll() + delta * rowHeight), sf:GetVerticalScrollRange())
            sf:SetVerticalScroll(offset); PaintRows()
        end
    end
    function b:PrepareReviewTooltip(value)
        if kind ~= "artwork" or not popup or not popup:IsShown() then return false end
        local target = chosen
        if value then target = Find(entries, value); if not SourceIndex(target) then return false end end
        if not SourceIndex(target) then target = nil end
        if target then Reveal(target); PaintRows() end
        reviewTooltipPending, pendingReviewTooltip = true, target
        sf:RequestLayout()
        return true
    end
    function b:CompleteReviewTooltip()
        if not reviewTooltipPending or not popup or not popup:IsShown() then return false end
        local target = pendingReviewTooltip
        reviewTooltipPending, pendingReviewTooltip = false, nil
        sf:RefreshLayout(); PaintRows()
        for _, row in ipairs(rows) do
            if row.tip and (not target or row.entry == target) and TileInViewport(row, true) then
                return row.tip:Open() == true
            end
        end
        return false
    end
    function b:ReviewTooltip(value)
        return self:PrepareReviewTooltip(value) and self:CompleteReviewTooltip()
    end
    function b:ReviewDetails()
        local entry = Active()
        local selectedVisible, tooltipShown, tooltipStrata = false, false, ""
        local tooltipEntry, tooltipAnchorVisible = "", false
        for _, row in ipairs(rows) do
            if popup:IsShown() and row:IsShown() and row.entry == chosen then selectedVisible = TileInViewport(row, false) end
            if row.tip and row.tip:IsShown() then
                tooltipShown, tooltipStrata = true, row.tip:GetFrameStrata()
                tooltipEntry, tooltipAnchorVisible = row.entry and row.entry.id or "", TileInViewport(row, false)
            end
        end
        return {
            kind = kind, chosen = chosen and chosen.id or tostring(RefKey(missingValue) or ""), fallback = unavailable, count = #entries,
            shown = popup and popup:IsShown() or false, popupWidth = popup and popup:GetWidth() or 0,
            popupHeight = popup and popup:GetHeight() or 0, filter = query, category = category, matches = #filtered,
            pool = #rows, selectedPath = entry and entry.path or "", audition = audition or "",
            previewAssigned = previewAssigned, actualFont = kind == "font" and preview and preview:GetFont() or "",
            selectionVisible = selectedVisible, scroll = sf and sf:GetVerticalScroll() or 0,
            viewportHeight = visibleHeight, placement = placement or "", popupStrata = popup and popup:GetFrameStrata() or "",
            tooltipShown = tooltipShown, tooltipStrata = tooltipStrata,
            tooltipEntry = tooltipEntry, tooltipAnchorVisible = tooltipAnchorVisible,
            thumbnail = triggerIcon and triggerIcon:IsShown() or false,
        }
    end
    b:HookScript("OnHide", function() b:CloseMenu() end)
    b:HookScript("OnDisable", function() b:CloseMenu() end)
    return b
end
