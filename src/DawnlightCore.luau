--[[
================================================================================
  DAWNLIGHT CORE
  --------------------------------------------------------------------------------
  Shared services for every Dawnlight module: themes, feature registry,
  config persistence (REAL filesystem + JSON), Discord webhooks, Anti-AFK,
  server hop / server info, and player data snapshots for the UI layer.

  Everything here is defensive: REAL globals (writefile, json, request,
  queue_on_teleport...) are probed with pcall/type checks so the lib also
  loads on plain executors, degrading to no-ops instead of erroring.
================================================================================
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local LocalPlayer = Players.LocalPlayer

local Core = {
    Name = "Dawnlight",
    Version = "0.6.0-beta",
    _features = {},
    _featureCount = 0
}

--[[ Themes --------------------------------------------------------------------
  Accent/Accent2 drive the Drawing signature layer (watermark, notifications,
  previews). Panel/Text are reference values for hosts that render their own
  chrome. EspPalette names the matching DawnlightESP palette. ]]
Core.Themes = {
    Halflight = { Accent = Color3.fromRGB(255, 152, 113), Accent2 = Color3.fromRGB(190, 140, 255), Panel = Color3.fromRGB(27, 26, 37), Text = Color3.fromRGB(244, 238, 241), EspPalette = "Dawn" },
    Fjord = { Accent = Color3.fromRGB(120, 231, 217), Accent2 = Color3.fromRGB(130, 160, 255), Panel = Color3.fromRGB(21, 31, 42), Text = Color3.fromRGB(230, 246, 252), EspPalette = "Lunar" },
    Bloom = { Accent = Color3.fromRGB(242, 142, 195), Accent2 = Color3.fromRGB(255, 201, 134), Panel = Color3.fromRGB(36, 24, 37), Text = Color3.fromRGB(252, 239, 249), EspPalette = "Candy" },
    Dawn = { Accent = Color3.fromRGB(255, 140, 66), Accent2 = Color3.fromRGB(255, 94, 126), Panel = Color3.fromRGB(14, 13, 20), Text = Color3.fromRGB(240, 238, 245), EspPalette = "Dawn" },
    Aurora = { Accent = Color3.fromRGB(0, 255, 170), Accent2 = Color3.fromRGB(122, 92, 255), Panel = Color3.fromRGB(10, 16, 18), Text = Color3.fromRGB(235, 250, 245), EspPalette = "Aurora" },
    Solar = { Accent = Color3.fromRGB(255, 209, 102), Accent2 = Color3.fromRGB(255, 94, 58), Panel = Color3.fromRGB(20, 16, 10), Text = Color3.fromRGB(252, 245, 230), EspPalette = "Solar" },
    Lunar = { Accent = Color3.fromRGB(158, 201, 255), Accent2 = Color3.fromRGB(106, 141, 255), Panel = Color3.fromRGB(11, 13, 20), Text = Color3.fromRGB(233, 240, 252), EspPalette = "Lunar" },
    Ember = { Accent = Color3.fromRGB(255, 107, 53), Accent2 = Color3.fromRGB(230, 57, 70), Panel = Color3.fromRGB(18, 10, 12), Text = Color3.fromRGB(252, 238, 233), EspPalette = "Ember" },
    Toxic = { Accent = Color3.fromRGB(140, 255, 120), Accent2 = Color3.fromRGB(0, 203, 169), Panel = Color3.fromRGB(9, 16, 12), Text = Color3.fromRGB(236, 252, 240), EspPalette = "Toxic" },
    Candy = { Accent = Color3.fromRGB(255, 143, 171), Accent2 = Color3.fromRGB(163, 196, 255), Panel = Color3.fromRGB(18, 12, 20), Text = Color3.fromRGB(252, 240, 248), EspPalette = "Candy" },
    Mono = { Accent = Color3.fromRGB(255, 255, 255), Accent2 = Color3.fromRGB(150, 150, 150), Panel = Color3.fromRGB(12, 12, 12), Text = Color3.fromRGB(240, 240, 240), EspPalette = "Mono" },
    Galaxy = { Accent = Color3.fromRGB(200, 90, 255), Accent2 = Color3.fromRGB(88, 60, 220), Panel = Color3.fromRGB(10, 8, 24), Text = Color3.fromRGB(240, 232, 255), EspPalette = "Galaxy" },
    Wireframe = { Accent = Color3.fromRGB(0, 255, 255), Accent2 = Color3.fromRGB(0, 180, 255), Panel = Color3.fromRGB(6, 14, 18), Text = Color3.fromRGB(230, 252, 255), EspPalette = "Wireframe" }
}

function Core:GetTheme(name)
    return self.Themes[name or "Dawn"] or self.Themes.Dawn
end

function Core:ThemeNames()
    local names = {}
    for name in pairs(self.Themes) do table.insert(names, name) end
    table.sort(names)
    return names
end

--[[ Feature registry ----------------------------------------------------------
  Every user-facing control/feature registers itself exactly once. The hub
  reports this count honestly at load ("Dawnlight: N features loaded") and
  FEATURES.md tracks shipped vs roadmap toward the 777 target. ]]
function Core:RegisterFeature(name, source)
    if self._features[name] then return self._featureCount end
    self._features[name] = source or "?"
    self._featureCount = self._featureCount + 1
    return self._featureCount
end

function Core:FeatureCount()
    return self._featureCount
end

function Core:FeatureReport()
    local bySource = {}
    for _, source in pairs(self._features) do
        bySource[source] = (bySource[source] or 0) + 1
    end
    local lines = { string.format("Dawnlight feature registry: %d registered", self._featureCount) }
    for source, n in pairs(bySource) do
        table.insert(lines, string.format("  %-18s %d", source, n))
    end
    return table.concat(lines, "\n")
end

--[[ Config persistence --------------------------------------------------------
  Stored under Dawnlight/Configs/<name>.json in the executor workspace.
  Color3 values are tagged on encode and restored on decode. ]]
Core.ConfigFolder = "Dawnlight/Configs"

local function serializeValue(v)
    if typeof(v) == "Color3" then
        return { __dawnColor = true, r = v.R, g = v.G, b = v.B }
    elseif typeof(v) == "EnumItem" then
        return { __dawnEnum = tostring(v) }
    elseif type(v) == "table" then
        local out = {}
        for k, val in pairs(v) do out[k] = serializeValue(val) end
        return out
    end
    return v
end

local function deserializeValue(v)
    if type(v) == "table" then
        if v.__dawnEnum then
            local category, name = tostring(v.__dawnEnum):match("^Enum%.(%w+)%.(%w+)$")
            if category ~= "KeyCode" and category ~= "UserInputType" then return nil end
            local ok, result = pcall(function() return Enum[category][name] end)
            return ok and result or nil
        end
        if v.__dawnColor then
            return Color3.new(v.r or 1, v.g or 1, v.b or 1)
        end
        local out = {}
        for k, val in pairs(v) do out[k] = deserializeValue(val) end
        return out
    end
    return v
end

local function jsonEncode(data)
    if json and json.encode then
        local ok, enc = pcall(function() return json.encode(data) end)
        if ok and enc then return enc end
    end
    local HttpService = game:GetService("HttpService")
    return HttpService:JSONEncode(data)
end

local function jsonDecode(str)
    if json and json.decode then
        local ok, dec = pcall(function() return json.decode(str) end)
        if ok and dec ~= nil then return dec end
    end
    local HttpService = game:GetService("HttpService")
    return HttpService:JSONDecode(str)
end

local function validConfigName(name)
    return type(name) == "string" and #name > 0 and #name <= 64
        and name:match("^[%w_%-]+$") ~= nil
end

function Core:EncodeStyle(values)
    return jsonEncode({DawnlightStyle = 1, Values = serializeValue(values)})
end

function Core:DecodeStyle(text)
    if type(text) ~= "string" or #text > 32768 then error("Invalid style size") end
    local payload = jsonDecode(text)
    if type(payload) ~= "table" or payload.DawnlightStyle ~= 1 or type(payload.Values) ~= "table" then
        error("Expected a Dawnlight style")
    end
    local data = {}
    for k, v in pairs(payload.Values) do
        if type(v) == "table" then
            if not v.__dawnColor then error("Unsupported style value") end
            for _, channel in ipairs({"r", "g", "b"}) do
                local c = v[channel]
                if type(c) ~= "number" or c ~= c or c < 0 or c > 1 then error("Invalid color") end
            end
            data[k] = Color3.new(v.r, v.g, v.b)
        else
            data[k] = v
        end
    end
    return data
end

function Core:ConfigSave(name, data)
    if not validConfigName(name) then return false, "Use letters, digits, _ or - for config names" end
    if not (writefile and isfile) then return false, "filesystem unavailable" end
    pcall(function() if makefolder then makefolder(self.ConfigFolder) end end)
    local payload = { DawnlightConfig = 1, Name = name, SavedAt = os.date("%Y-%m-%d %H:%M:%S"), Values = serializeValue(data) }
    local encodedOk, encoded = pcall(function() return jsonEncode(payload) end)
    if not encodedOk or not encoded then return false, "encode failed" end
    local filePath = self.ConfigFolder .. "/" .. name .. ".json"
    local ok = pcall(function() return writefile(filePath, encoded) end)
    return ok
end

function Core:ConfigLoad(name)
    if not validConfigName(name) then return nil, "invalid config name" end
    if not (readfile and isfile) then return nil, "filesystem unavailable" end
    local path = self.ConfigFolder .. "/" .. name .. ".json"
    local exists = false
    pcall(function() exists = isfile(path) end)
    if not exists then return nil, "config not found" end
    local ok, raw = pcall(function() return readfile(path) end)
    if not ok or not raw then return nil, "read failed" end
    local okDec, decoded = pcall(function() return jsonDecode(raw) end)
    if not okDec or type(decoded) ~= "table" or type(decoded.Values) ~= "table" then
        return nil, "decode failed"
    end
    return deserializeValue(decoded.Values)
end

function Core:ConfigList()
    local names = {}
    if listfiles then
        local ok, files = pcall(function() return listfiles(self.ConfigFolder) end)
        if ok and files then
            for _, f in ipairs(files) do
                local base = tostring(f):match("([^/\\]+)%.json$")
                if base then table.insert(names, base) end
            end
        end
    end
    table.sort(names)
    return names
end

function Core:ConfigDelete(name)
    if not validConfigName(name) then return false, "invalid config name" end
    if delfile then
        local filePath = self.ConfigFolder .. "/" .. name .. ".json"
        return pcall(function() return delfile(filePath) end)
    end
    return false
end

--[[ Webhook -------------------------------------------------------------------
  Discord webhook sender. Uses REAL's request() when present, else HttpPost.
  Runs in a spawned thread because request() yields. ]]
local function colorToDecimal(c)
    if typeof(c) ~= "Color3" then return 0xFF9A3D end
    local r = math.floor(math.clamp(c.R, 0, 1) * 255)
    local g = math.floor(math.clamp(c.G, 0, 1) * 255)
    local b = math.floor(math.clamp(c.B, 0, 1) * 255)
    return r * 65536 + g * 256 + b
end

function Core:Webhook(url, title, description, color)
    if not url or url == "" then return false end
    local payload = {
        username = "Dawnlight",
        embeds = {
            {
                title = tostring(title or "Dawnlight"),
                description = tostring(description or ""),
                color = colorToDecimal(color),
                timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ")
            }
        }
    }
    task.spawn(function()
        local body = nil
        local okEnc, enc = pcall(function() return jsonEncode(payload) end)
        if okEnc then body = enc end
        if body and request then
            pcall(function()
                return request({
                    Url = url,
                    Method = "POST",
                    Headers = { ["Content-Type"] = "application/json" },
                    Body = body
                })
            end)
        elseif body and HttpPost then
            pcall(function() return HttpPost(game, url, body) end)
        end
    end)
    return true
end

--[[ Anti-AFK ------------------------------------------------------------------]]
Core._antiAfkConn = nil

function Core:SetAntiAFK(enabled)
    if enabled and not self._antiAfkConn then
        local VirtualUser = game:GetService("VirtualUser")
        self._antiAfkConn = LocalPlayer.Idled:Connect(function()
            pcall(function()
                VirtualUser:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
                task.wait(1)
                VirtualUser:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
            end)
        end)
        return true
    elseif not enabled and self._antiAfkConn then
        self._antiAfkConn:Disconnect()
        self._antiAfkConn = nil
        return true
    end
    return false
end

--[[ Server info / hop ---------------------------------------------------------]]
function Core:GetServerInfo()
    local info = {
        PlaceId = game.PlaceId,
        JobId = game.JobId,
        PlayerCount = #Players:GetPlayers(),
        PlaceName = tostring(game.PlaceId)
    }
    pcall(function()
        local stats = game:GetService("Stats")
        local item = stats.Network.ServerStatsItem["Data Ping"]
        if item then info.PingMs = math.floor(item:GetValue()) end
    end)
    if getexecutorname then
        local okName, name = pcall(function() return getexecutorname() end)
        if okName then info.Executor = name end
    end
    if getexecutorversion then
        local okVer, ver = pcall(function() return getexecutorversion() end)
        if okVer then info.ExecutorVersion = ver end
    end
    if getfpscap then
        local okFps, fps = pcall(function() return getfpscap() end)
        if okFps then info.FpsCap = fps end
    end
    return info
end

function Core:ServerHop(requeueSource)
    if requeueSource and queue_on_teleport then
        pcall(function() return queue_on_teleport(requeueSource) end)
    end
    local ok = pcall(function()
        TeleportService:Teleport(game.PlaceId, LocalPlayer)
    end)
    return ok
end

--[[ Player data snapshot (feeds the UI player list) --------------------------]]
function Core:PlayerListData(compact)
    local rows = {}
    local lpChar = LocalPlayer.Character
    local lpRoot = lpChar and lpChar:FindFirstChild("HumanoidRootPart")
    for _, player in ipairs(Players:GetPlayers()) do
        local entry = {
            Name = player.Name,
            DisplayName = player.DisplayName,
            IsLocal = player == LocalPlayer,
            IsFriend = false,
            Health = 0,
            Distance = 0,
            Role = "Civilian",
            Armor = 0,
            Team = (player.Team and player.Team.Name) or "None"
        }
        if not compact then
            pcall(function() entry.IsFriend = LocalPlayer:IsFriendsWith(player.UserId) end)
            pcall(function() entry.Role = player:GetAttribute("RRRole") or "Civilian" end)
            pcall(function() entry.Armor = tonumber(player:GetAttribute("RRArmor")) or 0 end)
        end
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if hum then entry.Health = hum.Health end
        if root and lpRoot then
            entry.Distance = math.floor((root.Position - lpRoot.Position).Magnitude)
        end
        table.insert(rows, entry)
    end
    table.sort(rows, function(a, b) return a.Distance < b.Distance end)
    return rows
end

function Core:ConsolePrint(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring(select(i, ...)) end
    local msg = table.concat(parts, " ")
    if rconsoleprint then
        pcall(function() rconsoleprint(msg .. "\n") end, msg)
    else
        print(msg)
    end
end

return Core
