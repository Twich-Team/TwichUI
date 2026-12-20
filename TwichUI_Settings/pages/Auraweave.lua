-- Auraweave joins the existing large settings shell: one module, four native Kit tabs.
local R = TwichUI
local K = R.SettingsKit
local function C() return R.AuraweaveConfig end
local function Studio() return R.AuraweaveStudio end
local function Available() return C() ~= nil and Studio() ~= nil end
local function Status()
    local N=R.AuraweaveNative
    return N and N.Status and N.Status() or {capability="unavailable",fallback="Native renderer is unavailable this session."}
end
local function StatusLabel()
    local s=Status()
    if s.pending then return "Queued until combat ends" end
    if s.reloadRequired then return "Style saved · reload required" end
    if not R:Enabled("auraweave") then return "Off · preview available" end
    return s.available and "Native display configured" or "Native display unavailable"
end
local function StatusDetail()
    local s=Status()
    local notes={s.fallback or "Live display uses static ink. Decorative motion is preview only."}
    if s.pending then notes[#notes+1]="Protected changes wait until combat ends; the preview remains editable." end
    if s.reloadRequired then notes[#notes+1]="Reload outside combat to apply the saved style to all native rows." end
    if s.lastError then notes[#notes+1]="Native status: " .. s.lastError end
    notes[#notes+1]="Combat, target switching and exact EllesmereUI placement require in-game qualification."
    return table.concat(notes," ")
end
local function Proxy(key,label,scoped,continuous)
    local c=C()
    return K.Proxy("auraweave" .. key:sub(1,1):upper() .. key:sub(2),type(c.DEFAULTS[key]),label,c.DEFAULTS[key],
        function() return c.Get(key,scoped and Studio().Scope() or "all") end,
        function(value) Studio().Set(key,value,scoped,continuous) end)
end
local function Check(key,label,tip,scoped) return K.Checkbox(Proxy(key,label,scoped),tip) end
local function Slider(key,label,tip,scoped)
    local lim=C().LIMITS[key]
    local row=K.Slider(Proxy(key,label,scoped,true),lim[1],lim[2],tip)
    row.edit={start=function() Studio().BeginDrag() end,finish=function() Studio().EndDrag() end}
    return row
end
local function Choice(key,label,tip,scoped) return K.Dropdown(Proxy(key,label,scoped),function() return C().CHOICES[key] end,tip) end
local function Context(id,fn)
    local start=#K.current.rows+1
    fn()
    for i=start,#K.current.rows do K.current.rows[i]:AddShownPredicate(function() return Studio().Visible(id) end) end
end

K.Page({
    key="auraweave",name="Auraweave — Target Aura Bars",nav="Auraweave",tab="Design",icon="reminderWhen",group="addons",order=98,
    materialHeader=true, designReference=true, when=Available,
    description="Design compact target aura bars with original Living Ink artwork. Click the simulated preview to choose what to edit.",
    keywords="auraweave aura target buff debuff living ink studio helpful harmful duration stacks native preview inspector palette",
    overview={label="Auraweave — Target Aura Bars",tip="Your own effects on your current target, drawn by the native aura engine.",status=StatusLabel},
    host=function() return Studio().Frame() end,hostAfter="Auraweave",hostHeight=function() return Studio().HEIGHT end,onShow=function() Studio().OnShow() end,
    build=function()
        K.Header("Auraweave", "Compact target bars, styled by you and timed by the game.")
        K.Toggle("auraweave","Enable Auraweave","Opt in to compact target aura bars. Settings and sample previews work while it is off.")
        K.Header("Live display", "The preview uses invented samples. The game engine owns real target aura names, icons, timers and stacks.")
        K.Status("Native display",StatusLabel,StatusDetail,nil,function() return Status().lastError and "warn" or "quiet" end)
        K.ProxyToggle("auraweaveShowAll","Show all design controls","Off: the selected preview part chooses the inspector. On: show all sections; search also reveals every control.",true,
            function() return Studio().ShowAll() end,function(v) Studio().SetShowAll(v) end)
        Context("bars",function()
            K.Header("Bars and background","Changes affect the displayed editing scope. All means shared style; existing group overrides remain.")
            local setting=K.Proxy("auraweavePreset",K.STRING,"Appearance preset",C().DEFAULTS.preset,
                function() return C().Get("preset",Studio().Scope()) end,function(v) Studio().Preset(v) end)
            K.Dropdown(setting,function() return C().CHOICES.preset end,"Presets change appearance only. Your aura filters and position stay as configured.")
            Slider("height","Bar height (px)","18 px is the compact one-line default. Text size is safely fitted inside the bar.",true)
            Slider("spacing","Gap between bars (px)","Two logical pixels by default.",true)
            Slider("opacity","Bar opacity (%)","Controls the whole strip, including readable text.",true)
            Choice("track","Background texture","A fixed full-width dark track sits behind the real remaining-duration fill.",true)
            Check("border","Fine bronze edge","Optional one-pixel bronze edge; off is borderless.",true)
        end)
        Context("icon",function()
            K.Header("Icon","Native spell icons use the same height as the bar. Hiding icons frees their space for text.")
            Check("icon","Show spell icon","The real icon is bound directly by the native aura engine.",true)
            Choice("iconSide","Icon side","Put the icon at the left or right end of the strip.",true)
        end)
        Context("fill",function()
            K.Header("Fill","Original static Living Ink art stays within the engine-driven remaining fill. Palette choices are fixed artistic colors.")
            Choice("palette","Fixed palette","Group color uses soft gold for helpful and violet for harmful. Named palettes are manual choices; no automatic spell-school inference.",true)
            Slider("brightness","Ink brightness (%)","65% is the recommended luminous ink strength.",true)
            Slider("backgroundOpacity","Track opacity (%)","Dark background behind the remaining fill; default 35%.",true)
        end)
        Context("text",function()
            K.Header("Text","Name, duration and stack count have separate fixed slots above the fill. All use TwichUI's existing readable font conventions.")
            Check("name","Show spell name","Native text; long names truncate inside their own slot.",true)
            Check("duration","Show duration","Native remaining-time formatting. No estimated live durations.",true)
            Check("stacks","Show stack count","Only the native formatter determines the live applications label.",true)
            Slider("fontSize","Text size (px)","The font fits inside the chosen row height. Wider duration and stack slots keep text from colliding.",true)
        end)
        Context("motion",function()
            K.Header("Motion","Static native artwork is the supported live fallback. Subtle and Enhanced demonstrate gentle fill brightness changes in this simulated preview only.")
            Choice("motion","Preview motion","Replay exercises the selected mode. No live expiry glow, particles or refresh animation is claimed.",true)
            Check("reducedMotion","Reduce decorative motion","Stops preview decoration. The global Reduce window motion preference is respected too. Simulated timer drain remains controllable.",true)
        end)
        K.Header("History","Undo and Redo apply only to Auraweave. A slider drag is one action; typed edits are grouped after a short pause or when editing ends.")
        K.Button("Undo Auraweave edit","Undo",function() Studio().Undo() end,"Ends a pending numeric edit before undoing it.")
        K.Button("Redo Auraweave edit","Redo",function() Studio().Redo() end)
        K.Button("Restore this scope's design","Restore style",function() Studio().Reset("design") end,
            "Helpful or Harmful resets remove that group's overrides so it inherits shared style. Filters and position stay unchanged.")
    end,
})
K.Page({
    key="auraweaveAuras",name="Auraweave auras",nav="Auras",parent="auraweave",order=99,when=Available,designReference=true,
    description="Choose which target effects the native engine displays. Harmful effects precede helpful effects, with independent group limits.",
    keywords="auraweave only my player pet vehicle timed permanent maximum duration native sort expiration target filters",
    build=function()
        K.Header("Target effects","Only the current target is tracked. Harmful effects are followed by helpful effects; each group has its own visibility limit.")
        Check("onlyMine","Only my auras","The native PLAYER filter includes your character, pet and vehicle. Turning this off allows other casters.")
        Check("helpful","Show helpful effects","Show helpful buffs on the current target when the native engine permits them.")
        Check("harmful","Show harmful effects","Show harmful debuffs on the current target when the native engine permits them.")
        local timed=Check("timedOnly","Timed effects only","The native duration filter excludes permanent effects. Turn this off to allow permanent effects without invented timers.")
        K.Under(Slider("maxDuration","Maximum original duration (seconds)","Caps the aura's original total duration, not its remaining time. This also excludes permanent effects."),timed,function() return C().Get("timedOnly") end,
            "Enable Timed effects only to use an original-duration cap.")
        K.Header("Native layout and sort","Limits are independent; six desired rows means three harmful plus three helpful by default. Native sorting applies within each group.")
        Slider("harmfulLimit","Maximum harmful bars","The native harmful group has this many slots. Unused slots do not create gaps within the group.")
        Slider("helpfulLimit","Maximum helpful bars","Independent cap for the helpful group; no shared secret aura count is read.")
        Choice("sort","Native sort","Choose only verified native sort modes. Expiration orders by the engine's expiry policy; Native default uses the engine's default.")
        Check("descending","Reverse sort direction","Reverse the selected native sort within each group.")
        K.Status("Spell rules",function() return "Automatic discovery" end,function()
            return "No spell list is required. Per-spell hide, tracked-only and priority rules are unavailable in this candidate; there are no pretend rule controls or hidden aura scans."
        end)
        K.Button("Restore aura filters and limits","Restore filters",function() Studio().Reset("auras") end)
    end,
})
K.Page({
    key="auraweavePosition",name="Auraweave position",nav="Position",parent="auraweave",order=100,when=Available,designReference=true,
    description="Place Auraweave independently of your target frame. EllesmereUI's frames and action bars remain owned by EllesmereUI.",
    keywords="auraweave position anchor target ellesmere blizzard manual width offset grow scale edit mover",
    host=function() return Studio().PositionFrame() end,hostHeight=210,
    build=function()
        K.Header("Anchor","Automatic prefers a verified EllesmereUI target anchor, then a supported Blizzard target frame, with a manual fallback. No third-party frame is moved.")
        K.Status("Resolved anchor",function() return Status().anchor or "Not resolved" end,StatusDetail)
        Choice("anchor","Target anchor","Choose Automatic, EllesmereUI, Blizzard target or Manual. Unavailable providers fall back safely; exact placement needs an in-game check.")
        Check("matchWidth","Match safe target width","Use an anchor provider's safe configured width. Otherwise use the fallback width below; native aura geometry is never read.")
        Slider("width","Manual / fallback width (px)","Used for manual positioning or when a safe target width is unavailable. Preview uses a labeled sample width when matching.")
        Choice("grow","Grow bars","Stack above or below the chosen independent anchor.")
        Slider("x","Horizontal offset (px)","Positive is right, negative is left.")
        Slider("y","Vertical offset / gap (px)","Positive is up; default gap is 6 logical pixels. Manual placement uses the screen's center.")
        Slider("scale","Display scale (%)","Scales the independent Auraweave holder. 100% preserves the configured logical sizes.")
        K.Button("Edit position in game","Edit in game",function()
            Studio().FinishEdit()
            local p=R.AuraweavePosition
            if not p or not p.Edit then R.Print("Auraweave mover is unavailable this session."); return end
            local ok,why=p.Edit()
            if not ok and why then R.Print("Auraweave position: %s",why) end
        end,"Opens TwichUI's existing edit/mover lifecycle outside combat. Settings are minimized by the mover; only independent sample bars move.")
        K.Button("Restore Auraweave position","Restore position",function() Studio().Reset("position") end)
    end,
})
K.Page({
    key="auraweaveProfiles",name="Auraweave profiles",nav="Profiles",parent="auraweave",order=101,when=Available,designReference=true,
    description="Reuse TwichUI profiles, choose an appearance preset, and review a validated module-only import before applying it.",
    keywords="auraweave profiles duplicate rename delete preset living ink static minimal bronze import export backup undo redo reset",
    host=function() return Studio().ProfilesFrame() end,hostHeight=function() return Studio().PROFILES_HEIGHT end,
    build=function()
        K.Header("Profile scope","Module exports include Auraweave design, filters and position. They exclude the enable switch, other modules and sample data.")
    end,
})
