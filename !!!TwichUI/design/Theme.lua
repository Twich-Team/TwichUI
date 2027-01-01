-- Approved Quiet Forged context. Scoped production adapters opt in explicitly. No frames or profile writes on load.
local R = TwichUI
local T = R.DesignTokens
local D = { Tokens = T, Root = R.PATH .. [[media\design-v1\]] }
R.DesignTheme = D

local Context = {}
Context.__index = Context
local function Value(path)
    local v = T
    for key in path:gmatch("[^.]+") do
        if type(v) ~= "table" then return nil end
        v = v[key]
    end
    return v
end

local materials = { charcoal_panel = true, charcoal_leather = true, worked_iron = true, warm_charcoal_bronze = true }
D.Materials = materials
D.DefaultMaterial = "charcoal_panel"
local function Valid(path, v)
    if type(path) ~= "string" then return false end
    if path == "material.window" then return materials[v] == true end
    if path == "font.heading" or path == "font.body" then return D.Appearance and D.Appearance.FontPath(v) ~= nil or false end
    if path == "motion.reduced" then return type(v) == "boolean" end
    local old = Value(path)
    if (path:match("^palette%.") or path:match("^derivedPaletteProposed%.")) and type(old) == "string" then
        return type(v) == "string" and v:match("^#%x%x%x%x%x%x$") ~= nil
    end
    if type(old) ~= "number" or type(v) ~= "number" or v ~= v then return false end
    if path:match("^opacity%.") then return v >= .65 and v <= 1 end
    if path:match("^typography%.[%a]+%.size$") then return v >= 13 and v <= 32 end
    if path:match("^motionMs%.") then return v >= 0 and v <= 180 end
    if path:match("^spacing%.") then return v >= 2 and v <= 32 end
    return false
end
D.Valid = Valid

-- One color of a named semantic palette (Tokens.semanticPalettes), as r, g, b.
function D.PaletteColor(palette, role)
    local hex = T.semanticPalettes[palette] and T.semanticPalettes[palette][role]
    if not hex then return nil end
    return tonumber(hex:sub(2, 3), 16) / 255, tonumber(hex:sub(4, 5), 16) / 255, tonumber(hex:sub(6, 7), 16) / 255
end

function D.Asset(key)
    local path = T.assets[key]
    return path and (D.Root .. path:gsub("/", "\\"))
end

-- A utility glyph (media/design-v1/Utility, described by the reference package's manifest): brass is the
-- approved colouring, neutral is white for tinting. The 32 pixel art unless it is drawn larger than it holds.
function D.Utility(name, variant, physicalSize)
    local size = (physicalSize or 32) > 40 and 64 or 32
    return D.Root .. "Utility\\" .. name .. "_" .. (variant or "brass") .. "_" .. size .. ".tga"
end

-- Same physical-pixel selection as the Echoes of Faith artwork renderer. Ordinary UI
-- textures are bilinearly sampled; a pre-filtered copy avoids excessive minification.
function D.PixelsPerUnit(frame)
    local height = GetPhysicalScreenSize and select(2, GetPhysicalScreenSize())
    local uiHeight = UIParent:GetHeight()
    local scale, uiScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local base = type(height) == "number" and height > 0 and uiHeight > 0 and height / uiHeight or 1
    return base * (uiScale > 0 and scale / uiScale or 1)
end

function D.SnapLength(value, ppu)
    return math.floor(value * ppu + .5) / ppu
end

function D.SizedAsset(key, physicalSize)
    local sizes = T.artSizes[key]
    if sizes then
        for i, size in ipairs(sizes) do
            if size >= physicalSize * .97 or i == #sizes then
                return i == #sizes and key or key .. "_" .. size, size
            end
        end
    end
    return key
end

function D.Font(key)
    local file = T.fontFiles[key]
    return file and (D.Root .. file:match("[^/]+$"))
end

local registered
function D.RegisterFonts()
    if registered then return end
    local media = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not media then return end
    for key, file in pairs(T.fontFiles) do
        local name = "TwichUI v1 - " .. file:match("([^/]+)%.ttf$")
        media:Register("font", name, D.Font(key))
    end
    registered = true
end

-- The ordinary command list never gains a development entry. This explicit command loads the existing
-- development companion only when installed; normal addon startup has no Test Lab dependency.
function D.OpenStudio()
    local addons = C_AddOns
    local name = "TwichUI_TestLab"
    if not (addons and addons.DoesAddOnExist and addons.DoesAddOnExist(name)) then return false end
    if InCombatLockdown and InCombatLockdown() then R.Print("Open Design Studio outside combat."); return true end
    if not (R.TestLab and R.TestLab.DesignStudio) then
        local ok, loaded, reason = pcall(addons.LoadAddOn, name)
        if not ok or not loaded then R.Print("Design Studio: Test Lab could not load (%s).", tostring(ok and reason or loaded)); return true end
    end
    local lab = R.TestLab
    if not (lab and lab.DesignStudio) then R.Print("Install the matching Design Studio Test Lab build."); return true end
    lab.DesignStudio.Show()
    return true
end

-- Dispatch through the load-on-demand Lab without opening Design Studio or
-- changing the production interface that the owner wants to capture.
function D.RunLabCommand(command)
    local addons=C_AddOns
    local name="TwichUI_TestLab"
    if not (addons and addons.DoesAddOnExist and addons.DoesAddOnExist(name)) then
        R.Print("Install the development Test Lab addon for native review."); return false
    end
    if InCombatLockdown and InCombatLockdown() then R.Print("Start native review outside combat."); return false end
    if not (R.TestLab and R.TestLab.Live) then
        local ok,loaded,reason=pcall(addons.LoadAddOn,name)
        if not ok or not loaded then
            R.Print("Test Lab could not load (%s).",tostring(ok and reason or loaded)); return false
        end
    end
    local dispatch=SlashCmdList and SlashCmdList.TWICHUILAB
    if not (R.TestLab and R.TestLab.Live and dispatch) then
        R.Print("The installed Test Lab build has no command dispatcher."); return false
    end
    dispatch(command or "")
    return true
end

function D.New(global, feature)
    return setmetatable({ global = global or {}, feature = feature or {}, scratch = {}, bindings = {}, faders = {},
        canonical = false, fontRegions = {}, assets = {}, popups = {}, frames = 0 }, Context)
end

function Context:Get(path)
    if not self.canonical then
        local v = self.scratch[path]
        if v ~= nil and Valid(path, v) then return v end
        v = self.feature[path]
        if v ~= nil and Valid(path, v) then return v end
        v = self.global[path]
        if v ~= nil and Valid(path, v) then return v end
    end
    if path == "material.window" then return D.DefaultMaterial end
    if path == "motion.reduced" then return false end
    return Value(path)
end

function Context:Hex(role)
    local name = T.semantic[role] or role
    return self:Get("palette." .. name) or self:Get("derivedPaletteProposed." .. name)
end

function Context:Color(role)
    local hex = assert(self:Hex(role), role)
    return tonumber(hex:sub(2, 3), 16)/255, tonumber(hex:sub(4, 5), 16)/255, tonumber(hex:sub(6, 7), 16)/255
end

function Context:Set(path, value)
    if type(path) ~= "string" or (value ~= nil and not Valid(path, value)) then return false end
    self.scratch[path] = value
    self:Refresh()
    return true
end

function Context:Reset(paths)
    if paths then
        for _, path in ipairs(paths) do self.scratch[path] = nil end
    else
        self.scratch = {}
    end
    self:Refresh()
end

function Context:Compare(canonical)
    self.canonical = canonical == true
    self:Refresh()
end

function Context:Export()
    local keys, lines = {}, { "schemaVersion=1", "preset=" .. T.themeId }
    for path in pairs(self.scratch) do keys[#keys + 1] = path end
    table.sort(keys)
    for _, path in ipairs(keys) do lines[#lines + 1] = path .. "=" .. tostring(self.scratch[path]) end
    return table.concat(lines, "\n")
end

function Context:Bind(owner, paint)
    self.bindings[#self.bindings + 1] = { owner = owner, paint = paint }
    paint()
end

function Context:Refresh(scope)
    local perf = R and R.Perf
    local pt = perf and perf.on and perf.Start("style.refresh")
    for _, b in ipairs(self.bindings) do
        if b.owner:IsVisible() then
            local owner = b.owner
            while scope and owner and owner ~= scope do owner = owner:GetParent() end
            if not scope or owner == scope then b.paint() end
        end
    end
    if pt then perf.Stop(pt) end
end

-- SetFont can succeed without a Boolean return. Read the actual region back: a cached probe or
-- the inherited Blizzard FontObject is insufficient evidence that the requested face was assigned.
local function SameFont(a, b)
    return type(a) == "string" and type(b) == "string" and a:gsub("/", "\\"):lower() == b:gsub("/", "\\"):lower()
end

local function SameSize(a, b) return type(a) == "number" and math.abs(a - b) < .05 end

local function ReadFont(text)
    local ok, file, size = pcall(text.GetFont, text)
    if ok and type(file) == "string" then return file, size end
end

function Context:Font(text, role, color, sizeOverride, familyOverride)
    local spec = assert(T.typography[role], role)
    local fontRole = spec.font:find("heading", 1, true) == 1 and "heading" or "body"
    local custom = D.Appearance and (D.Appearance.FontPath(familyOverride) or D.Appearance.FontPath(self:Get("font." .. fontRole)))
    local path, size = custom or D.Font(spec.font), sizeOverride or self:Get("typography." .. role .. ".size")
    local locale = GetLocale and GetLocale()
    local localeFallback = locale == "koKR" or locale == "zhCN" or locale == "zhTW"
    local assigned, assignedSize = ReadFont(text)
    local status, fallback
    if not localeFallback then
        if SameFont(assigned, path) and SameSize(assignedSize, size) then status = "assigned"
        else
            local ok, result = pcall(text.SetFont, text, path, size, "")
            assigned, assignedSize = ReadFont(text)
            if ok and result ~= false and SameFont(assigned, path) and SameSize(assignedSize, size) then status = "assigned"
            else status = ok and result ~= false and "assignment mismatch" or "font rejected" end
        end
    else status = "locale fallback" end
    if status ~= "assigned" then
        fallback = GameFontHighlight and GameFontHighlight:GetFont() or STANDARD_TEXT_FONT
        if fallback and not (SameFont(assigned, fallback) and SameSize(assignedSize, size)) then pcall(text.SetFont, text, fallback, size, "") end
    end
    self.fontRegions[text] = { role = role, requested = path, size = size, status = status, fallback = fallback }
    text:SetTextColor(self:Color(color or "bodyText"))
end

function Context:FontStatus(text)
    local record = self.fontRegions[text]
    if not record then return nil end
    local actual, size = ReadFont(text)
    local status = record.status
    if SameFont(actual, record.requested) and SameSize(size, record.size) then status = "assigned"
    elseif status == "assigned" or (status == "locale fallback" and not (SameFont(actual, record.fallback) and SameSize(size, record.size))) then status = "assignment mismatch" end
    return status, actual, size, record.requested
end

-- A native FontString can retain the requested font and text while its
-- drawing batch is stale after a hidden window is constructed or reanchored.
-- Re-submit visible labels once after layout, preserving the actual font,
-- color, geometry and text. EditBoxes are deliberately excluded.
function Context:ReflowVisibleText(scope)
    local count, invalid=0,0
    for region in pairs(self.fontRegions) do
        if region.GetObjectType and region:GetObjectType()=="FontString" and region:IsVisible() then
            local owner=region:GetParent()
            while scope and owner and owner~=scope do owner=owner:GetParent() end
            if not scope or owner==scope then
                local value=region:GetText()
                if type(value)=="string" and value~="" then
                    local file,size,flags=region:GetFont()
                    if type(file)=="string" and type(size)=="number" and size>0 then
                        region:SetFont(file,size,flags or "")
                        region:SetText("")
                        region:SetText(value)
                        count=count+1
                        if region:GetStringWidth()<=0 then invalid=invalid+1 end
                    else invalid=invalid+1 end
                end
            end
        end
    end
    return count,invalid
end

-- Explicit inspection only. Inspect actual visible regions and cached specimens, never on an idle tick.
function Context:FontAudit()
    local roles = {}
    for text, record in pairs(self.fontRegions) do
        local status, actual = self:FontStatus(text)
        local row = roles[record.role]
        if not row then
            row = { requested = record.requested, assigned = 0, locale = 0, failed = 0, actual = {} }
            roles[record.role] = row
        end
        row.actual[actual or "unavailable"] = true
        local key = status == "assigned" and "assigned" or (status == "locale fallback" and "locale" or "failed")
        row[key] = row[key] + 1
    end
    return roles
end

function Context:Motion(fader, goal, key)
    if self:Get("motion.reduced") then fader:Set(goal)
    else fader:To(goal, self:Get("motionMs." .. key) / 1000) end
end

function Context:Fader(owner, apply, initial)
    local f = R.Look.Motion.Fader(apply, initial)
    self.faders[#self.faders + 1] = f
    owner:HookScript("OnHide", function() f:Set(f.goal) end)
    return f
end

function Context:ClosePopovers(anchor, except)
    local preserve = {}
    local f = anchor
    while f do
        if f.designFloatingKind then
            local owner = f
            while owner and not preserve[owner] do preserve[owner] = true; owner = owner.designFloatingOwner end
        end
        f = f:GetParent()
    end
    -- Closing children before their owners leaves no orphaned focus or tooltip.
    for i = #self.popups, 1, -1 do
        local popup = self.popups[i]
        -- Independent utilities survive opening an anchored peer menu. An
        -- unanchored page/window dismissal still closes every utility.
        local keepUtility = anchor and except and popup.designKeepOnPeerOpen
        if popup ~= except and not preserve[popup] and not keepUtility and popup:IsShown() then popup:Hide() end
    end
    if self.activeTooltip and not preserve[self.activeTooltip] and self.activeTooltip~=except then self.activeTooltip:Hide() end
    if self.activeDrag and not preserve[self.activeDrag] and self.activeDrag~=except then self.activeDrag:Hide() end
end

function Context:Stop()
    for _, f in ipairs(self.faders) do f:Set(f.goal) end
end

function Context:Active()
    local count = 0
    for _, f in ipairs(self.faders) do if f:Active() then count = count + 1 end end
    return count
end

-- A reusable logical intent, separate from native screen metrics and the saved profile database.
D.LayoutIntent = { id = "studio-portable-v1", windowWidth = 1140, windowHeight = 760,
    centerX = 0, centerY = -130, edgeMargin = T.layout.safeMarginLogical }

-- A viewport in logical units. Derive local geometry from the same intent; never write it back.
function D.Layout(width, height, scale, intent)
    intent = intent or D.LayoutIntent
    local margin = intent.edgeMargin
    width, height = math.max(1, width), math.max(1, height)
    local w = math.max(1, math.min(intent.windowWidth, width - margin * 2))
    local h = math.max(1, math.min(intent.windowHeight, height - margin * 2))
    local mode = w >= T.layout.compactSettingsThresholdLogical and "three columns"
        or (w >= T.layout.stackSettingsThresholdLogical and "two columns" or "stacked")
    return { width = width, height = height, scale = scale, windowWidth = w, windowHeight = h, mode = mode,
        centerX = math.max(margin, math.min(width - margin, width / 2 + intent.centerX)),
        centerY = height / 2 + math.max(-height / 4, math.min(height / 4, intent.centerY)),
        edgeX = width - margin, edgeY = height - margin }
end
