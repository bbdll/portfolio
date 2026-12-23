---
name: aseprite-cli-workflow
description: Use when automating pixel-art production with Aseprite: batch exporting sprite sheets, JSON data, scaling, palette application, layer splitting, tags, Lua scripts, and CI-style asset builds. Command line only; Aseprite 1.3+.
---

# Aseprite CLI workflow

Binary on macOS: /Applications/Aseprite.app/Contents/MacOS/aseprite (or Steam path). Verify with `aseprite --version`; if not installed, note that and do not invent output.

## Export sheet + data
~~~bash
aseprite -b art/slime.aseprite \
  --sheet out/slime.png --sheet-type rows --sheet-pack \
  --data out/slime.json --format json-array --list-tags --list-slices \
  --trim --inner-padding 0 --border-padding 0 --shape-padding 0
~~~
- `--sheet-type rows|columns|packed|horizontal|vertical`.
- `--list-tags` puts animation names and ranges into JSON; `--list-layers` if needed.
- Frames' durations are in the JSON (ms).

## Common commands
~~~bash
aseprite -b in.aseprite --scale 4 --save-as out_x4.png              # integer scale
aseprite -b in.aseprite --tag idle --save-as out/idle_{frame}.png   # frames
aseprite -b in.aseprite --split-layers --save-as out/{layer}.png
aseprite -b in.aseprite --palette palettes/game.gpl --color-mode rgb --save-as out.png
aseprite -b in.aseprite --ignore-layer "guides" --save-as out.png
aseprite -b --script scripts/export_all.lua
~~~

## Lua script skeleton (batch)
~~~lua
local app = app
for _, f in ipairs(app.fs.listFiles("art")) do
  if f:match("%.aseprite$") then
    local spr = Sprite{ fromFile = "art/" .. f }
    spr:saveCopyAs("out/" .. f:gsub("%.aseprite$", ".png"))
    spr:close()
  end
end
~~~

## Pipeline
1. Source art in `art/*.aseprite` (never edit exported PNGs).
2. Shared palette `palettes/game.gpl` (or `.hex`); validate every sprite only uses palette colors.
3. `scripts/export.sh` builds sheets to `out/sheets` and JSON; commit both.
4. Convert JSON -> Luau module of frame rects (`ImageRectOffset`, `ImageRectSize`, `Duration`) with a script (jq or node).
5. Upload through Creator Hub or Open Cloud Assets API (needs API key); record assetIds in `assets.lua`.
6. Moderation can reject images; keep source and reupload.

## Palette check (python)
Count unique colors per sheet with Pillow: `len(set(img.getdata()))` should be <= palette size + transparent.

## Tips
Use tags per animation (idle, walk, attack, death); pivot slice named `feet`; keep layers: base, outline, shading, fx; keyboard: `Shift+D` for tiled mode when making tiles.
