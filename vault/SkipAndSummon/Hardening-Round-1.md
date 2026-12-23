# Skip and Summon — Hardening Round 1

#decision #lesson

## Asset audit · `0fdf9f5`

The 33 base creatures still use uploaded v5 model IDs. All eight night species have zero model and mesh IDs, so they appear as blocks. All 14 pets use colored placeholders. The 55 local v7 FBXs still need upload. Each creature file contains both forms.

See `docs/reviews/mesh-asset-audit.md` for the ID inventory.

## Map budget · `5251da5`

The Map dropped from 14,399 parts to 11,965, a reduction of 2,434. Streaming is on (`StreamingEnabled=true`) with a 128-stud minimum radius and a 512-stud target radius. Device performance still needs testing.

![[img/map_r1_part_budget_before_after.jpg]]

## Daytime catches · `cb07fc6`

Players can catch night species during the day. The schedule follows Fisch’s 25-minute cycle with 20 minutes of daylight and 5 minutes of night. Setting `daySpeciesWeight = 0.25` cuts each night species’ daytime selection weight by 75%. Full weight returns at dusk.

The HUD chip shows `Night in mm:ss` during daylight and `Night · mm:ss` after dusk. The Index now explains daytime availability.

## Economy decision

The 200-seed test combined an unbroken ×2 Gilt Ripple streak, all pet caps and night events. The original stack opened Lake 2 in 7 minutes 29 seconds. Day 3 income reached 3,466,411.2 coins/s. Even Atlas Whale’s coin bonus alone pushed Day 3 past the limit.

Keep the ×2 streak. Reduce Gilt Ripple from 60 to 3 seconds of income before the multiplier. Lower the pet coin cap from 75% to 5% and the luck cap from 75% to 44%. Scale individual coin bonuses down so Atlas Whale grants 5%. Keep the 100% night luck cap.

With all boosts, median unlock times rose to 20 active minutes for Lake 2 and 97.5 for Lake 3. Day 3 income fell to 1,111,732.02 coins/s and Day 7 to 3,761,500.68. All four results clear the 2× limits. Day 3 sits just 767.98 coins/s below its limit.

Coin rewards buy upgrades sooner. Those upgrades raise the next reward. Check the combined bonuses after each tuning change. [[ECON-FINDINGS]] records both runs.

## Open items for Yigit

- [ ] Playtest in Studio on PC and phone. Check streaming across lake boundaries, the night countdown, daytime catches and the smaller target payout.
- [ ] Upload all 55 v7 FBXs, wire the IDs and verify both creature forms and pet models.
- [ ] Sync the tuning into the generator inputs before regenerating Pets or FunPackData. Regeneration would restore the old values.

- Economy commit: 
