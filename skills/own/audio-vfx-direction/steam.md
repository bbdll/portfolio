# audio-vfx-direction: Steam

## Sources
Engine audio docs (after engine choice), middleware licence pages, Steamworks docs; PEAT / Harding FPA docs for flash testing.

## Metrics
Voices, CPU cost of audio/VFX, overdraw, GPU particle cost, frame time impact.

## Budgets
Overdraw, particles per effect, atlas size within the scene budgets of `3d-asset-pipeline/steam.md`: [EST] until profiled.

Loudness profile [EST]: Integrated loudness targets per bus (music, SFX, UI, dialogue), true-peak ceiling; finalise with mastering/listening on real speakers (`project-risk-and-money` needs table, row 7).

## Export
Engine formats after engine choice; middleware banks if chosen.

## QA thresholds
Core audio QA script; listening on real speakers; VFX GIF check; photosensitivity test with PEAT or Harding FPA.

## Compliance
AI music/voice disclosure in Steam AI content disclosure; Content ID risk for streamers; accessibility options (subtitles, reduce flashing) from day one.

## Money asks
Middleware fees, EmberGen, commissioned composer/main theme, Harding FPA, paid audio libraries. Log in `~/.ai-usage/money-asks.md`.
