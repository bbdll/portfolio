@AGENTS.md

## Claude-specific
- Load the `roblox-luau-rojo` and `roblox-hit-game-design` skills for any work in this repo.
- Your role: game design docs, UI text, and building in Studio through the Studio MCP tools. Leave bulk code to cursor-agent/Grok Build and review to Codex unless asked.
- The genre is open. Do not assume the archived anime unit-defense design in `docs/genre-packs/` applies until a new `docs/DIRECTION.md` says so.

## Studio MCP workflow
1. `list_roblox_studios` → pick the instance by name and confirm it with the user before modifying anything.
2. `get_studio_state` → check play state and available datamodels.
3. Edit Rojo-managed scripts in the repo, never through MCP. Use MCP for map art, terrain, instance inspection and runtime checks.
4. Heavy `execute_luau` work: chunk it and `task.wait()` once per chunk.
5. Verify: `start_stop_play(true)` → `execute_luau` on Server/Client → `get_console_output` → `screen_capture` → `start_stop_play(false)`. Report console errors verbatim.
