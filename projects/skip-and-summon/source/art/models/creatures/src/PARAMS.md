# Creature generator · Blender 5.2.2

Run from the directory containing the two files.

```sh
blender -b --factory-startup -P creature_gen.py -- --all creatures.json --out builds --preview
```

Use `--all` for a JSON table or a directory of tables. Use `--params` for one row or a one-entry table.
Each row writes one mesh-only FBX and a matching Blender scene. Optional `--preview` adds a transparent 512 px cute PNG.
Smooth shading is the default. Set `SMOOTH=0` for flat faces. Smooth meshes export FBX normals (`mesh_smooth_type` OFF, sharp edges at `SMOOTH_ANGLE`, default 0.96 rad). Flat meshes export face smoothing.
`TRUE_PREVIEW=1` with `--preview` also renders `<key>_true.png`.

## Row fields

- The table key is `<id>_<slug>`. Use an integer `id` and a lowercase snake_case `slug`.
- Keep `archetype`, `variant` and `feature` as roster metadata.
- `true_form` selects the paired body and reveal builder. Keep its `eye` family and `mouth` style together as listed below.
  The builder controls placement, including faces on lanterns, hidden eyes and mouths built into snouts.
- `palette` supplies Body, Belly, Fin, Accent, Eye and Glow as #RRGGBB strings.
  `shiny: true` applies `shiny_palette` overrides. `huge: true` doubles all lengths. Both default to false.
- `width` and `height` multiply local X and Z before normalization. Both are positive and default to 1 in the roster.
- `span` sets the fork, fluke or tail blade size on models with adjustable tails.
- `segments` controls the eel ring resolution or the wyrm and eclipse spine intervals.
  `bend` sets the signed lateral sweep of the latter two. Willowisp uses a fixed S curve.
- `tentacles` sets the number of radial arms on the jelly or squid. Use positive integer counts and recheck budgets after edits.
- `rarity` sets the longer horizontal torso dimension, excluding fins and ornaments.

| Rarity | Common | Uncommon | Rare | Epic | Legendary | Mythic | Secret |
|---|---|---|---|---|---|---|---|
| Studs | 3 | 3.75 | 4.5 | 5.75 | 7 | 9 | 12 |
| Total triangle limit | 3000 | 3000 | 3000 | 3000 | 6000 | 6000 | 6000 |

## Parts and visibility

All parts share the bottom-center torso pivot, scale 1, and box-projected `StudUV` at one tile per stud.
One stud is 0.28 m. Blender faces −Y with +Z up. FBX uses −Z forward and +Y up.
Keep the base and optional `_Glow` visible. The Blender scene opens in this pose.
On FBX import, hide every part starting with `<key>_TrueForm` until reveal.
Show them together in their exported positions. Hinged assemblies include `_TrueForm_JawL` and `_TrueForm_JawR`.
Separate teeth use `_TrueForm_Teeth`. Apply any hinge motion in game.
Each mesh uses at most six role slots. Pupil supplies dark ink and Shine supplies catchlights.
Ichor is #5B2A86, IchorGlow is #B44CFF and Teeth is #FFF8EB. Blush is #FF9EC7. Teal and TealGlow are #2FD6C3.
Husk is the lake dark: #283F49, #373451, #304562, or #3E2D4F. Void is #0C091C. Prism bands and candy teeth use pastel swatches.
v5 changed only the true-form meshes. Cute meshes match v4.

## Paired designs

| ID | eye | mouth | true_form |
|---|---|---|---|
| 101 | dots | button | moss_zip |
| 102 | half_lid | line | drop_jaw |
| 103 | bubble | pout | double_split |
| 104 | slit | beak_line | scissors |
| 105 | star | gentle | bloom |
| 106 | peeking | beak | shell_lid |
| 107 | lash | o | lure |
| 108 | half_moon | grin | drum |
| 109 | wisp | hidden | spiral |
| 110 | pebble | pursed | crown |
| 201 | fog | kiss | telescope |
| 202 | glass | hidden | lantern |
| 203 | dorsal | underside | wings |
| 204 | hollow | hidden | vortex |
| 205 | leaf | mandibles | pincers |
| 206 | glitter | long | mandible |
| 207 | painted | paint | invert |
| 208 | noble | whiskered | antlers |
| 209 | veil | hidden | constellation |
| 210 | lantern | hidden | halo |
| 301 | needle | tiny_o | icicles |
| 302 | coal | button | puff |
| 303 | pup | whisker | tusks |
| 304 | mirror | small | scales |
| 305 | double_u | hidden | hooks |
| 306 | frost | beak | lunge |
| 307 | rainbow | gentle | trident |
| 308 | patch | gentle | berg |
| 309 | triple | closed | frill |
| 310 | mask_star | hidden | visor |
| 901 | crescent | small | lotus |
| 902 | round | closed | candy |
| 903 | eclipse | hidden | corona |
