-- Handler-level Studio coverage and structural captures only. Synthetic samples
-- never enter the native aura container. No native frame readback.
local R, P = TwichUI, SIMLAB_PARAMS or {}
A_Admin.SetManualClock(GetTime())
Lab.Solo()
local pose = P.pose or "design"
local pages = {home="overview", design="auraweave", auras="auraweaveAuras", ["auras-hidden"]="auraweaveAuras",
    position="auraweavePosition", ["narrow-position"]="auraweavePosition", profiles="auraweaveProfiles",transport="auraweaveProfiles"}
local key = pages[pose] or (pose=="narrow-profiles" and pages.profiles) or pages.design
local C = R.AuraweaveConfig
local baseline, wasEnabled, studio, preview
local function Check(name, expected, actual) return Lab.Check("interact", name, expected, actual) end
local function Select(part)
    local before = C.Export()
    Check("select-"..part, true, studio.Select(part)==true)
    Lab.Settle(.15)
    Check("selected-"..part, part, studio.Part())
    Check("selection-keeps-config", before, C.Export())
end
Lab.Step("integration-contract", function()
    assert(C, "Auraweave configuration loaded from core TOC")
    baseline = C.Export()
    wasEnabled = R:Enabled("auraweave")
    Check("native-namespace", "table", type(R.AuraweaveNative))
    Check("appearance-namespace", "table", type(R.AuraweaveAppearance))
    Check("position-namespace", "table", type(R.AuraweavePosition))
    Check("native-status-api", "function", type(R.AuraweaveNative.Status))
    Check("configuration-v2", 2, C.VERSION)
end)
Lab.Step("open-studio-page", function()
    -- Exercise the shell's real saved-size/Fit path. Direct Frame:SetSize does
    -- not update its content-width state and would falsely label a narrow host wide.
    local height=pose=="narrow-duration" and 580 or (pose=="narrow-fill" or pose=="narrow-position") and 660 or 900
    TwichUIDB.ui.settingsWindow={w=pose:find("^narrow") and 936 or 1280,h=height}
    local ok, why, view = Lab.Open(key)
    Check("page-opened", true, ok==true)
    Check("requested-page", key, R.SettingsUI.Selected())
    Check("view-created", true, view~=nil)
    Check("settings-visible", true, R.SettingsUI.IsShown()==true)
    Check("opening-preserves-config", baseline, C.Export())
    Check("opening-preserves-switch", wasEnabled, R:Enabled("auraweave"))
    local window = assert(R.SettingsUI.Frame())
    Lab.Settle(.2)
    Check("existing-shell-resized", true, window:GetWidth()>=936)
    Check("requested-window-height",height,window:GetHeight())
    studio = assert(R.AuraweaveStudio)
    if key==pages.design then
        local host=studio.Frame()
        preview = assert(host.preview, "Studio exposes its owned preview")
        Check("responsive-host-width",not pose:find("^narrow") and true or false,host:GetWidth()>=850)
        local _,_,_,x,y=host.inspector:GetPoint(1)
        Check("responsive-inspector-placement",true,pose:find("^narrow") and x==0 and y<0 or not pose:find("^narrow") and x>0 and y==0)
        Check("preview-has-sample-model", "table", type(preview.model))
        Check("preview-row-pool-bounded", true, #preview.rows<=R.AuraweavePreview.MAX_ROWS)
    end
    Lab.Say("qualification", "simulated Studio only; native combat, fonts/materials, EUI anchoring and real duration drain NOT established")
end)
if key==pages.design then
    Lab.Step("inspector-and-sample", function()
        local part=pose:match("^design%-(%a+)$") or pose:match("^narrow%-(%a+)$") or "bars"
        Select(part)
        if pose=="design" or pose=="design-fill" then
            local row=assert(preview.rows[1], "sample row was constructed")
            row.hits.fill:Click() -- addon-owned sample only
            Lab.Settle(.15)
            Check("fill-hit-selects-context", "fill", studio.Part())
            Select(part)
        end
        Check("scope-default-explicit", "all", studio.Scope())
        Check("sample-scenario", true, preview.model:Scenario("demo"))
        Check("sample-count", true, preview.model:Count(6))
        Check("sample-scrub", true, preview.model:Scrub(5))
        preview:Invalidate(); Lab.Settle(.15)
        Check("sample-editing-keeps-config", baseline, C.Export())
    end)
    if pose=="design-name" or pose=="narrow-duration" then
        Lab.Step("hosted-search-and-normal-page",function()
            local registered=assert(R.SettingsKit.rowsById[pose=="narrow-duration" and "auraweaveDurationFormat" or "auraweaveDurationFontFamily"])
            local result
            for _,candidate in ipairs(R.SettingsSearch.Run(registered:GetName())) do
                if candidate.entry.row==registered then result=candidate; break end
            end
            Check("search-finds-hosted-setting",true,result~=nil)
            R.SettingsUI.Go(assert(result,"registered duration font search result"))
            Lab.Settle(.2)
            Check("search-selects-duration-inspector","duration",studio.Part())
            local control=assert(studio.RevealSetting(registered.id))
            Check("search-reveals-real-hosted-control",true,control:IsShown()==true)
            local view=R.SettingsUI.View(pages.design)
            Check("no-duplicate-hosted-sections",0,#view.sections)
            Check("no-duplicate-hosted-rows",true,next(view.rows)==nil)
            local outer=view.frame:GetParent():GetParent()
            local inner=studio.Frame().inspector.scroll
            local function Bounds(frame)
                -- Simulator layout coordinates exclude ancestor scroll transforms.
                -- Compose only ordinary addon-owned UI offsets, never native aura geometry.
                local scale=frame:GetEffectiveScale()
                local top,bottom=frame:GetTop()*scale,frame:GetBottom()*scale
                local parent=frame:GetParent()
                while parent do
                    if parent:IsObjectType("ScrollFrame") then
                        local offset=parent:GetVerticalScroll()*parent:GetEffectiveScale()
                        top,bottom=top+offset,bottom+offset
                    end
                    parent=parent:GetParent()
                end
                return top,bottom
            end
            local function Inside(frame,viewport)
                local top,bottom=Bounds(frame)
                local vt,vb=Bounds(viewport)
                return top<=vt+1 and bottom>=vb-1
            end
            Lab.Say("hosted-geometry","control",control:GetTop(),control:GetBottom(),"inspector",inner:GetTop(),inner:GetBottom(),
                "outer",outer:GetTop(),outer:GetBottom(),"scrolls",inner:GetVerticalScroll(),outer:GetVerticalScroll())
            Check("searched-control-inside-inspector-viewport",true,Inside(control,inner))
            Check("searched-control-inside-outer-viewport",true,Inside(control,outer))
            local beforeSelection=outer:GetVerticalScroll()
            Select("icon")
            Check("ordinary-selection-keeps-outer-scroll",beforeSelection,outer:GetVerticalScroll())
            R.SettingsUI.Navigate("notifications"); Lab.Settle(.2)
            Check("ordinary-page-keeps-standard-rows",true,next(R.SettingsUI.View("notifications").rows)~=nil)
            R.SettingsUI.Navigate(pages.design,registered.id); Lab.Settle(.2)
            Check("return-to-hosted-inspector","duration",studio.Part())
            Select(pose=="narrow-duration" and "duration" or "name")
        end)
    end
    if pose:find("^preset%-%a+$") then
        Lab.Step("appearance-preset", function()
            local preset=pose:match("^preset%-(%a+)$")
            local x, mine=C.Get("x"), C.Get("onlyMine")
            Check("preset-applied", true, studio.Preset(preset)==true)
            Check("preset-preserves-position", x, C.Get("x"))
            Check("preset-preserves-filter", mine, C.Get("onlyMine"))
            Check("preset-selected", preset, C.Get("preset"))
            Select("fill"); preview:Invalidate(); Lab.Settle(.2)
        end)
    elseif pose:find("^scope%-%a+$") then
        Lab.Step("independent-group-appearance", function()
            local scope=pose:match("^scope%-(%a+)$")
            local other=scope=="helpful" and "harmful" or "helpful"
            local original=C.Get("fillColor",other)
            Check("scope-selected", true, studio.SetScope(scope)==true)
            Check("scope-visible", scope, studio.Scope())
            Check("custom-palette", true, C.Set("palette","custom",scope))
            Check("custom-ARGB", true, C.Set("fillColor",scope=="helpful" and "FF72C854" or "FFB366E8",scope))
            Check("other-group-unchanged", original, C.Get("fillColor",other))
            Select("fill"); preview:Invalidate(); Lab.Settle(.2)
        end)
    elseif pose:find("^motion%-%a+$") or pose=="reduced" or pose=="reduced-global" then
        Lab.Step("motion-preview", function()
            local mode=pose:match("^motion%-(%a+)$") or "enhanced"
            Check("motion-mode", true, C.Set("motion",mode))
            if pose=="reduced" then Check("local-reduced-motion",true,C.Set("reducedMotion",true)) end
            if pose=="reduced-global" then
                R.SettingsKit.variables.TWICHUI_reduceSettingsMotion:SetValue(true)
                Check("global-reduced-motion",true,TwichUIDB.ui.reduceSettingsMotion==true)
            end
            Select("motion")
            preview.model:Replay(true); preview:Invalidate(); Lab.Settle(.6)
            Check("synthetic-clock-advanced",true,preview.model.elapsed>0)
            Check("native-feature-not-enabled-by-play",wasEnabled,R:Enabled("auraweave"))
        end)
    elseif pose=="playback" then
        Lab.Step("sample-lifecycle", function()
            local before=C.Export()
            preview.model:Scenario("friendly"); preview.model:Count(3)
            Check("sample-application",true,preview.model:Event("apply"))
            Check("application-added-row",4,preview.model.count)
            Check("sample-stacking",true,preview.model:Event("stacks"))
            Check("sample-refresh",true,preview.model:Event("refresh"))
            Check("sample-expiry",true,preview.model:Event("expire"))
            preview:Invalidate(); Lab.Settle(.2)
            preview.model:Replay(true); preview:Invalidate(); Lab.Settle(.25)
            Check("playback-started",true,preview.model.elapsed>0)
            preview.model:Scrub(21); preview:Invalidate(); Lab.Settle(.15)
            Check("scrub-paused",false,preview.model.playing)
            Check("scrub-time",21,preview.model.elapsed)
            Check("sample-events-isolated",before,C.Export())
            Select("motion")
        end)
    end
elseif pose=="transport" then
    Lab.Step("reviewed-module-transport",function()
        local profiles=studio.ProfilesFrame()
        profiles.transferToggle:Click(); Lab.Settle(.15)
        Check("transport-expanded",true,profiles.transferOpen==true)
        profiles.export:Click()
        Check("copy-export-uses-module-wire",baseline,profiles.input:GetText())
        local incoming=baseline:gsub("all.fontColor=%x+","all.fontColor=FF79CDEB")
        profiles.input:SetText(incoming); Lab.Settle(.1)
        Check("transport-input-valid",true,C.PreviewImport(profiles.input:GetText())~=nil)
        profiles.review:Click(); Lab.Settle(.15)
        Lab.Say("transport-review",profiles.summary:GetText())
        Check("review-is-mutation-free",baseline,C.Export())
        Check("review-enables-explicit-apply",true,profiles.apply:IsEnabled()==true)
        Check("review-shows-imported-style",true,profiles.importSample:IsShown()==true)
        profiles.apply:Click(); Lab.Settle(.15)
        Check("explicit-apply-changes-style","FF79CDEB",C.Get("fontColor"))
        Check("transport-is-one-undo",true,studio.Undo()==true)
        Check("undo-restores-entire-module",baseline,C.Export())
        profiles.input:SetText(incoming); Lab.Settle(.1)
        Check("transport-input-valid",true,C.PreviewImport(profiles.input:GetText())~=nil)
        profiles.review:Click(); Lab.Settle(.15)
        Lab.Say("transport-review",profiles.summary:GetText())
        R.SettingsUI.RevealFrame(profiles.transfer)
        Lab.Settle(.15)
    end)
elseif pose=="auras-hidden" then
    Lab.Step("conditional-hidden-effects",function()
        local auras=studio.AurasFrame()
        auras.hidden.toggle:Click(); Lab.Settle(.15)
        Check("hidden-effects-expanded",true,auras.hidden.open==true)
        Check("module-only-helpful-IDs",true,C.Set("helpfulHiddenSpells","17,139"))
        Check("module-only-harmful-IDs",true,C.Set("harmfulHiddenSpells","589"))
        Lab.Settle(.15)
        Check("conditional-matching-explained",true,auras.hidden.note:GetText():find("conditional",1,true)~=nil)
    end)
elseif pose=="home" then
    Lab.Step("home-feature-card", function()
        local hero=assert(R.SettingsUI.View("overview").hero)
        hero.views.explore:Click(); hero.find:SetText("Auraweave")
        Lab.Settle(.2)
        local card
        for _, candidate in ipairs(hero.grid) do if candidate.page.key=="auraweave" then card=candidate; break end end
        Check("auraweave-home-entry",true,card~=nil)
        Check("auraweave-home-visible",true,card and card:IsShown()==true)
        Check("home-keeps-config",baseline,C.Export())
    end)
end
Lab.Step("final-isolation", function()
    Check("capture-keeps-enable-state",wasEnabled,R:Enabled("auraweave"))
    Check("capture-stays-on-page",key,R.SettingsUI.Selected())
    Lab.Say("capture", pose, "saved colors ARGB; rendered channels RGBA; sample-only values")
end)
Lab.Finish()
