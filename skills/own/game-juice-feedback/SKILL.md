---
name: game-juice-feedback
description: Use when adding game feel: hit flashes, screen shake, damage numbers, reveal animations, particles, tweens, sound sync, haptics, and reward moments; includes a juice budget, accessibility toggles and Roblox implementation notes.
---

# Juice and feedback

Juice makes numbers feel earned and creates clip moments. Add it to **rewards, rolls, upgrades, placement, errors**; keep it cheap and skippable.

## Reward moment recipe (rarity scaled)
1. Anticipation 0.3-0.8 s (orb drops, line tightens, water ripple).
2. Reveal flash 1-3 frames white, camera punch (FOV +3 for 0.1 s).
3. Rarity beams/particles in rarity colour; text pop with overshoot tween (`Back` easing).
4. Sound: rising pitch stinger by rarity; top tiers get a unique sting.
5. Settle: count-up of rewards, item card flips in; tap skips everything.
- Scale effort: Common 0.3 s, Rare 0.6 s, Epic 1.0 s, Legendary 2 s, Mythic 3 s with server-wide banner.

## Standard feedback
- Hit flash: 1 white frame.
- Damage/gain numbers: pooled labels, <= 30 on screen, crits gold and larger, float up 40 px and fade over 0.6 s.
- Button press: scale 0.95 -> 1.05 -> 1.0 in 0.15 s plus click SFX.
- Purchase success: coin burst to the HUD counter; counter ticks up (not instant).
- Invalid action: red shake 2 cycles, buzz, short reason text ("Not enough coins").
- Placement/landing: dust puff, tiny screen kick.
- Progress bars: ease and sparkle at fill.

## Roblox implementation
- TweenService for UI; `TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out)`.
- Particles: `ParticleEmitter` with `:Emit(n)` burst, pooled emitters on anchored parts; `LightInfluence=0`; limit `Rate` and `Lifetime`.
- Camera shake: offset `Humanoid.CameraOffset` or camera CFrame in RenderStepped with decay, amplitude user-scaled.
- Sound: `SoundService` groups (Music, SFX, UI) with `SoundGroup` volume sliders; preload with `ContentProvider:PreloadAsync`.
- Haptics: `HapticService` only when `IsVibrationSupported`; brief.

## Accessibility toggles (required)
Reduce flashes, reduce shake slider, damage number off, colour-blind rarity icons, mute music vs SFX separately.

## Juice budget (mobile)
<= 150 active particles, <= 3 simultaneous screen-wide effects, no per-frame allocations, drop to simplified effects when FPS < 30 (`workspace:GetRealPhysicsFPS` or frame timer).

## Review
Mute the audio: can you still tell a Mythic from a Rare? Mute the visuals: can you still hear it? Both should work.
