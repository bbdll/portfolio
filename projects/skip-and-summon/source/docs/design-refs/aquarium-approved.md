# Aquarium tank visuals — approved design ref (advisory; GDD §4, §6.1, §14.9 and world-lighting-approved.md / set-dressing-approved.md win; Grok review of the dot output, 2026-12-15)
Advisory. Maps to tools/world/pebble.luau (plots, TankOrigin, VisitPoint, DecorSpots), Controllers/AquariumController.luau, Util/AquariumLod.luau. P = proposal.

## Framing and interior
- Tank glass outer 8 × 8 × 8, 4 panes #BFE9F2 at Transparency 0.6, centre Z −28, pond face Z −24; roof opening ≥ 4 × 4; house walls #F1E3C4, roofs #D8654A.
- Frame (P): base 0.55 high, posts 0.22 #8A5A32, rim 0.28 #B07A45, no crossbars; studded Plastic.
- Views: from the dock the glass rectangle and roof read first; from VisitPoint (x, 1.1, −20) a near head-on view (P, about 0–12° off-axis); from neighbouring docks the rim and any Huge silhouette. Never force the camera.
- Signs: "{DisplayName}'s Aquarium", income badge "+1.3K/s", upgrade sign; keep them out of the roof opening.
- Interior (P): no extra water or alpha inside. Opaque floor about 0.12 thick #5F989E; matte backing #647F88 with a lower band #7C959A so pale Glacier and dark Mistwood creatures both separate. Avoid stacked transparency.

## Lighting
ShadowMap, no PointLight; creature Glow only on existing trims, bulbs and hearts; trim < 1 stud casts no shadow. Night Light, if shown: static #FFE2AA trim, no light object (P). Events inherit world lighting; no prop recolour (D8).

## Slots and placement
- Logical slots: 6 at start, up to 24 with coins, 30 with the +6 Slots pass. Keep inventory slot indices unchanged.
- Problem: the code grid (6 columns × 3.2 studs) spans 16 studs, wider than the 8-stud tank; large and Huge creatures also exceed one cell.
- Display poses (P): fit creatures inside the glass with separate display positions. Use tighter columns across the inner width, staggered heights and alternating depth rows, for example rows at Z +1.0 / −1.0 stepping up about 1.25 studs per row as the cap grows 6 → 12 → 18 → 24 → 30.
- Keep rarity size readable: do not shrink creatures to fit by default. If a layout still overlaps, first tune row heights in 0.1-stud steps; shrink uniformly only as a last resort and never so far that the silhouette or eyes fail at phone size. Huge stays ×2 relative to its base.
- Face the dock at about ±10° yaw, eyes clear. Idle drift ≤ 0.05 studs until D14 motion is enabled.
- Huge: raise one Huge (owner pick, else first Huge slot) through the roof opening with about 0.3-stud edge clearance, crest above the 11-stud roof peak; other Huge use the normal display pose with a Huge tag in inspect. Check the real opening against the meshes.
- Check all silhouettes from phone eye height; rear rows must not cover nearer faces.

## Density, floats, decor
- "+N" floats each 1 s per creature, pooled, ≤ 12 visible; Floating Numbers off hides floats only. Stagger by slot (P); keep floats off faces and signs; the income badge shows the total.
- Decor spots (relative to tank centre): (−5.5, 2), (5.5, 2) low pieces ≤ 1.6 high (Reed Clump, Coral Fan); (−5.5, −2), (5.5, −2) taller pieces ≤ 2.5 (Mossy Arch, Ice Pillar, Lantern Post); (0, −5.5) Sunken Rowboat or Golden Anchor; (0, 6) flat pieces ≤ 0.15 high (Pebble Path, Lily Pads) so the front view stays clear. ≤ 2 tall pieces; no lights or emitters. "Decor (3/6) · Style 7". Themes Sunset Lagoon, Midnight Neon, Cozy Cabin swap accents only.

## Inspect, placement, visiting
- Tap-to-inspect (P): 44×44 px target where space allows; pick the nearest creature; next/previous in the panel; static #BFE9F2 outline. Phone: bottom panel in the safe area ≤ 120 px tall; PC: side panel about 240 px wide. Panel #241E33, 2 px #5C4E7A. Shows name, rarity label + colour, mutations/variants, income/s. 120 ms fade, snap with reduced motion. Inspect never edits.
- Owner placement: empty slots show a steady rim + icon in placement mode; tap previews, Confirm commits; swap names the creature returning to the bucket. Full bucket blocks the swap with no side effects.
- Visitors: walk or Go to VisitPoint, read-only; "Give a Shell 🐚" within 30 studs, off the tank edge; highest earned plaque by the sign (10 / 100 / 1,000 / 10,000).

## Empty and full
Empty: visible floor, no floats, small owner hint "Place a creature" (P). Partial: empty-slot marks only in placement mode. Full: no unused slot glow. Full tank + full bucket: no swap until room is made; no sale prompt or urgency.

## Mobile budget (P)
≤ 32 static parts / ≤ 3k tris per tank incl. decor, inside hub ≤ 1,000 parts / ≤ 170k tris. 4 panes, no extra lights or particles. Creatures ≤ 1,500 tris each, ≤ 240 live; full motion < 80 studs, 4 Hz 80–200, hidden > 200. Low-end: cull distant glow and floats first. Test 8 × 30, two Huge, both events, empty to 30 slots, visits and rapid taps.
