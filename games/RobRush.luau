--[[
================================================================================
  DAWNLIGHT x ROB RUSH  (Polsia Studio heist/loot game — first supported title)
  --------------------------------------------------------------------------------
  Grounded in the live game loop: start from your trailer in Looty Sands,
  cross to the stores, rob jewelry cases and locked safes without overfilling
  your bag, then lose the police and make the getaway.

  This module is pure configuration + discovery on top of the generic libs:
    * UI Lib    -> Player / Visuals / Loot & World / Misc tabs
    * ESP Lib   -> player ESP (10 variants per type) + object ESP targets
    * Core      -> anti-AFK, server hop, webhook, server info, player list

  Discovery is name-pattern based (workspace descendants matched against
  loot/safe/store/vehicle/police keywords) because instance names vary
  between builds; tune LOOT_KEYWORDS below per build. Auto-loot fires
  ProximityPrompts in range via REAL's fireproximityprompt when available.
================================================================================
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer

local RobRush = { _targets = {}, _ctx = nil }

local LOOT_KEYWORDS = {
    Loot = {"Jewel", "Loot", "Cash", "Money", "Register", "Gold", "Gem", "Watch", "Necklace", "Ring", "Chain"},
    Safe = {"Safe", "Vault"},
    Store = {"Store", "Shop", "Jewelry", "Pawn"},
    Police = {"Police", "Cop", "Officer"},
    Vehicle = {"Vehicle", "Car", "Truck", "Van", "Sedan", "Coupe"}
}

local function classify(inst)
    local name = inst.Name or ""
    local function matches(list)
        for _, kw in ipairs(list) do
            if name:lower():find(kw:lower(), 1, true) then return true end
        end
        return false
    end
    -- VehicleSeat is the authoritative vehicle test.
    if inst:IsA("Model") then
        local seat = nil
        pcall(function() seat = inst:FindFirstChildOfClass("VehicleSeat") end)
        if seat then return "Vehicle" end
    end
    -- Your Looty Sands trailer is home base, not loot (name contains "Loot").
    if name:lower():find("trailer", 1, true) then return nil end
    if matches(LOOT_KEYWORDS.Safe) then return "Safe" end
    if matches(LOOT_KEYWORDS.Police) then return "Police" end
    if matches(LOOT_KEYWORDS.Loot) then return "Loot" end
    if matches(LOOT_KEYWORDS.Store) then return "Store" end
    if matches(LOOT_KEYWORDS.Vehicle) then return "Vehicle" end
    return nil
end

local function kindEnabled(ui, kind)
    local key = "RobRush.ESP." .. kind
    local v = ui and ui.Values[key]
    if v == nil then return true end
    return v == true
end

local function getRoot(char)
    return char and char:FindFirstChild("HumanoidRootPart")
end

local LOOT_DEFAULTS = {
    Loot = {"Jewel", "Loot", "Cash", "Money", "Register", "Gold", "Gem", "Watch", "Necklace", "Ring", "Chain"},
    Safe = {"Safe", "Vault"},
    Store = {"Store", "Shop", "Jewelry", "Pawn"},
    Police = {"Police", "Cop", "Officer"},
    Vehicle = {"Vehicle", "Car", "Truck", "Van", "Sedan", "Coupe"}
}
local function parseKwList(str, defaults)
    if type(str) ~= "string" or str == "" then return defaults end
    local out = {}
    for w in str:gmatch("[^,]+") do
        local t = w:gsub("^%s+", ""):gsub("%s+$", "")
        if t ~= "" then table.insert(out, t) end
    end
    if #out == 0 then return defaults end
    return out
end

function RobRush:ScanLoot()
    local ctx = self._ctx
    if not ctx or not ctx.ESP then return 0 end
    local ui = ctx.UI
    -- Customizable discovery keywords (Loot tab inputs; defaults otherwise).
    LOOT_KEYWORDS.Loot = parseKwList(ui and ui.Values["RobRush.Keywords.Loot"], LOOT_DEFAULTS.Loot)
    LOOT_KEYWORDS.Safe = parseKwList(ui and ui.Values["RobRush.Keywords.Safe"], LOOT_DEFAULTS.Safe)
    LOOT_KEYWORDS.Store = parseKwList(ui and ui.Values["RobRush.Keywords.Store"], LOOT_DEFAULTS.Store)
    LOOT_KEYWORDS.Police = parseKwList(ui and ui.Values["RobRush.Keywords.Police"], LOOT_DEFAULTS.Police)
    LOOT_KEYWORDS.Vehicle = parseKwList(ui and ui.Values["RobRush.Keywords.Vehicle"], LOOT_DEFAULTS.Vehicle)
    local added = 0
    local inspected = 0
    local MAX_INSPECT = 6000
    local registered = {}
    for inst, kind in pairs(self._targets) do
        if inst.Parent == nil or not kindEnabled(ui, kind) then
            ctx.ESP:RemoveObjectTarget(inst)
            self._targets[inst] = nil
        else
            registered[inst] = true
        end
    end

    local ok, descendants = pcall(function() return workspace:GetDescendants() end)
    if not ok or not descendants then return 0 end
    -- Remember home (trailer) position for Auto-Return even though trailers
    -- are excluded from loot targets.
    for _, inst in ipairs(descendants) do
        if (inst:IsA("Model") or inst:IsA("BasePart")) and inst.Name and inst.Name:lower():find("trailer", 1, true) then
            local p = nil
            pcall(function()
                if inst:IsA("BasePart") then p = inst.Position else p = inst:GetPivot().Position end
            end)
            if p then self._homePos = p end
            break
        end
    end

    for _, inst in ipairs(descendants) do
        inspected = inspected + 1
        if inspected > MAX_INSPECT then break end
        if inst:IsA("Model") or inst:IsA("BasePart") then
            local kind = classify(inst)
            local vehicleBlocked = kind == "Vehicle" and ui and ui.Values["RobRush.Vehicle." .. (inst.Name or "")] == false
            if kind and not vehicleBlocked and kindEnabled(ui, kind) and not registered[inst] then
                -- Skip parts whose ancestor model is already a target.
                local ancestorRegistered = false
                local p = inst.Parent
                while p and p ~= workspace do
                    if registered[p] then ancestorRegistered = true break end
                    p = p.Parent
                end
                if not ancestorRegistered then
                    local label = kind .. ": " .. (inst.Name or kind)
                    if ctx.ESP:AddObjectTarget(inst, kind, label) then
                        self._targets[inst] = kind
                        registered[inst] = true
                        added = added + 1
                    end
                end
            end
        end
    end
    return added
end

function RobRush:GetTargets()
    return self._targets
end

--------------------------------------------------------------------------------
-- Bag HUD + Loot GPS (module-local Drawing objects, pooled)
--------------------------------------------------------------------------------
local function newText()
    local ok, t = pcall(function() return Drawing.new("Text") end)
    if not ok or not t then t = { Visible = false, Remove = function() end } end
    t.Visible = false
    t.Outline = true
    t.Size = 14
    return t
end
local function newLine()
    local ok, l = pcall(function() return Drawing.new("Line") end)
    if not ok or not l then l = { Visible = false, Remove = function() end } end
    l.Visible = false
    l.Thickness = 2
    return l
end

local BagLines, GpsLine, GpsText, AlertText, FovCircle
local ShotTracers = {}
local function ensureHud()
    if BagLines then return end
    BagLines = { newText(), newText(), newText() }
    GpsLine = newLine()
    GpsText = newText()
    AlertText = newText()
    AlertText.Size = 18
    local okFov, fov = pcall(function() return Drawing.new("Circle") end)
    if okFov and fov then
        fov.Visible = false
        fov.Filled = false
        fov.Thickness = 1
        FovCircle = fov
    end
    for i = 1, 8 do
        ShotTracers[i] = { Line = newLine(), From = nil, To = nil, Expires = 0 }
    end
end

-- Bag contents: Rob Rush exposes inventory as the RRInv player attribute
-- (comma-separated item keys). Falls back to backpack Tool instances.
local function countBagItems()
    local items = {}
    local invStr = nil
    pcall(function() invStr = LocalPlayer:GetAttribute("RRInv") end)
    if type(invStr) == "string" and invStr ~= "" then
        for name in invStr:gmatch("[^,]+") do
            local trimmed = name:gsub("^%s+", ""):gsub("%s+$", "")
            if trimmed ~= "" then table.insert(items, trimmed) end
        end
        return items
    end
    local function collect(container)
        if container then
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("Tool") then table.insert(items, child.Name) end
            end
        end
    end
    collect(LocalPlayer:FindFirstChild("Backpack"))
    collect(LocalPlayer.Character)
    return items
end

local function updateBagHud(ui)
    ensureHud()
    local show = ui and ui.Values["RobRush.BagHUD"] == true
    if not show then
        for _, l in ipairs(BagLines) do l.Visible = false end
        return
    end
    local items = countBagItems()
    local cam = workspace.CurrentCamera
    local y = cam.ViewportSize.Y - 110
    BagLines[1].Text = "BAG: " .. #items .. " item(s)"
    BagLines[1].Color = Color3.fromRGB(255, 195, 60)
    BagLines[1].Position = Vector2.new(18, y)
    BagLines[1].Visible = true
    local listing = #items > 0 and table.concat(items, ", "):sub(1, 72) or "(empty — leave room for the good stuff)"
    BagLines[2].Text = listing
    BagLines[2].Color = Color3.fromRGB(240, 238, 245)
    BagLines[2].Position = Vector2.new(18, y + 18)
    BagLines[2].Visible = true
    -- Line 3: armor (RRArmor attribute) + first numeric leaderstat (cash/score).
    local extras = {}
    local armor = nil
    pcall(function() armor = tonumber(LocalPlayer:GetAttribute("RRArmor")) end)
    if armor then table.insert(extras, "Armor " .. math.floor(armor)) end
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    if leaderstats then
        for _, stat in ipairs(leaderstats:GetChildren()) do
            if stat:IsA("IntValue") or stat:IsA("NumberValue") then
                table.insert(extras, stat.Name .. " " .. tostring(stat.Value))
                break
            end
        end
    end
    if #extras > 0 then
        BagLines[3].Text = table.concat(extras, "  •  ")
        BagLines[3].Color = Color3.fromRGB(140, 220, 255)
        BagLines[3].Position = Vector2.new(18, y + 38)
        BagLines[3].Size = 13
        BagLines[3].Visible = true
    else
        BagLines[3].Visible = false
    end
end

local function updateGps(ui)
    ensureHud()
    local show = ui and ui.Values["RobRush.GPS"] == true
    if not show then
        GpsLine.Visible = false
        GpsText.Visible = false
        return
    end
    local char = LocalPlayer.Character
    local root = getRoot(char)
    if not root then GpsLine.Visible = false GpsText.Visible = false return end
    local wantCategory = ui.Values["RobRush.GPS.Category"] or "Any"
    local best, bestDist, bestPos = nil, math.huge, nil
    for inst, kind in pairs(RobRush._targets) do
        if wantCategory == "Any" or wantCategory == kind then
            local ok, pos = pcall(function()
                if inst:IsA("BasePart") then return inst.Position end
                return inst:GetPivot().Position
            end)
            if ok and pos then
                local d = (pos - root.Position).Magnitude
                if d < bestDist then best, bestDist, bestPos = inst, d, pos end
            end
        end
    end
    if not best then GpsLine.Visible = false GpsText.Visible = false return end
    local cam = workspace.CurrentCamera
    local sp = cam:WorldToViewportPoint(bestPos)
    local target = Vector2.new(sp.X, sp.Y)
    -- Clamp into the screen so off-screen targets still point somewhere sane.
    local vp = cam.ViewportSize
    target = Vector2.new(math.clamp(target.X, 40, vp.X - 40), math.clamp(target.Y, 60, vp.Y - 40))
    local origin = Vector2.new(vp.X / 2, vp.Y)
    GpsLine.From = origin
    GpsLine.To = target
    GpsLine.Color = Color3.fromRGB(255, 195, 60)
    GpsLine.Transparency = 0.85
    GpsLine.Visible = true
    GpsText.Text = (RobRush._targets[best] or "Target") .. " • " .. math.floor(bestDist) .. " studs"
    GpsText.Position = target + Vector2.new(0, -18)
    GpsText.Color = Color3.fromRGB(255, 195, 60)
    GpsText.Visible = true
end

--------------------------------------------------------------------------------
-- Auto-loot: fire ProximityPrompts on nearby registered targets
--------------------------------------------------------------------------------
local _promptCooldown = setmetatable({}, {__mode = "k"})
local function updateAutoLoot(ui)
    if not (ui and ui.Values["RobRush.AutoLoot"] == true) then return end
    local radius = tonumber(ui.Values["RobRush.AutoLoot.Radius"]) or 25
    local char = LocalPlayer.Character
    local root = getRoot(char)
    if not root then return end
    local now = tick()
    for inst in pairs(RobRush._targets) do
        local okDesc = pcall(function()
            for _, prompt in ipairs(inst:GetDescendants()) do
                if prompt:IsA("ProximityPrompt") and prompt.Enabled then
                    local promptPos = prompt.Parent and prompt.Parent.Position or root.Position
                    if (promptPos - root.Position).Magnitude <= radius then
                        if not _promptCooldown[prompt] or now - _promptCooldown[prompt] > 0.75 then
                            _promptCooldown[prompt] = now
                            if fireproximityprompt then
                                fireproximityprompt(prompt)
                            else
                                pcall(function() prompt:InputHoldBegan() end)
                            end
                        end
                    end
                end
            end
        end)
        if not okDesc then end
    end
end

--------------------------------------------------------------------------------
-- Movement: speed / jump / fly / noclip
--------------------------------------------------------------------------------
local FlyState = { BodyVelocity = nil, BodyGyro = nil, Conn = nil }
local function setFly(enabled, speed)
    local char = LocalPlayer.Character
    local root = getRoot(char)
    if not root then return end
    if enabled and not FlyState.BodyVelocity then
        local bv = Instance.new("BodyVelocity")
        bv.MaxForce = Vector3.new(100000, 100000, 100000)
        bv.Velocity = Vector3.new(0, 0, 0)
        bv.Parent = root
        local bg = Instance.new("BodyGyro")
        bg.MaxTorque = Vector3.new(100000, 100000, 100000)
        bg.PD = true
        bg.Parent = root
        FlyState.BodyVelocity = bv
        FlyState.BodyGyro = bg
        FlyState.Conn = RunService.RenderStepped:Connect(function()
            if not FlyState.BodyVelocity then return end
            local c = LocalPlayer.Character
            local r = getRoot(c)
            local hum = c and c:FindFirstChildOfClass("Humanoid")
            if not r or not FlyState.BodyVelocity.Parent then return end
            local cam = workspace.CurrentCamera
            FlyState.BodyGyro.CFrame = cam.CFrame
            local move = Vector3.new(0, 0, 0)
            local spd = tonumber(speed) or 50
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then move = move + cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then move = move - cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then move = move - cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then move = move + cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.E) then move = move + Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.Q) then move = move - Vector3.new(0, 1, 0) end
            FlyState.BodyVelocity.Velocity = (move.Magnitude > 0) and (move.Unit * spd) or Vector3.new(0, 0, 0)
            if hum then hum.PlatformStand = true end
        end)
    elseif not enabled and FlyState.BodyVelocity then
        if FlyState.Conn then FlyState.Conn:Disconnect() FlyState.Conn = nil end
        FlyState.BodyVelocity:Destroy()
        FlyState.BodyGyro:Destroy()
        FlyState.BodyVelocity = nil
        FlyState.BodyGyro = nil
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.PlatformStand = false end
    end
end

local NoclipConn = nil
local NoclipOriginals = setmetatable({}, {__mode = "k"})
local function setNoclip(enabled)
    if enabled and not NoclipConn then
        NoclipConn = RunService.Stepped:Connect(function()
            local char = LocalPlayer.Character
            if char then
                for _, part in ipairs(char:GetDescendants()) do
                    if part:IsA("BasePart") then
                        if NoclipOriginals[part] == nil then NoclipOriginals[part] = part.CanCollide end
                        part.CanCollide = false
                    end
                end
            end
        end)
    elseif not enabled and NoclipConn then
        NoclipConn:Disconnect()
        NoclipConn = nil
        for part, original in pairs(NoclipOriginals) do
            pcall(function() part.CanCollide = original end)
            NoclipOriginals[part] = nil
        end
    end
end

local MovementOriginal = setmetatable({}, {__mode = "k"})
local function applyMovement(ui)
    if not ui.Values["RobRush.Speed.Enabled"] and not ui.Values["RobRush.Jump.Enabled"] and not next(MovementOriginal) then return end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local speedOn = ui.Values["RobRush.Speed.Enabled"] == true
    local jumpOn = ui.Values["RobRush.Jump.Enabled"] == true
    local original = MovementOriginal[hum]
    if not original and not speedOn and not jumpOn then return end
    if not original then original = {} MovementOriginal[hum] = original end
    if speedOn then
        if original.Speed == nil then original.Speed = hum.WalkSpeed end
        hum.WalkSpeed = tonumber(ui.Values["RobRush.Speed"]) or original.Speed
    elseif original.Speed ~= nil then
        hum.WalkSpeed = original.Speed
        original.Speed = nil
    end
    pcall(function()
        if jumpOn then
            if original.Jump == nil then original.Jump = hum.JumpPower end
            hum.JumpPower = tonumber(ui.Values["RobRush.Jump"]) or original.Jump
        elseif original.Jump ~= nil then
            hum.JumpPower = original.Jump
            original.Jump = nil
        end
    end)
    if not next(original) then MovementOriginal[hum] = nil end
end

--------------------------------------------------------------------------------
-- v2 systems: teleports, auto-rob, material chams, sky, aimbot, cars, tracers
--------------------------------------------------------------------------------
local function targetPosOf(inst)
    local pos = nil
    pcall(function()
        if inst:IsA("BasePart") then pos = inst.Position else pos = inst:GetPivot().Position end
    end)
    return pos
end

local function tpTo(pos, yOffset)
    local char = LocalPlayer.Character
    local root = getRoot(char)
    if not root or not pos then return false end
    local ok = pcall(function()
        root.CFrame = CFrame.new(pos + Vector3.new(0, yOffset or 4, 0))
    end)
    return ok
end

local function nearestTarget(wantKind)
    local char = LocalPlayer.Character
    local root = getRoot(char)
    if not root then return nil, nil, math.huge, nil end
    local best, bestPos, bestDist, bestKind = nil, nil, math.huge, nil
    for inst, kind in pairs(RobRush._targets) do
        if wantKind == "Any" or wantKind == kind then
            local pos = targetPosOf(inst)
            if pos then
                local d = (pos - root.Position).Magnitude
                if d < bestDist then best, bestPos, bestDist, bestKind = inst, pos, d, kind end
            end
        end
    end
    return best, bestPos, bestDist, bestKind
end

local WaypointPos = nil
local function bringLootToPlayer()
    local char = LocalPlayer.Character
    local root = getRoot(char)
    if not root then return 0 end
    local moved, idx = 0, 0
    for inst in pairs(RobRush._targets) do
        pcall(function()
            for _, desc in ipairs(inst:GetDescendants()) do
                if moved >= 50 then break end
                if desc:IsA("BasePart") and not desc.Anchored then
                    idx = idx + 1
                    local a = idx * 0.7
                    local offset = Vector3.new(math.cos(a) * 4, 3 + (idx % 3), math.sin(a) * 4)
                    if pcall(function() desc.CFrame = CFrame.new(root.Position + offset) end) then
                        moved = moved + 1
                    end
                end
            end
        end)
    end
    return moved
end

local PromptOriginals = {}
local function setInstantPrompts(enabled)
    for inst in pairs(RobRush._targets) do
        pcall(function()
            for _, prompt in ipairs(inst:GetDescendants()) do
                if prompt:IsA("ProximityPrompt") then
                    if enabled then
                        if PromptOriginals[prompt] == nil then PromptOriginals[prompt] = prompt.HoldDuration end
                        prompt.HoldDuration = 0
                    elseif PromptOriginals[prompt] ~= nil then
                        prompt.HoldDuration = PromptOriginals[prompt]
                    end
                end
            end
        end)
    end
    if not enabled then PromptOriginals = {} end
end

-- Material chams (character part Material/Color swaps, fully restorable).
local MAT_PRESETS = {
    Galaxy = { Material = Enum.Material.Neon, Color = Color3.fromRGB(150, 90, 255) },
    Glass = { Material = Enum.Material.Glass, Color = Color3.fromRGB(190, 230, 255) },
    Triangles = { Material = Enum.Material.ForceField, Color = Color3.fromRGB(80, 255, 220) },
    Neon = { Material = Enum.Material.Neon, Color = Color3.fromRGB(60, 220, 255) },
    Ice = { Material = Enum.Material.Ice, Color = Color3.fromRGB(205, 242, 255) },
    Water = { Material = Enum.Material.Water, Color = Color3.fromRGB(60, 170, 255) },
    Marble = { Material = Enum.Material.Marble, Color = Color3.fromRGB(245, 245, 245) },
    Gold = { Material = Enum.Material.Metal, Color = Color3.fromRGB(255, 200, 40) },
    Silver = { Material = Enum.Material.Metal, Color = Color3.fromRGB(210, 217, 230) },
    Lava = { Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 90, 20) },
    Matrix = { Material = Enum.Material.Neon, Color = Color3.fromRGB(40, 255, 90) },
    Slime = { Material = Enum.Material.Plastic, Color = Color3.fromRGB(110, 255, 80) },
    Snow = { Material = Enum.Material.Snow, Color = Color3.fromRGB(250, 252, 255) }
}
local MatOriginals = setmetatable({}, { __mode = "k" })
local function restoreMaterialChams()
    for part, orig in pairs(MatOriginals) do
        pcall(function()
            part.Material = orig.Material
            part.Color = orig.Color
        end)
    end
    MatOriginals = setmetatable({}, { __mode = "k" })
end
local function applyMaterialChams(ui)
    local enabled = ui.Values["RobRush.MatChams"] == true
    local mode = ui.Values["RobRush.MatChams.Mode"] or "Normal"
    local preset = MAT_PRESETS[mode]
    if not enabled or not preset then
        if next(MatOriginals) ~= nil then restoreMaterialChams() end
        return
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            for _, part in ipairs(player.Character:GetDescendants()) do
                if part:IsA("BasePart") then
                    if not MatOriginals[part] then
                        MatOriginals[part] = { Material = part.Material, Color = part.Color }
                    end
                    pcall(function()
                        part.Material = preset.Material
                        if preset.Color then part.Color = preset.Color end
                    end)
                end
            end
        end
    end
end

-- Sky / fog / fullbright.
local SKY_PRESETS = {
    Day = { ClockTime = 14, Brightness = 2, Ambient = Color3.fromRGB(190, 200, 220), Outdoor = Color3.fromRGB(200, 210, 230), FogColor = Color3.fromRGB(200, 215, 235), FogStart = 200, FogEnd = 1200 },
    Night = { ClockTime = 0.2, Brightness = 1, Ambient = Color3.fromRGB(50, 55, 80), Outdoor = Color3.fromRGB(60, 65, 95), FogColor = Color3.fromRGB(25, 28, 45), FogStart = 100, FogEnd = 800 },
    Sunset = { ClockTime = 18.2, Brightness = 2, Ambient = Color3.fromRGB(220, 160, 140), Outdoor = Color3.fromRGB(235, 170, 150), FogColor = Color3.fromRGB(240, 180, 155), FogStart = 150, FogEnd = 1000 },
    Dawn = { ClockTime = 6.8, Brightness = 2, Ambient = Color3.fromRGB(215, 180, 175), Outdoor = Color3.fromRGB(230, 195, 185), FogColor = Color3.fromRGB(235, 205, 190), FogStart = 150, FogEnd = 1100 },
    Storm = { ClockTime = 15, Brightness = 1, Ambient = Color3.fromRGB(95, 100, 115), Outdoor = Color3.fromRGB(105, 110, 125), FogColor = Color3.fromRGB(110, 115, 130), FogStart = 60, FogEnd = 500 },
    Blood = { ClockTime = 18.6, Brightness = 1.5, Ambient = Color3.fromRGB(150, 60, 60), Outdoor = Color3.fromRGB(165, 70, 65), FogColor = Color3.fromRGB(170, 60, 55), FogStart = 80, FogEnd = 700 },
    Toxic = { ClockTime = 13, Brightness = 2, Ambient = Color3.fromRGB(150, 200, 120), Outdoor = Color3.fromRGB(160, 215, 130), FogColor = Color3.fromRGB(150, 210, 130), FogStart = 80, FogEnd = 650 },
    Galaxy = { ClockTime = 0, Brightness = 1.2, Ambient = Color3.fromRGB(90, 70, 160), Outdoor = Color3.fromRGB(100, 80, 175), FogColor = Color3.fromRGB(35, 25, 80), FogStart = 100, FogEnd = 900 },
    Christmas = { ClockTime = 12, Brightness = 2.5, Ambient = Color3.fromRGB(230, 240, 255), Outdoor = Color3.fromRGB(240, 248, 255), FogColor = Color3.fromRGB(235, 245, 255), FogStart = 250, FogEnd = 1400 },
    Void = { ClockTime = 0, Brightness = 0.4, Ambient = Color3.fromRGB(20, 20, 25), Outdoor = Color3.fromRGB(15, 15, 20), FogColor = Color3.fromRGB(5, 5, 8), FogStart = 10, FogEnd = 220 }
}
local FOG_COLORS = {
    White = Color3.fromRGB(255, 255, 255), Red = Color3.fromRGB(255, 40, 40),
    Green = Color3.fromRGB(60, 255, 90), Blue = Color3.fromRGB(60, 120, 255),
    Cyan = Color3.fromRGB(60, 255, 255), Magenta = Color3.fromRGB(255, 60, 255),
    Yellow = Color3.fromRGB(255, 235, 80), Orange = Color3.fromRGB(255, 150, 40),
    Purple = Color3.fromRGB(170, 80, 255), Pink = Color3.fromRGB(255, 150, 200),
    Black = Color3.fromRGB(10, 10, 10)
}
local SkyOriginals = nil
local SkyApplied = false
local function captureSkyOriginals()
    if SkyOriginals then return end
    SkyOriginals = {}
    pcall(function()
        SkyOriginals.Brightness = Lighting.Brightness
        SkyOriginals.ClockTime = Lighting.ClockTime
        SkyOriginals.Ambient = Lighting.Ambient
        SkyOriginals.OutdoorAmbient = Lighting.OutdoorAmbient
        SkyOriginals.FogColor = Lighting.FogColor
        SkyOriginals.FogStart = Lighting.FogStart
        SkyOriginals.FogEnd = Lighting.FogEnd
    end)
end
local function applySky(ui)
    local anyOn = ui.Values["RobRush.Sky.Enabled"] == true
        or ui.Values["RobRush.Fullbright"] == true
        or ui.Values["RobRush.CustomFog"] == true
    if not anyOn then
        if SkyApplied and SkyOriginals then
            pcall(function()
                Lighting.Brightness = SkyOriginals.Brightness
                Lighting.ClockTime = SkyOriginals.ClockTime
                Lighting.Ambient = SkyOriginals.Ambient
                Lighting.OutdoorAmbient = SkyOriginals.OutdoorAmbient
                Lighting.FogColor = SkyOriginals.FogColor
                Lighting.FogStart = SkyOriginals.FogStart
                Lighting.FogEnd = SkyOriginals.FogEnd
            end)
            SkyApplied = false
        end
        return
    end
    captureSkyOriginals()
    SkyApplied = true
    local preset = SKY_PRESETS[ui.Values["RobRush.Sky.Preset"] or "Day"]
    if ui.Values["RobRush.Sky.Enabled"] == true and preset then
        pcall(function()
            Lighting.ClockTime = preset.ClockTime
            Lighting.Brightness = preset.Brightness
            Lighting.Ambient = preset.Ambient
            Lighting.OutdoorAmbient = preset.Outdoor
            Lighting.FogColor = preset.FogColor
            Lighting.FogStart = preset.FogStart
            Lighting.FogEnd = preset.FogEnd
        end)
    end
    if ui.Values["RobRush.Fullbright"] == true then
        pcall(function()
            Lighting.Brightness = 3
            Lighting.Ambient = Color3.fromRGB(255, 255, 255)
            Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
        end)
    end
    if ui.Values["RobRush.CustomFog"] == true then
        local fogColor = FOG_COLORS[ui.Values["RobRush.CustomFog.Color"] or "White"] or Color3.new(1, 1, 1)
        local fogDist = tonumber(ui.Values["RobRush.CustomFog.Distance"]) or 800
        pcall(function()
            Lighting.FogColor = fogColor
            Lighting.FogStart = 0
            Lighting.FogEnd = fogDist
        end)
    end
end

-- Aimbot (camera-space lock; FOV circle; wall check; role filters).
local function keyHeldFor(ui, settingKey)
    local key = ui.Values[settingKey]
    if key == nil then return false end
    if RobRush._held and RobRush._held[key] then return true end
    local s = tostring(key)
    if s:find("MouseButton", 1, true) then
        local ok, v = pcall(function() return UserInputService:IsMouseButtonPressed(key) end)
        return ok and v == true
    end
    local ok, v = pcall(function() return UserInputService:IsKeyDown(key) end)
    return ok and v == true
end

local function aimFocus(ui)
    local cam = workspace.CurrentCamera
    if not cam then return Vector2.new(0, 0) end
    if ui.Values["RobRush.Aim.Mode"] == "Mouse" then
        local ok, pos = pcall(function() return UserInputService:GetMouseLocation() end)
        if ok and pos then return pos end
    end
    return Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
end

local function aimRadius(values, cam)
    local radius = values["RobRush.Aim.FOV"] or 120
    if not values["RobRush.Aim.Dynamic"] then return radius end
    local halfAngle = math.rad(math.clamp(cam.FieldOfView, 1, 120) / 2)
    return math.clamp(radius * math.tan(math.rad(35)) / math.tan(halfAngle), 1, cam.ViewportSize.Magnitude)
end

local function findAimPart(ui, previous)
    local cam = workspace.CurrentCamera
    local char = LocalPlayer.Character
    local root = getRoot(char)
    if not cam or not root then return nil end
    local ctx = RobRush._ctx
    local focus = aimFocus(ui)
    local fovPx = aimRadius(ui.Values, cam)
    local bias = (ui.Values["RobRush.Aim.Sticky"] or 0) / 100
    local maxDist = tonumber(ui.Values["RobRush.Aim.MaxDistance"]) or 600
    local partMode = ui.Values["RobRush.Aim.Part"] or "Head"
    local roleFilter = ui.Values["RobRush.Aim.Targets"] or "Any"
    local wallCheck = ui.Values["RobRush.Aim.WallCheck"] == true
    local bestPart, bestScore = nil, math.huge
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local role = "Civilian"
            if roleFilter ~= "Any" and ctx and ctx.ESP and ctx.ESP.GetPlayerRole then
                local okR, r = pcall(function() return ctx.ESP.GetPlayerRole(player) end)
                if okR and r then role = r end
            end
            local roleOk = roleFilter == "Any"
                or (roleFilter == "Criminals" and role == "Criminal")
                or (roleFilter == "Police" and role == "Police")
                or (roleFilter == "Civilians" and role == "Civilian")
            local pChar = player.Character
            local pHum = pChar and pChar:FindFirstChildOfClass("Humanoid")
            local knockedSkip = ui.Values["RobRush.Aim.SkipKnocked"] == true and ctx and ctx.ESP and ctx.ESP.IsKnocked and ctx.ESP.IsKnocked(player)
            if roleOk and not knockedSkip and pChar and pHum and pHum.Health > 0 then
                local candidates = {}
                if partMode == "Head" then
                    candidates = { pChar:FindFirstChild("Head") }
                elseif partMode == "Torso" then
                    candidates = { pChar:FindFirstChild("UpperTorso") or pChar:FindFirstChild("Torso") }
                else
                    candidates = {
                        pChar:FindFirstChild("Head"),
                        pChar:FindFirstChild("UpperTorso") or pChar:FindFirstChild("Torso"),
                        pChar:FindFirstChild("HumanoidRootPart")
                    }
                end
                for _, part in pairs(candidates) do
                    if part then
                        local dist = (part.Position - root.Position).Magnitude
                        if dist <= maxDist then
                            local sp, onScreen = cam:WorldToViewportPoint(part.Position)
                            if onScreen then
                                local screenDist = (Vector2.new(sp.X, sp.Y) - focus).Magnitude
                                local score = screenDist * (part == previous and (1 - bias) or 1)
                                if screenDist <= fovPx and score < bestScore then
                                    local blocked = false
                                    if wallCheck then
                                        local okHit, hit = pcall(function()
                                            local params = RaycastParams.new()
                                            params.FilterType = Enum.RaycastFilterType.Exclude
                                            local ignore = { pChar }
                                            if char then table.insert(ignore, char) end
                                            params.FilterDescendantsInstances = ignore
                                            return workspace:Raycast(cam.CFrame.Position, part.Position - cam.CFrame.Position, params)
                                        end)
                                        blocked = okHit and hit ~= nil
                                    end
                                    if not blocked then
                                        bestPart, bestScore = part, score
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return bestPart
end

-- HvH extras: hitbox expander, fake angle, cosmetics (skin/colour changer).
local TriggerState = { Last = 0 }
local HitboxOriginals = setmetatable({}, { __mode = "k" })
local function applyHitboxExpander(ui)
    local enabled = ui.Values["RobRush.HitboxExpander"] == true
    if not enabled and not next(HitboxOriginals) then return end
    local scale = tonumber(ui.Values["RobRush.Hitbox.Scale"]) or 2
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local char = player.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if root then
                if enabled then
                    if not HitboxOriginals[root] then HitboxOriginals[root] = root.Size end
                    pcall(function() root.Size = Vector3.new(4 * scale, 5 * scale, 4 * scale) end)
                elseif HitboxOriginals[root] then
                    local orig = HitboxOriginals[root]
                    pcall(function() root.Size = orig end)
                    HitboxOriginals[root] = nil
                end
            end
        end
    end
end

local function applyFakeAngle(ui)
    if ui.Values["RobRush.FakeAngle"] ~= true then return end
    if not keyHeldFor(ui, "RobRush.FakeAngle.Key") then return end
    local root = getRoot(LocalPlayer.Character)
    local cam = workspace.CurrentCamera
    if not root or not cam then return end
    local deg = tonumber(ui.Values["RobRush.FakeAngle.Degrees"]) or 90
    pcall(function()
        local pos = root.Position
        root.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(deg), 0)
    end)
end

local CosmeticOriginals = setmetatable({}, { __mode = "k" })
local function applyCosmetics(ui)
    local skinOn = ui.Values["RobRush.SkinChanger"] == true
    local colorOn = ui.Values["RobRush.ColorChanger"] == true
    if not skinOn and not colorOn then
        if next(CosmeticOriginals) ~= nil then
            for part, orig in pairs(CosmeticOriginals) do
                pcall(function()
                    if orig.Material then part.Material = orig.Material end
                    if orig.Color then part.Color = orig.Color end
                end)
            end
            CosmeticOriginals = setmetatable({}, { __mode = "k" })
        end
        return
    end
    local char = LocalPlayer.Character
    if not char then return end
    local skinPreset = MAT_PRESETS[ui.Values["RobRush.Skin.Mode"] or "Normal"]
    local colorMode = ui.Values["RobRush.Color.Mode"] or "Rainbow"
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            local isToolPart = false
            local ancestor = part.Parent
            while ancestor and ancestor ~= char do
                if ancestor:IsA("Tool") then isToolPart = true break end
                ancestor = ancestor.Parent
            end
            if CosmeticOriginals[part] == nil then
                local om, oc = nil, nil
                pcall(function() om = part.Material end)
                pcall(function() oc = part.Color end)
                CosmeticOriginals[part] = { Material = om, Color = oc }
            end
            if skinOn and isToolPart and skinPreset then
                pcall(function()
                    part.Material = skinPreset.Material
                    if skinPreset.Color then part.Color = skinPreset.Color end
                end)
            end
            if colorOn and not isToolPart then
                local col = nil
                if colorMode == "Rainbow" then
                    col = Color3.fromHSV((tick() * 0.25) % 1, 0.8, 1)
                elseif colorMode == "Gold" then
                    col = Color3.fromRGB(255, 200, 40)
                elseif colorMode == "Mono" then
                    col = Color3.fromRGB(240, 240, 240)
                elseif MAT_PRESETS[colorMode] then
                    col = MAT_PRESETS[colorMode].Color
                end
                if col then
                    pcall(function() part.Color = col end)
                end
            end
        end
    end
end

local previousPart, previewDot
local function response(smooth, frames)
    return 1 - (1 - 1 / math.max(smooth, 1)) ^ frames
end

local function leadPoint(values, part)
    local horizontal = values["RobRush.Aim.Prediction"] / 100
    local vertical = values["RobRush.Aim.SplitLead"] and values["RobRush.Aim.Vertical"] / 100 or horizontal
    if horizontal == 0 and vertical == 0 then return part.Position end
    local velocity = part.AssemblyLinearVelocity
    if not velocity then return part.Position end
    return part.Position + Vector3.new(velocity.X * horizontal, velocity.Y * vertical, velocity.Z * horizontal)
end

local function updateAimbot(ui, dt)
    if previewDot and previewDot.Visible then previewDot.Visible = false end
    if ui.Visible or not ui.Values["RobRush.Aimbot"] or not workspace.CurrentCamera then
        previousPart = nil
        if FovCircle and FovCircle.Visible then FovCircle.Visible = false end
        return
    end
    ensureHud()
    local cam = workspace.CurrentCamera
    local held = ui.Values["RobRush.Aim.Activation"] == "Always" or keyHeldFor(ui, "RobRush.Aim.Key")
    if FovCircle then
        local show = ui.Values["RobRush.Aim.ShowFOV"] == true and (held or not ui.Values["RobRush.Aim.HeldOnly"])
        FovCircle.Visible = show
        if show then
            FovCircle.Position = aimFocus(ui)
            FovCircle.Radius = aimRadius(ui.Values, cam)
            FovCircle.Color = ui.Values["RobRush.Aim.UseAccent"] and ui.Theme.Accent or ui.Values["RobRush.Aim.Color"]
            FovCircle.Thickness = ui.Values["RobRush.Aim.Width"]
            FovCircle.Transparency = ui.Values["RobRush.Aim.Opacity"] / 100
        end
    end
    if not held then previousPart = nil return end
    local part = findAimPart(ui, previousPart)
    previousPart = part
    if not part then return end
    local values = ui.Values
    local mode = values["RobRush.Aim.Response"]
    local aimPos = mode == "Point preview" and part.Position or leadPoint(values, part)
    if mode == "Point preview" or mode == "Lead preview" then
        local point, visible = cam:WorldToViewportPoint(aimPos)
        if visible then
            if not previewDot then
                local ok, dot = pcall(function() return Drawing.new("Circle") end)
                if not ok or not dot then return end
                previewDot = dot
                dot.Filled, dot.Radius = true, 4
            end
            previewDot.Color = values["RobRush.Aim.UseAccent"] and ui.Theme.Accent or values["RobRush.Aim.Color"]
            previewDot.Position = Vector2.new(point.X, point.Y)
            previewDot.Visible = true
        end
        return
    end
    local frames = values["RobRush.Aim.Normalize"] and math.clamp(dt, 0, 0.1) * 60 or 1
    local alpha = response(values["RobRush.Aim.Smooth"], frames)
    local current = cam.CFrame
    if (aimPos - current.Position).Magnitude < 0.001 then return end
    local desired = CFrame.lookAt(current.Position, aimPos)
    if mode == "Split axis" then
        local pitch, yaw = current:ToOrientation()
        local nextPitch, nextYaw = desired:ToOrientation()
        local turn = (nextYaw - yaw + math.pi) % (2 * math.pi) - math.pi
        local tilt = (nextPitch - pitch) * response(values["RobRush.Aim.Pitch"], frames)
        cam.CFrame = CFrame.new(current.Position) * CFrame.fromOrientation(pitch + tilt, yaw + turn * alpha, 0)
    elseif mode == "Instant" then
        cam.CFrame = desired
    else
        cam.CFrame = current:Lerp(desired, alpha)
    end
    -- Triggerbot: fire while locked, rate-limited.
    if ui.Values["RobRush.Triggerbot"] == true then
        local rate = tonumber(ui.Values["RobRush.Triggerbot.Rate"]) or 8
        if tick() - TriggerState.Last >= 1 / math.max(rate, 1) then
            TriggerState.Last = tick()
            pcall(function() if mouse1click then mouse1click() end end)
        end
    end
end

-- Car features: fast, fly (key-held), noclip (key-held).
local CarState = { Seat = nil, SpeedOrig = nil, FlyBV = nil, FlyBG = nil, WasNoclip = false }
local function carRoot(seat)
    local model = seat and seat.Parent
    if not model then return seat end
    local pp = nil
    pcall(function() pp = model.PrimaryPart end)
    return pp or seat
end
local function applyCarFeatures(ui)
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local seat = nil
    pcall(function() seat = hum.SeatPart end)
    if not seat then
        if CarState.FlyBV then
            pcall(function() CarState.FlyBV:Destroy() CarState.FlyBG:Destroy() end)
            CarState.FlyBV, CarState.FlyBG = nil, nil
        end
        return
    end
    if ui.Values["RobRush.CarFast"] == true then
        if CarState.Seat ~= seat then
            CarState.Seat = seat
            pcall(function() CarState.SpeedOrig = seat.MaxSpeed end)
        end
        pcall(function()
            seat.MaxSpeed = tonumber(ui.Values["RobRush.CarFast.Speed"]) or 120
            seat.Torque = math.max(seat.Torque or 0, 200)
        end)
    elseif CarState.Seat == seat and CarState.SpeedOrig ~= nil then
        pcall(function() seat.MaxSpeed = CarState.SpeedOrig end)
    end

    local rootPart = carRoot(seat)
    local flyHeld = ui.Values["RobRush.CarFly"] == true and keyHeldFor(ui, "RobRush.CarFly.Key")
    if flyHeld and rootPart then
        if not CarState.FlyBV then
            local bv = Instance.new("BodyVelocity")
            bv.MaxForce = Vector3.new(100000, 100000, 100000)
            bv.Parent = rootPart
            local bg = Instance.new("BodyGyro")
            bg.MaxTorque = Vector3.new(100000, 100000, 100000)
            bg.Parent = rootPart
            CarState.FlyBV, CarState.FlyBG = bv, bg
        end
        local cam = workspace.CurrentCamera
        local move = Vector3.new(0, 0, 0)
        local spd = tonumber(ui.Values["RobRush.CarFly.Speed"]) or 80
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move = move + cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move = move - cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move = move - cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move = move + cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.E) then move = move + Vector3.new(0, 1, 0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.Q) then move = move - Vector3.new(0, 1, 0) end
        pcall(function()
            CarState.FlyBG.CFrame = cam.CFrame
            CarState.FlyBV.Velocity = move.Magnitude > 0 and move.Unit * spd or Vector3.new(0, 0, 0)
        end)
    elseif CarState.FlyBV then
        pcall(function() CarState.FlyBV:Destroy() CarState.FlyBG:Destroy() end)
        CarState.FlyBV, CarState.FlyBG = nil, nil
    end

    local nocHeld = ui.Values["RobRush.CarNoclip"] == true and keyHeldFor(ui, "RobRush.CarNoclip.Key")
    local vehicle = seat.Parent
    if nocHeld and vehicle then
        for _, desc in ipairs(vehicle:GetDescendants()) do
            if desc:IsA("BasePart") then desc.CanCollide = false end
        end
        CarState.WasNoclip = true
    elseif CarState.WasNoclip and vehicle then
        for _, desc in ipairs(vehicle:GetDescendants()) do
            if desc:IsA("BasePart") then desc.CanCollide = true end
        end
        CarState.WasNoclip = false
    end
end

-- Shot tracers: watch local Tools, draw a fading gold line camera->hit.
local ShotHooked = setmetatable({}, { __mode = "k" })
local function fireShotTracer(fromPos, toPos)
    ensureHud()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local a, aOn = cam:WorldToViewportPoint(fromPos)
    local b, bOn = cam:WorldToViewportPoint(toPos)
    if not aOn or not bOn then return end
    local slot = ShotTracers[1]
    for _, s in ipairs(ShotTracers) do
        if s.Expires < slot.Expires then slot = s end
    end
    slot.From = Vector2.new(a.X, a.Y)
    slot.To = Vector2.new(b.X, b.Y)
    slot.Expires = tick() + 0.6
end
local function updateShotTracers(ui)
    ensureHud()
    local enabled = ui.Values["RobRush.ShotTracers"] == true
    for _, slot in ipairs(ShotTracers) do
        if enabled and slot.From and tick() < slot.Expires then
            slot.Line.From = slot.From
            slot.Line.To = slot.To
            slot.Line.Color = Color3.fromRGB(255, 190, 60)
            slot.Line.Transparency = math.clamp((slot.Expires - tick()) / 0.6, 0, 1)
            slot.Line.Visible = true
        else
            slot.Line.Visible = false
        end
    end
end
local function hookShotTools()
    local char = LocalPlayer.Character
    if not char then return end
    for _, tool in ipairs(char:GetChildren()) do
        if tool:IsA("Tool") and tool.Activated and not ShotHooked[tool] then
            ShotHooked[tool] = tool.Activated:Connect(function()
                local ui = RobRush._ctx and RobRush._ctx.UI
                if not ui or ui._destroyed or not ui:Get("RobRush.ShotTracers") then return end
                local cam = workspace.CurrentCamera
                if not cam then return end
                local origin = cam.CFrame.Position
                local dir = cam.CFrame.LookVector
                local hitPos = origin + dir * 600
                pcall(function()
                    local params = RaycastParams.new()
                    params.FilterType = Enum.RaycastFilterType.Exclude
                    params.FilterDescendantsInstances = { char }
                    local hit = workspace:Raycast(origin, dir * 600, params)
                    if hit then hitPos = hit.Position end
                end)
                local fromPos = origin + dir * 5
                pcall(function()
                    local handle = tool:FindFirstChild("Handle")
                    if handle then fromPos = handle.Position end
                end)
                fireShotTracer(fromPos, hitPos)
            end)
        end
    end
end

-- Police proximity alert (+ optional webhook, throttled).
local PoliceAlertState = { LastWebhook = 0 }
local function updatePoliceAlert(ui)
    if not ui.Values["RobRush.PoliceAlert"] and not AlertText then return end
    ensureHud()
    local cam = workspace.CurrentCamera
    if not cam then return end
    if ui.Values["RobRush.PoliceAlert"] ~= true then
        AlertText.Visible = false
        return
    end
    local radius = tonumber(ui.Values["RobRush.PoliceAlert.Radius"]) or 150
    local _, _, dist = nearestTarget("Police")
    if dist <= radius then
        AlertText.Text = "POLICE NEARBY — " .. math.floor(dist) .. " studs"
        AlertText.Position = Vector2.new(cam.ViewportSize.X / 2, 132)
        AlertText.Color = Color3.fromRGB(255, 60, 60)
        AlertText.Transparency = 0.65 + 0.35 * math.sin(tick() * 6)
        AlertText.Visible = true
        local url = ui.Values["RobRush.Webhook.URL"]
        local ctx = RobRush._ctx
        if url and url ~= "" and tick() - PoliceAlertState.LastWebhook > 60 and ctx and ctx.Core then
            PoliceAlertState.LastWebhook = tick()
            ctx.Core:Webhook(url, "Police nearby", "Rob Rush: police within " .. math.floor(dist) .. " studs.", Color3.fromRGB(255, 60, 60))
        end
    else
        AlertText.Visible = false
    end
end

local function snapToolEquipped()
    local char = LocalPlayer.Character
    if not char then return false end
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") then return true end
    end
    return false
end
local function updateCameraSnap(ui)
    if ui.Visible or not ui.Values["RobRush.CameraSnap"] then return end
    if not keyHeldFor(ui, "RobRush.Snap.Key") or not snapToolEquipped() then return end
    local pressed = false
    pcall(function() pressed = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end)
    if not pressed then return end
    local part = findAimPart(ui)
    if not part then return end
    pcall(function()
        local cam = workspace.CurrentCamera
        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, part.Position)
    end)
end

--------------------------------------------------------------------------------
-- Init: builds every tab/control and starts the module loop
--------------------------------------------------------------------------------
function RobRush:Init(ctx)
    self._ctx = ctx
    local ui, esp, core = ctx.UI, ctx.ESP, ctx.Core
    self._held = {}
    local function record(input, down)
        local key = input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode or input.UserInputType
        if key then self._held[key] = down or nil end
    end
    self._inputConnections = {
        UserInputService.InputBegan:Connect(function(input)
            if not ui.Visible then record(input, true) end
        end),
        UserInputService.InputEnded:Connect(function(input) record(input, false) end),
    }
    pcall(function()
        table.insert(self._inputConnections, UserInputService.WindowFocusReleased:Connect(function()
            self._held = {}
        end))
    end)
    local variants = esp and esp:GetVariants() or {}

    local function feature(name)
        if core and core.RegisterFeature then pcall(function() core:RegisterFeature(name, "RobRush") end) end
    end

    local function applyRobPreset(presetName)
        if presetName == "Heist" then
            if esp then
                esp.Settings.BoxStyle = "Galaxy"
                esp.Settings.Palette = "Galaxy"
                esp.Settings.TracerStyle = "Spiral"
                esp.Settings.RadarEnabled = true
                esp.Settings.WingsEnabled = true
            end
            ui:Set("RobRush.AutoRob", true)
            ui:Set("RobRush.InstantPrompts", true)
            ui:Set("RobRush.GPS", true)
            ui:Set("RobRush.BagHUD", true)
            ui:Set("ESP.Radar.Enabled", true)
        elseif presetName == "Stealth" then
            if esp then
                esp.Settings.LODEnabled = true
                esp.Settings.DistanceFade = true
                esp.Settings.TracerESP = false
                esp.Settings.SkeletonESP = false
                esp.Settings.RadarEnabled = false
            end
            ui:Set("RobRush.AutoRob", false)
            ui:Set("ESP.LOD", true)
        elseif presetName == "Collector" then
            if esp then
                esp.Settings.ObjectBoxStyle = "Wireframe"
                esp.Settings.RadarEnabled = true
                esp.Settings.RadarShowLoot = true
            end
            ui:Set("RobRush.GPS.Category", "Safe")
            ui:Set("RobRush.AutoLoot", true)
            ui:Set("RobRush.BagHUD", true)
        end
        if ui.Notify then ui:Notify("ROB RUSH", presetName .. " preset applied") end
    end

    -- Player tab -------------------------------------------------------------
    local playerSec = ui:Tab("Player"):Section("Movement")
    playerSec:AddSlider("RobRush.Speed", "WalkSpeed", 16, 250, 16, function() applyMovement(ui) end)
    playerSec:AddToggle("RobRush.Speed.Enabled", "Enable WalkSpeed", false, function() applyMovement(ui) end)
    playerSec:AddSlider("RobRush.Jump", "JumpPower", 50, 300, 50, function() applyMovement(ui) end)
    playerSec:AddToggle("RobRush.Jump.Enabled", "Enable JumpPower", false, function() applyMovement(ui) end)
    playerSec:AddToggle("RobRush.Fly", "Fly (WASD + Q/E)", false, function(v) setFly(v, ui.Values["RobRush.Fly.Speed"] or 50) end)
    playerSec:AddSlider("RobRush.Fly.Speed", "Fly Speed", 10, 300, 50, function(v) if ui.Values["RobRush.Fly"] then setFly(true, v) end end)
    playerSec:AddToggle("RobRush.Noclip", "Noclip", false, function(v) setNoclip(v) end)

    -- Aimbot (camera-space lock-on) -------------------------------------------
    local aimTab = ui:Tab("Aimbot")
    local aimSec = aimTab:Section("01   /   Camera")
    aimSec:AddToggle("RobRush.Aimbot", "Enable camera lock", false)
    aimSec:AddDropdown("RobRush.Aim.Activation", "Activation", {"Hold", "Always"}, "Hold")
    aimSec:AddBind("RobRush.Aim.Key", "Aim Key", Enum.UserInputType.MouseButton2)
    aimSec:AddDropdown("RobRush.Aim.Mode", "Aim Focus", {"Crosshair", "Mouse"}, "Crosshair")
    aimSec:AddDropdown("RobRush.Aim.Response", "Response", {"Smooth", "Split axis", "Instant", "Point preview", "Lead preview"}, "Smooth")
    aimSec:AddText("Previews show a dot and pause lock, snap and trigger.")
    aimSec:AddSliderInt("RobRush.Aim.Smooth", "Smoothness / split yaw", 1, 50, 12)
    aimSec:AddSliderInt("RobRush.Aim.Pitch", "Split pitch", 1, 50, 18)
    aimSec:AddToggle("RobRush.Aim.Normalize", "Match response across frame rates", true)
    aimSec:AddSlider("RobRush.Aim.Prediction", "Prediction (hundredths of a second)", 0, 200, 0)
    aimSec:AddToggle("RobRush.Aim.SplitLead", "Separate vertical prediction", false)
    aimSec:AddSliderInt("RobRush.Aim.Vertical", "Vertical prediction (hundredths)", 0, 200, 0)
    aimSec:AddText("Camera lock pauses while the menu is open.")
    aimSec = aimTab:Section("02   /   Selection")
    aimSec:AddDropdown("RobRush.Aim.Part", "Target Part", {"Head", "Torso", "Closest"}, "Head")
    aimSec:AddDropdown("RobRush.Aim.Targets", "Target Roles", {"Any", "Criminals", "Police", "Civilians"}, "Any")
    aimSec:AddSliderInt("RobRush.Aim.FOV", "FOV Radius (px)", 30, 500, 120)
    aimSec:AddToggle("RobRush.Aim.Dynamic", "Scale radius with camera zoom", false)
    aimSec:AddSliderInt("RobRush.Aim.Sticky", "Sticky strength (%)", 0, 100, 0)
    aimSec:AddSlider("RobRush.Aim.MaxDistance", "Max Distance", 50, 2000, 600)
    aimSec:AddToggle("RobRush.Aim.WallCheck", "Wall Check (raycast)", false)
    aimSec:AddToggle("RobRush.Aim.SkipKnocked", "Skip Knocked Targets", true)
    aimSec = aimTab:Section("03   /   Field of view")
    aimSec:AddToggle("RobRush.Aim.ShowFOV", "Show FOV circle", false)
    aimSec:AddToggle("RobRush.Aim.HeldOnly", "Only while aiming", false)
    aimSec:AddToggle("RobRush.Aim.UseAccent", "Follow theme accent", false)
    aimSec:AddColorpicker("RobRush.Aim.Color", "Custom ring color", Color3.fromRGB(176, 154, 255))
    aimSec:AddSliderInt("RobRush.Aim.Width", "Line width (px)", 1, 5, 1)
    aimSec:AddSliderInt("RobRush.Aim.Opacity", "Opacity (%)", 5, 100, 75)
    aimSec:AddButton("Reset ring appearance", function()
        for _, suffix in ipairs({"HeldOnly", "UseAccent", "Color", "Width", "Opacity"}) do
            local key = "RobRush.Aim." .. suffix
            ui:Set(key, ui._specByKey[key].Default)
        end
    end)
    aimSec = aimTab:Section("04   /   Extras")
    aimSec:AddToggle("RobRush.ShotTracers", "Shot Tracers (local fire)", false)
    aimSec:AddToggle("RobRush.CameraSnap", "Camera snap on click", false)
    aimSec:AddBind("RobRush.Snap.Key", "Snap key (hold)", Enum.UserInputType.MouseButton2)
    aimSec:AddToggle("RobRush.Triggerbot", "Triggerbot (fire on lock)", false)
    aimSec:AddSliderInt("RobRush.Triggerbot.Rate", "Triggerbot Rate/s", 1, 30, 8)
    aimSec:AddText("Trigger requires camera lock. Snap uses its own hold key. Close with Insert to resume.")

    -- Vehicle handling ----------------------------------------------------------
    local carSec = ui:Tab("Player"):Section("Vehicle")
    carSec:AddToggle("RobRush.CarFast", "Car Fast (MaxSpeed+Torque)", false)
    carSec:AddSlider("RobRush.CarFast.Speed", "Car MaxSpeed", 16, 400, 120)
    carSec:AddToggle("RobRush.CarFly", "Car Fly (hold key)", false)
    carSec:AddBind("RobRush.CarFly.Key", "Car Fly Key", Enum.KeyCode.F)
    carSec:AddSlider("RobRush.CarFly.Speed", "Car Fly Speed", 10, 300, 80)
    carSec:AddToggle("RobRush.CarNoclip", "Car Noclip (hold key)", false)
    carSec:AddBind("RobRush.CarNoclip.Key", "Car Noclip Key", Enum.KeyCode.X)

    local hvhSec = ui:Tab("Player"):Section("HvH Extras")
    hvhSec:AddToggle("RobRush.HitboxExpander", "Hitbox Expander", false)
    hvhSec:AddSlider("RobRush.Hitbox.Scale", "Hitbox Scale", 1, 4, 2)
    hvhSec:AddToggle("RobRush.FakeAngle", "Fake Angle (hold key)", false)
    hvhSec:AddBind("RobRush.FakeAngle.Key", "Fake Angle Key", Enum.KeyCode.G)
    hvhSec:AddSliderInt("RobRush.FakeAngle.Degrees", "Fake Angle (deg)", 0, 359, 90)

    local cosSec = ui:Tab("Player"):Section("Cosmetics")
    cosSec:AddToggle("RobRush.SkinChanger", "Weapon Skin Changer", false)
    cosSec:AddDropdown("RobRush.Skin.Mode", "Weapon Skin", {"Normal", "Galaxy", "Glass", "Triangles", "Neon", "Ice", "Water", "Marble", "Gold", "Silver", "Lava", "Matrix", "Slime", "Snow"}, "Galaxy")
    cosSec:AddToggle("RobRush.ColorChanger", "Character Color Changer", false)
    cosSec:AddDropdown("RobRush.Color.Mode", "Character Color", {"Rainbow", "Gold", "Mono", "Galaxy", "Neon", "Lava", "Matrix", "Ice"}, "Rainbow")

    local tpSec = ui:Tab("Player"):Section("Teleport")
    tpSec:AddDropdown("RobRush.TP.Player", "Teleport to Player", function()
        local names = { "Nearest Player" }
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then table.insert(names, p.Name) end
        end
        return names
    end, "Nearest Player", function(v)
        local targetPlayer = nil
        if v == "Nearest Player" then
            local myRoot = getRoot(LocalPlayer.Character)
            local bestDist = math.huge
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character and myRoot then
                    local r = p.Character:FindFirstChild("HumanoidRootPart")
                    if r then
                        local d = (r.Position - myRoot.Position).Magnitude
                        if d < bestDist then bestDist = d targetPlayer = p end
                    end
                end
            end
        else
            for _, p in ipairs(Players:GetPlayers()) do
                if p.Name == v then targetPlayer = p break end
            end
        end
        if targetPlayer and targetPlayer.Character then
            local r = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
            if r and tpTo(r.Position, 3) and ui.Notify then
                ui:Notify("ROB RUSH", "Teleported to " .. targetPlayer.Name)
            end
        end
    end)
    tpSec:AddButton("Teleport to Nearest Player", function()
        ui._specByKey["RobRush.TP.Player"].Callback("Nearest Player")
    end)

    -- Visuals tab (ESP lib surface) -------------------------------------------
    local visSec = ui:Tab("Visuals"):Section("Player ESP")
    visSec:AddToggle("ESP.Enabled", "Enable ESP", false, function(v) if esp then esp.Settings.Enabled = v end end)
    visSec:AddToggle("ESP.TeamCheck", "Team Check", false, function(v) if esp then esp.Settings.TeamCheck = v end end)
    visSec:AddToggle("ESP.ShowTeam", "Show Team", false, function(v) if esp then esp.Settings.ShowTeam = v end end)
    visSec:AddDropdown("ESP.BoxStyle", "Box Style", variants.Box or {}, "Corner", function(v) if esp then esp.Settings.BoxStyle = v end end)
    visSec:AddDropdown("ESP.TracerStyle", "Tracer Style", variants.Tracer or {}, "Line", function(v) if esp then esp.Settings.TracerStyle = v end end)
    visSec:AddDropdown("ESP.HealthStyle", "Health Style", variants.Health or {}, "Bar", function(v) if esp then esp.Settings.HealthStyle = v end end)
    visSec:AddDropdown("ESP.HealthSide", "Health Side", variants.HealthSides or {}, "Left", function(v) if esp then esp.Settings.HealthBarSide = v end end)
    visSec:AddDropdown("ESP.NameStyle", "Name Style", variants.Name or {}, "Classic", function(v) if esp then esp.Settings.NameStyle = v end end)
    visSec:AddDropdown("ESP.SkeletonStyle", "Skeleton Style", variants.Skeleton or {}, "Full", function(v) if esp then esp.Settings.SkeletonStyle = v end end)
    visSec:AddToggle("ESP.Skeleton", "Skeleton ESP", false, function(v) if esp then esp.Settings.SkeletonESP = v end end)
    visSec:AddToggle("ESP.Chams", "Chams", false, function(v) if esp then esp.Settings.ChamsEnabled = v end end)
    visSec:AddDropdown("ESP.ChamsMode", "Chams Mode", variants.Chams or {}, "Static", function(v) if esp then esp.Settings.ChamsMode = v end end)
    visSec:AddDropdown("ESP.Palette", "Palette", variants.Palettes or {}, "Dawn", function(v) if esp then esp.Settings.Palette = v end end)
    visSec:AddToggle("ESP.Reticle", "Solar Reticle", false, function(v) if esp then esp.Settings.ReticleEnabled = v end end)
    visSec:AddToggle("ESP.Arrows", "Edge Arrows", false, function(v) if esp then esp.Settings.OffscreenArrows = v end end)
    visSec:AddButton("Apply ESP Preset: Galaxy Void", function()
        if esp and esp.ApplyPreset then esp:ApplyPreset("Galaxy Void") end
        if ui.Notify then ui:Notify("ROB RUSH", "Galaxy Void ESP preset applied") end
    end)
    visSec:AddButton("Apply ESP Preset: Wireframe Lab", function()
        if esp and esp.ApplyPreset then esp:ApplyPreset("Wireframe Lab") end
        if ui.Notify then ui:Notify("ROB RUSH", "Wireframe Lab ESP preset applied") end
    end)

    -- Roles / Radar / Material chams (Visuals tab, v2) --------------------------
    local roleSec = ui:Tab("Visuals"):Section("Roles (RRRole)")
    roleSec:AddToggle("ESP.RoleColors", "Role Colors", false, function(v) if esp then esp.Settings.RoleColorsEnabled = v end end)
    roleSec:AddToggle("ESP.RoleFilter", "Role Filter", false, function(v) if esp then esp.Settings.RoleFilterEnabled = v end end)
    roleSec:AddToggle("ESP.RoleShowCivilian", "Show Civilians", true, function(v) if esp then esp.Settings.RoleShowCivilian = v end end)
    roleSec:AddToggle("ESP.RoleShowPolice", "Show Police", true, function(v) if esp then esp.Settings.RoleShowPolice = v end end)
    roleSec:AddToggle("ESP.RoleShowCriminal", "Show Criminals", true, function(v) if esp then esp.Settings.RoleShowCriminal = v end end)
    roleSec:AddToggle("ESP.HideKnocked", "Hide Knocked (RRState)", false, function(v) if esp then esp.Settings.HideKnocked = v end end)
    roleSec:AddToggle("ESP.ShowArmor", "Show Armor (RRArmor)", false, function(v) if esp then esp.Settings.ShowArmor = v end end)

    local radarSec = ui:Tab("Visuals"):Section("Radar")
    radarSec:AddToggle("ESP.Radar.Enabled", "Radar", false, function(v) if esp then esp.Settings.RadarEnabled = v end end)
    radarSec:AddDropdown("ESP.Radar.Position", "Radar Position", {"BottomLeft", "BottomRight", "TopLeft", "TopRight"}, "BottomLeft", function(v) if esp then esp.Settings.RadarPosition = v end end)
    radarSec:AddSlider("ESP.Radar.Size", "Radar Size", 45, 160, 90, function(v) if esp then esp.Settings.RadarSize = v end end)
    radarSec:AddSlider("ESP.Radar.Range", "Radar Range (studs)", 100, 1000, 300, function(v) if esp then esp.Settings.RadarRange = v end end)
    radarSec:AddToggle("ESP.Radar.ShowLoot", "Plot Loot Blips", true, function(v) if esp then esp.Settings.RadarShowLoot = v end end)

    local matSec = ui:Tab("Visuals"):Section("Material Chams")
    matSec:AddToggle("RobRush.MatChams", "Material Chams", false)
    matSec:AddDropdown("RobRush.MatChams.Mode", "Material", {"Normal", "Galaxy", "Glass", "Triangles", "Neon", "Ice", "Water", "Marble", "Gold", "Silver", "Lava", "Matrix", "Slime", "Snow"}, "Galaxy")

    local lodSec = ui:Tab("Visuals"):Section("Performance LOD")
    lodSec:AddToggle("ESP.LOD", "LOD (skip far tracers/skeleton)", false, function(v) if esp then esp.Settings.LODEnabled = v end end)
    lodSec:AddSlider("ESP.LODDistance", "LOD Distance", 100, 1500, 450, function(v) if esp then esp.Settings.LODDistance = v end end)

    local wingSec = ui:Tab("Visuals"):Section("Wings & Aura")
    wingSec:AddToggle("ESP.Wings", "Wings", false, function(v) if esp then esp.Settings.WingsEnabled = v end end)
    wingSec:AddDropdown("ESP.WingsStyle", "Wing Style", variants.Wings or {"Angel", "Dragon", "Tech", "Phoenix"}, "Angel", function(v) if esp then esp.Settings.WingsStyle = v end end)
    wingSec:AddSlider("ESP.WingsScale", "Wing Span", 60, 260, 140, function(v) if esp then esp.Settings.WingsScale = v / 100 end end)
    wingSec:AddToggle("ESP.AuraGlow", "Aura Glow Disc", false, function(v) if esp then esp.Settings.AuraGlow = v end end)
    wingSec:AddToggle("ESP.MatChams", "ESP Material Chams", false, function(v) if esp then esp.Settings.MaterialChamsEnabled = v end end)
    wingSec:AddDropdown("ESP.MaterialMode", "ESP Material", variants.Materials or {"Normal"}, "Normal", function(v) if esp then esp.Settings.MaterialMode = v end end)
    wingSec:AddDropdown("ESP.ObjectBoxStyle", "Model Box Style", variants.ObjectBox or {"Full", "Corner", "Wireframe"}, "Full", function(v) if esp then esp.Settings.ObjectBoxStyle = v end end)

    local stepSec = ui:Tab("Visuals"):Section("Footsteps")
    stepSec:AddToggle("ESP.Footsteps", "Footstep Rings", false, function(v) if esp then esp.Settings.FootstepsEnabled = v end end)
    stepSec:AddDropdown("ESP.FootstepColor", "Footstep Color", {"Team", "Palette"}, "Team", function(v) if esp then esp.Settings.FootstepColorMode = v end end)
    stepSec:AddSlider("ESP.FootstepLife", "Footstep Life (s)", 30, 250, 90, function(v) if esp then esp.Settings.FootstepLife = v / 100 end end)

    -- Loot & World tab ---------------------------------------------------------
    local lootSec = ui:Tab("Loot & World"):Section("Loot ESP")
    lootSec:AddToggle("RobRush.LootESP", "Loot ESP Enabled", false, function(value)
        if esp then esp.Settings.ObjectESPEnabled = value end
    end)
    lootSec:AddToggle("RobRush.ESP.Loot", "Jewelry / Loot", true)
    lootSec:AddToggle("RobRush.ESP.Safe", "Safes & Vaults", true)
    lootSec:AddToggle("RobRush.ESP.Store", "Stores", true)
    lootSec:AddToggle("RobRush.ESP.Vehicle", "Vehicles", true)
    lootSec:AddToggle("RobRush.ESP.Police", "Police", true)
    lootSec:AddToggle("RobRush.AutoLoot", "Auto-Loot (fire prompts)", false)
    lootSec:AddSlider("RobRush.AutoLoot.Radius", "Auto-Loot Radius", 5, 120, 25)
    lootSec:AddToggle("RobRush.GPS", "Loot GPS (nearest target)", false)
    lootSec:AddDropdown("RobRush.GPS.Category", "GPS Category", {"Any", "Loot", "Safe", "Store", "Vehicle", "Police"}, "Any")
    lootSec:AddToggle("RobRush.BagHUD", "Bag HUD", false)
    lootSec:AddToggle("RobRush.MapPins", "Map Pins (Home/Safe/Store)", false)
    lootSec:AddButton("Rescan Loot Now", function()
        local n = self:ScanLoot()
        if ui.Notify then ui:Notify("ROB RUSH", "Loot scan: +" .. n .. " new targets") end
    end)
    local kwSec = ui:Tab("Loot & World"):Section("Custom Keywords (comma list)")
    kwSec:AddInput("RobRush.Keywords.Loot", "Loot Keywords", "Jewel,Loot,Cash,Money,Register,Gold,Gem")
    kwSec:AddInput("RobRush.Keywords.Safe", "Safe Keywords", "Safe,Vault")
    kwSec:AddInput("RobRush.Keywords.Store", "Store Keywords", "Store,Shop,Jewelry,Pawn")
    kwSec:AddInput("RobRush.Keywords.Vehicle", "Vehicle Keywords", "Vehicle,Car,Truck,Van")
    kwSec:AddInput("RobRush.Keywords.Police", "Police Keywords", "Police,Cop,Officer")
    kwSec:AddSlider("RobRush.Scan.Interval", "Rescan Interval (s)", 0.5, 10, 2)

    local colSec = ui:Tab("Loot & World"):Section("Loot Colors")
    for _, kc in ipairs({
        { "Loot", Color3.fromRGB(255, 195, 60) },
        { "Safe", Color3.fromRGB(120, 220, 255) },
        { "Store", Color3.fromRGB(255, 140, 200) },
        { "Vehicle", Color3.fromRGB(140, 255, 170) },
        { "Police", Color3.fromRGB(90, 140, 255) }
    }) do
        local kindName, kindColor = kc[1], kc[2]
        colSec:AddColorpicker("RobRush.Color." .. kindName, kindName .. " Color", kindColor, function(c)
            if esp and esp.SetObjectKindColor then esp:SetObjectKindColor(kindName, c) end
        end)
    end

    local robPresetSec = ui:Tab("Loot & World"):Section("Rob Rush Presets")
    robPresetSec:AddButton("Preset: Heist Mode", function() applyRobPreset("Heist") end)
    robPresetSec:AddButton("Preset: Stealth Mode", function() applyRobPreset("Stealth") end)
    robPresetSec:AddButton("Preset: Collector", function() applyRobPreset("Collector") end)

    lootSec:AddToggle("RobRush.AutoRob", "Auto-Rob (TP between targets)", false, function(v)
        if ui.Notify then ui:Notify("ROB RUSH", "Auto-Rob " .. (v and "ON" or "OFF")) end
    end)
    lootSec:AddSliderInt("RobRush.AutoRob.BagFull", "Return Home At (bag items)", 3, 60, 15)
    lootSec:AddDropdown("RobRush.AutoRob.Category", "Auto-Rob Category", {"Any", "Loot", "Safe", "Store"}, "Any")
    lootSec:AddToggle("RobRush.InstantPrompts", "Instant Prompts (hold = 0)", false)
    local function ensureTargets()
        if not next(self._targets) then self:ScanLoot() end
    end
    for _, kind in ipairs({"Safe", "Loot", "Store", "Vehicle"}) do
        lootSec:AddButton("TP to Nearest " .. kind, function()
            ensureTargets()
            local _, pos = nearestTarget(kind)
            if pos then tpTo(pos, 4) end
        end)
    end
    lootSec:AddButton("TP Home (Trailer)", function()
        if not self._homePos then self:ScanLoot() end
        if self._homePos then tpTo(self._homePos, 5) end
    end)
    lootSec:AddButton("Bring All Loot Here", function()
        ensureTargets()
        local n = bringLootToPlayer()
        if ui.Notify then ui:Notify("ROB RUSH", "Brought " .. n .. " loot parts") end
    end)
    lootSec:AddButton("Set Waypoint Here", function()
        local root = getRoot(LocalPlayer.Character)
        if root then WaypointPos = root.Position if ui.Notify then ui:Notify("ROB RUSH", "Waypoint saved") end end
    end)
    lootSec:AddButton("Teleport to Waypoint", function()
        if WaypointPos then tpTo(WaypointPos, 2) end
    end)

    local vehSec = ui:Tab("Loot & World"):Section("Vehicle Models")
    for _, modelName in ipairs({"Spark", "Guard", "Outrider", "Titan", "RoyalE", "RoyalJ", "Buletti", "Tensa", "Van", "Wild"}) do
        vehSec:AddToggle("RobRush.Vehicle." .. modelName, modelName, modelName == "Guard" or modelName == "Outrider")
    end

    -- Misc tab -----------------------------------------------------------------
    local miscSec = ui:Tab("Misc"):Section("Session")
    miscSec:AddToggle("RobRush.AntiAFK", "Anti-AFK", false, function(v)
        if core and core.SetAntiAFK then core:SetAntiAFK(v) end
    end)
    miscSec:AddToggle("RobRush.PlayerList", "Player List Panel", false, function(v) ui:SetPlayerListVisible(v) end)
    miscSec:AddToggle("RobRush.ServerInfo", "Server Info Panel", false, function(v) ui:SetServerInfoVisible(v) end)
    miscSec:AddToggle("RobRush.Preview", "ESP Settings Panel", false, function(v) ui:SetPreviewVisible(v) end)
    miscSec:AddToggle("RobRush.DiscoveryAlerts", "Nearby safe discovery notifications", false)
    miscSec:AddButton("Server Hop", function()
        if core and core.ServerHop then core:ServerHop(ctx.ReloadSource) end
    end)
    miscSec:AddButton("Rejoin Server", function()
        local TeleportService = game:GetService("TeleportService")
        pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end)
    end)
    miscSec:AddInput("RobRush.Webhook.URL", "Discord Webhook URL", "")
    miscSec:AddButton("Send Test Webhook", function()
        local url = ui.Values["RobRush.Webhook.URL"]
        local okSend = false
        if core and core.Webhook then okSend = core:Webhook(url or "", "Rob Rush session", "Dawnlight loaded in Rob Rush.") end
        if ui.Notify then ui:Notify("ROB RUSH", okSend and "Webhook sent" or "Set a webhook URL first") end
    end)

    -- World tab: sky / fog / police alert ---------------------------------------
    local worldSec = ui:Tab("World"):Section("Sky & Atmosphere")
    worldSec:AddToggle("RobRush.Sky.Enabled", "Custom Sky", false)
    worldSec:AddDropdown("RobRush.Sky.Preset", "Sky Preset", {"Day", "Night", "Sunset", "Dawn", "Storm", "Blood", "Toxic", "Galaxy", "Christmas", "Void"}, "Day")
    worldSec:AddToggle("RobRush.Fullbright", "Fullbright", false)
    worldSec:AddToggle("RobRush.CustomFog", "Custom Fog", false)
    worldSec:AddDropdown("RobRush.CustomFog.Color", "Fog Color", {"White", "Red", "Green", "Blue", "Cyan", "Magenta", "Yellow", "Orange", "Purple", "Pink", "Black"}, "White")
    worldSec:AddSlider("RobRush.CustomFog.Distance", "Fog Distance", 50, 3000, 800)

    local alertSec = ui:Tab("World"):Section("Police Alert")
    alertSec:AddToggle("RobRush.PoliceAlert", "Police Proximity Alert", false)
    alertSec:AddSlider("RobRush.PoliceAlert.Radius", "Alert Radius (studs)", 30, 600, 150)

    ui:AddConfigControls(ui:Tab("Config"):Section("Configs"))

    feature("RobRush: Loot ESP discovery")
    feature("RobRush: Auto-loot prompts")
    feature("RobRush: Loot GPS")
    feature("RobRush: Bag HUD")
    feature("RobRush: Fly")
    feature("RobRush: Noclip")
    feature("RobRush: ESP preset buttons")
    feature("RobRush: Aimbot")
    feature("RobRush: Shot tracers")
    feature("RobRush: Car fast/fly/noclip")
    feature("RobRush: Material chams")
    feature("RobRush: Sky/fog/fullbright")
    feature("RobRush: Police alert + webhook")
    feature("RobRush: Auto-Rob loop")
    feature("RobRush: Teleports + waypoint")
    feature("RobRush: Bring loot")
    feature("RobRush: Instant prompts")
    feature("RobRush: Role ESP controls")
    feature("RobRush: Radar controls")
    feature("RobRush: Vehicle model filter")
    feature("RobRush: Camera snap")
    feature("RobRush: Custom keywords + loot colors")
    feature("RobRush: Heist/Stealth/Collector presets")
    feature("RobRush: Event notifications")
    feature("RobRush: Triggerbot + prediction")
    feature("RobRush: Hitbox expander")
    feature("RobRush: Fake angle")
    feature("RobRush: Skin/color changer")
    feature("RobRush: Teleport to player")
    feature("RobRush: Map pins")
    feature("RobRush: Footsteps controls")

    -- Module loop: movement enforcement + periodic rescans + per-frame HUD/GPS/loot.
    task.spawn(function()
        local lastScan, lastAutoRob, lastSlow, lastHud = 0, 0, 0, 0
        local bagVisible = false
        local wasBagFull = false
        local instantWas = false
        while not ui._destroyed do
            task.wait(0.1)
            if ui._destroyed then break end
            applyMovement(ui)
            if tick() - lastHud >= 0.2 then
                lastHud = tick()
                if workspace.CurrentCamera and (bagVisible or ui.Values["RobRush.BagHUD"]) then
                    updateBagHud(ui)
                    bagVisible = ui.Values["RobRush.BagHUD"]
                end
                updateAutoLoot(ui)
            end
            if tick() - lastScan > (tonumber(ui.Values["RobRush.Scan.Interval"]) or 2) then
                if ui.Values["RobRush.LootESP"] == true or ui.Values["RobRush.GPS"] == true
                    or ui.Values["RobRush.AutoRob"] == true or ui.Values["RobRush.AutoLoot"] == true
                    or ui.Values["RobRush.MapPins"] or ui.Values["RobRush.PoliceAlert"]
                    or ui.Values["RobRush.InstantPrompts"] or ui.Values["RobRush.DiscoveryAlerts"] then
                    lastScan = tick()
                    self:ScanLoot()
                end
            end
            if tick() - lastAutoRob > 0.4 then
                lastAutoRob = tick()
                if ui.Values["RobRush.AutoRob"] == true then
                    local bagCount = #countBagItems()
                    local threshold = tonumber(ui.Values["RobRush.AutoRob.BagFull"]) or 15
                    if bagCount >= threshold then
                        if not wasBagFull then
                            wasBagFull = true
                            if ui.Notify then ui:Notify("ROB RUSH", "Bag full (" .. bagCount .. ") — heading home") end
                        end
                        if self._homePos then tpTo(self._homePos, 5) end
                    else
                        wasBagFull = false
                        local _, pos = nearestTarget(ui.Values["RobRush.AutoRob.Category"] or "Any")
                        if pos then tpTo(pos, 4) end
                    end
                end
            end
            if tick() - lastSlow > 0.5 then
                lastSlow = tick()
                applyMaterialChams(ui)
                applyHitboxExpander(ui)
                applyCosmetics(ui)
                applySky(ui)
                updatePoliceAlert(ui)
                if ui.Values["RobRush.ShotTracers"] == true then hookShotTools() end
                if esp and esp.AddMapPin then
                    if ui.Values["RobRush.MapPins"] == true then
                        if self._homePos then
                            esp:AddMapPin("rr_home", self._homePos + Vector3.new(0, 6, 0), "HOME", Color3.fromRGB(90, 160, 255), 6)
                        end
                        local _, safePos = nearestTarget("Safe")
                        if safePos then
                            esp:AddMapPin("rr_safe", safePos + Vector3.new(0, 5, 0), "SAFE", Color3.fromRGB(255, 195, 60), 5)
                        end
                        local _, storePos = nearestTarget("Store")
                        if storePos then
                            esp:AddMapPin("rr_store", storePos + Vector3.new(0, 5, 0), "STORE", Color3.fromRGB(255, 140, 200), 5)
                        end
                    elseif esp.RemoveMapPin then
                        esp:RemoveMapPin("rr_home")
                        esp:RemoveMapPin("rr_safe")
                        esp:RemoveMapPin("rr_store")
                    end
                end
                if ui.Values["RobRush.InstantPrompts"] == true then
                    setInstantPrompts(true)
                    instantWas = true
                elseif instantWas then
                    setInstantPrompts(false)
                    instantWas = false
                end
            end
        end
    end)
    local gps, tracers, driving = false, false, false
    self._renderConnection = RunService.RenderStepped:Connect(function(dt)
        if ui._destroyed then
            self._renderConnection:Disconnect()
            return
        end
        local values = ui.Values
        if gps or values["RobRush.GPS"] then updateGps(ui) end
        gps = values["RobRush.GPS"]
        updateAimbot(ui, dt)
        local mode = values["RobRush.Aim.Response"]
        if mode ~= "Point preview" and mode ~= "Lead preview" then updateCameraSnap(ui) end
        applyFakeAngle(ui)
        local car = values["RobRush.CarFast"] or values["RobRush.CarFly"] or values["RobRush.CarNoclip"]
        if driving or car then applyCarFeatures(ui) end
        driving = car
        if tracers or values["RobRush.ShotTracers"] then updateShotTracers(ui) end
        tracers = values["RobRush.ShotTracers"]
    end)
    if esp and esp.AddHook then
        esp:AddHook("ObjectAdded", function(inst, kind)
            if kind == "Safe" and ui:Get("RobRush.DiscoveryAlerts") then
                local pos = targetPosOf(inst)
                local root = getRoot(LocalPlayer.Character)
                if pos and root and (pos - root.Position).Magnitude < 200 and ui.Notify then
                    ui:Notify("ROB RUSH", "Safe spotted nearby")
                end
            end
        end)
    end
    if ui.Notify then ui:Notify("ROB RUSH", "Dawnlight module loaded — good hunting.") end
    return self
end

function RobRush:Destroy()
    if previewDot then previewDot:Remove() end
    previewDot, previousPart = nil, nil
    for _, connection in ipairs(self._inputConnections or {}) do connection:Disconnect() end
    self._held = nil
    local ui = self._ctx and self._ctx.UI
    if not ui then return end
    for key, spec in pairs(ui._specByKey) do
        if key:match("^RobRush%.") and spec.Kind == "Toggle" then
            ui:Set(key, false)
        end
    end
    setFly(false)
    setNoclip(false)
    setInstantPrompts(false)
    applyMovement(ui)
    applyMaterialChams(ui)
    applyHitboxExpander(ui)
    applyCosmetics(ui)
    applySky(ui)
    applyCarFeatures(ui)
    if self._renderConnection then self._renderConnection:Disconnect() end
    for tool, connection in pairs(ShotHooked) do
        connection:Disconnect()
        ShotHooked[tool] = nil
    end
    for _, object in ipairs(BagLines or {}) do object:Remove() end
    for _, object in pairs({GpsLine, GpsText, AlertText, FovCircle}) do object:Remove() end
    for _, slot in ipairs(ShotTracers) do slot.Line:Remove() end
end

return RobRush
