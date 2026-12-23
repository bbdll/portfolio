---
name: ftue-first-60-seconds
description: Use when designing, reviewing or debugging a game's onboarding, first-time user experience, first minute, tutorial, load screen, or first-play bounce rate. Roblox-tuned: under-60-second leaves count against ranking.
---

# FTUE: the first 60 seconds

Roblox counts leaves under 60 s and 61-180 s as negative ranking signals [OFFICIAL]. Design the opening like a trailer.

## Timeline target
| Time | Goal |
|---|---|
| 0-3 s | Game visible and controllable; custom loading screen shows the hook art, not a spinner |
| 3-10 s | Player performs the core verb once, guided by a single arrow/prompt, no text wall |
| 10-20 s | First reward: visible, loud, rarity-colored (a guaranteed Rare is fine) |
| 20-40 s | Second action with the reward in use (first upgrade is affordable immediately) |
| 40-60 s | Next goal visible ("Next lake: 500 coins" progress bar) + one reason to stay (offline income preview) |
| 60-180 s | First "wow": uncommon/rare moment, a pet/creature reveal, a friend or server announcement |

## Rules
1. **No tutorial screens.** Teach by constrained first action (only the right button is enabled, glowing).
2. **First reward guaranteed**, and the first 3 rolls are rigged upward, disclosed as "starter luck" if odds are shown.
3. **Skippable everything**; never block the first session behind a popup. At most one popup on join.
4. **Fast load**: ContentProvider:PreloadAsync only for first-screen assets; stream the rest; use `ReplicatedFirst` for loading UI; teleport-free first session.
5. **Mobile first**: thumb-reachable controls, no tiny close buttons, nothing under the notch (ScreenInsets).
6. **Persistent goal HUD**: one line "what to do next" for the first 10 minutes.
7. **Save immediately** after the first reward so a quick quit still gives D1 a reason (offline income exists from minute 1).
8. **Never ask for purchase before the first reward**; show an offer only after reward 3+.

## Measure (see `roblox-algorithm-retention-analytics`)
Funnel steps: loaded -> first input -> first reward -> first upgrade -> 3 min reached -> second session. Fix the largest drop first; target >= 80% reaching first reward.

## Test script
- Fresh account, throttled network, low-end Android emulator or phone.
- Time to first input, first reward, first confusion (watch a non-gamer).
- Record the session; every pause over 3 s is a bug.
