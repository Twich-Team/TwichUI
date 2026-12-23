-- TwichUI settings: Gold Ledger. The mail total switch (auction/Mail.lua) and what the recorder (auction/Ledger.lua) tracks.

local R = TwichUI
local K = R.SettingsKit

-- Lg.Status(): why is nil while recording, else "held", "unavailable", "off" or "stopped".
local WHY = {
    held = { "Paused", "A newer TwichUI saved this ledger. It is kept unchanged until TwichUI is updated." },
    off = { "Off", "Turn on Workshop to record. Entries already saved are kept." },
    unavailable = { "Unavailable", "The recorder has not started yet." },
    stopped = { "Stopped", "The recorder is not listening right now." },
}
local function Recording()
    local status = R.Ledger and R.Ledger.Status() or { why = "unavailable" }
    local words = status.why and (WHY[status.why] or WHY.unavailable)
    if words then return words[1], words[2] end
    return "Recording", "Gold this character gains and spends is being saved."
end

K.Page({
    key = "goldLedger", icon = "auctionHouse", name = "Gold Ledger", order = 80, group = "everyday",
    description = "Follow the gold your character gains and spends.",
    keywords = "gold ledger money income spending mail mailbox collected summary auction proceeds",
    overview = {
        label = "Gold Ledger", tip = "What the Gold Ledger records, and the collected mail gold total.",
        status = function() return (Recording()) end,
    },
    build = function()
        K.Card({
            title = "Collected mail gold", icon = "reviewChanges",
            what = "See a private chat total when you close the mailbox after collecting money.",
            summary = function()
                return R:Enabled("mailGoldSummary") and "On · one total per mailbox visit"
                    or "Off · no collection summary"
            end,
            consequence = "Money received, not profit. Fees and deposits are not subtracted; the total is not saved.",
        })
        K.Toggle("mailGoldSummary", "Show collected mail gold",
            "Counts auction proceeds and money sent by players that actually reaches you during this visit. No money collected means no message.")
        local details = K.Header("What is tracked", "The ledger records while Workshop is on. Open Workshop to read it.")
        details.settingsSecondary = true
        K.Status("Recording", function() return (Recording()) end, function() return select(2, Recording()) end)
        K.Status("Gold changes", function() return "Exact amounts" end, function() return "Each change to this character's gold, saved on this computer." end)
        K.Status("Sources", function() return "Only when confirmed" end, function() return "A change the game does not clearly explain stays Unclassified." end)
        K.Status("Mail total", function() return "Received this visit" end, function() return "Starts fresh each visit. Excludes waiting mail, COD payments, postage and unrelated gold changes." end)
    end,
})
