-- The guided workflow used inside the Settings Center: a step indicator, one body per step and one footer with
-- Cancel, Back and the primary action. It is a part of a page, never a window of its own. Each step's frame is
-- built once and kept, so what was chosen survives going back and forward.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components

-- A row of numbered steps joined by lines: done ones show a check mark, the current one is lit, and a done one
-- can be clicked to return to it. Returns Paint(current, skipped).
function S.StepIndicator(ctx, parent, y, width, labels, choose)
    local items, n = {}, #labels
    local span = math.floor(width / n)
    for i, label in ipairs(labels) do
        local x = (i - 1) * span
        local b = C.Frame(ctx, "Button", parent)
        U.Place(b, parent, x, y, span, 46)
        local ring = C.Fill(ctx, b, "separator", 1, "BORDER")
        ring:ClearAllPoints(); ring:SetSize(24, 24); ring:SetPoint("TOP", 0, 0)
        local face = C.Fill(ctx, b, "panelBackground", 1, "ARTWORK")
        face:ClearAllPoints(); face:SetSize(22, 22); face:SetPoint("CENTER", ring)
        local number = U.Text(b, tostring(i), "controlLabel", 0, 0, 24)
        number:ClearAllPoints(); number:SetPoint("CENTER", ring); number:SetJustifyH("CENTER")
        local tick = C.Art(ctx, b, "Controls/checkmark", "OVERLAY")
        tick:SetSize(14, 14); tick:SetPoint("CENTER", ring)
        local name = U.Text(b, label, "muted", 0, 0, span - 8)
        name:ClearAllPoints(); name:SetPoint("TOP", 0, -28); name:SetJustifyH("CENTER"); name:SetMaxLines(1)
        local before, after
        if i > 1 then
            before = C.Fill(ctx, b, "separator", 1, "ARTWORK")
            before:ClearAllPoints(); before:SetPoint("LEFT", b, "TOPLEFT", 0, -12); before:SetPoint("RIGHT", ring, "LEFT", -6, 0); before:SetHeight(1)
        end
        if i < n then
            after = C.Fill(ctx, b, "separator", 1, "ARTWORK")
            after:ClearAllPoints(); after:SetPoint("LEFT", ring, "RIGHT", 6, 0); after:SetPoint("RIGHT", b, "TOPRIGHT", 0, -12); after:SetHeight(1)
        end
        b:SetScript("OnClick", function() if b.done and choose then choose(i) end end)
        items[i] = { button = b, ring = ring, number = number, tick = tick, name = name, before = before, after = after }
    end
    return function(current, skipped)
        for i, item in ipairs(items) do
            local done, here = i < current, i == current
            item.button.done = done and not (skipped and skipped[i])
            item.ring:SetColorTexture(ctx:Color((done or here) and "frameAccent" or "separator"))
            item.number:SetShown(not done); item.tick:SetShown(done)
            item.tick:SetVertexColor(ctx:Color("accentText"))
            item.number:SetTextColor(ctx:Color(here and "accentText" or "supportText"))
            item.name:SetTextColor(ctx:Color(here and "titleText" or "supportText"))
            if item.before then item.before:SetColorTexture(ctx:Color((done or here) and "frameAccent" or "separator")) end
            if item.after then item.after:SetColorTexture(ctx:Color(done and "frameAccent" or "separator")) end
        end
    end
end

-- spec = {
--   width, height, steps = { { key, label } },
--   message(key)  -> what stops this step, or nil; shown beside the primary action, which is then disabled
--   note(key)     -> a quiet line when nothing stops it
--   primary(key)  -> the primary button's words ("Continue" by default)
--   final = key   -> the step whose primary action calls finish() instead of moving on
--   complete = key -> the step after the work is done: only the primary action is offered
--   finish()      -> that action
--   cancel()      -> leaving from any step
--   entered(key)  -> a step became current (paint it)
-- }
function S.Workflow(ctx, parent, spec)
    local flow = { at = 1, skipped = {} }
    local width, height = spec.width, spec.height
    local root = C.Frame(ctx, "Frame", parent)
    U.Place(root, parent, 0, 0, width, height)
    flow.frame = root
    local labels = {}
    for i, step in ipairs(spec.steps) do labels[i] = step.label end
    local paintSteps = S.StepIndicator(ctx, root, 0, width, labels, function(i)
        if spec.complete ~= spec.steps[flow.at].key then flow:Go(i) end
    end)
    local bodies = {}
    for i, step in ipairs(spec.steps) do
        local body = C.Frame(ctx, "Frame", root)
        U.Place(body, root, 0, 58, width, height - 112)
        body:Hide()
        bodies[step.key] = body
    end
    local fade = ctx:Fader(root, function(v) for _, body in pairs(bodies) do body:SetAlpha(v) end end, 1)
    local rule = C.Divider(ctx, root); U.Place(rule, root, 0, height - 46, width, 1)
    local cancel = U.Button(root, "Cancel", 0, height - 36, 120, function() spec.cancel() end, "secondary", 34)
    local back = U.Button(root, "‹ Back", width - 388, height - 36, 120, function() flow:Back() end, "secondary", 34)
    local primary = U.Button(root, "Continue", width - 260, height - 36, 260, function() flow:Next() end, "primary", 34)
    local message = U.Text(root, "", "muted", 132, height - 29, width - 532)
    message:SetMaxLines(2); message:SetJustifyH("RIGHT")

    function flow:Body(key) return bodies[key] end
    function flow:Key() return spec.steps[self.at].key end
    function flow:Paint()
        local key = self:Key()
        for k, body in pairs(bodies) do body:SetShown(k == key) end
        paintSteps(self.at, self.skipped)
        if spec.entered then spec.entered(key) end
        local stop = spec.message and spec.message(key)
        message:SetText(stop or spec.note and spec.note(key) or "")
        message:SetTextColor(ctx:Color(stop and "warning" or "supportText"))
        primary:SetLabel(spec.primary and spec.primary(key) or "Continue")
        primary:SetEnabled(not stop and not S.reviewPrivacy)
        local first = self.at - 1
        while first >= 1 and self.skipped[first] do first = first - 1 end
        -- a finished step has nothing to cancel or go back to
        local over = spec.complete == key
        back:SetShown(first >= 1 and not over)
        cancel:SetShown(not over)
    end
    function flow:Go(i, instant)
        i = math.max(1, math.min(#spec.steps, i))
        local moved = i ~= self.at
        self.at = i
        self:Paint()
        if moved and not instant then fade:Set(0); ctx:Motion(fade, 1, "hover") else fade:Set(1) end
    end
    function flow:Next()
        if spec.message and spec.message(self:Key()) then self:Paint() return end
        if spec.final == self:Key() then spec.finish() return end
        local i = self.at + 1
        while i <= #spec.steps and self.skipped[i] do i = i + 1 end
        if i > #spec.steps then spec.finish() else self:Go(i) end
    end
    function flow:Back()
        local i = self.at - 1
        while i >= 1 and self.skipped[i] do i = i - 1 end
        if i >= 1 then self:Go(i) end
    end
    return flow
end
