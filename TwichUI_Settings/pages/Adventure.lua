-- TwichUI settings: Adventure Center (adventure/): the switch, the run tracker, the summary card, Group Finder badges and
-- the private Player Journal's tooltip line. Records (wishlist, runs, ratings, notes, readiness profiles) are not here.

local R = TwichUI
local K = R.SettingsKit

K.Page({
    key = "adventure", icon = "explore", name = "Adventure Center", order = 62, group = "journey",
    description = "Where to go next, a run tracker, the loot index and wishlist, readiness, and a private player journal.",
    keywords = "adventure center dungeon raid journal loot index wishlist tracker run summary readiness bank shopping player rating notes group finder recommend",
    overview = {
        label = "Adventure Center", tip = "Recommendations, run tracker, loot index, readiness and a private player journal.",
        status = function() return K.OnOff(R:Enabled("adventureCenter")) end,
    },
    build = function()
        local Header, Toggle, Button, Under, Proxy, ProxyToggle = K.Header, K.Toggle, K.Button, K.Under, K.Proxy, K.ProxyToggle
        local A = R.Adventure
        local S = A and A.Store
        local function On() return R:Enabled("adventureCenter") end
        local function Pref(variable, key, label, tooltip, parent)
            if not S then return end
            local row = ProxyToggle(variable, label, tooltip, S.DEFAULTS[key], function() return S.Get(key) end, function(v) S.Set(key, v == true) end)
            Under(row, parent, On)
            return row
        end

        Header("Adventure Center", "One window for the Group Finder, the dungeon and raid journal, the loot index, readiness and your player journal. Off: the Group Finder opens on its own, as before.")
        local main = Toggle("adventureCenter", "Use the Adventure Center",
            "On by default. Opens the Group Finder inside the Adventure Center and starts the run tracker in party dungeons and raids. Off: nothing listens, the tracker is hidden, and the TwichUI Group Finder opens in its own window exactly as before. Your records are kept either way.")
        Button("Adventure Center", "Open", function()
            K.CloseOptions()
            if A and A.Open then A.Open("overview") end
        end, "Opens the Adventure Center (same as typing /tui adventure).")

        Header("Run tracker", "A compact strip while you are in a party dungeon or raid: bosses in order, time, gold looted, deaths, wishlist drops still possible and items seen.")
        Pref("adventureTrackerShown", "trackerShown", "Show the run tracker in dungeons and raids",
            "Shows the tracker when a run starts. Runs are recorded either way; you can hide it for one run from its menu.", main)
        Pref("adventureTrackerCompact", "trackerCompact", "Compact tracker",
            "One line without the boss medallions.", main)
        Pref("adventureTrackerLocked", "trackerLocked", "Lock the tracker in place",
            "Off: drag the tracker to move it. Right-click it for its menu, including Reset position.", main)
        if S then
            local scale = Proxy("adventureTrackerScale", K.NUMBER, "Tracker size (%)", 100,
                function() return math.floor(S.Get("trackerScale") * 100 + .5) end,
                function(v) S.Set("trackerScale", math.floor(tonumber(v) or 100) / 100) end)
            Under(K.Slider(scale, 60, 160, "The tracker's size, from 60% to 160% of normal."), main, On)
        end
        Pref("adventureStatTime", "statTime", "Show time", "Time since you entered. A reload or a short trip out continues the same run.", main)
        Pref("adventureStatGold", "statGold", "Show gold looted", "Money looted in the run. Vendor sales, mail, trades, the bank and the Auction House never count.", main)
        Pref("adventureStatDeaths", "statDeaths", "Show your deaths", "How many times you died in this run.", main)
        Pref("adventureStatWishlist", "statWishlist", "Show wishlist drops still possible", "Starred items whose boss you have not defeated yet in this run.", main)
        Pref("adventureStatLoot", "statLoot", "Show items seen", "Item drops you saw in this run, yours and your group's.", main)
        Pref("adventureStatXP", "statXP", "Show experience", "Experience gained in this run, where the client reports it. Off by default.", main)

        Header("After a run", "A short summary when you leave an instance or finish it.")
        Pref("adventureSummaryShown", "summaryShown", "Show a run summary card",
            "When you leave an instance after a kill, or clear it, a card lists bosses, quests progressed, gold looted, items, deaths and time, with an optional Rate group button.", main)
        Pref("adventureReviewReminder", "reviewReminder", "Suggest rating the group on the summary",
            "Adds a quiet line to the summary card inviting you to rate the people you ran with. Rating is always optional and private. Off by default.", main)

        Header("Group Finder", "What the Adventure Center adds to the Group Finder. Joining, signing up and listing stay Blizzard's own.")
        Pref("adventureBadgeRecommend", "badgeRecommend", "Show recommendations above the Group Finder",
            "Up to four dungeons worth running and why: wishlist drops, unfinished quests in your log, reputation rewards not yet reached.", main)
        Pref("adventureBadgeWishlist", "badgeWishlist", "Mark listings with your wishlist drops",
            "A small star and count on a listing when its own dungeon drops items on your wishlist. Off by default.", main)
        Pref("adventureBadgeRating", "badgeRating", "Mark leaders you have met",
            "Your private rating, or how many runs you shared, beside a leader or solo player whose full name is in your Player Journal. A first name that matches more than one person shows \"Name match?\", never a rating. Off by default.", main)

        Header("Player Journal", "Your own ratings, tags and notes about people you have grouped with. Kept on this computer. Never sent to anyone or any addon, never combined into a score, and never used to remove or decline anyone.")
        Pref("adventureRatingTooltips", "ratingTooltips", "Show your rating on player tooltips",
            "Adds one line to the tooltip of a player in your journal: your rating and runs together. Only you see it. Off by default.", main)
    end,
})
