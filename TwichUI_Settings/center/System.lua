-- System workspaces expose the actual integration/status services and their
-- existing diagnostic actions. No diagnostics are started on navigation.
local R=TwichUI
local S,K=R.SettingsCenter,R.SettingsKit
local U=S.Components
local function Section(name)
    return function(row) return row.section and row.section:GetName()==name end
end
-- One card per supported addon: its switch in the heading, what it does and how it stands right now.
local SKINS={{"attuneSkin","Attune","guide"},{"foreverDungeonJournalSkin","Dungeon Journal","mapsNavigation"},
    {"whatsTrainingSkin","WhatsTraining","vendors"}}
S.Register("skins",function(w)
    w.hasWorkspace=true
    local H,width,gap=U.Quality,w.width,14
    local columns=width>=760 and 3 or 1
    local column=math.floor((width-gap*(columns-1))/columns)
    local used,cards={},{}
    for i,skin in ipairs(SKINS) do
        local row=K.rowsById[skin[1]]
        if row then
            local card=H.Card(w,w,skin[2],column,used,{art=skin[3],master=skin[1]})
            local holder=CreateFrame("Frame",nil,card.frame);holder:SetSize(card.inner,1)
            local status=U.Text(holder,"","body",0,0,card.inner)
            -- the switch's tooltip already says what the skin does and, last, how it stands now
            U.OnRefresh(holder,function()
                local tip=row:GetTooltip() or ""
                local what,now=tip:match("^(.-)\n"),tip:match("Status: (.*)$")
                -- a skin whose addon is absent reads as unavailable, not merely switched off
                card.frame:SetAlpha(now and now:find("Not installed",1,true) and .6 or 1)
                status:SetText(what and now and (what.."\n\n"..now) or tip)
            end)
            card.Block(holder,function() return math.max(48,status:GetStringHeight() or 48) end)
            card.column=(i-1)%columns+1
            cards[#cards+1]=card
        end
    end
    local setup=H.Card(w,w,"Setup",width,used)
    for _,row in ipairs(K.pages.skins.rows) do
        if not used[row.id] and (row.kind=="status" or row.kind=="button" or row.kind=="link") then setup.Add(row.id) end
    end
    U.OnRefresh(w,function()
        local bottom=H.Columns(w,cards,0,columns)
        local height=setup.layout()
        U.Place(setup.frame,w,0,bottom)
        w:SetHeight(bottom+height+6)
    end)
end)
S.Register("troubleshooting",function(w)
    local function Attention(row)
        local name=row.section and row.section:GetName()
        return (name=="Status" or name=="Optional integrations") and row.tone~=nil and row.tone()=="warn"
    end
    -- Tools first. The full status lists are support information, so they open on request.
    U.Workspace(w,{
        intro="Open a support tool, or copy your support information when something does not work.",
        quick={"troubleshooting:status-snapshot","troubleshooting:support-information"},
        detailLabel="All status and integrations",
        quickTitle="Status and support",detailWidth=300,
        groups={
            {title="Needs attention",rows={Attention}},
            {title="Performance and support",rows={Section("Performance and support")}},
            {title="Layout recovery",rows={Section("Layout setup")}},
            {title="Support report",rows={Section("Full report")}},
            {title="Sharing and saved data",rows={Section("Sharing and saved data")}},
            {title="Temporary tracing",description="Start tracing only when investigating an issue. It stops by itself.",rows={Section("Temporary tracing")}},
        },
    })
end)
