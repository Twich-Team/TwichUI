-- DEVELOPMENT ONLY (Retail build, after every other core file): says what this build is and what it cannot do.

local R = TwichUI

-- What the build leaves out that a player could still ask for by name.
R.ShareCommand = function() R.Print("sharing is not part of the Retail test build.") end

-- What the included features need and this client may lack: asked of the client, never of its version number.
function R.Client.Missing()
    local missing = {}
    local able, why
    if R.ActionBarLibrary then able, why = R.ActionBarLibrary.Available() end
    if not able then missing[#missing + 1] = "action bars (" .. tostring(why or "not loaded") .. ")" end
    if type(RegisterStateDriver) ~= "function" then missing[#missing + 1] = "bar paging and visibility" end
    if type(SetOverrideBindingClick) ~= "function" then missing[#missing + 1] = "key bindings" end
    if not (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) then
        missing[#missing + 1] = "proc effects"
    end
    return missing
end

local function Report()
    R:Off("PLAYER_LOGIN", Report)
    local build = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(R.ADDON, "X-Build")
    R.Print("Retail DEVELOPMENT build %s: action bars (/tui bars on), bindings and the radial menu only. "
        .. "Everything else is left out, and Retail is not supported.", tostring(build or "unknown"))
    local missing = R.Client.Missing()
    if #missing > 0 then R.Print("this client can't do: %s.", table.concat(missing, "; ")) end
end
R:On("PLAYER_LOGIN", Report)

-- The addon list's button has no sharing window to open here.
TwichUI_OnCompartmentClick = function() R:OpenSettings() end
