# First 10 minutes polish audit — approved plan (Grok review of the dot output, 2026-12-15)
Advisory plan, not findings. GDD §1, §11, §12 win. Maps to SkipHud, RevealScreen, SkipController, StoneRenderer, CameraController, RevealController, QuoteController, Presentation, CameraPlan; refs hud-ui-approved.md, game-feel-approved.md.

## Build state to respect
K1 client throw/flight/camera/reveal committed; next K2 menus, S1 world build. Open: settings, console input, audio hookup, shop quote button, plot/tank assignment. Creatures may be stand-ins. Checks depending on missing pieces = blocked, not failed.

## First frame and first 10 seconds
- Join → interactive ≤ 8 s on a mid phone; first skip ≤ 10 s (target ~4 s). No popup, no opening pan, no unloaded dock.
- Camera behind the right shoulder (GDD §1). Proposal to test: ~3 right / 7 back / 4 up, FOV ~55°, horizon ~40% of height. Stone in hand, dock, water and Near/Mid buoy rings visible.
- Power bar moving, SKIP pulses with fixed 150×150 hit box; pointer at ~0.5 s never covers the Perfect band. Throws 1–3: both meters 0.5×, windows doubled. Only SKIP locks meters.
- Fresh accounts, unaided: fail if an unready control, hidden hint or accidental tap blocks the 10 s goal.

## Timeline checklist (phone)
| Time | Must look / feel great → next action | Pass/fail check |
|---|---|---|
| 0.0 s | Own dock solid, HUD ready, no popup → Aim | First playable frame complete |
| 0.5 s | Pointer + "Tap when the bar is in the green!" → Tap SKIP | Pointer not clipped; other taps do nothing |
| ~2.5 s | Bar flashes zone colour, stone wobble, "PERFECT!"/"GOOD!"/"WEAK" + ✓/✕, click/ting; Perfect 60 ms hit-pause, tap buffered → Angle | One lock per tap; feedback ≤ 100 ms |
| 2.5–4 s | Angle 16–24° band clear, "Tap again to throw!" → Tap SKIP | Only angle active |
| ~4 s | Needle snap, Perfect note a 5th higher, arm whip, trail, whoosh → Watch | No stone teleport; one release |
| 4–7 s | Rings and count distinct, Perfect rim + plink, +1 semitone per bounce (cap +24) → Follow chain | ≥ 6 bounces; contacts match result |
| 7–9.5 s | Swirl, green beam, card flip, jingle; Bubble Toad Uncommon; reveal 2.0 s, tap to skip → Read / skip | Skip tap never selects Sell |
| 9.5 s | Place pulses, arrow to own tank, slot 1 highlighted → Place | Points to own tank |
| ~11 s | Slot glows, Confirm, dive, "+150 Welcome Splash!" → Continue | Saved once; no repeat on retry/rejoin |
| ~13 s | "+2" floats each second, counter bump, tick ≤ 4/s → See income | ≤ 12 floats; Floating Numbers off hides floats only |
| 15–24 s | Hint shrinks to pulse; Mossback Minnow distinct → Place | Common, ≥ 6 bounces |
| 25–34 s | Dewfin Axolotl Rare; slow-mo teaser: last 3 bounces 0.35×, letterbox 8%, counter 2×, ≤ 6 s, tap to skip → Skip clip / place | ≥ 9 bounces; teaser once; tap returns |
| ~36 s | Three catches readable in tank, 8/s → Continue | Slots match data |
| ~40 s | Shop button pulses; card "New stone! Flat Slate: 200. More skips, +20% luck" → Open Shop | Card only after a reveal/throw ends; non-modal |
| ~45–50 s | "Equipped: Flat Slate", stone glints → Throw 4 | One charge/equip; failure changes nothing |
| 50–60 s | New stone; next-goal pill + bar → Throw | Pill updates with coins; bar clamps |
| 1–3 min | "Faster skips unlocked!" after throw 10 (1.5×); slot 7 = 500 → Optional upgrades | Throws 4–10 windows ×1.5 |
| ~3 min | Day 1 card after a reveal ends → Claim | First modal; never mid-throw |
| 4–6 min | Group prompt after first Epic+ → Dismiss / join | Hidden if unavailable; ≥ 5 min between prompts |
| 6–10 min | First Legendary: silhouette, beam, push-in, letterbox, choir + sting, server banner clear of SKIP, no shake → Choose | QA-seeded; opt-in after win, 13+ |

## Reveal quality bar
Card 60% of safe height (portrait 80% width); art/name, rarity label + colour, "1 in X", income, badges; buttons ≥ 44 high. Actions tappable once the card settles; early tap settles only. Tier lengths: Common 1.0, Uncommon 1.2 (first catch 2.0), Rare 1.8, Legendary 3.5 s; tap to skip. Uncommon bubble readable at 64 px; Rare gills separate from pale water; Legendary silhouette + small gold border.

## Juice backlog (impact / effort)
| # | Opportunity (moment) | Impact / effort | Spec |
|---|---|---|---|
| 1 | SKIP pulse with fixed hit box (0–4 s) | High / S | Visual scale 1→1.05→1 over 550 ms Sine InOut |
| 2 | Lock feedback (Both taps) | High / S | Click / Perfect ting; angle Perfect +7 st; label 110 ms Quad Out; 60 ms hit-pause |
| 3 | Bounce contact (Skips) | High / M | Ring Ø 0.7→4 (Perfect 0.9→5) over 260/330 ms; 4 droplets; plip pitch |
| 4 | Rise and card flip (Reveal) | High / M | Anticipation 0.4–1.5 s by tier; card 0.92→1.03→1 Quad Out |
| 5 | Place handoff (Place) | High / M | Slot highlight 180 ms; ≤ 6 specks after dive; welcome label 320 ms |
| 6 | Purchase to hand (Buy) | High / M | ≤ 6 specks; equipped (1.06, 0.92, 1.06)→1 over 180 ms; cha-ching < 300 ms |
| 7 | Slow-mo teaser (Throw 3) | High / L | Level horizon, 0.35×, bars 8%, skip to card |
| 8 | Income floats (~13 s) | Med / S | Rise 22 px / 640 ms; counter 1→1.08→1 over 160 ms |
| 9 | Chain escalation (C ≥ 5 / 10) | Med / M | +10% per step; drum in 250 ms; gold counter, FOV −5° |

## Phone, settings, performance
Test 844×390, 390×844, 640×360; rotate during aim, card, menus. CoreUISafeInsets; SKIP 150² bottom-right; ≤ 6 primary HUD buttons; targets ≥ 44², gaps 8; body ≥ 14 px. Devices: iPhone 11 / Galaxy A54 class and one low-end; 60 FPS mid, ≥ 30 low, ≤ 900 MB, < 15,000 visible parts, ≤ 12 rings, ≤ 150 particles; record p95 frame time on device. Reduced Flashes: gold outline instead of white ring. Screen Shake slider 0 = still; 1–100 maps 0.15→0.30 studs (default 60 → 0.24); teaser never overrides it. Settings and console checks blocked until wired; then D-pad navigation and default selection Place.

## Procedure and exit
1. Pin build, fresh account; smoke run, then slow network and rejoin.
2. Record 0–60 s uncut and 1–10 min clips; stills at spawn, locks, splash, catch, Confirm, equip. Natural and QA-seeded runs separate.
3. Compare stand-ins with final models on phone; funnel steps fire once per action.
4. Log build, device, viewport, settings, network, expected vs observed, repro rate, dependency, status (not run / blocked / fail / pass). P0: blocked loop, wrong spend, policy. P1: confusing action, clipping, timing, accessibility, performance. P2: cosmetic.
5. Exit (proposal): 3 clean runs per device tier plus seeded prompts; no open P0/P1 or blocked critical path; P2 signed off; final assets in place.
