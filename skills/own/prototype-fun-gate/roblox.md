# prototype-fun-gate: Roblox

## Sources
Creator Hub docs on AnalyticsService (custom events, funnels, economy events), experiments, place privacy (fetch live); our own analytics.

## Metrics
Median session length, voluntary second session (D1 return as proxy), would-return %, onboarding funnel completion per step, quit points. 20+ players before trusting numbers.

UI and accessibility (mobile first):
- Touch-target minimum size: verify current Roblox/mobile guidelines; [EST] about 44 px until verified.
- Safe areas and notches; handle GuiInset deliberately (ScreenGui IgnoreGuiInset / ScreenInsets).
- Small-screen text scaling (UIScale, TextScaled with min size constraints).
- Gamepad as a second input check; keyboard/mouse third.
- Test on the low-end Android reference phone.

## Budgets
Test setup and cost:
- Free test place: private, friends-only, or gated by group rank. No fee.
- AnalyticsService from the first test place: custom events, onboarding funnels (step by step), economy events (sources/sinks). They feed the gate's numbers and Discovery-relevant metrics.

## Export
Publish test place as private; never public without the user's approval.

## QA thresholds
Funnel step drop-offs reviewed; UI usable on smallest target phone; accessibility options present.

## Compliance
Maturity questionnaire for test places with testers; tester data minimal; age-based rules respected.

## Money asks
None for the test place. Ads/sponsored experiences only later.
