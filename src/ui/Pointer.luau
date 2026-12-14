-- Start on the native hit target. Keep capture when the pointer leaves it.
return function(input, runService, screen, onError)
    local router = {Connections = {}, Destroyed = false}
    local function invoke(fn, ...)
        if not fn then return true end
        local ok, result = pcall(fn, ...)
        if not ok and onError then onError(result) end
        return ok and result ~= false
    end
    function router:Cancel()
        local active = self.Capture
        self.Capture = nil
        if active then invoke(active.Finish) end
    end
    function router:Move(x, y)
        local active = self.Capture
        if not active or (active.X == x and active.Y == y) then return end
        if not screen.Enabled or not active.Frame.Parent then self:Cancel() return end
        active.X, active.Y = x, y
        if not invoke(active.Move, x, y) then self:Cancel() end
    end
    function router:Drag(frame, begin, move, finish)
        local function start(x, y, touch)
            if self.Destroyed or self.Capture or not screen.Enabled then return end
            if not invoke(begin, x, y) then return end
            self.Capture = {Frame = frame, Move = move, Finish = finish, Touch = touch}
            self:Move(x, y)
        end
        frame.Active = true
        frame.InputBegan:Connect(function(event)
            local kind = event.UserInputType
            if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then return end
            local p = event.Position or input:GetMouseLocation()
            start(p.X, p.Y, kind == Enum.UserInputType.Touch and event or nil)
        end)
        if frame:IsA("TextButton") then
            frame.MouseButton1Down:Connect(function(x, y) start(x, y) end)
            frame.MouseMoved:Connect(function(x, y)
                local active = self.Capture
                if active and active.Frame == frame and not active.Touch then self:Move(x, y) end
            end)
            frame.MouseButton1Up:Connect(function()
                local active = self.Capture
                if active and active.Frame == frame and not active.Touch then self:Cancel() end
            end)
        end
    end
    local function connect(signal, fn)
        table.insert(router.Connections, signal:Connect(fn))
    end
    connect(input.InputChanged, function(event)
        local active = router.Capture
        if not active then return end
        if event == active.Touch or (not active.Touch and event.UserInputType == Enum.UserInputType.MouseMovement) then
            local p = event.Position
            if p then
                active.EventDriven = true
                router:Move(p.X, p.Y)
            end
        end
    end)
    connect(input.InputEnded, function(event)
        local active = router.Capture
        if active and (event == active.Touch or (not active.Touch and event.UserInputType == Enum.UserInputType.MouseButton1)) then
            router:Cancel()
        end
    end)
    connect(runService.RenderStepped, function()
        local active = router.Capture
        if active and not active.Touch and not active.EventDriven then
            local p = input:GetMouseLocation()
            router:Move(p.X, p.Y)
        end
    end)
    pcall(function() connect(input.WindowFocusReleased, function() router:Cancel() end) end)
    function router:Destroy()
        self.Destroyed = true
        self:Cancel()
        for _, connection in ipairs(self.Connections) do connection:Disconnect() end
        self.Connections = {}
    end
    return router
end
