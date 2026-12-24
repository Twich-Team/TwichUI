-- Owner-started presentation sweep. Uses only TwichUI view state and the native screenshot API.
local R = TwichUI
local TL = R.TestLab
local A = R.Adventure
local W = A and A.Window
local S = {}
TL.Adventure = S

local active, combined
local Live = TL.Live
local poses = {
    { "overview", "overview" }, { "group-finder", "groupFinder" },
    { "group-finder-preview", "groupFinder" }, { "group-finder-list-myself", "groupFinder" }, { "group-finder-upper-spire", "groupFinder" },
    { "journal", "journal", "overview" }, { "journal-bosses", "journal", "bosses" },
    { "journal-loot", "journal", "loot" }, { "journal-quests", "journal", "quests" },
    { "journal-map", "journal", "map" }, { "journal-preparation", "journal", "prep" },
    { "journal-history", "journal", "history" }, { "loot-index", "loot" },
    { "readiness", "readiness" }, { "player-journal", "players" }, { "run-history", "history" },
    { "progression", "progression" }, { "reputation", "reputation" },
    { "search", "overview" }, { "search-empty", "overview" }, { "small-window", "overview" },
    { "small-bosses", "journal", "bosses" }, { "small-loot", "loot" }, { "small-readiness", "readiness" },
    { "hall-bosses", "journal", "bosses" }, { "hall-map", "journal", "map" }, { "hall-quest-plan", "journal", "quests" },
    { "archive-naxxramas", "journal", "overview" }, { "watchers-rewards", "reputation" },
    { "gnomeregan-landscape", "journal", "overview" }, { "uldaman-landscape", "journal", "overview" },
    { "loot-player-record", "loot" }, { "loot-named-treasure", "loot" }, { "loot-tribute-potion", "loot" },
    { "quest-tree", "journal", "quests" }, { "small-quest-tree", "journal", "quests" },
    { "wailing-quest-planner", "journal", "quests" },
    { "ragefire-route", "journal", "map" }, { "loot-earlier-record", "loot" },
    { "tank-assist", "journal", "map" },
    { "loot-quest-starter", "loot" }, { "loot-assembly", "loot" }, { "loot-quest-reward", "loot" },
    { "deadmines-route", "journal", "map" }, { "maraudon-portraits", "journal", "bosses" },
    { "loot-shared-recipes", "loot" },
    { "dalaran-minimap", "journal", "map" }, { "onyxia-portrait", "journal", "bosses" },
    { "wailing-route", "journal", "map" }, { "stockade-route", "journal", "map" },
    { "journal-warm-overview", "journal", "overview" }, { "scholomance-portraits", "journal", "bosses" },
    { "loot-quest-objective", "loot" },
    { "compact-tank-assist", "journal", "map" }, { "compact-wailing-guide", "journal", "map" },
    { "sunken-temple-verified-portrait", "journal", "bosses" },
    { "tank-gnomeregan-transition", "journal", "map" }, { "tank-alcaz-sequence", "journal", "map" },
    { "tank-scarlet-wings", "journal", "map" },
}
function S.PoseCount() return #poses end

local function Readiness(t)
    local _, profile, suggested = A.Readiness.Current()
    local e = A.Readiness.Evaluate(profile)
    local state, _, score = A.UI.ReadinessState(e)
    t:Fact("profile", suggested and "suggested" or "saved")
    for _, inst in ipairs(A.Content.Available()) do
        if inst.kind == "raid" then t:Check(inst.id == 249 or inst.id == 2981 or inst.id == 3052, "only live raids enter preparation") end
    end
    t:Fact("readiness.state", state)
    t:Fact("readiness.score", score or "unavailable")
    t:Check(e.shoppingRequired + e.shoppingOptional == #e.shop, "shopping counts classify each item type")
    for _, row in ipairs(e.shop) do
        t:Check(type(row.need) == "boolean", "shopping carries the item's mandatory or optional status")
    end
    t:Check((e.unknownRequired or 0) == 0 or not score, "unavailable mandatory checks withhold the score")
    local ldb = LibStub:GetLibrary("LibDataBroker-1.1", true)
    local broker = ldb and ldb.GetDataObjectByName and ldb:GetDataObjectByName("TwichUI Readiness")
    t:Fact("broker", broker and "registered" or "unavailable")
    if broker then
        t:Check(type(broker.icon) == "string" and broker.icon:find("broker-readiness.tga", 1, true), "broker shield path")
        t:Check((e.unknownRequired or 0) == 0 or broker.text == state, "broker pending text")
    end
end

local function OpenMeasured(t, page, arg, label)
    local phase = W.pages[page].host and "warm" or "cold"
    local prefix = label .. ".open." .. phase
    local timing
    if page == "journal" then
        local tab = arg and arg.tab
        local deferred = phase == "cold" and tab ~= "overview" or A.Journal.tabBuilders and A.Journal.tabBuilders[tab] ~= nil
        t:Fact(label .. ".tab", deferred and "first build" or "ready")
        timing = { now = TL.Runner.Now, record = function(stage, ms)
            t:Fact(prefix .. "." .. stage .. ".ms", ("%.2f"):format(ms))
        end }
    end
    local started = TL.Runner.Now()
    local open = W.Open(page, arg, true, timing)
    t:Fact(prefix .. ".ms", ("%.2f"):format((TL.Runner.Now() - started) * 1000))
    if page == "journal" and phase == "cold" and arg.tab == "overview" then
        for _, tab in ipairs({ "bosses", "loot", "quests", "map", "prep", "history" }) do
            t:Check(type(A.Journal.tabBuilders[tab]) == "function", tab .. " waits for its first visit")
        end
    end
    return open
end

local function CheckFinder(t)
    local finder = R.GroupFinder
    local frame, model = finder.Window.frame, finder.Model
    local preference = model.GetOption("myRole")
    if not t:Check(frame and frame.myRoles and frame.myRoles[preference].twichSelected, "My Role shows the saved selection") then return end
    t:Check(frame.myRoles.TANK.art:GetTexture() and frame.myRoles.HEALER.art:GetTexture() and frame.myRoles.DAMAGER.art:GetTexture(),
        "Tank, Healer and Damage controls have rendered textures")
    local page = W.pages.groupFinder.host
    if page.suggestionsButton:IsVisible() then
        local shelf, snapshot, expanded = page.suggestionShelf, finder.snapshot, page.suggestionShelf:IsShown()
        page.suggestionsButton:Click()
        t:Check(shelf:IsShown() ~= expanded and finder.snapshot == snapshot,
            "the optional recommendation shelf changes space without replacing search results")
        page.suggestionsButton:Click()
    end
    if finder.state == "idle" and finder.Window.frame then
        local count = finder.Window.frame.count
        local text = count:GetText()
        t:Check(not count:IsShown() and (text == nil or text == ""), "idle Group Finder hides the result count")
        t:Fact("finder.idle.count", count:IsShown() and "visible" or "hidden")
    end
    local inst, fit = A.GroupLevelFit({ activityName = "Wailing Caverns" }, 14)
    t:Check(inst and fit and fit:find(W.LevelText(inst):match("%d+.*"), 1, true), "Group Finder matches the Journal range")
    local scope = inst and W.ActivitiesFor(inst)
    if scope and next(scope) then
        local snapshot = finder.snapshot
        finder.SetContextActivities(scope)
        local detail = frame.detail
        t:Check(detail.hero:IsVisible() and detail.title:GetText() == inst.name and detail.journal:IsVisible()
            and not detail.whisper:IsShown() and finder.snapshot == snapshot,
            "scoping a dungeon previews its contextual actions without contacting a listing or replacing results")
        finder.ClearContext()
    end
end

local function CheckLoot(t)
    local boss = A.Content.Boss(A.Content.Instance(33), "Razorclaw the Butcher")
    local recorded = A.Loot.Search({ item = 253940, instance = 33, boss = boss.key, browse = true })
    t:Check(#recorded == 1 and recorded[1].provenance == "communityobserved"
        and recorded[1].sourceDetails.observer == "Forever Drop Rate", "the leveling recipe retains its independently reported boss source")
    for _, row in ipairs(A.Loot.Search({ item = 14148 })) do
        if row.expected and row.info.state == "mismatch" then
            t:Check(row.provenance ~= "observed" and not A.Loot.Upgrade(row, A.Recommend.Level()), "ID conflict has no credited drop or upgrade")
            t:Fact("item.14148.client", row.info.name)
        end
    end
end

local function CheckMapEntrance(t, key)
    local journal, pin = A.Journal, A.Journal.map.entrancePin
    local approach = journal.map.approach
    local _, _, source = journal.ApproachPoint(journal.selected, approach and approach[1])
    t:Fact(key .. ".entrance", source or "no exact position")
    t:Check(pin:IsShown() == (source ~= nil) and pin.source == source,
        "an entrance marker belongs only to the verified exterior position")
end

local function ReviewedMinimapBuild(t, key)
    if not GetBuildInfo then return false end
    local version, build = GetBuildInfo()
    version, build = A.Ids.Plain(version), A.Ids.Plain(build)
    if type(version) ~= "string" or type(build) ~= "number" and type(build) ~= "string" then return false end
    local fingerprint = version .. "." .. build
    t:Fact(key .. ".map-build", fingerprint)
    return A.Reference.instanceMinimapBuilds[fingerprint] == true
end

local lootChecks = {
    ["loot-player-record"] = { instance = 34, item = 252814, provenance = "communityobserved", source = "Bazil Thredd" },
    ["loot-tribute-potion"] = { instance = 429, item = 13444, provenance = "communityobserved", source = "Gordok Tribute Chest" },
    ["loot-named-treasure"] = { instance = 429, item = 18414, provenance = "foreverreference", source = "Knot Thimblejack's Cache" },
    ["loot-earlier-record"] = { instance = 36, item = 273086, provenance = "historicalobserved", source = "Gilnid", polestar = true },
    ["loot-quest-starter"] = { instance = 2998, item = 270866, provenance = "foreverreference", source = "Relic Guardian",
        questStarter = 95664 },
    ["loot-assembly"] = { instance = 209, item = 9372, provenance = "foreverreference", source = "Assemble from drops",
        assembly = true },
    ["loot-quest-objective"] = { instance = 3065, item = 274286, provenance = "foreverreference", source = "Durgen Dirgehammer",
        questObjective = true },
    ["loot-quest-reward"] = { instance = 230, item = 270119, provenance = "communityobserved", source = "The Last Element",
        kind = "quest" },
    ["loot-shared-recipes"] = { instance = 90, item = 251353, provenance = "foreverreference", source = "Shared recipe pool", shared = true },
}

local function RunPose(t, number, pose)
    if not active then t:Skip("Start through /tuilab adventure.") end
    if number > 1 and not W.IsShown() then TL.Runner.Stop("Adventure Center closed"); return end
    local key, page, tab = unpack(pose)
    local arg = tab and { instance = 389, tab = tab } or nil
    if key:find("^hall%-") then arg.instance = 3065 end
    if key == "hall-quest-plan" then arg.questID = 96403 end
    if key == "archive-naxxramas" then arg.instance = 533 end
    if key == "watchers-rewards" then arg = { faction = 2819 } end
    if key == "gnomeregan-landscape" then arg.instance = 90 end
    if key == "deadmines-route" then arg.instance = 36 end
    if key == "wailing-route" then arg.instance = 43 end
    if key == "wailing-quest-planner" then arg.instance, arg.questID = 43, 914 end
    if key == "compact-wailing-guide" then arg.instance = 43 end
    if key == "stockade-route" then arg.instance = 34 end
    if key == "dalaran-minimap" then arg.instance = 2959 end
    if key == "tank-gnomeregan-transition" then arg.instance = 90 end
    if key == "tank-alcaz-sequence" then arg.instance = 2994 end
    if key == "tank-scarlet-wings" then arg.instance = 189 end
    if key == "onyxia-portrait" then arg.instance = 249 end
    if key == "scholomance-portraits" then
        arg.instance = 289
        arg.boss = "289:17" -- Saved before the encounter alias was folded.
    end
    if key == "sunken-temple-verified-portrait" then
        arg.instance = 109
        arg.boss = A.Content.Boss(A.Content.Instance(109), "Atal'ai Defenders").key
    end
    if key == "maraudon-portraits" then
        arg.instance, arg.boss = 349, A.Content.Boss(A.Content.Instance(349), "Razorlash").key
    end
    if key == "uldaman-landscape" then arg.instance = 70 end
    if page == "loot" then arg = { instance = 389, reset = true } end
    local lootCheck = lootChecks[key]
    if lootCheck then arg = { instance = lootCheck.instance, item = lootCheck.item, kind = lootCheck.kind, reset = true } end
    local questTree = key == "quest-tree" or key == "small-quest-tree"
    if questTree then arg.questID, arg.questTree = 5761, true end
    if key == "small-bosses" then arg.boss = A.Content.Boss(A.Content.Instance(389), "Taragaman the Hungerer").key end
    local itemRequests = A.Items.requests
    if not t:Check(OpenMeasured(t, page, arg, key) and W.page == page, "page opened") then return end
    local frame = W.Frame()
    if key == "group-finder-upper-spire" then
        local finder = R.GroupFinder
        local api = C_LFGList and C_LFGList.GetAvailableActivities
        local list = finder.Data.Call(api, 2)
        local nativeUpper
        if type(list) == "table" then
            for _, id in ipairs(list) do
                if finder.Data.Plain(id) == 837 then nativeUpper = true; break end
            end
        end
        t:Fact("finder.upper-spire.native-available", nativeUpper and "yes" or "not reported")
        if nativeUpper then
            local upper, lower = A.Content.Instance(1229), A.Content.Instance(229)
            t:Check(W.ActivitiesFor(upper)[837] == true and not W.ActivitiesFor(lower)[837], "native Upper Spire matches the correct wing")
            t:Check(W.FindGroups(upper) and finder.filters.activities[837] == true, "Upper Spire is the contextual dungeon scope")
            local scope = finder.Window.frame.activities
            local info = finder.Data.Call(C_LFGList.GetActivityInfoTable, 837)
            local name = type(info) == "table" and (finder.Data.Plain(info.fullName) or finder.Data.Plain(info.shortName))
            t:Check(type(name) == "string" and scope.text:GetText() == name:gsub("|", "||"),
                "Upper Spire scope shows the native activity name")
            scope:Click()
            local option = finder.Window.controls and finder.Window.controls["dungeon-837"]
            t:Check(option and option:IsVisible(), "Dungeon Scope offers native Upper Spire")
            local menu = finder.Window.popup
            if menu and type(name) == "string" then
                menu.search:SetText(name)
                t:Check(not menu.searchHint:IsShown(), "entered text hides the Dungeon Scope placeholder")
                menu.search:SetText("")
                t:Check(menu.searchHint:IsShown(), "clearing the picker restores its placeholder")
            end
        end
        local clips = Live.Layout(t, frame, finder.Window.frame, key)
        Live.Capture(t, number, key, clips, function() return W.IsShown() and W.page == "groupFinder" end, true)
        return
    end
    if key == "group-finder-list-myself" then
        local finder = R.GroupFinder
        local window = finder.Window
        local tab = window.frame.tabs.listing
        if not t:Check(tab and tab:IsVisible(), "List Myself is visible in Group Finder") then return end
        local hasEntry = C_LFGList and C_LFGList.HasActiveEntryInfo
        local before = finder.Data.Call(hasEntry)
        active.finderListing = window
        tab:Click()
        local editor = window.frame.listing
        if not t:Check(window.IsListingShown() and tab.twichSelected, "List Myself opens and selects its own panel") then return end
        t:Yield()
        local view = finder.Listing.Get()
        local state = editor.state:GetText()
        local hasListing = view.listing ~= nil
        t:Fact("finder.listing.status", view.status)
        t:Check(state == (hasListing and "Listing active" or view.status == "empty" and "No active listing"
            or "Listing status unavailable"), "listing status matches the readable client state")
        t:Check((editor.elapsed:GetText() or "") ~= "" or not hasListing, "an active listing shows elapsed time")
        t:Check(editor.remove:IsShown() == hasListing and editor.publish:IsEnabled() == view.canPublish,
            "listing actions reflect the current state and permissions")
        t:Check(editor.party:IsVisible() and (editor.party:GetText() or "") ~= "", "listing shows readable party activity")
        for _, control in ipairs({ editor.dungeons, editor.roles.TANK, editor.roles.HEALER, editor.roles.DAMAGER,
            editor.publish, editor.notesButton, editor.reset, editor.remove }) do
            if control:IsVisible() then
                t:Check(control:GetLeft() >= editor:GetLeft() - 1 and control:GetRight() <= editor:GetRight() + 1
                    and control:GetBottom() >= editor:GetBottom() - 1 and control:GetTop() <= editor:GetTop() + 1,
                    "visible listing control fits the editor")
                t:Check(not control.text.IsTruncated or not control.text:IsTruncated(), "visible listing action label fits")
            end
        end
        local clips = Live.Layout(t, frame, editor, key)
        Live.Capture(t, number, key, clips, function() return W.IsShown() and window.IsListingShown() end, true)
        local after = finder.Data.Call(hasEntry)
        t:Check((before == nil or after == nil or before == after) and not (LFGParentFrame and LFGParentFrame:IsShown()),
            "review leaves native listing presence and native window visibility alone")
        window.CloseListing()
        t:Check(not window.IsListingShown(), "closing the editor restores the finder")
        active.finderListing = nil
        return
    end
    if key == "group-finder-preview" then
        local finder = R.GroupFinder
        local snapshot, selected = finder.snapshot, finder.selected
        local preview = finder.Window.ShowPreview()
        active.finderPreview = preview
        t:Fact("finder.preview.data", "synthetic party and ratings rendered by the native client")
        t:Check(preview and preview:IsVisible(), "Group Finder preview opens")
        for i, role in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
            preview.role[i]:Click()
            t:Check(preview.sample and preview.sample.role == role, role .. " sample can be selected")
        end
        preview.role[2]:Click()
        local example = finder.Window.MemberTooltip(preview.sample, { record = true, rating = preview.sample.rating, runs = preview.sample.runs })
        t:Check(example and example:find("Specialization · Holy", 1, true) and example:find("2/5", 1, true), "preview uses the real member tooltip formatter")
        local composition = preview.composition
        local tank, healer = composition.slots[1], composition.slots[2]
        t:Check(#composition.entries == 5 and composition.complete, "the sample renders all five known slots")
        t:Check(healer.open:IsShown() and not tank.open:IsShown() and healer.icon:GetAlpha() < tank.icon:GetAlpha(),
            "open and occupied slots have distinct badge and icon treatments")
        local width = tank.icon:GetWidth()
        t:Fact("finder.preview.icon-width", ("%.2f"):format(width))
        t:Fact("finder.preview.tank-art", tank.icon.finderArt)
        t:Fact("finder.preview.healer-art", healer.icon.finderArt)
        t:Fact("finder.preview.tank-alpha", ("%.2f"):format(tank.icon:GetAlpha()))
        t:Fact("finder.preview.healer-alpha", ("%.2f"):format(healer.icon:GetAlpha()))
        t:Check(math.abs(width - composition.badgeSize) < .25 and composition.badgeSize >= 34,
            "party composition shows full-size square role artwork")
        t:Check(tank.icon:GetTexture() ~= nil and healer.icon:GetTexture() ~= nil,
            "open and occupied role artwork both receive textures")
        local embedded = finder.Window.frame
        t:Check(embedded.myRoles.TANK.art:IsVisible() and embedded.myRoles.TANK.art:GetWidth() >= 25
            and embedded.tabs.groups.icon:IsVisible() and embedded.tabs.players.icon:IsVisible(),
            "the dashboard shows illustrated mode and personal role controls")
        local filters, model = { needsRole = true }, finder.Model
        local listing = { solo = false, capacity = 5, numMembers = 3, filled = { TANK = 1, DAMAGER = 2 }, openings = { HEALER = 1, DAMAGER = 1 } }
        local _, complete = model.RoleSlots(listing, false)
        t:Check(not complete and model.Matches(listing, filters, "groups", {}, "HEALER")
            and not model.Matches(listing, filters, "groups", { advertised = { HEALER = true } }, "TANK"),
            "local role preference drives matching and unknown counts keep their fallback")
        preview.refresh:Click()
        t:Check(preview.indicator:GetText() == "Updating…", "preview shows update activity")
        t:Check(finder.snapshot == snapshot and finder.selected == selected, "preview leaves live listings and selection alone")
        t:Wait(1)
        t:Check(preview.notice:IsVisible() and preview.notice.text:GetText() == "Review 1 new recruit",
            "the same review action appears after a sample update finishes")
        local previewClips = Live.Layout(t, preview, preview, key)
        Live.Capture(t, number, key, previewClips, function() return preview:IsVisible() end)
        preview.notice:Click()
        t:Check(not preview.notice:IsShown() and finder.snapshot == snapshot and finder.selected == selected,
            "review dismisses the demo notice without touching live listings")
        preview:Hide(); active.finderPreview = nil
        return
    end
    if tab then t:Check(A.Journal.tab == tab and A.Journal.panels[tab]:IsVisible(), "requested journal tab visible") end
    if key == "sunken-temple-verified-portrait" then
        local probe = frame.portraitInventoryProbe or frame:CreateTexture(nil, "ARTWORK")
        frame.portraitInventoryProbe = probe
        probe:Hide()
        for _, case in ipairs({ { 109, "Atal'ai Defenders", "Gasher" }, { 109, "Wardens of the Dream", "Weaver" },
            { 3001, "Ravasaur Hunters", "Tor'Rel" }, { 230, "Ring of Law", "Gorosh the Dervish" },
            { 230, "The Vault", "Watchman Doomgrip" } }) do
            local inst = A.Content.Instance(case[1])
            local boss = A.Content.Boss(inst, case[2])
            local record = boss and A.Reference.portraits[inst.id][A.Content.Normalize(boss.name)]
            t:Check(record and record[4] == case[3] and record[1] > 0, "pins a verified representative member for " .. case[2])
            if boss and SetPortraitTextureFromCreatureDisplayID then
                t:Check(A.UI.EncounterPortrait(probe, boss, inst) == "client" and probe.encounterMember == case[3],
                    "client accepts the represented member portrait for " .. case[2])
            end
        end
        probe:SetTexture(nil)
    end
    local newRoute = key == "tank-gnomeregan-transition" or key == "tank-alcaz-sequence" or key == "tank-scarlet-wings"
    if key == "compact-tank-assist" or key == "compact-wailing-guide" or newRoute then
        local inst = A.Journal.selected
        local pop = A.Routing.ShowPopout(inst)
        if not t:Check(pop and pop:IsVisible(), "opens the standalone map") then return end
        W.Hide()
        t:Yield()
        t:Check(pop.view:GetHeight() > pop:GetHeight() * .6, "map occupies most of the standalone window")
        t:Check(pop.panel.play:IsVisible() and pop.panel.back:IsVisible() and pop.panel.next:IsVisible(), "playback controls sit in the visible footer")
        t:Check(pop.panel.caption:IsVisible() and pop.panel.caption:GetParent() == pop.panel.play:GetParent(),
            "step text draws on the same footer layer as the playback controls")
        t:Check(not pop.player:IsShown(), "outside the displayed dungeon never shows a live marker")
        pop.zoomIn:Click()
        t:Check(pop.zoom == 1.25, "zoom button changes the shared canvas transform")
        pop.panX = 10000
        pop:Transform()
        t:Check(pop.panX < 10000 and pop.panX >= 0, "panning is bounded to the map's edges")
        pop.fit:Click()
        t:Check(pop.panX == 0 and pop.panY == 0 and pop.zoom == 1, "fit resets zoom and pan")
        pop.panel.next:Click()
        if newRoute then
            local panel = pop.panel
            t:Check(panel.plan and #panel.StopChoices() == #panel.points,
                "standalone map provides every reviewed route stop")
            if key == "tank-gnomeregan-transition" then
                local change
                for i, point in ipairs(panel.points) do if point.toFloor == 227 then change = i; break end end
                if not t:Check(change and change > 1, "the plan contains the entrance-to-Dormitory transition") then return end
                panel:ChooseStop(change)
                t:Check(pop.floor and pop.floor[1] == 226 and panel.points[change].toFloor == 227
                    and panel.play:GetText() == "Continue", "a visible stop names the next authentic floor")
                if panel.mode:find("^mapped:") then
                    local leg = A.Routing.PreviewLeg(panel.points, change - 1, pop.canvas:GetWidth(), pop.canvas:GetHeight())
                    t:Check(leg and leg.length > 0 or panel.points[change].pin and panel.points[change - 1].pin,
                        "the transition has map-anchored approach stops")
                end
                panel.play:Click()
                t:Check(pop.floor and pop.floor[1] == 227 and panel.step == change + 1, "Continue opens the next authentic floor")
                panel:ChooseStop(change)
            elseif key == "tank-alcaz-sequence" and pop.atlasArt then
                t:Check(panel.plan and panel.plan.approximate and pop.floor[1] == 1029941,
                    "the upper prison displays its illustrated chart and a labeled approximate route")
                local transition, wrex
                for i, point in ipairs(panel.points) do
                    if point.name == "Overseer Wrex" then wrex = i end
                    if point.toFloor == 1029942 then transition = i; break end
                end
                if t:Check(wrex, "the mapped route reaches Overseer Wrex before changing floors") then
                    panel:ChooseStop(wrex)
                    local note = panel.note:GetText()
                    t:Check(panel.note:IsVisible() and note and note:find("Wrex's three side rooms", 1, true) == 1,
                        "the upper prison map presents the side-room pull plan in its guidance pane")
                end
                if t:Check(transition, "the security passage links the two reviewed prison charts") then
                    panel:ChooseStop(transition)
                    panel.play:Click()
                    t:Check(pop.floor and pop.floor[1] == 1029942 and pop.atlasArt,
                        "the transition opens the maximum security illustration")
                end
            elseif key == "tank-alcaz-sequence" then
                t:Check(pop.stops:IsVisible() and not pop.canvas:IsShown() and pop.stops.data == panel.points,
                    "when the interior is unavailable the map viewport displays an interactive route instead of a blank map")
                if pop.backdrop then
                    pop.approachToggle:Click()
                    t:Check(pop.canvas:IsShown() and not pop.stops:IsShown(), "the route can switch to the separately labeled approach")
                    pop.approachToggle:Click()
                end
                panel:ChooseStop(5)
                t:Check(panel.points[5].kind == "passage" and not panel.points[5].x
                    and panel.play:GetText() == "Continue", "the security passage pauses offline playback without drawing an unsupported trace")
                panel.play:Click()
                t:Check(panel.step == 6, "the passage continues to the next encounter")
                pop.stops:ScrollTo(8)
                pop.stops.rows[8 - pop.stops.offset]:Click()
                t:Check(panel.points[8].quest == 96335 and panel.points[9].boss,
                    "Mason's exact quest precedes the key drop")
            else
                local choices = A.RouteData.MappedChoices(inst)
                if #choices > 0 then
                    t:Check(#choices == 4 and choices[2].title == "Library" and choices[4].title == "Cathedral",
                        "the selector offers all four separately mapped wings")
                    for _, choice in ipairs(panel.RouteChoices()) do
                        if choice.text == "Armory" then choice.action(); break end
                    end
                    t:Check(pop.floor and pop.floor[1] == 304 and panel.plan.coverage == "waypoints"
                        and panel.previewLeg and panel.previewLeg.length > 0, "Armory opens its authentic overhead with a mapped route")
                else
                    pop.stops:ScrollTo(9)
                    pop.stops.rows[9 - pop.stops.offset]:Click()
                    t:Check(panel.points[9].kind == "passage" and panel.points[5].name:find("Library", 1, true)
                        and panel.points[11].name:find("Cathedral", 1, true), "the stop picker can enter the correct Scarlet wing directly")
                    t:Check(panel.note:GetText():find("Scarlet Key", 1, true) and not panel.points[9].x,
                        "Armory entry describes the key and leaves unverified coordinates empty")
                end
            end
            t:Fact("route." .. arg.instance .. ".stops", #panel.points)
        elseif key == "compact-wailing-guide" then
            t:Check(pop.panel.plan.coverage == "landmarks" and not pop.floor,
                "Wailing provides an overhead guide with a landmark-based route")
            local overhead = A.Journal.InstanceMinimap(inst)
            if ReviewedMinimapBuild(t, key) then
                t:Check(overhead and #overhead[3] == 47 and pop.backdrop == overhead and pop.panel.plan.partialGeometry,
                    "a reviewed build must render the exact Wailing art and reviewed segments")
                local atlas = A.Cartography.Art(inst.instance, overhead)
                if atlas then
                    t:Check(pop.atlasArt == atlas and pop.atlasTexture:IsVisible(),
                        "standalone map uses the registered illustrated chart")
                    local binding = pop.positionBinding
                    t:Check(binding and binding.floor == overhead[1] and binding.world and binding.world.artworkKey == atlas.art,
                        "Wailing position is calibrated to the illustrated chart for this build")
                    t:Check(not pop.playerX and not pop.playerY, "an open preview outside the instance has no player marker")
                else
                    t:Check(not pop.positionBinding, "the older overhead has no advertised position calibration")
                end
            end
            if overhead then
                t:Check(pop.backdrop and #pop.backdrop[3] == 47 and pop.panel.plan.landmarkFloor == 43,
                    "Wailing uses the complete build-pinned overhead with separately evidenced landmarks")
                t:Check(pop.panel.markers[1] and pop.panel.markers[1]:IsVisible(), "observed boss locations appear on the overhead map")
                if t:Check(pop.panel.plan.partialGeometry, "the observed overhead supports reviewed corridor segments") then
                    pop.panel:ChooseStop(6)
                    t:Check(pop.panel.previewLeg and #pop.panel.previewLeg > 2, "the Pythas-to-Skum preview follows the reviewed turns")
                    local lines = pop.panel.mapPainter:Counts()
                    t:Check(lines > 0 and pop.panel.activeArrowCount >= 2, "the active walk has a visible outline and repeated directions")
                    local bossMarker = pop.panel.markers[6]
                    local skull = pop.routeSkullProbe or pop:CreateTexture(nil, "ARTWORK")
                    pop.routeSkullProbe = skull
                    skull:Hide(); skull:SetTexture(R.PATH .. [[media\reminders\gallery\reminder-curse-skull-small.tga]])
                    t:Check(bossMarker and bossMarker:IsVisible() and bossMarker.point.boss and skull:GetTexture()
                        and bossMarker.icon:GetTexture() == skull:GetTexture(),
                        "the selected encounter uses the rendered skull marker")
                    pop.panel:ChooseStop(8)
                    t:Check(A.Routing.PreviewLeg(pop.panel.points, 8, 100, 100).length == 0
                        and pop.panel.previewLeg[1][1] ~= pop.panel.points[8].x and pop.panel.play:GetText() == "Continue",
                        "the jump has a pause and starts its preview only after the landing")
                    pop.panel:ChooseStop(12)
                    t:Check(#pop.panel.previewLeg == 8 and pop.panel.play:GetText() == "Continue",
                        "the water-drop cue resumes at the central stream without a diagonal shortcut")
                    pop.panel:ChooseStop(13)
                    t:Check(#pop.panel.previewLeg == 13, "the escort stage can preview the actual corridor to Mutanus")
                    pop.panel:ChooseStop(6)
                end
            end
        else
            t:Check(pop.panel.plan.coverage == "waypoints" and pop.floor[1] == 213 and pop.panel.markers[1]:IsShown(),
                "Ragefire uses the authentic floor and mapped stops")
        end
        local clips = Live.Layout(t, pop, pop, key)
        Live.Capture(t, number, key, clips, function() return pop:IsVisible() end)
        A.Routing.ClosePopout()
        W.Open("journal", arg, true)
        return
    end
    local hit
    if key == "hall-bosses" then
        local instance = A.Journal.selected
        t:Check(A.Content.Boss(instance, "Infurnus") ~= nil, "Hall has the current encounter identity")
        local known, placeholders = 0, 0
        for _, row in ipairs(A.Journal.bossList.rows) do
            if row:IsVisible() and row.medal.encounterPortrait == "placeholder" then placeholders = placeholders + 1
            elseif row:IsVisible() then known = known + 1 end
        end
        t:Fact("hall.portraits.known", known)
        t:Fact("hall.portraits.placeholder", placeholders)
        t:Check(type(SetPortraitTextureFromCreatureDisplayID) ~= "function" or known == 4,
            "portrait API accepts the four Hall encounter displays")
    elseif key == "hall-map" or key == "dalaran-minimap" then
        local map = A.Journal.map
        t:Check(map.data or map.minimap or map.approach or map.empty:IsVisible(), "map shows client tiles or an explanation")
        local mapped = map.data and map.data.mapped and map.data
        t:Fact(key .. ".source", mapped and "native overhead composition" or map.data and "floor plan"
            or map.minimap and "native minimap" or map.approach and "entrance" or "guidance")
        if key == "hall-map" then
            t:Check(A.Journal.ApproachMap(A.Journal.selected) == 1455, "Hall entrance uses the Ironforge map")
        end
        local overhead = A.Journal.InstanceMinimap(A.Journal.selected)
        if mapped then
            local floor = mapped.floors[A.Journal.floor]
            local shown = 0
            for _, tile in ipairs(map.tiles) do if tile:IsVisible() then shown = shown + 1 end end
            local atlas = A.Cartography.Art(A.Journal.selected.instance, floor)
            if atlas then
                t:Check(map.atlasArt == atlas and map.atlasTexture:IsVisible() and shown == 0,
                    "the reviewed illustration replaces the native tile layer")
                t:Check(map.view:IsVisible() and not map.entrancePin:IsShown()
                    and map.caption:GetText():find("Illustrated", 1, true), "the illustration is labeled and has no exterior marker")
            else
                t:Check(floor.overhead and floor[1] == (key == "hall-map" and 1030651 or 1029591)
                    and shown == (key == "hall-map" and 34 or 7), "the reviewed map draws its full native overhead composition")
                t:Check(map.view:IsVisible() and not map.entrancePin:IsShown()
                    and map.caption:GetText():find("Native overhead", 1, true), "the composition is labeled and has no exterior marker")
            end
            if map.mode:IsShown() then
                map.mode:Click()
                t:Check(not map.data and map.approach, "the separate entrance switch leaves the interior layer")
                CheckMapEntrance(t, key)
                map.mode:Click()
                t:Check(map.data == mapped and not map.entrancePin:IsShown(), "switching back restores the interior layer")
            end
        elseif ReviewedMinimapBuild(t, key) then
            t:Check(overhead and map.minimap == overhead and #overhead[3] == (key == "hall-map" and 6 or 25),
                "a reviewed build must render the authentic overhead for this dungeon")
        end
        if not map.data and overhead then
            t:Check(map.minimap and map.minimap[1] == arg.instance and map.view:IsVisible()
                and map.caption:GetText():find("Overhead view", 1, true), "verified dungeon minimap stays distinct from a floor plan")
            if map.mode:IsShown() then
                map.mode:Click()
                t:Check(not map.minimap, "entrance switch leaves the overhead layer")
                CheckMapEntrance(t, key)
                map.mode:Click()
            end
        elseif key == "hall-map" and map.approach then
            t:Check(map.approach[1] == 1455 and map.caption:GetText():find("Interior unavailable", 1, true),
                "exterior tiles are identified as the Ironforge approach")
        end
        CheckMapEntrance(t, key)
    elseif key == "wailing-quest-planner" then
        local journal = A.Journal
        local id, picker, banner, tab = journal.questID, journal.instancePicker, journal.bannerFrame, journal.tabs.quests
        local rows = journal.QuestRows(journal.selected)
        t:Check(journal.meta:GetText():find("Dungeon quests", 1, true) ~= nil
            and journal.quest.title:GetHeight() >= journal.quest.title:GetStringHeight(),
            "the shared banner identifies quest context and the selected quest title has room")
        local seen, count = {}, 0
        for _, row in ipairs(rows) do
            if row.id then
                t:Check(not seen[row.id], "exact Wailing quest ID appears once")
                seen[row.id], count = row, count + 1
            end
        end
        t:Check(id == 914 and seen[914] and seen[914].min == 10, "Forever's exact Leaders of the Fang record and minimum level")
        t:Check(seen[6981] and seen[6981].startItem == 10441 and not seen[6981].startPoint,
            "The Glowing Shard has an item starter without an invented pickup pin")
        t:Check(seen[959] and seen[959].startPoint and seen[959].startPoint[1] == 1413, "Trouble at the Docks has an exact quest ID and pickup zone")
        t:Check(seen[886] and seen[886].next == 870, "The Barrens Oases links to the optional lead-in")
        local tonga = seen[870] and seen[870].startPortrait
        t:Check(tonga and tonga[1] == 3448 and tonga[2] == 3914
            and seen[6981] and not seen[6981].startPortrait,
            "the reference binds the exact named quest giver and leaves the item starter without an NPC portrait")
        local steps = journal.QuestChainSteps(seen[914])
        t:Check(#steps == 5 and steps[5].id == 870, "the complete confirmed prerequisite chain is visible")
        local nextStep = journal.QuestAction(seen[914])
        if nextStep.entry and nextStep.entry.quest.id == 880 and seen[880] and seen[880].state == "turnin" then
            t:Check(nextStep.title == "Turn in Altered Beings first" and nextStep.point ~= nil,
                "a ready prerequisite offers the hand-in or the client's current waypoint")
            t:Fact(key .. ".next-step", nextStep.title)
        end
        for _, quest in ipairs(rows) do
            local objective = quest.objectives and #quest.objectives == 1 and quest.objectives[1]
            if objective and quest.state == "active" then
                local action = journal.QuestAction(quest)
                t:Check(action.title == objective.label and action.shownObjective == objective,
                    "the native objective is the next step on single-objective quests")
            end
            if objective and objective.have and objective.need and objective.need > 1 then
                local progress = ("%d/%d"):format(objective.have, objective.need)
                t:Check(journal.QuestProgressText(quest) == progress, "single collected objective keeps its native count")
                t:Fact(key .. ".objective-count", progress)
            end
        end
        t:Fact(key .. ".exact-ids", count)
        t:Fact(key .. ".available", seen[914] and seen[914].state)
        journal.tabs.bosses:Click()
        t:Check(picker:IsVisible() and banner:IsVisible() and tab:IsVisible(), "the same Journal navigation stays visible on Bosses")
        tab:Click()
        t:Check(journal.questID == 914 and journal.questScroll:IsVisible() and journal.instancePicker == picker
            and journal.bannerFrame == banner, "returning to Quests preserves selection and shared navigation")
        local card = journal.questPickupCard
        t:Check(card.hit:IsEnabled() == (card.hit.mode ~= nil), "the entire location card follows waypoint eligibility")
        if journal.questStepButton:IsShown() and journal.questWaypointButton:IsShown() then
            t:Check(journal.questStepButton:GetRight() < journal.questWaypointButton:GetLeft()
                and not journal.questStepButton.text:IsTruncated(),
                "the prerequisite opens first and fits beside the secondary travel action")
        end
        local ready, unknown = journal.questCountChips[1], journal.questCountChips[7]
        local chip, state
        if ready:IsShown() then chip, state = ready, "turnin"
        elseif unknown:IsShown() then chip, state = unknown, "unknown" end
        if chip then
            chip:Click()
            local opened
            for _, row in ipairs(journal.questCards) do
                if row:IsShown() and row.quest.heading and row.quest.state == state then opened = not row.quest.collapsed; break end
            end
            t:Check(opened == true and not journal.questTree.active, "a populated status card opens its exact checklist section")
        end
        journal.quests:SetVerticalScroll(0)
        for _, quest in ipairs(rows) do
            if quest.state == "unavailable" then
                t:Check(journal.SelectQuest(rows, quest.id, nil, quest.name:lower(), false, false) == quest,
                    "an opposite-faction search result still has a detail selection")
                break
            end
        end
        for _, row in ipairs(journal.questCards) do
            if row:IsVisible() and row.action:IsShown() then
                t:Check(row:GetHeight() >= row.action:GetStringHeight() + 6, "quest rows provide enough wrapping height")
                t:Check(row.emblem:IsVisible() and row.pin:IsShown() == (row.nextStep ~= nil),
                    "quest rows display painted quest artwork and show a Pin action only for usable destinations")
                local showProgress = row.quest.state == "active" and journal.QuestProgress(row.quest) ~= nil
                t:Check(row.progress:IsShown() == showProgress, "only an active quest with measured objectives shows a progress rail")
            end
        end
    elseif key == "hall-quest-plan" then
        t:Check(A.Journal.questID == 96403, "exact quest is visible")
        local journal = A.Journal
        local row
        for _, quest in ipairs(journal.QuestRows(journal.selected)) do if quest.id == 96403 then row = quest; break end end
        t:Check(row and row.startPoint and row.startPoint[1] == 1455, "the selected quest has an Ironforge pickup location")
        t:Check(journal.nextCard:IsVisible() and journal.questPickupCard:IsVisible(), "the next step and pickup location are visible")
        local reward = journal.questRewards[1]
        t:Check(reward and reward:IsShown() and reward:GetTop() >= journal.questPrereq:GetTop(),
            "item rewards sit above the optional details disclosure")
        t:Fact(key .. ".waypoint-mode", row and journal.QuestWaypointMode(row.startPoint) or "unavailable")
        t:Check(#A.Journal.QuestRows(A.Journal.selected) >= 5, "Hall quest catalog has the reference records")
    elseif key == "gnomeregan-landscape" or key == "uldaman-landscape" then
        local banner = A.UI.BannerPath(A.Journal.selected)
        t:Check(banner:find(key:gsub("%-landscape$", ""), 1, true) ~= nil and A.Journal.banner:IsVisible(),
            "dedicated landscape is visible")
        if key == "gnomeregan-landscape" then
            local models = 0
            for _, tile in ipairs(A.Journal.previewBosses) do
                if tile:IsVisible() and tile.art.encounterPortrait == "client" then models = models + 1 end
            end
            t:Fact("gnomeregan.preview.native-models", models)
            t:Check(type(SetPortraitTextureFromCreatureDisplayID) ~= "function" or models == 4,
                "portrait API accepts the four Gnomeregan preview models")
        else
            local portrait
            for _, tile in ipairs(A.Journal.previewBosses) do
                if tile:IsVisible() and tile.boss.name == "The Lost Dwarves" then
                    portrait = tile.art
                    break
                end
            end
            t:Check(portrait ~= nil, "the Lost Dwarves are visible in the Uldaman preview")
            t:Fact("uldaman.preview.lost-dwarves.portrait-member", portrait and portrait.encounterMember or "unavailable")
            t:Check(type(SetPortraitTextureFromCreatureDisplayID) ~= "function"
                or portrait and portrait.encounterPortrait == "client" and portrait.encounterMember == "Baelog",
                "the native group portrait depicts the verified member Baelog")
        end
    elseif questTree then
        local journal = A.Journal
        local tree = journal.questTree
        t:Check(tree.active and tree.scroll:IsVisible(), "visual quest tree opens")
        local node = tree.nodes[journal.questID]
        t:Check(node and node.emblem:IsVisible() and node.mark:IsVisible(),
            "the selected quest node presents quest art and a separate progress marker")
        local linked
        for _, edge in ipairs(tree.graph and tree.graph.edges or {}) do
            if edge.from == 5727 and edge.to == 5761 then linked = true end
        end
        t:Check(linked, "a connector represents the exact prerequisite")
        local go = journal.questWaypointButton
        local mode = journal.QuestWaypointMode(go.point)
        t:Fact(key .. ".waypoint-mode", mode or "unavailable")
        local selected
        for _, row in ipairs(journal.QuestRows(journal.selected)) do if row.id == journal.questID then selected = row; break end end
        t:Check(#tree.arrows >= #tree.graph.edges, "the selected node has directed prerequisite links")
        if selected and selected.pickupBlocked then
            t:Check(journal.questStatus:GetText() == selected.status and not journal.nextCard:IsShown() and not go.point,
                "the selected gated quest explains its gate without a stale waypoint")
        else
            t:Check(selected and journal.nextCard:IsVisible(), "the selected quest has next-step details")
            if mode then t:Check(go.mode == mode and go:IsVisible(), "the next step offers a single supported navigation action") end
        end
        t:Check(journal.questMapButton:IsShown() == (journal.CanViewQuestMap(go.point) == true),
            "the map preview is offered only for a valid destination on an available map")
        local prior = tree.nodes[5727]
        if t:Check(prior and prior:IsEnabled(), "prerequisite node is interactive") then
            local first = journal.questCards[1]
            local hiddenRow = first and first.quest
            prior:Click()
            t:Check(journal.questID == 5727 and tree.active, "node opens its quest and keeps the tree open")
            t:Check(not journal.quests:IsVisible() and (not first or first.quest == hiddenRow),
                "switching Journey nodes leaves the hidden checklist alone")
            W.Open(page, arg, true)
        end
    elseif key == "onyxia-portrait" then
        t:Check(A.Journal.boss.name == "Onyxia" and A.Reference.portraits[249].onyxia[1] == 8570
            and (type(SetPortraitTextureFromCreatureDisplayID) ~= "function" or A.Journal.bossPortrait.encounterPortrait == "client"),
            "the named Onyxia model is rendered from client art")
    elseif key == "scholomance-portraits" then
        local journal = A.Journal
        local models = A.Reference.portraits[289]
        local inst, boss = journal.selected, journal.boss
        t:Check(boss.name == "Kirtonos the Herald" and boss.key == "289:1" and not boss.optional,
            "contextual links with the old key open the one canonical encounter")
        t:Check(#journal.bossList.data == 16 and A.Content.Boss(inst, "Kirtonos") == boss
            and A.Content.Boss(inst, "Ras Frostwhisperer") == A.Content.BossByKey(inst, "289:4"),
            "the encounter aliases do not create extra rows")
        t:Check(models.kirtonostheherald[2] == 10506 and models.rasfrostwhisper[2] == 10508,
            "the names resolve to the current native creatures")
        t:Check(type(SetPortraitTextureFromCreatureDisplayID) ~= "function" or journal.bossPortrait.encounterPortrait == "client",
            "native Kirtonos portrait renders")
    elseif key == "maraudon-portraits" then
        local boss, portraits = A.Journal.boss, A.Reference.portraits[349]
        t:Check(boss.name == "Razorlash" and boss.npc == 12258 and boss.referenceEncounter == 423
            and portraits.razorlash[1] == 12389, "Maraudon portrait matches the corrected encounter and NPC")
        t:Check(type(SetPortraitTextureFromCreatureDisplayID) ~= "function"
            or A.Journal.bossPortrait.encounterPortrait == "client", "Razorlash portrait renders through the client API")
    elseif key == "wailing-route" or key == "stockade-route" then
        local journal = A.Journal
        if t:Check(journal.SetTankAssist(true), "the leveling guide opens") then
            local panel = journal.map.tank
            if key == "wailing-route" then
                t:Check(panel.plan.textOnly and #panel.points == 14 and not panel.record:IsShown(),
                    "Wailing provides its prebuilt guide without private recording")
                t:Check((panel.plan.partialGeometry == true) == (panel.points[1].pin ~= nil),
                    "the start point is supplied only with verified geometry")
                local map = journal.map
                t:Check(not map.data or map.data.floors[journal.floor][1] ~= 279, "the older partial floor is not presented as Forever's interior")
                if ReviewedMinimapBuild(t, key) then
                    t:Check(map.minimap == A.Reference.instanceMinimaps[43] and map.view:IsVisible()
                        and panel.plan.partialGeometry and panel.points[1].pin, "a reviewed build must render the Wailing overhead and reviewed route")
                end
                CheckMapEntrance(t, key)
                for _ = 1, 7 do panel.next:Click() end
                t:Check(panel.points[panel.step].kind == "jump", "Wailing explains the upper ledge crossing")
            else
                t:Check(#panel.points == 9 and panel.floor == 225 and not panel.plan.textOnly,
                    "Stockade guide uses its authentic map and full sequence")
                panel.next:Click()
                panel.next:Click()
                t:Check(panel.points[panel.step].name == "Left cell block", "Stockade describes the route through the junction")
                t:Check(panel.plan.coverage == "waypoints" and panel.previewLeg and panel.previewLeg.length > 0,
                    "Stockade draws its prebuilt route through the native floor")
            end
            t:Check(panel.noteScroll:IsVisible() and (not panel.note.IsTruncated or not panel.note:IsTruncated()),
                "the selected instruction remains readable in the scroll area")
            local scroll = panel.noteScroll
            local range = scroll:GetVerticalScrollRange()
            if range > 1 then
                scroll:SetVerticalScroll(range)
                t:Check(scroll:GetVerticalScroll() > 0, "the bottom of a long instruction can be reached")
                panel.back:Click()
                t:Check(scroll:GetVerticalScroll() < 1, "changing step restores the start of the note")
                panel.next:Click()
            end
            t:Check(panel.play:IsShown() and not panel.playing, "preview is explicit")
        end
    elseif key == "tank-assist" or key == "deadmines-route" then
        local journal = A.Journal
        if t:Check(journal.SetTankAssist(true), "Ragefire native map opens the Dungeon Routes panel") then
            local panel = journal.map.tank
            t:Check(panel:IsVisible() and not panel.canRecord, "outside Ragefire, private recording stays unavailable")
            t:Check(not A.Tracker.CanStartRoute(), "the normal sweep cannot activate Dungeon Routes in Tracker")
            t:Check(not panel.playing and not panel:GetScript("OnUpdate"), "no preview or position sampling on open")
            t:Check(panel.plan and panel.plan.coverage == "waypoints" and panel.play:IsShown(),
                "prebuilt mapped route opens with playback controls")
            if key == "tank-assist" then
                t:Check(panel.previewLeg and #panel.previewLeg > 2,
                    "Ragefire's preview follows the prebuilt corridor bends without a private route")
                panel.pop:Click()
                local pop = A.Routing.Popout()
                if t:Check(pop and pop:IsVisible() and pop.floor[1] == 213,
                    "Pop Out Map opens a separate frame on the native Ragefire floor") then
                    t:Check(pop.panel.step == panel.step and pop:IsMovable() and pop:IsResizable(),
                        "overlay follows the selected step and supports positioning")
                    t:Check(pop.panel.note:GetAlpha() == 1, "opacity preserves instruction readability")
                    t:Check(pop.mapViewport:GetTop() < pop.view:GetTop() - 30 and pop.mapViewport:GetRight() < pop.zoomIn:GetLeft(),
                        "the fitted map stays clear of the header and zoom controls")
                    t:Check(pop.guidance:IsVisible() and not pop.guidance:IsEnabled(), "Track run is visible and unavailable outside the dungeon")
                    pop.approachToggle:Click()
                    t:Check(pop.stops:IsVisible() and not pop.canvas:IsShown(), "mapped routes also show an ordered stop list")
                    pop.approachToggle:Click()
                    t:Check(pop.canvas:IsShown() and pop.floor[1] == 213 and pop.panel.step == panel.step,
                        "back to the map preserves the selected stop and floor")
                    A.Routing.ClosePopout()
                end
                local full = #panel.points
                panel.detours:Click()
                t:Check(#panel.points == full - 1, "quest detour can be omitted")
                panel.detours:Click()
                for i, point in ipairs(panel.points) do
                    if point.kind == "quest" then
                        for _ = 1, i - 1 do panel.next:Click() end
                        t:Check(point.quest == 5722 and panel.details:IsShown(), "detour offers the exact quest plan")
                        t:Check(panel.note:GetStringHeight() <= panel.noteScroll:GetHeight(),
                            "the Lost Satchel instruction fits in the visible preview")
                        break
                    end
                end
            else
                for i, point in ipairs(panel.points) do
                    if point.toFloor then
                        for _ = 1, i - 1 do panel.next:Click() end
                        t:Check(panel.play:GetText() == "Continue" and panel.note:GetStringHeight() <= panel.noteScroll:GetHeight(),
                            "floor change offers a readable instruction and a continuation control")
                        panel.details:Click()
                        t:Check(panel.floor == 292 and journal.map.data.floors[journal.floor][1] == 292,
                            "explicit transition switches to authentic Ironclad Cove tiles")
                        t:Check(panel.points[panel.step].name == "Lower foundry" and panel.previewLeg and #panel.previewLeg > 2,
                            "lower floor draws the prebuilt route to the cannon")
                        break
                    end
                end
            end
        end
    elseif key == "ragefire-route" then
        local journal = A.Journal
        journal.map.tankToggle:Click()
        local panel, bossOrder = journal.map.tank
        if panel and panel.choose:IsVisible() then
            for _, choice in ipairs(panel.RouteChoices()) do
                if choice.text == "Boss order" then bossOrder = choice; break end
            end
        end
        if t:Check(bossOrder, "visible route chooser offers the Ragefire boss preview") then
            bossOrder.action()
            local step, total, pins = journal.RoutePreviewState()
            t:Check(step == 1 and total == 4, "guide starts at the first of four bosses")
            t:Fact("ragefire.route.native-pins", pins or 0)
            local preview = journal.map.preview
            preview.next:Click()
            t:Check(journal.RoutePreviewState() == 2, "next selects Taragaman")
            preview.back:Click()
            t:Check(journal.RoutePreviewState() == 1, "back restores the first encounter")
        end
    elseif key == "archive-naxxramas" then
        t:Fact("archive-naxxramas.open.item-requests", A.Items.requests - itemRequests)
        t:Check(A.Items.requests - itemRequests <= #A.Journal.rewards, "opening Archive requests item data only for its short preview")
        t:Check(A.Journal.selected.id == 533 and not A.Journal.find:IsEnabled() and not A.Journal.tabs.prep:IsEnabled(),
            "archived raid permits browsing without live actions")
        local attunement = A.Content.QuestByID(7761)
        t:Check(attunement and attunement.instance.id == 469 and not A.Content.IsAvailable(attunement.instance),
            "unreleased Blackwing Lair attunement stays in Archive")
    elseif key == "watchers-rewards" then
        t:Check(#A.Loot.Search({ faction = 2819, kind = "reputation", browse = true }) >= 5, "The Watchers have sourced reputation rewards")
    elseif key == "search" then
        local instance = A.Content.Instance(389)
        frame.search:SetText(instance.name)
        local started = TL.Runner.Now()
        W.SearchChanged(instance.name)
        t:Fact("search.query.ms", ("%.2f"):format((TL.Runner.Now() - started) * 1000))
        for _, entry in ipairs(frame.searchResults or {}) do
            if entry.kind == "instance" and entry.instance == instance then hit = entry; break end
        end
        t:Check(hit ~= nil and frame.searchDrop:IsShown(), "local instance search has a result")
    elseif key == "search-empty" then
        local query = "twichui-layout-probe-no-local-results"
        frame.search:SetText(query)
        local started = TL.Runner.Now()
        W.SearchChanged(query)
        t:Fact("search-empty.query.ms", ("%.2f"):format((TL.Runner.Now() - started) * 1000))
        t:Check(#frame.searchResults == 0 and frame.searchDrop.none:IsVisible(), "empty local search has an explanation")
    elseif page == "loot" then
        t:Check(A.LootIndex.f.instance == arg.instance, "contextual loot table scopes to the exact instance")
        if lootCheck then
            local item = A.Content.Item(arg.item)
            local catalogMatch
            for _, source in ipairs(item and item.sources or {}) do
                if source.instance == arg.instance and (source.bossName or source.sourceLabel or source.quest) == lootCheck.source then
                    catalogMatch = source
                    break
                end
            end
            t:Check(catalogMatch and catalogMatch.provenance == lootCheck.provenance, "catalog carries the exact source and evidence")
            local found
            for _, row in ipairs(A.LootIndex.list.rows) do
                if row:IsVisible() and row.data and row.data.item == arg.item and row.source:GetText() == lootCheck.source then
                    found = row
                    break
                end
            end
            local state = found and found.data.info and found.data.info.state
            local label = found and (state == "mismatch" and "ID mismatch" or A.UI.PROVENANCE_SHORT[found.data.provenance])
            t:Check(found and found.provText:GetText() == label, "visible loot shows the evidence or the item identity mismatch")
            if lootCheck.polestar then
                local detail = found and found.data.sourceDetails
                local tip = found and A.LootRow.ProvenanceTip(found.data)
                t:Check(detail and detail.polestarVoters == 6 and tip:find("Polestar Recorder", 1, true)
                    and tip:find(detail.polestarThrough, 1, true), "recorded recipe credits the earlier Polestar snapshot")
            elseif lootCheck.questStarter then
                t:Check(found and found.data.sourceDetails and found.data.sourceDetails.startsQuest == lootCheck.questStarter
                    and A.LootRow.TypeText(found.data) == "Quest starter", "starter links the exact quest and labels its acquisition")
            elseif lootCheck.questObjective then
                t:Check(found and found.data.dropType == "questobjective" and A.LootRow.TypeText(found.data) == "Quest objective",
                    "quest-conditioned loot is labeled separately from an ordinary boss drop")
            elseif lootCheck.assembly then
                t:Check(found and found.data.dropType == "assembly" and found.data.sourceDetails
                    and #found.data.sourceDetails.components == 2, "in-bag assembly identifies both components")
            elseif lootCheck.kind == "quest" then
                t:Check(found and found.data.kind == "quest", "player-recorded quest reward stays separate from drops")
            elseif lootCheck.shared then
                t:Check(found and not found.data.boss and found.data.sourceLabel == "Shared recipe pool",
                    "shared recipe pool is explicit and has no asserted boss source")
            end
            t:Fact(key .. ".source", found and A.LootRow.SourceText(found.data) or "missing")
            t:Fact(key .. ".item-state", state or "missing")
            if state == "mismatch" then t:Fact(key .. ".client-item", found.data.info.name or "unknown") end
        elseif key == "loot-index" then
            local pattern = A.Loot.Search({ instance = 429, item = 22309, browse = true })[1]
            t:Check(pattern and pattern.bossName == "Magister Kalendris"
                and A.LootRow.ProvenanceTip(pattern):find("Booty Bay Broker", 1, true),
                "the named Forever loot source is visible for the enchantment bag recipe")
            t:Check(#A.Loot.Search({ instance = 1229, item = 16247, browse = true }) == 1
                and #A.Loot.Search({ instance = 229, item = 16247, browse = true }) == 0, "zone loot uses the exact Blackrock Spire wing")
            local gown = A.Loot.Search({ instance = 389, item = 253910, browse = true })[1]
            local cuffs = A.Loot.Search({ instance = 3052, item = 279511, browse = true })[1]
            t:Check(gown and gown.bossName == "Bazzalan" and gown.provenance == "communityobserved",
                "Ragefire recipe shows its exact recorded boss")
            t:Check(cuffs and cuffs.dropType == "trash" and not cuffs.boss,
                "Barrow Deeps zone loot carries no asserted boss source")
            local terrace = A.Loot.Search({ instance = 3001, item = 287037, browse = true })[1]
            t:Check(terrace and terrace.dropType == "trash" and not terrace.boss and
                A.LootRow.ProvenanceTip(terrace):find("Wowhead Forever", 1, true),
                "Shaper's Robe identifies its reported Forever trash acquisition")
        end
        CheckLoot(t)
    elseif page == "readiness" then Readiness(t)
    elseif page == "groupFinder" then CheckFinder(t)
    elseif tab == "quests" then
        local instance = A.Content.Instance(389)
        local quests = A.Journal.QuestRows(instance)
        local horde, alliance = A.Journal.QuestEntry(7029), A.Journal.QuestEntry(7041)
        t:Check(horde and alliance and horde.quest.side == "Horde" and alliance.quest.side == "Alliance"
            and horde.data.endPoint and alliance.data.endPoint and not horde.data.startItem and not alliance.data.startItem,
            "Maraudon variants preserve faction, hand-in waypoints and NPC pickup")
        local matron = A.Journal.QuestEntry(5160)
        t:Check(matron and matron.instance.id == 1229, "The Matron Protectorate opens in its verified Upper Spire wing")
        local arcana, wildKing = A.Journal.QuestEntry(5067), A.Journal.QuestEntry(99602)
        local _, arcanaCost = A.Journal.QuestRewardSummary(nil, arcana and arcana.data)
        t:Check(arcana and arcanaCost == "50g 00s" and arcana.data.fixed[1][1] == 12756,
            "Leggings of Arcana preserves the verified item reward and displays its fee separately")
        t:Check(wildKing and wildKing.instance.id == 2981 and wildKing.data.fixed[1][1] == 294110,
            "Hyjal's exact follow-up carries its sourced reward")
        if arcana then
            W.Open("journal", { instance = arcana.instance.id, tab = "quests", questID = 5067 }, true)
            t:Check(A.Journal.questID == 5067 and A.Journal.questRewardCost:IsVisible()
                and A.Journal.questRewardCost:GetText() == "Listed fee · 50g 00s",
                "the quest detail renders the verified fee beside its rewards")
        end
        for _, quest in ipairs(quests) do
            if quest.name == "Testing an Enemy's Strength" then
                t:Check(quest.start and quest.goal and quest.turnIn, "listed quest provides pickup, objectives and turn-in")
            elseif quest.id == 5729 then
                t:Check(quest.name == "Hidden Enemies · Part 4 of 5", "legacy chapter uses the same labels as the linked quest chain")
            end
        end
        local quest = "Slaying the Beast"
        W.Open("journal", { instance = instance.id, tab = "quests", quest = quest }, true)
        t:Check(A.Journal.questName == quest, "exact quest route selects the requested quest")
        local journal = A.Journal
        local selected
        for _, row in ipairs(quests) do if row.id == journal.questID then selected = row; break end end
        t:Check(journal.quests:IsVisible() and selected and journal.questStatus:GetText() == selected.status
            and journal.nextCard:IsVisible() == not selected.pickupBlocked,
            "Checklist and detail show the current gate or available next step")
        local model = {
            { state = "turnin", name = "Turn-in fixture" }, { state = "active", name = "Active fixture" },
            { state = "available", name = "Available fixture" }, { state = "locked", name = "Locked fixture" },
            { state = "complete", name = "Complete fixture" }, { state = "unknown", name = "Unknown fixture" },
        }
        local checklist, counts = journal.QuestChecklist(model, "", { locked = true }, false)
        t:Check(#checklist == 9 and counts.complete == 1 and counts.unknown == 1,
            "grouping collapses a category and hides completed rows without changing counts")
        t:Check(journal.SelectQuest(model, nil, "Complete fixture", "", false, false) == model[1]
            and journal.SelectQuest(model, nil, "Complete fixture", "", false, true) == model[5],
            "hiding completed details still allows an explicit link to reveal one")
        for _, row in ipairs(quests) do
            if row.state == "turnin" then
                local action = journal.QuestAction(row)
                local travel = journal.QuestWaypointPlan(row)
                if travel.native and (travel.finish or not row.endPoint) then
                    t:Check(action.kind == "quest waypoint" and action.pointSource == "Quest log waypoint",
                        "a client route waypoint is identified separately from the reference turn-in")
                end
            end
        end
        if not journal.questDetailsOpen then journal.questPrereq:Click() end
        local prerequisite = journal.questChain[1]
        if t:Check(prerequisite and prerequisite.entry and prerequisite.entry.quest.id == 5727 and prerequisite:IsEnabled(),
            "prerequisite disclosure exposes the exact linked quest") then
            prerequisite:Click()
            t:Check(journal.questID == 5727, "prerequisite link opens Hidden Enemies")
        end
        W.Open("journal", arg, true)
    end
    if key:find("^small%-") then
        active.scale = active.scale or frame:GetScale()
        frame:SetScale(active.scale * .8)
    end
    t:Yield()
    local layoutStarted = TL.Runner.Now()
    local pending, checkText = 0
    if key == "run-history" then
        local history = A.History
        for _, row in ipairs(history.list.rows) do
            if row:IsVisible() and row.data == history.run and A.Runs.CanDelete(row.data) then
                local record = row.data
                row:Click("RightButton")
                local menu = history.actionMenu
                if t:Check(menu and menu:IsVisible() and menu.owner == row, "recorded run has a context menu") then
                    menu.items[1]:Click()
                    t:Check(history.confirm:IsVisible() and history.confirm:GetFrameStrata() == "FULLSCREEN_DIALOG"
                        and history.delete:GetFrameStrata() == history.confirm:GetFrameStrata()
                        and history.cancelDelete:GetFrameStrata() == history.confirm:GetFrameStrata(),
                        "the confirmation and both actions are above the Run History page")
                    history.cancelDelete:Click()
                    t:Check(not history.confirm:IsShown() and A.Runs.ByID(record.id) == record, "cancel preserves the recorded run")
                end
                break
            end
        end
        for _, row in ipairs(history.bosses.rows) do
            if row:IsVisible() then
                t:Check(row:GetBottom() >= history.encounters:GetBottom() - 1,
                    "every visible encounter remains inside the encounter card")
            end
        end
        checkText = function(value, clipped, region)
            if value == "Unrecorded" then
                pending = pending + 1
                t:Check(not clipped, "unrecorded encounter status fits")
                local row = region:GetParent()
                local list = row:GetParent()
                local bottom, limit = row:GetBottom(), list:GetBottom()
                t:Check(bottom and limit and bottom >= limit - 1, "the encounter row stays within the list viewport")
            end
        end
    end
    local truncated = Live.Layout(t, frame, W.pages[page].host, key, checkText)
    if checkText then t:Fact("run-history.unrecorded.labels", pending) end
    if key == "overview" then
        local link = W.pages.overview.host.tankLink
        t:Check(link:IsVisible() and link.text:GetWidth() >= link.text:GetStringWidth(), "the Dungeon Routes dashboard action fits")
    end
    if key == "overview" or key == "readiness" then
        local frames, cursor, source = { W.pages[page].host }, 1
        while cursor <= #frames do
            local node = frames[cursor]; cursor = cursor + 1
            if node:IsVisible() then
                if node.percent and node.SetScore then
                    local x, y = node:GetCenter()
                    local tx, ty = node.percent:GetCenter()
                    t:Check(x and tx and math.abs(x - tx) < .75 and math.abs(y - ty) < .75,
                        "readiness score is centered in its dial")
                    t:Check(node.percent:GetWidth() >= node.percent:GetStringWidth(),
                        "readiness score fits its measured label")
                end
                for _, region in ipairs({ node:GetRegions() }) do
                    if not source and region:IsVisible() and region.portraitSource then source = region.portraitSource; break end
                end
                for _, child in ipairs({ node:GetChildren() }) do frames[#frames + 1] = child end
            end
        end
        t:Check(source == "player" or not SetPortraitTexture and source == "class", "player portrait uses the client when available")
        t:Fact(key .. ".portrait", source or "missing")
    end
    t:Fact(key .. ".layout.ms", ("%.2f"):format((TL.Runner.Now() - layoutStarted) * 1000))
    if key == "progression" then
        local who = W.Who()
        local agenda = A.Recommend.QuestAgenda(who.level, who.side)
        local quest = A.Progression.questList.data[1]
        t:Check((quest and quest.questID) == (agenda[1] and agenda[1].id),
            "Progression's Quest Planner link points to the highest-priority quest for this character")
        local frames, cursor, visibleRails = { W.pages[page].host }, 1, 0
        while cursor <= #frames do
            local node = frames[cursor]; cursor = cursor + 1
            if node:IsVisible() then
                if node.slider and node.materialRail and node.slider:IsVisible() then
                    visibleRails = visibleRails + 1
                    local lo, hi = node.slider:GetMinMaxValues()
                    local thumb = node.slider:GetThumbTexture()
                    t:Check(hi > lo and thumb:GetHeight() <= node.slider:GetHeight(), "list thumb fits the visible track")
                    local offset = node.offset
                    node.slider:SetValue(hi)
                    t:Check(node.offset == hi, "dragging the list thumb reaches the final row")
                    node.slider:SetValue(offset)
                end
                for _, child in ipairs({ node:GetChildren() }) do frames[#frames + 1] = child end
            end
        end
        t:Fact("progression.visible.rails", visibleRails)
        local quest = A.Progression.KeyGuide({ key = { item = 11000 } }, W.Who().side)
        t:Check(quest and quest.quest.id == 3802, "Shadowforge Key points to its verified quest Journey")
    end
    if tab == "bosses" and A.Journal.bossList.rows then
        for _, row in ipairs(A.Journal.bossList.rows) do
            if row:IsVisible() and row.name and row.name.IsTruncated then
                t:Check(not row.name:IsTruncated(), "boss names fit without truncation")
            end
        end
    end
    if key == "small-bosses" then
        local note = A.Journal.bossNote
        t:Check(note:GetText() == A.UI.Plain(A.Journal.boss.note) and
            (not note.IsTruncated or not note:IsTruncated()), "compact Taragaman overview displays the whole note")
        local label = A.Journal.bossLootTitle:GetText()
        t:Check(not label:find(", 1 player records", 1, true) and not label:find(", 1 earlier records", 1, true),
            "single-source loot counts use singular provenance labels")
    end
    if key == "journal" or key == "small-bosses" then
        for id, segment in pairs(A.Journal.seg) do
            if segment.text.IsTruncated then t:Check(not segment.text:IsTruncated(), "Journal filter fits: " .. id) end
        end
        local selected = A.Journal.selected
        local visible
        for _, row in ipairs(A.Journal.list.rows) do
            if row:IsVisible() and row.data == selected then visible = true; break end
        end
        t:Check(visible, "catalog scrolls the requested instance into view")
    end
    if key == "archive-naxxramas" or key == "gnomeregan-landscape" then
        for _, tile in ipairs(A.Journal.previewBosses) do
            if tile:IsVisible() then
                t:Check(tile.name:GetText() == A.UI.Plain(tile.boss.name)
                    and tile.name:GetStringHeight() <= tile.name:GetHeight() + 1,
                    "the complete encounter preview name fits the wrapping label")
            end
        end
    end
    if key == "archive-naxxramas" then
        for _, row in ipairs(A.Journal.list.rows) do
            if row:IsVisible() and row.data and row.data.id == 533 then
                t:Check(row.level:GetText() == "Unconfirmed" and (not row.level.IsTruncated or not row.level:IsTruncated()),
                    "Archive row shows a readable availability status")
            end
        end
    end
    Live.Capture(t, number, key, truncated, W.IsShown)
    if key == "dalaran-minimap" then
        local instance = A.Content.Instance(2970)
        if A.Journal.InstanceMinimap(instance) then
            W.Open("journal", { instance = 2970, tab = "map" }, true)
            local map = A.Journal.map
            if map.minimap and map.minimap.pieces then
                local count = 0
                for _, tile in ipairs(map.tiles) do if tile:IsVisible() then count = count + 1 end end
                t:Fact("drowned.excerpt.tiles", count)
                t:Check(count == 9 and map.caption:GetText():find("Overhead excerpt", 1, true),
                    "the nine Ataal'Byzal pieces are identified as an excerpt")
                t:Check(not map.data and not map.entrancePin:IsVisible(), "excerpt never supplies a floor plan or location pin")
            else
                t:Check(map.data ~= nil, "a native floor plan takes precedence over the model excerpt")
            end
        end
    end
    if questTree then A.Journal.ShowQuestTree(false) end
    if key == "ragefire-route" then A.Journal.SetRoutePreview(false) end
    if key == "tank-assist" or key == "deadmines-route" or key == "wailing-route" or key == "stockade-route" then
        A.Journal.SetTankAssist(false)
    end
    if key == "stockade-route" then
        W.Open("journal", { instance = 209, tab = "map", tankAssist = true }, true)
        local panel = A.Journal.map.tank
        t:Check(panel:IsVisible() and panel.floor == 219 and panel.plan.coverage == "waypoints"
            and panel.previewLeg and #panel.previewLeg > 2, "Zul’Farrak uses the mapped prebuilt pyramid route")
        A.Journal.SetTankAssist(false)
    end
    if active.scale then frame:SetScale(active.scale) end
    if key == "reputation" then
        W.Open("loot", { mode = "reputation", faction = 609, reset = true }, true)
        t:Check(W.page == "loot" and A.LootIndex.f.faction == 609, "reputation reward link scopes the Loot Index")
    end
    if key == "search" or key == "search-empty" then frame.search:SetText("") end
    if key == "search" and hit then
        W.SearchGo(hit)
        t:Check(W.page == "journal" and A.Journal.selected and A.Journal.selected.id == 389, "contextual route opens the exact instance")
        local back = frame.back
        local goBack = back:IsShown() and back:GetScript("OnClick")
        if t:Check(type(goBack) == "function", "contextual Back is available") then
            goBack(back)
            t:Check(W.page == "overview", "Back restores the source page")
        end
    end
end

TL.Category{ id = "adventure", label = "Adventure Center live", optin = true }
for number, pose in ipairs(poses) do
    TL.Case{ id = "adventure.live." .. pose[1], cat = "adventure", class = "readonly", budget = 10,
        run = function(t) RunPose(t, number, pose) end }
end
TL.Case{ id = "adventure.live.warm-open", cat = "adventure", class = "readonly", budget = 10, run = function(t)
    if not active then t:Skip("Start through /tuilab adventure.") end
    for i = 1, 3 do
        for _, page in ipairs({ "overview", "journal", "loot", "readiness", "players" }) do
            local arg = page == "journal" and { instance = 389, tab = "overview" }
                or page == "loot" and { instance = 389, reset = true } or nil
            t:Check(OpenMeasured(t, page, arg, page .. "." .. i), "warm page opened")
            t:Yield()
        end
    end
end }
TL.Case{ id = "adventure.live.portrait-inventory", cat = "adventure", class = "readonly", budget = 10, run = function(t)
    if not active then t:Skip("Start through /tuilab adventure.") end
    local window = W.Frame()
    if not window.portraitInventoryProbe then
        window.portraitInventoryProbe = window:CreateTexture(nil, "ARTWORK")
        window.portraitInventoryProbe:SetSize(32, 32)
        window.portraitInventoryProbe:Hide()
    end
    local probe = window.portraitInventoryProbe
    local hyjal, barrow = A.Content.Instance(2981), A.Content.Instance(3052)
    t:Check(#hyjal.bosses == 13 and #barrow.bosses == 9 and hyjal.completionUnknown and barrow.completionUnknown,
        "standard raid encounters and Barrow bonus appear once each with completion conditions unasserted")
    t:Check(A.Content.BossByKey(hyjal, "2981:2") == A.Content.BossByEncounter(hyjal, 3339)
        and A.Content.BossByKey(hyjal, "2981:3") == A.Content.BossByEncounter(hyjal, 3340),
        "prior raid encounter keys still resolve in history and tracker")
    for _, example in ipairs({
        { 2970, "Deathless Guardians", 142245, "Deathless Marrow" },
        { 2981, "Time-Lost Battalion", 136165, "Vaelorian" },
        { 2981, "Council of Thorns", 136168, "Elder Sendariel" },
        { 2981, "The Wild King", 136172, "Valdrus Blackthorne" },
        { 3052, "Well of Sorrow", 144287 },
        { 3052, "Torment of the Sayaad", 2834, "Darlissa" },
        { 3052, "Del'lynar Songwood", 142070 },
        { 3052, "Sonya Darkhallow", 142071 },
    }) do
        local instance = A.Content.Instance(example[1])
        local boss = instance and A.Content.Boss(instance, example[2])
        local pinned = instance and A.Reference.portraits[instance.id]
        local record = boss and pinned and pinned[A.Content.Normalize(boss.name)]
        if t:Check(record and record[1] == example[3] and record[4] == example[4],
            "exact display and depicted member match for " .. example[2]) and SetPortraitTextureFromCreatureDisplayID then
            local resolved = A.UI.EncounterPortrait(probe, boss, instance) == "client"
            t:Check(resolved and probe.encounterMember == example[4], "client accepts the reviewed portrait for " .. example[2])
        end
        t:Yield()
    end
    local checked, found = 0, 0
    for _, instance in ipairs(A.Content.Available()) do
        local pinned = A.Reference.portraits[instance.id] or {}
        for _, boss in ipairs(instance.bosses) do
            if not pinned[A.Content.Normalize(boss.name)] then
                local identity = { name = boss.name, npc = boss.npc, referenceEncounter = boss.referenceEncounter }
                local source = A.UI.EncounterPortrait(probe, identity, instance)
                checked = checked + 1
                if source == "client" and identity.displayInfo then
                    found = found + 1
                    t:Fact("portrait.native." .. instance.id .. "." .. boss.key, identity.displayInfo)
                end
                t:Yield()
            end
        end
    end
    probe:SetTexture(nil)
    t:Fact("portrait.inventory.checked", checked)
    t:Fact("portrait.inventory.native", found)
    t:Check(checked == 0 or type(SetPortraitTextureFromCreatureDisplayID) == "function",
        "client portrait API available for the backlog probe")
    local boss = A.Content.Boss(hyjal, "The Wild King")
    if t:Check(boss and W.Open("journal", { instance = hyjal.id, tab = "bosses", boss = boss.key }, true),
        "a late roster encounter opens from its exact key") then
        local journal, visible = A.Journal, false
        for _, row in ipairs(journal.bossList.rows) do
            if row.data == boss and row:IsVisible() and row.sel.parts[1]:IsShown() then visible = true end
        end
        t:Check(journal.boss == boss and visible, "the deep link reveals the selected roster row")
    end
end }
TL.Case{ id = "adventure.live.mapped-route-catalog", cat = "adventure", class = "readonly", budget = 10, run = function(t)
    if not active then t:Skip("Start through /tuilab adventure.") end
    local AData = A.RouteData
    local supported, floors, partial = 0, 0, 0
    for _, inst in ipairs(A.Content.Available()) do
        local choices = AData.MappedChoices(inst)
        if #choices > 0 then
            supported = supported + 1
            local map = AData.MapData(inst)
            if t:Check(map and #map.floors >= 1, "the mapped guide has its floor inventory for " .. inst.name) then
                for _, floor in ipairs(map.floors) do
                    if floor.unavailable then
                        partial = partial + 1
                        t:Check(#floor[3] == 0, "the unavailable floor has no visible tile")
                    else
                        floors = floors + 1
                        t:Check(#floor[3] > 0 or floor.atlasOnly and A.Cartography.Art(inst.instance, floor),
                            "the floor has build-pinned texture references or an illustrated chart")
                    end
                end
            end
            t:Yield()
        end
    end
    t:Fact("route.mapped.instances", supported)
    t:Fact("route.mapped.floors", floors)
    t:Fact("route.unavailable.floors", partial)
    local version, build = GetBuildInfo()
    if version .. "." .. build == A.Reference.mappedRouteBuild then
        t:Check(supported == 24 and floors == 64 and partial == 0, "the current-build route inventory includes the recovered maps")
        local inst = A.Content.Instance(189)
        local choices = AData.MappedChoices(inst)
        t:Check(#choices == 4, "Scarlet Monastery has separate mapped routes for all four wings")
        local stratholme = A.Content.Instance(329)
        local sideStreets = AData.Mapped(stratholme, "stratholme:living-detours")
        t:Check(sideStreets and sideStreets.firstMap == 317 and not sideStreets.hasMapGaps
            and AData.MappedModeForFloor(stratholme, 318) == "mapped:stratholme:default:undead",
            "Stratholme keeps the service entrance and a separate fully mapped living-side detour")
        local city = AData.Mapped(A.Content.Instance(2959))
        local ritual = AData.Mapped(A.Content.Instance(2959), "dalaran:underbelly-ritual")
        t:Check(city and city.approximate and city.hasMapGaps, "the city route labels the unverified sewer entrance and ascent")
        t:Check(ritual and ritual.firstMap == 1029592 and not ritual.hasMapGaps and ritual.detour,
            "the independent Underbelly ritual walk has complete geometry within its bounded corridor")
        local prison = AData.Mapped(A.Content.Instance(2994))
        local roomPlan
        for _, stop in ipairs(prison and prison.steps or {}) do
            if stop.name == "Overseer Wrex" then roomPlan = stop.approach end
        end
        t:Check(roomPlan and roomPlan:find("Wrex's three side rooms", 1, true),
            "Alcaz's mapped approach keeps its independently reviewed pull instructions")
        local shaper = AData.Mapped(A.Content.Instance(3001))
        t:Check(shaper and shaper.otherEncounters and table.concat(shaper.otherEncounters, ", "):find("Cinder", 1, true),
            "Shaper's Terrace identifies encounters covered by its companion guide")
    else
        t:Check(supported == 0, "the current client uses only route maps reviewed for its build")
    end
end }
TL.Case{ id = "adventure.live.landmark-guides", cat = "adventure", class = "readonly", run = function(t)
    if not active then t:Skip("Start through /tuilab adventure.") end
    if not t:Check(W.Open("journal", { instance = 33, tab = "map", tankAssist = true }, true),
        "Shadowfang's route opens from the Journal") then return end
    local journal = A.Journal
    local panel = journal.map.tank
    if not t:Check(panel and panel:IsVisible(), "route opens alongside client art") then return end
    panel:ShowTrackerStep("prebuilt", 1, true)
    t:Check(panel.plan and panel.plan.textOnly, "the detailed authored guide remains selectable")
    t:Check(panel.floor == 310 and panel.note:GetText():find("Prison entrance", 1, true)
        and not panel.note:GetText():find("Map floor unavailable", 1, true), "the first note works beside the courtyard map")
    for _ = 1, 11 do panel.next:Click() end
    t:Check(panel.points[panel.step].quest == 1013 and panel.details:IsShown(), "Book of Ur has an exact quest link")
    panel.details:Click()
    t:Check(journal.tab == "quests" and journal.questID == 1013, "the detour opens the correct active Journal tab")
    W.Open("journal", { instance = 33, tab = "map" }, true)
    journal.SetTankAssist(false)
    if not t:Check(W.Open("journal", { instance = 3065, tab = "map", tankAssist = true }, true),
        "Hall of Thanes route opens from the Journal") then return end
    panel:ShowTrackerStep("prebuilt", 1, true)
    if not t:Check(panel:IsVisible() and panel.plan and panel.plan.textOnly and #panel.points == 11 and not panel.points[1].x,
        "Hall route does not turn an overhead minimap into walking geometry") then return end
    for _ = 1, 8 do panel.next:Click() end
    t:Check(panel.points[panel.step].quest == 96393 and panel.details:IsShown(), "Durgen links to Old Ironforge Incursion")
    journal.SetTankAssist(false)
    if not t:Check(W.Open("journal", { instance = 48, tab = "map", tankAssist = true }, true),
        "Blackfathom opens its prebuilt guide") then return end
    panel:ShowTrackerStep("prebuilt", 1, true)
    if t:Check(panel.plan and panel.plan.textOnly and #panel.points == 11 and not panel.points[1].x,
        "Blackfathom supplies an ordered guide without unverified walking coordinates") then
        panel:ChooseStop(4)
        t:Check(panel.points[panel.step].quest == 1198 and panel.details:IsShown(), "the Alliance escort hand-in has its exact quest link")
    end
    journal.SetTankAssist(false)
    if t:Check(W.Open("journal", { instance = 129, tab = "map", tankAssist = true }, true),
        "Razorfen Downs opens with the prebuilt guide") then
        panel:ShowTrackerStep("prebuilt", 1, true)
        t:Check(panel.plan and panel.plan.coverage == "landmarks" and panel.floor == 300 and #panel.points == 8,
            "the Razorfen guide is attached to its authentic floor")
        panel:ChooseStop(4)
        t:Check(panel.points[panel.step].quest == 3523 and panel.details:IsShown(),
            "the escort preparation opens the exact prerequisite quest")
        journal.SetTankAssist(false)
    end
end }
TL.Case{ id = "adventure.live.diagnostics", cat = "adventure", class = "readonly", run = function(t)
    if not active then t:Skip("Start through /tuilab adventure.") end
    local matching = A.Loot.Search({ instance = 36, item = 253908, browse = true })
    local seen
    for _, row in ipairs(matching) do
        if row.bossName == "Gilnid" and row.provenance == "communityobserved" and row.sourceDetails.observer == "ForeverDB" then
            seen = true
        end
    end
    t:Check(seen, "curated recipe shows the named Forever observer and exact boss")
    local named = {}
    for _, row in ipairs(A.Loot.Search({ instance = 48, item = 253942, browse = true })) do
        if row.bossName and row.provenance == "communityobserved" and row.sourceDetails and row.sourceDetails.observer then
            named[row.bossName] = true
        end
    end
    t:Check(named["Lady Sarevess"] and named["Ghamoo-ra"], "two independently observed recipe sources retain distinct encounters")
    local circlet = A.Loot.Search({ instance = 48, item = 253980, browse = true })
    t:Check(#circlet == 1 and circlet[1].bossName == "Baron Aquanis" and circlet[1].sourceDetails
        and circlet[1].sourceDetails.observer == "Forever Drop Tables", "Aquanis recipe retains its exact source and observer")
    local returned = A.Loot.Search({ instance = 2994, item = 287026, browse = true })
    t:Check(#returned == 1 and returned[1].dropType == "trash" and returned[1].provenance == "foreverreference",
        "Escape Plan has an instance trash source without a recorded drop claim")
    for _, itemID in ipairs({ 8766, 8952, 13446 }) do
        local tribute = A.Loot.Search({ instance = 429, item = itemID, browse = true })
        t:Check(#tribute == 1 and tribute[1].dropType == "treasure" and tribute[1].sourceLabel == "Gordok Tribute Chest"
            and tribute[1].provenance == "communityobserved" and tribute[1].sourceDetails
            and tribute[1].sourceDetails.observer == "Forever Drop Rate", "Tribute yield retains its named chest and observer")
    end
    Live.Diagnostics(t)
end }

local function CloseAdventure()
    if not active then return end
    local frame = W.Frame()
    if active.finderPreview then active.finderPreview:Hide() end
    if active.finderListing then active.finderListing.CloseListing() end
    if active.scale and frame then frame:SetScale(active.scale) end
    if frame and frame.search then frame.search:SetText("") end
    active = nil
    W.Hide()
end

local function Done(sum)
    CloseAdventure()
    Live.End()
    TL.Live.ShowWindow()
    TL.Live.Finish(sum)
    R.Print("Adventure sweep finished. The Test Lab report is ready to copy.")
end

function S.Active() return active ~= nil end

local function BeginAdventure()
    if TL.Runner.Active() or active then return false end
    if not W or InCombatLockdown() or not A.active or type(Screenshot) ~= "function" or W.IsShown()
        or LFGParentFrame and LFGParentFrame:IsShown() or A.Runs.inside or combined and R.SettingsUI and R.SettingsUI.IsShown() then
        R.Print("Start the Adventure sweep outside combat and instances, with Adventure Center, Settings and the native Group Finder closed.")
        return false
    end
    if not Live.Begin("AC") then return false end
    active = {}
    if TL.Window.Frame() then TL.Window.Frame():Hide() end
    return true
end

function S.Start()
    if not BeginAdventure() then return false end
    local ok = TL.Runner.Start(TL.Select({ adventure = true }), { cats = { "adventure" }, onDone = Done })
    if not ok then active = nil; Live.End(); TL.Live.ShowWindow() end
    return ok
end

-- Active-run evidence uses the player's real Tracker. The owner chooses the appearance and progress
-- before each sweep. The cases open only TwichUI's context menu and settings.
local trackerRun, trackerSettingsOpen
function S.TrackerActive() return trackerRun ~= nil end

local function TrackerVisible()
    return trackerRun and A.Runs.Current() == trackerRun and A.Tracker.IsShown()
end

TL.Category{ id = "tracker", label = "Dungeon Tracker live", optin = true }
TL.Case{ id = "tracker.live.appearance", cat = "tracker", class = "readonly", budget = 10, run = function(t)
    if not trackerRun then t:Skip("Start through /tuilab tracker.") end
    local frame = TwichUIAdventureTracker
    t:Check(frame.menu == nil and frame.mode == nil, "tracker has no persistent settings or mode buttons")
    local killed, need, total = A.Runs.Progress(trackerRun)
    local compact = A.Store.Get("trackerCompact")
    if frame.layout and frame.layout:IsVisible() then
        t:Fact("tracker.mode", "designed")
        t:Fact("tracker.bosses", killed .. "/" .. need)
        local portraits = frame.layout.parts.portraits
        if portraits and portraits:IsVisible() then
            for _, tile in ipairs(portraits.medals) do
                if tile:IsVisible() then
                    t:Check(tile.defeat:IsShown() == (A.Runs.BossKill(trackerRun, tile.boss) ~= nil),
                        "designed portrait shows the real encounter result")
                end
            end
        end
        local route = frame.layout.parts.route
        if route and route:IsVisible() then t:Check(route.map:IsVisible(), "designed route keeps its map action") end
        local clips = Live.Layout(t, frame, frame, "tracker")
        Live.Capture(t, 1, "tracker", clips, TrackerVisible)
        return
    end
    t:Fact("tracker.mode", compact and "compact" or "expanded")
    t:Fact("tracker.opacity", A.Store.Get("trackerOpacity"))
    t:Fact("tracker.scale", frame:GetScale())
    t:Fact("tracker.bosses", killed .. "/" .. need)
    t:Fact("tracker.roster", total)
    t:Fact("tracker.tank-assist", A.Tracker.RouteState() and "active" or "closed")
    if frame.route and frame.route:IsVisible() then
        t:Check(frame.route.map:IsVisible(), "active Dungeon Routes offers a direct map action")
        t:Check(frame.route.note:GetStringHeight() <= frame.route.note:GetHeight(),
            "the whole route instruction fits in the Tracker")
    end
    local marks = 0
    for _, medal in ipairs(frame.medals) do
        if medal:IsVisible() then
            marks = marks + 1
            local defeated = trackerRun.kills[medal.boss.key] ~= nil
            t:Check(medal.defeated:IsShown() == (compact and defeated) and medal.done:IsShown() == (not compact and defeated),
                "visible encounter marker matches the recorded kill and presentation")
            if compact and defeated then
                t:Check(medal.defeated:GetWidth() < medal:GetWidth() and medal.defeated:GetAlpha() > .6
                    and medal.defeated:GetAlpha() < .85 and medal.portrait:GetAlpha() >= .94
                    and medal.fallback:GetAlpha() >= .94, "defeat mark stays clear while preserving the portrait")
            end
        end
    end
    t:Check(marks == math.min(total, compact and 5 or 7), "short or long encounter roster retains visible portraits")
    t:Check(frame.more:IsShown() == (total > marks), "overflow matches the remaining encounter count")
    if A.Store.Get("trackerOpacity") == 0 then
        t:Check(frame.face.parts[1]:GetAlpha() == 0 and frame.face.rim.parts[1]:GetAlpha() == 0
            and frame.name:GetAlpha() == 1 and frame:GetAlpha() == 1, "floating mode keeps tracker text foreground readable")
    end
    local clips = Live.Layout(t, frame, frame, "tracker")
    Live.Capture(t, 1, "tracker", clips, TrackerVisible)
end }
TL.Case{ id = "tracker.live.context-menu", cat = "tracker", class = "readonly", budget = 10, run = function(t)
    if not trackerRun then t:Skip("Start through /tuilab tracker.") end
    local frame = TwichUIAdventureTracker
    local menu = frame:GetScript("OnMouseUp")(frame, "RightButton")
    if not t:Check(menu and menu:IsVisible() and menu.owner == frame, "right-click opens the styled tracker menu") then return end
    t:Check(menu.items[1]:IsEnabled() and menu.items[2].text:GetText() == "Tracker settings",
        "mode and settings are the first menu actions")
    local clips = Live.Layout(t, menu, menu, "tracker-context-menu")
    Live.Capture(t, 2, "tracker-context-menu", clips, function() return TrackerVisible() and menu:IsVisible() end)
    A.UI.CloseMenu(frame)
end }
TL.Case{ id = "tracker.live.settings", cat = "tracker", class = "readonly", budget = 10, run = function(t)
    if not trackerRun then t:Skip("Start through /tuilab tracker.") end
    if not TrackerVisible() then TL.Runner.Stop("tracker closed"); return end
    local _, edited = A.TrackerLayout.Get("floating")
    if edited then
        if not t:Check(R:OpenSettings("adventureTracker"), "Tracker Settings opens from an edited run") then return end
        trackerSettingsOpen = true
        local designer = R.AdventureTrackerDesigner
        designer.Target("floating")
        t:Yield()
        local main, host = R.SettingsUI.Frame(), designer.Frame()
        local clips = Live.Layout(t, main, host, "tracker-settings")
        Live.Capture(t, 3, "tracker-settings", clips, function() return TrackerVisible() and host:IsVisible() end)
        return
    end
    local p = A.Tracker.SetAppearanceShown(true)
    if not t:Check(p and p:IsVisible(), "appearance settings open beside the real tracker") then return end
    t:Yield()
    local clips = Live.Layout(t, p, p, "tracker-settings")
    t:Check(p.sliders.trackerOpacity.slider:GetValue() == A.Store.Get("trackerOpacity"), "opacity control displays the saved setting")
    t:Check(p.sliders.trackerScale.slider:GetValue() == math.floor(A.Store.Get("trackerScale") * 100 + .5),
        "scale control displays the saved setting")
    for key, button in pairs(p.toggles) do t:Check(button:GetChecked() == A.Store.Get(key), "toggle displays the saved value " .. key) end
    Live.Capture(t, 3, "tracker-settings", clips, function() return TrackerVisible() and p:IsShown() end)
end }
TL.Case{ id = "tracker.live.diagnostics", cat = "tracker", class = "readonly", run = function(t)
    if not trackerRun then t:Skip("Start through /tuilab tracker.") end
    local sample = A.DungeonPosition.Read()
    t:Fact("tracker.position.status", sample.status)
    t:Fact("tracker.position.reason", sample.reason or "native")
    t:Fact("tracker.position.floor", sample.mapID or "unavailable")
    t:Fact("tracker.position.floor-source", sample.mapSource or "unavailable")
    t:Fact("tracker.position.source", sample.source or "unavailable")
    t:Fact("tracker.position.facing", sample.facing and "available" or "unavailable")
    t:Fact("tracker.position.restriction", sample.restriction or "none reported")
    t:Fact("tracker.position.named-area", A.DungeonPosition.AreaLabel(sample, trackerRun.instance) and "available" or "unavailable")
    t:Fact("tracker.position.named-area-source", sample.areaSource or "unavailable")
    if sample.instance and not sample.restriction and type(UnitPosition) == "function" then
        local ok, x, y, _, space = pcall(UnitPosition, "player")
        x, y, space = A.Ids.Plain(x), A.Ids.Plain(y), A.Ids.Plain(space)
        t:Fact("tracker.position.native-world-read", ok and type(x) == "number" and type(y) == "number"
            and type(space) == "number" and (x ~= 0 or y ~= 0) and "available" or "unavailable")
    end
    if sample.status == "live" then
        local instance = A.Runs.Content(trackerRun)
        local floor
        if instance then
            local map, _, _, _, overhead = A.Journal.MapPresentation(instance)
            floor = A.DungeonPosition.MatchFloor(sample,
                A.DungeonPosition.FloorBindings(trackerRun.instance, map and map.floors or overhead and { overhead }))
        end
        t:Fact("tracker.position.projected-floor", floor or "unavailable")
    end
    t:Check(sample.status ~= "live" or sample.instance == trackerRun.instance and sample.confidence == "direct",
        "any readable sample belongs to the active run and came from a direct API")
    Live.Diagnostics(t)
end }

function S.StartTracker()
    if TL.Runner.Active() or not A or not A.Tracker.IsShown() or InCombatLockdown() or W.IsShown() then
        R.Print("Use /tuilab tracker at a safe stop during a tracked run, with Adventure Center closed.")
        return false
    end
    local run, panel = A.Runs.Current(), A.Tracker.AppearanceFrame()
    if not run or (panel and panel:IsShown()) or A.UI.IsMenuShown(TwichUIAdventureTracker) or not Live.Begin("DT") then return false end
    trackerRun = run
    local lab = TL.Window.Frame()
    if lab then lab:Hide() end
    local function DoneTracker(sum)
        A.UI.CloseMenu(TwichUIAdventureTracker)
        A.Tracker.SetAppearanceShown(false)
        if trackerSettingsOpen then R.SettingsUI.Close(); trackerSettingsOpen = nil end
        trackerRun = nil
        Live.End()
        if sum then TL.Live.Finish(sum); R.Print("Dungeon Tracker evidence captured.") end
    end
    local ok = TL.Runner.Start(TL.Select({ tracker = true }), { cats = { "tracker" }, onDone = DoneTracker })
    if not ok then DoneTracker() end
    return ok
end

local navigationRun
function S.NavigationActive() return navigationRun ~= nil end

TL.Category{ id = "navigation", label = "Dungeon navigation live", optin = true }
TL.Case{ id = "navigation.live.maps", cat = "navigation", class = "readonly", budget = 16, run = function(t)
    if not navigationRun then t:Skip("Start through /tuilab navigation.") end
    local inst = A.Runs.Content(navigationRun)
    if not inst then t:Skip("This run has no Adventure Center map entry.") end
    local data, _, _, _, overhead = A.Journal.MapPresentation(inst)
    local position = A.DungeonPosition
    local bindings = position.FloorBindings(navigationRun.instance, data and data.floors or overhead and { overhead })
    local sample = position.Read()
    local floor = position.MatchFloor(sample, bindings)
    local reportedFloor = position.ReportedFloor(sample, bindings)
    t:Fact("navigation.position.status", sample.status)
    t:Fact("navigation.position.source", sample.source or "unavailable")
    t:Fact("navigation.position.reason", sample.reason or "native")
    t:Fact("navigation.position.restriction", sample.restriction or "none reported")
    t:Fact("navigation.position.restriction-state", sample.restrictionState or "not reported")
    t:Fact("navigation.position.ui-map-read", sample.mapRead or "not read")
    t:Fact("navigation.position.world-read", sample.worldRead or "not read")
    if not sample.restriction or sample.restriction == "map" and sample.restrictionState == "active" then
        -- Record whether the direct APIs returned plain data even on charts without a world registration.
        if sample.worldRead == "no matching registration" and type(UnitPosition) == "function" then
            local ok, x, y, z, id = pcall(UnitPosition, "player")
            x, y, z, id = A.Ids.Plain(x), A.Ids.Plain(y), A.Ids.Plain(z), A.Ids.Plain(id)
            t:Fact("navigation.world-api.readable", ok and type(x) == "number" and type(y) == "number"
                and type(z) == "number" and type(id) == "number" and id > 0 and (x ~= 0 or y ~= 0)
                and "yes · unregistered chart" or "no")
        end
        if sample.facing == nil and type(GetPlayerFacing) == "function" then
            local ok, value = pcall(GetPlayerFacing)
            t:Fact("navigation.facing-api.readable", ok and type(A.Ids.Plain(value)) == "number" and "yes" or "no")
        end
    end
    t:Fact("navigation.position.floor", floor or "unavailable")
    t:Fact("navigation.minimap.floor", reportedFloor or "unavailable")
    t:Fact("navigation.position.facing", sample.facing and "available" or "unavailable")
    local function SafeStop()
        return A.Runs.Current() == navigationRun and A.Runs.inside and not InCombatLockdown()
    end
    local pop = A.Routing.ShowPopout(inst, floor or reportedFloor)
    if not t:Check(pop and pop:IsVisible(), "Dungeon Routes opens for the current run") then return end
    t:Wait(.35)
    local shown = pop.floor or pop.backdrop
    local live, point = position.MatchFloor(position.Snapshot(), bindings)
    local displayedFloor = shown and shown[1]
    t:Fact("navigation.tank-assist.displayed-floor", displayedFloor or "unavailable")
    t:Fact("navigation.tank-assist.marker", pop.player:IsShown() and "visible" or "hidden")
    t:Check(pop.player:IsShown() == (live ~= nil and shown ~= nil and live == shown[1]),
        "the marker appears only for a supported live projection on the displayed floor")
    if pop.player:IsShown() and point then
        t:Check(pop.playerX == point.x and pop.playerY == point.y, "Dungeon Routes marker uses the projected chart coordinates")
    end
    Live.Capture(t, 1, "navigation-map", Live.Layout(t, pop, pop, "navigation-map"),
        function() return SafeStop() and pop:IsVisible() end)
    if not SafeStop() then return end
    A.Routing.ClosePopout()
    A.Open("journal", { instance = inst.id, tab = "map", mapFloor = displayedFloor })
    t:Wait(.35)
    if not t:Check(W.IsShown(), "the Journal opens the same dungeon map") then return end
    local frame, map = W.Frame(), A.Journal.map
    live, point = position.MatchFloor(position.Snapshot(), bindings)
    t:Fact("navigation.journal.displayed-floor", map.viewFloor or "unavailable")
    t:Fact("navigation.journal.marker", map.playerPin:IsShown() and "visible" or "hidden")
    if displayedFloor then t:Check(map.viewFloor == displayedFloor, "both captures show the same chart floor") end
    t:Check(map.playerPin:IsShown() == (live ~= nil and live == map.viewFloor),
        "the two maps apply the same projection boundary")
    if map.playerPin:IsShown() and point then
        t:Check(map.playerX == point.x and map.playerY == point.y, "Journal marker uses the projected chart coordinates")
    end
    Live.Capture(t, 2, "navigation-journal", Live.Layout(t, frame, frame, "navigation-journal"),
        function() return SafeStop() and W.IsShown() end)
    Live.Diagnostics(t)
end }

function S.StartNavigation()
    if TL.Runner.Active() or not A or not A.Runs.inside or W.IsShown() or A.Routing.Popout() then
        R.Print("Start /tuilab navigation at a safe stop during a tracked run with both maps closed.")
        return false
    end
    local run = A.Runs.Current()
    if not run or not Live.Begin("NAV") then return false end
    navigationRun = run
    if TL.Window.Frame() then TL.Window.Frame():Hide() end
    local function DoneNavigation(sum)
        A.Routing.ClosePopout()
        W.Hide()
        navigationRun = nil
        Live.End()
        if sum then TL.Live.Finish(sum); R.Print("Dungeon navigation evidence captured.") end
    end
    local ok = TL.Runner.Start(TL.Select({ navigation = true }), { cats = { "navigation" }, onDone = DoneNavigation })
    if not ok then DoneNavigation() end
    return ok
end

TL.Category{ id = "tracker-designer", label = "Tracker Designer live", optin = true }
local designer
function S.DesignerActive() return designer ~= nil end
function S.AcceptanceActive() return combined == true end
function S.AcceptancePoseCount() return S.PoseCount() + 4 end
local function DesignerVisible()
    return designer and R.SettingsUI and R.SettingsUI.IsPageActive("adventureTracker")
end

local function BeginDesigner()
    local started = TL.Runner.Now()
    local stages = {}
    local timing = { readOnly = true, now = TL.Runner.Now, record = function(stage, ms) stages[stage] = ms end }
    if not R:OpenSettings("adventureTracker", nil, timing) or not R.AdventureTrackerDesigner then return false end
    designer = R.AdventureTrackerDesigner
    designer.openStages = stages
    designer.openMs = ("%.2f"):format((TL.Runner.Now() - started) * 1000)
    designer.baselineFloating = A.Store.Get("trackerLayout")
    designer.baselineBroker = A.Store.Get("trackerBrokerLayout")
    started = TL.Runner.Now()
    designer.BeginDemo()
    designer.demoMs = ("%.2f"):format((TL.Runner.Now() - started) * 1000)
    return true
end

local function CloseDesigner()
    if not designer then return end
    designer.EndDemo()
    designer.baselineFloating, designer.baselineBroker = nil, nil
    designer.openMs, designer.demoMs, designer.openStages = nil, nil, nil
    designer = nil
    R.SettingsUI.Close()
end

local function CaptureDesigner(t, index, label, clips)
    Live.Capture(t, index + (combined and S.PoseCount() or 0), label, clips, DesignerVisible, true)
end

local function MeasureDesigner(t, label, action)
    local started = TL.Runner.Now()
    local result = action()
    t:Fact("designer." .. label .. ".ms", ("%.2f"):format((TL.Runner.Now() - started) * 1000))
    return result
end

TL.Case{ id = "tracker.designer.floating", cat = "tracker-designer", class = "readonly", budget = 10, run = function(t)
    if combined and not designer then
        CloseAdventure()
        if not t:Check(BeginDesigner(), "the Designer opens after the Adventure pages are restored") then return end
    end
    if not designer then t:Skip("Start through /tuilab tracker designer.") end
    local p = designer.Frame()
    t:Check(p:IsVisible() and p.sample:IsVisible(), "Tracker designer and sample are hosted in Settings")
    t:Check(p.appearance.menuHint:IsShown() and #p.appearance.switches.floating == 3,
        "appearance explains the right-click menu without an obsolete hover-controls toggle")
    local opacity = p.appearance.opacity.slider
    local defaultOpacity = opacity:GetValue()
    local rim = p.sampleBox.face.rim.parts[1]
    opacity:SetValue(0)
    t:Check(p.sampleBox.face.parts[1]:GetAlpha() == 0 and rim:GetAlpha() == 0
        and p.sample:GetAlpha() == 1, "zero-opacity preview hides the runtime material while retaining the sample")
    opacity:SetValue(40)
    t:Check(math.abs(rim:GetAlpha() - .70) < .01, "preview uses the live tracker rim contrast")
    opacity:SetValue(defaultOpacity)
    t:Fact("designer.open.ms", designer.openMs)
    for stage, ms in pairs(designer.openStages) do t:Fact("designer.open." .. stage .. ".ms", ("%.2f"):format(ms)) end
    t:Check(designer.openStages.navigate ~= nil and
        (designer.openStages["cold-load"] ~= nil or designer.openStages["already-loaded"] ~= nil),
        "opening metrics distinguish addon load from page navigation")
    t:Fact("designer.demo.ms", designer.demoMs)
    t:Check(MeasureDesigner(t, "preset.tank", function() return designer.Preset("Tank") end), "Tank preset loads")
    t:Check(designer.DropScroll(30, 100, 2, 120) == 6 and designer.DropScroll(90, 100, 118, 120) == 100
        and designer.DropScroll(45, 100, 60, 120) == 45, "drag edge scrolling is directional and bounded")
    local index, after = designer.DropPosition(7, 34, 5)
    t:Check(index == 2 and not after, "upper row edge inserts before the scrolled-to row")
    index, after = designer.DropPosition(23, 34, 5)
    t:Check(index == 2 and after, "lower row edge inserts after the scrolled-to row")
    local drag = R.MagicInventoryPage and R.MagicInventoryPage.Drag
    local grip = p.rows[1].grip
    grip:GetScript("OnDragStart")(grip)
    t:Check(drag.Active() and p.dragging == grip, "builder grip starts the shared drag")
    designer.Target("broker")
    grip:GetScript("OnDragStop")(grip)
    t:Check(not drag.Active() and p.dragging == nil and designer.Layout().preset == "Minimal",
        "switching targets cancels the drag without changing the broker layout")
    designer.Target("floating")
    t:Check(not p:DropComponent("name", { before = "portraits", part = p.rows[1].part }) and designer.Layout().preset == "Tank",
        "dropping at the original position preserves the current preset")
    t:Check(designer.Move("quests", "route", 2), "component can be inserted before Dungeon Routes")
    t:Check(designer.Configure("portraits", "count", 3), "portrait limit is configurable")
    t:Check(designer.Configure("quests", "label", true), "component label is configurable")
    local layout = designer.Layout()
    local i, portrait = A.TrackerLayout.Index(layout, "portraits")
    local j, quest = A.TrackerLayout.Index(layout, "quests")
    local k = A.TrackerLayout.Index(layout, "route")
    t:Check(i and j and k and j < k and portrait.count == 3 and quest.label, "editor round-trips catalog, order and appearance")
    t:Check(not designer.Shift("quests", -1) and designer.Shift("quests", 1) and designer.Shift("quests", -1),
        "keyboard reorder stays within the assigned row and is reversible")
    t:Check(p.sample.parts.route:IsVisible() and p.sample.parts.portraits.more:IsVisible(), "Tank preview and portrait overflow are rendered")
    local routeSample = p.sampleData.routeNote
    p.sampleData.routeNote = "Gather the group at the bend, let the patrol move out of sight, then cross the bridge and regroup beside the wall."
    p:Paint()
    local routePreview = p.sample.parts.route
    local _, lineSize = routePreview.note:GetFont()
    t:Check(routePreview.note:GetStringHeight() > lineSize and routePreview.note:GetStringHeight() + 19 <= routePreview:GetHeight(),
        "long Dungeon Routes guidance wraps within the preview instead of clipping at the first line")
    p.sampleData.routeNote = routeSample
    t:Check(p:DropComponent("quests", p.destinations[4]), "drag destinations move a component onto another row")
    local _, moved = A.TrackerLayout.Index(designer.Layout(), "quests")
    t:Check(moved and moved.row == 4 and designer.Move("quests", "route", 2), "the moved component can return to row two")
    t:Check(designer.Sample("Final boss defeated") and p.sample.parts.portraits.medals[3].defeat:IsVisible()
        and not p.sample.parts.route:IsShown(), "completed preview shows defeats and hides finished guidance")
    t:Check(designer.Sample("Start of run") and not p.sample.parts.portraits.medals[1].defeat:IsShown(),
        "opening preview shows the first encounter still pending")
    t:Check(designer.Sample("During run"), "mid-run preview restores the captured example")
    t:Check(designer.Remove("nextBoss"), "component can be removed")
    t:Check(not A.TrackerLayout.Index(designer.Layout(), "nextBoss"), "removed component leaves the preview layout")
    t:Yield()
    local clips = MeasureDesigner(t, "floating.layout", function()
        return Live.Layout(t, R.SettingsUI.Frame(), p, "tracker-designer")
    end)
    CaptureDesigner(t, 1, "tracker-designer", clips)
    local row = p.rows[assert(A.TrackerLayout.Index(designer.Layout(), "portraits"))]
    MeasureDesigner(t, "inspector.open", function() row:Click() end)
    t:Check(p.editor:IsVisible() and p.list:IsVisible() and not p.library:IsShown()
        and p.editor:GetLeft() > p.builder:GetRight(), "component controls occupy a separate column and leave the builder usable")
    t:Check(p.editor.count:IsVisible() and p.sample.parts.portraits:IsVisible(), "portrait count and its rendered sample stay visible together")
    clips = Live.Layout(t, R.SettingsUI.Frame(), p, "tracker-component-editor")
    CaptureDesigner(t, 2, "tracker-component-editor", clips)
    p.editor.close:Click()
end }

TL.Case{ id = "tracker.designer.broker", cat = "tracker-designer", class = "readonly", budget = 10, run = function(t)
    if not designer then t:Skip("Start through /tuilab tracker designer.") end
    MeasureDesigner(t, "target.broker", function() designer.Target("broker") end)
    t:Check(designer.Layout().preset == "Minimal", "broker layout is independent of the Tracker")
    for _, preset in ipairs({ "Compact", "Questing", "Detailed", "Custom" }) do
        t:Check(designer.Preset(preset) and designer.Layout().preset == preset, preset .. " preset is selectable")
    end
    t:Check(designer.Remove("emblem") and designer.Configure("deaths", "visible", false), "broker components can be removed or hidden")
    t:Check(A.TrackerLayout.Index(designer.Layout(), "quests") ~= nil, "broker supports quest progress")
    local sample = A.TrackerLayout.Preview()
    local plain = A.Broker.TrackerText(designer.Layout(), sample)
    local rich = A.Broker.TrackerText(designer.Layout(), sample, true)
    t:Check(plain:find("Ragefire Chasm", 1, true) and not plain:find("|T", 1, true)
        and plain:find("Quests 3/5", 1, true) and rich:find("|T", 1, true), "standard host labels and optional rich rendering")
    local aligned = A.TrackerLayout.Normalize({ version = 1, align = "Center", items = {
        { id = "time", align = "Right" }, { id = "name", align = "Left" }, { id = "bosses" },
    } })
    t:Check(A.Broker.TrackerText(aligned, sample) == "Ragefire Chasm · 2/4 bosses · 17:32",
        "standard broker fallback respects alignment order from the painted layout")
    local state = A.Broker.TrackerState()
    t:Check(state == "idle" or state == "hidden", "no live activity is fabricated outside the instance")
    t:Fact("tracker.broker.registered", A.Broker.TrackerExists() and "yes" or "host unavailable")
    t:Check(A.Store.Get("trackerLayout") == designer.baselineFloating and A.Store.Get("trackerBrokerLayout") == designer.baselineBroker,
        "demo leaves saved configurations untouched")
    t:Yield()
    local host = designer.Frame()
    if host.list:GetVerticalScrollRange() > 0 then
        local bar = host.list.ScrollBar
        t:Check(bar and bar:IsVisible() and bar:GetRight() <= host.list:GetRight() + 1, "overflow scrollbar appears within the builder")
    end
    local clips = MeasureDesigner(t, "broker.layout", function()
        return Live.Layout(t, R.SettingsUI.Frame(), host, "tracker-broker")
    end)
    CaptureDesigner(t, 3, "tracker-broker", clips)
    MeasureDesigner(t, "host-text.open", function() return designer.BrokerPreview("Standard text") end)
    t:Check(host.samplePlain:IsVisible() and not host.sample:IsVisible()
        and host.samplePlain:GetText() == plain, "standard preview is the exact plain broker host text")
    clips = Live.Layout(t, R.SettingsUI.Frame(), host, "tracker-broker-text")
    CaptureDesigner(t, 4, "tracker-broker-text", clips)
    t:Check(designer.BrokerPreview("Inline icons") and host.samplePlain:GetText()
        == (A.Store.Get("trackerBrokerRich") and rich or plain), "inline preview matches the configured compatible-host feed")
    designer.BrokerPreview("Painted layout")
    t:Check(host.sample:IsVisible() and not host.samplePlain:IsVisible(), "painted broker preview can be restored")
    t:Check(designer.CopyOther() and designer.Layout().preset == "Custom",
        "the broker can copy the floating layout through its isolated draft")
    local _, count = A.TrackerLayout.Index(designer.Layout(), "portraits")
    t:Check(count and count.count == 3 and designer.Configure("portraits", "count", 5),
        "the copied portrait setting can be edited independently")
    designer.Target("floating")
    local _, original = A.TrackerLayout.Index(designer.Layout(), "portraits")
    t:Check(original and original.count == 3 and A.Store.Get("trackerBrokerLayout") == designer.baselineBroker,
        "copy and subsequent edits preserve the other target and live configuration")
end }

TL.Case{ id = "tracker.designer.warm", cat = "tracker-designer", class = "readonly", run = function(t)
    if not designer then t:Skip("Start through /tuilab tracker designer.") end
    for i = 1, 3 do
        MeasureDesigner(t, "warm.floating." .. i, function() designer.Target("floating") end)
        t:Yield()
        MeasureDesigner(t, "warm.broker." .. i, function() designer.Target("broker") end)
        t:Yield()
    end
end }

TL.Case{ id = "tracker.designer.diagnostics", cat = "tracker-designer", class = "readonly", run = function(t)
    if not designer then t:Skip("Start through /tuilab tracker designer.") end
    Live.Diagnostics(t)
end }

function S.StartDesigner()
    if TL.Runner.Active() or A.Runs.inside or InCombatLockdown() or W.IsShown()
        or R.SettingsUI and R.SettingsUI.IsShown() then
        R.Print("Start the Tracker Designer sweep outside combat and instances with Settings and Adventure Center closed.")
        return false
    end
    if not Live.Begin("TD") then return false end
    if not BeginDesigner() then
        Live.End()
        return false
    end
    local lab = TL.Window.Frame()
    if lab then lab:Hide() end
    local function Done(sum)
        CloseDesigner()
        Live.End()
        TL.Live.ShowWindow()
        if sum then TL.Live.Finish(sum) end
    end
    local cats = { ["tracker-designer"] = true }
    local ok = TL.Runner.Start(TL.Select(cats), { cats = { "tracker-designer" }, onDone = Done })
    if not ok then Done() end
    return ok
end

function S.StartAcceptance()
    if TL.Runner.Active() then return false end
    combined = true
    if not BeginAdventure() then combined = nil; return false end
    local cases = TL.Select({ adventure = true })
    for _, case in ipairs(TL.Select({ ["tracker-designer"] = true })) do cases[#cases + 1] = case end
    local function Finish(summary)
        CloseDesigner()
        combined = nil
        if summary then Done(summary)
        else CloseAdventure(); Live.End(); TL.Live.ShowWindow() end
    end
    local ok = TL.Runner.Start(cases, { cats = { "adventure-acceptance" }, onDone = Finish })
    if not ok then Finish() end
    return ok
end
