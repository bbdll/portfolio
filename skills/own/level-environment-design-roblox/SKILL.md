---
name: level-environment-design-roblox
description: Use when designing game environments, maps, zones, lobbies, hubs, lakes, or worlds in Roblox: layout principles, player flow, landmarks, lighting and colour, performance (StreamingEnabled, part count), and kit-bashing workflow.
---

# Level and environment design (Roblox)

## Principles
- **Readable first**: the playable thing (lake edge, throw spot, aquarium) is the brightest, most saturated area; surroundings muted.
- **Landmarks and flow**: every zone has a silhouette landmark visible from spawn; paths curve into the next zone; no dead ends without a reward.
- **Hub**: spawn -> core action within 5 s walk; shops, aquarium, leaderboard around, nothing blocking. Keep hub small (cluttered lobbies are a top complaint).
- **Zone progression**: each new zone changes palette, music, creature set and visual silhouette so progress feels like travel.
- **Verticality and distance**: use 3 layers: foreground detail, mid gameplay, background skyline.
- **Social space**: benches, photo spots, a plaza where announcements are seen.

## Zone spec template
Name, theme/palette (5 hex), creature families, hazards or modifiers, music loop, ambient SFX, landmark, unlock cost, expected time-to-unlock, thumbnail shot location.

## Visual setup
- Lighting: `Lighting.Technology = Future` or `ShadowMap` for mobile compat; limited `ColorCorrection`, subtle `Atmosphere`, `Bloom` minimal; `Lighting.Brightness` and `EnvironmentDiffuseScale` tuned for pixel sprites.
- Materials: keep `Material.Plastic` or custom textures with flat colours for a stylised look; reduce material variety.
- Water: use Terrain water or a custom plane with texture; keep reflections off on mobile.

## Performance
- `Workspace.StreamingEnabled = true` with `StreamingMinRadius` tuned; model zones as streamable models.
- Part budget: target < 15K parts visible; use MeshParts/unions sparingly, `CanCollide=false` and `CanQuery=false` for decoration, `CastShadow=false` for small items, `Anchored=true`.
- Merge static decoration into few MeshParts (Blender) with atlas textures.
- Lighting: avoid many PointLights; use baked-look materials.

## Workflow
Greybox in blocks -> playtest flow -> kit-bash with modular pieces -> pass for lighting -> pass for performance (MicroProfiler) -> pass for thumbnail shots. Keep zones as separate Rojo-managed models or place files; do not hand-edit ones synced by Rojo.

## Scripted map builds and review (vault, 2026-12-16)
- Brief first: game + layout archetype, size, spawn point and facing, ONE hero/landmark visible from spawn, 3-5 districts or play areas, path network, palette (3-5 bases + 2-4 accents), look (time of day, sky, haze), and a "not this" list. Define the palette sheet before building.
- Build macro to micro: layout and primary forms -> composition -> medium props -> small detail; judge each pass before the next. Reserve the spawn-to-landmark vista before scattering.
- One height function drives both the ground and placement; ground props by the lowest point of their footprint (sink slightly), never the centre height.
- Placement review: no prop buried in rocks/other props, none floating above its surface, water has a bed and sits below banks, foliage non-colliding, paths not blocked, keep a buffer at cliff feet.
- Detail without triangles: put small detail in painted atlas/normal maps, model only what changes the silhouette; bevels 1 segment; low-poly cylinders on small props; spend triangles on heroes, stations and the spawn view; cheaper variants for far/repeated scatter; delete unseen faces.
- Buildings read as built: doorways/windows cut and recessed with frames (never painted on); three bands (roof, walls, base); scale in studs (characters ~5-6 studs, doors >= 8 tall).
- Review loop: top-down annotated plan + spawn-eye, overview, per-district and close-up renders; keep a small bug gallery of before/after fixes; iterate until the checklist passes.
- Blender work follows the headless rule in `3d-asset-pipeline` (one bpy script, `blender -b -P`).
- Sources: Roblox Dev Vault (~/Documents/Roblox-dev-Academy: Roblox dev Academy + Millionaires Club + AI Maxing archives) and LihFolk Vault V2 (~/ai-skills/v2-vault/LihFolk Vault V2, CC BY 4.0, credit "LihFolk Vault V2"), read 2026-12-16. Rules paraphrased.

## Checklist
Spawn safe, no soft-locks, edges blocked, collisions simple, landmarks visible, mobile FPS >= 30 in busiest view, memory stable after 10 zone switches.
