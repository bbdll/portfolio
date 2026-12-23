---
name: roblox-datastore-profilestore-safety
description: Use when writing or reviewing Roblox player data code: DataStoreService, ProfileStore/ProfileService, session locking, schema versions, migrations, ProcessReceipt, autosave, shutdown saves, and data-loss prevention. Includes patterns and a failure-mode checklist.
---

# DataStore and ProfileStore safety

Data loss kills retention and reputation. Prefer **ProfileStore** (MadStudio, successor to ProfileService) for player profiles.

## ProfileStore pattern
~~~lua
--!strict
local ProfileStore = require(ServerPackages.ProfileStore)
local TEMPLATE = { Version = 1, Coins = 0, Gems = 0, Inventory = {}, Pity = { mythic = 0 }, LastSeen = 0, Purchases = {} }
local store = ProfileStore.New("PlayerData_v1", TEMPLATE)
local profiles: { [Player]: any } = {}

Players.PlayerAdded:Connect(function(player)
  local profile = store:StartSessionAsync("Player_" .. player.UserId, {
    Cancel = function() return player.Parent ~= Players end,
  })
  if not profile then player:Kick("Data failed to load. Please rejoin."); return end
  profile:AddUserId(player.UserId)   -- GDPR
  profile:Reconcile()                -- fill new template keys
  profile.OnSessionEnd:Connect(function() profiles[player] = nil; player:Kick("Data session ended") end)
  if player.Parent == Players then profiles[player] = profile else profile:EndSession() end
end)
Players.PlayerRemoving:Connect(function(player)
  local p = profiles[player]; if p then p:EndSession() end
end)
~~~
(Check the installed version's API: method names differ between ProfileStore releases; read the docs in `ServerPackages` first.)

## Rules
1. **Session lock** is mandatory: one server owns a key. Never write profile data to a second store "just in case".
2. **Never mutate data after `EndSession`.** Drop references.
3. **Schema**: keep `Version`; migrations as pure functions `v1->v2` run after load; add keys with defaults via Reconcile; never rename keys without migration; do not remove old fields for 30 days.
4. **Bound sizes**: DataStore value limit 4 MB (aim < 100 KB). Cap histories (purchase IDs last 200-500, logs, chat). Use compact structures (numbers not strings).
5. **No Instances, Vector3, CFrame, mixed arrays/dicts, NaN, huge numbers** in saves. Convert to primitives; avoid sparse arrays.
6. **Budgets**: limits scale with players (about 60 + 10 x players requests/min per type). No polling other players' profiles; use `MessageAsync` / MemoryStore for cross-server.
7. **Autosave**: ProfileStore saves periodically; also force save after high-value events (purchase, mythic roll).
8. **BindToClose**: ensure no custom logic mutates data after final saves; ProfileStore handles shutdown, still wait for players.
9. **Studio**: use a different store name or the store's mock/`.Mock` session API in Studio (verify in the installed docs); disable "Enable Studio Access to API Services" for prod keys. Test with Studio mock and a published test place.
10. **Version stores**: use `PlayerData_v1`, new name for breaking resets; never reuse names across games.

## ProcessReceipt
- Idempotent: check `profile.Data.Purchases[receipt.PurchaseId]` first; grant; record ID; return `Enum.ProductPurchaseDecision.PurchaseGranted` only after the profile contains the record (it saves on next autosave/session end; force a save for high-value).
- If profile not loaded: return `NotProcessedYet`.
- Only one ProcessReceipt callback per game; route by ProductId.

## Failure-mode checklist
Player joins twice fast (alt tab) / data load fails / DataStore outage (offer limited guest mode without saving, tell player) / server crash (lost since last autosave - acceptable window?) / schema upgrade mid-session / duplicated items via trade / negative currency / overflow >2^53.

## Test
Write unit tests for migrations and for the data service with a fake store (see `roblox-testing-playtest`). Run a scripted rejoin loop 50 times in a test place before launch.
