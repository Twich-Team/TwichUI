-- TwichUI settings: mail gold (auction/Mail.lua).

local R = TwichUI
local K = R.SettingsKit

K.Page({
    key = "auction", icon = "auctionHouse", name = "Auction House", order = 80, group = "everyday",
    description = "See what your mail brought in.",
    keywords = "ah auction sell post price listing bags mail mailbox gold collected summary",
    overview = {
        label = "Auction House", tip = "The mail gold summary.",
        status = function() return K.OnOff(R:Enabled("mailGoldSummary")) end,
    },
    build = function()
        K.Card({
            title = "Track money collected from mail", icon = "reviewChanges",
            what = "See a private chat total when you close the mailbox after collecting money.",
            summary = function()
                return R:Enabled("mailGoldSummary") and "On · one total per mailbox visit"
                    or "Off · no collection summary"
            end,
            consequence = "Money received, not profit. Fees and deposits are not subtracted; nothing is saved.",
        })
        K.Toggle("mailGoldSummary", "Show collected mail gold",
            "Counts auction proceeds and money sent by players that actually reaches you during this visit. No money collected means no message.")
        local details = K.Header("Totals explained", "Read before relying on a mail total.")
        details.settingsSecondary = true
        K.Status("Mail total", function() return "Received this visit" end, function() return "Starts fresh each visit. Excludes waiting mail, COD payments, postage and unrelated gold changes." end)
    end,
})
