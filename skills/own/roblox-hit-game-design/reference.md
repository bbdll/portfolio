# Reference: formulas, event plans, benchmarks

Platform facts come from `~/Documents/Roblox/AnimeDefense/docs/hit-formula-research.md` (Dec 2026, with sources). Re-check Creator Hub docs before relying on a limit; they change.

## Benchmarks (GameAnalytics, 500+ Roblox games with ≥1M MAU, Aug 2025–Jul 2026)
| Metric | Median | Top 5–10% | Top 1% |
|---|---|---|---|
| D1 retention | 10.3% | — | 22.2% |
| D7 retention | 1.6% | — | 9.1% |
| D30 retention | 0.5% | — | 4.7% |
| Avg session | 9.8 min | 16.6 min (top 5%) | 21.1 min |
| Sessions/player/day | 1.56 | 3.22 (top 10%) | 8.3 |
| ARPPU | $0.70 | $2.33 (top 10%) | $55.31 |

These are large games; small games run lower. "20% D1 good, 40% excellent" folklore is survivorship-inflated. Platform payer share ≈ 3.8% of players. Roblox publishes no CTR benchmark; compare your own creatives.

**Beta exit gates (estimates):** D1 ≥18–20% (stretch 22%), D7 ≥4–5% (9%), D30 ≥1.5–2% (4.7%), session ≥15 min (20+). Older anecdotal floor: D1 ≥15% and 8–9 min first session before scaling ads.

**Ads Manager cost per play (Nov 2025):** Maximize Plays $0.0073, Drive Retention $0.0113, Reactivate $0.011, Acquire New Users $0.0187. Minimum campaign 10 ad credits.

## Retention calendar template
| Window | Hook | Example |
|---|---|---|
| Session 1 | Core verb in 30 s, first reward in 60 s, visible next goal | Guaranteed first reveal |
| Day 2 | Login day 2 reward, offline rewards waiting, unfinished goal | "Your garden grew 4 h" |
| Days 3–7 | Streak toward day 7, dailies, weekly quest progress, rotation timer | Day-7 chest |
| Weeks 2–4 | Event track, Saturday update, collection milestones, leaderboard season | Event pass free track |

## Economy formulas
- Geometric step cost: `cost(L) = round(base × g^(L−1) × tierMult)`. Round **after** multiplying by the tier multiplier, per step.
- Total from level 1 to cap C (unrounded): `base × tierMult × (g^(C−1) − 1) / (g − 1)`. Sum the rounded steps in tests; do not compare against the closed form exactly.
- Days to cap: `total / freeIncomePerDay`.
- Day model: `perDay = Σ(sessions × rewardPerSession) + quests + loginWeek/7 + offlineCap × rate`. Write it as a pure function over config and assert targets in a Lune test.
- Farming check: for each repeatable activity, `reward / (duration at max speed)` with all multipliers stacked. The best one sets the real income ceiling.
- In-session currency: first upgrade affordable within 1–2 minutes of play; a full build ≈ mid-session income; sell refund well under 100% (e.g. 60%).

## Gacha math (optional)
Rate p per pull, hard pity H (pull H guaranteed).
- No pity: expected pulls `1/p`. Hard pity only: `(1 − (1−p)^H) / p`. P(≥1 hit in n): `1 − (1−p)^n`.
- Soft pity from pull S with step s: `p(n) = p` for n < S, `min(1, p + s × (n − S + 1))` for S ≤ n < H, `1` at H. Soft pity lowers the mean; say so in docs.
- Exact mean: survival `S(0) = 1`, `S(i) = S(i−1) × (1 − p(i))`, `E = Σ_{i=0}^{H−1} S(i)`.
- Batch spending (10-pulls, player buys the whole batch containing the hit): `cost10 × Σ_{k} S(10k)` for k = 0, 1, 2, …
- Calendar days: simulate income credited daily with carry-over; do not divide mean cost by daily income.

```luau
-- Expected pulls with soft + hard pity (sum of survival probabilities).
local function expectedPulls(p: number, softStart: number, step: number, hard: number): number
	local survive, e = 1, 0
	for n = 1, hard do
		e += survive
		local q = if n == hard then 1 elseif n >= softStart then math.min(1, p + step * (n - softStart + 1)) else p
		survive *= 1 - q
	end
	return e
end
```

Luck boosts: define whether they stack, apply them to base odds only, take the added share from the lowest tier, show the adjusted odds, and never touch pity thresholds.

Tests: rates sum to 100; pity triggers at exact counts; Monte Carlo (1e6 rolls in Lune) within tolerance of the formulas; weighted pick walks weights in a fixed array order (never dictionary iteration order).

## Monetization catalog template
| Type | Examples | Rules |
|---|---|---|
| Gamepass | VIP, 3x speed, storage slots, skip animation, cosmetics | Permanent; check ownership server-side on join and after purchase |
| Dev product | Currency packs, boosts, skips, starter pack | Idempotent `ProcessReceipt`; starter once per account |
| Paid random | Crates, summons with Robux-bought currency | Odds before purchase; PolicyService gate; no gambling imagery |
| Subscription | Monthly perk bundle | Perks must not become power gates |

Currency pack ladder: larger packs give better value per Robux; enumerate whole-pack costs to reach each key target (not prorated rates).

## PolicyService sketch
```luau
local function canBuyRandomItems(player: Player): boolean
	local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	if not ok then return false end -- fail closed
	return not info.ArePaidRandomItemsRestricted
end
-- Cache per session. Gate Robux packs that feed random outcomes, paid luck items and paid rolls, server-side.
```

## Analytics event plan template
| Area | Call | Events |
|---|---|---|
| Onboarding | `LogOnboardingFunnelStepEvent(player, step, name)` | 1 Loaded, 2 FirstInput, 3 CoreVerbDone, 4 FirstReward, 5 FirstUpgrade, 6 FirstSessionGoal, 7 SecondSessionGoal |
| Shop funnel | `LogFunnelStepEvent(player, "Shop", sessionId, step, name)` | Opened → ViewedItem → Prompted → Purchased |
| Economy | `LogEconomyEvent(player, flowType, currency, amount, endingBalance, transactionType, sku)` | Every grant (Source) and spend (Sink); transactionType from `Enum.AnalyticsEconomyTransactionType` names (Gameplay, IAP, Shop, TimedReward, Onboarding, ContextualPurchase) |
| Progression | `LogProgressionStartEvent/CompleteEvent/FailEvent(player, path, level)` | Levels, stages, chapters, waves (bucketed) |
| Custom | `LogCustomEvent(player, name, value, fields)` | Feature opened, setting changed, event joined |

Rules: server-side only; onboarding steps sequential and once per player; custom fields via `Enum.AnalyticsCustomFieldKeys.CustomField01..03` with fixed value lists.

## Social APIs
- Invites: `SocialService:CanSendGameInviteAsync(player)` then `PromptGameInvite(player, options)`.
- Referral: `player:GetJoinData().ReferredByPlayerId` on the server; reward both sides once (flag in both profiles; cross-server via ProfileStore messages).
- Group perk: `player:IsInGroup(groupId)` in pcall; prompt with `GroupService:PromptJoinAsync(groupId)`.
- Notifications: `ExperienceNotificationService:CanPromptOptInAsync()` then `PromptOptIn()`, after a win only. Max one per user per experience per day.
- Favorites: `AvatarEditorService:PromptSetFavorite` may be offered; never rewarded.

## Thumbnail checklist
- 2–5 active 16:9 thumbnails, 1920×1080, ≤3 MB; icon 512×512.
- Each shows a different promise (core verb, clip moment, collection, co-op).
- Readable on a phone at card size; no key element near the bottom edge.
- No gambling imagery, misleading UI or giveaway text. Retest with each major update.
