# HUD and UI — approved design ref (Grok review of the dot output, 2026-12-15)
Advisory; GDD §11 and code win. Maps to: common/client/UI/UIKit.luau (Fusion kit, fonts body/label/number, UIKit.hex), SkipHud.luau (meters, SKIP, flight readouts, AUTO, toast, hint, flash), RevealScreen.luau + Controllers/RevealController.luau + Util/RevealView.luau (reveal card), Util/Presentation.luau (UI constants). Menus are for the K2 client UI job; strings in Config/Strings.luau.
Advisory; GDD §11 and code win. Maps to: UI/UIKit.luau, UI/SkipHud.luau, UI/RevealScreen.luau, Controllers/RevealController.luau, Util/RevealView.luau, Util/Presentation.luau; menus = K2 client UI job.
## Global
- Interactive ScreenGuis: CoreUISafeInsets. Targets ≥ 44×44, gaps ≥ 8. SKIP 150×150 bottom-right.
- Panels #241E33, border 2 px #5C4E7A, corner radius 0–4, padding 12 (phone) / 16 (PC). Stroke 2 px #1A1423 on text over the world.
- Text #F4F1EA (Presentation.paper), muted #C9A06A. Primary button #B07A45, border #8A5A32; pressed #8A5A32, inset 2 px; secondary #241E33, border #5C4E7A. Disabled = muted text + ✕ icon + reason. Locked = 🔒 + requirement. Equipped = ✓ + "Equipped".
- Fonts: Builder Sans body 14–16 / headings 18–22; Silkscreen labels 14–16; Press Start 2P numbers and chain 20–28.
- Pixel art on UI only: Pixelated resampling, 16 px icon grid, 64 px card-art grid, integer scale.
- Rarity = label + colour, accents only: Common #B9AFC9, Uncommon #6EE07A, Rare #3E7BD6, Epic #A45DE0, Legendary #F2B33D, Mythic #E23B4E, Secret #1A1423 + #4FD1C5 edge. No large gold/red surfaces. No reels, wheels, coin rain, crates, jackpot cues.
- Modals: ✕ 44×44 top-right, outside tap closes; never cancels a submitted purchase. ≤ 1 popup on join; none for new players.

## Layout (L = phone landscape 844×390, P = portrait 390×844, D = PC 1920×1080; offsets from safe-rect edges, px)
| Screen | L | P | D |
|---|---|---|---|
| HUD | Coins/income/goal TL (12,8) ~168×76; left col Aquarium/Shop/Lakes/Quests TL (12,92) 44² stacked; right col Visit/Invite TR (12,92); SKIP BR (12,12) | Balances TL full width ×64; icons row below (wrap 3+3 if < 304 wide); SKIP BR | Balances W 220, icons 48² |
| Aiming | Power bar vertical 32×120 left of SKIP, BR (170,20); angle dial arc 144×76 over the dock BC (0,18); AUTO 64×44 at BR (12,170) above SKIP | Same; arc over dock | Arc 184×96 |
| Flight readout | Upper third TC, 248×52: skips · chain · luck + zone | W 216 below chips | W 300 |
| Boosts | Golden Tide bar + one chip TC (0,8) W 230; timers TR (12,8) W 168 | Tide full width under icons, chip row, timer strip | Tide W 320, timers W 208 |
| Reveal card | 60% H, width 0.46 of screen (Presentation.revealLandscapeWidth), centred, offset up 24 | 80% W × 60% H | 60% H, width 0.46 |
| Aquarium | Full sheet, header 52; tank grid 6 columns on top, upgrades row, bucket below | Same, stacked, scroll | Centred 1200 × 84% H |
| Index | Per-lake tabs, 5×2 cards | 2×5 cards | 5×2 |
| Shop | 96% W × 92% H; tabs; grid/detail 64/36 | Full sheet; detail as bottom sheet 56% H | 1100 × 80% H |
| Quests/login | 90% × 90%, two tabs, 7-day strip | Full sheet; days wrap 4+3 | 760 × 78% H |
| Gifting | min(520, 90% W) × 88% H | Bottom sheet 72% H, sticky footer | 560 × 74% H |
| Leaderboards | 92% × 92%; tabs scroll | Full sheet; scope rows separate | 1040 × 84% H; pinned own row |
| Server banner | Top third, below status chips, min(520, 72% W) × 44, 3 s, queued one at a time, never over SKIP | W − 24 × 44–60 | 560 × 44 |

Hierarchy: aiming meter → SKIP → balances; flight skips → chain → luck; reveal art/name → rarity/odds/income → Place; shop item/price → Details/Buy → balance.

## Targets
HUD icons, ✕, slots ≥ 44². Tabs/filters/actions ≥ 64×44 (width ≥ label + 24), tab strips scroll. Reveal Place/Keep/Sell min widths 112/64/84 × 44; wrap if row < 276. Details/Buy ≥ 80×44. Gift hold ≥ 160×48. Accept/Decline ≥ 92×44. Slider rows ≥ 44 high.

## Reveal beats (ms from final splash; tier length = Rarities.revealSec)
| Tier | Rise | Card starts | Card settled, actions tappable | End |
|---|---|---|---|---|
| Common 1.0 s | 160 | 540 | 800 | 1000 |
| Uncommon 1.2 s (first catch: 2.0 s, GDD §1) | 180 | 660 | 950 | 1200 |
| Rare 1.8 s | 240 | 1000 | 1400 | 1800 |
| Epic 2.2 s | 260 | 1200 | 1700 | 2200 |
| Legendary 3.5 s | 350 | 2200 | 2700 | 3500 |
| Mythic 4.5 s | 420 | 2950 | 3500 | 4500 |
| Secret 6.0 s | 500 | 3980 | 4600 | 6000 |
- Actions (Place / Keep / Sell) show from the card beat, tappable once the card settles. An earlier tap settles the card and is consumed; actions need a new tap.
- First catch: Place pulses with an arrow to the tank (GDD §1). Console default selection = Place, never Sell.
- REPLAY (Legendary+ or C ≥ 12) shows for 10 s and replays the last throw from 3 angles (8 s).

## States (per menu)
- Loading: static placeholder blocks; balances never show stale values.
- Empty: muted icon + one-line reason (e.g. empty bucket, no eligible friends, no board entries).
- Error: ✕ + reason + Retry (≥ 44 high); failed claim/purchase keeps progress; unsettled reveal resyncs, never rerolls.
- Locked: 🔒 + requirement ("🔒 Unlock Mistwood Lake to buy"). Pending purchase: button disabled, "Confirming purchase…".
- Restricted: hide paid random items and Coin Splash; Boosts footer "Earn free potions from quests and login rewards!".
- Full: tank full → swap prompt; bucket full → auto-sold toast only after the server confirms.
- Leaderboards: clear stale rows on scope switch.

## Input and accessibility
- Mobile: only SKIP locks meters. PC: Space/Left click, 1–4 menus, F Auto Skip; hover never the only info. Console: D-pad header → grid → footer, modal focus trap, restore opener.
- Contrast ≥ 4.5:1 body, ≥ 3:1 large text/focus. 150% text: wrap, then scroll. Reduced Flashes / Screen Shake 0: static pulses and beams.

## Performance (proposals)
≤ 180 HUD GuiObjects, ≤ 450 with one menu; pool rows (visible + 2); ≤ 2 atlases 1024²; ≤ 6 UI tweens; timers at 1 Hz.
