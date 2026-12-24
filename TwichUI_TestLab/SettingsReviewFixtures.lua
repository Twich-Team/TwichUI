-- Private Settings Center review inputs. The recovery guide renders fixture
-- labels with its mutation actions disabled; sharing uses an existing view
-- only when there is no active transfer, with no synthetic queue or payload.
local R, TL = TwichUI, TwichUI.TestLab
local F = {}
TL.SettingsReviewFixtures = F

local shield
local function Shield(frame)
    shield = shield or CreateFrame("Frame", nil, UIParent)
    shield:ClearAllPoints()
    shield:SetAllPoints(frame)
    shield:SetFrameStrata("TOOLTIP")
    shield:EnableMouse(true)
    shield:EnableMouseWheel(true)
    shield:Show()
    return shield
end

function F.ProfileRecovery()
    if not (R.SettingsLauncher and R.SettingsLauncher.Load()) then
        return nil, nil, "Settings unavailable"
    end
    local guide = R.ProfileRecoveryUI
    if not guide or guide.IsShown() then return nil, nil, "Close active recovery before capturing a fixture" end
    local fixture = {
        preserved = "Adventurer",
        selected = "Dungeon healing",
        profiles = {"Adventurer", "Dungeon healing", "Gathering"},
    }
    if not guide.OpenReview(fixture) then return nil, nil, "Read-only recovery review unavailable" end
    local frame = guide.Frame()
    local shield = Shield(frame)
    local function Cleanup()
        frame:Hide()
        shield:Hide()
    end
    return frame, "synthetic-fixture", nil, {
        visible = function() return shield:IsShown() and guide.ReviewActive() end,
        verify = function(t)
            t:Check(guide.ReviewActive() and not frame.next:IsEnabled(),
                "fixture has no enabled profile confirmation")
        end,
    }, Cleanup
end

function F.Sharing()
    local share, viewer = R.Share, R.Window
    if not (share and viewer and viewer.Show) or not R:Enabled("setupSharing") then
        return nil, nil, "Sharing is unavailable or disabled"
    end
    if share.outgoing or next(share.incoming or {}) then
        return nil, nil, "An existing transfer or offer is present; neutral sharing evidence is pending"
    end
    if TwichUISetupWindow and TwichUISetupWindow:IsShown() then
        return nil, nil, "Close active sharing before review"
    end
    local prior = viewer.ReviewRoute and viewer:ReviewRoute()
    viewer:Show("share")
    local frame = TwichUISetupWindow
    if not frame or not frame:IsShown() then return nil, nil, "Sharing view unavailable" end
    local shield = Shield(frame)
    return frame, "owner-native-readonly", nil, {
        visible = function() return shield:IsShown() and not share.outgoing and not next(share.incoming or {}) end,
        verify = function(t)
            t:Check(not share.outgoing and not next(share.incoming or {}),
                "no sharing transfer or offer created by capturing the scope view")
        end,
    }, function()
        frame:Hide(); shield:Hide()
        if prior and viewer.RestoreReviewRoute then viewer:RestoreReviewRoute(prior) end
    end
end
