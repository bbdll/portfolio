---
name: roblox-code-review-checklist
description: Use when reviewing Roblox/Luau code or pull requests, or before merging gameplay, economy, data, monetization or UI changes. Produces a prioritised findings list against authority, anti-exploit, data, networking, performance and code-quality checks.
---

# Roblox code review checklist

Review in this order; report findings as **P0 (blocks), P1 (fix before release), P2 (nice)** with file:line and a concrete fix.

## Authority and gameplay (P0)
- [ ] Server decides all outcomes (rolls, damage, currency, drops, cooldowns). Client only sends intent.
- [ ] No client-supplied price, rarity, amount, or result.
- [ ] Every state change re-validated at the time of action (ownership, funds, cooldown, in-match).
- [ ] Randomness server-side; roll logs emitted.

## Remotes and anti-exploit (P0)
- [ ] Every handler type-checks args (NaN/inf, ranges, enums, string length), rate-limits, validates state.
- [ ] Remotes defined in one schema (Zap/Blink/ByteNet) or one module; no ad-hoc `Instance.new("RemoteEvent")`.
- [ ] No `InvokeClient` on server; no yielding on client input.
- [ ] No secrets or admin lists in replicated containers; no `loadstring`.

## Data (P0)
- [ ] ProfileStore session locking used; no writes after `EndSession`; Kick on load failure.
- [ ] Schema version + migration; template reconciled; no Instances/Vector3 in saves.
- [ ] Profile size bounded (histories capped).
- [ ] `ProcessReceipt` idempotent via PurchaseId; returns correct decisions.
- [ ] Studio uses a mock or test store.

## Monetization and policy (P0/P1)
- [ ] Odds shown for any paid random item; effective luck shown; region restriction handled.
- [ ] No rewards for likes/favourites; no external payment links.
- [ ] Prices/products match design doc; no pay-only power.
- [ ] Gifts and private servers work with idempotent grants.

## Odds, reveal and collection checks (vault, 2026-12-16)
- [ ] Roll and odds UI use one flattened outcome table (same tiers, luck function, caps); unreachable outcomes never returned by the floating-point tail fallback.
- [ ] Luck stacking and caps computed by one function shared by the server roll and the displayed odds.
- [ ] Pity counters persisted per player; unique once-per-user outcomes removed before flattening and odds renormalised.
- [ ] Collected creatures stored by string uid in a dictionary (not array position); no sparse numeric keys in saved data.
- [ ] Cosmetic followers rendered client-side (anchored, no server physics); server keeps authority over ownership/equip.
- [ ] Hidden variant parts (e.g. true-form/jaw parts shipped visible in imported models) hidden or shown deliberately on clone, client-side.

## Performance and networking (P1)
- [ ] No per-entity `Heartbeat` connections; central loop with budget.
- [ ] No `wait()`, `spawn()`, `delay()` (use `task.*`).
- [ ] State batched/delta; payloads small; unreliable remotes for cosmetics.
- [ ] Pools for sprites/particles/damage numbers; caps and culling.
- [ ] No `GetDescendants`/FindFirstChild in hot paths; connections cleaned (Trove/Maid).

## Code quality (P1/P2)
- [ ] `--!strict` at top of every module; no `any` without comment; exported types.
- [ ] `selene`, `stylua --check`, `luau-lsp analyze` pass.
- [ ] Modules small; shared logic in `common/`; no cyclic requires.
- [ ] Tests for economy/gacha/data logic; deterministic seeds.
- [ ] Config/numbers in data modules, not magic numbers.
- [ ] Names consistent with project naming check (see `game-name-trademark-check`).

## UX (P1)
- [ ] Mobile layouts verified; safe insets; 44 px targets; one popup max on join.
- [ ] Loading and error states; accessibility toggles.

## Output format
~~~
Summary verdict: APPROVE / CHANGES REQUESTED
P0: ...  P1: ...  P2: ...
Evidence: file:line, quoted code
Tests suggested: ...
~~~
Don't rewrite whole files; propose minimal diffs.
