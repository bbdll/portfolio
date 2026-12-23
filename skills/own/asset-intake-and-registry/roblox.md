# asset-intake-and-registry: Roblox

## Sources
Creator Store listings and their licence/terms (snapshot at download), Creator Hub docs on asset permissions, packages and moderation (fetch live).

## Metrics
Candidates found, candidates promoted, approved vs rejected (with reject reasons), restyle minutes per asset.

## Budgets
Restyle time cap per asset [EST: set per project]; over the cap -> make it ourselves.

## Gate specifics
- **Quarantine**: a separate empty place, opened only by scripts.
- **Whitelist rebuild**: Grok parses the .rbxm with Lune and rebuilds only whitelisted classes into a fresh model: Part/MeshPart and basic parts, SurfaceAppearance, Decal, Texture, Attachment, materials, SpecialMesh-like visual classes; sounds as audio only. Scripts (Script, LocalScript, ModuleScript), RemoteEvents/Functions, BindableEvents, and unknown classes never come across. Keep the scan report as a record.
- **PackageLinks**: remove every one so the asset can't auto-update and inject content later (`packagelink_removed`).
- **Plugins**: never install free plugins.
- **Re-upload**: cleaned mesh/texture re-uploaded under our account where terms allow; record `reupload_id`. Assets owned by others can be moderated or deleted later.
- **Ripped IP**: common on the Creator Store; reject.
- **Back-audit**: one-time pass over free assets already in the live place; nothing stays unless it has a whitelist rebuild on record.

## allowed_platforms
Creator Store assets are licensed for use on Roblox: `allowed_platforms=roblox`. Fab/Unity assets go to Roblox only if their licence allows it.

## Export
Only the clean intermediate (FBX / glTF / PNG / WAV) enters the real project.

## QA thresholds
Rebuilt model contains only whitelisted classes (Lune check); zero scripts; zero PackageLinks; registry row complete.

## Compliance
Uploaded assets pass Roblox moderation (`moderation_status`); audio privacy/permissions checked; no ripped IP.

## Money asks
None by default. Paid assets or paid plugins are asks.
