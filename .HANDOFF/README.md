# .HANDOFF: psst

```
# --------------------------------------------------------------------------
# NOTES: README.md
# --------------------------------------------------------------------------
# ABSTRACT: Handoff entry points and cold-start reading order.
# CREATED: 261204 BY: Claude(opus-5.5)::Copilot-SDK.VSCode::psst
# UPDATED: 261204 BY: Claude(opus-5.5)::Copilot-SDK.VSCode::psst - initial scaffold (v0.6.3, #14)
# ARCHITECT: JN (Joe Negron)
# TECHLEAD: JN (Joe Negron)
# VERSION: 0.6.3
# STAGE: ACTIVE
# --------------------------------------------------------------------------
```

This folder follows the A2M8 crawl-level handoff layout so work can resume from a clean checkout without chat history. Read the files in table order, then run the bootstrap in [AGENTS.md](../AGENTS.md#start-here-cold-start).

| File | Purpose |
|---|---|
| [STATE.md](STATE.md) | Relations, current snapshot (branches, PRs, versions), blockers and next actions. |
| [FEATURE.md](FEATURE.md) | Backlog by target version, including the 261204 code-review triage. |
| [DESIGN.md](DESIGN.md) | Recorded decisions and the output contract. |
| [PROTOCOL.md](PROTOCOL.md) | Handoff, metadata and ID conventions. |
| [SESSIONS/](SESSIONS/README.md) | Session records, newest last. |

Test evidence is in [TESTING.md](../TESTING.md) (newest run first) and release notes are in [CHANGELOG.md](../CHANGELOG.md).
