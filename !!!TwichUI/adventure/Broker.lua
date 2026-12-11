-- Adventure Center: an optional LibDataBroker source, "TwichUI Readiness". TwichUI does not bundle LibDataBroker: the
-- object is made only when another addon provides it, and everything works without it.
local R = TwichUI
local A = R.Adventure
local B = {}
A.Broker = B

local NAME = "TwichUI Readiness"
local obj

local function Text()
    if not A.active then return "Adventure Center off" end
    local _, profile = A.Readiness.Active()
    if not profile then return "No readiness profile" end
    local e = A.Readiness.Evaluate(profile)
    if not e.percent then return profile.name end
    return e.percent .. "% ready" .. (#e.withdraw > 0 and (" · bank " .. #e.withdraw) or "") .. (#e.shop > 0 and (" · buy " .. #e.shop) or "")
end

local function Tooltip(tip)
    tip:AddLine("Adventure Readiness", 1, 1, 1)
    if not A.active then tip:AddLine("Adventure Center is turned off.", .7, .7, .7) return end
    local _, profile = A.Readiness.Active()
    if not profile then tip:AddLine("No profile yet. Click to start one.", .8, .8, .8) return end
    local e = A.Readiness.Evaluate(profile)
    tip:AddLine(profile.name, .86, .70, .40)
    for _, row in ipairs(e.rows) do
        if row.status ~= "ready" then
            local name = A.UI.ItemName(row.item, row.name)
            local what = row.status == "withdraw" and ("withdraw " .. row.withdraw) or row.status == "acquire" and ("acquire " .. row.deficit) or "unknown"
            tip:AddDoubleLine(A.UI.Plain(name), what, .85, .80, .70, .85, .80, .70)
        end
    end
    for _, c in ipairs(e.checks) do
        if not c.ok and not c.info then tip:AddDoubleLine(A.UI.Plain(c.label), c.unknown and "unknown" or "not yet", .85, .80, .70, .85, .80, .70) end
    end
    local bank = A.Store.Char().bank
    tip:AddLine(bank and ("Bank read " .. A.UI.Ago(bank.t)) or "Bank not read on this character yet", .6, .6, .6)
    tip:AddLine("Click: open Readiness", .8, .7, .3)
end

function B.Refresh()
    if not obj then
        local LDB = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
        if not LDB then return end
        obj = LDB:NewDataObject(NAME, {
            type = "data source", label = "Readiness", icon = R.PATH .. [[media\textures\npc-bags]], text = "Readiness",
            OnClick = function() A.Toggle("readiness") end,
            OnTooltipShow = Tooltip,
        })
    end
    B.Update()
end
function B.Update()
    if not obj then return end
    local ok, text = pcall(Text)
    obj.text = ok and text or "Readiness"
end
function B.Exists() return obj ~= nil end

R:On("ADDON_LOADED", function(name) if not obj and LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true) then B.Refresh() end end)
