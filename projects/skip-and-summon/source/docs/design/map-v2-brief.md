# Map v2 layout brief (draft for critique) — Skip and Summon

Owner ask (Yiğit): the pond much bigger; distinct regions; the whole map more spacious and open; aquariums/tanks much bigger. "Think it through better."

## Current map (measured from tools/world, studs)
- One hub at X=0: Pebble Pond water is a part 140 wide x 150 long, Z 0..150. Meadow 180 x 80 behind the docks (Z -70..10). Far shore Z 150..190.
- 8 plots in one straight row, pitch 14 (dock X -49..49). Each tank is an 8 x 8 x 8 glass house 10 studs behind its dock. Houses are 6 studs apart.
- Path 150 x 16 at Z -46. Shop, 3 stalls, 4 leaderboards, event board and 3 travel gates all packed along Z -39..-50.
- Mistwood Lake sits at X=2500 and Glacier Mirror at X=5000: separate strips the player never walks to. Travel only changes the lake id; lighting/audio/fog switch, the character stays on the hub dock, and the stone is drawn from the hub dock along +Z for the lake length (150 / 350 / 650). So Mistwood and Glacier throws fly past the 150-stud pond onto the far shore and beyond.
- Hub 987 / 1000 parts (mobile cap). Map 1,865 parts. StreamingEnabled on; hub Persistent, lakes Atomic.

## Proposed layout v2 (top-down, 1 char ~ 20 studs in X, ~ 20 in Z; +Z up = throw direction)

~~~
  X:  -700      -400      -100        0       +100      +400      +700
Z
760 +--------------------------------------------------------------------+
    |            FFFFFFFFFFFFFFFFFFFF  [LANDMARK]  IIIIIIIIIIIIIIIIIIII  |
700 |          FF  MISTWOOD   FF     ~~~~~~~~~~~~~~     GG  GLACIER  GG  |
    |         FF  pine ridge  F    ~~              ~~    G ice cliffs G  |
640 |         F   lanterns     F   ~     SHORE      ~     G  crystals  G  |
    |         F   shrine       F   ~   zone >=665  ~      G            G  |
560 |         FF               F   ~                ~     GG           GG |
    |          FF   foggy      F   ~    FAR zone    ~      GG  snow   GG |
480 |       [Mistwood entrance]~   ~   (gold buoys) ~    ~[Glacier entrance]
    |          boardwalk        ~  ~                ~   ~  ice bridge    |
380 |         F   dark water    F  ~                ~     G            G  |
    |         F   lily-less     F  ~    MID zone    ~     G            G  |
280 |          FF  mistwood     F  ~   (blue buoys) ~      GG          GG |
    |            FFF         FF    ~                ~        GGG    GGG  |
180 |               FFFFFFFFF      ~~              ~~           IIIIII   |
    |        reeds   lilies     pebble banks  ~~      ~~   pebble banks  |
100 |                              ~    NEAR zone   ~                    |
    |                              ~   (white buoys)~                    |
 20 |     [west boardwalk]  ~~~~~~~ dock line Z=0 ~~~~~~~  [east boardwalk]
  0 +----=======+=======+=======+=======+=======+=======+=======+=======-+
    |    | P1   | P2   | P3   | P4   | P5   | P6   | P7   | P8   |      |  docks + big tanks
-40 |    |tank  |tank  |tank  |tank  |tank  |tank  |tank  |tank  |      |  pitch 28
    |    +------+------+------+------+------+------+------+------+      |
-60 |  ===================== promenade (24 wide) ======================  |
    |                                                                    |
-90 |   [Mistwood gate]   [boards x4] [event board]   [Glacier gate]     |  HUB PLAZA (open)
    |        shop building + 3 stalls        benches, flower beds        |
-130|  ===================== back lawn / spawn vista ===================  |
-160+--------------------------------------------------------------------+
~~~

Scale notes:
- Pond water: from 140 x 150 (21,000 sq studs) to about 300 wide x 700 long (210,000 sq studs, ~10x). Length 700 covers Glacier's 650-stud max throw plus the shore zone, so every lake's throw lands on water.
- Skipping lanes: 8 lanes at pitch 28 (dock X -98..98), each lane 28 wide, plus ~50 studs of open water each side.
- Plots: pitch 14 -> 28. Tank glass 8x8 -> 16x16 footprint, taller (roof peak ~20) so Huges read from far away. Dock 16 wide x 20 long.
- Zones: hub plaza + plot row (south), Pebble Pond (centre, sunny, pebbles, lilies, reeds), Mistwood (west shore: fog, dark wood, lanterns, shrine), Glacier (east shore: ice cliffs, snow, crystals, aurora). Each has its own ground palette, props, water tint near its shore, entrance (boardwalk/bridge + sign), ambient sound hook, and client-side lighting blend by player position.
- Sightlines: from any dock, looking +Z: open water, buoy rings, landmark on the far shore centre. Looking left/right: Mistwood pines and lanterns / Glacier cliffs and crystals as distant silhouettes. Looking back -Z: own big tank, promenade, plaza.
- The old Mistwood/Glacier strips at X=2500/5000 are replaced by the shore regions (their docks are unused: throws start at the hub dock).

## What popular Roblox sims/tycoons do well (from docs/map-design-research.md)
- One readable line from home to the goal, goal visible ahead (Steal an Egg corridor): here the throw line +Z toward the landmark.
- Home base, income and first action in one spot: spawn on own dock facing water, tank behind.
- Visible gates with the unlock requirement written on them.
- Big creatures as landmarks and flex objects: bigger tanks make Huge creatures read from other plots.
- Consistent studded material language across zones.
- Not copied: PvP/steal, long corridors, speed gates.

## Constraints
- Stud style (studded Plastic, trim bands, chunky blocks, big sign letters). Palette per GDD §6.1.
- Mobile: hub <= 1000 parts target (may need a small raise if tanks grow; report), map < 15,000. Prefer few large parts, instancing later through 3D kit.
- All map props become 3D kit models later (art/models/env). Build props as placeholders behind one prop-placement layer (anchors with prop id + zone).
- Keep names the client/server read: Plots/PlotN/DockSpawn, TankOrigin, VisitPoint, DecorSpot1-6, PlotSign, IncomeBadge, UpgradeSign, Travel_* gates, boards, HubLandmark.
- Lake lengths and zone studs (Lakes.luau) stay: gameplay balance unchanged; only the world grows to fit them.

## Questions for critique
1. Is the pond size/shape right, or should it be rounder/wider?
2. Are west/east shore regions the best way to make Mistwood and Glacier distinct, given throws always go +Z from the hub docks?
3. Plot pitch 28 and 16x16 tanks: big enough, too big, spacing ok?
4. Hub plaza depth and promenade: spacious enough without long walks?
5. Anything that will read badly on mobile or cost too many parts?
