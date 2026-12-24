-- TwichUI Developer Lab: the made-up group, drawn by the Lab itself (not a TwichUI feature): who is there, their health,
-- who holds a tracked effect, who is dead and whose name the game is hiding.
local R = TwichUI
local DL = R.DevLab
local UI = DL.UI
local P = {}
UI.Party = P

function P.Create(parent, width, height, count)
    local f = UI.Frame(parent)
    f:SetSize(width, height)
    f.cards = {}
    local gap = 6
    local w = math.floor((width - gap * (count - 1)) / count)
    for i = 1, count do
        local c = UI.Frame(f)
        c:SetSize(w, height)
        c:SetPoint("TOPLEFT", (i - 1) * (w + gap), 0)
        UI.Fill(c, "inputBackground", 1)
        for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", false }, { "BOTTOMLEFT", "BOTTOMRIGHT", false }, { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true } }) do
            local line = UI.Fill(c, "separator", 1, "BORDER")
            line:ClearAllPoints(); line:SetPoint(edge[1]); line:SetPoint(edge[2])
            if edge[3] then line:SetWidth(1) else line:SetHeight(1) end
        end
        c.mark = UI.Swatch(c, 0.76, 0.64, 0.42, 1, "BORDER")
        c.mark:SetPoint("TOPLEFT"); c.mark:SetPoint("TOPRIGHT"); c.mark:SetHeight(2)
        c.name = UI.Text(c, "", "body", "bodyText", 12)
        c.name:SetPoint("TOPLEFT", 7, -7); c.name:SetPoint("RIGHT", -5, 0); c.name:SetWordWrap(false)
        c.bar = UI.Bar(c)
        c.bar:SetPoint("BOTTOMLEFT", 6, 7); c.bar:SetPoint("BOTTOMRIGHT", -6, 7)
        c.bar:SetHeight(9)
        c.bar:SetMinMaxValues(0, 1)
        local back = UI.Swatch(c, 0, 0, 0, 0.55, "BORDER")
        back:SetAllPoints(c.bar)
        c.note = UI.Text(c, "", "supporting", "supportText", 11)
        c.note:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3); c.note:SetPoint("RIGHT", -5, 0); c.note:SetWordWrap(false)
        f.cards[i] = c
    end
    return f
end

-- marks(token) -> note text, highlighted
function P.Render(f, world, marks)
    local i = 0
    for _, token in ipairs(world.order) do
        local u = world.units[token]
        if not u.pet then
            i = i + 1
            local c = f.cards[i]
            if not c then break end
            c:Show()
            local hidden = world.restrict.identity and token ~= "player"
            c.name:SetText(hidden and "hidden" or u.name or token)
            local r, g, b = UI.ClassColor(u.class)
            if hidden then r, g, b = 0.5, 0.5, 0.5 end
            c.name:SetTextColor(r, g, b)
            c.bar:SetStatusBarColor(u.dead and 0.25 or r * 0.7, u.dead and 0.25 or g * 0.7, u.dead and 0.25 or b * 0.7, 1)
            c.bar:SetValue(u.dead and 0 or u.health / u.max)
            local note, lit = marks and marks(token)
            c.note:SetText(u.dead and "Dead" or note or (u.role or ""))
            UI.Paint(c.note, u.dead and "error" or lit and "accentText" or "supportText")
            c.mark:SetShown(lit == true)
        end
    end
    for j = i + 1, #f.cards do f.cards[j]:Hide() end
end
