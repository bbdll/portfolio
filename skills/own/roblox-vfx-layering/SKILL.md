---
name: roblox-vfx-layering
description: >-
  Use when designing or reviewing the layer stack, timing and colour of a Roblox
  visual effect (hit, skill, ultimate, burst, aura), before tuning individual
  emitters.
---
# Roblox VFX layering

Art direction, style rules and budgets at project level: `audio-vfx-direction`. This skill is the practical layer-stack recipe for one effect. Per-object property recipes: `roblox-particle-beam-trail-recipes`. 2D anime specifics: `roblox-2d-anime-vfx`.

Scope: one effect at a time. Project-wide budgets stay estimates until profiled on the reference phone.

## Principle
One effect = several cheap layers, each with ONE job, staggered in time. Readability beats spectacle: the player must see who hit whom, from which side, and how hard.

## Standard layer stack (hit / impact)
| # | Layer | Job | Typical lifetime | Notes |
| --- | --- | --- | --- | --- |
| 1 | Flash / core | Sell the instant of contact | 0.05–0.12 s | 1 particle, big, `LightEmission = 1`, white or near-white core |
| 2 | Shape | The readable silhouette (star, arc, ring, brush stroke) | 0.1–0.3 s | Flipbook or single texture; carries the style |
| 3 | Sparks / streaks | Direction and force | 0.2–0.5 s | `Orientation = VelocityParallel`, positive `Squash`, `Drag` 2–6 |
| 4 | Ring / shockwave | Radius / area of effect | 0.2–0.4 s | Ring texture, `Orientation = FacingCameraWorldUp` or flat beam ring |
| 5 | Smoke / dust / debris | Weight and aftermath | 0.5–1.5 s | Normal blending (`LightEmission = 0`), higher `LightInfluence` so it sits in the scene light |
| 6 | Backing / dark blob (optional) | Contrast for bright shapes on bright backgrounds | matches shape | Dark, `LightEmission = 0`, slightly behind the shape via `ZOffset` |
| 7 | Distortion (optional) | Heat / shock feel | 0.1–0.3 s | Roblox has no built-in refraction particle. Fake it: low-opacity ring with `LightEmission = 0`, a brief FOV punch, or a refractive mesh (costs more; QA on mobile) |

Layer timing: the flash first; each later layer starts 0.02–0.06 s after the previous one (use `EmitDelay` attributes, see `roblox-vfx-scripting-replication`). Trails and aftermath may run longer than the hit itself, but keep the core under ~0.3 s so combos stay readable.

## Phases of a skill / ultimate
1. **Anticipation**: charge glow on the caster, rune/circle on the ground, small rising particles. 0.2–0.8 s.
2. **Release / travel**: projectile trail or beam, motion streaks.
3. **Impact**: the stack above.
4. **Dissipation**: smoke, embers, fading decals. Nothing should pop out of existence.

## Colour and glow
- `LightEmission`: 0 = normal alpha blending, 1 = additive. Additive layers glow and stack brighter where they overlap; dark texture areas disappear. Use additive for core/glow/sparks/energy; normal blending for smoke, ink, dust and flat anime shapes.
- `LightInfluence`: 0 = unaffected by scene lighting (keeps glow at night/in shadow). Set 0 for energy layers; raise for smoke/dust.
- `Brightness`: scales the emitted light when `LightInfluence` is 0. Use it to push a core toward "HDR" look with Bloom.
- Bloom (`BloomEffect` on Lighting or CurrentCamera): `Threshold` sets how bright a pixel must be to bloom, `Intensity` the strength, `Size` the radius. Particles with `Brightness` > 1 are what bloom catches. Keep bloom global and subtle; don't tune bloom per effect.
- With `LightEmission` > 0, darker `Color` values make particles look more transparent (per the ParticleEmitter reference). Tint bright textures instead of darkening.
- Colour meaning: one colour per gameplay meaning (damage type, heal, buff, danger). Keep the palette from the project's VFX style rules (`audio-vfx-direction`).
- Draw order: `ZOffset` on ParticleEmitter/Beam moves particles toward (+) or away (−) from the camera without changing size; use it to put core in front of glow, glow in front of smoke. Fractional values allowed.

## Scale by move weight
| Move | Layers | Extras |
| --- | --- | --- |
| Light hit | flash + shape + few sparks | tiny hit-stop |
| Heavy hit | + ring + smoke/debris | bigger shake, longer hit-stop |
| Skill | anticipation + travel + impact stack | ground mark / decal |
| Ultimate | all phases, larger shapes, camera work | cutscene sync (`roblox-cinematic-cutscenes`), strict flash limits |

Heavier moves get more layers and longer aftermath, not just bigger particles. Keep the same colour meaning across weights.

## Build steps
1. Write the effect's job in one line (e.g. "light punch hit, from the left").
2. Pick layers from the stack; drop any layer that does not add information.
3. Build each layer as its own ParticleEmitter/Beam/Trail on one Attachment or invisible anchored part.
4. Set per-layer `ZOffset`, blend mode, lifetime; stagger with delays.
5. Play it 20 times in a row at gameplay camera distance; check it reads on a busy background and at lowest graphics quality (Studio Settings > Editor Quality Level: lowest and highest).
6. Record the effect in the project asset registry if the project uses one (`asset-intake-and-registry`).

## Pitfalls
- Many large semi-transparent particles = fill-rate cost (overdraw). Keep big layers few and short.
- Every layer additive = washed-out white blob. Mix additive core with normal-blended shapes.
- Layers that end at the same moment look mechanical; stagger fade-outs.
- Effects authored on the server replicate every instance change; spawn them on clients (`roblox-vfx-scripting-replication`).
- Too many unique textures: flipbooks get deactivated on low-memory mobile clients. Reuse textures (`roblox-vfx-texture-pipeline`).

## Checklist
- [ ] Each layer has one job; no redundant layers
- [ ] Core flash ≤ 0.12 s; whole hit readable in < 0.5 s
- [ ] Blend modes chosen deliberately (additive vs normal)
- [ ] ZOffset order checked from the gameplay camera
- [ ] Weight scales with move strength (light < heavy < skill < ultimate)
- [ ] Readable on bright and dark backgrounds, lowest quality level
- [ ] Photosensitivity: no rapid full-screen white flashes (`roblox-vfx-animation-qa-checklist`)

## Sources
- https://create.roblox.com/docs/effects/particle-emitters
- https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter
- https://create.roblox.com/docs/reference/engine/classes/BloomEffect
- https://devforum.roblox.com/t/introduction-to-vfx-particles/2068650
- https://create.roblox.com/docs/performance-optimization/improve
