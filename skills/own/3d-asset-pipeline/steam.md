# 3d-asset-pipeline: Steam

## Sources
Steamworks docs (Steam Deck compatibility review), Steam Hardware Survey (fetch live), chosen engine's docs after the engine decision.

## Metrics
FPS (1% lows), frame time, draw calls, triangles, VRAM and texture memory, overdraw, load time.

## Budgets
Placeholder targets, finalised after the engine choice:
- Steam Deck Verified as a goal from day one.
- Draw calls about 1-2k per frame [EST].
- 1080p60 on GTX 1060-class hardware [EST]; Steam Deck 30+ FPS [EST].
- Min spec derived from the Steam Hardware Survey.
- VRAM, texture memory and overdraw budgets per scene [EST until profiled].
- Real measurements need a min-spec PC or Steam Deck (`project-risk-and-money` needs table, row 2).

## Export
Preset `export_steam`: metres, engine axis convention, FBX/glTF, LOD chain (LOD0..n), texture sizes and compression per engine, naming convention. Engine import settings only after the engine is chosen.

## QA thresholds
Core QA script + LOD checks (silhouette and tris per LOD), texture memory per scene, deformation test for animated assets. Profile on min-spec hardware at target resolution.

## Compliance
Steam AI content disclosure per asset (from `asset-intake-and-registry`); store/capsule art rules in `platform-market-research/steam.md`.

## Money asks
Steam Direct fee, Git LFS paid tiers, Quad Remesher, paid AI 3D credits, commissions, min-spec PC / Steam Deck. Log in `~/.ai-usage/money-asks.md`.
