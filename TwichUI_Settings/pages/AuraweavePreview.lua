-- An isolated, bounded sample provider. Nothing here observes a unit or native aura frame.
local R = TwichUI
local P = { MAX_ROWS = 6, LENGTH = 24, HEIGHT = 354 }
R.AuraweavePreview = P
local catalog = {
    enemy = {
        { "Shadow Word: Pain", "Spell_Shadow_ShadowWordPain", "harmful", 18 },
        { "Immolate", "Spell_Fire_Immolation", "harmful", 15 },
        { "Serpent Sting", "Ability_Hunter_Quickshot", "harmful", 12 },
        { "Corruption", "Spell_Shadow_AbominationExplosion", "harmful", 18 },
    },
    friendly = {
        { "Renew", "Spell_Holy_Renew", "helpful", 15 },
        { "Rejuvenation", "Spell_Nature_Rejuvenation", "helpful", 12 },
        { "Regrowth", "Spell_Nature_ResistNature", "helpful", 21 },
        { "Lifebloom", "INV_Misc_Herb_Felblossom", "helpful", 7 },
    },
}
catalog.demo = { catalog.enemy[1], catalog.enemy[2], catalog.friendly[1], catalog.friendly[2], catalog.enemy[3], catalog.friendly[3] }
local function Clamp(n, low, high) return math.max(low, math.min(high, n)) end
local function Number(n) return type(n) == "number" and n == n and n > -math.huge and n < math.huge end

function P.New()
    local m = { scenario = "enemy", count = 3, elapsed = 0, playing = false, revision = 0, offsets = {}, stacks = {}, seeds = {} }
    function m:Replay(play)
        self.elapsed, self.playing, self.offsets, self.stacks, self.seeds = 0, play == true, {}, {}, {}
        self.revision = self.revision + 1
    end
    function m:Scenario(id)
        if not catalog[id] then return false end
        self.scenario = id; self:Replay(false); return true
    end
    function m:Count(n)
        if not Number(n) then return false end
        self.count = Clamp(math.floor(n), 1, P.MAX_ROWS); self.revision = self.revision + 1; return true
    end
    function m:Scrub(n)
        if not Number(n) then return false end
        self.elapsed, self.playing = Clamp(n, 0, P.LENGTH), false
        self.offsets, self.stacks, self.seeds = {}, {}, {}; self.revision = self.revision + 1; return true
    end
    function m:Advance(dt)
        if not self.playing or not Number(dt) or dt <= 0 then return false end
        self.elapsed = math.min(P.LENGTH, self.elapsed + dt)
        if self.elapsed >= P.LENGTH then self.playing = false end
        return true
    end
    function m:Event(event)
        if event == "refresh" then
            local current=self:Rows()[1]
            for i,sample in ipairs(catalog[self.scenario]) do if sample[1]==current.name then self.seeds[1]=i; break end end
            self.offsets[1] = -self.elapsed
        elseif event == "stacks" then self.stacks[1] = ((self.stacks[1] or 1) % 5) + 1
        elseif event == "apply" then
            local i = math.min(self.count + 1, P.MAX_ROWS)
            self.count = i; self.offsets[i] = -self.elapsed
        else return false end
        self.revision = self.revision + 1; return true
    end
    function m:Rows()
        local out, list = {}, catalog[self.scenario]
        for i = 1, self.count do
            local seed = self.seeds[i] or i
            local original = list[(seed - 1) % #list + 1]
            local t = math.max(0, self.elapsed + (self.offsets[i] or (i - 1) * 2))
            local cycle = math.floor(t / original[4])
            local sample = list[(seed - 1 + cycle) % #list + 1]
            local fraction = 1 - (t % original[4]) / original[4]
            out[i] = { name = sample[1], icon = "Interface\\Icons\\" .. sample[2], polarity = sample[3],
                remaining = sample[4] * fraction, duration = sample[4], fraction = fraction, stacks = self.stacks[i] or 1 }
        end
        return out
    end
    return m
end

function P.Reduced(style)
    local motion = R.SettingsWidgets and R.SettingsWidgets.Motion
    return style.reducedMotion or (motion and motion.Enabled and not motion.Enabled()) or false
end

local active, pooled = nil, 0
function P.PooledRows() return pooled end
if R.Perf and R.Perf.Gauge then
    R.Perf.Gauge("auraweave.previewRows", {label="Studio sample rows",kind="pool",unit="count",group="auraweave",read=P.PooledRows})
end

function P.Create(parent, onSelect)
    local G, M, C = R.SettingsWidgets, R.SettingsMaterial, R.AuraweaveConfig
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(640, P.HEIGHT)
    local m, rows, dirty, elapsed, selected, zoom = P.New(), {}, true, 0, "bars", "fit"
    f.model, f.rows = m, rows
    local function Text(host, role, value, x, y)
        local t = G.Text(host, role); t:SetPoint("TOPLEFT", x, y); t:SetText(value); return t
    end
    local function Tip(host, title, body) if M and M.ContextTip then M.ContextTip(host, title, body) end end
    local function Button(label, x, y, width, action)
        local b = G.Button(f, label, width, "secondary", action); b:SetPoint("TOPLEFT", x, y); return b
    end
    local function Pick(width, x, y, choices, fn)
        local b = G.Dropdown(f, width, fn); b:SetPoint("TOPLEFT", x, y)
        local options = {}; for _, c in ipairs(choices) do options[#options + 1] = { value = c[1], label = c[2] } end
        b:SetChoices(options); return b
    end
    local Draw, Schedule
    function f:Invalidate() dirty = true; if self:IsVisible() then Schedule() end end
    Text(f, "heading", "Try your design", 4, -2)
    Text(f, "meta", "SIMULATED · No live aura data", 4, -26)
    f.scenario = Pick(128, 4, -52, { {"enemy","Enemy"},{"friendly","Friendly"},{"demo","Mixed demo"} }, function(v)
        m:Scenario(v); f:Invalidate()
    end)
    f.play = Button("Play", 140, -52, 72, function()
        if m.elapsed >= P.LENGTH then m:Replay(true) else m.playing = not m.playing end; f:Invalidate()
    end)
    f.replay = Button("Replay", 220, -52, 80, function() m:Replay(true); f:Invalidate() end)
    f.count = Pick(100, 308, -52, {{1,"1 sample"},{2,"2 samples"},{3,"3 samples"},{4,"4 samples"},{5,"5 samples"},{6,"6 samples"}}, function(v)
        m:Count(v); f:Invalidate()
    end)
    f.zoom = Pick(144, 416, -52, {{"fit","Fit to canvas"},{1,"Actual size (1x)"},{1.5,"Zoom 1.5x"},{2,"Zoom 2x"}}, function(v) zoom = v; f:Invalidate() end)
    local canvas = CreateFrame("Frame", nil, f, "BackdropTemplate")
    canvas:SetPoint("TOPLEFT", 4, -86); canvas:SetPoint("TOPRIGHT", -4, -86); canvas:SetHeight(168)
    G.Well(canvas); canvas:SetClipsChildren(true); f.canvas = canvas
    local sample = CreateFrame("Frame", nil, canvas)
    sample:SetSize(240, 24); f.target = sample
    local health = sample:CreateTexture(nil, "BACKGROUND"); health:SetColorTexture(.18,.24,.20,1); health:SetAllPoints()
    local label = G.Text(sample,"meta"); label:SetPoint("CENTER"); label:SetText("Sample target · anchor")
    local stack = CreateFrame("Frame", nil, canvas); stack:SetPoint("CENTER", 0, 14); f.stack = stack
    f.geometry = Text(f, "meta", "", 8, -258); f.geometry:SetWidth(612)
    f.scrub = G.Slider(f, 248, function(v) m:Scrub(v); f:Invalidate() end)
    f.scrub:SetPoint("TOPLEFT", 4, -284); f.scrub:SetRange(0, P.LENGTH, 1)
    Tip(f.scrub, "Preview time", "Scrub a 24-second sample. Effects expire and are replaced; gameplay is never read or changed.")
    f.apply = Button("Apply aura", 264, -284, 104, function() m:Event("apply"); f:Invalidate() end)
    f.refresh = Button("Refresh", 376, -284, 84, function() m:Event("refresh"); f:Invalidate() end)
    f.stacks = Button("+ Stack", 468, -284, 84, function() m:Event("stacks"); f:Invalidate() end)
    f.note = Text(f,"meta","Click an icon, fill, track, name, time or stacks to edit that part below.",4,-318)
    f.note:SetWidth(620)
    local function Select(part, row, hit)
        selected, f.selectedHit, f.selectedRow = part, hit, row
        if onSelect then onSelect(part) end
        f:Invalidate()
    end
    local function Hit(row, part, title)
        local hit = CreateFrame("Button", nil, row.frame)
        hit:SetFrameLevel(row.frame:GetFrameLevel() + 5)
        hit:SetScript("OnClick", function() Select(part, row, hit) end)
        Tip(hit, title, "Select " .. title:lower() .. ". The editing scope below stays unchanged.")
        return hit
    end
    local function BuildRows()
        if #rows > 0 then return true end
        local A = R.AuraweaveAppearance
        if not A or not A.Create or not A.Apply then return false end
        for i = 1, P.MAX_ROWS do
            local frame = CreateFrame("Frame", nil, stack)
            local row = { frame = frame }
            row.regions = A.Create(frame, 240, C.Snapshot("harmful"), "harmful")
            row.hits = { bars = Hit(row,"bars","Track"), fill = Hit(row,"fill","Fill"),
                icon = Hit(row,"icon","Icon"), name = Hit(row,"text","Name"), time = Hit(row,"text","Time"), stacks = Hit(row,"text","Stacks") }
            rows[i] = row; pooled = pooled + 1
        end
        return true
    end
    local outline = CreateFrame("Frame", nil, stack, "BackdropTemplate")
    G.Surface(outline, G.pal.well, 0, G.pal.teal, 1); outline:Hide(); f.outline = outline
    Draw = function()
        local samples = m:Rows()
        local styles = {helpful=C.Snapshot("helpful"),harmful=C.Snapshot("harmful")}
        local w = C.Get("matchWidth") and 240 or C.Get("width")
        local h = 0; for _,s in ipairs(samples) do local style=styles[s.polarity]; h=h+style.height+style.spacing end
        local available = math.max(100, canvas:GetWidth() - 32)
        local fit = math.min(2, available / w, 118 / math.max(1,h))
        local scale = zoom == "fit" and fit or zoom
        stack:SetSize(w, h); stack:SetScale(scale)
        sample:ClearAllPoints(); sample:SetPoint("BOTTOM", canvas,"BOTTOM",0,8); sample:SetWidth(math.min(w * scale, available))
        f.scenario:SetValue(m.scenario, m.scenario == "demo" and "Mixed demo" or (m.scenario == "enemy" and "Enemy" or "Friendly"))
        f.count:SetValue(m.count, m.count .. " sample" .. (m.count == 1 and "" or "s"))
        f.zoom:SetValue(zoom, zoom == "fit" and "Fit to canvas" or ("Zoom " .. zoom .. "x"))
        f.play:SetText(m.playing and "Pause" or "Play"); f.scrub:SetValue(math.floor(m.elapsed))
        f.geometry:SetText(("%d px width · sample height %d px · %.2fx view · Live uses static artwork"):format(w,h,scale))
        if not BuildRows() then f.note:SetText("Appearance binder unavailable. Simulated controls remain usable; no live capability is implied."); return end
        f.note:SetText("Click icon, fill, track or text. Scope is explicit below; samples never become spell overrides.")
        local y = 0
        for i,row in ipairs(rows) do
            local s = samples[i]
            row.frame:SetShown(s ~= nil)
            if s then
                local style, reg = styles[s.polarity], row.regions
                if dirty or row.polarity~=s.polarity then
                    R.AuraweaveAppearance.Apply(reg,w,style,s.polarity); row.polarity=s.polarity
                end
                row.frame:ClearAllPoints(); row.frame:SetPoint("TOPLEFT",stack,"TOPLEFT",0,-y); row.frame:SetSize(w,style.height)
                reg.bar:SetMinMaxValues(0,1); reg.bar:SetValue(s.fraction)
                reg.icon:SetTexture(s.icon); reg.name:SetText(s.name)
                reg.time:SetText(("%ds"):format(math.ceil(s.remaining))); reg.stacks:SetText(tostring(s.stacks))
                local motion = style.motion ~= "static" and not P.Reduced(style)
                reg.bar:SetAlpha(motion and (0.94 + 0.06 * math.sin(m.elapsed * (style.motion == "enhanced" and 4 or 2))) or 1)
                local geometry = R.AuraweaveAppearance.Layout(w,style)
                local hits = row.hits
                hits.bars:SetAllPoints(row.frame)
                hits.bars:SetFrameLevel(row.frame:GetFrameLevel()+1)
                for key,zone in pairs(geometry.zones) do
                    local hit = hits[key=="track" and "bars" or key]
                    hit:ClearAllPoints(); hit:SetPoint("TOPLEFT",zone.x,-zone.y)
                    local hitWidth=key=="fill" and zone.w*s.fraction or zone.w
                    hit:SetSize(math.max(1,hitWidth),zone.h); hit:SetShown(zone.shown)
                    -- Text and icon win overlaps; a wide selector also recovers every hidden part.
                    if key=="name" then hit:SetHeight(math.max(10,style.height-6)) end
                    if key=="name" or key=="time" or key=="stacks" then hit:SetFrameLevel(row.frame:GetFrameLevel()+6) end
                end
                y=y+style.height+style.spacing
            end
        end
        if f.selectedHit and f.selectedRow.frame:IsShown() and f.selectedHit:IsShown() then
            outline:ClearAllPoints(); outline:SetPoint("TOPLEFT",f.selectedHit,"TOPLEFT",-1,1)
            outline:SetPoint("BOTTOMRIGHT",f.selectedHit,"BOTTOMRIGHT",1,-1)
            outline:SetFrameLevel(f.selectedHit:GetFrameLevel()+1); outline:Show()
        else outline:Hide() end
    end
    local function Tick(_, dt)
        elapsed = elapsed + dt
        if elapsed < .05 then return end
        local step = math.min(.25,elapsed); elapsed = 0
        m:Advance(step)
        if R.Perf and R.Perf.Call then R.Perf.Call("auraweave.preview",Draw) else Draw() end
        dirty = false
        if not m.playing then f:SetScript("OnUpdate",nil) end
    end
    Schedule = function() if not f:GetScript("OnUpdate") then f:SetScript("OnUpdate",Tick) end end
    function f:Select(part) selected=part; self.selectedHit=nil; self:Invalidate() end
    function f:Stop()
        m.playing=false; elapsed=0; self:SetScript("OnUpdate",nil); self.selectedHit=nil; outline:Hide()
    end
    f:SetScript("OnShow",function() f:Invalidate() end)
    f:SetScript("OnHide",function() f:Stop() end)
    f:SetScript("OnSizeChanged",function() f:Invalidate() end)
    -- The parent owns subscription lifetime; one Studio instance owns this fixed six-row pool.
    f:Invalidate()
    active = f
    return f
end

function P.Stop() if active then active:Stop() end end
