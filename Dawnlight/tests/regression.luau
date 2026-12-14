-- Strict, bounded controller tests. GUI rendering is deliberately not mocked as proof.
local count = 0
local function check(condition, message)
    assert(condition, message)
    count = count + 1
    print("PASS", message)
end
local function signal()
    local connections = {}
    return {
        Connect = function(_, fn)
            local connection = {Connected = true, Fn = fn}
            function connection:Disconnect() self.Connected = false end
            table.insert(connections, connection)
            return connection
        end,
        Fire = function(_, ...)
            for _, connection in ipairs(connections) do
                if connection.Connected then connection.Fn(...) end
            end
        end,
        Count = function()
            local total = 0
            for _, connection in ipairs(connections) do
                if connection.Connected then total = total + 1 end
            end
            return total
        end,
    }
end
local function strict(values, name)
    return setmetatable(values, {__index = function(_, key)
        error(name .. " unsupported member: " .. tostring(key))
    end})
end
local function enumType(name, names)
    local values = {}
    for _, item in ipairs(names) do
        values[item] = setmetatable({_type = "EnumItem", Name = item}, {
            __tostring = function() return "Enum." .. name .. "." .. item end,
        })
    end
    return strict(values, name)
end
local Enum = {
    KeyCode = enumType("KeyCode", {"Insert", "Unknown", "Escape", "F", "G"}),
    UserInputType = enumType("UserInputType", {"Keyboard", "MouseButton1", "MouseButton2", "MouseMovement"}),
    AssetFetchStatus = enumType("AssetFetchStatus", {"Success", "Failure"}),
}
local function typeof(value)
    return type(value) == "table" and rawget(value, "_type") or type(value)
end
local Color3 = {}
function Color3.new(r, g, b)
    local color = {_type = "Color3", R = r, G = g, B = b}
    function color:Lerp(other, alpha)
        return Color3.new(self.R + (other.R - self.R) * alpha,
            self.G + (other.G - self.G) * alpha, self.B + (other.B - self.B) * alpha)
    end
    return color
end
function Color3.fromRGB(r, g, b) return Color3.new(r / 255, g / 255, b / 255) end
local Vector2 = {new = function(x, y) return {X = x, Y = y} end}
local UDim2 = {fromOffset = function(x, y) return {X = x, Y = y} end}
local pending = {}
local task = {
    defer = function(fn) table.insert(pending, fn) end,
    spawn = function(fn) table.insert(pending, fn) end,
    wait = function() end,
}
local function flush()
    local iterations = 0
    while #pending > 0 do
        iterations = iterations + 1
        assert(iterations < 100, "unbounded scheduler")
        table.remove(pending, 1)()
    end
end
local warnings = {}
local function warn(...) table.insert(warnings, table.concat({...}, " ")) end
local focused = false
local UIS = strict({
    InputBegan = signal(),
    GetFocusedTextBox = function() return focused and {} or nil end,
}, "UserInputService")
local RunService = strict({Heartbeat = signal()}, "RunService")
local fetchFailure = false
local services = {
    UserInputService = UIS,
    RunService = RunService,
    Players = {LocalPlayer = {}},
    TeleportService = {},
    ContentProvider = {PreloadAsync = function(_, ids, callback)
        for _, id in ipairs(ids) do
            callback(id, fetchFailure and Enum.AssetFetchStatus.Failure or Enum.AssetFetchStatus.Success)
        end
    end},
}
local game = {GetService = function(_, name) return assert(services[name], name) end}
local workspace = {CurrentCamera = {ViewportSize = Vector2.new(1280, 720)}}
local files = {}
local jsonValue
local json = {
    encode = function(value) jsonValue = value return "encoded" end,
    decode = function() return jsonValue end,
}
local writefile = function(path, value) files[path] = value end
local readfile = function(path) return assert(files[path]) end
local isfile = function(path) return files[path] ~= nil end
local makefolder = function() end
local listfiles = function() return {} end
local windows = {}
local imgui = {create = function(title)
    local window = {Controls = {}, Title = title}
    function window:Text(text) assert(type(text) == "string") end
    function window:CollapsingHeader(_, callback) callback(self) end
    function window:Checkbox(label, value, callback)
        assert(type(value) == "boolean")
        self.Controls[label] = callback
    end
    function window:SliderFloat(label, value, min, max, callback)
        assert(type(value) == "number" and min < max)
        self.Controls[label] = callback
    end
    window.SliderInt = window.SliderFloat
    function window:InputText(label, value, callback)
        assert(type(value) == "string")
        self.Controls[label] = callback
    end
    function window:ColorPicker(label, r, g, b, a, callback)
        assert(type(r) == "number" and a == 1)
        self.Controls[label] = callback
    end
    function window:Button(label, callback) self.Controls[label] = callback end
    function window:destroy() self.Destroyed = true end
    table.insert(windows, window)
    return window
end}

-- MODULE:Core
-- MODULE:UI
-- MODULE:Assets
-- MODULE:Plugins
-- MODULE:Catalog
-- MODULE:ESPControls

local ui = UI.new({Core = Core, Backend = "ImGui"})
local section = ui:Tab("Test"):Section("Controls")
local callbacks = 0
section:AddToggle("enabled", "Enabled", false, function() callbacks = callbacks + 1 end)
section:AddSlider("amount", "Amount", 0, 10, 2)
section:AddSliderInt("integer", "Integer", 0, 10, 2)
section:AddInput("text", "Text", "hello")
section:AddColorpicker("color", "Color", Color3.new(0.1, 0.2, 0.3))
section:AddBind("bind", "Bind", Enum.KeyCode.F)
local choices = {"A", "B"}
section:AddDropdown("choice", "Choice", function() return choices end, "A")
section:AddToggle("broken", "Broken callback", false, function() error("intentional failure") end)
check(callbacks == 0, "registration has no side effects")
check(ui:Build() and ui.Visible, "native build completes")
check(callbacks == 0, "building does not enable features")
ui.Window.Controls["Enabled##enabled"](true)
check(ui:Get("enabled") and callbacks == 1, "native checkbox invokes feature callback")
check(not ui:Set("enabled", "yes"), "wrong toggle type rejected")
check(ui:Get("enabled") == true, "invalid input leaves state intact")
check(ui:Set("amount", 30) and ui:Get("amount") == 10, "slider clamps bounds")
check(not ui:Set("amount", 0 / 0), "NaN rejected")
check(ui:Set("integer", 2.7) and ui:Get("integer") == 3, "integer slider rounds")
check(not ui:Set("choice", "missing"), "unknown dropdown selection rejected")
check(not ui:Set("broken", true) and ui:Get("broken") == false, "callback failure rolls value back")
check(#ui:GetDiagnostics().Errors == 1, "callback error is observable")
check(ui:Set("color", Color3.new(0.7, 0.6, 0.5)), "Color3 accepted through typeof")
check(not ui:Set("color", {R = 1}), "malformed color rejected")
check(ui:SaveConfig("regression"), "config saves")
check(jsonValue.Values.color.__dawnColor, "Color3 serialized with type tag")
check(jsonValue.Values.bind.__dawnEnum == "Enum.KeyCode.F", "keybind serialized with enum tag")
ui:Set("color", Color3.new(0, 0, 0))
check(ui:LoadConfig("regression"), "config loads registered values")
check(ui:Get("color").R == 0.7 and ui:Get("bind") == Enum.KeyCode.F, "color and keybind roundtrip")
check(not Core:ConfigSave("../escape", {}), "config path traversal rejected")
flush()
UIS.InputBegan:Fire({KeyCode = Enum.KeyCode.Insert}, false)
check(not ui.Visible, "Insert hides menu")
UIS.InputBegan:Fire({KeyCode = Enum.KeyCode.Insert}, false)
check(ui.Visible, "Insert restores menu")
focused = true
UIS.InputBegan:Fire({KeyCode = Enum.KeyCode.Insert}, false)
check(ui.Visible, "typing focus does not toggle menu")
focused = false
ui:SetSearchQuery("amount")
flush()
check(ui.Window.Controls["Amount##amount"] ~= nil and ui.Window.Controls["Enabled##enabled"] == nil,
    "search filters real materialized controls")
local connectionCount = UIS.InputBegan.Count()
ui:Destroy()
check(UIS.InputBegan.Count() == connectionCount - 1 and RunService.Heartbeat.Count() == 0,
    "destroy disconnects controller input and refresh")
check(not ui:Show(), "destroyed UI cannot reopen")

local recovery = UI.new({LoadLibrary = function() error("GUI unavailable") end})
recovery:Tab("Recovery"):Section("Main"):AddToggle("test", "Test", false)
check(recovery:Build() and recovery.Renderer == "REAL ImGui recovery", "GUI failure falls back to REAL native window")
check(#recovery:GetDiagnostics().Errors == 1, "GUI failure reason retained")
recovery:Destroy()

check(Assets:RegisterMany(Catalog) == 240, "240 real catalogue entries registered")
check(Assets:RegisterMany(Catalog) == 0, "catalogue imports are idempotent")
check(not Assets:Register({Name = "Placeholder", Id = "rbxassetid://0"}), "zero-ID placeholder rejected")
local image = Catalog[1]
check(Assets:ValidationStatus(image).State == "unverified", "file integrity is not runtime success")
check(Assets:Validate(image), "runtime success requires ContentProvider success callbacks")
fetchFailure = true
check(not Assets:Validate(image) and Assets:ValidationStatus(image).State == "failed", "failed asset loading is visible")
local passed, failed, state = Assets:ValidateAll(nil, function() return true end)
check(passed == 0 and failed == 0 and state == "cancelled", "catalogue validation cancels before loading")
local rollback = false
Plugins:Register({
    Name = "Failure",
    OnEnable = function() error("intentional plugin failure") end,
    OnDisable = function() rollback = true end,
})
local enabled = pcall(function() Plugins:SetEnabled("Failure", true) end)
check(not enabled and not Plugins:Get("Failure").Enabled and rollback, "plugin activation failure rolls back")

-- Verify every studio control writes its actual setting and that all four missing
-- primary element switches are reachable, without starting an ESP renderer.
local settings = setmetatable({}, {__index = function(_, key)
    error("Unregistered test ESP setting: " .. key)
end})
-- SETTINGS
local studio = UI.new({Backend = "ImGui"})
studio:Tab("Visuals"):Section("Style"):AddDropdown("ESP.BoxStyle", "Box style",
    {"Corner", "Full"}, "Corner", function(value) settings.BoxStyle = value end)
local mockESP = {
    Settings = settings,
    ApplyPreset = function(self)
        self.Settings.BoxStyle = "Full"
        self.Settings.BoxESP = false
        return true
    end,
}
local bindings = ESPControls(studio, mockESP)
for _, key in ipairs({"BoxESP", "TracerESP", "HealthESP", "NameESP"}) do
    check(studio:Set(bindings[key], true) and settings[key] == true, key .. " switch reaches renderer")
end
local studioCount = 0
for setting, key in pairs(bindings) do
    local spec = studio._specByKey[key]
    local value = studio:Get(key)
    if spec.Kind == "Toggle" then value = not value
    elseif spec.Kind == "SliderFloat" or spec.Kind == "SliderInt" then value = spec.Max
    elseif spec.Kind == "Dropdown" then value = spec.Options[#spec.Options]
    elseif spec.Kind == "Input" then value = "test"
    elseif spec.Kind == "ColorPicker" then value = Color3.new(0.2, 0.4, 0.6) end
    assert(studio:Set(key, value), key)
    assert(settings[setting] == studio:Get(key), setting .. " disconnected")
    studioCount = studioCount + 1
end
check(studioCount >= 80, "80+ studio controls have functional setting bindings")
check(mockESP:ApplyPreset("test") and studio:Get("ESP.BoxStyle") == "Full", "preset synchronizes existing style control")
check(studio:Get("ESP.BoxESP") == false, "preset synchronizes new element switch")
studio:Destroy()
print("REGRESSION OK", count, "assertions;", studioCount, "ESP bindings checked")
