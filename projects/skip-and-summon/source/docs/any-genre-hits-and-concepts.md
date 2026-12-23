# Roblox — What's Hitting Now (Any Genre) & 3 Original Concepts

*Prepared Dec 14, 2026 (Europe/Istanbul). Companion to roblox-hit-formula-research.md — discovery algorithm, FTUE, retention hooks, launch/ads, benchmarks and policy details live there and are **not repeated here**. Every figure has an inline source. **[EST]** = our estimate/arithmetic; **[LOW]** = single secondary source, SEO/fan site, or trackers that disagree. Tracker data (Rolimon's, RBLXSTAT, StatRoblox, RivalDucks, PlaySurge…) is third-party, not Roblox-official; Rolimon's "Average Playtime" has no published definition, so treat it as directional.*

---

## 0. TL;DR

1. **The platform is soft, the content is exploding.** Q3 2026: daily players 138M (**−9% YoY**), hours engaged ~34B (**−15% YoY**), bookings $1.7B (**−12% YoY**) ([Roblox Q3'26 letter](https://www.sec.gov/Archives/edgar/data/1315098/000162828026068235/ex991-q32026earningsshar.htm), [GGRecon](https://www.ggrecon.com/articles/fastest-growing-new-roblox-games-november-2026/)). Meanwhile Roblox says its AI **Build** tool has produced 70,000+ published games and >80% of the top-100 games use AI tools ([PC Gamer](https://www.pcgamer.com/software/ai/ai-powered-game-development-is-leading-to-an-explosion-of-content-roblox-says-as-it-brags-about-70-000-games-published-on-its-platform-in-the-last-5-months-alone/)). Supply is cheap; **attention is scarce** — our edge must be hook + execution speed, not "we shipped".
2. **#1 right now: Anime Pixel Legends** (872.8K playing on Roblox's own chart, Dec 14, [Roblox charts](https://www.roblox.com/charts)), with a ~70-min average playtime ([Rolimon's](https://www.rolimons.com/game/127888232241302)) — details in first doc §1.1. #2 is **Steal An Egg** (peak **14.31M** on Sep 19, 2026; launched Jul 25, 2026) ([RivalDucks](https://rivalducks.com/apps/radar/games/10563114921-steal-an-egg)).
3. **2026 H2 has two dominant templates:** (a) *"steal/collect → passive income → upgrade → rarer"* (Steal An Egg, Break and Steal an Egg), and (b) the **"[Verb] For Animals"** idle-collect wave: Throw Food (peak 2.47M), Snipe (peak 1.17M), Shoot Arrows (243K) — same progression frame, **swap one core interaction** ([BelugaGlobal](https://global.baijingapp.com/article/snipe-for-animals-roblox-860000-concurrent-players-three-weeks), [StatRoblox](https://statroblox.com/top-100/2026)).
4. **Hits are brutally short-lived** unless they have depth/live-ops. Peak → today: Steal a Brainrot 25.8M → ~107K; Grow a Garden 22.4M → ~18K Nov avg; 99 Nights 14.2M → ~172K ([Rolimon's](https://www.rolimons.com/game/109983668079237), [StatRoblox](https://statroblox.com/leaderboards/playing), [PlaySurge](https://playsurge.gg/reports/roblox-november-2026)). **Plan for a 3–8-week spike and design the update pipeline first.**
5. **Small teams *can* win:** Fisch (solo, ~4 months), 99 Nights (3 devs + 2 artists, ~3 months), Crazy Pilots (solo, ~1 month, 20M visits in month one), Break and Steal an Egg ("created almost entirely with AI", top-20 by CCU) — sources in §1.
6. **Recommendation (§3): build "Skip Stones" — an idle-collect game with a new, clippable core interaction — on a reskinnable engine, hold the launch behind Experience-Beta gates, and keep a co-op physics game ("Haul It") as the differentiated follow-up.**

---

## 1. What's hitting (Jun–Dec 2026)

### 1.1 Snapshot: top charts today (Dec 14, 2026)

| # | Game | Playing now | Notes (source) |
|---|---|---|---|
| 1 | **Anime Pixel Legends** | 872.8K | New (Nov 5); weekly avg +4,118%, peak 1,533,711 Dec 11 ([GameData.live](https://gamedata.live/weekly/2026-w50), [Roblox charts](https://www.roblox.com/charts)) |
| 2 | **Steal An Egg** | 506.4K | #1 Most Popular since Aug 15, #2 Top Earning ([RivalDucks](https://rivalducks.com/apps/radar/games/10563114921-steal-an-egg)) |
| 3–5 | Brookhaven RP 452.7K · Adopt Me! 332.4K · Blox Fruits 221.6K | | Evergreens ([Roblox charts](https://www.roblox.com/charts)) |
| 6–10 | Murder Mystery 2 · **Snipe For Animals** (~190K) · **99 Nights** (~172–182K) · RIVALS · Dandy's World | | ([StatRoblox](https://statroblox.com/leaderboards/playing), [BloxLarper](https://bloxlarper.com/reports/2026-12-14)) |
| 11–14 | Fisch ~137K · Steal a Brainrot ~107K · Jujutsu Shenanigans · Dress to Impress ~99K | | StatRoblox (same) |
| Up-and-Coming | **Road to Area 51** (~95K, 28 days old), **Build an AI** (~64K) , Hyper Realistic Ragdoll (~100K), Throw An Egg Into Space (~65K) | | ([BloxLarper](https://bloxlarper.com/reports/2026-12-14)) |

Genre share: Simulation dominates (78 tracked games, 2.4M concurrent), then Roleplay 1.1M, RPG 1.1M, Survival 1.1M ([BloxLarper](https://bloxlarper.com/reports/2026-12-14)).

**Most-new traction (Sep–Nov 2026, GGRecon's visits/day ranking of 127 new games):** DONT SPLASH (liminal horror, 9.7M visits/day at day 17, 10-player servers) · Break and Steal an Egg (5.6M/day) · Cat Battles · Turbo Soccer (LATAM-targeted) · RoWorld (open-source-derived territory conquest, 55-player) · Sell Fries! (cosy job + horror "Anomaly") · **Backseat Rally** (co-driver pace-note game; "spreads because people want to play it with someone specific") · Fake an Egg (a con-game built *on* the egg trend) · +1 Spider Arm ([GGRecon](https://www.ggrecon.com/articles/fastest-growing-new-roblox-games-november-2026/)). Trend counts from the same article: 3 of 127 had "egg" in the name, **12 had "ragdoll"**, four were "+1" incremental games, three were co-op fart obbies (>21M visits combined).

### 1.2 Case studies (this-year breakouts + the ones you named)

*(Peak/visits are tracker data; older hits' deep dives are in the first doc §1.2.)*

| Game | Scale | Core loop | Why it spread | Session / retention signals | Monetization | Team / time-to-build |
|---|---|---|---|---|---|---|
| **Steal An Egg** | Launched **Jul 25, 2026**; 1.5B visits & ~1.5M CCU by Sep 4; **peak 14.31M (Sep 19)**; 13.2B visits; 91% like ([Fan guide](https://stealaneggguide.wiki/guides/who-made-steal-an-egg/) **[LOW]**, [RivalDucks](https://rivalducks.com/apps/radar/games/10563114921-steal-an-egg)) | Steal eggs from pets/players → hatch → pets earn money → upgrade treadmill/base → rarer eggs, sizes, mutations | Steal-and-protect meme loop; 7-player servers; admin-abuse events; "update almost daily" ([guide](https://stealaneggguide.wiki/guides/who-made-steal-an-egg/) **[LOW]**) | Nov average fell −37% vs Oct (1.3M → 812K) yet still #1 ([PlaySurge](https://playsurge.gg/reports/roblox-november-2026)); ~3.6% of peak still online today **[EST: 514K ÷ 14.31M]** | Two gamepasses (X2 Money 299 R$, X2 Growth Speed 467 R$) + Robux eggs/skips ([MoneyInGames](https://moneyingames.com/games/roblox/steal-an-egg/items/) **[LOW]**) | Published by group "and Collect Rare Pets" owned by account misfitsbsthree ([guide](https://stealaneggguide.wiki/guides/who-made-steal-an-egg/) **[LOW]**). Trackers list the same account as sole owner of Anime Pixel Legends' group ([RoStats](https://rostats.io/creators/group/52278791) **[LOW]**) — suggests a publisher-style operator; team size unsourced. |
| **Throw Food For Animals** (Goofy Chupacabra) | **Peak 2,465,648 (Nov 21)**; Nov avg 234K (+360% vs Oct) ([StatRoblox](https://statroblox.com/top-100/2026), [PlaySurge](https://playsurge.gg/reports/roblox-november-2026)) | Stop a power meter → food flies down a biome canyon → luck multiplier + biome → slot-style "1 in X" animal reveal → place animal on plot for $/s + offline → pull-up bars raise Throw Power ([PlaySurge breakdown](https://playsurge.gg/breakdowns/throw-food-for-animals)) | Watching a throw + gambling-style reveal; 164 animals in an Index; numbers to decillions | Offline income + no rebirth = long numeric ladder | Training-power ×2 etc. (pass-style boosts; see breakdown) | Team unsourced |
| **Snipe For Animals** (Marde Studios) | **~117 avg players on Nov 23 → 198K avg by Dec 6**, spike >860K on Dec 5 update; **peak 1,165,050 (Dec 12)**; 69M visits by Dec 8; 96% like ([BelugaGlobal](https://global.baijingapp.com/article/snipe-for-animals-roblox-860000-concurrent-players-three-weeks), [StatRoblox](https://statroblox.com/top-100/2026)) | Aim → capture animal → pen → coins → range training → farther biomes | Same frame as Throw Food with *interaction swapped*; scope-zoom on a rare animal is "visually striking" to non-players; slow ramp then winter update | Concurrency fell from the spike to ~160K within 3 days ([BelugaGlobal](https://global.baijingapp.com/article/snipe-for-animals-roblox-860000-concurrent-players-three-weeks)) | Double coins and double range-training, **149 R$ each** (same source) | Studio has almost no traceable track record ([same source](https://global.baijingapp.com/article/snipe-for-animals-roblox-860000-concurrent-players-three-weeks)) |
| **Anime Pixel Legends** | Created Nov 5, 2026; **peak 1.53M**; 137.7M visits; **avg playtime ~70.4 min** ([Rolimon's](https://www.rolimons.com/game/127888232241302)) | Auto-battle RPG + summons, offline rewards (see first doc) | Pixel-anime aesthetic + auto/offline = very low-friction | Highest playtime in this table | 7 gamepasses R$99–399, 38 dev products R$28–1,999; paid summon odds disclosed (e.g., 1% Mythic) ([RoStats](https://rostats.io/games/10774764208), [wiki](https://animepixel.wiki/game-passes) **[LOW]**) | FairsGames group lists a single owner ([RoStats](https://rostats.io/creators/group/52278791) **[LOW]**); bot-suspicion coverage exists ([KakaoGG](https://www.kakao.gg/en/games/roblox/anime-pixel-legends-hit-696686-concurrent-players-what-sparked-the-roblox-bot)) |
| **Road to Area 51** | ~95K playing, 28 days old (BloxLarper above) | 4-player flatbed-truck road trip: scavenge, fuel, sell loot, upgrade truck, fight aliens, 51 miles to a boss ([9to5Gaming wiki](https://9to5gaming.com/road-to-area-51-wiki/) **[LOW]**) | Co-op with friends, journey structure (99 Nights/Dead Rails lineage) | Weekly avg +655% in week 50, peak 143,702 ([GameData.live](https://gamedata.live/weekly/2026-w50)) | Not sourced | Not sourced |
| **Break and Steal an Egg / Huss Valley** | Break & Steal: 325M visits in 58 days, 97% like, peak 1.31M ([GGRecon](https://www.ggrecon.com/articles/fastest-growing-new-roblox-games-november-2026/), [StatRoblox](https://statroblox.com/top-100/2026)) | Pickaxe-smash eggs → steal → base income | Egg-trend fast-follower | −35% in Nov | Not sourced | **Roblox says both were "created almost entirely with AI"** and reached the top 20 by CCU ([PC Gamer](https://www.pcgamer.com/software/ai/ai-powered-game-development-is-leading-to-an-explosion-of-content-roblox-says-as-it-brags-about-70-000-games-published-on-its-platform-in-the-last-5-months-alone/)) |
| **Crazy Pilots** | >20M visits in month one ([Games Atlas](https://gamesatlas.app/article/solo-developer-builds-crazy-pilots-to-20-million-roblox-visits-in-a-month)) | Fly a plane carrying oversized cargo; **co-op delivery bonuses** | Recs feed + creator videos; invites via co-op bonus | n/a | n/a | **Solo dev, just over a month** (same source) |

**The ones you named (see first doc for full detail), with new data points:**

| Game | Peak (Rolimon's) | Avg playtime (Rolimon's) | Today / trend | Monetization (brief) | Team / time-to-build |
|---|---|---|---|---|---|
| **Grow a Garden** | 22.4M (Aug 23, 2025) ([Rolimon's](https://www.rolimons.com/game/126884695634066) — via search summary) | 20.8 min | ~18K Nov avg; "Grow a Garden 2" peaked 500K Aug 9 ([PlaySurge](https://playsurge.gg/reports/roblox-november-2026), [StatRoblox](https://statroblox.com/top-100/2026)) | Shop restock, Robux shortcuts | Original built "in just a few days" by a 16-year-old; partners (Splitting Point) joined at ~500 CCU and began **weekly updates**; ~100K CCU in 2 weeks ([GamesBeat](https://gamesbeat.com/janzen-madsen-interview/)) |
| **Steal a Brainrot** | 25.84M (Oct 11, 2025) ([Rolimon's](https://www.rolimons.com/game/109983668079237)) | **8.9 min** | ~107K now; Nov avg −66% vs Oct | Private servers to protect collections (see first doc) | **Conflicting**: a dev's LinkedIn says "3 days… under $10,000" ([LinkedIn](https://www.linkedin.com/feed/update/urn:li:activity:7351077913296830464), self-reported **[LOW]**) vs. ~4 months per a fan blog ([LootBar](https://lootbar.gg/blog/en/steal-a-brainrot-roblox-top-charts.html) **[LOW]**) |
| **99 Nights in the Forest** | 14.15M (Oct 4, 2025) ([Rolimon's](https://www.rolimons.com/game/79546208627805)) | 15.9 min | ~172–182K; Sat Dec 12 update → 1.56M peak ([RoTerminal](https://roterminal.co/g/7326934954-99-nights-in-the-forest)) | Classes/Robux skips | **3 co-creators, built Mar→Jun 2025 (~3 months; started as a week-long jam), plus 1 artist + 1 animator**; their fastest build vs ~6 months on prior projects ([Roblox DevForum spotlight](https://devforum.roblox.com/t/creator-spotlight-the-story-behind-99-nights-in-the-forest/4036940)) |
| **Dress to Impress** | 1.74M (Dec 14, 2024) ([Rolimon's](https://www.rolimons.com/game/15101393044)) | 12.6 min | ~99K; Oct 2026 peak 542K ([StatRoblox](https://statroblox.com/top-100/2026)) | VIP/pass + dev products | ~30 devs ([Crossplay](https://www.crossplay.news/p/who-makes-dress-to-impress-on-roblox)) |
| **Dead Rails** | 1.48M (Apr 19, 2025) ([Rolimon's](https://www.rolimons.com/game/116495829188952)) | 17.8 min | ~21K Nov avg; #68 in Nov ([PlaySurge](https://playsurge.gg/reports/roblox-november-2026)) | n/a here | "Just the two of us" in May 2025 (RCM Games), later ~4 devs per a forum post **[LOW]** ([Slyther Games](https://www.slythergames.com/2025/05/16/dead-rails-update-0-14-0-adds-potions/)); 99 Nights credits it as an inspiration ([DevForum](https://devforum.roblox.com/t/creator-spotlight-the-story-behind-99-nights-in-the-forest/4036940)) |
| **Fisch** | 1.27M (Oct 18, 2025) ([Rolimon's](https://www.rolimons.com/game/16732694052)) | **30.2 min** | 747.6K Dec 12 Fischmas peak; ~137K now | Passes/products; brand ads on in-game rods reported ([Bloomberg via search summary **[LOW]**]) | **Solo, ~4 months, launched Oct 2024** ([DevForum spotlight](https://devforum.roblox.com/t/creator-spotlight-woozynate-makes-a-splash-with-fisch/3269481)) |

**Read-across:** playtime separates hits that last (Fisch 30 min, APL 70 min) from pure spikes (Brainrot 8.9 min). Seasonal/event updates revive old games (Fisch Fischmas 747.6K, Adopt Me 2.07M on Dec 5, 99 Nights Saturday).

---

## 2. Reusable patterns for a small, AI-assisted team

Platform evidence for AI-assisted building: Roblox's Q3 letter says Break and Steal an Egg and Huss Valley were "created almost entirely with AI" and reached the top 20; >80% of the top-100 used AI tools in the past month; Build (prompt→game) is in alpha in NZ/SG/Serbia/Thailand ([PC Gamer](https://www.pcgamer.com/software/ai/ai-powered-game-development-is-leading-to-an-explosion-of-content-roblox-says-as-it-brags-about-70-000-games-published-on-its-platform-in-the-last-5-months-alone/)), reportedly reaching the US in December ([GGRecon](https://www.ggrecon.com/articles/fastest-growing-new-roblox-games-november-2026/)). Tools: [Studio Assistant](https://create.roblox.com/docs/assistant/guide), [Studio MCP server](https://create.roblox.com/docs/studio/mcp), [external coding harness](https://create.roblox.com/docs/ai/coding-harness), [Cube 3D generation](https://about.roblox.com/newsroom/2026/02/accelerating-creation-powered-roblox-cube-foundation-model).

| Pattern | Evidence | Cost for us | Reuse? |
|---|---|---|---|
| **One-sentence loop, one skill interaction + luck roll** (aim/throw/skip → multiplier → reveal) | Throw Food, Snipe, Shoot Arrows: "keep a proven progression system and change the core interaction" ([BelugaGlobal](https://global.baijingapp.com/article/snipe-for-animals-roblox-860000-concurrent-players-three-weeks)) | Very low systems cost: meter, RNG, income tick, shop | **Yes — core** |
| **Passive/offline income + index/collection** | Throw Food (164-animal Index), Grow a Garden "grows offline" ([GameDiscoverCo](https://newsletter.gamediscover.co/p/what-grow-a-gardens-89-million-ccu)), APL offline rewards | Low; drives *play days* signal (first doc §2) | **Yes** |
| **Steal / protect → private-server sale** | Steal An Egg, Steal a Brainrot ([SawThat](https://sawthat.io/case-studies/04042026-steal-a-brainrot)) | Medium (PvP/anti-exploit, safety) | Selective |
| **Counter-programming a trend** | Fake an Egg built a hit by conning egg-stealers ([GGRecon](https://www.ggrecon.com/articles/fastest-growing-new-roblox-games-november-2026/)) | Low–medium | Opportunistic |
| **Friend-required co-op** (spreads to "someone specific") | Backseat Rally, Road to Area 51, Crazy Pilots co-op bonuses, 99 Nights | Medium (netcode/physics) | **Yes for 2nd title** |
| **Single-rule liminal horror, ≤10 players** | DONT SPLASH 9.7M visits/day at day 17 ([GGRecon](https://www.ggrecon.com/articles/fastest-growing-new-roblox-games-november-2026/)) | Low art (modular repeating space) | Possible; retention risk |
| **Physics/ragdoll chaos** | 12 of 127 new games ragdoll; Hyper Realistic Ragdoll ~100K, peak 201K ([StatRoblox](https://statroblox.com/top-100/2026)) | Low art, medium tuning | Crowded |
| **"+1" incrementals** | +1 Speed Keyboard Escape peak 5.55M (Aug 22) but −64% Nov ([StatRoblox](https://statroblox.com/top-100/2026), [PlaySurge](https://playsurge.gg/reports/roblox-november-2026)) | Very low | Spike-only |
| **Live events with dev presence ("Admin Abuse")** + Saturday drops | Brainrot +90M plays on one event ([SawThat](https://sawthat.io/case-studies/04042026-steal-a-brainrot)); Throw Food/Snipe jumps on updates | Low once tooling exists | **Yes** |
| **Pixel / voxel / flat 2D art** | APL; low per-asset cost | AI-gen friendly | **Yes** |

**Hard constraints to design around:**
- **Spikes decay fast** (§0.4) and clone waves are short: Ride A Pet peaked 1.56M on Oct 3 and lost 88% of its average by Nov; Steal a Brainrot −66% ([StatRoblox](https://statroblox.com/top-100/2026), [PlaySurge](https://playsurge.gg/reports/roblox-november-2026)). Clones of the leader land in the 10–40K average range (Shoot Arrows 13.6K avg, Fish For Sea Animals ~24K Nov avg) **[EST — from the same tables]**.
- **Roblox deprioritizes near-duplicate games** in recommendations; add a distinct spin in title/icon/loop ([Discovery docs](https://create.roblox.com/docs/discovery)).
- **Paid random rolls need odds disclosure** and policy checks ([Paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items)); egg/animal/pet rolls bought with Robux fall under this.
- Never use licensed IP; original assets only (DMCA lesson in first doc §1.1).

---

## 3. Three original concepts (ranked)

Ranking = hit potential × feasibility for a 1–3 person AI-assisted team. Build scopes are **[EST]**.

### #1 — "Skip & Summon" (working title: *Skip Stones For Sea Monsters*) — **my pick**
- **One-line hook:** *Skip a stone across the lake — every bounce multiplies your luck, and whatever rises from the splash pays you forever.*
- **Core loop:** pick stone → timing/angle/power meter → stone skips N times (each skip adds ×luck; wind, lily-pad, and ring bonuses) → final splash rolls a creature (size + mutation from the multiplier) with a slot-style "1 in X" reveal → place in your aquarium plot for $/s + offline income → buy better stones / throw-strength training → farther lakes → rarer creatures → fill the Index.
- **Viral mechanic:** (a) *Chain-skip counter + slow-mo* — "14 skips!!" is a self-contained 8-second clip; (b) server-wide "LEVIATHAN SURFACED" broadcast with a camera cut; (c) friend-gifting of rare eggs/creatures; (d) scheduled Admin-Abuse "Blood-Moon Tide" events. Rationale: Snipe's scope-capture moment spreads even to non-players ([BelugaGlobal](https://global.baijingapp.com/article/snipe-for-animals-roblox-860000-concurrent-players-three-weeks)); Throw Food's reveal is slot-style ([PlaySurge](https://playsurge.gg/breakdowns/throw-food-for-animals)).
- **Monetization:** ×2 money and ×2 training passes (anchor: 149 R$ in Snipe; 299 R$ ×2 Money in Steal An Egg **[LOW]**), auto-skip pass, offline-cap upgrade, luck potions (paid random ⇒ show odds), private servers, event pass, cosmetics (stones, trails, splash VFX).
- **Build scope [EST]:** 4–6 weeks for 1–2 devs + AI: 1 lake map with 5 distance zones, meter minigame + skip physics (fake it with deterministic arc/bounce math, not real physics), ~60 creatures (AI-generated low-poly or flat 2D billboards, 5 mutation tints), plot/income/offline system, index, shop, daily streak, codes, event scheduler. Reuse engine to reskin the interaction later.
- **Risks:** arrives late in the "For Animals" wave; clones land at 10–40K **[EST]**. Mitigation: ship an original interaction, not another throw/shoot; get into Experience Beta in ≤3 weeks; add friend-co-op "team lake" bonus to feed the co-play signal (first doc §2).

### #2 — "Haul It" (co-op tethered-cargo comedy)
- **Hook:** *You and your friends are roped together carrying something absurdly huge — don't drop the cake.*
- **Core loop:** 2–4 players at a depot pick a delivery (giant cake, sleeping hippo, grandma's sofa) → traverse physics terrain tethered by rope, balancing/carrying together → deliver for cash → upgrade rope, gloves, carts, vehicles → harder routes → rare cargo mutations.
- **Viral mechanic:** fail clips (collective topple, rope snap), "carry bonus for each friend", asymmetric roles (spotter/driver) — the "play with someone specific" dynamic seen in Backseat Rally ([GGRecon](https://www.ggrecon.com/articles/fastest-growing-new-roblox-games-november-2026/)) and co-op delivery bonuses that "encouraged players to invite their friends" in Crazy Pilots ([Games Atlas](https://gamesatlas.app/article/solo-developer-builds-crazy-pilots-to-20-million-roblox-visits-in-a-month)). Co-play is explicitly weighted by RFY; reserved-server friend-join beta fits (first doc §2).
- **Monetization:** VIP/private server, rope/cosmetic skins, revive tokens, route/cargo crates (odds disclosed), season pass.
- **Build scope [EST]:** 8–12 weeks; the hard part is networked physics feel (tether + carried object). 6–8 routes at launch.
- **Why #2:** higher originality and co-play ranking edge, lower clone saturation; but physics tuning is the main schedule risk.

### #3 — "DON'T LOOK UP" (single-rule liminal horror, ≤10 players)
- **Hook:** *Walk the endless parking structure. One rule: never look up.*
- **Core loop:** spawn in a modular, repeating liminal level → find keys/fuses to open exits across ~10 rooms while a thing on the ceiling reacts to camera pitch/noise → survive → earn coins → flashlights, skins, "revive" items.
- **Viral mechanic:** friends *baiting each other* to look up (sound cues above, chat) — strong streamer reaction format; DONT SPLASH is the template at 9.7M visits/day by day 17 ([GGRecon](https://www.ggrecon.com/articles/fastest-growing-new-roblox-games-november-2026/)).
- **Monetization:** cosmetics, revive/skip, VIP; low pull on spend.
- **Build scope [EST]:** 3–4 weeks (modular kit + one monster + camera-pitch check, validated server-side).
- **Risks:** retention (single-rule horror); a clone wave already exists (DONT SLIP ~25K, BloxLarper above); lowest monetization ceiling. Best as a cheap lottery ticket.

### Which one I'd pick — and why
**Pick #1 (Skip & Summon).** It has the highest *expected* value for a small AI-assisted team: simple systems (meter + RNG + income tick), low art cost (creatures as flat/low-poly AI assets), the proven numeric ladder that drives play-days and monetization (2026's biggest new hits are this family), and a clippable core moment. Its weakness is lateness, so treat it as a **reskinnable engine**: ship in ~5 weeks, gate on beta metrics (D1 ≥ 18–20%, avg session ≥ 15 min — targets from first doc §7 **[EST]**), and if the wave has died, swap the interaction (our engine makes that a ~1–2 week job **[EST]**). Run #2 as the differentiated follow-up once #1 funds it.

**Kill/continue gates for #1 [EST]:** if Experience-Beta D1 < 12% or avg session < 8 min after two content iterations (vs. platform median 10.3% D1 / 9.8 min per [GameAnalytics](https://gamedevreports.substack.com/p/gameanalytics-key-roblox-and-roblox)), stop and pivot the interaction.

---

### Source confidence notes
- **High:** Roblox Q3 letter / Creator Hub / DevForum spotlights (99 Nights, Fisch); PC Gamer (AI-built hits); Roblox charts snapshot.
- **Medium:** Rolimon's/StatRoblox/RivalDucks/GameData.live (third-party trackers; windows differ — StatRoblox covers only Aug 7–Dec 13, 2026; pre-Aug-2026 peaks come from Rolimon's).
- **Low/flagged:** fan wikis and guide sites, LinkedIn self-reports (Brainrot "3 days" vs "4 months"), BelugaGlobal translation, ownership inferences from tracker group pages, anything marked **[LOW]**. Some cells use the search layer's summary of a page (Grow a Garden Rolimon's stats; Fisch/Bloomberg revenue) and are marked as such. I did not find sourced team size for Steal An Egg, Throw Food, Snipe, Road to Area 51 or APL monetization beyond what's cited.
