---
tags: [project/skip-and-summon, audio, decision, plan]
---
# Skip and Summon: sound bible and audio plan

Phase 1 (research and planning), 2026-12-16. Files: ~/Documents/Roblox/ss-audio/plan/ (01 route decision, 02 sound bible, 03 cue list md/csv/json, 04 phase 2 and 3 plan). Test clips: ~/Documents/Roblox/ss-audio/test/.

## Decision
- Primary: local and free. Stable Audio 3 Small SFX and Music (Community License, free under 1M USD revenue; weights gated, needs Yiğit's free Hugging Face licence click), numpy procedural synth for toy and UI sounds, ffmpeg/numpy design and loudness pass, Sonniss/Kenney CC0 layers through the intake gate.
- Fallback A: Roblox Creator Store partner audio (the current ids are ProSoundEffects and APMOfficial) plus procedural plus Sonniss.
- Fallback B, paid and needs approval: ElevenLabs SFX on a paid plan for hero cues only.
- Ruled out: Meta AudioCraft weights (CC-BY-NC), ElevenLabs free tier (non-commercial).

## Current state
- common/shared/Config/Audio.luau has 38 cues; 10 have ids, 28 are 0. Groups: Music, SFX, UI. No night audio exists.

## Sound direction
Toybox music box by day; at night the same toys move on their own. True-form turns start as the cute sound, bend down in pitch and land on a low wet growl. Moderate rating: no screams, no realistic gore sounds.

## Cue list
79 cues: 29 P0, 36 P1, 14 P2. Includes every night event (Purple Eclipse, Ash Storm, Drowned Bells, Eyes in the Treeline, Lake Rift, Night Howl) with start, loop and end cues.

## References studied (study only)
- v2-vault LihFolk Vault V2: Music Licensing and Audio Upload Rules for 2026; AI Audio - Voice Music and SFX; Sound Design Pitfalls - Reused Ids Onsets and Layered Loops; Audio Pipeline; Ambient Soundscapes.

## Lessons
- Blender 5.2's bundled Python has numpy, so procedural synthesis runs without installing anything. System python3 has no numpy; sox is not installed; ffmpeg 9.1 is at ~/.local/bin.

Related: [SkipAndSummon](SkipAndSummon.md), [Creature-Models-v4](Creature-Models-v4.md)
