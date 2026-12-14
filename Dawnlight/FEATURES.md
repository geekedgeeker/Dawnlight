# Dawnlight Feature Ledger

Honest counting, two lenses:

1. **Registered features (runtime)** — every UI control and module feature
   registers itself in `Core` at load. The hub prints the exact number
   (`Core:FeatureReport()`). Verified in the mock-REAL harness: **207** on a hub load.
2. **Variant matrix** — every selectable ESP variant below is a distinct
   render path in the ESP Lib.

"777" is the **roadmap target**, not today's count. The ledger at the bottom
shows the planned path per game.

## Shipped today

### ESP Lib variant matrix (69 render paths)

| Type | Variants |
|---|---|
| Box (12) | Corner, Full, ThreeD, Wireframe, Diamond, Octagon, Circle, Halo, Sigil, Galaxy, Cross, Aura |
| Tracer (10) | Line, Curved, Dashed, Dotted, Wave, Lightning, Spiral, Orbit, Comet, Beam |
| Health (7 styles × 4 sides) | Bar, Text, Both, PlateBar, RingArc, TopSegmented, LeftSegmented on Left/Right/Top/Bottom |
| Nameplate (10) | Classic, Bracketed, Icon, Underlined, Plate, Ribbon, Mono, Minimal, Tag, RBXID |
| Skeleton (10) | Full, Minimal, Nodes, DotsOnly, Capsules, Prismatic, HealthFade, GalaxyFlow, PulseNodes, GhostSkeleton |
| Chams (10) | Static, Rainbow, Health, DistanceFade, Pulse, Galaxy, Team, Threat, Ghost, SolarPulse |
| Palettes (10) | Dawn, Aurora, Solar, Lunar, Ember, Toxic, Candy, Mono, Galaxy, Wireframe |

ESP systems beyond the matrix: **Radar**, Solar Reticle lock-on, off-screen
Edge Arrows, Object ESP (loot/vehicles), Role ESP (RRRole), LOD, event hooks,
config export/snapshot API, 5 signature presets.

### UI Lib

- 3 switchable backends: Standard (REAL ImGui), Drop (draggable collapsible
  panels), ImGui (Iris-style sidebar window) — live-switchable via dropdown.
- Controls: Toggle, SliderFloat, SliderInt, Dropdown, ColorPicker, Button,
  Input, Keybind (keyboard + mouse), Text — in every backend.
- Signature layer: horizon-sun watermark, screen corner brackets, shard
  notifications, live Visuals Preview, player list panel, server info panel,
  7 background FX modes (Rain/Snow/Fireflies/Galaxy/Matrix/Lava/Water).
- 10 themes, config save/load/list/delete, Discord webhooks, menu-key toggle.

### Rob Rush module (first game)

Role ESP · loot/safe/store/vehicle/police object ESP · vehicle model filter
(10 models) · auto-loot prompts · Auto-Rob loop · instant prompts · bring
loot · teleports + waypoint · loot GPS · bag HUD (RRInv + armor + cash) ·
camera aimbot (FOV/wall-check/role filters/target parts) · shot tracers ·
material chams (13 materials) · sky presets (10) · fullbright · custom fog ·
police proximity alert (+webhook) · walk/jump/fly/noclip · car fast/fly/
noclip · anti-AFK · server hop/rejoin · player list · server info.

### Libs

Plugins Lib (registry, lifecycle, folder auto-load, built-in template) ·
Asset Lib (8 categories, bulk JSON import, skybox/emote apply helpers) ·
Core (themes, configs, webhook, anti-AFK, server hop/info, player data,
feature registry).

## Roadmap to 777 (target, not shipped)

| Milestone | Adds | Running target |
|---|---|---|
| Shipped today (registered) | — | 207 |
| Rob Rush v2.5 (route recorder, safe-timer HUD, crew ESP presets, silent-aim refinements) | +43 | 250 |
| Dropzone module | +90 | 340 |
| Rivals module | +110 | 450 |
| Voxel Wars module | +80 | 530 |
| The Survival Games module | +90 | 620 |
| RoSiege module | +80 | 700 |
| Ink Game module | +40 | 740 |
| Adopt Me module | +37 | 777 |

Rule: a feature only counts when it is registered in `Core` at load or is a
distinct ESP render path in the matrix above. No padding.
