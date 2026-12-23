---
name: audio-vfx-direction
description: >-
  Use when planning, generating, processing or QA-checking game audio (music,
  SFX, voice) or VFX (shaders, particles, flipbooks), writing the sound or VFX
  style rules, or deciding audio middleware, for a Roblox or Steam game.
---
# Audio and VFX direction

Load this core + the platform file. Audio files and VFX assets are registered in the one registry (`asset-intake-and-registry`), which also handles third-party intake and licences.

## Audio
1. **Sound style bible**: Grok writes it (`templates.md`). Paid-model polish only if audio is a design pillar, as a one-shot brief (`paid-model-one-shot-brief`).
2. **Adaptive music design before generation**: states (menu, explore, combat, boss, win/lose), stems, transitions, tempo/key continuity.
3. **Middleware decision record** (`docs/decisions.md`): FMOD, Wwise or native engine audio; check licence terms and fees (fees are a money ask).
4. **AI music**: check commercial terms per plan, legal risk of ownership, and Content ID claims on streamers' YouTube videos. Default: licensed or commissioned music for the main theme (`project-risk-and-money` needs table, row 7).
5. **AI voice / TTS**: consent of any cloned voice, licence for commercial game use, and disclosure.
6. **Variation pipeline (Grok scripts)**: pitch, time-stretch, layering, normalise, trim silence, loop seams, naming convention. Generate a few sources, derive variations.
7. **Audio QA script**: sample rate, peak, LUFS, DC offset, silence, clicks, loop seams, naming. Per-platform loudness profiles [EST] in platform files.
8. Third-party sounds only through the intake gate.

## VFX
1. **Style rules**: shape language matching the art style; one colour per gameplay meaning (damage, heal, buff, danger, reward); timing = anticipation, impact, dissipation; readability over spectacle.
2. Grok writes shaders and particle presets; reuse a small preset library.
3. Flipbooks from scripted Blender simulations (paid runs write scripts, Grok runs `blender -b -P`). EmberGen is paid: money ask.
4. **Budgets**: overdraw, particles per effect, atlas size [EST until profiled]; platform values in platform files.
5. **QA**: GIF/flipbook renders of every effect on a grey background and a busy gameplay background.
6. **Photosensitivity**: flash check with PEAT (free) or Harding FPA (paid) (`project-risk-and-money` needs table, row 8), not model judgement. Reduce-flashing option from day one.

## Gore, blood and maturity label (added 2026-12-16)
- Pick the target content-maturity label BEFORE designing hit/gore VFX; answer the questionnaire for the most extreme content the game can show (including settings/modes), not the default.
- Keep gore stylised: non-blood colours (e.g. purple goo, white, element colour), cartoon shapes, short-lived droplets; no pooling, persistent stains, wound decals, severed parts. Realistic dark-red liquid, persistent decals or dismemberment push the label up (dismemberment is a Restricted-level example).
- A player toggle that reduces gore does NOT lower the label; the label covers the maximum the game can show. If offered, default to the stylised option and cap it with one shared config value.
- Hit feel comes from timing, sound and motion: hit-stop, target flash (pooled Highlight), impact burst, stagger, damage number, layered sound; slash bursts stay in the attacker's frontal arc.
- Store art (icon/thumbnails) must match the in-game content level.
- Sources: Roblox Dev Vault (~/Documents/Roblox-dev-Academy: Roblox dev Academy + Millionaires Club + AI Maxing archives) and LihFolk Vault V2 (~/ai-skills/v2-vault/LihFolk Vault V2, CC BY 4.0, credit "LihFolk Vault V2"), read 2026-12-16. Rules paraphrased.

## Review
Hero audio/VFX go on the weekly contact sheet (link + short clips/GIFs), shown, not asked. Grok auto-rejects only clear failures.

## Routing
Routing: Grok does all code, prep, drafts and research; Claude/ChatGPT only for a few high-impact design jobs, as one-shot briefs in isolated folders (`multi-ai-task-routing-token-budget`, `paid-model-one-shot-brief`). Model ids only via aliases in `~/.ai-usage/models.md`. Never lower quality to save tokens. Long jobs run visibly on the user's Mac.

## Helpers
`roblox.md`, `steam.md`, `templates.md`.
