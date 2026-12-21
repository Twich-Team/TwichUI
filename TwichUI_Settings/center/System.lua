-- System workspaces expose the actual integration/status services and their
-- existing diagnostic actions. No diagnostics are started on navigation.
local R=TwichUI
local S,K=R.SettingsCenter,R.SettingsKit
local U=S.Components
local function Section(name)
    return function(row) return row.section and row.section:GetName()==name end
end
S.Register("skins",function(w)
    U.Workspace(w,{
        intro="Configure the appearance of supported addons and check whether their integrations are available.",
        previewTitle="Supported interfaces",
        quick={"attuneSkin","foreverDungeonJournalSkin","whatsTrainingSkin"},
        preview=function(parent,width,height)
            local integrations={{"guide","Attune"},{"mapsNavigation","Dungeon Journal"},{"vendors","WhatsTraining"}}
            local cw=math.floor((width-36)/3)
            for i,entry in ipairs(integrations) do
                local x=12+(i-1)*cw
                local sample=U.Panel(parent,x,14,cw-8,height-28,"charcoal_panel")
                U.Icon(sample,entry[1],(cw-8-48)/2,14,48)
                local label=U.Text(sample,entry[2],"controlLabel",5,78,cw-18); label:SetJustifyH("CENTER")
            end
        end,
        groups={{title="Integration availability",rows={"~status","~restedxp"}}},
    })
end)
S.Register("troubleshooting",function(w)
    U.Workspace(w,{
        intro="Review the client, integration and reload status, or open the relevant support workflow.",
        quick={"troubleshooting:status-snapshot","troubleshooting:support-information"},
        groups={
            {title="Client and addon status",rows={Section("Status")}},
            {title="Optional integrations",rows={Section("Optional integrations")}},
            {title="Performance and support",rows={Section("Performance and support")}},
            {title="Layout recovery",rows={Section("Layout setup")}},
            {title="Support report",rows={Section("Full report")}},
            {title="Temporary tracing",description="Start tracing only when investigating an issue. The existing tracing service expires automatically.",rows={Section("Temporary tracing")}},
        },
    })
end)
