-- Art routes consume discovered game data; native file IDs stay the fallback.
local D = TwichUI.Databars
local prefix = "forged_"
local professions = {
    [171] = "alchemy", [164] = "blacksmithing", [185] = "cooking", [333] = "enchanting",
    [202] = "engineering", [129] = "first_aid", [356] = "fishing", [182] = "herbalism",
    [773] = "inscription", [755] = "jewelcrafting", [165] = "leatherworking", [186] = "mining",
    [393] = "skinning", [197] = "tailoring",
}
local currencies = { ["Tarnished Undermine Real"] = "undermine_real", ["Honor Points"] = "honor", ["Merchant's Favor"] = "merchants_favor" }
local actions = { free_slot = "bag_slot_cleanup", bag_pickup = "bag_slot_cleanup", calendar = "calendar",
    broker = "external_broker", memory_collect = "garbage_collect", gold = "ledger", performance = "performance",
    quiet = "quiet_screen", reload_ui = "reload_ui", restedxp = "rested_xp", repair_search = "search", search = "search",
    settings = "settings", support = "support", unlock = "unlock_mode" }
function D.ActionArtwork(id, state)
    if id == "spoken" then return prefix .. (state == "Off" and "spoken_muted" or "spoken_on") end
    return actions[id] and (prefix .. actions[id])
end
function D.ReadingArtwork(instance, data)
    local provider = instance.provider
    if provider == "micro_menu" then return prefix .. "micro_menu" end
    if provider == "fps" then return prefix .. "performance" end
    if not data then return end
    if provider == "mail" then
        return (data.pending and instance.mailPresentIcon or not data.pending and instance.mailEmptyIcon)
            or (prefix .. (data.pending and "mail_present" or "mail_absent"))
    elseif provider == "profession" and instance.professionIconMode ~= "native" then
        for _, profession in ipairs(data.learned or {}) do
            if profession.id == instance.professionID then
                local name = professions[profession.id]
                return prefix .. (name and ("profession_" .. name) or "profession_generic")
            end
        end
    elseif provider == "hearthstone" and instance.travelIconMode ~= "native" and (not instance.itemID or instance.itemID == 6948) then
        return prefix .. (data.remaining == 0 and "hearth_ready" or "hearth_cooldown")
    elseif provider == "currency" and instance.currencyIconMode ~= "native" then
        local name = currencies[data.name]
        if name then return prefix .. "currency_" .. name end
    end
end
