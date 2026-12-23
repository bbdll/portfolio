# Soundtrack

The site plays one looping track for its whole length (`src/data/audioCues.ts` → `soundtrack`). It starts when the reader turns sound on and never switches or restarts between beats.

| File | Use |
|---|---|
| `04-shore.mp3` | Single site-wide loop |

Processing: leading 0.2 s and trailing silence trimmed, 0.4 s fade at the loop end, linear loudness normalisation to −16 LUFS integrated (true peak −1.4 dBTP), MP3 160 kbps CBR, 48 kHz stereo (ffmpeg loudnorm, two-pass). 11.1 MB → 6.9 MB, 5:45.

## Audio credits

| File | Title | Artist | Source | Licence |
|---|---|---|---|---|
| `04-shore.mp3` | Dark Cinematic Atmospheric Trailer | sigmaeffect | [Pixabay 464379](https://pixabay.com/music/electronic-dark-cinematic-atmospheric-trailer-464379/) | [Pixabay Content License](https://pixabay.com/service/license-summary/) |
