-- Receiving, as guided steps: invitation, contents, download, choose, apply, done. Nothing is downloaded before
-- it is accepted and nothing changes before Apply. Applying uses the same safeguards as before: plans that must
-- still match, a recovery copy before anything is replaced, imported profiles added rather than overwritten.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components

local function Clean(v, max) return (tostring(v or ""):gsub("[%c]", " "):sub(1, max or 200):gsub("|", "||")) end
local function Plural(n, one) return n == 1 and ("1 " .. one) or (n .. " " .. one .. "s") end
local function Art(name) return R.DesignTheme.Root .. "Sharing\\" .. name .. ".tga" end
local function Combat()
    if InCombatLockdown() then R.Print("that has to wait until you're out of combat.") return true end
end

local STEPS = { { key = "invite", label = "Invitation" }, { key = "contents", label = "Contents" },
    { key = "download", label = "Download" }, { key = "choose", label = "Choose" }, { key = "apply", label = "Apply" },
    { key = "done", label = "Done" } }
local ROWS = 7

local function Words(parent, text, role, x, y, width, lines)
    -- the flow's quiet lines are read, not glanced at: body size in the supporting color
    local fs = U.Text(parent, text, role == "muted" and "note" or role, x, y, width)
    fs:SetMaxLines(lines or 1)
    return fs
end
-- a column of icon rows: { title, detail, art }
local function Rows(parent, x, y, width, n)
    local rows = {}
    for i = 1, n do
        local top = y + (i - 1) * 52
        local icon = parent:CreateTexture(nil, "ARTWORK"); icon:SetSize(24, 24); icon:SetPoint("TOPLEFT", x, -(top + 6))
        rows[i] = { icon = icon, title = Words(parent, "", "body", x + 36, top, width - 36), detail = Words(parent, "", "muted", x + 36, top + 22, width - 36) }
    end
    return function(items)
        for i, row in ipairs(rows) do
            local item = items[i]
            row.icon:SetShown(item ~= nil); row.title:SetText(item and item[1] or ""); row.detail:SetText(item and item[2] or "")
            if item then row.icon:SetTexture(Art(item[3] or "SharingPackage-64")) end
        end
    end
end

-- api = { leave() }
function S.SharingReceive(ctx, view, width, api)
    local SH, ST, TC, ES = R.Share, R.Setups, R.TwichConfig, R.Ellesmere
    local sender, key, fixed, take, selection, newProfile, groupAt, failure, outcome
    local flow
    local function Repaint() if flow then flow:Paint() end end

    local function Reset()
        sender, key, fixed, take, selection, newProfile, groupAt, failure, outcome = nil, nil, {}, {}, {}, true, 0, nil, nil
        flow.skipped = {}
    end
    local function Incoming() return sender and SH.incoming[sender] end
    local function ReceivedKey()
        local inc = Incoming()
        local scope = inc and inc.offer and type(inc.offer.scope) == "string" and inc.offer.scope
        local k = "recv:" .. sender .. (scope and ("#" .. scope) or "")
        return ST.SourcePack(k) and k or ("recv:" .. sender)
    end
    local function Pack() return not S.reviewPrivacy and key and ST.SourcePack(key) or nil end
    local function From()
        for _, src in ipairs(ST.Sources()) do if src.key == key then return src.from end end
        return sender and SH.Short(sender) or "Sample friend"
    end

    -- what each part would do here, worked out again every time it is shown
    local function Parts()
        local pack = Pack()
        if not pack then return nil end
        local out = { names = {}, titles = {}, replace = {}, missing = {} }
        if pack.twichui then
            out.plan = TC.Plan(pack.twichui, { selection = selection })
        end
        for _, g in ipairs(ST.PackByAddon(pack)) do
            local effect = ST.ApplyEffect(g)
            if effect == "replace" or effect == "new" then
                out.titles[#out.titles + 1] = Clean(g.title, 40)
                if effect == "replace" then out.replace[#out.replace + 1] = Clean(g.title, 40) end
                for _, name in ipairs(g.tables) do out.names[#out.names + 1] = name end
            else out.missing[#out.missing + 1] = Clean(g.title, 40) end
        end
        if pack.eui then out.eui = ES.Plan(pack, From()) end
        out.editMode = pack.editMode
        out.pack = pack
        return out
    end
    local function Taking(p)
        local n = {}
        n.twichui = take.twichui and p.plan and p.plan.ok and p.plan.changed > 0 or false
        n.addons = take.addons and #p.names > 0 or false
        n.eui = take.eui and p.eui and p.eui.ok or false
        return n
    end
    local function Applicable(p)
        return (p.plan and p.plan.ok and p.plan.changed > 0) or #p.names > 0 or (p.eui and p.eui.ok) or false
    end
    local function NothingToApply()
        local inc = Incoming()
        if inc and inc.kind == "layout" then return true end
        local p = not S.reviewPrivacy and Parts()
        return p and not Applicable(p) or false
    end
    -- what a new set of parts starts ticked: additions yes, replacing another addon's settings only when asked
    local function Defaults()
        local p = Parts()
        if not p then return end
        take = { twichui = true, addons = #p.replace == 0, eui = true }
    end

    local function Stop(step)
        if S.reviewPrivacy then return nil end
        if not R:Enabled("setupSharing") then return "Turn on Sharing first." end
        local inc = Incoming()
        if (step == "invite" or step == "contents") and not (inc and inc.stage == "asking") then return "This invitation is no longer open." end
        if step == "download" then
            if not inc then return "The download is no longer running." end
            if inc.stage == "failed" then return Clean(inc.reason or "The download did not finish.", 200) end
            if inc.stage == "declined" then return "You declined this." end
            if inc.stage ~= "done" then return "Waiting for the download to finish." end
        end
        if step == "choose" then
            if inc and inc.kind == "layout" then return nil end
            local p = Parts()
            if not p then return "That setup is no longer stored." end
            local n = Taking(p)
            if Applicable(p) and not (n.twichui or n.addons or n.eui) then return "Choose at least one part to apply." end
        end
        if step == "apply" then
            if InCombatLockdown() then return "Wait until you're out of combat." end
            if failure then return Clean(failure, 300) end
        end
    end

    local function Apply()
        if S.reviewPrivacy or Combat() then return end
        local p = Parts()
        if not p then failure = "That setup is no longer stored." Repaint() return end
        if fixed.stamp ~= p.pack.created then failure = "That setup changed since you reviewed it. Go back and review it again." Repaint() return end
        local n = Taking(p)
        local done = {}
        failure = nil
        if n.twichui then
            local ok, report, extra = TC.Apply(p.pack.twichui, { selection = selection, from = From(), newProfile = newProfile, expect = fixed.expect })
            if not ok then failure = TC.Explain(report, extra) Repaint() return end
            done[#done + 1] = { "TwichUI settings applied", ("%s in \"%s\"%s"):format(Plural(report.changed, "setting"), Clean(report.profile or "?", 40),
                #report.reload > 0 and " · reload to finish" or ""), "SharingVerified-64" }
        end
        local imported
        if n.eui then
            local ok, why = ES.Apply(p.pack, p.eui.from, p.eui.dest)
            if ok then
                imported = true
                done[#done + 1] = { "EllesmereUI profile added", Clean(("\"%s\", now active"):format(p.eui.dest), 80), "SharingVerified-64" }
            else done[#done + 1] = { "EllesmereUI profile not imported", Clean(why, 120), "SharingFailed-64" } end
        end
        outcome = done
        if n.addons then
            done[#done + 1] = { "Addon settings replaced", Clean(table.concat(p.titles, ", "), 120), "SharingVerified-64" }
        end
        flow.skipped = { true, true, true, true, true }
        if n.addons or imported then
            -- these finish with a reload, which brings the player back to the last step
            ST.db.receiveDone = done
            if n.addons then ST:Queue("apply", p.names, key) else ReloadUI() end
            return
        end
        flow:Go(6)
    end

    local height = 800
    local painters = {}
    flow = S.Workflow(ctx, view, {
        width = width, height = height, steps = STEPS, final = "apply",
        message = Stop,
        primary = function(step)
            if step == "invite" then return "Review contents" end
            if step == "contents" then return "Accept download" end
            if step == "choose" then return NothingToApply() and "Finish" or "Review changes" end
            if step == "apply" then
                local p = not S.reviewPrivacy and Parts()
                local n = p and Taking(p)
                return n and (n.addons or n.eui) and "Apply and reload" or "Apply"
            end
            if step == "done" then return "Finish" end
            return "Continue"
        end,
        finish = function() Apply() end,
        complete = "done",
        note = function(step)
            if step == "invite" or step == "contents" then return "Left unanswered, it waits in your inbox until it expires." end
        end,
        -- leaving a receiving step never refuses or undoes anything, and the button says so
        cancelLabel = function(step)
            if step == "invite" or step == "contents" then return "Answer later" end
            if step == "download" then return "Close" end
            return "Not now"
        end,
        cancel = function() api.leave() end,
        entered = function(step) if painters[step] then painters[step]() end end,
    })
    -- the steps that act rather than just move on
    local plainNext = flow.Next
    function flow:Next()
        local step = self:Key()
        if Stop(step) then self:Paint() return end
        if step == "contents" then
            if S.reviewPrivacy then return end
            SH:Respond(sender, true, fixed.always or nil)
            flow.skipped = { true, true }
            self:Go(3)
            return
        end
        if step == "download" then
            key = ReceivedKey()
            Defaults()
            flow.skipped = { true, true, true }
            self:Go(4)
            return
        end
        if step == "choose" then
            if NothingToApply() then api.leave() return end
            local p = Parts()
            if not p then self:Paint() return end
            fixed.stamp = p.pack.created
            fixed.expect = p.plan and p.plan.ok and TC.PlanKey(p.plan) or nil
            failure = nil
        end
        if step == "done" then api.leave() return end
        plainNext(self)
    end

    -----------------------------------------------------------------------
    -- 1 · Invitation
    -----------------------------------------------------------------------
    local invite = flow:Body("invite")
    local card = U.Panel(invite, 0, 0, width, 210)
    local face = card:CreateTexture(nil, "ARTWORK"); face:SetSize(96, 96); face:SetPoint("TOPLEFT", 28, -28)
    local inviteTitle = Words(card, "", "title", 148, 46, width - 176)
    local inviteWhat = Words(card, "", "heading", 148, 86, width - 176)
    local inviteNote = Words(card, "Nothing has been downloaded or changed. Review what it holds first: you accept the download on the next step.", "muted", 148, 118, width - 176, 2)
    local function Decline()
        if S.reviewPrivacy then return end
        if Incoming() then SH:Respond(sender, false) end
        api.leave()
    end
    U.Button(invite, "Decline", width - 388, height - 96, 120, Decline, "secondary", 34)
    painters.invite = function()
        local inc = Incoming()
        local o = inc and inc.offer or {}
        inviteTitle:SetText((S.reviewPrivacy and "Sample friend" or Clean(SH.Short(sender or "?"), 30)) .. " wants to share with you")
        inviteWhat:SetText(Clean(o.label or inc and inc.kind == "layout" and "Layout package" or "TwichUI setup", 60))
        face:SetTexCoord(0, 1, 0, 1)
        face:SetTexture(R.DesignTheme.Utility("share", "brass", 64))
    end

    -----------------------------------------------------------------------
    -- 2 · Contents
    -----------------------------------------------------------------------
    local contents = flow:Body("contents")
    Words(contents, "What it holds", "title", 0, 8, width - 140)
    U.Button(contents, "Decline", width - 120, 6, 120, Decline, "secondary", 30)
    local offerRows = Rows(contents, 14, 60, width - 28, 4)
    local always = C.Check(ctx, contents, "Always download from this person without asking", false, function(v) fixed.always = v == true or nil end, false, { plain = true })
    U.Place(always, contents, 0, 300, 460)
    local after = Words(contents, "Downloading changes nothing. You choose what to apply afterwards.", "muted", 0, 344, width)
    painters.contents = function()
        local inc = Incoming()
        local o = inc and inc.offer or {}
        local items = {}
        if S.reviewPrivacy then items = { { "TwichUI settings", "Sample data" }, { "2 addons", "Sample data" } }
        elseif inc and inc.kind == "layout" then items = { { "Layout package", "It is stored, never installed for you." } }
        else
            if type(o.twichui) == "table" then items[#items + 1] = { "TwichUI settings", "You pick the features to take." } end
            local n = tonumber(o.addons) or 0
            if n > 0 then items[#items + 1] = { Plural(n, "addon setting"), "From other addons. Yours are backed up before any is replaced." } end
            if o.eui then items[#items + 1] = { "EllesmereUI profile", "Added as a new profile." } end
            if o.em then items[#items + 1] = { "Edit Mode layout", "You import it yourself." } end
            if #items == 0 then items[1] = { Clean(o.label or "TwichUI setup", 60), "Details are shown after the download." } end
        end
        offerRows(items)
        -- the trust choice follows the list it is about
        U.Place(always, contents, 0, 60 + math.min(4, #items) * 52 + 16, 460)
        U.Place(after, contents, 0, 60 + math.min(4, #items) * 52 + 60, width)
        always:SetValue(fixed.always == true)
    end

    -----------------------------------------------------------------------
    -- 3 · Download and check
    -----------------------------------------------------------------------
    local download = flow:Body("download")
    local headline = Words(download, "", "title", 0, 60, width)
    headline:SetJustifyH("CENTER")
    local bar, fill = C.Progress(ctx, download, width - 240, 22, { ctx:Color("accentText") }, 0, false)
    U.Place(bar, download, 120, 120)
    local amount = Words(download, "", "muted", 0, 152, width)
    amount:SetJustifyH("CENTER")
    local checks = Rows(download, math.floor(width / 2) - 150, 200, 320, 3)
    painters.download = function()
        local inc = Incoming()
        local stage = S.reviewPrivacy and "receiving" or inc and inc.stage or "failed"
        local who = S.reviewPrivacy and "Sample friend" or Clean(SH.Short(sender or "?"), 30)
        headline:SetText(stage == "done" and "Downloaded and checked" or stage == "failed" and "The download did not finish"
            or stage == "waiting" and ("Waiting for " .. who) or stage == "receiving" and ("Receiving from " .. who) or "Checking what arrived")
        local expected = inc and inc.expected or 0
        local fraction = stage == "done" and 1 or S.reviewPrivacy and .6 or expected > 0 and math.min(1, (inc.got or 0) / expected)
        bar:SetShown(fraction and true or false)
        if fraction then fill:SetValue(fraction * 100) end
        amount:SetText(fraction and stage == "receiving" and ("%d%%"):format(fraction * 100)
            or stage == "failed" and "Nothing was changed. Ask them to send it again; you will be asked first."
            or stage == "done" and "Nothing is applied yet." or "You can close this window; the download carries on.")
        local at = stage == "done" and 4 or (stage == "unpacking" or stage == "checking") and 2 or 1
        local items = {}
        for i, label in ipairs({ "Receive", "Check it arrived whole", "Store it, unapplied" }) do
            items[i] = { label, at == i and stage ~= "failed" and "Happening now" or at > i and "Done" or "", at > i and "SharingVerified-64" or stage == "failed" and i == at and "SharingFailed-64" or i == at and "SharingReceive-64" or "SharingPackage-64" }
        end
        checks(items)
    end

    -----------------------------------------------------------------------
    -- 4 · Choose how to apply
    -----------------------------------------------------------------------
    local choose = flow:Body("choose")
    local chooseTitle = Words(choose, "", "title", 0, 4, width)
    local parts = U.Panel(choose, 0, 46, 420, height - 160)
    local KIND = { { "twichui", "TwichUI settings" }, { "addons", "Other addons' settings" }, { "eui", "EllesmereUI profile" } }
    local kinds = {}
    for i, def in ipairs(KIND) do
        local k, y = def[1], 12 + (i - 1) * 104
        local check = C.Check(ctx, parts, def[2], false, function(v) take[k] = v == true; failure = nil; Repaint() end, false, { plain = true })
        U.Place(check, parts, 14, y, 390)
        check.note = Words(parts, "", "muted", 46, y + 32, 360, 4)
        kinds[k] = check
    end
    local editNote = Words(parts, "", "body", 14, 326, 392)
    local editBox = C.Input(ctx, parts, 272, "", function() end)
    U.Place(editBox, parts, 14, 352)
    editBox:HookScript("OnEditFocusGained", editBox.HighlightText)
    -- the game cannot write the clipboard: this selects the whole string, ready for Ctrl+C
    local editSelect = U.Button(parts, "Select to copy", 292, 352, 114, function() editBox:SetFocus(); editBox:HighlightText() end, "secondary", 30)
    local editHint = Words(parts, "Press Ctrl+C, then paste it in Edit Mode under Layouts, Import.", "muted", 14, 392, 392, 2)

    local detail = U.Panel(choose, 432, 46, width - 432, height - 160)
    local detailTitle = Words(detail, "", "heading", 14, 12, width - 760)
    local asNew = C.Check(ctx, detail, "Save as a new profile (recommended)", true, function(v) newProfile = v == true; Repaint() end, false, { plain = true })
    U.Place(asNew, detail, width - 432 - 320, 8, 306)
    local groupChecks, half = {}, math.floor((width - 460) / 2)
    for i = 1, 14 do
        local check
        check = C.Check(ctx, detail, "", true, function(v)
            if check.id then selection[check.id] = (v ~= true) and false or nil; failure = nil; Repaint() end
        end, false, { plain = true })
        U.Place(check, detail, 14 + ((i - 1) % 2) * half, 48 + math.floor((i - 1) / 2) * 34, half - 8)
        groupChecks[i] = check
    end
    local missingTitle = Words(detail, "", "body", 14, 300, width - 460)
    local missing = {}
    local link = C.Input(ctx, detail, width - 460, "", function() end)
    U.Place(link, detail, 14, 446)
    link:HookScript("OnEditFocusGained", link.HighlightText)
    for i = 1, 3 do
        local row = { text = Words(detail, "", "muted", 14, 328 + (i - 1) * 36, width - 620) }
        row.button = U.Button(detail, "Get link", width - 432 - 144, 322 + (i - 1) * 36, 130, function()
            link:SetText(row.url or ""); link:Show(); link:SetFocus(); link:HighlightText()
        end, "secondary", 28)
        missing[i] = row
    end
    detail:EnableMouseWheel(true)
    detail:SetScript("OnMouseWheel", function(_, delta) groupAt = math.max(0, groupAt - delta * 2); Repaint() end)

    painters.choose = function()
        local inc = Incoming()
        local p = not S.reviewPrivacy and Parts()
        chooseTitle:SetText(inc and inc.kind == "layout" and "Layout package stored"
            or p and not Applicable(p) and ("Nothing from " .. Clean(From(), 30) .. " can be applied here")
            or ("Choose what to apply from " .. Clean(From(), 30)))
        parts:SetShown(not (inc and inc.kind == "layout")); detail:SetShown(parts:IsShown())
        link:Hide()
        local has = p and { twichui = p.plan ~= nil, addons = #p.titles + #p.missing > 0, eui = p.eui ~= nil }
            or S.reviewPrivacy and { twichui = true, addons = true, eui = true } or {}
        for k, check in pairs(kinds) do
            check:SetValue(has[k] and (S.reviewPrivacy or take[k] == true) or false)
            check:SetEnabled(has[k] == true and not S.reviewPrivacy)
        end
        if p then
            kinds.twichui.note:SetText(not p.plan and "Not included." or not p.plan.ok and Clean(p.plan.why, 160)
                or p.plan.changed == 0 and "Yours already match." or Plural(p.plan.changed, "setting") .. " would change.")
            kinds.addons.note:SetText(not has.addons and "Not included." or #p.names == 0 and "None of these addons are active here."
                or Clean((#p.replace > 0 and "Replaces yours, which are backed up: " or "Adds settings for: ")
                    .. table.concat(#p.replace > 0 and p.replace or p.titles, ", "), 220))
            kinds.eui.note:SetText(not p.eui and "Not included." or p.eui.ok
                and Clean(("Adds the profile \"%s\" and switches to it. \"%s\" is kept."):format(p.eui.dest, p.eui.active or "?"), 180) or Clean(p.eui.why, 180))
            if not (p.plan and p.plan.ok and p.plan.changed > 0) then kinds.twichui:SetEnabled(false); kinds.twichui:SetValue(false) end
            if #p.names == 0 then kinds.addons:SetEnabled(false); kinds.addons:SetValue(false) end
            if not (p.eui and p.eui.ok) then kinds.eui:SetEnabled(false); kinds.eui:SetValue(false) end
        else
            for _, check in pairs(kinds) do check.note:SetText(S.reviewPrivacy and "Sample data" or "Not included.") end
        end
        local edit = p and p.editMode or nil -- p is false for the review sample
        editNote:SetShown(edit ~= nil); editBox:SetShown(edit ~= nil); editHint:SetShown(edit ~= nil); editSelect:SetShown(edit ~= nil)
        if edit then editNote:SetText("Edit Mode layout, imported by you"); if editBox:GetText() ~= edit then editBox:SetText(edit) end end

        -- the features to take
        local all = {}
        for _, g in ipairs(p and p.plan and p.plan.ok and p.plan.groups or {}) do
            if g.state == "changed" or selection[g.id] == false then all[#all + 1] = g end
        end
        if S.reviewPrivacy then
            for i, label in ipairs({ "Chat cleaning", "Class resource bars", "Notifications", "Camping bar" }) do
                all[i] = { id = "sample" .. i, label = label }
            end
        end
        groupAt = math.min(groupAt, math.max(0, math.ceil((#all - #groupChecks) / 2) * 2))
        detailTitle:SetText(#all > 0 and "Features to take" or "Nothing to choose here")
        -- the two panels end with what they hold rather than at the foot of the page
        local tall = math.max(edit and 440 or 330, 90 + math.ceil(math.min(#all, #groupChecks) / 2) * 34)
        local wantedAddons = p and #ST.SortedRecommended(p.pack) or 0
        if wantedAddons > 0 then tall = math.max(tall, 480) end
        tall = math.min(tall, height - 160)
        parts:SetHeight(tall); detail:SetHeight(tall)
        asNew:SetShown(#all > 0); asNew:SetValue(newProfile)
        for i, check in ipairs(groupChecks) do
            local g = all[groupAt + i]
            check:SetShown(g ~= nil)
            if g then
                check.id = g.id
                check:SetLabel(Clean(g.label, 26) .. (g.changes and #g.changes > 0 and ("  (" .. #g.changes .. ")") or ""))
                check:SetValue(selection[g.id] ~= false)
                check:SetEnabled(take.twichui == true or S.reviewPrivacy == true)
            end
        end
        -- addons they use that you do not have
        local wanted = {}
        for _, e in ipairs(p and ST.SortedRecommended(p.pack) or {}) do
            if e.state ~= "installed" then wanted[#wanted + 1] = e end
        end
        missingTitle:SetText(#wanted > 0 and (Plural(#wanted, "addon") .. " they use that you don't have" .. (#wanted > #missing and " (first " .. #missing .. ")" or "")) or "")
        for i, row in ipairs(missing) do
            local e = wanted[i]
            row.button:SetShown(e ~= nil); row.text:SetText(e and Clean(e.title, 60) .. (e.state == "off" and " · turned off" or "") or "")
            row.url = e and ST.AddonLink(e) or nil
        end
    end

    -----------------------------------------------------------------------
    -- 5 · Apply
    -----------------------------------------------------------------------
    local confirm = flow:Body("apply")
    Words(confirm, "Before anything changes", "title", 0, 8, width)
    U.Section(confirm, "What changes", 0, 56, width / 2 - 20)
    local changes = Rows(confirm, 0, 86, math.floor(width / 2) - 20, ROWS)
    U.Section(confirm, "What stays safe", math.floor(width / 2) + 10, 56, width / 2 - 20)
    local stays = Rows(confirm, math.floor(width / 2) + 10, 86, math.floor(width / 2) - 20, ROWS)
    painters.apply = function()
        local p = not S.reviewPrivacy and Parts()
        if not p then
            changes({ { "TwichUI settings", "Sample data" } }); stays({ { "Your current profile", "Sample data" } })
            return
        end
        local n, out, kept = Taking(p), {}, {}
        if n.twichui then
            out[#out + 1] = { Plural(p.plan.changed, "TwichUI setting"), Clean(newProfile and ("In a new profile copied from \"%s\""):format(p.plan.profile or "?")
                or ("In your profile \"%s\""):format(p.plan.profile or "?"), 90) }
            kept[#kept + 1] = newProfile and { Clean(("Profile \"%s\""):format(p.plan.profile or "?"), 60), "Left exactly as it is" }
                or { "One Undo", "Puts the replaced values back" }
            if not newProfile and p.plan.sharedWith > 0 then
                out[#out + 1] = { Plural(p.plan.sharedWith, "other character"), "Use this profile and change with it", "SharingWarning-64" }
            end
            if #p.plan.reload > 0 then out[#out + 1] = { "Needs a reload", Clean(table.concat(p.plan.reload, ", "), 90), "SharingWarning-64" } end
        end
        if n.addons then
            out[#out + 1] = { "Settings for " .. Plural(#p.titles, "addon"), Clean(table.concat(p.titles, ", "), 90) }
            kept[#kept + 1] = { "A backup of yours", "Restorable after the reload" }
        end
        if n.eui then
            out[#out + 1] = { "New EllesmereUI profile", Clean(("\"%s\", made active"):format(p.eui.dest), 90) }
            kept[#kept + 1] = { "Your EllesmereUI profiles", "None is overwritten" }
        end
        if n.addons or n.eui then out[#out + 1] = { "Your interface reloads", "To finish", "SharingWarning-64" } end
        if #p.missing > 0 then out[#out + 1] = { "Skipped: " .. Plural(#p.missing, "addon"), Clean(table.concat(p.missing, ", "), 90), "SharingWarning-64" } end
        kept[#kept + 1] = { "Imported reminders and rules", "Stay off until you turn them on" }
        kept[#kept + 1] = { "Personal data", "Lists, notes and history are never taken" }
        changes(out); stays(kept)
    end

    -----------------------------------------------------------------------
    -- 6 · Done
    -----------------------------------------------------------------------
    local finish = flow:Body("done")
    local doneTitle = Words(finish, "Applied", "title", 0, 8, width)
    local results = Rows(finish, 0, 60, width - 20, 5)
    local undo = U.Button(finish, "Undo the TwichUI settings", 0, 360, 260, function()
        if S.reviewPrivacy or Combat() then return end
        U.Confirm(S.Workspace(), "Put back the values the last TwichUI settings import replaced?", function()
            local ok = TC.Undo()
            doneTitle:SetText(ok and "Your TwichUI settings are back" or "That import can't be undone from this profile")
            Repaint()
        end, { title = "Undo", accept = "Undo" })
    end, "secondary", 32)
    local restore
    restore = U.Button(finish, "Restore my previous addon settings", 272, 360, 300, function()
        if S.reviewPrivacy or Combat() or not ST:HasBackup() then return end
        U.Arm(restore, "restore", "Restore my previous addon settings", "Click again to restore and reload", nil,
            function() ST:Queue("undo", ST:BackupNames()) end)
    end, "secondary", 32)
    local remove = U.Button(finish, "Remove from inbox", 584, 360, 200, function()
        local from = key and key:match("^recv:(.+)$")
        if S.reviewPrivacy or not from then return end
        U.Confirm(S.Workspace(), "Remove this received setup? Anything you already applied stays.", function()
            ST:RemoveReceived(from); api.leave()
        end, { title = "Remove", accept = "Remove" })
    end, "secondary", 32)
    painters.done = function()
        -- the sample shows each kind of result: applied, not applied, skipped and left for the player
        local items = outcome or {
            { "TwichUI settings applied", "12 settings · Sample data", "SharingVerified-64" },
            { "EllesmereUI profile not imported", "Sample reason", "SharingFailed-64" },
            { "Skipped 1 addon setting", "Sample addon is not installed", "SharingWarning-64" },
            { "Edit Mode layout: yours to import", "Paste it into the game's Edit Mode", "SharingWarning-64" },
        }
        results(items)
        -- "Applied" alone would hide anything left out
        local exceptions = false
        for _, item in ipairs(items) do
            if item[3] == "SharingFailed-64" or item[3] == "SharingWarning-64" then exceptions = true end
        end
        doneTitle:SetText(exceptions and "Applied, with exceptions" or "Applied")
        undo:SetShown(not S.reviewPrivacy and TC.UndoInfo() ~= nil)
        restore:SetShown(not S.reviewPrivacy and ST:HasBackup() and true or false)
        remove:SetShown(not S.reviewPrivacy and key ~= nil and key ~= "file")
    end

    local receive = {}
    -- an invitation that is still waiting for an answer
    function receive.Invite(from)
        Reset(); sender = from
        take = {}
        flow:Go(1, true)
    end
    -- a setup already downloaded
    function receive.Open(source)
        Reset(); key = source
        Defaults()
        flow.skipped = { true, true, true }
        flow:Go(4, true)
    end
    -- the last step, after the reload that finished it
    function receive.Done(done)
        Reset(); outcome = done
        -- the list was written before the reload: add what the reload then had to leave out
        local skipped = ST.report and ST.report.skipped
        if skipped and #skipped > 0 then
            outcome[#outcome + 1] = { "Skipped " .. Plural(#skipped, "addon setting"), Clean("Not installed, not enabled or not safe to replace: " .. table.concat(skipped, ", "), 120), "SharingWarning-64" }
        end
        flow.skipped = { true, true, true, true, true }
        doneTitle:SetText("Applied")
        flow:Go(6, true)
    end
    function receive.Paint() flow:Paint() end
    function receive.ReviewStep(step)
        Reset()
        local at = { invite = 1, contents = 2, download = 3, choose = 4, apply = 5, done = 6 }
        flow.skipped = {}
        flow:Go(at[step] or 1, true)
    end
    Reset()
    return receive
end
