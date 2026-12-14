# Dawnlight UI Lib — API & Backends

`src/DawnlightUI.luau` · New via `DawnlightUI.new({ Title, Core, Backend, MenuKey })`.
All backends share the same specs/state: switch any time with
`ui:SetBackend("Standard" | "Drop" | "ImGui")` (the hub exposes this as the
**Menu Style** dropdown; RightCtrl toggles visibility in every backend).

## Backends

| Backend | Renderer | Character |
|---|---|---|
| `Standard` | Project REAL ImGui (`imgui.create`) | Native, append-once. Dropdowns/binds trigger a **state rebuild** so labels/markers stay truthful. |
| `Drop` | Immediate-mode Drawing engine (DropLib-inspired) | Tab **bar** at top-center; clicking a tab drops a **floating panel** below it. Panels are **draggable by their header**, collapsible via the chevron, scrollable (wheel + scrollbar). Multiple categories as movable panels, like DropLib categories. |
| `ImGui` | Immediate-mode Drawing engine (Iris-style layout) | Single **draggable window** with title bar, close button, left **sidebar tabs**, scrolling content. Our own Iris-style implementation on REAL Drawing — no loadstring dependency. |

The immediate engine recomputes layout every frame from stored specs, so
dropdowns open/close live, sliders drag, color panels expand, inputs accept
typing, and binds capture the next key **or mouse button** — none of which
REAL's append-once ImGui can do without rebuilds.

## Signature layer (all backends)

Sharp, non-rounded "Horizon Shards" identity drawn with REAL Drawing objects:

- **Watermark**: title + 3-segment horizon bar + rotating sun-diamond with
  triangle core and orbiting rays, pulsing to the theme accent.
- **Corner brackets**: L-shards framing all four screen corners.
- **Notifications**: angular shards sliding in bottom-right (`ui:Notify`).
- **Visuals Preview**: live panel (top-right) rendering the current ESP box
  style/health/name sample from the linked ESP Lib (`ui:SetESP(esp)`).
- **Player list** (right, below preview): ★ local, ● friend, name/HP/distance.
- **Server info** (top-left): place, players, ping, executor, job id.
- **Background FX**: Rain, Snow, Fireflies, Galaxy, Matrix, Lava, Water
  particle fields (`ui:SetBackgroundFX(mode)`).

- **Boot splash** (Beta branding): full-screen shade with rising sun-diamond,
  DAWNLIGHT wordmark + BETA badge and progress bar (~2.4s, eased), plus a
  permanent BETA tag beside the watermark title. Toggle: `ui:SetSplashEnabled`.
- **Tab icons** (PL/VI/LO/WO/MI/CO/PU/DA), hover highlighting on controls,
  animated Drop panel opening, and a **resizable ImGui window** (corner grip).

Visibility toggles: `ui:SetWatermarkVisible/SetPreviewVisible/
SetPlayerListVisible/SetServerInfoVisible(bool)`.

## Controls

Add to any tab section; each returns a handle `{Key, Get(), Set(v)}` and
registers itself in Core's feature registry.

```lua
local sec = ui:Tab("Visuals"):Section("Player ESP")
sec:AddToggle("ESP.Enabled", "Enable ESP", false, function(v) end)
sec:AddSlider("ESP.Speed", "WalkSpeed", 16, 250, 16, function(v) end)
sec:AddSliderInt("Aim.FOV", "FOV Radius", 30, 500, 120, function(v) end)
sec:AddDropdown("ESP.BoxStyle", "Box Style", {"Corner", "Galaxy"}, "Corner", function(v) end)
sec:AddColorpicker("ESP.Accent", "Accent", Color3.fromRGB(255, 140, 66), function(c) end)
sec:AddInput("Webhook.URL", "Discord Webhook URL", "", function(t) end)
sec:AddBind("Aim.Key", "Aim Key", Enum.UserInputType.MouseButton2, function(key) end)
sec:AddButton("Server Hop", function() end)
sec:AddText("Section notes…")
```

State access: `ui:Get(key)`, `ui:Set(key, value)` (fires callback + rebuilds
Standard when needed), `ui.Values[key]` (read-only convention).

## Themes, configs, webhook

- `ui:SetTheme(name)` — 10 themes (Dawn, Aurora, Solar, Lunar, Ember, Toxic,
  Candy, Mono, Galaxy, Wireframe). Themes recolor the signature layer and
  push the matching palette into the linked ESP Lib. REAL's ImGui has no
  style API, so the Standard window chrome itself is not themeable — the
  identity layer around it is.
- `ui:SaveConfig(name)` / `ui:LoadConfig(name)` — JSON files under
  `Dawnlight/Configs/` via REAL filesystem (`writefile`/`readfile`/`json`),
  Color3-aware. `ui:AddConfigControls(section)` drops in ready-made
  Save/Load/List controls.
- `ui:Webhook(url, title, msg)` — Discord embed via REAL `request()` POST.
- `ui:Destroy()` — tears down window, connections, and every Drawing object.
