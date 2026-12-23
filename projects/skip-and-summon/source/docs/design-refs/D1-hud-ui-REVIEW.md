# REVIEW: D1 hud-ui-direction.md (Grok, 2026-12-15 06:20 UTC+3)
Checked against D1 context.md (GDD §0–§3, §5, §7, §8, §10, §11, §14.9), and repo common/client/UI (UIKit, SkipHud, RevealScreen), common/client/Util/Presentation.luau, Config/Rarities.luau. GDD wins every conflict. Approved ref: hud-ui-approved.md.

| Section | Call | Reason |
|---|---|---|
| Header / source note | KEEP | Correct framing; numbers are proposals. |
| Layout and focus table | FIX | Good anchors for L/P/D. Fix: reveal width must follow code/GDD (60% H; landscape width 0.46, portrait 80% W), not "72% W". Left column sits at TL below balances as GDD §11.2 says; keep SKIP 150² BR. |
| Modal / banner rules, board tab names | KEEP | Matches GDD §11.1–11.3; banners never cover SKIP. |
| Controls: tap targets | KEEP | All ≥ 44 px, gaps ≥ 8, SKIP 150²; six-column 304 px check is right. |
| Type / art | KEEP | Fonts per role match GDD §11.1; stroke rule correct. |
| Kit | FIX | New UI colours are outside the GDD palette: button #3B314E, pressed #30283F, muted #D8CFE4. Text #FFF6ED vs code Presentation.paper #F4F1EA. Replaced with palette-derived values (see approved). |
| Colour | KEEP | Palette and rarity accents correct; rarity as small accents only. |
| Aiming, flight text | KEEP | Meter zones, windows and strings match GDD §2.2 / §11.3. |
| Reveal sequence table | FIX | Beats fit tier lengths, but actions must not be locked until the reveal "end": GDD §12 says reveal is tap-to-skip, and the first catch shows Place pulsing at ~9.5 s. Fix: actions become tappable once the card has settled (card beat), tap anywhere settles early. |
| Reveal: "REPLAY, if offered, only replays art" | DROP | Wrong: GDD §7.5 REPLAY replays the last throw from 3 angles (8 s). |
| States and safeguards | KEEP | Sensible empty/loading/error patterns; restricted-item hiding and Details-before-purchase match §10.4. |
| Access, performance, exclusions | FIX | Mostly good. "Reduced motion" is not a game setting; map to Screen Shake slider + Reduced Flashes (+ GuiService.ReducedMotionEnabled if available). Keep budgets as proposals. |
| Open decision 1 (6 HUD buttons) | KEEP | Left 4 + right 2 = 6; SKIP/AUTO are throw controls. |
| Open decision 2 (0.5× on both meters) | FIX | Resolved by GDD §1: "Throws 1–3 run with a meter speed of 0.5×" applies to both meters. |
| Open decision 3 (×10 vs LUCK ×12.4) | FIX | Not a conflict: ×10 caps boostMult (§5.6); LUCK readout is throwLuck (§2.5: stone × launcher × zone × skips × Perfects × chain). |
| Open decisions 4–8 | KEEP | Reasonable proposals; 4 answered by tap-to-skip; 7 (scroll tank when < 304 px) is fine. |

Counts (14 rows): KEEP 8 · FIX 5 · DROP 1.
No invented proper names found. No gambling imagery. Nothing unimplementable in Roblox.
