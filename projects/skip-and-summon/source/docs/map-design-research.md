# Skip and Summon: map layout and visual research

Written 15 Dec 2026 (UTC+3). Yiğit approved this direction the same day. The Adopted style rule, the §5.2 palettes and the §6 and §8 map edits are now applied in `docs/GDD.md` §6 and §11, `docs/STUDIO_TODO.md`, `docs/DIRECTION.md` and `docs/art-ux-guide.md`. Sections 1–7 stay research notes.

**How this was researched.** I used public sources only: Roblox game pages and their public thumbnail and icon images, Roblox's public games API (server size), gameplay screenshots published by guide sites, guide and wiki pages, DevForum threads, Creator Store and BuiltByBit listings, and YouTube titles, descriptions and thumbnails. Nobody played these games. Labels used below:
- **[seen]**: visible in a screenshot or image I looked at.
- **[source]**: stated by a cited page.
- **[inference]**: my reading, not confirmed.

Reference images for the Steal an Egg teardown are on the box in /workspace/refs/steal-an-egg/ (listed in §2.12).

---

## Adopted style rule

Yiğit, 15 Dec 2026. This overrides the narrower "structures only" and "material logic only" wording in §1.5.

Use the Steal-a games' **surfaces** and their **general modeling style** for original work. Never copy their assets, meshes, textures, logos or exact layouts.

**Surfaces, on every face of every prop, structure and sign:**

- Plastic with stud MaterialVariants, so the stud pattern covers walls, roofs and props. `SurfaceType` studs only cover the top and bottom, so they are not the look.
- Weld and trim patterns on posts, rails, frames, fences and crates.
- Trim bands and posts that break up the big shapes.
- Neon only on thin trims, glow edges, lanterns and event lights. Never on a large surface.

**Modeling style, across all props, structures and signage, not only buildings:**

- Chunky simple block shapes.
- Oversized props.
- Many small trim details.
- Big 3D sign letters with dark outlines. Words that change at runtime (owner name, income, price, countdown) use a studded board with the same dark text stroke. Fixed words are 3D letters.

Later Blender hero models (creatures, stones, launchers) must match this style. Water stays smooth, with no studs (DIRECTION: the skip and the slow-mo clip have to read as 3D). Pixel art stays on the UI, creature cards, icons, reveal art and thumbnails.

The §5.2 palettes and lighting values, and the §6 layout, are the approved build. Part sizes and RGB for Studio are in `docs/STUDIO_TODO.md`.

---

## 1. The Steal-a look: what it is

**Short answer: it's the "stud style", also called the "modern stud style" or "studded" look.** It is the classic Roblox plastic-brick look with the stud pattern on nearly every surface, rebuilt in bright, high-key colors with chunky shapes and lots of small trim detail. A public build-skill page describes it as "bright plastic bricks whose faces visibly wear stud patterns, chunky silhouettes carrying lots of small detail … a modern, playful aesthetic that quotes old Roblox without being stuck in 2008" [source: RoClicks "Studify", https://roclicks.gg/skills/studify]. Marketplace listings for copies of these maps call the style "Low poly" and mention "Studded terrain" [source: BuiltByBit "Steal an Egg Map", https://builtbybit.com/resources/steal-an-egg-map.127592/].

### 1.1 What the reference games actually show

| Element | Steal an Egg | Steal a Brainrot | Grow a Garden | Evidence |
|---|---|---|---|---|
| Ground | Bright lime-green studded floor across the hub. The stud grid is clearly visible [seen] | Bright green studded grass between the bases [seen] | Grass plots and lawn [seen in thumbnails] | sae_hub_trails_shop…png, the crop in §2.6, Steal_a_Brainrot thumbnails |
| Walls / borders | Tall tan/ochre canyon walls with a visible stud pattern, capped by a thin bright-green strip along the top edge. Deep biomes switch to dark-blue studded walls [seen] | Base walls in red with a dense stud pattern. Side walls of other bases are grey-blue and also studded [seen] | Brown fenced garden beds [seen] | sae_corridor_tall_studded_canyon_walls…png, Steal_a_Brainrot_5 crop |
| Floors inside bases | Treadmill conveyor strip and pen pads. Pens are stacks of bright "?" blocks [seen] | Brown/terracotta studded base floor [seen] | Brown studded plots | [seen] |
| Trims | Green cap strip on the walls, pink/red boundary line painted on the grass [seen] | Cream/tan trim around the base openings, red trim [seen] | — | [seen] |
| Accents | Neon-looking yellow glow pad at the Trails Shop, glowing treadmill edges, glowing "?" blocks, blue and purple mutation glow [seen] | Saturated character glow | Glowing mutated crops | [seen] |
| Signage | Big 3D block letters floating over stalls ("TRAILS SHOP" in yellow), green "FREE!" text, floating "$ per" income tags in green over pets [seen] | Base name sign over each base ("SpyderSammy's Base") [seen] | "GROWS OFFLINE" captions in thumbnails | [seen] |

### 1.2 Which Roblox settings make it

- **Material: Plastic, not SmoothPlastic.** The stud pattern only shows on Plastic. A DevForum builder sums up the cartoony look as "smooth plastic, vibrant colors and a good lighting", and says low-poly builds mostly use SmoothPlastic with Neon for glow (https://devforum.roblox.com/t/what-material-and-colors-should-i-use-to-create-low-poly-models/905822). The stud style is the opposite choice on material: Plastic plus studs.
- **Two ways to put studs on a surface:**
  1. **SurfaceType studs.** The classic route: TopSurface = Studs, BottomSurface = Inlet (DevForum, https://devforum.roblox.com/t/how-do-i-put-studs-on-a-part/1817635). This only textures the top and bottom faces.
  2. **MaterialVariants on Plastic.** These texture *all* faces, walls included. A DevForum thread (June 2025) compares the two looks. One game's studs looked "softer" at low graphics quality, and a reply traced that to a MaterialVariant stud texture, naming the Creator Store pack "HD Stud Materials (+Weld)". The solved answer gives BaseMaterial Plastic, ColorMap rbxassetid://10509831729, NormalMap rbxassetid://10509831753, MaterialPattern Regular, StudsPerTile 1 (https://devforum.roblox.com/t/studs-inconsistency-how-to-replicate-the-same-result/3774382).
- **Pattern set used by modern stud-style places.** According to the Studify page, which says it checked live production places in July 2026, there are four Plastic-based variants: Universal (big fills, ground, panels), StudsNoGrid (clean stud field for floors and roofs), Weld (X pattern for posts, rails, frames, crates, trim) and Studs (classic round studs for walls and accents). The same page says Neon is only for thin trim, glow pads and portals, never for large surfaces [source: https://roclicks.gg/skills/studify]. **[inference]** Steal an Egg's floors read as a dense grid of small square studs, which fits StudsNoGrid or Universal rather than classic round Studs. I could not inspect the place file, so the exact variant is unconfirmed.
- **Checker ground.** The same page says the checkerboard look on stud-style ground comes from a semi-transparent tiling Texture laid over the studded part, not from separately colored plates [source]. Steal an Egg's grass does look faintly checkered in the close crop [seen]. [inference]
- **Shapes.** Mostly plain Parts and wedges, built on a grid. Big shapes are broken up by trim bands, posts and frames, and small props are chunky. Studify's rules: "big shapes are broken up by small detail pieces", rectilinear shapes, and stepped roofs [source]. Grow a Garden is described by a reviewer as "all smooth plastic … with just the original studs and welds textures added" (https://woodreviewerrbx.com/2025/04/18/good-for-once-grow-a-garden/) [source].
- **Kits.** Free and paid copies exist, for example the Creator Store "Steal A Brainrot Map" by TwinPlayzDev/Tigo (Jul 2025, https://create.roblox.com/store/asset/101491434169003/Steal-A-Brainrot-Map) with the tutorial video "How To Make A Steal A Brainrot Game In ROBLOX Studio (Free Kit)" (https://www.youtube.com/watch?v=BxFZr7r2qcU), and BuiltByBit "Steal an Egg Map" listings. These are fan recreations, not the developers' files. I did not open them, so I can't confirm their materials.

### 1.3 Colors and lighting that make the feel

Sampled from Steal an Egg gameplay screenshots (All Things How, Update 13 guide). These are **rendered** pixel colors with lighting baked in, so treat them as approximate:
- Hub grass: about #4DC923 to #81D731 (lime).
- Canyon walls: warm tan/ochre, roughly #C89A55 to #D7B36A. [inference from viewing; automatic sampling was unreliable on the walls]
- Sand floor in the Lake biome: about #CCA94A to #D7B753.
- Deep-biome floor: dark blue, about #13319E.
- Wall top strip: bright green.
- Boundary line: pink/red.
- Sky: light blue with soft white clouds, about #7FBEDB to #CAD8DF.

Steal a Brainrot samples: red base walls about #E23533, base floor about #AB5848, grass about #47D95F.

Lighting: bright, even daylight with soft shadows. Colors stay saturated and nothing is heavily tinted [seen]. The exact Lighting settings (Technology, Atmosphere, post effects) of these games are **not public**, so any value is [inference]. Studify describes the default register as "high-key pastel: bright lime/spring greens for ground … sand tans … flat cyan sky/water, saturated candy accents" [source].

### 1.4 Why it feels familiar (and good)

- It reads instantly as "Roblox". Studs are the platform's own visual signature, so the look feels native and playful.
- Studs give every flat surface a scale grid. That makes distances and sizes readable on a small phone screen.
- High-key colors and simple shapes survive compression and small thumbnails.
- [inference] It is cheap to build and cheap to render, which helps the 60 FPS phone budget.

### 1.5 Applying the feel to our lakes and plots

- **Recommendation, extended by the Adopted style rule:** studs are the construction language for every prop, structure and sign, not a copy of their maps. Docks, aquarium houses, fences, stalls, board frames, plot borders and smaller props are Plastic with stud variants. Keep the water as smooth 3D water, because DIRECTION.md requires the water and stone to read as 3D for the skip physics and slow-mo clips.
- **Palette shift:** keep the studded construction but use our own colors. Pebble Pond gets meadow green and warm wood. Mistwood gets desaturated pine and blue-grey. Glacier gets white and ice blue. Don't reuse Steal an Egg's tan canyon walls.
- **Accents:** Neon only on thin trims, the zone buoy rings' glow, lanterns and event lights.
- **Don't copy** their assets, signs, logos or base designs. The Adopted style rule (above) takes the surfaces and the modeling style, and it applies both to every prop and to later hero models. It does not take their meshes, textures or layouts.

---

## 2. Steal an Egg: full map teardown (main reference)

Facts: created 25 Jul 2026, 7 players per server, about 13.2B visits (Roblox games API, read 15 Dec 2026). The #1 game by average players in December 2026 (PlaySurge December report, https://playsurge.gg/reports/roblox-december-2026). Store description: "Steal eggs from pets … Hatch eggs … Earn money from your pets … Upgrade your treadmill and base … Train on the treadmill to gain Speed … Steal eggs from other players" (https://www.roblox.com/games, universe 10563114921).

### 2.1 Overall layout

- "Your base sits at the start of a long corridor", with the treadmill and pens inside the base and a safe zone in front of it (BobuxBOT guide, https://bobuxbot.com/guides/steal-an-egg/) [source].
- "The Steal An Egg map is one straight line starting at your base" (Eggipedia, https://eggipedia.com/biomes) [source].
- "Flat Safe Zone hub feeding one long walled biome corridor that gets rarer with depth, plus portal areas" (PlaySurge breakdown, https://playsurge.gg/breakdowns/steal-an-egg) [source].
- "Red boundary lines mark where the safe base ends, and 'SAFE ZONE' is painted on the floor" (All Things How, https://allthings.how/steal-an-egg-update-13-guide-high-tier-eg/) [source]. The line is visible as a pink/red stripe on the grass [seen].
- **Dimensions:** none are published for the real map. A fan recreation lists "approximately 110 × 930 studs", 6 areas, 7 plots and 2 shops (https://builtbybit.com/resources/steal-an-egg-map.126235/). That describes the fan map only [source, fan-made].
- **Corridor walls:** very tall studded walls on both sides form a canyon. You can see the hub at the far end when looking back down the corridor [seen: sae_corridor_tall_studded_canyon_walls_looking_back_to_hub.png]. The walls keep the route readable as one line and hide the outside world. [inference]

Top-down sketch, reconstructed from the sources above [inference on exact positions]:

~~~
                 tall studded walls all around (tan; dark blue in deep biomes)
  +------------------------------------------------------------------------------+
  |  SAFE ZONE / HUB (lime studded grass)                                         |
  |                                                                              |
  |  [plot] [plot] [plot]        TRAILS SHOP        [plot] [plot] [plot] [plot]  |
  |   pen + treadmill            FREE chest          SELL · Fuse · Laboratory    |
  |   + Upgrade Pen sign         (seasonal portal)   (giant reset-countdown wall) |
  |                                                                              |
  |  ===================== pink/red boundary line ============================   |
  +-----------------------------+--------------------+---------------------------+
                                |   FOREST (speed 0) |
                                |--------------------|
                                |   LAKE (900)       |   <- sand floor
                                |--------------------|
                                |   DESERT (10K)     |
                                |--------------------|
                                |   JUNGLE (40K)     |
                                |--------------------|
                                |   SNOW (170K) ...  |   each gate: sign with
                                |        ...         |   "X recommended" speed
                                |  ENCHANTED FOREST  |
                                |  / ALIEN (later)   |
                                +--------------------+
~~~

### 2.2 Spawn and first seconds

- The base and safe zone are at the start of the corridor (Eggipedia) [source]. Whether the player spawns inside their own plot is **not confirmed**. [inference] Since the base holds the treadmill and pens, spawning at or near your own base is likely.
- Core action is seconds away: the treadmill is in the base, and the first biome (Forest) needs no speed (Eggipedia) [source].

### 2.3 Base / plot structure

- The hub has "rows of player plots (pen, treadmill, upgrade signs)", plus SELL, Fuse Machine, Dr. Scramble's Laboratory, Trails Shop and a "giant wall with reset countdown" (PlaySurge) [source].
- 7 players per server (API). A fan map lists 7 plots, which suggests one plot per player [inference].
- **Seen in screenshots:**
  - Brown/orange wooden rail fences separate plots.
  - Each base has a treadmill conveyor with glowing edges that the player runs on.
  - Stacks of colorful "?" blocks stand next to the treadmill. [inference] These are the egg/pen display or lucky blocks.
  - A wooden "Upgrade Pen" station shows "5 > Level 6" and a price in green, with a red currency icon.
  - A giant blue pixelated whale pet stands in the pen area with a floating green "+$737K" tag.
  - Player names float above bases.
  - Images: sae_base_pen_treadmill_fence_whale_pet.png, sae_upgrade_pen_station_and_giant_whale.png, sae_treadmill_conveyor_with_luck_blocks_trails_shop.png.
- **Doors and lasers:** Steal an Egg has no laser doors in the images I saw. Lockable laser doors belong to Steal a Brainrot ("laser door, Lock pad", PlaySurge Steal a Brainrot breakdown) [source]. Conveyor: in Steal a Brainrot the central "Red Carpet" conveyor carries units for sale [source]. In Steal an Egg the "treadmill conveyor" is the training belt inside the base [source].

### 2.4 Central area, shops and services

- **Trails Shop:** an open wooden stall with a striped awning, a huge yellow 3D "TRAILS SHOP" sign and a glowing yellow pad in front [seen].
- **FREE chest:** a gold treasure chest with green "FREE!" text [seen].
- A seasonal "Halloween Dimension" portal stood "beside the Trails Shop at spawn" (eggvalues.wiki, https://eggvalues.wiki/biomes) [source].
- SELL, Fuse Machine and Laboratory sit along the route out of the hub (PlaySurge) [source].
- HUD: Shop and Index buttons on the left, plus a Slow Mode toggle (All Things How) [source].

### 2.5 Biomes, gates and events

- Biomes in order, with recommended speed: Forest 0, Lake 900, Desert 10K, Jungle 40K, Snow 170K, Volcano 700K, Abyss Ocean 2.5M, Prehistoric 18M, Cosmic 700M, Cherry Blossom 2.5B, Titan Temple 7B, Angels & Demons 20B, Enchanted Forest 50B (Eggipedia). Stormlands and Alien Planet were added later (eggvalues.wiki). Each gate has a sign with its recommended speed [source].
- Gates are **visible but not physically locked**. You can walk in, but the guardian catches you on the way back if you're too slow (BobuxBOT) [source]. This is aspiration by danger, not by a locked door. [inference]
- Guardians sleep next to nests, with floating "Z" symbols [seen: sae_abyss_ocean_whale_guardian_nests.png].
- Server events: a 5-minute egg reset, Dr. Scramble's Mech, Butterfly Bloom about every 30 minutes, and a weekly "admin abuse" hour (PlaySurge, BobuxBOT) [source]. A countdown timer sits at the top center of the HUD [seen].

### 2.6 Materials, colors, lighting, props

- Studded Plastic surfaces everywhere: grass, sand, canyon walls and deep-biome floors all show the stud grid [seen]. Close crop of the grass shows small square studs in a regular grid.
- Ground colors change per biome: lime grass in the hub, sand in Lake/Desert, dark blue in the deep biomes, dark grey in a night or storm section [seen].
- Props are chunky and oversized: giant trees with rounded canopies, big cacti, dead blue trees, bone or horn shapes, blocky "?" cubes, a striped awning stall [seen]. Pets and guardians are huge compared with the player, which makes the skyline [seen].
- World signage uses chunky 3D letters with dark outlines, readable from far away [seen].
- Lighting is bright daylight with a blue sky. Some deep or event sections are dark with glowing accents [seen]. Exact settings are unknown.

### 2.7 Signage and in-world UI

- Floating income tags ("+$757K") over pets, green with a dark outline [seen].
- Biome names float above entrances ("Lake" in green) [seen].
- Speed counters at the top center ("+50M") [seen].
- Owner names above bases [seen].

### 2.8 How the map changes across updates

- New biomes are appended to the **end** of the corridor: Cherry Blossom (Update 1), Titan Temple (Update 2), Enchanted Forest (3 Oct), Alien Planet (Nov) (Eggipedia, BobuxBOT, eggvalues.wiki) [source].
- Seasonal portals appear in the hub next to the Trails Shop (eggvalues.wiki) [source].
- Store events list new zones, for example Snipe For Animals "XMAS Part 2 + New Zone!". The pattern across this genre is to extend the line rather than rebuild the hub. [inference]

### 2.9 What Steal an Egg does well (for us)

1. One readable line from home to the rarest content, with the goal always visible ahead.
2. Home base, training and income all in one spot, so there is no walking to start.
3. Visible gates with a number on them, so the next goal is concrete.
4. Huge creatures as landmarks and flex objects.
5. A consistent studded material language that makes every zone feel like one world.

### 2.10 What not to copy

- The steal/PvP layer and the very long corridor. Our loop is short throws from a dock, and our plots are social display spaces.
- The speed-stat gate. Our lakes unlock by coins plus index progress (GDD §6.1).

### 2.11 Open questions

- Exact spawn point, plot dimensions and corridor length of the real map.
- Exact MaterialVariant names and Lighting settings (not public).

### 2.12 Reference images (box: /workspace/refs/steal-an-egg/)

| File | Caption |
|---|---|
| sae_hub_trails_shop_free_chest_red_boundary.png | Hub: lime studded grass, pink boundary line, TRAILS SHOP stall with yellow pad, FREE chest, tan studded walls with green top strip (All Things How) |
| sae_base_pen_treadmill_fence_whale_pet.png | Base edge: wooden fence, giant blue whale pet, TRAILS SHOP, tan walls (All Things How) |
| sae_upgrade_pen_station_and_giant_whale.png | "Upgrade Pen 5 > Level 6" station with price, pens, giant whale (All Things How) |
| sae_treadmill_conveyor_with_luck_blocks_trails_shop.png | Treadmill conveyor with stacked "?" blocks, TRAILS SHOP, dark portal (All Things How) |
| sae_lake_biome_entrance_sandy_floor_tan_walls.png | Lake biome entrance: sandy studded floor, tan studded walls, floating "Lake" label (All Things How) |
| sae_corridor_tall_studded_canyon_walls_looking_back_to_hub.png | Looking back down the corridor: tall dark-blue and tan studded walls, hub visible far away (All Things How) |
| sae_abyss_ocean_whale_guardian_nests.png | Abyss Ocean: sleeping whale guardian with Z symbols, nest mounds (All Things How) |
| sae_golden_tree_event_glow.png | Glowing golden tree event in the hub area (All Things How) |
| sae_gamepage_1.png … sae_gamepage_4.png | Official Roblox game-page thumbnails (marketing art, not map shots) |
| sae_icon.png | Official game icon (marketing art) |
| sae_youtube_thumb_run_for_your_life.jpg, sae_youtube_thumb_first_time.jpg | YouTube thumbnails (marketing art) |

---

## 3. Per-game findings (layout)

Server sizes are from the Roblox games API, read 15 Dec 2026.

### 3.1 +1 Stone Skipping (Meow Labs): 10 players, 80.9M visits
- The spawn zone is Palm Beach. It holds a "TUTORIAL REACH LEVEL 20" banner, rebirth-gated multiplier pads with LOCKED/UNLOCKED labels, a Gifts wall and claim chests. The guide says "no documented shop stalls or NPCs stand inside the zone itself" (https://stone-skipping.wiki/zones/1-stone-skipping-palm-beach) [source].
- The river is split into named territories in throw order, 9 per world. Farther sinks pay more Wins, and "the final zone plus portal Skill unlocks the next World" (https://bloxron.com/stone-skipping/progression) [source]. Each world ends in a portal with a Skill gate (100M, 400B, 15QA, 500QI …) [source].
- The tutorial asks the player to "Walk to the throw zone, throw, then throw again" [source]. So there is a short walk, unlike our spawn-on-dock plan.
- Worlds are separate places or areas reached through portals or a Worlds menu [source: Bloxron "Worlds menu"].
- Thumbnails: bright blue water, green banks with orange studded cliff walls, "+1" popups on every bounce, a big stone [seen].

### 3.2 Skip Rocks For Eggs (Ultimate Toronto Studios): 5 players, 1.3M visits
- Store text: "Explore the Pond, Reef, Jungle, Volcano and MORE!", "display on your farm", "Earn while you're away!" (https://www.roblox.com/games/106647446401127/Skip-Rocks-For-Eggs) [source]. So it has zones plus a farm plot.
- Layout details were not found in public text. Thumbnails show a shore with dirt cliffs, a player throwing, eggs and a monster silhouette [seen].

### 3.3 Skip Stones for Animals (Tidebreaker Games): 5 players, about 9K visits
- Store text: "Catch animals and monsters from wherever it sinks", "Keep them in your pen", "Train at your pond", "Reach new areas" (https://rotility.com/games/10780350989) [source]. It uses a pen plot and a personal training pond.
- Thumbnails show tiled floors, a doorway to the water and a vertical green meter [seen]. Layout details were not found.

### 3.4 Grow a Garden: 4 players per server
- "A flat floating island. Two rows of fenced plots face each other across a wide lawn. The bee event hub is in the middle. Seed and sell stalls at one end; pet eggs, cosmetics and gear at the other." (https://playsurge.gg/breakdowns/grow-a-garden) [source].
- First minute: "spawn on an empty plot … walk past the bee event to a friend's huge garden full of glowing crops" [source]. New players see richer neighbours immediately.
- Server size is 4 (API; All Things How, https://allthings.how/grow-a-garden-player-count-server-limit-and-record-highs/) [source]. A Reddit title says players disliked a change "from 6 to 4" plots (https://www.reddit.com/r/growagarden/), not opened.

### 3.5 Steal a Brainrot: 8 players
- "central Red Carpet from a spawn tunnel … 4 bases per side facing it, each with COLLECT ZONE, laser door, Lock pad, up to 3 floors; mid hubs (Bros Machine and cash Shop on one side, Trade Plaza portal, Eclipse Wheel, Robux Shop and event machine on the other); Top Steals board." Separate Trade Plaza with boards (PlaySurge, https://playsurge.gg/breakdowns/steal-a-brainrot) [source].
- Bases face a shared central lane, so every player sees every base and the units inside. [inference]

### 3.6 Steal an Egg: 7 players
See §2.

### 3.7 Snipe For Animals (Marde Studios): 6 players, 160M visits
- "Hub plateau: row of player pens (each with dummy and two upgrade signs), Gun Shop, SELL stall, Bounty Hunter NPC, FREE chest, leaderboards, event billboard. Canyon below: long straight walled valley of color-coded biome strips" (PlaySurge, https://playsurge.gg/breakdowns/snipe-for-animals) [source].
- First minute: "spawn on the hub with HUNT YOUR FIRST ANIMAL!, a neighbor's giant animal already towering over the plots", then "run to the cliff" and fire at 00:26 [source].
- "Pens side by side; Colossal pets spill over fences and dominate the skyline". Everyone shares the cliff. Leaderboards refresh every 2 minutes [source].

### 3.8 Throw Food For Animals: 5 players
- "Hub courtyard: row of player plots (each with Food Shop stall, SELL stall, pull-up bar, fence sign) facing the checkered Throwing Ledge." Canyon biomes run from nearest to farthest (PlaySurge, https://playsurge.gg/breakdowns/throw-food-for-animals) [source].
- First throw at 00:27 after "Follow the yellow arrow to the ledge" [source].
- "floating badges show each player's live $/s"; "Giant pets spill over fences" [source].

### 3.9 Throw An Egg Into Space (extra comparison)
- Zones are "stacked vertically in one continuous ascent". The higher the egg flies, the more arena boundaries it crosses (https://throwaneggintospace.online/arenas/) [source]. Progress is shown as height, not as travel.

---

## 4. Recurring patterns

1. **Small servers, one plot per player:** 4 to 10 players (GaG 4, SRFE 5, SSFA 5, TFFA 5, SFA 6, SAE 7, SAB 8, +1SS 10). Our 8 fits.
2. **Plots in a row or ring around a shared hub, facing the shared action.** Snipe For Animals, Throw Food For Animals and Steal a Brainrot put plots in rows facing the play lane or carpet. Grow a Garden has two rows across a lawn. The shared action is visible from home.
3. **Home is next to the core action.** Our plan (spawn on own dock) beats +1 Stone Skipping, Snipe For Animals and Throw Food For Animals, where the player walks to a throw zone or cliff first.
4. **Progress is a visible line of zones going away from the player:** rivers, canyons and corridors split into color-coded strips, with named territories or speed signs. Far zones are visible long before they are reachable.
5. **Social visibility comes from size and numbers.** Giant pets spill over fences, floating $/s badges, owner name signs, and server rare-catch banners.
6. **Shops, leaderboards, free chests and event boards sit in the hub next to the plots**, so upgrades take a few steps.
7. **Upgrades are physical signs at the plot** (Upgrade Pen, fence and capacity signs, dummies), which makes the next purchase visible in the world.
8. **Updates extend the line** with new zones at the far end, or add seasonal portals in the hub.
9. **Landmarks for thumbnails:** giant creatures, glowing eggs and long action lines (stone arcs, bullet trails).

---

## 5. Visual formula

### 5.1 What the hits share

| Topic | Finding | Basis |
|---|---|---|
| Materials | Stud-style hits use Plastic with studs on all faces. Grow a Garden is "all smooth plastic" with studs and welds textures. SmoothPlastic is the generic low-poly choice | §1.2 sources; [seen] |
| MaterialVariants | Plastic-based stud variants (Universal, StudsNoGrid, Weld, Studs) in modern stud-style places | Studify [source] |
| Neon | Only thin trims, glow pads, portals, lanterns | Studify [source]; glow pads [seen] |
| Palette | High-key, saturated: lime greens, tan/ochre earth, candy accents, cyan sky | Studify [source]; samples §1.3 |
| Terrain vs parts | Stud-style maps are built from parts. Terrain water is still common for water [inference] | [inference] |
| Water | Not documented per game. Steal an Egg deep biomes use a dark-blue studded floor rather than real water [seen] | [seen] |
| Lighting | Bright daylight, soft shadows, light skies. Future lighting is costly on low and mid Android (DevForum, https://devforum.roblox.com/t/future-is-bright-on-android-is-fully-rolled-out-client-beta/3235808) | [seen]; [source] |
| Atmosphere | Roblox Atmosphere gives haze and distance fade. Higher Offset makes horizon silhouettes (Creator Hub, https://create.roblox.com/docs/environment/atmosphere) | [source] |
| Silhouette | Chunky shapes, oversized creatures, big outlined 3D sign letters | [seen] |
| Props | Medium density: stalls, fences, chests, trees, signs. Detail comes from trim, not texture | [seen]; Studify |
| Thumbnails | Huge subject (creature, egg, stone), saturated background, short bold outlined text, arrows and "YOU!" markers, big numbers | [seen] in all thumbnails |

### 5.2 Rule set for our three lakes

Global rules (all lakes):
- Structures (docks, aquarium houses, fences, stalls, board frames, bridges): **Plastic** with stud MaterialVariants. Ground: studded Plastic slabs, or Terrain recoloured with MaterialColors if terrain is used for banks. [inference] Keep one pattern per role: Universal or StudsNoGrid on floors and walls, Weld on posts, rails and fences.
- Water: smooth water (Terrain water or a water part) with **no studs**, so skips and rings read clearly (DIRECTION.md).
- Pixel art stays in the UI, cards, icons and thumbnails only (GDD §11.1). The 3D world uses no pixel textures.
- UI panels stay #241E33 with a #5C4E7A border. World signs may use the same dark panel behind text for consistency.
- Lighting Technology: **ShadowMap**, not Future, for phone performance [inference from the Android Future note]. Turn on Atmosphere with light haze.
- Rarity colors (GDD §3): Common #B9AFC9, Uncommon #6EE07A, Rare #3E7BD6, Epic #A45DE0, Legendary #F2B33D, Mythic #E23B4E, Secret #1A1423 with #4FD1C5 edge. Beams and reveals use these. The environment never uses Mythic red or Legendary gold as a large surface, so rarity signals stay distinct. [inference]

All values below are **proposed starting points [inference]**, to be tuned from Studio screenshots.

#### Pebble Pond: sunny meadow pond (hub)
| Surface | Material | Hex |
|---|---|---|
| Meadow grass | Plastic + stud variant | #6CCB4A (main), #7FD657 (light patches) |
| Dirt paths / banks | Plastic + stud variant | #C9A06A |
| Dock planks | Plastic + Weld variant | #B07A45, posts #8A5A32 |
| Aquarium house walls | Plastic + stud variant | #F1E3C4, roof #D8654A |
| Tank glass | Glass or transparent Plastic, Transparency 0.6 | #BFE9F2 |
| Plot border fence | Plastic + Weld variant | #A86E3C |
| Water | smooth water | color #3FB6D9, Transparency 0.35, Reflectance 0.1, small waves (WaveSize 0.1, WaveSpeed 8) |
| Reeds / lily pads | Plastic | #4E9A3A, pads #5FB34A, flowers #F4A7C8 |
| Buoy rings | Plastic, thin Neon edge | Near #F4F4F4, Mid #3E7BD6, Far #F2B33D, Shore rainbow |

Lighting: ClockTime 14, Brightness 2.5, Ambient #707070, OutdoorAmbient #8FA3B8, ColorShift_Top #FFF4DC. Atmosphere Density 0.28, Offset 0.2, Haze 1.2, Color #CDE6F5, Decay #8FB7D6, Glare 0.2. Bloom Intensity 0.6, Size 24, Threshold 1.6. ColorCorrection Saturation 0.15, Contrast 0.08, Tint #FFFFFF. SunRays Intensity 0.05.

Props: reeds, lily pads, small chunky trees (one leaf color per tree), rocks (Inlet top), benches, signposts, shop stalls with striped awnings, 4 leaderboard frames, lake travel gates, lantern posts (off by day).

#### Mistwood Lake: foggy pine forest with lanterns
| Surface | Material | Hex |
|---|---|---|
| Forest floor | Plastic + stud variant | #3F6B4A (moss), #35593E |
| Path | Plastic + stud variant | #6E6258 |
| Pine foliage | Plastic | #2F5A45, #274C3B |
| Trunks | Plastic + Weld variant | #5A4030 |
| Docks | Plastic + Weld variant | #6B5544 |
| Lantern glow | Neon | #FFC46B |
| Water | smooth water | color #1F4A55, Transparency 0.25, Reflectance 0.2, WaveSize 0.05 |

Lighting: ClockTime 17.2, Brightness 1.6, Ambient #4A5560, OutdoorAmbient #5C6B78. Atmosphere Density 0.5, Offset 0.1, Haze 2.6, Color #A9BCC4, Decay #5E7380, Glare 0. Fog weather raises Haze. Bloom Intensity 0.9, Threshold 1.2 (lanterns glow). ColorCorrection Saturation -0.05, Contrast 0.1, Tint #E6EEF0.

Props: pines in clusters, lantern posts along the shore and docks, mossy rocks, fallen logs, mist sheets (particles, low rate), a small shrine as a landmark.

#### Glacier Mirror: frozen mirror lake with aurora
| Surface | Material | Hex |
|---|---|---|
| Snow ground | Plastic + stud variant | #E8F1F8, shadow side #C9D9EA |
| Ice cliffs | Plastic + stud variant | #9FD3EE, #7FBDE0 |
| Ice floor edge | Plastic, Reflectance 0.3 | #BFE6F5 |
| Docks | Plastic + Weld variant | #8C7A6B (frosted wood) |
| Water (frozen look) | smooth water | color #6FC3E6, Transparency 0.15, Reflectance 0.45, WaveSize 0.02 |
| Aurora | beams / skybox | #5EF2B0, #8A7CFF, #4FD1C5 |

Lighting: ClockTime 20.5 (blue hour, so the aurora reads), Brightness 1.8, Ambient #5A6A85, OutdoorAmbient #6E82A3. Atmosphere Density 0.32, Haze 1.4, Color #B9CCE8, Decay #4C5E86. Bloom Intensity 1.0, Threshold 1.1. ColorCorrection Saturation 0.05, Contrast 0.12, Tint #EEF4FF. SunRays 0.

Props: ice-cliff walls, ice pillars, snow drifts, frosted pines, glowing ice crystals (Neon #9FF3FF, small), aurora ribbons in the sky as the landmark.

### 5.3 Do / Don't
- **Do** keep studs on structures, ground, props and signs, and keep water smooth. The Adopted style rule also requires the chunky block modeling style on all of those, and on later hero models.
- **Do** use 5–8 colors per lake, with one accent.
- **Do** make creatures oversized in tanks so they read from other plots.
- **Do** outline world text (dark stroke) and keep signs large.
- **Don't** mix SmoothPlastic and studded Plastic on neighbouring structures.
- **Don't** use PBR materials (Wood, Brick, Concrete, realistic textures).
- **Don't** use Neon on large surfaces.
- **Don't** put pixel textures on 3D parts.
- **Don't** use Future lighting for the MVP on phones.
- **Don't** let fog hide the far zone buoys at Mistwood. Keep StartDistance so the near and mid zones stay clear.

---

## 6. Recommendations for our map vs the current GDD plan

**Status:** adopted 15 Dec 2026 and applied to `docs/GDD.md` §6 and `docs/STUDIO_TODO.md`.

Plan at the time of this research (GDD §6, §1, §4.1; STUDIO_TODO S1–S2): Pebble Pond hub, 150 studs long, 8 plots around the pond, each with a dock and an aquarium house. Players spawn on their own dock. 8 docks side by side at each lake. Buoy rings mark zones. Mistwood (350) and Glacier Mirror (650) unlock later. Portals at the hub. 4 hub leaderboards. The edits below are what replaced the "around the pond" line.

### 6.1 Keep
- **Spawn on own dock, first throw within 10 s** (GDD §1). Competitors make players walk to the action. Ours is the stronger first-30-seconds plan.
- **8 players and 8 plots.** This is within the 4–10 range of the hits.
- **Zone buoy rings.** They match the "visible line of zones" pattern.
- **Side-by-side docks and visible throws** (§7.7). This matches "shared action visible from home".
- **Hub leaderboards** and portals.

### 6.2 Change
1. **Put the plots on the land side of the dock line, in two arcs of 4, not spread evenly "around" the pond.** Each tank should face the water and the neighbouring docks, so every player sees the other tanks and throws. [inference from GaG, SFA, TFFA, SAB]
2. **Keep the hub compact.** Every stall, board and travel gate should be within about 40–60 studs of any dock, so the first shop visit at ~40 s (GDD §1) needs no long walk. [inference]
3. **Make the tank the tallest thing on each plot**, with room for Huge creatures to rise above the roof line. Giant creatures are the main social-visibility device in SFA, TFFA and SAE.

### 6.3 Add
1. **Physical shop stalls** (Stones, Launchers, Tank/Decor) that open the existing Shop UI. Put them on the back edge of the hub, visible from the docks.
2. **Plot upgrade signs** at each aquarium house (next slot, Filter), showing the price, like SAE's "Upgrade Pen" and SFA's fence signs. These open the existing upgrade UI.
3. **Visible locked lakes.** Place the Mistwood and Glacier travel gates where a player on the dock can see them across or beside the pond. Show the requirement on the gate ("Mistwood Lake: 600K + 6/10"), with a locked look (dim, chains or a barrier) until unlocked. Add a far-shore silhouette of the next lake's theme if space allows. [inference: aspiration]
4. **Floating income badge over each tank** ("+1.3K/s") and the owner name, like TFFA's floating $/s badges.
5. **Plot name sign** over each aquarium house ("Mika's Aquarium").
6. **Event and countdown board** in the hub (next Saturday update, Blood Moon, Golden Tide), like SFA's event billboard.
7. **A Golden Tide meter as a physical object**, for example a glowing tide gauge near the docks, in addition to the HUD bar. [inference]
8. **Landmark for thumbnails:** a giant stone mid-skip over the pond with a creature beam, framed from the back of the hub looking across the docks.

### 6.4 Top-down sketch: Pebble Pond hub [proposal]

~~~
                         far shore (meadow, trees)
            ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~
         ~        ( Shore buoys, rainbow, >=142.5 )          ~
       ~        ( Far buoys, gold, 105 )                       ~
      ~       ( Mid buoys, blue, 60 )                           ~
      ~                                                          ~
      ~     ( Near, white )          POND (150 studs long)       ~
       ~                                                        ~
        ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~
        D1   D2   D3   D4   D5   D6   D7   D8     <- 8 docks side by side
        |    |    |    |    |    |    |    |        (spawn faces water)
      [T1] [T2] [T3] [T4] [T5] [T6] [T7] [T8]    <- aquarium houses + tanks
        \    \    \    /    \    /    /    /         behind each dock
   ==============  hub walkway (studded path)  ==============
   [Stones] [Launchers] [Tank/Decor]  [Boards x4]  [Event board]
   [Gate: Mistwood - locked]   [Gate: Pebble]   [Gate: Glacier - locked]
        (gates visible from the docks, across the walkway)
~~~

Later lakes (Mistwood, Glacier): keep 8 side-by-side docks, and add a small return gate and a board showing that lake's top chain. No plots there, so players come back to the hub to see tanks. [inference]

---

## 7. Sources

- Steal an Egg store/API: https://www.roblox.com/games (universe 10563114921)
- PlaySurge Steal an Egg breakdown: https://playsurge.gg/breakdowns/steal-an-egg
- Eggipedia biomes: https://eggipedia.com/biomes
- Egg Values biomes: https://eggvalues.wiki/biomes
- BobuxBOT guide: https://bobuxbot.com/guides/steal-an-egg/
- All Things How Update 13 (gameplay screenshots): https://allthings.how/steal-an-egg-update-13-guide-high-tier-eg/
- PlaySurge December 2026 report: https://playsurge.gg/reports/roblox-december-2026
- PlaySurge Grow a Garden: https://playsurge.gg/breakdowns/grow-a-garden
- PlaySurge Steal a Brainrot: https://playsurge.gg/breakdowns/steal-a-brainrot
- PlaySurge Snipe For Animals: https://playsurge.gg/breakdowns/snipe-for-animals
- PlaySurge Throw Food For Animals: https://playsurge.gg/breakdowns/throw-food-for-animals
- Grow a Garden server size: https://allthings.how/grow-a-garden-player-count-server-limit-and-record-highs/
- +1 Stone Skipping progression: https://bloxron.com/stone-skipping/progression
- +1 Stone Skipping beginner guide: https://progameguides.com/roblox/1-stone-skipping-beginners-guide/
- +1 Stone Skipping Palm Beach spawn: https://stone-skipping.wiki/zones/1-stone-skipping-palm-beach
- +1 Stone Skipping progression route: https://stone-skipping.wiki/progression/1-stone-skipping-progression-guide
- Skip Rocks For Eggs: https://www.roblox.com/games/106647446401127/Skip-Rocks-For-Eggs
- Skip Stones for Animals: https://rotility.com/games/10780350989
- Snipe For Animals how to play: https://snipeforanimals.org/how-to-play/
- Throw An Egg Into Space arenas: https://throwaneggintospace.online/arenas/
- Studify stud-style skill: https://roclicks.gg/skills/studify
- DevForum studs inconsistency / MaterialVariant: https://devforum.roblox.com/t/studs-inconsistency-how-to-replicate-the-same-result/3774382
- DevForum studs on parts: https://devforum.roblox.com/t/how-do-i-put-studs-on-a-part/1817635
- DevForum low-poly materials: https://devforum.roblox.com/t/what-material-and-colors-should-i-use-to-create-low-poly-models/905822
- Grow a Garden materials review: https://woodreviewerrbx.com/2025/04/18/good-for-once-grow-a-garden/
- Creator Store Steal A Brainrot Map: https://create.roblox.com/store/asset/101491434169003/Steal-A-Brainrot-Map
- TwinPlayz tutorial: https://www.youtube.com/watch?v=BxFZr7r2qcU
- BuiltByBit Steal an Egg Map: https://builtbybit.com/resources/steal-an-egg-map.127592/ and https://builtbybit.com/resources/steal-an-egg-map.126235/
- Roblox Atmosphere docs: https://create.roblox.com/docs/environment/atmosphere
- Roblox Terrain docs: https://create.roblox.com/docs/reference/engine/classes/Terrain
- Future lighting on Android: https://devforum.roblox.com/t/future-is-bright-on-android-is-fully-rolled-out-client-beta/3235808
- Roblox thumbnails API images for all eight games (viewed as contact sheets)

---

## 8. Proposed edits to docs/STUDIO_TODO.md

Applied 15 Dec 2026 in `docs/STUDIO_TODO.md`, together with the §5.2 palettes and the Adopted style rule. The list below is the record of what was proposed.

**Rules section, add:**
- Build style: "stud style". Structures and ground use Material = Plastic with stud MaterialVariants (Universal/StudsNoGrid on floors and walls, Weld on posts, rails and fences). Water stays smooth, with no studs. No PBR materials, no pixel textures on 3D parts. See docs/map-design-research.md §1 and §5.
- Lighting.Technology = ShadowMap. Per-lake lighting values from map-design-research §5.2.

**Batch S1: change**
- "8 plots around the pond" becomes: "8 plots on the land side behind the dock line, in two arcs of 4. Each tank faces the pond and the neighbouring docks."
- Hub plaza: add physical stalls "Shop_Stones", "Shop_Launchers", "Shop_TankDecor" on the back edge of the hub, each within about 60 studs of every dock. They open the existing Shop UI.
- Leaderboards: keep 4 boards, and add an event/countdown board "EventBoard" beside them.

**Batch S1: add**
- [ ] Plot border fences (studded Plastic, Weld on posts) and a plot name sign "PlotSign1..8" above each aquarium house.
- [ ] Floating income badge anchor "IncomeBadge1..8" above each tank, and owner name.
- [ ] Plot upgrade sign "UpgradeSign1..8" next to each tank (next slot / Filter price), opening the existing upgrade UI.
- [ ] Tank height: roof and tank sized so Huge creatures can rise above the roof line and be seen from other plots.
- [ ] Hub walkway in studded Plastic connecting docks, stalls, boards and gates.
- [ ] Screenshot checklist: view from DockSpawn of Plot 1 must show the pond, buoy rings, at least 3 neighbouring tanks, and the lake gates.

**Batch S2: change**
- Travel gates "Travel_MistwoodLake" and "Travel_GlacierMirror" stand where they are visible from the Pebble Pond docks. Each shows its requirement text and a locked look until unlocked. "Travel_PebblePond" sits at each later lake as the return gate.

**Batch S2: add**
- [ ] Mistwood and Glacier: 8 side-by-side docks, a return gate, and one board showing that lake's top chain.
- [ ] Landmarks: Mistwood lantern shrine; Glacier aurora ribbons and ice cliffs.

**Batch S3: add**
- [ ] Per-lake Lighting presets (Pebble Pond, Mistwood, Glacier) with Atmosphere, Bloom and ColorCorrection values from map-design-research §5.2, tuned from screenshots.
- [ ] Weather presets must keep the far buoy rings visible.
