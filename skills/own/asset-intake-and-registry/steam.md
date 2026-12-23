# asset-intake-and-registry: Steam

## Sources
Store listing licence pages (Fab, Unity Asset Store, itch, CC0 libraries such as Kenney, Poly Haven, ambientCG), licence snapshots at download.

## Metrics
Candidates found, candidates promoted, approved vs rejected (with reject reasons), restyle minutes per asset.

## Budgets
Restyle time cap per asset [EST: set per project]; over the cap -> make it ourselves.

## Gate specifics
- **Quarantine**: a separate empty project or folder, never the main project.
- Unity packages can run editor scripts on import (`InitializeOnLoad`); Unreal plugins ship binaries. Never import packages directly into the main project; extract in quarantine and keep only meshes/textures/audio.
- Open .blend files with `blender --disable-autoexec` (embedded Python can run on open).
- **Clean intermediate**: plain FBX, glTF or PNG only; import only that into the real project.
- **Licences**: Fab and Unity licences differ; some forbid AI training or redistribution in source form. Fab/Epic content can be engine-restricted (`engine_restricted`).

## allowed_platforms
Steam-store assets: check licence for redistribution and engine limits. They go to Roblox only if the licence allows it.

## Export
Only the clean intermediate (FBX / glTF / PNG / WAV) enters the real project.

## QA thresholds
Intermediate contains no scripts, binaries or editor hooks; licence snapshot present; registry row complete.

## Compliance
Steam requires declaring AI-generated content (pre-generated and live): produce the AI disclosure export from the registry. Unstated AI status -> `unknown`. Pure AI output copyright uncertainty -> risk register.

## Money asks
Paid asset packs, paid LFS if binaries grow. Log in `~/.ai-usage/money-asks.md`.
