# Dawnlight Plugins Lib & Asset Lib

## Plugins (`src/DawnlightPlugins.luau`)

Drop a `.luau` file in `Dawnlight/Plugins/` — the hub loads every file in
that folder automatically. A plugin is a returned table:

```lua
return {
    Name = "MyPlugin",            -- required, unique
    Version = "1.0.0",
    Author = "You",
    Description = "What it does.",
    BuildUI = function(ui, ctx)   -- optional: add controls to the hub
        local sec = ui:Tab("Plugins"):Section("MyPlugin")
        sec:AddToggle("Plugin.MyPlugin.Enabled", "Enable", false, function(v)
            ctx.Plugins:SetEnabled("MyPlugin", v)
        end)
    end,
    OnEnable = function(ctx) end, -- ctx = { UI, ESP, Core, Plugins, Assets }
    OnDisable = function(ctx) end
}
```

Lifecycle: `Plugins:Register(def, ctx)`, `Plugins:SetEnabled(name, bool)`,
`Plugins:Toggle(name)`, `Plugins:List()`, `Plugins:LoadFromFolder(folder, ctx)`.
Enable/disable state is registered in Core's feature registry. See
`Plugins/ExampleToggle.luau` for a complete template (also registered as a
built-in so the pattern is visible in-game before you copy files).

Plugin ideas that fit the architecture: per-game micro-modules (Ink Game
minigame helpers), custom ESP presets, webhook event bridges
(`ESP:AddHook("ObjectAdded", …)`), asset appliers, keybind macros.

## Assets (`src/DawnlightAssets.luau`)

A searchable registry with 240 built-in Roblox **Images**. Other supported
catalog categories are Skyboxes, Emotes, Animations, Models, Skins, World, Audio
and Decals, but no verified collections in those categories are bundled.

```lua
local Assets = loadfile("Dawnlight/src/DawnlightAssets.luau")()
Assets:LoadFolderFiles()                     -- Dawnlight/Assets/*.json
Assets:RegisterMany(loadfile("Dawnlight/src/DawnlightAssetCatalog.luau")())
Assets:Search("sunset", "Skyboxes")          -- name + tag search
Assets:ValidationStatus(entry)               -- unverified/loading/loaded/failed
Assets:Validate(entry)                       -- ContentProvider preload result
Assets:Count("Emotes") / Assets:Random("World")
Assets:ApplySkybox(entry)                    -- writes Sky faces on Lighting
Assets:ApplyEmote(entry, humanoid)           -- loads + plays AnimationTrack
```

Bulk catalog format (`Dawnlight/Assets/<Category>.json`, an array):

```json
[
  { "Name": "Neon Void Skybox", "Category": "Skyboxes", "Tags": ["neon", "dark"],
    "Faces": { "Bk": "rbxassetid://…", "Ft": "rbxassetid://…", "Lf": "rbxassetid://…",
               "Rt": "rbxassetid://…", "Tp": "rbxassetid://…", "Dn": "rbxassetid://…" } },
  { "Name": "Wave", "Category": "Emotes", "Id": "rbxassetid://…", "RbxId": 507770239, "Tags": ["emote"] }
]
```

The hub loads the bundled catalog automatically. Its files were validated on
disk; runtime loading is a separate opt-in check in the Assets tab. The browser
supports search, pagination, image preview, cancellation, and JSON reports.
`Assets:ImportJSON(jsonString, category)` accepts additional catalogs.

Plugin lifecycle failures now propagate to the UI. An enable failure invokes
OnDisable for rollback and leaves Enabled false. Plugins should own and release
their connections in OnDisable; `Plugins:Destroy()` disables active plugins.
