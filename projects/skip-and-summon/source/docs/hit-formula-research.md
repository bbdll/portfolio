# Roblox Hit Formula — Research for an Anime Pixel Tower/Unit-Defense Game

*Prepared Dec 14, 2026 (Europe/Istanbul) for Künefe / Yiğit's team. Every number has an inline source. **[EST]** = our estimate or arithmetic; **[LOW]** = single secondary source, trackers that disagree, or press-release/SEO-grade source. Tracker data (Rolimon's, RoMonitor, RBLXSTAT, etc.) is third-party, not Roblox-official. "Latest update"-style facts change daily.*

---

## 0. TL;DR (read this if nothing else)

1. **Roblox now ranks games on long-term retention of users who found you organically on Home.** Since **Jun 15, 2026** the Recommended-for-You (RFY) algorithm looks at Day 1, Day 2–7 and Day 8–28 behaviour, and the old "qualified play-through rate" was replaced by *play-through rate* + *first-play bounce rate* ([DevForum announcement](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575), [Roblox newsroom](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)). Leaving within 60 s (or 61–180 s) counts *against* you ([Creator Hub: Discovery](https://create.roblox.com/docs/discovery)).
2. **The closest live precedent is Anime Pixel Legends** (FairsGames, launched Nov 5, 2026): pixel-art anime heroes, auto-battle + offline rewards, peaked at **1,535,041 CCU on Dec 11, 2026** ([RBLXSTAT](https://rblxstat.com/blog/anime-pixel-legends-roblox-deep-dive-2026-12-12)). Pixel-anime is proven *right now*, but it is also a magnet for clones — differentiate.
3. **Anime TD winners = gacha + trait/reroll depth + co-op + relentless live-ops.** Anime Vanguards beat Blox Fruits as Roblox's top earner within ~10 days of launch ([Beebom](https://beebom.com/anime-vanguards-surpasses-blox-fruits-top-earning-roblox-game/)) and holds a ~44-minute average playtime ([Rolimon's](https://www.rolimons.com/game/16146832113)); Anime Last Stand averages ~8 minutes ([Rolimon's](https://www.rolimons.com/game/12886143095)) and has faded. Session depth is the separator.
4. **Saturday is the update day.** Roblox itself says Home traffic peaks Saturdays ([Discovery](https://create.roblox.com/docs/discovery)); Grow a Garden ships Saturdays 7am PST ([GameDiscoverCo](https://newsletter.gamediscover.co/p/what-grow-a-gardens-89-million-ccu)); Toilet TD ships ~Saturday 6pm UTC ([PlayTime](https://playtimestats.com/updates/toilet-tower-defense)); 99 Nights' Sat Dec 12 update hit ~1.56M peak vs ~180–226K on weekdays ([RoTerminal](https://roterminal.co/g/7326934954-99-nights-in-the-forest)).
5. **Don't over-spend on launch ads.** Roblox PMs: ads don't hurt organic ranking, don't count toward RFY signals, and retention is what matters; some of 2025's biggest games spent <$100 on ads ([Creator Hub webinar transcript](https://create.roblox.com/docs/videos/how-home-recommendations-ads-actually-work)). Use **Experience Betas** to hit D1/session targets *before* going on RFY ([DevForum](https://devforum.roblox.com/t/a-new-way-to-test-before-launch-experience-betas/4144485)).
6. **Compliance traps for our genre:** paid-random (gacha) odds must be disclosed in-game, ([Creator Hub](https://create.roblox.com/docs/production/monetization/paid-random-items)); licensed anime IP gets DMCA'd (Anime Adventures, Dec 22, 2023 — [Pocket Tactics](https://www.pockettactics.com/anime-adventures/private)); don't trade like/favorite for rewards (§4.5).

---

## 1. Case studies

### 1.1 Anime TD precedents

| Game | Launch / scale (sourced) | Core loop & why it worked | Monetization | Cadence |
|---|---|---|---|---|
| **Anime Vanguards** (Kitawari) | Public release **Sep 8, 2024** ([vanguards.run](https://vanguards.run/updates/release-date/)); >215K CCU within days ([Beebom](https://beebom.com/anime-vanguards-surpasses-blox-fruits-top-earning-roblox-game/)); **all-time peak 340,167 CCU (Sep 14, 2024)**, ~2.11B visits, 96.7% rating, ~44 min avg playtime ([Rolimon's](https://www.rolimons.com/game/16146832113)) | Summon units → place → survive waves; evolve units, traits/stat chips, dungeons, roguelike "Worldlines", co-op up to 24 players ([RoWatcher](https://rowatcher.com/news/tower-defense-is-thriving-on-roblox-inside-the-genre-s-renaissance) **[LOW]**: that article has internal date inconsistencies). | Gacha summons with pity ([wiki](https://wiki.vanguards.gg/Summon)); gamepasses: VIP 299 R$, Shiny Hunter 1,299, Display All Units 599, Cosmetic Recolor 799, Extra Unit Storage 149 ([Rolimon's](https://www.rolimons.com/game/16146832113)); Event Pass added v16.0 ([vanguards.run](https://vanguards.run/updates/)) | Numbered updates ~every 2–4 weeks, any weekday (v15.0 Oct 12, v15.5 Nov 8, v16.0 Nov 22, 2026 — [log](https://vanguards.run/updates/)). Trading added Oct 2025, Trade House Nov 2026. |
| **Anime Defenders** (Small World Games) | Launched Apr 2024; **300K CCU & 300M plays in first 10 days** per the studio ([LinkedIn](https://www.linkedin.com/posts/zankhit-chawda-a834a0154_300000-concurrent-users-this-is-surreal-activity-7206309050437836801-U1v1)); ~3.44B visits, 917K favorites, 97% approval; now only ~200 CCU ([Baseplate](https://baseplate.tools/en/games/5836869368)) | Gacha TD with banners + trait rerolls + skill-tree paths per unit | 8 gamepasses + 68 dev products (wishes, trait crystals, battle-pass skips, **gift** versions of passes) ([Baseplate](https://baseplate.tools/en/games/5836869368)); pity at 50 (Legendary)/400 (Mythic) ([GataGames](https://gatagames.com/2024/06/01/anime-defenders-banners-guide/)) | Updates still land on Saturdays (latest Nov 21, 2026) but the audience has largely moved on — **peak-to-now decay ≈ 99.9%** shows what happens when new-unit content stops feeling fresh. |
| **Anime Last Stand** ([B:S] ALS Team → Boss Studio) | Launched **Feb 3, 2024**; >10M visits in <7 days, 93.5% rating ([Pocket Tactics](https://www.pockettactics.com/anime-last-stand/stats)); 140M visits in 2 months; acquired Apr 2024, press-release valuation ~$6M ("investors estimate") ([Yahoo/Accesswire](https://finance.yahoo.com/news/boss-studio-acquires-anime-last-194500961.html) **[LOW]**); peak 157,103 CCU Oct 23, 2025, ~1.08B visits ([Rolimon's](https://www.rolimons.com/game/12886143095)) | Filled the hole Anime Adventures left (see DMCA below). Classic anime-IP gacha TD. | Gacha banners, event crates | Promised weekly updates at acquisition; **avg playtime only ~7.8 min** ([Rolimon's](https://www.rolimons.com/game/12886143095)) — cautionary: shallow sessions + IP-skin loop = fast decay. |
| **Anime Adventures** | Taken down **Dec 22, 2023** after an alleged DMCA action linked to My Hero Academia assets ([Pocket Tactics](https://www.pockettactics.com/anime-adventures/private)) | — | — | **Lesson: use original or properly licensed characters.** Roblox enforces DMCA hard on anime-IP TDs. |
| **Toilet Tower Defense** | Peaked ~189–194K CCU in Dec 6–12, 2026 per trackers ([PlayTime](https://playtimestats.com/updates/toilet-tower-defense), [ChartBuff](https://chartbuff.com/game/roblox/4778845442/toilet-tower-defense)); ~5.9B visits ([RoWatcher](https://rowatcher.com/news/tower-defense-is-thriving-on-roblox-inside-the-genre-s-renaissance) **[LOW]**) | Meme-IP TD with younger skew | — | **Weekly "Episodes", usually Saturday ~6pm UTC**; seasonal events announced up to 7 days ahead, "Admin Abuse" festival announced 1 day ahead ([PlayTime](https://playtimestats.com/updates/toilet-tower-defense)) |

**Closest precedent, 2026: Anime Pixel Legends** (FairsGames). Launched **Nov 5, 2026**; ~52K avg CCU in the 24h before Dec 7 → ~426K avg 24h after Dec 8 ([KakaoGG/ObbyScout](https://www.kakao.gg/en/games/roblox/anime-pixel-legends-hit-696686-concurrent-players-what-sparked-the-roblox-bot)); **peak 1,535,041 on Dec 11**; 87.3M visits, 93% like ratio, 24-player servers ([RBLXSTAT](https://rblxstat.com/blog/anime-pixel-legends-roblox-deep-dive-2026-12-12)). Pixel heroes, **auto-battle with manual ultimates, offline rewards**, awakenings, gear rolls, pets, raids, guild bosses, endless waves ([Problox](https://problox.progameguides.com/p/this-game-took-over-roblox-this-weekend-here-s-what-makes-it-different)). Note: ~1 month of slow growth *then* a vertical spike — consistent with Roblox's "explore → expand" model ([Discovery](https://create.roblox.com/docs/discovery)). Bot-inflation suspicions exist but are unverified ([KakaoGG](https://www.kakao.gg/en/games/roblox/anime-pixel-legends-hit-696686-concurrent-players-what-sparked-the-roblox-bot)); a search summary also tied the surge to Update 3 and milestone codes **[LOW, unverified]**. Counter-example in the same weekend: *SpongeBob Defenders* ("TD 2.0") launched to <1K CCU ([Problox](https://problox.progameguides.com/p/this-game-took-over-roblox-this-weekend-here-s-what-makes-it-different)) — a licensed brand on a TD skin is not enough.

### 1.2 Breakout hits (what to steal, not copy)

| Game | Peak / scale | Why it took off | Monetization | Cadence / live-ops |
|---|---|---|---|---|
| **Grow a Garden** (Jandel / Splitting Point) | 8.9M CCU (May 2025) → **21.3M on Jun 21, 2025**, falling to 7.6M an hour later ([PocketGamer.biz](https://www.pocketgamer.biz/robloxs-grow-a-garden-hits-industry-record-213m-concurrent-users-surpassing-pubg-fortnite-and-more/)). Team got it at ~1,000 CCU, put ~12 of 19 devs on it ([GameDiscoverCo](https://newsletter.gamediscover.co/p/what-grow-a-gardens-89-million-ccu)) | "Grows Offline" (things happen while away), non-competitive, zero-tutorial simple UI, shared world where vets gift fruit to newbies ([GameDiscoverCo](https://newsletter.gamediscover.co/p/what-grow-a-gardens-89-million-ccu)) | Seed/gear shop restocking every 5 min; 79 R$ instant restock ([fandom](https://growagarden.fandom.com/wiki/Seed_Shop) **[LOW]**) | **Saturday 7am PST** weekly drop with an "update gift" for those who show up ([GameDiscoverCo](https://newsletter.gamediscover.co/p/what-grow-a-gardens-89-million-ccu)); scheduled Admin Abuse events |
| **Steal a Brainrot** | **25,868,678 CCU, Oct 11, 2025** (Guinness/[PocketGamer.biz](https://www.pocketgamer.biz/robloxs-steal-a-brainrot-becomes-first-game-to-surpass-25m-concurrent-players/)); 65.6B plays by Apr 2026; ~10K players on day 1 (May 2025) ([SawThat](https://sawthat.io/case-studies/04042026-steal-a-brainrot)) | Collect → protect → steal; emotional "stolen!" clips for TikTok/YouTube; mutations/weather borrowed from Grow a Garden; cross-promos with other hits | Private servers are the only way to safely protect collections → Robux spend → algorithm boost ([SawThat](https://sawthat.io/case-studies/04042026-steal-a-brainrot)) | "Admin Abuse" & update parties: Apr 4, 2026 event added ~90M plays vs ~18–19M normal for the same window ([SawThat](https://sawthat.io/case-studies/04042026-steal-a-brainrot)) |
| **99 Nights in the Forest** (Grandma's Favourite Games) | **14.2M peak CCU** ([PC Gamer, May 2026](https://www.pcgamer.com/games/survival-crafting/with-a-peak-player-count-of-14-2-million-99-nights-in-the-forest-has-an-audience-other-multiplayer-games-would-kill-for-to-find-these-behemoth-playerbases-you-need-to-be-on-a-platform-like-roblox/)); ~31B visits, created Mar 4, 2025 ([RivalDucks](https://rivalducks.com/apps/radar/games/7326934954-99-nights-in-the-forest)). *(That tracker only shows a 2.17M peak because it began tracking Aug 2026.)* | Active co-op (not idle), base-building downtime for socialising, kid-friendly horror, thrives on weekends with friend groups (PC Gamer) | Diamonds for permanent classes, Robux skips ([PlaySurge](https://playsurge.gg/breakdowns/99-nights-in-the-forest) **[LOW]**) | Strict weekly cadence at first; when paused for 2 weeks it stayed ~#3 by DAU — dev "pleasantly surprised" (PC Gamer). Saturday Dec 12, 2026 update → ~1.56M peak ([RoTerminal](https://roterminal.co/g/7326934954-99-nights-in-the-forest)) |
| **Dress to Impress** | **>1M CCU in fall 2024**; ~30 developers ([Crossplay](https://www.crossplay.news/p/who-makes-dress-to-impress-on-roblox)) | Themed runway + peer voting = built-in social/shareable moments; fills an "everyone dresses" gap; fashion creators/TikTok fuel; active influencer/celebrity program run via a Discord server (Crossplay) | Optional Robux; one-time ~$10 VIP, not subscriptions (Crossplay); 15 gamepasses R$129–799 + ~94–96 dev products, modelled ~$970K/mo **[EST, Baseplate]** ([Baseplate](https://baseplate.tools/en/games/5203828273)) | Seasonal/themed content, collabs; community manager comes from YouTube |

**Cross-cutting pattern:** every hit (a) has a *one-sentence loop that clips well*, (b) pairs **something to chase** with **a reason to come back at a scheduled time**, (c) has a *social reason to play together*, and (d) was iterated by a small, fast team that *kept feeding the algorithm's retention signals*. Offpath data via GameDiscoverCo: ~2,000 new Roblox experiences launch daily and only ~1 in 50,000 reach a top-10 spend rank even for a day ([GameDiscoverCo](https://newsletter.gamediscover.co/p/what-grow-a-gardens-89-million-ccu)) — luck matters; build the odds, not a guarantee.

---

## 2. How Roblox discovery ranks you (2025–2026)

**Two stages** ([Discovery](https://create.roblox.com/docs/discovery), [Q&A transcript](https://create.roblox.com/docs/videos/recommended-for-you-algorithm-q-a)):

1. **Retrieval** — *any* source can get you considered: ads, curation, search, friends, Discord/direct links, notifications. A small number of plays is enough ("threshold is extremely low"). Roblox says no game is permanently shut out of RFY ([webinar](https://create.roblox.com/docs/videos/how-home-recommendations-ads-actually-work)).
2. **Ranking** — only behaviour of users who **clicked and played from the Recommended-for-You sort** counts; ad/search/social-acquired users do **not** count toward RFY ranking.

**Signal priority (current, from Roblox docs):**

| Priority | Signal | Notes |
|---|---|---|
| Most important | **Play-through rate (PTR)** | % who play after seeing you in RFY → icon/thumbnail/title quality |
| | **First-play bounce rate** (negative) | <60 s and 61–180 s windows → FTUE clarity, load time, crashes |
| | **Play days per user** | D1, D2–7, D8–28 windows |
| | **Playtime per user** | Capped at 60 min per user/game/day |
| Important | Intentional co-play days | Joins, invites, private servers |
| | Qualified play sessions per user | Filters accidental clicks |
| | Spend days per user; Robux spent per user | Monetisation is a *distribution* factor |

Other facts that matter for us:
- All signals are **per-user averages**, so small, deeply-engaged games aren't penalised ([Discovery](https://create.roblox.com/docs/discovery)). Games strong in *both* retention and monetization "might receive broader distribution" ([Discovery FAQ](https://create.roblox.com/docs/discovery-faq)).
- Traffic is competitive/relative: a rival's update can lower your impressions even if your signals hold; Saturday seasonality is the weekly peak ([Discovery](https://create.roblox.com/docs/discovery)).
- **Quality filters:** custom thumbnail required for Home recs; giveaway-led titles, mismatched metadata and non-unique/near-duplicate games get reduced exposure ([Discovery](https://create.roblox.com/docs/discovery)). *Pixel-anime TD clones with copied titles/icons are explicitly at risk.*
- **Thumbnail personalization:** activate **2–5** distinct 16:9 thumbnails (≤3 MB, 1920×1080); Roblox allocates impressions to the best performer per user segment; testing showed **+8.5% average qualified play-through lift, up to +50%** ([Thumbnails docs](https://create.roblox.com/docs/production/publishing/thumbnails)). Roblox said it will test moving this to PTR ([DevForum](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575)). Don't put key elements at the bottom (player count overlays). Test new thumbnails with each major update, then hold until the next one.
- **Notifications:** opt-in prompt for 13+; max 1 notification per user per experience per day ([Creator Hub](https://create.roblox.com/docs/production/promotion/experience-notifications)).
- **Experience Events** (opt-in reminders on the game-details page, up to 5 event thumbnails) ([Discovery](https://create.roblox.com/docs/discovery)).
- **Friend-join into reserved servers (open beta, **starts today, Dec 14, 2026**):** friends joining a friend's reserved server count toward intentional co-play. Enrol via form ([DevForum](https://devforum.roblox.com/t/beta-let-players-join-friends-in-reserved-servers/5025081)). *This is made for co-op TD runs — enrol the match place.*

**Ads Manager** ([DevForum, Nov 2025](https://devforum.roblox.com/t/ads-manager-updates-home-search-combined-new-benchmarks-and-sunsetting-the-classic-flow/4084863); [webinar](https://create.roblox.com/docs/videos/how-home-recommendations-ads-actually-work)):
- Goals: Maximize Plays, Acquire New Users, Drive Retention (recent players, 0–30 days), Reactivate (lapsed). Home + Search combined; up to 10 custom ad thumbnails; **CTR reporting now exists** (use it to pick thumbnails). Campaign minimum 10 ad credits (≈$10 per [DevForum](https://devforum.roblox.com/t/ads-manager-updates-home-search-combined-new-benchmarks-and-sunsetting-the-classic-flow/4084863)).
- **Cost-per-play benchmarks (Nov 11, 2025):** Maximize Plays $0.0073; Drive Retention $0.0113; Reactivate $0.011; **Acquire New Users $0.0187**. **[EST]** $1,000 ≈ 53K acquired-user plays at that rate (1000 ÷ 0.0187).
- Ads give "incremental" traffic and don't hurt organic; start low, see whether ad-cohort retention is good, scale only then (webinar). Roblox also said it is experimenting with ads inside the RFY sort.

---

## 3. First-time user experience & the first 60 seconds

**Why it's critical:** bounce <60 s is a direct negative RFY signal, and PTR/bounce are the top-priority signals. Roblox's own advice: teach the core loop with arrows/highlights/contextual hints, not text walls; track each FTUE step with funnel events and A/B test with Experiments ([Onboarding techniques](https://create.roblox.com/docs/production/game-design/onboarding-techniques), [Experience Betas post](https://devforum.roblox.com/t/a-new-way-to-test-before-launch-experience-betas/4144485)). Grow a Garden's dev: Roblox has "no time for tutorials" ([GameDiscoverCo](https://newsletter.gamediscover.co/p/what-grow-a-gardens-89-million-ccu)).

**Proposed 60-second flow for our game [EST — our design recommendation, not sourced data]:**
- **0–10 s:** drop straight into a live pixel battlefield with one pre-placed unit and a glowing "place here" marker. No lobby, no cutscene, no required reading. Pre-load assets so the first frame appears fast.
- **10–30 s:** player places a unit, sees it auto-attack, kills wave 1 with satisfying hit-stop/numbers/screen shake (pixel-art juice).
- **30–45 s:** first "reveal" — a guaranteed free summon (animated, rarity glow). Gacha excitement is the hook; it must land inside the first minute.
- **45–90 s:** clear wave 3 → first reward drop + upgrade arrow pointing at the Upgrade button → "Next stage" button. End of first stage ≈ 2–3 min.
- **By minute 5:** a second unit, first trait/reroll teaser, daily-reward popup, group-join prompt, **notification opt-in prompt after a win** (never before).
- Keep auto-battle/auto-start/2x speed available early — Anime Pixel Legends' hit loop is auto-battle + offline rewards ([Problox](https://problox.progameguides.com/p/this-game-took-over-roblox-this-weekend-here-s-what-makes-it-different)).
- Mobile-first: GameAnalytics reports 44% of players use both mobile & PC and that ~11.6% are mobile-only ([GameAnalytics report summary](https://gamedevreports.substack.com/p/gameanalytics-key-roblox-and-roblox)); large touch targets, no hover-dependent UI.

---

## 4. Retention hooks

### 4.1 Daily rewards, streaks, session timers
Roblox ships an official **Engagement Rewards** package (daily login streaks + time-played rewards) ([docs](https://create.roblox.com/docs/resources/feature-packages/engagement-rewards)). Best practice per a search summary of Creator Hub/third-party guidance: escalating streak with grace/partial reset, claim prompt on join, pair with daily quests ([Craftane](https://craftane.com/rblxtutorials/how-to-improve-player-retention-roblox) **[LOW]**). Note Roblox's retention windows: D1 / D2–7 / D8–28, so design explicit hooks for **day 2, day 3–7, and weeks 2–4**.

### 4.2 Banners, gacha, pity, traits
Genre standard: rotating banners with limited units, pity systems, trait rerolls as the 2nd optimisation loop (Anime Defenders: pity 50/400 — [GataGames](https://gatagames.com/2024/06/01/anime-defenders-banners-guide/); Anime Vanguards: hourly banner rotation and 20,000-summon pity per [RoWatcher](https://rowatcher.com/news/tower-defense-is-thriving-on-roblox-inside-the-genre-s-renaissance) **[LOW]**). **Compliance:** every Robux-paid random outcome must have its final outcomes and exact percentages disclosed before purchase, updated live for luck boosts/pity, and restricted users must be blocked ([Paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items), [DevForum](https://devforum.roblox.com/t/clarifying-requirements-for-paid-random-items/4654622)). Thumbnails/icons cannot show gambling (slot machines etc.) ([Thumbnails docs](https://create.roblox.com/docs/production/publishing/thumbnails)).

### 4.3 Update cadence & day/time
- **Weekly or biweekly, Saturday**, with an announced time. Evidence: Grow a Garden (Sat 7am PST), Toilet TD (Sat ~18:00 UTC, every ~7 days), Anime Defenders' last updates (Nov 21, Sat), 99 Nights' Dec 12 Saturday spike ([sources above]). Vanguards varies its days (Sun/Mon in 2026) with ~2–4-week big patches ([log](https://vanguards.run/updates/)), so Saturday isn't mandatory — but Roblox's platform-wide Saturday peak means a Saturday drop gets the most impressions to convert.
- Pattern: **small weekly drop (units/event) + larger monthly "part" update**, announce 1–7 days ahead via Experience Events and group/Discord ([LiveOps planning](https://create.roblox.com/docs/production/game-design/liveops-planning)).
- **Admin Abuse / update-party events** (live dev-hosted events with free rewards) are a proven spike mechanic for Steal a Brainrot, Grow a Garden and Toilet TD (see §1).
- Sustainability note: 99 Nights paused updates for 2 weeks without a collapse (PC Gamer), but that is after tens of millions of visits; a new game shouldn't assume it.

### 4.4 AFK/idle & offline
Grow a Garden's "Grows Offline" and Anime Pixel Legends' offline rewards are both cited as retention aids (GameDiscoverCo, KakaoGG). Offline rewards give a *reason to return* without extending session time — pair with the 60-min/day playtime cap per user per game in RFY ([Discovery](https://create.roblox.com/docs/discovery)): optimise for **play days** more than raw minutes.

### 4.5 Codes, likes and favorites — **be careful**
- Roblox rules quoted on DevForum: *"It is okay to offer players promo codes for in-game items only so long as they are not in exchange for something (e.g., in exchange for a thumb up on your game)"* ([DevForum 2025 thread](https://devforum.roblox.com/t/providing-in-game-reward-for-a-specific-amount-of-likes/3491484)). Community consensus: asking for a like is fine; rewarding *a like* is not; **milestone-wide global rewards are common but a grey area** ([DevForum 2024 thread](https://devforum.roblox.com/t/is-rewarding-players-for-liking-favoriting-a-game-allowed/2926286), [2025 thread](https://devforum.roblox.com/t/providing-in-game-reward-for-a-specific-amount-of-likes/3491484)). Roblox's discovery guidance also warns against relying on promotional rewards to drive engagement ([Discovery](https://create.roblox.com/docs/discovery)).
- Observed practice: Anime Vanguards ran a "2MilFavs" code for 2M favorites ([CodesHub](https://getrobloxcodes.com/news-anime-vanguards-2milfavs-code-november-19) **[LOW]**).
- **Our recommendation [EST]:** run *celebration* codes at community milestones (e.g., "thanks for 100K visits/group members") **without** copy that says "like/favorite to unlock", don't gate per-player on like state, and frame likes as an unrewarded ask ("Enjoying the game?"). Group membership perks *are* acceptable and the sanctioned self-promo path ([DevForum](https://devforum.roblox.com/t/is-rewarding-players-for-liking-favoriting-a-game-allowed/2926286)).

### 4.6 Battle pass / event pass
Anime Defenders sells battle passes, skip-levels and gift versions (Baseplate); Vanguards added an Event Pass (v16.0). Standard tiers: free track + paid track, seasonal.

---

## 5. Social & virality

- **Friend referral:** Roblox's official referral system lets you reward *both* inviter and invitee via `GetJoinData().ReferredByPlayerId` with a custom reward banner on the invite modal ([docs](https://create.roblox.com/docs/production/promotion/referral-system)). Make the reward a **unit/summon ticket** on invitee's first clear.
- **Co-op as a ranking signal:** intentional co-play days (joins, invites, private servers) is explicitly weighted; enrol in friend-join-into-reserved-servers beta (§2). Vanguards supports co-op up to 24 players ([RoWatcher](https://rowatcher.com/news/tower-defense-is-thriving-on-roblox-inside-the-genre-s-renaissance) **[LOW]**); Anime Pixel Legends uses 24-player servers ([RBLXSTAT](https://rblxstat.com/blog/anime-pixel-legends-roblox-deep-dive-2026-12-12)).
- **Trading / flexing:** Vanguards added trading (Oct 31, 2025) and a Trade House (Nov 22, 2026) ([log](https://vanguards.run/updates/)); Steal a Brainrot's "steal/protect" loop and mutation tiers are inherently showable. Rarity-glow auras, shiny/"mutation" variants, a "Display All Units" gamepass (Vanguards, 599 R$) and a global rare-pull announcement feed all create clippable moments. **Caution:** trading + paid randomness can invite scams/abuse and moderation load — launch trading after launch (P1/P2).
- **YouTuber/TikTok fit:** Steal a Brainrot's emotional "stolen!" reactions; DTI's "themes" voting; KreekCraft reportedly earned >$1M around Steal a Brainrot ([Dexerto](https://www.dexerto.com/youtube/roblox-youtuber-kreekcraft-says-steal-a-brainrot-has-earned-him-over-1-million-3306950/) — headline-level; I did not open the full article). Build **a ≤15 s "pull reveal" and "secret unit" moment** that looks great vertically. SawThat: "simple loops that are easily clippable" ([SawThat](https://sawthat.io/case-studies/04042026-steal-a-brainrot)).
- **Discord/Group:** DTI runs a creator server and gets feedback from it (Crossplay). Vanguards reportedly has 1.25M Discord and 3.2M group members ([RoWatcher](https://rowatcher.com/news/tower-defense-is-thriving-on-roblox-inside-the-genre-s-renaissance) **[LOW]**). All-Star TD is said to maintain a 1.65M-member Discord (same article, **[LOW]**). Keep important rewards in-game too, so young players without Discord aren't excluded.
- **Cross-promotion:** Steal a Brainrot's collabs with Grow a Garden expanded reach (SawThat). Consider swap events with friendly mid-size games.

---

## 6. Launch strategy

1. **Test before RFY sees you.** Use **Experience Betas** (public-but-not-on-Home) to run friends/Discord/ad-driven cohorts, instrument FTUE with funnel events, and don't exit beta until D1 and session length hit your targets ([DevForum](https://devforum.roblox.com/t/a-new-way-to-test-before-launch-experience-betas/4144485)). Early betas with only a couple days of content should focus on D1; build to D7/D30 in later betas (same post).
2. **Old rule-of-thumb gate (2022 dev post-mortem, anecdotal):** ≥15% D1 and 8–9 min initial session before scaling ([DevForum Fantasy Forest](https://devforum.roblox.com/t/from-0-to-2000-players-in-4-weeks-fantasy-forest-launch-post-mortem/2044257)). That dev spent ~20K R$ on day 1 + 5K R$/day for 5 days and said ads weren't the point — the data was. Our gate is stricter (see §7) because anime TD needs depth.
3. **Soft-launch ad budget:** Roblox PM guidance — start at what you're comfortable with, check ad-cohort retention before scaling (webinar). Secondary guidance suggests ~$200–500 for a soft launch incl. micro-creators ([BLOXG](https://bloxg.com/how-much-does-roblox-marketing-cost) **[LOW, vendor]**); the cost-per-play benchmarks in §2 are the only Roblox-official numbers.
4. **Influencers:** official **Roblox Video Stars** isn't sponsorship ([Roblox Support](https://en.help.roblox.com/hc/en-us/articles/360026092011-Roblox-Video-Stars-Program)). Vendor-quoted sponsorship ranges (micro ≈$200–$1,000/video, 1M+ ≈$5K–$25K+) are **[LOW — vendor-published, indicative only]** ([BLOXG](https://bloxg.com/roblox-youtube-promotion)). Naavik-style guidance (summary, **[LOW]**): seed small, let creators cover it organically. Give creators early access, a code to share and "creator-only" unit.
5. **Launch timing [EST]:** go public from beta on a **Friday/Saturday** around the platform peak, with a code drop, a Saturday event (with the 1–7-day pre-announcement), and the first scheduled update already built so there's a "next Saturday" reason to return. Re-test thumbnails at each major update.
6. **Don't ship a "dead" game:** Roblox's retrieval stage needs only small play volume, but ranking depends on retention from RFY-acquired users, so *a launch spike with poor retention fades* (webinar: boosts "will not sustain").

---

## 7. Benchmarks (with sources and labels)

**Platform-wide, large games (GameAnalytics, 500+ Roblox games with ≥1M MAU, Aug 2025–Jul 2026; [report summary](https://gamedevreports.substack.com/p/gameanalytics-key-roblox-and-roblox)):**

| Metric | Median (p50) | Top 5–10% | Top 1% |
|---|---|---|---|
| D1 retention | **10.3%** | — | **22.2%** |
| D7 retention | **1.6%** | — | **9.1%** |
| D30 retention | **0.5%** | — | **4.7%** |
| Avg game session | 9.8 min | 16.6 min (top 5%) | 21.1 min |
| Sessions per player per day (per game) | 1.56 | 3.22 (top 10%) | 8.3 |
| ARPPU (paying users, per report) | $0.70 | $2.33 (top 10%), $4.80 (top 5%) | $55.31 |
| % of players who paid anything (platform-wide) | 3.80% | — | — |

Caveats: GameAnalytics says high D30 almost always belongs to big IPs/deep progression, and that popular "20% D1 is good, 40% excellent" benchmarks are inflated by survivorship ([same source](https://gamedevreports.substack.com/p/gameanalytics-key-roblox-and-roblox)). These are *large* games; small games' numbers would be lower. Payer conversion of 3.80% is *platform player-level*; it is not a game-level conversion benchmark. **ARPDAU is not directly published here** — Creator Hub defines it as payer conversion × ARPPU ([Monetization docs](https://create.roblox.com/docs/production/analytics/monetization)); **[EST]** 3.80% × $0.70–0.81 ≈ $0.027–$0.031 as a *rough median*. Roblox's dashboard shows your own 50th–90th percentile vs. similar games ([Benchmarks](https://create.roblox.com/docs/cloud/guides/analytics/benchmarks)).

**Winner reference points:** Anime Vanguards ~44 min avg playtime ([Rolimon's](https://www.rolimons.com/game/16146832113)); ALS ~7.8–8.6 min ([Rolimon's](https://www.rolimons.com/game/12886143095), [RoMonitor](https://romonitorstats.com/experience/12886143095/)); 99 Nights ~16 min avg visit ([RoTerminal](https://roterminal.co/g/7326934954-99-nights-in-the-forest)). Roblox platform: median player averages 22.4 min/day in games (GameAnalytics).

**CTR:** Roblox publishes no standard icon/thumbnail CTR benchmark. The only official anchor is +8.5% avg PTR lift from personalization (§2); use Ads Manager's CTR reporting to compare your own creatives.

**Our proposed launch targets [EST — derived from the above; not a promise]:**

| Metric | Gate to leave beta | Stretch (top-1% GameAnalytics bar) |
|---|---|---|
| D1 | ≥ 18–20% | ≥ 22% |
| D7 | ≥ 4–5% | ≥ 9% |
| D30 | ≥ 1.5–2% | ≥ 4.7% |
| Avg session | ≥ 15 min (≥ 20 stretch) | 21+ min |
| First-60s bounce | Track in Creator Analytics; watch the "<60 s" and "61–180 s" buckets | — |

---

## 8. Prioritized launch checklist — anime pixel TD

**P0 — must exist at public launch (blocks "leave beta")**
- [ ] **Original IP / no unlicensed anime characters** (Anime Adventures was DMCA'd; "TD 2.0" re-skins flopped). Anime *style* with original characters/archetypes, or properly licensed content.
- [ ] **60-second FTUE** per §3: no text-wall tutorial, guaranteed first summon, first wave win <30 s, funnel events on every step, device/mobile tested.
- [ ] **Core loop depth for ≥15–20 min sessions:** stages → infinite/endless → units to evolve → traits/rerolls → raid/boss. (Vanguards' ~44 min vs ALS' ~8 min.)
- [ ] **Gacha with banners + pity + in-game odds disclosure**; `PolicyService` restriction check; no gambling imagery in icons/thumbnails.
- [ ] **Custom icon + 2–5 thumbnails** (16:9, 1920×1080), original look; pixel-art style as differentiator; accurate to gameplay.
- [ ] **Daily login streak + daily quests + offline/AFK rewards** (Engagement Rewards package as a base).
- [ ] **Co-op** (2–4 players min.) with **friend-join into reserved servers beta enrolled**, and private-server option.
- [ ] **Friend referral rewards** (both sides) via Roblox's official system.
- [ ] **Group + Discord** with an in-game join prompt and group perk (not like-gated).
- [ ] **Opt-in notifications prompt** (13+, post-win) and **Experience Event** pages; scheduled first two updates (+ Saturday update slot announced).
- [ ] **Analytics instrumented:** D1/D7/D30, session length, FTUE funnel, Home Recommendation signals dashboard; **Experience Beta run** with go/no-go thresholds.
- [ ] **Core monetization:** VIP-type pass, speed/auto pass, unit-storage pass, summon currency dev products, battle/event pass — priced at Roblox-typical R$149–1,299 tiers seen in Vanguards.

**P1 — within 2–6 weeks after launch**
- [ ] **Weekly Saturday update** rhythm (units/event) + bigger monthly "part" update; 1–7-day advance announcements.
- [ ] **Limited-time banners/events** with cosmetic/status rewards; Admin-Abuse-style live event with dev presence.
- [ ] **Ads Manager:** Acquire New Users (small) + Drive Retention (recent players) with custom thumbnails; scale only when ad-cohort retention ≈ organic.
- [ ] **Creator program:** early-access codes, a Discord creator channel, a clip-friendly "secret unit" reveal.
- [ ] **Gift-able passes/bundles** (Anime Defenders sells gift versions) and social proof (global rare-pull announcements).
- [ ] **Ranked/leaderboard seasons** (Anime Defenders added them for Infinite/Tower modes, per [Destructoid](https://www.destructoid.com/anime-defenders-update-2-patch-notes-and-details/) via search summary).

**P2 — expansion / long-term**
- [ ] **Trading** (after anti-scam design; Vanguards added it at its 1-year anniversary).
- [ ] **Guilds/guild bosses** (Anime Pixel Legends model), **level editor/UGC maps** (Vanguards 11.5), **roguelike mode** (Worldlines).
- [ ] **Cross-promotion/collab events** with peer games.
- [ ] **Localization**, console later (GameAnalytics: consoles are ~0.43% console-only).
- [ ] **Anniversary event** and a clear plan for migrating or avoiding player-base splits (the "ASTD vs ASTDX" cautionary tale in the same RoWatcher article is **[LOW]**, but the logic — don't fragment your community — holds).

---

### Source confidence notes
- **High:** Roblox Creator Hub docs/webinars/DevForum/newsroom (§2, §3, §4.5 policy quotes, §6.1); Guinness/PocketGamer.biz peak CCUs; PC Gamer interview; Crossplay interview; GameAnalytics report (via a Substack summary — the underlying report is gated).
- **Medium:** third-party trackers (Rolimon's, RoMonitor, RBLXSTAT, Baseplate, PlayTime). Different trackers disagree on peaks/avg playtime (e.g., Anime Vanguards' peak 340,167 on Rolimon's vs "84K since tracking began" on a tracker that started in 2026); I used all-time figures from Rolimon's/RBLXSTAT.
- **Low/flagged:** RoWatcher's TD article (internal date inconsistencies), vendor sites (BLOXG), wiki/fandom pages, press-release valuations, "estimated earnings" sites. Anime Pixel Legends' growth has unverified bot-suspicion coverage. I did not open every cited page in full; items marked "search summary" come from the search layer's synthesis of that page.
