---
name: roblox-debugging-errors
description: Use when diagnosing Roblox/Luau errors and warnings: 'attempt to index nil', 'is not a valid member', 'Infinite yield possible', DataStore request failures, HTTP 429, remote errors, Rojo sync issues, luau-lsp type errors, and Studio output messages. Gives a decision tree and common fixes.
---

# Debugging Roblox errors

## Method
1. Read the **first** error in Output, not the last. Note script, line, and traceback.
2. Reproduce minimally (Studio Play Solo vs Clients and Servers); is it server or client?
3. Print values with labels (`print(("x=%s"):format(tostring(x)))`), or use the Studio debugger breakpoints and watch.
4. Fix the cause (ordering/nil/ownership), not the symptom (`pcall` everywhere).

## Common errors
| Message | Usual cause | Fix |
|---|---|---|
| `attempt to index nil with 'X'` | object not loaded yet, wrong path, player left | `WaitForChild` with timeout, nil-check, guard on `player.Parent` |
| `X is not a valid member of Y` | typo, replication timing, Rojo rename | `WaitForChild` client-side; verify tree |
| `Infinite yield possible on 'X:WaitForChild("Y")'` | child never created (mapped wrong in Rojo) | check project.json paths; add timeout |
| `attempt to call a nil value` | module returned nothing / wrong method name | ensure `return Module`; check require cycle |
| `Requested module was required recursively` | circular require | split shared types; lazy require inside function |
| `Argument N missing or nil` | API call with nil | validate before call |
| `Players.X.PlayerScripts.Y: attempt to ...` | client script ordering | use `ReplicatedFirst`/WaitForChild |
| `DataStore request was added to queue` / `429` | exceeding budget | batch; `DataStoreService:GetRequestBudgetForRequestType`; backoff; use ProfileStore |
| `Cannot store ... in data store` / serialization errors | non-serialisable data (mixed table, sparse array, Instance) | convert to primitives |
| `Remote event invocation queue exhausted` | remote spam | batch/limit |
| `HttpService is not allowed to access ROBLOX resources` | calling roblox.com from game | use proxy/Open Cloud |
| `Failed to load sound/image rbxassetid` | moderation, wrong id, not owned/shared | check asset permissions |
| `ServerScriptService.X: Script timeout: exhausted allowed execution time` | tight loop without yield | add `task.wait()` or chunk |
| Luau-lsp `TypeError: Type X could not be converted into Y` | wrong annotation / strict mode | add proper type; avoid `any` |
| Rojo: `file ... not found / ignored` | mismatched `default.project.json` | `rojo build -o /tmp/x.rbxl` and open to inspect; `rojo sourcemap` |

## Server vs client
Server logs in Developer Console -> Server Log (F9); client in Client log. Use `RunService:IsServer()` prefixes in print.

## Output hygiene
Wrap risky external calls (DataStore, HttpService, Marketplace) in `pcall` with retry/backoff and logging; do not swallow errors silently.

## Rojo/tooling
Run `rojo serve` and `rojo sourcemap default.project.json -o sourcemap.json` for luau-lsp; if Studio shows stale code, reconnect plugin; if Wally packages missing run `wally install` and `rojo sourcemap` for packages; `selene .` for lint; `stylua --check .`.

## When stuck
Binary search: disable half the systems; compare with a clean place; check Studio version/FFlags; search DevForum exact message; read the Creator Hub release notes.
