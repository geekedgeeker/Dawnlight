# Dawnlight × Rob Rush — Module Manual (v2)

`games/RobRush.luau` (1,565 lines) · Loaded by `hub.luau` as the first game module.
Clean-room implementation built from the game's public loop and the feature
inventory of the well-known reference hub (role ESPs, vehicle models, material
chams, aimbot, sky presets) — rebuilt on the generic Dawnlight libs so every
other supported game can reuse the patterns.

## How it maps to the game

You start at your trailer in **Looty Sands** with an empty bag, cross the
water, rob **stores / jewelry cases / locked safes**, watch your **bag
capacity**, lose the **police**, and make the **getaway** — solo or with a
crew. Every Dawnlight Rob Rush feature hangs off one of those beats.

## Tabs

- **Player** — WalkSpeed/JumpPower (kept applied across respawns), Fly
  (WASD + Q/E), Noclip. **Aimbot**: hold-key camera lock with FOV circle,
  Head/Torso/Closest parts, role filters (Any/Criminals/Police/Civilians),
  wall-check raycast, smoothness, Crosshair/Mouse focus. **Silent Aim v2**:
  gated `Mouse.Hit`/`Target` metamethod spoof + fire-moment camera
  micro-snap reusing the same targeting (works on classic Mouse.Hit guns
  and camera-raycast guns; hook installs once, gated by the toggle/key).
  Shot tracers for local fire. **Vehicle**: Car Fast (MaxSpeed+Torque), Car Fly (hold-key,
  camera-relative), Car Noclip (hold-key).
- **Visuals** — the full ESP Lib surface (every variant dropdown), plus
  **Roles**: role colours/filter (Civilian/Police/Criminal), Hide Knocked
  (`RRState`), Show Armor (`RRArmor`); **Radar** controls; **Material
  Chams** (13 materials incl. Galaxy, ForceField "Triangles", Lava, Matrix —
  applied to character parts and fully restored on disable); performance LOD;
  one-click Galaxy Void / Wireframe Lab presets.
- **Loot & World** — object ESP toggles per kind (Loot, Safes, Stores,
  Vehicles, Police), **Auto-Loot** (fires in-range ProximityPrompts via
  REAL's `fireproximityprompt`), **Auto-Rob** loop (teleports between
  targets, returns to your trailer when the bag hits your item threshold),
  **Instant Prompts** (HoldDuration = 0, restored after), TP-to-Nearest
  Safe/Jewelry/Store/Vehicle, TP Home, **Bring All Loot** (unanchored loot
  parts tween to you), Waypoint save/teleport, Rescan, and the **Vehicle
  Models** filter (Spark, Guard, Outrider, Titan, RoyalE, RoyalJ, Buletti,
  Tensa, Van, Wild).
- **World** — 10 sky presets (Day…Void), Fullbright, custom fog (11 colours +
  distance), **Police Alert** (screen warning + optional throttled webhook).
- **Misc** — Anti-AFK, Player List / Server Info / Visuals Preview panels,
  Server Hop (requeues Dawnlight via `queue_on_teleport`), Rejoin, Discord
  webhook test. Bag HUD (bottom-left) reads the real inventory.

## Game internals used

| Signal | Source |
|---|---|
| Role (Police/Criminal/Civilian) | Player attribute `RRRole` |
| Inventory | Player attribute `RRInv` (comma-separated item keys), backpack fallback |
| Armor | `RRArmor` / `RRArmorMax` attributes |
| Weapon | `Weapon` attribute (ESP tool line fallback) |
| Knocked | `RRState == "Knocked"` |
| Vehicles | `VehicleSeat` models, `CarKey`/`RROwnerId` attributes recognised |
| Loot targets | Name-pattern discovery over workspace descendants (jewel/safe/vault/store/cash…), trailer excluded and remembered as Home |

## In-game test checklist (first launch)

1. `loadfile("Dawnlight/hub.luau")()` in Rob Rush → hub window appears;
   RightCtrl toggles; Theme tab → Menu Style switches Standard/Drop/ImGui live.
2. Visuals → enable ESP: confirm box/tracer/health render (REAL Drawing
   Triangle/Quad property names are the one unverified surface — the sun
   diamond/triangle core degrades to lines if they differ).
3. Loot & World → Rescan: confirm jewelry cases/safes/stores/vehicles are
   tagged. If a build renames instances, extend `LOOT_KEYWORDS` at the top
   of `games/RobRush.luau`.
4. Auto-Loot near a case; Bag HUD shows `RRInv` contents; Auto-Rob returns
   you to the trailer at your bag threshold.
5. Aimbot: hold RMB near a criminal with FOV circle visible.
6. Park the test checklist results back into `LOOT_KEYWORDS`/preset defaults
   — that's the v2.1 tuning pass.

All of the above passed in the mock-REAL harness (211 registered features,
hub end-to-end load verified); live-client confirmation is the one remaining step.
