--[[
  Example Dawnlight plugin — copy this pattern for your own mini-scripts.
  Drop .luau files in Dawnlight/Plugins/; the hub loads them automatically.
  Returning a table with Name + optional BuildUI/OnEnable/OnDisable is all
  a plugin needs (see src/DawnlightPlugins.luau).
]]

return {
    Name = "ExampleToggle",
    Version = "1.0.0",
    Author = "Dawnlight",
    Description = "Template plugin: shows the BuildUI + lifecycle pattern.",

    BuildUI = function(ui, ctx)
        local sec = ui:Tab("Plugins"):Section("ExampleToggle")
        sec:AddToggle("Plugin.ExampleToggle.Enabled", "Enable Example", false, function(v)
            ctx.Plugins:SetEnabled("ExampleToggle", v)
        end)
        sec:AddText("Template plugin — edit Plugins/ExampleToggle.luau")
        sec:AddButton("Example: Send Test Ping", function()
            ui:Notify("PLUGIN", "ExampleToggle ping — plugins work.")
        end)
    end,

    OnEnable = function(ctx)
        if ctx.UI then ctx.UI:Notify("PLUGIN", "ExampleToggle enabled") end
    end,

    OnDisable = function(ctx)
        if ctx.UI then ctx.UI:Notify("PLUGIN", "ExampleToggle disabled") end
    end
}
