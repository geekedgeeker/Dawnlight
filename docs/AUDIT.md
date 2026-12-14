# Beta 0.5 audit and evidence

## Concrete failures repaired

| Finding | Change |
|---|---|
| UI read nonexistent `UserInputService.TextEntered`/wheel events | Replaced custom Drawing input with real GUI widgets and documented input signals |
| Drawing creation returned inert objects on failure | Removed this behavior from the UI; startup errors are retained and native recovery attempted |
| Essential ESP element enable switches absent | Added box/tracer/health/name switches and 83 further studio controls |
| Colors tested with `type(...) == "Color3"` | Controller/Core use `typeof`; configs serialize colors and keybind enums explicitly |
| Disabled movement constantly forced WalkSpeed=16, JumpPower=50 | Capture only when enabled; restore captured values on disable |
| Noclip restored all body parts to collidable | Record and restore individual collision flags |
| Health rings reused skeleton markers | Dedicated health pool, independently hidden and destroyed |
| Minimal skeleton hid nonexistent bone keys | Correct terminal line keys |
| Several skeleton styles aliased ordinary lines | Specific gradient, health-fade, flowing color and node-pulse behavior |
| ESP master off left objects/pins/footsteps visible | Explicit auxiliary hiding and material restoration |
| Drawing cleanup mistook any table with Text for an arrow | Recursive pool cleanup releases health outlines/fills as well |
| Health segments could have negative dimensions | Clamp tiny fill rectangles |
| Ghost health drain depended on assumed refresh rate | Use elapsed time |
| Failed plugin enable still appeared enabled | Roll back activation, report error |
| Animator searched under character instead of Humanoid | Correct lookup; temporary Animation destroyed |
| Asset IDs were zero placeholders | Replace seeds with a 240-entry validated client-image catalog |
| Linoria globals and unowned service listeners | Scoped registries, tracked listeners, native cursor, controller-owned Insert |
| Linoria hard-coded scrolling height | Relative columns, scrollable sidebar or horizontal tabs, reflowing wrapped labels |
| User reported broken drag, resize, sliders and toggles | Shared capture router, actual track widths, numeric fallback, full-width toggle regions |
| Player pools built at idle and hidden every disabled frame | Allocate on enabled refresh, hide once on transition |
| Bag and loot traversals tied to render FPS | Schedule in the background loop at most five times per second |
| Local build error could be reported as ready | Hub checks UI build result; optional module startup failures are reported |

## Verification

- Official Luau 0.750 compiler, Windows release SHA-256
  `9b89613725cf6c665020f0bdb3feee5c9dbc7884aec78db92a38b7bc3419dba4`.
- `tests/run.py`: 46 assertions plus 87 setting-binding checks in Luau. Covers
  typed controls, callbacks/rollback, config roundtrips, startup recovery,
  Insert/focus, search, disposal, catalog registration, asset success/failure,
  cancellation, style serialization and plugin rollback.
- `tests/run_esp.py`: mock drawings must actually become visible; independent
  health/skeleton geometry, new health styles, master-off hiding, material
  restoration, and every created drawing removed by Destroy.
- `tests/run_interactions.py`: runs selected production Linoria handlers with
  mocked GUI geometry, the pointer router, controller and Rob Rush module.
  Checks drag offsets, resize, focus release, slider bounds and numeric edits,
  hidden controls, hold/release, always mode and menu suppression of the ring.
  Also checks all generated place IDs, universe routing, fallback, page size,
  live stat selection, goal crossing, splits and restoring shadows. Does not
  simulate Roblox layout or verify game targeting.
- `tests/source_lens.py`: checks Lua string escapes, byte literals, joining,
  comments and invalid values in a synthetic file.
- `docs/asset-validation.json`: per-file metadata, PNG CRC/signature/dimensions,
  unique SHA-256. No fabricated Roblox asset IDs.

## Explicit gaps

No live REAL execution, screenshots, or Rob Rush gameplay run was performed.
The ESP fixture uses simplified camera/instance behavior and does not exercise
real scheduling, network ownership, or game/server rules.

The user's screenshot shows the prior GUI in REAL. The latest changes have no
live screenshot or measured frame-time comparison. Native recovery is attempted
if GUI creation fails.

Rob Rush's loot discovery is keyword-based. Camera targeting, vehicle movement,
teleports and automation are not verified against current game logic.
Beta 0.6 removes the global Mouse.Hit hook implicated in the overflow.
The reference inventory was searched across 489 files. Design references:
Cuhl (Sticky Strength, line 2201), Harion (x/y smooth, 7883/7891),
BloxStrike (smooth pitch/dynamic FOV, 7317/7404), Astral (horizontal/vertical
prediction, 4483/4492). These are source observations, not live test results.

240 catalog images exist and validate in the inspected Roblox install. Their
availability in another client version must be checked with ContentProvider.
The browser exposes this check and exports actual runtime statuses.

The old “all features pass”, “live”, and universal variant-parity statements
were broader than the evidence and are superseded by this document.
