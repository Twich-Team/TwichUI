-- The gold ledger finds this character's saved record even when the game reports the realm differently than it did when saved.
dofile(TESTS .. "harness.lua")
local function Same(a, b, msg) if a ~= b then error((msg or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

local function Client(realm, chars)
    local c = MakeClient("Rich", { "!!!TwichUI" })
    c.TwichUIDB = { modules = { chronicle = false }, ui = { workshopEnabled = true } }
    c.GetServerTime = function() return 20000 * 86400 end
    c.GetRealmName = function() return realm end
    c.GetNormalizedRealmName = nil
    c.TwichUILedgerDB = { version = 1, chars = chars }
    for _, f in ipairs({ "modules/Restock.lua", "WorkshopLauncher.lua", "auction/Ledger.lua" }) do
        local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, c); chunk("!!!TwichUI", {})
    end
    return c
end
local function Rec() return { name = "Rich", realm = "x", since = 1, nextId = 2, days = {}, tz = 1,
    entries = { { id = 1, t = 20000 * 86400, a = 100, e = "balance" } } } end

-- the realm is empty this session: the saved record is used, no empty "Rich - ?" is made
local c = Client("", { ["Rich - Forever"] = Rec() })
Same(c.TwichUI.Ledger.CharKey(), "Rich - Forever", "empty realm")
-- another spelling of the same realm
c = Client("forever realm", { ["Rich - ForeverRealm"] = Rec() })
Same(c.TwichUI.Ledger.CharKey(), "Rich - ForeverRealm", "spelling")
-- a record saved while the realm was unknown moves to the real key
c = Client("Forever", { ["Rich - ?"] = Rec() })
Same(c.TwichUI.Ledger.CharKey(), "Rich - Forever", "adopt unknown")
Same(c.TwichUILedgerDB.chars["Rich - ?"], nil, "old key gone")
Same(#c.TwichUILedgerDB.chars["Rich - Forever"].entries, 1, "entries kept")
-- nothing saved: the plain key
c = Client("Forever", {})
Same(c.TwichUI.Ledger.CharKey(), "Rich - Forever", "fresh")
print("LEDGER CHARKEY OK")
