---
name: ai-token-efficiency-tactics
description: >-
  Use alongside multi-ai-task-routing-token-budget when planning or running
  Claude/ChatGPT/Grok work: extra tactics that multiply value per paid token
  (parametric outputs, prompt caching, fresh sessions, image downscaling, MCP
  trimming, brief dry-runs) without lowering quality.
---
# Extra token-efficiency tactics

Builds on the routing, brief, ledger and hygiene skills. More value per paid token, never lower quality.

## Get more out of each paid run
1. **Ask for generators, not single items.** The paid model writes a parametric kit once (Blender script with size/colour/feature parameters, style bible, UI component system, prompt template). Grok makes every variant.
2. **One run, many outputs.** Related design items in one brief so shared context is paid once.
3. **Structured outputs.** Compact tables or JSON instead of prose for decisions and specs.

## Cut input tokens
4. **Brief lint and Grok dry-run** before every paid run: `paid-model-one-shot-brief`.
5. **Downscale and crop images** to the resolution the job needs. Send 2-4 references, not 15.
6. **Fresh session per job**, Grok included: `agent-workspace-hygiene`.
7. **Trim tools.** Enable only the MCP servers a job needs; paid runs use no MCP.

## Caching (CANONICAL; vendor docs checked 2026-12-15)
- **Claude Code on a subscription, within plan usage**: 1-hour cache TTL for the main conversation, including `claude -p`. 5 minutes only for subagents and usage past the plan. The help center says cached content counts less against limits, with no published weighting.
- **Codex**: meters tokens; cached input costs about 5% of fresh input.
- Rules:
  - Stable prefix (shared instructions, BRIEF template header) + variable suffix (job specifics).
  - Batch related **Claude jobs within 1 hour**; run related **Codex jobs back to back**.
  - **Never add content just for caching.**

## Avoid waste
8. **Never loop a paid model** on failing tests or repeated fixes. Grok iterates; the paid model sees the final failing output at most once.
9. **Reuse across projects.** Keep good briefs, rubrics, style bibles and generator scripts in a shared library.
10. **Run paid jobs right after a reset,** batched by priority (`ai-usage-ledger`).
11. **Measure and review weekly** in the ledger review (`ai-usage-ledger`).
