# Skip and Summon: cue list v1

79 cues. Priority: P0 needed for the first sound pass (core loop, reveals, true forms, night base and every night event's start and loop); P1 adds polish; P2 is optional.
Cue keys that already exist in common/shared/Config/Audio.luau keep their names. New keys are proposals for phase 3 wiring.
"keep" in route means the current Roblox partner-library id stays unless the listening sheet rejects it.

| id | cue key | trigger | priority | length | type | route | generation prompt (English) |
|---|---|---|---|---|---|---|---|
| UI-01 | click | button press | P0 | 0.06 s | one-shot | procedural / Kenney CC0 | soft plastic toy button click, short, rounded, no ring |
| UI-02 | ting | power/angle lock | P0 | 0.13 s | one-shot | procedural | small bright lock ting, glass marble tapped, clean decay |
| UI-03 | tingFifth | perfect angle lock | P0 | 0.15 s | one-shot | procedural (pitch UI-02) | same lock ting a perfect fifth higher, slightly sparkly |
| UI-04 | buzz | invalid action | P1 | 0.15 s | one-shot | procedural | quiet rubbery buzz, soft, not harsh, toy error sound |
| UI-05 | coin | coin tick | P1 | 0.08 s | one-shot | procedural | single small coin tick, bright, plastic-metal |
| UI-06 | chaching | purchase / coins gained | P1 | 0.6 s | one-shot | library layer + procedural | small cheerful coin chime, two notes, toy cash register |
| UI-07 | claim | reward claimed | P1 | 0.5 s | one-shot | procedural | short happy pickup chime, music box, two ascending notes |
| UI-08 | index | index entry added | P1 | 0.7 s | one-shot | procedural | page flip plus tiny bell, soft, sticker album feel |
| UI-09 | unlock | lake or item unlocked | P1 | 1.2 s | one-shot | procedural | unlock chime, wind-up key click then rising music box arpeggio |
| UI-10 | welcome | first join | P2 | 1.5 s | one-shot | procedural | warm welcoming glockenspiel phrase, gentle, short |
| UI-11 | horn | event announcement (UI bus) | P2 | 1.0 s | one-shot | SA3 SFX | distant soft toy horn, muffled, friendly |
| UI-12 | gong | rare announcement (UI bus) | P2 | 1.8 s | one-shot | SA3 SFX | low soft gong, warm, short tail, not ominous |
| SK-01 | whoosh | stone released | P0 | 0.16 s | one-shot | SA3 SFX | soft stone whoosh through air, short, light |
| SK-02 | plip | stone bounce (pitch +1 st per bounce) | P0 | 0.09 s | one-shot x3 variants | library (have 9120507364) / procedural | quiet water plip, small droplet hitting pond, short |
| SK-03 | plunk | dull bounce / sink start | P1 | 0.14 s | one-shot | procedural | dull low water plunk, soft, rounded |
| SK-04 | plink | perfect bounce | P0 | 0.12 s | one-shot | library (have 9120516133) | bright water plink, ceramic ping, cute |
| SK-05 | splash | stone sinks | P1 | 0.6 s | one-shot | SA3 SFX | small pond splash, soft, a few droplets |
| SK-06 | impact | stone hits shore | P1 | 0.3 s | one-shot | Sonniss layer | small stone landing on wet pebbles, soft thud |
| CR-01 | bubble | creature surfaces | P0 | 0.4 s | one-shot | library (have 9112872058) | small bubble pop at water surface, cute |
| CR-02 | catchCute | cute creature caught | P0 | 0.45 s | one-shot x3 | procedural + SA3 | cute catch plink, rising bubble chirp with tiny bell, bright and round |
| CR-03 | jingle | reveal jingle (common-rare) | P0 | 1.5 s | one-shot | procedural | soft reveal jingle, music box, cheerful, four notes |
| CR-04 | fanfare | reveal, epic+ | P1 | 2.5 s | one-shot | procedural + library | short bright fanfare with glockenspiel and soft chimes, toy orchestra |
| CR-05 | choir | reveal, legendary+ | P1 | 2.5 s | one-shot | SA3 Music | quiet shimmering choir pad swell, magical, warm |
| CR-06 | swell | reveal swell and bells | P1 | 2.0 s | one-shot | library (have 1846553763) | soft swell with bells, rising, gentle |
| CR-07 | drum | reveal accent | P2 | 0.3 s | one-shot | Sonniss | soft muted drum hit, felt mallet |
| CR-08 | revealSecret | secret rarity reveal | P1 | 3.5 s | one-shot | SA3 Music + procedural | magical secret reveal, glassy harmonics, slow sparkle, awe |
| TF-01 | TurnSting | cute creature turns to true form | P0 | 2.4 s | one-shot | procedural + SA3 SFX | music box note bends downward into detune, reversed breath swell, low wet creature growl lands, creepy toy, no scream |
| TF-02 | turnRare | true-form turn, legendary+ | P0 | 2.8 s | one-shot | SA3 SFX + procedural | cute chime warps and drops an octave, deep throat rattle, dripping goo tail, unsettling |
| TF-03 | turnSecret | true-form turn, mythic/secret | P1 | 3.2 s | one-shot | SA3 SFX + procedural | toy lullaby breaks, sub hit, many-layered low growl with wet clicks, eerie |
| TF-04 | trueIdle | true form idle near player | P1 | 2 to 4 s | one-shot x4 variants, 3D | SA3 SFX | small cute creature voice slowed down, low breathy gurgle, quiet, wet |
| TF-05 | trueMove | true form moves / lunges | P2 | 0.6 s | one-shot x3 | SA3 SFX | wet rubbery scuttle, squishy footsteps, short |
| TF-06 | cuteIdle | cute creature idle chirp | P2 | 0.5 s | one-shot x4 | SA3 SFX | tiny cute squeak chirp, rubber toy, happy |
| TF-07 | RippleTelegraph | Ripplejaw telegraph | P1 | 1.0 s | one-shot | procedural + SA3 | rising bubble cue, accelerating bloop, tension |
| TF-08 | RippleSplash | Ripplejaw splash | P1 | 0.8 s | one-shot | SA3 SFX | big water splash with low thud, pond sized |
| GO-01 | GoreChomp | goo chomp | P1 | 0.35 s | one-shot x3 | SA3 SFX | cartoon chomp, rubbery bite, squishy, playful |
| GO-02 | GoreSquelch | goo squelch | P1 | 0.5 s | one-shot x3 | SA3 SFX | stylized soft goo squelch, thick slime, short |
| GO-03 | GoreBubbles | goo bubble tail | P1 | 0.8 s | one-shot | SA3 SFX | bubbling slime with sparkle tail, soft pops |
| MU-01 | musicPebble | day music, Pebble Pond | P0 | 60 to 90 s | loop | keep APMOfficial 1847672718 | (existing) fingerpicked acoustic soft loop |
| MU-02 | musicMistwood | day music, lake 2 | P1 | 60 to 90 s | loop | keep APMOfficial 1847004066 | (existing) warm synth pad seamless |
| MU-03 | musicGlacier | day music, lake 3 | P1 | 60 to 90 s | loop | keep APMOfficial 1838887362 | (existing) soft celesta slow |
| MU-04 | musicBlood | Blood Moon music | P1 | 60 s | loop | keep APMOfficial 1845194881 | (existing) dark low motif seamless loop |
| MU-05 | musicNight | night base music | P0 | 75 s | loop | SA3 Music | slow creepy music box lullaby in D minor, soft low drone, sparse, toy piano, uneasy but gentle, seamless loop |
| MU-06 | duskTransition | dusk, 30 s | P0 | 30 s | one-shot | SA3 Music + procedural | dusk transition, music box slowing down and detuning, wind rising softly, crickets beginning |
| MU-07 | dawnResolve | dawn after Night Howl | P1 | 8 s | one-shot | SA3 Music | dawn resolve, warm rising chimes into major key, birds waking, relief |
| AM-01 | bedPebble | Pebble Pond bed | P0 | 60 s | loop | keep ProSoundEffects 9113665498 | (existing) shore lap quiet water |
| AM-02 | bedHub | Hub bed | P1 | 60 s | loop | SA3 SFX | quiet toy village ambience, soft breeze, distant wind chimes, gentle water |
| AM-03 | washRain | rain weather | P2 | 60 s | loop | keep ProSoundEffects 9112852668 | (existing) mild rain wash |
| AM-04 | washWind | wind weather | P2 | 60 s | loop | SA3 SFX / Sonniss | soft wind through reeds, airy, gentle |
| AM-05 | spotBird | day spot sound | P2 | 2 s | one-shot, 3D | SA3 SFX | single distant small bird chirp, meadow |
| NI-01 | bedNight | night ambience bed | P0 | 80 s | loop | SA3 SFX + Sonniss wind | night pond ambience, slow water lapping, low wind along a tall wall, distant creaks, sparse drips, eerie calm |
| NI-02 | nightCrickets | night insect layer | P1 | 60 s | loop | SA3 SFX | soft night crickets, sparse, slightly slowed, quiet |
| NI-03 | spotCreak | night spot sound | P2 | 2 s | one-shot, 3D x3 | Sonniss | wooden tower creak, slow, old timber |
| NI-04 | spotOwl | night spot sound | P2 | 2 s | one-shot, 3D | SA3 SFX | distant owl hoot, single, soft |
| NI-05 | nightWhisper | rare night spot | P2 | 3 s | one-shot, 3D | SA3 SFX | faint airy whisper of movement in fog, no words, subtle |
| NI-06 | bannerWarn | banner 20 s before an event | P0 | 1.5 s | one-shot | procedural | low soft bell with reversed swell, warning but not loud, toy-like |
| PE-01 | eclipseStart | Purple Eclipse begins | P0 | 3 s | one-shot | SA3 SFX + Music | glass dome shimmer with deep soft swell, violet magic, awe and unease |
| PE-02 | eclipseLoop | during Purple Eclipse | P0 | 60 s | loop | SA3 Music | slow glassy shimmer pulses over dark drone pad, mysterious, spacious, seamless |
| PE-03 | eclipseEnd | Purple Eclipse ends | P1 | 2.5 s | one-shot | SA3 SFX | shimmer fading downward with soft airy release |
| AS-01 | ashStart | Ash Storm begins | P0 | 3 s | one-shot | SA3 SFX | dry wind gust rising with hissing ash, muffled, dusty |
| AS-02 | ashLoop | during Ash Storm | P0 | 60 s | loop | SA3 SFX + Sonniss | purple ash storm wind, dry hiss, fine grit pattering, muffled low rumble, seamless loop |
| AS-03 | ashGust | gust spot during storm | P2 | 3 s | one-shot x3 | SA3 SFX | single dry gust of wind with gritty particles |
| AS-04 | ashEnd | Ash Storm ends | P1 | 3 s | one-shot | SA3 SFX | wind dying down, last grit falling, settling |
| DB-01 | bellsStart | Drowned Bells begins | P0 | 4 s | one-shot | SA3 SFX + Sonniss bell | underwater bell toll, slow, pitch bent, bubbles rising |
| DB-02 | bellsLoop | during Drowned Bells | P0 | 70 s | loop | Sonniss bells + underwater processing | distant rusted bells ringing slowly underwater, muffled, irregular, bubbles, eerie, seamless |
| DB-03 | lanternCreak | lanterns along shore | P2 | 1.5 s | one-shot, 3D x3 | Sonniss | rusty lantern swaying creak with faint chain rattle |
| DB-04 | bellClaim | player finds the Bell (bait reward) | P1 | 1.5 s | one-shot | procedural + bell layer | small clear bell ring with bubble sparkle, reward |
| DB-05 | bellsEnd | Drowned Bells ends | P1 | 3 s | one-shot | SA3 SFX | last bell fading underwater, bubbles settling |
| EY-01 | eyesStart | Eyes in the Treeline begins | P0 | 3 s | one-shot | SA3 SFX + procedural | sudden hush, ambience sucked away, faint double blink click, creepy quiet |
| EY-02 | eyesLoop | during Eyes in the Treeline | P0 | 60 s | loop | SA3 SFX | near silent night forest, very low drone, occasional twig snap, something watching, seamless |
| EY-03 | eyeBlink | near an eye pair | P1 | 0.4 s | one-shot, 3D x3 | procedural | tiny wet double blink, soft, close |
| EY-04 | eyeTap | player taps eyes for treat | P1 | 0.5 s | one-shot | procedural + SA3 | small surprised squeak then treat pop, cute-creepy |
| EY-05 | eyesEnd | eyes close / event ends | P1 | 2 s | one-shot | SA3 SFX | soft rustle retreating into trees, ambience returning |
| LR-01 | riftStart | Lake Rift opens | P0 | 4 s | one-shot | SA3 SFX | lake surface tearing open, sucking portal, deep warped tone, water spiralling, purple energy |
| LR-02 | riftLoop | during Lake Rift (3D at centre) | P0 | 60 s | loop | SA3 SFX | swirling portal hum over water vortex, low pulsing, goo dripping, seamless loop |
| LR-03 | gooRain | goo rain during rift and finale | P1 | 40 s | loop | SA3 SFX | thick slime droplets falling on water and ground, soft plops, playful gross |
| LR-04 | riftEnd | Lake Rift closes | P1 | 3 s | one-shot | SA3 SFX | portal snapping shut with watery gulp, bubbles |
| NH-01 | howlStart | Night Howl finale begins | P0 | 6 s | one-shot | SA3 SFX + procedural | long eerie howl from a strange lake creature, not a wolf, layered with breathy choir, fog shaking, haunting |
| NH-02 | howlLoop | during finale | P1 | 45 s | loop | SA3 Music | tense finale underscore, slow pulsing drone, distant howl echoes, building toward dawn |
| NH-03 | howlEnd | finale ends, dawn | P0 | 8 s | one-shot | = MU-07 | (reuse dawn resolve) |

Counts: P0 29, P1 36, P2 14.
