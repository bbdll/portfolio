---
name: roblox-simulator-ui-style
description: >-
  Use when designing, building or reviewing Roblox simulator/collection-game UI in the
  bright studded "sticker" or glossy toybox styles (shop, index, backpack/pets, quests,
  daily/free rewards, hatch/reveal menus, HUD rail), or when judging whether such a UI
  looks polished on phone and desktop.
---
# Roblox simulator UI style (studded sticker and toybox looks)

Distilled from free community UI kits in the Roblox Dev Vault (Folk Stud UI, Folk 3D Toybox UI, Stud Pet Hatching Kit), paraphrased. Use the ideas; kit code and art only through `asset-intake-and-registry`. Layout, safe areas and accessibility basics stay in the existing UI skills.

## Pick a look first
- **Studded sticker look**: white studded sheet, no title bar (title letters sit centred on the top border, icon hangs over a corner), thick black outlines, very vivid colours, chunky buttons with a lip.
- **Glossy toybox look**: dark navy window body with a subtle ramp, coloured studded header per screen, glass bands sliding across the header, black divider under the header, chunky gradient buttons, optional 3D tilt.
- One style per game: reuse the same tokens/helpers for every screen.

## Colour, outline, studs
- Use the most saturated tone of each colour; pale or greyed versions look stale. Dark shades only for lips and outlines.
- All text gets a black stroke (about 3-4 px) with bevel joins; round joins close letter holes, miter joins spike corners.
- Stud texture is subtle: tiled, partly transparent (roughly 0.55-0.8 transparency); no studs on the close button or on picture backgrounds.
- Black outlines on vivid cards (rarity-coloured outlines vanish on bright faces); selected tile gets a thick gold outline.
- Flat icons get a black outline + shadow ("sticker"); a 3D model preview in a ViewportFrame is the exception.

## Affordance and states
- Pressable things get a lip and studs; read-only things stay flat. A finished/disabled button loses studs and lip but keeps a bright colour.
- Quest/reward rows: GO (in progress), CLAIM (ready, rays + glint), DONE (flat). Claims and purchases are granted on the server.
- HUD: screens start closed and open from a rail of square icon buttons with the label under the icon; hide the rail while a window is open on phones.

## Motion (keep the menu alive, respect settings)
- Open: pop scale with a Back ease, content cascades in one item after another; close faster than open.
- Hover grows slightly, press shrinks; ready buttons get a periodic sweep; claims burst confetti.
- Keep screen fit and open pop on two separate UIScale objects (a pop that restores a saved fit can leave the window invisible on a real Play start).
- Centre anchors for scale animations; progress-bar fills keep a left anchor.
- Skip idle motion for Reduced Motion; no white flashes or wash layers over windows.

## Hatch / reveal menus
- Egg menu shows each outcome as a percentage computed from the same weights the server rolls (`gacha-economy-math`).
- Reveal cinematic: egg shake, crack, flash, rays, confetti, sound; escalate by rarity; skippable on repeats.
- Pet/creature swap: any model with the same name, scaled to config size, collisions off, welded, scripts/Humanoids removed from the copy, front = -Z.

## Gotchas
- ViewportFrame cameras are not copied from StarterGui to PlayerGui: store camera CFrame/FOV as attributes and rebuild at runtime.
- ViewportFrame copies keep CollectionService tags: world VFX scripts must skip instances not under Workspace.
- Never rotate a frame that relies on clipping (rotation disables ClipsDescendants).
- Keep headings clear of an overhanging close button.
- Matching labels share size, height and shadow.

## Review checklist
- [ ] One style, shared tokens across screens
- [ ] Text strokes, outlines and studs follow the rules above
- [ ] Pressable vs read-only visually distinct; states clear
- [ ] Odds shown as percentages from server weights
- [ ] Phone layout and safe areas checked; rail hidden when a window is open
- [ ] Reduced Motion / Reduced Flashes respected
- [ ] Kit code/art only if it passed the intake gate
