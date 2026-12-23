# Launch plan

Internal only, 15 Dec 2026. No posts, no codes published, no Robux spent. Dates are GDD §8.6 and §13.1. Metrics are GDD §9.1. Discovery notes that change a decision are marked inline.

Universe `10787681047`. Public title stays **Skip and Summon** (`docs/growth/store-page.md`).

## Experience Beta

| When | What |
|---|---|
| Mon 28 Dec 2026 | Day 14. Definition of done, place saved to that universe. Icon I1 and thumbnails T1–T3 exported (`docs/growth/icon-thumbnail-briefs.md`) |
| Tue 29 Dec 2026 | Experience Beta opens. Record the creative baseline the same day |
| Wed 30 Dec → Fri 8 Jan | Read the gates every day. Fix the funnel. Two fix rounds, then the kill rule |
| Mon 5 Jan 2027 | First honest D7, from players who joined on 29 Dec. Anyone who joins after 2 Jan will not have a D7 before 9 Jan |
| Sat 9 Jan 2027, 15:00 UTC | Public launch **only if** the exit gates below are met and W2–W4 are already playable in the beta |

Beta is the test before Home recommendations treat the game as launched. Aim for **50–300** opted-in players before the exit call so the rates are not five friends. That headcount is an operating target, not a GDD cap.

**Slip the date rather than skip a gate.** If W2–W4 are not in the beta, or D1 and session length are short, 9 Jan moves. Ads are not the fix (see the spend section).

### Exit gates (all of them)

| Metric | Exit | Stretch | Where in Creator Analytics |
|---|---|---|---|
| Play-through | +20% vs the 29 Dec creative | Each later swap beats the current winner | **Home Recommendations**. Per-image numbers on the Thumbnails page |
| Bounce under 60 s | ≤ 15% of first plays | ≤ 10% | **Engagement** session-length buckets. Cross-check funnel steps 1→3 (Spawned, PowerLocked, FirstThrow) once §9.3 is logging |
| Bounce 61–180 s | ≤ 12% | ≤ 8% | Same Engagement buckets, plus funnel steps 4→9 (first catch through first extra slot) |
| D1 | ≥ 20% | ≥ 22% | **Retention**. Use the Home Recommendations cohort when the filter exists. While the beta is the only traffic, filter the beta dates and ignore Studio |
| D7 | ≥ 5%, and returners average ≥ 2.0 play days in days 2–7 | D7 ≥ 9% | **Retention** for D7. Play-day count from the `SessionStart` custom event (`daysSinceInstall`) once §9.3 is live. Until then, Retention D7 is the only read, and the play-day half of the gate is unknown |
| Session length | ≥ 15 min average | ≥ 20 min | **Engagement** |
| Sessions per day | ≥ 2.0 | ≥ 3.0 | **Engagement** |

**Kill or pivot.** If D1 stays under **12%** or the average session stays under **8 min** after **two** published fix rounds, stop or change the verb (GDD §9.1, same floor as the research). A fix round is one funnel change published to the beta, then 48 hours of new joins. Do not buy traffic to climb out of that hole.

Until the onboarding funnel exists, the bounce gate is the Engagement chart only. Say so in the daily note. Do not treat a missing funnel as a pass.

### Daily beta note (Yiğit reads, cursor-agent fixes P0 the same day)

One screen each: Home Recommendations (play-through), Engagement (session length and the under-60 s bucket), Retention (D1, and D7 once it exists), and the error/crash view. Write five numbers and the top bounce reason. Hotfix only a P0 (crash, data loss, purchase not granting, can't throw).

## Saturday cadence, W1–W8

Ship time is **Saturday 15:00 UTC** (07:00 PST). Announce 1–7 days ahead with an Experience Event, the group and Discord. Each Saturday also claims an in-game update gift: Lucky Bait ×3. That gift is not a code and is not tied to a like, favorite or follow.

Week rhythm around that clock: Thursday teaser, Friday patch notes (New / Changed / Fixed / Known issues), Saturday publish then a clip, Sunday bug pass. Watch errors for 2 hours after publish. The previous version stays in Version History for a rollback.

W2 through W4 have to be built and tested **before** public launch, not during W2–W4 on the live game.

| Week | Saturday | Ships | Pictures |
|---|---|---|---|
| Beta | from Tue 29 Dec 2026 | MVP. Funnel fixes until the gates pass | T1–T3 in personalization. Icon I1 |
| W1 | 9 Jan 2027 | **Public launch.** Code `SKIPSTART` (Lucky Bait ×3). A 30-minute Golden Tide | Refresh if a test winner exists; otherwise keep the beta set |
| W2 | 16 Jan | +5 creatures (Pebble and Mistwood variants, for example Glass Minnow and Owl Ray). Weekly leaderboard titles. Replay polish | No required refresh |
| W3 | 23 Jan | First Blood Moon Weekend, event shop, Blood mutation | New Blood Moon thumbnail (see the shot doc) |
| W4 | 30 Jan | Lake 4, Ember Caldera, plus Comet Core and Star Trebuchet | Yes |
| W5 | 6 Feb | Visit any aquarium by name from a snapshot. 3 tank themes | No |
| W6 | 13 Feb | Mutation index, Shell trophies, Heartfin | No |
| W7 | 20 Feb | Tide Turn rebirth, second Blood Moon | Yes |
| W8 | 27 Feb | Lake 5, Coral Lagoon, Leviathan Rising | Yes |

Launch week itself (only if 9 Jan holds):

| When | Action | Owner |
|---|---|---|
| Thu 7 Jan | Teaser on the group and Discord. Experience Event already up (create it by Fri 2 Jan, which is 7 days out) | Yiğit |
| Fri 8 Jan | Freeze. Smoke test on phone, desktop and a gamepad. Patch notes drafted | Yiğit |
| Sat 9 Jan, about 13:00 UTC | Publish to a test place, copy to production, confirm Version History has the previous build | Yiğit |
| Sat 9 Jan, 15:00 UTC | Public. Check load, save, and one purchase on Yiğit's own account. In-game gift claimable. `SKIPSTART` redeemable | Yiğit |
| +1 hour | Errors, memory, crashes, joins. Discord note that it is live | Yiğit |
| +6 hours | Funnel. Fix only a P0 | cursor-agent |
| Sun 10 Jan | First D1 read. Thank-you note. No second code unless the first one failed | Yiğit |

## Codes and the group

Redeem goes through the in-game codes box, checked on the server against `common/server/Config/Codes.luau` (server-only, not replicated). Once per account. **There is no CodesService yet** (15 Dec). Do not publish a code until redeem works in a playtest.

`SKIPSTART` is already in that config: Lucky Bait ×3. Post it on **9 Jan** in the group and Discord, and on the store description that day. Not before.

| Reward | When | How the player gets it | Never |
|---|---|---|---|
| `SKIPSTART`, Lucky Bait ×3 | 9 Jan 2027 | Type it in the game | Not a like, favorite or follow |
| Saturday update gift, Lucky Bait ×3 | Every Sat 15:00 UTC | Claim in the game, same day, including players with no Discord | Not a code, not a social task |
| Milestone code | Only after a real visit milestone | In-game redeem. Wording is "Thanks for N visits!" | The game does not read like or favorite state |
| Group perk | When the group exists and the id is configured | +5% luck and a 🌊 chat tag. Join prompt once, after the first Epic+, and it can be dismissed | Not a code. Not required to play, to catch, or to claim the Saturday gift |

Creator codes are post-MVP (GDD §13.2). They are not in W1–W8.

Likes: the game may ask once after a Legendary, with no reward. The server does not read likes or favorites (`BoostService`).

Discord, when Yiğit opens it: `#announcements`, `#patch-notes`, `#codes`, `#faq`. The code string is the same one the game accepts. Players without Discord still get the Saturday gift.

## Short clips

Bank these before public launch. Posting is a later job, not this one. No copyrighted music. No odds on screen. No "first try" unless it was. Disclose a sponsorship if one ever exists.

Shared capture:

- 9:16, 1080×1920, 8–25 seconds. First frame is the payoff, not a logo.
- In game: ClipCam on, camera shake off, flashes off. HUD chain counter may stay. Hide menus.
- Overlay: Press Start 2P, white, dark stroke, 3–5 words, inside the center safe area (keep 200 px clear of the top and bottom for platform UI).
- Record the replay or a local capture. Sound is the game's own SFX.
- End on a splash or a counter tick so it can loop.

| # | Clip | First frame | How to capture | Overlay | Length |
|---|---|---|---|---|---|
| 1 | Long chain | Counter already high, stone still in the air | Mistwood or Pebble, Replay of a real 10+ chain, slow-mo camera | `CHAIN 14` | 12–18 s |
| 2 | Mythic splash | Willowisp Serpent (id 109) coming out of the water | Same stage as thumbnail T2, then the reveal card. Crop 9:16 on the creature | `MYTHIC` | 10–15 s |
| 3 | First skip | Stone leaving the dock | New account, spawn on `DockSpawn`, throw with no menu in the way. This is the 4-second hook | `FIRST SKIP` | 8–12 s |
| 4 | Early Rare | The reveal card | Follow the real onboarding until the first Rare. Caption says it is the opening minute, not a rare pull | creature name only | 8–12 s |
| 5 | Shiny or Huge | The variant badge on the card | A real catch, or a studio spawn that is labeled studio in the filename. Never type a fake probability | `SHINY` or `HUGE` | 10–15 s |
| 6 | Golden Tide | The meter near full, then the server banner | Several clients throwing, or a test fill of the 300-point meter. Show the free Tide, not paid Server Luck | `GOLDEN TIDE` | 12–18 s |
| 7 | Near miss | Stone tipping into a plunk | A bad angle that dies on bounce 2 or 3. Keep it light | `SO CLOSE` | 8–12 s |
| 8 | Tank from the dock | A Huge body above the roof | Walk plot 4's dock. Huge is 2× and the roof is open on purpose | `MY TANK` | 12–18 s |
| 9 | Shell at a friend's tank | The Shell feedback | Two clients. Visitor stands on `VisitPoint`, gives one Shell. No "like the game" line | `FOR YOU` | 8–12 s |
| 10 | Still earning | The offline claim counting up | Rejoin after a real absence under the cap (3 hours base). The on-screen number has to match the claim | `STILL EARNING` | 8–12 s |

Kill a format later if, after 10 posted copies, fewer than 30% of viewers are still there at 3 seconds. That measurement waits until something is actually posted.

## Ads and sponsors

**Needs Yiğit's approval. Costs Robux. Do not schedule. This doc sets no budget, no start date and no creator list.**

- Sponsored experiences do not count toward Home recommendation ranking. Retention of organic players does. Some large 2025 games spent very little. A case study (Blade Ball) used a large ad budget; that is not our number.
- Do not buy during the beta.
- Do not buy to rescue a beta that is under the kill floor (D1 < 12% or session < 8 min).
- A Sponsored or Ads Manager test is allowed only after a separate yes from Yiğit, and only after a read shows D1 at least 12% and average session at least 8 min. GDD's exit bar is higher (D1 ≥ 20%, session ≥ 15 min). Spending does not replace that bar.
- GDD §9.1 names Ads Manager CTR checks of about 10–20 credits per creative. That spend is the same rule: unscheduled, Yiğit's yes required. The free substitute is thumbnail personalization.
- No rewarded-video product in the MVP, and none is added here.
- Creator outreach (private servers, codes) is post-launch planning. Do not contact anyone from this doc. Creator codes are not in the game yet.

If Yiğit later approves a test, write the amount, the day and the creative ids in this file before anyone buys.
