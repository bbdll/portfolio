---
name: roblox-mobile-ui-ux
description: Use when designing or reviewing Roblox UI for phones and tablets: layout zones, safe areas (ScreenInsets), touch target sizes, HUD placement, popups, upgrade panels, placement/confirm flows, settings, accessibility, fonts. Mobile-first checklist.
---

# Roblox mobile-first UI/UX

Most Roblox players are on phones. Design 16:9 and 20:9 phones first, then desktop.

## Setup
- `ScreenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets` (or DeviceSafeInsets for full-bleed art).
- Use `UIScale` (base on 1080-height reference) + `UIAspectRatioConstraint` + `UISizeConstraint`; avoid absolute pixel layouts.
- Layout via `UIListLayout/UIGridLayout/UIPadding`; scrolling frames for lists; `AutomaticSize` for text.
- Detect input device with `UserInputService.TouchEnabled` / `LastInputTypeChanged` to swap hints.

## Targets
- Minimum **44 px** (prefer 48-56) touch targets with 8 px gaps; primary actions in bottom thumb zones; destructive actions need 2 taps.
- Text: >= 14 px body at 1080-high reference; numbers in a pixel font (Press Start 2P built-in for titles/numbers); body Builder Sans/Gotham.
- Contrast ratio >= 4.5:1; never rely on colour only (add icons/shape).

## HUD layout
- Top center: wave/goal/timer. Top left: currency. Top right: settings, speed, auto buttons. Bottom center: hotbar/actions. Bottom right: main action button.
- Leave Roblox core UI areas free (top-left menu, chat, jump button bottom-right on touch).
- At most 1 popup on join; one modal at a time; dismissible by tap outside.

## Flows
- **Place/aim with a finger**: tap to aim, preview offset above the finger (not under it), confirm with button; drag-and-release misfires on mobile.
- **Upgrade/info panel**: bottom sheet; big buttons; show cost and result delta ("+12 coins/min").
- **Summon/roll screen**: x1/x10 buttons, All Odds view, visible pity bar, Skip tap, Auto roll toggle.
- **Results screen**: rewards count up first, then Replay/Next/Lobby; monetization offers only after rewards.
- **Settings**: shake, damage numbers, flash reduction, music/SFX sliders, UI scale, graphics quality, colour-blind mode.

## Performance
Minimize Frames with `ClipsDescendants` and nested transparency; prefer `ImageLabel` atlases; set `Visible=false` not `Parent=nil` for cached screens; avoid RichText on hot paths; avoid per-frame layout recompute (`UIListLayout` in huge lists: virtualise).

## Test matrix
Emulator: iPhone SE, iPhone 15, Pixel 7, iPad, 1080p desktop; both orientations if supported; low-end Android with throttled FPS. Screenshot each screen at each size; verify nothing under notch, nothing overlaps Roblox buttons.

## Common complaints to avoid
Cluttered lobby, too many popups, slow upgrade panels, bright messy art, small close buttons, unclear currency icons.
