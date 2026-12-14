-- One capture owner for all draggable UI. No polling mouse-button state or
-- yielding inside a GUI signal callback. Positions use viewport coordinates.
return function(input, runService, screen, onError)
    local router = {Regions = {}, Overlays = {}, Connections = {}, Capture = nil, Destroyed = false}
    local function point()
        local p = input:GetMouseLocation()
        return p.X, p.Y
    end
    local function inside(frame, x, y)
        local p, s = frame.AbsolutePosition, frame.AbsoluteSize
        return x >= p.X and y >= p.Y and x <= p.X + s.X and y <= p.Y + s.Y
    end
    local function visible(frame, x, y, clip)
        local current = frame
        while current and current ~= screen do
            if current:IsA("GuiObject") then
                if not current.Visible then return false end
                if clip and current.ClipsDescendants and not inside(current, x, y) then return false end
            end
            current = current.Parent
        end
        return current == screen and screen.Enabled
    end
    local function invoke(fn, ...)
        if not fn then return true end
        local ok, result = pcall(fn, ...)
        if not ok then
            if onError then onError(result) end
            return false
        end
        return result ~= false
    end
    function router:Cancel()
        local active = self.Capture
        self.Capture = nil
        self.LastX, self.LastY = nil, nil
        if active then invoke(active.Finish) end
    end
    function router:Bind(frame, begin, move, finish, priority)
        local region = {Frame = frame, Begin = begin, Move = move, Finish = finish,
            Priority = priority or 0, Enabled = true}
        table.insert(self.Regions, region)
        if frame.Parent == screen then table.insert(self.Overlays, region) end
        return region
    end
    function router:Begin(x, y)
        if self.Destroyed then return end
        self:Cancel()
        local candidates = {}
        local regions = self.Menu and not self.Menu.Visible and self.Overlays or self.Regions
        for _, region in ipairs(regions) do
            if region.Enabled and inside(region.Frame, x, y) and visible(region.Frame, x, y, true) then
                table.insert(candidates, region)
            end
        end
        table.sort(candidates, function(a, b) return a.Priority > b.Priority end)
        for _, region in ipairs(candidates) do
            if invoke(region.Begin, x, y) then
                if region.Move and not self.Destroyed then
                    self.Capture = region
                    self:Move(x, y)
                end
                return
            end
        end
    end
    function router:Move(x, y)
        local active = self.Capture
        if not active then return end
        if not active.Enabled or not visible(active.Frame, x, y, false) then self:Cancel() return end
        if x == self.LastX and y == self.LastY then return end
        self.LastX, self.LastY = x, y
        if not invoke(active.Move, x, y) then self:Cancel() end
    end
    local function connect(signal, fn)
        table.insert(router.Connections, signal:Connect(fn))
    end
    connect(input.InputBegan, function(event)
        if event.UserInputType == Enum.UserInputType.MouseButton1 then router:Begin(point()) end
    end)
    connect(input.InputEnded, function(event)
        if event.UserInputType == Enum.UserInputType.MouseButton1 then router:Cancel() end
    end)
    -- GetMouseLocation remains authoritative if the executor drops InputChanged.
    connect(runService.RenderStepped, function()
        if router.Capture then router:Move(point()) end
    end)
    pcall(function()
        connect(input.WindowFocusReleased, function() router:Cancel() end)
    end)
    function router:Destroy()
        self:Cancel()
        self.Destroyed = true
        for _, connection in ipairs(self.Connections) do connection:Disconnect() end
        self.Connections = {}
        self.Regions = {}
        self.Overlays = {}
        self.Menu = nil
    end
    return router
end
