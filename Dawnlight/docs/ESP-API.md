# Dawnlight ESP Lib — API & Variant Matrix

`src/DawnlightESP.luau` · Singleton module (no Fluent dependency):

```lua
local ESP = loadfile("Dawnlight/src/DawnlightESP.luau")()
ESP.Settings.BoxStyle = "Galaxy"
ESP.Settings.Palette = "Galaxy"
ESP:Start()
ESP:Stop()
```

## The 10× matrix (plus exclusives)

| Type | Variants (`ESP:GetVariants()`) |
|---|---|
| **Box** (12) | Corner · Full · ThreeD · **Wireframe** (3D cuboid + face diagonals) · Diamond · Octagon · Circle · Halo · Sigil · **Galaxy** (nebula ring + twinkling starfield) · Cross · Aura |
| **Tracer** (10) | Line · Curved (bezier) · Dashed · Dotted · Wave · Lightning · **Spiral** · Orbit · **Comet** (fading tail) · Beam (parallel double-line) |
| **Health** | Styles: Bar · Text · Both · PlateBar · **RingArc** (dotted HP ring around head) · TopSegmented · LeftSegmented — on Sides Left/Right/Top/Bottom; segmented gradient chunks; **Afterglow** ghost bar; low-HP pulse; armor suffix (`RRArmor`) |
| **Nameplate** (10) | Classic · Bracketed · Icon · Underlined · Plate · Ribbon · Mono · Minimal · Tag · **RBXID** (`Name [rbx UserId]` + tool MeshId) |
| **Skeleton** (10) | Full · Minimal · Nodes · DotsOnly · Capsules · Prismatic · HealthFade · GalaxyFlow · PulseNodes · GhostSkeleton |
| **Chams** (10) | Static · Rainbow · Health · DistanceFade · Pulse · Galaxy · Team · Threat · Ghost · SolarPulse (+ AlwaysOnTop/Occluded depth, visibility-aware occluded swap via raycast) |
| **Palettes** (10) | Dawn · Aurora · Solar · Lunar · Ember · Toxic · Candy · Mono · **Galaxy** · **Wireframe** — animated flow, per-element colour modes (Team/Palette/Rainbow/Custom/Health/Threat) |

Signature systems: **Solar Reticle** lock-on HUD, **Edge Arrows** off-screen
indicators, **Radar**, damage flash, distance fade, breathing frames,
glow/shadow underlays, aura fills (Tint/Gradient/Scanlines), LOD skipping,
**Wings** (Angel/Dragon/Tech/Phoenix flapping line-wings,
`Settings.WingsEnabled/WingsStyle/WingsScale`), **Aura Glow** filled discs
(`AuraGlow`), engine-level **Material chams** (13 materials,
`MaterialChamsEnabled`/`MaterialMode`), and **Model ESP** box styles for
object targets (`ObjectBoxStyle`: Full/Corner/Wireframe back-face).

## Radar

```lua
ESP.Settings.RadarEnabled = true
ESP.Settings.RadarPosition = "BottomLeft" -- BottomRight|TopLeft|TopRight
ESP.Settings.RadarSize = 90      -- px radius
ESP.Settings.RadarRange = 300    -- studs at the rim
ESP.Settings.RadarShowLoot = true -- gold blips for object targets
ESP:SetRadarEnabled(bool)
```

Camera-relative (up = facing), sweep line, crosshair rings, HP-sized blips,
role/team coloured.

## Roles

```lua
ESP.Settings.RoleColorsEnabled = true  -- Police blue / Criminal red / Civilian white
ESP.Settings.RoleFilterEnabled = true  -- hide roles below
ESP.Settings.RoleShowPolice = true
ESP.Settings.RoleShowCriminal = true
ESP.Settings.RoleShowCivilian = true
ESP.Settings.HideKnocked = true        -- RRState == "Knocked"
ESP.Settings.ShowArmor = true          -- appends RRArmor to health text
ESP:GetPlayerRole(player)              -- "Police" | "Criminal" | "Civilian"
ESP.IsKnocked(player)
```

Role source: `RRRole`/`Role` player attribute, falling back to team-name
heuristics (police/cop/officer, criminal/robber/convict).

## Object ESP (loot, vehicles, world targets)

```lua
ESP:AddObjectTarget(instance, "Loot", "Jewelry Case")   -- kinds: Loot Safe Vehicle Police Store Cash Generic
ESP:RemoveObjectTarget(instance)
ESP:ClearObjectTargets()
ESP:ObjectCount()
ESP:SetObjectKindColor("Loot", Color3.fromRGB(255, 195, 60))
```

Models and BaseParts both work; destroyed instances are pruned automatically.
Object hooks fire `ObjectAdded` (below).

## Scripting surface (for plugins & future games)

```lua
ESP:AddHook("PlayerAdded" | "PlayerRemoved" | "ObjectAdded", fn)
ESP:SnapshotPlayers()   -- {Player, Role, Knocked, Health, Distance, Position, Drawings}
ESP:GetPlayerDrawings(player)
ESP:ExportConfig() / ESP:ImportConfig(table)
ESP:ApplyPreset("Galaxy Void" | "Wireframe Lab" | "Dawn Signature" | "Ghost Recon" | "Solar Tactical")
ESP:Set(key, value)     -- chained settings write
```

Performance: every Drawing object is pooled per target and created once
(~115/player with everything on). Enable `LODEnabled`/`LODDistance` to skip
tracers+skeleton at range, and mind the RefreshRate slider on weak hardware.
