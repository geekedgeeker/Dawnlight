# Dawnlight Beta

**A light in the darkness.** Roblox hub targeting Project REAL.

## Launch

Install `hub.luau`, `src/` and `games/` under `Dawnlight/` in REAL's workspace, then run:

```lua
local dawnlight = loadfile("Dawnlight/hub.luau")()
```

**Insert** shows/hides the menu. Features and overlay panels start disabled.
Enable **Visuals → Enable ESP**, then choose elements in **ESP Studio → Elements**.

The remote loader uses `main/Dawnlight/hub.luau`. It serves the repository's
published revision; local changes are not available remotely until uploaded.
The hub prefers local modules, so replace the entire folder when updating.

## Beta 0.6 — First Light (local build)

- **Controls:** drag the header to move the window. Slider tracks capture mouse
  or touch input; toggle rows use native buttons. Insert still hides the menu.
- **Rob Rush:** Smooth, Split axis and Instant camera responses, two marker previews,
  zoom-aware radius and sticky selection. Removed the global property hook
  implicated in the stack overflow. Restart the client before switching builds.
- **Game panels:** RIVALS duel card, Dropzone drop log, Voxel Wars survey and
  RoSiege side report. [Usage and data sources](docs/GAMES.md).
- **Visuals:** player drawing pools initialize one per refresh after ESP is enabled.

## Beta 0.5

- **Games:** [425 directory entries](docs/GAMES.md), name/ID search, 12 results per page,
  per-game profiles and a universal fallback. Rob Rush is the only dedicated module.
- **Session:** optional goal and rate tracking, stopwatch, personal best splits,
  auto-split on stat increases, frame-time percentiles, and a draggable panel.
- **Atlanta:** the default Dawnlight layout uses a scrollable bottom dock,
  gradient accents, compact status strip and adaptive columns. Halflight, Bloom
  and Fjord palettes are included. Config can share visual styles via clipboard.

- **UI:** a standalone 5,000+ line bundle containing the MIT-licensed Linoria
  foundation and Dawnlight's rewritten controller, asset browser, and ESP Studio.
  Real GUI controls, scrolling tabs, two-column sections, resizing, search,
  persistent widget state, theme recoloring, config validation, and error reporting.
- **Renderers:** Standard = Linoria sidebar; Drop = horizontal scrolling tabs;
  ImGui = REAL's native recovery UI. GUI startup failure attempts native recovery.
  The old custom Drawing menus and full-screen particles are retired.
- **Navigation:** drag the title, resize with `//`, or use the square to maximize
  and restore. Enter in the header finder cycles matching sections. Click a slider's
  number to type an exact value. Insert hides or shows the menu.
- **Rob Rush:** Aimbot has separate camera, selection, field-of-view and extras
  sections. The ring is opt-in. Camera lock pauses with the menu open.
- **ESP:** 87 additional controls expose previously inaccessible renderer settings,
  including the missing box/tracer/health/name switches. Ten health styles;
  separate skeleton/health marker pools; repaired skeleton variants; master-off
  cleanup, material restoration, and explicit destruction.
- **Assets:** 240 distinct built-in Roblox images, validated against actual client
  files. Search, pagination, preview, cancelable client loading checks, and reports.
  These are image assets, not 240 verified skyboxes, models, or emotes.
- **Core/plugins/game fixes:** typed color/keybind config serialization, bounded
  config names, failed-plugin rollback, idle movement preservation, noclip restore,
  optional notifications, independent loot rendering switch, and unload support.

## Verification status

**Live REAL/Roblox appearance and Rob Rush gameplay remain unverified.**
No client execution bridge was available during this rewrite.

Checked with the official Luau compiler and targeted controller/ESP mock
regressions. Controller tests use strict input-service members and exercise
callbacks, failures, config types, Insert, search, and cleanup. ESP tests assert
actual mock drawing state; they are not screenshots or gameplay tests.

Asset PNG signatures, chunk CRCs, dimensions, and unique SHA-256 hashes were
checked on disk. Use **Assets → Validate entire catalog** for the current client's
`ContentProvider` results. Files can vary between Roblox versions.

See [source study and market research](docs/RESEARCH.md), [audit](docs/AUDIT.md), [UI API](docs/UI-API.md),
[ESP API](docs/ESP-API.md), [assets/plugins](docs/PLUGINS-ASSETS.md).

## Development

```powershell
py tools/build_ui.py
py tests/run.py C:\path\to\luau.exe
py tests/run_esp.py
py tests/run_interactions.py
py tests/source_lens.py
```

Both scene runners require Python's `lupa` package. Edit `src/ui/Pointer.luau`, `src/ui/Controller.luau`,
`src/vendor/Linoria.luau`, `src/DawnlightESPControls.luau`, or
`src/DawnlightAssetBrowser.luau`, then rebuild the generated UI bundle.

Linoria attribution/license: `src/vendor/Linoria.LICENSE`. Roblox asset files
are not redistributed; the catalog contains their built-in URIs and metadata.
