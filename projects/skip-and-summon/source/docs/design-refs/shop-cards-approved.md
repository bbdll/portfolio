# Shop card art (passes and products) — approved design ref (advisory; GDD §10, §11.3 and menus-approved.md / hud-ui-approved.md win; Grok review of the dot output, 2026-12-15)
Advisory. Maps to the Shop screen, ShopModel, QuoteController. P = proposal. Icons follow icons-approved.md (D16).

## Card system
Use the D10 shop grid: landscape 3 columns (grid/detail 64/36), portrait 2 columns with a 56% H detail bottom sheet, PC 4 columns. Card min height about 144–156 px, padding 8 (P). Panel #241E33, 2 px #5C4E7A. Pixel icon 32 px on phone, 48 px elsewhere, 16 px grid. Name 16 px, effect line 14 px, up to two lines; wrap, never truncate. Footer: exact price and actions or state. Details and Buy ≥ 80×44, Details first; stack if narrow. Text #F4F1EA, muted #C9A06A; buttons keep D1 styling (primary #B07A45, border #8A5A32). No animated card art.

## Passes
| Pass | Price | Icon idea | Effect line |
|---|---|---|---|
| Auto Skip | 199 R$ | Stone with two steady splashes | Automatic Good/Good throws; never Perfect |
| Turbo Skip | 149 R$ | Stone with two trailing dashes | 2.5× flight and reveal speed |
| +6 Tank Slots | 149 R$ | Tank with plus notch | Tank slot cap 24 → 30 |
| Double Offline Cap | 99 R$ | Small clock over tank | 2× offline cap (3 → 6 h base, 12 h max) |
| 2x Coins | 249 R$ | One coin beside tank | 2× aquarium income |
| Big Bucket | 79 R$ | Wide bucket with handle | Bucket capacity 50 → 150 |
Owned passes show "Owned" instead of Buy.

## Products
| Product | Price | Effect line | Visibility |
|---|---|---|---|
| Starter Pack (once) | 99 R$ | 3 paid Luck Potions, Starter Ripple trail, 20 min income (min 5K) | Hidden if restricted or unresolved |
| Restricted Starter (once) | 79 R$ | Starter Ripple trail only; no potions or coins | Only when confirmed restricted |
| Luck Potion | 39 R$ | ×2 luck for 15 min | Hidden if restricted or unresolved |
| Super Luck | 99 R$ | ×3 luck for 15 min | Hidden if restricted or unresolved |
| Server Luck | 199 R$ | ×2 luck for the whole server, 10 min | Hidden if restricted or unresolved |
| Coin Splash S / M / L | 49 / 199 / 599 R$ | 20 min / 2 h / 8 h of current income (min 2K / 15K / 60K) | Hidden if restricted or unresolved |
| Trails Ripple, Comet, Bubble, Ember | 49–149 R$ range | Permanent stone trail | Everyone |
| Splash effects Starburst, Petal, Ink | 99 R$ | Permanent splash effect | Everyone |
| Tank themes Sunset Lagoon, Midnight Neon, Cozy Cabin | 99–199 R$ range | Permanent tank skin | Everyone |
| Private server | 50 R$ / month | Roblox private server, monthly | Everyone |
Never show a price range as a checkout price; hold Buy on a SKU until its exact price is set. Cosmetic icons: trails as ripple lines, tapered dash, bubbles, soft fleck; splashes as radial burst, petal, dark blot; themes as the same tank cutaway with different trim colours.
Starter packs show "Already bought" after purchase.

## Value without pressure
Equal card weight for all items; no "best deal", discounts, "was/now", countdowns or limited-time tags; nothing preselected. State facts: what you get, duration or permanence, quantity, minimums. Coin Splash S/M/L show minutes and minimums side by side; the per-Robux value (0.41 / 0.60 / 0.80 min per R$) may appear in Details only. Show free baselines where relevant (1.5× speed after throw 10, 24 slots by coins, bucket 50). Label timed, permanent or monthly. Never promise catches.

## Details and odds
Luck Potion, Super Luck, Server Luck, the 99 R$ Starter Pack and the 79 R$ Restricted Starter each have Details that open before the purchase prompt. Details show exact price, scope and duration, and before/after final-outcome percentages for every creature, mutation pair and variant, summing to 100%; tier summaries alone are not enough. Starter contents are listed separately. Restricted Starter Details say the trail does not change odds.
Stale quote: "Details changed. Review again." and Buy disabled until reviewed. Recheck policy before each prompt. No prompt on join or during a throw.

## Restricted players
Policy unresolved or failed = restricted (fail closed). Hide Server Luck, paid potions, the 99 R$ Starter Pack and Coin Splash, plus their quotes and purchase routes. Show the Restricted Starter only when confirmed restricted. Boosts footer: "Earn free potions from quests and login rewards!".

## States and QA
Buy + exact price; one pending receipt "Confirming purchase…" locks Buy; Owned / Equipped ✓ / Already bought replace Buy; errors show the cause and retry only when the receipt state is known. Console never defaults to Buy. Test phone wrapping, targets ≥ 44×44, text contrast ≥ 4.5:1, greyscale icons, focus, gated, pending and error states.

## Avoid
Countdowns, discounts, deal tags, gambling imagery, coin showers or fountains, claims of permanent luck or exclusive creatures.
