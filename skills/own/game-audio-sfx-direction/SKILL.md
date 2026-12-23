---
name: game-audio-sfx-direction
description: Use when planning or specifying music and sound effects for a game: audio style, SFX list by event, mixing levels, chiptune/pixel palette, loop points, audio sources and licensing, Roblox audio upload and SoundGroup setup.
---

# Audio and SFX direction

## Direction
Pick one audio identity per game ("calm lake chiptune + crunchy reward stingers"). Sound is half the reward feel and half the clip.

## SFX list by event (minimum)
| Event | Sound | Notes |
|---|---|---|
| Button click / hover | soft tick | pitch varies +-3% |
| Throw/skip | whoosh, then pitched "plink" per bounce rising | each bounce one semitone higher |
| Roll result | per-rarity stinger | Common none/soft, Rare chime, Epic arpeggio, Legendary fanfare, Mythic unique + low boom |
| Currency gain | coin ticks that speed with amount | cap overlapping voices |
| Upgrade | rising two-note | |
| Error | low buzz | |
| Rare announcement | server horn | optional mute |
| Offline return | warm chord | |
| Ambient | water, birds, wind loops | per zone |

## Mix
Master peak ceiling -1 dBFS; music -18 to -14 LUFS; SFX -12 to -9; UI -14; rare stingers louder by 3-6 dB. Duck music 3-6 dB on reveal. Normalise all files.

## Pitch ladders
Use `PlaybackSpeed` (Sound) to pitch steps: speed = 2^(semitones/12). Combos and bounces raise pitch up to 8 steps, then reset.

## Roblox setup
- Upload in Creator Hub (audio upload rules/length limits and moderation apply; check current limits and fees on the audio docs).
- Groups: `SoundGroup` Master -> Music, SFX, UI, Ambient; expose sliders in Settings.
- Play via a client `SoundService` helper with pooling; limit concurrent SFX (~12); don't create Sounds per event; use `:Play()` on cached instances, `SoundGroup` parenting.
- Preload with `ContentProvider:PreloadAsync` for first-screen sounds only.
- Positional sounds (`RollOffMaxDistance`) only for world events; UI sounds non-positional.

## Sources
Original or licensed: `sfxr/jsfxr/ChipTone` for chiptune SFX, `BeepBox` for music, Roblox Creator Store free audio (check license), ElevenLabs/Suno style tools only with commercial terms confirmed. Keep a `docs/audio-credits.md`.

## QA
Loops click-free (zero-crossing), tails not clipped, mute switch tested, silent-mode on iOS respected, sound effects survive 20 rapid triggers.
