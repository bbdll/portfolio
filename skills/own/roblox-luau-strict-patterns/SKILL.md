---
name: roblox-luau-strict-patterns
description: Use when writing new Luau modules for a Roblox game: strict typing, module layout, service/controller patterns, signals, cleanup (Trove/Maid), task library, config modules, and common Luau gotchas (200-locals limit, chained assignment, table.freeze). Complements roblox-luau-rojo.
---

# Luau strict patterns

## Module header
~~~lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
export type Creature = { id: string, rarity: Rarity, mutation: string?, level: number }
export type Rarity = "Common" | "Rare" | "Epic" | "Legendary" | "Mythic"
local Module = {}
return Module
~~~
- `--!strict` everywhere; avoid `any`; use `unknown` + narrowing for remote input; type exported data shapes in a shared `Types` module.
- Get services once at top with `game:GetService`. No `script.Parent.Parent.Parent` chains; use Rojo layout and a require-by-alias path.

## Service pattern (server)
Small modules exposing functions with explicit state tables; `Init()` then `Start()` order controlled by a bootstrap script; no global state via `_G`/`shared`.

## Cleanup
Use **Trove** (sleitnick) or Maid for connections/instances; one trove per player and per UI screen; `trove:Destroy()` on PlayerRemoving. Signals via `sleitnick/signal` (not BindableEvents) for internal events.

## Task library
`task.spawn`, `task.defer`, `task.delay`, `task.wait` instead of `spawn/wait/delay`. Long loops: `while true do ... task.wait(dt) end` in a tracked thread; cancel with `task.cancel`.

## Data modules
Config tables `table.freeze`d; ids as string constants; avoid sparse arrays; avoid mixed tables; use dictionaries keyed by id. Pure functions for math (testable).

## Gotchas
- **200 locals per function** limit: group into tables or sub-functions in big UI scripts.
- **Chained assignment** like `a = b.Parent = c` is a parse error; separate statements.
- `#` on tables with holes is unreliable; keep arrays dense.
- `Vector3`/`CFrame` are not serializable to DataStores.
- `pcall` returns `ok, result`; `xpcall` with `debug.traceback` for logging.
- String formatting: `("%d"):format(n)` requires integer; `math.floor` first.
- Number display: format big numbers (1.2K, 3.4M, 5.6B) with a shared `NumberFormat` module; avoid float drift using integers for currency (and doubles up to 2^53).
- `os.clock()` for durations; `os.time()` for persisted timestamps.
- Never store `Player` instances in persisted tables; use UserId.

## Linting/format
`selene.toml` (roblox std), `stylua.toml`, `luau-lsp` with sourcemap; CI: `stylua --check`, `selene src`, `luau-lsp analyze --sourcemap sourcemap.json`.

## Rojo
`rojo sourcemap default.project.json -o sourcemap.json`; `rojo serve`; mirror Wally packages via `Packages` / `ServerPackages`; keep `$ignoreUnknownInstances` true only where designed.

## Anti-patterns
God module, circular requires, `FindFirstChild` spam, per-entity loops, magic numbers, comments describing what instead of why.
