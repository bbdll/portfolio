# Art direction and UI reference

**Status (15 Dec 2026).** Yiğit adopted the world style in the next section. Use this file for UI panel colors, fonts, touch sizes and juice that `docs/GDD.md` §11 still cites. Do not build the lake, the hub, creatures, stones or launchers from the older sections. Those sections are the 14 Dec lantern-theme research. Ignore that theme. Its "muted map", "3D pixel lobby" and "low-poly voxel creatures" notes are not the world style.

## Adopted world style

Adopted style rule (Yiğit, 15 Dec 2026).

Use the Steal-a games' surfaces and their general modeling style. Build originals. Never copy their assets, meshes, textures, logos or exact layouts.

**Surfaces, on every face of every prop, structure and sign:**

- Plastic with stud MaterialVariants, so studs show on walls as well as floors. `SurfaceType` studs are not enough; they only cover the top and bottom.
- Weld and trim patterns on posts, rails, frames, fences and crates, plus real trim bands and corner posts.
- Neon only on thin trims, buoy edges, lantern bulbs and event lights. Never on a large surface. No PBR materials (Wood, Brick, Concrete) and no pixel textures on 3D parts.

**Modeling style, on all props, structures and signage, not only buildings:**

- Chunky simple block shapes.
- Oversized props.
- Many small trim details.
- Big 3D sign letters with dark outlines (`#1A1423`). Words that change at runtime (owner name, income, price, countdown) use a studded board with the same dark text stroke. Fixed words are 3D letters.

Later Blender hero models (creatures, stones, launchers) must match this style. Water stays smooth and unstudded so skips read clearly. Pixel art stays on the UI, creature cards, icons, reveal art and thumbnails (pixel fonts, `ResampleMode = Pixelated`, integer scaling).

Hub layout, per-lake RGB and lighting values: `docs/map-design-research.md` §5.2 and §6, built from `docs/STUDIO_TODO.md`. Lighting technology is ShadowMap.

---

# Art Direction & UI/UX Research: Original Anime-Style Pixel Tower Defense (Roblox)

*Prepared for Künefe / the build team. Research date: 14 Dec 2026. Historical. The adopted world style above replaces every map, lobby and creature-model note in this research.*

**How to read the evidence labels**
- **[Verified]**: read on an official page, wiki, or Roblox docs page (linked).
- **[Convention]**: common across Roblox anime TD games, but not checked for a specific game.
- **[Unverified]**: I couldn't confirm it. Gameplay video and Reddit threads couldn't be opened from here (Reddit returned 403), so camera angles and exact rendering methods come from text sources only.

---

## 1. How the reference games look and feel

| Aspect | Anime Pixel Defense (Piggies in a Pod) | Anime Pixel Legends (FairsGames) | Pixel Zombie Arena (OMG) |
|---|---|---|---|
| Genre | Tower defense: summon, place and upgrade units, defend a gate [Verified: [wiki](https://animepixeldefensewiki.wiki/)] | Pixel-art anime RPG with hero collection and automatic combat, **not a TD** [Verified: [CritPlay](https://critplay.com/blog/games/roblox-anime-pixel-legends)] | Wave-survival shooter with classes, guns and deployable turrets, **not a unit-placement TD** [Verified: [guide](https://pixelzombiearena.com/)] |
| Art | "Summon anime pixel units" [Verified: [Roblox page](https://www.roblox.com/games/119794779241962/Anime-Pixel-Defense)]. How the sprites are rendered in-engine is [Unverified] | In-game battle sprites, stat sheets and shop cards use a "simpler retro pixel grid with flat dark-purple panels", while store thumbnails are glossy key art [Verified: [APL tier list site](https://animepixellegendstierlist.com/guides/is-anime-pixel-legends-ai/)] | Pixel-styled; specifics [Unverified]. Has a screen-shake slider that goes down to 0% [Verified: [controls wiki](https://pixelzombiearenawiki.wiki/controls/)] |
| Placement UX | Hotbar click or keys 1–6, then click valid ground. The preview shows attack type, damage, range and the attack shape (for example a half-circle). Upgrade with E, sell with X, cancel or deselect with Q or 0. Unit Manager opens with F. Settings include **Show Max Range** and **Quick Place (Mobile)** [Verified: [battle controls](https://animepixeldefensewiki.wiki/battle-controls/)] | n/a | PC: press V to buy a gun, Q/E/R for class skills (Survivor places barricades, landmines and auto turrets). Touch: tap the BUY and SKILLS buttons [Verified: controls wiki] |
| Summon/banner | SUMMON screen with x1/x10/x50 buttons, plus CHANGE, FILTERS, QUICK SUMMON and ALL ODDS. Pity counters are shown on the Winter banner (for example Mythic 96/150). "Your Pick" lets you choose a featured Mythic. Duplicates stack, and a result message reads "50 UNITS ADDED TO YOUR INVENTORY" [Verified: [summons page](https://pixeldefense.wiki/summons)] | Summoning of 90+ heroes across rarities up to Secret and Divine [Verified: CritPlay] | Crate-only classes exist [Verified: guide] |
| Inventory/collection | INDEX → UNIT INDEX shows "STATS + HOW TO GET IT" on hover. Inventory handles evolving [Verified: [wiki](https://animepixeldefense.wiki/)] | Heroes menu with consistent small-grid pixel portraits [Verified: APL tier list site] | Camp loadout between runs [Verified] |
| HUD / pace | Speed multiplier at top right (×1 / ×3), Auto Start and Auto Skip checkboxes at the top, Skip during "Get Ready", target priority First/Last/Strong, auto-upgrade priorities 1–6, Ability buttons that read Ready [Verified: battle controls] | Manual ultimates optional over auto battles [Verified] | BUY panel on the left, SKILLS panel on the right, AUTO FIRE toggle [Verified] |
| Modes/co-op | Story, Raids, Dungeons, Infinite; up to 4 players [Verified] | Story, Infinite, Boss Rush, raids [Verified] | Solo or squad of up to 4 [Verified] |

**Genre staples.** All Star Tower Defense: on PC you click a unit and drag it, and number keys 1–6 also work. On mobile you tap a unit, tap the spot, then press **Place** or **Cancel** on the right side of the screen [Verified: [ASTD Controls](https://allstartd.fandom.com/wiki/Controls)]. Camera angle for these games: [Unverified]. A fixed, elevated angled camera is the [Convention] for Roblox TD.

---

## 2. Best practices and common complaints

**Complaints found**
- **Mobile placement.** In Tower Defense Simulator, placement is drag-and-drop built for a mouse. On mobile the finger covers the target, units sometimes land in odd spots and waste money, and the screen can move with the tower ([NamuWiki TDS Problems](https://en.namu.wiki/w/Tower%20Defense%20Simulator/%EB%AC%B8%EC%A0%9C%EC%A0%90)). A TDS player reports taps sometimes not placing a tower ([Reddit](https://www.reddit.com/r/TDS_Roblox/comments/1iggpxf/tds_please_fix_mobile/)).
- **Slow upgrade UI on mobile.** TDS upgrade panels are hard to open per tower on mobile, and the upgrade animation costs time during short windows (same NamuWiki source). An ASTD thread title reports the upgrade button sometimes not working on mobile ([Reddit](https://www.reddit.com/r/allstartowerdefense/comments/168d26k/); title only).
- **Lobby and popup clutter.** TDS threads are titled "Can we all agree the lobby needs a rework" ([link](https://www.reddit.com/r/TDS_Roblox/comments/1p3i3e8/can_we_all_agree_the_lobby_needs_a_rework/)) and "stop opening every single GUI when I join" ([link](https://www.reddit.com/r/TDS_Roblox/comments/1hplmcw/tds_can_you_stop_fking_opening_every_single_gui/)). Titles only.
- **Visual overload.** One Anime Defenders player called it "too bright", said it had "barely any textures", and felt the UI and maps were neglected in favor of units ([Reddit](https://www.reddit.com/r/AnimeAdventuresRBLX/comments/1d372bb/anime_defenders_kinda_suck_on_my_opinion_its_too/)). Another thread calls an update "MESSY" ([Reddit](https://www.reddit.com/r/AnimeAdventuresRBLX/comments/1fhgylx/the_new_anime_defenders_update_6_is_messy/)).
- **Automation surprises.** An Anime Pixel Defense wiki notes that Auto Skip started the next wave while a big enemy was still on the lane, and the run was lost ([battle controls](https://animepixeldefensewiki.wiki/battle-controls/)).
- **APL review cons:** repetitive auto combat, grinding, luck-based summoning, and progression systems that overwhelm newcomers ([CritPlay](https://critplay.com/blog/games/roblox-anime-pixel-legends)).

**Best practices to adopt**
1. On mobile, use **tap to aim, then a separate confirm button** (the ASTD pattern). Show the preview offset above the finger, and never place a unit on touch-down.
2. Show the range ring and attack shape in every preview. Tint it green when valid and red with a short reason when invalid ("Path", "Occupied", "Not enough ¥").
3. Show rates, pity counters and cost on the banner before the player pulls, and keep x1/x10 as the main buttons.
4. At most one popup on join. Group lobby buttons, and make PLAY the obvious primary action.
5. Settings: screen shake intensity, damage-number toggle, reduced flashes, separate volume sliders, and rebindable hotkeys (APD has rebindable hotkeys; PZA has shake and volume controls).
6. Auto Skip should wait until no enemies remain, or warn the player.

---

## 3. Original pixel art style guide

**Theme:** "Lantern Wardens". Original chibi pixel heroes (shrine keepers, storm mages, clockwork ronin) defend a lantern-lit shrine gate against dusk spirits. No copyrighted anime characters, names, outfits or logos.

### Palette (22 colors)
| Role | Hex |
|---|---|
| Outline / deepest shadow | \`#1A1423\` |
| Shadow plum | \`#3B2A4A\` |
| Panel dark | \`#241E33\` |
| Panel mid | \`#3A3150\` |
| Panel edge | \`#5C4E7A\` |
| Ink text light | \`#F4EDE4\` |
| Muted text | \`#B9AFC9\` |
| Grass base / shade / light | \`#5E9E4A\` / \`#3F7336\` / \`#8CCB5E\` |
| Path sand / shade | \`#C9A26B\` / \`#9A7448\` |
| Stone | \`#7D8494\` |
| Lantern gold | \`#F2B33D\` |
| Ember orange | \`#E8643A\` |
| Spirit cyan | \`#4FD1C5\` |
| Danger red | \`#E23B4E\` |
| Valid green | \`#6EE07A\` |
| Water blue | \`#3E7BD6\` |

**Rarity tiers (border + beam color):** Common \`#B9AFC9\`, Rare \`#3E7BD6\`, Epic \`#A45DE0\`, Legendary \`#F2B33D\`, Mythic \`#E23B4E\`, Secret \`#1A1423\` with a \`#4FD1C5\` animated edge, Divine \`#F4EDE4\` with a rainbow gradient outline.

The map, path and unit notes in this section are the retired lantern theme. Do not build them. World color and contrast are the stud-style lakes in `docs/GDD.md` §6.1. Units, enemies and projectiles from this research are not in Skip and Summon. Saturated creature colors and dark outlines still apply to pixel cards and icons.

### Sprite sizes (native pixels)
- Units: **32×32** (Divine units may be 40×40)
- Normal enemies: **24×24**; elites: 32×32
- Bosses: **64×64** (big bosses 96×96)
- Unit portraits in UI: 48×48 crop or a full 32×32 sprite at integer scale
- Icons (currency, elements, abilities): **16×16**; small status icons: 8×8
- UI 9-slice panel corners: 8×8 tiles; buttons: 2 px borders

### Outline and shading
- 1 px **sel-out** outlines in \`#1A1423\`. Use the darker neighboring hue for internal lines.
- 3 tones per material (shadow, base, light), 4 at most. Light comes from the top-left.
- No anti-aliasing and no gradients inside sprites. Dither only on large boss effects.
- Scale only by integer factors (2×, 3×, 4×). Every ImageLabel that shows pixel art uses \`ResampleMode = Enum.ResamplerMode.Pixelated\`.

### Animation frames (at 8–12 fps)
| Animation | Frames |
|---|---|
| Idle | 2–4 |
| Walk (enemies) | 4 |
| Attack wind-up / strike / recover | 2 / 1–2 / 2 |
| Hit reaction | 1 (plus a white flash from code) |
| Death | 3–5 (or a code-driven dissolve) |
| Ability / ultimate | 6–10, plus VFX sprites |

Pack each unit into one sprite sheet, with frames in rows. **ImageRectSize** holds the frame size and **ImageRectOffset** selects the frame ([Roblox ImageLabel docs](https://create.roblox.com/docs/reference/engine/classes/ImageLabel)). With 32×32 frames, a sheet of 32 frames is 1024×32, so one sheet per unit fits easily.

### Rendering pixel units in Roblox: comparison
| Option | Pros | Cons |
|---|---|---|
| **A. BillboardGui + ImageLabel** on an invisible anchor part | Always faces the camera, so the sprite never skews. Crisp at any zoom with Pixelated. Sprite-sheet animation is easy through ImageRectOffset. Billboards are cached until a property changes ([BillboardGui docs](https://create.roblox.com/docs/reference/engine/classes/BillboardGui)) | Billboards can overlap and sort oddly. Interactive children only receive input in PlayerGui (not needed for sprites). Hundreds of them need profiling on low-end phones |
| B. Decal / SurfaceGui on flat parts | Pixelated ResampleMode now works on Decals, Textures and SurfaceAppearance (added Nov 2026, [DevForum](https://devforum.roblox.com/t/keep-pixel-art-sharp-on-meshes-decals-and-textures/5003488)) | A fixed flat part skews or goes edge-on when the camera rotates or tilts, unless you rotate it to face the camera every frame. Decal uploads have been reported downsized to 1024×1024 ([DevForum](https://devforum.roblox.com/t/decal-uploads-are-still-limited-to-1024x1024/4710639)), which isn't a problem at our sheet sizes |
| C. Low-poly voxel models | True 3D depth, free camera rotation, lighting | Costs far more to produce per unit, clashes with a pixel look unless the whole game is voxel, more triangles on mobile, and doesn't match the 2D pixel anime look the reference games advertise |

**Not used for Skip and Summon.** Creatures, stones and launchers are stud-style 3D models (Adopted world style, above). Pixel art stays on cards and icons. The comparison below is kept as research only.

**Recommendation at the time: A.** Use billboard sprites sized in studs (\`Size = UDim2.fromScale(w, h)\`, where scale means studs on a BillboardGui). Set \`AlwaysOnTop = false\`, \`LightInfluence = 0\`, and anchor at the feet. Give each unit, enemy and projectile one pooled anchor part. Keep the camera fixed and angled at about 50–60°; free rotation isn't needed. Use Decals with Pixelated **only for ground art**: path tiles, range-ring decals and placement markers. Plan for a **1024 px per-side** budget per image to be safe. Pixelated 3D textures are stored uncompressed ([DevForum](https://devforum.roblox.com/t/keep-pixel-art-sharp-on-meshes-decals-and-textures/5003488)), so upload them at native size and don't upscale.

---

## 4. UI layout per screen (mobile-first)

**Global rules:** Put interactive ScreenGuis on \`ScreenInsets = CoreUISafeInsets\` so notches and the Roblox top bar don't cover them ([ScreenInsets](https://create.roblox.com/docs/reference/engine/enums/ScreenInsets)). Touch targets should be at least **44×44 px** (about 48 dp), with 8 px gaps. Primary actions go in the bottom thumb zones. Use UIScale or scale-based sizing, and a UIAspectRatioConstraint on square slots. Pixel panel style: dark \`#241E33\` fill, 2 px \`#5C4E7A\` border, and a 1 px highlight on top.

- **Lobby:** A 3D pixel-styled lobby with physical stations (Summon altar, Inventory chest, Codes board). Overlay a left column of 4–5 icon buttons (Units, Index, Quests, Shop, Codes) and one big **PLAY** button at bottom right. Show at most one welcome or daily popup.
- **Summon banner:** Landscape: the featured unit art sits in the center, banner tabs along the top, and rates plus pity bars on the right. x1 / x10 buttons sit bottom center with their cost. Secondary buttons: All Odds, Auto/Quick Summon, Filters. Portrait: stack the rates under the art.
- **Inventory / team:** A grid of unit cards with rarity-colored borders (6–8 columns on phones, scrolling). Filters and sort sit on top. The selected unit's detail panel slides in from the right with stats, traits, Equip, Evolve and Lock. The team bar of 6 slots runs along the bottom.
- **In-match HUD:** Top center: Wave x/y, base HP as a lantern bar, and the timer. Top left: cash ¥. Top right: speed ×1/×2/×3, Skip, Auto Skip, Unit Manager. Bottom center: the 6-slot unit hotbar with costs. Bottom right: the ability button for the selected unit. Placement mode adds **Place / Cancel** buttons at middle right, above the thumb but clear of the preview.
- **Unit upgrade panel:** On mobile it docks as a bottom sheet or a right-side panel so it doesn't hide the unit. It shows the unit name and level, current → next stats, Upgrade (with cost), Sell (with refund, tap twice to confirm), Target (cycles First/Last/Strong) and Ability. Animations must not block repeat taps.
- **Wave / boss announcement:** A non-blocking banner slides in at the top third for about 1.5 s: "WAVE 12" in Press Start 2P. For a boss, add a red-tinted strip, the boss name, a short sting and a pixel portrait sliding in. Never cover the hotbar.
- **Results:** Victory or Defeat title, stars, rewards as icon rows that count up, MVP unit, then **Replay / Next / Lobby**. Show double-reward offers only after the rewards, never before.

---

## 5. Fonts and juice

**Fonts**
- **Press Start 2P** is built in (\`Enum.Font.PressStart2P\`) and listed as the retro/pixel option ([Thumbera font list](https://thumbera.com/fonts-for-roblox)). Use it for titles, wave banners and big numbers only, because it's wide and hard to read small.
- **Silkscreen** is available from the Creator Store ([asset](https://create.roblox.com/store/asset/12187371840/Silkscreen)). Use it for labels and buttons via \`Font.new("rbxassetid://12187371840")\`. Check the license on the asset page.
- Body text and long descriptions: **Builder Sans** (built in), for readability on phones.
- Minimum sizes on phones: about 12 px for Press Start 2P and 14 px for body text. Add a 1–2 px dark UIStroke to text over the map. Use \`Font.new\` for weights ([Font docs](https://create.roblox.com/docs/reference/engine/datatypes/Font)).

**Juice**
- **Hit flash:** tint the sprite white for 1 frame (about 60–80 ms) with \`ImageColor3\`, then restore it.
- **Damage numbers:** pixel-font BillboardGuis that rise and fade over about 0.6 s. Pool them, merge rapid hits, and color crits gold. Cap them at about 30 on screen, with a setting to turn them off.
- **Placement:** a puff of 4–6 pixel dust frames, a small squash-and-stretch on the sprite, and a "thunk" sound.
- **Invalid placement:** a red tint, a short horizontal shake of the preview, and a low buzz.
- **Screen shake:** small (0.1–0.3 stud camera offset) and only for bosses, ultimates and base damage. Include a 0–100% slider.
- **Upgrade:** a gold sparkle burst and a level-up chime. Keep it short (under 0.3 s) and non-blocking.
- **Summon reveal:**
  1. The lantern or orb drops in (0.4 s).
  2. It shakes and cracks, and the glow color hints at rarity.
  3. A flash.
  4. Units flip in one by one, with the rarity border and beam.
  5. A summary grid.

  Tapping skips ahead. Legendary and above get a 1–1.5 s spotlight, and there's a Skip All option.
- **Rarity beams:** vertical pixel light columns in the rarity color, with sparkles. Secrets get a dark beam with a cyan edge.
- **Sounds:** 8-bit or chiptune UI clicks, coin pickups, wave horns and boss stings. Keep separate sliders for music, SFX and UI.
- **Accessibility:** offer reduced flashes (no full-screen white), and never rely on color alone for valid/invalid. Pair color with a ✓ / ✕ icon.
