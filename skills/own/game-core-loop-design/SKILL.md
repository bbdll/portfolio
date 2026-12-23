---
name: game-core-loop-design
description: Use when designing or critiquing a game's core loop, meta loop, hook, or 'one-sentence pitch', especially for Roblox hit games (idle, collector, simulator, co-op). Provides the loop-stack model, a 10-second-understandable test, and twist-on-a-familiar-loop method.
---

# Core loop design

## Loop stack
| Layer | Duration | Question |
|---|---|---|
| Action loop | 3-15 s | Is the verb fun with zero rewards? (skip, throw, tap, place) |
| Reward loop | 30-120 s | What drops, and is the result visible and juicy? |
| Session loop | 5-30 min | What do I spend rewards on, and what is the next visible goal? |
| Daily loop | per day | What is waiting when I return (offline income, streak, rotating shop)? |
| Weekly loop | per week | What new content or event arrives (Saturday update)? |
| Social loop | always | Who sees what I did? (announcements, visits, gifts, trades) |

## Method: familiar loop + ONE twist
1. Pick a proven loop (collect-and-idle, roll-and-collect, co-op journey).
2. Name the twist in one sentence ("the throw is a skill action that multiplies luck").
3. Prove 10-second comprehension: someone sees a 10 s clip with no tutorial and can say what to do.
4. Prove clippable: the best 5 seconds must be funny/impressive on mute.
5. Prove retention: something grows while you are away.

## Checklist
- Verb works with placeholder art (greybox test).
- Skill AND luck: skill gives control, luck gives surprise; pure luck is boring, pure skill has no rare moments.
- Every reward is a **visible number going up** or **a collectible appearing**.
- Rarity visible and shareable (colors, announcement for top tiers).
- Sinks exist for every faucet (upgrades, rebirth, cosmetics, time-gated unlocks).
- Single currency for beginners; add currencies only when each has a distinct role and UI home.
- Co-op or social must be optional but visibly rewarded.
- Offline/idle yields capped (e.g. 8-12 h) so returning feels good, not mandatory.

## Anti-patterns
- Three currencies in the first 5 minutes.
- Loop requires reading text.
- Reward earned only by waiting (no input) in the first session.
- A twist that breaks the core verb on mobile (controls!). Test on a phone first.

## Worked example (Skip & Summon)
Action: aim and release a stone; each bounce adds a luck multiplier. Reward: creature roll on landing with rarity and mutation. Session: spend coins on better stones/farther lakes. Daily: aquarium income collected on return. Social: others' aquariums, server-wide rare announcements.
