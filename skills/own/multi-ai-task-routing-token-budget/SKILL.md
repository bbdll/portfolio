---
name: multi-ai-task-routing-token-budget
description: >-
  Use whenever work is split across AI apps or models (Claude Code, ChatGPT
  Codex, the ChatGPT dot, Antigravity/Gemini, Cursor/Grok Build), when budgeting
  tokens across small paid plans and a large Grok Build limit, when deciding a
  project's key-job list, or when any job will run on Claude, ChatGPT or
  Antigravity: it sets routing, the key-job rule, the free additive layers and
  the rules that keep paid-model token use minimal without lowering quality.
---
# Multi-AI routing and token budget

Context: small plans on Claude and ChatGPT (about 20 USD each), a huge limit on Grok Build (cursor-agent). Claude and ChatGPT tokens are scarce and must never be wasted; spending Grok tokens freely is fine. Model ids only via aliases in `~/.ai-usage/models.md`.

**Current status (2026-12-15): Claude is OFF on every surface (no tokens) until the owner says otherwise.** While it is off, Claude rows below route to: ChatGPT dot (free, additive) first, then Codex `gpt-6.3-astra` high. Check `~/.ai-usage/plans.md` status before routing.

## Default routing
| Task | Tool |
|---|---|
| All code: modules, UI, services, tests, refactors, fixes | Grok Build / cursor-agent (alias `code`) |
| Code review, diff-only and checklist-driven | cursor-agent, as a separate review-only job |
| Docs, rules, research, scaffolding, prep for paid jobs | Grok Build or the orchestrator's own tools |
| Studio or other MCP tool work | Whichever tool has that MCP and budget left (cursor-agent when Claude is out) |
| General design: design decisions, game/UX/art direction, key screens, final design doc | Claude alias `design` when on; while Claude is OFF: ChatGPT dot draft (additive) then Codex Astra high |
| Key visuals and 3D models (hero assets, icon/thumbnail landmark) | Codex, alias `visual-3d`, one tightly scoped one-shot run each |
| Key images | ChatGPT Chat image generation (limits separate from Codex; see `ai-usage-ledger`) |
| Free design drafts, direction packs, critiques | ChatGPT dot, additive (see below) |
| Vision QA (renders, sprite sheets, UI screenshots, icon/thumbnail mockups) vs the style spec | Antigravity `agy`, Gemini model, additive; Grok decides |
| Second design critique before a key job; long-context second read; adversary source tier in research | Antigravity `agy`, Gemini model, additive |
| 2D image candidates (transparent sprites, icons, badges) | ChatGPT Chat image first; Antigravity Nano Banana 3 as additive candidates, same blind-comparison gate as the dot |

## Free additive layers: ChatGPT dot and Antigravity (never lower quality)
Both are free extra layers. They never own or replace a key job; the paid key-job owner stays. Their output only adds to the paid job's refs.
- **ChatGPT dot** (added 2026-12-15): its own work is outside the Plus/Codex shared limit; ChatGPT Instant chats are free too. It must **never start Codex or Work threads** (those count) and never touch local files. Give it one task with one attached prompt file, artifact-only output (a single .md file).
- **Antigravity** (CLI `agy`; on macOS bundled at /Applications/Gemini.app/Contents/Helpers/agy). Headless: `agy -p ... --output-format json`; `--mode plan` for read-only reviews. **Gemini models only**: Claude models inside it stay OFF while Claude is off. Keep AI-credit overages OFF and never add a paid Gemini API key. Not signed in, low or out means skip it.
- **Gate for both:** Grok reviews every output against the spec (keep / fix / drop), fixes what it can and merges only the parts that add value, as a short advisory ref (target 6 KB or less) that says "the spec wins on conflict". An additive output may replace a paid job only if a blind comparison judged by a separate reviewer bot says it is equal or better.
- When Codex is low, the free layers may add critique or drafts, but key jobs still wait for the paid owner.

## Key-job list (CANONICAL)
- Decide per project upfront, in `docs/key-jobs.md`: **N named paid jobs**, each with its surface (Claude / Codex / ChatGPT Chat image) and model alias.
- **Nothing can demote a key job to Grok**, including a low plan: key jobs wait in the queue (`ai-usage-ledger`) until the plan resets.
- Key jobs go to the paid model first. Grok prepares **3-5 deliberately different directions**; the paid model picks and polishes one in one run.
- **Escalation ladder** (Grok, second Grok attempt, then paid) applies to **non-key jobs only**.
- Never two paid tools on the same job.

## Why paid models are kept for design
Claude's and ChatGPT's quality matters most in general design work, and the owner values it there. Spend their limited tokens on those high-impact design jobs, never on bulk code or routine review.

## ChatGPT: absolute minimum tokens, full quality
Save tokens by removing waste, not by cutting reasoning or quality: Grok prepares everything, ChatGPT gets a short brief and only the needed refs in an empty folder, no research, no exploring, no explanations, artifact-only output. Set reasoning effort to what the job truly needs, because a weak result that must be redone costs the most. Follow `paid-model-one-shot-brief` and log runs in `ai-usage-ledger`.

## Paid-model (Claude / ChatGPT) job rules
1. Grok prepares everything first: references, specs, dimensions, colors, blockouts, failing output.
2. Isolated folder with only the brief and its references. Never the repo, never the full design doc (`paid-model-one-shot-brief`).
3. One headless one-shot run per deliverable (`claude -p`, `codex exec`) through `~/.ai-usage/paid-run.sh`, which gates the brief, refs and ledger.
4. High reasoning effort for key design jobs (quality is never lowered). Medium only for small paid jobs. Always state the effort explicitly.
5. Grok does every technical touch-up, fix and export afterwards. At most one paid revision round, only for a taste problem Grok can't fix (revision inputs: `paid-model-one-shot-brief`).
6. Batch related Claude jobs within 1 hour and Codex jobs back to back for caching (`ai-token-efficiency-tactics`).

## Token-saving rules for all tools
1. Point to exact files and sections. Never paste whole docs or the repo.
2. Keep rule files short; detail in docs or skills (`agent-workspace-hygiene`).
3. Batch every ask for a unit of work into one prompt, and list the files to edit.
4. Run the free gates first (formatter, linter, type check, tests, build, banned-API grep). Never send failing code to review.
5. Review only the diff, at most once per batch. Skip review for docs-only or trivial changes.
6. Do one fix pass for P0 and P1. Collect P2 findings into a later cleanup pass.
7. Fresh session per job, for Grok too (`agent-workspace-hygiene` handoff).
8. The orchestrator polls rarely, reads only the final result line of a log, and avoids printing large output.
9. Cache decisions in docs so no tool re-derives them.

## Quality gates that cost no tokens (Roblox example)
selene, stylua, luau-lsp, Lune tests, rojo build, grep for banned APIs (`wait(`, `spawn(`, `loadstring`).
