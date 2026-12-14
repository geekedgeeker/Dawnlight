--[[
================================================================================
  DAWNLIGHT HUB — loader (Project REAL)
  --------------------------------------------------------------------------------
  Copy the whole Dawnlight/ folder into your REAL executor workspace, then
  execute this file:
      loadfile("Dawnlight/hub.luau")()
  (or run the file directly from REAL's script editor)

  Server-hop requeue uses queue_on_teleport with the same loadfile call, so
  hopping keeps Dawnlight loaded automatically.
================================================================================
]]

local BASE = "Dawnlight"

-- NOTE: the published repo nests this folder under Dawnlight/ at its root.
local REMOTE_BASE = "https://raw.githubusercontent.com/geekedgeeker/Dawnlight/main/Dawnlight/"

local function loadLib(path)
    -- NOTE: never pass REAL globals (loadfile etc) directly to pcall —
    -- REAL's typed signatures reject the optional-function union there.
    -- Always wrap in an anonymous closure.
    local ok, chunk = pcall(function() return loadfile(path) end)
    if not ok or not chunk then
        -- Remote fallback: pull from GitHub when the local folder is absent.
        -- The repo root mirrors this Dawnlight/ folder, so strip the prefix.
        local remotePath = path:gsub("^Dawnlight/", "")
        local url = REMOTE_BASE .. remotePath
        local okHttp, src = pcall(function() return game:HttpGet(url) end)
        if okHttp and type(src) == "string" and src ~= "" then
            local fn, loadErr = loadstring(src)
            if fn then
                chunk = fn
                ok = true
            else
                warn("[Dawnlight] remote loadstring failed for " .. remotePath .. ": " .. tostring(loadErr))
            end
        end
    end
    if not ok or not chunk then
        warn("[Dawnlight] could not load " .. path .. " (local or GitHub)")
        return nil
    end
    local okRun, result = pcall(function() return chunk() end)
    if not okRun then
        warn("[Dawnlight] error loading " .. path .. ": " .. tostring(result))
        return nil
    end
    return result
end

local Core = loadLib(BASE .. "/src/DawnlightCore.luau")
local DawnlightUI = loadLib(BASE .. "/src/DawnlightUI.luau")
local ESP = loadLib(BASE .. "/src/DawnlightESP.luau")
local Plugins = loadLib(BASE .. "/src/DawnlightPlugins.luau")
local Assets = loadLib(BASE .. "/src/DawnlightAssets.luau")
local RobRush = loadLib(BASE .. "/games/RobRush.luau")

if not (Core and DawnlightUI and ESP) then
    warn("[Dawnlight] core libs failed to load — check the Dawnlight/ folder is in your REAL workspace root.")
    return nil
end

local ui = DawnlightUI.new({
    Title = "DAWNLIGHT",
    Core = Core,
    MenuKey = Enum.KeyCode.RightControl
})
ui:SetESP(ESP)

local ctx = {
    UI = ui,
    ESP = ESP,
    Core = Core,
    Plugins = Plugins,
    Assets = Assets,
    ReloadSource = 'local f = nil pcall(function() f = loadfile("Dawnlight/hub.luau") end) if f then f() else loadstring(game:HttpGet("https://raw.githubusercontent.com/geekedgeeker/Dawnlight/main/Dawnlight/hub.luau"))() end'
}

-- Theme picker lives on its own tab (hub-level, not per-game).
local themeSec = ui:Tab("Dawnlight"):Section("Theme")
themeSec:AddDropdown("UI.Theme", "Theme", Core:ThemeNames(), "Dawn", function(v)
    ui:SetTheme(v)
end)
themeSec:AddToggle("UI.Watermark", "Horizon Watermark", true, function(v) ui:SetWatermarkVisible(v) end)
themeSec:AddDropdown("UI.Backend", "Menu Style (Backend)", {"Standard", "Drop", "ImGui"}, "Standard", function(v)
    ui:SetBackend(v)
end)
themeSec:AddDropdown("UI.BackgroundFX", "Background FX", {"None", "Rain", "Snow", "Fireflies", "Galaxy", "Matrix", "Lava", "Water"}, "None", function(v)
    ui:SetBackgroundFX(v)
end)
themeSec:AddText("RightCtrl toggles the hub window.")
themeSec:AddInput("UI.Search", "Search Controls (Drop/ImGui)", "", function(v)
    ui.SearchQuery = v
end)
themeSec:AddToggle("UI.ReduceMotion", "Reduce Motion", false, function(v)
    ui:SetMotionEnabled(not v)
end)
themeSec:AddToggle("UI.ShowBinds", "Show Keybind List", false, function(v)
    ui:SetShowBinds(v)
end)
themeSec:AddToggle("UI.Splash", "Boot Splash", true, function(v)
    ui:SetSplashEnabled(v)
end)

-- Assets (bulk JSON catalogs in Dawnlight/Assets/*.json if present).
if Assets and Assets.LoadFolderFiles then
    local n = Assets:LoadFolderFiles(BASE .. "/Assets")
    if Core and Core.RegisterFeature then
        Core:RegisterFeature("AssetLib: " .. n .. " entries", "Assets")
    end
end

-- Plugins: built-in example + anything dropped into Dawnlight/Plugins/.
if Plugins then
    if Plugins.Builtins and Plugins.Builtins[1] then
        Plugins:Register(Plugins.Builtins[1], ctx)
    end
    Plugins:LoadFromFolder(BASE .. "/Plugins", ctx)
end

-- First supported game.
if RobRush and RobRush.Init then
    RobRush:Init(ctx)
end

local betaSec = ui:Tab("Dawnlight"):Section("Beta")
betaSec:AddText("Dawnlight Beta v0.3.0 — UI + ESP + Plugins + Assets")
betaSec:AddText("Rob Rush live. More games on the roadmap (FEATURES.md).")
betaSec:AddButton("Print Feature Report", function()
    local ok, report = pcall(function() return Core:FeatureReport() end)
    if ok and report then Core:ConsolePrint(report) end
    ui:Notify("DAWNLIGHT BETA", Core:FeatureCount() .. " features registered")
end)

ESP:AddHook("PlayerAdded", function(player)
    ui:Notify("DAWNLIGHT", "Player joined: " .. tostring(player.Name))
end)

ESP:Start()
ui:Build()

local count = Core:FeatureCount()
ui:Notify("DAWNLIGHT READY", count .. " features loaded — Dawnlight, a light in the darkness.")
local okReport, report = pcall(function() return Core:FeatureReport() end)
if okReport and report then print(report) end

return ctx
