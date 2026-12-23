---
name: name-collision-check
description: >-
  Use before using or proposing ANY name (game, bot, product, project folder,
  repo, place, group, item, creature, brand, working title): checks it against
  existing games, stores, web, handles and trademark databases, and records the
  result.
---
# Name collision check

Check first, name second. Report the evidence with the name. A name is "free" only with recorded queries and results; never from memory.

## Steps (every candidate, exact name + close variants: plural, spacing, hyphens, genre suffixes)
1. **Platforms**: Roblox experience search and group search; Steam store search; itch.io; Epic Games Store; GOG; Apple App Store; Google Play. See `roblox.md` / `steam.md` for platform specifics.
2. **Roblox text filter**: confirm the name is not filtered/censored (test in Studio or via the filter; if untestable, record "not tested").
3. **Web and video**: quoted search `"<name>"`, `"<name>" game`, `"<name>" roblox`, `"<name>" steam`; YouTube search.
4. **Domains and socials**: .com/.gg/.io; YouTube, TikTok, X, Discord, Roblox group.
5. **Trademarks**: USPTO, EUIPO, WIPO Global Brand Database, TURKPATENT (owner is in Turkey). Flag exact or confusingly similar marks in game-related classes (9, 41).
6. **Meaning**: say it aloud; check translations for bad meanings.
7. **Record** in `docs/naming-check.md` (template below). Verdict: FREE / RISKY / CLASH.
8. If a check can't run (site blocked, login wall), record "not checked" and why; never invent a result.

## Rules
- Prefer a distinctive coined word plus a descriptive subtitle over generic compounds ("Anime Defense").
- Avoid third-party IP: character names, logos, show or franchise titles.
- After the decision, keep folder, repo, place and display names consistent; rename in one change.
- **A collision check is not legal clearance.** Before paid launch or marketing, a trademark professional is a paid ask (`project-risk-and-money`, needs table row 5).

## Record template (docs/naming-check.md)
```
## <candidate> - <date>
| Check | Query | Top results | Verdict |
|---|---|---|---|
| Roblox experiences/groups | | | |
| Roblox text filter | | | |
| Steam / itch / Epic / GOG | | | |
| App Store / Google Play | | | |
| Web / YouTube | | | |
| Domains / socials | | | |
| USPTO / EUIPO / WIPO / TURKPATENT | | | |
Final: FREE / RISKY / CLASH - reason. Not legal clearance.
```

## Routing
Routing: Grok does all code, prep, drafts and research; Claude/ChatGPT only for a few high-impact design jobs, as one-shot briefs in isolated folders (`multi-ai-task-routing-token-budget`, `paid-model-one-shot-brief`). Model ids only via aliases in `~/.ai-usage/models.md`. Never lower quality to save tokens. Long jobs run visibly on the user's Mac.
