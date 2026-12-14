# Dawnlight Beta

**A light in the darkness.** Roblox hub targeting Project REAL.

## Launch

Install the entire `Dawnlight` folder in REAL's workspace, then run:

```lua
local dawnlight = loadfile("Dawnlight/hub.luau")()
```

**Insert** shows/hides the menu. Features and overlay panels start disabled.
Enable **Visuals → Enable ESP**, then choose elements in **ESP Studio → Elements**.

The remote loader uses `main/Dawnlight/hub.luau`. It serves the repository's
published revision; local changes are not available remotely until uploaded.
The hub prefers local modules, so replace the entire folder when updating.

## Beta 0.4 rebuild

- **UI:** a standalone 5,000+ line bundle containing the MIT-licensed Linoria
  foundation and Dawnlight's rewritten controller, asset browser, and ESP Studio.
  Real GUI controls, scrolling tabs, two-column sections, resizing, search,
  persistent widget state, theme recoloring, config validation, and error reporting.
- **Renderers:** Standard = Linoria; Drop = Linoria with roomier tab spacing;
  ImGui = REAL's native recovery UI. GUI startup failure attempts native recovery.
  The old custom Drawing menus and full-screen particles are retired.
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

See [audit](docs/AUDIT.md), [UI API](docs/UI-API.md),
[ESP API](docs/ESP-API.md), [assets/plugins](docs/PLUGINS-ASSETS.md).

## Development

```powershell
py tools/build_ui.py
py tests/run.py C:\path\to\luau.exe
py tests/run_esp.py
```

`run_esp.py` requires Python's `lupa` package. Edit `src/ui/Controller.luau`,
`src/vendor/Linoria.luau`, `src/DawnlightESPControls.luau`, or
`src/DawnlightAssetBrowser.luau`, then rebuild the generated UI bundle.

Linoria attribution/license: `src/vendor/Linoria.LICENSE`. Roblox asset files
are not redistributed; the catalog contains their built-in URIs and metadata.
