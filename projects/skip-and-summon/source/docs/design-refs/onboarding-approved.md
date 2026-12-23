# First-session onboarding visual flow — approved design ref (advisory; GDD §1, §2.9 and polish-audit-approved.md win; Grok review of the dot output, 2026-12-15)
Advisory. Maps to UI/SkipHud.luau (hint, SKIP pulse), RevealScreen, HUDController, OnboardingService, Config/Onboarding, Config/Strings. Times are examples; confirmed state advances guidance. New cue tuning is a proposal.

## Principles
- Guidance order: hand pointer → arrow → pulse → highlight → optional text. One active target at a time. Guidance never blocks input and never covers SKIP, the meters or the reveal card. No dim scrim, no popup on join, no forced camera, no forced purchase.
- Readable without English: hand, arrow, green Perfect band with ✓, ✓/✕ symbols, slot number, tank and stone pictures, progress bar. Never colour alone.

## Beats 0 s to 3 min
| Time | Player sees | Guidance | Text (GDD) | Exit / fades |
|---|---|---|---|---|
| 0.0 s | Own dock, stone, right-shoulder camera, moving power bar | SKIP pulse | — | Hand at 0.5 s |
| 0.5 s | Aim | Hand taps SKIP; green band visible | "Tap when the bar is in the green!" | Tap 1 fades hand and text in 120 ms |
| ~2.5 s | Power locked | Grade label + ✓/✕ within 100 ms | "PERFECT!" / "GOOD!" / "WEAK" | Clears about 350 ms or on next tap |
| 2.5–4 s | Angle needle | Hand toward SKIP again; green angle band | "Tap again to throw!" | Tap 2 clears aim cues |
| ~4 s | Release | Stone trail, no cue | — | First skip ≤ 10 s |
| 4–7 s | 6–8 skips | Counter, Perfect rings | "1! 2! 3! … 7 SKIPS!" | Counter yields to the splash |
| 7–9.5 s | Bubble Toad reveal (2.0 s) | Beam and card flip; no hand on the card | "BUBBLE TOAD · UNCOMMON · 1 in 4 · +2/s" | Tap settles; actions need a new tap |
| 9.5 s | Place ready | Place pulses; arrow to the tank; slot 1 pre-lit | "Place in Aquarium" | Place moves focus to slot and Confirm |
| ~11 s | Placement | Slot glows, Confirm pulses, dive on success | "Confirm", "+150 Welcome Splash!" | Confirmed reward; arrow clears |
| ~13 s | Income | "+2" floats each second, counter bump | "+2" | Float fades about 600 ms |
| 15–24 s | Throw 2, Mossback Minnow | Hint shrinks to a pulse (GDD); SKIP pulse | — | Place with 2 taps |
| 25–34 s | Throw 3, Dewfin Axolotl, slow-mo teaser once | Static Place cue after; no hand | — | Tap may skip the clip |
| ~36 s | Third catch placed | Income emphasis "8/s" | — | — |
| ~40 s | Coins pass 200 | Shop button pulses; non-modal card after a throw/reveal ends | "New stone! Flat Slate: 200. More skips, +20% luck" | Open or dismiss; no auto-buy |
| ~45–50 s | Buy (optional) | Stone glints on equip | "Equipped: Flat Slate" | Toast about 1,200 ms; nothing on failure |
| 50–60 s | Throw 4 | Next-goal pill + bar | "Next: Willow Sling, 1,500 coins (throw farther!)" | Becomes passive progress |
| 1–3 min | Throws 5–20 | Speed 1.5× after throw 10; slot 7 (500) about 1:30 | "Faster skips unlocked! (Settings → Skip Speed)" | Toast once when idle; no forced upgrade |
| ~3 min | Day 1 card | First modal of the session, only after a reveal ends, dismissible | "Day 1 reward: Lucky Bait ×2" | Claim or dismiss; no countdown |

## Cue specs (proposals)
- Hand: 32×32 px, #F4F1EA with 2 px #1A1423 outline. 680 ms loop: move 8 px toward the target over 180 ms Quad Out, hold 120, return 220 Quad InOut, rest 160. Two loops, at least 8 px outside SKIP, never over the Perfect band.
- Arrow: 28×24 px cream with dark stroke; bob ±3 px over 850 ms Sine InOut; if the tank is offscreen, point to the safe edge.
- Pulse: SKIP art 1→1.05→1 over 550 ms Sine InOut, hit box fixed at 150×150. Other targets ≤ 1.04; two cycles, then a static outline.
- Highlight: 2 px cream outline with dark edge; slot outline 3 px with its number. Valid = green + ✓; invalid = muted red + ✕.
- Reduced Flashes: static hand, arrow and rings; no pulsing, no white Perfect flash.

## Fade-out and idle
Throws 1–3: full guidance, meters 0.5×, windows doubled. Throws 4–10: Perfect windows ×1.5, no routine pointer; contextual cues only for unlocks. Idle about 5 s or two misses: re-show the current cue once (≥ 8 s cooldown, at most twice per beat), then leave it static. Pause idle timers in menus, flight and reveals. Never replay completed guidance or rewards.

## Screens, language, input
Safe rect; SKIP bottom-right (12, 12). Portrait 390×844: hint at x 12, about 245 px above the bottom, width ≤ 280. Landscape 844×390: hint about x 172, y 84, width ≤ 252. Keep ≥ 8 px from HUD, card, meters and notch; arrows stay 12 px inside the safe rect.
New hint copy ≤ 8 words / 44 characters; keep exact GDD strings and let long translations wrap. Body ≥ 14 px, 2 px #1A1423 stroke over the world, targets ≥ 44×44 with 8 px gaps. PC Space/Left click; console shows the A glyph; on touch only SKIP locks meters.

## Verification
Fresh accounts in both orientations: unaided, with hint text hidden, with Reduced Flashes, idle and rapid taps, rejoin. Join → interactive ≤ 8 s; spawn → first skip ≤ 10 s; no accidental locks or blocked actions. Funnel once per state: spawn, pointer, power, angle, release, reveal, Place, Confirm, income, throws 2–3, shop cue, equip, goal, throw 10, Day 1 shown / claimed.
