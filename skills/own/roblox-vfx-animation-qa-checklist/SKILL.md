---
name: roblox-vfx-animation-qa-checklist
description: >-
  Use when QA-checking Roblox visual effects, combat animations or cutscenes
  before merging or release: performance, mobile, readability, replication,
  timing sync, accessibility/photosensitivity and asset moderation.
---
# Roblox VFX and animation QA checklist

Run free automated checks first, then visual review. Broader prototype/playtest gates: `prototype-fun-gate`. Audio QA and photosensitivity tooling: `audio-vfx-direction`. Code review: `roblox-code-review-checklist`.

## 1. Performance
- [ ] Live particle count estimated per effect (Rate × Lifetime + bursts) and for worst-case combos
- [ ] Big semi-transparent layers limited; overdraw checked (overlapping transparent particles)
- [ ] Texture reuse; flipbook sheets ≤ 1024 and as small as readable
- [ ] No per-frame writes to emitter properties
- [ ] Concurrent instances capped; pooling resets state; no leaked instances after 5 minutes of combat (check instance count / memory)
- [ ] Highlights ≤ 255 and cleaned up
- [ ] MicroProfiler: no particle/VFX spikes on hits or ultimates

## 2. Mobile and quality levels
- [ ] Checked in Studio at lowest and highest Editor Quality Level
- [ ] Tested on a low-end phone (or emulation): frame rate holds during ultimate + multiple hits
- [ ] Low quality tier still communicates the hit (core + shape)
- [ ] Flipbooks readable if disabled on low-memory devices
- [ ] Touch UI doesn't cover key combat feedback

## 3. Readability
- [ ] Each effect reads on bright, dark and busy backgrounds
- [ ] Attacker, victim, direction and strength identifiable at gameplay camera distance
- [ ] Colour meaning consistent (damage types, heals, buffs, danger)
- [ ] Effects end cleanly (no popping), aftermath not hiding characters
- [ ] Silhouettes of anticipation poses readable
- [ ] Contact sheet / GIF of every effect on grey and gameplay backgrounds

## 4. Timing and sync
- [ ] VFX/SFX fire on the intended animation markers
- [ ] Hit-stop, flash and impact VFX land on the same frame
- [ ] Startup/active/recovery match move data
- [ ] Cutscene tracks share one clock; no drift after repeated plays
- [ ] Combo chains don't overlap effects into visual noise

## 5. Replication and multiplayer
- [ ] VFX spawned client-side from server broadcasts (ids + params)
- [ ] Animations visible to other players (Animator created on server; NPC animations started on server)
- [ ] Damage/knockback decided by server; client markers cosmetic only
- [ ] Late joiners and respawns don't inherit stuck effects, cameras or letterbox
- [ ] Two clients side by side: same hit looks the same, no duplicates
- [ ] Remote inputs validated (types, cooldowns, state)

## 6. Animation correctness
- [ ] Priorities: attacks override locomotion; hit reactions override attacks as designed
- [ ] No snapping back at clip end (root motion issue); attacks authored in place
- [ ] Fades appropriate (short for attacks)
- [ ] Joints found on AnimationConstraint rigs as well as Motor6D
- [ ] Extreme poses checked for broken joints / clipping

## 7. Accessibility and photosensitivity
- [ ] No rapid full-screen flashing; avoid repeated high-contrast flashes (keep flashes short, small-area, low frequency)
- [ ] Reduce-flashing option and screen-shake slider; respect `GuiService.ReducedMotionEnabled`
- [ ] Don't rely on colour alone (shape/motion also signal state); consider colour-blind players
- [ ] Important cues not conveyed by sound only
- [ ] Cutscenes skippable

## 8. Assets and moderation
- [ ] All textures/animations uploaded and **approved** by moderation (pending assets are invisible in published games)
- [ ] Uploaded as Image (not Decal) for texture ids
- [ ] Third-party assets went through the intake gate; provenance/licence recorded (`asset-intake-and-registry`)
- [ ] No copyrighted characters, logos or copied art
- [ ] Content rating respected (e.g. stylised, non-realistic damage effects where the rating requires it)

## 9. Gore and maturity (added 2026-12-16)
- [ ] Gore uses the approved stylised colour (e.g. purple goo), never realistic red blood, unless the label decision says otherwise
- [ ] No persistent stains/decals, pooling, wound textures or severed parts beyond what the target label allows
- [ ] Label/questionnaire decision covers the maximum gore reachable (settings included); toggles do not lower it
- [ ] Reduced Flashes setting respected by flashes and eye lights

## Reporting
List findings as: severity (P0 blocks merge / P1 fix soon / P2 polish), where, what was seen, fix. Attach captures for visual issues.

## Sources
- https://create.roblox.com/docs/effects/particle-emitters
- https://create.roblox.com/docs/performance-optimization/improve
- https://create.roblox.com/docs/reference/engine/classes/Highlight
- https://create.roblox.com/docs/reference/engine/classes/Animator
- https://devforum.roblox.com/t/deprecating-loadanimation-on-humanoid-and-animationcontroller/857129
- https://create.roblox.com/docs/production/publishing/accessibility
- https://create.roblox.com/docs/reference/engine/classes/GuiService
- https://devforum.roblox.com/t/a-question-about-using-flashing-images/305298
- https://create.roblox.com/docs/projects/assets
- https://create.roblox.com/docs/cloud/guides/usage-assets
