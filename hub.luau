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
local AssetCatalog = loadLib(BASE .. "/src/DawnlightAssetCatalog.luau")
if Assets and AssetCatalog then Assets:RegisterMany(AssetCatalog) end
local Directory = loadLib(BASE .. "/games/Directory.luau")
local catalog = loadLib(BASE .. "/games/PlaceCatalog.luau")
local Session = loadLib(BASE .. "/games/Session.luau")
local directory = Directory and Directory.new(catalog)
local entry = directory and directory:Resolve(game.PlaceId, game.GameId)
local isRobRush = game.PlaceId == 134478737307892 or game.GameId == 10778875696
local RobRush = isRobRush and loadLib(BASE .. "/games/RobRush.luau") or nil

if not (Core and DawnlightUI) then
    warn("[Dawnlight] core libs failed to load — check the Dawnlight/ folder is in your REAL workspace root.")
    return nil
end

local ui = DawnlightUI.new({
    Title = "DAWNLIGHT BETA",
    Backend = "Atlanta",
    Theme = "Halflight",
    Core = Core,
    LoadLibrary = function(path) return loadLib(BASE .. "/" .. path) end,
    MenuKey = Enum.KeyCode.Insert
})
ui:SetESP(ESP)
ui.PlaceTitle = entry and entry.Title or tostring(game.PlaceId)

local ctx = {
    UI = ui,
    ESP = ESP,
    Core = Core,
    Plugins = Plugins,
    Assets = Assets,
    Directory = directory,
    Place = entry,
    GameModule = RobRush,
    ReloadSource = 'local f = nil pcall(function() f = loadfile("Dawnlight/hub.luau") end) if f then f() else loadstring(game:HttpGet("https://raw.githubusercontent.com/geekedgeeker/Dawnlight/main/Dawnlight/hub.luau"))() end'
}
function ctx:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    local cleanup = {
        function() if self.Session then self.Session:Destroy() end end,
        function() if RobRush and RobRush.Destroy then RobRush:Destroy() end end,
        function() if Plugins then Plugins:Destroy() end end,
        function() if Assets then Assets:Destroy() end end,
        function() if ESP then ESP:Destroy() end end,
        function() Core:SetAntiAFK(false) end,
        function() ui:Destroy() end,
    }
    for _, callback in ipairs(cleanup) do
        local ok, err = pcall(callback)
        if not ok then warn("[Dawnlight cleanup] " .. tostring(err)) end
    end
end

-- Theme picker lives on its own tab (hub-level, not per-game).
local themeSec = ui:Tab("Dawnlight"):Section("Theme")
themeSec:AddDropdown("UI.Theme", "Theme", Core:ThemeNames(), "Halflight", function(v)
    ui:SetTheme(v)
end)
themeSec:AddToggle("UI.Watermark", "Dawnlight watermark", false, function(v) ui:SetWatermarkVisible(v) end)
themeSec:AddToggle("UI.JoinAlerts", "Player join notifications", false)
themeSec:AddDropdown("UI.Backend", "Menu layout", {"Atlanta", "Standard", "Drop", "ImGui"}, "Atlanta", function(v)
    ui:SetBackend(v)
end)
themeSec:AddText("Insert toggles the hub window.")
themeSec:AddInput("UI.Search", "Search controls (Enter to apply)", "", function(v)
    ui:SetSearchQuery(v)
end)
themeSec:AddToggle("UI.ReduceMotion", "Reduce Motion", false, function(v)
    ui:SetMotionEnabled(not v)
end)
themeSec:AddToggle("UI.ShowBinds", "Show Keybind List", false, function(v)
    ui:SetShowBinds(v)
end)
themeSec:AddToggle("UI.Splash", "Show Beta greeting", false, function(v)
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

if Session and directory then
    local ok, result = pcall(Session.start, ctx, directory, entry)
    if ok then ctx.Session = result else ui:_error("Game tools", result) end
end
if RobRush and RobRush.Init then
    local ok, err = pcall(function() RobRush:Init(ctx) end)
    if not ok then ui:_error("Rob Rush initialization", err) end
end
if ESP then ui:AddESPStudio(ESP) end
if Assets then ctx.AssetBrowser = ui:AddAssetBrowser(Assets) end

local betaSec = ui:Tab("Dawnlight"):Section("Beta")
betaSec:AddText("Dawnlight  /  " .. Core.Version .. "\n" .. ui.PlaceTitle)
local board = ctx.Session and ctx.Session.Board
betaSec:AddText(RobRush and "Rob Rush module  /  Experimental" or (board and board.Name or "Shared tools"))
betaSec:AddButton("Print Feature Report", function()
    local ok, report = pcall(function() return Core:FeatureReport() end)
    if ok and report then Core:ConsolePrint(report) end
    ui:Notify("DAWNLIGHT BETA", Core:FeatureCount() .. " features registered")
end)
betaSec:AddButton("Unload Dawnlight", function() ctx:Destroy() end)

if ESP then ESP:AddHook("PlayerAdded", function(player)
    if ui:Get("UI.JoinAlerts") then
        ui:Notify("DAWNLIGHT", "Player joined: " .. tostring(player.Name))
    end
end) end

if ESP then
    local ok, err = pcall(function() ESP:Start() end)
    if not ok then ui:_error("ESP startup", err) end
end
ui:AddWorkspaceControls()
local built, buildError = ui:Build()
if not built then
    error("[Dawnlight] UI failed to start: " .. tostring(buildError))
end

local count = Core:FeatureCount()
ui:Notify("DAWNLIGHT READY", count .. " features loaded — Dawnlight, a light in the darkness.")
local okReport, report = pcall(function() return Core:FeatureReport() end)
if okReport and report then print(report) end

return ctx
