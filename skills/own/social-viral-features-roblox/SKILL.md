---
name: social-viral-features-roblox
description: Use when adding social, viral or shareable features to a Roblox game: friend visits, gifting, voting, server announcements, co-op bonuses, invites, private servers, leaderboards, clip-worthy moments, reserved-server friend joins.
---

# Social and viral features

Algorithm rewards intentional co-play days [OFFICIAL]; hits grow through clips and friends [TRACKER].

## Feature menu (pick 3 per release, cheap first)
| Feature | Why | Cost |
|---|---|---|
| Server-wide announcement on rare roll (name + creature + rarity color) | Status, clips, FOMO-free flex | Low |
| Visit friend's/any player's base or aquarium + like/vote | Social proof; D2-7 return reason | Med |
| Gifting (creatures/potions) | Spreads game to new users | Med |
| Co-op bonus (+x% luck per friend in server) | Intentional co-play | Low |
| Invite reward (friend plays 10 min -> both get a gem pack) | Referral loop | Med |
| Leaderboards (weekly reset, per-server and global) | Status | Low |
| Private servers | Whale sink + safe play | Low |
| Reserved-server friend-join beta | Friend lobbies | Med |
| Emote/photo spot | Screenshot content | Low |

## Clip-moment design
- The best 5 seconds must be readable with sound off: slow-mo on top rolls, big text, rarity beams, camera shake slider, unique SFX.
- Add a **photo mode / record-friendly UI hide** button.
- Name the moment ("Mythic!") so creators can title videos.
- Provide **creator codes** (Roblox "Creator Rewards" and in-game codes) for YouTubers and TikTokers.

## Rules
- All social data (visits, likes, gifts) server-validated, rate-limited, and stored with limits (no unbounded lists).
- Moderation: use TextService:FilterStringAsync for any player text (names of aquariums, comments); never show raw strings.
- No reward for likes/favorites; invite rewards must not require off-platform sharing.
- Respect block lists (client: `StarterGui:GetCore('GetBlockedUserIds')`) and offer Report/Block on visited content.

## Metrics
Co-play sessions/day, invites accepted, visits per player, gifts per DAU, announcement views, share of players with >= 1 friend in server.
