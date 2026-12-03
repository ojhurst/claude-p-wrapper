# claude-p-wrapper

> Inherits from the global CLAUDE.md (`~/.claude/CLAUDE.md`). This file covers repo-specific conventions only.

## What This Is

A drop-in wrapper for the non-interactive Claude Code CLI that logs every call, fires hourly Gmail alerts, and suppresses calls past a hard cap to protect the Max plan allowance.

## Tech Stack

Single-file Python 3 script. No dependencies beyond the stdlib. Runs on macOS and Linux.

## Layout

- `claude-p` — the wrapper executable
- `claude-p-report` — companion script that summarizes the JSONL log by caller, model, and hour
- Call sites should invoke `~/apps/claude-p-wrapper/claude-p` directly or put `~/apps/claude-p-wrapper` on PATH.
- The usage log lives in this repo at `~/apps/claude-p-wrapper/logs/claude-p-usage.log`.
- Alert email uses `RESEND_API_KEY` from the environment, local JSON/env secret files, or James's shared secret files; local secret files are ignored by git.

## Rate Limits

- 100 calls per hour: warning email, call still proceeds
- 400 calls per hour: critical email, call is suppressed (returns exit 0, empty stdout)
- One email per tier per hour to avoid flooding
- The `EXEMPT_CALLERS` allowlist in `claude-p` bypasses the hard cap for event-driven callers (one user action equals one call). Timer-driven callers must never be exempted.

## Failover Cascade (Max → API key → email)

1. **Max subscription** (`claude -p` OAuth) is always tried first.
2. If Max fails on **auth** (Not logged in / 401) **or usage/rate limit** (usage limit reached, 429), the wrapper answers the caller through the claude-login brain using the Anthropic API key `/anthropic/api-key`. "API credits" means spend on that one key; there is no second credential.
3. Brain answered → email James immediately ("Max failed — using API credits"), deduped once per machine per reason per hour. Logged `error_category: brain_fallback`, `max_failure: <reason>`.
4. Brain also failed or unavailable → email James immediately ("EVERYTHING FAILED"), no grace window, storm-guarded to one per machine per 20 minutes. Logged `error_category: total_failure` with `brain_error`. Stdout is suppressed and the call exits non-zero.
5. For auth failures the separate grace-gated claude-login heal receipt still runs on top of this.

## Account Guard (Build 27)

Which Claude account the CLI runs on comes from the fleet-wide switch `~/apps/cc/bin/claude-account`, read through the resolver `~/apps/cc/bin/claude-auth` (`select_auth_env`). The wrapper never reads `~/.claude/oauth-token` itself unless the resolver is missing.

- Every call logs `account`, `auth_using`, `auth_hash` (12 chars) and `auth_verdict`. Never the token.
- Before the CLI starts, `claude-auth guard` hash-compares the token about to be used with the active account (local files, no API call). Mismatch: stderr `[claude-p] refused: account mismatch — …`, runs `claude-account apply`, exits **78**, logs `error_category: account_mismatch`. Nothing reaches the API and the failover cascade does not run, so a mismatch never falls to the API key.
- A caller that pins its own `CLAUDE_CODE_OAUTH_TOKEN` keeps it, and the guard judges it. `claude-account`'s probe sets `CLAUDE_AUTH_PROBE=<name>` to test a non-active account on purpose.
- `CLAUDE_P_AUTH_DRYRUN=1 claude-p` prints the auth verdict as JSON and exits without calling the CLI (used by `claude-account verify`).

## Wrapper Version

`WRAPPER_VERSION` at the top of `claude-p` tags every log line. Bump it whenever the log schema changes so older lines stay parseable. Adding a field is additive and does not require a bump; renaming or removing one does.

## Build Number

- Stored in `build.txt` (plain integer, root of repo)
- Bump on every commit: `echo $(($(cat build.txt) + 1)) > build.txt`
- Commit message format: `Build X: short summary`
- Always announce after bumping: "Build X of `claude-p-wrapper`: short summary" — spoken and written

## Deploy

- Push to GitHub, then `git pull` on every machine that has `~/apps/claude-p-wrapper`.
- Update call sites to point at `~/apps/claude-p-wrapper/claude-p` or include this repo on PATH.


## No time estimates, no stamina commentary
Do not estimate how long something will take. Do not comment on James's energy, time of day, or how long the session has run. Do not suggest pausing, saving for tomorrow, or coming back fresh. James decides when he is done. Just do the next thing.

## Checklists
This repo keeps its repeat routines as checklists in `checklists/` (James, 2026-12-03, after his Checklist Manifesto video): `<name>.json` is the checklist (each step: what, why, who does it, what counts as proof), `<name>.html` is built from it (never edit by hand), and `runs/<name>/<run>.json` records one run with a receipt per step and a picture when there is one (a thumbnail, a screenshot). Tool: `~/apps/cc/bin/repo-checklist-manager`. When work here follows a checklist, start a run, tick each step as it is done, and end the reply with `> ☑️ **Checklist**: <repo>/<name> · run <run>`, which Claude Code IDE draws as a live card. A routine done twice with no checklist gets one; a run that shows a gap adds a step. One-off extras are optional steps, never mandatory.
