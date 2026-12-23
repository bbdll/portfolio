---
name: idle-offline-income-design
description: Use when designing idle, offline, passive-income or aquarium/collection income systems, return-to-game rewards, AFK caps, or offline reward calculation and anti-exploit for Roblox.
---

# Idle and offline income

Hits like Grow a Garden ("grows offline") and Anime Pixel Legends (offline rewards) use passive progress as the daily return hook [TRACKER].

## Design
- **Income per collectible** = baseRate * rarityMult * mutationMult * levelMult. Show "coins/min" per item and total.
- **Offline accrual** = min(now - lastSeen, cap) * incomePerSec * offlineEff. Typical cap 8-12 h, efficiency 50-100%. Longer caps reachable with passes/upgrades (convenience, not power).
- **Claim moment**: on join show a satisfying "Welcome back: +12,400" with a count-up and a collect button; offer an optional 2x via friend join or pass (not required).
- **Active vs idle**: active play earns ~3-5x idle so session play is rewarded.
- **Display state**: world looks different when returning (fish moved, aquarium full), reinforcing progress.

## Server-authoritative calc (never trust client time)
~~~lua
local function computeOffline(profile)
  local now = os.time()
  local last = profile.Data.LastSeen or now
  local dt = math.clamp(now - last, 0, OFFLINE_CAP_SECONDS)
  return math.floor(dt * incomePerSecond(profile.Data) * OFFLINE_EFFICIENCY)
end
~~~
- Use os.time() (UTC server) only; ignore client-provided time.
- Write LastSeen on leave and periodically (every 60-120 s) to survive crashes; clamp negative deltas to 0.
- Grant once per session behind a `profile.Data.OfflineClaimedAt` guard (idempotent).
- Cap per-day offline total to limit exploit blast radius.

## Balance
- First return (day 1) should feel ~3-5 min of active play worth, enough to buy one upgrade.
- Plot offline value vs time: diminishing after 4 h encourages 2-3 sessions/day.
- Notifications: opt-in only; use Roblox's built-in notification features, no spam.

## Pitfalls
- Offline income that scales faster than costs breaks sinks; keep income exponents lower than cost exponents.
- Giving offline reward at exactly day boundary lets alt accounts farm; tie to account age and max per day.
- Daylight saving/timezones: use UTC for daily resets, show local time in UI.
