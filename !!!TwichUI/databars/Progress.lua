-- Progress readers use the same provider contract as the ordinary datatexts.
local D = TwichUI.Databars
local Readable, Number, Whole = D.Readable, D.Number, D.Whole

local function Has(f) return type(f) == "function" end
local function CheckReadable(a, b, c)
    return Readable(a) and Readable(b) and Readable(c)
end

D.RegisterSource("xp", {
    world = true, provenance = "UnitXP / UnitXPMax",
    events = { PLAYER_XP_UPDATE = true, PLAYER_LEVEL_UP = true, UPDATE_EXHAUSTION = true },
    available = function() return Has(UnitXP) and Has(UnitXPMax) and Has(UnitLevel) end,
    read = function()
        local level = UnitLevel("player")
        if not Readable(level) then return "restricted", nil, "level" end
        local cap = Has(GetMaxPlayerLevel) and GetMaxPlayerLevel()
        local atCap = Number(level) and Number(cap) and cap > 0 and level >= cap
        if atCap then return "ready", { level = level, capped = true } end
        local amount, total = UnitXP("player"), UnitXPMax("player")
        if not CheckReadable(amount, total) then return "restricted", nil, "experience" end
        if not Number(total) or total <= 0 or not Whole(amount, 0, total) then
            return "unavailable", nil, "experience"
        end
        local rested = Has(GetXPExhaustion) and Number(GetXPExhaustion()) or nil
        return "ready", { level = Number(level), amount = amount, total = total, rested = rested and rested > 0 and rested or nil }
    end,
})

D.RegisterProvider("xp", {
    source = "xp", label = "Experience", category = "Progression",
    format = function(instance, data)
        if data.capped then return "Max level" end
        local percent = ("%d%%"):format(math.floor(100 * data.amount / data.total))
        local fields = {}
        if data.level and instance.xpLevel ~= "off" and (instance.format ~= "compact" or instance.xpLevel == "on") then
            fields[#fields + 1] = ("Level %d"):format(data.level)
        end
        if instance.xpAmount == "on" then fields[#fields + 1] = ("%d / %d"):format(data.amount, data.total) end
        if instance.xpPercent ~= "off" then fields[#fields + 1] = percent end
        return table.concat(fields, "  ·  ")
    end,
})

D.RegisterSource("watched_reputation", {
    world = true, provenance = "C_Reputation.GetWatchedFactionData",
    events = { UPDATE_FACTION = true },
    available = function() return C_Reputation and Has(C_Reputation.GetWatchedFactionData) end,
    read = function(selection)
        if selection and not Has(C_Reputation.GetFactionDataByID) then return "unavailable", nil, "missing-api" end
        local watched
        if selection then watched = C_Reputation.GetFactionDataByID(selection)
        else watched = C_Reputation.GetWatchedFactionData() end
        if not Readable(watched) then return "restricted", nil, "watched-faction" end
        if watched == nil then return selection and "unavailable" or "empty", nil, "no-watched-faction" end
        if not D.PlainTable(watched) then return "restricted", nil, "watched-faction" end
        local id = watched.factionID
        if not Readable(id) then return "restricted", nil, "faction-id" end
        if id == 0 then return "empty", nil, "no-watched-faction" end
        local name, reaction = watched.name, watched.reaction
        if not CheckReadable(name, reaction) then return "restricted", nil, "faction-name" end
        if type(name) ~= "string" or name == "" or not Number(id) then return "unavailable", nil, "faction-name" end
        -- Only the standard reaction thresholds are represented here. These
        -- tests follow the distinctions used by Blizzard's reputation widget.
        local major = Has(C_Reputation.IsMajorFaction) and C_Reputation.IsMajorFaction(id)
        local paragon = Has(C_Reputation.IsFactionParagonForCurrentPlayer) and C_Reputation.IsFactionParagonForCurrentPlayer(id)
        if not CheckReadable(major, paragon) then return "restricted", nil, "faction-kind" end
        if major or paragon then
            return "unavailable", nil, "special-faction"
        end
        if C_GossipInfo and Has(C_GossipInfo.GetFriendshipReputation) then
            local friendship = C_GossipInfo.GetFriendshipReputation(id)
            if not Readable(friendship) then return "restricted", nil, "faction-kind" end
            if D.PlainTable(friendship) and Number(friendship.friendshipFactionID) and friendship.friendshipFactionID > 0 then
                return "unavailable", nil, "special-faction"
            end
        end
        local rank = Whole(reaction, 1, 8)
        local standing = rank and _G["FACTION_STANDING_LABEL" .. rank]
        if rank == 8 then return "ready", { name = name, factionID = id, rank = standing, capped = true } end
        local value, first, last = watched.currentStanding, watched.currentReactionThreshold, watched.nextReactionThreshold
        if not CheckReadable(value, first, last) then return "restricted", nil, "faction-progress" end
        if not Number(first) or not Number(last) or last <= first or not Number(value) or value < first or value > last then
            return "unavailable", nil, "faction-progress"
        end
        return "ready", { name = name, factionID = id, rank = standing, amount = value - first, total = last - first }
    end,
})

D.RegisterProvider("watched_reputation", {
    source = "watched_reputation", selector = "factionID", optionalSelection = true, label = "Reputation", category = "Progression",
    format = function(instance, data)
        local parts = {}
        if instance.reputationName ~= "off" then parts[#parts + 1] = data.name end
        if instance.reputationRank ~= "off" and (instance.format ~= "compact" or instance.reputationRank == "on") then
            parts[#parts + 1] = data.rank or (data.capped and "Max rank" or nil)
        end
        if data.total then
            if instance.reputationAmount == "on" then parts[#parts + 1] = ("%d / %d"):format(data.amount, data.total) end
            if instance.reputationPercent ~= "off" then parts[#parts + 1] = ("%d%%"):format(math.floor(100 * data.amount / data.total)) end
        end
        return table.concat(parts, " · ")
    end,
})
