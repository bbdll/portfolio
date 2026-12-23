# Vault Galaxy

Vault Galaxy draws an Obsidian vault as a 3D link graph. Notes sit in groups by folder, with a black hole at the core. The view uses three.js.

## Requirements

- Desktop Obsidian
- Obsidian 1.5.0 or later (`minAppVersion` in `manifest.json`)

## Install

This folder ships TypeScript source (`main.ts`, `shaders.ts`), `styles.css` and `manifest.json`. It does not include a built `main.js`. Bundle `main.ts` into `main.js`, for example with esbuild:

```
npx esbuild main.ts --bundle --external:obsidian --format=cjs --target=es2018 --outfile=main.js
```

Copy `main.js`, `manifest.json` and `styles.css` into `<vault>/.obsidian/plugins/vault-galaxy/` and enable Vault Galaxy under Community plugins.

## Open

Click the sparkle icon in the ribbon, or run the command "Open Vault Galaxy".

## Controls

- Drag to orbit
- Scroll to zoom
- Hover a note to see its links
- Click a note to fly to it and open it
- Use the search box to find a note and fly to it
- Click Rebuild to rebuild the graph

## Settings

"Excluded folders" lists folders to leave out of the galaxy, one folder per line, matched from the vault root.
