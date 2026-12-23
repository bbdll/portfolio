# Skip and Summon · focused GDD review

**Changes requested.** The paid-luck shop and creature gifting have release blockers. The base rarity distribution works. Progression dates still need a funded purchase schedule. All line references point to the requested sections of `docs/GDD.md`. Findings describe the design contract, without assuming an implementation.

## P0 · Block the affected feature

1. **Paid luck reaches restricted players (§§5.1–5.6, 10.3–10.4, 14.2–14.4 · GDD.md:883).** The buyer gate covers checkout, but Server Luck affects everyone, including late joiners. Paid and earned potions share a counter and an active timer. A returning player whose policy changed can retain paid luck. Even the 79 R$ restricted starter pack awards coins that buy permanent luck gear.

    Check eligibility per recipient when calculating each throw, retain the free Golden Tide when paid Server Luck is ineligible, and separate earned from paid inventory and active boosts. Remove spendable coins from the restricted pack or keep paid funds from financing odds-changing gear. Test mixed-policy servers, join-in-progress and policy lookup failure. [Roblox paid random item guidelines](https://create.roblox.com/docs/production/monetization/paid-random-items)

2. **The shop cannot disclose the outcome it sells (§§2.6–2.7, 3.2–3.5, 5.6, 10.3–10.4 · GDD.md:882).** Last-throw tier odds and separate variant rates omit individual creature weights, distinct mutation pairs and combined outcomes. Switching lakes or rotating Surging makes the old quote stale. Buying ×2 at the lake cap can yield zero improvement.

    Give every paid modifier and bundle a labeled Details view before payment. Use the roll calculator to show final-outcome percentages at a stated throw quality, with current lake, rotation, weather, boost queue and both caps. Distinguish a conditional preview from a promise about the next skill-based throw. Refresh active odds and verify the underlying distribution sums to 100%. [Roblox odds disclosure requirements](https://create.roblox.com/docs/production/monetization/paid-random-items#item-odds-disclosures)

3. **Gift ownership can duplicate or disappear across saves (§§14.2–14.5 · GDD.md:1310).** Two active profiles and a pair lock make the in-memory move indivisible. Their saves still finish independently. A crash between saves can leave two copies or none. Each account also starts its own UID sequence, so inserting the sender's UID can overwrite a recipient catch.

    For the two-week MVP, defer gifting unless a durable transfer ID supports retries. Reserve the outgoing catch, record recipient delivery once under a fresh local UID, then finalize the sender. Recheck both users' policy, capacity, ownership and limits at acceptance. Test a restart after each save and a recipient who already owns the same UID.

## P1 · Fix before release

4. **The server verifies a plausible interval, not the player's tap (§§2.5, 5.8–5.9, 14.3, 14.5 · GDD.md:1305).** The client knows the meter and reports both past tap times together. Server-side reward RNG protects the draw, but the timing contract cannot establish input quality. The examples use different gear and establish no 3.5× bound.

    Accept separate live tap intents against a server clock and an explicit latency allowance. Enforce the next reward time at throw acceptance, including the 0.3 s token prefetch. Budget for sustained perfect automated play even with live taps. Compare catches, sale proceeds and shards per hour against the stated eight-second free cycle.

5. **Gifting can bypass lake progression (§§3.1, 5.5, 5.10, 14.3–14.5 · GDD.md:1276).** One base Glacier Common pays 144/s, versus the minute-one target of 8/s. Daily transfer counts and leaderboard exclusions still allow one high-value gift to fund a fresh account. The creature record also lacks the catch lake for a lake-agnostic event species, so its income cannot be reconstructed reliably after travel or gifting.

    Persist the origin lake, enforce the recipient's lake gate at acceptance, and make onboarding-guaranteed catches ineligible for transfer. Test a fresh recipient, a rotating event creature and multiple donors.

6. **Offline income can count the same interval twice (§§4.2–4.3, 14.4, 14.7 · GDD.md:1327).** A backward server-clock jump yields zero once, but saving the earlier timestamp reopens the interval when the clock recovers. A crash can also leave saved coins newer than the last income checkpoint. Updating a field every minute gives no 60-second durable-save guarantee.

    Store a nondecreasing paid-through timestamp with the corresponding balance and logout rate/entitlements. Under the active profile lock, credit each interval once and move Pending to Coins in one mutation for both claim paths. Test backward time, a crash/rejoin, simultaneous claims and a pass acquired while away.

7. **A receipt can outlive the 300-ID ring (§§14.4, 14.6 · GDD.md:1292).** Roblox can retry a receipt even after the game returned PurchaseGranted. If 300 newer purchases have evicted its marker, the same Coin Splash can grant again. Also, marking a Server Luck receipt saved does not prove the timed server benefit survived a crash.

    Keep durable processed IDs with a recoverable, uniquely keyed grant, rolling older IDs into durable storage before eviction. For Server Luck, save the entitlement to activation and its consumption state. Test delayed redelivery after the ring wraps and a crash between purchase save and activation. [Roblox receipt callback behavior](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService#ProcessReceipt)

8. **The mutation math underprices catches and leaves an event roll undefined (§§2.4, 3.4–3.5 · GDD.md:282).** At chain 10 the formula gives 26%, reaching 35% at chain 25. With the stated distinct reroll, the mean multiplier given two mutations is 5.975682. The base per-catch mean is therefore 0.8 + 0.2 × (0.9 × 2.385 + 0.1 × 5.975682) = **1.348814**, versus 1.277 in the GDD. A Blood-only replacement pool also lacks a distinct second result.

    Specify how the 5% event chance shares the two slots, use a bounded draw from remaining eligible types, and feed the same distribution into odds, income and scoring. Define the card's event precisely. An exact non-Shiny Huge Mythic with only Golden has base odds of about 1 in 12.41M (0.0009 × 0.2 × 0.25 × 0.9 × 0.995 × 0.002), assuming independent variant draws.

9. **The target income is an ending rate, not a purchase budget (§§5.2–5.9 · GDD.md:495).** At minute 30, slots 7–14 cost 228,233 and filters 1–8 cost 115,951. With Mistwood, Moonskipper and Sling the subtotal is **985,684 coins**, before earlier stones. Buying that state by minute 30 takes about 548 coins/s averaged over the first session from zero, including all sources. At a flat Day 1 ending rate of 20K/s, two further days of 37.5 active minutes and two full three-hour claims per day produce 349.2M, short of Glacier's 750M. Growth can close the gap.

    Specify the greedy buyer's ordering, starting funds, quest payouts and all four missing Night Light prices. Simulate changing tank rates, six-species gates and actual balances across seeds. Report median unlock times and the share reaching each window.

10. **The farming test leaves sale throughput unspecified (§§5.7–5.10, 10.2 · GDD.md:527).** At one throw per eight seconds, selling each catch yields 450 × 30 seconds of its individual income per hour. A later-lake catch or a double mutation raises that amount even when the tank is full. A 3% source share and the 6× paid/free ceiling need a stated denominator and measured throughput.

    Specify that sales use the creature's own rate and which multipliers apply. Include free manual, free perfect automation, paid Auto/Turbo, full-bucket sale and matched-gear tank income in the same hourly and daily calculation.

11. **A full bucket has no recoverable catch disposition (§§2.7, 14.2–14.5 · GDD.md:1308).** The server can hold a catch for 60 seconds. The profile has no pending record, the result has no pending status and the wire has no explicit Keep resolution. Another throw or a disconnect can lose a catch already counted in the index.

    The simplest MVP rule is to require room before issuing a token when auto-sell is off, then commit the catch to inventory before reveal. Otherwise define a single durable pending UID, expiry disposition and idempotent resolution. Test a full bucket, last-slot contention and reconnect during reveal.

12. **Several MVP actions lack an end-to-end contract (§§5.1, 10.2, 14.2–14.3 · GDD.md:1256).** Shards have a shop but no purchase intent with a server-priced offer. Auto Skip has no specified toggle or server scheduling contract. LeaderboardService has a top-list API but no defined response carrying rows to the screen.

    Add a validated event-offer purchase, an entitlement-checked Auto Skip setting with server cadence, and cached leaderboard page delivery via Snapshot or a bounded request/response. Defer any corresponding UI whose server path misses the two-week cut.

13. **The renderer cannot reconstruct the server's landing point (§§2.3, 14.2–14.3 · GDD.md:1235).** ThrowResult carries bounce times, Perfect flags and a zone. Two throws in Far can have different endpoints because velocity has server-only jitter. The owner's client gets no authoritative distance, while spectators already get a reach percentage.

    Include quantized landing distance for the owner, plus quantized per-bounce distance if the splashes must match. Keep reward RNG private and measure the encoded 60-bounce result against 400 bytes.

## P2 · Correct the specification and fixtures

14. **The bounce examples mix raw and credited distance (§§2.3–2.5, 5.2 · GDD.md:144).** With jitter off, A travels 58.623/150 = 39.082%, between the literal “0–39%” and “40–69%” ranges. B crosses the Shore threshold on bounce 12 at 144.652 studs, so the loop credits 150. At the examples' Perfect power of 0.88, Pebble/Hand and Slate/Hand give 7 and 8 bounces.

    Define half-open zone thresholds at 0.40, 0.70 and 0.95, distinguish raw from credited distance and state the power used for the gear table. C reproduces at 26 bounces, 519.303 studs and 916.823 boosted luck.

15. **Rounded examples cannot serve as four-decimal fixtures (§§2.6, 3.2, 5.9, 10.4 · GDD.md:519).** At L=1,000 Mythic is 1.07624%, which rounds to 1.0762% at four decimals. At L=40 Secret is 1 in 1,523.461, conventionally displayed as 1 in 1,523.

    Generate displays from unrounded reference weights, compare normalized probabilities separately, and check each displayed cell at its declared precision.

16. **Weekly records and write budgets need independent checks (§§14.4, 14.8–14.9 · GDD.md:1341).** The profile tracks all-time BestChain and RarestLog but only Shells has a week ID. An “on improvement” handler comparing against lifetime best can miss a player's new weekly best. Rarest writes also have no five-minute throttle although the budget assumes one.

    Track weekly bests by week ID, coalesce dirty scores and flush against ordered-write and sorted-list budgets with retry. At eight players the default server budgets are 70 ordered writes and 21 sorted lists/minute. The quoted experience limit alone cannot establish server headroom. [Roblox DataStore limits](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits)

## Checks that passed

- Python reproduced a 100% base rarity sum, 100% ordinary mutation shares and normalized rarity totals at L=1, 5, 20, 40, 50, 100, 500, 1,000 and 5,000. Mythic/Secret reach 1.25241%/0.13916% at the MVP maximum. Their infinite-luck limits are 1.8%/0.2%. The chain factors, example A luck, B's capped luck and the three Coin Splash minutes-per-Robux ratios also reproduce.
- The reviewed reward paths tie Shells to aquarium votes and the group perk to membership. None ties a reward to a Roblox experience like or favorite. Preserve that distinction in quests and code-redemption conditions.
