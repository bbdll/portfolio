---
name: skip-and-summon-game-design
description: Use when working on the Skip and Summon Roblox concept: stone-skipping throws that multiply luck, creature rolls with rarity and mutations, aquarium idle income, social aquarium visits, server announcements and monetization plan. Concept-specific design reference and open questions.
---

# Skip & Summon: design reference

Status: chosen concept (Dec 14 2026). Working title only - run `game-name-trademark-check` before finalising. Project docs (`docs/DIRECTION.md`) override this file.

## Pitch
Skip a stone across a lake; every bounce multiplies your luck; the landing rolls a sea creature with rarity and mutations; creatures live in your aquarium and earn passive and offline income that buys better stones and farther lakes. Friends visit aquariums and vote; rare catches announce server-wide.

## Loops
- **Action (5-10 s)**: hold to charge, release at angle, rhythm/timing taps add bounces (skill), bounce count -> luck multiplier.
- **Reward**: landing roll; creature + mutation; sound/VFX scaled by rarity.
- **Session**: coins -> stones (power, bounce potential), lakes (rarer pools), aquarium upgrades (slots, income multipliers).
- **Daily**: offline income claim, streak, rotating shop, free luck hour.
- **Weekly (Saturday)**: new lake/creature family/mutation, event.
- **Social**: aquarium visits + likes (votes) per aquarium, gifts, announcements, co-op luck bonus.

## Systems to specify (fill in docs/)
| System | Notes |
|---|---|
| Throw | server validates input bounds; compute bounces from skill timing + stone stats + RNG; cap bounces (e.g. 12) |
| Luck | luck = base * (1 + k*bounces) * potions; luck shifts weights, never pity |
| Rarity | Common 62 / Rare 27 / Epic 9.95 / Legendary 1 / Mythic 0.05 (starting point, simulate) |
| Mutations | independent roll after species: Golden, Rainbow, Glitch, Giant, Shadow; multiply income; show odds |
| Pity | soft/hard pity per rarity, visible counter; carries across lakes |
| Aquarium | slots, tank themes, income per creature = base * rarity * mutation * level; offline cap 8-12 h |
| Shop | stones, lakes, slots; Robux: speed/auto-throw, VIP, 2x coins, starter pack, luck potion (disclosed) |
| Social | visit, vote, gift, announcements |

## Clip moments
Long skip chains in slow-mo, near-miss final bounce, Mythic reveal with beams, server announcement banner, aquarium full of rainbow creatures.

## Risks
Late to the "For Animals" wave; clones of luck-based idle. Mitigations: swappable core action; strong aquarium/social layer; Experience Beta first; stop if D1 < 12% or session < 8 min after two rounds.

## Art/audio
Creatures: original, readable 32x32 style or 3D low-poly with strong silhouettes; palette by rarity; per-bounce rising plink; calm lake ambience.

## Tech notes
Throw resolution server-side; aquarium state in ProfileStore; creatures stored as ids + mutation flags; leaderboard via ordered DataStore or MemoryStore; announcements via MessagingService with rate limits.
