# 3d-asset-pipeline: Roblox

## Sources
Creator Hub docs on meshes, MeshParts, SurfaceAppearance, MaterialVariants, skinned meshes, performance (fetch live).

## Metrics
Client memory per place, unique texture and mesh counts, instance count, triangle count, first-join time to playable, RemoteEvent rate.

## Budgets
- Low-end mobile is the default target. Mobile kills come from memory (crashes), not only lag.
- MeshPart cap: 20k triangles per mesh (verify in current docs). The real target is the mobile budget, far below the cap. Collision geometry is a separate cost.
- Skinned MeshParts: bone-count budget per creature [EST until profiled].
- Texture size maximum: verify in current docs; downscale automatically.
- Budgets per place for triangles, client memory, texture memory, instance count: [EST] until profiled on the reference phone.

Perf rules:
Reuse the same MeshIds/textures so the engine instances them; few unique materials; avoid unions; CollisionFidelity Box or Hull unless precise collision is needed; CanCollide/CanTouch/CanQuery off where unused; CastShadow off on small parts; streaming enabled and designed around (streaming radius budget); preload only essentials for first join.

## Export
Preset `export_roblox`: stud conversion from metres (about 0.28 m per stud per Roblox avatar scale; verify in current docs and store in the preset), axis/orientation, pivot, FBX, tri cap with auto-split or reject, texture downscale, naming convention.
- Use built-in automatic mesh LOD (RenderFidelity Automatic) rather than hand LODs; verify current behaviour.
- Skinned MeshParts (FBX with bones) are the path for custom creatures; run the deformation test. Decide R15 vs custom rigs per project.
- SurfaceAppearance (PBR, needs a MeshPart): hero props only; costs memory per unique texture set; runtime scripting of its properties is limited (verify before designing effects on it); set AlphaMode on purpose.
- MaterialVariants for tiling surfaces and the stud style; cheaper than unique textures.

## QA thresholds
Lune QA script on .rbxm/.rbxl: triangle budget, collision settings, flags, texture sizes, MeshId reuse ratio, naming, leftover scripts or PackageLinks. Same QA core, Roblox thresholds.
Test at the lowest graphics quality on one real low-end Android reference phone with MicroProfiler and the Developer Console memory view (`project-risk-and-money` needs table, row 2).

Upload:
Bulk upload via Open Cloud from a Grok script; API key in the vault, never in the repo. Uploads go through moderation: registry `upload_id`, `moderation_status`.

## Compliance
Uploaded meshes/textures go through moderation; no ripped IP; Creator Store assets are Roblox-only (`asset-intake-and-registry`).

UGC / avatar items (off by default):
Only if a design needs them: cages, attachments, accessory triangle limits (verify in current docs). Upload/publish fees in Robux = money ask.

## Money asks
UGC fees, paid retopo/3D tools, image-to-3D credits, reference phone if none exists. Log in `~/.ai-usage/money-asks.md`.
