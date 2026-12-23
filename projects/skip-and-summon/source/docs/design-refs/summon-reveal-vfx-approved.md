# Summon reveal VFX and sound — approved design ref (advisory; GDD §3.1, §12 and game-feel-approved.md win; Grok review of the dot output, 2026-12-15)
Advisory; GDD §3.1, §12 and game-feel-approved.md (D2) win. Maps to RevealController, RevealScreen, CameraController/CameraPlan, PartPool, Presentation. ms from final splash S. Proposals are marked.

## Fixed anchors (D2; do not change)
| Tier | Rise ends R | Card C | Actions A | End E | Extras |
|---|---|---|---|---|---|
| Common | 400 | 620 | 820 | 1000 | soft rim |
| Uncommon | 450 | 700 | 920 | 1200 (first catch 2000) | green beam |
| Rare | 600 | 960 | 1200 | 1800 | narrow beam, 0.3-stud push |
| Epic | 750 | 1250 | 1500 | 2200 | 0.5-stud push / 240 ms |
| Legendary | 950 | 1550 | 1790 | 3500 | slim beam, 0.8-stud push / 320 ms, letterbox, slow-mo, no shake |
| Mythic | 1150 | 2000 | 2250 | 4500 | 1.0-stud push / 380 ms, one shake, slow-mo |
| Secret | 1500 | 2520 | 2800 | 6000 | 1.2-stud push / 420 ms, 2 s low-opacity #4FD1C5 tint, edge wipe, one shake |
Card 0.92→1.03→1, 65°→0, Quad Out. Pushes Sine InOut during emergence/card, cancelled on input. Tap settles early; actions need a new tap; never auto-choose at E.

## Beat map
| Window | Picture | Sound / ease |
|---|---|---|
| 0 | Final splash: mist burst, #E9F8FF with #7FE3FF rim; slow-mo clip cuts to low front | Swirl bubbles 260 ms, +1 st per tier |
| 0–380 | Swirl Ø 2→6, ≤ ¼ turn | Quad Out |
| 380–R | Anticipation: faint tier rim on the water, no flash | none |
| R–C | Column rises at R (Cubic Out); creature emerges by C; mutation/Shiny add-ons at about R + ⅔(C−R) (proposal) | — |
| C–A | Card flips in; column and rim fade out over 100 ms | Tier jingle at C |
| A–E | Place / Keep / Sell live; tier label 1.06→1 over 100 ms; camera neutral by A | — |
| Choice | Card fades/slides 12 px over 140 ms, Quad In; a failed action keeps the card | UI click ≤ 80 ms |

## Per-tier VFX (proposal values)
Particle tuple: count × life ms × size studs × colour × speed studs/s; Rate 0 bursts, pooled. Mist 6–12 × 380–600 × 0.18–0.42 × pale water + tier edge × 2–5. Column flecks 3–8 × 280–480 × 0.07–0.16 × tier × 2–4. Add-ons ≤ 6 × 220–450 × 0.07–0.18 × add-on tint × 1–4.
Beam column: Width0 = W, Width1 ≈ 0.6 W; colour pale → tier → pale; Transparency 0.55 / 0.28 / 0.80 along its length; grows R→C, fades by C+100.
Highlight: DepthMode Occluded, FillTransparency 1, OutlineColor = tier colour (Secret #4FD1C5), OutlineTransparency 0.65 (Common) stepping to 0.40 (Secret); from emergence to C+100.

| Tier | Mist / flecks | Column W×H | Card cue (SFX, ms, pitch) | Escalation |
|---|---|---|---|---|
| Common | 6 / 3 | 0.6 × 3, soft rim | short soft jingle, 220, 0 | one rim |
| Uncommon | 7 / 4 | 0.65 × 3.8 | two-note jingle, 260, +1 | first coloured column |
| Rare | 8 / 5 | 0.7 × 4.5 | rising three-note jingle, 330, +2 | 0.3-stud push |
| Epic | 9 / 6 | 0.75 × 5.3 | mallet jingle, 420, +3 | double-edge beam, 0.5-stud push |
| Legendary | 10 / 7 | 0.8 × 6 | choir + bell sting, 560, +4 | letterbox, slow-mo |
| Mythic | 11 / 8 | 0.9 × 7 | two choir voices + low sting, 680, +5 | one shake at R |
| Secret | 12 / 8 | 1.0 × 8 | airy choir chord + glass/bass sting, 850, +6 | shake at R, teal edge wipe, tint ≤ 0.08 opacity for 2 s |
Per-tier reveal particles about 15–26 including add-ons. PlaybackSpeed = 2^(st/12).

## Camera, light, shake
- Slow-mo clip (chain ≥ 8, ≥ 15 skips, Legendary+; throw 3 teaser once): last 3 bounces at 0.35×, letterbox 8% total, ≤ 6 s, tap to skip; hands off to the reveal without a second slow-down.
- Shake: Mythic 180 ms / 8 Hz, Secret 220 ms / 7 Hz, side-only, decay (1−t)²; slider 0 = still, 1–100 → 0.15→0.30 studs. No shake on Legendary.
- Light (proposal): local Legendary+ only, one unshadowed PointLight, Brightness 0.35, Range 6, fade 140 ms; off on low-end and under Reduced Flashes.

## Add-ons
Glowing thin soft outline · Golden muted warm opaque material · Frosted pale trim + ≤ 4 flakes · Crystal opaque facets · Rainbow slow hue drift on one narrow band (static with Reduced Flashes) · Shadow black body, purple rim, eyes kept · Celestial thin halo or ≤ 4 star particles · Blood small dull-red trim · Festive steady lights · Shiny alternate palette + ≤ 6 sparks or one short trail · Huge ×2, framing pulled back before the rise. Two mutations + Shiny + Huge may stack; badges kept; ≤ 1 emissive signature and ≤ 1 burst/trail.

## Audio
Lake music ducks about −3 dB at C (attack 60 ms, release 220 ms), restored on skip (proposal). ≤ 3 local reveal SFX voices. Server banner top third 3 s: horn (Legendary), gong (Mythic+), never over SKIP. Original or Roblox-licensed sounds only.

## Remote catches
Other players' Epic+: ≤ 3 pale drops (300–380 ms, 0.18–0.26 studs), thin 0.35 × 3 column fading by 500 ms; skip when offscreen or during local reveal FX. No camera, card, light or ducking. Remote Mythic/Secret banner ping keeps D2: 0.05 studs, 110 ms, slider-scaled, not for own catch.

## Cleanup, budgets, accessibility
Pool rings, emitters, Beam, Trail, Highlight, Sound. One scheduler. Tap-to-settle: invalidate the reveal token, cancel tweens and callbacks, clear particles and trails, stop transient sounds, hide beam/light/rim, restore camera and music, snap to the settled state; that tap is consumed.
Shared caps: ≤ 150 live particles (gameplay bounce particles may still be alive at S), ≤ 12 rings, ≤ 24 emitters, ≤ 1 unshadowed light, ≤ 8 tweens, ≤ 0.5 ms script/frame. Evict remote and add-on particles before local flecks. Low-end: 72 particles, 6 rings, no light, half bursts.
Reduced Flashes: gold outline instead of white rims, dimmer mist, steady beam and edges, no light; never a full-screen flash or strobe.
