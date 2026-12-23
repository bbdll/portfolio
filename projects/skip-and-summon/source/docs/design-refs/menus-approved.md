# Menus (Index, Shop, Settings) — approved design ref (advisory; GDD §8.5, §10, §11 and hud-ui-approved.md win; Grok review of the dot output, 2026-12-15)
Advisory. Maps to UI/Sheet.luau (shared shell), IndexModel, ShopModel, SettingsModel, UIKit, Presentation. HUD unchanged. New sizes and flows are proposals.

## Shared shell
Sizes are relative to the CoreUISafeInsets rect; nominal 844×390 landscape (L), 390×844 portrait (P), 1920×1080 PC.
| Panel (centred) | L | P | PC |
|---|---|---|---|
| Index | 92% W × 88% H | 92% W × 88% H | min(1160, 92% W) × 88% H (proposal) |
| Shop | 96% W × 92% H | full safe rect | 1100 × 80% H, clamped to safe rect |
| Settings | 92% W × 88% H | 92% W × 88% H | min(720, 92% W) × 88% H |
- Stack: header 52 (title 20 px, ✕ 44×44 top-right), horizontal scrolling tab strip 44 high, content ScrollingFrame, sticky footer 44–52. UIListLayout for rows, UIGridLayout for cards, UIPadding 12 phone / 16 PC, UIAspectRatioConstraint on art.
- One UIScale on the panel for small screens; targets never below 44×44, gaps ≥ 8. At 150% text: wrap, grow, then scroll.
- Style from D1: panel #241E33, 2 px border #5C4E7A, corner 0–4, text #F4F1EA, muted #C9A06A, primary #B07A45 / #8A5A32. Backdrop black 0.45. Outside tap or ✕ closes the top layer; never cancels a submitted purchase.
- Entry points (proposal): Settings and Index open from buttons in the Aquarium header; no new HUD buttons (HUD stays ≤ 6 primary buttons).

## Index
- Per-lake tabs, 10 cards, sticky milestone bar 44 high: 5/10 → Lucky Bait ×3; 10/10 → +5% permanent luck in that lake + lake badge. Server grants each milestone once.
| View | Grid | Card W×H / art |
|---|---|---|
| L | 5×2 | about 144×85 / 32²; scroll if cramped |
| P | 2×5 | about 163×136 / 64² |
| PC | 5×2 | about 219×156 / 64² |
Cell width = floor((W − 8 × (cols − 1)) / cols).
- Caught card: art, name, count, rarity label + colour. Uncaught: silhouette, tier label, hint "Mistwood Lake · Epic · Try Far zone". Name hidden until caught.
- Tap opens larger art/info or the hint inside the same shell; restore scroll and focus on return. Zero catches = 10 silhouettes. Returning after a new catch highlights that card; no popup.

## Shop
Tabs Stones · Launchers · Tank · Boosts · Robux. Server order and prices. Tank: slots, Filter, Night Light, decor.
| View | Grid | Detail |
|---|---|---|
| L | left 64%, 3 columns, about 161×120 cards | right 36%, about 280 px, sticky action footer |
| P | 2 columns, about 179×136 | bottom sheet 56% H, scrolling body, sticky actions |
| PC | left 64%, 4 columns, about 164×144 | right 36%, about 382 px |
- Card: icon, name, stats, price, state; example "River Disc · More skips · Luck ×1.5 · Grip +4% · 3,000". States: Buy + price; owned; "Equipped ✓"; ✕ "Need 1.1K more" (disabled); "🔒 Unlock Mistwood Lake to buy"; "Confirming purchase…" → "Thanks! … added".
- Next-goal item gets an edge + label; never auto-opens. One pending receipt at a time; refetch stale quotes; resolve pending before buying again. No purchase prompt mid-throw.
- Paid luck: "Luck Potion · ×2 luck for 15 min · 39 R$" with Details listing every final outcome, percentages summing to 100%, before the prompt. Restricted or unknown policy: hide paid random items and Coin Splash; Boosts footer "Earn free potions from quests and login rewards!".

## Settings
Groups: Sound (Music / Sound Effects / UI Sounds 0–100, default 60 / 80 / 70) · Comfort (Screen Shake 60; Reduced Flashes Off; Floating Numbers On; Clip Camera Big moments / Always / Off) · Play (Skip Speed 1× / 1.5× / 2.5× (Turbo), 1.5× after throw 10; Auto-place better catches, On after throw 20; Auto-sell Off / Commons / Commons + Uncommons, default Commons) · Other (Auto Skip, pass owners only, Off; Show other players' stones On; Global announcements On). No tab strip.
- L/PC: label 55% / control 45%, row ≥ 52 high, slider track ≥ 144 wide with 44 high hit area; choices and toggles ≥ 64×44. P: label above a full-width control, row ≥ 84.
- Sliders: drag or tap, snap to steps of 10; arrows/D-pad ±10; clamp. Preview while dragging, commit on release; choices wrap. ✓ on save; restore the saved value on error. Settings persist on the server.

## States (all three menus)
Loading: static placeholder blocks. Empty: muted icon + one-line reason. Error: ✕ + reason + Retry (≥ 44 high). Locked: 🔒 + requirement. Pending: disabled control with reason. Restricted: paid items hidden. Never colour-only.

## Motion, input, performance
Open 160 ms Quad Out, scale 0.98→1; close 120 ms Quad In. Tab fade 100 ms; detail slide 180 in / 120 out; success ✓ 1→1.06→1 over 180 ms. Reduced Flashes: static feedback.
Touch and mouse; hover optional. PC keys 1–4 open Aquarium/Shop/Lakes/Quests; Esc closes the top layer; shortcuts off inside confirms. Console: GuiService.SelectedObject active tab → grid → footer/✕; Settings starts on the first enabled row; detail defaults to Details or ✕, never Buy; trap focus in modals, skip hidden/disabled, restore opener.
≤ 450 GuiObjects with one menu; pool visible rows + 2; ≤ 2 atlases 1024²; pixel art integer-scaled and Pixelated; ≤ 6 UI tweens.
