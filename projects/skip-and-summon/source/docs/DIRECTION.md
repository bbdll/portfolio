# Creative Direction — Skip and Summon (chef decisions, final, 14 Dec 2026)

Name: **Skip and Summon** (checked 14 Dec 2026: no Roblox experience with this exact name; NOTE the stone-skip niche already has small games: "+1 Stone Skipping" (~414 CCU), "Skip Rocks For Eggs" (~225), "Skip a Lucky Rock", "Skip Stones for Animals" (~14), "Skip Stones to Summon Creatures" (0), "Skip a Stone!", "Skip Cast!". We must out-execute them on juice, depth, social and live-ops; GDD must include a competitor table and how we beat each.)

Core: skip a stone across a lake. Timing/angle skill + each bounce multiplies luck for rolling a sea creature at the end. Creatures have rarities and random mutations. Caught creatures go into your aquarium, which earns passive and offline income. Income buys better stones, launchers (sling/rod-style throwers), luck boosts and unlocks farther, rarer lakes. Design the core action to be swappable (Throw → Bounce chain → Roll → Reward pipeline as data-driven modules so "skip" could become cast/kick/launch).

Social & viral: visit other players' aquariums and vote on them (aquarium likes, NOT game likes), gift creatures, server-wide announcements for rare catches, slow-motion camera on long skip chains (clip moments), leaderboards for longest skip chain, biggest aquarium income, rarest catch. Co-op: shared lake events/server luck boosts.

Monetization: convenience passes (auto-skip, extra aquarium slots, 2x offline cap), luck potions with disclosed odds, cosmetic stones (trails/splash VFX) and aquarium decor, private servers. No hard pay-to-win. No rewards gated on game likes/favorites/follows (Roblox rules). Paid random items show odds + PolicyService checks.

Live-ops: Saturday weekly updates, timed events (e.g. weekend Blood Moon lake, holiday creatures), Experience Betas for testing.

Art: stud style for the whole 3D world (Yiğit, 15 Dec 2026). Plastic parts with stud MaterialVariants on all faces, weld and trim patterns, trim bands and posts, chunky block shapes, oversized props, small trim detail, and big 3D sign letters with dark outlines. That style covers every prop, structure and sign, and the later Blender models for creatures, stones and launchers. Water stays smooth, with no studs, so the skip and the slow-mo clip read as 3D. Pixel art is UI, creature cards, icons, reveal art and thumbnails only. Never copy another game's assets, meshes, textures, logos or layout; build originals in this style. UI stays chunky and readable. Adapt mobile-first UI, juice and rarity colors from docs/art-ux-guide.md (ignore its lantern theme and its old map advice). World colors, lighting and the hub layout are in docs/map-design-research.md §5.2 and §6, and in docs/STUDIO_TODO.md.

Algorithm: docs/hit-formula-research.md + docs/hit-formula-research-v2.md are authoritative (D1, D2-7, D8-28 retention, play-through, first-play bounce <60 s, organic traffic). First skip within 10 seconds of spawning, no menu wall.

Tech: docs/architecture-spec.md patterns (server authority, ProfileStore, ProcessReceipt dedupe, Zap remotes, strict Luau, Rojo) — but this game is SINGLE-PLACE for MVP (no match place / matchmaking). Skip outcome is computed server-side: client sends a throw intent (angle, power from a server-issued timing window token), server validates bounds, simulates/decides bounce count deterministically with server RNG + skill inputs, returns result; client plays the animation. Offline income computed server-side from last-seen timestamp with cap.
Economy: adapt docs/economy.md methods and docs/reviews/codex-economy-check.md lessons (sources/sinks, curves, income targets); rewrite numbers for this game.
Archived anime concept docs live in docs/genre-packs/anime-unit-defense/ (reference only).

