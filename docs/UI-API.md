# Dawnlight UI API — Beta 0.5

`src/DawnlightUI.luau` is a standalone generated bundle. Its 5,000+ lines include
Linoria's licensed source, the Dawnlight controller, asset browser, and ESP Studio.
Maintain source modules and run `py tools/build_ui.py`; do not edit the bundle.

```lua
local UI = loadfile("Dawnlight/src/DawnlightUI.luau")()
local ui = UI.new({Title = "DAWNLIGHT BETA", Core = core, MenuKey = Enum.KeyCode.Insert})
local section = ui:Tab("Example"):Section("Controls")
section:AddToggle("example.enabled", "Enabled", false, function(value) end)
section:AddSlider("example.amount", "Amount", 0, 10, 2, function(value) end)
section:AddSliderInt("example.count", "Count", 1, 8, 3, function(value) end)
section:AddDropdown("example.mode", "Mode", {"A", "B"}, "A", function(value) end)
section:AddColorpicker("example.color", "Color", Color3.new(1, 0.5, 0), function(value) end)
section:AddBind("example.key", "Key", Enum.KeyCode.F, function(value) end)
section:AddInput("example.text", "Text", "", function(value) end)
section:AddButton("Action", function() end)
section:AddText("Information")
assert(ui:Build())
```

## Renderers

- `Atlanta`: hub default. Dawnlight's implementation of the reference's dock,
  section and theme ideas on the existing Linoria renderer. Use `Theme = "Halflight"`.
- `Standard`: native Roblox GUI widgets backed by Linoria.
- `Drop`: same GUI, with roomier tab spacing; not the former floating panels.
- `ImGui`: REAL's documented native controls. Also attempted after GUI startup
  failure. Its styling and overlay support are limited by REAL.

`SetBackend(name)` defers rebuilding until the active callback has returned.
Construction failure is recorded and warned, never represented by fake widgets.
`Build()` returns success and optional error; `Show()`, `Hide()`, `Destroy()` manage
visibility and lifetime. Insert ignores focused text inputs.

## State and callbacks

- `Get(key)`, `Set(key, value)`: Set returns success/error, validates input, and
  synchronizes the visible widget. Callback failure restores the previous value.
- `Values`: read directly for game loops; write using Set for widget synchronization.
- Registration/building never invokes feature callbacks.
- Handles use `handle:Get()`, `handle:Set(value)`, `handle:SetOptions(values)`,
  `handle:SetLabel(text)`.
- Dropdown options may be arrays or functions. Dynamic options refresh each second
  while open. Option rows materialize when the dropdown opens.
- `ExportStyle()` and `ImportStyle(text)` handle versioned JSON for layout,
  theme, motion and ESP colors/numbers/dropdowns. Inputs and activation switches
  are excluded. Full game profiles are separate.
- Inputs commit on Enter/focus loss. Colors use `typeof`, not Lua `type`.

## Workspace and modules

- `SetTheme(name)`, `SetSearchQuery(query)`, `SetMotionEnabled(bool)`.
- `AddWorkspaceControls()`: center/reset, search reset, inspection, diagnostics.
- `AddESPStudio(esp)`: adds controls bound to actual ESP settings.
- `AddAssetBrowser(assets)`: searchable catalog and opt-in previews/validation.
- `SetWatermarkVisible`, `SetShowBinds`, `SetPlayerListVisible`,
  `SetServerInfoVisible`, `SetPreviewVisible`: optional GUI panels.
  Preview is explicitly an **ESP settings panel**, not a rendering test.
- `GetDiagnostics()`, `ExportDiagnostics()`, `FindControls(query)`,
  `ResetControl(key)`, `ResetWindow()`.
- `SaveConfig(name)`, `LoadConfig(name)`, `AddConfigControls(section)`.

Use `ctx:Destroy()` or **Unload Dawnlight** to tear down the full hub.
`ui:Destroy()` only tears down the UI controller.
