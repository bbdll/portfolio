# Skip and Summon · Playable release

The local place is `repo/build/r2.rbxl`. Formatting, lint, build and all 25,776 Lune assertions passed. Studio playtesting is still open.

Pets and Dock Jobs now listen to the right events. Stones land at the waterline. Empty tank spots accept decor. Shop pads open the matching tab. Quests show the right targets, the login card clears after a claim and the Index shows night odds and lore. Four new Story pages open as you play.

The pet coin cap is now 2%. Across 200 seeds, median Day 3 income reached **924,286 coins/s** against a **1,056,875** cap. The old 1,127,699 result gave everyone 12 minutes of income at dusk. The server only pays for claimed chests and lanterns. Replaying that old grant with the new cap still produces 1,094,443 coins/s.

The 55 approved model IDs and imported HUD remain intact. The 51 world models use built-in geometry. The whoosh and both lake beds stay silent until verified audio is available. See [Final-Pending-Uploads](Final-Pending-Uploads.md) for the files and the other silent cues.

Before publishing, run a new save and a return visit on phone, desktop and console. Test night, reduced motion, full tanks, two-player gifts, referrals, receipts and asset permissions. Check the full purple effects against the maturity questionnaire. Roblox assigns the rating. See [Final-Release-Checklist](Final-Release-Checklist.md) for the checks and evidence.

- Checklist: [Final-Release-Checklist](Final-Release-Checklist.md) · Pending uploads: [Final-Pending-Uploads](Final-Pending-Uploads.md)
- Local commit: f9d4d5c

# Skip and Summon

## P0/P1/P2 Fix Pass

### P0

1. **Aquarium selection.** Each catch has a selectable row with its own ID, including locked catches and those in the bucket. Pending gifts stay visible and unavailable for sale. `tests/data/FixPass.luau` follows a kept catch through reopening, locking, placement, removal, unlocking, re-placement and delivery. It also sells one catch through its confirmation row.
2. **Bulk sales.** Review shows the exact payout, marks the included catches and offers Cancel. Each confirmation sells only the reviewed IDs, up to 50 at a time. Changing the inventory or Mythic setting clears approval. `FixPass` checks an equal-price ID swap, stale locks, cancellation, 51 catches and a 150-catch bucket.

### P1

3. **Aim and travel.** Opening a menu cancels unused aim and frees the bucket slot. Closing resumes requests. `tests/sim/TokenRules.luau` checks Flat Slate, travel, the idle timer and the lock during a real throw.
4. **Phone controls.** The reveal reserves space for actions and scrolls rewards when necessary. Narrow Flat Slate cards stack their buttons. `FixPass` checks 44 px targets and separate reward and action areas at all five requested sizes.
5. **Daily goals.** A quest keeps the goal it received when dealt. `FixPass` completes a six-chain goal, travels to Mistwood, improves to seven and claims once. It checks new goals after reset.
6. **Event prices.** Sale prices and weakest-slot comparisons use the catch’s original lake. `FixPass` shows a Pebble Crimson Koi at Blinkfrost and verifies a payout of 360 coins.
7. **Controller menus.** D-pad Up opens Aquarium. Players can move down to Pets, Jobs or Invite and press A. `FixPass` checks the focus order. A separate Lune check exercised all three callbacks with stand-ins for the panels and invite prompt.
8. **Egg purchases.** Receipts mark purchased coins. Eggs spend only earned coins. Other purchases spend paid coins first. `tests/data/Products.luau` checks Starter Pack and Coin Splash. `Pets.luau` checks paid, mixed and pre-sale balances.
9. **Night rewards.** Each award saves the active slot and claimed targets together. `FixPass` reloads the profile after each eye, lantern and bell. Duplicate claims and extra targets fail until the next slot.

### P2

10. **First placement.** The server reports FirstPlace after the placement commits. `FixPass` checks the first success, a failure and a repeat. A separate Lune check counted one callback outside the mutation.
11. **Full bucket.** The notice asks players to place or sell a catch. `FixPass` fills the bucket with 50 Rare catches and verifies that nothing sold.
12. **Dock Jobs.** The marker stays at the reported impact point until the stone reaches its bounce. `tests/sim/FunPack.luau` checks the target ID, distance and simulated bounce time.
13. **Lake unlocks.** Only regular species count in the simulator. `tests/econ/Review.luau` keeps Mistwood closed with five regulars and one night species. The sixth regular opens it. The 2% pet coin cap and interaction rewards remain unchanged.

### Before publishing

Open `repo/build/r2.rbxl` in Studio. Verify phone layouts, controller focus, gifts between players, menu timing under latency and Dock Job contact during slow motion. Check saved balances and claims across servers, purchase retries and one FirstPlace event on a fresh account. No uploads or publishing took place.

- Local commit: 4a377b2
