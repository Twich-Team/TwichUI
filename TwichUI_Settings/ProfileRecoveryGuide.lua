-- Standalone guided recovery. It builds only when needed and uses the same
-- profile preview/confirmation transaction as the support commands.
local R = TwichUI
local PF = R.Profiles
local G = {}
R.ProfileRecoveryUI = G

local frame, stage, selected, token
local reviewFixture -- Only the private, read-only Test Lab view supplies fixture text.
local applying = false
local CHOOSE = "Choose a saved profile…"
local WIDTH, HEIGHT = 540, 450

local function Combat()
    return InCombatLockdown and InCombatLockdown()
end

local function ForgetPreview()
    if token then PF.CancelRecovery(token); token = nil end
end

local function SetError(code)
    local messages = {
        limit = "A safety copy of the profile is too large. Your original settings are still saved. You can return to the profile currently preserved, or seek help before switching to another profile.",
        ["assignment-missing"] = "An automatic match wasn't possible. Choose the saved profile you recognize.",
        ["identity-conflict"] = "The game identity conflicts with an existing association. Choose a saved profile only if you recognize it.",
        ["stale-recovery"] = "The profile information changed. Go back and review your choice again.",
        identity = "The game hasn't identified this character yet. Please try again in a moment.",
    }
    frame.error:SetText(messages[code] or PF.Explain(code))
end

local function RefreshButtons()
    if not frame or not frame:IsShown() then return end
    local ready = not Combat()
    frame.next:SetEnabled(not reviewFixture and (stage == "done" or (ready and (stage == "review" or selected ~= nil))))
    frame.retry:SetEnabled(not reviewFixture and ready)
    frame.choice:SetEnabled(not reviewFixture and ready)
    frame.combat:SetShown(not ready and stage ~= "done")
end

local function Done(info)
    ForgetPreview()
    stage = "done"
    frame.step:SetText("Profile connected")
    frame.body:SetText("This character is now connected to your saved profile, " .. (PF.Current() or "") .. ". TwichUI will remember this association when you log in again.\n\nYour other saved profiles are still available in Settings.")
    frame.preserved:SetText("")
    frame.error:SetText(info and ((info.failed and #info.failed > 0) or info.reload) and "Reload your UI to finish applying all settings." or "")
    frame.choice:Hide(); frame.retry:Hide(); frame.back:Hide(); frame.later:Hide()
    frame.next:SetLabel("Done")
    RefreshButtons()
end

local function Choose()
    ForgetPreview()
    local details = reviewFixture or PF.RecoveryDetails()
    if not details then Done(); return end
    stage = "choose"
    frame.step:SetText("1 of 2 · Choose your profile")
    frame.body:SetText("Older versions of TwichUI used character and server names to remember profiles. The game no longer provides a reliable match for this character.\n\nYour saved profiles are still here. Choose the one you normally use so TwichUI can remember this character correctly.")
    frame.preserved:SetText("Currently preserved: " .. details.preserved)
    frame.error:SetText("")
    frame.choice:Show(); frame.choice:Refresh(); frame.choice:SetValue(selected or CHOOSE)
    frame.retry:Show(); frame.back:Hide(); frame.later:Show()
    frame.next:SetLabel("Review choice")
    RefreshButtons()
end

local function RenderReview(summary)
    stage = "review"
    frame.step:SetText("2 of 2 · Review your choice")
    local explanation = summary.sameProfile
        and "This is the profile already preserved in your session. TwichUI will connect this character to it without replacing its saved settings."
        or "TwichUI will load the selected profile and keep the currently preserved profile available under its original name."
    frame.body:SetText("Use " .. summary.profile .. " for this character?\n\n" .. explanation .. "\n\nCharacters using the same profile share changes to its settings.")
    frame.preserved:SetText("Selected profile: " .. summary.profile)
    frame.error:SetText("")
    frame.choice:Hide(); frame.retry:Hide(); frame.back:Show(); frame.later:Show()
    frame.next:SetLabel("Use this profile")
    RefreshButtons()
end

local function Review()
    if Combat() then SetError("combat"); return end
    local ok, result, summary = PF.PreviewRecovery(selected)
    if not ok then SetError(result); return end
    token = result
    RenderReview(summary)
end

local function Next()
    if reviewFixture then return end
    if stage == "done" then frame:Hide(); return end
    if stage == "choose" then if selected then Review() end; return end
    if Combat() then SetError("combat"); return end
    applying = true
    local ok, code, info = PF.ConfirmRecovery(token)
    applying = false
    if ok then Done(info) else SetError(code) end
end

local function Choices()
    local list = {}
    for _, name in ipairs(reviewFixture and reviewFixture.profiles or PF.List()) do list[#list + 1] = { label = name, value = name } end
    return list
end

local function Build()
    local C, Q = R.DesignComponents, R.QuietForged
    frame = CreateFrame("Frame", "TwichUIProfileRecoveryGuide", UIParent)
    frame:SetSize(WIDTH, HEIGHT); frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG"); frame:SetToplevel(true); frame:SetClampedToScreen(true)
    frame:EnableMouse(true); frame:SetMovable(true)
    frame:Hide()
    Q.Window(frame)
    local ctx = Q.Context(frame)
    local title = C.Text(ctx, frame, "windowTitle", "Recover your profile")
    title:SetPoint("TOPLEFT", 22, -17)
    local close = C.CloseButton(ctx, frame, function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", -12, -12)
    local drag = CreateFrame("Frame", nil, frame)
    drag:SetPoint("TOPLEFT", 10, -8); drag:SetPoint("TOPRIGHT", -60, -8); drag:SetHeight(40)
    drag:EnableMouse(true); drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() frame:StartMoving() end)
    drag:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    local function Text(role, y, color)
        local text = C.Text(ctx, frame, role, "", color)
        text:SetPoint("TOPLEFT", 24, -y); text:SetPoint("TOPRIGHT", -24, -y)
        text:SetWordWrap(true)
        return text
    end
    frame.step = Text("sectionTitle", 62)
    frame.body = Text("body", 96)
    frame.preserved = Text("controlLabel", 226)
    frame.choice = C.Dropdown(ctx, frame, WIDTH - 48, Choices, CHOOSE, function(value)
        if reviewFixture then return end
        selected = PF.Exists(value) and value or nil
        frame.error:SetText(""); RefreshButtons()
    end, {searchable = true, maxRows = 7})
    frame.choice:SetPoint("TOPLEFT", 24, -253)
    frame.error = Text("supporting", 298, "supportText")
    frame.combat = C.Text(ctx, frame, "supporting", "Profile changes wait until combat ends.", "supportText")
    frame.combat:SetPoint("BOTTOMLEFT", 24, 58)
    frame.next = C.Button(ctx, frame, "Review choice", 144, "primary", Next)
    frame.next:SetPoint("BOTTOMRIGHT", -22, 18)
    frame.later = C.Button(ctx, frame, "Later", 84, "secondary", function() frame:Hide() end)
    frame.later:SetPoint("RIGHT", frame.next, "LEFT", -8, 0)
    frame.back = C.Button(ctx, frame, "Back", 84, "secondary", Choose)
    frame.back:SetPoint("BOTTOMLEFT", 22, 18)
    frame.retry = C.Button(ctx, frame, "Find automatically", 164, "secondary", function()
        if reviewFixture then return end
        applying = true
        local ok, code, info = PF.TryAutomaticRecovery()
        applying = false
        if ok then Done(info) else SetError(code) end
    end)
    frame.retry:SetPoint("BOTTOMLEFT", 22, 18)
    frame:HookScript("OnShow", function()
        R:On("PLAYER_REGEN_DISABLED", RefreshButtons)
        R:On("PLAYER_REGEN_ENABLED", RefreshButtons)
    end)
    frame:HookScript("OnHide", function()
        ForgetPreview(); selected = nil
        R:Off("PLAYER_REGEN_DISABLED", RefreshButtons); R:Off("PLAYER_REGEN_ENABLED", RefreshButtons)
        if reviewFixture then reviewFixture = nil else R.SettingsLauncher.DeferProfileRecovery() end
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "TwichUIProfileRecoveryGuide") end
end

local function OpenFrame()
    if not frame then Build() end
    if frame:IsShown() then frame:Raise(); return true end
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if w and h and w > 0 and h > 0 then frame:SetScale(math.min(1, (w - 24) / WIDTH, (h - 24) / HEIGHT)) end
    frame:Show()
    return true
end

function G.Open()
    if not PF.NeedsRecovery() or Combat() or reviewFixture then return false end
    if frame and frame:IsShown() then frame:Raise(); return true end
    OpenFrame()
    Choose()
    return true
end

-- Render the existing guide with private Test Lab fixture labels only. No
-- service calls or recovery tokens are used; all mutation actions are disabled.
function G.OpenReview(fixture)
    if not R.TestLab or not fixture or Combat() or G.IsShown() or PF.NeedsRecovery() then return false end
    reviewFixture = fixture
    OpenFrame()
    selected = fixture.selected
    if fixture.selected then
        RenderReview({profile=fixture.selected,sameProfile=fixture.selected==fixture.preserved})
    else Choose() end
    return true
end
function G.ReviewActive() return reviewFixture ~= nil and G.IsShown() end

function G.Frame() return frame end
function G.IsShown() return frame ~= nil and frame:IsShown() end

PF.OnChange(function()
    if G.IsShown() and not reviewFixture and not applying and PF.Available() and stage ~= "done" then Done() end
end)
