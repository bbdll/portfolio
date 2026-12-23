# Back-audit (Creator Store policy v2) — 15 Dec 2026

No third-party Creator Store model is in the repo. The connected Studio instance had no place open, so the live place was not inspected and nothing in it was changed or deleted. `docs/asset-registry.csv` stays header-only: no store file has been imported, so there is no intake row.

## Repo files (`.rbxm`, `.rbxmx`, `.rbxl`, `.rbxlx`)

Packages and ServerPackages are Wally code, not these files. They are listed separately below.

| Path | What it is | Store intake |
|---|---|---|
| `tests/fixtures/assets/*.rbxm`, `*.rbxmx`, `place.rbxl`, `place.rbxlx` | Synthetic fixtures written by `tests/tools/ScanAsset.luau` and `tests/tools/RebuildAsset.luau`. Several include scripts, numeric `require`, bad welds, and a PackageLink on purpose. | Not a Creator Store download. Do not import into the place. |
| `build/main.rbxl` | Gitignored Rojo build of `places/main`. | First-party game code, not a store model. |
| `build/match.rbxl`, `build/lobby.rbxl`, `build/AnimeDefense.rbxl` | Gitignored older Rojo builds. | First-party game code, not a store model. |
| `quarantine/` | Empty. | No quarantined download. |

`docs/asset-candidates.md` lists the stud ColorMap `10509831729` and NormalMap `10509831753` and says not to download them until a task needs them. They are not files in the repo. `docs/art-ux-guide.md` names the Silkscreen font `12187371840` and says to check its licence before use. That font is not downloaded either.

A class count of each build place (Lune deserialize, no Studio edit) found only scripts. No Part, MeshPart, Decal, Texture, Sound, ParticleEmitter, SpecialMesh, SurfaceAppearance, or PackageLink.

| File | Script | LocalScript | ModuleScript |
|---|---|---|---|
| `build/main.rbxl` | 1 | 1 | 155 |
| `build/match.rbxl` | 1 | 1 | 115 |
| `build/lobby.rbxl` | 1 | 1 | 115 |
| `build/AnimeDefense.rbxl` | 1 | 1 | 106 |

Rebuild and blacklist scan were not saved as intake reports for these files. The fixtures are test malware, and a blacklist scan of a Rojo place flags our own `require` and service names. That is not a Creator Store verdict. No `docs/asset-scans/<id>.txt` report was written.

## Wally code dependencies

Not model assets. Not whitelist-rebuilt.

| Package | Version | Realm |
|---|---|---|
| elittob/fusion | 0.3.0 | shared (`Packages/`) |
| sleitnick/signal | 2.0.3 | shared (`Packages/`) |
| sleitnick/trove | 1.8.0 | shared (`Packages/`) |
| lm-loleris/profilestore | 1.0.3 | server (`ServerPackages/`) |

## Studio place

`list_roblox_studios` returned one instance: mode Unavailable, state "Place is not open". A second check after the tooling landed was the same. `get_studio_state` returned "Place is not open". No `execute_luau`, tree search, or script read was run. The place was not modified.

Because there is no open place, this audit could not list:

- Scripts, LocalScripts, or ModuleScripts outside the Rojo tree
- PackageLinks
- MeshParts, Decals, Textures, or Sounds with asset ids
- Models inserted from the toolbox

When the place is open, Rojo-owned roots from `places/main/default.project.json` are `ReplicatedStorage.Shared`, `ReplicatedStorage.Packages`, `ServerScriptService.Server`, `ServerScriptService.ServerPackages`, `ServerScriptService.Bootstrap`, and `StarterPlayer.StarterPlayerScripts.Client` (including `UI` and `Controllers`). Anything outside those roots needs a look. This pass did not do that look.

## Recommended removals

Nothing in the repo should be deleted for this policy. No store model is present, and the test fixtures have to stay so the scanner tests keep failing on purpose.

Nothing in the Studio place should be deleted from this audit. The place was not open, and this pass was read-only.

Before the stud maps or Silkscreen are used: licence and IP check, then a registry row. Do not insert the "HD Stud Materials (+Weld)" pack as a model. The candidates note already keeps those two image ids undownloaded. Silkscreen is the same: not in the game until the licence is checked.

Re-run the place half of this audit when Skip and Summon is open in Studio.
