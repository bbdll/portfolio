# Icon and thumbnail — approved design ref (Grok review of the dot output, 2026-12-15)
Advisory. GDD §9.2 and docs/growth/icon-thumbnail-briefs.md win on conflict. Staging cameras and creature ids are in the growth shot list. Boxes are [x0,y0→x1,y1] px, top-left origin.

## Rules for every shot
- Real in-game art, original meshes, ShadowMap. Hide CoreGui, player list, HUD, Studio chrome.
- Bottom 15% clear of key subjects: y ≤ 435 (512) / y ≤ 918 (1920×1080).
- Icon master 1920×1080; the centre square x 420–1499 is cropped and scaled to 512. Keep icon beats inside it.
- Text: one block, ≤ 4 words or one numeric token, Press Start 2P white, stroke #1A1423 8 px (512) / 14 px (1920); upper third; top inset ≥ 32 / 72, sides ≥ 48. Allowed strings: "×12", "CHAIN 14!", "MYTHIC!", "VISIT A GLOWING TANK". I2 and I3 have no text.
- No slot machines, reels, wheels, coin rain, crates, eggs, "1 in" text, fake UI, fake names, ratings. Avoid the phrase "Skip Stones to Summon Creatures".
- PNG sRGB, thumbnail < 3 MB. File names as in the growth plan: icon-I1.png, icon-I1-1920.png, thumb-T1.png, thumb-T1-512.png, etc.

## Icons (512×512)
| ID | Composition | Camera | Small-size fix |
|---|---|---|---|
| I1 | Eye [272,250→432,380]; stone [100,171→255,226]; 4 rings arc x 80–420 / y 240–290; "×12" at (54,38), cap height 12–14% | Pebble Pond, 14–18 studs, +6°, low side | Keep dark pupil; ≥ 24 px between stone and eye; at 64 px eye, stone and ×12 separate |
| I2 | Avatar [84,187→222,417]; Borealis Wyrm [251,95→443,337], face ~(352,162); no text | Glacier Mirror night, 23–30 studs, +10°, rear ¾ | Pale ice behind arm, dark gap around Wyrm, ≥ 24 px between silhouettes |
| I3 | Tank [64,153→449,412]; Rainbow Pondlight Koi [101,230→252,341]; Shadow Moonveil Manta [276,206→419,335]; stone glint (255,106) | Pebble Pond, 15–22 studs, +8°, yaw 12–18° off glass | 24 px air between bodies; thin purple Manta rim; glare off faces |

## Thumbnails (1920×1080)
| ID | Composition | Camera | Small-size fix |
|---|---|---|---|
| T1 | Track [454,445→1454,785]; stone near (1100,525); 14 white Perfect rings 60–75 px apart; "CHAIN 14!" at (525,80), cap 7–9% | Mistwood Lake Clear (no fog), 28–45 studs, +5°, side | All 14 rings visible and countable; rhythm + counter read on phone |
| T2 | Willowisp Serpent [725,230→1245,790], face ~(960,350); splash y 775–905; 3 avatars at x 550 / 1280 / 1400, height 22–27%; "MYTHIC!" at (525,72), cap 8–10% | Pebble Pond (id 109), 22–30 studs, +10°, front ¾ | Heads below text and separated from the serpent; water-white splash + thin Mythic accent; no name or odds |
| T3 | Tank [500,250→1410,830]; 2–3 catches x 660–1260 / y 375–685; visitor faces y 660–730; Shell trophies y 795–875; "VISIT A GLOWING TANK" at (525,72), cap 5–6% per line | Pebble Pond plots, 24–35 studs, +8°, yaw 15° | Offset heads from creatures; group trophies; one bright and one dark catch |

## Extra proposals (not beta replacements)
- Hub landmark crop, later icon challenger once the asset exists: stone, 3 arches and eye kept separate; square [94,48→418,415]; front ¾, 75–95 studs, +5–10°; physical title only. I1 keeps its 4 gameplay rings.
- Blood Moon variant of T2 (W3, only if playable): same boxes, moon against open sky x ≈ 1300, narrow red accent, overlay "BLOOD MOON" per growth plan, no gore.

## Readability checks
- Downscale: 512 → 150 → 64 px; wide → 512 / 150 / 64 px width and 320×180, 160×90 phone proofs.
- At 64: ≥ 3 px air and ≥ 1 px rim on key silhouettes; hero/background greyscale difference ≥ 20/100; text contrast ≥ 4.5:1.
- ≤ 3 competing hue families; Rainbow, aurora and Blood Moon confined to one accent region; rarity colours as thin marks; vivid accent coverage ≤ 10% (proposal). Do not apply a global saturation grade that recolours the palette.
- Glance test (proposal): ≥ 4/5 reviewers name the subject or action in a 2 s phone glance.

## Lighting and palette
Pebble Pond ClockTime 14 / Brightness 2.5: grass #6CCB4A / #7FD657, path #C9A06A, dock #B07A45 / #8A5A32, water #3FB6D9. Mistwood 17.2 / 1.6: moss #3F6B4A / #35593E, water #1F4A55. Glacier 20.5 / 1.8: snow #E8F1F8 / #C9D9EA, ice #9FD3EE / #7FBDE0, water #6FC3E6. Walls #F1E3C4, roofs #D8654A, glass #BFE9F2.

## A/B plan
1. Tue 29 Dec 2026: baseline I1 + T1–T3; thumbnails in free Home personalisation.
2. Next weeks: icon I2 vs I1, then I3 vs winner, one icon swap per 7 days; thumbnails, title and onboarding frozen on icon weeks.
3. W3: Blood Moon thumbnail swaps one slot; icon frozen. Later lake releases refresh one slot.
4. Pass: play-through ≥ +20% vs first creative and above incumbent; first-play bounce < 60 s ≤ 15%; bounce 61–180 s ≤ 12%. Sample ≥ 7 days and several thousand impressions (proposal ≥ 3,000 per arm). Fail or inconclusive: keep incumbent. No paid ad tests.
5. Log: asset/rev, dates, locale, active set, changed variable, impressions, plays, both bounce buckets, lift, confounds, decision.
