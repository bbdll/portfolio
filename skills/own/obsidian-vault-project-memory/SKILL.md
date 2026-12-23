---
name: obsidian-vault-project-memory
description: >-
  Use before and after any game/project job (models, maps, VFX, UI, code,
  research, lore) when the owner keeps an Obsidian vault as shared project
  memory: read the relevant vault notes and references first (cheaply, study
  only, never copy assets), then write back what the job produced (assets,
  references, decisions, lessons) so every AI and bot builds on it.
---
# Obsidian vault as shared project memory

The owner's Obsidian vault is the long-term memory for all AIs and bots: models, references, style rules, decisions and lessons. Use it both ways, cheaply.

## Before a job (read, token-cheap)
1. Find the vault root and its index (Home.md, INDEX.md, MOCs). Never bulk-load the vault.
2. Grep for the job's keywords (asset name, technique, tool, genre). Read only the 2-5 notes that matter, and only the relevant sections.
3. Pull in: reference images and models, style bibles, known pitfalls (import traps, tool bugs), prior versions of the same asset, and earlier decisions with their reasons.
4. In paid-model briefs, pass short excerpts or file paths, never whole notes (see paid-model-one-shot-brief).

## After a job (write back)
Add or update one note per deliverable in a project folder of the vault (e.g. `Projects/<Project>/`), in Obsidian markdown:
- **What was made:** files/paths, versions, commit hashes, asset ids, preview images (embed the contact sheet).
- **References used:** links/paths to the vault notes, images and models that informed it.
- **Decisions:** what was chosen and why, with the date.
- **Lessons:** what failed and the fix (add to the matching pitfalls note too).
- **Reusable parts:** generator scripts, briefs, rubrics, saved in the vault's library folder and linked.
- Link the note from the project hub note and tag it (`#asset`, `#reference`, `#decision`, `#lesson`).

## Rules
- **Study, never copy (owner rule 2026-12-16).** Vault models, images and references are for knowledge only: techniques, proportions, style principles, pitfalls. Never copy, import, trace or closely replicate them; every game asset stays original. Paid-model briefs must say "references are for study only, do not reproduce them".
- Never paste secrets, API keys or personal data into the vault.
- Keep notes short and factual; link rather than duplicate.
- Don't move, rename or delete the owner's existing notes; only add new ones or append clearly marked sections.
- Large binaries (FBX, blend) stay in the repo/art folder; the vault note links to them and embeds a small preview.
- Record which vault notes a job actually used in its report.
