# REVIEW: D2 game-feel-direction.md (Grok, 2026-12-15 06:20 UTC+3)
Checked against D2 context.md (GDD §1, §2, §3, §6, §7.3, §7.5, §11, §12, §14.9), repo common/client/Util/Presentation.luau, CameraPlan.luau, CameraController.luau, Config/Rarities.luau. GDD wins every conflict. Approved ref: game-feel-approved.md.

| Section | Call | Reason |
|---|---|---|
| Header | KEEP | Effects never drive gameplay: correct. |
| Throw table | FIX | Good timings. Hit-pause: GDD §12 is a 60 ms hit-pause, not only a pose hold; input during it must be buffered, not dropped. |
| Bounces and chain | KEEP | Pitch 2^(n/12), chain growth 10%/step capped, FOV −5° at C ≥ 10, gold counter, Shore 800 ms stinger all match §12 / Presentation. |
| Water: rings, swirl, column | KEEP | Within splash budget; sizes/lifetimes plausible; rings pooled ≤ 12. |
| Reveal timeline per tier | FIX | Anticipation 400–1500 ms matches §12 (0.4–1.5 s). Fix: Legendary+ slow-mo applies to the last 3 bounces before the splash (§7.5), not after S=0. Actions settle with the card; tap to skip. First catch reveal is 2.0 s (§1), longer than Uncommon 1.2 s. |
| Mutation / variant add-ons | KEEP | Match §3.4–3.5 visuals; "Golden warm material (not rarity gold)" is fine. |
| Rewards and announcements | FIX | "Thin gold waterline" contradicts GDD §12 "water tints gold" at Golden Tide start; use the GDD tint. Rest is good and stays within pools. |
| Camera shake table | FIX | Conflicts with code: CameraPlan.shakeStuds maps slider 1–100 linearly from 0.15 to 0.30 studs (slider 0 = still). Dot's "amp × slider/100" gives 0.09 at default 60. Fix: use CameraPlan value; Mythic = base, Secret = base × 1.0 capped at 0.30; keep side-only and (1−t)² decay as proposals. |
| Hit-pause / clip / replay rules | KEEP | Matches §7.5 and Presentation (0.35×, 3 bounces, 6 s max, 8% bars, 2× chain, replay C ≥ 12 / Legendary+). |
| 6–9 s guard | FIX | "9000 ms active budget" may not cut the reveal: tier lengths are design values; tap-to-skip already lets the player continue. Keep early settle only as player choice. |
| Particle budget | KEEP | 132 world + 12 UI = 144 ≤ 150; rings ≤ 12; pooled Emit bursts. |
| SFX cue list | KEEP | Matches §12 moments; +7 semitones = a 5th; buses and caps sensible. |
| Build limits | KEEP | Proposals consistent with §14.9 (≤ 24 emitters, 1 light, low-end tier). |
| Open decisions 1–7 | FIX | 1 resolved: first catch is 2.0 s (§1). 2: no forced cut, tap to skip. 5: 8% = total of both bars, per §7.5 wording "cover 8% of the screen" — treat as total (proposal). Others fine. |

Counts (14 rows): KEEP 8 · FIX 6 · DROP 0.
No invented proper names. No gambling imagery. Roblox-implementable (TweenService, ParticleEmitter:Emit, Camera offset).
