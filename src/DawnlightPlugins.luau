--[[
================================================================================
  DAWNLIGHT PLUGINS LIB
  --------------------------------------------------------------------------------
  How third-party / first-party mini-scripts plug into Dawnlight.

  A plugin is a table returned by a .luau file in Dawnlight/Plugins/:

      return {
          Name = "NoFall",
          Version = "1.0.0",
          Author = "You",
          Description = "Negates fall damage velocity client-side.",
          BuildUI = function(ui, ctx)          -- optional: add controls
              local sec = ui:Tab("Plugins"):Section("NoFall")
              sec:AddToggle("Plugin.NoFall.Enabled", "Enable NoFall", false,
                  function(v) ctx.Plugins:SetEnabled("NoFall", v) end)
          end,
          OnEnable = function(ctx) end,        -- optional lifecycle
          OnDisable = function(ctx) end
      }

  Load flow (hub):
      local Plugins = loadfile("Dawnlight/src/DawnlightPlugins.luau")()
      Plugins:LoadFromFolder("Dawnlight/Plugins", ctx)
  ctx is the hub context: { UI = ui, ESP = esp, Core = core, Plugins = Plugins }
================================================================================
]]

local Plugins = {
    _list = {},
    _byName = {}
}

local function registerFeature(ctx, name)
    if ctx and ctx.Core and ctx.Core.RegisterFeature then
        pcall(function() ctx.Core:RegisterFeature(name, "Plugins") end)
    end
end

function Plugins:Register(def, ctx)
    if type(def) ~= "table" or not def.Name then return false, "plugin missing Name" end
    if self._byName[def.Name] then return false, "already registered" end
    ctx = ctx or {}
    ctx.Plugins = self
    def._ctx = ctx
    def.Enabled = false
    self._byName[def.Name] = def
    table.insert(self._list, def)
    registerFeature(ctx, "Plugin: " .. def.Name)
    if def.BuildUI and ctx.UI then
        local ok, err = pcall(function() return def.BuildUI(ctx.UI, ctx) end)
        if not ok and ctx.UI.Notify then
            ctx.UI:Notify("DAWNLIGHT PLUGIN", def.Name .. " UI failed: " .. tostring(err))
        end
    end
    return true
end

function Plugins:SetEnabled(name, enabled)
    local def = self._byName[name]
    if not def then return false end
    if enabled and not def.Enabled then
        local ok, err = pcall(function()
            if def.OnEnable then def.OnEnable(def._ctx) end
        end)
        if not ok then
            pcall(function() if def.OnDisable then def.OnDisable(def._ctx) end end)
            def.LastError = tostring(err)
            error("Plugin " .. name .. ": " .. tostring(err))
        end
        def.Enabled = true
        registerFeature(def._ctx, "PluginEnabled: " .. name)
    elseif not enabled and def.Enabled then
        local ok, err = pcall(function()
            if def.OnDisable then def.OnDisable(def._ctx) end
        end)
        if not ok then error("Plugin " .. name .. ": " .. tostring(err)) end
        def.Enabled = false
    end
    return def.Enabled
end

function Plugins:Destroy()
    for _, def in ipairs(self._list) do
        if def.Enabled then
            local ok, err = pcall(function() self:SetEnabled(def.Name, false) end)
            if not ok then warn(err) end
        end
    end
end

function Plugins:Toggle(name)
    local def = self._byName[name]
    if not def then return false end
    return self:SetEnabled(name, not def.Enabled)
end

function Plugins:Get(name)
    return self._byName[name]
end

function Plugins:List()
    local out = {}
    for _, def in ipairs(self._list) do
        table.insert(out, {
            Name = def.Name,
            Version = def.Version or "?",
            Author = def.Author or "?",
            Description = def.Description or "",
            Enabled = def.Enabled == true
        })
    end
    return out
end

function Plugins:Count()
    return #self._list
end

-- Load every .luau plugin in a workspace folder (REAL filesystem).
function Plugins:LoadFromFolder(folder, ctx)
    local loaded = 0
    if not (listfiles and loadfile) then return 0 end
    local ok, files = pcall(function() return listfiles(folder) end)
    if not ok or not files then return 0 end
    for _, path in ipairs(files) do
        if tostring(path):match("%.luau$") then
            local okLoad, chunk = pcall(function() return loadfile(path) end)
            if okLoad and chunk then
                local okRun, def = pcall(function() return chunk() end)
                if okRun and type(def) == "table" then
                    if self:Register(def, ctx) then loaded = loaded + 1 end
                end
            end
        end
    end
    return loaded
end

-- Built-in starter plugins shipped with the hub (registered by hub.luau
-- through a plain table; harmless if a feature prerequisite is missing).
Plugins.Builtins = {
    {
        Name = "ExampleToggle",
        Version = "1.0.0",
        Author = "Dawnlight",
        Description = "Template plugin: shows the BuildUI + lifecycle pattern.",
        BuildUI = function(ui, ctx)
            local sec = ui:Tab("Plugins"):Section("ExampleToggle")
            sec:AddToggle("Plugin.ExampleToggle.Enabled", "Enable Example", false, function(v)
                ctx.Plugins:SetEnabled("ExampleToggle", v)
            end)
            sec:AddText("Template plugin — copy Dawnlight/Plugins/ExampleToggle.luau")
        end,
        OnEnable = function(ctx)
            if ctx.UI then ctx.UI:Notify("PLUGIN", "ExampleToggle enabled") end
        end,
        OnDisable = function(ctx)
            if ctx.UI then ctx.UI:Notify("PLUGIN", "ExampleToggle disabled") end
        end
    }
}

return Plugins
