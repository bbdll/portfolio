# AGENTS.md — Skip and Summon (Roblox)

AI tool detail: docs/ai-rules.md. Design: docs/GDD.md (read ONLY the sections your task names). World/art: docs/map-design-research.md, docs/STUDIO_TODO.md. Older detail (layout, source-of-truth order, history): docs/agent-reference.md — open only if needed.

## Layout
common/shared (Config, Types, Util, Net = Zap-generated, don't edit) · common/server (services, Pipeline) · common/client · places/main (single place) · net/net.zap · tests/ (Lune) · docs/

## Gates (free, run before any review; fix failures in the same job)
```
export PATH="$HOME/.rokit/bin:$HOME/.local/bin:$PATH"
stylua common places tests && stylua --check common places tests
selene common places tests
sh scripts/gen-net.sh            # only if net/net.zap changed
rojo build places/main -o build/main.rbxl
lune run tests/run
```

## Code rules
- --!strict; types in common/shared/Types.luau; numbers in common/shared/Config only.
- Server owns state, money, RNG, inventory. Remote handlers: type/NaN/int → rate limit → data ready → state → ownership/cost → act. Remotes only from net/net.zap.
- Only DataService touches profile.Data; schema change = Version bump + migration + test. ProcessReceipt idempotent, grant saved before PurchaseGranted.
- task.* only; Trove cleanup. Mobile-first UI (safe area, ≥44 px). Strings in common/shared/Config/Strings.luau.
- Policy: odds shown before paid random items; PolicyService gate server-side, fail closed; never reward likes/favorites/follows; no pay-to-win; original IP only (never copy other games' assets).
- Don't edit AGENTS.md, .cursor/, .orchestra/; don't git commit (orchestrator does). Edit only files your prompt lists or creates. Don't read the whole repo or whole GDD.

## Tools and token rules (Yigit, 15 Dec 2026)
- ALL coding, reviews, UI copy, Studio MCP world build and play-tests: cursor-agent; model per job (docs/ai-rules.md): xhigh for hard logic and risky reviews, high for UI/feel/Studio, medium for docs and mechanical edits. Occasional second-opinion review may use a non-Grok Cursor model; never Codex/ChatGPT.
- Claude: paused until its weekly limit resets.
- Codex/ChatGPT: no code or review at all. Only 2–3 one-shot gpt-6.3-astra design jobs after its limit resets (hero creature models in Blender; hub/key landmark for icon/thumbnail), each with a complete brief and exact deliverables, no iteration. Otherwise never gpt-6.3-astra.
- Prompts short: point to files and GDD §§, batch all asks, list editable files.
- Reviews: diff-only, checklist-driven (skill roblox-code-review-checklist), max one per batch (combine small batches), none for trivial/docs-only changes, only on code that passes gates. One fix pass for P0/P1; P2 go to a later cleanup batch (docs/reviews/p2-backlog.md).

## Art style (approved)
Stud style per docs/map-design-research.md: stud MaterialVariants on all faces, trim bands, posts, weld/trim patterns; chunky simple blocks, oversized props, many small trims, big 3D sign letters with dark outlines — on ALL props, structures, signage; Blender hero models must match.

## Definition of done
All gates pass, new tests for new pure logic, no open P0/P1 for touched code.


## Astra job protocol
See docs/ai-rules.md (Grok preps everything; Astra one-shot in an isolated folder, artifact-only output; Grok does all fixes).
- Creator Store assets: v2: candidates first, IP check, quarantine, whitelist rebuild (tools/rebuild_asset), report scan, no PackageLinks or plugins, registry — docs/creator-store-policy.md.
