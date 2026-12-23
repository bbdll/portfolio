# Supervision

## What is watched

- Dependencies in `package.json` (bloat / unrelated installs)
- Copyright (no novel quotes, no vendored fanart)
- 4-act design alignment (Nightmare → Core → Awaken → Shore)
- Audio cue hooks for user VO
- Skill coverage under `~/.agents/skills/`
- Build health (`npm run build`)

## How it works

1. A background supervision subagent reviews the repo after scaffolds/changes.
2. Primary supervisor attempt used Claude Opus 5.5 / Sonnet 5.5 → **failed** (weekly quota).
3. Replacement supervisor: **Grok 4.7** (`76ce1d71-2c1a-427c-a14d-54b8ca3d236a`).
4. This file is the human-readable contract; agent may append `SUPERVISION_REPORT.md`.

## Status snapshot (parent agent)

- Skills: threejs suite + gsap + storytelling + sky + design-taste installed to `~/.agents/skills/`
- npm: vite, typescript, three, gsap only (curated)
- Scaffold: scroll WebGL prototype with hold-to-awaken + audio cue map
