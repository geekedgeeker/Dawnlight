--[[
================================================================================
  DAWNLIGHT ESP LIB  (Universal core — pulled into every supported game)
  --------------------------------------------------------------------------------
  Drawing-based ESP with TEN variants of every ESP type, plus Dawnlight
  exclusives (Galaxy starfield frame, Wireframe blueprint, RBXID identity
  tags, Spiral/Comet tracers, RingArc health, Solar Reticle, Edge Arrows).

  Usage (Project REAL / any Drawing-capable executor):
      local ESP = loadfile("Dawnlight/src/DawnlightESP.luau")()
      ESP.Settings.BoxStyle = "Galaxy"
      ESP.Settings.Palette  = "Galaxy"
      ESP:Start()

  Object ESP (loot, vehicles, safes...):
      ESP:AddObjectTarget(instance, "Loot", "Jewelry Case")

  Variant lists: ESP:GetVariants() -> {Box={...}, Tracer={...}, Health={...},
  Name={...}, Skeleton={...}, Chams={...}, Palettes={...}}
  Full manual: see the header of the original dawnlight.luau + docs/ESP-API.md
================================================================================
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

local Drawings = {
    ESP = {},
    Tracers = {},
    Boxes = {},
    Healthbars = {},
    Names = {},
    Distances = {},
    Snaplines = {},
    Skeleton = {}
}

local Colors = {
    Enemy = Color3.fromRGB(255, 25, 25),
    Ally = Color3.fromRGB(25, 255, 25),
    Neutral = Color3.fromRGB(255, 255, 255),
    Selected = Color3.fromRGB(255, 210, 0),
    Health = Color3.fromRGB(0, 255, 0),
    Distance = Color3.fromRGB(200, 200, 200),
    Rainbow = nil
}

local Highlights = {}

local Settings = {
    Enabled = false,
    TeamCheck = false,
    ShowTeam = false,
    VisibilityCheck = true,
    BoxESP = false,
    BoxStyle = "Corner",
    BoxOutline = true,
    BoxFilled = false,
    BoxFillTransparency = 0.5,
    BoxThickness = 1,
    TracerESP = false,
    TracerOrigin = "Bottom",
    TracerStyle = "Line",
    TracerThickness = 1,
    HealthESP = false,
    HealthStyle = "Bar",
    HealthBarSide = "Left",
    HealthTextSuffix = "HP",
    NameESP = false,
    NameMode = "DisplayName",
    ShowDistance = true,
    DistanceUnit = "studs",
    TextSize = 14,
    TextFont = 2,
    RainbowSpeed = 1,
    MaxDistance = 1000,
    RefreshRate = 1/144,
    Snaplines = false,
    SnaplineStyle = "Straight",
    RainbowEnabled = false,
    RainbowBoxes = false,
    RainbowTracers = false,
    RainbowText = false,
    ChamsEnabled = false,
    ChamsOutlineColor = Color3.fromRGB(255, 255, 255),
    ChamsFillColor = Color3.fromRGB(255, 0, 0),
    ChamsOccludedColor = Color3.fromRGB(150, 0, 0),
    ChamsTransparency = 0.5,
    ChamsOutlineTransparency = 0,
    ChamsOutlineThickness = 0.1,
    SkeletonESP = false,
    SkeletonColor = Color3.fromRGB(255, 255, 255),
    SkeletonThickness = 1.5,
    SkeletonTransparency = 1,

    --[[ Dawnlight expansion settings (see header manual) ]]

    -- Box frame / aura
    BoxPadding = 4, -- px added around the box rect
    CornerLength = 0.22, -- fraction of box width/height for Corner style
    BoxBreathing = 0, -- px amplitude of breathing scale (0 = off)
    BoxFillStyle = "None", -- None | Tint | Gradient | Scanlines
    BoxOutlineShadow = true, -- black 1px offset underlay under box lines

    -- Palette + per-element colour modes
    Palette = "Dawn",
    EffectFlowSpeed = 0.15, -- gradient/dash flow revolutions per second
    AnimationEnabled = true, -- master switch for pulse/breathe/spin motion
    PulseSpeed = 2,
    GlowEnabled = false,
    GlowStrength = 3, -- thickness multiplier of the glow underlay
    ColorModeBox = "Team", -- Team|Palette|Rainbow|Custom|Health|Threat
    ColorModeTracer = "Team",
    ColorModeText = "Team",
    ColorModeSkeleton = "Static", -- Static|Palette|Rainbow|Health|Threat
    CustomBoxColor = Color3.fromRGB(255, 210, 0),
    CustomTracerColor = Color3.fromRGB(255, 122, 61),
    CustomTextColor = Color3.fromRGB(255, 255, 255),

    -- Tracers (pooled segments; pool size is fixed at creation)
    TracerTarget = "Root", -- Root | Head | BoxCenter
    TracerCurveAmount = 0.3,
    TracerWaveAmplitude = 14,
    TracerWaveFrequency = 3,
    TracerLightningJitter = 18,

    -- Health variants
    HealthBarWidth = 4,
    HealthSegmented = false,
    HealthSegments = 5,
    HealthGradient = true, -- segmented chunks coloured along the bar
    HealthGhost = true, -- "Afterglow" ghost fill draining after damage
    GhostDecay = 0.35, -- fraction of max HP drained per second
    LowHealthThreshold = 30, -- percent; below this the bar/box pulse
    HealthTextFormat = "Number", -- Number | Percentage | Both

    -- Nameplate / info lines
    NameStyle = "Classic", -- Classic|Bracketed|Icon|Underlined|Plate
    ShowTool = false,
    ScaleTextByDistance = false,
    DistanceFade = false, -- fade every drawing with distance
    FadeMinimum = 0.25, -- transparency floor at MaxDistance when fading
    DamageFlash = true, -- box flashes white when a player's HP drops

    -- Off-screen edge arrows (exclusive)
    OffscreenArrows = false,
    ArrowStyle = "Diamond", -- Diamond|Triangle|Chevron|Dot
    ArrowMargin = 48,
    ArrowSize = 14,
    ArrowShowDistance = true,

    -- Solar Reticle lock-on (exclusive)
    ReticleEnabled = false,
    ReticleMode = "Crosshair", -- Crosshair|Mouse|LowestHealth|Closest
    ReticleRadius = 56,
    ReticleSpinSpeed = 0.8,
    ReticleShowInfo = true,
    ReticleDoubleRing = true,

    -- Skeleton variants
    SkeletonStyle = "Full", -- Full | Minimal | Nodes
    SkeletonJointDots = false,

    -- Chams variants
    ChamsMode = "Static", -- Static|Rainbow|Health|DistanceFade|Pulse
    ChamsVisibilityAware = false, -- swap to occluded colour when raycast blocked
    ChamsDepth = "AlwaysOnTop", -- AlwaysOnTop | Occluded

    -- Object ESP (loot/vehicles/etc registered via ESP:AddObjectTarget)
    ObjectESPEnabled = false,
    ObjectMaxDistance = 1200,
    ObjectShowName = true,
    ObjectShowDistance = true,

    -- Roles (Rob Rush RRRole-style attributes, team-name fallback)
    RoleColorsEnabled = false, -- colour players by role instead of team
    RoleCivilianColor = Color3.fromRGB(255, 255, 255),
    RolePoliceColor = Color3.fromRGB(90, 140, 255),
    RoleCriminalColor = Color3.fromRGB(255, 60, 60),
    RoleFilterEnabled = false, -- hide roles whose Show flag is off
    RoleShowCivilian = true,
    RoleShowPolice = true,
    RoleShowCriminal = true,
    HideKnocked = false, -- skip players whose RRState attribute is "Knocked"
    ShowArmor = false, -- append RRArmor value to health text when present

    -- Performance LOD: skip tracers+skeleton beyond this distance
    LODEnabled = false,
    LODDistance = 450,

    -- Radar (DawnlightESP radar panel)
    RadarEnabled = false,
    RadarSize = 90, -- radius px
    RadarRange = 300, -- studs mapped to the rim
    RadarPosition = "BottomLeft", -- BottomLeft|BottomRight|TopLeft|TopRight
    RadarShowLoot = true, -- plot object targets as gold blips

    -- Artistic wings / aura glow / materials / model ESP
    WingsEnabled = false,
    WingsStyle = "Angel", -- Angel | Dragon | Tech | Phoenix
    WingsScale = 1.4, -- wingspan as multiples of box width
    AuraGlow = false, -- soft filled glow disc behind the box
    MaterialChamsEnabled = false,
    MaterialMode = "Normal", -- Normal|Galaxy|Glass|Triangles|Neon|Ice|Water|Marble|Gold|Silver|Lava|Matrix|Slime|Snow
    ObjectBoxStyle = "Full", -- Full | Corner | Wireframe (object/model ESP)
    FootstepsEnabled = false,
    FootstepLife = 0.9, -- seconds each step ring lives
    FootstepColorMode = "Team", -- Team | Palette
    MapPinsEnabled = true,
    FadeInEnabled = false, -- fade drawings in on character spawn
    FadeDuration = 0.6,
    EntranceAnim = false -- box grows in from spawn point
}

--[[==========================================================================
  DAWNLIGHT CORE HELPERS
  Palettes, element colour modes, pooled-drawing plumbing, tracer curves.
  Everything here is created once and reused every frame — no per-frame
  Drawing allocation anywhere in the update path.
============================================================================]]

-- Curated gradient stop lists. PaletteColor(t) interpolates evenly between
-- stops, wrapping at t=1 so gradients can flow seamlessly.
local Palettes = {
    Dawn = { Color3.fromRGB(255, 154, 61), Color3.fromRGB(255, 94, 126), Color3.fromRGB(179, 136, 255), Color3.fromRGB(110, 198, 255) },
    Aurora = { Color3.fromRGB(0, 255, 170), Color3.fromRGB(0, 207, 255), Color3.fromRGB(122, 92, 255), Color3.fromRGB(255, 92, 225) },
    Solar = { Color3.fromRGB(255, 243, 176), Color3.fromRGB(255, 209, 102), Color3.fromRGB(255, 140, 66), Color3.fromRGB(255, 94, 58) },
    Lunar = { Color3.fromRGB(232, 244, 255), Color3.fromRGB(158, 201, 255), Color3.fromRGB(106, 141, 255), Color3.fromRGB(58, 74, 140) },
    Ember = { Color3.fromRGB(255, 210, 63), Color3.fromRGB(255, 107, 53), Color3.fromRGB(230, 57, 70), Color3.fromRGB(89, 13, 34) },
    Toxic = { Color3.fromRGB(198, 255, 77), Color3.fromRGB(77, 255, 136), Color3.fromRGB(0, 203, 169), Color3.fromRGB(0, 119, 182) },
    Candy = { Color3.fromRGB(255, 143, 171), Color3.fromRGB(255, 194, 226), Color3.fromRGB(163, 196, 255), Color3.fromRGB(189, 178, 255) },
    Mono = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(191, 191, 191), Color3.fromRGB(127, 127, 127), Color3.fromRGB(51, 51, 51) },
    Galaxy = { Color3.fromRGB(24, 16, 64), Color3.fromRGB(88, 60, 220), Color3.fromRGB(200, 90, 255), Color3.fromRGB(255, 170, 240) },
    Wireframe = { Color3.fromRGB(0, 255, 255), Color3.fromRGB(0, 180, 255), Color3.fromRGB(120, 120, 255), Color3.fromRGB(255, 255, 255) }
}

-- Character material presets (ESP-lib level; originals always restored).
local ESP_MATERIALS = {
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

local function PaletteColor(t)
    local stops = Palettes[Settings.Palette] or Palettes.Dawn
    t = (t or 0) % 1
    if t < 0 then t = t + 1 end
    local scaled = t * (#stops - 1)
    local i = math.floor(scaled)
    return stops[i + 1]:Lerp(stops[math.min(i + 2, #stops)], scaled - i)
end

local function RainbowColor(offset)
    return Color3.fromHSV((tick() * (Settings.RainbowSpeed or 1) + (offset or 0)) % 1, 1, 1)
end

local function HealthColor(pct)
    pct = math.clamp(pct or 1, 0, 1)
    return Color3.fromRGB(255, 40, 40):Lerp(Color3.fromRGB(40, 255, 120), pct)
end

-- Single entry point for every element's colour. `t` is the element's
-- position along a gradient (segment index / count), `healthPct` 0..1,
-- `distance` in studs. Modes: Team | Custom | Static | Palette | Rainbow |
-- Health | Threat (near-and-hurt = hot red, far-and-healthy = palette end).
local function ElementColor(mode, teamColor, customColor, t, healthPct, distance)
    if mode == "Palette" then
        return PaletteColor((t or 0) + tick() * (Settings.EffectFlowSpeed or 0))
    elseif mode == "Rainbow" then
        return RainbowColor(t or 0)
    elseif mode == "Health" then
        return HealthColor(healthPct or 1)
    elseif mode == "Threat" then
        local closeness = 1 - math.clamp((distance or 0) / math.max(Settings.MaxDistance, 1), 0, 1)
        local threat = math.clamp(closeness * 0.7 + (1 - (healthPct or 1)) * 0.3, 0, 1)
        return PaletteColor(0.85):Lerp(Color3.fromRGB(255, 30, 30), threat)
    elseif mode == "Custom" or mode == "Static" then
        return customColor or teamColor
    end
    return teamColor -- Team / anything unknown
end

local function PulseWave(speed)
    if not Settings.AnimationEnabled then return 0.5 end
    return 0.5 + 0.5 * math.sin(tick() * (speed or Settings.PulseSpeed) * math.pi)
end

-- Drawing.Transparency is opacity on most executors (1 = opaque).
local function DistanceAlpha(distance)
    if not Settings.DistanceFade then return 1 end
    local f = math.clamp((distance or 0) / math.max(Settings.MaxDistance, 1), 0, 1)
    return 1 - (1 - (Settings.FadeMinimum or 0.25)) * f
end

local function FormatDistance(distance)
    local unit = Settings.DistanceUnit or "studs"
    if unit == "meters" then
        return math.floor(distance * 0.28) .. "m" -- 1 stud ~= 0.28 m (approx.)
    elseif unit == "km" then
        return string.format("%.2fkm", distance * 0.28 / 1000)
    end
    return math.floor(distance) .. " studs"
end

-- Circle is not supported by every executor's Drawing API. Wrap creation
-- in pcall and fall back to an inert dummy table so Halo/Sigil/Aura and the
-- reticle degrade to invisible instead of erroring the whole script.
local function NewDrawingSafe(kind)
    local ok, obj = pcall(function() return Drawing.new(kind) end)
    if ok and obj then return obj end
    return { Visible = false, Remove = function() end }
end

-- Hide every pooled drawing for a player. Called at the top of every
-- UpdateESP (so early-return paths can never leave stale art on screen)
-- and by DisableESP. Nil-safe for lazily-created pools.
local function HidePlayerESP(player)
    local esp = Drawings.ESP[player]
    if esp then
        if esp.Box then for _, o in pairs(esp.Box) do o.Visible = false end end
        if esp.BoxUnderlay then for _, o in ipairs(esp.BoxUnderlay) do o.Visible = false end end
        if esp.Connectors then for _, o in ipairs(esp.Connectors) do o.Visible = false end end
        if esp.Diagonals then for _, o in ipairs(esp.Diagonals) do o.Visible = false end end
        if esp.Wings then for _, o in ipairs(esp.Wings) do o.Visible = false end end
        if esp.Fill then esp.Fill.Visible = false end
        if esp.FillStrips then for _, o in ipairs(esp.FillStrips) do o.Visible = false end end
        if esp.Ring then esp.Ring.Visible = false end
        if esp.Ring2 then esp.Ring2.Visible = false end
        if esp.CenterDot then esp.CenterDot.Visible = false end
        if esp.OrbitDots then for _, o in ipairs(esp.OrbitDots) do o.Visible = false end end
        if esp.Tracer then esp.Tracer.Visible = false end
        if esp.Tracers then for _, o in ipairs(esp.Tracers) do o.Visible = false end end
        if esp.HealthBar then for _, o in pairs(esp.HealthBar) do o.Visible = false end end
        if esp.HealthTicks then for _, o in ipairs(esp.HealthTicks) do o.Visible = false end end
        if esp.HealthStrips then for _, o in ipairs(esp.HealthStrips) do o.Visible = false end end
        if esp.HealthGhost then esp.HealthGhost.Visible = false end
        if esp.Info then for _, o in pairs(esp.Info) do o.Visible = false end end
        if esp.NamePlate then esp.NamePlate.Visible = false end
        if esp.NameUnderline then esp.NameUnderline.Visible = false end
        if esp.Snapline then esp.Snapline.Visible = false end
        if esp.Arrow then
            for _, o in ipairs(esp.Arrow.Lines or {}) do o.Visible = false end
            if esp.Arrow.Dot then esp.Arrow.Dot.Visible = false end
            if esp.Arrow.Text then esp.Arrow.Text.Visible = false end
        end
        if esp.JointDots then for _, o in ipairs(esp.JointDots) do o.Visible = false end end
        if esp.HealthDots then for _, o in ipairs(esp.HealthDots) do o.Visible = false end end
    end
    local skeleton = Drawings.Skeleton[player]
    if skeleton then for _, o in pairs(skeleton) do o.Visible = false end end
    local highlight = Highlights[player]
    if highlight then highlight.Enabled = false end
end

local function SetLine(line, from, to, color, thickness, transparency)
    if not line then return end
    line.From = from
    line.To = to
    line.Color = color
    line.Thickness = thickness
    line.Transparency = transparency
    line.Visible = true
end

local function QuadBezier(p0, p1, p2, t)
    local a = p0:Lerp(p1, t)
    local b = p1:Lerp(p2, t)
    return a:Lerp(b, t)
end

-- Deterministic 0..1 noise from two numbers; stable per quantized tick,
-- which is what makes the Lightning tracer crackle instead of dissolve.
local function HashNoise(a, b)
    local s = math.sin(a * 127.1 + b * 311.7) * 43758.5453
    return s - math.floor(s)
end

local function CreateESP(player)
    if player == LocalPlayer then return end
    
    local box = {
        TopLeft = Drawing.new("Line"),
        TopRight = Drawing.new("Line"),
        BottomLeft = Drawing.new("Line"),
        BottomRight = Drawing.new("Line"),
        Left = Drawing.new("Line"),
        Right = Drawing.new("Line"),
        Top = Drawing.new("Line"),
        Bottom = Drawing.new("Line")
    }
    
    for _, line in pairs(box) do
        line.Visible = false
        line.Color = Colors.Enemy
        line.Thickness = Settings.BoxThickness
        if line == box.Fill then
            line.Filled = true
            line.Transparency = Settings.BoxFillTransparency
        end
    end
    
    local tracer = Drawing.new("Line")
    tracer.Visible = false
    tracer.Color = Colors.Enemy
    tracer.Thickness = Settings.TracerThickness
    
    local healthBar = {
        Outline = Drawing.new("Square"),
        Fill = Drawing.new("Square"),
        Text = Drawing.new("Text")
    }
    
    for _, obj in pairs(healthBar) do
        obj.Visible = false
        if obj == healthBar.Fill then
            obj.Color = Colors.Health
            obj.Filled = true
        elseif obj == healthBar.Text then
            obj.Center = true
            obj.Size = Settings.TextSize
            obj.Color = Colors.Health
            obj.Font = Settings.TextFont
        end
    end
    
    local info = {
        Name = Drawing.new("Text"),
        Distance = Drawing.new("Text"),
        Tool = Drawing.new("Text")
    }
    
    for _, text in pairs(info) do
        text.Visible = false
        text.Center = true
        text.Size = Settings.TextSize
        text.Color = Colors.Enemy
        text.Font = Settings.TextFont
        text.Outline = true
    end
    
    local snapline = Drawing.new("Line")
    snapline.Visible = false
    snapline.Color = Colors.Enemy
    snapline.Thickness = 1
    
    local highlight = Instance.new("Highlight")
    highlight.FillColor = Settings.ChamsFillColor
    highlight.OutlineColor = Settings.ChamsOutlineColor
    highlight.FillTransparency = Settings.ChamsTransparency
    highlight.OutlineTransparency = Settings.ChamsOutlineTransparency
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Enabled = Settings.ChamsEnabled
    
    Highlights[player] = highlight
    
    local skeleton = {
        -- Spine & Head
        Head = Drawing.new("Line"),
        Neck = Drawing.new("Line"),
        UpperSpine = Drawing.new("Line"),
        LowerSpine = Drawing.new("Line"),
        
        -- Left Arm
        LeftShoulder = Drawing.new("Line"),
        LeftUpperArm = Drawing.new("Line"),
        LeftLowerArm = Drawing.new("Line"),
        LeftHand = Drawing.new("Line"),
        
        -- Right Arm
        RightShoulder = Drawing.new("Line"),
        RightUpperArm = Drawing.new("Line"),
        RightLowerArm = Drawing.new("Line"),
        RightHand = Drawing.new("Line"),
        
        -- Left Leg
        LeftHip = Drawing.new("Line"),
        LeftUpperLeg = Drawing.new("Line"),
        LeftLowerLeg = Drawing.new("Line"),
        LeftFoot = Drawing.new("Line"),
        
        -- Right Leg
        RightHip = Drawing.new("Line"),
        RightUpperLeg = Drawing.new("Line"),
        RightLowerLeg = Drawing.new("Line"),
        RightFoot = Drawing.new("Line")
    }
    
    for _, line in pairs(skeleton) do
        line.Visible = false
        line.Color = Settings.SkeletonColor
        line.Thickness = Settings.SkeletonThickness
        line.Transparency = Settings.SkeletonTransparency
    end
    
    Drawings.Skeleton[player] = skeleton

    --[[ Dawnlight pooled extras: created once per player, reused forever.
         Box underlay (glow/shadow), ThreeD connectors, aura fill + strips,
         ring frames (Circle/Halo/Sigil/Aura), tracer segment pool,
         segmented-health ticks/strips/ghost, nameplate furniture,
         off-screen arrow, skeleton joint dots. ]]
    local function newLinePool(n)
        local pool = {}
        for i = 1, n do
            local l = Drawing.new("Line")
            l.Visible = false
            l.Color = Colors.Enemy
            l.Thickness = 1
            pool[i] = l
        end
        return pool
    end
    local function newSquarePool(n)
        local pool = {}
        for i = 1, n do
            local s = Drawing.new("Square")
            s.Visible = false
            s.Filled = true
            pool[i] = s
        end
        return pool
    end
    local function newCircle(r)
        local c = NewDrawingSafe("Circle")
        c.Visible = false
        c.Filled = false
        c.Radius = r or 10
        c.Thickness = 1
        c.Color = Colors.Enemy
        return c
    end

    local boxFill = Drawing.new("Square")
    boxFill.Visible = false
    boxFill.Filled = true
    boxFill.Color = Colors.Enemy
    boxFill.Transparency = Settings.BoxFillTransparency

    local namePlate = Drawing.new("Square")
    namePlate.Visible = false
    namePlate.Filled = true
    namePlate.Color = Color3.fromRGB(10, 10, 16)
    namePlate.Transparency = 0.55

    local nameUnderline = Drawing.new("Line")
    nameUnderline.Visible = false
    nameUnderline.Color = Colors.Enemy
    nameUnderline.Thickness = 1

    local healthGhost = Drawing.new("Square")
    healthGhost.Visible = false
    healthGhost.Filled = true
    healthGhost.Color = Color3.fromRGB(255, 255, 255)
    healthGhost.Transparency = 0.5

    local orbitDots = {}
    for i = 1, 4 do
        local d = newCircle(3)
        d.Filled = true
        orbitDots[i] = d
    end
    local jointDots = {}
    for i = 1, 14 do jointDots[i] = newCircle(3) end
    local healthDots = {}
    for i = 1, 14 do healthDots[i] = newCircle(3) end

    local arrowLines = newLinePool(4)
    local arrowText = Drawing.new("Text")
    arrowText.Visible = false
    arrowText.Center = true
    arrowText.Size = Settings.TextSize
    arrowText.Font = Settings.TextFont
    arrowText.Outline = true

    Drawings.ESP[player] = {
        Box = box,
        BoxUnderlay = newLinePool(8),
        Connectors = newLinePool(4),
        Diagonals = newLinePool(2),
        Wings = newLinePool(12),
        Fill = boxFill,
        FillStrips = newSquarePool(6),
        Ring = newCircle(40),
        Ring2 = newCircle(48),
        CenterDot = newCircle(3),
        OrbitDots = orbitDots,
        Tracer = tracer,
        Tracers = newLinePool(20),
        HealthBar = healthBar,
        HealthTicks = newLinePool(5),
        HealthStrips = newSquarePool(5),
        HealthGhost = healthGhost,
        Info = info,
        NamePlate = namePlate,
        NameUnderline = nameUnderline,
        Snapline = snapline,
        Arrow = { Lines = arrowLines, Dot = newCircle(7), Text = arrowText },
        JointDots = jointDots,
        HealthDots = healthDots,
        -- runtime state (not drawings)
        GhostHealth = nil,
        LastHealth = nil,
        DamageFlashValue = 0,
        VisibleToCamera = true,
        NextVisCheck = 0
    }
end

local function RestorePlayerMaterials(player)
    local esp = Drawings.ESP[player]
    if not esp or not esp.MatOriginals then return end
    for part, original in pairs(esp.MatOriginals) do
        pcall(function()
            part.Material = original.Material
            part.Color = original.Color
        end)
    end
    esp.MatOriginals = nil
end

local function RemoveESP(player)
    RestorePlayerMaterials(player)
    local esp = Drawings.ESP[player]
    if esp then
        local function wipe(t)
            if not t then return end
            if t.Remove then
                pcall(function() t:Remove() end)
                return
            end
            for _, obj in pairs(t) do
                if obj then wipe(obj) end
            end
        end
        local function wipeOne(o) if o then o:Remove() end end
        wipe(esp.Box); wipe(esp.BoxUnderlay); wipe(esp.Connectors); wipe(esp.Diagonals); wipe(esp.Wings)
        wipeOne(esp.Fill); wipe(esp.FillStrips)
        wipeOne(esp.Ring); wipeOne(esp.Ring2); wipeOne(esp.CenterDot); wipe(esp.OrbitDots)
        wipeOne(esp.Tracer); wipe(esp.Tracers)
        wipe(esp.HealthBar); wipe(esp.HealthTicks); wipe(esp.HealthStrips); wipeOne(esp.HealthGhost)
        wipe(esp.Info); wipeOne(esp.NamePlate); wipeOne(esp.NameUnderline)
        wipeOne(esp.Snapline); wipe(esp.Arrow); wipe(esp.JointDots)
        wipe(esp.HealthDots)
        Drawings.ESP[player] = nil
    end
    
    local highlight = Highlights[player]
    if highlight then
        highlight:Destroy()
        Highlights[player] = nil
    end
    
    local skeleton = Drawings.Skeleton[player]
    if skeleton then
        for _, line in pairs(skeleton) do
            line:Remove()
        end
        Drawings.Skeleton[player] = nil
    end
end

-- Resolve a colour for one element of one player.
-- kind: "Box" | "Tracer" | "Text" | "Skeleton" (nil = legacy behaviour).
-- The legacy master Rainbow toggles still win for their element, for
-- backward compatibility with old configs; otherwise the per-element
-- Dawnlight colour mode decides (see ElementColor).
-- Role detection (Dawnlight v2): player attributes first (Rob Rush uses
-- RRRole = "Police" | "Criminal" | anything else = Civilian), then team-name
-- heuristics. Returns "Police" | "Criminal" | "Civilian".
local function GetPlayerRole(player)
    local roleAttr = nil
    pcall(function()
        roleAttr = player:GetAttribute("RRRole") or player:GetAttribute("Role")
    end)
    local text = ""
    if type(roleAttr) == "string" and roleAttr ~= "" then
        text = roleAttr
    elseif player.Team and player.Team.Name then
        text = player.Team.Name
    end
    local lower = string.lower(text)
    if lower:find("police", 1, true) or lower:find("cop", 1, true) or lower:find("officer", 1, true) then
        return "Police"
    end
    if lower:find("criminal", 1, true) or lower:find("robber", 1, true) or lower:find("convict", 1, true) then
        return "Criminal"
    end
    return "Civilian"
end

local function IsKnocked(player)
    local state = nil
    pcall(function() state = player:GetAttribute("RRState") end)
    return state == "Knocked"
end

local function GetPlayerColor(player, kind, t, healthPct, distance)
    if Settings.RainbowEnabled then
        if kind == "Box" and Settings.RainbowBoxes and Settings.BoxESP then return Colors.Rainbow or RainbowColor(t or 0) end
        if kind == "Tracer" and Settings.RainbowTracers and Settings.TracerESP then return Colors.Rainbow or RainbowColor(t or 0) end
        if kind == "Text" and Settings.RainbowText and (Settings.NameESP or Settings.HealthESP) then return Colors.Rainbow or RainbowColor(t or 0) end
        if kind == nil and (Settings.RainbowBoxes or Settings.RainbowTracers or Settings.RainbowText) then return Colors.Rainbow or RainbowColor(t or 0) end
    end
    -- In team-less games LocalPlayer.Team is nil: everyone is an enemy
    -- (the old `player.Team == LocalPlayer.Team` check coloured them allies).
    local isAlly = LocalPlayer.Team ~= nil and player.Team ~= nil and player.Team == LocalPlayer.Team
    local teamColor = isAlly and Colors.Ally or Colors.Enemy
    if Settings.RoleColorsEnabled then
        local role = GetPlayerRole(player)
        if role == "Police" then
            teamColor = Settings.RolePoliceColor
        elseif role == "Criminal" then
            teamColor = Settings.RoleCriminalColor
        else
            teamColor = Settings.RoleCivilianColor
        end
    end
    if kind == "Box" then
        return ElementColor(Settings.ColorModeBox, teamColor, Settings.CustomBoxColor, t, healthPct, distance)
    elseif kind == "Tracer" then
        return ElementColor(Settings.ColorModeTracer, teamColor, Settings.CustomTracerColor, t, healthPct, distance)
    elseif kind == "Text" then
        return ElementColor(Settings.ColorModeText, teamColor, Settings.CustomTextColor, t, healthPct, distance)
    elseif kind == "Skeleton" then
        return ElementColor(Settings.ColorModeSkeleton, teamColor, Settings.SkeletonColor, t, healthPct, distance)
    end
    return teamColor
end

local function GetBoxCorners(cf, size)
    local corners = {
        Vector3.new(-size.X/2, -size.Y/2, -size.Z/2),
        Vector3.new(-size.X/2, -size.Y/2, size.Z/2),
        Vector3.new(-size.X/2, size.Y/2, -size.Z/2),
        Vector3.new(-size.X/2, size.Y/2, size.Z/2),
        Vector3.new(size.X/2, -size.Y/2, -size.Z/2),
        Vector3.new(size.X/2, -size.Y/2, size.Z/2),
        Vector3.new(size.X/2, size.Y/2, -size.Z/2),
        Vector3.new(size.X/2, size.Y/2, size.Z/2)
    }
    
    for i, corner in ipairs(corners) do
        corners[i] = cf:PointToWorldSpace(corner)
    end
    
    return corners
end

local function GetTracerOrigin()
    local origin = Settings.TracerOrigin
    if origin == "Bottom" then
        return Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y)
    elseif origin == "Top" then
        return Vector2.new(Camera.ViewportSize.X/2, 0)
    elseif origin == "Mouse" then
        return UserInputService:GetMouseLocation()
    else
        return Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
    end
end

--[[ Dawnlight exclusive: off-screen edge arrows.
     Runs before UpdateESP's early returns because off-screen targets are
     exactly the ones those returns bail out on. Direction is computed from
     camera-space coordinates (right/up/forward dot products); behind-camera
     targets get their screen direction flipped, the standard trick, then
     the direction is clamped onto a margined rectangle at the screen edge.
     All drawing objects come from the pooled esp.Arrow set. ]]
local function UpdateOffscreenArrows(player)
    local esp = Drawings.ESP[player]
    if not esp or not esp.Arrow then return end
    local function hideArrow()
        for _, l in ipairs(esp.Arrow.Lines) do l.Visible = false end
        esp.Arrow.Dot.Visible = false
        esp.Arrow.Text.Visible = false
    end
    if not Settings.Enabled or not Settings.OffscreenArrows then hideArrow(); return end
    local character = player.Character
    local rootPart = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChild("Humanoid")
    if not rootPart or not humanoid or humanoid.Health <= 0 then hideArrow(); return end
    local distance = (rootPart.Position - Camera.CFrame.Position).Magnitude
    if distance > Settings.MaxDistance then hideArrow(); return end
    if Settings.TeamCheck and LocalPlayer.Team ~= nil and player.Team == LocalPlayer.Team and not Settings.ShowTeam then
        hideArrow(); return
    end
    local _, onScreen = Camera:WorldToViewportPoint(rootPart.Position)
    if onScreen then hideArrow(); return end -- on-screen players use the normal ESP

    local cf = Camera.CFrame
    local rel = rootPart.Position - cf.Position
    local x = rel:Dot(cf.RightVector)
    local y = rel:Dot(cf.UpVector)
    local forward = rel:Dot(cf.LookVector) -- >0 = in front of the camera
    local dirX, dirY = x, -y -- screen space: +Y is down
    if forward < 0 then dirX, dirY = -dirX, -dirY end -- behind camera: flip
    local mag = math.sqrt(dirX * dirX + dirY * dirY)
    if mag < 0.001 then dirX, dirY, mag = 0, 1, 1 end
    dirX, dirY = dirX / mag, dirY / mag

    local vp = Camera.ViewportSize
    local margin = Settings.ArrowMargin or 48
    local halfW, halfH = vp.X / 2 - margin, vp.Y / 2 - margin
    local scale = math.huge
    if math.abs(dirX) > 0.001 then scale = math.min(scale, halfW / math.abs(dirX)) end
    if math.abs(dirY) > 0.001 then scale = math.min(scale, halfH / math.abs(dirY)) end
    local center = Vector2.new(vp.X / 2, vp.Y / 2)
    local edge = center + Vector2.new(dirX, dirY) * scale

    local size = Settings.ArrowSize or 14
    local dir = Vector2.new(dirX, dirY)
    local perp = Vector2.new(-dirY, dirX)
    local tip = edge + dir * size
    local back = edge - dir * size
    local sideA = edge + perp * size
    local sideB = edge - perp * size

    local pct = humanoid.Health / math.max(humanoid.MaxHealth, 1)
    local color = GetPlayerColor(player, "Box", 0, pct, distance)
    local alpha = DistanceAlpha(distance)
    if pct <= (Settings.LowHealthThreshold or 30) / 100 then
        color = color:Lerp(Color3.fromRGB(255, 255, 255), PulseWave() * 0.5)
    end
    local lines = esp.Arrow.Lines
    for _, l in ipairs(lines) do l.Visible = false end
    local style = Settings.ArrowStyle or "Diamond"
    if style == "Diamond" then
        SetLine(lines[1], tip, sideA, color, 1.5, alpha)
        SetLine(lines[2], sideA, back, color, 1.5, alpha)
        SetLine(lines[3], back, sideB, color, 1.5, alpha)
        SetLine(lines[4], sideB, tip, color, 1.5, alpha)
        esp.Arrow.Dot.Visible = false
    elseif style == "Triangle" then
        SetLine(lines[1], tip, sideA - dir * size, color, 1.5, alpha)
        SetLine(lines[2], sideA - dir * size, sideB - dir * size, color, 1.5, alpha)
        SetLine(lines[3], sideB - dir * size, tip, color, 1.5, alpha)
        esp.Arrow.Dot.Visible = false
    elseif style == "Chevron" then
        local midA = edge + perp * size * 1.2
        local midB = edge - perp * size * 1.2
        SetLine(lines[1], midA, tip, color, 2, alpha)
        SetLine(lines[2], tip, midB, color, 2, alpha)
        esp.Arrow.Dot.Visible = false
    else -- Dot
        esp.Arrow.Dot.Position = edge
        esp.Arrow.Dot.Radius = size * 0.5
        esp.Arrow.Dot.Color = color
        esp.Arrow.Dot.Transparency = alpha
        esp.Arrow.Dot.Visible = true
    end

    if Settings.ArrowShowDistance then
        esp.Arrow.Text.Text = FormatDistance(distance)
        esp.Arrow.Text.Position = edge - dir * (size + 14)
        esp.Arrow.Text.Color = GetPlayerColor(player, "Text", 0, pct, distance)
        esp.Arrow.Text.Transparency = alpha
        esp.Arrow.Text.Visible = true
    else
        esp.Arrow.Text.Visible = false
    end
end

local function UpdateESP(player)
    if not Settings.Enabled then return end

    local esp = Drawings.ESP[player]
    if not esp then return end

    -- Dawnlight: reset every pooled drawing each frame; the render paths
    -- below re-show what applies. This guarantees no stale art survives
    -- any early return (off-screen, team check, dead, missing character).
    HidePlayerESP(player)
    UpdateOffscreenArrows(player)
    
    local character = player.Character
    if not character then 
        -- Hide all drawings if character doesn't exist
        for _, obj in pairs(esp.Box) do obj.Visible = false end
        esp.Tracer.Visible = false
        for _, obj in pairs(esp.HealthBar) do obj.Visible = false end
        for _, obj in pairs(esp.Info) do obj.Visible = false end
        esp.Snapline.Visible = false
        
        local skeleton = Drawings.Skeleton[player]
        if skeleton then
            for _, line in pairs(skeleton) do
                line.Visible = false
            end
        end
        return 
    end
    
    local rootPart = character:FindFirstChild("HumanoidRootPart")
    if not rootPart then 
        -- Hide all drawings if rootPart doesn't exist
        for _, obj in pairs(esp.Box) do obj.Visible = false end
        esp.Tracer.Visible = false
        for _, obj in pairs(esp.HealthBar) do obj.Visible = false end
        for _, obj in pairs(esp.Info) do obj.Visible = false end
        esp.Snapline.Visible = false
        
        local skeleton = Drawings.Skeleton[player]
        if skeleton then
            for _, line in pairs(skeleton) do
                line.Visible = false
            end
        end
        return 
    end
    
    -- Early screen check to hide all drawings if player is off screen
    local _, isOnScreen = Camera:WorldToViewportPoint(rootPart.Position)
    if not isOnScreen then
        for _, obj in pairs(esp.Box) do obj.Visible = false end
        esp.Tracer.Visible = false
        for _, obj in pairs(esp.HealthBar) do obj.Visible = false end
        for _, obj in pairs(esp.Info) do obj.Visible = false end
        esp.Snapline.Visible = false
        
        local skeleton = Drawings.Skeleton[player]
        if skeleton then
            for _, line in pairs(skeleton) do
                line.Visible = false
            end
        end
        return
    end
    
    local humanoid = character:FindFirstChild("Humanoid")
    if not humanoid or humanoid.Health <= 0 or (Settings.HideKnocked and IsKnocked(player)) then
        for _, obj in pairs(esp.Box) do obj.Visible = false end
        esp.Tracer.Visible = false
        for _, obj in pairs(esp.HealthBar) do obj.Visible = false end
        for _, obj in pairs(esp.Info) do obj.Visible = false end
        esp.Snapline.Visible = false
        
        local skeleton = Drawings.Skeleton[player]
        if skeleton then
            for _, line in pairs(skeleton) do
                line.Visible = false
            end
        end
        return
    end
    
    if esp.FadeChar ~= character then
        esp.FadeChar = character
        esp.FadeBorn = tick()
    end

    local pos, onScreen = Camera:WorldToViewportPoint(rootPart.Position)
    local distance = (rootPart.Position - Camera.CFrame.Position).Magnitude
    
    if not onScreen or distance > Settings.MaxDistance then
        for _, obj in pairs(esp.Box) do obj.Visible = false end
        esp.Tracer.Visible = false
        for _, obj in pairs(esp.HealthBar) do obj.Visible = false end
        for _, obj in pairs(esp.Info) do obj.Visible = false end
        esp.Snapline.Visible = false
        return
    end
    
    if Settings.TeamCheck and player.Team == LocalPlayer.Team and not Settings.ShowTeam then
        for _, obj in pairs(esp.Box) do obj.Visible = false end
        esp.Tracer.Visible = false
        for _, obj in pairs(esp.HealthBar) do obj.Visible = false end
        for _, obj in pairs(esp.Info) do obj.Visible = false end
        esp.Snapline.Visible = false
        return
    end

    -- Role filter (HidePlayerESP already ran this frame, so returning is enough).
    if Settings.RoleFilterEnabled then
        local role = GetPlayerRole(player)
        local showRole = (role == "Police" and Settings.RoleShowPolice)
            or (role == "Criminal" and Settings.RoleShowCriminal)
            or (role == "Civilian" and Settings.RoleShowCivilian)
        if not showRole then return end
    end
    
    local healthPctNow = humanoid.Health / math.max(humanoid.MaxHealth, 1)
    local distanceNow = (rootPart.Position - Camera.CFrame.Position).Magnitude
    local color = GetPlayerColor(player, "Box", 0, healthPctNow, distanceNow)
    local distAlpha = DistanceAlpha(distanceNow)
    if Settings.FadeInEnabled and esp.FadeBorn then
        local fp = math.clamp((tick() - esp.FadeBorn) / math.max(Settings.FadeDuration or 0.6, 0.01), 0, 1)
        distAlpha = distAlpha * (0.15 + 0.85 * fp)
    end
    local size = character:GetExtentsSize()
    local cf = rootPart.CFrame
    
    local top, top_onscreen = Camera:WorldToViewportPoint(cf * CFrame.new(0, size.Y/2, 0).Position)
    local bottom, bottom_onscreen = Camera:WorldToViewportPoint(cf * CFrame.new(0, -size.Y/2, 0).Position)
    
    if not top_onscreen or not bottom_onscreen then
        for _, obj in pairs(esp.Box) do obj.Visible = false end
        return
    end
    
    local screenSize = bottom.Y - top.Y
    local boxWidth = screenSize * 0.65
    local boxPosition = Vector2.new(top.X - boxWidth/2, top.Y)
    local boxSize = Vector2.new(boxWidth, screenSize)

    -- Dawnlight frame spacing: static padding + optional breathing scale.
    do
        local pad = Settings.BoxPadding or 0
        local breathe = 0
        if Settings.AnimationEnabled and (Settings.BoxBreathing or 0) > 0 then
            breathe = (PulseWave() - 0.5) * 2 * Settings.BoxBreathing
        end
        if Settings.EntranceAnim and esp.FadeBorn then
            local ep = math.clamp((tick() - esp.FadeBorn) / 0.35, 0, 1)
            local ease = 1 - (1 - ep) * (1 - ep)
            local shrink = (1 - ease) * 0.35
            boxPosition = boxPosition + boxSize * shrink / 2
            boxSize = boxSize * (1 - shrink)
        end
        local growX = pad + breathe
        local growY = pad + breathe
        boxPosition = Vector2.new(boxPosition.X - growX, boxPosition.Y - growY)
        boxSize = Vector2.new(boxSize.X + growX * 2, boxSize.Y + growY * 2)
        boxWidth = boxSize.X
    end
    
    -- Hide all box parts by default
    for _, obj in pairs(esp.Box) do
        obj.Visible = false
    end
    
    if Settings.BoxESP then
        if Settings.BoxStyle == "ThreeD" or Settings.BoxStyle == "Wireframe" then
            local front = {
                TL = Camera:WorldToViewportPoint((cf * CFrame.new(-size.X/2, size.Y/2, -size.Z/2)).Position),
                TR = Camera:WorldToViewportPoint((cf * CFrame.new(size.X/2, size.Y/2, -size.Z/2)).Position),
                BL = Camera:WorldToViewportPoint((cf * CFrame.new(-size.X/2, -size.Y/2, -size.Z/2)).Position),
                BR = Camera:WorldToViewportPoint((cf * CFrame.new(size.X/2, -size.Y/2, -size.Z/2)).Position)
            }
            
            local back = {
                TL = Camera:WorldToViewportPoint((cf * CFrame.new(-size.X/2, size.Y/2, size.Z/2)).Position),
                TR = Camera:WorldToViewportPoint((cf * CFrame.new(size.X/2, size.Y/2, size.Z/2)).Position),
                BL = Camera:WorldToViewportPoint((cf * CFrame.new(-size.X/2, -size.Y/2, size.Z/2)).Position),
                BR = Camera:WorldToViewportPoint((cf * CFrame.new(size.X/2, -size.Y/2, size.Z/2)).Position)
            }
            
            if not (front.TL.Z > 0 and front.TR.Z > 0 and front.BL.Z > 0 and front.BR.Z > 0 and
                   back.TL.Z > 0 and back.TR.Z > 0 and back.BL.Z > 0 and back.BR.Z > 0) then
                for _, obj in pairs(esp.Box) do obj.Visible = false end
                return
            end
            
            -- Convert to Vector2
            local function toVector2(v3) return Vector2.new(v3.X, v3.Y) end
            front.TL, front.TR = toVector2(front.TL), toVector2(front.TR)
            front.BL, front.BR = toVector2(front.BL), toVector2(front.BR)
            back.TL, back.TR = toVector2(back.TL), toVector2(back.TR)
            back.BL, back.BR = toVector2(back.BL), toVector2(back.BR)
            
            -- Front face
            esp.Box.TopLeft.From = front.TL
            esp.Box.TopLeft.To = front.TR
            esp.Box.TopLeft.Visible = true
            
            esp.Box.TopRight.From = front.TR
            esp.Box.TopRight.To = front.BR
            esp.Box.TopRight.Visible = true
            
            esp.Box.BottomLeft.From = front.BL
            esp.Box.BottomLeft.To = front.BR
            esp.Box.BottomLeft.Visible = true
            
            esp.Box.BottomRight.From = front.TL
            esp.Box.BottomRight.To = front.BL
            esp.Box.BottomRight.Visible = true
            
            -- Back face
            esp.Box.Left.From = back.TL
            esp.Box.Left.To = back.TR
            esp.Box.Left.Visible = true
            
            esp.Box.Right.From = back.TR
            esp.Box.Right.To = back.BR
            esp.Box.Right.Visible = true
            
            esp.Box.Top.From = back.BL
            esp.Box.Top.To = back.BR
            esp.Box.Top.Visible = true
            
            esp.Box.Bottom.From = back.TL
            esp.Box.Bottom.To = back.BL
            esp.Box.Bottom.Visible = true
            
            -- Connecting lines (Dawnlight fix: persistent pooled connectors.
            -- The original code allocated 4 Drawing.new lines EVERY frame
            -- and removed them a frame later, causing flicker + API spam.)
            if esp.Connectors then
                SetLine(esp.Connectors[1], front.TL, back.TL, color, Settings.BoxThickness, distAlpha)
                SetLine(esp.Connectors[2], front.TR, back.TR, color, Settings.BoxThickness, distAlpha)
                SetLine(esp.Connectors[3], front.BL, back.BL, color, Settings.BoxThickness, distAlpha)
                SetLine(esp.Connectors[4], front.BR, back.BR, color, Settings.BoxThickness, distAlpha)
                if Settings.BoxStyle == "Wireframe" and esp.Diagonals then
                    -- Face diagonals: the "technical blueprint" wireframe look.
                    SetLine(esp.Diagonals[1], front.TL, front.BR, color, Settings.BoxThickness, distAlpha)
                    SetLine(esp.Diagonals[2], front.TR, back.BL, color, Settings.BoxThickness, distAlpha)
                end
            end
            
        elseif Settings.BoxStyle == "Corner" then
            local cornerSize = math.max(boxWidth, 1) * (Settings.CornerLength or 0.2)
            
            esp.Box.TopLeft.From = boxPosition
            esp.Box.TopLeft.To = boxPosition + Vector2.new(cornerSize, 0)
            esp.Box.TopLeft.Visible = true
            
            esp.Box.TopRight.From = boxPosition + Vector2.new(boxSize.X, 0)
            esp.Box.TopRight.To = boxPosition + Vector2.new(boxSize.X - cornerSize, 0)
            esp.Box.TopRight.Visible = true
            
            esp.Box.BottomLeft.From = boxPosition + Vector2.new(0, boxSize.Y)
            esp.Box.BottomLeft.To = boxPosition + Vector2.new(cornerSize, boxSize.Y)
            esp.Box.BottomLeft.Visible = true
            
            esp.Box.BottomRight.From = boxPosition + Vector2.new(boxSize.X, boxSize.Y)
            esp.Box.BottomRight.To = boxPosition + Vector2.new(boxSize.X - cornerSize, boxSize.Y)
            esp.Box.BottomRight.Visible = true
            
            esp.Box.Left.From = boxPosition
            esp.Box.Left.To = boxPosition + Vector2.new(0, cornerSize)
            esp.Box.Left.Visible = true
            
            esp.Box.Right.From = boxPosition + Vector2.new(boxSize.X, 0)
            esp.Box.Right.To = boxPosition + Vector2.new(boxSize.X, cornerSize)
            esp.Box.Right.Visible = true
            
            esp.Box.Top.From = boxPosition + Vector2.new(0, boxSize.Y)
            esp.Box.Top.To = boxPosition + Vector2.new(0, boxSize.Y - cornerSize)
            esp.Box.Top.Visible = true
            
            esp.Box.Bottom.From = boxPosition + Vector2.new(boxSize.X, boxSize.Y)
            esp.Box.Bottom.To = boxPosition + Vector2.new(boxSize.X, boxSize.Y - cornerSize)
            esp.Box.Bottom.Visible = true
            
        elseif Settings.BoxStyle == "Galaxy" then
            -- Dawnlight exclusive: deep-space frame. Ring + deterministic
            -- twinkling stars scattered inside the box; the Aura Fill block
            -- below forces Gradient bands for Galaxy regardless of FillStyle.
            local ctr = boxPosition + boxSize/2
            local baseR = math.max(boxSize.X, boxSize.Y) * 0.62
            if esp.Ring then
                esp.Ring.Position = ctr
                esp.Ring.Radius = baseR * (0.96 + 0.08 * PulseWave())
                esp.Ring.Color = color
                esp.Ring.Thickness = Settings.BoxThickness
                esp.Ring.Transparency = distAlpha * 0.8
                esp.Ring.Filled = false
                esp.Ring.Visible = true
            end
            for i, dot in ipairs(esp.OrbitDots) do
                local fx = HashNoise(i * 1.7, 3.1)
                local fy = HashNoise(i * 2.3, 9.4)
                dot.Position = boxPosition + Vector2.new(boxSize.X * fx, boxSize.Y * fy)
                local tw = 0.45 + 0.55 * HashNoise(i, math.floor(tick() * 2))
                dot.Radius = 1.5 + 2 * tw
                dot.Color = PaletteColor(i / 4 + tick() * 0.03)
                dot.Filled = true
                dot.Transparency = distAlpha * (0.3 + 0.7 * tw)
                dot.Visible = true
            end

        elseif Settings.BoxStyle == "Diamond" then
            local tc = boxPosition + Vector2.new(boxSize.X/2, 0)
            local rc = boxPosition + Vector2.new(boxSize.X, boxSize.Y/2)
            local bc = boxPosition + Vector2.new(boxSize.X/2, boxSize.Y)
            local lc = boxPosition + Vector2.new(0, boxSize.Y/2)
            local ctr = boxPosition + boxSize/2
            local function tickTo(vertex)
                return ctr:Lerp(vertex, 0.72)
            end
            SetLine(esp.Box.TopLeft, tc, rc, color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.TopRight, rc, bc, color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.BottomLeft, bc, lc, color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.BottomRight, lc, tc, color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.Left, tc, tickTo(tc), color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.Right, rc, tickTo(rc), color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.Top, bc, tickTo(bc), color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.Bottom, lc, tickTo(lc), color, Settings.BoxThickness, distAlpha)

        elseif Settings.BoxStyle == "Octagon" then
            local ctr = boxPosition + boxSize/2
            local rx, ry = boxSize.X/2, boxSize.Y/2
            local pts = {}
            for i = 1, 8 do
                local a = math.rad(22.5 + (i - 1) * 45)
                pts[i] = ctr + Vector2.new(math.cos(a) * rx, math.sin(a) * ry)
            end
            local names = {"TopLeft","TopRight","BottomLeft","BottomRight","Left","Right","Top","Bottom"}
            for i = 1, 8 do
                SetLine(esp.Box[names[i]], pts[i], pts[i % 8 + 1], color, Settings.BoxThickness, distAlpha)
            end

        elseif Settings.BoxStyle == "Circle" or Settings.BoxStyle == "Halo" or Settings.BoxStyle == "Sigil" or Settings.BoxStyle == "Aura" then
            local ctr = boxPosition + boxSize/2
            local baseR = math.max(boxSize.X, boxSize.Y) * 0.62
            local pulse = PulseWave()
            local ringR = baseR
            if Settings.BoxStyle == "Aura" then
                ringR = baseR * (0.94 + 0.12 * pulse)
            end
            if esp.Ring then
                esp.Ring.Position = ctr
                esp.Ring.Radius = ringR
                esp.Ring.Color = color
                esp.Ring.Thickness = Settings.BoxThickness
                esp.Ring.Transparency = distAlpha
                esp.Ring.Filled = false
                esp.Ring.Visible = true
            end
            if Settings.BoxStyle == "Halo" then
                local spin = tick() * 1.6
                for i, dot in ipairs(esp.OrbitDots) do
                    local a = spin + (i - 1) * math.pi/2
                    dot.Position = ctr + Vector2.new(math.cos(a) * ringR, math.sin(a) * ringR)
                    dot.Radius = 3
                    dot.Color = GetPlayerColor(player, "Box", (i - 1) / 4, healthPctNow, distanceNow)
                    dot.Transparency = distAlpha
                    dot.Visible = true
                end
            elseif Settings.BoxStyle == "Sigil" then
                if esp.Ring2 then
                    esp.Ring2.Position = ctr
                    esp.Ring2.Radius = ringR * 0.62
                    esp.Ring2.Color = color
                    esp.Ring2.Thickness = math.max(Settings.BoxThickness - 0.5, 0.5)
                    esp.Ring2.Transparency = distAlpha * 0.6
                    esp.Ring2.Filled = false
                    esp.Ring2.Visible = true
                end
                local tri = {}
                for i = 1, 3 do
                    local a = math.rad(-90 + (i - 1) * 120)
                    tri[i] = ctr + Vector2.new(math.cos(a) * ringR * 0.82, math.sin(a) * ringR * 0.82)
                end
                SetLine(esp.Box.TopLeft, tri[1], tri[2], color, Settings.BoxThickness, distAlpha)
                SetLine(esp.Box.TopRight, tri[2], tri[3], color, Settings.BoxThickness, distAlpha)
                SetLine(esp.Box.BottomLeft, tri[3], tri[1], color, Settings.BoxThickness, distAlpha)
                local tickNames = {"BottomRight","Left","Right","Top"}
                local baseA = tick() * (Settings.ReticleSpinSpeed or 0.8)
                for i, name in ipairs(tickNames) do
                    local a = baseA + (i - 1) * math.pi/2
                    local dir = Vector2.new(math.cos(a), math.sin(a))
                    SetLine(esp.Box[name], ctr + dir * ringR * 1.08, ctr + dir * ringR * 1.32, color, Settings.BoxThickness, distAlpha)
                end
                if esp.CenterDot then
                    esp.CenterDot.Position = ctr
                    esp.CenterDot.Radius = 3
                    esp.CenterDot.Color = color
                    esp.CenterDot.Filled = true
                    esp.CenterDot.Transparency = distAlpha
                    esp.CenterDot.Visible = true
                end
            elseif Settings.BoxStyle == "Aura" then
                if esp.Ring2 then
                    esp.Ring2.Position = ctr
                    esp.Ring2.Radius = ringR * 0.78
                    esp.Ring2.Color = GetPlayerColor(player, "Box", 0.5, healthPctNow, distanceNow)
                    esp.Ring2.Thickness = Settings.BoxThickness
                    esp.Ring2.Transparency = distAlpha * (0.35 + 0.3 * pulse)
                    esp.Ring2.Filled = false
                    esp.Ring2.Visible = true
                end
            end

        elseif Settings.BoxStyle == "Cross" then
            local tc = boxPosition + Vector2.new(boxSize.X/2, 0)
            local rc = boxPosition + Vector2.new(boxSize.X, boxSize.Y/2)
            local bc = boxPosition + Vector2.new(boxSize.X/2, boxSize.Y)
            local lc = boxPosition + Vector2.new(0, boxSize.Y/2)
            local L = math.max(boxSize.X, boxSize.Y) * 0.16
            local D = Vector2.new(L * 0.7, L * 0.7)
            SetLine(esp.Box.Top, tc, tc + Vector2.new(0, -L), color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.Bottom, bc, bc + Vector2.new(0, L), color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.Left, lc, lc + Vector2.new(-L, 0), color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.Right, rc, rc + Vector2.new(L, 0), color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.TopLeft, boxPosition, boxPosition - D, color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.TopRight, boxPosition + Vector2.new(boxSize.X, 0), boxPosition + Vector2.new(boxSize.X, 0) + Vector2.new(D.X, -D.Y), color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.BottomLeft, boxPosition + Vector2.new(0, boxSize.Y), boxPosition + Vector2.new(0, boxSize.Y) + Vector2.new(-D.X, D.Y), color, Settings.BoxThickness, distAlpha)
            SetLine(esp.Box.BottomRight, boxPosition + boxSize, boxPosition + boxSize + D, color, Settings.BoxThickness, distAlpha)

        else -- Full box
            esp.Box.Left.From = boxPosition
            esp.Box.Left.To = boxPosition + Vector2.new(0, boxSize.Y)
            esp.Box.Left.Visible = true
            
            esp.Box.Right.From = boxPosition + Vector2.new(boxSize.X, 0)
            esp.Box.Right.To = boxPosition + Vector2.new(boxSize.X, boxSize.Y)
            esp.Box.Right.Visible = true
            
            esp.Box.Top.From = boxPosition
            esp.Box.Top.To = boxPosition + Vector2.new(boxSize.X, 0)
            esp.Box.Top.Visible = true
            
            esp.Box.Bottom.From = boxPosition + Vector2.new(0, boxSize.Y)
            esp.Box.Bottom.To = boxPosition + Vector2.new(boxSize.X, boxSize.Y)
            esp.Box.Bottom.Visible = true
            
            esp.Box.TopLeft.Visible = false
            esp.Box.TopRight.Visible = false
            esp.Box.BottomLeft.Visible = false
            esp.Box.BottomRight.Visible = false
        end
        
        -- Dawnlight post-pass: per-segment gradient colour (palette/rainbow/
        -- health/threat modes use the segment index as t), pulse thickness,
        -- damage flash, then glow/shadow underlay copied from the final lines.
        local dmgFlash = 0
        if Settings.DamageFlash then
            if esp.LastHealth ~= nil and humanoid.Health < esp.LastHealth - 0.5 then
                esp.DamageFlashValue = 1
            end
            dmgFlash = esp.DamageFlashValue or 0
            esp.DamageFlashValue = math.max(0, dmgFlash - 0.06)
        end
        esp.LastHealth = humanoid.Health
        local pulseThick = Settings.BoxThickness
        if Settings.AnimationEnabled then
            pulseThick = Settings.BoxThickness * (1 + (PulseWave() - 0.5) * 0.5)
        end
        -- Low-HP chromatic pressure: box drifts red as HP falls (Threat/Health aware palettes keep their own logic via ElementColor).
        local names = {"TopLeft","TopRight","BottomLeft","BottomRight","Left","Right","Top","Bottom"}
        for i, name in ipairs(names) do
            local obj = esp.Box[name]
            if obj and obj.Visible then
                local c = GetPlayerColor(player, "Box", (i - 1) / 8, healthPctNow, distanceNow)
                if dmgFlash > 0 then c = c:Lerp(Color3.fromRGB(255, 255, 255), dmgFlash * 0.85) end
                obj.Color = c
                obj.Thickness = pulseThick
                obj.Transparency = distAlpha
            end
        end
        if esp.BoxUnderlay then
            local glow = Settings.GlowEnabled
            local shadow = not glow and Settings.BoxOutlineShadow
            for i, name in ipairs(names) do
                local src = esp.Box[name]
                local under = esp.BoxUnderlay[i]
                if under and src and src.Visible and (glow or shadow) then
                    local off = shadow and Vector2.new(1, 1) or Vector2.new(0, 0)
                    under.From = src.From + off
                    under.To = src.To + off
                    under.Color = glow and GetPlayerColor(player, "Box", (i - 1) / 8, healthPctNow, distanceNow) or Color3.fromRGB(0, 0, 0)
                    under.Thickness = glow and pulseThick * (Settings.GlowStrength or 3) or pulseThick + 1
                    under.Transparency = glow and distAlpha * 0.22 or distAlpha * 0.45
                    under.Visible = true
                elseif under then
                    under.Visible = false
                end
            end
        end
    end

    -- Dawnlight wings: flapping line-wings behind the character.
    if Settings.WingsEnabled and esp.Wings then
        local wingStyle = Settings.WingsStyle or "Angel"
        local cx = boxPosition.X + boxSize.X / 2
        local shoulder = Vector2.new(cx, boxPosition.Y + boxSize.Y * 0.32)
        local span = math.max(boxWidth, 12) * (Settings.WingsScale or 1.4)
        local flap = math.sin(tick() * 4 + #player.Name * 1.7) * 0.22
        local wingIdx = 0
        local function wline(a, b, t01)
            wingIdx = wingIdx + 1
            local l = esp.Wings[wingIdx]
            if l then
                SetLine(l, a, b, GetPlayerColor(player, "Box", t01, healthPctNow, distanceNow), Settings.BoxThickness, distAlpha)
            end
        end
        for _, s in ipairs({-1, 1}) do
            local tip = shoulder + Vector2.new(s * span, -span * 0.34 + flap * span * 0.5)
            local mid = shoulder + Vector2.new(s * span * 0.55, -span * 0.16 + flap * span * 0.35)
            local low = shoulder + Vector2.new(s * span * 0.72, span * 0.14 + flap * span * 0.4)
            local base = shoulder + Vector2.new(s * span * 0.14, span * 0.3)
            if wingStyle == "Dragon" then
                local elbow = shoulder + Vector2.new(s * span * 0.42, -span * 0.26 + flap * span * 0.4)
                wline(shoulder, elbow, 0.1)
                wline(elbow, tip, 0.3)
                wline(tip, low, 0.5)
                wline(low, base, 0.7)
                wline(elbow, base, 0.9)
            elseif wingStyle == "Tech" then
                wline(shoulder, tip, 0.1)
                wline(tip, mid, 0.3)
                wline(mid, shoulder, 0.5)
                wline(mid, low, 0.7)
                wline(low, shoulder, 0.9)
            elseif wingStyle == "Phoenix" then
                for fi = 1, 3 do
                    local tt = shoulder + Vector2.new(s * span * (1.05 - fi * 0.22), -span * (0.42 - fi * 0.13) + flap * span * 0.45)
                    wline(shoulder, tt, fi / 3 * 0.8)
                end
            else -- Angel
                wline(shoulder, tip, 0.1)
                wline(mid, tip, 0.3)
                wline(shoulder, low, 0.5)
                wline(shoulder, mid, 0.7)
            end
        end
        for i = wingIdx + 1, #esp.Wings do esp.Wings[i].Visible = false end
    end

    -- Aura glow: soft filled disc behind the box (when the Ring is free).
    if Settings.AuraGlow and esp.Ring then
        local bs = Settings.BoxStyle
        local ringBusy = bs == "Circle" or bs == "Halo" or bs == "Sigil" or bs == "Galaxy" or bs == "Aura"
        if not ringBusy then
            local ctr = boxPosition + boxSize / 2
            esp.Ring.Position = ctr
            esp.Ring.Radius = math.max(boxSize.X, boxSize.Y) * (0.58 + 0.07 * PulseWave())
            esp.Ring.Color = GetPlayerColor(player, "Box", 0.35, healthPctNow, distanceNow)
            esp.Ring.Thickness = 1
            esp.Ring.Filled = true
            esp.Ring.Transparency = distAlpha * 0.16
            esp.Ring.Visible = true
        end
    end

    -- Aura fill: Tint / Gradient bands / Scanlines inside the box rect.
    if esp.Fill then
        local fillStyle = Settings.BoxFillStyle or "None"
        local fillOn = Settings.BoxESP and (fillStyle ~= "None" or Settings.BoxStyle == "Galaxy")
        if fillOn and fillStyle == "Tint" then
            esp.Fill.Position = boxPosition
            esp.Fill.Size = boxSize
            esp.Fill.Color = GetPlayerColor(player, "Box", 0.3, healthPctNow, distanceNow)
            esp.Fill.Transparency = math.clamp(Settings.BoxFillTransparency or 0.5, 0, 1) * distAlpha
            esp.Fill.Visible = true
        elseif fillOn and (fillStyle == "Gradient" or Settings.BoxStyle == "Galaxy") and esp.FillStrips then
            esp.Fill.Visible = false
            local n = #esp.FillStrips
            local bandH = boxSize.Y / n
            for i, strip in ipairs(esp.FillStrips) do
                strip.Position = Vector2.new(boxPosition.X, boxPosition.Y + bandH * (i - 1))
                strip.Size = Vector2.new(boxSize.X, bandH + 1)
                strip.Color = GetPlayerColor(player, "Box", (i - 1) / math.max(n - 1, 1), healthPctNow, distanceNow)
                strip.Transparency = math.clamp((Settings.BoxFillTransparency or 0.5) * 1.4, 0, 1) * distAlpha
                strip.Visible = true
            end
        elseif fillOn and fillStyle == "Scanlines" and esp.FillStrips then
            esp.Fill.Visible = false
            local n = #esp.FillStrips
            for i, strip in ipairs(esp.FillStrips) do
                local y = boxPosition.Y + (boxSize.Y / (n + 1)) * i
                strip.Position = Vector2.new(boxPosition.X, y)
                strip.Size = Vector2.new(boxSize.X, 2)
                strip.Color = GetPlayerColor(player, "Box", (i - 1) / math.max(n - 1, 1), healthPctNow, distanceNow)
                strip.Transparency = distAlpha * 0.7
                strip.Visible = true
            end
        else
            esp.Fill.Visible = false
            if esp.FillStrips then for _, s in ipairs(esp.FillStrips) do s.Visible = false end end
        end
    end
    
    -- Dawnlight tracers: pooled segment list. Styles sample a curve from
    -- origin -> target; "Line" uses a single segment, the rest use the pool.
    if Settings.TracerESP and esp.Tracers and not (Settings.LODEnabled and distanceNow > (Settings.LODDistance or 450)) then
        esp.Tracer.Visible = false
        local origin = GetTracerOrigin()
        local targetPos = Vector2.new(pos.X, pos.Y)
        if Settings.TracerTarget == "Head" then
            local head = character:FindFirstChild("Head")
            if head then
                local hp, hOn = Camera:WorldToViewportPoint(head.Position)
                if hOn then targetPos = Vector2.new(hp.X, hp.Y) end
            end
        elseif Settings.TracerTarget == "BoxCenter" then
            targetPos = boxPosition + boxSize/2
        end
        local style = Settings.TracerStyle or "Line"
        local thickness = Settings.TracerThickness or 1
        if style == "Line" then
            SetLine(esp.Tracers[1], origin, targetPos, GetPlayerColor(player, "Tracer", 0, healthPctNow, distanceNow), thickness, distAlpha)
            for i = 2, #esp.Tracers do esp.Tracers[i].Visible = false end
        else
            local SEG = 16
            local delta = targetPos - origin
            local len = math.max(delta.Magnitude, 1)
            local perp = Vector2.new(-delta.Y, delta.X) / len
            local mid = (origin + targetPos) / 2
            local ctrl = mid + perp * (len * 0.25 * (Settings.TracerCurveAmount or 0.3))
            local flow = tick() * (Settings.EffectFlowSpeed or 0.15) * 8
            local nowSharp = math.floor(tick() * 14)
            local pts = { origin }
            for i = 1, SEG - 1 do
                local t = i / SEG
                local p
                if style == "Curved" then
                    p = QuadBezier(origin, ctrl, targetPos, t)
                elseif style == "Wave" then
                    local amp = (Settings.TracerWaveAmplitude or 14) * math.sin(math.pi * t)
                    local w = math.sin(t * (Settings.TracerWaveFrequency or 3) * math.pi * 2 + tick() * 6)
                    p = origin:Lerp(targetPos, t) + perp * (w * amp)
                elseif style == "Lightning" then
                    local jit = (Settings.TracerLightningJitter or 18) * math.sin(math.pi * t)
                    local n = (HashNoise(nowSharp, i) - 0.5) * 2
                    p = origin:Lerp(targetPos, t) + perp * (n * jit)
                elseif style == "Spiral" then
                    local a = t * (Settings.TracerWaveFrequency or 3) * math.pi * 2 + tick() * 4
                    local amp = (Settings.TracerWaveAmplitude or 14) * math.sin(math.pi * t)
                    local dirv = delta / len
                    local off = perp * (math.sin(a) * amp) + dirv * (math.cos(a) * amp * 0.6)
                    p = origin:Lerp(targetPos, t) + off
                elseif style == "Orbit" then
                    local amp = (Settings.TracerWaveAmplitude or 14) * math.abs(math.sin(t * math.pi * (Settings.TracerWaveFrequency or 3)))
                    p = origin:Lerp(targetPos, t) + perp * amp * 0.7
                else -- Dashed / Dotted / Comet / Beam ride the straight line
                    p = origin:Lerp(targetPos, t)
                end
                pts[#pts + 1] = p
            end
            pts[#pts + 1] = targetPos
            for i = 1, SEG do
                local line = esp.Tracers[i]
                if not line then break end
                local tMid = (i - 0.5) / SEG
                local show = true
                if style == "Dashed" then
                    show = (math.floor(tMid * 10 + flow) % 2) == 0
                elseif style == "Dotted" then
                    show = (math.floor(tMid * 22 + flow * 0.5) % 3) == 0
                end
                if show then
                    SetLine(line, pts[i], pts[i + 1],
                        GetPlayerColor(player, "Tracer", tMid, healthPctNow, distanceNow),
                        thickness, distAlpha * (style == "Comet" and (0.12 + 0.88 * tMid) or 1))
                else
                    line.Visible = false
                end
            end
            if style == "Beam" then
                local off = perp * 3
                SetLine(esp.Tracer, origin + off, targetPos + off,
                    GetPlayerColor(player, "Tracer", 0.5, healthPctNow, distanceNow), thickness, distAlpha * 0.55)
            end
            for i = SEG + 1, #esp.Tracers do esp.Tracers[i].Visible = false end
        end
    else
        esp.Tracer.Visible = false
        if esp.Tracers then for _, l in ipairs(esp.Tracers) do l.Visible = false end end
    end
    
    -- Dawnlight health: any side, segmented gradient chunks, Afterglow
    -- ghost fill, low-HP pulse, Number/Percentage/Both text formats.
    if Settings.HealthESP then
        local health = humanoid.Health
        local maxHealth = math.max(humanoid.MaxHealth, 1)
        local healthPercent = math.clamp(health / maxHealth, 0, 1)
        local side = Settings.HealthBarSide or "Left"
        if Settings.HealthStyle == "PlateBar" or Settings.HealthStyle == "TopSegmented" then side = "Top" end
        if Settings.HealthStyle == "LeftSegmented" then side = "Left" end
        local isHorizontal = (side == "Top" or side == "Bottom")
        local barThick = Settings.HealthBarWidth or 4
        local lowHp = healthPercent * 100 <= (Settings.LowHealthThreshold or 30)

        local function healthText()
            local fmt = Settings.HealthTextFormat or "Number"
            local num = math.floor(health) .. (Settings.HealthTextSuffix or "HP")
            if Settings.ShowArmor then
                local armor = nil
                pcall(function() armor = tonumber(player:GetAttribute("RRArmor")) end)
                if armor and armor > 0 then
                    num = num .. " +" .. math.floor(armor) .. "AR"
                end
            end
            local pctText = math.floor(healthPercent * 100) .. "%"
            if fmt == "Percentage" then return pctText end
            if fmt == "Both" then return num .. " (" .. pctText .. ")" end
            return num
        end
        local function healthTextColor()
            local c = HealthColor(healthPercent)
            if lowHp then c = c:Lerp(Color3.fromRGB(255, 255, 255), PulseWave() * 0.45) end
            return c
        end

        -- Afterglow ghost: holds the pre-damage value, drains slowly.
        if esp.GhostHealth == nil then esp.GhostHealth = healthPercent end
        if healthPercent < esp.GhostHealth then
            local elapsed = math.clamp(tick() - (esp.LastHealthUpdate or tick()), 0, 0.25)
            local drain = (Settings.GhostDecay or 0.35) * elapsed
            esp.GhostHealth = math.max(healthPercent, esp.GhostHealth - drain)
        else
            esp.GhostHealth = healthPercent
        end
        esp.LastHealthUpdate = tick()

        local segmented = Settings.HealthSegmented == true or Settings.HealthStyle == "TopSegmented" or Settings.HealthStyle == "LeftSegmented"
        local segCount = math.clamp(Settings.HealthSegments or 5, 2, 5)

        if (Settings.HealthStyle == "RingArc" or Settings.HealthStyle == "Pips"
            or Settings.HealthStyle == "HaloMeter") and esp.HealthDots then
            -- Dawnlight exclusive: dotted ring around the head, dots fill
            -- clockwise with HP. Uses the JointDots pool (shares it with
            -- skeleton Nodes; whichever renders last wins, by design).
            for _, o in pairs(esp.HealthBar) do o.Visible = false end
            if esp.HealthGhost then esp.HealthGhost.Visible = false end
            if esp.HealthTicks then for _, t in ipairs(esp.HealthTicks) do t.Visible = false end end
            if esp.HealthStrips then for _, s in ipairs(esp.HealthStrips) do s.Visible = false end end
            local headC = Vector2.new(boxPosition.X + boxSize.X/2, boxPosition.Y + boxSize.Y * 0.12)
            local rr = math.max(boxWidth * 0.34, 8)
            for i, dot in ipairs(esp.HealthDots) do
                local fraction = (i - 1) / #esp.HealthDots
                if fraction < healthPercent or Settings.HealthStyle == "HaloMeter" then
                    local a = math.rad(-90) + fraction * math.pi * 2
                    if Settings.HealthStyle == "Pips" then
                        dot.Position = Vector2.new(boxPosition.X + fraction * boxSize.X, boxPosition.Y - 10)
                    else
                        dot.Position = headC + Vector2.new(math.cos(a) * rr, math.sin(a) * rr)
                    end
                    dot.Radius = 2.5
                    dot.Color = fraction < healthPercent and healthTextColor() or Color3.fromRGB(55, 55, 65)
                    dot.Filled = true
                    dot.Transparency = distAlpha
                    dot.Visible = true
                else
                    dot.Visible = false
                end
            end
        elseif Settings.HealthStyle == "Text" or Settings.HealthStyle == "CriticalBadge" then
            for _, o in pairs(esp.HealthBar) do if o ~= esp.HealthBar.Text then o.Visible = false end end
            if esp.HealthGhost then esp.HealthGhost.Visible = false end
            if esp.HealthTicks then for _, t in ipairs(esp.HealthTicks) do t.Visible = false end end
            if esp.HealthStrips then for _, s in ipairs(esp.HealthStrips) do s.Visible = false end end
            esp.HealthBar.Text.Text = Settings.HealthStyle == "CriticalBadge"
                and ((lowHp and "[CRITICAL] " or "[HP] ") .. healthText()) or healthText()
            esp.HealthBar.Text.Color = healthTextColor()
            esp.HealthBar.Text.Position = Vector2.new(boxPosition.X + boxSize.X/2, boxPosition.Y + boxSize.Y + 16)
            esp.HealthBar.Text.Transparency = distAlpha
            esp.HealthBar.Text.Visible = true
        else
            local barLen = isHorizontal and boxSize.X or math.max(screenSize * 0.8, 1)
            local barPos
            if side == "Right" then
                barPos = Vector2.new(boxPosition.X + boxSize.X + 4, boxPosition.Y + (boxSize.Y - barLen)/2)
            elseif side == "Top" then
                barPos = Vector2.new(boxPosition.X, boxPosition.Y - barThick - 5)
            elseif side == "Bottom" then
                barPos = Vector2.new(boxPosition.X, boxPosition.Y + boxSize.Y + 5)
            else -- Left
                barPos = Vector2.new(boxPosition.X - barThick - 4, boxPosition.Y + (boxSize.Y - barLen)/2)
            end

            local outline = esp.HealthBar.Outline
            outline.Color = Color3.fromRGB(0, 0, 0)
            outline.Transparency = distAlpha * 0.85
            if isHorizontal then
                outline.Size = Vector2.new(barLen, barThick)
            else
                outline.Size = Vector2.new(barThick, barLen)
            end
            outline.Position = barPos
            outline.Visible = true

            local function anchoredRect(pctVal, thick)
                -- returns Position, Size for a fill anchored bottom (vertical) or left (horizontal)
                if isHorizontal then
                    local inset = math.max(barThick - thick, 0) / 2
                    return Vector2.new(barPos.X, barPos.Y + inset),
                           Vector2.new(barLen * pctVal, thick)
                else
                    local inset = math.max(barThick - thick, 0) / 2
                    return Vector2.new(barPos.X + inset, barPos.Y + barLen * (1 - pctVal)),
                           Vector2.new(thick, barLen * pctVal)
                end
            end

            -- Ghost (drawn under the real fill)
            if Settings.HealthGhost and esp.HealthGhost then
                local gp, gs = anchoredRect(esp.GhostHealth or healthPercent, math.max(barThick - 2, 1))
                esp.HealthGhost.Position = gp
                esp.HealthGhost.Size = gs
                esp.HealthGhost.Color = Color3.fromRGB(255, 255, 255)
                esp.HealthGhost.Transparency = distAlpha * 0.45
                esp.HealthGhost.Visible = healthPercent < 1
            elseif esp.HealthGhost then
                esp.HealthGhost.Visible = false
            end

            -- Segmented chunks replace the single fill.
            if segmented and esp.HealthStrips then
                esp.HealthBar.Fill.Visible = false
                for i = 1, #esp.HealthStrips do
                    local strip = esp.HealthStrips[i]
                    if i <= segCount then
                        local fromBottom = i - 1 -- 0 = bottom/left chunk
                        local f = math.clamp(healthPercent * segCount - fromBottom, 0, 1)
                        if f > 0 then
                            local segColor = Settings.HealthGradient
                                and Color3.fromRGB(255, 40, 40):Lerp(Color3.fromRGB(40, 255, 120), (fromBottom + 0.5) / segCount)
                                or HealthColor(healthPercent)
                            if lowHp then segColor = segColor:Lerp(Color3.fromRGB(255, 255, 255), PulseWave() * 0.4) end
                            if isHorizontal then
                                local chunkW = barLen / segCount
                                strip.Position = Vector2.new(barPos.X + chunkW * fromBottom, barPos.Y + 1)
                                strip.Size = Vector2.new(math.max(chunkW * f - 1, 0), math.max(barThick - 2, 1))
                            else
                                local chunkH = barLen / segCount
                                strip.Position = Vector2.new(barPos.X + 1, barPos.Y + barLen - chunkH * (fromBottom + 1))
                                strip.Size = Vector2.new(math.max(barThick - 2, 1), math.max(chunkH * f - 1, 0))
                            end
                            strip.Color = segColor
                            strip.Transparency = distAlpha
                            strip.Visible = true
                        else
                            strip.Visible = false
                        end
                    else
                        strip.Visible = false
                    end
                end
                if esp.HealthTicks then
                    for i = 1, #esp.HealthTicks do
                        local tickLine = esp.HealthTicks[i]
                        if i < segCount then
                            local frac = i / segCount
                            if isHorizontal then
                                local x = barPos.X + barLen * frac
                                SetLine(tickLine, Vector2.new(x, barPos.Y - 1), Vector2.new(x, barPos.Y + barThick + 1), Color3.fromRGB(0, 0, 0), 1, distAlpha)
                            else
                                local y = barPos.Y + barLen * frac
                                SetLine(tickLine, Vector2.new(barPos.X - 1, y), Vector2.new(barPos.X + barThick + 1, y), Color3.fromRGB(0, 0, 0), 1, distAlpha)
                            end
                        else
                            tickLine.Visible = false
                        end
                    end
                end
            else
                esp.HealthBar.Fill.Visible = true
                local fp, fs = anchoredRect(healthPercent, math.max(barThick - 2, 1))
                esp.HealthBar.Fill.Position = fp
                esp.HealthBar.Fill.Size = fs
                esp.HealthBar.Fill.Color = healthTextColor()
                esp.HealthBar.Fill.Transparency = distAlpha
                if esp.HealthStrips then for _, s in ipairs(esp.HealthStrips) do s.Visible = false end end
                if esp.HealthTicks then for _, t in ipairs(esp.HealthTicks) do t.Visible = false end end
            end

            if Settings.HealthStyle == "Both" then
                esp.HealthBar.Text.Text = healthText()
                esp.HealthBar.Text.Color = healthTextColor()
                local tp
                if side == "Left" then
                    tp = Vector2.new(barPos.X - 8, barPos.Y + barLen/2)
                elseif side == "Right" then
                    tp = Vector2.new(barPos.X + barThick + 8, barPos.Y + barLen/2)
                elseif side == "Top" then
                    tp = Vector2.new(barPos.X + barLen/2, barPos.Y - 8)
                else
                    tp = Vector2.new(barPos.X + barLen/2, barPos.Y + barThick + 8)
                end
                esp.HealthBar.Text.Position = tp
                esp.HealthBar.Text.Transparency = distAlpha
                esp.HealthBar.Text.Visible = true
            else
                esp.HealthBar.Text.Visible = false
            end
        end
    else
        for _, obj in pairs(esp.HealthBar) do obj.Visible = false end
        if esp.HealthGhost then esp.HealthGhost.Visible = false end
        if esp.HealthTicks then for _, t in ipairs(esp.HealthTicks) do t.Visible = false end end
        if esp.HealthStrips then for _, s in ipairs(esp.HealthStrips) do s.Visible = false end end
    end
    
    -- Dawnlight nameplate: style variants, distance + tool lines, text modes.
    local textColor = GetPlayerColor(player, "Text", 0, healthPctNow, distanceNow)
    local scaledSize = Settings.TextSize
    if Settings.ScaleTextByDistance then
        local f = math.clamp(140 / math.max(distanceNow, 1), 0.55, 1.5)
        scaledSize = math.max(8, math.floor(Settings.TextSize * f))
    end
    if esp.NamePlate then esp.NamePlate.Visible = false end
    if esp.NameUnderline then esp.NameUnderline.Visible = false end

    if Settings.NameESP then
        local nameMode = Settings.NameMode or "DisplayName"
        local displayName = player.DisplayName
        if nameMode == "Username" then
            displayName = player.Name
        elseif nameMode == "Both" then
            displayName = displayName .. " • @" .. player.Name
        end
        local shown = displayName
        local style = Settings.NameStyle or "Classic"
        if style == "Bracketed" then
            shown = "[" .. displayName .. "]"
        elseif style == "Icon" then
            local isAlly = LocalPlayer.Team ~= nil and player.Team ~= nil and player.Team == LocalPlayer.Team
            local icon = isAlly and "● " or "◆ "
            if healthPctNow * 100 <= (Settings.LowHealthThreshold or 30) then icon = "▲! " end
            shown = icon .. displayName
        elseif style == "Ribbon" then
            shown = "| " .. displayName .. " |"
        elseif style == "Mono" then
            shown = string.upper(displayName)
        elseif style == "RBXID" then
            -- Dawnlight exclusive: identity tag with the player's RBX user id.
            shown = displayName .. " [rbx " .. tostring(player.UserId or "?") .. "]"
        end
        esp.Info.Name.Text = shown
        esp.Info.Name.Size = scaledSize
        esp.Info.Name.Color = textColor
        esp.Info.Name.Transparency = distAlpha
        local nameY = boxPosition.Y - 20
        if style == "Plate" and esp.NamePlate then
            local estW = #shown * scaledSize * 0.62
            esp.NamePlate.Position = Vector2.new(boxPosition.X + boxSize.X/2 - estW/2 - 6, nameY - 4)
            esp.NamePlate.Size = Vector2.new(estW + 12, scaledSize + 8)
            esp.NamePlate.Color = Color3.fromRGB(10, 10, 16)
            esp.NamePlate.Transparency = distAlpha * 0.55
            esp.NamePlate.Visible = true
            nameY = nameY + 2
        end
        esp.Info.Name.Position = Vector2.new(boxPosition.X + boxSize.X/2, nameY)
        esp.Info.Name.Visible = true
        if style == "Underlined" and esp.NameUnderline then
            local estW = #shown * scaledSize * 0.62
            local cx = boxPosition.X + boxSize.X/2
            SetLine(esp.NameUnderline,
                Vector2.new(cx - estW/2, nameY + scaledSize/2 + 3),
                Vector2.new(cx + estW/2, nameY + scaledSize/2 + 3),
                textColor, 1, distAlpha)
        end
    else
        esp.Info.Name.Visible = false
    end

    -- Distance line (was created but never rendered in the original file).
    local anyElementOn = Settings.BoxESP or Settings.TracerESP or Settings.HealthESP or Settings.NameESP or Settings.SkeletonESP or Settings.ChamsEnabled
    if Settings.ShowDistance and anyElementOn then
        esp.Info.Distance.Text = FormatDistance(distanceNow)
        esp.Info.Distance.Size = scaledSize
        esp.Info.Distance.Color = textColor
        esp.Info.Distance.Transparency = distAlpha
        local dy = boxPosition.Y + boxSize.Y + 16
        if Settings.NameESP then
            -- stack the distance under the name instead when the vertical
            -- health bar owns the space below the box (Left/Right sides)
            if Settings.HealthBarSide == "Left" or Settings.HealthBarSide == "Right" then
                esp.Info.Distance.Position = Vector2.new(boxPosition.X + boxSize.X/2, boxPosition.Y - 20 - scaledSize - 2)
            else
                esp.Info.Distance.Position = Vector2.new(boxPosition.X + boxSize.X/2, dy)
            end
        else
            esp.Info.Distance.Position = Vector2.new(boxPosition.X + boxSize.X/2, dy)
        end
        esp.Info.Distance.Visible = true
    else
        esp.Info.Distance.Visible = false
    end

    if Settings.ShowTool then
        local toolName = nil
        for _, child in ipairs(character:GetChildren()) do
            if child:IsA("Tool") then toolName = child.Name break end
        end
        if not toolName then
            -- Rob Rush-style attribute weapons (Weapon = "AK47" etc).
            local weaponAttr = nil
            pcall(function() weaponAttr = player:GetAttribute("Weapon") end)
            if type(weaponAttr) == "string" and weaponAttr ~= "" then
                toolName = weaponAttr
            end
        end
        if toolName then
            local toolShown = toolName
            if Settings.NameStyle == "RBXID" then
                for _, ch in ipairs(character:GetChildren()) do
                    if ch:IsA("Tool") and ch.FindFirstChild then
                        local h = ch:FindFirstChild("Handle")
                        if h and h.MeshId then
                            toolShown = toolName .. " [" .. tostring(h.MeshId) .. "]"
                        end
                        break
                    end
                end
            end
            esp.Info.Tool.Text = toolShown
            esp.Info.Tool.Size = scaledSize
            esp.Info.Tool.Color = textColor
            esp.Info.Tool.Transparency = distAlpha
            local ty = boxPosition.Y + boxSize.Y + 16
            if Settings.ShowDistance then ty = ty + scaledSize + 4 end
            esp.Info.Tool.Position = Vector2.new(boxPosition.X + boxSize.X/2, ty)
            esp.Info.Tool.Visible = true
        else
            esp.Info.Tool.Visible = false
        end
    else
        esp.Info.Tool.Visible = false
    end
    
    if Settings.Snaplines then
        esp.Snapline.From = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y)
        esp.Snapline.To = Vector2.new(pos.X, pos.Y)
        esp.Snapline.Color = color
        esp.Snapline.Visible = true
    else
        esp.Snapline.Visible = false
    end
    
    local highlight = Highlights[player]
    if highlight then
        if Settings.ChamsEnabled and character then
            highlight.Parent = character
            highlight.DepthMode = (Settings.ChamsDepth == "Occluded")
                and Enum.HighlightDepthMode.Occluded
                or Enum.HighlightDepthMode.AlwaysOnTop

            -- Visibility-aware occluded colour (Roblox Highlight has no
            -- native occluded colour): raycast camera -> head, throttled
            -- to 0.15s per player, and swap the fill when blocked.
            if Settings.ChamsVisibilityAware then
                if tick() >= (esp.NextVisCheck or 0) then
                    local head = character:FindFirstChild("Head")
                    local targetPos = head and head.Position or rootPart.Position
                    local origin = Camera.CFrame.Position
                    local params = RaycastParams.new()
                    params.FilterType = Enum.RaycastFilterType.Exclude
                    local ignore = { character }
                    if LocalPlayer.Character then table.insert(ignore, LocalPlayer.Character) end
                    params.FilterDescendantsInstances = ignore
                    params.IgnoreWater = true
                    local hit = workspace:Raycast(origin, targetPos - origin, params)
                    esp.VisibleToCamera = hit == nil
                    esp.NextVisCheck = tick() + 0.15
                end
            else
                esp.VisibleToCamera = true
            end

            local mode = Settings.ChamsMode or "Static"
            local fillColor = Settings.ChamsFillColor
            local fillTransp = Settings.ChamsTransparency
            if esp.VisibleToCamera == false then
                fillColor = Settings.ChamsOccludedColor
            elseif mode == "Rainbow" then
                fillColor = RainbowColor(0)
            elseif mode == "Health" then
                fillColor = HealthColor(healthPctNow)
            elseif mode == "DistanceFade" then
                fillTransp = math.clamp(Settings.ChamsTransparency + (distanceNow / math.max(Settings.MaxDistance, 1)) * 0.5, 0, 1)
            elseif mode == "Galaxy" then
                fillColor = PaletteColor(tick() * 0.04)
            elseif mode == "Team" then
                fillColor = (LocalPlayer.Team ~= nil and player.Team == LocalPlayer.Team) and Colors.Ally or Colors.Enemy
            elseif mode == "Threat" then
                fillColor = ElementColor("Threat", Colors.Enemy, Settings.ChamsFillColor, 0, healthPctNow, distanceNow)
            elseif mode == "Ghost" then
                fillTransp = 0.85
            elseif mode == "SolarPulse" then
                fillColor = Color3.fromRGB(255, 190, 60)
                fillTransp = math.clamp(0.5 + (PulseWave() - 0.5) * 0.6, 0, 1)
            elseif mode == "Pulse" then
                fillTransp = math.clamp(Settings.ChamsTransparency + (PulseWave() - 0.5) * 0.5, 0, 1)
            end
            highlight.FillColor = fillColor
            highlight.OutlineColor = Settings.ChamsOutlineColor
            highlight.FillTransparency = fillTransp
            highlight.OutlineTransparency = Settings.ChamsOutlineTransparency
            highlight.Enabled = true
        else
            highlight.Enabled = false
        end
    end
    
    -- Material chams (throttled per player; originals restored on disable).
    if Settings.MaterialChamsEnabled and Settings.MaterialMode ~= "Normal" and ESP_MATERIALS[Settings.MaterialMode] then
        if tick() >= (esp.NextMatCheck or 0) then
            esp.NextMatCheck = tick() + 0.5
            esp.MatOriginals = esp.MatOriginals or setmetatable({}, { __mode = "k" })
            local preset = ESP_MATERIALS[Settings.MaterialMode]
            for _, part in ipairs(character:GetDescendants()) do
                if part:IsA("BasePart") then
                    if esp.MatOriginals[part] == nil then
                        local om, oc = nil, nil
                        pcall(function() om = part.Material end)
                        pcall(function() oc = part.Color end)
                        esp.MatOriginals[part] = { Material = om, Color = oc }
                    end
                    pcall(function()
                        part.Material = preset.Material
                        if preset.Color then part.Color = preset.Color end
                    end)
                end
            end
        end
    elseif esp.MatOriginals then
        for part, orig in pairs(esp.MatOriginals) do
            pcall(function()
                if orig.Material then part.Material = orig.Material end
                if orig.Color then part.Color = orig.Color end
            end)
        end
        esp.MatOriginals = nil
    end

    if Settings.SkeletonESP and not (Settings.LODEnabled and distanceNow > (Settings.LODDistance or 450)) then
        local function getBonePositions(character)
            if not character then return nil end
            
            local bones = {
                Head = character:FindFirstChild("Head"),
                UpperTorso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso"),
                LowerTorso = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso"),
                RootPart = character:FindFirstChild("HumanoidRootPart"),
                
                -- Left Arm
                LeftUpperArm = character:FindFirstChild("LeftUpperArm") or character:FindFirstChild("Left Arm"),
                LeftLowerArm = character:FindFirstChild("LeftLowerArm") or character:FindFirstChild("Left Arm"),
                LeftHand = character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm"),
                
                -- Right Arm
                RightUpperArm = character:FindFirstChild("RightUpperArm") or character:FindFirstChild("Right Arm"),
                RightLowerArm = character:FindFirstChild("RightLowerArm") or character:FindFirstChild("Right Arm"),
                RightHand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"),
                
                -- Left Leg
                LeftUpperLeg = character:FindFirstChild("LeftUpperLeg") or character:FindFirstChild("Left Leg"),
                LeftLowerLeg = character:FindFirstChild("LeftLowerLeg") or character:FindFirstChild("Left Leg"),
                LeftFoot = character:FindFirstChild("LeftFoot") or character:FindFirstChild("Left Leg"),
                
                -- Right Leg
                RightUpperLeg = character:FindFirstChild("RightUpperLeg") or character:FindFirstChild("Right Leg"),
                RightLowerLeg = character:FindFirstChild("RightLowerLeg") or character:FindFirstChild("Right Leg"),
                RightFoot = character:FindFirstChild("RightFoot") or character:FindFirstChild("Right Leg")
            }
            
            -- Verify we have the minimum required bones
            if not (bones.Head and bones.UpperTorso) then return nil end
            
            return bones
        end
        
        -- Per-bone gradient index for Palette/Rainbow/Health skeleton modes.
        local boneIndex = 0
        local function nextBoneColor()
            boneIndex = boneIndex + 1
            if Settings.SkeletonStyle == "Prismatic" then
                return Color3.fromHSV((boneIndex / 17) % 1, 0.85, 1)
            elseif Settings.SkeletonStyle == "GalaxyFlow" then
                return PaletteColor(boneIndex / 17 + (Settings.AnimationEnabled and tick() * 0.15 or 0))
            elseif Settings.SkeletonStyle == "HealthFade" then
                return HealthColor(healthPctNow)
            end
            return GetPlayerColor(player, "Skeleton", boneIndex / 17, healthPctNow, distanceNow)
        end

        local function drawBone(from, to, line)
            if not from or not to then 
                line.Visible = false
                return 
            end
            
            -- Get center positions of the parts
            local fromPos = (from.CFrame * CFrame.new(0, 0, 0)).Position
            local toPos = (to.CFrame * CFrame.new(0, 0, 0)).Position
            
            -- Convert to screen positions with proper depth check
            local fromScreen, fromVisible = Camera:WorldToViewportPoint(fromPos)
            local toScreen, toVisible = Camera:WorldToViewportPoint(toPos)
            
            -- Only show if both points are visible and in front of camera
            if not (fromVisible and toVisible) or fromScreen.Z < 0 or toScreen.Z < 0 then
                line.Visible = false
                return
            end
            
            -- Check if points are within screen bounds
            local screenBounds = Camera.ViewportSize
            if fromScreen.X < 0 or fromScreen.X > screenBounds.X or
               fromScreen.Y < 0 or fromScreen.Y > screenBounds.Y or
               toScreen.X < 0 or toScreen.X > screenBounds.X or
               toScreen.Y < 0 or toScreen.Y > screenBounds.Y then
                line.Visible = false
                return
            end
            
            -- Update line with screen positions
            line.From = Vector2.new(fromScreen.X, fromScreen.Y)
            line.To = Vector2.new(toScreen.X, toScreen.Y)
            line.Color = nextBoneColor()
            line.Thickness = Settings.SkeletonThickness * (Settings.SkeletonStyle == "Capsules" and 2.2 or 1)
            line.Transparency = Settings.SkeletonTransparency * distAlpha * (Settings.SkeletonStyle == "GhostSkeleton" and 0.35 or 1)
            if Settings.SkeletonStyle == "HealthFade" then
                line.Transparency = line.Transparency * math.max(healthPctNow, 0.15)
            end
            line.Visible = true
        end
        
        local bones = getBonePositions(character)
        if bones then
            local skeleton = Drawings.Skeleton[player]
            if skeleton then
                -- Spine & Head
                drawBone(bones.Head, bones.UpperTorso, skeleton.Head)
                drawBone(bones.UpperTorso, bones.LowerTorso, skeleton.UpperSpine)
                
                -- Left Arm Chain
                drawBone(bones.UpperTorso, bones.LeftUpperArm, skeleton.LeftShoulder)
                drawBone(bones.LeftUpperArm, bones.LeftLowerArm, skeleton.LeftUpperArm)
                drawBone(bones.LeftLowerArm, bones.LeftHand, skeleton.LeftLowerArm)
                
                -- Right Arm Chain
                drawBone(bones.UpperTorso, bones.RightUpperArm, skeleton.RightShoulder)
                drawBone(bones.RightUpperArm, bones.RightLowerArm, skeleton.RightUpperArm)
                drawBone(bones.RightLowerArm, bones.RightHand, skeleton.RightLowerArm)
                
                -- Left Leg Chain
                drawBone(bones.LowerTorso, bones.LeftUpperLeg, skeleton.LeftHip)
                drawBone(bones.LeftUpperLeg, bones.LeftLowerLeg, skeleton.LeftUpperLeg)
                drawBone(bones.LeftLowerLeg, bones.LeftFoot, skeleton.LeftLowerLeg)
                
                -- Right Leg Chain
                drawBone(bones.LowerTorso, bones.RightUpperLeg, skeleton.RightHip)
                drawBone(bones.RightUpperLeg, bones.RightLowerLeg, skeleton.RightUpperLeg)
                drawBone(bones.RightLowerLeg, bones.RightFoot, skeleton.RightLowerLeg)

                -- Dawnlight skeleton variants.
                if Settings.SkeletonStyle == "Minimal" then
                    local terminals = {"LeftLowerArm","RightLowerArm","LeftLowerLeg","RightLowerLeg"}
                    for _, name in ipairs(terminals) do
                        if skeleton[name] then skeleton[name].Visible = false end
                    end
                end

                if Settings.SkeletonStyle == "DotsOnly" then
                    for _, l in pairs(skeleton) do l.Visible = false end
                end

                -- Joint dots (Nodes / DotsOnly / Capsules / PulseNodes imply them).
                if (Settings.SkeletonStyle == "Nodes" or Settings.SkeletonStyle == "DotsOnly" or Settings.SkeletonStyle == "Capsules" or Settings.SkeletonStyle == "PulseNodes" or Settings.SkeletonJointDots) and esp.JointDots then
                    local jointParts = {
                        bones.Head, bones.UpperTorso, bones.LowerTorso,
                        bones.LeftUpperArm, bones.LeftLowerArm, bones.LeftHand,
                        bones.RightUpperArm, bones.RightLowerArm, bones.RightHand,
                        bones.LeftUpperLeg, bones.LeftLowerLeg, bones.LeftFoot,
                        bones.RightUpperLeg, bones.RightFoot
                    }
                    for i, part in ipairs(jointParts) do
                        local dot = esp.JointDots[i]
                        if dot and part then
                            local sp, vis = Camera:WorldToViewportPoint(part.Position)
                            if vis and sp.Z > 0 then
                                dot.Position = Vector2.new(sp.X, sp.Y)
                                local r = 3
                                if Settings.AnimationEnabled and (i == 1 or Settings.SkeletonStyle == "PulseNodes") then
                                    r = 3 + PulseWave() * 2
                                end
                                dot.Radius = r
                                dot.Color = GetPlayerColor(player, "Skeleton", i / 14, healthPctNow, distanceNow)
                                dot.Transparency = distAlpha
                                dot.Filled = true
                                dot.Visible = true
                            elseif dot then
                                dot.Visible = false
                            end
                        end
                    end
                end
            end
        end
    else
        local skeleton = Drawings.Skeleton[player]
        if skeleton then
            for _, line in pairs(skeleton) do
                line.Visible = false
            end
        end
    end
end

local function DisableESP()
    for _, player in ipairs(Players:GetPlayers()) do
        HidePlayerESP(player) -- hides every pooled Dawnlight drawing + skeleton + highlight
        RestorePlayerMaterials(player)
    end
end

local function CleanupESP()
    for _, player in ipairs(Players:GetPlayers()) do
        RemoveESP(player)
    end
    Drawings.ESP = {}
    Drawings.Skeleton = {}
    Highlights = {}
end

local Reticle = {
    Ring = NewDrawingSafe("Circle"),
    Ring2 = NewDrawingSafe("Circle"),
    CenterDot = NewDrawingSafe("Circle"),
    Ticks = {},
    Name = Drawing.new("Text"),
    Sub = Drawing.new("Text"),
    Outline = Drawing.new("Square"),
    Fill = Drawing.new("Square")
}
for i = 1, 4 do
    local l = Drawing.new("Line")
    l.Visible = false
    l.Thickness = 2
    Reticle.Ticks[i] = l
end
Reticle.Ring.Filled = false
Reticle.Ring2.Filled = false
Reticle.CenterDot.Filled = true
Reticle.CenterDot.Radius = 3
Reticle.Fill.Filled = true
for _, key in ipairs({"Name", "Sub"}) do
    Reticle[key].Visible = false
    Reticle[key].Center = true
    Reticle[key].Outline = true
    Reticle[key].Size = Settings.TextSize
    Reticle[key].Font = Settings.TextFont
end
Reticle.Outline.Visible = false
Reticle.Outline.Filled = true
Reticle.Outline.Color = Color3.fromRGB(0, 0, 0)
Reticle.Fill.Visible = false

local function HideReticle()
    Reticle.Ring.Visible = false
    Reticle.Ring2.Visible = false
    Reticle.CenterDot.Visible = false
    for _, l in ipairs(Reticle.Ticks) do l.Visible = false end
    Reticle.Name.Visible = false
    Reticle.Sub.Visible = false
    Reticle.Outline.Visible = false
    Reticle.Fill.Visible = false
end

local function UpdateReticle()
    if not Settings.Enabled or not Settings.ReticleEnabled then HideReticle(); return end
    local vp = Camera.ViewportSize
    local focus = Vector2.new(vp.X/2, vp.Y/2)
    if Settings.ReticleMode == "Mouse" then
        focus = UserInputService:GetMouseLocation()
    end

    local best, bestScore, bestPct, bestDist, bestScreen = nil, math.huge, 1, 0, nil
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local character = player.Character
            local rootPart = character and character:FindFirstChild("HumanoidRootPart")
            local humanoid = character and character:FindFirstChild("Humanoid")
            if rootPart and humanoid and humanoid.Health > 0 then
                local worldDist = (rootPart.Position - Camera.CFrame.Position).Magnitude
                local teamBlocked = Settings.TeamCheck and LocalPlayer.Team ~= nil
                    and player.Team == LocalPlayer.Team and not Settings.ShowTeam
                if worldDist <= Settings.MaxDistance and not teamBlocked then
                    local head = character:FindFirstChild("Head")
                    local targetPos = head and head.Position or rootPart.Position
                    local sp, onScreen = Camera:WorldToViewportPoint(targetPos)
                    if onScreen then
                        local screenPos = Vector2.new(sp.X, sp.Y)
                        local screenDist = (screenPos - focus).Magnitude
                        local pct = humanoid.Health / math.max(humanoid.MaxHealth, 1)
                        local score
                        if Settings.ReticleMode == "LowestHealth" then
                            score = pct * 10000 + screenDist
                        elseif Settings.ReticleMode == "Closest" then
                            score = worldDist
                        else
                            score = screenDist
                        end
                        if score < bestScore then
                            best, bestScore, bestPct, bestDist, bestScreen = player, score, pct, worldDist, screenPos
                        end
                    end
                end
            end
        end
    end

    if not best then HideReticle(); return end

    local center = bestScreen
    local color = GetPlayerColor(best, "Box", 0.2, bestPct, bestDist)
    local lowHp = bestPct * 100 <= (Settings.LowHealthThreshold or 30)
    if lowHp then color = color:Lerp(Color3.fromRGB(255, 255, 255), PulseWave() * 0.5) end

    local radius = Settings.ReticleRadius or 56
    if Settings.AnimationEnabled then
        radius = radius * (1 + (PulseWave() - 0.5) * 0.12)
    end
    Reticle.Ring.Position = center
    Reticle.Ring.Radius = radius
    Reticle.Ring.Color = color
    Reticle.Ring.Thickness = 2
    Reticle.Ring.Transparency = 1
    Reticle.Ring.Visible = true

    if Settings.ReticleDoubleRing then
        Reticle.Ring2.Position = center
        Reticle.Ring2.Radius = radius * 1.18 + (Settings.AnimationEnabled and PulseWave() * 4 or 0)
        Reticle.Ring2.Color = color
        Reticle.Ring2.Thickness = 1
        Reticle.Ring2.Transparency = 0.35
        Reticle.Ring2.Visible = true
    else
        Reticle.Ring2.Visible = false
    end

    local spin = tick() * (Settings.ReticleSpinSpeed or 0.8)
    for i, tickLine in ipairs(Reticle.Ticks) do
        local a = spin + (i - 1) * math.pi/2
        local dir = Vector2.new(math.cos(a), math.sin(a))
        SetLine(tickLine, center + dir * (radius + 5), center + dir * (radius + 16), color, 2, 1)
    end

    Reticle.CenterDot.Position = center
    Reticle.CenterDot.Color = color
    Reticle.CenterDot.Visible = true

    if Settings.ReticleShowInfo then
        local nameMode = Settings.NameMode or "DisplayName"
        local shown = best.DisplayName
        if nameMode == "Username" then shown = best.Name
        elseif nameMode == "Both" then shown = shown .. " • @" .. best.Name end
        Reticle.Name.Text = shown
        Reticle.Name.Color = color
        Reticle.Name.Position = center + Vector2.new(0, radius + 24)
        Reticle.Name.Visible = true

        local barW, barH = 110, 5
        local barPos = center + Vector2.new(-barW/2, radius + 38)
        Reticle.Outline.Position = barPos
        Reticle.Outline.Size = Vector2.new(barW, barH)
        Reticle.Outline.Transparency = 0.85
        Reticle.Outline.Visible = true
        Reticle.Fill.Position = barPos + Vector2.new(1, 1)
        Reticle.Fill.Size = Vector2.new((barW - 2) * bestPct, barH - 2)
        Reticle.Fill.Color = HealthColor(bestPct)
        Reticle.Fill.Transparency = 1
        Reticle.Fill.Visible = true

        local sub = FormatDistance(bestDist)
        local character = best.Character
        if character then
            for _, child in ipairs(character:GetChildren()) do
                if child:IsA("Tool") then sub = sub .. " • " .. child.Name break end
            end
        end
        Reticle.Sub.Text = sub
        Reticle.Sub.Color = GetPlayerColor(best, "Text", 0, bestPct, bestDist)
        Reticle.Sub.Position = center + Vector2.new(0, radius + 58)
        Reticle.Sub.Visible = true
    else
        Reticle.Name.Visible = false
        Reticle.Sub.Visible = false
        Reticle.Outline.Visible = false
        Reticle.Fill.Visible = false
    end
end


--[[==========================================================================
  MODULE API + OBJECT ESP + LIFECYCLE
============================================================================]]
local DawnlightESP = {}

-- Event hooks for plugins/scripts (DawnlightESP:AddHook("PlayerAdded", fn) etc.)
DawnlightESP.Hooks = { PlayerAdded = {}, PlayerRemoved = {}, ObjectAdded = {} }

local function FireESPHook(event, ...)
    local list = DawnlightESP.Hooks[event]
    if not list then return end
    local args = { ... }
    for _, fn in ipairs(list) do pcall(function() return fn(table.unpack(args)) end) end
end

function DawnlightESP:AddHook(event, fn)
    if not self.Hooks[event] then self.Hooks[event] = {} end
    table.insert(self.Hooks[event], fn)
    return self
end

local ObjectDrawings = {} -- Instance -> drawing pool
local ObjectMeta = {} -- Instance -> {Kind, Label, Color}
local ObjectKindColors = {
    Loot = Color3.fromRGB(255, 195, 60),
    Safe = Color3.fromRGB(120, 220, 255),
    Vehicle = Color3.fromRGB(140, 255, 170),
    Police = Color3.fromRGB(90, 140, 255),
    Store = Color3.fromRGB(255, 140, 200),
    Cash = Color3.fromRGB(120, 255, 150),
    Generic = Color3.fromRGB(255, 255, 255)
}

local function CreateObjectDrawings()
    local function mkLine()
        local l = Drawing.new("Line")
        l.Visible = false
        l.Thickness = 1
        return l
    end
    local function mkText()
        local t = Drawing.new("Text")
        t.Visible = false
        t.Center = true
        t.Size = Settings.TextSize
        t.Font = Settings.TextFont
        t.Outline = true
        return t
    end
    return {
        Left = mkLine(), Right = mkLine(), Top = mkLine(), Bottom = mkLine(),
        Extra = { mkLine(), mkLine(), mkLine(), mkLine() },
        Extra2 = { mkLine(), mkLine(), mkLine(), mkLine() },
        Name = mkText(), Dist = mkText()
    }
end

function DawnlightESP:AddObjectTarget(instance, kind, label, color)
    if not instance or ObjectDrawings[instance] then return false end
    kind = kind or "Generic"
    ObjectMeta[instance] = {
        Kind = kind,
        Label = label or instance.Name or kind,
        Color = color or ObjectKindColors[kind] or ObjectKindColors.Generic
    }
    ObjectDrawings[instance] = CreateObjectDrawings()
    FireESPHook("ObjectAdded", instance, kind)
    return true
end

function DawnlightESP:RemoveObjectTarget(instance)
    local pool = ObjectDrawings[instance]
    if pool then
        for _, o in pairs(pool) do
            if type(o) == "table" and o.Remove == nil then
                for _, oo in ipairs(o) do oo:Remove() end
            elseif o.Remove then
                o:Remove()
            end
        end
        ObjectDrawings[instance] = nil
        ObjectMeta[instance] = nil
    end
end

function DawnlightESP:ClearObjectTargets()
    for inst in pairs(ObjectDrawings) do self:RemoveObjectTarget(inst) end
end

function DawnlightESP:ObjectCount()
    local n = 0
    for _ in pairs(ObjectDrawings) do n = n + 1 end
    return n
end

function DawnlightESP:SetObjectKindColor(kind, color)
    ObjectKindColors[kind] = color
    for inst, meta in pairs(ObjectMeta) do
        if meta.Kind == kind then meta.Color = color end
    end
end

local function hideObjPool(pool)
    for _, o in pairs(pool) do
        if type(o) == "table" and o.Remove == nil then
            for _, oo in ipairs(o) do oo.Visible = false end
        elseif o.Visible ~= nil then
            o.Visible = false
        end
    end
end

local function UpdateObjectESP()
    local maxDist = Settings.ObjectMaxDistance or 1200
    if not Settings.Enabled or not Settings.ObjectESPEnabled then
        for _, pool in pairs(ObjectDrawings) do hideObjPool(pool) end
        return
    end
    local camPos = Camera.CFrame.Position
    local toRemove = {}
    for inst, pool in pairs(ObjectDrawings) do
        local meta = ObjectMeta[inst]
        local valid = false
        local pos, extents
        local okCall = pcall(function()
            if inst:IsA("Model") then
                pos = inst:GetPivot().Position
                extents = inst:GetExtentsSize()
            elseif inst:IsA("BasePart") then
                pos = inst.Position
                extents = inst.Size
            else
                pos = inst:GetPivot().Position
                extents = Vector3.new(4, 4, 4)
            end
        end)
        if okCall and pos and extents then valid = true end
        -- Prune destroyed/removed instances.
        if not valid or (inst.Parent == nil and not inst:IsDescendantOf(game)) then
            table.insert(toRemove, inst)
        end
        if valid then
            local distance = (pos - camPos).Magnitude
            local topP, topOn = Camera:WorldToViewportPoint(pos + Vector3.new(0, extents.Y / 2, 0))
            local botP, botOn = Camera:WorldToViewportPoint(pos - Vector3.new(0, extents.Y / 2, 0))
            if topOn and botOn and distance <= maxDist then
                local alpha = DistanceAlpha(distance)
                local h = math.abs(botP.Y - topP.Y)
                local w = math.clamp(h * (extents.X / math.max(extents.Y, 0.1)), 6, 400)
                local cx = (topP.X + botP.X) / 2
                local x0, x1 = cx - w / 2, cx + w / 2
                local y0, y1 = topP.Y, botP.Y
                if y1 < y0 then y0, y1 = y1, y0 end
                local pad = 2
                x0, x1, y0, y1 = x0 - pad, x1 + pad, y0 - pad, y1 + pad
                -- Model/object box styles: Full | Corner | Wireframe (offset back face).
                do
                    for _, o in ipairs(pool.Extra) do o.Visible = false end
                    for _, o in ipairs(pool.Extra2) do o.Visible = false end
                    local objStyle = Settings.ObjectBoxStyle or "Full"
                    if objStyle == "Corner" then
                        local csx = math.min(w * 0.25, 22)
                        local csy = math.min((y1 - y0) * 0.25, 22)
                        SetLine(pool.Left, Vector2.new(x0, y0), Vector2.new(x0 + csx, y0), meta.Color, 1, alpha)
                        SetLine(pool.Extra[1], Vector2.new(x0, y0), Vector2.new(x0, y0 + csy), meta.Color, 1, alpha)
                        SetLine(pool.Right, Vector2.new(x1, y0), Vector2.new(x1 - csx, y0), meta.Color, 1, alpha)
                        SetLine(pool.Extra[2], Vector2.new(x1, y0), Vector2.new(x1, y0 + csy), meta.Color, 1, alpha)
                        SetLine(pool.Top, Vector2.new(x0, y1), Vector2.new(x0 + csx, y1), meta.Color, 1, alpha)
                        SetLine(pool.Extra[3], Vector2.new(x0, y1), Vector2.new(x0, y1 - csy), meta.Color, 1, alpha)
                        SetLine(pool.Bottom, Vector2.new(x1, y1), Vector2.new(x1 - csx, y1), meta.Color, 1, alpha)
                        SetLine(pool.Extra[4], Vector2.new(x1, y1), Vector2.new(x1, y1 - csy), meta.Color, 1, alpha)
                    elseif objStyle == "Wireframe" then
                        local ox, oy = w * 0.16, -(y1 - y0) * 0.1
                        SetLine(pool.Left, Vector2.new(x0, y0), Vector2.new(x0, y1), meta.Color, 1, alpha)
                        SetLine(pool.Right, Vector2.new(x1, y0), Vector2.new(x1, y1), meta.Color, 1, alpha)
                        SetLine(pool.Top, Vector2.new(x0, y0), Vector2.new(x1, y0), meta.Color, 1, alpha)
                        SetLine(pool.Bottom, Vector2.new(x0, y1), Vector2.new(x1, y1), meta.Color, 1, alpha)
                        SetLine(pool.Extra[1], Vector2.new(x0 + ox, y0 + oy), Vector2.new(x1 + ox, y0 + oy), meta.Color, 1, alpha)
                        SetLine(pool.Extra[2], Vector2.new(x1 + ox, y0 + oy), Vector2.new(x1 + ox, y1 + oy), meta.Color, 1, alpha)
                        SetLine(pool.Extra[3], Vector2.new(x0 + ox, y1 + oy), Vector2.new(x1 + ox, y1 + oy), meta.Color, 1, alpha)
                        SetLine(pool.Extra[4], Vector2.new(x0 + ox, y0 + oy), Vector2.new(x0 + ox, y1 + oy), meta.Color, 1, alpha)
                        SetLine(pool.Extra2[1], Vector2.new(x0, y0), Vector2.new(x0 + ox, y0 + oy), meta.Color, 1, alpha)
                        SetLine(pool.Extra2[2], Vector2.new(x1, y0), Vector2.new(x1 + ox, y0 + oy), meta.Color, 1, alpha)
                        SetLine(pool.Extra2[3], Vector2.new(x0, y1), Vector2.new(x0 + ox, y1 + oy), meta.Color, 1, alpha)
                        SetLine(pool.Extra2[4], Vector2.new(x1, y1), Vector2.new(x1 + ox, y1 + oy), meta.Color, 1, alpha)
                    else -- Full
                        SetLine(pool.Left, Vector2.new(x0, y0), Vector2.new(x0, y1), meta.Color, 1, alpha)
                        SetLine(pool.Right, Vector2.new(x1, y0), Vector2.new(x1, y1), meta.Color, 1, alpha)
                        SetLine(pool.Top, Vector2.new(x0, y0), Vector2.new(x1, y0), meta.Color, 1, alpha)
                        SetLine(pool.Bottom, Vector2.new(x0, y1), Vector2.new(x1, y1), meta.Color, 1, alpha)
                    end
                end
                if Settings.ObjectShowName then
                    pool.Name.Text = meta.Label
                    pool.Name.Position = Vector2.new(cx, y0 - 16)
                    pool.Name.Color = meta.Color
                    pool.Name.Transparency = alpha
                    pool.Name.Visible = true
                else
                    pool.Name.Visible = false
                end
                if Settings.ObjectShowDistance then
                    pool.Dist.Text = FormatDistance(distance)
                    pool.Dist.Position = Vector2.new(cx, y1 + 6)
                    pool.Dist.Color = meta.Color
                    pool.Dist.Transparency = alpha
                    pool.Dist.Visible = true
                else
                    pool.Dist.Visible = false
                end
            else
                hideObjPool(pool)
            end
        end
    end
    for _, inst in ipairs(toRemove) do DawnlightESP:RemoveObjectTarget(inst) end
end

--[[==========================================================================
  RADAR (Dawnlight v2)
  Circular sweep radar in a screen corner. Player blips are rotated into
  camera space (up = where you look); object targets plot as gold blips.
  Settings.RadarEnabled / RadarSize / RadarRange / RadarPosition /
  RadarShowLoot. Pools are created lazily on first use.
============================================================================]]
local RadarDrawings = nil

local function EnsureRadar()
    if RadarDrawings then return RadarDrawings end
    local function mkCircle(filled)
        local c = NewDrawingSafe("Circle")
        c.Visible = false
        c.Filled = filled == true
        c.Radius = 3
        c.Thickness = 1
        return c
    end
    local function mkLine()
        local l = Drawing.new("Line")
        l.Visible = false
        l.Thickness = 1
        return l
    end
    local function mkText()
        local t = Drawing.new("Text")
        t.Visible = false
        t.Center = true
        t.Size = 12
        t.Outline = true
        return t
    end
    RadarDrawings = {
        Ring = mkCircle(false),
        Inner = mkCircle(false),
        Sweep = mkLine(),
        CrossH = mkLine(),
        CrossV = mkLine(),
        Label = mkText(),
        Blips = {}
    }
    for i = 1, 32 do RadarDrawings.Blips[i] = mkCircle(true) end
    return RadarDrawings
end

local function HideRadar()
    if not RadarDrawings then return end
    RadarDrawings.Ring.Visible = false
    RadarDrawings.Inner.Visible = false
    RadarDrawings.Sweep.Visible = false
    RadarDrawings.CrossH.Visible = false
    RadarDrawings.CrossV.Visible = false
    RadarDrawings.Label.Visible = false
    for _, b in ipairs(RadarDrawings.Blips) do b.Visible = false end
end

local function UpdateRadar()
    if not Settings.RadarEnabled or not Settings.Enabled then HideRadar() return end
    local R = EnsureRadar()
    local vp = Camera.ViewportSize
    local radius = math.clamp(Settings.RadarSize or 90, 30, 220)
    local range = math.max(Settings.RadarRange or 300, 1)
    local margin = radius + 18
    local posName = Settings.RadarPosition or "BottomLeft"
    local cx, cy
    if posName == "BottomRight" then
        cx, cy = vp.X - margin, vp.Y - margin
    elseif posName == "TopLeft" then
        cx, cy = margin, margin + 60
    elseif posName == "TopRight" then
        cx, cy = vp.X - margin, margin + 60
    else
        cx, cy = margin, vp.Y - margin
    end
    local center = Vector2.new(cx, cy)
    local ringColor = PaletteColor(tick() * 0.02)

    R.Ring.Position = center
    R.Ring.Radius = radius
    R.Ring.Color = ringColor
    R.Ring.Transparency = 0.9
    R.Ring.Visible = true
    R.Inner.Position = center
    R.Inner.Radius = radius * 0.55
    R.Inner.Color = ringColor
    R.Inner.Transparency = 0.4
    R.Inner.Visible = true
    SetLine(R.CrossH, center - Vector2.new(radius, 0), center + Vector2.new(radius, 0), ringColor, 1, 0.25)
    SetLine(R.CrossV, center - Vector2.new(0, radius), center + Vector2.new(0, radius), ringColor, 1, 0.25)
    local sweepA = tick() * 1.8 % (math.pi * 2)
    SetLine(R.Sweep, center, center + Vector2.new(math.cos(sweepA), math.sin(sweepA)) * radius, ringColor, 1, 0.8)
    R.Label.Text = "RADAR"
    R.Label.Position = center - Vector2.new(0, radius + 16)
    R.Label.Color = ringColor
    R.Label.Visible = true

    local lpChar = LocalPlayer.Character
    local lpRoot = lpChar and lpChar:FindFirstChild("HumanoidRootPart")
    local blipIndex = 0
    local function plot(worldPos, color, dotRadius)
        blipIndex = blipIndex + 1
        local blip = R.Blips[blipIndex]
        if not blip or not lpRoot then return end
        local rel = worldPos - lpRoot.Position
        local dist = rel.Magnitude
        if dist > range then blip.Visible = false return end
        local cf = Camera.CFrame
        local right = rel:Dot(cf.RightVector)
        local forward = rel:Dot(cf.LookVector)
        local scale = radius / range
        local rx = math.clamp(right * scale, -radius, radius)
        local ry = math.clamp(-forward * scale, -radius, radius)
        blip.Position = center + Vector2.new(rx, ry)
        blip.Radius = dotRadius or 3
        blip.Color = color
        blip.Transparency = 1
        blip.Visible = true
    end

    if lpRoot then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                local char = player.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                local hum = char and char:FindFirstChild("Humanoid")
                if root and hum and hum.Health > 0 then
                    local pct = hum.Health / math.max(hum.MaxHealth, 1)
                    local col = GetPlayerColor(player, "Box", 0, pct, (root.Position - lpRoot.Position).Magnitude)
                    plot(root.Position, col, 2.5 + (1 - pct) * 2)
                end
            end
        end
        if Settings.RadarShowLoot then
            for inst, meta in pairs(ObjectMeta) do
                local pos = nil
                local okPos = pcall(function()
                    if inst:IsA("BasePart") then pos = inst.Position else pos = inst:GetPivot().Position end
                end)
                if okPos and pos then
                    plot(pos, meta.Color or ObjectKindColors.Generic, 2)
                end
            end
        end
    end
    for i = blipIndex + 1, #R.Blips do R.Blips[i].Visible = false end
end

--[[==========================================================================
  FOOTSTEPS + MAP PINS (v3)
  Footsteps: expanding rings spawn at a player's feet every ~2.2 studs of
  travel, life governed by FootstepLife. Map Pins: persistent world markers
  (ESP:AddMapPin(id, pos, label, color, size)) rendered like object targets.
============================================================================]]
local StepPool = nil
local StepLast = {}
local function EnsureSteps()
    if StepPool then return end
    StepPool = {}
    for i = 1, 24 do
        local c = NewDrawingSafe("Circle")
        c.Visible = false
        c.Filled = false
        c.Thickness = 1.5
        c.Radius = 3
        StepPool[i] = { Obj = c, Born = -99, Life = 0.9, Pos = nil, Player = nil }
    end
end

local function UpdateFootsteps()
    if not Settings.FootstepsEnabled then
        if StepPool then for _, s in ipairs(StepPool) do s.Obj.Visible = false end end
        return
    end
    EnsureSteps()
    local now = tick()
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local char = player.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChild("Humanoid")
            if root and hum and hum.Health > 0 then
                local last = StepLast[player]
                if last and (root.Position - last).Magnitude >= 2.2 then
                    local slot = StepPool[1]
                    for _, s in ipairs(StepPool) do
                        if s.Born < slot.Born then slot = s end
                    end
                    slot.Born = now
                    slot.Life = Settings.FootstepLife or 0.9
                    slot.Player = player
                    slot.Pos = Vector3.new(root.Position.X, root.Position.Y - 2.8, root.Position.Z)
                    StepLast[player] = root.Position
                elseif not last then
                    StepLast[player] = root.Position
                end
            else
                StepLast[player] = nil
            end
        end
    end
    for _, s in ipairs(StepPool) do
        local age = now - s.Born
        if s.Pos and s.Player and age >= 0 and age < s.Life then
            local sp, onScreen = Camera:WorldToViewportPoint(s.Pos)
            if onScreen and sp.Z > 0 then
                local pctAge = age / s.Life
                s.Obj.Position = Vector2.new(sp.X, sp.Y)
                s.Obj.Radius = 3 + pctAge * 16
                if Settings.FootstepColorMode == "Palette" then
                    s.Obj.Color = PaletteColor(pctAge)
                else
                    s.Obj.Color = GetPlayerColor(s.Player, "Box", 0, 1, 0)
                end
                s.Obj.Transparency = (1 - pctAge) * 0.9
                s.Obj.Visible = true
            else
                s.Obj.Visible = false
            end
        else
            s.Obj.Visible = false
        end
    end
end

local MapPins = {} -- id -> {Pos, Label, Color, Size, Pool}

function DawnlightESP:AddMapPin(id, pos, label, color, size)
    if type(id) ~= "string" or not pos then return nil end
    if MapPins[id] then
        local pin = MapPins[id]
        pin.Pos = pos
        pin.Label = label or pin.Label
        pin.Color = color or pin.Color
        pin.Size = size or pin.Size
        return pin
    end
    local pin = {
        Pos = pos,
        Label = label or id,
        Color = color or Color3.new(1, 1, 1),
        Size = size or 5,
        Pool = CreateObjectDrawings()
    }
    MapPins[id] = pin
    return pin
end

local function removePinPool(pin)
    if not pin or not pin.Pool then return end
    for _, o in pairs(pin.Pool) do
        if type(o) == "table" and o.Remove == nil then
            for _, oo in ipairs(o) do oo:Remove() end
        elseif o.Remove then
            o:Remove()
        end
    end
    pin.Pool = nil
end

function DawnlightESP:RemoveMapPin(id)
    local pin = MapPins[id]
    if pin then
        removePinPool(pin)
        MapPins[id] = nil
        return true
    end
    return false
end

function DawnlightESP:ClearMapPins()
    for id in pairs(MapPins) do self:RemoveMapPin(id) end
end

local function UpdateMapPins()
    local maxDist = Settings.ObjectMaxDistance or 1200
    for _, pin in pairs(MapPins) do
        local pool = pin.Pool
        if not Settings.MapPinsEnabled or not pool then
            if pool then hideObjPool(pool) end
        else
            local topP, topOn = Camera:WorldToViewportPoint(pin.Pos + Vector3.new(0, pin.Size / 2, 0))
            local botP, botOn = Camera:WorldToViewportPoint(pin.Pos - Vector3.new(0, pin.Size / 2, 0))
            local dist = (pin.Pos - Camera.CFrame.Position).Magnitude
            if topOn and botOn and dist <= maxDist then
                local alpha = DistanceAlpha(dist)
                local h = math.abs(botP.Y - topP.Y)
                local cx = (topP.X + botP.X) / 2
                local x0, x1, y0, y1 = cx - h / 2 - 2, cx + h / 2 + 2, topP.Y - 2, botP.Y + 2
                if y1 < y0 then y0, y1 = y1, y0 end
                for _, o in ipairs(pool.Extra) do o.Visible = false end
                for _, o in ipairs(pool.Extra2) do o.Visible = false end
                SetLine(pool.Left, Vector2.new(x0, y0), Vector2.new(x0, y1), pin.Color, 1, alpha)
                SetLine(pool.Right, Vector2.new(x1, y0), Vector2.new(x1, y1), pin.Color, 1, alpha)
                SetLine(pool.Top, Vector2.new(x0, y0), Vector2.new(x1, y0), pin.Color, 1, alpha)
                SetLine(pool.Bottom, Vector2.new(x0, y1), Vector2.new(x1, y1), pin.Color, 1, alpha)
                pool.Name.Text = pin.Label
                pool.Name.Position = Vector2.new(cx, y0 - 16)
                pool.Name.Color = pin.Color
                pool.Name.Transparency = alpha
                pool.Name.Visible = true
                pool.Dist.Text = FormatDistance(dist)
                pool.Dist.Position = Vector2.new(cx, y1 + 6)
                pool.Dist.Color = pin.Color
                pool.Dist.Transparency = alpha
                pool.Dist.Visible = true
            else
                hideObjPool(pool)
            end
        end
    end
end

local BOX_STYLES = {"Corner", "Full", "ThreeD", "Wireframe", "Diamond", "Octagon", "Circle", "Halo", "Sigil", "Galaxy", "Cross", "Aura"}
local TRACER_STYLES = {"Line", "Curved", "Dashed", "Dotted", "Wave", "Lightning", "Spiral", "Orbit", "Comet", "Beam"}
local HEALTH_STYLES = {"Bar", "Text", "Both", "PlateBar", "RingArc", "TopSegmented", "LeftSegmented", "Pips", "HaloMeter", "CriticalBadge"}
local HEALTH_SIDES = {"Left", "Right", "Top", "Bottom"}
local NAME_STYLES = {"Classic", "Bracketed", "Icon", "Underlined", "Plate", "Ribbon", "Mono", "Minimal", "Tag", "RBXID"}
local SKELETON_STYLES = {"Full", "Minimal", "Nodes", "DotsOnly", "Capsules", "Prismatic", "HealthFade", "GalaxyFlow", "PulseNodes", "GhostSkeleton"}
local CHAMS_MODES = {"Static", "Rainbow", "Health", "DistanceFade", "Pulse", "Galaxy", "Team", "Threat", "Ghost", "SolarPulse"}
local PALETTE_NAMES = {"Dawn", "Aurora", "Solar", "Lunar", "Ember", "Toxic", "Candy", "Mono", "Galaxy", "Wireframe"}
local WING_STYLES = {"Angel", "Dragon", "Tech", "Phoenix"}
local OBJECT_BOX_STYLES = {"Full", "Corner", "Wireframe"}
local MATERIAL_MODES = {"Normal", "Galaxy", "Glass", "Triangles", "Neon", "Ice", "Water", "Marble", "Gold", "Silver", "Lava", "Matrix", "Slime", "Snow"}

local ESP_PRESETS = {
    ["Dawn Signature"] = { Palette = "Dawn", ColorModeBox = "Palette", ColorModeTracer = "Palette", BoxStyle = "Sigil", TracerStyle = "Wave", TracerTarget = "Head", HealthSegmented = true, HealthGhost = true, NameStyle = "Icon", BoxFillStyle = "Gradient", ReticleEnabled = true, OffscreenArrows = true },
    ["Galaxy Void"] = { Palette = "Galaxy", ColorModeBox = "Palette", ColorModeTracer = "Palette", ColorModeSkeleton = "Palette", BoxStyle = "Galaxy", TracerStyle = "Spiral", HealthStyle = "RingArc", NameStyle = "Mono", SkeletonStyle = "GalaxyFlow", ChamsMode = "Galaxy" },
    ["Wireframe Lab"] = { Palette = "Wireframe", ColorModeBox = "Palette", ColorModeText = "Palette", BoxStyle = "Wireframe", TracerStyle = "Beam", HealthStyle = "TopSegmented", NameStyle = "Tag" },
    ["Ghost Recon"] = { Palette = "Lunar", ColorModeBox = "Team", BoxStyle = "Corner", TracerStyle = "Dotted", DistanceFade = true, FadeMinimum = 0.2, SkeletonStyle = "Minimal", ChamsMode = "DistanceFade" },
    ["Solar Tactical"] = { Palette = "Solar", ColorModeBox = "Custom", BoxStyle = "Cross", TracerStyle = "Line", HealthBarSide = "Right", NameStyle = "Bracketed", ReticleEnabled = true, ReticleMode = "Mouse" },
    ["Winged Dawn"] = { Palette = "Dawn", ColorModeBox = "Palette", BoxStyle = "Sigil", WingsEnabled = true, WingsStyle = "Phoenix", AuraGlow = true, TracerStyle = "Wave", SkeletonStyle = "Nodes" },
    ["Golden Idol"] = { Palette = "Solar", ColorModeBox = "Palette", BoxStyle = "Octagon", MaterialChamsEnabled = true, MaterialMode = "Gold", WingsEnabled = true, WingsStyle = "Angel", AuraGlow = true }
}

function DawnlightESP:GetVariants()
    return {
        Box = BOX_STYLES, Tracer = TRACER_STYLES, Health = HEALTH_STYLES,
        HealthSides = HEALTH_SIDES, Name = NAME_STYLES, Skeleton = SKELETON_STYLES,
        Chams = CHAMS_MODES, Palettes = PALETTE_NAMES,
        Wings = WING_STYLES, ObjectBox = OBJECT_BOX_STYLES, Materials = MATERIAL_MODES
    }
end

function DawnlightESP:ApplyPreset(name)
    local preset = ESP_PRESETS[name]
    if not preset then return false end
    for k, v in pairs(preset) do Settings[k] = v end
    return true
end

function DawnlightESP:Set(key, value)
    Settings[key] = value
    return self
end

-- Config export/import + player snapshot for plugins and game modules.
function DawnlightESP:ExportConfig()
    local out = {}
    for k, v in pairs(Settings) do out[k] = v end
    return out
end

function DawnlightESP:ImportConfig(data)
    if type(data) ~= "table" then return false end
    for k, v in pairs(data) do
        if Settings[k] ~= nil then Settings[k] = v end
    end
    return true
end

function DawnlightESP:GetPlayerDrawings(player)
    return Drawings.ESP[player]
end

function DawnlightESP:SetRadarEnabled(enabled)
    Settings.RadarEnabled = enabled == true
    if not Settings.RadarEnabled then HideRadar() end
    return self
end

function DawnlightESP:SnapshotPlayers()
    local rows = {}
    local lpChar = LocalPlayer.Character
    local lpRoot = lpChar and lpChar:FindFirstChild("HumanoidRootPart")
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local char = player.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChild("Humanoid")
            table.insert(rows, {
                Player = player,
                Role = GetPlayerRole(player),
                Knocked = IsKnocked(player),
                Health = hum and hum.Health or 0,
                MaxHealth = hum and hum.MaxHealth or 100,
                Distance = (root and lpRoot) and (root.Position - lpRoot.Position).Magnitude or 0,
                Position = root and root.Position or nil,
                Drawings = Drawings.ESP[player]
            })
        end
    end
    return rows
end

DawnlightESP.Settings = Settings
DawnlightESP.GetPlayerRole = GetPlayerRole
DawnlightESP.IsKnocked = IsKnocked
DawnlightESP.Colors = Colors
DawnlightESP.Palettes = Palettes
DawnlightESP.Presets = ESP_PRESETS
DawnlightESP.ObjectKindColors = ObjectKindColors

local _running = false
local _generation = 0
local _destroyed = false
local _lastUpdate = 0
local _renderConn, _addedConn, _removingConn

function DawnlightESP:IsRunning() return _running end

function DawnlightESP:Start()
    assert(not _destroyed, "Destroyed ESP cannot restart; load a new instance")
    if _running then return self end
    _running = true
    _generation = _generation + 1
    local generation = _generation
    -- Deliberately NOT forcing Settings.Enabled: nothing draws until the
    -- user toggles ESP on (quiet-by-default).
    local hidden = false
    local allocationFailed = false
    task.spawn(function()
        while _running and generation == _generation do
            if Settings.Enabled then
                Colors.Rainbow = Color3.fromHSV(tick() * Settings.RainbowSpeed % 1, 1, 1)
            end
            task.wait(0.1)
        end
    end)
    _renderConn = RunService.RenderStepped:Connect(function()
        if not Settings.Enabled then
            if hidden then return end
            allocationFailed = false
            DisableESP()
            for _, pool in pairs(ObjectDrawings) do hideObjPool(pool) end
            if StepPool then for _, step in ipairs(StepPool) do step.Obj.Visible = false end end
            for _, pin in pairs(MapPins) do
                if pin.Pool then hideObjPool(pin.Pool) end
            end
            UpdateRadar()
            UpdateReticle()
            hidden = true
            return
        end
        hidden = false
        Camera = workspace.CurrentCamera
        if not Camera then return end
        local now = tick()
        if now - _lastUpdate >= Settings.RefreshRate then
            -- Spread large drawing pools across frames, even on crowded servers.
            local allocated = false
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= LocalPlayer then
                    if not Drawings.ESP[player] and not allocated and not allocationFailed then
                        allocated = true
                        local ok, err = pcall(CreateESP, player)
                        if not ok then
                            allocationFailed = true
                            self.LastError = "Player drawing allocation: " .. tostring(err)
                            warn("[Dawnlight ESP] " .. self.LastError)
                        end
                    end
                    if Drawings.ESP[player] then
                        local ok, err = pcall(UpdateESP, player)
                        if not ok then
                            HidePlayerESP(player)
                            local message = tostring(err)
                            if self.LastError ~= message then
                                self.LastError = message
                                warn("[Dawnlight ESP] " .. message)
                            end
                        end
                    end
                end
            end
            UpdateObjectESP()
            UpdateFootsteps()
            UpdateMapPins()
            UpdateRadar()
            UpdateReticle()
            _lastUpdate = now
        end
    end)
    _addedConn = Players.PlayerAdded:Connect(function(player)
        FireESPHook("PlayerAdded", player)
    end)
    _removingConn = Players.PlayerRemoving:Connect(function(player)
        RemoveESP(player)
        FireESPHook("PlayerRemoved", player)
    end)
    return self
end

function DawnlightESP:Stop()
    _running = false
    _generation = _generation + 1
    if _renderConn then _renderConn:Disconnect() _renderConn = nil end
    if _addedConn then _addedConn:Disconnect() _addedConn = nil end
    if _removingConn then _removingConn:Disconnect() _removingConn = nil end
    CleanupESP()
    if StepPool then for _, s in ipairs(StepPool) do s.Obj.Visible = false end end
    self:ClearMapPins()
    self:ClearObjectTargets()
    HideReticle()
    HideRadar()
    Settings.Enabled = false
    return self
end

function DawnlightESP:Destroy()
    if _destroyed then return end
    self:Stop()
    _destroyed = true
    local function removePool(pool)
        if not pool then return end
        if pool.Remove then
            pcall(function() pool:Remove() end)
        else
            for _, item in pairs(pool) do removePool(item) end
        end
    end
    removePool(Reticle)
    removePool(RadarDrawings)
    if StepPool then
        for _, step in ipairs(StepPool) do step.Obj:Remove() end
    end
    StepPool = nil
    RadarDrawings = nil
    self.Hooks = {}
end

return DawnlightESP
