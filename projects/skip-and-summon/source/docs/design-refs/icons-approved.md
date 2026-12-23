# Badge and item icons — approved design ref (advisory; GDD §4.6, §5, §8.5, §11.1 and hud-ui-approved.md / icon-thumbnail-approved.md win; Grok review of the dot output, 2026-12-15)
Advisory. Pixel-art UI icons on a 16 × 16 grid, integer scaled, Pixelated resampling. The D3 game icon and thumbnails stay unchanged.

## Drawing and frames
Chunky pixel art: one silhouette, top-left light, shadow / base / highlight, 1 px #1A1423 outline; add a 1 px #E8F1F8 rim where the outline disappears on #241E33. Padding 1 px at 16 (2 px at 32, 4 px at 64). No baked text.
| Type | Footprint at 16 px | Frame and state |
|---|---|---|
| Lake badge | 14 × 14 | Clipped-corner shield, 2 px corner cuts, 1 px frame; earned uses the lake field and a bright rim |
| Item / boost | 14 × 14 | 1 px square frame with 1 px corner cuts; no duplicate border inside a framed HUD chip |
| Currency | 12 × 12 | No enclosing frame; keyline only, so a coin never looks like a chip |
| Stone / launcher | 14 × 14 | 1 px corner brackets; selection adds a static outer focus ring |
| Plaque / card tag | 14 × 10 | Flat rectangle; reveal tags keep visible text labels |
Locked: grey field, motif contrast kept, lock + requirement beside the icon. Earned: colour restored, lock removed.

## Category colour
| Category | Main / accent |
|---|---|
| Lake badges | Lake field / #E8F1F8 (dark Mistwood gets a light motif) |
| Luck items | #6CCB4A / #E8F1F8 |
| Social / boost | #6FC3E6 / #F1E3C4 |
| Coins | #C9A06A / #FFD27A |
| Moon Shards | #A45DE0 / #E8F1F8 (always labelled) |
| Stones | #C9D9EA / lake accent |
| Launchers | #B07A45 / #F1E3C4 |
| Shells / plaques | #F1E3C4 / milestone edge |
Outlines #1A1423. ≤ 3 hue families, vivid accents ≤ 10% (D3). Colour never carries meaning alone. Do not use Legendary #F2B33D or Mythic #E23B4E as category colours.

## Badges and plaques
| Badge | Motif | Colours | Note |
|---|---|---|---|
| Pebble Pond lake badge | Lily leaf with notch above a flat ripple | #6CCB4A / #3FB6D9 | Index 10/10 |
| Mistwood Lake lake badge | Two reed blades against a low fog notch | #3F6B4A / #C9D9EA | Index 10/10 |
| Glacier Mirror lake badge | Split ice crest | #9FD3EE / #E8F1F8 | Index 10/10 |
| Bronze / Silver / Gold / Pearl plaque | Shell plaque with one / two / three cuts / inset pearl | #B07A45 / #C9D9EA / #FFD27A / #F1E3C4 | 10 / 100 / 1,000 / 10,000 lifetime Shells |
| Reveal tags (Golden, Huge, …) | Thin rim facet or paired steps | Thin marks | Only on matching creatures |
No other Roblox badges are defined in the GDD; do not invent any. Unearned plaques show requirements in lists, not in the world.

## Item icons
| Item | Motif | Colours |
|---|---|---|
| Coins | One solid disc, single offset glint | #C9A06A / #FFD27A |
| Moon Shards | Tall broken wedge, chipped shoulder | #A45DE0 / #E8F1F8 |
| Shells | Scalloped fan, narrow foot, two ribs | #F1E3C4 / #C9A06A |
| Lucky Bait | Bent grub, one notched end, no hook | #6CCB4A / #F1E3C4 |
| Luck Potion | Round belly, tall narrow neck | #6CCB4A / #E8F1F8 |
| Super Luck | Broad stepped flask, short square cap | #6EE07A / #6CF0C2 |
| Server Luck | Luck flask with a small group mark (proposal; not plain stacked bars) | #6FC3E6 / #F1E3C4 |
| Golden Tide | Two low wave crests | #E8D08C / #FFF2C6 |
| Friend Luck | Two offset heads | #6FC3E6 / #E8F1F8 |
| Group perk | Three heads over a flat base | #F1E3C4 / #6FC3E6 |
| Pebble / Flat Slate / River Disc / Moonskipper | Squat block / long thin plate / low oval with groove / curved wedge with crescent notch | #C9D9EA / #647685 / #3FB6D9 / #647685 |
| Mist Agate / Fogglass / Frost Prism / Aurora Shard | Lopsided lozenge / trapezoid with bite / upright triangular prism / slanted shard, forked base | #3F6B4A / #1F4A55 / #9FD3EE / #6CF0C2 |
| Comet Core (later) | Chunk with offset trailing point | #D8654A / #F1E3C4 |
| Hand / Willow Sling / Reed Rod | Open mitten / upright Y fork / long curved tip with block grip | #F1E3C4 / #B07A45 / #3F6B4A |
| Copper Catapult / Tide Cannon | Low triangular stand, upturned cup / short tube, wide mouth | #B07A45 / #6FC3E6 |
| Star Trebuchet (later) | Tall stand, asymmetric arm, hanging sling | #8C7A6B / #E8F1F8 |
Reuse the same icons in login rewards and quests. Labels carry multiplier, duration and Golden Tide mode.

## Sizes and export
32 px (2×): ≥ 2 px rim, gap and cue. 64 px (4×): ≥ 3 px air, ≥ 1 px rim, at most two inner marks. 150 px: centre a 128 px integer render. Test at 1:1 on #241E33 and #F1E3C4; greyscale separation ≥ 20/100; label contrast ≥ 4.5:1. Pair-test Luck Potion / Super Luck / Lucky Bait, shard / prism, disc / coin without labels.
Export transparent sRGB RGBA PNG. Descriptive file names such as badge_pebble_pond_512.png, item_lucky_bait_32.png. Atlas: 16 px content, 2 px extruded gutters, no rotation. Badge upload: square standalone PNG, 512 px proposed; verify Roblox limits and crop before publishing; keep the key motif in the central 11 × 11 source px.

## Avoid
Gambling cues, egg or crate shapes, coin piles or rain, copied icons, gloss, broad rarity red/gold.
