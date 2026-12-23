---
name: roblox-ip-and-child-safety-compliance
description: Use when checking copyright, trademark, community standards, privacy and child-safety requirements for a Roblox game or assets: anime IP, music, fonts, AI-generated art, personal data, chat/trading, and moderation.
---

# IP and child-safety compliance

## IP
- **Original characters only.** Licensed anime/game IP can lead to DMCA takedown (Anime Adventures removed Dec 2023). "Inspired by" archetypes (spiky-haired shounen hero, pirate captain) are OK; names, exact outfits, logos, catchphrases are not.
- Names: run `game-name-trademark-check`. Avoid brainrot/meme names with active IP disputes.
- Music/SFX/fonts/images need licences compatible with commercial use; keep `docs/credits.md` with source, licence, URL.
- AI-generated art: check the generator's commercial terms; avoid prompts naming artists or IP; keep records. Roblox requires you have the rights to uploaded assets.
- Free models/plugins: audit scripts (backdoors, `require(assetId)`, `loadstring`).
- Open-source libs: keep licence files (MIT/Apache) for Wally/vendor packages.

## Safety and privacy
- Players include children: no collection of personal data, no off-platform contact prompts, no external links (disallowed), no real-money trading.
- Use Roblox chat/TextChatService; filter any player-generated text with `TextService:FilterStringAsync` (`GetNonChatStringForBroadcastAsync` for broadcast).
- Trading/gifting: scam prevention (confirmation, value preview), rate limits, report button.
- Respect blocked users in social features; provide Report and Mute.
- Age-appropriate content; fill the maturity questionnaire accurately; avoid gambling-like depictions.
- Use PolicyService for region/age features: `PolicyService:GetPolicyInfoForPlayerAsync` (e.g. paid random items, social links).
- Data protection: don't store unneeded personal data; ProfileStore `AddUserId` for deletion requests.

## Monetization compliance
See `roblox-monetization-ethics-policy`.

## Takedown readiness
Keep source art/prompts, licences, and an escalation contact; respond to Roblox moderation notices within 24 h; keep a rollback of the last compliant version.

## Audit table (before launch)
| Area | Evidence |
|---|---|
| Characters/names | original; naming check file |
| Audio | licence list |
| Fonts | licence list |
| AI art | tool terms + prompts archive |
| Chat/text | filtered |
| Odds | in-game screenshots |
| Rewards | no like-gating |
