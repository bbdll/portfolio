# Skip and Summon: sound route decision (phase 1)

Date: 2026-12-16. Research and planning only. No audio was generated in bulk, nothing was bought, no account was created, nothing was uploaded to Roblox.

## Recommendation

**Primary: a local hybrid on Yiğit's Mac, free.**
1. **Stable Audio 3 Small SFX** (Stability AI, open weights) generates the organic material: creature voices, goo, water, night ambience, event textures. Its model card says it runs "in less than a few seconds on a MacBook Pro M4", and the Mac is an M5 Pro with 24 GB, so it fits. Licence: Stability AI Community License, free for commercial use under USD 1M annual revenue (https://stability.ai/license).
2. **Stable Audio 3 Small Music** (same family and licence) makes the night and event music beds and short stingers, so the night gets its own music instead of the day tracks.
3. **Procedural synthesis in numpy** covers the toybox layer: UI clicks, locks, plinks, bounce pitches, chimes, music-box notes, drones and sub hits. It is free, deterministic and fully scripted. Two test clips were made this way (see below).
4. **Design pass in ffmpeg and numpy scripts**: layering (a cute transient plus a dark tail), pitch variants, seamless loop crossfades, trimming, loudness normalisation, QA report.
5. **CC0 and royalty-free libraries as source layers**, run through the asset intake gate: Sonniss GDC bundles for realistic foley (bells, wood creaks, wind, cloth), Kenney CC0 for clean UI clicks, Freesound CC0 for odd one-offs. Layering real foley under generated sounds removes the flat "AI" texture.

**Fallback A, no accounts: Roblox Creator Store partner audio plus procedural plus Sonniss.** The game already uses this route. The 10 ids in common/shared/Config/Audio.luau come from ProSoundEffects (SFX) and APMOfficial (music), both Roblox partner libraries, checked through the public asset details endpoint. The other 28 cues are still id 0. This route is safe but generic: library titles are matched by name, and creature-specific or true-form sounds are hard to find there.

**Fallback B, paid, needs Yiğit's approval: ElevenLabs Sound Effects (SFX v3) on a paid plan, for hero cues only** (true-form reveal, Night Howl, Lake Rift). Use it only if the listening sheet shows the local route falls short on those cues. Cost: a paid plan starts at Starter for commercial rights; the SFX pricing page lists Creator at 22 USD/month (first month 11 USD) and Pro at 99 USD/month. The API bills SFX at 0.12 USD per minute of audio (https://elevenlabs.io/pricing/api). The whole cue list is well under 15 minutes of audio, so generation cost is small; the plan fee is the real cost.

## Comparison

| Route | Quality for this game | Commercial use in a Roblox game | Cost | Scripted / headless batch | Mac feasibility |
|---|---|---|---|---|---|
| ElevenLabs SFX (v3) | High; four variants per prompt, up to 30 s clips | Paid plans only. Free plan: "Personal use only", non-commercial, attribution | Paid plan required (see above) | Yes, API | Yes (cloud) |
| ElevenLabs Music | High | Paid plans from Starter; Free cannot download. Self-serve plans allow "Indie Games" (under 500k USD game revenue), "Studio Games" excluded | Paid plan; API 0.15 USD/min | Yes, API from Starter | Yes (cloud) |
| Stable Audio 3 Small SFX / Music | Good, newer than Open 1.0, 8-step inference, inpainting for edits and loop fixes | Community License, free under 1M USD revenue | Free | Yes, Python CLI | Yes, "a few seconds on a MacBook Pro M4" per model card. Weights are gated (auto-approve): needs a free Hugging Face login and licence click by Yiğit |
| Stable Audio Open 1.0 / Open Small | Decent, older, up to 47 s | Community License, same terms | Free | Yes | Yes on CPU/MPS, slower (100 to 200 steps) |
| MOSS-SoundEffect v2.0 | Promising: 48 kHz, up to 30 s, creature and ambience coverage | Apache-2.0 | Free | Yes | Unverified. Install docs target CUDA 12.8 and torch.compile/Triton; MPS not documented |
| Meta AudioCraft (AudioGen, MusicGen) | Older, 16 to 32 kHz | No: weights are CC-BY-NC 4.0 (code is MIT) | Free | Yes | Possible, but licence rules it out |
| Procedural synthesis (numpy scripts) | Excellent for UI, tonal, toy, drones; weak for realistic creatures alone | Ours, no licence issue | Free | Yes | Yes, tested (Blender's Python 3.13 ships numpy 2.3.4) |
| Sonniss GDC bundles | High, professional recordings | Yes: royalty-free, commercial, no attribution, synced in games. No redistribution as sound files; no AI training | Free | Yes (local files, scripted trimming) | Yes |
| Freesound CC0 | Mixed, needs curation | CC0 yes; CC-BY needs credit; CC-BY-NC rejected | Free; download needs a Freesound login | Partly (API needs a key) | Yes |
| Kenney audio (CC0) | Clean, simple UI and cartoon sounds | CC0 yes | Free | Yes | Yes |
| Roblox Creator Store partner audio | Good library quality, generic fit | Yes inside Roblox experiences | Free | No (Studio/Toolbox picking) | Yes |

## Why this order
- Quality: generated sounds can match each creature and each night event, which library picks cannot. Real foley layers keep them from sounding synthetic.
- Rights: everything in the primary route is free for commercial use at this scale and ours to keep. Meta's weights are non-commercial, and ElevenLabs free output is non-commercial.
- Script-first: every primary step runs from a script with one check at the end (a listening sheet plus a QA report).
- Tokens: the sound bible and cue prompts are written; a Codex run can write the batch scripts from them in one shot if wanted. Code wiring stays with Cursor.

## What Yiğit would need to approve
1. **Free, but an account action:** accept the Stable Audio 3 licence on Hugging Face with his account (the weights are gated with automatic approval). No payment.
2. **Optional, free, account action:** a Freesound login, only if CC0 one-offs are needed.
3. **Money, only for fallback B:** an ElevenLabs paid plan, if local hero cues fail the listening test.
4. **Later:** uploading the finished audio to Roblox (phase 3). Upload quota is 2,000 per 30 days if ID-verified, 100 if not.

## Roblox audio rules (current docs)
- Import formats mp3, ogg, wav, flac; single track; under 20 MB and under 7 minutes; sample rate 48 kHz or less; mono or stereo (3.0 and 5.1 also accepted).
- Free imports per 30 days: 2,000 if ID-verified, 100 if unverified.
- Uploads are private by default and go through moderation; the owner grants use to experiences. Group-owned games should upload to the group or grant permission.
- Creator Store audio from Roblox and partner libraries (100,000+ sounds) is free to use in experiences.
- Distance: Sound uses RollOffMode with RollOffMinDistance and RollOffMaxDistance; the newer Audio API uses AudioEmitter.DistanceAttenuation curves. SoundGroups still work for buses.
- Source: https://create.roblox.com/docs/en-us/audio/assets.md, https://create.roblox.com/docs/en-us/audio/objects.md, https://create.roblox.com/docs/en-us/reference/engine/classes/Sound.md

## Mac toolchain found
- Apple M5 Pro, 24 GB, macOS 27.0.1, 572 GB free.
- python3 3.14.7 (no numpy, scipy or pyloudnorm); Blender 5.2.2 bundled Python 3.13 with numpy 2.3.4; uv 0.13.16.
- ffmpeg and ffprobe 9.1 at ~/.local/bin; afconvert, afinfo, afplay present; sox and lame missing.
- No audio models downloaded (no ~/.cache/huggingface).

## Free test clips made in phase 1
Folder: ~/Documents/Roblox/ss-audio/test/
- synth_test.py: numpy-only synthesis, run with Blender's bundled Python.
- test_cute_catch_plink.wav: 0.45 s, 48 kHz mono, peak -3.0 dBFS, -18.8 LUFS.
- test_true_form_reveal_sting.wav: 2.6 s. A music-box note bends down, a reversed swell rises, then a low wobbling growl. Peak -3.0 dBFS, -15.0 LUFS.
- *_spec.png: spectrograms. The sting shows the intended shape: bright partials sliding down to 0.9 s, a noise swell, then low harmonics with a 9 Hz wobble.
Nobody has listened to these yet. They prove the local synth route runs headless; they are sketches, not final sounds.

## Sources opened
- Roblox audio assets: https://create.roblox.com/docs/en-us/audio/assets.md
- Roblox audio objects: https://create.roblox.com/docs/en-us/audio/objects.md
- Roblox Sound reference: https://create.roblox.com/docs/en-us/reference/engine/classes/Sound.md
- Roblox audio effects: https://create.roblox.com/docs/en-us/audio/effects.md
- ElevenLabs SFX page and pricing table: https://elevenlabs.io/sound-effects
- ElevenLabs API pricing: https://elevenlabs.io/pricing/api
- ElevenLabs publishing and commercial licence: https://elevenlabs.io/docs/help-center/legal/can-i-publish-the-content-i-generate-on-the-platform
- ElevenLabs Music terms, Exhibit A and Indie/Studio Game definitions: https://elevenlabs.io/music-terms
- Stable Audio 3 Small SFX model card: https://huggingface.co/stabilityai/stable-audio-3-small-sfx
- Stable Audio Open 1.0 model card: https://huggingface.co/stabilityai/stable-audio-open-1.0
- Stability AI licence page: https://stability.ai/license
- MOSS-SoundEffect v2.0: https://huggingface.co/OpenMOSS-Team/MOSS-SoundEffect-v2.0 and its README (licence apache-2.0)
- AudioCraft code licence (MIT): https://raw.githubusercontent.com/facebookresearch/audiocraft/main/LICENSE
- AudioCraft weights licence (CC-BY-NC 4.0): https://raw.githubusercontent.com/facebookresearch/audiocraft/main/LICENSE_weights
- Sonniss GDC bundle licence v2.0: https://sonniss.com/gdc-bundle-license/
- Freesound licence FAQ: https://freesound.org/help/faq/#licenses
- Kenney Interface Sounds (CC0): https://kenney.nl/assets/interface-sounds
- Hugging Face API metadata: gating status of the Stable Audio 3 models (gated: auto) and MOSS (not gated).

Vault notes studied (study only, nothing copied): v2-vault/LihFolk Vault V2 "07 Lighting VFX and Audio/Music Licensing and Audio Upload Rules for 2026.md", "15 AI Tools/AI Audio - Voice Music and SFX.md", "56 Field Notes/Sound Design Pitfalls - Reused Ids Onsets and Layered Loops.md", "17 Pipelines/Audio Pipeline.md", "07 Lighting VFX and Audio/Ambient Soundscapes - Layer Stacks, Overlapping Zones and Voice Pools.md".
