# platform-market-research: Steam

## Sources
| Tag | Sources |
|---|---|
| [OFFICIAL] | Steamworks docs (partner.steamgames.com/doc), Steam store pages, Steam Hardware Survey, Valve announcements |
| [TRACKER] | SteamDB (tag pages, follower/player history), Gamalytic, VG Insights |
| [CLAIM] | Publisher postmortems, GDC Vault talks, developer blogs, community posts |
Gamalytic and VG Insights are estimates built on similar review-based methods as Boxleiter: they are NOT independent triangulation.

## Metrics
Reviews count and %, followers, concurrent players, estimated owners/revenue (band), wishlist counts where public, tag saturation (titles and median performance per tag), price point, release timing vs Next Fest and seasonal sales, median playtime.

Revenue:
- Boxleiter-style multiplier (reviews-to-sales) swings by year, genre and price (roughly 20-60+ [EST]). Always a range.
- Revenue = sales band x price x (1 - platform cut - refunds) shown as low/mid/high with the method, tagged [EST]. Never one number.

Competitors:
- **Comparable-titles table**: `title | release | tags | price | reviews | est. revenue band [EST] | art style | solo/team | notes`.
- **Tag saturation**: count of titles and performance spread in each candidate tag.
- **Wishlists**: benchmarks and conversion only from sourced postmortems/trackers [EST]; wishlist velocity as the pre-launch signal.
- **Next Fest and festivals**: timing rules and eligibility from live Steamworks docs; plan which edition fits.
- **Price-point analysis**: comparable prices, regional pricing, discount behaviour.
- **Negative-review mine**: competitors' negative reviews grouped into themes with counts.
- **Creator/streamer fit**: which creators cover the genre, typical audience size, contact norms (contacting anyone is a public/external action: owner approval).

## Localization
Language share among Steam users per genre (Steam publishes language stats; fetch live). Simplified Chinese usually ranks high [EST]; include Turkish. Cost/benefit per language.

## QA thresholds
- Tracker estimate stated as fact -> DOWNGRADE to [EST].
- Revenue given as a single number -> reject, ask for a band.
- Source older than 12 months -> DOWNGRADE / [STALE?].

## Compliance
Steam AI content disclosure (pre-generated and live), capsule rules (no review quotes or awards text, logo legibility), store page rules, regional requirements. Fetch live. AI disclosure data comes from `asset-intake-and-registry`.

## Money asks
Steam Direct fee (100 USD [EST], verify live; needed before Steam Playtest), paid tracker subscriptions, festival costs. Log in `~/.ai-usage/money-asks.md`.
