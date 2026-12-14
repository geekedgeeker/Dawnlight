# Games and source inventory

## Routing

The loader uses `game.GameId` (universe) and `game.PlaceId` (place). The
Rob Rush module loads only for place `134478737307892` or universe `10778875696`.
Other places receive shared tools. `ctx.Place`, `ctx.Directory`, and `ctx.Session`
expose the selected record, lookup service and current measurements.

`games/Directory.luau` contains 47 hand-curated records, including Dropzone,
RIVALS, Voxel Wars, The Survival Game, RoSiege, Ink Game and Adopt Me. IDs were
checked against Roblox's public universe, game metadata or search endpoints.
Subplaces in these universes use the root profile. The local game pack adds
378 place records from filenames. These IDs are reference metadata; some were
originally matched by name. They have not all been independently verified.

**425 entries is a directory count.** Rob Rush is the only dedicated gameplay
integration. Directory browsing never launches a third-party script. Unknown
places get the same shared tools and an isolated profile under their actual ID.
The [25ms directory](https://you.whimper.xyz/explorer/) includes libraries,
aliases, non-game files and ambiguous names. Only identified games were mapped.

## Using the Games tab

- Filter by a partial title, words in any order, or place ID. The directory
  displays up to 12 options per page. Copying a link does not change the active
  profile. The selection and filter are not saved in configs.
- Save/load a game profile explicitly. Full profiles include feature settings.
  **Config → Copy visual style** shares only appearance parameters as JSON.
- Enable tracking to sample numeric `leaderstats` once per second. Auto prefers
  matching stat hints, then the first available name alphabetically. Hints are
  suggestions, not assertions about the game's data. Select a stat manually
  when several apply. Non-numeric or private stats cannot be measured.
- Rate and goal ETA use net change since baseline. Switching stat resets the
  baseline. A goal alert fires once per baseline or goal change. Auto-split
  records at most one split per sample, with a 1,000-split session limit.
- Frame summaries use up to 1,024 Heartbeat intervals per one-second window.
  They measure client frame intervals, not Dawnlight's exclusive CPU time.
  Global shadows revert on disable or hub unload.

## Source Lens

`py -3.13 tools/source_lens.py ref` reads extracted `.lua`, `.luau`, and `.txt`
files up to 16 MB each and writes `analysis-output/inventory.json`. The report
contains hashes, distinct label frequencies, selected UI call counts and possible
stat names. It handles short and long strings, escapes, constant concatenation
and literal `string.char` byte lists. Computed expressions, VM bytecode,
encrypted payloads and arbitrary control flow are outside this reader's scope.

`py -3.13 tools/source_lens.py --catalog "<path to the extracted games folder>"`
regenerates `games/PlaceCatalog.luau` and `analysis-output/catalog.json`. The
385 scripts contain 380 ID-bearing filenames, including two duplicate pairs.
The remaining five names (Anime Overseer, Bee ReMasters, donation, fisheggs,
helomybrotha) lack place IDs. Stat hints were found for 341 distinct places.
Only title, numeric ID and allowlisted stat words enter the generated catalog.
No reference executables, archive contents, remote loaders or deobfuscator
dependencies are required at runtime.
