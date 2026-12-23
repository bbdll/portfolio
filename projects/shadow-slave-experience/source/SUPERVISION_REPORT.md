# Supervision report

Snapshot: 25 Nov 2026, after the Vite starter entry was replaced by the scroll WebGL prototype. `npx tsc --noEmit` exited 0. This subagent could not call `move_agent_to_root` (migration handle unavailable for this chat, same note as `INSTALL_REPORT.md`). The review was done on the project path directly. The app was not rewritten.

## What watched

- `package.json`, `package-lock.json`, and installed size of `node_modules` (direct deps vs. transitive weight)
- Copyright surface: `index.html`, `DESIGN.md`, `src/**`, `public/**` (prose, images, shaders)
- Four-act plan in `DESIGN.md` against `index.html`, `src/style.css`, and `src/experience.ts`
- Audio cue hooks: `src/data/audioCues.ts`, `src/experience.ts` `syncAudio`, `#audio-toggle`, `public/audio/`
- Scaffold health: entry, typecheck, leftover Vite files, `dist/index.html`
- Skill folders under `~/.agents/skills/` whose names contain `threejs`, `gsap`, `web3d`, or `3d-sky`, plus `design-taste-frontend`

## How it works

`index.html` is a fixed full-viewport canvas (`#gl`) plus a scrolling track of four `140vh` acts: First Nightmare, Shadow Core, Awakening, Forgotten Shore. Chrome has act buttons, a sound toggle, and `#cue-label`.

`src/main.ts` loads `src/style.css`, calls `createExperience(canvas)`, and toggles `setAudioEnabled` from `#audio-toggle`. Hot reload calls `destroy()`.

`src/experience.ts` is one Three.js scene and one GSAP ScrollTrigger:

- Renderer: pixel ratio capped at 2, ACES filmic, sRGB. Background `#050506`, exponential fog.
- Lights: teal ambient `0x1a3a3c`, bone directional `0xc8bba8`, crimson point light that brightens on awaken.
- Nightmare ground disc, a transparent shader plane (`src/shaders/shadowSun.ts`) for the black sun, 120 procedural cones for the coral field, and a radius-60 backface sphere for the shore sky.
- `ScrollTrigger` on `#scroll-track` (`start: top top`, `end: bottom bottom`, `scrub: 0.65`) feeds `applyProgress`.
- Progress blends nightmare / core / awaken / shore, scales the sun, and toggles coral and sky visibility.
- Hold: while progress is between 0.2 and 0.55, a pointer-down starts a 1.2s tween of `state.hold` to 1. Pointer-up eases `hold` down to at least 0.35.
- `syncAudio` looks up `cueAtProgress`, writes `#cue-label`, and, if sound is on, creates `new Audio(cue.src)` and calls `play()`. Missing files are ignored.

Cue windows in `src/data/audioCues.ts`: nightmare `0–0.24`, core `0.24–0.48`, awaken `0.48–0.72`, shore `0.72–1`. Files expected at `public/audio/01-nightmare.mp3` through `04-shore.mp3`. That folder currently contains only `README.md`.

Direct npm dependencies stay `three@0.187.0`, `gsap@3.15.1`, `vite@8.3.8`, `typescript@7.0.2`, `@types/three@0.187.0`. No Python packages.

## Findings

### Dependencies

Curated, not a framework dump. No React, React Three Fiber, `postprocessing`, Howler, Lenis, or a second animation library.

Lockfile v3 lists 78 packages. `node_modules` is about 92 MB across 19 top-level folders. Largest app-relevant folders: `three` 20.1 MB, `gsap` 6.0 MB, `@types/three` 1.9 MB, `vite` 2.3 MB, `typescript` 2.4 MB.

`three@0.187.0` publishes no `.d.ts` files, so `@types/three` is the type source. That package’s own `dependencies` are installed even though nothing in `src/` imports them:

| Package | Version | On disk |
|---|---|---|
| `@dimforge/rapier3d-compat` | 0.12.0 | 7.2 MB |
| `fflate` | 0.8.3 | 0.8 MB |
| `meshoptimizer` | 1.1.1 | 0.3 MB |
| `@tweenjs/tween.js` | 23.1.3 | 0.2 MB |
| `@types/stats.js`, `@types/webxr` | — | types only |

The lockfile also records every OS build of Rolldown, Lightning CSS, and the TypeScript native compiler. Only the darwin-arm64 binaries are extracted. That is normal npm optional-dependency bookkeeping.

No pip install, `requirements.txt`, or Python runtime was added.

### Copyright

Page copy is short and original: “The dark does not ask permission. It only waits.”, “Hold to awaken the black sun”, “Something cold settles behind the ribs.”, “Grey sky. Black earth. A sea the color of old wounds.”, “The black sun remembers”. No passage from the novel is in `index.html`, `DESIGN.md`, or `src/`.

Meshes and the sun shader are procedural. No character art, no downloaded fanart, no vendored novel text. `public/audio/` has no media files.

Leftover Vite template files are still in the tree and unused by the current entry: `src/assets/hero.png`, `src/assets/typescript.svg`, `public/favicon.svg`, `public/icons.svg`. They are template assets, not Shadow Slave art. `dist/` also copies the two public SVGs because Vite copies `public/`.

The footer reads “Unofficial fan experience · Inspired by Shadow Slave”. `DESIGN.md` asks for “Unofficial fan experience — Shadow Slave © Guiltythree / Webnovel”.

### Four-act plan

The shipped order matches the plan: Nightmare → Shadow Core → Awakening → Forgotten Shore. CSS tokens `--void`, `--bone`, `--teal-ghost`, `--rim-crimson`, `--shore-sky`, `--coral-sea` match the design table. Display type is Cormorant Garamond; chrome and the hold hint use IBM Plex Mono. The canvas stays fixed while the copy track scrolls, which is the layered Three.js + GSAP + DOM split from `web3d-integration-patterns`.

Act 1’s on-page sentence is not the design-doc line “Are you ready to dream?”. Both lines are original. The beat text drifted.

Bloom is emissive on the coral material (`emissiveIntensity: 0.35`). `threejs-postprocessing` is installed as a skill and was not turned into an EffectComposer or an extra npm package.

### Audio cue hooks

The hook surface the VO needs is in the repo and is called:

- Four records in `audioCues`, act ids `0–3`, paths aligned with `public/audio/README.md` and `DESIGN.md`
- `cueAtProgress` is imported by `experience.ts` and used on every scroll update
- `#audio-toggle` flips `aria-pressed` and `setAudioEnabled`
- `#cue-label` shows `cue: <label>`
- `play()` failures are caught, so empty slots do not crash the page

`public/audio/` has the README only. That matches “user handles VO”.

### Skills (`~/.agents/skills/`)

Present, each with a `SKILL.md` whose frontmatter has `name` and `description`:

- `threejs-webgl` (also `references/`, `scripts/setup_scene.py`, `assets/starter_scene/`)
- `threejs-fundamentals`, `threejs-geometry`, `threejs-animation`, `threejs-lighting`, `threejs-postprocessing`, `threejs-interaction`
- `gsap-core`, `gsap-scrolltrigger`, `gsap-scrolltrigger-storytelling`
- `web3d-integration-patterns`, `3d-sky-background`
- `design-taste-frontend` (includes `scripts/gate.mjs`, so the skill is not an empty stub)
- `gsap-framer-scroll-animation` (on disk, not listed in the design skill map)

`gsap-core` and `gsap-scrolltrigger` tell the reader to use sibling skills that are not installed:

- `gsap-timeline`
- `gsap-plugins`
- `gsap-utils`
- `gsap-performance`
- `gsap-react`

`gsap-react` is irrelevant while the app stays vanilla TypeScript. `gsap-timeline` is the one that matches this scroll sequence.

`gsap-framer-scroll-animation` points at `premium-frontend-ui`, which is not installed. `high-end-visual-design` is not installed; `INSTALL_REPORT.md` records the swap to `design-taste-frontend`. That skill is written for company marketing pages and photography. The page that landed is still the dark four-act canvas, so the substitute has not pulled the layout off the plan.

### Scaffold

`src/main.ts` no longer overwrites `#app` with the Vite counter. `src/counter.ts` is gone. `createExperience` imports `three`, `gsap/ScrollTrigger`, the sun shader, and the cue map. `dist/index.html` is the fan-experience document (title “Lost from Light — A Shadow Slave Fan Experience”), so a production build has already been emitted from this markup. `tsc --noEmit` passed against the current sources.

`public/audio/README.md` says a WAV may be renamed to `.mp3`. A renamed WAV will not decode as MPEG.

## Deviations

1. **Seek is missing.** `DESIGN.md` says the engine seeks cues by scroll progress. `syncAudio` starts a new `Audio` at time 0 when the cue id changes and returns early while the id stays the same. Scrubbing inside an act does not move `currentTime`. Re-entering an act restarts the take.
2. **End of the journey drops the shore cue.** `cueAtProgress` requires `progress < c.end`. The shore window ends at `1`. ScrollTrigger reports `1` on the last frame, the lookup returns undefined, the label becomes `cue: —`, and a playing take is paused.
3. **Later acts call `play()` outside the click.** The toggle click is a user gesture, so the cue that is active at click time can start. The next cue calls `new Audio().play()` from ScrollTrigger’s scroll callback. Autoplay policy can reject that, and the empty `catch` hides it.
4. **`destroy()` is partial.** It cancels the frame loop, kills the ScrollTrigger, removes resize and pointer listeners, and calls `renderer.dispose()`. It does not pause `currentAudio`, dispose geometries or materials, kill `holdTween`, or remove the act-button listeners (those closures are never stored). Hot reload can overlap voiceover.
5. **Act buttons use a different progress map than the scroller.** Clicks scroll to `scrollHeight * [0.05, 0.32, 0.55, 0.82] - innerHeight * 0.2`. For this trigger, progress `p` corresponds to `p * (scrollHeight - innerHeight)`. Nav highlight cuts are `0.25 / 0.50 / 0.75`. Audio cuts are `0.24 / 0.48 / 0.72`. The three partitions disagree, and the button targets do not land on either set.
6. **Hold is global.** `pointerdown` is on `window`. A click on Core, Awaken, or Sound, while progress is between 0.2 and 0.55, also runs the 1.2s sun tween.
7. **Shore sky fights the fog.** The dome is a flat `#6A6A6E` `MeshBasicMaterial` with fog left on, radius 60, fog density about `0.02` once the shore blend is up. Exp2 fog at that distance pulls the dome toward the background color, so the grey sky is easy to lose. `3d-sky-background` asks for fog disabled on the sky (or a direction gradient) and for the dome to follow camera translation. The scene does none of that. A second renderer was correctly avoided.
8. **Fonts can desync ScrollTrigger.** Cormorant Garamond loads from Google Fonts after the trigger is created. Nothing calls `ScrollTrigger.refresh()` on `document.fonts.ready`.
9. **Reduced motion is unhandled.** `gsap-core` expects `gsap.matchMedia()` for `prefers-reduced-motion`. Hold and scrub always run.
10. **Scrub path allocates.** Each `onUpdate` assigns a new `FogExp2` and a new `Color`. Behavior is right; the garbage is unnecessary.

## Corrections

Keep the dependency set as it is. Do not add Rapier, postprocessing, or a second animation library to the app. `@types/three` may stay; the 7.2 MB Rapier download comes with it and should remain unimported.

1. Close the last cue window: for the shore record, treat `progress === 1` as inside the cue (`<= end` on the final item, or an end slightly above 1).
2. Keep a single `HTMLAudioElement`. Call `play()` in the toggle’s click handler. On cue change, set `src` and `currentTime` from `(progress - start) / (end - start)` after `loadedmetadata`. Pause that element inside `destroy()`.
3. Drive the act buttons from the same edges as `audioCues` (`0`, `0.24`, `0.48`, `0.72`) via `scrollTop = progress * (document.documentElement.scrollHeight - window.innerHeight)`, or scroll each `section.act` to `offsetTop`.
4. Start the hold only when the event target is the canvas, or ignore events whose target is a `button`.
5. Set the sky material so it does not receive fog (`fog: false` on that material). Leave it a single dome; do not add a panorama file or a second renderer.
6. Call `ScrollTrigger.refresh()` when `document.fonts.ready` resolves.
7. Put the Guiltythree / Webnovel credit line from `DESIGN.md` on the footer.
8. Delete `src/assets/hero.png`, `src/assets/typescript.svg`, `public/favicon.svg`, and `public/icons.svg` once nothing references them. Tell the VO drop to be real MPEG files named `01-nightmare.mp3` … `04-shore.mp3`, or point `src` at `.wav` if the takes stay WAV.
9. If another GSAP skill is installed later, install `gsap-timeline`. Skip `gsap-react` for this vanilla entry.
