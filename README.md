# Yiğit: building with Grok

I'm Yiğit, a solo developer working on a Mac. I build Roblox games, web projects and tools.

## Projects

| Project | Type | Source |
|---|---|---|
| [Skip and Summon](#skip-and-summon) | Game | [source](projects/skip-and-summon/source/) |
| [Cat Café RNG](#cat-café-rng) | Game | [source](projects/cat-cafe-rng/source/) |
| [Shadow Slave Experience](#shadow-slave-experience) | Web | [source](projects/shadow-slave-experience/source/) |
| [Forma console](#forma-console) | Web | [demo](projects/forma-console/dist/) |
| [Vault Galaxy](#vault-galaxy) | Tool | [source](projects/vault-galaxy/) |
| [Discord bot](#discord-bot) | Tool | [source](projects/discord-bot/source/) |
| [OLED Black and Apple Watch](#oled-black-and-apple-watch) | Tool | [files](projects/oled-themes/) |
| [Music](#music) | Audio | screenshots only |

## Skip and Summon

My main project is Skip and Summon, an unreleased Roblox game. You skip a stone across a lake. Every bounce adds luck. Whatever rises from the last splash goes into your aquarium.

![Lakes in day and night](media/01-map-lakes-day-night.jpg)

The game runs on a Rojo, Luau and Lune stack with ProfileStore saves and Zap networking. Scripts generate the world, creatures, pets, icons and stud textures, then render them headless.

| Part | What's there |
|---|---|
| Code | 339 Luau files, about 103,000 lines across shared, server, client, tools and tests |
| Tests | 77 Lune test files. The suite passes with 26,207 assertions (checked 23 Dec 2026) |
| Creatures and pets | 33 creatures, each with a cute form and a true form, plus 8 night-only species and 14 pets from Basic to Divine |

The game is not published yet, so there are no player numbers to report. The [source snapshot](projects/skip-and-summon/source/) is commit 4a377b2: Luau game code, tests, tools, Blender generators, models, icons, places, design docs, lore, quests and the sound bible. Superseded model versions, reference sheets and agent job folders are left out.

Each creature is a parametric Blender model. The cute forms read as toys at first glance. Each creature also has a true form.

<table>
<tr>
<td><img src="media/05-creatures-cute-forms.jpg" alt="Cute creature forms"></td>
<td><img src="media/08-pets-basic-to-divine.jpg" alt="Pets from Basic to Divine"></td>
</tr>
<tr>
<td>Cute creature forms</td>
<td>Pets from Basic to Divine</td>
</tr>
</table>

![Night-only species](media/07-night-species.jpg)

## Cat Café RNG

Before Skip and Summon, I built a Roblox game that pairs a cat café with a chance-based collection system. I used Blender scripts for the key art, thumbnails, icon and pass art. The Kedi Kafe repository has 207 commits, about 37,000 lines of Luau in `src` and 48 test files; [the source is included here](projects/cat-cafe-rng/source/).

![Party thumbnail for Cat Café RNG](media/projects/cat-cafe-thumb-party.jpg)

## Shadow Slave Experience

I built this unofficial WebGL fan project as a tribute to Shadow Slave by Guiltythree / Webnovel. The site uses paintings by NotEpic (X @Logicsterrr). Scrolling moves the camera through First Nightmare, Shadow Core, Awakening and Forgotten Shore; [my code](projects/shadow-slave-experience/source/) is included, and the paintings, soundtrack and a reference write-up are not.

## Forma console

I drew a figure out of zeros and ones on an HTML canvas, with torn edges and color fringing. That scene opens Forma, a small static site: a key screen, a one-time password screen, then the Clients / Build view. All data is demo data and stays in the browser; [browse the static files](projects/forma-console/dist/).


## Vault Galaxy

I built Vault Galaxy 1.1.1 to explore the links between Obsidian notes in 3D. The plugin uses three.js to group notes by folder around a central black hole, and you can search for a note and fly to it. I rendered this preview with synthetic notes to keep my vault private; [browse the plugin source](projects/vault-galaxy/).

![Vault Galaxy showing folder clusters in a synthetic Obsidian vault](media/projects/vault-galaxy-demo.jpg)

## Discord bot

I built a Turkish Discord bot for a community that plays 5v5 League of Legends and Valorant matches. Members can organize a match and create a private voice room by joining a channel; the bot also handles protection, moderation, tickets, levels, an economy, giveaways, a starboard and an AI companion in DMs. The project has 32 commands and 32 test files; [the source is included here](projects/discord-bot/source/), without the Poro art.

![Banner for the 5v5 community bot](media/projects/discord-bot-banner.jpg)

## OLED Black and Apple Watch

I made matte black-and-white themes for macOS Terminal, Cursor, VS Code, Claude Code CLI, Codex CLI and Blender. A headless Python script applies the Blender theme, and I prepared a ChatGPT theme import plus Stylus styles for claude.ai and chatgpt.com. The [OLED files](projects/oled-themes/) include the theme configs, the five Apple Watch backgrounds and a pairing recommendation for the Modular Ultra face.

![Spiral, Wave, Orbit, Peaks and Bird Apple Watch backgrounds](media/projects/apple-watch-oled-faces.jpg)

## Music

My five Logic Pro projects include instrumental drafts and variations, “Gece İzleri” and a shoegaze piece. On “Audio 13” I cleaned up vocals, corrected pitch, balanced levels and kept loudness measurements; I used Seed-VC for voice conversion on later takes. I'm sharing a screenshot of the Logic window only; no audio is included.

![Instrumental project in Logic Pro](media/projects/music-logic-enstrumantal.jpg)

## How I work

I set the direction and review contact sheets. Grok Bot plans jobs, prepares briefs and references, runs builds and tests, and keeps shared project notes in Obsidian. Grok Build writes and fixes code. Codex and Claude each get a single brief for a design or 3D job. Free checks run before any model review, including StyLua, Selene, Lune tests and Rojo builds.

[`pipelines/`](pipelines/) holds samples of the scripts that build Skip and Summon art. I use [65 skills](skills/SKILLS.md) from `skills/own/` to plan jobs, budget tokens and check the work. I've included [24 Obsidian notes](vault/SkipAndSummon/) on creature models, maps, pets, night species, HUD revisions, release checklists and reviews.

## License and exclusions

My own work in this repository is under the [MIT License](LICENSE). Third-party material keeps its own terms; see the note in the license file. Third-party reference material from my vault, downloaded asset packs, account details and chat logs are left out on purpose. See [docs/EXCLUSIONS.md](docs/EXCLUSIONS.md).
