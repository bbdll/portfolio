# Yiğit | Roblox games, web projects and tools

I'm a solo developer. My main project is [Skip and Summon](#skip-and-summon), a Roblox game where you collect creatures by skipping stones. [How I work](#how-i-work) covers what I do myself and where I use Grok Build.

## Projects

[Browse all project repositories by category](docs/REPOSITORIES.md)

| Project | Type | Source |
|---|---|---|
| [Skip and Summon](#skip-and-summon) | Game | [Source](projects/skip-and-summon/source/) |
| [Cat Café RNG](#cat-café-rng) | Game | [Source](projects/cat-cafe-rng/source/) |
| [Shadow Slave Experience](#shadow-slave-experience) | Web | [Source](projects/shadow-slave-experience/source/) |
| [Forma console](#forma-console) | Web | [Source](projects/forma-console/dist/) |
| [Vault Galaxy](#vault-galaxy) | Tool | [Source](projects/vault-galaxy/) |
| [Discord bot](#discord-bot) | Tool | [Source](projects/discord-bot/source/) |
| [OLED Black and Apple Watch](#oled-black-and-apple-watch) | Tool | [Source](projects/oled-themes/) |
| [Music](#music) | Audio | screenshots only |

## Skip and Summon

Each bounce adds luck. A creature rises from the last splash and goes into your aquarium.

![Skip and Summon lake in day and night](media/01-map-lakes-day-night.jpg)

### Follow one throw through the code

1. [SkipSim](projects/skip-and-summon/source/common/shared/Util/SkipSim.luau) simulates the bounces using the throw angle, power, equipment and lake conditions.
2. [BounceChain](projects/skip-and-summon/source/common/server/Pipeline/BounceChain.luau) applies the minimum bounce count for assisted throws. [LuckRoll](projects/skip-and-summon/source/common/server/Pipeline/LuckRoll.luau) uses the result to select a creature.
3. [The pipeline tests](projects/skip-and-summon/source/tests/sim/Pipeline.luau#L98-L118) check a specific outcome. With six bounces in the near zone and seed 32, the roll must return creature 101 with mutations 3 and 1.

### Build and tests

The game runs on a Rojo, Luau and Lune stack with ProfileStore saves and Zap networking. Scripts generate the world, creatures, pets, icons and stud textures, then render them headless.

| Part | What's there |
|---|---|
| Code | 341 Luau files, about 103,000 lines across shared, server, client, tools and tests |
| Tests | 77 test files. All 26,207 assertions passed on 24 Dec 2026 with Lune 0.11.2 |
| Creatures and pets | 33 creatures, each with a cute form and a true form, plus 8 night-only species and 14 pets from Basic to Divine |

To reproduce the result, open [the source directory](projects/skip-and-summon/source/) and run `lune --version`, then `lune run tests/run`. Use version 0.11.2 from [rokit.toml](projects/skip-and-summon/source/rokit.toml). Version 0.10.5 stopped while reading the shop icon in the HUD test.

The game is not published yet, so there are no player numbers to report. The [source snapshot](projects/skip-and-summon/source/) is commit 4a377b2, with superseded model versions, reference sheets and agent job folders left out.

I use a [Blender script](pipelines/creature_gen_roblox_v7.py) to model the creatures. The first sheet shows their toy-like forms.

![Cute creature forms](media/05-creatures-cute-forms.jpg)

![Pets from Basic to Divine](media/08-pets-basic-to-divine.jpg)

![Night-only species](media/07-night-species.jpg)

## Cat Café RNG

Before Skip and Summon, I built a Roblox game that pairs a cat café with a chance-based collection system. I used Blender scripts for the key art, thumbnails, icon and pass art. Players open boxes to collect cats, the cats earn cash in the café while customers add tips, and that cash buys more boxes and upgrades. [The source is included here](projects/cat-cafe-rng/source/).

![Café interior thumbnail for Cat Café RNG](media/projects/cat-cafe-thumb-cafe.jpg)

## Shadow Slave Experience

I built this unofficial WebGL fan project as a tribute to Shadow Slave by Guiltythree / Webnovel. The site uses paintings by NotEpic (X @Logicsterrr). Scrolling moves the camera through First Nightmare, Shadow Core, Awakening and Forgotten Shore. The [source](projects/shadow-slave-experience/source/) excludes the paintings, soundtrack and reference write-up.

![Shadow Slave Experience, the Awakening act with its procedural black sun](media/projects/shadow-slave-own-layers.jpg)

I captured the procedural layers with the paintings turned off.

## Forma console

Forma is a small static site that opens on a figure drawn from zeros and ones on an HTML canvas, then moves through a key screen, a one-time password screen and a Clients / Build view. All data is demo data and stays in the browser. Open [index.html](projects/forma-console/dist/index.html) locally with the other files in [dist](projects/forma-console/dist/).

## Vault Galaxy

I built Vault Galaxy 1.1.1 to explore the links between Obsidian notes in 3D. The plugin uses three.js to group notes by folder around a central black hole, and you can search for a note and fly to it. I rendered this preview with synthetic notes to keep my vault private; [source](projects/vault-galaxy/), [README](projects/vault-galaxy/README.md).

![Vault Galaxy showing folder clusters in a synthetic Obsidian vault](media/projects/vault-galaxy-demo.jpg)

## Discord bot

I built a Turkish Discord bot for a community that plays 5v5 League of Legends and Valorant matches. It sets up 5v5 lobbies, builds teams by position and ELO, and gives members private voice rooms when they join a channel. It also handles moderation, tickets, levels and an economy; [source](projects/discord-bot/source/), without the Poro art.

![Rank, profile, leaderboard and match result cards drawn by the Discord bot with sample data](media/projects/discord-bot-cards.jpg)

The cards used sample data and generated placeholder avatars.

## OLED Black and Apple Watch

I made matte black-and-white themes for macOS Terminal, Cursor, VS Code, Claude Code CLI, Codex CLI and Blender. A headless Python script applies the Blender theme, and I prepared a ChatGPT theme import plus Stylus styles for claude.ai and chatgpt.com. The [OLED files](projects/oled-themes/) include the theme configs, the five Apple Watch backgrounds and a pairing recommendation for the Modular Ultra face.

![Spiral, Wave, Orbit, Peaks and Bird Apple Watch backgrounds](media/projects/apple-watch-oled-faces.jpg)

## Music

My five Logic Pro projects include instrumental drafts and variations, “Gece İzleri” and a shoegaze piece. On “Audio 13” I cleaned up vocals, corrected pitch, balanced levels and kept loudness measurements; I used Seed-VC for voice conversion on later takes. No audio is included.

![Tracks area of an instrumental project in Logic Pro](media/projects/music-logic-tracks.jpg)

## How I work

I set the direction and review contact sheets. Grok Bot plans jobs, prepares briefs and references, runs builds and tests, and keeps shared project notes in Obsidian. Grok Build writes and fixes code. Codex and Claude each get a single brief for a design or 3D job. Free checks run before any model review, including StyLua, Selene, Lune tests and Rojo builds.

[`pipelines/`](pipelines/) holds samples of the scripts that build Skip and Summon art. I use [65 skills](skills/SKILLS.md) from `skills/own/` to plan jobs, budget tokens and check the work. I've included [24 Obsidian notes](vault/SkipAndSummon/) on creature models, maps, pets, night species, HUD revisions, release checklists and reviews.

## License and exclusions

My own work in this repository is under the [MIT License](LICENSE). Third-party material keeps its own terms; see the note in the license file. Third-party reference material from my vault, downloaded asset packs, account details and chat logs are left out on purpose. See [docs/EXCLUSIONS.md](docs/EXCLUSIONS.md).
