# Hub and world set dressing — approved design ref (advisory; GDD §6.1, §11.6, STUDIO_TODO and world-lighting-approved.md win; Grok review of the dot output, 2026-12-15)
Advisory; GDD §6.1, §11.6, STUDIO_TODO and world-lighting-approved.md (D4) win. Maps to tools/world (pebble.luau, wild.luau, kits.luau), Workspace.Map. All new placements and counts are proposals. Kit sizes, lighting and water stay as in D4.

## Landmark placement (proposal)
- Footprint centre (0, ground Y, 174) on the far shore, front facing −Z toward the pond, so players see it from the dock noses across the water. Assembly 39.6 W × 27.96 D × 50.55 H; bounds about X ±19.8, Z 160–188, inside the Z 192 edge wall and beyond the Shore buoy (Z 148).
- Clear apron about X ±26, Z 154–192. Move only the far-shore trees (Z 168) whose footprint overlaps; keep the vistas at X ±40.
- Remove the old SkipDisplay stone (0, 7, 75) and its beam (Z 110): they sit on the water in the throw lane. No mini copies of the landmark motif.
- Shop (0, −39), gates (±22, −39), boards (Z −50), return arch (0, −46) stay. Check from all 4 docks that the eye and title are visible and the Golden Tide gauge (0, 5, 6) does not block them; any gauge move needs separate approval.
- Verify ground Y, Shore clearance and the back wall before locking. Thumbnail framing stays with the D3 ref.

## Kit additions (W × D × H studs; studded Plastic, ≤ 3 existing MaterialVariants)
| Area | Piece | Size / units × parts | Colours | Role / placement |
|---|---|---|---|---|
| Hub | flat stones / flowers | 2 × 1.5 × 0.25 / 1 × 1 × 0.75; 12 + 8 × 2 | #C9A06A / #7FD657 | small; grass seams outside paths |
| Plots | bucket + rope coil | 1.5 × 1.5 × 1.2 / 1 × 1 × 0.3; 8 sets × 4 | #B07A45 / #8A5A32 | small; outer fence corners, not tank fronts |
| Shop | open boxes (empty) | 2 × 1.5 × 1; 4 × 3 | #B07A45 / #C9A06A | small; outer bay walls |
| Pebble banks | pebbles / reed tufts | 1 × 0.7 × 0.5 / 0.8 × 0.8 × 2; 18 + 4 × 4 | #C9A06A / #7FD657 | small–medium; side banks behind reeds, lily pads outside the lane |
| Far shore | shelf rocks | 4 × 2 × 1.5; 6 × 2 | #5C6B7A / #6F7F95 | medium; flank vistas, outside the apron |
| Mistwood | stumps / moss mounds | 2 × 2 × 1.5 / 3 × 2 × 0.6; 8 × 2 + 12 | #6B5544 / #35593E | small–medium; beyond the shrine approach and lantern rows |
| Mistwood | pine skirts | 5 × 4 × 2; 8 × 2 | #3F6B4A / #35593E | medium; at outer pines, shrine outline kept |
| Glacier | snow patches / ice wedges | 3 × 2 × 0.8 / 4 × 2 × 2; 12 + 12 × 2 | #E8F1F8 / #C9D9EA / #9FD3EE | small–medium; cliff feet, not the dock lip |
| Glacier | cliff step blocks | 8 × 6 × 5; 6 × 3 | #9FD3EE / #7FBDE0 | medium; cliff toes at X ±58, off the water |
Reuse existing fences, benches, lantern posts, trees, logs, drifts and crystals; no new Neon or lights.

## Placement rules
- Clusters of 2–5 (prefer 3 or 5). Spacing: small 1–3, medium 3–7, tall 12–22 studs; gaps between clusters 8–14. Balance the two sides, offset groups; loose props yaw ±10–20°; signs, buoys and gates stay fixed.
- Keep clear: dock tops, the throw lane to the Shore buoys, shop bays, gates, boards, paths and the landmark sightline from the docks. Dock setback 0–6 empty, 6–14 low props only. Loose props ≥ 2 and tall props ≥ 6 studs from paths.
- Decorative props CanCollide false (benches excepted); never hide signs, buoys or the HUD.
- Clusters per 10 × 10 studs: plots 1, verges 0.5, lawn 0.25; Pebble banks and far shore 0.5 outside the apron; Mistwood outer moss 1, shrine area 0.25; Glacier open snow 0.25, cliff feet 0.5.

## Composition, colour, value
- Spawn view: low dock → water and buoy rhythm → stepped banks → tall tree and vista flanks, with a sky gap around the landmark eye.
- Layer ground detail → medium props → tall silhouettes. Fill empty lawn, moss and snow with broad second-value patches, not scattered confetti.
- Props that must read as shapes: value gap ≥ 20/100 from the ground. Warm wood on grass, lighter log ends on moss, blue-grey shadows on snow. Broad ground patches may be subtler.
- No prop recolour during weather, Golden Tide or Blood Moon (D4). Rarity colours stay out of scenery; gold only on small markers and the landmark trim.
- Motion: optional small sway on one lily flower (yaw ±6°, 3,200 ms) and reed tips (lean ±4°, 2,400 ms) outside the lane; static on low-end. Mistwood mist stays the only environment emitter (rate 4).

## Mobile budget (proposals)
| Area | Added parts / tris | D4 cap |
|---|---|---|
| Hub incl. plots | ≤ 90 / ≤ 14k incl. landmark (12 meshes, 7,912 tris), counted once | ≤ 1,000 / ≤ 170k |
| Pebble water + shore | ≤ 60 / ≤ 5k | ≤ 350 / ≤ 45k |
| Mistwood | ≤ 55 / ≤ 6k | ≤ 650 / ≤ 95k |
| Glacier | ≤ 60 / ≤ 8k | ≤ 700 / ≤ 115k |
Use the lesser of the allowance and measured headroom. CastShadow false on small props, trim and letters; no stacked transparency. StreamingEnabled; group dressing so distant clusters simplify together. Low-end: halve small clusters, reduce Bloom and aurora first, never core markers.
Check: count parts and tris before and after at spawn, the outer docks and lake arrivals; MicroProfiler on a mid phone for cold join and busy throws. Active view ≤ 2,000 parts / ≤ 450k tris, < 15,000 visible parts, 60 FPS mid / ≥ 30 low, ≤ 900 MB.

## Priority (impact / cost)
1 landmark placement H/M · 2 clear apron and sightlines H/S · 3 flank with existing trees H/S · 4 clear service fronts H/S · 5 plot clusters M/S · 6 bank rhythm M/S · 7 shrine feet M/S · 8 cliff toes M/M · 9 broad value patches M/S · 10 small sway L/S.

## Avoid
Mirrored clutter, props in the throw lane or on docks, hidden collision, large Neon, scary art, fake urgency, reels, wheels, slots, coin rain or fountains, loot crates, jackpot cues.
