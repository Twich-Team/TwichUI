-- Settings Center: Layout Studio > Release. The guided way to put a layout into TwichUI itself, for the person who
-- makes its layouts (/tui layout author). All reading and writing is unlock/Release.lua; this is only the pages.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components

local SCREENS = { { value = "1080", label = "1920 x 1080", aspect = 16 / 9 }, { value = "1440", label = "2560 x 1440", aspect = 16 / 9 },
    { value = "wide", label = "3440 x 1440", aspect = 43 / 18 }, { value = "4k", label = "3840 x 2160", aspect = 16 / 9 } }
local SCALES = { { value = "yours", label = "Your UI scale" }, { value = "0.64", label = "0.64 (small)" },
    { value = "0.8", label = "0.80" }, { value = "1", label = "1.00 (large)" } }
local STATE = { shipped = "In this version", changed = "Change waiting to be shipped", new = "Waiting to be shipped",
    removing = "Will be removed by the next ship" }
local WHY = { name = "Give it a name with letters or numbers.", unavailable = "Turn authoring on with /tui layout author." }

local function Count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

function S.LayoutRelease(w, width, top, height)
    local L, Studio, P, ctx = R.LayoutRelease, R.LayoutStudio, S.LayoutPictures, w.ctx
    local root = C.Frame(ctx, "Frame", w)
    U.Place(root, w, 0, top, width, height - top)
    local source, name, hint, features, stagedId = nil, "", "", false, nil   -- source: a saved layout, or nil: the screen now
    local screen, scale = "1080", "yours"
    local flow, paint = nil, {}

    local function Entry() return L.Build(source, name, hint, features) end

    local function Lead(body, text)
        local t = U.Text(body, text, "body", 0, 2, width)
        t:SetMaxLines(2)
        return t
    end

    flow = S.Workflow(ctx, root, {
        width = width, height = height - top,
        steps = { { key = "choose", label = "Choose" }, { key = "describe", label = "Describe" },
            { key = "screens", label = "Check screens" }, { key = "done", label = "Ship" } },
        final = "screens", complete = "done",
        message = function(key)
            if key == "describe" and not L.Id(name) then return "Give the layout a name to continue." end
        end,
        note = function(key)
            if key == "choose" then return "Next: name it and see exactly what goes in." end
            if key == "describe" then return "Next: see it on other screen sizes." end
            if key == "screens" then return "Nothing ships until you add it to the release." end
        end,
        primary = function(key)
            return key == "screens" and "Add to release" or key == "done" and "Release another" or "Continue"
        end,
        cancelLabel = function() return "Start over" end,
        cancel = function() source, name, hint, features = nil, "", "", false flow:Go(1) end,
        finish = function()
            if flow:Key() == "screens" then
                local id, why = L.Stage(Entry())
                if not id then R.Print(WHY[why] or "That couldn't be released.") return end
                stagedId = id
                flow:Go(4)
            else
                source, name, hint, features = nil, "", "", false
                flow:Go(1)
            end
        end,
        entered = function(key) if paint[key] then paint[key]() end end,
    })

    -----------------------------------------------------------------------
    -- 1: what to ship, and what already does
    -----------------------------------------------------------------------
    do
        local body = flow:Body("choose")
        Lead(body, "Pick the arrangement to ship. To change where things sit first, press Open Unlock Mode above, "
            .. "Save & Lock, then come back.")
        local SLOTS = 4
        local CW = math.floor((width - 68 - (SLOTS - 1) * 10) / SLOTS)
        local CH = math.floor((CW - 8) * UIParent:GetHeight() / UIParent:GetWidth()) + 36
        local first, cards = 0, {}
        local prev = U.Button(body, "<", 0, 44 + math.floor(CH / 2) - 16, 28, function() first = first - SLOTS paint.choose() end, "secondary", 32)
        local nxt = U.Button(body, ">", width - 28, 44 + math.floor(CH / 2) - 16, 28, function() first = first + SLOTS paint.choose() end, "secondary", 32)
        local heading = U.Text(body, "Shipping with TwichUI", "heading", 0, 44 + CH + 18, width)
        local empty = U.Text(body, "Nothing yet. The first layout you release appears here.", "muted", 0, 44 + CH + 48, width)
        local ROWS = math.max(2, math.min(6, math.floor((height - top - 114 - (44 + CH + 48)) / 40)))
        local rows, from = {}, 0
        local up = U.Button(body, "<", width - 72, 44 + CH + 12, 32, function() from = from - ROWS paint.choose() end, "secondary", 28)
        local down = U.Button(body, ">", width - 34, 44 + CH + 12, 32, function() from = from + ROWS paint.choose() end, "secondary", 28)
        for i = 1, ROWS do
            local y = 44 + CH + 48 + (i - 1) * 40
            local row = {}
            row.name = U.Text(body, "", "body", 0, y + 8, 300)
            row.name:SetWordWrap(false)
            row.state = U.Text(body, "", "muted", 312, y + 9, width - 312 - 170)
            row.button = U.Button(body, "Remove", width - 150, y, 150, function()
                if row.data.state == "shipped" then L.Retire(row.data.id) else L.Unstage(row.data.id) end
                paint.choose()
            end, "secondary", 32)
            rows[i] = row
        end

        function paint.choose()
            local list = { false }   -- the screen as it is
            for _, e in ipairs(Studio.List("layout")) do list[#list + 1] = e end
            first = math.max(0, math.min(first, math.floor((#list - 1) / SLOTS) * SLOTS))
            for slot = 1, SLOTS do
                local e = list[first + slot]
                local card = cards[slot]
                if e == nil then
                    if card then card:Hide() end
                else
                    if not card then
                        card = P.SceneCard(body, ctx, CW, function(self)
                            source = self.value or nil
                            name = source and source.name or ""
                            local shipped = L.Shipped(L.Id(name) or "")
                            hint = shipped and shipped.hint or ""
                            paint.choose()
                        end)
                        card:SetPoint("TOPLEFT", 34 + (slot - 1) * (CW + 10), -44)
                        cards[slot] = card
                    end
                    card.value = e
                    card.label:SetText(e and e.name or "Your screen now")
                    card:Show()
                    local draft, opts = R.Unlock.NewDraft(UIParent:GetWidth(), UIParent:GetHeight()), nil
                    if e then
                        local _, d = Studio.LayoutChanges(e)
                        draft, opts = d, { against = d.original }
                    end
                    card:Draw(draft, opts)
                    card:SetChosen((source or false) == e)
                end
            end
            prev:SetShown(#list > SLOTS) nxt:SetShown(#list > SLOTS)
            prev:SetEnabled(first > 0) nxt:SetEnabled(first + SLOTS < #list)

            local shipping = L.List()
            from = math.max(0, math.min(from, math.floor((math.max(1, #shipping) - 1) / ROWS) * ROWS))
            empty:SetShown(#shipping == 0)
            up:SetShown(#shipping > ROWS) down:SetShown(#shipping > ROWS)
            up:SetEnabled(from > 0) down:SetEnabled(from + ROWS < #shipping)
            for i, row in ipairs(rows) do
                local data = shipping[from + i]
                row.data = data
                row.name:SetShown(data ~= nil) row.state:SetShown(data ~= nil) row.button:SetShown(data ~= nil)
                if data then
                    row.name:SetText(data.entry.name)
                    row.state:SetText(STATE[data.state] .. (data.revision and ("  -  revision " .. data.revision) or ""))
                    row.button:SetLabel(data.state == "shipped" and "Stop shipping" or data.state == "removing" and "Keep it" or "Take back")
                end
            end
            heading:SetText("Shipping with TwichUI")
        end
    end

    -----------------------------------------------------------------------
    -- 2: name it, and what goes in
    -----------------------------------------------------------------------
    do
        local body = flow:Body("describe")
        Lead(body, "Name it the way players will see it. Using the name of a layout that already ships updates that one.")
        local HALF = math.floor((width - 24) / 2)
        U.Text(body, "Name", "controlLabel", 0, 48, HALF)
        local nameBox = C.Input(ctx, body, HALF, "", function() end)
        nameBox:SetMaxLetters(40)
        U.Place(nameBox, body, 0, 70)
        U.Text(body, "One line about it (optional)", "controlLabel", 0, 116, HALF)
        local hintBox = C.Input(ctx, body, HALF, "", function() end)
        hintBox:SetMaxLetters(64)
        U.Place(hintBox, body, 0, 138)
        local updates = U.Text(body, "", "muted", 0, 182, HALF)
        updates:SetMaxLines(2)
        local turnOn = C.Check(ctx, body, "Also turn on the features I have on now", false, function(on)
            features = on and true or false
            paint.describe()
        end)
        turnOn:SetWidth(HALF)
        U.Place(turnOn, body, 0, 232)
        local turnNote = U.Text(body, "", "muted", 0, 266, HALF)
        turnNote:SetMaxLines(5)

        local X = HALF + 24
        U.Text(body, "What goes in", "heading", X, 48, HALF)
        local included = U.Text(body, "", "body", X, 80, HALF)
        included:SetMaxLines(16)
        included:SetJustifyV("TOP")
        U.Text(body, "What never goes in", "heading", X, 366, HALF)
        local never = U.Text(body, "Character, realm and guild names, wishlists, runs, notes, chat, gold and every other "
            .. "setting. Only places, sizes, anchors, groups and (if ticked) which features are on.", "muted", X, 396, HALF)
        never:SetMaxLines(4)

        local function Paint()
            local entry = Entry()
            local id = L.Id(name)
            local shipped = id and L.Shipped(id)
            updates:SetText(shipped and ("This updates \"" .. shipped.name .. "\" (now revision " .. (shipped.revision or 1) .. ").")
                or id and "This adds a new layout." or "")
            local on = {}
            for key, value in pairs(entry.switches or {}) do if value then on[#on + 1] = P.SwitchName(key) end end
            table.sort(on)
            turnNote:SetText(not features and "Players keep their own features; only places and sizes are applied."
                or #on == 0 and "None of the features TwichUI manages this way is on right now."
                or "Turns on: " .. table.concat(on, ", ") .. ". The others TwichUI manages this way are turned off.")
            local names, left = {}, {}
            for _, spec in ipairs(R.Unlock.Elements()) do
                if entry.elements[spec.id] then names[#names + 1] = spec.name
                elseif R.Unlock.Owner(spec).locked then left[#left + 1] = spec.name end
            end
            included:SetText(("%d elements: %s.\n\n%d anchors and %d groups.\n\nMade on a %d x %d screen (your UI's own units).%s"):format(
                #names, table.concat(names, ", "), Count(entry.anchors), Count(entry.groups),
                entry.screen and entry.screen.w or 0, entry.screen and entry.screen.h or 0,
                #left > 0 and ("\n\nLeft out, because another addon places them: " .. table.concat(left, ", ") .. ".") or ""))
            flow:Footer()
        end
        nameBox:HookScript("OnTextChanged", function(self)
            name = self:GetText()
            if body:IsShown() then Paint() end
        end)
        hintBox:HookScript("OnTextChanged", function(self) hint = self:GetText() end)
        function paint.describe()
            if nameBox:GetText() ~= name then nameBox:SetText(name) end
            if hintBox:GetText() ~= hint then hintBox:SetText(hint) end
            Paint()
        end
    end

    -----------------------------------------------------------------------
    -- 3: other screens
    -----------------------------------------------------------------------
    do
        local body = flow:Body("screens")
        Lead(body, "What sits near an edge stays that far from the edge; what sits near the middle stays by the middle. "
            .. "At one UI scale, 1080p, 1440p and 4K look the same: only the screen's shape and UI scale change it.")
        local screens = C.Segmented(ctx, body, math.floor(width * 0.48), SCREENS, screen, function(v) screen = v paint.screens() end)
        U.Place(screens, body, 0, 46)
        local scales = C.Segmented(ctx, body, math.floor(width * 0.48), SCALES, scale, function(v) scale = v paint.screens() end)
        U.Place(scales, body, width - math.floor(width * 0.48), 46)
        local AREA_Y, AREA_H = 92, height - top - 114 - 92 - 40
        local stage = CreateFrame("Frame", nil, body)
        U.Place(stage, body, 0, AREA_Y, width, AREA_H)
        local scenes, frames = {}, {}
        local verdict = U.Text(body, "", "body", 0, AREA_Y + AREA_H + 12, width)
        verdict:SetMaxLines(2)
        function paint.screens()
            local aspect = 16 / 9
            for _, s in ipairs(SCREENS) do if s.value == screen then aspect = s.aspect end end
            local sh = scale == "yours" and UIParent:GetHeight() or 768 / tonumber(scale)
            local sw = sh * aspect
            local key = screen .. ":" .. scale
            for _, f in pairs(frames) do f:Hide() end
            if not scenes[key] then
                local holder = CreateFrame("Frame", nil, stage)
                holder:SetAllPoints()
                local scene = P.Scene(holder, ctx, false, sw, sh)
                local pw = math.floor(math.min(width - 12, (AREA_H - 12) * aspect))
                scene.Size(pw)
                scene.frame:SetPoint("CENTER")
                scenes[key], frames[key] = scene, holder
            end
            frames[key]:Show()
            local draft, warnings = L.Check(Entry(), sw, sh)
            scenes[key].Draw(draft)
            P.Deaden(scenes[key].frame)
            local label = ""
            for _, s in ipairs(SCREENS) do if s.value == screen then label = s.label end end
            verdict:SetText(#warnings == 0 and (label .. ": fits. Nothing new overlaps.")
                or (label .. ": " .. table.concat(warnings, "; ") .. "."))
            verdict:SetTextColor(ctx:Color(#warnings == 0 and "supportText" or "warning"))
        end
    end

    -----------------------------------------------------------------------
    -- 4: what happens now
    -----------------------------------------------------------------------
    do
        local body = flow:Body("done")
        local title = U.Text(body, "", "heading", 0, 8, width)
        local steps = {
            { "1", "Reload", "The game only saves your release to disk on a reload or logout." },
            { "2", "Ship it", "In the TwichUI folder run  tools/ship-layouts.sh  (or ask Claude to \"ship my layouts\")." },
            { "3", "Release TwichUI", "Commit the changed file and release as usual. Every player then has it in Layout Studio." },
        }
        for i, step in ipairs(steps) do
            local y = 52 + (i - 1) * 62
            U.Text(body, step[1] .. ".  " .. step[2], "controlLabel", 0, y, width)
            U.Text(body, step[3], "muted", 24, y + 22, width - 24):SetMaxLines(2)
        end
        local reload = U.Button(body, "Reload now", 0, 250, 180, function()
            if InCombatLockdown() then R.Print("That has to wait until you're out of combat.") return end
            ReloadUI()
        end, "primary", 34)
        function paint.done()
            local entry
            for _, row in ipairs(L.List()) do if row.id == stagedId then entry = row end end
            title:SetText(entry and ("\"" .. entry.entry.name .. "\": " .. STATE[entry.state] .. ".") or "")
            reload:SetShown(entry ~= nil and entry.state ~= "shipped")
        end
    end

    local function Refresh() flow:Paint() end
    return root, Refresh
end
