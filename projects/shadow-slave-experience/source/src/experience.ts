import * as THREE from 'three'
import gsap from 'gsap'
import { ScrollTrigger } from 'gsap/ScrollTrigger'
import { shadowSunFragment, shadowSunVertex } from './shaders/shadowSun'
import { createTransitionOverlay } from './shaders/transitionOverlay'
import { createNightmare } from './scenes/nightmare'
import { createThrone, THRONE_BEAT } from './scenes/throne'
import { createShards } from './scenes/shards'
import { createShore, type ShoreFx } from './scenes/shore'
import { createArtBeats } from './scenes/artBeats'
import { createCoreAmbience } from './scenes/coreAmbience'
import { createAtmosphere } from './scenes/atmosphere'
import { configurePlates } from './scenes/plateKit'
import { createSignals } from './core/signals'
import { applyLens, lensIn, lensOut, lensScale, setLens } from './core/lens'
import { cameraPoseAt, restPose } from './data/cameraPath'
import { createHoldCursor, type CursorMode } from './ui/holdCursor'
import { createMagnet } from './ui/magnet'
import { createAudioBars } from './ui/audioBars'
import { createKaraoke, createStagger } from './ui/typeset'
import { createReveals } from './ui/stripReveal'
import { createSeamStrips } from './ui/seamStrips'
import { createSpellHud } from './ui/spellHud'
import { CUTS, createActCuts } from './ui/actCuts'
import { actTitleAtProgress, soundtrack } from './data/audioCues'
import { actNavTargets, actRanges, beatAt, beatIndexAt, beats, holdBeat, holdBeats, holdEnd, type PlacedBeat } from './data/beats'

gsap.registerPlugin(ScrollTrigger)

// Screen corners in uv, for the portal's cover radius
const CORNERS = [[0, 0], [1, 0], [0, 1], [1, 1]] as const

export type ExperienceApi = {
  destroy: () => void
  /** Resolves false when sound was requested on but `play()` was blocked. */
  setAudioEnabled: (on: boolean) => Promise<boolean>
  /** Resolves once the first frame is ready: the act-0 plates are up (past their load-in) and every shader is compiled */
  warmup: () => Promise<void>
  /** The loader is leaving: play the beat 1 lockup and re-measure */
  enter: () => void
}

export function createExperience(canvas: HTMLCanvasElement): ExperienceApi {
  const renderer = new THREE.WebGLRenderer({
    canvas,
    antialias: true,
    alpha: false,
    powerPreference: 'high-performance',
  })
  const coarse = window.matchMedia('(pointer: coarse)').matches
  const pixelRatio = () => (coarse ? 1 : Math.min(window.devicePixelRatio, 1.5))
  renderer.setPixelRatio(pixelRatio())
  renderer.setSize(window.innerWidth, window.innerHeight)
  renderer.outputColorSpace = THREE.SRGBColorSpace
  renderer.toneMapping = THREE.ACESFilmicToneMapping
  renderer.toneMappingExposure = 1.05
  configurePlates(renderer)

  // Palette (DESIGN.md), allocated once and mixed in applyProgress
  const VOID = new THREE.Color(0x050506)
  const NIGHTMARE_HAZE = new THREE.Color(0x0a1a1c) // void tinted toward --teal-ghost
  const SHORE_FOG = new THREE.Color(0x4a4a50)
  const SHORE_SKY = new THREE.Color(0x6a6a6e)
  const TEAL_GHOST = new THREE.Color(0x1a3a3c)
  const WARM_AMBIENT = new THREE.Color(0x3a3030)
  const BONE = new THREE.Color(0xc8bba8)
  // Luminance-matched greys for the Awakening dissolve
  const MONO_AMBIENT = new THREE.Color(0x333333)
  const MONO_KEY = new THREE.Color(0xbcbcbc)
  // Crimson rim climbs from low behind the sun, then settles at the Shore rim position
  const RIM_LOW = new THREE.Vector3(0.4, -0.5, -2.2)
  const RIM_HIGH = new THREE.Vector3(0.9, 2.8, -1.6)
  const RIM_SHORE = new THREE.Vector3(2, 2, 4)

  const background = new THREE.Color(0x050506)
  const fog = new THREE.FogExp2(0x050506, 0.045)
  const scene = new THREE.Scene()
  scene.background = background
  scene.fog = fog

  const camera = new THREE.PerspectiveCamera(
    42,
    window.innerWidth / window.innerHeight,
    0.1,
    200,
  )
  camera.position.set(0, 1.2, 8)

  // --- Lights (threejs-lighting) ---
  const ambient = new THREE.AmbientLight(0x1a3a3c, 0.55)
  scene.add(ambient)

  const key = new THREE.DirectionalLight(0xc8bba8, 1.1)
  key.position.set(-4, 6, 3)
  scene.add(key)

  const rim = new THREE.PointLight(0x8b1a1a, 0, 40, 2)
  rim.position.set(2, 2, 4)
  scene.add(rim)

  // --- Nightmare ground ---
  const groundMat = new THREE.MeshStandardMaterial({
    color: 0x0a0a0c,
    roughness: 0.92,
    metalness: 0.05,
  })
  const ground = new THREE.Mesh(new THREE.CircleGeometry(18, 64), groundMat)
  ground.rotation.x = -Math.PI / 2
  ground.position.y = -1.2
  scene.add(ground)

  // --- Shadow sun (shader) ---
  const sunMat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    uniforms: {
      uTime: { value: 0 },
      uAwaken: { value: 0 },
      uCrimson: { value: 0 },
      uRimRed: { value: 0 },
    },
    vertexShader: shadowSunVertex,
    fragmentShader: shadowSunFragment,
  })
  const sun = new THREE.Mesh(new THREE.PlaneGeometry(3.2, 3.2), sunMat)
  sun.position.set(0, 1.4, 0)
  scene.add(sun)

  // --- Sky dome for Shore (unfogged, untonemapped so it lands on --shore-sky) ---
  const skyMat = new THREE.MeshBasicMaterial({
    color: 0x6a6a6e,
    side: THREE.BackSide,
    fog: false,
    toneMapped: false,
  })
  const sky = new THREE.Mesh(new THREE.SphereGeometry(60, 32, 16), skyMat)
  sky.visible = false
  scene.add(sky)

  // --- Act 0 set (haze, ridge, beat 3 eye) and the beat 4–7 transition overlay + grain ---
  const nightmare = createNightmare(background)
  scene.add(nightmare.group)
  const overlay = createTransitionOverlay(coarse)
  scene.add(overlay.mesh)

  const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches
  // Hover, magnet and cursor follow need a mouse-like pointer
  const fine = window.matchMedia('(hover: hover) and (pointer: fine)').matches && !coarse
  // Reduced motion: no grain, no cracks, frozen time (set in tick)
  if (reduceMotion) overlay.uniforms.uGrain.value = 0

  // The shared pointer + scroll-velocity bus; every layer reads `signals.state`, nothing adds its own listener
  const signals = createSignals()
  // Pointer parallax for the art plates: the bus's pointer target, damped slower (fine pointers only; zero under reduced motion)
  const pointer = new THREE.Vector2()

  // Plates upload and compile as soon as they load (ahead of their beat), not on their first frame
  const prepare = (group: THREE.Group, textures: THREE.Texture[]) => {
    const was = group.visible
    group.visible = true
    textures.forEach((t) => renderer.initTexture(t))
    void renderer.compileAsync(group, camera, scene).catch(() => {})
    group.visible = was
  }

  // --- Beat 10 throne set and the beats 12-14 Shore (NotEpic's paintings, layered), camera-space ---
  const throne = createThrone({ reduceMotion, pointer, prepare })
  camera.add(throne.group)
  const shoreSet = createShore({ reduceMotion, pointer, prepare })
  camera.add(shoreSet.group)

  // --- The single-plate beats (1-3, 6, 8, 9, 11, 15, 16) ---
  const art = createArtBeats({ reduceMotion, prepare })
  scene.add(art.group)
  const artFrame = {
    aspect: 1,
    bufferHeight: 900,
    pointer,
    fog: new THREE.Color(),
    sun: { ndc: new THREE.Vector2(), radius: 0 },
    // Beat 1's entrance after the loader (enter() plays it); at rest at once under reduced motion
    intro: reduceMotion ? 1 : 0,
  }

  // Plate residency by act: the current act loads now, the next one when the page is idle, and acts two
  // or more away are freed (the one just left stays, for scrolling back)
  const residents = [...art.plates, throne, shoreSet]
  let residentAct = -1
  // An act-nav jump pins its target act so the acts passed on the way don't free it before arrival
  let pinnedAct = -1
  let idleHandle = 0
  const whenIdle = (fn: () => void) =>
    typeof requestIdleCallback === 'function' ? requestIdleCallback(fn, { timeout: 1000 }) : window.setTimeout(fn, 300)
  const cancelIdle = (h: number) => (typeof cancelIdleCallback === 'function' ? cancelIdleCallback(h) : window.clearTimeout(h))
  function manageResidency(act: number) {
    if (act === residentAct) return
    residentAct = act
    if (act === pinnedAct) pinnedAct = -1
    for (const r of residents) {
      if (r.act === act) r.load()
      else if (Math.abs(r.act - act) >= 2 && r.act !== pinnedAct) r.unload()
    }
    // The next act decodes early (by ~1 s at the latest), well before its first dissolve
    cancelIdle(idleHandle)
    idleHandle = whenIdle(() => residents.forEach((r) => r.act === act + 1 && r.load()))
  }

  // --- Beat 5: embers, chain glints and low fog over the ink while the reader holds ---
  const coreAmbience = createCoreAmbience({ reduceMotion })
  scene.add(coreAmbience.group)

  // --- Ash, motes, embers and spray: three depth layers per act on the bus (none under reduced motion) ---
  const atmosphere = reduceMotion ? null : createAtmosphere({ coarse })
  if (atmosphere) scene.add(atmosphere.group)

  // --- Beats 8-9 obsidian shards, also camera-space; compiled up front so the first frame doesn't hitch ---
  const shards = createShards()
  camera.add(shards.mesh)
  shards.mesh.visible = true
  void renderer.compileAsync(shards.mesh, camera, scene).catch(() => {})
  shards.mesh.visible = false
  scene.add(camera)

  // --- State ---
  const state = {
    progress: 0,
    hold: 0,
    audioOn: false,
  }
  // One-shot hold completion: crack flare, ink clear, camera shake (all 0..1)
  const fx = { flare: 0, clear: 0, shake: 0 }
  // Fallback birth (0..1, linear like state.hold) for readers who scroll past the hold
  const auto = { birth: 0 }
  // Shore: the beat 12 hold's linear progress, and the punch / beat 14 inverse one-shots (0..1)
  const shoreHoldState = { hold: 0 }
  const shoreFx = { reveal: 0, glow: 0, flash: 0, shake: 0, inverse: 0 }
  const shoreIn: ShoreFx = { reveal: 0, glow: 0, flash: 0, shake: 0 }
  // The plate (or the coda's black) covers the frame: the ground and sky dome stop drawing
  let worldHidden = false
  let skyWanted = false

  const TARGET_VOLUME = 0.85
  const audioFade = reduceMotion ? 0 : 0.6
  const track = new Audio(soundtrack.src)
  track.loop = true
  track.preload = 'metadata'
  track.volume = 0
  let soundtrackStarted = false
  let volumeTween: gsap.core.Tween | null = null

  const cueLabel = document.getElementById('cue-label')
  const holdControl = document.getElementById('hold-control') as HTMLButtonElement | null
  const holdFill = holdControl?.querySelector<HTMLElement>('.hold-control__fill')
  const holdText = holdControl?.querySelector<HTMLElement>('.hold-control__text')

  function updateActCueLabel(progress: number) {
    const nextCue = `cue: ${actTitleAtProgress(progress)}`
    if (cueLabel && cueLabel.textContent !== nextCue) cueLabel.textContent = nextCue
  }

  function killVolumeTween() {
    volumeTween?.kill()
    volumeTween = null
  }

  function rampVolume(to: number, onDone?: () => void) {
    killVolumeTween()
    if (audioFade <= 0) {
      track.volume = to
      onDone?.()
      return
    }
    volumeTween = gsap.to(track, {
      volume: to,
      duration: audioFade,
      ease: 'power1.inOut',
      onComplete: onDone,
    })
  }

  const onVisibility = () => {
    if (document.hidden) {
      killVolumeTween()
      track.pause()
      return
    }
    if (state.audioOn && track.paused) {
      void track.play().catch(() => {
        state.audioOn = false
      })
      rampVolume(TARGET_VOLUME)
    }
  }
  document.addEventListener('visibilitychange', onVisibility)

  // Scroll inputs to the sun, cached so hold tweens can redraw it without
  // re-running fog, lights, DOM and audio sync every frame
  const sunIn = { core: 0, climb: 0, rimRed: 0, shore: 0, scrub: 0, gone: 0, before: 0, covered: false }

  function applySun() {
    // Birth: linear hold (or fallback) progress shaped with power2.out (gsap's curve: 1 - (1 - t)^2)
    const h = Math.max(state.hold, auto.birth)
    const birth = 1 - (1 - h) * (1 - h)
    // Before the hold, Core only hints at the sun
    // Gone for good once the beat 10 void takes the frame
    // Scrolled back above beat 5 (under the beat 4 ink), a sun born earlier is not there yet
    const presence = Math.max(sunIn.core * 0.06, birth) * (1 - sunIn.shore * 0.7) * (1 - sunIn.gone) * (1 - sunIn.before)
    sun.visible = presence > 0.002 && !sunIn.covered
    sunMat.uniforms.uAwaken.value = presence
    sunMat.uniforms.uCrimson.value = sunIn.climb
    sunMat.uniforms.uRimRed.value = sunIn.rimRed
    sun.scale.setScalar(2.2 * (0.25 + 0.75 * birth) * (1 + sunIn.scrub * 0.18))
  }

  const navButtons = [...document.querySelectorAll<HTMLButtonElement>('.acts button')]
  const beatTexts = [...document.querySelectorAll<HTMLElement>('.beat-text')]
  // Boxes the cracks stay out of: header, footer, and the hold beat's lower-left type
  const chromeBoxes: Element[][] = [
    [...document.querySelectorAll('header.chrome')],
    [...document.querySelectorAll('footer.chrome')],
    [...(beatTexts[beats.indexOf(holdBeat)]?.children ?? [])],
  ]
  const progressFill = document.getElementById('progress-fill')
  const footer = document.querySelector('footer.chrome')
  const codaText = beatTexts[beats.length - 1]
  const codaKicker = codaText?.querySelector<HTMLElement>('.beat-kicker')
  const codaWords = [...(codaText?.querySelectorAll<HTMLElement>('.coda-word') ?? [])]
  const codaCredit = codaText?.querySelector<HTMLElement>('.beat-caption')
  // Reduced motion keeps the fades (opacity only) and drops the rise
  const reveal = (el: HTMLElement, t: number) => {
    el.style.opacity = String(t)
    if (!reduceMotion) el.style.transform = `translate3d(0, ${(1 - t) * 0.45}em, 0)`
  }

  // Act-door type (beats 1, 8, 10): staggered entrance, then karaoke; the coda sings over its own word spans
  const staggers = new Map<number, ReturnType<typeof createStagger>>()
  const karaokeWords = new Map<number, HTMLElement[]>()
  beats.forEach((b, i) => {
    const el = beatTexts[i]
    if (!el || !b.typeset) return
    staggers.set(i, createStagger(el))
    karaokeWords.set(i, [...el.querySelectorAll<HTMLElement>('.tw')])
  })
  if (codaText && codaWords.length) karaokeWords.set(beats.length - 1, codaWords)
  const karaoke = createKaraoke()
  // Beats 2, 3, 9, 14: clip-path caption wipes; beat 14's strips wipe to the cut line (ui/seamStrips.ts)
  const reveals = createReveals(beats, beatTexts, reduceMotion)
  const seam = createSeamStrips({ reduceMotion })
  const SEAM_BEAT = beats.findIndex((b) => b.id === 'seam')
  const seamIn = { o: 0, local: 0 }
  // Spell lines, top left; beat 5's waits for the hold (ui/spellHud.ts)
  const hud = createSpellHud(beats, {
    reduceMotion,
    held: (bi) => holdSlots.some((h) => h.beat === beats[bi] && h.complete),
  })
  // The lockup's entrance waits under the loader (enter() plays it)
  let entered = false
  // Act-boundary cuts through black (ui/actCuts.ts). The incoming beat's type waits under the card, and its
  // typeset entrance plays as the card lifts
  const cuts = createActCuts({ reduceMotion })
  let pendingStagger = -1

  let lastBeatIndex = -1
  let onShore = false
  let lastNavAct = -1
  const camBase = new THREE.Vector3()
  const camTarget = new THREE.Vector3()
  const camLook = new THREE.Vector3()
  const shakeOffset = new THREE.Vector3()
  const nmIn = { fade: 0, ridge: 0, eye: 0, walk: 0 }
  let time = 0

  // Live look from the signal bus, added on top of the scroll framing and the shake. The lerped pointer turns
  // the head toward it and steps it a little that way; scroll speed nods it forward (down the page) or back.
  // Reduced motion: none of it. Touch: no pointer look, a smaller nod. Centred and idle, the camera is exactly the scroll's
  const LOOK_YAW = THREE.MathUtils.degToRad(0.9)
  const LOOK_PITCH = THREE.MathUtils.degToRad(0.6)
  const LOOK_SHIFT = 0.09 // world units at the screen edge: near things slide further than far ones
  const NOD_PITCH = THREE.MathUtils.degToRad(0.5) // at full scroll velocity
  const NOD_ROLL = THREE.MathUtils.degToRad(0.12)
  const lookGain = reduceMotion || coarse ? 0 : 1
  const nodGain = reduceMotion ? 0 : coarse ? 0.4 : 1

  // The authored camera path (data/cameraPath.ts): push, pan and roll through the lens, fov on the 3D camera.
  // Sampled from the scrubbed progress in applyProgress; at rest under reduced motion
  const camPose = restPose()

  function placeCamera() {
    camera.position.copy(camBase)
    camLook.copy(camTarget)
    if (fx.shake > 0) {
      // Decaying noise shake: incommensurate sines, translated so the view doesn't swing
      shakeOffset.set(
        Math.sin(time * 47) * 0.6 + Math.sin(time * 83 + 1.3) * 0.4,
        Math.sin(time * 59 + 2.1) * 0.6 + Math.sin(time * 97) * 0.4,
        0,
      ).multiplyScalar(fx.shake * 0.05)
      camera.position.add(shakeOffset)
      camLook.add(shakeOffset)
    }
    camera.lookAt(camLook)
    const sig = signals.state
    const lx = sig.pointer.x * lookGain
    const ly = sig.pointer.y * lookGain
    const nod = sig.velocity * nodGain
    if (lx !== 0 || ly !== 0) {
      camera.translateX(lx * LOOK_SHIFT)
      camera.translateY(ly * LOOK_SHIFT * 0.6)
      camera.rotateY(-lx * LOOK_YAW)
    }
    const pitch = ly * LOOK_PITCH - nod * NOD_PITCH
    if (pitch !== 0) camera.rotateX(pitch)
    if (nod !== 0) camera.rotateZ(-nod * NOD_ROLL)
    if (camera.fov !== camPose.fov) camera.fov = camPose.fov
    camera.updateProjectionMatrix()
    setLens(camPose, camera.aspect)
    applyLens(camera)
  }

  // Overlay ranges, all from beats.ts: bleed in beat 4, cracks in beat 5, portal in 6–7
  const OVERLAY_START = beatAt(4)
  const OVERLAY_END = beatAt(7, 1)
  const SUN_DISC = 0.42 * 1.6 // disc edge in sun-plane units before scaling
  const sunScreen = new THREE.Vector3()
  const corner = new THREE.Vector2()

  function updateOverlay() {
    const p = state.progress
    const u = overlay.uniforms
    u.uTime.value = time
    u.uScroll.value = p
    u.uProgress.value = reduceMotion ? 0 : Math.min(1, Math.max(0, (p - OVERLAY_START) / (OVERLAY_END - OVERLAY_START)))
    const inRange = p >= OVERLAY_START && p <= OVERLAY_END
    // Without a hold the ink still clears by beat 6; after one it clears with the shake
    const clear = Math.max(
      smoothstep(beatAt(5, 0.75), beatAt(5, 1), p),
      sunHold.complete ? fx.clear * smoothstep(beatAt(5), beatAt(5, 0.12), p) : 0,
    )
    const bleed = smoothstep(beatAt(4, 0.05), beatAt(4, 0.92), p)
    const portal = ramp(beatAt(7, 0.05), beatAt(7, 0.8), p)
    u.uInk.value = inRange && bleed > 0 ? 1 - clear : 0
    u.uBleed.value = bleed
    u.uCrack.value = !reduceMotion && inRange && p >= holdBeat.start ? 1 - clear : 0
    u.uHold.value = state.hold
    u.uFlare.value = fx.flare
    u.uPortal.value = portal
    u.uPortalAlpha.value = inRange ? smoothstep(0, 0.08, portal) * (1 - smoothstep(beatAt(7, 0.92), beatAt(7, 1), p)) : 0

    // Hide the sun while the matte fully covers it
    const covered = portal >= 0.98 && u.uPortalAlpha.value >= 0.999
    if (covered !== sunIn.covered) {
      sunIn.covered = covered
      applySun()
    }

    if (u.uCrack.value > 0 || u.uPortalAlpha.value > 0) {
      // Centre on the sun's screen position; the disc radius is its projected size
      camera.updateMatrixWorld()
      sunScreen.copy(sun.position).project(camera)
      const c = u.uCenter.value.set(sunScreen.x * 0.5 + 0.5, sunScreen.y * 0.5 + 0.5)
      const res = u.uResolution.value
      const aspect = res.x / res.y
      let cover = 0
      for (const [x, y] of CORNERS) {
        cover = Math.max(cover, corner.set((x - c.x) * aspect, y - c.y).length())
      }
      const dist = camera.position.distanceTo(sun.position)
      const disc = (SUN_DISC * sun.scale.x * lensScale()) / (2 * dist * Math.tan(THREE.MathUtils.degToRad(camera.fov / 2)))
      u.uRadius.value = THREE.MathUtils.lerp(disc * 0.85, cover * 1.15 + u.uSoftness.value, portal * portal)
    }

    u.uInverse.value = shoreFx.inverse
    // Scroll energy faintly breathes the frame: edge vignette and a little more grain. Static under reduced motion
    u.uBreath.value = reduceMotion ? 0 : signals.state.energy
    overlay.mesh.visible =
      !document.hidden &&
      (u.uGrain.value > 0 ||
        u.uBreath.value > 0 || u.uInk.value > 0 || u.uCrack.value * u.uHold.value > 0 || u.uPortalAlpha.value > 0 || u.uInverse.value > 0)
  }

  function applyProgress(p: number) {
    state.progress = p
    // Act blends, keyed to beats (beatAt(n, t) = progress t of the way through beat n)
    const nightmare = 1 - smoothstep(beatAt(4, 0.7), beatAt(5, 0.4), p)
    const core = smoothstep(beatAt(4, 0.8), beatAt(5, 0.3), p) * (1 - smoothstep(beatAt(7, 0.3), beatAt(8, 0.5), p))
    const awaken = smoothstep(beatAt(8), beatAt(9, 0.4), p)
    const shore = smoothstep(beatAt(11, 0.5), beatAt(12, 0.35), p)
    // Beat 11 valley: the drained void hands over to empty grey air before the Shore
    const valley = smoothstep(beatAt(10, 0.9), beatAt(11), p) * (1 - shore)

    // Fog: teal haze in the Nightmare that thickens (closes in) as you scroll,
    // thinning through Core/Awakening, then grey and sparse on the Shore.
    const closeIn = smoothstep(beatAt(1, 0.5), beatAt(4, 0.8), p)
    const nightmareDensity = 0.07 + closeIn * 0.04
    fog.density = THREE.MathUtils.lerp(
      THREE.MathUtils.lerp(THREE.MathUtils.lerp(0.02, nightmareDensity, nightmare), 0.09, valley),
      0.008,
      shore,
    )
    fog.color.lerpColors(VOID, NIGHTMARE_HAZE, nightmare).lerp(SHORE_SKY, valley).lerp(SHORE_FOG, shore)
    // Background matches fog so the confined volume has no visible edge,
    // then rises to the Shore sky; the dome copies it so it appears without a pop.
    // The coda takes the world to black under its type
    const codaDark = smoothstep(beatAt(15, 0.82), CUTS[3].at, p)
    background.copy(fog.color).lerp(SHORE_SKY, shore).lerp(VOID, codaDark)
    skyMat.color.copy(background)
    // Scrolled grain: 6% through Core/Awakening, 10% from the valley into the Shore (style bible §2)
    if (!reduceMotion) overlay.uniforms.uGrain.value = 0.06 + 0.04 * smoothstep(beatAt(11, 0.6), beatAt(12), p)

    // Awakening: colour drains to grey, then the Shore hands the warm light back
    const mono = smoothstep(beatAt(7, 0.3), beatAt(8, 0.6), p) * (1 - shore)
    const climb = smoothstep(beatAt(8), beatAt(10, 0.5), p)

    ambient.color.lerpColors(WARM_AMBIENT, TEAL_GHOST, nightmare).lerp(MONO_AMBIENT, mono)
    ambient.intensity = 0.4 - nightmare * 0.1 + shore * 0.5
    key.color.lerpColors(BONE, MONO_KEY, mono)
    key.intensity = 1.1 - mono * 0.3

    // Rim rises with scroll and brightens as it climbs; Shore lands on 6 at (2, 2, 4)
    rim.position.lerpVectors(RIM_LOW, RIM_HIGH, climb).lerp(RIM_SHORE, shore)
    rim.intensity = THREE.MathUtils.lerp(climb * 6 * (1 - valley), 6, shore)

    sunIn.core = core
    sunIn.climb = climb
    // Steel through Core (5–7); the whole rim is crimson by mid beat 8
    sunIn.rimRed = smoothstep(beatAt(8), beatAt(8, 0.5), p)
    sunIn.shore = shore
    sunIn.scrub = smoothstep(beatAt(5), beatAt(8, 0.5), p)
    // The sun and its rim fade out as the beat 10 void comes in over it
    sunIn.gone = smoothstep(beatAt(9, 0.65), beatAt(10, 0.02), p)
    sunIn.before = 1 - smoothstep(beatAt(4, 0.85), beatAt(4, 0.97), p)
    applySun()

    skyWanted = shore > 0.2
    sky.visible = skyWanted && !worldHidden

    // Current beat and how far through its window (until the next beat starts)
    const bi = beatIndexAt(p)
    const beat = beats[bi]
    const local = Math.min(1, Math.max(0, (p - beat.start) / (beat.next - beat.start)))

    // Each beat's own move comes from the camera path (push, pan, roll, fov); the 3D set adds its structural travel
    if (!reduceMotion) cameraPoseAt(p, camPose)
    // Forward walk through beats 2–4; it resets to the Core framing under the full ink of beat 4
    const walk = p < beatAt(4, 0.96) ? smoothstep(beatAt(2), beatAt(4, 0.9), p) : 0
    // Beats 6–7 dolly into the sun. Under the Awaken cut's black, Awakening is reframed
    // low and off-axis; that framing eases back out on the way to the Shore.
    const through = p >= CUTS[1].at ? 1 : 0
    const dolly = ramp(beatAt(7), beatAt(7, 0.82), p) ** 2 * (1 - through)
    const reframe = through * (1 - shore)
    camBase.set(
      reframe * 2.6,
      1.2 + awaken * 0.4 + dolly * 0.2 - reframe * 1.0,
      8 - shore * 2.5 - walk * 8 - dolly * 3 + reframe * 1.5,
    )
    camTarget.set(-reframe * 2.2, 0.8 + dolly * 0.6 + reframe * 0.2, -walk * 8)
    placeCamera()

    nmIn.fade = p < beatAt(4, 0.96) ? smoothstep(beatAt(1, 0.5), beatAt(2, 0.15), p) : 0
    nmIn.ridge = smoothstep(beatAt(2, 0.1), beatAt(3, 0.2), p)
    nmIn.eye = smoothstep(beatAt(3, 0.15), beatAt(3, 0.35), p) * (1 - smoothstep(beatAt(3, 0.7), beatAt(3, 0.9), p))
    nmIn.walk = walk

    const cut = cuts.update(p)
    // The incoming beat's type waits under the black and the card, and while a beat that starts before a cut (beat 8
    // overlaps beat 7) is still short of it
    const straddle = CUTS.find((c) => beat.start < c.at && c.at < beat.next)
    const cutHold = Math.max(cut.black, cut.card, straddle && p < straddle.at ? 1 : 0)
    // Only the current beat's text shows, so lines never stack
    const fadeIn = bi === 0 ? 1 : smoothstep(0, 0.12, local)
    const fadeOut =
      bi === beats.length - 1
        ? 1
        : bi === THRONE_BEAT - 1
          ? 1 - smoothstep(0.72, 0.85, local)
          : 1 - smoothstep(0.8, 1, local)
    const o = fadeIn * fadeOut * (1 - cutHold)
    if (bi !== lastBeatIndex) {
      if (lastBeatIndex >= 0 && lastBeatIndex !== bi) {
        const prev = beatTexts[lastBeatIndex]
        if (prev) {
          prev.style.opacity = '0'
          prev.style.visibility = 'hidden'
        }
        staggers.get(lastBeatIndex)?.settle()
      }
      // The stagger plays going forward; going back (or under reduced motion) the line is already set
      const stagger = staggers.get(bi)
      pendingStagger = -1
      if (stagger) {
        if (!reduceMotion && entered && bi > lastBeatIndex) {
          if (cutHold > 0.97) pendingStagger = bi
          else stagger.play()
        } else stagger.settle()
      }
      const words = karaokeWords.get(bi)
      karaoke.setBeat(words ? (beatTexts[bi] ?? null) : null, words ?? [])
      lastBeatIndex = bi
    }
    // It plays as the line starts to show, so the letters rise from nothing with the fade
    if (pendingStagger === bi && cutHold <= 0.97) {
      staggers.get(bi)?.play()
      pendingStagger = -1
    }
    const activeText = beatTexts[bi]
    if (activeText) {
      activeText.style.opacity = String(o)
      activeText.style.visibility = o > 0.001 ? 'visible' : 'hidden'
      activeText.style.transform = `translate3d(0, ${(1 - o) * 12}px, 0)`
    }
    progressFill?.style.setProperty('transform', `scaleY(${p})`)
    reveals.update(bi, local)
    hud.update(bi, local)
    seamIn.o = bi === SEAM_BEAT ? o : 0
    seamIn.local = local

    // Coda, all scroll-linked: once the letterbox has opened, the kicker and the quiet credit; the display lands
    // word by word while the plate pans across the duel, its last sentence after the pan settles (~0.72)
    const coda = bi === beats.length - 1
    if (coda) {
      if (codaKicker) reveal(codaKicker, smoothstep(0.22, 0.3, local))
      if (codaCredit) reveal(codaCredit, smoothstep(0.28, 0.36, local))
      codaWords.forEach((w, i) => {
        const at = i < 3 ? 0.44 + i * 0.05 : 0.64 + (i - 3) * 0.05
        reveal(w, smoothstep(at, at + 0.1, local))
      })
    }
    // The coda carries the credit, so the footer steps aside
    footer?.classList.toggle('is-hidden', coda)
    // Shore beats 12-14: the header thins over the sky (style.css)
    const shoreBeat = bi >= 11 && bi <= 13
    if (shoreBeat !== onShore) {
      onShore = shoreBeat
      document.body.classList.toggle('is-shore', shoreBeat)
    }

    let activeAct = 0
    for (let a = actRanges.length - 1; a >= 0; a--) {
      const r = actRanges[a]
      if (p >= r.start && (p < r.end || r.end === 1)) {
        activeAct = a
        break
      }
    }
    manageResidency(activeAct)
    if (activeAct !== lastNavAct) {
      lastNavAct = activeAct
      navButtons.forEach((btn) => {
        btn.classList.toggle('is-active', Number(btn.dataset.act) === activeAct)
      })
    }

    updateActCueLabel(p)
  }

  // Scroll timeline
  const st = ScrollTrigger.create({
    trigger: '#scroll-track',
    start: 'top top',
    end: 'bottom bottom',
    scrub: reduceMotion ? true : 0.65,
    invalidateOnRefresh: true,
    onUpdate: (self) => applyProgress(self.progress),
  })
  let destroyed = false
  // Webfonts change the track's layout metrics; re-measure once they land
  void document.fonts.ready.then(() => {
    if (destroyed) return
    ScrollTrigger.refresh()
    measureChrome()
    magnet.measure()
    applyProgress(st.progress)
  })

  // Site-wide flash budget: the Shore punch and the beat 14 inverse are the only flashes.
  // At most 2 per page load, at least 1 s apart (so under 3/s), none under reduced motion.
  const flashes = { count: 0, last: -Infinity }
  const spendFlash = () => {
    const now = performance.now()
    if (reduceMotion || flashes.count >= 2 || now - flashes.last < 1000) return false
    flashes.count++
    flashes.last = now
    return true
  }

  // The punch: coral lights from dark to #8C1C22. Completing the hold flashes once (if the
  // budget allows) with a short shake; the fallback is the reveal alone. Reduced motion jumps
  // straight to the lit state. It runs once: the hold slot never re-arms.
  const GLOW_REST = 0.3
  const punch = (loud: boolean) => {
    if (reduceMotion) {
      shoreFx.reveal = 1
      shoreFx.glow = GLOW_REST
      return
    }
    if (loud && spendFlash()) {
      gsap.timeline().to(shoreFx, { flash: 1, duration: 0.06, ease: 'power1.out' }).to(shoreFx, { flash: 0, duration: 0.45, ease: 'power2.out' })
      gsap.fromTo(shoreFx, { shake: 1 }, { shake: 0, duration: 0.6, ease: 'power2.out' })
      gsap.timeline().to(shoreFx, { glow: 1, duration: 0.15, ease: 'power2.out' }).to(shoreFx, { glow: GLOW_REST, duration: 2.4, ease: 'sine.inOut' })
      gsap.to(shoreFx, { reveal: 1, duration: 1.2, ease: 'power2.out' })
      return
    }
    gsap.to(shoreFx, { reveal: 1, glow: GLOW_REST, duration: 2.4, ease: 'sine.inOut' })
  }

  // Beat 14 inverse flash: fires once. "Cut them": a horizontal drag across ~30% of the screen (or Enter/Space,
  // or a tap on the hint) inside the cut window fires it; a reader who only scrolls gets it from the passive
  // trigger, the first time the smoothed progress is inside its window. Same flash budget either way
  const CUT_START = beatAt(14, 0.02)
  const CUT_END = beatAt(14, 0.55)
  const INVERSE_START = beatAt(14, 0.55)
  const INVERSE_END = beatAt(14, 0.85)
  const CUT_SPAN = 0.3 // of the viewport width
  let inverseFired = false
  let inkType = false
  const fireInverse = () => {
    if (inverseFired || !spendFlash()) return false
    inverseFired = true
    seam.cut()
    // Bone field for ~4 frames, then back
    gsap.timeline().set(shoreFx, { inverse: 1 }).to(shoreFx, { inverse: 0, duration: 0.12, delay: 0.07, ease: 'power1.in' })
    return true
  }
  // Reduced motion never flashes, so it never offers the cut either
  const cutOpen = () => {
    if (reduceMotion || inverseFired || flashes.count >= 2) return false
    const raw = rawProgress()
    return raw >= CUT_START && raw <= CUT_END
  }
  const drag = { on: false, x0: 0, y0: 0, progress: 0 }

  // Hold interactions (beats.ts `hold`): beat 5 births the black sun, beat 12 remembers the
  // Shore. Pointer or Space/Enter; HOLD_SECONDS completes it, letting go decays it. Scrolling
  // past a window without completing fires that slot's quiet fallback (in tick). A completed
  // or fallen-back slot never re-arms.
  const HOLD_SECONDS = 1.2
  type HoldSlot = {
    beat: PlacedBeat
    end: number
    hint: HTMLElement | null
    /** Linear time progress 0..1 (applySun shapes beat 5's with power2.out) */
    target: { hold: number }
    onUpdate: () => void
    onComplete: () => void
    onFallback: () => void
    complete: boolean
    tween: gsap.core.Tween | null
  }
  const makeSlot = (
    beat: PlacedBeat,
    target: { hold: number },
    onUpdate: () => void,
    onComplete: () => void,
    onFallback: () => void,
  ): HoldSlot => ({
    beat,
    end: holdEnd(beat),
    hint: document.querySelector<HTMLElement>(`[data-hold-hint="${beat.id}"]`),
    target,
    onUpdate,
    onComplete,
    onFallback,
    complete: false,
    tween: null,
  })

  const sunHold = makeSlot(
    holdBeats[0],
    state,
    applySun,
    () => {
      // The ink fades clear; with motion, the cracks flash outward once and the frame takes one decaying jolt
      gsap.to(fx, { clear: 1, duration: 0.8, delay: reduceMotion ? 0 : 0.1, ease: 'power2.inOut' })
      if (reduceMotion) return
      gsap.to(fx, { flare: 1, duration: 0.35, ease: 'power3.out' })
      gsap.fromTo(fx, { shake: 1 }, { shake: 0, duration: 0.7, ease: 'power2.out', onComplete: placeCamera })
    },
    () => {
      // Reaching beat 6 without the hold still births the sun, quietly: no cracks, flare or shake
      fx.clear = 1 // the ink is already gone past beat 5; keep it gone there too, as after a hold
      if (reduceMotion) {
        auto.birth = 1
        applySun()
        return
      }
      gsap.to(auto, { birth: 1, duration: 0.9, ease: 'none', onUpdate: applySun })
    },
  )
  // While held, the coral warms a little (read in tick)
  const shoreHold = makeSlot(holdBeats[1], shoreHoldState, () => {}, () => punch(true), () => punch(false))
  const holdSlots = [sunHold, shoreHold]
  let holding: HoldSlot | null = null

  // Gate on the raw scroll position, not the smoothed progress, so the windows' edges are exact
  const rawProgress = () => {
    const span = st.end - st.start
    return span > 0 ? (window.scrollY - st.start) / span : 0
  }
  const inWindow = (slot: HoldSlot) => {
    const raw = rawProgress()
    return raw >= slot.beat.start && raw <= slot.end
  }

  const finish = (slot: HoldSlot) => {
    slot.complete = true
    if (holding === slot) holding = null
    if (slot.hint && slot.beat.hold) slot.hint.textContent = slot.beat.hold.done
    hud.refresh()
  }
  const completeHold = (slot: HoldSlot) => {
    finish(slot)
    slot.onComplete()
  }
  const fallbackHold = (slot: HoldSlot) => {
    slot.tween?.kill()
    finish(slot)
    slot.onFallback()
  }

  // Resuming a partial hold only takes the remaining time
  const startHold = () => {
    const slot = holdSlots.find((h) => !h.complete && inWindow(h))
    if (!slot) return false
    slot.tween?.kill()
    if (reduceMotion) {
      // Straight to the post-hold state
      slot.target.hold = 1
      slot.onUpdate()
      completeHold(slot)
      return true
    }
    holding = slot
    holdControl?.setAttribute('aria-pressed', 'true')
    slot.tween = gsap.to(slot.target, {
      hold: 1,
      duration: HOLD_SECONDS * (1 - slot.target.hold),
      ease: 'none',
      onUpdate: slot.onUpdate,
      onComplete: () => completeHold(slot),
    })
    return true
  }
  const releaseHold = () => {
    const slot = holding
    if (!slot) return
    holding = null
    holdControl?.setAttribute('aria-pressed', 'false')
    slot.tween?.kill()
    slot.tween = gsap.to(slot.target, {
      hold: 0,
      duration: 0.4 + slot.target.hold * 0.6,
      ease: 'power2.out',
      onUpdate: slot.onUpdate,
    })
  }

  // The on-page hint (#hold-control) and the cursor disc share one reading of the open window
  let hintMode: CursorMode = null
  const updateHoldChrome = (ratio: number) => {
    const codaNow = beatIndexAt(state.progress) === beats.length - 1
    const slot = codaNow ? undefined : holdSlots.find((h) => !h.complete && inWindow(h))
    const cut = !slot && !codaNow && cutOpen()
    const mode: CursorMode = slot ? 'hold' : cut ? 'cut' : null
    const progress = slot ? slot.target.hold : drag.progress
    cursor.update(signals.state, mode, progress, slot ? holding === slot : drag.on, ratio)
    if (!holdControl) return
    holdControl.hidden = mode === null
    if (mode === null) {
      hintMode = null
      holdControl.setAttribute('aria-pressed', 'false')
      return
    }
    if (mode !== hintMode) {
      hintMode = mode
      // "Cut them" is the site's own line, not a Spell line
      if (holdText) holdText.textContent = mode === 'cut' ? 'Cut them' : 'Hold'
    }
    holdControl.setAttribute('aria-label', slot ? (slot.beat.caption ?? 'Hold') : 'Cut them')
    holdControl.setAttribute('aria-pressed', String(slot ? holding === slot : drag.on))
    holdFill?.style.setProperty('transform', `scaleX(${progress})`)
  }

  const onHoldControlPointerDown = (e: PointerEvent) => {
    e.preventDefault()
    // In the cut window the hint is a one-tap cut (touch and keyboard readers can't drag)
    if (!startHold() && cutOpen()) fireInverse()
  }

  const onPointerDown = (e: PointerEvent) => {
    const target = e.target as HTMLElement | null
    if (target?.closest('#hold-control')) return
    if (target?.closest('.chrome, button, a, nav')) return
    if (startHold()) return
    if (cutOpen()) {
      drag.on = true
      drag.x0 = e.clientX
      drag.y0 = e.clientY
      drag.progress = 0
    }
  }
  const endDrag = () => {
    drag.on = false
    drag.progress = 0
  }
  // The drag reads the bus's raw pointer each frame (no move listener of its own): mostly sideways, ~30% wide
  const updateDrag = () => {
    if (!drag.on) return
    if (!cutOpen() || !signals.state.mouseInside) return endDrag()
    const sig = signals.state.pointerTarget
    const dx = ((sig.x + 1) / 2) * window.innerWidth - drag.x0
    const dy = ((1 - sig.y) / 2) * window.innerHeight - drag.y0
    const sideways = Math.abs(dx) > Math.abs(dy) * 1.5
    drag.progress = sideways ? Math.min(1, Math.abs(dx) / (CUT_SPAN * window.innerWidth)) : 0
    if (drag.progress >= 1) {
      endDrag()
      fireInverse()
    }
  }
  const onPointerUp = () => {
    endDrag()
    releaseHold()
  }
  const isHoldKey = (e: KeyboardEvent) => e.key === ' ' || e.key === 'Enter'
  const onKeyDown = (e: KeyboardEvent) => {
    const from = e.target as HTMLElement | null
    if (!isHoldKey(e)) return
    if (from?.closest('button, a, input, textarea, select') && !from.closest('#hold-control')) return
    // Inside a hold window the key holds instead of scrolling the page; inside the cut window it cuts
    if (holding) return void e.preventDefault()
    if (e.repeat) return
    if (startHold() || (cutOpen() && fireInverse())) e.preventDefault()
  }
  const onKeyUp = (e: KeyboardEvent) => {
    if (isHoldKey(e) && holding) {
      e.preventDefault()
      releaseHold()
    }
  }

  holdControl?.addEventListener('pointerdown', onHoldControlPointerDown)
  window.addEventListener('pointerdown', onPointerDown)
  window.addEventListener('pointerup', onPointerUp)
  window.addEventListener('pointercancel', onPointerUp)
  holdControl?.addEventListener('pointerup', releaseHold)
  holdControl?.addEventListener('pointercancel', releaseHold)
  holdControl?.addEventListener('pointerleave', releaseHold)
  window.addEventListener('keydown', onKeyDown)
  window.addEventListener('keyup', onKeyUp)
  window.addEventListener('blur', releaseHold)
  // Scrolling out of a hold window mid-hold cancels it with the same decay as a release
  const onScroll = () => {
    if (holding && !inWindow(holding)) releaseHold()
  }
  window.addEventListener('scroll', onScroll, { passive: true })

  const navClick = new Map<HTMLButtonElement, () => void>()
  const prefetchAct = (e: Event) => {
    const act = Number((e.currentTarget as HTMLElement).dataset.act)
    residents.forEach((r) => r.act === act && r.load())
  }
  navButtons.forEach((btn) => {
    const handler = () => {
      const act = Number(btn.dataset.act)
      // Start decoding the target now, so it is in before the smooth scroll lands
      pinnedAct = act
      residents.forEach((r) => r.act === act && r.load())
      const span = st.end - st.start
      const y = st.start + span * actNavTargets[act]
      window.scrollTo({ top: Math.max(0, y), behavior: reduceMotion ? 'auto' : 'smooth' })
      document.getElementById('acts-nav')?.classList.remove('is-open')
      document.getElementById('nav-toggle')?.setAttribute('aria-expanded', 'false')
      document.getElementById('nav-toggle')?.setAttribute('aria-label', 'Open acts menu')
    }
    navClick.set(btn, handler)
    btn.addEventListener('click', handler)
    // Pointing at (or tabbing to) an act starts its decode a beat before the click
    btn.addEventListener('pointerenter', prefetchAct)
    btn.addEventListener('focus', prefetchAct)
  })

  // Chrome boxes in drawing-buffer px (origin bottom-left, like gl_FragCoord)
  const measureChrome = () => {
    const dpr = renderer.getPixelRatio()
    const h = window.innerHeight
    overlay.uniforms.uChromeFeather.value = 24 * dpr
    chromeBoxes.forEach((els, i) => {
      const box = overlay.uniforms.uChrome.value[i]
      if (!els.length) return void box.setScalar(-1e4)
      let l = Infinity
      let t = Infinity
      let r = -Infinity
      let b = -Infinity
      for (const el of els) {
        const rc = el.getBoundingClientRect()
        l = Math.min(l, rc.left)
        t = Math.min(t, rc.top)
        r = Math.max(r, rc.right)
        b = Math.max(b, rc.bottom)
      }
      box.set(l * dpr, (h - b) * dpr, r * dpr, (h - t) * dpr)
    })
  }

  const applySize = () => {
    renderer.setPixelRatio(pixelRatio())
    renderer.setSize(window.innerWidth, window.innerHeight)
    camera.aspect = window.innerWidth / window.innerHeight
    camera.updateProjectionMatrix()
    renderer.getDrawingBufferSize(overlay.uniforms.uResolution.value)
    measureChrome()
    cuts.measure()
    ScrollTrigger.refresh()
    applyProgress(st.progress)
  }
  let resizeRaf = 0
  const onResize = () => {
    cancelAnimationFrame(resizeRaf)
    resizeRaf = requestAnimationFrame(applySize)
  }
  window.addEventListener('resize', onResize)
  applySize()

  // Chrome on the bus: the hold cursor, magnetic act/sound buttons, and the sound toggle's level bars
  const cursor = createHoldCursor({ reduceMotion, fine })
  const audioBtn = document.getElementById('audio-toggle')
  const magnet = createMagnet([...navButtons, ...(audioBtn ? [audioBtn] : [])], { enabled: fine && !reduceMotion })
  const bars = createAudioBars(track, [...document.querySelectorAll<HTMLElement>('.audio-bars i')], { reduceMotion })
  // Per-frame reads of the bus for the Nightmare and the shards, preallocated
  const nmLook = new THREE.Vector2()

  // Render on gsap's ticker so tweens and the frame share one rAF
  let lastT = 0
  const tick = (t: number) => {
    // Reduced motion freezes the clock: sun, haze, tentacles, spores, eye flicker and overlay noise hold still
    time = reduceMotion ? 0 : t
    const dt = Math.min(0.1, t - lastT)
    lastT = t
    if (document.hidden) return
    signals.update()
    const ratio = Math.min(gsap.ticker.deltaRatio(60), 6)
    const sig = signals.state
    if (!reduceMotion && !coarse) pointer.lerp(signals.state.pointerTarget, 1 - Math.exp(-dt * 2.5))
    sunMat.uniforms.uTime.value = time
    sun.rotation.z = time * 0.05
    // Every frame: the shake and the live look move the camera between scroll updates
    placeCamera()
    for (const slot of holdSlots) if (!slot.complete && state.progress >= slot.end) fallbackHold(slot)
    updateDrag()
    if (!inverseFired && state.progress >= INVERSE_START && state.progress <= INVERSE_END) fireInverse()
    if (shoreFx.inverse > 0.5 !== inkType) {
      inkType = !inkType
      document.body.classList.toggle('is-inverse', inkType)
    }
    // Art plates: the serpent needs the black sun on screen (beats 8-9); the Core/Awaken ambience rings it with a halo (5-9)
    const p = state.progress
    artFrame.aspect = camera.aspect
    artFrame.bufferHeight = overlay.uniforms.uResolution.value.y
    artFrame.fog.copy(background).convertLinearToSRGB()
    if (p >= beatAt(4, 0.9) && p <= beatAt(10, 0.05)) {
      camera.updateMatrixWorld()
      sunScreen.copy(sun.position).project(camera)
      // The serpent plate goes through the lens itself: hand it the sun in content ndc and size
      lensIn(artFrame.sun.ndc.set(sunScreen.x, sunScreen.y))
      const dist = camera.position.distanceTo(sun.position)
      artFrame.sun.radius = (SUN_DISC * sun.scale.x) / (2 * dist * Math.tan(THREE.MathUtils.degToRad(camera.fov / 2)))
    }
    const artOut = art.update(p, time, artFrame)
    // The beast's eye is in plate (content) ndc; the 3D glint is placed on screen, through the lensed projection
    if (artOut.eye) lensOut(artOut.eye)
    // Beats 2-3: the haze, ridge rim and eye glint follow the look (none under reduced motion or touch)
    const nmW = lookGain * smoothstep(beatAt(1, 0.85), beatAt(2, 0.15), p) * (1 - smoothstep(beatAt(3, 0.85), beatAt(4, 0.3), p))
    nmLook.set(sig.pointer.x * nmW, sig.pointer.y * nmW)
    nightmare.update(nmIn, time, camera, artOut.eye, artOut.nightmare, nmLook, artOut.hazeThin)
    groundMat.depthWrite = !artOut.fragments
    throne.update(state.progress, time, camera.aspect, overlay.uniforms.uResolution.value.y)
    // Beats 8-9: shards slide against the look and trail the wheel
    shards.update(state.progress, time, camera, sun.position, sig.pointer.x * lookGain, sig.pointer.y * lookGain, sig.velocity * nodGain)
    shoreIn.reveal = Math.max(shoreFx.reveal, shoreHoldState.hold * 0.22)
    shoreIn.glow = Math.max(shoreFx.glow, shoreHoldState.hold * 0.12)
    shoreIn.flash = shoreFx.flash
    shoreIn.shake = shoreFx.shake
    const hidden = shoreSet.update(state.progress, time, camera.aspect, overlay.uniforms.uResolution.value.y, shoreIn) || artOut.covering
    if (hidden !== worldHidden) {
      worldHidden = hidden
      ground.visible = !hidden
      sky.visible = skyWanted && !hidden
    }
    updateOverlay()
    coreAmbience.update(p, time, camera.aspect, overlay.uniforms.uResolution.value.y, pointer, overlay.uniforms.uInk.value, {
      ndc: artFrame.sun.ndc,
      radius: artFrame.sun.radius,
      presence: sunMat.uniforms.uAwaken.value,
      red: Math.max(sunIn.rimRed, sunIn.climb),
      portal: overlay.uniforms.uPortalAlpha.value > 0 ? overlay.uniforms.uPortal.value : 0,
      // The matte's radius is in screen heights; the ambience works in content space (inside the lens)
      portalRadius: overlay.uniforms.uRadius.value / lensScale(),
    })
    atmosphere?.update(p, dt, sig, pointer, window.scrollY / window.innerHeight, overlay.uniforms.uResolution.value.y, artFrame.intro)
    updateHoldChrome(ratio)
    seam.update(seamIn.o, seamIn.local, drag.progress)
    magnet.update(sig, ratio)
    const playing = state.audioOn && !track.paused
    bars.update(playing, ratio)
    karaoke.update(track, playing && track.volume > 0.05)
    renderer.render(scene, camera)
  }
  applyProgress(0)
  gsap.ticker.add(tick)

  return {
    async warmup() {
      // The act-0 plates (beat 1's chained Sunny first) up and through their 0.9 s load-in, so the title never pops
      const act0 = art.plates.filter((pl) => pl.act === 0)
      await new Promise<void>((resolve) => {
        const check = () => (destroyed || act0.every((pl) => pl.readyFor >= 900) ? resolve() : void setTimeout(check, 60))
        check()
      })
      if (destroyed) return
      // compileAsync skips hidden objects: show everything for the walk, restore at once (it collects synchronously)
      const hidden: THREE.Object3D[] = []
      scene.traverse((o) => {
        if (!o.visible) {
          hidden.push(o)
          o.visible = true
        }
      })
      const compiled = renderer.compileAsync(scene, camera)
      hidden.forEach((o) => (o.visible = false))
      await compiled.catch(() => {})
    },
    enter() {
      if (destroyed || entered) return
      entered = true
      // Beat 1 rises out of the void under the fading loader; the lockup lands as it settles
      if (!reduceMotion) {
        gsap.to(artFrame, { intro: 1, duration: 3, ease: 'none' })
        staggers.get(lastBeatIndex)?.play(0.8)
      }
      hud.setReady()
      ScrollTrigger.refresh()
      applyProgress(st.progress)
    },
    async setAudioEnabled(on: boolean) {
      state.audioOn = on
      if (!on) {
        return new Promise<boolean>((resolve) => {
          rampVolume(0, () => {
            track.pause()
            resolve(true)
          })
        })
      }

      if (!soundtrackStarted) {
        track.currentTime = 0
        soundtrackStarted = true
      }

      try {
        await track.play()
      } catch {
        state.audioOn = false
        track.pause()
        killVolumeTween()
        track.volume = 0
        return false
      }

      rampVolume(TARGET_VOLUME)
      bars.arm()
      return true
    },
    destroy() {
      destroyed = true
      gsap.ticker.remove(tick)
      cancelAnimationFrame(resizeRaf)
      st.kill()
      holdSlots.forEach((h) => h.tween?.kill())
      gsap.killTweensOf(fx)
      gsap.killTweensOf(auto)
      gsap.killTweensOf(shoreFx)
      gsap.killTweensOf(artFrame)
      document.body.classList.remove('is-inverse', 'is-shore')
      cursor.destroy()
      magnet.destroy()
      bars.destroy()
      karaoke.destroy()
      reveals.destroy()
      seam.destroy()
      cuts.destroy()
      hud.destroy()
      staggers.forEach((sg) => sg.destroy())
      document.removeEventListener('visibilitychange', onVisibility)
      killVolumeTween()
      track.pause()
      cancelIdle(idleHandle)
      throne.dispose()
      shoreSet.dispose()
      art.dispose()
      nightmare.dispose()
      coreAmbience.dispose()
      atmosphere?.dispose()
      ground.geometry.dispose()
      ;(ground.material as THREE.Material).dispose()
      sun.geometry.dispose()
      sunMat.dispose()
      sky.geometry.dispose()
      skyMat.dispose()
      overlay.mesh.geometry.dispose()
      ;(overlay.mesh.material as THREE.Material).dispose()
      shards.mesh.geometry.dispose()
      ;(shards.mesh.material as THREE.Material).dispose()
      for (const btn of navButtons) {
        const h = navClick.get(btn)
        if (h) btn.removeEventListener('click', h)
        btn.removeEventListener('pointerenter', prefetchAct)
        btn.removeEventListener('focus', prefetchAct)
      }
      holdControl?.removeEventListener('pointerdown', onHoldControlPointerDown)
      holdControl?.removeEventListener('pointerup', releaseHold)
      holdControl?.removeEventListener('pointercancel', releaseHold)
      holdControl?.removeEventListener('pointerleave', releaseHold)
      window.removeEventListener('resize', onResize)
      window.removeEventListener('pointerdown', onPointerDown)
      window.removeEventListener('pointerup', onPointerUp)
      window.removeEventListener('pointercancel', onPointerUp)
      window.removeEventListener('keydown', onKeyDown)
      window.removeEventListener('keyup', onKeyUp)
      window.removeEventListener('blur', releaseHold)
      window.removeEventListener('scroll', onScroll)
      signals.destroy()
      renderer.dispose()
    },
  }
}

function ramp(edge0: number, edge1: number, x: number) {
  return Math.min(1, Math.max(0, (x - edge0) / (edge1 - edge0)))
}

function smoothstep(edge0: number, edge1: number, x: number) {
  const t = Math.min(1, Math.max(0, (x - edge0) / (edge1 - edge0)))
  return t * t * (3 - 2 * t)
}
