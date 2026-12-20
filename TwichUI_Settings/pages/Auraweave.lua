-- Auraweave's four hosted Studio pages use the existing large Kit shell.
-- Every value still has a registered proxy for search, reset and profile refresh.
local R,K=TwichUI,TwichUI.SettingsKit
local function C() return R.AuraweaveConfig end
local function Studio() return R.AuraweaveStudio end
local function Available() return C()~=nil and Studio()~=nil end
local function Status()
    local N=R.AuraweaveNative
    return N and N.Status and N.Status() or {capability="unavailable",fallback="Native renderer is unavailable this session."}
end
local function StatusLabel()
    if C() and not C().CanEdit() then return "Read-only · protected or newer profile" end
    local s=Status()
    if s.pending then return "Queued until combat ends" end
    if s.reloadRequired then return "Style saved · reload required" end
    if not R:Enabled("auraweave") then return "Off · preview available" end
    return s.available and "Native display configured" or "Native display unavailable"
end
local function StatusDetail()
    local s=Status(); local notes={}
    if s.fallback then notes[#notes+1]=s.fallback end
    if s.pending then notes[#notes+1]="Changes apply after combat ends." end
    if s.reloadRequired then notes[#notes+1]="Reload outside combat to apply saved styles to native rows." end
    if s.lastError then notes[#notes+1]="Native status: "..s.lastError end
    notes[#notes+1]="Native shown alpha, supported assignment cues and native duration color are separate capabilities. Client qualification is pending."
    return table.concat(notes," ")
end
local function Proxy(d)
    local key=d.key
    return K.Proxy("auraweave"..key:sub(1,1):upper()..key:sub(2),type(C().DEFAULTS[key]),d.label,C().DEFAULTS[key],
        function() return C().Get(key,d.scoped and Studio().Scope() or "all") end,
        function(v)
            if key=="preset" then Studio().Preset(v) else Studio().Set(key,v,d.scoped,d.kind=="slider") end
        end)
end
local function Describe(context)
    for _,d in ipairs(Studio().Controls) do
        if context(d.context) and C().DEFAULTS[d.key]~=nil then
            local setting=Proxy(d); local row
            if d.kind=="check" then row=K.Checkbox(setting,d.tip)
            elseif d.kind=="slider" then
                local lim=C().LIMITS[d.key]
                row=K.Slider(setting,lim[1],lim[2],d.tip)
                row.edit={start=function() Studio().BeginDrag() end,finish=function() Studio().EndDrag() end}
            elseif d.kind=="color" then row=K.Swatch(setting,d.tip)
            else row=K.Dropdown(setting,function()
                local out={}
                if d.kind=="spells" then local v=C().Get(d.key); return {{v,v}} end
                for _,item in ipairs(Studio().Choices(d.key)) do out[#out+1]={item.value,item.label} end
                return out
            end,d.tip) end
            if row then
                row.hosted=true
                if d.scoped then row:AddShownPredicate(function() return Studio().Visible(d.context) end) end
                row:AddModifyPredicate(function() return C().CanEdit() and (not d.when or d.when()) end)
            end
        end
    end
end
local function Hosted(def)
    def.hostedControls=true; def.hidePageReset=true
    def.revealSetting=function(id) return Studio().RevealSetting(id) end
    def.designReference=true; def.materialHeader=true; def.when=Available
    K.Page(def)
end
Hosted({
    key="auraweave",name="Auraweave — Target Aura Bars",nav="Auraweave",tab="Design",icon="auraweave",group="addons",order=98,
    description="",keywords="auraweave aura target buff debuff living ink studio helpful harmful duration stacks native preview inspector palette font texture shadow border motion",
    overview={label="Auraweave — Target Aura Bars",tip="Compact target aura bars with Living Ink artwork and native timing.",status=StatusLabel},
    host=function() return Studio().Frame() end,hostHeight=function() return Studio().DesignHeight() end,layoutOnHeightChange=true,
    onShow=function() Studio().OnShow() end,
    build=function()
        -- The opt-in hosted layout consumes these descriptions without drawing duplicate rows.
        K.Header("Auraweave")
        local master=K.Toggle("auraweave","Enable Auraweave","Compact target aura bars. Preview remains available while disabled.")
        master:AddModifyPredicate(function() return C().CanEdit() end)
        K.Status("Native display",StatusLabel,StatusDetail)
        Describe(function(id) return id~="auras" and id~="position" end)
        K.Button("Undo Auraweave edit","Undo",function() Studio().Undo() end)
        K.Button("Redo Auraweave edit","Redo",function() Studio().Redo() end)
        K.Button("Restore this scope's design","Restore style",function() Studio().Reset("design") end,
            "Group restores remove its overrides and inherit shared appearance. Filters and position remain.")
    end,
})
Hosted({
    key="auraweaveAuras",name="Auraweave auras",nav="Auras",parent="auraweave",order=99,
    description="",keywords="auraweave only my auras player pet vehicle timed permanent maximum original duration limit native sort expiration target filters ownership hidden spells exact spell IDs rank exclusions",
    host=function() return Studio().AurasFrame() end,hostHeight=function() return Studio().AURAS_HEIGHT end,
    build=function()
        K.Header("Target effects")
        Describe(function(id) return id=="auras" end)
        K.Status("Spell rules",function() return "Automatic discovery" end,function() return "Exact spell exclusions match only where native identity permits, including target-polarity restrictions. Native discovery continues; include-only and priority rules are unavailable." end)
        K.Button("Restore aura filters and limits","Restore filters",function() Studio().Reset("auras") end)
    end,
})
Hosted({
    key="auraweavePosition",name="Auraweave position",nav="Position",parent="auraweave",order=100,
    description="",keywords="auraweave position anchor target ellesmere blizzard manual width offset grow scale edit mover",
    host=function() return Studio().PositionFrame() end,hostHeight=function() return Studio().PositionHeight() end,layoutOnHeightChange=true,
    build=function()
        K.Header("Anchor")
        Describe(function(id) return id=="position" end)
        K.Status("Resolved anchor",function() return Status().anchor or "Not resolved" end,StatusDetail)
        K.Button("Edit position in game","Edit in game",function() Studio().EditPosition() end,"Opens TwichUI's established mover outside combat.")
        K.Button("Restore Auraweave position","Restore position",function() Studio().Reset("position") end)
    end,
})
Hosted({
    key="auraweaveProfiles",name="Auraweave profiles",nav="Profiles",parent="auraweave",order=101,
    description="",keywords="auraweave profiles duplicate rename delete preset living ink static minimal bronze module import export backup undo redo reset",
    host=function() return Studio().ProfilesFrame() end,hostHeight=function() return Studio().PROFILES_HEIGHT end,
    build=function() K.Header("Profile scope","Appearance presets preserve filters and placement. Module imports include design, filters and position; the enable switch is excluded.") end,
})
