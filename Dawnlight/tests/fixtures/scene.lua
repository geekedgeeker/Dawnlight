-- Historical mock environment; not a renderer or a live-client test.
-- Integration harness: mock Project REAL + Roblox, execute the Dawnlight hub stack.
-- BASE is supplied by the test runner
local TIME = 0
local failures = {}
local function check(cond, label)
    if cond then print("PASS  " .. label) else print("FAIL  " .. label) table.insert(failures, label) end
end

tick = function() return TIME end
task = {
    spawn = function(fn) local co = coroutine.create(fn) coroutine.resume(co) end,
    wait = function() coroutine.yield() return true end,
    delay = function(t, fn) fn() end
}
math.clamp = function(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end

-- Vectors / Color3 / CFrame
local function V3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3mt) end
V3mt = {
    __add = function(a, b) return V3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
    __sub = function(a, b) return V3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
    __mul = function(a, b) if type(a) == "number" then return V3(a * b.X, a * b.Y, a * b.Z) end return V3(a.X * b, a.Y * b, a.Z * b) end,
    __div = function(a, b) return V3(a.X / b, a.Y / b, a.Z / b) end,
    __unm = function(a) return V3(-a.X, -a.Y, -a.Z) end,
    __index = function(t, k)
        if k == "Magnitude" then return math.sqrt(t.X ^ 2 + t.Y ^ 2 + t.Z ^ 2) end
        if k == "Unit" then local m = math.sqrt(t.X ^ 2 + t.Y ^ 2 + t.Z ^ 2) if m == 0 then return V3() end return V3(t.X / m, t.Y / m, t.Z / m) end
        if k == "Lerp" then return function(s, o, a) return V3(s.X + (o.X - s.X) * a, s.Y + (o.Y - s.Y) * a, s.Z + (o.Z - s.Z) * a) end end
        if k == "Dot" then return function(s, o) return s.X * o.X + s.Y * o.Y + s.Z * o.Z end end
    end
}
Vector3 = { new = function(x, y, z) return V3(x, y, z) end, zero = V3() }
local function V2(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2mt) end
V2mt = {
    __add = function(a, b) return V2(a.X + b.X, a.Y + b.Y) end,
    __sub = function(a, b) return V2(a.X - b.X, a.Y - b.Y) end,
    __mul = function(a, b) if type(a) == "number" then return V2(a * b.X, a * b.Y) end if type(b) == "number" then return V2(a.X * b, a.Y * b) end return V2(a.X * b.X, a.Y * b.Y) end,
    __div = function(a, b) if type(b) == "number" then return V2(a.X / b, a.Y / b) end return V2(a.X / b.X, a.Y / b.Y) end,
    __unm = function(a) return V2(-a.X, -a.Y) end,
    __index = function(t, k)
        if k == "Magnitude" then return math.sqrt(t.X ^ 2 + t.Y ^ 2) end
        if k == "Unit" then local m = math.sqrt(t.X ^ 2 + t.Y ^ 2) if m == 0 then return V2() end return V2(t.X / m, t.Y / m) end
        if k == "Lerp" then return function(s, o, a) return V2(s.X + (o.X - s.X) * a, s.Y + (o.Y - s.Y) * a) end end
        if k == "Dot" then return function(s, o) return s.X * o.X + s.Y * o.Y end end
    end
}
Vector2 = { new = function(x, y) return V2(x, y) end, zero = V2() }
local function C3(r, g, b) return setmetatable({ R = r, G = g, B = b, r = r, g = g, b = b }, C3mt) end
C3mt = { __index = { Lerp = function(s, o, a) return C3(s.R + (o.R - s.R) * a, s.G + (o.G - s.G) * a, s.B + (o.B - s.B) * a) end } }
Color3 = { fromRGB = function(r, g, b) return C3(r / 255, g / 255, b / 255) end, fromHSV = function(h, s, v) return C3(h, s, v) end, new = function(r, g, b) return C3(r, g, b) end }
local function mkCF(pos) return setmetatable({ Position = pos or V3(), RightVector = V3(1, 0, 0), UpVector = V3(0, 1, 0), LookVector = V3(0, 0, -1) }, CFmt) end
CFmt = {
    __mul = function(a, b) if b.Position then return mkCF(a.Position + b.Position) end return a.Position + b end,
    __index = { PointToWorldSpace = function(s, v) return s.Position + v end, PointToObjectSpace = function(s, v) return v - s.Position end, Lerp = function(s, o, a) return mkCF(s.Position:Lerp(o.Position, a)) end }
}
CFrame = { new = function(x, y, z)
    if type(x) == "table" and x.X ~= nil and y == nil then return mkCF(x) end
    return mkCF(V3(x, y, z))
end, identity = mkCF(V3()), lookAt = function(from, to) return mkCF(from) end, Angles = function(rx, ry, rz) return mkCF(V3()) end }
UDim2 = { fromOffset = function(x, y) return { X = { Offset = x }, Y = { Offset = y } } end }
Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end })

-- Drawing
local DrawingCount = 0
Drawing = { new = function(kind)
    DrawingCount = DrawingCount + 1
    local o = { __kind = kind, Visible = false }
    function o:Remove() self.__removed = true end
    return o
end }

-- Mock instances
local function mockInst(name, cls, pos)
    local o = { Name = name, _cls = cls, Parent = nil, Position = pos or V3(), Size = V3(4, 6, 4), _children = {}, CanCollide = true }
    o.CFrame = mkCF(o.Position)
    function o:IsA(c) return c == self._cls or (c == "BasePart" and self._cls == "Part") or (c == "PVInstance" and (self._cls == "Model" or self._cls == "Part")) end
    function o:GetPivot() return mkCF(self.Position) end
    function o:GetExtentsSize() return self.Size end
    function o:IsDescendantOf(anc) return true end
    function o:FindFirstChild(n) for _, c in ipairs(self._children) do if c.Name == n then return c end end return nil end
    function o:FindFirstChildOfClass(c) for _, ch in ipairs(self._children) do if ch:IsA(c) then return ch end end return nil end
    function o:GetChildren() return self._children end
    function o:GetDescendants()
        local out = {}
        local function walk(node) for _, ch in ipairs(node._children) do table.insert(out, ch) walk(ch) end end
        walk(self)
        return out
    end
    function o:AddChild(ch) ch.Parent = self table.insert(self._children, ch) return ch end
    return o
end

local Camera = { CFrame = mkCF(V3(0, 5, 0)), ViewportSize = V2(1920, 1080) }
function Camera:WorldToViewportPoint(pos)
    local rel = pos - self.CFrame.Position
    if rel.Z >= 0 then return V3(960 + rel.X * 20, 540 - rel.Y * 20, rel.Z), false end
    local depth = -rel.Z
    local sx, sy = 960 + rel.X / depth * 900, 540 - rel.Y / depth * 900
    return V3(sx, sy, depth), (sx >= 0 and sx <= 1920 and sy >= 0 and sy <= 1080)
end

local function mkChar(px, py, pz, hp, toolName)
    local char = mockInst("Character", "Model", V3(px, py, pz))
    local function add(n, cls, dx, dy, dz) local p = mockInst(n, cls or "Part", V3(px + dx, py + dy, pz + dz)) char:AddChild(p) return p end
    add("HumanoidRootPart", "Part", 0, 0, 0); add("Head", "Part", 0, 4.5, 0)
    add("UpperTorso", "Part", 0, 2.5, 0); add("LowerTorso", "Part", 0, 0.8, 0); add("Torso", "Part", 0, 1.5, 0)
    add("LeftUpperArm", "Part", -2.2, 2.5, 0); add("LeftLowerArm", "Part", -2.8, 1.5, 0); add("LeftHand", "Part", -3, 0.8, 0); add("Left Arm", "Part", -2.5, 2, 0)
    add("RightUpperArm", "Part", 2.2, 2.5, 0); add("RightLowerArm", "Part", 2.8, 1.5, 0); add("RightHand", "Part", 3, 0.8, 0); add("Right Arm", "Part", 2.5, 2, 0)
    add("LeftUpperLeg", "Part", -1, -1, 0); add("LeftLowerLeg", "Part", -1, -2.5, 0); add("LeftFoot", "Part", -1, -3.5, 0); add("Left Leg", "Part", -1, -2, 0)
    add("RightUpperLeg", "Part", 1, -1, 0); add("RightLowerLeg", "Part", 1, -2.5, 0); add("RightFoot", "Part", 1, -3.5, 0); add("Right Leg", "Part", 1, -2, 0)
    local hum = mockInst("Humanoid", "Humanoid", V3())
    hum.Health, hum.MaxHealth, hum.WalkSpeed, hum.JumpPower, hum.PlatformStand = hp, 100, 16, 50, false
    char:AddChild(hum)
    if toolName then
        local tool = mockInst(toolName, "Tool", V3())
        function tool:IsA(c) return c == "Tool" end
        char:AddChild(tool)
    end
    char._hum = hum
    return char
end

local TeamA, TeamB = { Name = "Crews" }, { Name = "Rivals" }
local function mkPlayer(name, display, team, x, y, z, hp, tool)
    local p = { Name = name, DisplayName = display, Team = team, UserId = 1000 + #name, Character = mkChar(x, y, z, hp, tool) }
    return p
end
local LocalPlayer = mkPlayer("Me", "Me", TeamA, 0, 0, -2, 100, " crowbar")
local backpackTool = mockInst("Lockpick", "Tool", V3())
function backpackTool:IsA(c) return c == "Tool" end
local Backpack = { GetChildren = function(self) return { backpackTool } end }
function LocalPlayer:FindFirstChild(n) if n == "Backpack" then return Backpack end return nil end
local IdledCb = nil
LocalPlayer.Idled = { Connect = function(self, fn) IdledCb = fn return { Disconnect = function() IdledCb = nil end } end }
function LocalPlayer:IsFriendsWith() return false end
local PlayersList = {
    LocalPlayer,
    mkPlayer("EnemyOne", "Enemy One", TeamB, 3, 0, -25, 80, "Knife"),
    mkPlayer("EnemyTwo", "Enemy Two", TeamB, -6, 1, -18, 15),
    mkPlayer("AllyOne", "Ally One", TeamA, 2, 0, -30, 100)
}
local Players = { LocalPlayer = LocalPlayer }
function Players:GetPlayers() return PlayersList end
function Players:IsFriendsWith(id) return false end
Players.PlayerAdded = { Connect = function() return { Disconnect = function() end } end }
Players.PlayerRemoving = { Connect = function() return { Disconnect = function() end } end }

local function mkSignal()
    local sig = { _list = {} }
    function sig:Connect(fn) local c = { Fn = fn, Active = true } function c:Disconnect() self.Active = false end table.insert(self._list, c) return c end
    return sig
end
local RunService = { RenderStepped = mkSignal(), Stepped = mkSignal() }
local UISignals = { InputBegan = mkSignal(), InputChanged = mkSignal(), InputEnded = mkSignal(), TextEntered = mkSignal(), MouseWheelForward = mkSignal(), MouseWheelBackward = mkSignal() }
local MousePos = V2(960, 540)
UserInputService = {
    InputBegan = UISignals.InputBegan, InputChanged = UISignals.InputChanged, InputEnded = UISignals.InputEnded,
    TextEntered = UISignals.TextEntered, MouseWheelForward = UISignals.MouseWheelForward, MouseWheelBackward = UISignals.MouseWheelBackward,
    IsKeyDown = function(self, k) return false end,
    IsMouseButtonPressed = function(self, k) return false end,
    GetMouseLocation = function(self) return MousePos end
}
local function fireSignal(sig, input)
    for _, c in ipairs(sig._list) do if c.Active then c.Fn(input) end end
end
local teleportFlag, rejoinFlag = false, false
local TeleportService = { Teleport = function(self, ...) teleportFlag = true end, TeleportToPlaceInstance = function(self, ...) rejoinFlag = true end }
local MarketplaceService = { GetProductInfo = function(self, id) return { Name = "ROB RUSH" } end }
local Stats = { Network = { ServerStatsItem = { ["Data Ping"] = { GetValue = function() return 42 end } } } }
local Lighting = mockInst("Lighting", "Lighting", V3())
local VirtualUser = { Down = 0, Up = 0 }
function VirtualUser:Button2Down() self.Down = self.Down + 1 end
function VirtualUser:Button2Up() self.Up = self.Up + 1 end
local HttpService = { JSONEncode = function(self, t) return "META" end, JSONDecode = function(self, s) return {} end }
local Services = { Players = Players, RunService = RunService, UserInputService = UserInputService, TeleportService = TeleportService, MarketplaceService = MarketplaceService, Stats = Stats, Lighting = Lighting, VirtualUser = VirtualUser, HttpService = HttpService }

-- Workspace loot scene
workspace = mockInst("Workspace", "Workspace", V3())
workspace.CurrentCamera = Camera
local promptFires = 0
fireproximityprompt = function(prompt) promptFires = promptFires + 1 end
local function lootModel(name, x, y, z, withPrompt)
    local m = mockInst(name, "Model", V3(x, y, z))
    local part = mockInst(name .. "Part", "Part", V3(x, y, z))
    m:AddChild(part)
    if withPrompt then
        local pr = mockInst("ProximityPrompt", "ProximityPrompt", V3(x, y + 2, z))
        pr.Enabled = true
        pr.Parent = part
        table.insert(part._children, pr)
    end
    workspace:AddChild(m)
    return m
end
lootModel("JewelryCase1", -4, 0, -6, true)
lootModel("LockedSafe", 8, 0, -20, true)
lootModel("PawnStore", -20, 0, -30, false)
lootModel("LootyTrailer", 0, 0, 15, false)
local policeCar = mockInst("PoliceCar", "Model", V3(15, 0, -35))
policeCar:AddChild(mockInst("VehicleSeat", "VehicleSeat", V3(15, 1, -35)))
workspace:AddChild(policeCar)

-- Instances / filesystem / json / request / imgui (REAL globals)
Instance = { new = function(class)
    local o = { ClassName = class, Parent = nil }
    if class == "Highlight" then o.FillColor, o.OutlineColor, o.FillTransparency, o.OutlineTransparency, o.DepthMode, o.Enabled = Color3.new(1, 0, 0), Color3.new(1, 1, 1), 0.5, 0, "AlwaysOnTop", false end
    if class == "BodyVelocity" then o.MaxForce, o.Velocity = V3(), V3() end
    if class == "BodyGyro" then o.MaxTorque, o.CFrame, o.PD = V3(), CFrame.identity, false end
    if class == "Animation" then o.AnimationId = "" end
    if class == "Sky" then o.SkyboxBk, o.SkyboxFt, o.SkyboxLf, o.SkyboxRt, o.SkyboxTp, o.SkyboxDn = "", "", "", "", "", "" end
    function o:Destroy() self.__destroyed = true end
    return o
end }
RaycastParams = { new = function() return { FilterDescendantsInstances = {}, IgnoreWater = false } end }
function workspace:Raycast(origin, dir, params) return nil end

game = {
    PlaceId = 134478737307892,
    JobId = "job-12345678-abcd",
    GetService = function(self, n) return Services[n] end,
    HttpGet = function(self, u) return "" end
}

local FS = {}
local JSONStore = {}
local jsonCounter = 0
json = {
    encode = function(data) jsonCounter = jsonCounter + 1 local key = "JSON#" .. jsonCounter JSONStore[key] = data return key end,
    decode = function(str) return JSONStore[str] end
}
writefile = function(path, content) FS[path] = content return true end
readfile = function(path) return FS[path] end
isfile = function(path) return FS[path] ~= nil end
makefolder = function(path) return true end
delfile = function(path) FS[path] = nil return true end
listfiles = function(folder)
    local out = {}
    for path in pairs(FS) do
        if path:sub(1, #folder + 1) == folder .. "/" then table.insert(out, path) end
    end
    return out
end
local realLoadfile = loadfile
loadfile = function(path)
    if FS[path] then return load(FS[path]) end
    if path:sub(1, 10) == "Dawnlight/" then return realLoadfile(BASE .. "/" .. path:sub(11)) end
    return realLoadfile(path)
end
local requests = {}
request = function(opts) table.insert(requests, opts) return { Success = true, StatusCode = 204 } end
local queuedSource = nil
queue_on_teleport = function(src) queuedSource = src end
getexecutorname = function() return "REAL(mock)" end
getexecutorversion = function() return "9.9.9" end
getfpscap = function() return 240 end
rconsoleprint = function(s) end

local ImGuiWindows = {}
imgui = { create = function(title)
    local w = { Title = title, Elements = {}, Destroyed = false }
    local function add(kind, label, ...)
        local e = { Kind = kind, Label = label, Window = w, Cb = select(1, ...) }
        if kind == "ColorPicker" then e.Cb = select(5, ...) end
        table.insert(w.Elements, e)
        return w
    end
    function w:Button(label, cb) return add("Button", label, cb) end
    function w:Checkbox(label, checked, cb) return add("Checkbox", label, cb) end
    function w:SliderFloat(label, v, mn, mx, cb) return add("SliderFloat", label, cb) end
    function w:SliderInt(label, v, mn, mx, cb) return add("SliderInt", label, cb) end
    function w:ColorPicker(label, r, g, b, a, cb) return add("ColorPicker", label, r, g, b, a, cb) end
    function w:InputText(label, text, cb) return add("Input", label, cb) end
    function w:Text(text) return add("Text", text) end
    function w:Separator() return add("Separator", "") end
    function w:SameLine() return w end
    function w:CollapsingHeader(label, contentFn) add("CollapsingHeader", label) contentFn(self) return self end
    function w:destroy() self.Destroyed = true end
    table.insert(ImGuiWindows, w)
    return w
end }

local function liveWindow()
    for i = #ImGuiWindows, 1, -1 do if not ImGuiWindows[i].Destroyed then return ImGuiWindows[i] end end
    return nil
end
local function findElem(kind, labelSub)
    local w = liveWindow()
    if not w then return nil end
    for _, e in ipairs(w.Elements) do
        if e.Kind == kind and tostring(e.Label):find(labelSub, 1, true) then return e end
    end
    return nil
end
local function fire(kind, labelSub, ...)
    local e = findElem(kind, labelSub)
    assert(e and e.Cb, "missing element " .. kind .. " / " .. labelSub)
    e.Cb(...)
end
local function stepFrames(n)
    for _ = 1, n do
        TIME = TIME + 0.02
        local cbs = {}
        for _, c in ipairs(RunService.RenderStepped._list) do if c.Active then table.insert(cbs, c.Fn) end end
        for _, fn in ipairs(cbs) do fn() end
        for _, c in ipairs(RunService.Stepped._list) do if c.Active then c.Fn() end end
    end
end

