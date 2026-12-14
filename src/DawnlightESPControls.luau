-- Every row below binds to an existing renderer setting.
-- Existing Rob Rush controls are reused rather than duplicated.
return function(ui, esp)
    local settings = esp.Settings
    local aliases = {
        SkeletonESP = "ESP.Skeleton",
        ChamsEnabled = "ESP.Chams",
        HealthBarSide = "ESP.HealthSide",
        ReticleEnabled = "ESP.Reticle",
        OffscreenArrows = "ESP.Arrows",
        RoleColorsEnabled = "ESP.RoleColors",
        RoleFilterEnabled = "ESP.RoleFilter",
        RadarEnabled = "ESP.Radar.Enabled",
        RadarSize = "ESP.Radar.Size",
        RadarRange = "ESP.Radar.Range",
        RadarPosition = "ESP.Radar.Position",
        RadarShowLoot = "ESP.Radar.ShowLoot",
        LODEnabled = "ESP.LOD",
        WingsEnabled = "ESP.Wings",
        MaterialChamsEnabled = "ESP.MatChams",
        FootstepsEnabled = "ESP.Footsteps",
        FootstepColorMode = "ESP.FootstepColor",
    }
    local bindings = {}
    local function bind(section, setting, label, limits)
        local key = aliases[setting] or ("ESP." .. setting)
        bindings[setting] = key
        if ui._specByKey[key] then return end
        local default = settings[setting]
        assert(default ~= nil, "Missing ESP setting " .. setting)
        local callback = function(value) settings[setting] = value end
        local kind = typeof(default)
        if kind == "boolean" then
            section:AddToggle(key, label, default, callback)
        elseif kind == "Color3" then
            section:AddColorpicker(key, label, default, callback)
        elseif kind == "number" then
            assert(limits and #limits == 2, "Missing bounds for " .. setting)
            section:AddSlider(key, label, limits[1], limits[2], default, callback)
        elseif limits then
            section:AddDropdown(key, label, limits, default, callback)
        else
            section:AddInput(key, label, default, callback)
        end
    end

    if not ui._specByKey["ESP.Enabled"] and esp.GetVariants then
        local variants = esp:GetVariants()
        local visuals = ui:Tab("Visuals")
        local elements = visuals:Section("Player ESP")
        bind(elements, "Enabled", "Enable ESP")
        bind(elements, "TeamCheck", "Team check")
        bind(elements, "ShowTeam", "Show team")
        for _, style in ipairs({"Box", "Tracer", "Health", "Name", "Skeleton"}) do
            bind(elements, style .. "Style", style .. " style", variants[style])
        end
        bind(elements, "SkeletonESP", "Skeleton")
        bind(elements, "ChamsEnabled", "Highlights")
        bind(elements, "OffscreenArrows", "Edge arrows")
        bind(elements, "ReticleEnabled", "Reticle")
        bind(elements, "Palette", "Palette", variants.Palettes)
        local radar = visuals:Section("Radar & detail")
        bind(radar, "RadarEnabled", "Radar")
        bind(radar, "RadarPosition", "Position", {"TopLeft", "TopRight", "BottomLeft", "BottomRight"})
        bind(radar, "RadarSize", "Radius", {45, 160})
        bind(radar, "RadarRange", "Range", {100, 1000})
        bind(radar, "LODEnabled", "Reduce detail with distance")
        bind(radar, "LODDistance", "Detail range", {100, 1500})
        bind(radar, "WingsEnabled", "Wings")
        bind(radar, "WingsStyle", "Wing style", variants.Wings)
        bind(radar, "FootstepsEnabled", "Footsteps")
    end
    local tab = ui:Tab("ESP Studio")
    local section = tab:Section("Elements")
    bind(section, "BoxESP", "Draw player boxes")
    bind(section, "TracerESP", "Draw tracers")
    bind(section, "HealthESP", "Draw health")
    bind(section, "NameESP", "Draw names")
    bind(section, "MaxDistance", "Maximum distance (studs)", {25, 5000})
    bind(section, "RefreshRate", "Refresh interval (seconds)", {1 / 240, 0.25})
    section:AddText("Enable ESP in Visuals, then enable individual elements here.")

    section = tab:Section("Box geometry")
    bind(section, "BoxThickness", "Line thickness", {0.5, 5})
    bind(section, "BoxPadding", "Padding (px)", {0, 24})
    bind(section, "CornerLength", "Corner length", {0.05, 0.5})
    bind(section, "BoxBreathing", "Breathing amplitude", {0, 20})
    bind(section, "BoxFillStyle", "Fill", {"None", "Tint", "Gradient", "Scanlines"})
    bind(section, "BoxFillTransparency", "Fill opacity", {0, 1})
    bind(section, "BoxOutlineShadow", "Black underlay")
    bind(section, "GlowEnabled", "Glow underlay")
    bind(section, "GlowStrength", "Glow width multiplier", {1, 8})

    section = tab:Section("Color sources")
    local colors = {"Team", "Palette", "Rainbow", "Custom", "Health", "Threat"}
    bind(section, "ColorModeBox", "Box colors", colors)
    bind(section, "ColorModeTracer", "Tracer colors", colors)
    bind(section, "ColorModeText", "Text colors", colors)
    bind(section, "ColorModeSkeleton", "Skeleton colors",
        {"Static", "Palette", "Rainbow", "Health", "Threat"})
    bind(section, "CustomBoxColor", "Custom box")
    bind(section, "CustomTracerColor", "Custom tracer")
    bind(section, "CustomTextColor", "Custom text")
    bind(section, "SkeletonColor", "Static skeleton")
    bind(section, "RainbowSpeed", "Rainbow speed", {0.05, 3})
    bind(section, "EffectFlowSpeed", "Palette flow speed", {0, 2})
    bind(section, "RainbowEnabled", "Legacy rainbow override")
    bind(section, "RainbowBoxes", "Rainbow box override")
    bind(section, "RainbowTracers", "Rainbow tracer override")
    bind(section, "RainbowText", "Rainbow text override")

    section = tab:Section("Tracer geometry")
    bind(section, "TracerOrigin", "Screen origin", {"Bottom", "Top", "Center", "Mouse"})
    bind(section, "TracerTarget", "Target anchor", {"Root", "Head", "BoxCenter"})
    bind(section, "TracerThickness", "Tracer width", {0.5, 5})
    bind(section, "TracerCurveAmount", "Curve amount", {0, 1})
    bind(section, "TracerWaveAmplitude", "Wave amplitude", {0, 60})
    bind(section, "TracerWaveFrequency", "Wave frequency", {0.5, 10})
    bind(section, "TracerLightningJitter", "Lightning jitter", {0, 60})
    bind(section, "Snaplines", "Additional snapline")

    section = tab:Section("Health details")
    bind(section, "HealthBarWidth", "Health width", {3, 14})
    bind(section, "HealthSegmented", "Segmented bars")
    bind(section, "HealthSegments", "Segment count", {2, 5})
    bind(section, "HealthGradient", "Segment gradient")
    bind(section, "HealthGhost", "Damage afterglow")
    bind(section, "GhostDecay", "Afterglow drain rate", {0.05, 2})
    bind(section, "LowHealthThreshold", "Critical health (%)", {1, 99})
    bind(section, "HealthTextFormat", "Health text", {"Number", "Percentage", "Both"})
    bind(section, "HealthTextSuffix", "Health suffix")

    section = tab:Section("Labels")
    bind(section, "NameMode", "Player identity", {"DisplayName", "Username", "Both"})
    bind(section, "ShowDistance", "Distance labels")
    bind(section, "DistanceUnit", "Distance unit", {"studs", "meters", "km"})
    bind(section, "ShowTool", "Equipped tool")
    bind(section, "TextSize", "Text size", {10, 24})
    bind(section, "TextFont", "Drawing font index", {0, 3})
    bind(section, "ScaleTextByDistance", "Distance text scaling")
    bind(section, "DamageFlash", "Damage flash")

    section = tab:Section("Animation and fades")
    bind(section, "AnimationEnabled", "Animated effects")
    bind(section, "PulseSpeed", "Pulse frequency", {0.1, 6})
    bind(section, "DistanceFade", "Fade with distance")
    bind(section, "FadeMinimum", "Minimum distant opacity", {0, 1})
    bind(section, "FadeInEnabled", "Spawn fade")
    bind(section, "FadeDuration", "Spawn fade duration", {0.1, 3})
    bind(section, "EntranceAnim", "Spawn grow animation")

    section = tab:Section("Skeleton details")
    bind(section, "SkeletonThickness", "Bone width", {0.5, 5})
    bind(section, "SkeletonTransparency", "Bone opacity", {0, 1})
    bind(section, "SkeletonJointDots", "Joint markers")

    section = tab:Section("Highlight details")
    bind(section, "ChamsOutlineColor", "Outline color")
    bind(section, "ChamsFillColor", "Fill color")
    bind(section, "ChamsOccludedColor", "Occluded color")
    bind(section, "ChamsTransparency", "Fill transparency", {0, 1})
    bind(section, "ChamsOutlineTransparency", "Outline transparency", {0, 1})
    bind(section, "ChamsVisibilityAware", "Visibility-aware fill")
    bind(section, "ChamsDepth", "Highlight depth", {"AlwaysOnTop", "Occluded"})

    section = tab:Section("Edge indicators")
    bind(section, "ArrowStyle", "Indicator shape", {"Diamond", "Triangle", "Chevron", "Dot"})
    bind(section, "ArrowMargin", "Edge margin", {16, 150})
    bind(section, "ArrowSize", "Indicator size", {4, 30})
    bind(section, "ArrowShowDistance", "Indicator distance")

    section = tab:Section("Reticle details")
    bind(section, "ReticleMode", "Selection mode", {"Crosshair", "Mouse", "LowestHealth", "Closest"})
    bind(section, "ReticleRadius", "Reticle radius", {12, 120})
    bind(section, "ReticleSpinSpeed", "Rotation speed", {0, 3})
    bind(section, "ReticleShowInfo", "Target information")
    bind(section, "ReticleDoubleRing", "Second ring")

    section = tab:Section("World labels")
    bind(section, "ObjectMaxDistance", "Object range", {25, 5000})
    bind(section, "ObjectShowName", "Object names")
    bind(section, "ObjectShowDistance", "Object distances")
    bind(section, "MapPinsEnabled", "Render registered map pins")
    bind(section, "RoleCivilianColor", "Civilian color")
    bind(section, "RolePoliceColor", "Police color")
    bind(section, "RoleCriminalColor", "Criminal color")

    -- Integer-valued renderer fields must not receive fractional values.
    for _, name in ipairs({"TextFont", "TextSize", "HealthSegments"}) do
        local spec = ui._specByKey[bindings[name]]
        if spec then spec.Kind = "SliderInt" end
    end

    section = tab:Section("Diagnostics")
    section:AddButton("Print ESP settings", function()
        local names = {}
        for name in pairs(settings) do table.insert(names, name) end
        table.sort(names)
        for _, name in ipairs(names) do print(name, settings[name]) end
    end)
    section:AddButton("Disable all ESP", function()
        ui:Set("ESP.Enabled", false)
    end)
    section:AddText("Settings count is not a count of independently tested features.")
    -- Presets mutate the renderer directly. Reflect those changes back into all
    -- existing controls without replaying feature callbacks or rebuilding the menu.
    if esp.ApplyPreset then
        local applyPreset = esp.ApplyPreset
        function esp:ApplyPreset(name)
            local ok = applyPreset(self, name)
            if not ok then return false end
            for setting, value in pairs(settings) do
                local key = aliases[setting] or ("ESP." .. setting)
                local spec = ui._specByKey[key]
                if spec then
                    local shown = value
                    if setting == "WingsScale" or setting == "FootstepLife" then shown = value * 100 end
                    ui.Values[key] = shown
                    ui:_syncWidget(spec)
                end
            end
            if ui._native then ui:_scheduleRebuild() end
            return true
        end
    end
    return bindings
end
