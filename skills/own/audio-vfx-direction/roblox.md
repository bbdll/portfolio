# audio-vfx-direction: Roblox

## Sources
Creator Hub docs on audio, SoundService, audio upload limits and permissions, particle emitters, post effects (fetch live).

## Metrics
Concurrent sound voices, audio memory, particle count, overdraw on mobile.

## Budgets
Concurrent SFX voices, particle counts per effect, emitter counts: [EST] until profiled on the reference phone. Audio length/size upload limits: verify in current docs.

Loudness profile [EST]: SFX and cues mixed to stay audible on phone speakers; music lower than cues; normalise all files. Finalise after listening test.

## Export
Upload audio via Creator Hub/Open Cloud as allowed; record `upload_id`, `moderation_status`. Formats and limits: verify in current docs.

## QA thresholds
Core audio QA script, plus: phone-speaker listening check on the low-end Android reference phone; check SoundService and rolloff (`RollOffMinDistance`/`RollOffMaxDistance`) don't make key cues inaudible on small speakers. VFX GIFs checked at lowest graphics quality.

## Compliance
Audio uploads go through moderation and have privacy/permissions; third-party audio licences via intake gate.

## Money asks
Paid audio packs, commissioned music, AI voice/music plan fees. Log in `~/.ai-usage/money-asks.md`.
