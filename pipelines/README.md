# Pipeline samples

Script samples from the Skip and Summon repository, included so reviewers can read how the art is generated. They expect the full game repository and its data files, which are not included here.

| File | What it does |
|---|---|
| `creature_gen_roblox_v7.py` | Parametric Blender generator for the creature set, run headless with `blender -b -P` |
| `build_world_assets.py` | Blender builder for world assets |
| `world_build.luau`, `world-v7/` | Lune world builder: hub, lakes, water, hub plots, outer zones, night set, palette |
| `world_preview_render.py` | Fixed-camera Blender preview renders used for the contact sheets in `media/` |
| `icon_generate.luau` | Writes the game icons from small pixel rasters |
| `scan_asset.luau` | Scans a third-party asset file for scripts, obfuscation, hidden parts and bad welds |
| `strip_scripts.luau` | Removes every script from a third-party asset file before use |
