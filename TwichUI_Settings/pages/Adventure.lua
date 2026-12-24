-- TwichUI settings: Adventure Center (adventure/): the switch, the run tracker, the summary card, Group Finder badges and
-- the private Player Journal's tooltip line. Records (wishlist, runs, ratings, notes, readiness profiles) are not here.

local R = TwichUI
local K = R.SettingsKit

K.Page({
    key = "adventure", icon = "explore", name = "Adventure Center", order = 62, group = "journey",
    description = "Where to go next, groups and recruits, the loot index and wishlist, readiness, and a private player journal.",
    keywords = "adventure center dungeon raid journal loot index wishlist tracker run summary readiness bank shopping player rating notes group finder recommend",
    overview = {
        label = "Adventure Center", tip = "Recommendations, group finding, loot index, readiness and a private player journal.",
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
        Button("Adventure Center", "Show window", function()
            K.CloseOptions()
            if A and A.Open then A.Open("overview") end
        end, "Opens the Adventure Center (same as typing /tui adventure).")

        Header("After a run", "Choose what you see when a run ends.")
        Pref("adventureSummaryShown", "summaryShown", "Show a run summary card",
            "When you leave an instance after a kill, or clear it, a card lists bosses, quests progressed, gold looted, items, deaths and time, with an optional Rate group button.", main)
        Pref("adventureReviewReminder", "reviewReminder", "Suggest rating the group on the summary",
            "Adds a quiet line to the summary card inviting you to rate the people you ran with. Rating is always optional and private. Off by default.", main)

        Header("Group Finder", "Listing suggestions and badges.")
        Pref("adventureBadgeRecommend", "badgeRecommend", "Show suggested dungeons",
            "Shows level-appropriate and upcoming dungeons above the Group Finder. Hide suggestions to show more listings.", main)
        Pref("adventureBadgeWishlist", "badgeWishlist", "Mark listings with your wishlist drops",
            "A small star and count on a listing when its own dungeon drops items on your wishlist. Off by default.", main)
        Pref("adventureBadgeRating", "badgeRating", "Mark leaders you have met",
            "Your private rating, or how many runs you shared, beside a leader or solo player whose full name is in your Player Journal. A first name that matches more than one person shows \"Name match?\", never a rating. Off by default.", main)
        local GF = R.GroupFinder
        if GF and GF.Model and GF.SetOption then
            local model = GF.Model
            local function GroupToggle(key, label, tooltip)
                return ProxyToggle("groupFinder_" .. key, label, tooltip, model.OPTION_DEFAULTS[key],
                    function() return model.GetOption(key) end, function(v) GF.SetOption(key, v == true) end)
            end
            local function GroupSetting(key, kind, label)
                return Proxy("groupFinder_" .. key, kind, label, model.OPTION_DEFAULTS[key],
                    function() return model.GetOption(key) end, function(v) GF.SetOption(key, v) end)
            end
            local function Live() return model.GetOption("liveUpdates") end
            local function Notice() return model.GetOption("recruitAlerts") end
            local live = GroupToggle("liveUpdates", "Follow live listing updates",
                "Update the results of your last search when Forever announces a change. Applies to both group and player listings while the browser is open. Search and Refresh fetch results when you click them.")
            local interval = GroupSetting("liveInterval", K.NUMBER, "Live update interval (seconds)")
            Under(K.Slider(interval, 1, 15, "Collect multiple listing-list changes before updating the browser."), live, Live)
            Header("Recruitment alerts", "Choose the recruits you want to be notified about and how they appear.")
            local notice = GroupToggle("recruitAlerts", "Notice matching recruits",
                "In Recruit Players, review new listings that meet your filters and at least one role below. The review button opens the listing without contacting the player.")
            Under(GroupToggle("recruitTank", "Notice tanks", "The listing advertises Tank and matches your recruitment filters."), notice, Notice)
            Under(GroupToggle("recruitHealer", "Notice healers", "The listing advertises Healer and matches your recruitment filters."), notice, Notice)
            Under(GroupToggle("recruitDamage", "Notice damage dealers", "The listing advertises DPS and matches your recruitment filters."), notice, Notice)
            Under(GroupToggle("recruitHighlight", "Highlight matching recruits", "Shows an amber edge and match reason on the listing."), notice, Notice)
            Under(GroupToggle("recruitPrioritize", "Show matching recruits first", "Keeps your sort order within matched and other results."), notice, Notice)
            Under(GroupToggle("recruitMotion", "Animate new match highlights", "A brief pulse follows your motion preferences."), notice, Notice)
            Header("Sounds", "Recruitment notification.")
            local recruitSound = Under(K.Dropdown(GroupSetting("recruitSound", K.STRING, "Recruitment notification sound"), function() return model.SOUND_CHOICES end,
                "Plays once when a successful update brings in matching candidates."), notice, Notice)
            -- its own stored values, shown in the shared sound browser with the file each one plays
            recruitSound.media = { kind = "sound", options = { onlyEntries = true, default = "off", entries = function()
                local out = {}
                for _, choice in ipairs(model.SOUND_CHOICES) do
                    local file = model.SOUND_FILES[choice[1]]
                    out[#out + 1] = { id = choice[1], name = choice[2], path = file and R:SoundPath(file), category = file and "Sounds" or "Silent" }
                end
                return out
            end } }
            Header("Preview listings", "Inspect the Group Finder using sample listings.")
            Button("Group Finder preview", "Open preview", function() GF.Window.ShowPreview() end,
                "Try sample party tooltips, filled and open roles, and recruitment alerts using made-up listings.")
        end

        -- The route window already owns these preferences. Expose their existing
        -- values alongside the Tracker while retaining its actual map editor.
        if S and A.Routing then
            Header("Tank Assist", "Configure the dungeon map and verified-stop guidance. Choose the route or atlas in the Adventure Center.")
            Under(Button("Dungeon routes", "Open map journal", function()
                K.CloseOptions()
                A.Open("journal", {tab="map", tankAssist=true})
            end, "Browse dungeon maps and routes, choose verified guidance, or edit your private route."), main, On)
            local function Set(key, value)
                if S.Set(key, value) then
                    if A.Routing.RefreshPopoutPreferences then A.Routing.RefreshPopoutPreferences(key) end
                end
            end
            local function RouteToggle(key, label, tip)
                return Under(ProxyToggle(key,label,tip,S.DEFAULTS[key],function() return S.Get(key) end,
                    function(v) Set(key,v == true) end),main,On)
            end
            local function RouteNumber(key,label,min,max,tip,scale)
                scale=scale or 1
                return Under(K.Slider(Proxy(key,K.NUMBER,label,S.DEFAULTS[key]*scale,
                    function() return S.Get(key)*scale end,function(v) Set(key,v/scale) end),min,max,tip),main,On)
            end
            RouteToggle("routeAutoProgress", "Advance at verified route stops", "Advance guidance when verified route stops are reached.")
            RouteToggle("routeMapFollowFloor", "Follow player floor", "Change the map floor when the player's floor is verified.")
            RouteToggle("routeMapFollow", "Center on player", "Follow the player's position when it is available on the map.")
            Header("Dungeon map appearance", "Adjust the separate route window. The route, selected stops and recorded points are retained.")
            RouteNumber("routeMapScale", "Map scale (%)",65,125,"Scale of the floating dungeon map.",100)
            RouteNumber("routeMapOpacity", "Map opacity (%)",0,100,"Opacity of the floating dungeon map.")
            RouteNumber("routeMapWidth", "Map width",480,960,"Width of the separate map window.")
            RouteNumber("routeMapHeight", "Map height",340,800,"Height of the separate map window.")
            RouteToggle("routeMapLocked", "Lock position and size", "Prevent dragging or resizing the map window.")
            RouteToggle("routeMapFade", "Fade when idle", "Fade the map window when the pointer is away.")
            RouteNumber("routeMapFadeDelay", "Fade delay (seconds)",1,120,"Time before the map fades when idle.")
        end

        Header("Player Journal", "Your own ratings, tags and notes about people you have grouped with. Kept on this computer. Never sent to anyone or any addon, never combined into a score, and never used to remove or decline anyone.")
        Pref("adventureRatingTooltips", "ratingTooltips", "Show your rating on player tooltips",
            "Adds one line to the tooltip of a player in your journal: your rating and runs together. Only you see it. Off by default.", main)
    end,
})
