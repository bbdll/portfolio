# Creator Store asset policy (Yiğit, 15 Dec 2026, v2 — whitelist rebuild)

Free Roblox Creator Store assets are allowed when genuinely useful. Scan widely (even a 1% chance of usefulness is worth a look), but follow every rule below. Free only, never spend Robux; prefer Roblox-made or verified, highly rated creators.

0. **Candidates list, no download.** Keep `docs/asset-candidates.md` (URL, thumbnail URL, why). Import only when a real task needs the asset.
1. **Licence and IP first.** Reject ripped franchise or game assets, look-alike characters, logos. Check audio rights (Roblox audio privacy).
2. **Quarantine.** Import only into a separate quarantine place or file (`quarantine/`), never into the game place.
3. **Whitelist rebuild.** `lune run tools/rebuild_asset <in> <out>` parses the file and rebuilds ONLY whitelisted classes — Part, MeshPart, SurfaceAppearance, Decal, Texture, Attachment, SpecialMesh, WeldConstraint (both parts inside the model), Sound, ParticleEmitter — with a safe property whitelist into a fresh model. Nothing else comes across (no scripts, no PackageLinks, no unknown classes). `lune run tools/scan_asset <file>` (blacklist scan) only produces a report, saved to `docs/asset-scans/<id>.txt`. If the scan finds malware, reject the asset AND everything else from that author.
4. **No PackageLinks, no plugins.** Remove PackageLinks. Never install free plugins.
5. **Re-upload.** Re-upload the cleaned mesh and texture under our account where the terms allow, and record the new id.
6. **Style fit.** Fit the stud art style (docs/map-design-research.md) or restyle with our materials under a time cap (30 min); if restyling would take longer, model it ourselves.
7. **Registry.** Every asset gets a row in `docs/asset-registry.csv`: asset_id, intake_stage, source_url, author, download_date, ip_risk, scan_report_path, whitelist_rebuilt, packagelink_removed, reupload_id, restyle_minutes, reject_reason.
8. **Commit gate.** Commit only after a whitelist rebuild, a saved scan report and a registry row; the batch review job checks them.

