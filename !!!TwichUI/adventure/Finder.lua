-- Adventure Center: Group Finder page. Illustrated suggestions above the TwichUI Group Finder browser (Find a group /
-- Recruit players, role and dungeon filters, search, refresh, detail panel). Joining, applying and listing stay
-- Blizzard's own: the browser's actions are the native sign-up or a clearly labelled whisper. Wishlist and private
-- rating badges are opt-in (Settings) and read only your own records.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window
local G = {}

W.Register("groupFinder", { label = "Group Finder", icon = "profilesSharing",
    tip = "Find a group or recruit players. Suggestions above it come from your level, quests and wishlist. Joining and listing stay Blizzard's own.",
    Build = function(host)
        G.strip = CreateFrame("Frame", nil, host); G.strip:SetPoint("TOPLEFT"); G.strip:SetSize(W.CONTENT_W, 110)
        G.title = UI.Text(G.strip, 17, true); G.title:SetPoint("TOPLEFT", 4, -2); G.title:SetText("Suggested for you")
        G.hint = UI.Text(G.strip, 12, false, UI.MUTED); G.hint:SetPoint("LEFT", G.title, "RIGHT", 12, -1); G.hint:SetSize(470, 14)
        G.hint:SetText("Click a card to search for groups in that instance.")
        G.native = UI.Button(G.strip, "Blizzard Group Finder", nil, nil, 170, 24, function() if R.GroupFinder.ReturnToNative then R.GroupFinder.ReturnToNative() end end)
        G.native:SetPoint("TOPRIGHT", 0, 0)
        UI.Tip(G.native, "Blizzard Group Finder", "Opens Blizzard's own Group Finder, where you list a group or sign up.")
        G.cards = {}
        local cw = math.floor((W.CONTENT_W - 30) / 4)
        for i = 1, 4 do
            local c = W.Card(G.strip, cw, 78, true)
            c:SetPoint("TOPLEFT", (i - 1) * (cw + 10), -28)
            G.cards[i] = c
        end
        G.none = UI.Text(G.strip, 13, false, UI.MUTED, true); G.none:SetPoint("TOPLEFT", 4, -40); G.none:SetSize(880, 40)
        G.host = CreateFrame("Frame", nil, host); G.host:SetPoint("TOPLEFT", 33, -140); G.host:SetSize(920, 505)
        G.combat = UI.Text(G.host, 15, true, UI.MUTED, true); G.combat:SetPoint("CENTER"); G.combat:SetSize(500, 60); G.combat:SetJustifyH("CENTER")
    end,
    Shown = function(arg)
        local shown = A.Store.Get("badgeRecommend")
        G.strip:SetShown(shown)
        G.host:ClearAllPoints(); G.host:SetPoint("TOPLEFT", (W.CONTENT_W - 920) / 2, shown and -140 or -44)
        local ok, why = R.GroupFinder.Open(G.host)
        G.combat:SetShown(not ok)
        G.combat:SetText(UI.Plain(why or "The Group Finder is unavailable on this client."))
        if ok and type(arg) == "table" and arg.instance then
            local inst = A.Content.Instance(arg.instance)
            if inst and R.GroupFinder.SetActivities then
                local ids = W.ActivitiesFor(inst)
                if next(ids) then R.GroupFinder.SetActivities(ids, false) end
            end
        end
    end,
    Hidden = function() if R.GroupFinder.Window and R.GroupFinder.Window.IsEmbedded and R.GroupFinder.Window.IsEmbedded() then R.GroupFinder.OnWindowHidden() end end,
    Render = function()
        if not G.strip:IsShown() then return end
        local top = A.Recommend.Top(4)
        for i, c in ipairs(G.cards) do c:SetEntry(top[i]) end
        G.none:SetShown(#top == 0)
        G.none:SetText("Nothing suits your level right now. Choose dungeons below to search them, or hide this strip in Settings.")
    end })
