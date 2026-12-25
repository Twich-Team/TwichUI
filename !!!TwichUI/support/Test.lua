-- TwichUI Support Center: a real error on request, to try the whole path (the game's error handling, the notice and
-- its sound, the journal and sending). It is thrown from a timer and nothing catches it. It is labelled as a test
-- everywhere it appears.
local R = TwichUI
local S = R.Support

function S.RaiseTestError()
    if not S.Get("capture") then R.Print("Turn on Capture TwichUI errors first.") return false end
    -- the last test is forgotten, so this one is new again and earns its notice and sound
    for _, inc in ipairs(S.Incidents()) do
        if inc.test then
            S.ignored[inc.fp] = nil
            S.Remove(inc.fp)
            break
        end
    end
    if S.muted then R.Print("notices are muted until reload, so only the journal will show the test error.") end
    C_Timer.After(0.1, function()
        error("Support Center test error: raised on purpose, nothing is wrong")
    end)
    return true
end
