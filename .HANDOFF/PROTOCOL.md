# Protocol: psst

```
# --------------------------------------------------------------------------
# NOTES: PROTOCOL.md
# --------------------------------------------------------------------------
# ABSTRACT: Handoff, metadata and ID conventions for this repository.
# CREATED: 261204 BY: Claude(opus-5.5)::Copilot-SDK.VSCode::psst
# UPDATED: 261204 BY: Claude(opus-5.5)::Copilot-SDK.VSCode::psst - initial scaffold (v0.6.3, #14)
# ARCHITECT: JN (Joe Negron)
# TECHLEAD: JN (Joe Negron)
# VERSION: 0.6.3
# STAGE: ACTIVE
# --------------------------------------------------------------------------
```

Use the ai-labs 5-star thumbprint protocol v0.7.2 at crawl level, as in the sibling A2M8 repos (ltm-dash, A2M8-DevOps): STATE, FEATURE, DESIGN and SESSIONS.

- **Relations:** STATE begins with a Relations table beneath its metadata. Add reciprocal entries in the other repo when a relation is confirmed.
- **Headers:** Markdown documents use a fenced `NOTES` block. PowerShell scripts use the A2M8 script header (PURPOSE / ABSTRACT / CREATED / UPDATED / VERSION). Dates in `.HANDOFF` are `YYMMDD`; script headers keep ISO dates.
- **Formatting:** One physical line per Markdown prose paragraph.
- **IDs:** Backlog items `PS-`, blockers `PB-`, decisions `PDD-`. Code-review findings keep the reviewer's IDs (`CR-001`...). GitHub issues are `#n`. Keep IDs stable and add a short description when referring to one.
- **Versions:** One session = one version bump (see AGENTS.md). Session files are named `<YYMMDD>-v<version>-<topic>.md`.
- **Evidence:** Every session ends with a recorded full run in TESTING.md. A session record cites the run's result and the commit.
- **Working rules:** Follow [AGENTS.md](../AGENTS.md). Work on `dev`; promotion to `qa`, `uat` and `main` is by PR. Merging to `main` deploys to Phoenix, so it needs the owner.
