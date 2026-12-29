-- A temporary visual claim on one readable action button owned by TwichUI.
local R = TwichUI
local B, D = R.ActionButtons, R.BarGlowDraw
local T = { Seconds = 12 }
R.HighlightTest = T

local OWNER = "highlightPreviewLive"
local current

local function PlainAlpha(button)
    local alpha = button:GetEffectiveAlpha()
    return not (issecretvalue and issecretvalue(alpha)) and alpha > 0
end

function T.Find(query)
    if not B.live or InCombatLockdown() then return end
    query = query or {}
    local function Match(record)
        if record.reads or query.index and record.index ~= query.index then return end
        local button = record.button
        if not (button:IsVisible() and PlainAlpha(button) and R.ActionBarLibrary.ProcOwned(button)) then return end
        local action = B.Action(record)
        if not action or not action.id then return end
        if query.spell and action.spell ~= query.spell then return end
        if query.spells then
            local matched
            for _, spell in ipairs(query.spells) do if action.spell == spell then matched = true; break end end
            if not matched then return end
        end
        if query.item and action.item ~= query.item then return end
        return record
    end
    for _, record in ipairs(query.bar and B.Bar(query.bar) or B.list) do
        local match = Match(record)
        if match then return match end
    end
end

function T.Stop(owner)
    if not current or owner and current.owner ~= owner then return end
    local test = current
    current = nil
    test.timer:Cancel()
    D.Release(OWNER, test.record.button, true)
    if test.ended then test.ended() end
end

function T.Hidden(button)
    if current and current.record.button == button then T.Stop() end
end

function T.Update(owner, style)
    if not current or current.owner ~= owner then return end
    local button = current.record.button
    D.Request(OWNER, button, style)
    return true, D.WinnerOf(button) == OWNER
end

function T.Start(owner, style, query, ended)
    T.Stop()
    local record = T.Find(query)
    if not record then
        return false, InCombatLockdown() and "Test Highlights are available outside combat."
            or "No matching visible button on TwichUI’s action bars."
    end
    local test = { owner = owner, record = record, ended = ended }
    current = test
    test.timer = C_Timer.NewTimer(T.Seconds, function() if current == test then T.Stop() end end)
    local _, winning = T.Update(owner, style)
    return true, winning and ("%s · %d-second test"):format(record.id, T.Seconds)
        or "A live highlight has priority on " .. record.id .. "."
end

B.OnChange(function(what, record)
    if current and (what == "gone" or what == "content" and record == current.record) then T.Stop() end
end)
R:On("PLAYER_REGEN_DISABLED", function() T.Stop() end)
R:On("PLAYER_LEAVING_WORLD", function() T.Stop() end)
R:On("UPDATE_MACROS", function() T.Stop() end)
if R.Profiles then R.Profiles.OnApply("views", "highlightTest", function() T.Stop() end) end
