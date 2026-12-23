---
name: ai-usage-ledger
description: >-
  Use when running multi-AI projects with limited Claude/ChatGPT plans (plus the
  free ChatGPT dot and Antigravity/Gemini): keep the usage ledger and queue,
  check quota and reset times before any paid run, log each run with effort and
  usage fields, and reschedule paid work around resets instead of hitting
  limits.
---
# AI usage ledger

Plan status is account-wide: ONE global plans file `~/.ai-usage/plans.md` on the machine where jobs run, read by every bot. Per-project files (`.orchestra/usage.md`) hold only that project's run lines. Money and risk live in `project-risk-and-money`, not here.

## How the plans work (CANONICAL ledger facts)
- Claude Pro and ChatGPT Plus have rolling windows of about 5 hours plus a weekly cap. Track both; don't start a big batch with under an hour left in a window.
- **Claude**: claude.ai, Claude Desktop and Claude Code share one pool. No casual claude.ai chat; it burns design budget.
- **ChatGPT Plus**: Chat and image generation have limits separate from Codex and the Work tab. Key images can be made in ChatGPT Chat without eating Codex budget. Work-tab tasks share Codex limits.
- Caching and TTLs: `ai-token-efficiency-tactics`.
- **ChatGPT dot**: its own work is outside the Plus/Codex shared limit (Plus has a separate dot limit); it must never start Codex/Work threads. Instant chats are unlimited.
- **Antigravity (agy, Gemini models)**: Free/Google AI Plus quota refreshes weekly; Google AI Pro/Ultra refresh every 5 hours until a weekly cap. Check with `agy usage --json` (needs sign-in). AI-credit overages cost money: keep OFF.
- **Gemini CLI**: daily request cap (about 1,000/day on a personal login, 1,500 on AI Pro); whether it shares Antigravity's quota is undocumented, so treat it as shared.
- **Claude**: OFF on every surface since 2026-12-15 (no tokens) until the owner says otherwise; plans.md status `out`.

## Measure, don't guess
- `npx ccusage` (claude weekly/daily/blocks) and `npx ccusage codex` work locally but **only see CLI logs**; app chats are not included.
- Per-run: usage fields from the CLI JSON output, logged by `~/.ai-usage/paid-run.sh`.
- Antigravity runs bypass paid-run.sh: log from `agy -p ... --output-format json` usage (input, output, thinking, cache_read) by hand under Paid runs. Dot runs: log the date, task URL and result (no token fields).

## Ledger format (`~/.ai-usage/plans.md`)
```
## Plans
| Tool | Plan | Limit window | Next reset | Status (ok / low / out) | Last checked |

## Paid runs
| Date | Tool + model + effort | Job | Rounds | Pass/fail | Reason | Usage (in / out / cache_read / cache_creation) | Result (used / partly used / wasted) |

## Queued for after reset
- <job> - <tool> - <brief path> - <key job? y/n>
```

## Logging (CANONICAL)
Log per paid run: rounds, pass/fail, reason, the **explicit effort level**, and the real usage fields from `--output-format json` (Claude: input, output, cache_read_input_tokens, cache_creation_input_tokens; Codex: input, cached_input, output). paid-run.sh appends the automatic part; the reviewer fills rounds, pass/fail and reason.

## Rules
1. Before any paid run, read the ledger. If the tool is low or out, do not launch and do not run a cut-down version: queue it. paid-run.sh does this automatically (exit 5).
2. Key jobs (`multi-ai-task-routing-token-budget`) are never moved to Grok; they stay queued until reset.
3. When the owner says a limit is almost gone, mark it low or out right away.
4. When a logged reset time arrives, launch queued jobs, key jobs and highest priority first, batching related jobs for caching.
5. A wasted run means the brief needs work (`paid-model-one-shot-brief`).
6. Grok Build has a large limit, but log it if it ever throttles.

## Weekly review (one routine, no monthly prune)
- Which paid runs paid off; what could have gone to Grok (non-key jobs only).
- Cache hit share from cache_read vs input; whether batching within the TTL happened.
- Archive old run lines into `plans-archive.md` as part of this review.
- Workspace and skill hygiene checks (`agent-workspace-hygiene`), including flagging bot-made rules without a reason.
