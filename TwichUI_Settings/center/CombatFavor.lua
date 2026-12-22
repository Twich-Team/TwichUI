-- Return the Favor: configure what appears, where it appears, and how it looks.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components

S.Register("buffBack", function(w)
    U.CombatWorkspace(w, {
        tabs = {
            { key = "overview", label = "Overview", groups = {
                { title = "Who buffed you", rows = {
                    "buffBack", "buffBack:right-now", "buffBackDuration", "buffBackMaxRows", "buffBackAnyBuff",
                }, description = "A name stays until it expires, you dismiss it, or your return buff lands. By default, only long friendly buffs count." },
            }},
            { key = "visibility", label = "Visibility", groups = {
                { title = "Where the list pauses", rows = {
                    "buffBackHideDungeon", "buffBackHideRaid", "buffBackHidePvP", "buffBackHideResting",
                }, description = "In these places no names are listed and nobody is thanked." },
                { title = "In combat", rows = {"buffBackHideCombat"},
                    description = "Hiding in combat lets incoming names wait until combat ends." },
            }},
            { key = "replies", label = "Replies", groups = {
                { title = "Thanking them", rows = {
                    "buffBackThank", "buffBackThankEmote", "buffBackThankDelay", "buffBackThankAfterReturn",
                }, description = "Optional nearby emotes are rate-limited and obey the game's chat restrictions. Your choice stays on this computer." },
            }},
            { key = "appearance", label = "Appearance", groups = {
                { title = "Layout", rows = {
                    "buffBackGrowth", "buffBackWidth", "buffBackRowHeight", "buffBackSpacing", "buffBackIconSize", "buffBackScale", "buffBackOpacity",
                }},
                { title = "Names and spell labels", rows = {
                    "buffBackFont", "buffBackTextSize", "buffBackOutline", "buffBackClassColor", "buffBackNameColor",
                    "buffBackShowSpellName", "buffBackTextColor", "buffBackShowReturn",
                }},
                { title = "Row background", rows = {"buffBackRowBgTexture", "buffBackRowBgColor", "buffBackRowBgOpacity"} },
                { title = "Row border", rows = {"buffBackRowBorderTexture", "buffBackRowBorderSize", "buffBackRowBorderColor", "buffBackRowBorderOpacity"} },
                { title = "Position", rows = {
                    "buffBack:sample", "buffBackUnlockMode", "buffBack:position",
                }, description = "Show the movable sample to drag the list on screen, or use EllesmereUI's Unlock Mode." },
                { title = "Reset", rows = {"buffBack:return-the-favor-settings"} },
            }},
        },
        previewTitle = "List preview", previewHeight=492,
        preview = function(parent, width, height)
            local inner = width - 28
            U.Text(parent, "Sample names · click a part to customize", "caption", 14, 8, inner)
            local stage = U.Panel(parent, 14, 64, inner, 248, "worked_iron")
            local sample = R.BuffBackList.CreateSettingsPreview(stage)
            local selected, hits, fit, element = "buffBackFont", {}, true,nil
            local parts = {
                { region = "icon", setting = "buffBackIconSize" },
                { region = "name", setting = "buffBackFont" },
                { region = "spell", setting = "buffBackShowSpellName" },
                { region = "back", setting = "buffBackShowReturn" },
            }
            local function Select(id)
                selected = id
                for _, hit in ipairs(hits) do hit.paint(hit.id == id and hit:IsShown()) end
                if element then element:SetValue(selected) end
                if w.FocusSetting then w:FocusSetting(id) else
                    w.selectRow(id); S.Reveal(w.focus[id])
                end
            end
            local samples = 0
            local summary = U.Text(parent, "", "caption", 14, 322, inner)
            local choices={{value="buffBackWidth",label="Layout"},{value="buffBackFont",label="Names"},
                {value="buffBackIconSize",label="Buff icon"},{value="buffBackShowReturn",label="Return spell"}}
            element=C.Dropdown(w.ctx,parent,inner,choices,selected,function(id) Select(id) end)
            U.Place(element,parent,14,354)
            local toolbar=U.PreviewToolbar(parent,14,394,inner,{controls={
                {label=function()return fit and "Fit" or "Actual" end,title="Preview sizing",width=82,click=function()fit=not fit;w:Refresh()end},
                {label=function()return R.BuffBackList.Previewing() and "Hide sample" or "Place" end,title="Move sample on screen",width=120,
                    enabled=function()return not InCombatLockdown() end,click=function()
                        if S.reviewPrivacy or InCombatLockdown() then return end
                        R.BuffBackList.Preview(not R.BuffBackList.Previewing());w:Refresh()
                    end},
            }})
            U.Text(parent,"Sample only. Return spells require a gameplay click.","caption",14,436,inner)
            parent:HookScript("OnHide",function() if R.BuffBackList.Previewing() then R.BuffBackList.Preview(false) end end)
            U.OnRefresh(parent, function()
                sample.Refresh(inner - 18, 230,fit)
                for i = samples + 1, #sample.rows do
                    local row = sample.rows[i]
                    for _, p in ipairs(parts) do
                        local hit = CreateFrame("Button", nil, row)
                        local region = row.skin[p.region]
                        hit:SetAllPoints(region)
                        hit:SetFrameLevel(row.skin:GetFrameLevel() + 3)
                        hit.id, hit.region = p.setting, region
                        hit.paint = U.PreviewCue(hit, w.ctx)
                        hit:SetScript("OnClick", function() Select(p.setting) end)
                        hits[#hits + 1] = hit
                    end
                end
                samples = #sample.rows
                for _, hit in ipairs(hits) do
                    hit:SetShown(hit.region:IsShown())
                    hit.paint(hit.id == selected and hit:IsShown())
                end
                summary:SetText(("%d places held · %d seconds per name"):format(R.BuffBack.Get("maxRows"), R.BuffBack.Get("duration")))
                element:SetValue(selected);toolbar:Refresh()
            end)
            w.review.preview = function() Select("buffBackWidth") end
            w.review.returnSpell = function() Select("buffBackShowReturn") end
            w.OnPreviewSettingFocus=function(_,id)
                local valid=false;for _,choice in ipairs(choices) do if choice.value==id then valid=true;break end end
                if valid then
                    selected=id;element:SetValue(id)
                    for _,hit in ipairs(hits) do hit.paint(hit.id==id and hit:IsShown()) end
                end
            end
        end,
    })
end)
