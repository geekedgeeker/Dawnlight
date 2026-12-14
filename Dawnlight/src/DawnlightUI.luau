--[[
================================================================================
  DAWNLIGHT UI LIB  (Project REAL native: ImGui + Drawing signature layer)
  --------------------------------------------------------------------------------
  Design language — "Horizon Shards":
    * NO rounded corners anywhere. Sharp triangles, quads, blade lines.
    * A rising-sun diamond with rotating rays over a horizon bar anchors the
      top-center watermark; thin corner brackets frame the whole screen.
    * Notifications are angular shards that slide in from the right edge.
    * The ImGui hub window itself is REAL-native (rectangular by design);
      Dawnlight's identity lives in the Drawing layer around it. REAL's
      ImGui has no style API, so theming applies to the signature layer and
      to linked ESP palettes — see docs/UI-API.md.

  REAL ImGui is an append-once model: controls are declared once and can be
  rebuilt. Dawnlight exploits that — changing a dropdown or a keybind marks
  the UI dirty and rebuilds the window from stored state so labels/markers
  always reflect reality.

  Usage:
      local Core = loadfile("Dawnlight/src/DawnlightCore.luau")()
      local UI   = loadfile("Dawnlight/src/DawnlightUI.luau")()
      local ui   = UI.new({ Title = "DAWNLIGHT", Core = Core })
      local tab  = ui:Tab("Visuals")
      local sec  = tab:Section("Player ESP")
      sec:AddToggle("ESP.Enabled", "Enable ESP", false, function(v) end)
      sec:AddDropdown("ESP.BoxStyle", "Box Style", {"Corner", "Galaxy"}, "Corner", function(v) end)
      ui:Build()
================================================================================
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local DawnlightUI = {}
DawnlightUI.__index = DawnlightUI

local FALLBACK_THEME = {
    Accent = Color3.fromRGB(255, 140, 66),
    Accent2 = Color3.fromRGB(255, 94, 126),
    Panel = Color3.fromRGB(14, 13, 20),
    Text = Color3.fromRGB(240, 238, 245),
    EspPalette = "Dawn"
}

local function trySet(obj, key, value)
    if obj then pcall(function() obj[key] = value end) end
end

local function mousePosOf(uis)
    local ok, pos = pcall(function() return uis:GetMouseLocation() end)
    if ok and pos then return pos end
    return Vector2.new(0, 0)
end

local function dimOf(color)
    return color:Lerp(Color3.fromRGB(10, 10, 16), 0.55)
end

local TAB_ICONS = {
    Player = "PL", Visuals = "VI", ["Loot & World"] = "LO", World = "WO",
    Misc = "MI", Config = "CO", Plugins = "PU", Dawnlight = "DA"
}
local function tabIcon(name)
    return (TAB_ICONS[name] or "•") .. " "
end

local function immHovered(x, y, w, h)
    local m = mousePosOf(UserInputService)
    return m.X >= x and m.X < x + w and m.Y >= y and m.Y < y + h
end

--------------------------------------------------------------------------------
-- Instance
--------------------------------------------------------------------------------
function DawnlightUI.new(opts)
    opts = opts or {}
    local self = setmetatable({}, DawnlightUI)
    self.Title = opts.Title or "DAWNLIGHT"
    self._core = opts.Core
    self.ThemeName = opts.Theme or "Dawn"
    self.Theme = FALLBACK_THEME
    if self._core and self._core.GetTheme then
        local ok, theme = pcall(function() return self._core:GetTheme(self.ThemeName) end)
        if ok and theme then self.Theme = theme end
    end

    self.MenuKey = opts.MenuKey or Enum.KeyCode.RightControl
    self.Values = {}
    self._specs = {}
    self._specByKey = {}
    self._tabs = {}
    self._tabOrder = {}
    self.Window = nil
    self.Built = false
    self.ESP = nil
    self.PlayerListVisible = opts.PlayerListVisible ~= false
    self.ServerInfoVisible = opts.ServerInfoVisible ~= false
    self.PreviewVisible = opts.PreviewVisible ~= false
    self.WatermarkVisible = opts.WatermarkVisible ~= false
    self.Backend = opts.Backend or "Standard" -- Standard | Drop | ImGui
    self.BackgroundFX = "None" -- None|Rain|Snow|Fireflies|Galaxy|Matrix|Lava|Water
    self.SearchQuery = "" -- filters controls in Drop/ImGui backends
    self.MotionEnabled = true -- false = Reduce Motion (static watermark, no particles)
    self.ShowBinds = false -- keybind list panel (bottom-left)
    self.SplashEnabled = opts.SplashEnabled ~= false
    self._splashBorn = tick()
    self._splashDone = false

    self._drawings = {}
    self._notifications = {}
    self._rebuildPending = false
    self._binding = nil -- {Key, Spec}
    self._listTimer = 0
    self._infoTimer = 0
    self._destroyed = false

    self:_initDrawings()
    self:_initImmediatePools()
    self:_startLoop()
    return self
end

function DawnlightUI:_regFeature(name)
    if self._core and self._core.RegisterFeature then
        pcall(function() self._core:RegisterFeature(name, "UI") end)
    end
end

function DawnlightUI:_nd(kind)
    local ok, obj = pcall(function() return Drawing.new(kind) end)
    if not ok or not obj then
        obj = { Visible = false, Remove = function() end }
    end
    trySet(obj, "Visible", false)
    table.insert(self._drawings, obj)
    return obj
end

function DawnlightUI:_initDrawings()
    local D = {}
    self._sig = D

    -- Watermark: title, horizon segments, sun diamond, rays.
    D.Title = self:_nd("Text")
    trySet(D.Title, "Center", true)
    trySet(D.Title, "Outline", true)
    trySet(D.Title, "Size", 20)
    D.Beta = self:_nd("Text")
    trySet(D.Beta, "Center", false)
    trySet(D.Beta, "Outline", true)
    trySet(D.Beta, "Size", 12)
    D.Horizon = {}
    for i = 1, 3 do
        D.Horizon[i] = self:_nd("Square")
        trySet(D.Horizon[i], "Filled", true)
    end
    D.SunCore = self:_nd("Triangle")
    D.SunLines = {}
    for i = 1, 4 do D.SunLines[i] = self:_nd("Line") end
    D.Rays = {}
    for i = 1, 4 do
        D.Rays[i] = self:_nd("Line")
        trySet(D.Rays[i], "Thickness", 1)
    end
    D.Corners = {}
    for i = 1, 8 do
        D.Corners[i] = self:_nd("Line")
        trySet(D.Corners[i], "Thickness", 1)
    end

    -- Visuals preview panel (top-right).
    local P = {}
    P.Bg = self:_nd("Square")
    trySet(P.Bg, "Filled", true)
    trySet(P.Bg, "Color", Color3.fromRGB(10, 10, 18))
    P.Title = self:_nd("Text")
    trySet(P.Title, "Outline", true)
    trySet(P.Title, "Size", 12)
    P.Box = self:_nd("Square")
    trySet(P.Box, "Filled", false)
    trySet(P.Box, "Thickness", 1)
    P.Ring = self:_nd("Circle")
    trySet(P.Ring, "Filled", false)
    P.Name = self:_nd("Text")
    trySet(P.Name, "Center", true)
    trySet(P.Name, "Outline", true)
    trySet(P.Name, "Size", 12)
    P.HpOut = self:_nd("Square")
    trySet(P.HpOut, "Filled", true)
    trySet(P.HpOut, "Color", Color3.fromRGB(0, 0, 0))
    P.HpFill = self:_nd("Square")
    trySet(P.HpFill, "Filled", true)
    P.Style = self:_nd("Text")
    trySet(P.Style, "Center", true)
    trySet(P.Style, "Size", 11)
    self._preview = P

    -- Player list panel (right side, below preview).
    local L = { Bg = self:_nd("Square"), Lines = {} }
    trySet(L.Bg, "Filled", true)
    trySet(L.Bg, "Color", Color3.fromRGB(10, 10, 18))
    for i = 1, 20 do
        local t = self:_nd("Text")
        trySet(t, "Outline", true)
        trySet(t, "Size", 12)
        L.Lines[i] = t
    end
    self._plist = L

    -- Server info panel (top-left).
    local S = { Bg = self:_nd("Square"), Lines = {} }
    trySet(S.Bg, "Filled", true)
    trySet(S.Bg, "Color", Color3.fromRGB(10, 10, 18))
    for i = 1, 6 do
        local t = self:_nd("Text")
        trySet(t, "Outline", true)
        trySet(t, "Size", 12)
        S.Lines[i] = t
    end
    self._sinfo = S

    -- Notification shards (bottom-right stack).
    self._notifPool = {}
    for i = 1, 5 do
        local n = {
            Bg = self:_nd("Square"),
            Bar = self:_nd("Square"),
            Title = self:_nd("Text"),
            Msg = self:_nd("Text")
        }
        trySet(n.Bg, "Filled", true)
        trySet(n.Bg, "Color", Color3.fromRGB(12, 12, 22))
        trySet(n.Bar, "Filled", true)
        trySet(n.Title, "Outline", true)
        trySet(n.Title, "Size", 13)
        trySet(n.Msg, "Outline", true)
        trySet(n.Msg, "Size", 12)
        self._notifPool[i] = n
    end

    -- Background FX particles (Rain/Snow/Fireflies/Galaxy/Matrix/Lava/Water).
    D.ParticleLines = {}
    D.ParticleSquares = {}
    for i = 1, 36 do
        local l = self:_nd("Line")
        trySet(l, "Thickness", 1)
        D.ParticleLines[i] = l
        local s = self:_nd("Square")
        trySet(s, "Filled", true)
        D.ParticleSquares[i] = s
    end
    self._particles = {}
    for i = 1, 36 do
        table.insert(self._particles, {
            x = math.random(0, 1900),
            y = math.random(0, 1080),
            speed = math.random(30, 150),
            phase = math.random() * 6.283
        })
    end
end

function DawnlightUI:_startLoop()
    self._renderConn = RunService.RenderStepped:Connect(function()
        if self._destroyed then return end
        self:_updateSignature()
    end)
    self._inputConn = UserInputService.InputBegan:Connect(function(input)
        if self._destroyed then return end
        if self._binding and (input.UserInputType == Enum.UserInputType.Keyboard
            or input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.MouseButton2
            or input.UserInputType == Enum.UserInputType.MouseButton3) then
            local binding = self._binding
            self._binding = nil
            local captured = (input.UserInputType == Enum.UserInputType.Keyboard) and input.KeyCode or input.UserInputType
            self.Values[binding.Key] = captured
            if binding.Spec.Callback then
                pcall(function() return binding.Spec.Callback(captured) end)
            end
            self:Notify("DAWNLIGHT", "Bound " .. binding.Spec.Label .. " -> " .. self:_keyName(captured))
            self:_scheduleRebuild()
            return
        end
        local imm = self._imm
        if imm and imm.InputFocus then
            if input.KeyCode == Enum.KeyCode.Backspace then
                local cur = tostring(self.Values[imm.InputFocus] or "")
                self.Values[imm.InputFocus] = cur:sub(1, math.max(#cur - 1, 0))
                return
            elseif input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
                local key = imm.InputFocus
                imm.InputFocus = nil
                self:_setValue(key, self.Values[key], true)
                return
            end
        end
        if imm and (self.Backend == "Drop" or self.Backend == "ImGui") and self.Built and imm.Visible
            and input.UserInputType == Enum.UserInputType.MouseButton1 then
            if not self._binding then self:_immMouseDown() end
        end
        if input.KeyCode == self.MenuKey then
            if self.Built then self:Hide() else self:Build() end
        end
    end)
    if UserInputService.InputChanged then
        self._moveConn = UserInputService.InputChanged:Connect(function(input)
            if self._destroyed then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                self:_immMouseMove()
            end
        end)
    end
    if UserInputService.InputEnded then
        self._endConn = UserInputService.InputEnded:Connect(function(input)
            if self._destroyed then return end
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                local imm = self._imm
                if imm then imm.Drag = nil imm.DragPanel = nil imm.WinDrag = nil imm.WinResize = nil end
            end
        end)
    end
    if UserInputService.TextEntered then
        self._textConn = UserInputService.TextEntered:Connect(function(text)
            if self._destroyed then return end
            local imm = self._imm
            if imm and imm.InputFocus and text then
                local key = imm.InputFocus
                self.Values[key] = tostring(self.Values[key] or "") .. tostring(text)
            end
        end)
    end
    if UserInputService.MouseWheelForward then
        self._wheelFwdConn = UserInputService.MouseWheelForward:Connect(function()
            if not self._destroyed then self:_immScroll(-70) end
        end)
    end
    if UserInputService.MouseWheelBackward then
        self._wheelBwdConn = UserInputService.MouseWheelBackward:Connect(function()
            if not self._destroyed then self:_immScroll(70) end
        end)
    end
end

function DawnlightUI:_keyName(keyCode)
    return tostring(keyCode):gsub("Enum%.KeyCode%.", ""):gsub("Enum%.UserInputType%.", "")
end

--------------------------------------------------------------------------------
-- Signature-layer rendering (runs every frame, cheap pooled Drawing objects)
--------------------------------------------------------------------------------
local function setLine(line, from, to, color, thickness, alpha)
    if not line then return end
    trySet(line, "From", from)
    trySet(line, "To", to)
    trySet(line, "Color", color)
    if thickness then trySet(line, "Thickness", thickness) end
    trySet(line, "Transparency", alpha or 1)
    trySet(line, "Visible", true)
end

function DawnlightUI:_updateSignature()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local vp = camera.ViewportSize
    local theme = self.Theme or FALLBACK_THEME
    local accent, accent2 = theme.Accent, theme.Accent2
    local t = tick()
    local pulse = self.MotionEnabled and (0.75 + 0.25 * math.sin(t * 2.2)) or 1

    -- Watermark.
    local D = self._sig
    if self.WatermarkVisible then
        local cx = vp.X / 2
        trySet(D.Title, "Text", self.Title)
        trySet(D.Title, "Position", Vector2.new(cx, 10))
        trySet(D.Title, "Color", accent)
        trySet(D.Title, "Transparency", pulse)
        trySet(D.Title, "Visible", true)
        if D.Beta then
            local tw = #self.Title * 11
            trySet(D.Beta, "Text", "BETA")
            trySet(D.Beta, "Position", Vector2.new(cx + tw / 2 + 10, 14))
            trySet(D.Beta, "Color", accent2)
            trySet(D.Beta, "Transparency", pulse)
            trySet(D.Beta, "Visible", true)
        end

        local segW, y = 110, 38
        for i = 1, 3 do
            local col = accent:Lerp(accent2, (i - 1) / 2)
            trySet(D.Horizon[i], "Position", Vector2.new(cx - segW * 1.5 + (i - 1) * segW, y))
            trySet(D.Horizon[i], "Size", Vector2.new(segW - 4, 3))
            trySet(D.Horizon[i], "Color", col)
            trySet(D.Horizon[i], "Transparency", pulse)
            trySet(D.Horizon[i], "Visible", true)
        end

        -- Sun diamond (rotating) + triangle core + rays.
        local sunC = Vector2.new(cx, 62)
        local R = 11 + 2 * (self.MotionEnabled and math.sin(t * 3) or 0)
        local baseA = self.MotionEnabled and t * 0.6 or 0.6
        local pts = {}
        for i = 1, 4 do
            local a = baseA + (i - 1) * math.pi / 2
            pts[i] = sunC + Vector2.new(math.cos(a) * R, math.sin(a) * R)
        end
        for i = 1, 4 do
            setLine(D.SunLines[i], pts[i], pts[i % 4 + 1], accent, 1, pulse)
        end
        trySet(D.SunCore, "PointA", pts[1])
        trySet(D.SunCore, "PointB", pts[3])
        trySet(D.SunCore, "PointC", sunC)
        trySet(D.SunCore, "Filled", true)
        trySet(D.SunCore, "Color", accent2)
        trySet(D.SunCore, "Transparency", pulse * 0.8)
        trySet(D.SunCore, "Visible", true)
        for i = 1, 4 do
            local a = baseA + (i - 1) * math.pi / 2 + math.pi / 4
            local dir = Vector2.new(math.cos(a), math.sin(a))
            setLine(D.Rays[i], sunC + dir * (R + 4), sunC + dir * (R + 12 + 3 * math.sin(t * 4 + i)), accent2, 1, pulse * 0.7)
        end

        -- Screen corner brackets (sharp L shards).
        local m, L = 14, 26
        local corners = {
            { Vector2.new(m, m), Vector2.new(m + L, m), Vector2.new(m, m), Vector2.new(m, m + L) },
            { Vector2.new(vp.X - m, m), Vector2.new(vp.X - m - L, m), Vector2.new(vp.X - m, m), Vector2.new(vp.X - m, m + L) },
            { Vector2.new(m, vp.Y - m), Vector2.new(m + L, vp.Y - m), Vector2.new(m, vp.Y - m), Vector2.new(m, vp.Y - m - L) },
            { Vector2.new(vp.X - m, vp.Y - m), Vector2.new(vp.X - m - L, vp.Y - m), Vector2.new(vp.X - m, vp.Y - m), Vector2.new(vp.X - m, vp.Y - m - L) }
        }
        for i = 1, 4 do
            local c = corners[i]
            setLine(D.Corners[i * 2 - 1], c[1], c[2], accent, 1, 0.45)
            setLine(D.Corners[i * 2], c[3], c[4], accent, 1, 0.45)
        end
    else
        trySet(D.Title, "Visible", false)
        if D.Beta then trySet(D.Beta, "Visible", false) end
        trySet(D.SunCore, "Visible", false)
        for _, o in ipairs(D.Horizon) do trySet(o, "Visible", false) end
        for _, o in ipairs(D.SunLines) do trySet(o, "Visible", false) end
        for _, o in ipairs(D.Rays) do trySet(o, "Visible", false) end
        for _, o in ipairs(D.Corners) do trySet(o, "Visible", false) end
    end

    self:_updatePreview(vp, theme)
    self:_updatePanels(vp, theme)
    self:_updateNotifications(vp, theme)
    self:_updateParticles(vp, theme)
    self:_updateBindPanel(vp, theme)
    self:_updateSplash(vp, theme)
    if self.Backend == "Drop" or self.Backend == "ImGui" then
        if self.Built and self._imm and self._imm.Visible then
            self:_drawImmediate(vp)
        else
            self:_hideImmediatePools()
        end
    end
end

function DawnlightUI:_updatePreview(vp, theme)
    local P = self._preview
    if not self.PreviewVisible then
        for _, o in pairs(P) do trySet(o, "Visible", false) end
        return
    end
    local espSettings = self.ESP and self.ESP.Settings or nil
    local x, y, w, h = vp.X - 252, 84, 228, 108
    trySet(P.Bg, "Position", Vector2.new(x, y))
    trySet(P.Bg, "Size", Vector2.new(w, h))
    trySet(P.Bg, "Transparency", 0.55)
    trySet(P.Bg, "Visible", true)
    trySet(P.Title, "Text", "VISUALS PREVIEW")
    trySet(P.Title, "Position", Vector2.new(x + 10, y + 6))
    trySet(P.Title, "Color", theme.Accent)
    trySet(P.Title, "Visible", true)

    local t = tick()
    local samplePct = 0.72 + 0.23 * math.sin(t * 1.7)
    local boxStyle = espSettings and espSettings.BoxStyle or "Sigil"
    local ringStyles = { Circle = true, Halo = true, Sigil = true, Galaxy = true, Aura = true, Octagon = true }
    local cx, cy = x + w / 2, y + 62
    local useRing = ringStyles[boxStyle] == true

    trySet(P.Box, "Visible", not useRing)
    trySet(P.Ring, "Visible", useRing)
    if useRing then
        trySet(P.Ring, "Position", Vector2.new(cx, cy))
        trySet(P.Ring, "Radius", 26 + 2 * math.sin(t * 3))
        trySet(P.Ring, "Color", theme.Accent)
        trySet(P.Ring, "Transparency", 0.95)
    else
        trySet(P.Box, "Position", Vector2.new(cx - 20, cy - 28))
        trySet(P.Box, "Size", Vector2.new(40, 56))
        trySet(P.Box, "Color", theme.Accent)
        trySet(P.Box, "Transparency", 0.95)
    end

    trySet(P.Name, "Text", "Preview Player")
    trySet(P.Name, "Position", Vector2.new(cx, cy - 42))
    trySet(P.Name, "Color", theme.Text)
    trySet(P.Name, "Visible", true)

    local hpX, hpY, hpW = cx - 24, cy + 36, 48
    trySet(P.HpOut, "Position", Vector2.new(hpX, hpY))
    trySet(P.HpOut, "Size", Vector2.new(hpW, 5))
    trySet(P.HpOut, "Transparency", 0.8)
    trySet(P.HpOut, "Visible", true)
    local hpColor = Color3.fromRGB(255, 60, 60):Lerp(Color3.fromRGB(60, 255, 140), samplePct)
    trySet(P.HpFill, "Position", Vector2.new(hpX + 1, hpY + 1))
    trySet(P.HpFill, "Size", Vector2.new((hpW - 2) * samplePct, 3))
    trySet(P.HpFill, "Color", hpColor)
    trySet(P.HpFill, "Transparency", 1)
    trySet(P.HpFill, "Visible", true)

    local styleText = espSettings and ("Box: " .. tostring(boxStyle) .. "  Tracer: " .. tostring(espSettings.TracerStyle or "?")) or "Box: Sigil  Tracer: Wave"
    trySet(P.Style, "Text", styleText)
    trySet(P.Style, "Position", Vector2.new(cx, y + h - 16))
    trySet(P.Style, "Color", theme.Accent2)
    trySet(P.Style, "Visible", true)
end

function DawnlightUI:_updatePanels(vp, theme)
    local now = tick()

    if self.PlayerListVisible and now - self._listTimer > 0.3 then
        self._listTimer = now
        local rows = {}
        if self._core and self._core.PlayerListData then
            local ok, data = pcall(function() return self._core:PlayerListData() end)
            if ok and data then rows = data end
        end
        local L = self._plist
        local x, y, w = vp.X - 252, 204, 228
        local lineH = 16
        local count = math.min(#rows, 20)
        if count > 0 then
            trySet(L.Bg, "Position", Vector2.new(x, y))
            trySet(L.Bg, "Size", Vector2.new(w, count * lineH + 26))
            trySet(L.Bg, "Transparency", 0.55)
            trySet(L.Bg, "Visible", true)
            trySet(L.Lines[1], "Text", "PLAYERS")
            trySet(L.Lines[1], "Color", theme.Accent)
            trySet(L.Lines[1], "Position", Vector2.new(x + 10, y + 5))
            trySet(L.Lines[1], "Visible", true)
            for i = 1, 20 do
                local line = L.Lines[i]
                if i > 1 and (i - 1) <= count then
                    local r = rows[i - 1]
                    local marker = r.IsLocal and "★ " or (r.IsFriend and "● " or "· ")
                    local roleTag = (r.Role == "Police" and "[POL] ") or (r.Role == "Criminal" and "[CRI] ") or ""
                    local armorTag = (r.Armor and r.Armor > 0) and (" +" .. math.floor(r.Armor) .. "AR") or ""
                    trySet(line, "Text", string.format("%s%s%s  %dHP%s  %dm", marker, roleTag, r.DisplayName or r.Name, math.floor(r.Health or 0), armorTag, math.floor((r.Distance or 0) * 0.28)))
                    trySet(line, "Color", r.IsLocal and theme.Accent or theme.Text)
                    trySet(line, "Position", Vector2.new(x + 10, y + 20 + (i - 2) * lineH))
                    trySet(line, "Visible", true)
                elseif i > 1 then
                    trySet(line, "Visible", false)
                end
            end
        else
            trySet(L.Bg, "Visible", false)
            for _, line in ipairs(L.Lines) do trySet(line, "Visible", false) end
        end
    elseif not self.PlayerListVisible then
        trySet(self._plist.Bg, "Visible", false)
        for _, line in ipairs(self._plist.Lines) do trySet(line, "Visible", false) end
    end

    if self.ServerInfoVisible and now - self._infoTimer > 0.75 then
        self._infoTimer = now
        local S = self._sinfo
        local info = {}
        if self._core and self._core.GetServerInfo then
            local ok, data = pcall(function() return self._core:GetServerInfo() end)
            if ok and data then info = data end
        end
        local lines = {
            "SERVER",
            "Place: " .. tostring(info.PlaceName or game.PlaceId),
            "Players: " .. tostring(info.PlayerCount or #Players:GetPlayers()),
            "Ping: " .. (info.PingMs and (info.PingMs .. "ms") or "?"),
            "Executor: " .. tostring(info.Executor or "?"),
            "Job: " .. tostring(game.JobId):sub(1, 8) .. "…"
        }
        local x, y, w, lineH = 16, 84, 218, 16
        trySet(S.Bg, "Position", Vector2.new(x, y))
        trySet(S.Bg, "Size", Vector2.new(w, #lines * lineH + 8))
        trySet(S.Bg, "Transparency", 0.55)
        trySet(S.Bg, "Visible", true)
        for i, textLine in ipairs(S.Lines) do
            trySet(textLine, "Text", lines[i] or "")
            trySet(textLine, "Color", i == 1 and theme.Accent or theme.Text)
            trySet(textLine, "Position", Vector2.new(x + 10, y + 6 + (i - 1) * lineH))
            trySet(textLine, "Visible", true)
        end
    elseif not self.ServerInfoVisible then
        trySet(self._sinfo.Bg, "Visible", false)
        for _, line in ipairs(self._sinfo.Lines) do trySet(line, "Visible", false) end
    end
end

function DawnlightUI:_updateNotifications(vp, theme)
    local now = tick()
    -- prune expired
    local active = {}
    for _, n in ipairs(self._notifications) do
        if now < n.Expires then table.insert(active, n) end
    end
    self._notifications = active

    local baseX, baseY = vp.X - 284, vp.Y - 36
    for slot, shard in ipairs(self._notifPool) do
        local note = active[slot]
        if note then
            local h = 48
            local y = baseY - slot * (h + 8)
            local age = now - (note.Expires - note.Duration)
            local slide = math.clamp(age * 6, 0, 1)
            local x = baseX + (1 - slide) * 320
            trySet(shard.Bg, "Position", Vector2.new(x, y - h))
            trySet(shard.Bg, "Size", Vector2.new(260, h))
            trySet(shard.Bg, "Transparency", 0.72)
            trySet(shard.Bg, "Visible", true)
            trySet(shard.Bar, "Position", Vector2.new(x, y - h))
            trySet(shard.Bar, "Size", Vector2.new(4, h))
            trySet(shard.Bar, "Color", theme.Accent)
            trySet(shard.Bar, "Transparency", 1)
            trySet(shard.Bar, "Visible", true)
            trySet(shard.Title, "Text", note.Title)
            trySet(shard.Title, "Position", Vector2.new(x + 12, y - h + 5))
            trySet(shard.Title, "Color", theme.Accent)
            trySet(shard.Title, "Visible", true)
            trySet(shard.Msg, "Text", note.Msg)
            trySet(shard.Msg, "Position", Vector2.new(x + 12, y - h + 24))
            trySet(shard.Msg, "Color", theme.Text)
            trySet(shard.Msg, "Visible", true)
        else
            trySet(shard.Bg, "Visible", false)
            trySet(shard.Bar, "Visible", false)
            trySet(shard.Title, "Visible", false)
            trySet(shard.Msg, "Visible", false)
        end
    end
end

--------------------------------------------------------------------------------
-- Background FX particles
--------------------------------------------------------------------------------
function DawnlightUI:_updateParticles(vp, theme)
    local mode = self.BackgroundFX
    local D = self._sig
    if not D or not D.ParticleLines then return end
    local lineUsed, squareUsed = 0, 0
    local function hideRest()
        for i = lineUsed + 1, #D.ParticleLines do trySet(D.ParticleLines[i], "Visible", false) end
        for i = squareUsed + 1, #D.ParticleSquares do trySet(D.ParticleSquares[i], "Visible", false) end
    end
    if not mode or mode == "None" then
        for _, l in ipairs(D.ParticleLines) do trySet(l, "Visible", false) end
        for _, s in ipairs(D.ParticleSquares) do trySet(s, "Visible", false) end
        return
    end
    if self.MotionEnabled == false then
        hideRest()
        return
    end
    local t = tick()
    local falling = (mode == "Rain" or mode == "Snow" or mode == "Matrix")
    for i, p in ipairs(self._particles) do
        local dt = 1 / 60
        if falling then
            p.y = p.y + p.speed * dt * (mode == "Matrix" and 3 or 1)
            p.x = p.x + math.sin(t * 1.3 + p.phase) * (mode == "Snow" and 14 or 0) * dt
            if p.y > vp.Y + 20 then p.y = -20 p.x = math.random(0, math.max(vp.X, 1)) end
        else
            p.y = p.y - p.speed * dt * 0.45
            p.x = p.x + math.sin(t * 0.9 + p.phase) * 18 * dt
            if p.y < -20 then p.y = vp.Y + 20 p.x = math.random(0, math.max(vp.X, 1)) end
        end
        if mode == "Rain" then
            lineUsed = lineUsed + 1
            local o = D.ParticleLines[lineUsed]
            setLine(o, Vector2.new(p.x, p.y), Vector2.new(p.x - 3, p.y + 14), Color3.fromRGB(120, 180, 255), 1, 0.5)
        elseif mode == "Matrix" then
            lineUsed = lineUsed + 1
            local o = D.ParticleLines[lineUsed]
            setLine(o, Vector2.new(p.x, p.y), Vector2.new(p.x, p.y + 20), Color3.fromRGB(60, 255, 120), 1, 0.65)
        else
            squareUsed = squareUsed + 1
            local o = D.ParticleSquares[squareUsed]
            local col, alpha, sz
            if mode == "Snow" then
                col, alpha, sz = Color3.fromRGB(255, 255, 255), 0.85, 3
            elseif mode == "Fireflies" then
                col, alpha, sz = Color3.fromRGB(255, 210, 90), 0.4 + 0.6 * (0.5 + 0.5 * math.sin(t * 3 + p.phase)), 3
            elseif mode == "Galaxy" then
                col, alpha, sz = Color3.fromRGB(200, 150, 255), 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 2 + p.phase * 3)), 2
            elseif mode == "Lava" then
                col, alpha, sz = Color3.fromRGB(255, 120, 40), 0.8, 3
            else -- Water
                col, alpha, sz = Color3.fromRGB(80, 200, 255), 0.65, 3
            end
            trySet(o, "Position", Vector2.new(p.x, p.y))
            trySet(o, "Size", Vector2.new(sz, sz))
            trySet(o, "Color", col)
            trySet(o, "Transparency", alpha)
            trySet(o, "Visible", true)
        end
    end
    hideRest()
end

--------------------------------------------------------------------------------
-- Immediate-mode engine (Drop + ImGui backends)
-- Pooled Drawing widgets; layout is recomputed every frame from specs+state,
-- hit regions are rebuilt each frame, and mouse press/drag/wheel/text events
-- drive the controls. This is what makes dropdowns, binds and color panels
-- update LIVE (unlike the append-once Standard backend).
--------------------------------------------------------------------------------
function DawnlightUI:_initImmediatePools()
    local P = { Lines = {}, Squares = {}, Texts = {} }
    for i = 1, 260 do
        local l = self:_nd("Line")
        trySet(l, "Thickness", 1)
        P.Lines[i] = l
    end
    for i = 1, 220 do P.Squares[i] = self:_nd("Square") end
    for i = 1, 200 do
        local t = self:_nd("Text")
        trySet(t, "Center", false)
        trySet(t, "Outline", true)
        trySet(t, "Size", 13)
        P.Texts[i] = t
    end
    self._immPools = P
    self._imm = {
        Visible = false,
        Regions = {},
        Drag = nil,
        DragPanel = nil,
        Scroll = {},
        Collapsed = {},
        PanelPos = {},
        PanelBorn = {},
        DropOpen = nil,
        ActiveTab = nil,
        WinPos = { x = 150, y = 120 },
        WinSize = { w = 660, h = 460 },
        InputFocus = nil,
        OpenDrop = nil,
        OpenColor = nil
    }
    self._immFrame = { l = 0, s = 0, t = 0, regions = {} }
    if self._tabOrder and self._tabOrder[1] then
        self._imm.ActiveTab = self._tabOrder[1].Name
    end
end

function DawnlightUI:_hideImmediatePools()
    local P = self._immPools
    if not P then return end
    for _, o in ipairs(P.Lines) do trySet(o, "Visible", false) end
    for _, o in ipairs(P.Squares) do trySet(o, "Visible", false) end
    for _, o in ipairs(P.Texts) do trySet(o, "Visible", false) end
end

function DawnlightUI:_immLine(x1, y1, x2, y2, color, thick, alpha)
    local f = self._immFrame
    f.l = f.l + 1
    local o = self._immPools.Lines[f.l]
    if not o then return end
    trySet(o, "From", Vector2.new(x1, y1))
    trySet(o, "To", Vector2.new(x2, y2))
    trySet(o, "Color", color)
    trySet(o, "Thickness", thick or 1)
    trySet(o, "Transparency", alpha or 1)
    trySet(o, "Visible", true)
end

function DawnlightUI:_immRect(x, y, w, h, color, alpha, filled, thick)
    local f = self._immFrame
    f.s = f.s + 1
    local o = self._immPools.Squares[f.s]
    if not o then return end
    trySet(o, "Position", Vector2.new(x, y))
    trySet(o, "Size", Vector2.new(math.max(w, 1), math.max(h, 1)))
    trySet(o, "Filled", filled == true)
    trySet(o, "Color", color)
    trySet(o, "Transparency", alpha or 1)
    if thick then trySet(o, "Thickness", thick) end
    trySet(o, "Visible", true)
end

function DawnlightUI:_immText(str, x, y, color, size, centered, alpha)
    local f = self._immFrame
    f.t = f.t + 1
    local o = self._immPools.Texts[f.t]
    if not o then return end
    trySet(o, "Text", tostring(str))
    trySet(o, "Position", Vector2.new(x, y))
    trySet(o, "Color", color)
    trySet(o, "Size", size or 13)
    trySet(o, "Center", centered == true)
    trySet(o, "Transparency", alpha or 1)
    trySet(o, "Visible", true)
end

function DawnlightUI:_immRegion(x, y, w, h, action)
    local clip = self._immClip
    if clip then
        local x1 = math.max(x, clip.x)
        local y1 = math.max(y, clip.y)
        local x2 = math.min(x + w, clip.x + clip.w)
        local y2 = math.min(y + h, clip.y + clip.h)
        if x2 <= x1 or y2 <= y1 then return end
        x, y, w, h = x1, y1, x2 - x1, y2 - y1
    end
    table.insert(self._immFrame.regions, { x = x, y = y, w = w, h = h, action = action })
end

function DawnlightUI:_immFinish()
    local P = self._immPools
    local f = self._immFrame
    for i = f.l + 1, #P.Lines do trySet(P.Lines[i], "Visible", false) end
    for i = f.s + 1, #P.Squares do trySet(P.Squares[i], "Visible", false) end
    for i = f.t + 1, #P.Texts do trySet(P.Texts[i], "Visible", false) end
    self._imm.Regions = f.regions
end

function DawnlightUI:_immSetColorChannel(key, channel, value01)
    local c = self.Values[key]
    if type(c) ~= "Color3" then c = Color3.new(1, 1, 1) end
    local r, g, b = c.R, c.G, c.B
    if channel == "R" then r = value01 elseif channel == "G" then g = value01 else b = value01 end
    self:_setValue(key, Color3.new(r, g, b), true)
end

function DawnlightUI:_immMouseDown()
    local imm = self._imm
    if not imm then return end
    local m = mousePosOf(UserInputService)
    local regions = imm.Regions or {}
    for i = #regions, 1, -1 do
        local r = regions[i]
        if m.X >= r.x and m.X < r.x + r.w and m.Y >= r.y and m.Y < r.y + r.h then
            if r.action then r.action(m.X, m.Y) end
            return
        end
    end
    imm.OpenDrop = nil
    imm.OpenColor = nil
end

function DawnlightUI:_immMouseMove()
    local imm = self._imm
    if not imm then return end
    local m = mousePosOf(UserInputService)
    if imm.DragPanel then
        local pos = self._imm.PanelPos[imm.DragPanel.Tab]
        if pos then
            pos.x = m.X - imm.DragPanel.OffX
            pos.y = m.Y - imm.DragPanel.OffY
        end
    end
    if imm.WinDrag then
        local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
        local w = imm.WinSize.w
        local h = imm.WinSize.h
        imm.WinPos.x = math.clamp(m.X - imm.WinDrag.OffX, 0, math.max((vp and vp.X or w) - w, 0))
        imm.WinPos.y = math.clamp(m.Y - imm.WinDrag.OffY, 0, math.max((vp and vp.Y or h) - h, 0))
    end
    if imm.WinResize then
        local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
        imm.WinSize.w = math.clamp(m.X + imm.WinResize.OffX - imm.WinPos.x, 480, math.max((vp and vp.X or 660) - 20, 480))
        imm.WinSize.h = math.clamp(m.Y + imm.WinResize.OffY - imm.WinPos.y, 320, math.max((vp and vp.Y or 460) - 20, 320))
    end
    local d = imm.Drag
    if d then
        local p = math.clamp((m.X - d.TrackX) / math.max(d.TrackW, 1), 0, 1)
        if d.Kind == "Slider" then
            local nv = d.Min + p * (d.Max - d.Min)
            if d.Int then nv = math.floor(nv) end
            self:_setValue(d.Key, nv, true)
        elseif d.Kind == "Color" then
            self:_immSetColorChannel(d.Key, d.Channel, p)
        end
    end
end

function DawnlightUI:_immScroll(delta)
    local imm = self._imm
    if not imm or not imm.Visible then return end
    local tabName = imm.DropOpen or imm.ActiveTab
    if tabName then
        imm.Scroll[tabName] = math.max(0, (imm.Scroll[tabName] or 0) + delta)
    end
end

-- One control row. Returns consumed height. skipDraw still returns height
-- (estimated) so scrolled-off rows cost nothing.
function DawnlightUI:_drawControl(x, y, w, spec, skipDraw)
    local theme = self.Theme or FALLBACK_THEME
    local accent, accent2, textCol = theme.Accent, theme.Accent2, theme.Text
    local dim = dimOf(textCol)
    local ui = self
    local imm = self._imm
    local value = self.Values[spec.Key]

    if spec.Kind == "Toggle" then
        if not skipDraw then
            if immHovered(x, y, w, 26) then self:_immRect(x, y, w, 26, accent, 0.14, true) end
            local on = value == true
            self:_immRect(x + 2, y + 7, 12, 12, on and accent or dim, 1, on, 1)
            if on then self:_immRect(x + 5, y + 10, 6, 6, Color3.fromRGB(10, 10, 16), 1, true) end
            self:_immText(spec.Label, x + 22, y + 6, on and accent or textCol, 13, false)
        end
        if not skipDraw then
            self:_immRegion(x, y, w, 26, function() ui:_setValue(spec.Key, not (ui.Values[spec.Key] == true), true) end)
        end
        return 28
    elseif spec.Kind == "SliderFloat" or spec.Kind == "SliderInt" then
        local isInt = spec.Kind == "SliderInt"
        local v = tonumber(value) or spec.Default or spec.Min
        local prop = math.clamp((v - spec.Min) / math.max(spec.Max - spec.Min, 0.0001), 0, 1)
        if not skipDraw then
            self:_immText(spec.Label, x, y + 1, textCol, 13, false)
            local vText = isInt and tostring(math.floor(v)) or string.format("%.2f", v)
            self:_immText(vText, x + w - 30, y + 1, accent, 13, true)
            local trackX, trackW, trackY = x, w, y + 20
            self:_immRect(trackX, trackY, trackW, 6, dim, 0.9, true)
            self:_immRect(trackX, trackY, trackW * prop, 6, accent, 1, true)
            self:_immRect(trackX + prop * trackW - 4, trackY - 3, 8, 12, Color3.fromRGB(255, 255, 255), 1, true)
            self:_immRegion(trackX, trackY - 6, trackW, 18, function(mx)
                ui._imm.Drag = { Kind = "Slider", Key = spec.Key, Min = spec.Min, Max = spec.Max, Int = isInt, TrackX = trackX, TrackW = trackW }
                local p = math.clamp((mx - trackX) / math.max(trackW, 1), 0, 1)
                local nv = spec.Min + p * (spec.Max - spec.Min)
                if isInt then nv = math.floor(nv) end
                ui:_setValue(spec.Key, nv, true)
            end)
        end
        return 36
    elseif spec.Kind == "Dropdown" then
        local h = 28
        if not skipDraw then
            if immHovered(x, y, w, 26) then self:_immRect(x, y, w, 26, accent, 0.14, true) end
            self:_immText(spec.Label, x, y + 6, textCol, 13, false)
            self:_immText(tostring(value or spec.Default) .. " v", x + w - 6, y + 6, accent2, 13, true)
            self:_immRegion(x, y, w, 26, function()
                if ui._imm.OpenDrop == spec.Key then ui._imm.OpenDrop = nil else ui._imm.OpenDrop = spec.Key end
            end)
        end
        if imm.OpenDrop == spec.Key then
            for _, opt in ipairs(type(spec.Options) == "function" and spec.Options() or spec.Options) do
                if not skipDraw then
                    local selected = tostring(opt) == tostring(value)
                    if selected then self:_immRect(x + 2, y + h + 4, 3, 14, accent, 1, true) end
                    self:_immText((selected and "◆ " or "○ ") .. tostring(opt), x + 12, y + h + 4, selected and accent or dim, 13, false)
                    self:_immRegion(x, y + h, w, 22, function()
                        ui:_setValue(spec.Key, opt, true)
                        ui._imm.OpenDrop = nil
                    end)
                end
                h = h + 22
            end
        end
        return h
    elseif spec.Kind == "ColorPicker" then
        local h = 28
        local c = value
        if type(c) ~= "Color3" then c = spec.Default end
        if not skipDraw then
            self:_immText(spec.Label, x, y + 6, textCol, 13, false)
            self:_immRect(x + w - 36, y + 5, 30, 16, c, 1, true)
            self:_immRect(x + w - 36, y + 5, 30, 16, dim, 1, false, 1)
            self:_immRegion(x, y, w, 26, function()
                if ui._imm.OpenColor == spec.Key then ui._imm.OpenColor = nil else ui._imm.OpenColor = spec.Key end
            end)
        end
        if imm.OpenColor == spec.Key then
            local channels = { { "R", c.R, Color3.fromRGB(255, 70, 60) }, { "G", c.G, Color3.fromRGB(70, 255, 120) }, { "B", c.B, Color3.fromRGB(70, 140, 255) } }
            for _, ch in ipairs(channels) do
                if not skipDraw then
                    local trackX, trackW = x + 22, w - 70
                    self:_immText(ch[1], x, y + h + 3, ch[3], 12, false)
                    self:_immRect(trackX, y + h + 8, trackW, 6, dim, 0.9, true)
                    self:_immRect(trackX, y + h + 8, trackW * math.clamp(ch[2], 0, 1), 6, ch[3], 1, true)
                    local channelName, keyName = ch[1], spec.Key
                    self:_immRegion(trackX, y + h + 2, trackW, 18, function(mx)
                        ui._imm.Drag = { Kind = "Color", Key = keyName, Channel = channelName, TrackX = trackX, TrackW = trackW }
                        ui:_immSetColorChannel(keyName, channelName, math.clamp((mx - trackX) / math.max(trackW, 1), 0, 1))
                    end)
                end
                h = h + 24
            end
        end
        return h
    elseif spec.Kind == "Button" then
        if not skipDraw then
            if immHovered(x, y + 2, w, 24) then self:_immRect(x, y + 2, w, 24, accent, 0.22, true) end
            self:_immRect(x, y + 2, w, 24, dimOf(accent), 0.35, true)
            self:_immRect(x, y + 2, w, 24, accent, 0.9, false, 1)
            self:_immText(spec.Label, x + w / 2, y + 7, accent, 13, true)
            self:_immRegion(x, y + 2, w, 24, function()
                if spec.Callback then pcall(function() return spec.Callback() end) end
            end)
        end
        return 30
    elseif spec.Kind == "Text" then
        if not skipDraw then
            self:_immText(spec.Label, x, y + 3, dim, 12, false)
        end
        return 20
    elseif spec.Kind == "Input" then
        if not skipDraw then
            local focused = imm.InputFocus == spec.Key
            self:_immText(spec.Label, x, y + 6, textCol, 13, false)
            local boxX, boxW = x + w * 0.42, w * 0.56
            self:_immRect(boxX, y + 3, boxW, 22, Color3.fromRGB(12, 12, 20), 0.9, true)
            self:_immRect(boxX, y + 3, boxW, 22, focused and accent or dim, 1, false, 1)
            local shown = tostring(value or spec.Default or "")
            if focused and (tick() % 1) < 0.55 then shown = shown .. "|" end
            self:_immText(shown, boxX + 6, y + 7, focused and accent or textCol, 13, false)
            self:_immRegion(x, y, w, 28, function() ui._imm.InputFocus = spec.Key end)
        end
        return 30
    elseif spec.Kind == "Bind" then
        if not skipDraw then
            self:_immText(spec.Label, x, y + 6, textCol, 13, false)
            local label = (ui._binding and ui._binding.Key == spec.Key) and "[ press key ]" or ("[ " .. ui:_keyName(value) .. " ]")
            self:_immText(label, x + w - 6, y + 6, accent2, 13, true)
            self:_immRegion(x, y, w, 26, function()
                ui._binding = { Key = spec.Key, Spec = spec }
            end)
        end
        return 28
    end
    return 24
end

function DawnlightUI:_drawSections(tab, x, y, w, contentH)
    local theme = self.Theme or FALLBACK_THEME
    local accent, dim = theme.Accent, dimOf(theme.Text)
    local scroll = self._imm.Scroll[tab.Name] or 0
    local cy = y - scroll
    local total = 0
    local query = self.SearchQuery
    local function specMatches(spec)
        if not query or query == "" then return true end
        local hay = string.lower(tostring(spec.Label or "") .. "|" .. tostring(spec.Key or ""))
        return hay:find(string.lower(query), 1, true) ~= nil
    end
    for _, section in ipairs(tab._order) do
        local collapseKey = tab.Name .. "|" .. section.Name
        local collapsed = self._imm.Collapsed[collapseKey] == true
        self:_immText((collapsed and "> " or "v ") .. section.Name, x, cy + 3, accent, 13, false)
        self:_immLine(x, cy + 22, x + w, cy + 22, dim, 1, 0.7)
        local headerY = cy
        self:_immRegion(x, headerY, w, 24, function()
            self._imm.Collapsed[collapseKey] = not (self._imm.Collapsed[collapseKey] == true)
        end)
        cy = cy + 28
        total = total + 28
        if not collapsed then
            for _, spec in ipairs(self._specs) do
                if spec.Tab == tab.Name and spec.Section == section.Name and specMatches(spec) then
                    local skip = (cy > y + contentH) or (cy + 30 < y)
                    local h = self:_drawControl(x, cy, w, spec, skip)
                    cy = cy + h
                    total = total + h
                end
            end
        end
        cy = cy + 8
        total = total + 8
    end
    return total
end

function DawnlightUI:_drawDropLayout(vp)
    local theme = self.Theme or FALLBACK_THEME
    local accent, accent2, panel = theme.Accent, theme.Accent2, theme.Panel
    local tabW, gap, barY = 136, 8, 84
    local tabs = self._tabOrder
    if not self._imm.DropOpen and not self._imm.DropHinted and tabs[1] then
        self._imm.DropOpen = tabs[1].Name
        self._imm.DropHinted = true
    end
    local totalW = #tabs * (tabW + gap) - gap
    local startX = (vp.X - totalW) / 2
    -- Dawnlight logo mark left of the bar (rotating sun diamond).
    do
        local lc = Vector2.new(startX - 34, barY + 14)
        local la = self.MotionEnabled and tick() * 0.7 or 0.7
        local lpts = {}
        for i = 1, 4 do
            local a = la + (i - 1) * math.pi / 2
            lpts[i] = lc + Vector2.new(math.cos(a) * 9, math.sin(a) * 9)
        end
        for i = 1, 4 do
            self:_immLine(lpts[i].X, lpts[i].Y, lpts[i % 4 + 1].X, lpts[i % 4 + 1].Y, accent, 1, 0.95)
        end
    end
    for i, tab in ipairs(tabs) do
        local x = startX + (i - 1) * (tabW + gap)
        local active = self._imm.DropOpen == tab.Name
        self:_immRect(x, barY, tabW, 28, active and accent or panel, active and 1 or 0.82, true)
        self:_immLine(x, barY + 28, x + tabW, barY + 28, accent, 1, active and 1 or 0.5)
        self:_immText(tabIcon(tab.Name) .. tab.Name, x + tabW / 2, barY + 7, active and Color3.fromRGB(10, 10, 16) or theme.Text, 13, true)
        local tabName = tab.Name
        self:_immRegion(x, barY, tabW, 28, function()
            if self._imm.DropOpen == tabName then
                self._imm.DropOpen = nil
            else
                self._imm.DropOpen = tabName
                self._imm.PanelBorn[tabName] = tick()
            end
        end)
    end

    local openName = self._imm.DropOpen
    if not openName then return end
    local tab = self._tabs[openName]
    if not tab then return end
    local pw, ph = 360, 440
    local pos = self._imm.PanelPos[openName]
    if not pos then
        pos = { x = math.clamp(startX, 8, math.max(vp.X - pw - 8, 8)), y = barY + 38 }
        self._imm.PanelPos[openName] = pos
    end
    pos.x = math.clamp(pos.x, 0, math.max(vp.X - pw, 0))
    pos.y = math.clamp(pos.y, 70, math.max(vp.Y - ph, 70))

    -- Panel open animation: ease height from the bar over 0.22s.
    local born = self._imm.PanelBorn[openName]
    if not born then
        born = tick()
        self._imm.PanelBorn[openName] = born
    end
    local openT = self.MotionEnabled and math.clamp((tick() - born) / 0.22, 0, 1) or 1
    local openEase = 1 - (1 - openT) * (1 - openT)
    local phEff = math.max(ph * openEase, 28)

    self:_immRect(pos.x, pos.y, pw, phEff, panel, 0.86, true)
    self:_immRect(pos.x, pos.y, pw, 3, accent, 1, true)
    self:_immRect(pos.x, pos.y, pw, phEff, accent2, 0.7, false, 1)
    self:_immText(openName, pos.x + 12, pos.y + 7, accent, 14, false)
    -- Drag region first (added first = checked last), chevron region after wins.
    self:_immRegion(pos.x, pos.y, pw - 36, 28, function(mx, my)
        self._imm.DragPanel = { Tab = openName, OffX = mx - pos.x, OffY = my - pos.y }
    end)
    local panelCollapsed = self._imm.Collapsed["__panel|" .. openName] == true
    self:_immText(panelCollapsed and ">" or "v", pos.x + pw - 22, pos.y + 6, accent2, 14, true)
    self:_immRegion(pos.x + pw - 36, pos.y, 36, 28, function()
        local k = "__panel|" .. openName
        self._imm.Collapsed[k] = not (self._imm.Collapsed[k] == true)
    end)

    if not panelCollapsed then
        local content = { x = pos.x + 10, y = pos.y + 36, w = pw - 20, h = math.max(phEff - 48, 10) }
        self._immClip = content
        local total = self:_drawSections(tab, content.x, content.y, content.w, content.h)
        self._immClip = nil
        local scrollVal = math.clamp(self._imm.Scroll[openName] or 0, 0, math.max(total - content.h, 0))
        self._imm.Scroll[openName] = scrollVal
        if total > content.h then
            local trackH = content.h
            local thumbH = math.max(trackH * (content.h / total), 24)
            local thumbY = content.y + (trackH - thumbH) * (scrollVal / math.max(total - content.h, 1))
            self:_immRect(pos.x + pw - 7, content.y, 4, trackH, dimOf(theme.Text), 0.5, true)
            self:_immRect(pos.x + pw - 7, thumbY, 4, thumbH, accent, 0.9, true)
        end
    end
end

function DawnlightUI:_drawImGuiLayout(vp)
    local theme = self.Theme or FALLBACK_THEME
    local accent, accent2, panel = theme.Accent, theme.Accent2, theme.Panel
    local imm = self._imm
    local W = math.clamp(self._imm.WinSize.w, 480, math.max(vp.X - 20, 480))
    local H = math.clamp(self._imm.WinSize.h, 320, math.max(vp.Y - 20, 320))
    local pos = imm.WinPos
    pos.x = math.clamp(pos.x, 0, math.max(vp.X - W, 0))
    pos.y = math.clamp(pos.y, 0, math.max(vp.Y - H, 0))

    self:_immRect(pos.x, pos.y, W, H, panel, 0.88, true)
    self:_immRect(pos.x, pos.y, W, H, accent2, 0.65, false, 1)
    -- Title bar with segmented accent beam.
    self:_immRect(pos.x, pos.y, W, 32, Color3.fromRGB(16, 16, 26), 0.95, true)
    for i = 1, 3 do
        self:_immRect(pos.x + (i - 1) * (W / 3), pos.y + 30, W / 3 - 3, 2, accent:Lerp(accent2, (i - 1) / 2), 1, true)
    end
    -- Logo diamond in the title bar.
    do
        local lc = Vector2.new(pos.x + 17, pos.y + 16)
        local la = self.MotionEnabled and tick() * 0.7 or 0.7
        local lpts = {}
        for i = 1, 4 do
            local a = la + (i - 1) * math.pi / 2
            lpts[i] = lc + Vector2.new(math.cos(a) * 7, math.sin(a) * 7)
        end
        for i = 1, 4 do
            self:_immLine(lpts[i].X, lpts[i].Y, lpts[i % 4 + 1].X, lpts[i % 4 + 1].Y, accent, 1, 0.95)
        end
    end
    self:_immText(self.Title .. " — ImGui", pos.x + 32, pos.y + 8, accent, 14, false)
    -- Resize grip (bottom-right corner shards).
    local gripX, gripY = pos.x + W - 18, pos.y + H - 18
    self:_immLine(gripX, gripY + 14, gripX + 14, gripY, accent, 1, 0.85)
    self:_immLine(gripX + 6, gripY + 14, gripX + 14, gripY + 6, accent, 1, 0.6)
    self:_immRegion(gripX - 4, gripY - 4, 24, 24, function(mx, my)
        self._imm.WinResize = { OffX = pos.x + W - mx, OffY = pos.y + H - my }
    end)
    self:_immRegion(pos.x, pos.y, W - 40, 32, function(mx, my)
        self._imm.WinDrag = { OffX = mx - pos.x, OffY = my - pos.y }
    end)
    self:_immText("X", pos.x + W - 20, pos.y + 8, accent2, 14, true)
    self:_immRegion(pos.x + W - 40, pos.y, 40, 32, function()
        self._imm.Visible = false
        self.Built = false
    end)

    -- Sidebar tabs.
    local activeTab = imm.ActiveTab or (self._tabOrder[1] and self._tabOrder[1].Name)
    imm.ActiveTab = activeTab
    for i, tab in ipairs(self._tabOrder) do
        local ty = pos.y + 44 + (i - 1) * 36
        local active = tab.Name == activeTab
        if active then
            self:_immRect(pos.x + 8, ty, 144, 30, dimOf(accent), 0.5, true)
            self:_immRect(pos.x + 8, ty, 3, 30, accent, 1, true)
        end
        self:_immText(tabIcon(tab.Name) .. tab.Name, pos.x + 20, ty + 8, active and accent or dimOf(theme.Text), 13, false)
        local tabName = tab.Name
        self:_immRegion(pos.x + 8, ty, 144, 30, function() self._imm.ActiveTab = tabName end)
    end
    self:_immLine(pos.x + 160, pos.y + 40, pos.x + 160, pos.y + H - 10, dimOf(theme.Text), 1, 0.6)

    local tab = activeTab and self._tabs[activeTab]
    if tab then
        local content = { x = pos.x + 172, y = pos.y + 44, w = W - 188, h = H - 60 }
        self._immClip = content
        local total = self:_drawSections(tab, content.x, content.y, content.w, content.h)
        self._immClip = nil
        local scrollVal = math.clamp(self._imm.Scroll[tab.Name] or 0, 0, math.max(total - content.h, 0))
        self._imm.Scroll[tab.Name] = scrollVal
        if total > content.h then
            local thumbH = math.max(content.h * (content.h / total), 24)
            local thumbY = content.y + (content.h - thumbH) * (scrollVal / math.max(total - content.h, 1))
            self:_immRect(pos.x + W - 11, content.y, 4, content.h, dimOf(theme.Text), 0.5, true)
            self:_immRect(pos.x + W - 11, thumbY, 4, thumbH, accent, 0.9, true)
        end
    end
end

function DawnlightUI:_drawImmediate(vp)
    self._immFrame = { l = 0, s = 0, t = 0, regions = {} }
    if self.Backend == "Drop" then
        self:_drawDropLayout(vp)
    else
        self:_drawImGuiLayout(vp)
    end
    self:_immFinish()
end

-- Keybind list panel (bottom-left; lazy pools, throttled text refresh).
function DawnlightUI:_updateBindPanel(vp, theme)
    if not self.ShowBinds then
        if self._bindPool then
            trySet(self._bindPool.Bg, "Visible", false)
            for _, t in ipairs(self._bindPool.Lines) do trySet(t, "Visible", false) end
        end
        return
    end
    local now = tick()
    if now - (self._bindTimer or 0) < 0.3 and self._bindPool then return end
    self._bindTimer = now
    if not self._bindPool then
        local pool = { Bg = self:_nd("Square"), Lines = {} }
        trySet(pool.Bg, "Filled", true)
        trySet(pool.Bg, "Color", Color3.fromRGB(10, 10, 18))
        for i = 1, 12 do
            local t = self:_nd("Text")
            trySet(t, "Outline", true)
            trySet(t, "Size", 12)
            pool.Lines[i] = t
        end
        self._bindPool = pool
    end
    local pool = self._bindPool
    local binds = {}
    for _, spec in ipairs(self._specs) do
        if spec.Kind == "Bind" and spec.Key then
            table.insert(binds, { Label = spec.Label, Key = self.Values[spec.Key] })
        end
    end
    local count = math.min(#binds, 11)
    local x, w, lineH = 16, 240, 16
    local h = (count + 1) * lineH + 10
    local y = vp.Y - h - 16
    trySet(pool.Bg, "Position", Vector2.new(x, y))
    trySet(pool.Bg, "Size", Vector2.new(w, h))
    trySet(pool.Bg, "Transparency", 0.55)
    trySet(pool.Bg, "Visible", true)
    trySet(pool.Lines[1], "Text", "BINDS")
    trySet(pool.Lines[1], "Color", theme.Accent)
    trySet(pool.Lines[1], "Position", Vector2.new(x + 10, y + 5))
    trySet(pool.Lines[1], "Visible", true)
    for i = 1, 12 do
        local line = pool.Lines[i]
        if i > 1 and (i - 1) <= count then
            local b = binds[i - 1]
            trySet(line, "Text", string.format("%s  [%s]", b.Label, self:_keyName(b.Key)))
            trySet(line, "Color", theme.Text)
            trySet(line, "Position", Vector2.new(x + 10, y + 5 + (i - 1) * lineH))
            trySet(line, "Visible", true)
        elseif i > 1 then
            trySet(line, "Visible", false)
        end
    end
end

-- Boot splash (Dawnlight Beta branding): full-screen shade, rising sun
-- diamond, DAWNLIGHT wordmark + BETA badge, segmented progress bar.
-- ~2.4s, eased in/out; created lazily, hidden forever after finishing.
function DawnlightUI:_updateSplash(vp, theme)
    if not self.SplashEnabled or self._splashDone then
        if self._splash and not self._splashDone then
            for _, o in pairs(self._splash) do
                if type(o) == "table" and o.Remove == nil then
                    for _, oo in ipairs(o) do trySet(oo, "Visible", false) end
                else
                    trySet(o, "Visible", false)
                end
            end
            self._splashDone = true
        end
        return
    end
    local DUR = 2.4
    local age = tick() - self._splashBorn
    if age >= DUR then
        self._splashDone = true
        if self._splash then
            for _, o in pairs(self._splash) do
                if type(o) == "table" and o.Remove == nil then
                    for _, oo in ipairs(o) do trySet(oo, "Visible", false) end
                else
                    trySet(o, "Visible", false)
                end
            end
        end
        return
    end
    if not self._splash then
        local S = {
            Bg = self:_nd("Square"),
            Title = self:_nd("Text"),
            BetaBadge = self:_nd("Square"),
            BetaText = self:_nd("Text"),
            Sub = self:_nd("Text"),
            BarBg = self:_nd("Square"),
            BarFill = self:_nd("Square"),
            Diamond = {},
            Rays = {}
        }
        trySet(S.Bg, "Filled", true)
        trySet(S.Bg, "Color", Color3.fromRGB(8, 8, 14))
        trySet(S.Title, "Center", true)
        trySet(S.Title, "Outline", true)
        trySet(S.Title, "Size", 34)
        trySet(S.BetaText, "Center", true)
        trySet(S.BetaText, "Outline", true)
        trySet(S.BetaText, "Size", 13)
        trySet(S.Sub, "Center", true)
        trySet(S.Sub, "Size", 13)
        trySet(S.BarBg, "Filled", true)
        trySet(S.BarFill, "Filled", true)
        trySet(S.BetaBadge, "Filled", false)
        for i = 1, 4 do
            S.Diamond[i] = self:_nd("Line")
            S.Rays[i] = self:_nd("Line")
        end
        self._splash = S
    end
    local S = self._splash
    local prog = math.clamp(age / DUR, 0, 1)
    local fadeIn = math.clamp(age / 0.35, 0, 1)
    local fadeOut = math.clamp((DUR - age) / 0.5, 0, 1)
    local alpha = math.min(fadeIn, fadeOut)
    local cx, cy = vp.X / 2, vp.Y / 2 - 30
    local easeT = self.MotionEnabled and math.clamp(age / 0.6, 0, 1) or 1
    local ease = 1 - (1 - easeT) * (1 - easeT)
    local scale = 0.55 + 0.45 * ease
    local version = (self._core and self._core.Version) or "0.3.0-beta"

    trySet(S.Bg, "Position", Vector2.new(0, 0))
    trySet(S.Bg, "Size", vp)
    trySet(S.Bg, "Transparency", alpha * 0.94)
    trySet(S.Bg, "Visible", true)

    local center = Vector2.new(cx, cy - 46)
    local R = 26 * scale
    local baseA = self.MotionEnabled and tick() * 0.8 or 0.8
    local pts = {}
    for i = 1, 4 do
        local a = baseA + (i - 1) * math.pi / 2
        pts[i] = center + Vector2.new(math.cos(a) * R, math.sin(a) * R)
    end
    for i = 1, 4 do
        setLine(S.Diamond[i], pts[i], pts[i % 4 + 1], theme.Accent, 2, alpha)
        local ra = baseA + (i - 1) * math.pi / 2 + math.pi / 4
        local dir = Vector2.new(math.cos(ra), math.sin(ra))
        setLine(S.Rays[i], center + dir * (R + 6), center + dir * (R + 18), theme.Accent2, 1, alpha * 0.8)
    end

    trySet(S.Title, "Text", "DAWNLIGHT")
    trySet(S.Title, "Position", Vector2.new(cx, cy))
    trySet(S.Title, "Color", theme.Accent)
    trySet(S.Title, "Transparency", alpha)
    trySet(S.Title, "Visible", true)

    local badgeX, badgeY = cx + 118 * scale, cy + 4
    trySet(S.BetaBadge, "Position", Vector2.new(badgeX, badgeY))
    trySet(S.BetaBadge, "Size", Vector2.new(58, 20))
    trySet(S.BetaBadge, "Color", theme.Accent2)
    trySet(S.BetaBadge, "Transparency", alpha)
    trySet(S.BetaBadge, "Visible", true)
    trySet(S.BetaText, "Text", "BETA")
    trySet(S.BetaText, "Position", Vector2.new(badgeX + 29, badgeY + 3))
    trySet(S.BetaText, "Color", theme.Accent2)
    trySet(S.BetaText, "Transparency", alpha)
    trySet(S.BetaText, "Visible", true)

    trySet(S.Sub, "Text", "v" .. version .. "  —  a light in the darkness")
    trySet(S.Sub, "Position", Vector2.new(cx, cy + 42))
    trySet(S.Sub, "Color", theme.Text)
    trySet(S.Sub, "Transparency", alpha * 0.8)
    trySet(S.Sub, "Visible", true)

    local barW = 300
    trySet(S.BarBg, "Position", Vector2.new(cx - barW / 2, cy + 72))
    trySet(S.BarBg, "Size", Vector2.new(barW, 6))
    trySet(S.BarBg, "Color", dimOf(theme.Text))
    trySet(S.BarBg, "Transparency", alpha * 0.7)
    trySet(S.BarBg, "Visible", true)
    trySet(S.BarFill, "Position", Vector2.new(cx - barW / 2, cy + 72))
    trySet(S.BarFill, "Size", Vector2.new(barW * prog, 6))
    trySet(S.BarFill, "Color", theme.Accent)
    trySet(S.BarFill, "Transparency", alpha)
    trySet(S.BarFill, "Visible", true)
end

function DawnlightUI:Notify(title, msg, duration)
    duration = duration or 4
    table.insert(self._notifications, {
        Title = tostring(title or "DAWNLIGHT"),
        Msg = tostring(msg or ""):sub(1, 64),
        Created = tick(),
        Duration = duration,
        Expires = tick() + duration
    })
    if #self._notifications > 5 then
        table.remove(self._notifications, 1)
    end
end

--------------------------------------------------------------------------------
-- Tabs / sections / controls (specs are stored; Build() materializes ImGui)
--------------------------------------------------------------------------------
function DawnlightUI:Tab(name)
    if self._tabs[name] then return self._tabs[name] end
    local tab = { Name = name, UI = self, Sections = {}, _order = {} }
    local ui = self

    function tab:Section(secName)
        if self.Sections[secName] then return self.Sections[secName] end
        local section = { Name = secName, Tab = self }
        table.insert(self._order, section)
        self.Sections[secName] = section

        local function addSpec(spec)
            spec.Tab = tab.Name
            spec.Section = secName
            table.insert(ui._specs, spec)
            if spec.Key then
                ui._specByKey[spec.Key] = spec
                if ui.Values[spec.Key] == nil then
                    ui.Values[spec.Key] = spec.Default
                end
            end
            ui:_regFeature(spec.Kind .. ": " .. (spec.Label or spec.Key or "?"))
            return {
                Key = spec.Key,
                Spec = spec,
                Get = function() return ui.Values[spec.Key] end,
                Set = function(v) ui:_setValue(spec.Key, v, true) end
            }
        end

        function section:AddToggle(key, label, default, callback)
            return addSpec({ Kind = "Toggle", Key = key, Label = label, Default = default == true, Callback = callback })
        end
        function section:AddSlider(key, label, min, max, default, callback)
            return addSpec({ Kind = "SliderFloat", Key = key, Label = label, Min = min, Max = max, Default = default or 0, Callback = callback })
        end
        function section:AddSliderInt(key, label, min, max, default, callback)
            return addSpec({ Kind = "SliderInt", Key = key, Label = label, Min = min, Max = max, Default = default or 0, Callback = callback })
        end
        function section:AddDropdown(key, label, options, default, callback)
            return addSpec({ Kind = "Dropdown", Key = key, Label = label, Options = options, Default = default or options[1], Callback = callback })
        end
        function section:AddColorpicker(key, label, defaultColor, callback)
            return addSpec({ Kind = "ColorPicker", Key = key, Label = label, Default = defaultColor or Color3.new(1, 1, 1), Callback = callback })
        end
        function section:AddInput(key, label, default, callback)
            return addSpec({ Kind = "Input", Key = key, Label = label, Default = default or "", Callback = callback })
        end
        function section:AddBind(key, label, defaultKey, callback)
            return addSpec({ Kind = "Bind", Key = key, Label = label, Default = defaultKey, Callback = callback })
        end
        function section:AddButton(label, callback)
            return addSpec({ Kind = "Button", Label = label, Callback = callback })
        end
        function section:AddText(text)
            return addSpec({ Kind = "Text", Label = text })
        end
        return section
    end

    self._tabs[name] = tab
    table.insert(self._tabOrder, tab)
    self:_regFeature("Tab: " .. name)
    return tab
end

function DawnlightUI:_setValue(key, value, fireCallback)
    self.Values[key] = value
    local spec = self._specByKey[key]
    if spec and fireCallback and spec.Callback then
        pcall(function() return spec.Callback(value) end)
    end
end

function DawnlightUI:Get(key)
    return self.Values[key]
end

function DawnlightUI:Set(key, value)
    self:_setValue(key, value, true)
    self:_scheduleRebuild()
    return value
end

function DawnlightUI:_scheduleRebuild()
    if self._rebuildPending or self._destroyed then return end
    self._rebuildPending = true
    task.delay(0.08, function()
        self._rebuildPending = false
        if self.Built and not self._destroyed then self:Build() end
    end)
end

--------------------------------------------------------------------------------
-- ImGui materialization
--------------------------------------------------------------------------------
-- Backend dispatch: Standard = REAL ImGui window; Drop = draggable
-- collapsible category panels; ImGui = Iris-style sidebar window.
-- Drop/ImGui share the immediate-mode Drawing engine below.
function DawnlightUI:Build()
    if self._destroyed then return false end
    if self.Backend == "Drop" or self.Backend == "ImGui" then
        if self.Window then
            pcall(function() self.Window:destroy() end)
            self.Window = nil
        end
        self.Built = true
        if self._imm then self._imm.Visible = true end
        return true
    end
    return self:_buildStandard()
end

function DawnlightUI:SetBackend(name)
    if name ~= "Standard" and name ~= "Drop" and name ~= "ImGui" then return false end
    if self.Backend == name and self.Built then return true end
    self.Backend = name
    if self.Window then
        pcall(function() self.Window:destroy() end)
        self.Window = nil
    end
    self.Built = false
    self:_regFeature("Backend: " .. name)
    self:Notify("DAWNLIGHT UI", "Menu style: " .. name)
    return self:Build()
end

function DawnlightUI:GetBackend()
    return self.Backend
end

function DawnlightUI:SetBackgroundFX(mode)
    self.BackgroundFX = mode or "None"
    if self.BackgroundFX ~= "None" then
        self:_regFeature("BackgroundFX: " .. self.BackgroundFX)
    end
    return self.BackgroundFX
end

function DawnlightUI:_buildStandard()
    if not imgui or not imgui.create then
        self.Built = false
        return false
    end
    if self.Window then
        pcall(function() self.Window:destroy() end)
        self.Window = nil
    end
    local win = nil
    local ok, err = pcall(function() win = imgui.create(self.Title) end)
    if not ok or not win then
        warn("[DawnlightUI] imgui.create failed:", err)
        return false
    end
    self.Window = win
    local ui = self

    local function appendControl(w, spec)
        if spec.Kind == "Toggle" then
            w:Checkbox(spec.Label, ui.Values[spec.Key] == true, function(v) ui:_setValue(spec.Key, v == true, true) end)
        elseif spec.Kind == "SliderFloat" then
            w:SliderFloat(spec.Label, tonumber(ui.Values[spec.Key]) or spec.Default, spec.Min, spec.Max, function(v) ui:_setValue(spec.Key, v, true) end)
        elseif spec.Kind == "SliderInt" then
            w:SliderInt(spec.Label, math.floor(tonumber(ui.Values[spec.Key]) or spec.Default), spec.Min, spec.Max, function(v) ui:_setValue(spec.Key, math.floor(v), true) end)
        elseif spec.Kind == "ColorPicker" then
            local c = ui.Values[spec.Key]
            if type(c) ~= "Color3" then c = spec.Default end
            w:ColorPicker(spec.Label, c.R, c.G, c.B, 1, function(r, g, b)
                ui:_setValue(spec.Key, Color3.new(r, g, b), true)
            end)
        elseif spec.Kind == "Input" then
            w:InputText(spec.Label, tostring(ui.Values[spec.Key] or spec.Default), function(t) ui:_setValue(spec.Key, t, true) end)
        elseif spec.Kind == "Button" then
            w:Button(spec.Label, function()
                if spec.Callback then pcall(function() return spec.Callback() end) end
            end)
        elseif spec.Kind == "Text" then
            w:Text(spec.Label)
        elseif spec.Kind == "Dropdown" then
            local current = tostring(ui.Values[spec.Key] or spec.Default)
            w:CollapsingHeader(spec.Label .. "  [" .. current .. "]", function(dw)
                for _, opt in ipairs(type(spec.Options) == "function" and spec.Options() or spec.Options) do
                    local marker = (tostring(opt) == current) and "◆ " or "○ "
                    local value = opt
                    dw:Button(marker .. tostring(opt), function()
                        ui:_setValue(spec.Key, value, true)
                        ui:_scheduleRebuild()
                    end)
                end
            end)
        elseif spec.Kind == "Bind" then
            local keyName = ui._binding and ui._binding.Key == spec.Key and "press a key…" or ui:_keyName(ui.Values[spec.Key])
            w:Button(spec.Label .. "  [" .. keyName .. "]", function()
                ui._binding = { Key = spec.Key, Spec = spec }
                ui:Notify("DAWNLIGHT", "Press any key to bind " .. spec.Label)
            end)
        end
    end

    win:Text(self.Title .. "  //  " .. self.ThemeName .. " theme")
    win:Text("RightCtrl toggles this window")
    win:Separator()

    for _, tab in ipairs(self._tabOrder) do
        win:CollapsingHeader(tab.Name, function(tabWin)
            for _, section in ipairs(tab._order) do
                tabWin:Text("— " .. section.Name .. " —")
                tabWin:Separator()
                for _, spec in ipairs(self._specs) do
                    if spec.Tab == tab.Name and spec.Section == section.Name then
                        appendControl(tabWin, spec)
                    end
                end
            end
        end)
    end

    self.Built = true
    return true
end

function DawnlightUI:Hide()
    if self.Backend == "Drop" or self.Backend == "ImGui" then
        if self._imm then self._imm.Visible = false end
        self.Built = false
        self:_hideImmediatePools()
        return
    end
    if self.Window then
        pcall(function() self.Window:destroy() end)
        self.Window = nil
    end
    self.Built = false
end

function DawnlightUI:Show()
    return self:Build()
end

--------------------------------------------------------------------------------
-- Theme / ESP link / config / webhook helpers
--------------------------------------------------------------------------------
function DawnlightUI:SetTheme(name)
    self.ThemeName = name or "Dawn"
    if self._core and self._core.GetTheme then
        local ok, theme = pcall(function() return self._core:GetTheme(self.ThemeName) end)
        if ok and theme then self.Theme = theme end
    end
    if self.ESP and self.ESP.Settings and self.Theme.EspPalette then
        self.ESP.Settings.Palette = self.Theme.EspPalette
    end
    self:Notify("DAWNLIGHT THEME", self.ThemeName .. " applied")
    self:_scheduleRebuild()
    return self.Theme
end

function DawnlightUI:SetESP(esp)
    self.ESP = esp
    if esp and esp.Settings and self.Theme.EspPalette then
        esp.Settings.Palette = self.Theme.EspPalette
    end
    return self
end

function DawnlightUI:SetPreviewVisible(visible) self.PreviewVisible = visible == true end
function DawnlightUI:SetPlayerListVisible(visible) self.PlayerListVisible = visible == true end
function DawnlightUI:SetServerInfoVisible(visible) self.ServerInfoVisible = visible == true end
function DawnlightUI:SetWatermarkVisible(visible) self.WatermarkVisible = visible == true end
function DawnlightUI:SetMotionEnabled(enabled) self.MotionEnabled = enabled == true end
function DawnlightUI:SetSplashEnabled(enabled)
    self.SplashEnabled = enabled == true
    if self.SplashEnabled then
        self._splashBorn = tick()
        self._splashDone = false
    end
end
function DawnlightUI:SetShowBinds(visible) self.ShowBinds = visible == true end
function DawnlightUI:SetSearchQuery(query) self.SearchQuery = tostring(query or "") end

function DawnlightUI:CollectValues()
    local out = {}
    for key, value in pairs(self.Values) do out[key] = value end
    return out
end

function DawnlightUI:SaveConfig(name)
    if not self._core or not self._core.ConfigSave then return false end
    local ok = self._core:ConfigSave(name, self:CollectValues())
    self:Notify("DAWNLIGHT CONFIG", (ok and "Saved '" .. name .. "'") or "Save failed")
    return ok
end

function DawnlightUI:LoadConfig(name)
    if not self._core or not self._core.ConfigLoad then return false end
    local data, err = self._core:ConfigLoad(name)
    if not data then
        self:Notify("DAWNLIGHT CONFIG", "Load failed: " .. tostring(err))
        return false
    end
    for key, value in pairs(data) do
        if self._specByKey[key] then
            self:_setValue(key, value, true)
        end
    end
    self:_scheduleRebuild()
    self:Notify("DAWNLIGHT CONFIG", "Loaded '" .. name .. "'")
    return true
end

function DawnlightUI:Webhook(url, title, msg)
    if self._core and self._core.Webhook then
        return self._core:Webhook(url, title, msg, self.Theme.Accent)
    end
    return false
end

-- Convenience: standard Config tab controls (name input + save/load/list).
function DawnlightUI:AddConfigControls(section)
    section:AddInput("Config.Name", "Config Name", "default")
    section:AddButton("Save Config", function() self:SaveConfig(tostring(self.Values["Config.Name"] or "default")) end)
    section:AddButton("Load Config", function() self:LoadConfig(tostring(self.Values["Config.Name"] or "default")) end)
    section:AddButton("List Configs", function()
        if self._core and self._core.ConfigList then
            local names = self._core:ConfigList()
            self:Notify("DAWNLIGHT CONFIGS", #names > 0 and table.concat(names, ", ") or "(none)")
        end
    end)
    section:AddButton("Reload UI", function() self:Build() end)
end

function DawnlightUI:Destroy()
    self._destroyed = true
    self:Hide()
    if self._renderConn then pcall(function() self._renderConn:Disconnect() end) end
    if self._inputConn then pcall(function() self._inputConn:Disconnect() end) end
    if self._moveConn then pcall(function() self._moveConn:Disconnect() end) end
    if self._endConn then pcall(function() self._endConn:Disconnect() end) end
    if self._textConn then pcall(function() self._textConn:Disconnect() end) end
    if self._wheelFwdConn then pcall(function() self._wheelFwdConn:Disconnect() end) end
    if self._wheelBwdConn then pcall(function() self._wheelBwdConn:Disconnect() end) end
    self:_hideImmediatePools()
    for _, obj in ipairs(self._drawings) do
        trySet(obj, "Visible", false)
        if obj.Remove then pcall(function() obj:Remove() end) end
    end
    self._drawings = {}
end

return DawnlightUI
