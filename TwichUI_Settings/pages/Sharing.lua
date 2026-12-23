-- TwichUI settings: Configuration sharing (setup/: sending and receiving addon configurations, the version
-- check, and the read-only data windows). The workflows themselves live in their own windows.

local R = TwichUI
local K = R.SettingsKit
local Share = R.Share

local function SharingOn() return R:Enabled("setupSharing") end

-- These actions only open the existing controllers. No sender, recipient,
-- selection or payload is accepted from navigation, search or a link.
local function Destination(id, tab, version, localOnly)
    if not version then return end
    K.RegisterCapability("sharing", "sharing", id, {
        version = version,
        available = function() return (localOnly or SharingOn()) and R.Window and R.Window.Show ~= nil end,
        open = function()
            if not (R.Window and R.Window.Show) or (not localOnly and not SharingOn()) then return false end
            R.Window:Show(tab)   -- opens the Settings Center's own page for it
            return true
        end,
    })
    return function()
        local action = K.Capability("sharing", "sharing", id)
        if action then return action.open() end
        R.Print("This sharing action is unavailable. Check Configuration sharing.")
        return false
    end
end

local function TransferText()
    local stage, text, fraction = Share.OutgoingStatus(Share.outgoing)
    if stage == "sending" then return ("%s %d%%"):format(text, fraction * 100) end
    return text
end

-- Only the existing controllers perform sharing, transfers or restores. This
-- overview selects a workflow; it never assembles a payload or accepts an offer.
local workspace, actions = nil, {}
local function Workspace()
    if workspace then return workspace end
    local C, Q = R.DesignComponents, R.QuietForged
    local host = CreateFrame("Frame")
    if not (C and Q and Q.Context) then return host end
    local ctx = Q.Context(host)
    workspace = host
    local cards = {}
    local function Card(title, body, icon, caption, key)
        local panel = C.Panel(ctx, host)
        panel:SetHeight(132)
        local art = panel:CreateTexture(nil, "ARTWORK")
        art:SetPoint("TOPLEFT", 12, -12)
        R.Icons.Apply(art, icon, 34)
        local heading = C.Text(ctx, panel, "sectionTitle", title)
        heading:SetPoint("TOPLEFT", 56, -12)
        heading:SetPoint("TOPRIGHT", -12, -12)
        local text = C.Text(ctx, panel, "body", body)
        text:SetPoint("TOPLEFT", 56, -40)
        text:SetPoint("TOPRIGHT", -14, -40)
        text:SetWordWrap(true)
        local button = C.Button(ctx, panel, caption, 150, key == "configuration" and "primary" or "secondary", function()
            if actions[key] then actions[key]() end
        end, 28)
        button:SetPoint("BOTTOMLEFT", 14, 12)
        cards[#cards + 1] = { panel=panel, button=button, text=text, key=key }
        return text
    end
    Card("Share configuration", "Choose the addons and recipient in the sharing editor.", "profilesSharing", "Choose scope…", "configuration")
    local received = Card("Review incoming", "Review saved configurations before applying.", "profiles", "Review received…", "received")
    Card("Share a reminder", "Select a reminder and offer it to another player.", "reminders", "Choose reminder…", "reminder")
    Card("Local backups", "Save or import a backup. Restore is a separate reviewed action.", "profilesSharing", "Open backups…", "backup")
    local transfer = C.Panel(ctx, host)
    transfer:SetPoint("BOTTOMLEFT", 0, 0)
    transfer:SetPoint("BOTTOMRIGHT", 0, 0)
    transfer:SetHeight(52)
    local label = C.Text(ctx, transfer, "sectionTitle", "Latest outgoing transfer")
    label:SetPoint("LEFT", 14, 0)
    local status = C.Text(ctx, transfer, "body", "")
    status:SetPoint("RIGHT", -14, 0)
    status:SetJustifyH("RIGHT")
    transfer:EnableMouse(true)
    R.Interact.Tip(transfer,"Latest transfer",function()
        if Share and Share.Blocked() then return "This area currently blocks addon messages." end
        return "Delivery confirms receipt. The recipient chooses what to apply."
    end)
    local function Refresh()
        local count = R.Setups and R.Setups.Sources and #R.Setups.Sources() or 0
        local offers, transferring = 0, 0
        for _, incoming in pairs(Share and Share.incoming or {}) do
            if incoming.stage == "asking" then offers = offers + 1
            elseif incoming.stage == "receiving" or incoming.stage == "unpacking" or incoming.stage == "checking" then
                transferring = transferring + 1
            end
        end
        local inbox = ("%d configuration%s available to review."):format(count, count == 1 and "" or "s")
        if offers > 0 then inbox = ("%d offer%s awaiting review."):format(offers, offers == 1 and "" or "s")
        elseif transferring > 0 then inbox = ("%d incoming transfer%s in progress."):format(transferring, transferring == 1 and "" or "s")
        elseif count == 0 then inbox = "No saved incoming setups. Review offers before applying." end
        received:SetText(inbox)
        for _, card in ipairs(cards) do
            card.button:SetEnabled(actions[card.key] ~= nil and (card.key == "backup" or SharingOn()))
        end
        status:SetText(Share and TransferText() or "Unavailable")
    end
    host.Refresh = Refresh
    host:HookScript("OnShow", Refresh)
    host:HookScript("OnSizeChanged", function(self)
        local width = math.max(1, (self:GetWidth() - 10) / 2)
        for i, card in ipairs(cards) do
            card.panel:ClearAllPoints()
            card.panel:SetWidth(width)
            card.panel:SetPoint("TOPLEFT", (i - 1) % 2 * (width + 10), -math.floor((i - 1) / 2) * 142)
        end
    end)
    R.Switches.OnChange(function(key) if key == "setupSharing" and host:IsVisible() then Refresh() end end)
    Refresh()
    return host
end

-- Observe only after the first visit. No polling or background page builds.
local watching, queued
local function WatchTransfer()
    if watching or not Share then return end
    watching = true
    Share:OnChange(function()
        local ui = R.SettingsUI
        if queued or not ui.IsPageActive("sharing") then return end
        queued = true
        C_Timer.After(0.25, function()
            queued = false
            if ui.IsPageActive("sharing") then
                if workspace then workspace.Refresh() end
                ui.Refresh()
            end
        end)
    end)
end

K.Page({
    key = "sharing", icon = "profilesSharing", name = "Configuration sharing", order = 100, group = "config",
    description = "Choose what to send, review incoming setups and keep local backups.",
    onShow = WatchTransfer, host = Workspace, hostHeight = function() return workspace and 340 or 1 end,
    keywords = "share export import backup restore undo setup profile string friend send receive version check group check saved data explorer",
    overview = {
        label = "Configuration sharing", tip = "Share your addon settings with friends, and keep backups.",
        status = function() return K.OnOff(R:Enabled("setupSharing")) end,
    },
    build = function()
        local Header, Toggle, Button, Choice, Under = K.Header, K.Toggle, K.Button, K.Choice, K.Under

        Header("Addon configurations", "Choose whether to exchange addon configurations with friends.")
        local sharing = Toggle("setupSharing", "Configuration sharing",
            "Save the settings of the addons you choose as an addon configuration, send it to friends in game, and apply configurations friends send you. Type /tui share.")
        Under(Toggle("acceptSetups", "Let friends send me addon configurations",
            "When on, friends can offer you their addon configuration. You're always asked first, unless you chose \"Always accept\" for that friend. Nothing is applied until you click Apply."), sharing, SharingOn)
        actions.configuration = Destination("configuration", "share", Share and Share.PROTOCOL)
        actions.received = Destination("received", "received", Share and Share.PROTOCOL)
        if R.ReminderShareUI and R.ReminderShare and Share and K.pages.reminders then
            K.RegisterCapability("reminders", "sharing", "reminder", {
                version = Share.PROTOCOL, available = SharingOn,
                open = function()
                    if not SharingOn() then return false end
                    return R:OpenSettings("reminders")
                end,
            })
            actions.reminder = function()
                local action = K.Capability("reminders", "sharing", "reminder")
                if action then return action.open() end
            end
        end
        actions.backup = Destination("backup", "backups", R.Portable and R.Portable.FORMAT, true)

        -- Secondary (SettingsDesign): how configurations travel, and the version check behind the compatibility check.
        Header("Sending options", "How a configuration you send travels, and the version check that tells you whether a friend can receive it. The defaults suit most players.")
        if actions.configuration and actions.received then
            Under(Button("Configuration sharing", "Open sharing", actions.configuration,
                "Choose what to include and whom to send to."), sharing, SharingOn)
            Under(Button("Received setups", "Review", actions.received,
                "Review saved configurations before applying."), sharing, SharingOn)
            K.Status("Outgoing setup or layout", TransferText)
        end
        if actions.reminder then
            Under(Button("Share a reminder", "Pick reminder", actions.reminder,
                "Accepted reminders arrive turned off."), sharing, SharingOn)
        end
        if actions.backup then
            Header("Local backups")
            K.Note(Button("Backups and recovery", "Open backups", actions.backup,
                "Save a backup or import/export it as text."), function()
                return "Import adds a backup. Restore is a separate choice."
            end)
            Header("Transport and compatibility")
        end
        if Share then
            Choice("shareTransport", "Send configurations by",
                "How your configuration travels when you press Send. TwichUI uses only the one you pick and never switches by itself if it fails. Receiving works on all three, whatever you pick here.\n\n" .. Share.TRANSPORT_EXPLAIN,
                K.STRING, "DIRECT",
                function() return Share.Transport() end,
                function(value) Share.SetTransport(value) end,
                function()
                    local list = {}
                    for _, key in ipairs(Share.TRANSPORTS) do
                        list[#list + 1] = { key, key == "DIRECT" and "Direct to a named character" or Share.TRANSPORT_LABEL[key], Share.TRANSPORT_HELP[key] }
                    end
                    return list
                end)
        end
        Toggle("groupCheck", "Version and group check",
            "On by default. Both players need it on to see each other. Other players never see these messages, even without TwichUI.\n\nWhen you're in a group, TwichUI trades version numbers with other TwichUI users (a few bytes, group channel only) and tells you when someone's version is newer or too old to share with. Also powers /tui check and Party compatibility check in /tui share, and a once-per-game-build test message that shows in Sending options whether direct messages reached another TwichUI user.")

        -- Secondary: read-only inspection windows.
        Header("Inspect saved data", "Read-only windows for looking through what is saved. Nothing can be changed, restored or sent from them.")
        if R.ExplorerWindow and R.ExplorerWindow.Show then
            Button("What would I send?", "Preview", function()
                R.ExplorerWindow.Show("share:preview")
                K.CloseOptions()
            end, "Inspect the saved setup and its outgoing data before you share. Nothing is sent.")
        end
        Button("Addon data", "View data", function()
            K.CloseOptions()
            if R.StoredDataWindow then R.StoredDataWindow:Show() end
        end, "See which addons keep data between sessions, about how big it is, and look through it. Read-only: nothing can be changed there (same as typing /tui data).")
        Button("Saved Data Explorer", "Browse data", function()
            K.CloseOptions()
            if R.ExplorerWindow then R.ExplorerWindow.Show() end
        end, "Look through what TwichUI keeps: its settings, your backups and Undo copies, your saved setup, setups friends sent, the Journey Chronicle, and exactly what Send would send. Read-only: nothing is changed, restored or sent there (same as typing /tui saved).")
    end,
})
