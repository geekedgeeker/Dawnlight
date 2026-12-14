# Dawnlight — Script Hub

**Dawnlight, a light in the darkness.** A multi-game Roblox script hub built
natively for the **Project REAL** executor: a three-backend UI library, an ESP
library with ten variants of every ESP type, a plugin system, an asset
library, and per-game modules. First supported game: **Rob Rush**.

## Quick start (Project REAL)

1. Copy this whole `Dawnlight/` folder into your REAL executor workspace root.
2. Execute the loader:

   ```lua
   loadfile("Dawnlight/hub.luau")()
   ```

3. Press **RightCtrl** to toggle the menu. Switch menu style any time:
   Theme tab → **Menu Style** (`Standard` / `Drop` / `ImGui`).

Or skip local files entirely: paste the one-line `bootstrap.luau` loader into
your executor — the hub automatically falls back to raw GitHub
(`raw.githubusercontent.com/geekedgeeker/Dawnlight/main/...`) for any lib it
can't find locally. Repo: https://github.com/geekedgeeker/Dawnlight

Server-hop keeps Dawnlight loaded automatically (`queue_on_teleport`).

## The four libs

| Lib | File | What it is |
|---|---|---|
| **UI Lib** | `src/DawnlightUI.luau` (1,823 lines) | Three switchable backends - Standard (REAL ImGui), Drop (draggable collapsible panels), ImGui (Iris-style sidebar window, immediate-mode). Sharp "Horizon Shards" signature layer: sun-diamond watermark, screen corner brackets, shard notifications, live Visuals Preview, player list, server info, background FX particles, control search, keybind list, Reduce Motion. |
| **ESP Lib** | `src/DawnlightESP.luau` (3,044 lines) | Drawing ESP with **10 variants of every type** (box/tracer/health/nameplate/skeleton/chams), Galaxy + Wireframe exclusives, RBXID tags, Solar Reticle, Edge Arrows, **Radar**, role ESP, object/model ESP (Full/Corner/Wireframe), flapping **Wings** (Angel/Dragon/Tech/Phoenix), Aura Glow discs, engine-level **Material chams**. |
| **Plugins Lib** | `src/DawnlightPlugins.luau` | Register mini-scripts that inject their own UI tab sections + lifecycle. Drop `.luau` files in `Plugins/` and they load automatically. |
| **Asset Lib** | `src/DawnlightAssets.luau` | Searchable registry (skyboxes, emotes, animations, models, skins, world, audio, decals) with bulk JSON import and apply helpers. |
| **Core** | `src/DawnlightCore.luau` | Themes (10), configs (filesystem+JSON), Discord webhooks, Anti-AFK, server hop/info, player data, and the feature registry that counts everything honestly at load. |

## Games

| Game | Status |
|---|---|
| Rob Rush | **Live** - full module (`games/RobRush.luau`, 1,565 lines): role ESP, loot/safe/store/vehicle/police ESP, auto-loot, Auto-Rob, bag HUD (RRInv), aimbot + **Silent Aim v2**, material chams, car features, sky/fog, police alerts, custom keywords/colours, Heist/Stealth/Collector presets, event notifications. |
| Dropzone | Roadmap |
| Rivals | Roadmap |
| Voxel Wars | Roadmap |
| The Survival Games | Roadmap |
| RoSiege | Roadmap |
| Ink Game | Roadmap |
| Adopt Me | Roadmap |

Roadmap ledger (shipped vs planned toward the 777 target): `FEATURES.md`.

## Manuals

- `docs/UI-API.md` — backends, controls, theming, configs, webhooks
- `docs/ESP-API.md` — the 10× variant matrix, radar, roles, object ESP, hooks
- `docs/ROBRUSH.md` — Rob Rush v2 feature list, game attributes used, in-game test checklist
- `docs/PLUGINS-ASSETS.md` — plugin format + asset JSON format

## Status & verification

7,273 lines of Luau. The full stack (libs → Rob Rush → ESP start → UI build →
every ESP variant sweep → loot scan/auto-loot → config round-trip → webhook →
anti-AFK → server hop → Drop/ImGui backend clicks and window drag) has been
executed end-to-end in a mock REAL/Roblox harness: **all checks pass**, and
the runtime feature registry reports **211 registered features** at load
(the hub prints the exact count via `Core:FeatureReport()`).

Not yet verified in a live client — first launch checklist is in
`docs/ROBRUSH.md` (mainly: confirm REAL's Drawing Triangle/Quad property
names and the exact loot instance names in the current Rob Rush build).
