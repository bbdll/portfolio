# Skip and Summon

Single-place Roblox game: stone skipping on a lake, then a creature catch for the aquarium. Shared code lives in `common/`, the place project is `places/main`, and networking is Zap.

## Layout

- `common/shared` — `Types.luau`, `Config/` (creatures, lakes, economy tables), `Util/`, generated `Net/`
- `common/server` — `Services/` (DataService, EconomyService, ReceiptService), `Util/`, server-only `Config/` (codes, anti-cheat)
- `common/client` — `UI/UIKit.luau` and `Controllers/`
- `places/main` — one place, serve port **34872**, `Workspace.StreamingEnabled = true`
- `net/net.zap` — remote schema (GDD §14.3)
- `tests/` — Lune runner plus `data/`, `econ/`, and `sim/`

**ProfileStore** store `SkipSummon_PlayerData`, key `Player_<UserId>`, template version 1. Wally package `lm-loleris/profilestore` → `ServerScriptService.ServerPackages.profilestore`.

## Toolchain (Rokit)

```bash
rokit install
wally install
sh scripts/gen-net.sh
```

Format / lint / build / test:

```bash
stylua common places tests
selene common places tests
rojo build places/main -o build/main.rbxl
lune run tests/run
```

Serve the place:

```bash
rojo serve places/main
```

Luau LSP: `rojo sourcemap places/main/default.project.json -o sourcemap.json`.

Codes live in `common/server/Config` so unreleased codes are not replicated.
