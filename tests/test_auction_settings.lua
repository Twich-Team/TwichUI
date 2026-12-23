dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")
local c, S = SettingsClient({ beforeDescribe = function(client)
    client.C_AuctionHouse = client.C_AuctionHouse or {}
    for _, action in ipairs({ "PostItem", "PostCommodity", "PlaceBid", "CancelAuction" }) do
        client.C_AuctionHouse[action] = function() error("settings must not transact") end
    end
end })
local R, K = c.TwichUI, S.K
local page, cards, switches, details = K.pages.goldLedger, {}, {}, nil
for _, row in ipairs(page.rows) do
    if row.card then cards[#cards + 1] = row.card end
    if row.switch then switches[row.switch] = row end
    if row.settingsSecondary then details = row end
end
assert(#cards == 1 and details and details:GetName() == "What is tracked")
assert(not switches.auctionPosting, "the removed Sell from Bags tab has no setting")
local setting = switches.mailGoldSummary.setting
local before = setting:GetValue()
setting:SetValue(false)
assert(not R:Enabled("mailGoldSummary") and cards[1].summary():find("Off", 1, true))
setting:SetValue(true)
assert(R:Enabled("mailGoldSummary") and cards[1].summary():find("On", 1, true))
setting:SetValue(before)
assert(cards[1].consequence:find("not profit", 1, true))
print("AUCTION SETTINGS PASSED")
