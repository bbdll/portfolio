---
name: roblox-monetization-ethics-policy
description: Use when designing Robux monetization (gamepasses, developer products, battle passes, private servers), pricing, offers and popups, or checking Roblox policy and age-appropriate fairness; covers paid random items, rewarded likes, ads, child safety and 'fair, not predatory' rules.
---

# Monetization ethics and Roblox policy

Principle: **Robux buys time, convenience, luck with disclosed odds, and cosmetics - not exclusive power.**

## Product ladder (Robux; tune per genre)
| Tier | Price | Examples |
|---|---|---|
| Impulse | 25-99 | luck potion (pity-neutral), small pack, +unit slots |
| Core | 149-299 | 2x/3x speed or coins, VIP, auto-collect, extra inventory |
| Big | 499-799 | battle pass, starter bundle, shiny/cosmetic pack |
| Whale | 1299-4999 | gem megapacks, decor bundles (never required) |
Pay-to-win shops at the top of Grow a Garden, Fisch and Steal a Brainrot drew backlash [TRACKER/press]; keep power purchasable with free currency.

## Fair rules
1. Free path to everything powerful (gems earnable, pity visible).
2. No permanent luck pass that bypasses pity; luck potions are temporary and disclosed.
3. No FOMO power: limited items are cosmetic or re-offered.
4. No dark patterns: no fake timers, hidden prices, pre-ticked purchases, guilt popups. One popup max on join, never inside the first session minute.
5. Show prices and amounts clearly; confirm large buys with a second tap.
6. Private servers are a good Robux sink without hurting fairness.
7. Gift versions of passes (social spend) are allowed and spread the game.

## Roblox policy checklist
- **Paid random items**: odds shown in-game before purchase (see `gacha-economy-math`); check PolicyService region restriction.
- **Rewards for likes/favorites/follows are not allowed**; use codes not gated on engagement.
- **Developer exchange / off-platform payments**: no external payment links.
- **Ads/Sponsored Pages**: ads don't count toward RFY ranking; no misleading thumbnails.
- **Age/maturity questionnaire**: complete honestly; "Gacha" and "paid random items" fields.
- **Chat/trading**: use TextChatService defaults, no off-platform links, no real-money trading.
- **Gambling-like mechanics**: no cash-out of random rewards, no Robux wagering between players.
- **Copyright**: original characters and assets; anime IP risks DMCA removal.
- **Child safety**: avoid collecting personal data; no inducement to chat externally.

## Pre-launch audit (screenshot every shop surface)
1. Every random product shows odds? 2. Every price in Robux matches the product? 3. A free player can reach each power item? 4. No popup in minute 1? 5. Product descriptions honest? 6. Refund/rollback plan for bugs (grant compensation via `ProcessReceipt` idempotently).

## ProcessReceipt safety
Idempotent grants keyed by PurchaseId stored in DataStore/profile before returning PurchaseGranted; never return NotProcessedYet after granting.
