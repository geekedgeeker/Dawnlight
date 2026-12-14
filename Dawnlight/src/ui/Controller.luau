-- Dawnlight Beta UI controller. Bundled by tools/build_ui.py.
-- Native REAL ImGui is a recovery renderer, not a simulated Drawing window.
local UI = {}
UI.__index = UI
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local DEFAULT_THEME = {
    Accent = Color3.fromRGB(255, 151, 80),
    Accent2 = Color3.fromRGB(238, 104, 129),
    Panel = Color3.fromRGB(19, 20, 27),
    Text = Color3.fromRGB(238, 239, 245),
}

local function keyName(value)
    local name = tostring(value):match("([^%.]+)$") or "None"
    return ({MouseButton1 = "MB1", MouseButton2 = "MB2"})[name] or name
end

local function keyValue(value)
    if typeof(value) == "EnumItem" then return value end
    if value == "MB1" then return Enum.UserInputType.MouseButton1 end
    if value == "MB2" then return Enum.UserInputType.MouseButton2 end
    return Enum.KeyCode[tostring(value)]
end

local function finite(value)
    return type(value) == "number" and value == value
        and value > -math.huge and value < math.huge
end

local function copy(source)
    local result = {}
    for k, v in pairs(source) do result[k] = v end
    return result
end

function UI.new(opts)
    opts = opts or {}
    local self = setmetatable({}, UI)
    self.Title = opts.Title or "DAWNLIGHT BETA"
    self.MenuKey = opts.MenuKey or Enum.KeyCode.Insert
    self._core = opts.Core
    self._loader = opts.LoadLibrary
    self.ThemeName = opts.Theme or "Dawn"
    self.Theme = self._core and self._core:GetTheme(self.ThemeName) or DEFAULT_THEME
    self.Backend = opts.Backend or "Standard"
    self.Values = {}
    self._specs = {}
    self._specByKey = {}
    self._tabs = {}
    self._tabOrder = {}
    self._controls = {}
    self._connections = {}
    self._errors = {}
    self._notifications = {}
    self._building = false
    self._syncing = false
    self._destroyed = false
    self._revision = 0
    self.Built = false
    self.Visible = false
    self.SearchQuery = ""
    self.MotionEnabled = true
    self.WatermarkVisible = false
    self.PlayerListVisible = false
    self.ServerInfoVisible = false
    self.PreviewVisible = false
    self.ShowBinds = false
    self.SplashEnabled = false
    self.BackgroundFX = "None"
    self:_connect(UIS.InputBegan, function(input, processed)
        if self._binding then
            if input.KeyCode == Enum.KeyCode.Escape then
                self._binding = nil
                return
            end
            local value = input.UserInputType == Enum.UserInputType.Keyboard
                and input.KeyCode or input.UserInputType
            if input.UserInputType == Enum.UserInputType.Keyboard
                or input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.MouseButton2 then
                local key = self._binding
                self._binding = nil
                self:Set(key, value)
                self:_scheduleRebuild()
            end
            return
        end
        if input.KeyCode ~= self.MenuKey or processed then return end
        if UIS:GetFocusedTextBox() then return end
        if self.Visible then self:Hide() else self:Show() end
    end)
    local elapsed = 0
    self:_connect(RunService.Heartbeat, function(dt)
        elapsed = elapsed + dt
        if elapsed < 1 then return end
        elapsed = 0
        self:_refreshDynamicOptions()
        self:_updatePanels()
    end)
    return self
end

function UI:_connect(signal, callback)
    local connection = signal:Connect(function(...)
        if self._destroyed then return end
        local args = table.pack(...)
        local ok, err = pcall(function() callback(table.unpack(args, 1, args.n)) end)
        if not ok then self:_error("event", err) end
    end)
    table.insert(self._connections, connection)
    return connection
end

function UI:_error(where, message)
    local text = tostring(where) .. ": " .. tostring(message)
    if self._lastError == text then return end
    self._lastError = text
    table.insert(self._errors, {Time = os.clock(), Message = text})
    if #self._errors > 50 then table.remove(self._errors, 1) end
    warn("[Dawnlight UI] " .. text)
    if self._library and not self._building then
        pcall(function() self._library:Notify(text, 8) end)
    end
end

function UI:GetDiagnostics()
    return {
        Renderer = self.Renderer or "not built",
        Visible = self.Visible,
        Controls = #self._specs,
        Errors = copy(self._errors),
        GuiParent = self._library and tostring(self._library.ScreenGui.Parent) or nil,
    }
end

function UI:_options(spec)
    local options = spec.Options
    if type(options) == "function" then
        local ok, result = pcall(options)
        if not ok then
            self:_error(spec.Key, result)
            return {}
        end
        options = result
    end
    local result, seen = {}, {}
    for _, value in ipairs(type(options) == "table" and options or {}) do
        if type(value) == "string" and not seen[value] then
            table.insert(result, value)
            seen[value] = true
        end
    end
    return result
end

function UI:_validate(spec, value)
    if spec.Kind == "Toggle" then
        if type(value) ~= "boolean" then return nil, "expected boolean" end
    elseif spec.Kind == "SliderFloat" or spec.Kind == "SliderInt" then
        if not finite(value) then return nil, "expected finite number" end
        value = math.clamp(value, spec.Min, spec.Max)
        if spec.Kind == "SliderInt" then value = math.floor(value + 0.5) end
    elseif spec.Kind == "Dropdown" then
        if not table.find(self:_options(spec), value) then return nil, "option unavailable" end
    elseif spec.Kind == "ColorPicker" then
        if typeof(value) ~= "Color3" then return nil, "expected Color3" end
    elseif spec.Kind == "Input" then
        if type(value) ~= "string" then return nil, "expected text" end
        value = value:sub(1, 2048)
    elseif spec.Kind == "Bind" then
        local ok, result = pcall(function() return keyValue(value) end)
        if not ok or not result then return nil, "invalid key" end
        value = result
    end
    return value
end

function UI:_syncWidget(spec)
    local control = self._controls[spec.Key]
    if not control then return end
    self._syncing = true
    local ok, err = pcall(function()
        local value = self.Values[spec.Key]
        if spec.Kind == "ColorPicker" then
            control:SetValueRGB(value)
        elseif spec.Kind == "Bind" then
            control:SetValue({keyName(value), "Hold"})
        else
            control:SetValue(value)
        end
    end)
    self._syncing = false
    if not ok then self:_error(spec.Key .. " widget", err) end
end

function UI:_setValue(key, value, fireCallback)
    local spec = self._specByKey[key]
    if not spec then return false, "unknown control: " .. tostring(key) end
    local checked, err = self:_validate(spec, value)
    if err then return false, err end
    local previous = self.Values[key]
    self.Values[key] = checked
    if fireCallback and spec.Callback and previous ~= checked then
        local ok, failure = pcall(function() spec.Callback(checked) end)
        if not ok then
            self.Values[key] = previous
            self:_syncWidget(spec)
            self:_error(key, failure)
            return false, tostring(failure)
        end
    end
    if not self._fromWidget then self:_syncWidget(spec) end
    return true
end

function UI:Set(key, value)
    return self:_setValue(key, value, true)
end

function UI:Get(key)
    return self.Values[key]
end

function UI:CollectValues()
    return copy(self.Values)
end

function UI:_addSpec(tab, section, spec)
    assert(not spec.Key or not self._specByKey[spec.Key], "Duplicate control " .. tostring(spec.Key))
    spec.Tab = tab.Name
    spec.Section = section.Name
    spec.Index = #self._specs + 1
    table.insert(self._specs, spec)
    table.insert(section.Specs, spec)
    if spec.Key then
        self._specByKey[spec.Key] = spec
        self.Values[spec.Key] = spec.Default
    end
    if self._core and spec.Kind ~= "Text" then
        self._core:RegisterFeature(spec.Key or (spec.Tab .. "/" .. spec.Label), "UI controls")
    end
    self._revision = self._revision + 1
    local owner = self
    local handle = {Key = spec.Key, Spec = spec}
    function handle:Get() return owner:Get(spec.Key) end
    function handle:Set(value) return owner:Set(spec.Key, value) end
    function handle:SetOptions(options)
        spec.Options = options
        owner:_refreshDynamicOptions(true)
    end
    function handle:SetLabel(label)
        spec.Label = tostring(label)
        owner:_scheduleRebuild()
    end
    return handle
end

function UI:Tab(name)
    if self._tabs[name] then return self._tabs[name] end
    local tab = {Name = name, Sections = {}, _order = {}}
    local owner = self
    function tab:Section(sectionName)
        if self.Sections[sectionName] then return self.Sections[sectionName] end
        local section = {Name = sectionName, Specs = {}}
        local function add(spec) return owner:_addSpec(tab, section, spec) end
        function section:AddToggle(key, label, default, callback)
            return add({Kind = "Toggle", Key = key, Label = label,
                Default = default == true, Callback = callback})
        end
        function section:AddSlider(key, label, min, max, default, callback)
            assert(finite(min) and finite(max) and max > min, "invalid slider bounds")
            return add({Kind = "SliderFloat", Key = key, Label = label,
                Min = min, Max = max, Default = math.clamp(default or min, min, max), Callback = callback})
        end
        function section:AddSliderInt(key, label, min, max, default, callback)
            local handle = self:AddSlider(key, label, min, max, default, callback)
            handle.Spec.Kind = "SliderInt"
            owner.Values[key] = math.floor(owner.Values[key])
            return handle
        end
        function section:AddDropdown(key, label, options, default, callback)
            local spec = {Kind = "Dropdown", Key = key, Label = label, Options = options,
                Default = default, Callback = callback}
            spec.Default = default or owner:_options(spec)[1]
            return add(spec)
        end
        function section:AddColorpicker(key, label, default, callback)
            return add({Kind = "ColorPicker", Key = key, Label = label,
                Default = default or Color3.new(1, 1, 1), Callback = callback})
        end
        function section:AddInput(key, label, default, callback)
            return add({Kind = "Input", Key = key, Label = label,
                Default = default or "", Callback = callback})
        end
        function section:AddBind(key, label, default, callback)
            return add({Kind = "Bind", Key = key, Label = label,
                Default = default or Enum.KeyCode.Unknown, Callback = callback})
        end
        function section:AddButton(label, callback)
            return add({Kind = "Button", Label = label, Callback = callback})
        end
        function section:AddText(text)
            return add({Kind = "Text", Label = text})
        end
        self.Sections[sectionName] = section
        table.insert(self._order, section)
        return section
    end
    self._tabs[name] = tab
    table.insert(self._tabOrder, tab)
    return tab
end

function UI:_changed(spec, value)
    if self._building or self._syncing then return end
    self._fromWidget = true
    local ok, err = self:_setValue(spec.Key, value, true)
    self._fromWidget = false
    if not ok then
        self:_syncWidget(spec)
        self:_error(spec.Key, err)
    end
end

function UI:_invoke(spec)
    if not spec.Callback then return end
    local ok, err = pcall(spec.Callback)
    if not ok then self:_error(spec.Label, err) end
end

function UI:_matches(spec)
    if self.SearchQuery == "" then return true end
    if spec.Key and spec.Key:match("^UI%.") then return true end
    local hay = (spec.Tab .. " " .. spec.Section .. " " .. spec.Label .. " " .. (spec.Key or "")):lower()
    return hay:find(self.SearchQuery:lower(), 1, true) ~= nil
end

function UI:_addGuiControl(group, spec)
    local id = spec.Key or ("Dawnlight.Control." .. spec.Index)
    local value = self.Values[spec.Key]
    local callback = function(v) self:_changed(spec, v) end
    local control
    if spec.Kind == "Toggle" then
        control = group:AddToggle(id, {Text = spec.Label, Default = value, Callback = callback})
    elseif spec.Kind == "SliderFloat" or spec.Kind == "SliderInt" then
        control = group:AddSlider(id, {
            Text = spec.Label, Default = value, Min = spec.Min, Max = spec.Max,
            Rounding = spec.Kind == "SliderInt" and 0 or 2, Callback = callback,
        })
    elseif spec.Kind == "Input" then
        control = group:AddInput(id, {
            Text = spec.Label, Default = value, Finished = true,
            Placeholder = spec.Label, Callback = callback,
        })
    elseif spec.Kind == "Dropdown" then
        local options = self:_options(spec)
        control = group:AddDropdown(id, {
            Text = spec.Label, Values = options, Default = table.find(options, value),
            AllowNull = true, Callback = callback,
        })
        spec._optionSignature = table.concat(options, "\0")
    elseif spec.Kind == "ColorPicker" then
        group:AddLabel(spec.Label):AddColorPicker(id, {Default = value, Title = spec.Label, Callback = callback})
        control = self._library.Options[id]
    elseif spec.Kind == "Bind" then
        group:AddLabel(spec.Label):AddKeyPicker(id, {
            Default = keyName(value), Mode = "Hold", Modes = {"Hold"},
            Text = spec.Label, NoUI = false,
            ChangedCallback = function(v)
                local ok, key = pcall(function() return keyValue(v) end)
                if ok and key then callback(key) end
            end,
        })
        control = self._library.Options[id]
    elseif spec.Kind == "Button" then
        group:AddButton({Text = spec.Label, Func = function() self:_invoke(spec) end})
    else
        group:AddLabel(spec.Label, true)
    end
    if spec.Key then self._controls[spec.Key] = control end
end

function UI:_loadRenderer()
    if self._loader then return assert(self._loader("src/vendor/Linoria.luau"), "Linoria failed to load") end
    local ok, chunk = pcall(function() return loadfile("Dawnlight/src/vendor/Linoria.luau") end)
    if not ok or type(chunk) ~= "function" then
        error("Pass LoadLibrary to UI.new or install Dawnlight/src/vendor/Linoria.luau")
    end
    return chunk()
end

function UI:_disposeRenderer()
    if self._resizeConnections then
        for _, connection in ipairs(self._resizeConnections) do connection:Disconnect() end
        self._resizeConnections = nil
    end
    if self._library and self.Window and self.Window.Holder then
        self._windowPosition = self.Window.Holder.Position
        self._windowSize = self.Window.Holder.Size
        self._activeTab = self.Window.ActiveTab
    end
    if self._library then
        local library = self._library
        self._library = nil
        pcall(function() library:Unload() end)
    end
    if self._native then
        pcall(function() self._native:destroy() end)
        self._native = nil
    end
    self._controls = {}
    self._panels = nil
    self.Window = nil
end

function UI:_applyTheme()
    local lib = self._library
    if not lib then return end
    lib.AccentColor = self.Theme.Accent
    lib.FontColor = self.Theme.Text
    lib.MainColor = self.Theme.Panel
    lib.BackgroundColor = self.Theme.Panel:Lerp(Color3.new(0, 0, 0), 0.3)
    lib.OutlineColor = self.Theme.Panel:Lerp(self.Theme.Text, 0.15)
    lib.AccentColorDark = lib:GetDarkerColor(lib.AccentColor)
    lib:UpdateColorsUsingRegistry()
end

function UI:_buildGui()
    self._library = self:_loadRenderer()
    local lib = self._library
    lib.NotifyOnError = true
    lib.ReduceMotion = not self.MotionEnabled
    self:_applyTheme()
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
    self.Window = lib:CreateWindow({
        Title = self.Title .. "  /  INSERT",
        Center = not self._windowPosition, AutoShow = false,
        Position = self._windowPosition,
        Size = self._windowSize or UDim2.fromOffset(math.min(800, viewport.X - 24), math.min(650, viewport.Y - 48)),
        MenuFadeTime = 0,
        TabPadding = self.Backend == "Drop" and 12 or 4,
    })
    for _, tab in ipairs(self._tabOrder) do
        local view = self.Window:AddTab(tab.Name)
        local side = 0
        for _, section in ipairs(tab._order) do
            local matches = {}
            for _, spec in ipairs(section.Specs) do
                if self:_matches(spec) then table.insert(matches, spec) end
            end
            if #matches > 0 then
                side = side + 1
                local group = side % 2 == 1 and view:AddLeftGroupbox(section.Name)
                    or view:AddRightGroupbox(section.Name)
                for _, spec in ipairs(matches) do self:_addGuiControl(group, spec) end
            end
        end
    end
    lib:SetWatermark(self.Title)
    lib:SetWatermarkVisibility(self.WatermarkVisible)
    lib.KeybindFrame.Visible = self.ShowBinds
    if self._activeTab and self.Window.Tabs[self._activeTab] then
        self.Window.Tabs[self._activeTab]:ShowTab()
    end
    self:_installWindowTools()
    lib:SetVisible(true)
    self.Renderer = "Linoria GUI"
end

function UI:_addNativeControl(window, spec)
    local value = self.Values[spec.Key]
    local label = spec.Label .. "##" .. tostring(spec.Key or spec.Index)
    local callback = function(v) self:_changed(spec, v) end
    if spec.Kind == "Toggle" then
        window:Checkbox(label, value, callback)
    elseif spec.Kind == "SliderFloat" then
        window:SliderFloat(label, value, spec.Min, spec.Max, callback)
    elseif spec.Kind == "SliderInt" then
        window:SliderInt(label, value, spec.Min, spec.Max, callback)
    elseif spec.Kind == "Input" then
        window:InputText(label, value, callback)
    elseif spec.Kind == "ColorPicker" then
        window:ColorPicker(label, value.R, value.G, value.B, 1, function(r, g, b)
            callback(Color3.new(r, g, b))
        end)
    elseif spec.Kind == "Dropdown" then
        window:CollapsingHeader(spec.Label .. ": " .. tostring(value), function(w)
            for _, option in ipairs(self:_options(spec)) do
                w:Button(option .. "##" .. spec.Key, function()
                    callback(option)
                    self:_scheduleRebuild()
                end)
            end
        end)
    elseif spec.Kind == "Bind" then
        window:Button(spec.Label .. ": " .. keyName(value), function()
            self._binding = spec.Key
            self:Notify("Keybind", "Press a key; Escape cancels")
        end)
    elseif spec.Kind == "Button" then
        window:Button(label, function() self:_invoke(spec) end)
    else
        window:Text(spec.Label)
    end
end

function UI:_buildNative()
    assert(imgui and imgui.create, "REAL native ImGui is unavailable")
    local window = imgui.create(self.Title .. " - recovery")
    self._native = window
    self.Window = window
    window:Text("Dawnlight Beta | Insert to toggle")
    window:Text("Native recovery UI. See console for GUI startup errors.")
    for _, tab in ipairs(self._tabOrder) do
        window:CollapsingHeader(tab.Name, function(w)
            for _, section in ipairs(tab._order) do
                w:Text(section.Name)
                for _, spec in ipairs(section.Specs) do
                    if self:_matches(spec) then
                        local ok, err = pcall(function() self:_addNativeControl(w, spec) end)
                        if not ok then self:_error(spec.Label, err) end
                    end
                end
            end
        end)
    end
    self.Renderer = "REAL ImGui recovery"
end

function UI:Build()
    if self._destroyed or self._building then return false end
    self._building = true
    self:_disposeRenderer()
    local ok, err = pcall(function()
        if self.Backend == "ImGui" then self:_buildNative() else self:_buildGui() end
    end)
    if not ok then
        self:_error("GUI startup", err)
        self:_disposeRenderer()
        ok, err = pcall(function() self:_buildNative() end)
        if not ok then
            self:_error("native startup", err)
            self:_disposeRenderer()
        end
    end
    self._building = false
    self.Built = ok
    self.Visible = ok
    self._builtRevision = self._revision
    return ok, err
end

function UI:_scheduleRebuild()
    if self._rebuildPending or self._destroyed then return end
    self._rebuildPending = true
    task.defer(function()
        self._rebuildPending = false
        if self.Visible and not self._destroyed then self:Build() end
    end)
end

function UI:Hide()
    self.Visible = false
    self._binding = nil
    if self._library then self._library:SetVisible(false) end
    if self._native then
        self._native:destroy()
        self._native = nil
        self.Window = nil
        self.Built = false
    end
end

function UI:Show()
    if self._destroyed then return false end
    if not self.Built or self._builtRevision ~= self._revision then return self:Build() end
    if self._library then self._library:SetVisible(true) end
    self.Visible = true
    return true
end

function UI:SetBackend(name)
    if not table.find({"Standard", "Drop", "ImGui"}, name) then return false end
    self.Backend = name
    self:_scheduleRebuild()
    return true
end

function UI:GetBackend()
    return self.Backend
end

function UI:SetSearchQuery(query)
    self.SearchQuery = tostring(query or ""):sub(1, 120)
    self:_scheduleRebuild()
end

function UI:_refreshDynamicOptions(force)
    for _, spec in ipairs(self._specs) do
        if spec.Kind == "Dropdown" and (force or type(spec.Options) == "function") then
            local options = self:_options(spec)
            local signature = table.concat(options, "\0")
            if signature ~= spec._optionSignature then
                spec._optionSignature = signature
                local control = self._controls[spec.Key]
                if control then
                    self._syncing = true
                    local ok, err = pcall(function() control:SetValues(options) end)
                    self._syncing = false
                    if not ok then self:_error(spec.Key, err) end
                end
            end
        end
    end
end

function UI:SetTheme(name)
    self.ThemeName = name
    self.Theme = self._core and self._core:GetTheme(name) or DEFAULT_THEME
    self:_applyTheme()
    if self.ESP and self.Theme.EspPalette then self.ESP.Settings.Palette = self.Theme.EspPalette end
    return self.Theme
end

function UI:SetESP(esp)
    self.ESP = esp
    return self
end

function UI:Notify(title, message, duration)
    local text = tostring(title) .. " | " .. tostring(message)
    table.insert(self._notifications, {Text = text, Time = os.clock()})
    if #self._notifications > 50 then table.remove(self._notifications, 1) end
    if self._library then
        self._library:Notify(text, duration or 4)
    else
        print("[Dawnlight] " .. text)
    end
end

function UI:SetWatermarkVisible(value)
    self.WatermarkVisible = value == true
    if self._library then self._library:SetWatermarkVisibility(self.WatermarkVisible) end
end

function UI:SetShowBinds(value)
    self.ShowBinds = value == true
    if self._library then self._library.KeybindFrame.Visible = self.ShowBinds end
end

function UI:SetMotionEnabled(value)
    self.MotionEnabled = value == true
    if self._library then self._library.ReduceMotion = not self.MotionEnabled end
end

function UI:SetSplashEnabled(value)
    self.SplashEnabled = value == true
    if self.SplashEnabled then self:Notify("DAWNLIGHT BETA", "A light in the darkness", 3) end
end

function UI:SetBackgroundFX(mode)
    -- No full-screen effect is started implicitly.
    self.BackgroundFX = mode or "None"
    if mode ~= "None" then self:Notify("Background FX", "Legacy full-screen effects are retired.") end
end

function UI:SetPreviewVisible(value)
    self.PreviewVisible = value == true
    self:_updatePanels()
end

function UI:SetPlayerListVisible(value)
    self.PlayerListVisible = value == true
    self:_updatePanels()
end

function UI:SetServerInfoVisible(value)
    self.ServerInfoVisible = value == true
    self:_updatePanels()
end

function UI:_panel(name, text, visible, index)
    if not self._library then return end
    self._panels = self._panels or {}
    local panel = self._panels[name]
    if not panel and visible then
        panel = Instance.new("TextLabel")
        panel.Name = name
        panel.Size = UDim2.fromOffset(260, 180)
        panel.Position = UDim2.new(1, -276, 0, 32 + index * 190)
        panel.BackgroundColor3 = self.Theme.Panel
        panel.BorderColor3 = self.Theme.Accent
        panel.TextColor3 = self.Theme.Text
        panel.Font = Enum.Font.Code
        panel.TextSize = 13
        panel.TextXAlignment = Enum.TextXAlignment.Left
        panel.TextYAlignment = Enum.TextYAlignment.Top
        panel.TextWrapped = true
        panel.Parent = self._library.ScreenGui
        self._panels[name] = panel
    end
    if panel then
        panel.Visible = visible
        panel.Text = text
        panel.BackgroundColor3 = self.Theme.Panel
        panel.BorderColor3 = self.Theme.Accent
        panel.TextColor3 = self.Theme.Text
    end
end

function UI:_updatePanels()
    if not self._library or not self._core then return end
    local rows = {"PLAYERS"}
    if self.PlayerListVisible then
        for i, player in ipairs(self._core:PlayerListData()) do
            if i > 9 then break end
            table.insert(rows, string.format("%s | %d HP", player.DisplayName, player.Health))
        end
    end
    self:_panel("Players", table.concat(rows, "\n"), self.PlayerListVisible, 0)
    local server = "SERVER"
    if self.ServerInfoVisible then
        server = server .. "\nPlace: " .. tostring(game.PlaceId)
            .. "\nPlayers: " .. #Players:GetPlayers() .. "\nJob: " .. tostring(game.JobId)
    end
    self:_panel("Server", server, self.ServerInfoVisible, 1)
    local preview = "ESP SETTINGS"
    if self.ESP then
        local s = self.ESP.Settings
        preview = preview .. "\nEnabled: " .. tostring(s.Enabled)
            .. "\nBox: " .. tostring(s.BoxStyle) .. "\nTracer: " .. tostring(s.TracerStyle)
            .. "\nThis panel shows settings, not a render test."
    end
    self:_panel("ESPSettings", preview, self.PreviewVisible, 2)
end

function UI:SaveConfig(name)
    if not self._core then return false, "Core unavailable" end
    local ok, err = self._core:ConfigSave(name, self:CollectValues())
    self:Notify("Config", ok and ("Saved " .. name) or tostring(err))
    return ok, err
end

function UI:LoadConfig(name)
    if not self._core then return false, "Core unavailable" end
    local data, err = self._core:ConfigLoad(name)
    if not data then return false, err end
    local failures = {}
    -- Apply parameters before feature switches, in deterministic registration order.
    for pass = 1, 2 do
        for _, spec in ipairs(self._specs) do
            if spec.Key and data[spec.Key] ~= nil
                and ((pass == 2) == (spec.Kind == "Toggle")) then
                local ok, reason = self:Set(spec.Key, data[spec.Key])
                if not ok then table.insert(failures, spec.Key .. ": " .. tostring(reason)) end
            end
        end
    end
    self:_scheduleRebuild()
    self:Notify("Config", #failures == 0 and ("Loaded " .. name) or table.concat(failures, "\n"), 8)
    return #failures == 0, failures
end

function UI:Webhook(url, title, message)
    if self._core then return self._core:Webhook(url, title, message, self.Theme.Accent) end
    return false
end

function UI:AddConfigControls(section)
    section:AddInput("Config.Name", "Config name", "default")
    section:AddButton("Save config", function() self:SaveConfig(self:Get("Config.Name")) end)
    section:AddButton("Load config", function() self:LoadConfig(self:Get("Config.Name")) end)
    section:AddButton("List configs", function()
        self:Notify("Configs", table.concat(self._core:ConfigList(), ", "))
    end)
    section:AddButton("Rebuild UI", function() self:_scheduleRebuild() end)
    section:AddButton("Print UI diagnostics", function()
        local d = self:GetDiagnostics()
        print(d.Renderer, d.Visible, d.Controls, d.GuiParent)
        for _, entry in ipairs(d.Errors) do warn(entry.Message) end
    end)
end

function UI:_installWindowTools()
    local holder = self.Window.Holder
    -- Normalize a centered anchor once so subsequent resizing uses top-left coordinates.
    local position = holder.AbsolutePosition
    holder.AnchorPoint = Vector2.new(0, 0)
    holder.Position = UDim2.fromOffset(position.X, position.Y)
    local grip = Instance.new("TextButton")
    grip.Name = "Resize"
    grip.Text = "//"
    grip.TextSize = 16
    grip.Font = Enum.Font.Code
    grip.TextColor3 = self.Theme.Accent
    grip.BackgroundTransparency = 1
    grip.Size = UDim2.fromOffset(24, 24)
    grip.Position = UDim2.new(1, -24, 1, -24)
    grip.ZIndex = 40
    grip.Parent = holder
    local close = Instance.new("TextButton")
    close.Name = "Minimize"
    close.Text = "_"
    close.TextSize = 18
    close.Font = Enum.Font.Code
    close.TextColor3 = self.Theme.Text
    close.BackgroundTransparency = 1
    close.Size = UDim2.fromOffset(30, 24)
    close.Position = UDim2.new(1, -34, 0, 1)
    close.ZIndex = 40
    close.Parent = holder
    local resizing = false
    self._resizeConnections = {
        grip.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 then resizing = true end
        end),
        UIS.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 then resizing = false end
        end),
        UIS.InputChanged:Connect(function(input)
            if not resizing or not self.Visible then return end
            if input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
            local mouse = UIS:GetMouseLocation()
            local camera = workspace.CurrentCamera
            if not camera then return end
            local viewport = camera.ViewportSize
            local origin = holder.AbsolutePosition
            local width = math.clamp(mouse.X - origin.X, math.min(480, viewport.X), viewport.X)
            local height = math.clamp(mouse.Y - origin.Y, math.min(320, viewport.Y), viewport.Y)
            holder.Size = UDim2.fromOffset(width, height)
        end),
        close.Activated:Connect(function() self:Hide() end),
    }
end

function UI:ResetWindow()
    self._windowPosition = nil
    self._windowSize = nil
    if self.Window and self.Window.Holder then
        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
        local width = math.min(800, viewport.X - 24)
        local height = math.min(650, viewport.Y - 48)
        self.Window.Holder.Size = UDim2.fromOffset(width, height)
        self.Window.Holder.Position = UDim2.fromOffset((viewport.X - width) / 2, (viewport.Y - height) / 2)
    end
end

function UI:FindControls(query)
    local results = {}
    query = tostring(query or ""):lower()
    for _, spec in ipairs(self._specs) do
        local hay = (spec.Tab .. "/" .. spec.Section .. "/" .. spec.Label .. "/" .. (spec.Key or "")):lower()
        if hay:find(query, 1, true) then table.insert(results, spec) end
    end
    return results
end

function UI:ResetControl(key)
    local spec = self._specByKey[key]
    if not spec then return false, "Unknown control" end
    return self:Set(key, spec.Default)
end

function UI:ExportDiagnostics()
    if not writefile then return false, "Filesystem unavailable" end
    local diagnostics = self:GetDiagnostics()
    diagnostics.Version = self._core and self._core.Version or "unknown"
    diagnostics.Controls = {}
    for _, spec in ipairs(self._specs) do
        table.insert(diagnostics.Controls, {
            Key = spec.Key,
            Kind = spec.Kind,
            Tab = spec.Tab,
            Section = spec.Section,
            Label = spec.Label,
            HasCallback = spec.Callback ~= nil,
            HasWidget = spec.Key and self._controls[spec.Key] ~= nil or false,
        })
    end
    local ok, err = pcall(function()
        local encoded = game:GetService("HttpService"):JSONEncode(diagnostics)
        if makefolder then pcall(function() makefolder("Dawnlight") end) end
        writefile("Dawnlight/ui-diagnostics.json", encoded)
    end)
    return ok, err
end

function UI:AddWorkspaceControls()
    local section = self:Tab("Dawnlight"):Section("Workspace")
    section:AddButton("Center and reset menu size", function()
        self:ResetWindow()
    end)
    section:AddButton("Clear control search", function()
        self.Values["UI.Search"] = ""
        self:SetSearchQuery("")
    end)
    section:AddButton("Export UI diagnostics", function()
        local ok, err = self:ExportDiagnostics()
        if not ok then error(err) end
        self:Notify("Diagnostics", "Saved Dawnlight/ui-diagnostics.json")
    end)
    section:AddButton("Show recent errors", function()
        if #self._errors == 0 then
            self:Notify("Diagnostics", "No UI errors recorded this session")
            return
        end
        for _, item in ipairs(self._errors) do warn(item.Message) end
        self:Notify("Diagnostics", self._errors[#self._errors].Message, 10)
    end)
    section:AddInput("UI.InspectQuery", "Inspect controls matching", "")
    section:AddButton("Print matching controls", function()
        local matches = self:FindControls(self:Get("UI.InspectQuery"))
        for _, spec in ipairs(matches) do
            print(spec.Tab, spec.Section, spec.Label, spec.Key, self.Values[spec.Key])
        end
        self:Notify("Control inspector", #matches .. " matches printed")
    end)
    section:AddDropdown("UI.ResetTarget", "Control to reset", function()
        local result = {}
        for key in pairs(self._specByKey) do
            if not key:match("^UI%.") then table.insert(result, key) end
        end
        table.sort(result)
        return result
    end)
    section:AddButton("Reset selected control", function()
        local ok, err = self:ResetControl(self:Get("UI.ResetTarget"))
        if not ok then error(err) end
    end)
    section:AddText("Insert toggles visibility. Input fields commit on Enter or focus loss.")
    section:AddText("Standard uses Linoria. Drop uses roomier tab spacing. ImGui is REAL's native recovery renderer.")
end

function UI:Destroy()
    if self._destroyed then return end
    self._destroyed = true
    for _, connection in ipairs(self._connections) do connection:Disconnect() end
    self._connections = {}
    self:_disposeRenderer()
    self.Visible = false
    self.Built = false
end

return UI
