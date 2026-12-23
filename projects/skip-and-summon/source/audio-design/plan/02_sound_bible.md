# Skip and Summon sound bible, v1

TL;DR: a toybox music box by day, the same toys moving on their own at night. Cute sounds are small, round and bright; true forms keep the cute attack and add a low, wet, detuned tail.

## Identity
- Materials: plastic, rubber, felt, glass marbles, wooden music box, wind-up keys, ceramic bowls, pond water, thick goo.
- Pitched palette: music box, celesta, glockenspiel, soft felt piano, glass harmonica. Key centre D major / B minor for day; night moves to D minor with a flat second (E-flat) as the "wrong note".
- Creature voices: small squeaks, chirps and burbles when cute. True forms use slowed, pitched-down versions of the same voice with growl, throat rattle or wet breath underneath. The link between the two tells players it is the same creature.
- Banned: realistic human screams, real animal distress calls, wet bone or flesh sounds, jump-scare stingers louder than the reveal sting, harsh distortion above 6 kHz, long low rumbles below 40 Hz (lost on phone speakers and tiring on headphones), stock "horror braaam" hits, copied sounds from other games or films.

## Mood: day, dusk, night
| Phase | Length | Music | Ambience | SFX colour |
|---|---|---|---|---|
| Day | 18 min | Existing APMOfficial day loops stay (Gentle Guitar Bed A and the lake loops). Light, bouncy, major | Shore lap, birds now and then, light wind | Bright, short, toy-like |
| Dusk | 30 s | Day music low-passes and drops 6 dB; a slow music-box lullaby enters, detuned | Birds stop, crickets fade in, one distant bell | Cute cues gain a small minor tail |
| Night | about 7 min | Night bed: slow music box in D minor over a soft drone, sparse. Crossfades per event | Low wind through the wall, water lapping slower, far-off creaks, the odd drip | Duller attacks, longer tails, more space |
| Dawn | end of night | Night Howl tail resolves into the day loop with a warm chime | Crickets out, birds back | Back to bright |

Night events (from common/shared/Config/Night.luau; banner shows 20 s before each, first event 20 s after dusk, 40 s gaps, Night Howl is the 45 s finale):
- **Purple Eclipse** (90 s): the music drops to drone and choir-like pad; a glassy shimmer pulses slowly. Luck is up, so the mood is awe with unease.
- **Ash Storm** (100 s): dry, hissing ash wind, muffled highs, grit patter. Music gets a slow pulse.
- **Drowned Bells** (100 s): underwater bells, pitch-bent and slow, with bubble tails. Lanterns creak.
- **Eyes in the Treeline** (90 s): near silence. Occasional twig snaps and tiny whispers of movement from the wall; a soft double blink when a player is near an eye pair.
- **Lake Rift** (90 s): a tearing, sucking portal tone in the lake centre, goo drips and plops, low pulsing. The most intense event before the finale.
- **Night Howl** (45 s, finale): one long howl built from a creature voice, not a wolf cliché, over a swell; ends with the dawn chime.

## Cute vs true form
- Cute catch/reveal: rising plink or chirp, 0.3 to 0.6 s, bright, ends clean.
- True-form turn (TurnSting): starts as the cute sound, then the pitch bends down 5 to 12 semitones over 0.3 s, a reversed swell pulls in, and a low growl or wet rattle lands. 1.8 to 2.8 s. Scary through wrongness, not volume.
- True-form idle and movement: slowed cute voice plus breath or goo squelch, quiet, 3D at the creature.
- Rarity scales the tail: Common and Uncommon turns are short and cheeky; Legendary and up get a deeper drop and a longer tail; Secret and Mythic get the full sting plus a sub hit.
- Rating Moderate: goo is purple or teal, and its sounds are soft squelches and bubbles, never bone cracks or realistic gore.

## Mix and loudness targets (estimates until the phone listening test)
All files normalised before upload; in-game trims then stay small.

| Bus / type | Target | Peak ceiling |
|---|---|---|
| Music loops (day, night) | -20 LUFS integrated | -2 dBTP |
| Ambience beds and event loops | -26 LUFS integrated | -3 dBTP |
| SFX one-shots (catches, throws, creatures) | peak -3 dBFS; hero stings peak -1.5 dBFS | -1.5 dBTP |
| UI | peak -6 dBFS | -3 dBTP |
| Night event stingers | peak -2 dBFS | -1.5 dBTP |

- Current group gains in Audio.luau: Music 0.60, SFX 0.80, UI 0.70. Keep them; loudness lives in the files.
- Existing ducks in AudioPlan.luau: reveal -3 dB, menu, banner and tide -2 dB. Add a night-sting duck of -4 dB on Music and Ambience for 1.5 s.
- Phone speakers lose most content under 150 Hz: every low growl or sub hit also carries a 150 to 400 Hz harmonic layer.
- Mono for 3D and UI one-shots, stereo for music and ambience beds.
- Loops: seamless, with a crossfaded tail; start beds at a random position so players don't hear the same seam together.

## SoundGroups
Existing: Music, SFX, UI. Beds and stems ride Music today.
Proposed: add Ambience (beds, weather, night beds, event loops) and Creatures (creature voices, true-form sounds), so players can lower night ambience without losing cues. Settings gets matching sliders. Until then, ambience stays on Music.
Add a "Reduce scary sounds" toggle (P2): swaps true-form and night stingers for softer versions at -6 dB with the low growl filtered. It does not change the content rating.

## Spatial rules
- 2D under SoundService: UI, rewards, reveals, music, ambience beds, event stingers.
- 3D on parts: lanterns, bells, eye pairs, the rift centre, creature idle sounds. Current spot sounds use RollOffMode.Inverse, RollOffMinDistance = 14, RollOffMaxDistance = 55. Keep that for small props; bells and the rift use 25 / 140 so they carry across the lake.
- Steady loop cap stays at 5 (6 while travelling). Night adds at most 2 loops at once: night bed plus one event loop.

## Performance (mobile)
- Short one-shots as mono OGG or WAV at 44.1 or 48 kHz; loops under 90 s.
- Pool one-shot voices per cue (the controller already pools). Cap simultaneous one-shots at 8 on low quality.
- Preload night assets at dusk, not at join.

## Accessibility
- Every gameplay-critical night cue (event start, rift opening, eye nearby) gets a visual match: banner, glow or icon. Captions are optional P2.
- Keep event stingers under 2 Hz amplitude pulsing to match the flicker guard (maxFlickerHz = 2).
