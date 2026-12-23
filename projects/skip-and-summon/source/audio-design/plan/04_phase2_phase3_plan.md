# Skip and Summon: phase 2 production plan and phase 3 upload/wiring plan

## Phase 2: produce the sounds (script-first, one check at the end)

### Setup (once)
1. Yiğit accepts the Stable Audio 3 licence on Hugging Face (free, gated with auto-approval). Without it, phase 2 runs on fallback A: procedural plus Creator Store plus Sonniss.
2. Create an isolated Python env with uv (installed on the Mac): uv venv ~/Documents/Roblox/ss-audio/.venv --python 3.12, then install the stable-audio-3 inference library and torch. Keep it outside the repo.
3. Download Sonniss GDC bundles and Kenney CC0 packs into ss-audio/quarantine/, record licence snapshots, and add registry rows (intake gate). Freesound only if a CC0 one-off is missing.
4. Folder layout: ss-audio/{plan, raw, lib, work, final, qa, test}. Nothing goes into the game repo until phase 3.

### Batch (one script, one run)
produce.py reads plan/cues.json and for each cue:
1. Generate candidates. Stable Audio 3 Small SFX or Music: 3 seeds per cue, duration from the cue list. Procedural cues: synth.py renders from parameters. Library cues: pick the listed source file.
2. Layer and design. Combine layers listed in the route (for example a cute transient plus a dark tail for true-form turns), apply pitch variants, add the 150 to 400 Hz harmonic layer to low sounds.
3. Edit. Trim leading silence while keeping the 30 to 60 ms swell before the attack; fade the tail; for loops, crossfade the tail into the head (equal power) and check the seam.
4. Normalise with ffmpeg to the bible targets:
   - Loops and music: two-pass loudnorm (ffmpeg -i in.wav -af loudnorm=I=-20:TP=-2:LRA=11:print_format=json -f null -, then the measured values with linear=true). Ambience uses I=-26:TP=-3.
   - Short one-shots: peak-normalise with ffmpeg volume gain computed from astats peak (LUFS is unreliable under 1 s). UI to -6 dBFS, SFX to -3 dBFS, hero stings to -1.5 dBFS.
   - Export 48 kHz WAV (mono for one-shots, stereo for beds and music), then an OGG copy if sizes need it. Stay under Roblox limits: 20 MB, 7 min, 48 kHz or less.
5. Name files ss_<id>_<cue>_<variant>.wav.

### QA (one report, one listening sheet)
- qa_audio.py writes qa/report.csv: duration, sample rate, channels, peak, true peak, integrated LUFS, DC offset, leading and trailing silence, clipping, loop seam difference, file size, naming. It fails any file outside its target.
- qa_audio.py also builds one listening sheet: qa/listen_reel.wav, every cue in id order separated by 1 s of silence, with qa/listen_reel_index.txt giving timestamps. Spectrograms of the hero cues go on one contact sheet PNG.
- One review pass over the reel and report, on Mac speakers and on a phone speaker. Each cue gets keep / fix / drop. Fixes go back into cues.json or the synth parameters and the batch re-runs; no per-sound manual editing loops.
- Listening checks: does the cute cue read as cute on a phone; does the true-form turn read as the same creature turned wrong; are night loops calm enough to sit under 7 minutes; any harshness, clicks or AI artefacts; Moderate rating respected (no screams, no realistic gore).

### Routing in phase 2
Scripts and processing are code (Cursor/Grok). If a model writes the batch scripts or revises prompts, that goes to Codex on a Morphy account as one short brief with cues.json and the bible attached. Generation itself runs locally.

### Registry
Every final file gets a row: source (generated, procedural, Sonniss, Kenney, Creator Store), tool and model, prompt or script hash, licence, ai_content, status.

## Phase 3: upload and wiring (after approval)

1. Approval: Yiğit approves the audio upload, as with model re-uploads. Uploads count against the monthly quota (2,000 if ID-verified, 100 if not). P0 is 29 cues, so even the unverified quota covers P0 and P1.
2. Upload through Open Cloud Assets API (assetType "Audio") with the key kept in the environment, never printed. Upload under the owner of the experience; if the game is group-owned, upload to the group or grant the experience permission, otherwise sounds play in Studio and are silent live.
3. Moderation: poll operation status, record moderation_status and the new id per cue in the manifest. Rejected files get fixed or replaced, never re-uploaded unchanged.
4. Wiring (Cursor, code):
   - Extend common/shared/Config/Audio.luau with the new cue keys and ids; id 0 stays silent.
   - Add Ambience and Creatures SoundGroups and settings sliders.
   - Night audio: a client night layer reads the night schedule (dusk, night, dawn, happening id, announce banner) and drives musicNight, bedNight, event start/loop/end cues, with crossfades over the lighting fades.
   - True-form turns play TurnSting or the rarity variant; creature idle voices are 3D and pooled.
   - Keep the steady loop cap (5, 6 while travelling); preload night assets at dusk.
   - Gates: stylua, selene, rojo build, Lune tests (restore rewritten fixtures).
5. In-game check: one Studio play session through a full night with events forced, listening on desktop and phone; confirm every id loads (IsLoaded), levels match, and no cue is silent.
6. Vault: update Projects/SkipAndSummon/Sound-Bible.md with produced files, ids, decisions and lessons.
