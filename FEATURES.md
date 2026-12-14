# Dawnlight Beta feature ledger

The runtime registry counts registered controls, not proven gameplay features.
The earlier “211 features verified” and “every variant passes” statements are
superseded by the specific evidence in `docs/AUDIT.md`.

## Implemented

| Area | Current surface |
|---|---|
| UI | Linoria GUI + REAL native recovery; Insert, tabs, sections, toggles, sliders, dropdowns, input, keybinds, color editors, search, resize, theme, config, diagnostics |
| Atlanta | Bottom dock, tab paging, two-tone theme, status strip, adaptive columns and on-demand dropdown lists |
| Games | 425 directory entries, shared profiles, session goals, stat tracking, automatic splits, frame-time summaries and clipboard style sharing |
| ESP Studio | 87 additional wired controls; primary element switches, geometry, colors, tracers, health, names, fades, skeletons, highlights, indicators, reticle, world labels |
| Box styles | 12 selectable styles |
| Tracer styles | 10 selectable styles |
| Health styles | Bar, Text, Both, PlateBar, RingArc, TopSegmented, LeftSegmented, Pips, HaloMeter, CriticalBadge |
| Skeleton repair | Separate health dots; Minimal uses actual bone keys; Prismatic, GalaxyFlow, HealthFade, PulseNodes have specific behavior |
| ESP lifecycle | Master disable hides auxiliary pools; restores materials; Stop supports restart; Destroy releases retained pools and prevents restart |
| Assets | 240 unique built-in PNG images with file validation metadata; runtime preload validation is separate |
| Plugins | Registration, lifecycle, failed-enable rollback, error propagation, cleanup |
| Config | Color3 and keybind enum roundtrip; type/bounds checks; parameters applied before feature toggles |
| Rob Rush | Existing experimental integration plus movement, noclip, loot-toggle, discovery-notification and teardown repairs |

The 87 new settings more than double the previous approximately 50 exposed ESP
controls. This is **not** a claim that rendering algorithms or independently
verified gameplay features doubled.

## Pending

- Live REAL visual/input testing, including native fallback behavior.
- Rob Rush target discovery and gameplay verification.
- Asset loading evidence from the current running client.
- Additional game modules: Dropzone, Rivals, Voxel Wars, The Survival Games,
  RoSiege, Ink Game, Adopt Me.

777 remains a wishlist number, not a shipped or verified feature count.
