---
name: gacha-economy-math
description: Use when designing or auditing a roll/summon/gacha system, pity, drop rates, mutation odds, expected value, currency faucets and sinks, or writing a simulation to balance an economy. Includes formulas, a Luau/TS simulation pattern, and Roblox odds-disclosure requirements.
---

# Gacha and economy math

## Odds model
- Rarity table sums to 100%. Example: Common 62, Rare 27, Epic 9.95, Legendary 1.0, Mythic 0.05 (design numbers, tune with sim).
- **Expected pulls to first hit** at rate p: 1/p. With hard pity N: E = sum over k<N of survival + N*P(no hit by N). Always simulate rather than hand-derive when soft pity exists.
- **Soft pity**: rate rises linearly after pull S: p(k) = p0 + (k-S)*step, reaching 1 at N.
- **Pity carries between banners** unless shown otherwise; expose counter in UI ("37/150 to Mythic").
- Dupes: convert to shards (e.g. 10 shards per dupe) so every pull has value; shard shop gives deterministic path.
- Luck multipliers (potions, bounces): multiply rare weights then renormalize; luck must **never alter pity counters** or guaranteed tiers.

## Reference numbers from top games (tagged secondary)
Hard pity 150-400 pulls; 50-100 gems/pull; Mythic 0.5-2%. Free players should reach pity in about 1-2 weeks of casual play. Fair feel: visible pity, free 2x speed, generous logins.

## Faucet/sink table (maintain for every currency)
| Currency | Faucets (per hour of play) | Sinks | Target ratio faucet:sink |
|---|---|---|---|
| Coins (soft) | | upgrades, stones | 1.05 : 1 early, 1.0 : 1 late |
| Gems (premium) | | rolls | free path to pity <= 14 days |

## Upgrade cost curve
cost(L) = base * growth^(L-1) * rarityMult. Typical growth 1.08-1.15. Income per level should raise time-to-afford by < 15%/level early.

## Simulation (always do this)
~~~ts
function simulate(pulls: number, table: [string, number][], pityAt: number, trials = 100000) {
  const hits: number[] = [];
  for (let t = 0; t < trials; t++) {
    let n = 0;
    for (;;) {
      n++;
      const hit = n >= pityAt || Math.random() < table[table.length - 1][1] / 100;
      if (hit) { hits.push(n); break; }
    }
  }
  hits.sort((a, b) => a - b);
  return { mean: hits.reduce((a, b) => a + b, 0) / trials, p50: hits[trials / 2 | 0], p99: hits[trials * 0.99 | 0] };
}
~~~
Report mean, median, p90, p99, and % of players who hit pity. Check days-to-first-top-rarity for a free player.

## Roblox disclosure (paid random items)
Items bought with Robux that give random outcomes must show real odds in-game before purchase [OFFICIAL, Creator Hub "paid random items"]. Show the same table the server uses (single source of truth module). Odds modified by luck must show effective odds. Some regions restrict paid random items; check PolicyService (`ArePaidRandomItemsRestricted`) and hide Robux-paid rolls there while keeping gem-paid free rolls.

## Disclosure details (vault, 2026-12-16)
- Disclose final outcomes, not only tiers: flatten tier weight x item weight within tier x variant weight into one per-outcome list; the server picks from that same list.
- A free roll becomes paid-modified while any paid luck boost is active, including a server-wide boost bought by another player: every odds display updates live (e.g. server publishes effective luck as an attribute).
- Modifier products state effect numerically (multiplier, duration, scope, before/after odds for the tier players care about, after caps).
- Pity changes the next-roll odds: show current next-roll odds and the rule ("guaranteed X at N; you are at k"); optionally the effective long-run rate  p / (1 - (1 - p)^K).
- Pace on median (0.69/p) and p90 (2.3/p) attempts; only pity/tokens change the tail shape.
- Simplest safe posture: disclose odds on every random system, paid or not.
- Sources: Roblox Dev Vault (~/Documents/Roblox-dev-Academy: Roblox dev Academy + Millionaires Club + AI Maxing archives) and LihFolk Vault V2 (~/ai-skills/v2-vault/LihFolk Vault V2, CC BY 4.0, credit "LihFolk Vault V2"), read 2026-12-16. Rules paraphrased.

## Server-side rule
All rolls server-side with a seeded Random.new() per player; log every roll via LogEconomyEvent; never trust client rarity.
