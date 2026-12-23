# Game feel — approved design ref (Grok review of the dot output, 2026-12-15)
Advisory; GDD §7.5, §12 and code win. Maps to: Controllers/SkipController.luau (input, meters), StoneRenderer.luau + Util/StonePath.luau (stone flight, bounces), Util/PartPool.luau (pooled rings/parts), Controllers/CameraController.luau + Util/CameraPlan.luau (slow-mo, replay, shake), UI/SkipHud.luau (flash, pulse, flight readouts), Controllers/RevealController.luau + UI/RevealScreen.luau (reveal), Util/Presentation.luau (timings). New feel numbers belong in Presentation.luau.
Advisory; GDD §7.5, §12 and code win. Maps to SkipController, StoneRenderer, CameraController/CameraPlan, PartPool, SkipHud, RevealController/RevealScreen, Presentation (new feel numbers go there).
## Throw (ms, easing)
Power lock 0–100: bar flashes zone colour, marker 1→1.12→1 Quad Out, stone ±7°; Perfect = 60 ms hit-pause, buffer next tap. Angle lock 0–65: needle snaps, arc glows 1→1.06→1. Wind-up 65 ms Cubic In, stone (1.06, 0.91, 1.06). Release 0–115: arm whip, stone (1.12, 0.90, 1.12)→1 Quad Out, spin ~720°/s, trail 110 ms, no zoom. Flight: shoulder tracking, 120 ms smoothing, level horizon. Camera fixed shoulder throughout. Throws 1–3: both meters 0.5×, windows doubled.

## Bounces and chain (B = contact)
- Every bounce: squash Y 0.84, X/Z 1.08 over 45 ms, back to 1 by 95 ms Quad Out; skip counter 1→1.12→1 over 140 ms; ring + 4 droplets; plip pitch 2^(min(n−1, 24)/12).
- Perfect: white expanding ring + sparkle at +35 ms, done by +300; plink layered. Reduced Flashes: gold outline, no white ring.
- Chain ≥ 5: counter scale min(1 + 0.10 × (C − 4), 1.6) over 160 ms Quad Out, pulse ×1.08; drum layer in 250 ms.
- Chain ≥ 10: counter gold (Presentation.good), FOV −5° over 220 ms (chainFovDrop); second music layer.
- Non-Perfect: chain = 0, counter to 1 over 90 ms; FOV restored 220 ms; music layers fade 200 ms.
- Shore skip: rainbow buoy burst 400 ms linear, fixed bands; fanfare 800 ms.
- Plunk: squash Y 0.72→1 over 120 ms, then final splash.

## Water and final splash
Ring Ø 0.7→4 (Perfect 0.9→5) 260/330 ms Quad Out; ripple Ø 2→7 460 ms Sine Out; pooled, ≤ 12 rings, 2 reserved for the local final splash. Swirl Ø 2→6 over 380 ms, ≤ 1/4 turn. Column in rarity colour, W 0.6–1.0, H 3–8 studs by tier, Cubic Out, fades at card. Anticipation 0.4–1.5 s by tier.

## Reveal timeline per tier (ms from final splash S)
| Tier | Rise ends | Card | Actions live | End | Extras |
|---|---|---|---|---|---|
| Common | 400 | 620 | 820 | 1000 | soft rim |
| Uncommon | 450 | 700 | 920 | 1200 (first catch 2000) | green beam |
| Rare | 600 | 960 | 1200 | 1800 | narrow beam, 0.3-stud push |
| Epic | 750 | 1250 | 1500 | 2200 | 0.5-stud push over 240 ms |
| Legendary | 950 | 1550 | 1790 | 3500 | slim beam, 0.8-stud push / 320 ms, letterbox, slow-mo |
| Mythic | 1150 | 2000 | 2250 | 4500 | 1.0-stud push / 380 ms, one shake, slow-mo |
| Secret | 1500 | 2520 | 2800 | 6000 | 1.2-stud push / 420 ms, 2 s low-opacity #4FD1C5 tint, edge wipe, one shake |
- Card: scale 0.92→1.03→1, 65°→0, Quad Out. Pushes Sine InOut, cancelled on input.
- Slow-mo clip (C ≥ 8, N ≥ 15, Legendary+): low side camera on the last 3 bounces at 0.35×, letterbox 8% total, counter 2×, max 6 s, tap to skip; cut to low front angle at the splash. Never rewind.
- Tap settles the reveal early; actions need a new tap. Never auto-pick a reward or force-cut a tier.
- Add-ons after emergence follow GDD §3.4–3.5 visuals; Shiny ≤ 6 sparks; Huge ×2 pulls framing back.

## Reward pops
Income "+N": rise 22 px over 640 ms, ≤ 12 live, off with Floating Numbers; tick ≤ 4/s; counter 1→1.08→1 160 ms Back Out. Welcome "+150 Welcome Splash!": label 1→1.12→1 320 ms, 6 dots (no coin rain). Purchase: 6 specks 220 ms; equipped item (1.06, 0.92, 1.06)→1 180 ms; never blocks taps. Claim ✓ 0.9→1.1→1 200 ms. Index bar fills 250 ms. Lake unlock rim 1→1.06→1 320 ms. Golden Tide start: water tints gold, sky shimmer, 450 ms (GDD §12). Server banner: top third, −16→0 px 180 ms, hold 2620, exit 200 ms; never covers SKIP. Invalid: button red tint + ✕, ±3 px shake 120 ms; no camera shake.

## Camera shake
- Amplitude = CameraPlan.shakeStuds(slider): 0 = still; 1–100 maps 0.15→0.30 studs (default 60 → 0.24). Mythic and Secret use it (CameraController, 0.4 s). Proposal: Mythic 180 ms/8 Hz, Secret 220 ms/7 Hz, side-only, decay (1−t)².
- Remote Mythic/Secret banner ping: 0.05 studs, 110 ms, scaled by slider; skip for own catch.
- No shake on locks, bounces, Shore, rewards or Legendary.

## Particles (pooled, Rate 0 + Emit; emit × life ms × size studs × colour × speed × live cap)
Contact droplets 4 × 240–420 × 0.08–0.18 × #E9F8FF/#7FE3FF × 4–8 × 32 · Perfect sparkle 3 × 180–300 × 0.06–0.12 × #E9F8FF × 2–4 × 12 · Shore burst 8 × 300–420 × 0.12–0.22 × rainbow bands × 4–7 × 8 · Final mist 6–12 × 380–600 × 0.18–0.42 × pale water + tier edge × 2–5 × 36 · Column flecks 3–8 × 280–480 × 0.07–0.16 × tier tint × 2–4 × 24 · Mutation/Shiny ≤ 6 × 220–450 × 0.07–0.18 × mutation tint × 1–4 × 20 · Reward UI specks 4–6 × 200–300 × 4–8 px × #F4F1EA × 12.
Total 144 ≤ 150 live. Drop distant players' cosmetics first.

## SFX cues (original or Roblox-licensed; vol before sliders)
Power/angle lock: wood click 75 ms, Perfect ting 130 ms, Perfect angle +7 st · Release whoosh 160 ms · Bounce plip 90 ms, +1 st per bounce (cap +24), plunk dull plip 135 ms · Perfect plink 115 ms layered, bounce +4 st · Shore 3 rising notes 800 ms · Final swirl bubbles 260 ms, +1 st per tier · Reveal tier jingle / Legendary+ choir + sting 220–850 ms · Income tick 65 ms, ≤ 4/s · Welcome 240 ms, purchase cha-ching 220 ms (< 0.3 s) · Claim tap 100 / index bell 180 / unlock chord 260 ms · Golden Tide swell + bells 700 ms · Banner horn (Legendary) / gong (Mythic+) 440 ms · Invalid low buzz 110 ms. Locks, income, UI pops and banners on the UI bus; the rest on SFX.

## Performance limits (proposals)
≤ 24 live emitters, ≤ 1 unshadowed VFX light, ≤ 8 effect tweens, 1 camera callback, ≤ 0.5 ms VFX script/frame; pooled. Low-end: 6 rings, 72 particles, no lights.
