---
name: roblox-testing-playtest
description: Use when adding automated tests (Jest-Lua, TestEZ, Lune scripts), unit-testing economy/gacha/data logic, writing playtest checklists, or running QA before a Roblox update. Includes patterns for testing Luau without Studio and a manual playtest matrix.
---

# Testing and playtesting

## What to automate (pure logic first)
Economy formulas, gacha tables and pity, cost curves, migrations, offline income, validators, rate limiters, cooldown logic. Keep these in `common/` modules with no Roblox services so they run under **Lune** or Jest-Lua headless.

## Tools
- **Lune** (in rokit): `lune run tests/run.luau`; simple custom runner is fine.
- **Jest-Lua** (Roblox's TestEZ successor; Wally package `jsdotlua/jest`) for in-Studio or Lune-via-roblox-rbxl runs; **TestEZ** for legacy.
- `selene` and `stylua --check` and `luau-lsp analyze` (strict) in CI.

## Lune test runner sketch
~~~lua
--!strict
local pass, fail = 0, 0
local function test(name: string, fn: () -> ())
  local ok, err = pcall(fn)
  if ok then pass += 1 else fail += 1; print("FAIL " .. name .. ": " .. tostring(err)) end
end
local function eq(a: any, b: any) assert(a == b, ("expected %s got %s"):format(tostring(b), tostring(a))) end

local Gacha = require("../common/Gacha")
test("rates sum to 100", function() eq(Gacha.totalWeight(), 100) end)
test("hard pity triggers at N", function() eq(Gacha.rollWithPity(149, Random.new(1)).rarity, "Mythic") end)
if fail > 0 then error(("%d tests failed"):format(fail)) end
print(("%d passed"):format(pass))
~~~
Seed Random for determinism; simulate 1e5 rolls for distribution tolerance (+-5% of expected frequency).

## Property tests
Currency never negative; inventory count equals sum of grants; offline income monotonic in time and capped; migrate(v1) idempotent when applied twice.

## Manual playtest matrix (before every Saturday update)
| Area | Check |
|---|---|
| FTUE | fresh account, first reward < 20 s, no popups |
| Save | play, leave, rejoin: currency/inventory/pity intact; rejoin 5x quickly |
| Purchases | each product in Studio (test mode); receipt grants once; restricted-region paid random hidden |
| Multi-user | 2-4 clients: visit, gift, announcements |
| Devices | iPhone SE, mid Android, iPad, PC; 30 min each no crash |
| Network | throttled 3G, packet loss: UI recovers |
| Exploits | spam remotes with a test script; invalid args; no server errors |
| Update | version label, changelog, codes working |
| Rollback | previous place version saved for fast revert |

## Bug triage
P0 (data loss, crash, purchase fail) block release; P1 (progression blocker) fix in 24 h; P2 later. Keep a `docs/known-issues.md`.

## Studio tools
Test -> Clients and Servers (2-8), Device emulator, `print` warnings treated as bugs, Output filtering by error. Use `ScriptContext.Error` to log client errors via analytics custom events (sampled).
