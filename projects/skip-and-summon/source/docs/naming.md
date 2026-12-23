# Naming: "Pixel" title alternatives for a beta title and thumbnail test

Checked 15 Dec 2026, 00:20 (UTC+3). Current title: **Skip and Summon**.

## Method
For each candidate:
1. **Roblox search itself**: `apis.roblox.com/search-api/omni-search`, the search that roblox.com uses. I read up to 4 result pages per query and scanned 667 unique games across queries for names containing "pixel" plus a skip, stone, creature, summon, lake or aquarium word.
2. **RBLXSTAT** name search (`https://rblxstat.com/search?q=...`), which reports "no exact match" or "wasn't found".
3. **Web search** for the quoted title plus "roblox".
4. rostats.io and op.gg search pages could not be fetched (the fetch failed), so they are not evidence either way.

Rules: drop a candidate if any game has the exact name (ignoring case, emoji and update tags), or a confusingly similar one (same words in a different order, or the same words plus "+1", "!", and so on).

## Survivors (5)

| # | Candidate | Roblox search | RBLXSTAT | Web search | Verdict |
|---|---|---|---|---|---|
| 1 | **Pixel Stone Skipping** | no exact or similar "Pixel + Stone Skipping" game. Nearest: "+1 Stone Skipping" (no "Pixel"), "Burn Every Pixel" | "No exact match", closest "+1 Stone Skipping" | only +1 Stone Skipping pages | **clear** |
| 2 | **Pixel Skip Stones** | no exact. Nearest: "Skip Stones for Animals", "Skip Stone Legends", "Skipstorm" (none with Pixel) | "wasn't found among the games we track" | only skip-stone games | **clear** |
| 3 | **Pixel Skip and Summon** | no exact. Nearest pixel game: "Pixel Heroes: Summon & Battle" (different name and genre) | "wasn't found" | a "Skip Summon Animation" gamepass, no game by this name | **clear** (keeps the brand) |
| 4 | **Pixel Creature Skip** | no exact. Nearest: "Creature Sandbox", "Primordial Pixels 2" | "No exact match", closest "Creature Sandbox" | no game by this name | **clear** |
| 5 | **Skip a Pixel Stone** | no exact. Nearest: "Skip a Stone!" https://www.roblox.com/games/73608579792744/Skip-a-Stone | "No exact match", closest "+1 Stone Skipping" | "Skip a Stone!" appears | **clear, with a caveat**: shares the "Skip a ... Stone" frame with the existing "Skip a Stone!". Not the same name, but the weakest of the five |

Evidence links:
- Roblox search (example): https://www.roblox.com/discover/?Keyword=Pixel%20Stone%20Skipping (the API behind it: https://apis.roblox.com/search-api/omni-search?searchQuery=Pixel%20Stone%20Skipping&sessionId=x&pageType=all)
- RBLXSTAT: https://rblxstat.com/search?q=pixel%20stone%20skipping , https://rblxstat.com/search?q=Pixel%20Skip%20Stones , https://rblxstat.com/search?q=Pixel%20Skip%20and%20Summon , https://rblxstat.com/search?q=Pixel%20Creature%20Skip , https://rblxstat.com/search?q=Skip%20a%20Pixel%20Stone
- Pixel Heroes: Summon & Battle: https://www.roblox.com/games/85091686653010
- +1 Stone Skipping: https://www.roblox.com/games/111543903102439/1-Stone-Skipping

Also checked and clear, kept as spares: "Pixel Skipping Stones", "Pixel Lake Skip", "Pixel Stone Creatures", "Pixel Lake Skipping".

## Dropped
- None of the checked candidates collided exactly. "Skip a Pixel Stone" is flagged above rather than dropped.

## Notes
- Names must be re-checked on the day of the test. New stone-skip clones appear weekly (Skip Stones for Animals was created 2 Dec 2026).
- "Skip Stones to Summon Creatures" (https://www.roblox.com/games/115298634769209) exists and is close to our current title. Its store text says "Skip a stone across the water. Wherever it lands, a creature appears!" and it has creature collection, a ranch that earns every second, training and evolution. It is a direct competitor in fantasy.
- **Art-direction caveat for Pixel titles:** a title with "Pixel" promises pixel art. docs/DIRECTION.md records a decision for a *stylized low-poly 3D world* with pixel-art accents only on UI and creature cards, "because the lake/water/stone must be 3D for the skip physics read and slow-mo clips". GDD §11.1 says the same. If a Pixel title is used in the beta test, either the pixel look has to become clearly visible (pixel creature sprites in the tank and the reveal, pixel UI, pixel icons, pixel thumbnails), or the title should not say Pixel. Changing the 3D-world decision needs Yiğit's OK. See the note added to GDD §11.1.

## Night happenings and region labels (2026-12-16)
Checked with Roblox omni-search only (other platforms not checked): "Purple Eclipse", "Ash Storm", "Drowned Bells", "Eyes in the Treeline", "Lake Rift", "Night Howl". No exact Roblox experience clash. Nearby results: 99 Nights in the Forest, "Don't Ring the Bell!".
Not yet checked: pond region labels "Gloomwater" and "Hollowwater" (in-lake band labels, replacing the Mistwood/Glacier tints).


## Lake and band display names - 2026-12-17 (map pass v5)
Old names checked first (web search, 2026-12-16): Mistwood Lake RISKY (Roblox group "mistwood", AI character "Something Lives in the Mistwood Lake", D&D location); Glacier Mirror RISKY (Garmin watch face "Glacier Mirror"); Gloomwater CLASH (Roblox experience "LEP : Gloomwater", itch.io game "GloomWater"); Hollowwater RISKY (band "Hollow Water").
Candidates drafted by Codex (gpt-6.3-astra), checked by Grok with quoted web searches plus "<name> roblox game".

| Candidate | Query | Top results | Verdict |
|---|---|---|---|
| Plinkwillow | "Plinkwillow", "Plinkwillow" roblox game | no exact hit; Pink Willow boutiques; Roblox "PLINKY PLONKY" (different word) | FREE |
| Blinkfrost | "Blinkfrost", "Blinkfrost" roblox game | no exact hit; Fortnite "Blank Frost" sniper item; Roblox "Blink FPS" | FREE |
| Fryshade | "Fryshade", "Fryshade" roblox game | no exact hit; Roblox "Fry A Fish!" (different name) | FREE |
| Wickgulp | "Wickgulp", "Wickgulp" roblox game | no exact hit; Wick Discord bot, Roblox "Wick Nightclub" | FREE |
| Moonbruise | "Moonbruise" | Bandcamp track "moonbruise in avô", Medal.tv user moonbruise | RISKY (not used) |
| Buttonwell | "Buttonwell" | Buttonwell shirt brand | RISKY (not used) |
| Twinstitch | "Twinstitch" | Twin Stitch apparel brand | RISKY (not used) |
| Hushfray | "Hushfray" | no exact hit; HushRay mosquito lamp brand is one letter away | RISKY (not used) |

Applied (ids and internal keys unchanged): lake 2 "Mistwood Lake" -> "Plinkwillow Lake", lake 3 "Glacier Mirror" -> "Blinkfrost Lake", band "mist" Gloomwater -> Fryshade, band "frost" Hollowwater -> Wickgulp.
Not checked: Roblox text filter (needs Studio), app stores, trademark databases. Not legal clearance.
