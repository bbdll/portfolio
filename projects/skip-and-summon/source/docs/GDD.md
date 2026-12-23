# Skip and Summon: Game Design Document (MVP v1.0)

Written 14 Dec 2026 by the lead designer. Inputs: `docs/DIRECTION.md` (binding), `docs/any-genre-hits-and-concepts.md`, `docs/hit-formula-research.md`, `docs/hit-formula-research-v2.md`, `docs/architecture-spec.md` with `docs/reviews/codex-architecture-review.md`, `docs/economy.md` with `docs/reviews/codex-economy-check.md`, and `docs/art-ux-guide.md` (UI and juice rules only).

**How to read the numbers.** All numbers are design values and live in `common/shared/Config`. The bold income in each §5.8 checkpoint is the greedy-sim median (§5.9), rounded, and the sim has to land within ±25% of it. The paragraphs under that table are the hand budget: the minute-30 set of **988,884**, the **45,600/s** reference stack, and the Day 1 integral. Unlock medians stay in the stated windows. If the sim misses, tune in the order given in §5.10.

---

## 0. Pitch, hook, competition

**Pitch.** You stand on a dock, skip a stone across a lake, and something rises from the last splash. Every bounce adds luck, and Perfect bounces in a row multiply it. The final splash rolls a sea creature with a rarity, sometimes a mutation, and rarely a Shiny or Huge variant. Creatures go into your glass aquarium and earn coins every second, including while you are offline. Coins buy flatter stones, stronger launchers, more tank slots and access to farther lakes with rarer creatures. Friends visit your aquarium and leave Shells on it. Everyone in the server sees the banner when someone pulls a Mythic, and a 15-bounce chain triggers a slow-motion camera that is ready to clip.

**Hook (store line):** *Skip a stone. Every bounce adds luck. Whatever rises from the splash is yours forever.*

**One-sentence loop:** Tap twice to skip a stone, catch what surfaces, put it in your tank and buy a better stone with the income.

### 0.1 Why we can beat the existing stone-skip games

The niche already exists (DIRECTION, checked 14 Dec 2026). We only know these games' names and CCU. Any loop described below is **inferred from the title and unverified**. Before Day 3 of the build, someone plays each one for 10 minutes and updates this table.

| Competitor | CCU (14 Dec 2026) | Likely loop [inferred from title] | Where it is weak | How Skip and Summon beats it |
|---|---|---|---|---|
| +1 Stone Skipping | ~414 | "+1" incremental: each action adds a stat | +1 games spike and then fade (+1 Speed Keyboard Escape −64% in Nov per research) | We have real skill (two meters with Perfect bounces), a collection of 30 creatures with mutations, passive income and visits. Those give reasons to return that a +1 counter does not |
| Skip Rocks For Eggs | ~225 | Skip → egg → hatch | Hatching adds a wait between the action and the reveal | The reveal happens at the last splash, with no hatch timer. The bounce counter and slow-mo give a clip in under 10 s |
| Skip a Lucky Rock | n/a | Luck-themed skip | Luck that the player can't see feels arbitrary | Luck is shown per bounce ("LUCK ×12.4"), and the player can see how a Perfect throw raises it |
| Skip Stones for Animals | ~14 | "[Verb] For Animals" frame | Late clone of the wave | We add co-op (Golden Tide), aquarium visits and gifting, plus a Saturday update calendar |
| Skip Stones to Summon Creatures | 0 | Same fantasy as ours | No players. Its name is close to ours | Our icon, thumbnails and description use different words, so Roblox's near-duplicate filter doesn't group us with it (§9.2). We also have more depth (§2–§8) |
| Skip a Stone! | n/a | Generic skip toy | Probably shallow | Our meta loop (lakes, index, aquarium) holds a 15+ min session |
| Skip Cast! | n/a | Skip and fishing hybrid | Unknown | We aim at clip quality and social features. The swappable pipeline (§2.8) lets us add a "cast" mode if the hybrid takes off |
| *Frame leaders:* Throw Food For Animals (peak 2.47M), Snipe For Animals (peak 1.17M), Fisch (30 min avg playtime) | | Meter → luck → reveal → pen income → farther biome | Throw and Snipe are a one-tap meter with no in-flight skill moment | The skip chain is a 3–8 s spectacle with rising pitch and a counter, and it rewards timing skill. Our social layer (visits, Shells, gifts, server luck) adds co-play |

**Our four edges:** (1) **Juice**: a counted chain, rising pitch per bounce, a slow-mo clip camera and a one-tap replay. (2) **Depth**: 7 rarities, 7 mutations, Shiny and Huge variants, 3 lakes, an index and per-lake luck caps. (3) **Social**: aquarium visits and Shells, safe gifting, a shared server Golden Tide meter, friend luck and global rare-catch banners. (4) **Live-ops**: a Saturday 15:00 UTC drop every week, a Blood Moon weekend every other weekend, and Experience Beta gates before going public.

---

## 1. The first 60 seconds

Rules: the first frame is gameplay, nothing pops up on join for new players, there is no text wall, and hints use arrows, pulses and a hand pointer. Throws 1–3 run with a meter speed of 0.5× and an onboarding assist (§2.9). Each beat logs an onboarding funnel step (§9.3).

| Time | What the player sees and does | System behaviour | Funnel step |
|---|---|---|---|
| 0–2 s | Spawn on the dock, stone in hand, pastel pond. Hand pointer + "Tap when the bar is in the green!". No popup. | Plot assigned before character spawn. Throw token issued at spawn. Only Pebble Pond, the hub and the player's plot are preloaded. | 1 `Spawned` |
| ~4 s | Throw 1 (assisted 6–8 skips, rising pitch). | Onboarding assist: at least 6 bounces, Uncommon. Server scores both taps from its clock (§14.5). | 2 `PowerLocked`, 3 `FirstThrow` |
| 7–9 s | Splash; **Bubble Toad** rises smiling; hold the cute beat 1 s. | | 4 `FirstCatch` |
| 9–10.5 s | **Turn**: cheeks puff, face splits, the throat mouth opens; violet ichor puff + scales (≤1.5 s); small camera punch; 3-layer cartoon chomp; card tag "TRUE FORM". | Server forces the turn on throw 1. The turn flag rides the reveal. | |
| 10.5–12 s | A **Spinefry** leaps from the splash; the toad snaps it; it pops into bubbles and scales. Toad relaxes, blinks. | Spinefry is monster prey, not a pet and not a paid spawn. | |
| ~12 s | Place in Aquarium prompt (unchanged); +150 Welcome Splash. | Tap-then-confirm. 150 coins granted once (`Onboarding`). | 5 `FirstPlace` |
| 13–15 s | Toad cute in the tank; one toothy yawn (mouth opens 0.5 s, closes). | "+2" income tick. Client predicts `incomePerSec`; server syncs every 5 s. | 6 `FirstIncome` |
| 15–24 s | Throw 2: a Common, cute, no turn (contrast). | Assist: at least 6 bounces. No turn. | |
| 25–34 s | Throw 3: guaranteed Rare **Dewfin Axolotl**, slow-mo teaser, **forced turn** (gill tendrils + petal face). | Assist forces the slow-mo camera. Server forces the turn on throw 3. | 7 `FirstRare` |
| 35–42 s | **Avatar beat**: Ripplejaw shadow circles the dock edge (telegraph 0.8 s; the fend ring shows but the scripted grab always lands once), grab → toss → ragdoll → violet ichor burst → hat pops into bubbles → respawn on the dock at ~1.5 s. Hint (≤8 words): "Murky water hides Ripplejaws. Tap to fend!" No loss. This is the only grab that can happen on the dock. | Fires 2.0 s after throw 3's reveal is dismissed or placed, or 6 s after the reveal if the player idles. Once per account (`Gore.HookSeen`). | |
| 42–50 s | Shop prompt, first stone purchase (unchanged). | Shop card: **"New stone! Flat Slate: 200. More skips, +20% luck"**. One tap buys and equips. **"Equipped: Flat Slate"**. | 8 `FirstUpgrade` |
| 50–60 s | Throw 4 with the new stone; Next-goal pill. Creature gore and avatar gore both seen. | Pill: **"Next: Willow Sling, 1,500 coins (throw farther!)"**. Cheapest unbought progression item. | |
| 1–3 min | Throws 5–20. Free 1.5× flight speed unlocks after throw 10 (**"Faster skips unlocked!"**). Slot 7 costs 500 at about 1:30 | | 9 `FirstSlot` |
| ~3 min | After a reveal ends (never mid-throw), the Day 1 login card appears: **"Day 1 reward: Lucky Bait ×2"** | First popup of the session | 10 `DailyClaimed` |
| 4–6 min | After the first Epic or better: the group prompt (**"Join the group for +5% luck"**) | Max one prompt per 5 min | 11 `SocialPrompt` |
| 6–10 min | First Legendary: server banner and the notification opt-in prompt (age-checked 16+, after a win) | | 12 `FirstLegendary` |
| ~30 min | Plinkwillow Lake unlocks (600K coins plus 6 Pebble Pond creatures in the index) | | 13 `Lake2Unlocked` |

---

## 2. Core loop, meta loop and the skip mechanic

### 2.1 Loops

**Skip:** Two meters, bounces and luck. No gore can fire during the player's own meter timing.

**Summon:** The creature rises cute from the splash.

**Turn:** After the catch, the server may show the true form, then the creature relaxes back to cute.

**Defend:** In Murky Water, Ripplejaw can grab only the player who triggered it. Fending it off pays coins; a failed fend loses nothing.

**Collect:** Place the catch in the tank. Turn-capable creatures sometimes snap a Spinefry into bubbles and scales.

Gore rules: docs/design/gore-v1.md (locked)

**Session loop (15–40 min):** claim offline income and the login reward → throw toward the next-goal pill (stone, launcher, slot, filter) → finish 3 dailies → hit the Shore in the current lake → save for the next lake → visit 2 aquariums and give Shells → join a Golden Tide.

**Meta loop (days–weeks):** unlock lakes 1→3 (later 6) → fill the 10-creature index of each lake → chase Mythic, Secret, Shiny and Huge → push the filter level and the tank slot count → climb the leaderboards (chain, income, rarest) → weekly events and Saturday content → rebirth "Tide Turn" (post-MVP, §5.11).

### 2.2 Input: two-tap meters

| Meter | Range | Sweep | Zones |
|---|---|---|---|
| **Power bar** | 0–100, ping-pong | Full cycle 0→100→0 = **1.8 s × launcher steadiness** (0.5× speed for throws 1–3) | Weak 0–39 · Good 40–74 · **Perfect 75–94** (green) · Overcharge 95–100 (red) |
| **Angle needle** | 0–45°, ping-pong | Full cycle = **1.6 s × launcher steadiness** | Plunk 0–4° and 41–45° · Bad 5–9° and 33–40° · Good 10–15° and 25–32° · **Perfect 16–24°** (green) |

- Each meter starts at a random phase offset chosen by the server (`token.seed`), so its position at any moment comes from the token.
- If the player hasn't tapped 12 s after the token was issued, the client auto-locks at the current values. This stops AFK players from stalling, and auto-locks never count as Perfect.
- Quality values: `pQ` = 1 for Perfect, 0.5 for Good, 0 for Weak or Overcharge. `aQ` = 1 for Perfect, 0.5 for Good, 0 for Bad. Plunk ends the throw after exactly 1 bounce.

Perfect window widths at steadiness 1.0: power 20 units of a 0.9 s half-cycle = **180 ms**, angle 8° of a 0.8 s half-cycle = **142 ms**. Better launchers slow the meters (§5.3). During throws 1–3 the windows double.

### 2.3 Bounce physics model (deterministic, server-side, `Util/SkipSim.luau`)

The model is a fake: a pure function of the inputs and a seeded server `Random`. There is no Roblox physics.

```
P      = power / 100
v0     = 10 × launcher.power × (0.6 + 0.4 × P) × weatherWind      -- studs/"tick"
r      = stone.retention × angleFactor × (Overcharge ? 0.85 : 1)
angleFactor: Perfect 1.00 · Good 0.97 · Bad 0.90 · Plunk → 1 bounce, stop
loop k = 1, 2, ...:
    bounce k happens at cumulative distance d_k = d_{k-1} + 2 × v_{k-1}
    if d_k ≥ 0.95 × lake.length → SHORE: clamp to lake.length, stop
    v_k = v_{k-1} × r × (1 + U(−0.01, 0.01))                       -- server RNG jitter
    stop when v_k < 2.0 or k = 60 (hard cap)
```

- **Bounce count without jitter:** `N = 1 + floor( ln(2 / v0) / ln(r) )`, limited by the Shore and by 60.
- **Distance:** `D = 2 × v0 × (1 − r^N) / (1 − r)`, capped at the lake length (the **lake distance cap**).
- **Raw distance** is the sum `d_k` along the bounces, with jitter off unless the row says otherwise. **Credited distance** is `lake.length` when a bounce first satisfies `d_k ≥ 0.95 × lake.length` (the loop stops and clamps). Otherwise the credited distance is the raw distance. Zone and luck use the credited distance.
- **Landing zone** from credited distance / `lake.length`, half-open: Near **[0, 0.40)** ×1.0, Mid **[0.40, 0.70)** ×1.5, Far **[0.70, 0.95)** ×2.5, **Shore [0.95, 1]** ×4.0 (banner **"SHORE SKIP!"**). A raw fraction of 0.39082 is Near. Stud marks are in §6.1.
- **Weather Wind** multiplies v0 by 1.10 (§6.4). The worked examples and the §5.2 bounce column use Clear weather (wind ×1).
- **Flight time** for animation and the server reward clock: `0.6 s + 0.18 s × N` at 1× speed (free 1.5× after throw 10, Turbo pass 2.5×). The next rewarded throw is accepted only at `flightEnd` (§14.5). A token requested 0.3 s earlier does not move `flightEnd`.
- **Wire distances** are whole studs, rounded half away from zero. The owner's result carries the credited landing and each bounce's raw distance (§14.3). Reward RNG stays on the server.

### 2.4 Perfect bounces and the chain

For each bounce k:

```
pPerfect_k = clamp(0.10 + 0.45 × aQ + 0.25 × pQ + stone.grip − 0.02 × (k − 1), 0.05, 0.95)
Bounce 1 is always Perfect when both meters were Perfect.
```

- **Chain** = consecutive Perfect bounces. The HUD shows "CHAIN 5" growing during flight. `C` = longest chain in the throw.
- A non-Perfect bounce resets the visible chain to 0. `C` keeps the best value.
- **Chain multiplier on luck:** `1.08^C` (C=5 → ×1.47, C=10 → ×2.16, C=15 → ×3.17).
- **Chain effect on mutations:** first-slot chance `p1 = min(35%, 20% × (1 + 0.03 × C))`. That is 20% at C = 0, **26% at C = 10**, and **35% at C = 25**. Rain ×1.25 applies before the cap (§3.4).
- **Clip moment:** the slow-mo camera (§7.5) fires when C ≥ 8, when N ≥ 15, or when the reveal is Legendary or better.

### 2.5 Luck formula

```
throwLuck = stone.luck × launcher.luck × zoneMult
          × (1 + 0.15 × N)          -- every bounce adds luck
          × (1 + 0.10 × Pf)         -- Pf = number of Perfect bounces
          × 1.08^C                  -- chain multiplier
boostMult = min(10, personalPotion × luckyBait × serverBoost × friendBoost × groupPerk × eventMult)
L         = min(lake.luckCap, throwLuck × boostMult)
```

Lake luck caps: Pebble Pond **50**, Mistwood **500**, Blinkfrost Lake **5,000**. Stacking rules are in §5.6.

**Worked examples** (bounce counts without jitter):

Jitter is off in all three rows. P is the power fraction. Pf and C in row C are fixture inputs for the luck product. Bounce count and distance come from the loop.

| Case | Inputs | v0 / r | N, raw distance, credited distance, zone | Pf, C | L |
|---|---|---|---|---|---|
| A. New player, Good/Good | Pebble (r .80, luck 1) + Hand (power 1), P=0.60, angleFactor 0.97 | 8.400 / 0.776 | 6 bounces, raw **58.623**, credited **58.623**, 58.623/150 = **0.39082** → Near ×1 | 2, 1 | 1 × 1 × 1 × 1.9 × 1.2 × 1.08 = **2.4624** (shown as 2.46) |
| B. Perfect/Perfect | Moonskipper (r .855, luck 1.8, grip .05) + Willow Sling (power 1.3, luck 1.1), P=**0.88**, angleFactor 1 | 12.376 / 0.855 | 12 bounces. Bounce 12 raw **144.652** ≥ 0.95×150 = **142.5**, so the loop stops. Credited distance **150**. Shore ×4 | 9, 7 | 1.98 × 4 × 2.8 × 1.9 × 1.713824 = 72.21 → **capped at 50** |
| C. Blinkfrost Lake, Perfect, Luck Potion | Aurora Shard (r .905, luck 4.0, grip .12) + Tide Cannon (power 2.8, luck 1.8), P=**0.88**, angleFactor 1 | 26.656 / 0.905 | 26 bounces, raw **519.303**, credited **519.303**, 519.303/650 = **0.7989** → Far ×2.5 | 16, 9 | 4.0 × 1.8 × 2.5 × 4.9 × 2.6 × 1.08^9 = **458.412**. ×2 potion = **916.823** (cap 5,000) |

A live-tap script can hit Perfect on both meters every throw (§14.5). The economy budget in §5.9 measures that cadence in catches, sale coins and shards per hour. It does not assume a luck multiple between Perfect and Good.

### 2.6 Odds from luck

Each rarity tier `t` has a base weight `w_t` and a luck exponent `e_t`:

```
w'_t = w_t × L^e_t ;  p_t = w'_t / Σ w'
e = Common 0 · Uncommon 0.5 · Rare 0.8 · Epic 1 · Legendary 1 · Mythic 1 · Secret 1
```

Higher luck shifts weight upward. Legendary, Mythic and Secret share one exponent, so their ratio stays 90 : 9 : 1 forever. At infinite luck the Mythic share tops out at 1.8% and the Secret share at 0.2%. That ceiling is a built-in inflation guard. The display table is §3.2. Paid-luck quotes use the same weights through the outcome calculator in §2.7.

### 2.7 Roll and reward

1. Pick the tier with weighted odds (fixed array order, never dictionary iteration).
2. Pick a creature within that tier in the current lake. Weights are equal, except the **Surging** creature of the current 2-hour rotation, which gets ×3 (§8.4).
3. Roll mutations (§3.4), then Shiny (1/200) and Huge (1/500, ×2 on a Shore skip, ×2 in Fog). The same function feeds income, the reveal's "1 in X", and every paid-luck quote.
4. **Room, then commit, then reveal.** `RequestToken` is refused while the bucket is full, after the auto-sell rule below has had one chance to free a slot. The server writes the creature into the bucket (or places it, if auto-place takes it) and updates the index in the same mutation, and only then sends `ThrowResult`. Place and Sell are later inventory actions on that uid. Closing the card leaves the creature in the bucket. There is no pending hold.
5. **Auto-sell before the token**, only when the bucket is already full: setting `Commons` sells the lowest-income unlocked, unplaced Common; `Commons + Uncommons` also sells Uncommons. Locked creatures and Mythic+ stay. If that sale does not free a slot, the token is refused (`BucketFull`). A full bucket of locked Epics blocks throwing until the player frees a slot.
6. **Outcome calculator** (`Util/Roll.outcomeOdds`) is the only source for paid-luck Details views (§10.4). It evaluates one stated throw quality (the reference row is Good/Good at P = 0.60 and angleFactor 0.97; a second row uses the player's last completed throw). Inputs are the current lake, that lake's luck cap, the current Surging weights, the current weather, and the boost queue after the purchase, including the ×10 boost cap. Each row is one final outcome: creature, mutation pair (none, one type, or two distinct types), and variant (None, Shiny, Huge, or Both). The percentages are the roll's own path, and they sum to 100%. A quote is recomputed when the lake, rotation, weather, queue or either cap changes. The purchase prompt sends the quote id the server just signed. The heading is **"If your next throw matches this quality"**. The throw that follows still uses the meters on that throw. If the purchase leaves post-cap L unchanged, the heading adds **"No change: luck is already at the cap"** and the table shows the current distribution.

### 2.8 Swappable action pipeline (data-driven)

The skip is one configuration of a four-stage pipeline. Every stage is a module with a typed interface, and the pipeline itself is data in `Config/Pipeline.luau`. To make "skip" into "cast" or "kick", we write one new Throw or Chain stage module and add one config entry. Roll and Reward don't change.

```luau
-- common/shared/Config/Pipeline.luau
return {
	Skip = {
		throw = "MeterThrow",     -- token + server-clock locks → ThrowState {power, angle, pQ, aQ}
		chain = "BounceChain",    -- ThrowState + gear + lake + rng → ChainResult
		roll = "LuckRoll",        -- ChainResult + boosts + lake pool + rng → RollResult
		reward = "CatchToAquarium", -- RollResult → creature record, quests, analytics, announcements
		params = { meterPowerPeriod = 1.8, meterAnglePeriod = 1.6, bounceHardCap = 60 },
	},
	-- Example of a future swap, no other code changes:
	-- Cast = { throw = "MeterThrow", chain = "ReelTension", roll = "LuckRoll", reward = "CatchToAquarium", params = {...} },
}
```

The `ChainResult` contract stays the same whatever the verb is, so luck, quests and leaderboards never need to know which verb produced it:

| Field | Type | Meaning for Skip |
|---|---|---|
| `steps` | int 0–60 | bounces N |
| `perfectSteps` | int | Pf |
| `bestChain` | int | C |
| `reachFrac` | number 0–1 | credited distance / lake.length |
| `landingStuds` | number | credited distance, whole studs on the wire |
| `zone` | enum Near/Mid/Far/Shore | from the credited fraction and the half-open cuts |
| `events` | array of `{tMs: number, distStuds: number, perfect: boolean}` | animation time, raw distance, perfect flag |
| `durationSec` | number | flight time at 1× |

### 2.9 Onboarding assist (server, `OnboardingService.assist`)

| Throw # (lifetime) | Floor | Forced result |
|---|---|---|
| 1 | N ≥ 6 | Tier = Uncommon (Bubble Toad) |
| 2 | N ≥ 6 | none |
| 3 | N ≥ 9 | Tier = Rare (Dewfin Axolotl), slow-mo camera forced |
| 4–10 | Perfect window ×1.5 | none |

The assist only adds bounces or fixes the tier. It never touches leaderboard stats: throws 1–3 are excluded from the chain and bounce records. Throws 1 and 3 set `ob = true` on the creature. Those two catches cannot be gifted (§7.2).

---

## 3. Creatures

### 3.1 Rarity tiers

| Tier | Base odds | 1 in X | Color (border, beam) | Income per tier at Pebble Pond (coins/s) | Reveal length | Announcement |
|---|---|---|---|---|---|---|
| Common | 60% | 1.67 | `#B9AFC9` | 1 | 1.0 s | none |
| Uncommon | 25% | 4 | `#6EE07A` | 2 | 1.2 s | none |
| Rare | 10% | 10 | `#3E7BD6` | 5 | 1.8 s | none |
| Epic | 4% | 25 | `#A45DE0` | 12 | 2.2 s | none |
| Legendary | 0.9% | 111 | `#F2B33D` | 40 | 3.5 s + slow-mo | server banner |
| Mythic | 0.09% | 1,111 | `#E23B4E` | 150 | 4.5 s + slow-mo + shake | server and global |
| Secret | 0.01% | 10,000 | `#1A1423` with an animated `#4FD1C5` edge | 750 | 6 s, cinematic | server and global |

The sum is exactly 100% (60 + 25 + 10 + 4 + 0.9 + 0.09 + 0.01), and a test asserts it. **Origin-lake income multiplier:** Pebble Pond ×1, Mistwood ×12, Blinkfrost Lake ×144. The multiplier is the lake stored on the catch (`lake`), captured when the throw is committed. Travel does not retarget it. A creature's own rate = tier income × origin-lake multiplier × mutation multipliers × Shiny × Huge (§3.5).

### 3.2 How luck shifts the odds (formula in §2.6)

| L | Common | Uncommon | Rare | Epic | Legendary | Mythic | Secret | Legendary 1 in X | Mythic 1 in X | Secret 1 in X |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 (base) | 60.00% | 25.00% | 10.00% | 4.00% | 0.900% | 0.0900% | 0.0100% | 111 | 1,111 | 10,000 |
| 5 | 33.87% | 31.56% | 20.46% | 11.29% | 2.540% | 0.2540% | 0.0282% | 39 | 394 | 3,543 |
| 20 | 15.72% | 29.29% | 28.78% | 20.96% | 4.716% | 0.4716% | 0.0524% | 21 | 212 | 1,908 |
| 40 | 9.85% | 25.95% | 31.39% | 26.26% | 5.908% | 0.5908% | 0.0656% | 17 | 169 | 1,523 |
| 100 | 4.97% | 20.69% | 32.95% | 33.11% | 7.450% | 0.7450% | 0.0828% | 13.4 | 134 | 1,208 |
| 1,000 | 0.72% | 9.45% | 30.04% | 47.83% | 10.76% | 1.0762% | 0.1196% | 9.3 | 93 | 836 |

Worked example, L = 20: the weights are Common 60, Uncommon 25×√20 = 111.8034, Rare 10×20^0.8 = 109.8561, Epic 80, Legendary 18, Mythic 1.8, Secret 0.2. They sum to 381.6595, so the Mythic chance is 1.8 / 381.6595 = 0.471625% (1 in 212.03, displayed 1 in 212).

**Display rule.** Percent cells round half away from zero at the decimals printed in that cell (Common–Epic 2 decimals, Legendary 3 decimals when the cell shows three, Mythic and Secret 4 decimals). "1 in X" is the nearest integer to `1/p`, half away from zero. At L = 1,000 the unrounded Mythic share is 1.076239%, so the cell is **1.0762%**. At L = 40 the unrounded Secret "1 in X" is 1,523.461, so the cell is **1 in 1,523**. Fixtures compare the unrounded `w / Σw` on their own, then check the displayed string at that precision (§5.9).

The reveal card shows the **base** "1 in X" of the exact outcome from §3.4–§3.5. The odds panel (§11.5) and every paid Details view (§2.7) show the current quote.

### 3.3 MVP roster: 30 creatures, 3 lakes

Every lake has 2 Common, 2 Uncommon, 2 Rare, 1 Epic, 1 Legendary, 1 Mythic and 1 Secret. Within a tier the weights are equal. Numeric wire IDs are fixed in config and never reused. All designs are original: no real-world mascots, franchises or look-alikes.

| ID | Name | Lake | Rarity | Base income/s | Look (for the modeler) |
|---|---|---|---|---|---|
| 101 | Mossback Minnow | Pebble Pond | Common | 1 | Tiny green fish with a moss tuft |
| 102 | Puddle Newt | Pebble Pond | Common | 1 | Orange newt, big eyes |
| 103 | Bubble Toad | Pebble Pond | Uncommon | 2 | Round toad that blows a bubble |
| 104 | Reedsnap Pike | Pebble Pond | Uncommon | 2 | Thin pike with reed-stripe fins |
| 105 | Dewfin Axolotl | Pebble Pond | Rare | 5 | Pale blue axolotl, dewdrop gills |
| 106 | Lilyshell Turtle | Pebble Pond | Rare | 5 | Turtle with a lily pad shell |
| 107 | Pondlight Koi | Pebble Pond | Epic | 12 | Koi with lantern-glow scales |
| 108 | Thunderbelly Toad | Pebble Pond | Legendary | 40 | Huge toad, storm-cloud belly, spark crown |
| 109 | Willowisp Serpent | Pebble Pond | Mythic | 150 | Wispy eel made of willow light |
| 110 | Mudcrown | Pebble Pond | Secret | 750 | Ancient carp with a crown of reeds and stones |
| 201 | Fogfin Perch | Plinkwillow Lake | Common | 12 | Grey perch with misty fins |
| 202 | Lantern Tadpole | Plinkwillow Lake | Common | 12 | Tadpole with a glowing tail bulb |
| 203 | Mistray | Plinkwillow Lake | Uncommon | 24 | Small ray that trails fog |
| 204 | Hollow Eel | Plinkwillow Lake | Uncommon | 24 | Eel with a bark-textured body |
| 205 | Barkclaw Crab | Plinkwillow Lake | Rare | 60 | Crab with a tree-bark shell, leaf claws |
| 206 | Glimmer Gar | Plinkwillow Lake | Rare | 60 | Long gar with firefly spots |
| 207 | Hush Jelly | Plinkwillow Lake | Epic | 144 | Silent ghost-white jellyfish |
| 208 | Stagfin Sturgeon | Plinkwillow Lake | Legendary | 480 | Sturgeon with antler fins |
| 209 | Moonveil Manta | Plinkwillow Lake | Mythic | 1,800 | Manta with a moon-phase pattern |
| 210 | The Fogwarden | Plinkwillow Lake | Secret | 9,000 | Lake-spirit whale wrapped in mist |
| 301 | Icicle Smelt | Blinkfrost Lake | Common | 144 | Clear icicle-shaped fish |
| 302 | Snowball Puffer | Blinkfrost Lake | Common | 144 | White puffer, snowball when inflated |
| 303 | Rime Seal | Blinkfrost Lake | Uncommon | 288 | Chubby seal pup with frost whiskers |
| 304 | Glint Char | Blinkfrost Lake | Uncommon | 288 | Char with mirror scales |
| 305 | Aurora Squid | Blinkfrost Lake | Rare | 720 | Squid with green-pink light bands |
| 306 | Shardshell Turtle | Blinkfrost Lake | Rare | 720 | Turtle with an ice-crystal shell |
| 307 | Prism Narwhal | Blinkfrost Lake | Epic | 1,728 | Narwhal with a prism horn |
| 308 | Bergback Orca | Blinkfrost Lake | Legendary | 5,760 | Orca carrying an iceberg on its back |
| 309 | Borealis Wyrm | Blinkfrost Lake | Mythic | 21,600 | Sea dragon made of aurora ribbons |
| 310 | Hoarfrost Titan | Blinkfrost Lake | Secret | 108,000 | Colossal frozen leviathan, glowing heart |

**Event creatures (Blood Moon, §6.3).** 901 Crimson Koi (Epic, tier income 12), 902 Bloodfin Shark (Legendary, 40), 903 Eclipse Serpent (Mythic, 150). They join whichever lake the player is throwing on. The catch stores that lake as `lake`, and income keeps using it after travel and after a gift. A Glacier catch of 901 pays 12 × 144 = **1,728/s** before mutations. A Pebble catch of the same species pays **12/s**.

### 3.4 Mutations

Two slots, ordinary types only in the default pool. **Slot 1 fills with probability `p1 = min(35%, 20% × (1 + 0.03 × C) × (Rain ? 1.25 : 1))`.** That is 20% at C = 0 with no rain, **26% at C = 10**, and **35% at C = 25**. If slot 1 filled, **slot 2 fills with probability 10%**.

| Mutation | Share of an ordinary draw | Unconditional at base (p1 = 20%, no second, no event) | Income multiplier | Visual |
|---|---|---|---|---|
| Glowing | 40% | 8.0% | ×1.5 | Soft emissive outline |
| Golden | 25% | 5.0% | ×2 | Gold material |
| Frosted | 15% | 3.0% | ×2.5 | Frost particles, pale tint |
| Crystal | 10% | 2.0% | ×3 | Glass material with refraction |
| Rainbow | 7.5% | 1.5% | ×5 | Cycling hue |
| Shadow | 2% | 0.4% | ×8 | Black body with a purple rim |
| Celestial | 0.5% | 0.1% | ×15 | Star particles, halo |
| Blood (Blood Moon phase) | event occupancy, not a replacement pool | 5% of catches, shared 10/11 on slot 1 and 1/11 on slot 2 | ×4 | Red glow |
| Festive (Frostival) | same occupancy rule, mutually exclusive with Blood | 5% of catches while Frostival is active | ×3 | Ornament lights |

**Draw**
- Ordinary shares sum to 100% (40 + 25 + 15 + 10 + 7.5 + 2 + 0.5). Walk that array in the order above.
- **Bounded second draw:** slot 2 samples the ordinary types that are still absent, weights renormalized, one draw. There is no rejection loop. If the eligible list is empty, slot 2 stays empty.
- **Event occupancy (5%).** While a Blood Moon phase or Frostival is active, roll one event check per catch at probability 0.05. On a hit, the catch has exactly one event mutation (Blood, or Festive). Place it on slot 1 with probability 10/11 and on slot 2 with probability 1/11, matching the 90/10 fill split. The other filled slot, if any, is an ordinary type drawn from the remaining list. Slot 1 is filled when the event lands on slot 2. The 10% second-slot roll is skipped when the event already filled slot 2. On a miss (95%), both slots use the ordinary rules only. The event type is never the only member of the pool, so a second slot always has an ordinary type left.
- Multipliers multiply (Rainbow + Shadow = ×40).
- The card names the event on the mutation: `Blood (Blood Moon)` or `Festive (Frostival)`.

**Expected multiplier at base** (C = 0, no rain, no event). One ordinary mutation averages 2.385 (0.40×1.5 + 0.25×2 + 0.15×2.5 + 0.10×3 + 0.075×5 + 0.02×8 + 0.005×15). Two distinct ordinary mutations, drawn by the bounded rule, average **5.975682**. With P(none) = 0.80, P(exactly one) = 0.18 and P(two) = 0.02:

```
0.80 × 1 + 0.18 × 2.385 + 0.02 × 5.975682
= 0.80 + 0.2 × (0.9 × 2.385 + 0.1 × 5.975682)
= 1.348814
```

Odds, income and the rarest-catch score all use this distribution.

### 3.5 Shiny and Huge variants

| Variant | Odds | Income | Visual | Modifiers |
|---|---|---|---|---|
| Shiny | 1 in 200 | ×3 | Alternate palette + sparkle trail | ×2 during Sunshower weather |
| Huge | 1 in 500 | ×5 | 2× scale in the tank and on the card | ×2 on a Shore skip, ×2 in Fog (they stack to ×4) |

Variants stack with each other and with mutations. **Full income formula for a creature:**

```
ownRate = tierIncome × originLakeMult × mut1 × mut2 × (shiny ? 3 : 1) × (huge ? 5 : 1)
aquariumIncome = Σ placed ownRate × (1 + 0.10 × filterLevel) × (2x Coins pass ? 2 : 1) × eventIncomeMult
sellValue = 30 × ownRate
```

`ownRate` includes the origin lake, both mutation multipliers, Shiny and Huge. It excludes the filter, the 2× Coins pass and `eventIncomeMult`. Sales use `sellValue` (§5.7, §5.9).

**Rarest Catch score** (leaderboard and reveal card) is `1 / P(exact outcome)` at base luck L = 1, C = 0, Clear weather, and a non-Shore zone, so potions and the throw that caught it do not change the score. The probability multiplies the base tier weight, the creature weight inside the tier, the mutation-slot path (including the 90% miss on slot 2 when there is one mutation), and the variant path (including the complementary miss).

Worked card: a non-Shiny Huge Mythic with only Golden, one creature in the tier. `0.0009 × 0.20 × 0.25 × 0.90 × 0.995 × 0.002 = 8.0595e-8`, which is **1 in 12,407,718** (about 1 in 12.41M). The factors are Mythic, slot 1 filled, Golden's share, no second mutation, not Shiny (199/200), and Huge (1/500).

---

## 4. Aquarium

### 4.1 Plots and tank

- 4 players per server, 4 plots at Pebble Pond. A plot = a dock + an aquarium house with one glass tank.
- **Tank slots:** start at **6**. Coins buy slots 7–24 (§5.4). The **+6 Slots** pass raises the cap to **30**.
- **Bucket (storage for unplaced creatures):** 50, or 150 with the Big Bucket pass. Locked creatures are never auto-sold.
- **Placement:** tap-then-confirm on every input. Select a creature (from the reveal or the Aquarium screen) → empty slots glow → tap a slot → **Confirm**. Swapping into an occupied slot moves the old creature to the bucket. **Remove** needs one confirm.
- **Auto-place** (setting, on by default after throw 20): a new catch replaces the lowest-income placed creature if it earns more, then shows "**Auto-placed: Pondlight Koi (+12/s)**". The replaced creature goes to the bucket.
- **Sell:** value = **30 × `ownRate`** (§3.5), which is 30 s of that creature's own rate. Bulk sell asks **"Sell 14 creatures for 1.2K?"** and needs a confirm. Locked and Mythic+ creatures are excluded from bulk sell unless the player ticks "Include Mythic+". Replacing a placed creature sells the removed one at the same rate when it leaves the tank for the bucket and the bucket then auto-sells it.

### 4.2 Passive income

- The server accrues `aquariumIncome` to coins at **1 Hz** for players who are present. The client shows a smooth counter (predicted from `incomePerSec` and the last sync, with a server sync every 5 s or on any change).
- Each placed creature emits a "+N" float on its own 1 s timer (pooled, max 12 floats visible).

### 4.3 Offline income

| Parameter | Value |
|---|---|
| Rate | **30%** of aquarium income at logout (temporary boosts excluded, 2x Coins pass included) |
| Base cap | **3 h** |
| Night Light upgrade | +45 min per level, 4 levels → **6 h** (costs §5.4) |
| Double Offline Cap pass | ×2 → 6 h base, **12 h** max |
| Minimum away time | 60 s |
| Claim | "Welcome back" card on join. Auto-claims after 30 s if ignored |

The cap is deliberately short (3–6 h). Two returns a day pay out more than one, and a day away pays the same as 6 h. That optimizes for **play days** (D2–7, D8–28), not one long return.

The server stores a nondecreasing **paid-through** timestamp with the coin balance, the logout rate and the logout entitlements (Night Light level, Double Offline Cap, 2× Coins). Each away interval is credited once from that snapshot. A pass bought while away applies on the next interval. Both the Claim button and the 30 s auto-claim move Pending into Coins in one mutation. The steps and the tests are in §14.7.

### 4.4 Upgrades (coins)

| Upgrade | Effect | Levels | Cost formula |
|---|---|---|---|
| Tank Slot | +1 slot | 7 → 24 | `500 × 2.2^(slot − 7)` |
| Filter | +10% aquarium income (additive) | 0 → 50 (×6.0) | `1,000 × 1.75^(L − 1)` for level L |
| Night Light | +45 min offline cap | 0 → 4 | 60K · 3M · 150M · 7.5B |

### 4.5 Decor (cosmetic coin sink)

- 6 decor spots per tank. Decor has **no income effect**. It adds **Style** points shown on visits and is a tie-breaker on the weekly Shells board.
- MVP set (12 items): Pebble Path 2K · Reed Clump 5K · Lily Pads 12K · Bubble Stone 40K · Sunken Rowboat 150K · Mossy Arch 600K · Lantern Post 2.5M · Mist Lamp 10M · Coral Fan 40M · Ice Pillar 200M · Aurora Crystal 1B · Golden Anchor 5B. Style = 1, 2, 3 … 12 points.
- Paid tank **themes** (cosmetic only, §10.3): Sunset Lagoon, Midnight Neon, Cozy Cabin.

### 4.6 Visiting and Shells (aquarium votes)

"Shells" are **in-game aquarium votes. They are not game likes and not favorites.** The UI never uses the words "like" or "favorite" for Shells.

- **Visit:** walk to any plot, or open **Visit** in the menu → list of players in the server with Aquarium Value and Style → **Go** teleports you to the front of their tank (5 s cooldown).
- **Give a Shell:** button at the tank. Rules:
  - 1 Shell per owner per voter per UTC day. Max **10** Shells given per voter per day. You can't Shell your own tank.
  - The voter's character must be within **30 studs** of the tank, and the server checks distance.
  - Counted toward boards only if the voter's account is **≥ 7 days old** and the voter has **≥ 15 min** total playtime. Other votes show in the tank's counter but don't count for the board.
  - Max **40 counted Shells** received per owner per day (stops alt farms).
  - Rate limit: 1 Shell request per 2 s.
- **What Shells give (cosmetic only):** tank trophies at 10 / 100 / 1,000 / 10,000 lifetime Shells (Bronze, Silver, Gold, Pearl plaque) and the weekly **Top Aquariums** board. Giving Shells counts for daily quests ("Give 3 Shells").
- Cross-server visits (view any player's tank from a snapshot) come later (Week 5, §8.6).

---

## 5. Progression and economy

### 5.1 Currencies

| Currency | Role | Sources | Sinks | Persists | Robux-buyable |
|---|---|---|---|---|---|
| **Coins** | Everything deterministic | Aquarium income, offline, quests, login, selling, codes, Coin Splash packs | Stones, launchers, slots, filter, Night Light, lakes, decor | Yes | Yes (packs), and only for players who may receive paid random items. The restricted starter pack grants no coins (§10.3) |
| **Lucky Bait** (item) | ×1.5 luck for 10 min, earned pool only | Login, quests, index milestones, codes, events | Use | Yes, cap 99 | **No** |
| **Luck Potion / Super Luck** | ×2 / ×3 luck for 15 min | Earned pool: quests, login day 3/6/7, events. Paid pool: dev products and the eligible Starter Pack | Use from the named pool | Yes, cap 99 per pool | Paid pool only (§10.4) |
| **Moon Shards** (event) | Blood Moon shop | 1 per throw during the event, +1 per 5 bounces, +5 per Blood mutation | `BuyEventOffer` at the server's price (§14.3) | Until 7 days after the event, then converted at 50 Shards → 1 earned Lucky Bait | **No** |
| **Shells** | Social score | Votes from other players | none (score) | Yes | No |

### 5.2 Stones (one-time purchase, equip the best)

| # | Stone | Cost | Shop gate | Retention r | Luck | Grip | Bounces at P = 0.88, Perfect angle, jitter off, Clear (launcher named) |
|---|---|---|---|---|---|---|---|---|
| 1 | Pebble | free | — | 0.800 | ×1.0 | 0.00 | **7** (Hand), raw 75.235 |
| 2 | Flat Slate | 200 | Pebble Pond | 0.820 | ×1.2 | 0.02 | **8** (Hand), raw 84.155 |
| 3 | River Disc | 3,000 | Pebble Pond | 0.840 | ×1.5 | 0.04 | 11 (Sling) |
| 4 | Moonskipper | 40,000 | Pebble Pond | 0.855 | ×1.8 | 0.05 | 12 (Sling) → Pebble Shore |
| 5 | Mist Agate | 1.5M | Mistwood | 0.870 | ×2.2 | 0.06 | 16 (Reed Rod) |
| 6 | Fogglass | 15M | Mistwood | 0.880 | ×2.6 | 0.08 | 19 (Catapult) → Mistwood Far |
| 7 | Frost Prism | 2B | Blinkfrost Lake | 0.895 | ×3.2 | 0.10 | 24 (Tide Cannon) |
| 8 | Aurora Shard | 20B | Blinkfrost Lake | 0.905 | ×4.0 | 0.12 | 26 (Tide Cannon) → Glacier Far |
| (later) | Comet Core | 2T | Ember Caldera | 0.915 | ×5.0 | 0.14 | |

Cosmetic stone skins (trails and splash effects) change the look only (§10.3).

### 5.3 Launchers (one-time purchase)

| Launcher | Cost | Shop gate | Power (v0 ×) | Luck | Steadiness (meter period ×; slower is easier) |
|---|---|---|---|---|---|
| Hand | free | — | 1.0 | ×1.00 | 1.00 |
| Willow Sling | 1,500 | Pebble Pond | 1.3 | ×1.10 | 1.10 |
| Reed Rod | 2.5M | Mistwood | 1.7 | ×1.25 | 1.20 |
| Copper Catapult | 30M | Mistwood | 2.2 | ×1.50 | 1.30 |
| Tide Cannon | 8B | Blinkfrost Lake | 2.8 | ×1.80 | 1.45 |
| (later) Star Trebuchet | 5T | Ember Caldera | 3.6 | ×2.20 | 1.60 |

### 5.4 Upgrade cost tables

**Tank slots** `500 × 2.2^(slot − 7)` (canonical formula, rounded to 3 significant figures for display):

| Slot | 7 | 8 | 9 | 10 | 12 | 14 | 16 | 18 | 20 | 22 | 24 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Cost | 500 | 1,100 | 2,420 | 5,320 | 25.8K | 125K | 604K | 2.92M | 14.1M | 68.4M | 331M |

**Filter** `1,000 × 1.75^(L − 1)`, +10% income per level:

| Level | 1 | 5 | 10 | 15 | 20 | 25 | 30 | 40 | 50 |
|---|---|---|---|---|---|---|---|---|---|
| Cost | 1,000 | 9.38K | 154K | 2.53M | 41.5M | 680M | 11.2B | 3.0T | 811T |
| Income mult | ×1.1 | ×1.5 | ×2.0 | ×2.5 | ×3.0 | ×3.5 | ×4.0 | ×5.0 | ×6.0 |

**Charged cost** is the formula rounded to the nearest coin, half to even, after the multiply. The table above is a 3-significant-figure display and is not the charge. Tests sum the charged coins.

Slots 7–14 charged: 500 + 1,100 + 2,420 + 5,324 + 11,713 + 25,768 + 56,690 + 124,718 = **228,233**.

Filters 1–8 charged: 1,000 + 1,750 + 3,062 + 5,359 + 9,379 + 16,413 + 28,723 + 50,265 = **115,951**. (Level 3 is 3,062.5 → 3,062.)

**Night Light** charged prices, four levels, no formula: **60,000 · 3,000,000 · 150,000,000 · 7,500,000,000**.

### 5.5 Lakes and unlock gates

| Lake | Length (distance cap) | Luck cap | Income mult | Unlock cost | Extra gate |
|---|---|---|---|---|---|
| 1 Pebble Pond | 150 studs | 50 | ×1 | free | — |
| 2 Plinkwillow Lake | 350 studs | 500 | ×12 | **600K** | 6 of 10 Pebble Pond creatures in the index |
| 3 Blinkfrost Lake | 650 studs | 5,000 | ×144 | **350M** | 6 of 10 Mistwood creatures in the index |
| 4 Ember Caldera (later) | 1,100 | 50,000 | ×1,728 | 750B | 6 of 10 Glacier |
| 5 Coral Lagoon (later) | 1,600 | 500,000 | ×20,736 | 750T | 6 of 10 Ember |
| 6 Starfall Abyss (later) | 2,200 | 5,000,000 | ×248,832 | 750Qa | 6 of 10 Coral |

An unlocked lake stays unlocked. Players can switch lakes at any time from the Lakes map. A gifted creature is accepted only when the recipient has unlocked its stored origin lake (§7.2). One base Glacier Common (Icicle Smelt) pays **144/s**, against the minute-1 tank of **8/s**, so the lake gate is what stops that gift from funding a new account.

### 5.6 Luck boosts and the stacking rule

| Boost | Effect | Duration | Source |
|---|---|---|---|
| Lucky Bait | ×1.5 | 10 min | Earned pool only (login, quests, index, codes, events) |
| Luck Potion | ×2 | 15 min | Paid pool: Robux 39 R$. Earned pool: quests, login. Separate stacks and timers |
| Super Luck | ×3 | 15 min | Paid pool: Robux 99 R$. Earned pool: login day 6/7, weekly all-clear |
| Golden Tide (server) | ×2 for every thrower | 3 min | Shared meter filled by throws (§7.6). Free. Applies on a restricted thrower's roll |
| Server Luck | ×2 for throwers who may receive paid luck | 10 min | Robux 199 R$. Checked per thrower, including late joiners (§10.4) |
| Friend Luck | +10% per friend in the server, max +30% | while present | Free |
| Group perk | +5% | permanent | Joining the group |
| Event (Blood Moon phase) | ×1.5 | 20 min phase | Event |

**Stacking rule (one place in code, `Util/Luck.boostMult`):**
- Earned and paid potions are separate inventories and separate active timers (§14.4). They do not share a counter.
- Within one pool, potions don't stack with each other. The highest active eligible potion applies, and a lower timer pauses.
- A paid timer pauses while that player is restricted or the policy lookup has failed. The earned timer keeps running.
- Lucky Bait stacks multiplicatively with the eligible potion.
- Golden Tide and Server Luck don't stack. For a thrower who may receive paid luck, the higher one applies and the other queues. For a thrower who may not, Server Luck is omitted and Golden Tide still applies.
- Friend, group and event boosts multiply.
- **Total boostMult is capped at ×10**, and the final L is still capped by the lake's luck cap. A ×2 purchase at either cap shows no odds change in Details (§2.7).
- Luck never changes onboarding guarantees or anything outside §2.6.
- Boost timers count down only while the player is online, and a paid timer counts down only while it is eligible.

### 5.7 Sources and sinks

| Flow | Type | Approximate share of a Day 3 player's daily coins | Notes |
|---|---|---|---|
| Aquarium income (online) | Source | 35% | 1 Hz accrual |
| Offline income | Source | 50% | 30%, 3–6 h cap |
| Quests and login (minutes of income) | Source | 10% | Scales with income, so it stays relevant |
| Selling | Source | 3% of gross sources on the Day 3 reference path | 30 × `ownRate` per creature sold. Gross sources = online aquarium + offline claims + quest and login coins + sales + codes (§5.9) |
| Coin Splash packs | Source (paid) | — | 20 min / 2 h / 8 h of income |
| Codes | Source | <2% | |
| Stones and launchers | Sink | 15% | One-time, gated by lake |
| Tank slots | Sink | 20% | Geometric, ×2.2 |
| Filter | Sink | 35% | Geometric ×1.75, 50 levels, the endless sink |
| Night Light | Sink | 3% | 4 levels |
| Lake unlocks | Sink | 25% | Lumpy milestone |
| Decor | Sink | 2% | Cosmetic |

### 5.8 Income targets and the day model

**Day model (free player).** Clear weather, no potions, no friends, no group, no Golden Tide, and no Surging rotation. Every creature in the thrown tier has weight 1. The ×3 Surging weight is checked on the roll, including a distinct-species gate where a duplicate does not count and the sixth species opens the lake. One throw every **8.0 s**. Skill mix **45% Perfect / 45% Good / 10% Bad** on each meter, independent. Perfect power fixture P = 0.88, Good P = 0.60, Bad P = 0.20. Angle factors 1.00 / 0.97 / 0.90.

**Sessions.** Day 1 is 30 min, one offline claim, then 30 min (60 min active). Days 2–7 are 37.5 min active each, split 18.75 / 18.75, with a claim at the start of the day and a claim between the sessions. End of Day 3 is 60 + 2 × 37.5 = **135 min**. End of Day 7 is 60 + 6 × 37.5 = **285 min**. Each claim in this hand budget is a full **3 h** at 30% of the logout rate (base cap, Double Offline Cap off).

**Starting funds:** **150** Welcome Splash. Nothing else.

**Greedy buyer.** After every coin change, buy the cheapest of: the next stone whose lake is unlocked, the next launcher whose lake is unlocked, the next slot (cap 24), the next filter (cap 50), the next Night Light (cap 4), and the next lake only when that lake's 6-species index gate is already met. Tie-break: stone, launcher, slot, filter, Night Light, lake. The buyer never buys decor and never skips a tier.

**Quest and login coins the sim pays, and this hand budget does not.** Three dailies every active day: 40 throws (10 min), 10 Perfect/Perfect (10 min), 8 Rare or better (10 min). Each pays `max(100, aquariumIncome × 60 × minutes)` when it completes, temporary boosts excluded. The all-clear pays a Luck Potion, not coins. Login coins, same formula, after the morning claim: Day 2 = 15 min, Day 4 = 30 min, Day 7 = 60 min. Other login days pay items. Leaving them out of the sums below makes the coin totals a lower bound.

| Checkpoint | Cumulative active | Ending income/s | Coins/hour at that rate | State (greedy sim median) |
|---|---|---|---|---|
| Minute 1 | 1 min | **32** | 115,200 | Pebble Pond, Flat Slate, Hand, 7 slots, filter 0. Median income 31.50/s |
| Minute 5 | 5 min | **370** | 1,332,000 | Pebble Pond, River Disc, Willow Sling, 12 slots, filter 7. Median income 373/s |
| Minute 30 | 30 min | **7,200** | 25,920,000 | Plinkwillow Lake, Moonskipper, Willow Sling, 17 slots, filter 13, Night Light 1. Median income 7,186/s |
| Day 1 end | 60 min | **45,600** | 164,160,000 | Reference stack below. Sim median 43,251/s is inside the ±25% band |
| Day 3 | 135 min | **445,000** | 1,602,000,000 | Blinkfrost Lake, Fogglass, Copper Catapult, 24 slots, filter 23, Night Light 3. Median income 444,539/s |
| Day 7 | 285 min | **2,600,000** | 9,360,000,000 | Blinkfrost Lake, Frost Prism, Tide Cannon, 24 slots, filter 31, Night Light 4. Median income 2,607,502/s |

**Reference stack at 45,600/s (16 placed, filter 15 = ×2.5, no mutations):** 8 × Moonveil Manta (1,800) = 14,400, plus 8 × Stagfin Sturgeon (480) = 3,840. Raw **18,240** × 2.5 = **45,600**. Day 7 replaces the lake multiplier only: 45,600 × (144/12) = **547,200**.

**Minute-5 cost.** Flat Slate 200 + Willow Sling 1,500 + River Disc 3,000 + slots 7–9 (500 + 1,100 + 2,420 = 4,020) + filters 1–4 (1,000 + 1,750 + 3,062 + 5,359 = 11,171) = **19,891**. A linear ramp from 8/s to 150/s over 300 s averages 79/s and earns 23,700. With the 150 start, that is 23,850 against 19,891.

**Minute-30 cost.** Slots 7–14 **228,233** + filters 1–8 **115,951** + Mistwood **600,000** + Moonskipper **40,000** + Willow Sling **1,500** = **985,684**. Flat Slate 200 + River Disc 3,000 bring the set to **988,884**. Net of the 150 start, the player earns **988,734** in 1,800 s, which is **549.30 coins/s** average. The 985,684 subtotal alone is 985,684 / 1,800 = **547.60 coins/s** (about 548). A linear ramp from 8/s to 1,600/s averages 804/s and earns **1,447,200**, which covers 988,884 with the 150 start (surplus **458,466**). Holding 1,600/s for the whole half hour would describe a different budget; the ramp is the budget.

**Day 1 integral, linear pieces.**

| Piece | Arithmetic | Coins |
|---|---|---|
| 0–30 min, 8/s → 1,600/s | 804 × 1,800 | 1,447,200 |
| Offline claim at 1,600/s | 1,600 × 10,800 × 0.30 | 5,184,000 |
| 30–60 min, 1,600/s → 45,600/s | 23,600 × 1,800 | 42,480,000 |
| Earned | | **49,111,200** |
| Plus start | | **49,111,350** |

Day 1 also buys slots 15–16 (274,379 + 603,635 = **878,014**), filters 9–15 (**5,778,063**), Mist Agate **1,500,000** and Reed Rod **2,500,000**. Those extras are **10,656,077**. All Day 1 purchases are 988,884 + 10,656,077 = **11,644,961**. Carry into Day 2: 49,111,350 − 11,644,961 = **37,466,389**.

**Why 20,000/s does not buy Glacier.** Days 2 and 3 at a flat rate R, with 2,250 s active and two full 3 h claims, pay `R × (2,250 + 6,480) = R × 8,730` per day, and `R × 17,460` over two days. At 20,000/s that is **349,200,000**, which is **800,000** short of 350,000,000 as earnings from a zero balance. The Day 1 ending rate is **45,600/s** so the same two days pay 45,600 × 17,460 = **796,176,000**.

**Day 3 purchases from that pool.** Carry 37,466,389 + two-day earnings 796,176,000 = **833,642,389**. Glacier 350,000,000 + Fogglass 15,000,000 + Catapult 30,000,000 = **395,000,000**. Left over: **438,642,389**. Quest coins are still extra. This integral is the reference-tank check. The greedy buyer spends the cheaper filters, slots and Night Lights before the lake, so the unlock price is what puts the sim median on the Day 2.5 boundary (the day-3 mid-claim) with more than half the seeds in by Day 3 logout. The 45,600/s figure is the frozen Mistwood stack the farming rows hold.

**Frozen-stack continuation, not the Day 7 checkpoint.** One day at 547,200/s with the same two claims is 547,200 × 8,730 = **4,777,056,000**. Tide Cannon costs 8,000,000,000 / 4,777,056,000 = **1.67 days**. Aurora Shard costs 20,000,000,000 / 4,777,056,000 = **4.19 days**. Counted from the start of Day 4, 1.67 days lands during **Day 5** and 4.19 days lands during **Day 8**.

**Time to milestones (targets):**

| Milestone | Target |
|---|---|
| First skip / first catch / first placement / first income | 0:04 / 0:09 / 0:11 / 0:13 |
| First stone (Flat Slate) | 0:45–0:55 |
| Slot 7 / Willow Sling / River Disc | ~1:30 / ~2:30 / ~3:30 |
| First Legendary | 6–10 min |
| Moonskipper and first Pebble Shore skip | 10–12 min |
| Mistwood unlocked | 28–35 min (session 1). Median inside 22–45 min. Share by 35 min ≥ 50% |
| First Mythic | Day 1–2 (≈250–400 throws at L ≈ 20–50) |
| Blinkfrost Lake unlocked | Day 3. Median between Day 2.5 and Day 4. Share by the end of Day 3 ≥ 50% |
| Pebble Pond index 10/10 (Secret, 1 in 1,431 at L = 50) | Day 4–10, an optional chase |
| Tide Cannon / Aurora Shard | Day 5 / Day 8, on the flat 547,200/s continuation above |
| Lake 4 (post-MVP) | Day 12–16 |

### 5.9 Simulation and tests (required before the economy is final)

- `tests/econ/Curves.luau`: charged slot and filter steps, half to even. Assert slots 7–14 sum to **228,233** and filters 1–8 sum to **115,951**. Assert the four Night Light prices **60,000, 3,000,000, 150,000,000, 7,500,000,000**.
- `tests/econ/Odds.luau`: base tier weights sum to 100. Ordinary mutation shares sum to 100. Unrounded `w/Σw` is asserted on its own at L = 1, 5, 20, 40, 50, 100, 500, 1,000 and 5,000. Each §3.2 cell is then checked as a display string at that cell's decimals (L = 1,000 Mythic displays `1.0762%`; L = 40 Secret displays `1 in 1,523`). The base mutation mean is **1.348814**. The Huge Golden non-Shiny Mythic product is **8.0595e-8** (1 in 12,407,718). Monte Carlo over 1e6 rolls stays within ±3σ. Weighted picks walk a fixed array.
- `tests/econ/DayModel.luau` (Lune): pure function over Config, seeds **1 through 200**. Each seed runs the sessions, the 8.0 s throw, the skill mix, server physics with jitter, the §3.4 mutation draw, the 6-species gate, sales at `30 × ownRate` when a replaced creature is sold, and the greedy buyer **including Night Light**. It records the coin balance, the tank rate and which gates are met. Assert median ending income/s at each §5.8 checkpoint within **±25%**. Assert median Mistwood unlock in **22–45 min** and median Glacier unlock from **Day 2.5 to Day 4**. Assert the share with Mistwood by 35 min and the share with Glacier by the end of Day 3 are each **≥ 50%**. Assert median earnings by minute 30 are **≥ 988,884**. Print p10, p50 and p90 unlock times. On the Day 3 median seed, active aquarium coins are at least 20% of that day's gross sources. Two 3 h claims at 30% are 6,480 s of income against 2,250 s online (25.8% before quests, about 21% once the three 10-minute quests are in the gross), so a flat day cannot hold 35%.
- `tests/econ/Farming.luau`: freeze the Day 1 reference stack (same creatures, filter 15, no further purchases). Report coins per hour and per day for five rows, plus catches per hour and Blood Moon shards per hour. **Free manual:** 8.0 s cycle, skill mix, boosts off. That row is the 6× denominator (active coins only: tank income + sales). **Free perfect automation:** live taps, every throw Perfect/Perfect, next reward only at `flightEnd` (§14.5). **Paid Auto/Turbo:** Auto Skip at Good/Good, Turbo 2.5× flight, 2× Coins on tank income only, ×10 luck on the rolls. **Full-bucket sale:** the same cycles with every catch sold at `30 × ownRate`, including a catch that never fits in the tank. **Matched-gear tank:** aquarium income alone at the frozen stack, so the sale rows can be compared with it. Paid active coins / free-manual active coins ≤ **6**. The Day 3 sim reports sale coins / gross sources, and that share is **≤ 3%**. Gross sources are online aquarium + offline claims + quest and login coins + sales + codes.

**Cadence fixture the farming test must hit before it uses a sampled N.** Flight at 1× is `0.6 + 0.18 × N`. At N = 12 and free 1.5× speed, flight is 2.76 / 1.5 = **1.84 s**, so 3,600 / 1.84 = **1,956.52 throws/hour**, against **450** throws/hour on the 8.0 s cycle (ratio **4.348**). The 0.3 s token prefetch is not subtracted. Shards on the 8.0 s cycle with 6 bounces and no Blood proc: 450 × (1 + 6/5) = **990 shards/hour** during a Blood Moon phase. A Blood proc adds 5 shards and is counted on top.

### 5.10 Inflation controls and tuning order

- **Controls:** per-lake luck caps. The Legendary+ share is bounded by the shared exponent. Slot (×2.2) and filter (×1.75) costs are geometric. Offline pays 30% with a cap of 3–6 h. Sell value is 30 × `ownRate`. Coin packs are hidden from restricted players, and the restricted starter pack pays no coins (§10.3). The boost cap is ×10. Event currency expires into earned Lucky Bait, not coins. Gifts require the recipient's lake unlock (§7.2). Prices step ×12–×1,000 per lake.
- **Tuning order (from the economy method):** (1) the lake income multiplier (×12) and tier incomes, (2) quest and login minute values, (3) prices (lake unlock, then stones and launchers), (4) structural values last: luck caps, offline rate and cap, exponents.
- **Self-funding loops checked:** a sale returns 30 s of a creature that cost nothing to catch, so the sale does not repay a purchase. Coin Splash scales with income and buys deterministic gear for players who may receive paid random items. A gift moves a creature under a new local uid and does not mint a second copy (§14.5).

### 5.11 Rebirth "Tide Turn" (post-MVP, Week 7)

- **Requirement:** Blinkfrost Lake unlocked and 25B lifetime coins.
- **Resets:** coins, stones (back to Pebble), launchers (back to Hand), slots (back to 6 + pass), filter, Night Light, lakes (back to Pebble Pond), and all creatures except **3 Keepers** chosen by the player.
- **Keeps:** index, cosmetics, Shells, items, quests, leaderboard records.
- **Reward:** +1 Tide Star. Each Tide Star gives **+25% income and +10% throw luck** (additive, cap 10 stars), and 3 Stars unlock an exclusive cosmetic splash. Tide Stars also raise every lake's luck cap by 10%.

---

## 6. Lakes

### 6.1 MVP lakes

| Lake | Length | Look | Zones (studs) | Pool | Unlock |
|---|---|---|---|---|---|
| **Pebble Pond** | 150 | Sunny meadow pond. Studded grass, dirt paths, wooden docks, reeds, lily pads. The hub and all 4 plots are here | Near [0, 60) · Mid [60, 105) · Far [105, 142.5) · Shore ≥ 142.5 | IDs 101–110 | Start |
| **Plinkwillow Lake** | 350 | Foggy pine forest, lanterns on posts, still dark water, studded ground and docks | Near [0, 140) · Mid [140, 245) · Far [245, 332.5) · Shore ≥ 332.5 | IDs 201–210 | 600K + 6/10 Pebble Pond |
| **Blinkfrost Lake** | 650 | Frozen mirror lake, studded snow and ice cliffs, aurora sky | Near [0, 260) · Mid [260, 455) · Far [455, 617.5) · Shore ≥ 617.5 | IDs 301–310 | 350M + 6/10 Mistwood |

Each lake has 4 docks, one per plot index, so players throw side by side and see each other's stones (§7.7). Distant zones are marked with buoy rings in the zone colors (white, blue, gold, rainbow at the Shore), so the player can see where the stone needs to land.

**Hub layout (Pebble Pond).** This is the map layout for the 4 plots in §4.1. The player spawns on their own dock, facing the water, and the first skip is within 10 s (§1). The aquarium tank stands 10 studs behind that dock. The 4 aquarium houses sit in one row on the land side of the dock line. Glass fronts stay on one line so every tank is the same 10 studs behind its dock. Each house faces the pond and the neighbouring docks. There are no plots at Mistwood or Glacier: those lakes have 4 side-by-side docks, a return gate to Pebble Pond, and one Longest Chain board. Players come back to the hub to see tanks.

**In the world, at the hub.** Physical stalls for **Stones**, **Launchers** and **Tank** open the Shop UI. They sit on the back edge of the hub, with the shop building's center within 60 studs of every dock. Four leaderboards (§7.4) and an event board (next Saturday 15:00 UTC update, Blood Moon Weekend, Golden Tide) stand with them. Each house has a name sign `{DisplayName}'s Aquarium` (§11.3), a floating income badge in the `+1.3K/s` form, and an upgrade sign showing the next slot and Filter price (first prices 500 and 1,000, §5.4). Plinkwillow Lake and Blinkfrost Lake gates are visible from the docks, show the §11.3 unlock line (`600K` + 6/10 Pebble Pond, `350M` + 6/10 Plinkwillow Lake), and stay dim with a barrier until that player unlocks them. A Golden Tide gauge at the dock line shows the same count as the HUD (§7.6). The tank is the tallest thing on the plot: the roof is open in the center so a Huge creature (2× scale, §3.5) rises above the roof and reads from other docks.

**Construction.** The 3D world uses the stud style in §11.6. Structures, ground, props and signs are Plastic with stud MaterialVariants on all faces. Water is smooth and has no studs. `Lighting.Technology = ShadowMap`. Neon is only a thin trim. Per-lake colors (hex) and the matching lighting:

| Lake | Ground | Docks | Water | ClockTime / Brightness |
|---|---|---|---|---|
| Pebble Pond | Grass `#6CCB4A`, light `#7FD657`; path `#C9A06A` | `#B07A45`, posts `#8A5A32` | `#3FB6D9`, Transparency 0.35, Reflectance 0.1 | 14 / 2.5 |
| Plinkwillow Lake | Moss `#3F6B4A`, `#35593E`; path `#6E6258` | `#6B5544` | `#1F4A55`, Transparency 0.25, Reflectance 0.2 | 17.2 / 1.6 |
| Blinkfrost Lake | Snow `#E8F1F8`, shade `#C9D9EA`; ice `#9FD3EE`, `#7FBDE0` | `#8C7A6B` | `#6FC3E6`, Transparency 0.15, Reflectance 0.45 | 20.5 / 1.8 |

House walls `#F1E3C4`, roofs `#D8654A`, tank glass `#BFE9F2` at Transparency 0.6. Mythic red and Legendary gold are not large surfaces; Far buoys may use gold `#F2B33D` because they are small zone markers. Full Atmosphere, Bloom, ColorCorrection and part sizes are in `docs/STUDIO_TODO.md` (the values from `docs/map-design-research.md` §5.2). Map instance names for the future `PlotService` and `LakeService` live in that file. No current script reads them.

### 6.2 Later lakes (Weeks 4, 8 and later)

| Lake | Length | Theme | Pool | Unlock |
|---|---|---|---|---|
| Ember Caldera | 1,100 | Lava lake, obsidian stones skip on magma crust | 10 new, ×1,728 | 750B + 6/10 Glacier |
| Coral Lagoon | 1,600 | Tropical reef lagoon | 10 new, ×20,736 | 750T + 6/10 Ember |
| Starfall Abyss | 2,200 | Cosmic lake that reflects space | 10 new, ×248,832 | 750Qa + 6/10 Coral |

### 6.3 Events

| Event | When | Mechanics | Rewards (all earnable free) |
|---|---|---|---|
| **Blood Moon Weekend** | Every other weekend, Fri 18:00 UTC → Sun 22:00 UTC. A **Blood Moon phase** runs for the first 20 min of every even UTC hour | During phases: red sky and water, ×1.5 luck for everyone, Blood mutation (×4) at 5%, and event creatures 901–903 join every lake's pool at Epic/Legendary/Mythic weight × 0.5 | Moon Shards (§5.1) → event shop: Ichor Trail 300, Crimson Tank theme 600, Lucky Bait 50, Eclipse Splash 1,200. Free track milestones at 200/600/1,500 Shards |
| **Golden Tide (live admin event)** | Announced 1–7 days ahead, Saturdays after the update, 30 min | Devs trigger ×3 server luck in every server plus a global "Golden Tide" banner | Update-gift Lucky Bait ×3 |
| **Frostival** (holiday) | 2 weeks in winter | Festive mutation (×3), Snow Skipper cosmetic stone, a holiday creature | Event shop |
| **Leviathan Rising** (co-op, Week 8) | Hourly at :30 for 10 min | Server goal: 1,500 throws in 10 min. On success, everyone in the server gets 1 guaranteed Epic+ roll and a 1 in 50 chance at the event Leviathan | Event creature, trophy |

Event schedules live in `Config/Events.luau` as UTC windows, so the server can tell whether an event is active from the UTC clock alone, with no DataStore reads.

The hub event board lists the next Saturday 15:00 UTC update, Blood Moon Weekend and Golden Tide. Blood Moon's red sky and water is a lighting preset. It does not recolor the meadow parts. The Golden Tide gauge is the physical form of the §7.6 meter.

### 6.4 Weather (server-wide, every 20 min)

| Weather | Weight | Effect | Banner text |
|---|---|---|---|
| Clear | 40 | none | — |
| Rain | 20 | Mutation chance ×1.25 | **"Rain! More mutations for 20 min."** |
| Wind | 20 | v0 ×1.10 (farther skips) | **"Tailwind! Stones fly farther."** |
| Fog | 15 | Huge chance ×2 | **"Fog rolls in… Huge creatures stir."** |
| Sunshower | 5 | Shiny chance ×2 | **"Sunshower! Shinies are out."** |

The weather sequence comes from a hash of the 20-min slot index and a fixed salt, so every server shows the same weather at the same time. That gives players a shared, clippable reason to come back.

`WorldService` switches a Configuration under `Lighting.Presets`, one folder per lake, named with the weather names in the table. Fog must leave the Near and Mid buoy rings readable: `FogStart` stays past that lake's Mid stud, and `FogEnd` stays past the Shore buoy. Rain, Wind and Sunshower use the lake's Clear lighting until a later art pass.

---

## 7. Social and viral

### 7.1 Aquarium visits and Shells
See §4.6. In-world: a **Shell** button floats above each occupied tank for visitors. Owners get a toast: **"Mika gave your aquarium a Shell! 🐚"**

### 7.2 Gifting (one-way, anti-scam, anti-alt)

| Rule | Value |
|---|---|
| Who | Both players **in the same server** and **Roblox friends** (`IsFriendsWith`, checked on the server) |
| Account age | Sender ≥ 30 days, receiver ≥ 7 days |
| Playtime | Both ≥ 2 h in Skip and Summon |
| Daily limits | Send 5 per day. Receive 3 per day |
| Item limits | Placed creatures can't be gifted (remove first). Locked creatures can't be gifted. `ob = true` catches (throws 1 and 3) can't be gifted. A creature received as a gift can't be gifted on for 7 days. Mythic+ gifts need both players ≥ 14 days in game. The recipient must have **unlocked `record.lake`** |
| Flow | Sender: select → **Gift** → choose friend → 3-second **hold-to-confirm** with the text **"Gifts are one-way. You will not get anything back."** → receiver gets a prompt **Accept / Decline** (expires in 60 s) |
| Transfer id | Server mints `transferId` before the offer. Saves are separate and retries are safe (§14.5). The in-memory pair lock does not replace the saves |
| Delivery uid | The recipient's `NextUid`. The sender's uid is never inserted, so it cannot overwrite a catch the recipient already owns |
| Tags | Gifted creatures show a 🎁 tag. They **don't count for Rarest Catch**. Income uses the stored origin lake. Original catcher's name stays on the card |
| Policy | Re-checked on the sender and the recipient at accept. Gifting is off if either has `IsPaidItemTradingAllowed == false`, or if the lookup fails (fail closed) |
| Abuse logging | Each gift is logged: transferId, sender, receiver, creature, origin lake, oneInX. More than 3 gifts per day from new-ish accounts to one receiver is flagged |

There is no trading in the MVP. Trading may come once escrow and anti-dupe have been through a review (research trap #5).

### 7.3 Server and global announcements

| Trigger | Where | Text |
|---|---|---|
| Legendary, or any catch with oneInX ≥ 500 | Server banner (top third, 3 s) + chat line | **"⭐ Mika pulled a LEGENDARY Thunderbelly Toad! (1 in 111)"** |
| Mythic, Secret, or oneInX ≥ 50,000 | Server banner with camera ping + **global** banner in every server | **"🌊 MYTHIC! Mika surfaced a Golden Willowisp Serpent — 1 in 22,222"** |
| Secret | As above + 2 s screen tint in that player's server | **"‼ SECRET SURFACED ‼ Mika found Mudcrown — 1 in 10,000"** |
| Chain record in server | Server banner | **"🔥 Mika skipped a 22 CHAIN!"** |

Global relay uses MessagingService topic `RareCatch`. Each server publishes at most 1 message per 15 s. Each receiving server shows at most 1 global banner per 20 s and drops the overflow. The display name comes from `Player.DisplayName` and the text passes `TextService:FilterStringAsync` broadcast filtering (display names are already filtered).

### 7.4 Leaderboards

| Board | Value | Scope | Reset |
|---|---|---|---|
| Longest Chain | best C (throws 4+ only) | All-time + weekly | Weekly: Sat 15:00 UTC |
| Aquarium Value | Σ placed base income × filter (**excluding** the 2x Coins pass and boosts) | All-time | — |
| Rarest Catch | max oneInX of self-caught creatures (log10 × 1000 stored as an integer) | All-time + weekly | Weekly |
| Top Aquariums | counted Shells received this week (Style as tie-break) | Weekly | Weekly |

In-world boards stand at the hub (top 10) with a **Global / This server** toggle. Server boards are live. Global boards refresh every 120 s. Storage is in §14.8.

### 7.5 Slow-motion clip camera and replay

- **Triggers:** C ≥ 8, N ≥ 15, or a Legendary+ reveal.
- **Camera:** switches to a low side-tracking camera for the last 3 bounces at 0.35× time scale. Letterbox bars cover 8% of the screen, the chain counter grows to 2× size, and the final splash cuts to a low front angle for the reveal. Max 6 s, tap to skip.
- **Replay:** after Legendary+ or C ≥ 12, a **REPLAY** button shows for 10 s. It plays the last throw client-side from 3 angles (8 s) with a small "Skip and Summon" corner mark, framed for 9:16 vertical crops. This feature exists to feed creators.
- Setting: **Clip Camera: Big moments / Always / Off**.

### 7.6 Co-op: Golden Tide, friend luck, Leviathan

- **Golden Tide meter (server-wide):** every throw adds 1 point (2 if the thrower has a friend in the server). At **300 points** the whole server gets ×2 luck for 3 min. Then the meter resets. With 8 players at ~7 throws per minute the meter fills in about 5–6 min. HUD bar: **"Golden Tide 214/300"**.
- **Friend Luck:** +10% per Roblox friend in the server, max +30%. Shown as a HUD chip: **"Friends ×1.2"**.
- **Leviathan Rising** (Week 8): §6.3.
- Each of these feeds the **intentional co-play** signal: playing with friends gives more luck, so players invite them.

### 7.7 Seeing each other's throws

When a player throws, the server sends `ThrowEcho` (unreliable, small) to other players on the same lake. Their clients animate that stone with a lighter trail and no reveal card. A Legendary+ catch from another player shows a beam over their dock, which gives social proof without cluttering the screen.

### 7.8 Invites, referrals, group, private servers

- **Invite:** a HUD button (person+ icon) → `SocialService:CanSendGameInviteAsync` → `PromptGameInvite`. Prompted automatically at most once per session, after the first Legendary or the first Golden Tide: **"Skip with friends: +10% luck each!"**
- **Referral:** `GetJoinData().ReferredByPlayerId`. Both players get the **Friend Pack** (2 Luck Potions + the Ripple trail) once the invitee reaches **30 min** of playtime and places 6 creatures. One reward per invitee per account, max 10 referral rewards per inviter. Cross-server delivery uses `store:MessageAsync` with an idempotent handler.
- **Group perk:** +5% luck and a "🌊" chat tag. `IsInGroup` is checked in pcall on join, and `GroupService:PromptJoinAsync` is offered after the first Epic+.
- **Private servers:** 50 R$ per month. Friend join into reserved servers is in open beta (14 Dec 2026). Enrol so friend joins count as co-play.
- **Favorites and likes:** we may ask once after a Legendary, with no reward: **"Enjoying Skip and Summon? Leave a like! 👍"**. **No reward, code, unlock or perk is ever tied to game likes, favorites or follows.** Milestone codes are worded "Thanks for 1M visits!" and never check like state.

---

## 8. Retention

### 8.1 Hooks per window

| Window | Hook |
|---|---|
| Session 1 | Skip in 4 s, Rare by 34 s, first stone by 50 s, next-goal pill, Mistwood at ~30 min |
| Day 2 | Offline income waiting (3 h cap), login Day 2, a new daily quest set, Mistwood creatures to collect |
| Days 3–7 | Glacier on Day 3, streak toward the Day 7 chest, weekly quests, 2-hour Surging rotation, weather, Blood Moon weekend |
| Weeks 2–4 | Saturday drops, Lake 4 in Week 4, index completion, weekly leaderboards, Tide Turn rebirth in Week 7 |

### 8.2 Daily login streak (7-day loop)

| Day | Reward |
|---|---|
| 1 | Lucky Bait ×2 |
| 2 | 15 min of income |
| 3 | Luck Potion ×1 |
| 4 | 30 min of income |
| 5 | Lucky Bait ×3 |
| 6 | Super Luck ×1 |
| 7 | 60 min of income + Super Luck ×1 + Streak Splash cosmetic (first cycle only, then a Shell-gold trail piece) |

- "N min of income" = current aquarium income (no temporary boosts) × 60 × N, min 100 coins.
- Day boundary 00:00 UTC.
- **Grace:** 1 missed day per 7-day cycle keeps the streak. Missing 2 or more resets to Day 1, and the best-streak record and cosmetics are kept.
- The claim card shows on join for returning players together with the offline card (one popup, two rows). For brand-new players it shows at ~3 min (§1).

### 8.3 Quests

**Daily (3 from the pool, 00:00 UTC):**

| Quest | Target | Reward |
|---|---|---|
| Skip stones | 40 throws | 10 min income + Lucky Bait |
| Perfect throws (both meters) | 10 | 10 min income |
| Reach a chain | 6 / 9 / 12 (Pebble / Mistwood / Glacier) | Lucky Bait |
| Catch Rare or better | 8 | 10 min income |
| Catch a mutated creature | 3 | Lucky Bait |
| Hit the Shore | 3 | 15 min income |
| Give Shells | 3 | 5 min income |
| Visit aquariums | 2 | 5 min income |
| Feed the Golden Tide | 20 throws | Lucky Bait |
| **All 3 done** | — | **Luck Potion ×1** |

**Weekly (5, reset Sat 15:00 UTC with the update):** 400 throws (60 min income) · 50 Perfect throws (60 min) · catch 3 Legendary+ (Super Luck) · give 15 Shells (60 min) · catch 1 Shiny or Huge (Super Luck). **All 5 done:** Weekly Ripple trail piece + Super Luck.

Quests count throws in any lake, so no lake is forced (skill rule: never force one tedious mode).

### 8.4 Timed rotations

- **Surging creature:** every 2 h (UTC even hours), one non-Secret creature per lake gets ×3 weight within its tier. A HUD chip shows **"Surging: Hush Jelly · 1:12:40"**.
- **Weather:** every 20 min (§6.4).
- **Golden Tide:** continuous, player-driven (§7.6).

### 8.5 Index

- The index lists every creature with silhouettes for uncaught ones and a hint: **"Plinkwillow Lake · Epic · Try Far zone"**.
- Per-lake milestones: 5/10 → Lucky Bait ×3. 10/10 → +5% permanent luck in that lake + a lake badge.
- Mutation index per creature (post-MVP, Week 6).

### 8.6 Saturday update calendar (first 8 weeks)

Updates go live **Saturdays 15:00 UTC (07:00 PST)**, are announced 1–7 days ahead via Experience Events, the group and Discord, and each ships a claimable **update gift** (Lucky Bait ×3) that day.

| Week (Sat) | Content | Thumbnail refresh |
|---|---|---|
| Beta (from Tue 29 Dec 2026) | MVP in Experience Beta. Fix the funnel until the gates pass (§9.1) | Test 3 thumbnails |
| W1 · Sat 9 Jan 2027 | **Public launch.** Code `SKIPSTART` (Lucky Bait ×3). 30-min Golden Tide live event | Yes |
| W2 · 16 Jan | +5 creatures (Pebble Pond and Mistwood variants, e.g. Glass Minnow, Owl Ray). Weekly leaderboard titles. Replay button polish | — |
| W3 · 23 Jan | **First Blood Moon Weekend** + event shop + Blood mutation | Blood Moon thumbnail |
| W4 · 30 Jan | **Lake 4: Ember Caldera** + Comet Core + Star Trebuchet | Yes |
| W5 · 6 Feb | Cross-server aquarium visits (view any player by name from a snapshot) + 3 tank themes | — |
| W6 · 13 Feb | Mutation index + Shell trophies + Valentine "Heartfin" event creature | — |
| W7 · 20 Feb | **Tide Turn rebirth** (§5.11) + second Blood Moon | Yes |
| W8 · 27 Feb | **Lake 5: Coral Lagoon** + **Leviathan Rising** co-op event | Yes |

Content buffer rule (research trap #2): before public launch, W2–W4 content must already be built and tested in beta.

---

## 9. Algorithm strategy

### 9.1 Metric → target → features → measurement

| Metric | Beta exit gate | Stretch | Features that move it | Measurement |
|---|---|---|---|---|
| Play-through rate | Beat our first creative by +20% | Every thumbnail swap beats the incumbent | 3 icons and 3 thumbnails (§9.2), an accurate title and description, no gambling imagery | Creator Analytics → Home Recommendations; Ads Manager CTR tests with 10–20 credits per creative |
| First-play bounce <60 s | ≤ 15% | ≤ 10% | First frame is gameplay, skip at 4 s, no join popup, Pebble Pond preloaded only | Creator Analytics bounce buckets; funnel steps 1→3 |
| Bounce 61–180 s | ≤ 12% | ≤ 8% | Rare by 34 s, stone by 50 s, next-goal pill | Funnel steps 4→9 |
| D1 | ≥ 20% | ≥ 22% | Offline cap 3 h, login card, Mistwood unlocked in session 1, unfinished next goal | Retention dashboard (RFY cohort) |
| D2–7 play days | D7 ≥ 5%; returners average ≥ 2.0 play days in D2–7 | D7 ≥ 9% | Streak, dailies, Glacier on Day 3, Surging rotation, weather, Blood Moon | Retention + custom `SessionStart` event with `daysSinceInstall` bucket |
| D8–28 play days | D30 ≥ 2% | ≥ 4.7% | Saturday drops, weekly boards, Lake 4–5, rebirth, index | Retention D30 |
| Session length | ≥ 15 min | ≥ 20 min | Next goal always visible, Golden Tide, quests, chain chase | Engagement dashboard |
| Sessions per day | ≥ 2.0 | ≥ 3.0 | Offline cap 3–6 h, 2-hour Surging, 20-min weather | Engagement dashboard |
| Co-play | ≥ 15% of sessions with a friend in the server | ≥ 25% | Friend luck, Golden Tide friend bonus, invites, referrals, private servers 50 R$ | Custom `FriendPresent` field on `SessionStart` |
| Payer conversion | ≥ 2% of D7 users | ≥ 4% | Starter Pack 99 R$, potions at 39 R$, passes 99–249 R$ | Monetization dashboard; shop funnel |
| Spend days | ≥ 1.3 per payer per week | | Potions and Server Luck as small repeatable buys | Monetization dashboard |

**Kill or pivot rule (from research):** if beta D1 is below 12% or the average session is under 8 min after two content iterations, swap the verb with the pipeline (§2.8) or stop.

### 9.2 Icon and thumbnail concepts

All of them show real in-game art, readable at card size, with no key element in the bottom 15% and no slot machines, coins raining or "1 in X" reels. The title and visuals avoid the phrase "Skip Stones to Summon Creatures" so we don't look like that game.

| # | Icon (512×512) |
|---|---|
| I1 | A flat stone mid-skip from the low side, 4 splash rings in an arc, and a huge glowing eye opening under the last ring. Big chunky "×12" chain number in the top-left |
| I2 | A Roblox avatar silhouette mid-throw on a dock at sunset, a Borealis Wyrm rising behind in aurora colors |
| I3 | A glowing glass aquarium with a Rainbow Pondlight Koi and a Shadow Moonveil Manta, a stone glinting above the tank |

| # | Thumbnail (1920×1080) | Promise |
|---|---|---|
| T1 | Slow-mo side shot of a 14-bounce chain across Mistwood with a white Perfect ring at each bounce, the chain counter "CHAIN 14!" huge in the upper third | Core verb and skill |
| T2 | A Mythic Willowisp Serpent bursting from the final splash, 3 avatars on docks reacting, server banner across the top | Clip moment and social |
| T3 | Friends standing in front of an aquarium wall of mutated, glowing creatures, Shell trophies on the tank | Collection and visits |

Ship 3 thumbnails into personalization at beta, add the Blood Moon variant in W3, and refresh with each lake update.

### 9.3 Analytics event plan (server-side only, `Metrics` service)

**Onboarding funnel** (`LogOnboardingFunnelStepEvent`, in order, once per player, stored in `Data.Onboarding.Step`):

| Step | Name | Fires when |
|---|---|---|
| 1 | Spawned | Character spawned on own dock |
| 2 | PowerLocked | First `LockPower` accepted for token 1 |
| 3 | FirstThrow | First throw validated |
| 4 | FirstCatch | First creature granted |
| 5 | FirstPlace | First placement |
| 6 | FirstIncome | First income tick ≥ 1 coin |
| 7 | FirstRare | First Rare+ granted |
| 8 | FirstUpgrade | First stone or launcher bought |
| 9 | FirstSlot | Slot 7 bought |
| 10 | DailyClaimed | First login reward claimed |
| 11 | SocialPrompt | Group or invite prompt shown |
| 12 | FirstLegendary | First Legendary+ |
| 13 | Lake2Unlocked | Mistwood unlocked |

**Funnels** (`LogFunnelStepEvent(player, funnel, funnelSessionId, step, name)`):

| Funnel | Steps |
|---|---|
| `Shop` | 1 Opened · 2 ItemViewed · 3 PromptShown · 4 Purchased |
| `LakeUnlock` | 1 GateSeen · 2 Affordable · 3 Unlocked · 4 FirstThrowNewLake |
| `Gift` | 1 Opened · 2 Offered · 3 Accepted |
| `Visit` | 1 ListOpened · 2 Visited · 3 ShellGiven |
| `OfflineReturn` | 1 CardShown · 2 Claimed |
| `BloodMoon` | 1 PhaseSeen · 2 FirstThrowInPhase · 3 ShardsSpent |

**Economy** (`LogEconomyEvent(player, flow, currency, amount, endingBalance, transactionType, itemSku)`):

| Currency | Source / Sink | transactionType | itemSku examples |
|---|---|---|---|
| Coins | Source | Gameplay | `AquariumIncome` (**aggregated per 60 s**), `Sell` |
| Coins | Source | TimedReward | `Offline`, `Login_D4`, `Quest_Daily`, `Quest_Weekly` |
| Coins | Source | Onboarding | `WelcomeSplash` |
| Coins | Source | IAP | `CoinSplash_S/M/L`, `StarterPack` |
| Coins | Sink | Shop | `Stone_RiverDisc`, `Launcher_ReedRod`, `Slot_12`, `Filter_15`, `NightLight_2`, `Lake_Mistwood`, `Decor_LanternPost` |
| LuckPotion / SuperLuck / LuckyBait | Source / Sink | IAP, TimedReward, Gameplay | `Potion_IAP`, `Login_D3`, `Use` |
| MoonShards | Source / Sink | Gameplay, Shop | `Throw`, `EventShop_BloodTrail` |

**Progression** (`LogProgressionStart/Complete/FailEvent(player, path, level)`):

| Path | Level | Start | Complete |
|---|---|---|---|
| `Lake` | 1–3 | First throw in the lake | Index 10/10 for the lake |
| `Stone` | 1–8 | — | Bought |
| `Launcher` | 1–5 | — | Bought |
| `Chain` | 5, 10, 15, 20, 30 | — | First time C reaches the level |
| `Slots` | 7–30 | — | Bought |

**Custom** (`LogCustomEvent(player, name, value, fields)`; field values come from fixed lists):

| Name | Value | CustomField01 | CustomField02 | CustomField03 |
|---|---|---|---|---|
| `Throw` (20% sample) | bounces | quality `PP/PG/GG/GB/BB/Plunk/Over` | lake `Pebble/Mistwood/Glacier` | zone `Near/Mid/Far/Shore` |
| `Catch` | tier index 1–7 | lake | mutation count `0/1/2` | variant `None/Shiny/Huge/Both` |
| `SlowMo` | 1 | trigger `Chain/Bounces/Rarity` | — | — |
| `Replay` | 1 | lake | — | — |
| `BoostUsed` | minutes | boost `Bait/Potion/Super/ServerLuck` | source `Free/Paid` | — |
| `GoldenTide` | participants | — | — | — |
| `SettingChanged` | new value 0–100 | setting `Shake/Music/SFX/UI/ClipCam/AutoPlace/Numbers/Flashes` | — | — |
| `SessionStart` | 1 | daysSinceInstall `0/1/2-7/8-28/29+` | friendPresent `Yes/No` | platform `Touch/KBM/Gamepad` |
| `AutoSkip` | minutes used | — | — | — |

---

## 10. Monetization

### 10.1 Principles
1. Robux buys **time, convenience, cosmetics and temporary luck**. It never buys exclusive creatures, lakes or permanent luck.
2. There is no purchase prompt on join and no prompt during a throw. Offers appear only after a reveal or in the Shop.
3. Every price is 39–599 R$. There are no 799+ R$ items in the MVP.
4. Leaderboards exclude paid multipliers (Aquarium Value excludes 2x Coins; Rarest uses base odds).
5. The Starter Pack can be bought once per account.

### 10.2 Gamepasses (permanent)

| Pass | Price | Effect | Free baseline |
|---|---|---|---|
| Auto Skip | 199 R$ | While the setting is on and the pass is owned, the server throws **Good/Good** at `flightEnd` (§14.3, §14.5). It never rolls Perfect. A player without the pass cannot enable it | Manual 8.0 s cycle |
| Turbo Skip | 149 R$ | Flight and reveal at 2.5× speed | 1.5× free after throw 10 |
| +6 Tank Slots | 149 R$ | Slot cap 24 → 30, +6 slots right away | 24 by coins |
| Double Offline Cap | 99 R$ | Offline cap ×2 (3→6 h base, 12 h max) | 3–6 h |
| 2x Coins | 249 R$ | ×2 aquarium income (online and offline) | — |
| Big Bucket | 79 R$ | Storage 50 → 150 | 50 |

### 10.3 Developer products

| Product | Price | Effect | Paid-random gate |
|---|---|---|---|
| Starter Pack (once) | 99 R$ | 3 **paid** Luck Potions, Starter Ripple trail, 20 min of income (min 5K) | Gated. Hidden when paid random items are restricted |
| Restricted Starter (once) | 79 R$ | Starter Ripple trail only. No potions and no coins | Offered only while restricted. A cosmetic cannot buy luck gear |
| Luck Potion | 39 R$ | ×2 luck, 15 min | **Gated** |
| Super Luck | 99 R$ | ×3 luck, 15 min | **Gated** |
| Server Luck | 199 R$ | ×2 luck for the whole server, 10 min, with a banner: **"Mika boosted the server! ×2 Luck for 10:00"** | **Gated** |
| Coin Splash S / M / L | 49 / 199 / 599 R$ | 20 min / 2 h / 8 h of current income (min 2K / 15K / 60K) | Gated as a precaution (§10.4) |
| Trails (Ripple, Comet, Bubble, Ember) | 49–149 R$ each | Permanent cosmetic stone trail | — |
| Splash effects (Starburst, Petal, Ink) | 99 R$ each | Permanent cosmetic splash | — |
| Tank themes (Sunset Lagoon, Midnight Neon, Cozy Cabin) | 99–199 R$ | Permanent cosmetic tank skin | — |
| Private server | 50 R$ / month | Roblox private server | — |

Value check: Coin Splash gives 0.41 / 0.60 / 0.80 minutes of income per Robux, so bigger packs are better value per Robux, and we only ever sell whole packs.

### 10.4 Paid random items and PolicyService

- **What counts:** paid Luck Potion, paid Super Luck, Server Luck and the 99 R$ Starter Pack change random outcomes, so they get paid-random-item treatment. Throws are free. Coins buy deterministic gear, including stones with a fixed luck stat. Coins do not buy a potion, Server Luck, or a random roll.
- **Details before payment:** Luck Potion, Super Luck, Server Luck, the 99 R$ Starter Pack and the 79 R$ Restricted Starter each have a **Details** button that opens §2.7 before the purchase prompt. The Starter Pack's potion rows use the outcome table. The Restricted Starter's Details say the trail does not change odds. A tier-only table is not sufficient: the quote lists creature weights (equal inside the tier, Surging ×3), each mutation pair, and each combined variant. Example line at L = 20 → 40, after caps, when the cap does not bind: **"Legendary: 1 in 21 → 1 in 17 · Mythic: 1 in 212 → 1 in 169 · Secret: 1 in 1,908 → 1 in 1,523"**. The full outcome list is the rest of the view. The server refuses the prompt when the quote is stale or the probabilities do not sum to 100%.
- **PolicyService:** `GetPolicyInfoForPlayerAsync` in pcall on join and again before each paid prompt, cached until it fails. Until it resolves, or if it fails, `ArePaidRandomItemsRestricted` is **true** (fail closed). Restricted players see the Restricted Starter and do not see Server Luck, paid potions, the 99 R$ Starter Pack, or Coin Splash. `ReceiptService` checks again and returns `NotProcessedYet` without granting.
- **Per thrower, including late joiners.** `boostMult` calls `canReceivePaidLuck` for the player whose throw is being rolled. A restricted thrower, and a thrower whose policy lookup failed, drops paid potion timers and Server Luck. Golden Tide, Lucky Bait, friend luck, the group perk and the event multiplier stay. A player who bought a potion and later becomes restricted keeps the paid stack in inventory, and that timer pauses. Earned potions keep applying.
- **Tests:** a server with one restricted and one eligible player (Server Luck applies only to the eligible throw); a player who joins during Server Luck; a policy call that errors; a restricted account that owns paid potions from before the flag flipped.
- **Trading policy:** `IsPaidItemTradingAllowed` gates gifting (§7.2), rechecked at accept.
- **Imagery:** no slot machines, roulette wheels or coin fountains in icons, thumbnails or shop art.

### 10.5 Fairness rules
- A free player reaches every lake, stone and launcher on the §5.8 timeline.
- Every creature, mutation and variant can be caught without Robux, and event rewards are earnable free.
- Paid luck is temporary, capped by the ×10 boost cap and the lake luck cap, and shown in odds.
- One-time products are enforced per account with a flag in the profile.

---

## 11. UI/UX

### 11.1 Global rules
- `ScreenInsets = CoreUISafeInsets` on every interactive ScreenGui. Touch targets ≥ 44×44 px with 8 px gaps. The SKIP button is **150×150 px** in the bottom-right thumb zone.
- Max **6** primary HUD buttons. Numbers use K/M/B/T/Qa suffixes (`Format.short`). Body text ≥ 14 px. UIStroke (2 px, `#1A1423`) on text over the world.
- Never color-only: valid and invalid use ✓/✕ icons, and rarity uses a label plus a color.
- **Style:** the 3D world uses the stud style in §11.6. UI panels are dark `#241E33` with a 2 px `#5C4E7A` border. **Pixel-art look:** pixel art stays on the UI, creature cards, icons, reveal art and thumbnails (pixel fonts, pixelated `ResampleMode`, integer scaling). The 3D world, including creatures, stones and launchers, does not use pixel textures. If a beta title containing "Pixel" is used (docs/naming.md), the pixel look must be clearly visible in the icon, thumbnails, reveal and aquarium cards. Fonts: Builder Sans for body text, Press Start 2P only for big numbers and the chain counter, Silkscreen for labels.
- Every modal has an **✕** at the top-right and closes on an outside tap. One popup on join at most.

### 11.2 Screen list

| # | Screen | Layout notes |
|---|---|---|
| 1 | HUD | Top-left: coins + income/s + next-goal pill. Top-center: Golden Tide bar + weather/Surging chips. Top-right: boost timers. Left column (4 icons): Aquarium, Shop, Lakes, Quests. Right column: Visit, Invite. Bottom-right: SKIP. Bottom-center: power bar and angle dial, shown only while aiming |
| 2 | Skip controls / aiming | Power bar (vertical, left of SKIP) + angle dial (arc over the dock). Bounce counter + chain + luck readout in the upper third during flight |
| 3 | Catch reveal | Center card 60% of the screen height: art, name, rarity tag, mutations, variant badges, "1 in X", income/s. Buttons below: Place / Keep / Sell |
| 4 | Aquarium | Full-screen sheet: tank slot grid (6 columns on phone) at the top, bucket grid at the bottom, filter/slot/Night Light upgrade row, sort and filter |
| 5 | Shop | Tabs: Stones · Launchers · Tank · Boosts · Robux. Card grid, detail panel on the right (landscape) or bottom sheet (portrait) |
| 6 | Lakes map | Illustrated map with 3 lakes (+3 locked silhouettes), with the gate requirements per lake |
| 7 | Index | Per-lake tabs, 10 cards, silhouettes for uncaught ones, milestone bar |
| 8 | Leaderboards | In-world boards + a full-screen version with board tabs and a Global/Server toggle |
| 9 | Visiting | Player list sheet; at a tank: owner banner, Style, Shells, Shell button |
| 10 | Gifting | Select creature → choose friend → hold-to-confirm |
| 11 | Quests and login | Two tabs; login strip of 7 days |
| 12 | Settings | Sliders and toggles list |
| 13 | Welcome back | Offline + login card on join |
| 14 | Odds panel | Full odds table from any shop or reveal screen |

### 11.3 Exact UI text

**HUD**

| Element | Text |
|---|---|
| Coins | `🪙 12.4K` |
| Income | `+1.3K/s` |
| Next goal pill | `Next: Willow Sling — 1,500` / `Next: Plinkwillow Lake — 600K + 6 Pebble creatures` |
| Golden Tide bar | `Golden Tide 214/300` → while active: `GOLDEN TIDE! ×2 Luck 2:41` |
| Weather chip | `🌧 Rain 14:02` · `💨 Tailwind` · `🌫 Fog` · `🌦 Sunshower` |
| Surging chip | `Surging: Hush Jelly · 1:12:40` |
| Boost timers | `Luck ×2 · 12:30` · `Bait ×1.5 · 4:10` · `Server ×2 · 8:55` · `Friends ×1.2` |
| Left buttons | `Aquarium` · `Shop` · `Lakes` · `Quests` |
| Right buttons | `Visit` · `Invite` |

**Skip controls**

| Context | Mobile | PC | Console |
|---|---|---|---|
| Lock power | Tap **SKIP** | Space or Left Click | A (or R2) |
| Lock angle | Tap **SKIP** again | Space or Left Click | A (or R2) |
| Skip reveal / slow-mo | Tap anywhere | Space / Click | A |
| Place / Keep / Sell on reveal | Buttons | `E` Place · `K` Keep · `X` Sell | X Place · Y Keep · B Sell (Sell asks for confirm) |
| Open Aquarium / Shop / Lakes / Quests | Buttons | `1` `2` `3` `4` | D-pad Up/Right/Down/Left |
| Toggle Auto Skip (pass) | Button **AUTO** | `F` | LB |

| Moment | Text |
|---|---|
| Idle hint (throws 1–3) | `Tap when the bar is in the green!` → `Tap again to throw!` |
| Power result | `PERFECT!` · `GOOD!` · `WEAK` · `TOO MUCH!` (overcharge) |
| Angle result | `PERFECT ANGLE!` · `GOOD` · `STEEP` · `PLUNK!` |
| During flight | `7 SKIPS!` · `CHAIN 5` · `LUCK ×12.4` |
| Zone banner | `MID` · `FAR!` · `SHORE SKIP! ×4 LUCK` |
| Auto Skip on | `AUTO SKIP ON — Good throws only. Tap SKIP for Perfects!` |
| Faster skips unlock | `Faster skips unlocked! (Settings → Skip Speed)` |

**Catch reveal**

| Element | Text |
|---|---|
| Rarity tag | `COMMON` · `UNCOMMON` · `RARE` · `EPIC` · `LEGENDARY` · `MYTHIC` · `SECRET` |
| Line 2 | `Golden · Huge` (mutations and variants, comma-free) |
| Odds | `1 in 2,222` |
| Income | `+80/s` |
| Buttons | `Place in Aquarium` · `Keep` · `Sell for 2.4K` |
| Placement confirm | `Place here?` → `Confirm` / `Cancel` |
| Tank full | `Tank full! Swap with your weakest (+3/s)?` → `Swap` / `Keep in bucket` |
| Bucket full | `Bucket full — auto-sold 3 Commons for 90` |
| New to index | `NEW! Added to your Index (7/10)` |
| Replay offer | `REPLAY` |

**Aquarium**

| Element | Text |
|---|---|
| Header | `My Aquarium · 14/24 slots · +1.3K/s` |
| Upgrades | `Add Slot — 125K` · `Filter Lv 9 → 10 (+10% income) — 154K` · `Night Light 1 → 2 (+45 min offline) — 3M` |
| Max states | `Slots maxed (24). +6 Slots pass: 149 R$` · `Filter MAX` |
| Creature menu | `Place` · `Remove` · `Lock 🔒` · `Unlock` · `Gift 🎁` · `Sell` |
| Sell confirm | `Sell Pondlight Koi for 360?` → `Sell` / `Cancel` |
| Bulk sell | `Sell 14 creatures for 1.2K?` + checkbox `Include Mythic+` |
| Auto-place toast | `Auto-placed: Pondlight Koi (+12/s)` |
| Decor | `Decor (3/6) · Style 7` · `Place decor` |

**Shop**

| Element | Text |
|---|---|
| Tabs | `Stones` · `Launchers` · `Tank` · `Boosts` · `Robux` |
| Stone card | `River Disc` · `More skips · Luck ×1.5 · Grip +4%` · `3,000` · `Buy` → `Equipped ✓` |
| Locked card | `🔒 Unlock Plinkwillow Lake to buy` |
| Can't afford | `Need 1.1K more` (button disabled with a ✕ icon) |
| Boost card | `Luck Potion · ×2 luck for 15 min · 39 R$` · `Details` |
| Odds preview | `Your odds now → with potion` + table |
| Pending purchase | `Confirming purchase…` → `Thanks! Luck Potion added (×1).` |
| Restricted | Gated items hidden. Boosts tab footer: `Earn free potions from quests and login rewards!` |

**Lakes map**

| Element | Text |
|---|---|
| Header | `Lakes` |
| Lake card | `Plinkwillow Lake · 350 m · Creatures ×12 income · Luck cap 500` |
| Gate | `Unlock: 600K 🪙 + 6/10 Pebble Pond creatures (4/10)` |
| Buttons | `Unlock` · `Travel` · `You are here` |
| Later lakes | `Coming soon: Ember Caldera` |

**Leaderboards**

| Element | Text |
|---|---|
| Tabs | `Longest Chain` · `Aquarium Value` · `Rarest Catch` · `Top Aquariums` |
| Scope | `Global` · `This Server` · `This Week` · `All Time` |
| Row | `#3 Mika · CHAIN 27` / `#1 Mika · 1 in 11.1M (Huge Golden Willowisp Serpent)` |
| Own row | `You · #1,204 · CHAIN 14` |
| Footer | `Weekly boards reset Saturday 15:00 UTC` |

**Visiting**

| Element | Text |
|---|---|
| List header | `Visit an aquarium` |
| Row | `Mika · +84K/s · Style 9 · 🐚 312` → `Go` |
| At tank | `Mika's Aquarium` · `Give a Shell 🐚` → after: `Shell given! (4/10 today)` |
| Limits | `You already gave Mika a Shell today.` · `Daily Shells used (10/10). Back tomorrow!` |
| Gift prompt (receiver) | `Mika wants to gift you a Golden Hush Jelly. Accept?` → `Accept` / `Decline` |
| Gift confirm (sender) | `Hold to gift Golden Hush Jelly to Ren. Gifts are one-way. You will not get anything back.` |
| Gift blocked | `Gifting unlocks after 2 hours of play.` · `Ren can't receive more gifts today.` |

**Welcome back**

| Element | Text |
|---|---|
| Title | `Welcome back!` |
| Offline row | `Your aquarium earned 4.2M while you were away (3h cap).` → `Claim` |
| Login row | `Day 4 reward: 30 min of income` → `Claim` |
| Upsell (secondary text button, never preselected) | `Want 6h? Night Light upgrade or Double Offline Cap pass` |

**Settings**

| Setting | Control | Default |
|---|---|---|
| `Music` / `Sound Effects` / `UI Sounds` | Slider 0–100 | 60 / 80 / 70 |
| `Screen Shake` | Slider 0–100 | 60 |
| `Reduced Flashes` | Toggle | Off |
| `Floating Numbers` | Toggle | On |
| `Clip Camera` | `Big moments` / `Always` / `Off` | Big moments |
| `Skip Speed` | `1×` / `1.5×` / `2.5× (Turbo)` | 1.5× after throw 10 |
| `Auto-place better catches` | Toggle | On after throw 20 |
| `Auto-sell when bucket is full` | `Off` / `Commons` / `Commons + Uncommons` | Commons |
| `Auto Skip` | Toggle, shown when the pass is owned | Off |
| `Show other players' stones` | Toggle | On |
| `Global announcements` | Toggle | On |

### 11.4 Mobile, PC and console specifics
- **Mobile:** only the SKIP button locks meters, so a tap anywhere else does not throw by accident. Portrait is supported: the HUD stacks, and the reveal card is 80% of the width.
- **PC:** hover tooltips are optional extras and never the only source of information.
- **Console:** every menu is navigable by D-pad with `GuiService.SelectedObject`. The default selection on a reveal is **Place**, never Sell.

### 11.5 Odds panel
The paid Details view (§2.7, §10.4) lists every final outcome at the stated throw quality and shows the post-cap L. The free odds panel, opened from the shop or a reveal, uses the same calculator for the player's last completed throw: one row per creature in the current lake (Surging marked), then each mutation pair, then Shiny / Huge / both with the weather and zone modifiers that are active now. A footer states the quality the quote used: `If your next throw matches your last one: LUCK ×18.2 (Stone ×1.8 · Sling ×1.1 · Far ×2.5 · 11 skips · 7 Perfect · Chain 5)`. The percentages on screen sum to 100%. Switching lakes, Surging, or weather closes the panel until the server sends a new quote.

### 11.6 World art (stud style)

Adopted style rule (Yiğit, 15 Dec 2026). The 3D world is original work in the stud style. Never copy another game's assets, meshes, textures, logos or exact layouts.

**Surfaces, on every face of every prop, structure and sign.** Plastic with stud MaterialVariants (walls and props included; `SurfaceType` studs only cover the top and bottom, so they are not used). Weld and trim patterns on posts, rails, frames and fences, plus trim bands and corner posts. Neon only on thin trims, buoy edges, lantern bulbs and event lights, never on a large surface. No Wood, Brick, Concrete or other PBR materials, and no pixel textures on parts. Water is smooth and unstudded. Tank panes are Glass. `Lighting.Technology = ShadowMap`.

**Modeling style, on all props, structures and signage, not only buildings.** Chunky simple block shapes, oversized props, many small trim details, and big 3D sign letters with a dark `#1A1423` outline. Changing text (owner name, income, prices, countdown) sits on a studded board with the same dark stroke, because those strings change at runtime.

**Heroes.** Later Blender models for creatures, stones and launchers must match this style. A Huge creature is 2× scale (§3.5) and must be able to rise through the open tank roof (§6.1).

Lake colors and the hub layout are in §6.1. Part sizes are in `docs/STUDIO_TODO.md`.

---

## 12. Audio and juice

| Moment | Visual | Audio | Notes |
|---|---|---|---|
| Power lock | Bar flashes the zone color, the stone in hand wobbles | Click. Perfect = bright "ting" | 60 ms hit-pause on Perfect |
| Angle lock | The dial needle snaps and the arc glows | Click. Perfect = second "ting" a 5th higher | |
| Throw | Arm whip, stone spin trail | Whoosh | Trail = equipped cosmetic |
| Each bounce | Splash ring + droplets (pooled, max 12 rings) | Plip, **+1 semitone per bounce**, capped at +24 | |
| Perfect bounce | White expanding ring + small sparkle | Higher "plink" layered on the plip | Reduced Flashes: no white ring, gold outline instead |
| Chain ≥ 5 | The chain counter pulses and grows 10% per step | A music drum layer fades in | |
| Chain ≥ 10 | Counter turns gold, camera FOV −5° | Second music layer | |
| Shore skip | Stone lands on the far bank, the buoy ring bursts rainbow | Fanfare stinger (0.8 s) | |
| Final splash | Swirl and a rising column in the rarity color | Bubble rise whose pitch scales with tier | Anticipation 0.4–1.5 s by tier |
| Reveal Common–Epic | Card flips in, rarity border | Short jingle per tier | Tap to skip |
| Reveal Legendary+ | Beam, camera push-in, screen shake 0.15–0.3 studs (Mythic+), letterbox | Choir hit + tier sting | Shake follows the slider |
| Income tick | "+N" floats from each creature (max 12) | Soft coin tick, max 4 per second | Off with "Floating Numbers" |
| Purchase | Gold sparkle burst on the card, squash-and-stretch on the equipped item | Cha-ching, under 0.3 s | Never blocks taps |
| Golden Tide start | Water tints gold, sky shimmer | Swell + bells | |
| Server banner | Slides in at the top third, 3 s | Horn (Legendary), gong (Mythic+) | Never covers SKIP |
| Invalid action | Red tint + horizontal shake of the button + ✕ icon | Low buzz | |

**Music:** one calm loop per lake (Pebble: acoustic guitar and marimba; Mistwood: soft synth pads and owl hoots; Glacier: celesta and wind), plus chain layers. Blood Moon swaps in a tense variant. Separate Music, SFX and UI sliders. Assets must be original or Roblox-licensed audio.

**Gore audio:** each impact is three short layers — a transient (chomp or snap), a body (stylized squelch) and a tail (bubbles or sparkle). No screams or pain cries. Pass rules: docs/design/gore-v1.md §5 (locked).

---

## 13. MVP scope and roadmap

### 13.1 MVP (2 weeks, Tue 15 Dec → Mon 28 Dec 2026)

**In:** 3 lakes, 30 creatures, 7 mutations, Shiny and Huge, 8 stones, 5 launchers, aquarium (slots, filter, Night Light, 12 decor), offline income, index, daily login, daily and weekly quests, weather, Surging rotation, Golden Tide, visits and Shells, gifting, announcements, 4 leaderboards, slow-mo and replay, 6 passes, product set §10.3, PolicyService, analytics §9.3, settings, PC/mobile/console input, codes.
**Out (later):** trading, cross-server visits, rebirth, lakes 4–6, events beyond the Blood Moon framework, mutation index, clans.

| Day | Date | Work | Owner | Done when |
|---|---|---|---|---|
| 1 | Tue 15 Dec | Single-place repo: create `places/main`, delete `places/lobby`, `places/match` and the TD modules. `Types.luau`, Config skeletons, ProfileStore template v1, `net/net.zap` v1 | cursor-agent | `rojo build places/main` passes, Lune migration test passes |
| 2 | Wed 16 Dec | Pure modules: `SkipSim`, `Luck`, `Roll`, `Income`, `Formulas`, `TimeUtil` + Lune tests (odds table §3.2, bounce examples §2.5, curves) | cursor-agent | All tests green |
| 3 | Thu 17 Dec | `SkipService` (tokens, validation, pipeline runner, onboarding assist), `RateLimiter`; client `SkipController` with meters on PC and mobile | cursor-agent | 100 throws in Studio, no console errors |
| 4 | Fri 18 Dec | `StoneRenderer`, `CameraController` (slow-mo), `RevealController` + reveal UI | cursor-agent + Claude (UI text) | First 60 s playable end-to-end |
| 5 | Sat 19 Dec | `AquariumService` (place, remove, sell, income tick, offline), `AquariumController` (pooled models, LOD) | cursor-agent | Offline: backward clock, crash/rejoin, both claim paths, pass bought while away |
| 6 | Sun 20 Dec | `ShopService`, `LakeService`, `EconomyService` integration; Shop, Lakes and HUD UI; next-goal pill | cursor-agent | Full Pebble → Mistwood progression in Studio with a coin cheat |
| 7 | Mon 21 Dec | Map art in Studio via MCP: hub, 4 plots, 3 lakes, docks, buoys, tanks. Phone playtest #1 | Claude (Studio MCP) | Screenshot set, 60 FPS on a mid phone |
| 8 | Tue 22 Dec | `QuestService`, `LoginService`, `WorldService` (weather, Surging), `BoostService` (+ Golden Tide) | cursor-agent | Daily reset tested with a mocked clock |
| 9 | Wed 23 Dec | `VisitService` (visits, Shells), `GiftService`, `AnnouncementService`, `LeaderboardService` | cursor-agent | Shell and banner on two clients. Gift: restart after each save; recipient already has the sender's old uid; fresh account rejects a Glacier creature |
| 10 | Thu 24 Dec | `ReceiptService` (save proof and archive), `GamepassService`, `PolicyGate`, products, Details quotes | cursor-agent | Receipt tests: duplicate, ring wrap, crash before Server Luck activation, restricted thrower, stale quote |
| 11 | Fri 25 Dec | `Metrics` (all events), Settings, console input, audio hookup, codes | cursor-agent | Funnel steps visible in Studio logs |
| 12 | Sat 26 Dec | Juice pass (§12), clip camera tuning, performance profiling (§14.9) | Claude (Studio) + cursor-agent | Budgets met on phone |
| 13 | Sun 27 Dec | Codex review against the checklist, fixes; economy sim (§5.9) tuning; icon and thumbnails | Codex, cursor-agent, Claude | No open P0/P1, sim within ±25% |
| 14 | Mon 28 Dec | Definition of done (AGENTS.md); publish; Experience Beta opens Tue 29 Dec; W2 content started | all | All 6 checks pass, beta live |

### 13.2 Roadmap after the MVP
W1–W8 as in §8.6. Then: trading with escrow (after a security review), clans with a shared aquarium wall, lake 6, a seasonal pass (free + paid track, 299 R$), creator codes, and localization (ES, PT-BR, TR, DE).

---

## 14. Technical architecture

### 14.1 Rojo single-place layout

```
common/shared/   -> ReplicatedStorage.Shared       Config/, Types.luau, Util/, Net/ (Zap output, never edit)
common/server/   -> ServerScriptService.Server     Services/, Pipeline/, Util/, Config/ (server-only: Codes, AntiCheat thresholds)
common/client/   -> StarterPlayerScripts.Client    Controllers/, UI/ (UIKit + screens)
places/main/default.project.json                   single place; servePort 34872; real servePlaceIds
places/main/server/init.server.luau                bootstrap: require every service, init() in order, then start()
places/main/client/init.client.luau                bootstrap for controllers
net/net.zap                                        network schema
tests/                                             Lune: run.luau, econ/, sim/, data/
```

- `Workspace.StreamingEnabled = true`. Pebble Pond, the hub and the plots are a `Persistent` model. Mistwood and Glacier stream in.
- Map art is Studio-managed in the place file and included in the publish pipeline. Scripts are Rojo-managed.
- Remove from the TD scaffold: `places/lobby`, `places/match`, `Config/{Banners,Enemies,Maps,Traits,Units,Waves}`, `Util/Targeting`, `Paths/`. Keep and adapt: `DataService`, `EconomyService`, `ReceiptService`, `Util/{RateLimiter,Validation}`, `Util/{Format,Formulas,RNG}`, `UIKit`. Move `Config/Codes.luau` server-side (unreleased codes must not replicate).

### 14.2 Module list

**Shared (`common/shared`)**

| Module | Responsibility | Key public API |
|---|---|---|
| `Types` | All exported types | `CreatureRecord`, `ChainResult`, `RollResult`, `ThrowState`, `PlayerDataV1`, `BoostState`, `LakeId`, `Tier` |
| `Config/Rarities` | Tier weights, exponents, incomes, colors, reveal timing | table, frozen |
| `Config/Creatures` | 30 + event creatures: wire id, name, lake, tier | `byId[id]`, `poolByLakeTier[lake][tier]` (arrays) |
| `Config/Mutations` | Mutation shares, multipliers, event mutations, stacking constants | table |
| `Config/Variants` | Shiny/Huge odds and multipliers, weather and Shore modifiers | table |
| `Config/Stones`, `Config/Launchers` | Stats, costs, gates, wire ids | arrays in tier order |
| `Config/Lakes` | Length, zones, luck cap, income mult, unlock cost, index gate | array |
| `Config/Aquarium` | Start slots, cap, slot/filter/Night Light formulas, sell factor, bucket sizes, offline rate and cap | table |
| `Config/Boosts` | Boost definitions, durations, cap ×10, Golden Tide points | table |
| `Config/Pipeline` | Pipeline stage ids and params (§2.8) | table |
| `Config/Onboarding` | Assist floors, forced results, hint ids | table |
| `Config/Quests`, `Config/Login` | Pools, targets, rewards | tables |
| `Config/World` | Weather weights and salt, Surging period, events in UTC windows | table |
| `Config/Products` | Pass and product ids, prices, gate flags | `passes`, `products` |
| `Config/Social` | Gift and Shell limits, announcement thresholds | table |
| `Config/Leaderboards` | Board ids, store names, refresh rates | table |
| `Util/SkipSim` | Pure bounce simulation | `simulate(throwState, stone, launcher, lake, weather, rng): ChainResult` |
| `Util/Luck` | Throw luck, boost stacking, odds | `throwLuck(chain, stone, launcher)`, `boostMult(boosts)`, `finalLuck(...)`, `tierOdds(L): {number}` |
| `Util/Roll` | Weighted picks in array order | `pickTier(odds, rng)`, `pickCreature(lake, tier, surgingId, rng)`, `rollMutations(chance, rng)`, `rollVariants(mods, rng)` |
| `Util/Income` | Creature and aquarium income, offline, sell value, oneInX | `creatureIncome(rec)`, `aquariumIncome(data, opts)`, `offlineEarned(incomePerSec, awaySec, capSec)`, `sellValue(rec)`, `oneInX(rec)` |
| `Util/Formulas` | Geometric costs, minutes-of-income rewards | `stepCost(base, g, level)`, `totalCost(...)`, `incomeMinutes(incomePerSec, minutes, floor)` |
| `Util/Meter` | Meter position from time (shared so client and server agree) | `power(seed, periodSec, tMs)`, `angle(seed, periodSec, tMs)`, `zoneOf(value, zones)` |
| `Util/RNG` | `Random` wrappers | `new(seed?)`, `uniform(rng, a, b)` |
| `Util/Format` | Number and time formatting | `short(n)`, `oneInX(n)`, `clock(sec)` |
| `Util/TimeUtil` | UTC day, week and slot ids | `dayId(t)`, `weekId(t)` (Sat 15:00 boundary), `slot(t, periodSec)` |
| `Net` | Zap-generated `Server`, `Client`, `Types` | generated |

**Server (`common/server`)**

| Module | Responsibility | Key public API |
|---|---|---|
| `Services/DataService` | Only module touching `profile.Data`. Load, migrations, typed operations, receipt archive, paid-through income | `isReady(p)`, `view(p)`, `addCoins`, `spendCoins`, `addCreature`, `removeCreature`, `reserveGift`, `deliverGift`, `finalizeGift`, `releaseGift`, `commitPurchase`, `creditOffline`, `claimOffline` |
| `Services/EconomyService` | Coin grants and spends with analytics; 1 Hz income accrual | `grant(p, n, source, sku)`, `trySpend(p, n, sink, sku): boolean`, `incomePerSec(p): number`, `syncTo(p)` |
| `Services/ReceiptService` | Single ProcessReceipt, product registry, save proof, policy re-check | `register(productId, handler)`, `start()` |
| `Services/GamepassService` | Pass ownership cache and live grant | `owns(p, key): boolean`, `refresh(p)` |
| `Services/PolicyGate` | PolicyService cache, fail closed, rechecked per throw and per gift accept | `canBuyPaidRandom(p)`, `canReceivePaidLuck(p)`, `canTradePaid(p)` |
| `Services/PlotService` | Assign 4 plots and docks, spawn at own dock | `plotOf(p): number`, `ownerOf(plot): Player?` |
| `Services/SkipService` | Tokens, live taps, `nextRewardAt`, Auto Skip scheduler | `issueToken(p)`, `onLockPower(p, tokenId)`, `onLockAngle(p, tokenId)` |
| `Pipeline/Runner` | Loads stage modules from Config/Pipeline, runs Throw → Chain → Roll → Reward | `run(p, pipelineId, ctx): RollResult` |
| `Pipeline/MeterThrow` | Token + timing → ThrowState | `resolve(ctx, intent): ThrowState?` |
| `Pipeline/BounceChain` | Calls `SkipSim` with gear, lake and weather | `resolve(ctx, throwState, rng): ChainResult` |
| `Pipeline/LuckRoll` | Luck → tier → creature → mutations → variants; onboarding overrides | `resolve(ctx, chain, rng): RollResult` |
| `Pipeline/CatchToAquarium` | Create record, auto-place/auto-sell, quests, index, analytics, announcements | `resolve(ctx, roll): CatchInfo` |
| `Services/CreatureService` | Inventory actions | `lock(p, uid, on)`, `sell(p, uids)`, `autoPlace(p, uid)` |
| `Services/AquariumService` | Placement, upgrades, offline compute and claim, tank snapshots | `place(p, uid, slot)`, `remove(p, slot)`, `buyUpgrade(p, kind)`, `computeOffline(p)`, `claimOffline(p)`, `snapshot(owner)` |
| `Services/LakeService` | Unlock and travel | `unlock(p, lakeId)`, `travel(p, lakeId)`, `current(p)` |
| `Services/ShopService` | Gear, decor, and server-priced event offers | `buyGear(p, kind, id)`, `equip(p, kind, id)`, `buyDecor(p, id, spot)`, `buyEventOffer(p, offerId)` |
| `Services/BoostService` | Earned and paid timers, Golden Tide, Server Luck entitlement, friend and group perks | `useItem(p, itemId, pool)`, `luckMult(p)`, `addTidePoint(p)`, `activateServerLuck(purchaseId)` |
| `Services/WorldService` | Weather, Surging and event windows from UTC | `weather()`, `surging(lakeId)`, `eventActive(id)` |
| `Services/QuestService` | Daily and weekly progress and claims | `progress(p, key, n)`, `claim(p, index, weekly)` |
| `Services/LoginService` | Streak and grace | `onJoin(p)`, `claim(p)` |
| `Services/OnboardingService` | Funnel step tracking, assist values | `step(p, n)`, `assist(p, throwIndex)` |
| `Services/VisitService` | Visit teleport, Shells with limits | `visit(p, plot)`, `giveShell(p, plot)` |
| `Services/GiftService` | Offers, accept-time rechecks, reserve / deliver / finalize retries | `offer(p, targetPlot, uid)`, `respond(p, transferId, accept)`, `retry(transferId)` |
| `Services/InviteService` | Invites, referrals, group prompt | `prompt(p)`, `onJoin(p)` |
| `Services/AnnouncementService` | Server and global banners via MessagingService | `onCatch(p, info)`, `onChain(p, c)` |
| `Services/LeaderboardService` | Weekly and all-time scores, coalesced ODS writes, cached pages | `submit(p)`, `page(board, scope, pageIndex)` |
| `Services/CodesService` | Code redemption, once per account | `redeem(p, code)` |
| `Services/SettingsService` | Validated settings | `set(p, key, value)` |
| `Services/Metrics` | AnalyticsService wrapper, aggregation, fixed field lists | `onboarding(p, step)`, `funnel(p, name, sid, step)`, `economy(...)`, `progression(...)`, `custom(p, name, value, fields)` |
| `Services/AntiCheat` | Violation counters, perfect-rate stats, kicks | `flag(p, reason)`, `recordThrow(p, stats)` |
| `Util/RateLimiter`, `Util/Validation` | Token bucket; type, NaN, int and enum checks | `take(p, name)`, `clear(p)`; `int(n, lo, hi)`, `enum(v, set)` |

**Client (`common/client`)**

| Module | Responsibility | Key public API |
|---|---|---|
| `Controllers/InputController` | Maps touch, KBM and gamepad to actions | `bind(action, fn)`, `platform()` |
| `Controllers/SkipController` | Requests tokens, runs meters with `Util/Meter`, sends `Throw`, hands results to the renderer | `start()`, `onResult(fn)` |
| `Controllers/StoneRenderer` | Animates the stone along `ChainResult.events`, splash pools, other players' echoes | `play(result)`, `playEcho(echo)` |
| `Controllers/CameraController` | Dock camera, slow-mo, replay angles | `slowMo(trigger)`, `replay(lastResult)` |
| `Controllers/RevealController` | Reveal sequence by tier, Place/Keep/Sell | `show(catchInfo)` |
| `Controllers/AquariumController` | Pooled creature models in 8 tanks, LOD, income floats | `apply(snapshot)`, `setLod()` |
| `Controllers/HUDController` | Coins prediction, next goal, chips, timers | `setState(delta)` |
| `UI/*Screen` (Shop, Lakes, Index, Quests, Visit, Gift, Leaderboards, Settings, WelcomeBack, Odds) | Screens from §11 on UIKit (Fusion) | `open()`, `close()` |
| `Controllers/AnnouncementController` | Banner queue and throttling | `push(msg)` |
| `Controllers/SoundController` | Pitch per bounce, layers, sliders | `play(id, opts)`, `setVolume(bus, v)` |
| `Controllers/OnboardingController` | Arrows, pulses and hints from the server step | `setStep(n)` |
| `Controllers/StateController` | Holds the projection from snapshot and deltas | `get()`, `changed: Signal` |

### 14.3 Zap remote list

All are reliable unless marked. Wire ids for creatures, stones, launchers, lakes and items are explicit numbers in Config. No `UserId` goes on the wire as u32: players are identified by plot index (u8).

| Remote | Direction | Payload | Validation (beyond Zap types) | Rate limit (cap / refill per s) |
|---|---|---|---|---|
| `RequestToken` | C→S | — | Data ready; `serverNow ≥ nextRewardAt − 0.3 s`; bucket has a free slot after one auto-sell attempt (§2.7); no live unused token | 2 / 1 |
| `Token` | S→C | `{id: u32, seed: u16, powerPeriodMs: u16, anglePeriodMs: u16, issuedAt: f64}` | — | — |
| `LockPower` | C→S | `{tokenId: u32}` | Token owned, unused, age ≤ 20 s. No client timestamp. Quality from the server clock (§14.5) | 2 / 1 |
| `LockAngle` | C→S | `{tokenId: u32}` | Power already locked; `serverNow ≥ nextRewardAt`; at least 120 ms after the power lock arrived | 2 / 1 |
| `ThrowResult` | S→C | `{tokenId: u32, landingStuds: u16, events: {tMs: u16, distStuds: u16, perfect: u8}[60], zone: u8, luck: f32, catch: CatchInfo}` | Fixed 60-bounce array. Encoded size **325 B** (4+1+2+4+300+14), assert ≤ 400 B. No RNG seed | — |
| `CatchInfo` (type) | — | `{uid: u32, creatureId: u16, muts: u8[0..2], shiny: bool, huge: bool, oneInXLog: u16, autoPlaced: bool, sold: bool}` | The uid is already in the profile when this arrives | — |
| `ThrowEcho` | S→C (unreliable) | `{plot: u8, bounces: u8, reachPct: u8, tier: u8}` | — | — |
| `PlaceCreature` | C→S | `{uid: u32, slot: u8(1..30)}` | Uid owned, not placed; slot ≤ owned slots | 6 / 3 |
| `RemoveCreature` | C→S | `{slot: u8(1..30)}` | Slot occupied; bucket has room | 6 / 3 |
| `SellCreatures` | C→S | `{uids: u32[1..50], includeMythic: bool}` | All owned, unlocked, not placed; dedupe | 2 / 0.5 |
| `LockCreature` | C→S | `{uid: u32, locked: bool}` | Owned | 6 / 3 |
| `BuyGear` | C→S | `{kind: enum{Stone, Launcher}, id: u8}` | Next tier only or any unowned with lake gate met; cost via `trySpend` | 3 / 1 |
| `Equip` | C→S | `{kind: enum{Stone, Launcher}, id: u8}` | Owned; not mid-flight | 4 / 2 |
| `BuyUpgrade` | C→S | `{kind: enum{Slot, Filter, NightLight}}` | Below cap; cost | 4 / 2 |
| `BuyDecor` | C→S | `{decorId: u8, spot: u8(1..6)}` | Exists; cost; spot free | 3 / 1 |
| `UnlockLake` | C→S | `{lakeId: u8}` | Next lake; index gate; cost | 2 / 0.5 |
| `TravelLake` | C→S | `{lakeId: u8}` | Unlocked; not mid-flight | 2 / 0.5 |
| `UseItem` | C→S | `{itemId: enum{LuckyBait, LuckPotion, SuperLuck}, pool: enum{Earned, Paid}}` | That pool's count ≥ 1. Paid pool rejected when `canReceivePaidLuck` is false | 2 / 1 |
| `BuyEventOffer` | C→S | `{offerId: u8}` | Offer exists in `Config/Events`, event is active, shard price read on the server, balance ≥ price | 2 / 1 |
| `RequestLeaderboard` | C→S | `{board: u8, scope: u8, page: u8(0..9)}` | Page size 10. Served from the 120 s cache | 2 / 0.5 |
| `LeaderboardPage` | S→C | `{board: u8, scope: u8, page: u8, rows: {name: string.utf8(1..20), value: f64}[0..10]}` | — | — |
| `ClaimOffline` / `ClaimLogin` | C→S | — | Pending > 0 / not claimed today | 2 / 0.2 |
| `ClaimQuest` | C→S | `{index: u8(1..5), weekly: bool}` | Complete and unclaimed | 4 / 1 |
| `Visit` | C→S | `{plot: u8(1..4)}` | Occupied plot; 5 s cooldown | 1 / 0.2 |
| `GiveShell` | C→S | `{plot: u8(1..4)}` | Not self; ≤ 30 studs; daily limits (§4.6) | 1 / 0.5 |
| `GiftOffer` | C→S | `{plot: u8(1..4), uid: u32}` | §7.2 rules; reserves the catch and saves before the prompt | 1 / 0.1 |
| `GiftRespond` | C→S | `{transferId: string.utf8(16), accept: bool}` | Recheck policy, capacity, ownership, origin lake, and daily limits | 2 / 0.5 |
| `RedeemCode` | C→S | `{code: string.utf8(1..20)}` | ≤ 20 **bytes** re-checked; `[A-Z0-9]` only; once per account | 3 / 0.2 |
| `SetSetting` | C→S | `{key: enum{..., AutoSkip}, value: u8(0..100)}` | `AutoSkip` requires the pass. The server then schedules Good/Good throws at `nextRewardAt` | 10 / 5 |
| `RequestSnapshot` | C→S | — | Data ready | 2 / 0.2 |
| `Snapshot` | S→C | `{coins: f64, incomePerSec: f64, data projection, plots: TankSnapshot[0..4], world: WorldState, boosts: BoostState}` | — | — |
| `StateDelta` | S→C | `{coins: f64?, incomePerSec: f64?, items?, slots?, gear?, quests?}` | Sent every 5 s or on change | — |
| `TankUpdate` | S→C | `{plot: u8, slots: {creatureId: u16, muts: u8[0..2], shiny: bool, huge: bool}[0..30], decor: u8[0..6], shells: u32}` | — | — |
| `World` | S→C | `{weather: u8, weatherEndsAt: f64, surging: u16[3], surgingEndsAt: f64, tide: u16, tideEndsAt: f64?, event: u8}` | — | — |
| `Announce` | S→C | `{kind: enum{Rare, Global, Secret, Chain, ServerLuck}, name: string.utf8(1..20), creatureId: u16, muts: u8[0..2], oneInXLog: u16, value: u16}` | — | — |
| `GiftIncoming` | S→C | `{transferId: string.utf8(16), fromName: string, catch: CatchInfo}` | — | — |
| `Notice` | S→C | `{code: u16}` (localized client strings) | — | — |

Timestamps on the wire are `f64` from `workspace:GetServerTimeNow()`. There are no `f32` absolute times.

### 14.4 ProfileStore data schema (store `SkipSummon_PlayerData`, key `Player_<UserId>`)

```luau
export type PlayerDataV1 = {
	Version: number, -- 1
	Coins: number, LifetimeCoins: number,
	Gear: { Stones: { [string]: boolean }, Launchers: { [string]: boolean }, Stone: number, Launcher: number },
	Aquarium: { Slots: number, Filter: number, NightLight: number, Placed: { number }, Decor: { number } }, -- Placed[slot] = uid or 0
	Creatures: { [string]: { id: number, m: { number }, s: boolean, h: boolean, t: number, lake: number, ob: boolean, g: boolean?, gAt: number?, by: string?, l: boolean?, reserve: string? } }, -- key = tostring(local uid). lake = origin lake. ob = onboarding catch
	NextUid: number,
	Index: { [string]: number }, -- creatureId -> times caught
	Lakes: { Unlocked: { [string]: boolean }, Current: number },
	Items: { LuckyBait: number, LuckPotionEarned: number, LuckPotionPaid: number, SuperLuckEarned: number, SuperLuckPaid: number },
	Boosts: { Earned: { [string]: number }, Paid: { [string]: number } }, -- remaining seconds; paid pauses while ineligible
	Stats: { Throws: number, BestChain: number, BestBounces: number, RarestLog: number, WeekId: number, WeekBestChain: number, WeekBestBounces: number, WeekRarestLog: number, ShellsGiven: number, ShellsReceived: number, ShellsWeek: number, ShellsWeekId: number },
	Login: { Streak: number, Best: number, LastDay: number, GraceUsedCycle: boolean },
	Quests: { DayId: number, Daily: { { id: string, p: number, c: boolean } }, WeekId: number, Weekly: { { id: string, p: number, c: boolean } } },
	Social: { ShellDay: number, ShellsToday: { [string]: boolean }, GiftDay: number, GiftsSent: number, GiftsReceived: number, Outbox: { { id: string, uid: number, to: number, state: string } }, Inbox: { [string]: number }, ReferralDone: boolean, ReferralsRewarded: number },
	Offline: { PaidThrough: number, Rate: number, NightLight: number, DoubleOffline: boolean, CoinsPass: boolean, Pending: number, BalanceAtPaidThrough: number },
	Onboarding: { Step: number, ThrowsDone: number },
	Cosmetics: { Owned: { [string]: boolean }, Trail: string, Splash: string, Theme: string },
	Event: { Id: string, Shards: number, Claimed: { [string]: boolean } },
	Codes: { [string]: boolean },
	Settings: { [string]: number }, -- includes AutoSkip 0/1
	Purchases: { Ring: { string }, Head: number, Set: { [string]: boolean } }, -- hot ring of 300 ids; older ids live in SkipSummon_Receipts
	ServerLuck: { [string]: { state: string, activatedAt: number, endsAt: number } }, -- Pending or Active only, keyed by PurchaseId
	OneTime: { [string]: boolean }, -- StarterPack, RestrictedStarter
	PlaytimeSec: number, FirstJoin: number,
}
```

- `Version = 1` in a **new** store name, so there is no migration from the TD template. The migration chain starts empty, and the test fixture covers v1 load plus a rejected future version (v2 on a v1 server).
- Bounded size: creatures ≤ 180 × ~80 B ≈ 14 KB, purchase ring 300 × ~40 B ≈ 12 KB, gift inbox capped at 50 transfer ids, outbox capped at 5. Target < 40 KB per profile. The receipt archive is a second store, not a growing list on the profile.
- Only `DataService` writes. Clients receive projections.

### 14.5 Server-authoritative skip validation and anti-exploit

1. **Token issue** (`RequestToken`): under the profile lock, require a free bucket slot (§2.7). Store `{id, issuedAt = GetServerTimeNow(), seed, powerPeriod, anglePeriod, stone, launcher, lake}`. One live token. It expires after 20 s. Issuing a token does not change `nextRewardAt`.
2. **Live taps.** `LockPower` and `LockAngle` carry only the token id. The server sets the evaluated time to `clamp(GetServerTimeNow() − 0.150, issuedAt, GetServerTimeNow())`. Latency allowance is **0.150 s**. Meter quality comes from `Util/Meter` at that time. The client does not send a past tap time. `LockAngle` is rejected before `nextRewardAt`, and when it arrives less than 120 ms after `LockPower`. Auto Skip never sends these remotes: the server applies Good/Good when the pass is owned, the setting is on, and `serverNow ≥ nextRewardAt`.
3. **Reward clock.** On accept, `nextRewardAt = serverNow + (0.6 + 0.18 × N) / speed`. The next `LockAngle` waits until that instant. `RequestToken` may run at `nextRewardAt − 0.3 s`. That prefetch does not grant a catch early.
4. **RNG:** one server `Random` per player seeded from `Random.new()`. The roll runs inside one non-yielding pipeline call. The seed is not on `ThrowResult`. Distances on the wire are the quantized results of the jitter, so the owner's splashes match the server landing.
5. **Commit before reveal.** Create the record, increment `NextUid`, set `lake` to the throw's lake, set `ob` on throws 1 and 3, and update the index, in one `DataService` mutation. Then send `ThrowResult`. A disconnect during the card leaves the creature in the bucket. Tests: bucket full with auto-sell off (no token); bucket full of Commons with auto-sell on (one Common sold, then a token); two requests and one free slot (one token); reconnect during the reveal (same uid still owned).
6. **Automation budget.** A script that locks both meters on the server clock can Perfect every throw. §5.9 prices that path in catches, sale coins and shards per hour against the 450 throws/hour of the 8.0 s cycle. **AntiCheat** still logs a rolling window of 100 throws and kicks on 5 protocol violations in 10 min (expired token, angle lock before power, angle lock before `nextRewardAt`). Flags are logged with userId and are never an auto-ban. Perfect play itself is not a violation.
7. **Gifting, one transfer id, three saves.** `reserveGift` stamps `reserve = transferId` on the sender's creature and appends an Outbox row in state `Reserved`, then saves. `deliverGift` rechecks both players' trade policy, the recipient's bucket space, the sender's ownership, `ob`, lock, regift timer, daily caps, and `Lakes.Unlocked[record.lake]`. It inserts the creature under the recipient's `NextUid` (the sender uid is not reused), sets `Inbox[transferId] = localUid`, and saves. A second delivery of the same id sees the inbox row and does not insert again. `finalizeGift` removes the reserved creature, increments the send count, sets the outbox to `Finalized`, and saves. Decline or expiry calls `releaseGift` and clears `reserve`. Tests: kill the server after the reserve save, after the delivery save, and after finalize; a recipient who already owns some other creature with the sender's numeric uid keeps both, because the gift got a new local uid. A Pebble-only recipient rejects Icicle Smelt (144/s) and a Glacier-origin Eclipse Serpent. Three donors do not stack past the daily receive cap, and each accept rechecks the lake.
8. **Leaderboard integrity:** chain, bounces and rarest values come only from server results. Gifted creatures and onboarding throws are excluded. Weekly scores compare with `WeekBestChain`, `WeekBestBounces` and `WeekRarestLog` for the current `WeekId` (§14.8).
9. **Secrets:** codes and anti-cheat thresholds live in `common/server/Config`. ReplicatedStorage only holds public data (odds are public on purpose).

### 14.6 Receipts and passes
Per the architecture review: one `ProcessReceipt`, set early. `NotProcessedYet` if the player is missing or not ready, the product is unknown, the player is policy-restricted for a gated product, an error occurs, or the save is unproven. The grant is keyed by PurchaseId and committed with the ring insert in one mutation, then `Save()` runs and the server waits until `LastSavedData` contains that id (timeout 15 s). A duplicate id in the ring or in `SkipSummon_Receipts` returns `PurchaseGranted` and does not grant again. A repeat receipt for an already-owned one-time product does not grant potions, trails, or luck again. Compensation is 5,000 coins times the live `eventIncomeMult` (1 when no event publishes an income multiplier), paid at most once per account across all one-time packs. The flag is written in the same profile commit as the PurchaseId, and that save is proven before `PurchaseGranted`. A later receipt, including one with a new PurchaseId, records the id and returns `PurchaseGranted` without paying again. The amount is that floor, not the pack's coin line, so a Starter Pack repeat does not pay another 20 minutes of income. Coin Splash still pays minutes of current aquarium income, and that rate includes `eventIncomeMult` (§3.5, §10.3).

**Archive before eviction.** The ring holds 300 ids. Before a slot is overwritten, `ReceiptService` writes `SkipSummon_Receipts` key `Purchase_<id>` with `{userId, productId, savedAt}` and the Server Luck record if this id is one, and it waits for that write. Only then does the ring drop the id. A retry after the ring has wrapped still finds the archive.

**Server Luck states.** The grant saves an entitlement, not a running timer: `ServerLuck[purchaseId] = {state = "Pending"}`. Activation sets `Active`, `activatedAt` and `endsAt` (now + 600 s) and saves before the in-memory boost is shown. When `endsAt` passes, the entry is removed from the profile in the same save that marks the archive record `Consumed`. A crash after the purchase save and before activation leaves `Pending`; the next join of the buyer activates it once. A crash during the 10 min restores the remaining time from `endsAt`.

Pass ownership: `UserOwnsGamePassAsync` in pcall on join, cached, and re-checked on `PromptGamePassPurchaseFinished`. Tests: the same Coin Splash id delivered again after 301 newer purchases grants once; a crash between the Server Luck save and activation leaves `Pending` and then activates once.

### 14.7 Offline income computation

`PaidThrough` only moves forward. `Rate`, `NightLight`, `DoubleOffline` and `CoinsPass` are the logout snapshot. `BalanceAtPaidThrough` is the coin balance in the same snapshot. Online income and the watermark move in one mutation: the 1 Hz tick adds coins and sets `PaidThrough = max(PaidThrough, os.time())` and `BalanceAtPaidThrough = Coins` together. A periodic save persists that triple. Unsaved ticks are lost on a crash. They are not paid again, because the saved watermark matches the saved balance.

```
on profile ready, under the session lock:
    now = os.time()
    if now < PaidThrough:
        earned = 0                                -- backward clock; watermark stays
    else:
        away = now − PaidThrough
        if away < 60: earned = 0
        else:
            capSec = (3h + 45min × Offline.NightLight) × (Offline.DoubleOffline ? 2 : 1)
            earned = floor( Offline.Rate × (Offline.CoinsPass ? 2 : 1) × min(away, capSec) × 0.30 )
            earned = min(earned, Offline.Rate × (Offline.CoinsPass ? 2 : 1) × capSec × 0.30 − Pending)
        Pending += earned
        PaidThrough = now                         -- closes the gap, including a sub-60 s gap
        BalanceAtPaidThrough = Coins              -- Pending is not in Coins yet
on leave, same mutation:
    PaidThrough = max(PaidThrough, os.time())
    Rate = aquarium rate with temporary boosts off
    NightLight, DoubleOffline, CoinsPass = entitlements now
    BalanceAtPaidThrough = Coins
ClaimOffline and the 30 s auto-claim, same lock, one mutation:
    Coins += Pending
    Pending = 0
    BalanceAtPaidThrough = Coins
```

A pass bought while away is not written into the logout snapshot, so that interval uses the old rate once. The new pass applies to time after the next leave. Tests: `now < PaidThrough` credits 0 and leaves the watermark; a rejoin after a saved checkpoint credits the new gap once and a second rejoin credits 0; two claims in the same lock see Pending go to 0 on the first; a 2× Coins pass granted during the away window does not multiply that window.

### 14.8 Leaderboards

| Board | Store | Write rule | Read rule |
|---|---|---|---|
| Chain all-time | ODS `LB_Chain` | Coalesce dirty scores. Flush at most once per player per 5 min, and on leave. Compare with `BestChain` | `GetSortedAsync(false, 100)` every 120 s, cached for `LeaderboardPage` |
| Chain weekly | ODS `LB_Chain_W<weekId>` | Same throttle. Compare with `WeekBestChain` after resetting weekly fields when `WeekId` changes | as above |
| Aquarium Value | ODS `LB_Value` (floor of value; values < 2^53) | Every 5 min if changed by > 1% | 120 s |
| Rarest all-time / weekly | ODS `LB_Rarest`, `LB_Rarest_W<weekId>` (log10 × 1000) | Same 5 min coalesce as chain. Weekly compares with `WeekRarestLog`, not `RarestLog` | 120 s |
| Top Aquariums weekly | ODS `LB_Shells_W<weekId>` | Every 5 min if changed. Keyed by `ShellsWeekId` | 120 s |

A failed write stays dirty and retries on the next flush. The experience-wide budget (300 + 20 × CCU) is not the server's headroom. At 8 players the server budgets used here are **70 ordered writes per minute** and **21 sorted-list requests per minute**. Worst case writes: 8 players × 6 stores / 5 min = **9.6 writes/min**. Reads: 6 stores × one `GetSortedAsync` every 120 s = **3 requests/min**. Both sit under those server budgets. MemoryStore is not needed for the MVP boards. The global rare-catch feed uses MessagingService (§7.3).

### 14.9 Performance budgets

| Budget | Target | How to measure |
|---|---|---|
| Join → first interactive frame | ≤ 8 s on a mid phone; ≤ 5 s on PC | Stopwatch from the Studio test client and a real device; `Spawned` funnel timestamp minus join |
| Client FPS | 60 on a mid phone (iPhone 11 / Galaxy A54 class), ≥ 30 on low-end | MicroProfiler, in-game FPS overlay |
| Client memory | ≤ 900 MB on mobile | Developer Console Memory tab |
| Creature models | ≤ 240 live (8 tanks × 30); ≤ 1,500 tris each; full animation < 80 studs, 4 Hz animation 80–200 studs, hidden > 200 studs; pooled, never destroyed | Pool counters |
| Splash/VFX | ≤ 12 rings, ≤ 150 particles live; income floats ≤ 12 | Counters |
| Server step | ≤ 0.3 ms per throw; income tick ≤ 0.2 ms per server; frame < 5 ms at 8 players | MicroProfiler (server) |
| Network per client | ≤ 3 KB/s steady; a 60-bounce `ThrowResult` is 325 B and must stay ≤ 400 B; `ThrowEcho` ≤ 16 B unreliable | Developer Console Network tab, plus a byte-length assert on the encoded result |
| DataStore | §14.8; no DataStore calls in per-frame or per-throw paths | Budget logs |

---

## 15. Risks and mitigations

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Niche already has stone-skip games, and our name is close to "Skip Stones to Summon Creatures" | High | Near-duplicate filter, lower play-through | Distinct icon and thumbnails, different description words, a juice-first clip moment; check the near-duplicate risk in beta CTR |
| The "For Animals" wave fades before launch | Medium | Lower interest in the frame | Pipeline swap (§2.8) makes a verb change a 1–2 week job; kill/pivot gate (§9.1) |
| The meter is too hard for young players | Medium | Bounce 61–180 s | Windows double on throws 1–3 and ×1.5 on 4–10; steadiness from launchers; Good throws still pay; watch funnel steps 2→3 |
| Offline pays too much compared with active play | Medium | Short sessions | 30% rate, 3–6 h cap; the sim asserts the active share ≥ 20% of daily coins on Day 3 |
| The funded §5.8 ramps and the random sim disagree | High | Milestones too fast or too slow | §5.9 asserts ±25% and the unlock shares; tuning order §5.10 |
| Perfect-input scripts top the chain leaderboard | Medium | Unfair boards | Live taps on the server clock; the §5.9 automation rows price perfect play; weekly boards; manual review before any prize |
| Gifting scams, dupes, or a high-lake gift on a new account | Medium | Player harm, lost or doubled creatures, skipped lakes | Transfer id with three saves; fresh recipient uid; origin-lake gate; onboarding catches stay; daily caps; no trading in the MVP |
| Paid random items policy | Low | Store rejection, regional issues | Details view of final outcomes before payment; per-thrower paid-luck check; restricted starter has no coins; no gambling imagery |
| Votes (Shells) confused with game likes | Low | Policy flag | The word "Shell" everywhere; Shells reward cosmetics only; nothing checks game like or favorite state |
| Content debt after a spike | High | Players leave after a week | W2–W4 built before launch; config-driven creatures and lakes; event framework reused |
| Lag with 240 creature models on low-end phones | Medium | FPS drops, bounce | LOD and culling, pooled models, tris budget, phone test on Days 7 and 12 |
| A receipt grants twice, or Server Luck vanishes on crash | Low | Extra coins or a missing boost | Archive before the 300-id ring drops an id; Server Luck saves Pending, Active and Consumed (§14.6) |
| DataStore or MessagingService outage | Low | Lost banners, delayed boards | `OnCriticalToggle` notice; boards cached; announcements are best-effort |
| Clip camera annoys repeat players | Medium | Shorter sessions | Setting with Big moments / Always / Off; tap to skip; max 6 s |
| Licensed or look-alike IP sneaks into the creatures | Low | DMCA takedown | Original names and designs only; review the art against the roster in §3.3 before upload |

---

## 16. Review changelog

Applied `docs/reviews/codex-gdd-review.md` on 14 Dec 2026. Finding ids are that review's numbers.

| Id | What changed |
|---|---|
| 1 | Paid and earned potions have separate stacks and timers (§5.1, §5.6, §14.4). Each throw checks `canReceivePaidLuck`, including late joiners, and keeps Golden Tide when Server Luck is ineligible (§10.4). The 79 R$ Restricted Starter grants the trail only, with no coins (§10.3). |
| 2 | Paid products open a Details quote from `outcomeOdds` before payment: creature weights, mutation pairs, combined variants, current lake, Surging, weather, boost queue and both caps (§2.7, §10.4, §11.5). A stale quote or a distribution that does not sum to 100% blocks the prompt. A purchase that does not move post-cap L says so. |
| 3 | Gifting uses a `transferId` and three saves: reserve, deliver under the recipient's `NextUid`, then finalize (§7.2, §14.5). Restart-after-each-save is a Day 9 test. |
| 4 | `LockPower` and `LockAngle` are live taps scored on the server clock with a 0.150 s allowance (§1, §14.3, §14.5). `nextRewardAt` includes flight time; the 0.3 s token prefetch does not shorten it. §5.9 prices perfect automation against the 8.0 s cycle (450 throws/hour, and 1,956.52 throws/hour at N = 12 and 1.5×). |
| 5 | Catches store `lake`. Gifts require that lake to be unlocked, and throws 1 and 3 (`ob`) cannot be gifted (§3.1, §3.3, §5.5, §7.2). Icicle Smelt at 144/s cannot fund an 8/s new account. |
| 6 | Offline uses a nondecreasing `PaidThrough` with the logout rate, entitlements and balance in one mutation (§4.3, §14.7). Both claim paths clear Pending together. Backward time, crash/rejoin, double claim and a pass bought while away are specified tests. |
| 7 | Purchase ids roll into `SkipSummon_Receipts` before the 300-id ring drops them (§14.6). Server Luck saves `Pending`, `Active` (`endsAt`) and `Consumed`. |
| 8 | Mutation chance is 26% at chain 10 and 35% at chain 25. The second slot is a bounded draw from the types still left. Blood and Festive are a 5% occupancy split 10/11 and 1/11 across the two slots, not a one-type pool. Base mean multiplier is **1.348814**. A non-Shiny Huge Golden Mythic is 1 in **12,407,718** (§2.4, §3.4, §3.5). |
| 9 | §5.8 is a purchase budget. Slots 7–14 cost **228,233**, filters 1–8 cost **115,951**, and the minute-30 set is **988,884** (549.30 coins/s over 1,800 s). A flat 20,000/s for two days pays **349,200,000**, short of Glacier. The Day 1 ending rate is **45,600/s** (8 Mantas + 8 Sturgeons × filter 15), and two flat days plus the Day 1 carry pay Glacier, Fogglass and the Catapult with **38,642,389** left. Night Light's four prices are in §5.4. §5.9 specifies `DayModel.luau` over seeds 1–200. |
| 10 | Sales are `30 × ownRate` (origin lake, mutations, Shiny, Huge; no filter and no 2× pass). §5.9's farming rows cover free manual, perfect automation, paid Auto/Turbo, full-bucket sales and matched-gear tank income. The 3% share uses gross sources as the denominator. The 6× cap uses free-manual active coins at the frozen Day 1 stack. |
| 11 | A token requires a free bucket slot. The catch is committed before `ThrowResult`. There is no 60 s pending hold (§2.7, §14.5). |
| 12 | `BuyEventOffer` spends server-priced shards. Auto Skip is a pass-gated setting the server schedules at `nextRewardAt`. `LeaderboardPage` returns cached rows (§5.1, §10.2, §14.2, §14.3). |
| 13 | The owner's result includes quantized `landingStuds` and per-bounce `distStuds`. A 60-bounce payload is **325 B** and must stay ≤ 400 B. The roll seed stays on the server (§2.3, §14.3). |
| 14 | Zones are half-open at 0.40, 0.70 and 0.95 (§2.3, §6.1). Raw and credited distance are separate. Example A is 58.623 studs (0.39082, Near). Example B credits **150** when bounce 12's raw distance is 144.652. The gear column uses P = 0.88: Pebble/Hand **7** bounces, Slate/Hand **8**. Example C is 26 bounces, 519.303 studs, luck **916.823**. |
| 15 | §3.2 displays round from unrounded weights. L = 1,000 Mythic is **1.0762%**. L = 40 Secret is **1 in 1,523**. `Odds.luau` checks the unrounded probability and the display string separately (§5.9). |
| 16 | Weekly chain, bounces and rarest each have a `WeekId` field. Rarest writes use the same 5 min coalesce as chain. At 8 players the server budgets are **70** ordered writes and **21** sorted-list requests per minute; the flush is 9.6 writes/min and 3 reads/min (§14.4, §14.8). |
| 17 | 15 Dec 2026 economy tune. Blinkfrost Lake unlock **750M → 350M** (§5.5, §6.1). §5.8 checkpoint incomes are the greedy-sim medians: minute 1 **32/s**, minute 5 **370/s**, minute 30 **7,200/s**, Day 3 **445,000/s**, Day 7 **2,600,000/s**. Day 1 stays **45,600/s**. §5.9 active-aquarium share **35% → 20%**. Kept: minute-30 set **988,884**, the 45,600/s reference stack, offline 30% and two 3 h claims. |
| 18 | 15 Dec 2026 world art. Yiğit adopted the stud style (§6.1, §11.1, §11.6): Plastic stud MaterialVariants and chunky block modeling on every prop, structure, sign and later hero model; smooth water; ShadowMap; Neon only on thin trims. Pebble Pond has 4 houses in one row behind the docks. Pixel art stays on the UI, cards, icons, reveal art and thumbnails. |
