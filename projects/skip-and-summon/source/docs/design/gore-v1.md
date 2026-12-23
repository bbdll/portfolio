# Skip and Summon: Gore spec v1 (LOCKED)

Locked 15 Dec 2026. Yiğit approved this amendment on 18 Dec 2026 at 03:10 and chose purple blood at 03:15–03:16 (UTC+3). The dock hook stays off. Further changes require owner approval. See `common/shared/Config/Gore.luau` for rules and `Vfx.luau` for render budgets.

## 0. Framing (honest twist, never a disguise)
- Pitch: **"Cute pond creatures... with a spooky twist."** Cute art style is fine; hiding the content is not. The word "disguise" is banned in docs, store copy and code comments.
- Rating target: **Moderate**. Plan reach on **age-checked 16+**. Select (9–15) is upside only after the Kids & Select evaluation; never design for or market to 9–15. Accept Mild if Roblox assigns it. Never ship anything that reads as Restricted.
- The questionnaire (§9) is answered for the most extreme content a player can see, including the first minute.

## 1. Red lines (from verdict §8; a build that breaks one does not ship)
1. Blood is always stylised purple. No red, dismemberment, wounds, exposed tissue, bones, organs or anatomical debris. Pool only on world surfaces and clear by 5.5 seconds.
2. No abuse or torture of humans, animals or fictional creatures; owned creatures are never hurt; no suffering loops; no lab, vet or butcher framing; no paid item that spawns or feeds prey.
3. Ripplejaw tosses an intact toy-like avatar. No pain cries, limping, drowning or dragging underwater.
4. Only the triggering player sees or hears the effect. The plot owner alone sees tank predation. No PvP grabs or replicated knockback.
5. No limb or accessory detaches. The local double keeps the avatar intact throughout the toss.
6. No gore on UI, icons, thumbnails or store art. No misleading metadata.

## 2. Loop: Skip → Summon → Turn → Defend → Collect
### 2.1 Skip (unchanged)
Two meters, bounces, luck. No gore can fire during the player's own meter timing (from RequestToken until the throw result is shown).

### 2.2 Summon → Turn (true form)
- The creature rises cute. The server rolls a **turn** with server RNG after the catch; the client never decides it.
- Server odds in `Gore.turn` are Common 0, Uncommon 0.25 and Rare and up 0.6. Blood Moon and other active gore surges force 1.0, as do onboarding throws 1 and 3.
- Beat: anticipation squash 120 ms → morph or mesh swap 250–400 ms with a glow rim → hold "TRUE FORM" card tag 0.9–1.2 s → back to cute over 400–600 ms, ending in a blink.
- At morph onset the true-form silhouette sheds purple mist and blocks. At 70% of the hold the jaws snap shut on a wild Spinefry. The prey vanishes into a second burst. Only the temporary effect breaks apart. The collectible returns to its cute form intact.
- Until the v3 models exist, the true form is placeholder geometry built in code: jaw wedges (two dark wedge Parts that hinge open), a ring of white cone "teeth", glow-rim highlight, eye swap (pupils shrink to pin-points). Swapped for the model's TrueForm part set when CreatureModels has it.
- Reveal card shows a small "TRUE FORM" tag; no gore on the card art.

### 2.3 Defend: Ripplejaw (pond hazard)
- **Ripplejaw** is a pond monster, not a collectible and not anyone's pet. It lives only in **Murky Water** zones: parts tagged MurkyWater (CollectionService) placed by the world build, plus a fallback list of boxes in Config (Gore.murkyFallback) used only if no tagged part exists.
- Triggers (server-side only):
  - the player's HumanoidRootPart is inside a Murky Water zone (server polls at 4 Hz with its own positions), chance per second Gore.lurker.zoneChancePerSec (0.12; Blood Moon 0.2);
  - the player's own stone's final splash lands inside a zone (from the server sim), chance Gore.lurker.splashChance (0.35; Blood Moon 0.6).
- Safe areas: the dock spawn pad (radius 14 studs), the skip lane, the hub and every plot. Auto Skip players on the dock are never grabbed.
- Sequence: telegraph 0.8 s (ripples, shadow, rising bubble cue sound) → fend window opens with the telegraph. Player taps the Fend button (or the stone button) when the closing ring hits the mark; 2 hits out of 3 rings inside 1.8 s fends it off.
  - Fend success: Ripplejaw recoils and sinks; reward = coins equal to 30 s of the player's tank income (min 25, max 5,000), capped at 6 rewarded fends per hour; if the currency flag is on, +3 Jawbeads.
  - Fend fail or no taps: **Grab** (§3). No coins, creatures or items are ever lost.
- Cooldowns: at least 40 s between grabs for a player (Blood Moon 25 s), at most 6 grabs per 10 minutes, 5 s full immunity after respawn, none while a throw token is open, none for 20 s after joining (except the onboarding script).

### 2.4 Tanks: predation (ambient) and Jawbeads (flagged)
- Placed creatures that can turn (Rare and up) occasionally turn in the tank and snap at a **Spinefry**: a spiky, glowing, eyeless monster minnow that the pond spawns by itself. Spinefry are never pets, never owned, never sold, never bought and never spawned by a paid item. The wild prey disappears in a purple burst.
- Every 60 s ± 15 s the server picks an eligible hunter per plot and sends Predation only to its owner. Visitors see normal swimming.
- **Jawbeads** (new soft currency, verdict P1-7 says ship it only if retention supports it, so it sits behind Gore.flags.jawbeads = false):
  - earned: 1 per predation tick (max 120 per day), 3 per fend success;
  - spent: spooky cosmetics only (true-form tank glow, ichor colour stone trails) in a later batch; never sold for Robux, never converts to coins, luck or creatures;
  - stored in the profile (§7) from day one so turning the flag on needs no migration.
- No new paid product. No bait. The existing **Lucky Bait** item is a luck timer, does not spawn prey and stays.

### 2.5 Blood Moon
- Keep the name **Blood Moon**: it honestly signals spooky content and matches the Moderate label.
- During a Blood Moon phase every reveal turns, Ripplejaw chances rise and the summon circle glows purple. The blood palette stays fixed.
- Offer rename: "Blood Trail" → **"Ichor Trail"** (violet). "Crimson Tank" and "Eclipse Splash" stay.

## 3. Avatar effects (own avatar only)
Timeline of one grab (ms from grab start; telegraph already done):
| t (ms) | Beat | Spec |
|---|---|---|
| 0 | Snap | The jaws close beside the player. Purple spray, mist and blocks erupt above a water stain. Start the impact beat in §5. |
| 95–300 | Lift | Lift the local double about 6 studs. |
| 300 | Toss | Launch toward the dock at 48 studs/s horizontally and 16 studs/s upward. Blend the joints into a ragdoll over 80–120 ms. |
| 1200 | Settle | Stop the toss. Keep the avatar intact. |
| 1500 | Respawn | The server returns the player to the dock. Discard the double and restore local visibility. Immunity lasts 5 seconds. |

The server sends the start time and seed only to the target. The client uses a script-free double with collisions off. Only the double receives impulses and socket constraints. The server still controls the real player's position on respawn. The double never changes health or inventory.

## 4. First 60 seconds (proposed script, parked under §4.1)
Builds on GDD §1; funnel steps unchanged. The hook is skippable only after it has played and never blocks input for more than 2 s. Respects reduced motion and reduced flashes. Server flag Gore.HookSeen stops it replaying.
| Time | Beat |
|---|---|
| 0–2 s | Spawn on the dock, stone in hand, pastel pond. Hand pointer + "Tap when the bar is in the green!". No popup. |
| ~4 s | Throw 1 (assisted 6–8 skips, rising pitch). |
| 7–9 s | Splash; **Bubble Toad** rises smiling; hold the cute beat 1 s. |
| 9–10.5 s | **Turn**. The throat mouth opens. Monochrome impact, purple spray, chomp and “TRUE FORM” tag. |
| 10.5–12 s | A Spinefry leaps from the splash. The toad snaps it up in a purple burst, relaxes and blinks. |
| ~12 s | Place in Aquarium prompt (unchanged); +150 Welcome Splash. |
| 13–15 s | Toad cute in the tank; one toothy yawn (mouth opens 0.5 s, closes). |
| 15–24 s | Throw 2: a Common, cute, no turn (contrast). |
| 25–34 s | Throw 3: guaranteed Rare **Dewfin Axolotl**, slow-mo teaser, **forced turn** (gill tendrils + petal face). |
| 35–42 s | **Parked avatar beat**. Telegraph, grab, toss, purple spray and dock return. No loss. |
| 42–50 s | Shop prompt, first stone purchase (unchanged). |
| 50–60 s | Throw 4 with the new stone; Next-goal pill. Creature gore and avatar gore both seen. |
Server triggers: turn flags on throws 1 and 3 come with the reveal; the avatar beat fires 2.0 s after throw 3's reveal is dismissed or placed (or 6 s after the reveal if the player idles), once per account.

## 5. VFX, SFX and camera (pass/fail, verdict §5)
| Area | Pass criteria |
|---|---|
| Blood | Deep purple #5B2A86 and bright purple #B44CFF. Teal #2FD6C3 bubbles and black #000000 ichor blocks are accents. White teeth stay clean. |
| Burst | Each true-form reveal, bite, prey kill and grab throws 38–44 purple drops at up to 22 studs/s, 6–8 teal accents, 8 mist puffs and 12 abstract chunks. Low quality uses 19–22 drops, 6–8 accents, 4 puffs and 6 chunks. Bite and prey kill share one contact. |
| Water | Three overlapping purple discs per pool. Hold 4.5 s, fade for 1 s, then recycle. Telegraph marks fade separately over 2 s. No marks on bodies. |
| Timing | Stack a 95 ms black-and-white hold, jaw snap and hit-stop. Restore colour continuously over 150 ms as the purple splash opens. Run local spray, chunks and mist at 0.38× for 0.55 s after the hold. Never change server time, player input, physics speed or reward timing. |
| Camera | Decaying 0.36–0.55 stud shake over 180–250 ms and up to 5° of FOV kick over 150 ms after hit-stop. Shake below 50 halves both. Zero disables both. No first-person close-up. |
| Flash safety | Share one 500 ms minimum gap across ordinary reveal pulses and impacts. No whiteout, alternating frames or blood overlays. Skip the regular reveal pulse on a turn. |
| Sound | 3 layers per impact: transient (chomp/snap), body (stylized squelch), tail (bubbles/sparkle); each 80–400 ms; pitch ±5–8%; obeys the existing voice cap; ids 0 = silent until audio lands. No screams or pain cries anywhere. |
| Turn morph | squash ~120 ms, morph 250–400 ms with glow rim, return 400–600 ms. |
| Readability | Reads on a phone at default distance; true-form silhouette clearly differs from cute. |
| Performance | Cap gore particles at 60, world particles at 150 (72 low) and gore lights at 3. Reuse emitters, stains and chunks. Target 30 fps or better on a low-end phone. |
| Avoid | flat red squares, instant-vanish particles, static blood textures, looping gore, drips, screen-filling overlays, gore on UI, mismatched audio. |

## 6. Server authority, griefing and exploits
- Remotes (net/net.zap): server→client GoreEvent { kind: Turn, Prey, Telegraph, Grab, Respawn, Fended, Predation, Yawn; userId; creatureId; seed; at; plotId }; client→server FendTap { nonce } (rate-limited 6/s, only valid inside an open fend window of that player); client→server GoreHookDone (marker only, server re-checks its own state). Turn flag also rides the existing catch payload so the reveal and turn stay in sync.
- Handler order (AGENTS.md): type/NaN/int → rate limit → data ready → state → act. The server never trusts client positions of other players and never accepts a client-chosen target, kind or reward.
- No PvP. Target only the player whose zone presence or splash triggered the grab. Unicast all GoreEvents and reject mismatched user IDs on the client.
- Exploit checks: fend taps scored on the server clock; rewards capped per hour and per day; Jawbeads capped per day; a client that never ragdolls is still respawned by the server at 1500 ms; teleport-to-zone farming earns nothing (fends only pay inside the hour cap).

## 7. Data (ProfileSchema Version 1 → 2, migration + test)
New Gore table: { HookSeen: boolean, Jawbeads: int, LifetimeJawbeads: int, JawbeadsDay: int, JawbeadsToday: int, Grabs: int, Fends: int, FendRewardsHour: int, FendHourStart: int }. Old profiles get defaults; HookSeen = true for profiles that already finished onboarding (so veterans don't get the scripted grab on the dock), false for new ones. Settings gains Spooky (0 = Full, 1 = Mild, default 0).

## 8. Settings
- Mild uses gentle teal bubbles. It keeps teeth and the intact toss. It removes blood, chunks, pools and cinematic impacts.
- Either accessibility setting gives quiet teal bubbles, a still jaw cue and a steady immunity outline. The fend ring changes size once per timing window. Skip the toss, camera kick, slow motion, impact frame, glow and stains. Keep the server's fend and return times.
- The meter blocks cinematic effects. Comfort settings never lower questionnaire answers.

## 9. Maturity questionnaire

**Moderate is the target.** The [Roblox content ratings](https://create.roblox.com/docs/production/promotion/content-ratings) distinguish intensity of violence from the realism of blood. The repeated grabs and bites warrant reporting violence and fear. Saturated purple sprays, block-shaped ichor and flat timed pools depict unrealistic blood. The intact avatar and instant disappearance of fantasy prey avoid graphic injury or suffering. Colour alone cannot establish a rating. Review the strongest sequence with Full enabled. If it reads as graphic violence or realistic heavy blood, reduce it before release.

| Question | Answer |
|---|---|
| Violence | Yes. Repeated cartoon violence. True forms snap up wild monster prey on reveals and in tanks. Ripplejaw grabs and tosses the player's intact avatar. Throws 1 and 3 always turn. |
| Blood | Yes. Heavy, stylised purple blood and ichor, no red. Large sprays, thick mist and geometric chunks. Purple pools hold for 4.5 seconds and fade over 1 second. |
| Gore | Abstract purple and black blocks scatter on impact. No dismemberment, wounds, exposed tissue, organs or bones. Owned creatures stay unharmed. |
| Fear | Yes, moderate: sudden creature transformations (hidden mouths, teeth) and a lunging pond monster. |
| Crude humour, romance, drugs, alcohol, gambling, sexual content | None. |
| Paid random items | Yes (existing packs with odds shown). |
| Social / chat | Unchanged from the current setup. |
Report the full effect, including overlapping pools. Roblox determines the label.

## 10. Names
- New player-facing names (web-checked 15 Dec 2026): **Ripplejaw** (only a fan-fiction cat name found), **Spinefry** (no game use found), **Jawbeads** (no game use found), **True Form** and **Murky Water** (generic labels).
- Rejected: "Gloomling" (used by Roblox game Little Horrors and two other games), "Ichor" as a currency (Dandy's World's currency; "ichor" stays an internal VFX word and may appear only as a colour word in "Ichor Trail"), "Toothlets" (MouseHunt item), "Snapscale" (company), "Fangs" (Roblox game), "Murk Maw" (Minecraft mod), "Lurker" (Steal a Fish creature).
- Forbidden by the verdict (never add): bait packs that spawn prey, "Vet Tank", "Lab Tank", X-ray views, "Butcher's Reef", anything "disguise".
- Renamed: event offer "Blood Trail" → "Ichor Trail".

## 11. Flags and phasing (Config Gore.flags)
enabled = true, hook = false, turns = true, ripplejaw = true, predationAmbient = true, jawbeads = false. Phase 1 (this batch): turns, Ripplejaw grab, ambient predation, settings, data. Phase 2 (needs retention data + owner OK): Jawbeads earning/spending, more hazards. Before full art production: a 30–60 s Studio capture of a forced turn and a grab must pass a review against §1, §5 and §9.

## 12. Creature design language v3 (for the separate model redesign)
Rules for every creature:
- **Silhouette first**: each creature must be recognisable as a black silhouette at 64 px; no two share a body plan in the same lake (bean, noodle, sphere, arrow, ring, ray, crab, jelly, serpent...).
- **Eyes are unique per creature**: pick one family per creature and never reuse it in the same lake (dot, button, slit, star pupil, half-lid, bubble, mirror, crescent, hollow ring, lantern, painted, multiple, single orb). Eye shine is a separate Glow mesh.
- **Cute mouth vs hidden mouth**: the cute form shows a small, simple mouth (or none); the true form is a separate, clearly different mouth that comes from somewhere unexpected (throat, belly, shell, crown, claw, halo).
- **True form = TrueForm part set**: model exports a named part group (<id>_<slug>_TrueForm, plus _Teeth and _JawL/_JawR where hinged) hidden by default; the code shows it and hinges jaws. Teeth are white or pale candy colours, never bloody; no tongues that look like flesh; no organs, bones or wounds.
- Rarity reads through size, glow and ornament (unchanged budgets: 3,000 tris up to Epic, 6,000 above).
- Palette: keep the lake palettes; true-form inner mouth uses the ichor violet family (#5B2A86 inner, #B44CFF glow), never red.

| Id | Name | Tier | Cute silhouette | Eyes | Cute mouth | Hidden true-form feature |
|---|---|---|---|---|---|---|
| 101 | Mossback Minnow | Common | Round moss-tufted bean, tail tuft | Two tiny low-set dot eyes | Button mouth | Moss parts like curtains: a zipper of needle teeth runs along the whole flank |
| 102 | Puddle Newt | Common | Long flat noodle, stubby legs | Wide-set sleepy half-lid eyes on top | Thin smile line | Lower jaw unhinges to half its body length; forked ribbon tongue |
| 103 | Bubble Toad | Uncommon | Squat sphere, big throat sac | Huge glossy bubble eyes on top | Tiny pout | Cheeks puff, the face splits down the middle and the throat sac opens as a second, vertical mouth (onboarding hook creature) |
| 104 | Reedsnap Pike | Uncommon | Thin reed arrow | Narrow forward slit eyes | Long closed beak | Snout opens like reed scissors into four hinged jaw blades |
| 105 | Dewfin Axolotl | Rare | Soft body with six gill fronds | Star-shaped pupils | Wide gentle smile | Gill fronds unfurl into tendrils and the face opens in four petals (second onboarding turn) |
| 106 | Lilyshell Turtle | Rare | Lily-pad shell dome | Sleepy eyes peeking from the shell rim | Small beak | Shell lifts like a lid: a ring of blinking eyes inside, beak lined with teeth |
| 107 | Pondlight Koi | Epic | Long elegant koi, lantern whisker | Calm round eyes with lash | Small O mouth | The lantern whisker is a lure; the head splits sideways into an angler maw |
| 108 | Thunderbelly Toad | Legendary | Drum-belly toad, storm cheeks | Half-moon eyes | Wide grin | The belly drum opens as a mouth with crackling glow teeth |
| 109 | Willowisp Serpent | Mythic | Wispy ribbon serpent | No eyes, one floating glow orb | Hidden | The orb drops into the face as a single eye; a spiral of teeth opens along the ribbon |
| 110 | Mudcrown | Secret | Lumpy little king, mud crown | Tiny pebble eyes under the crown | Pursed | The crown is teeth: the whole top of the head flips back like a lid |
| 201 | Fogfin Perch | Common | Grey teardrop, foggy fins | Big round fogged-glass eyes | Small kiss mouth | The fog clears to pin-prick pupils; mouth telescopes forward |
| 202 | Lantern Tadpole | Common | Bulb head, lantern tail | Two eyes inside the lantern glass | None visible | The lantern pops open as a mouth and the eyes rise on stalks |
| 203 | Mistray | Uncommon | Flat ray, curled wingtips | Eyes on top, far apart | Smile on the underside | The underside smile opens across the full wingspan |
| 204 | Hollow Eel | Uncommon | Ring-shaped body (bites its tail) | Two hollow ring eyes | Hidden in the ring | The hole in the ring fills with a spiral of teeth |
| 205 | Barkclaw Crab | Rare | Bark-plated crab, mossy claws | Eye stalks with leaf lids | Tiny mandibles | Each claw opens to show a small mouth inside |
| 206 | Glimmer Gar | Rare | Sparkly needle gar | Glitter-ringed side eyes | Long jaw | The long jaw splits sideways into mandibles |
| 207 | Hush Jelly | Epic | Ghostly bell, ribbon tentacles | Sleepy painted-on face | Painted smile | The bell inverts into a fanged ring; tentacles curl into hooks |
| 208 | Stagfin Sturgeon | Legendary | Armoured sturgeon, antler fins | Small noble eyes | Whiskered | The antler fins swing forward and close like jaws |
| 209 | Moonveil Manta | Mythic | Veiled manta, moon disc | Veil hides the face | Hidden | The veil lifts: a face of many small glowing eyes and a wide maw |
| 210 | Fogwarden | Secret | Tall guardian, attached halo | Two calm lantern eyes | Hidden by mask | The halo drops and becomes a toothed ring around the head |
| 301 | Icicle Smelt | Common | Icicle-shaped smelt | Needle-point eyes | Tiny O | Its ice body splays into rows of ice-teeth |
| 302 | Snowball Puffer | Common | Perfect snowball | Two coal-dot eyes | Button | Puffs into frost spikes; the whole front becomes a mouth |
| 303 | Rime Seal | Uncommon | Chubby seal pup | Huge shiny pup eyes | Whisker smile | Whiskers stiffen into tusks; the mouth splits up to the eyes |
| 304 | Glint Char | Uncommon | Shiny char, mirror scales | Mirror eyes | Small | Scales flip up along the body as tiny teeth |
| 305 | Aurora Squid | Rare | Squid with aurora ribbons | W-shaped pupils | Hidden beak | Arms part to reveal a glowing beak and a ring of hooks |
| 306 | Shardshell Turtle | Rare | Ice-shard shell | Frost-lidded eyes | Beak | Shards stand up as spines; the neck shoots out long |
| 307 | Prism Narwhal | Epic | Narwhal with prism horn | Rainbow-ringed eyes | Smile | The horn splits into a three-pronged mouth |
| 308 | Bergback Orca | Legendary | Orca with iceberg back | Painted eye-patches (real eyes hidden) | Smile | The iceberg back cracks open as a second mouth; the real eyes open |
| 309 | Borealis Wyrm | Mythic | Ice wyrm with aurora frill | Three slit eyes | Closed | Frill spreads; six more eyes open along the frill |
| 310 | Hoarfrost Titan | Secret | Huge frost giant fish, face plate | Star eyes behind a frost mask | Hidden | The face plate lifts on hinges: a giant toothy grin |
| 901 | Crimson Koi | Epic (Blood Moon) | Koi with ribbon fins | Crescent eyes | Small | Mouth unfolds like a lotus into a petal maw |
| 902 | Bloodfin Shark | Legendary (Blood Moon) | Stubby cartoon shark | Big round eyes with shine | Closed smile | Snout hinges up to show three rows of candy-coloured teeth |
| 903 | Eclipse Serpent | Mythic (Blood Moon) | Serpent with eclipse disc | One eclipse-disc eye | Hidden | The disc opens as an eye; the head splits radially into five jaws |

## 13. Definition of done for phase 1
All gates pass; tests for turn roll odds, onboarding forced turns, Ripplejaw trigger/cooldown/immunity/safe-area/no-PvP rules, fend scoring and caps, predation tick, Jawbeads flag and caps, migration v1→v2, settings key, VFX budgets (particle counts, lifetimes, colours never red), names (no forbidden words in Strings/Config). Studio visual check pending (see HANDOFF).


## 5.1 Motion and VFX reference: Kling anime battle video (owner-approved, 15 Dec 2026)
Reference: /workspace/kling/epic_best.mp4 (box), contact sheets /workspace/kling/frames_v1/sheet.jpg and sheet2.jpg. Translate the feel to Roblox in regular gameplay; numbers stay inside section 5 budgets and quality tiers (low tier = about half the particles, no beams, no trails).
| Moment | Look | Budget |
|---|---|---|
| Stone skip bounce | Golden ring shockwave on the water per bounce (flat expanding ring, #FFC64D core, soft glow, 0.35-0.5 s, scale 1 -> 6 studs, fade over the last 50%); Perfect bounce adds a second thinner ring + small sparkle | 1 ring part from a pool + <= 8 sparks per bounce |
| Summon (every catch) | Summoning circle on the water at the final splash: runic ring decal/part that flares (0.15 s), spins (90-180 deg/s) and pulses, colour per lake (Pebble mint #6CF0C2, Mistwood lantern #FFD27A, Glacier ice #9FE8FF, Blood Moon purple #B44CFF); fades 0.4 s after the rise | 2 pooled parts (ring + runes), 1 light max |
| Creature burst | Creature erupts upward in a spiralling water column (2-3 twisted pooled cylinder/beam segments + spray particles), camera tilts up 6-10 deg over 0.4 s and settles; skippable; halved under reduced motion | <= 30 particles full tier, 15 low |
| Dark-pond beat (Ripplejaw telegraph) | Water darkens in a disc under the target, two teal eyes (#2FD6C3) open below the surface over 0.3 s, then the lurker rises with a water sheet | 2 neon eye parts + 1 dark disc, pooled |
| Reveal, grab and snap | Original monochrome impact followed by purple spray. See §5 for timing. | One local colour correction effect. No UI overlay. |
| Ichor | The true form sheds abstract chunks. A separate burst marks the wild prey kill. | Shared 60-particle budget. |

Only ordinary water effects may use spectator distance scaling. No spectator receives gore.

## 4.1 Status of the opening hook (owner decision 15 Dec 2026, 19:59 UTC+3): PARKED
Do not build an opening scene, cinematic or scripted first-60-seconds hook now. Section 4 stays as a future design. In this build gore appears naturally in regular play: onboarding throws 1 and 3 still roll a guaranteed true-form turn (normal reveal path, no cutscene), and the first Murky Water zone sits close to the starting dock so an early Ripplejaw encounter is likely within the first minutes. Gore.flags.hook = false; the server's once-per-account dock grab stays disabled and no hook-specific client code ships.

Style rule (owner, 15 Dec 2026 20:21 UTC+3): the Kling video is reference only for motion, timing and energy. All effects stay Roblox-native: chunky, readable shapes from simple Neon/glow Parts and ParticleEmitters with simple textures, bright saturated colours, blocky or rounded forms matching the stud style. No realistic anime rendering or detailed hand-drawn effects.
