# Music and ambient audio — approved design ref (advisory; GDD §12 and game-feel-approved.md / summon-reveal-vfx-approved.md win; Grok review of the dot output, 2026-12-15)
Advisory. Maps to Controllers/SoundController.luau, Util/AudioPlan.luau, Config/Audio.luau, SoundGroups Music / SFX / UI. All new tuning values are proposals. Approved gameplay and reveal cues stay unchanged.

## Identity
Calm, toy-scale music for long idle aquarium sessions. One shared short motif (two close notes, a pause, then a fifth) varied per lake by attack and instrument, not loudness. Never startling; no stabs, loud hits or casino-like fanfares.

## Loop briefs (4/4, 16 bars, A bars 1–8 / B bars 9–16, seamless bar 16 → 1)
| Area | Tempo / mode | Length | Arrangement | Ambient bed |
|---|---|---|---|---|
| Pebble Pond (hub and water) | 80 BPM, D major | 48 s | Muted acoustic guitar arpeggios; marimba 2–3 notes per 2 bars in A, one high answer in B | 2D meadow, water and shore lap about −21 to −23 dBr; occasional bird at the plot edge every 12–22 s, ≤ −26 dBr |
| Mistwood Lake | 72 BPM, D Dorian | 53.3 s | Soft synth pad chords every 2 bars; B adds two rounded notes per 2 bars | 2D dark water and air about −24 dBr; distant owl every 18–32 s on a positioned Sound (rolloff 14–55 studs), ≤ −25 dBr |
| Glacier Mirror | 64 BPM, D Lydian | 60 s | Celesta 1–2 notes per 2 bars; B octave answer over a soft pedal; rounded attacks | 2D wind about −23 dBr; optional cliff wind spot, no gust spikes |
dBr = relative to a representative Perfect plink (0 dBr).

## Layers and events
- Chain ≥ 5: soft drum stem fades in over 250 ms (D2). Chain ≥ 10: second muted offbeat stem in 250 ms. Stems are pre-rolled muted at the base tempo, length and phase; reset fades out over 200 ms. Stems ≤ −9 / −12 dB vs base; summed lift ≤ +2 dB.
- Blood Moon: tense variant with darker D/A voicings and a lower motif, no stabs; same tempo and bars, switch on a bar boundary with a 900 ms crossfade both ways. With only one shared musicBlood asset, use a 900 ms non-matched fade and mute chain stems until it ends.
- Golden Tide: approved swell + bells first; optional phase-matched high harmony at −14 dB vs base, in 500 / out 750 ms. Skip the harmony during Blood Moon.
- Weather: Clear, Fog, Sunshower unchanged; Rain may add a mild wash; Wind air ≤ +2 dB; ramps 1,200 ms.

## Transitions
Travel or lake change: 1,000 ms Sine InOut crossfade once the destination loop is loaded; not beat-matched. Load the incoming loop asynchronously; if it is late, fade the old music down and never delay joining. Rapid travel: cancel stale fades, newest area wins. Needs two music Sound slots (today the old Sound is destroyed on switch).

## Ducking (Music group only; strongest duck wins, never stacked)
| Trigger | Duck | Attack / release |
|---|---|---|
| Reveal card, all tiers | −3 dB at the card beat (D7) | 60 / 220 ms; hold until the reveal ends or is skipped |
| Slow-mo clip | −2 dB; never pitch-shift music | 80 / 220 ms |
| Menu open | −2 dB, back on close | 140 / 240 ms |
| Server banner | −2 dB | 60 / 220 ms |
| Golden Tide cue | −2 dB | 60 / 220 ms |
No duck per bounce; leave space in 1–4 kHz for plips and plinks. Locks, income, UI pops and banners on UI; contacts, Shore, splash and reveal on SFX.

## Mix at defaults (Music 60 / SFX 80 / UI 70)
Lake music including layers about −12 dBr (−15 under a reveal) · ambient beds −21 to −24 dBr · ordinary UI about −5 dBr, lock tings up to about −2. Group gains 0.60 / 0.80 / 0.70 (−4.4 / −1.9 / −3.1 dB); trim each Sound so the post-slider result hits the target. Master about −20 to −18 LUFS integrated, ≤ −3 dBTP. On a mono phone speaker at medium volume, both lock tings and late plips must read.

## Sourcing and production
Roblox-licensed or Roblox-made audio first. External free sources only with verified rights for use in a Roblox game (and editing/distribution as applicable). Search by instrument and mood, e.g. "fingerpicked acoustic soft loop", "muted marimba sparse", "warm synth pad seamless", "distant owl single", "soft celesta slow", "quiet cliff wind", "shore lap"; no song, artist or game titles. Log asset ID, licence, credits and permissions.
WAV masters 44.1/48 kHz; stereo base loops, mono spots and stems; exact bar length, no leading silence, tail carried across the seam; test ~10 loop wraps after Roblox transcoding. Target ≤ 1.2 MB per encoded loop, ≤ 0.6 MB per stem; don't preload every lake.

## Implementation
Keep cue names musicPebble, musicMistwood, musicGlacier, musicBlood; asset ID 0 stays silent. 2D music and beds under SoundService; positioned spots on Attachments. Tween Sound.Volume for fades, not the group slider. Final gain = trim × layer/area × duck. Align stems to the base TimePosition; correct drift while muted, no per-frame polling. Ambience rides the Music group, so Music 0 also mutes ambience.
Voices: ≤ 5 steady (base, 2 stems, bed, spot or harmony), ≤ 6 during travel; drop stems and spots first. ≤ 30 MB extra decoded audio (proposal). Low-end: base + mono bed + at most one stem.
