# Feature backlog: psst

```
# --------------------------------------------------------------------------
# NOTES: FEATURE.md
# --------------------------------------------------------------------------
# ABSTRACT: Backlog by target version, with the 261204 code-review triage.
# CREATED: 261204 BY: Claude(opus-5.5)::Copilot-SDK.VSCode::psst
# UPDATED: 261204 BY: Claude(opus-5.5)::Copilot-SDK.VSCode::psst - initial backlog + CR triage (v0.6.3, #14)
# ARCHITECT: JN (Joe Negron)
# TECHLEAD: JN (Joe Negron)
# VERSION: 0.6.3
# STAGE: ACTIVE
# --------------------------------------------------------------------------
```

## Intent

psst is the one command every repo uses to run PowerShell tests: discover `*.Tests.ps1`, select by fuzzy name or tier tag, print one summary block, set an exit code, and optionally prepend the summary to TESTING.md. Its console output is a public API (Phoenix parses it), so changes go behind the non-compat path (PDD-02).

## Delivered

| Version | Issue | Scope |
|---|---|---|
| 0.6.0 | #1 #2 #3 #4 #5 #8 | `-Record` to TESTING.md, exit codes incl. failed blocks, opt-in network context, `PSST_MODE`, side-by-side installer, self-tests, AGENTS.md. |
| 0.6.1 | #10 | Folder argument becomes `-RootPath`; NO TESTS RAN fails (CR-001); Root / Not run / ISO time in summary. |
| 0.6.2 | #11 | `PSST_COMPAT=0.5` reproduces the v0.5.0 output contract; golden parity test against tag `v0.5.0`. |
| 0.6.3 | #14 | PS-01/PS-02 cold start: `tools/Install-PsstPrereqs.ps1`; `RequiredModules` removed so a direct `Import-Module psst` bootstraps Pester; `.HANDOFF/`; AGENTS.md cold-start section. |

## Backlog

| ID | Target | Source | Item | Acceptance |
|---|---|---|---|---|
| PS-01 | 0.6.3 (done) | CR-004 part 1, #14 | Explicit Pester bootstrap before import. | Prereq script exits 0/1/2; installer and self-test call it; integration tests. |
| PS-02 | 0.6.3 (done) | CR-004 part 2, #14 | Direct `Import-Module psst` must work on a cold host: drop `RequiredModules`; the import calls the same prereq script (PSGallery only) instead of its own `Install-Module -Force` block, then loads Pester ≥ 5.7.0 explicitly. `PSST_NO_AUTOINSTALL=1` turns install-on-import off. | Cold-import tests: clear error with opt-out, prereq script called when missing, older loaded Pester replaced. |
| PS-03 | 0.6.4 | CR-003 | Stop setting Process execution policy to Bypass on every run; leave it to the caller. | No policy change after a run; compat output unchanged. |
| PS-04 | 0.6.4 | CR-010 | Route early exits (no files, no match, bad root) through `Complete-PsstRun` so `-Record` and `-PassThru` still work and `$LASTEXITCODE` is set. Compat mode keeps v0.5.0 behaviour. | Red runs recorded; integration test per early exit. |
| PS-05 | 0.6.4 | CR-011 | A path-like argument that doesn't exist is an error, not a silent name pattern (non-compat only). | Error + exit 1; tests with relative, spaced and missing paths. |
| PS-06 | 0.6.4 | CR-006, CR-007 | `-Record` writes atomically under a lock; an opt-in strict mode fails the run when the record can't be written. | Concurrent-writer test keeps both entries. |
| PS-07 | 0.7.0 | CR-009, #7 | Coverage passthrough (`-CodeCoverage`) and a coverage line in the summary; staged target from the review (80%). | Coverage shown for psst itself. |
| PS-08 | 0.7.0 | #6 | Infer the tier tag from `<Subject>.<tier>.Tests.ps1` when tests are untagged. | `psst smoke` selects `*.smoke.Tests.ps1` without `-Tag`. |
| PS-09 | 0.7.0 | CR-002, PB-02 | Selection semantics: document or change filename-first precedence vs union of name and tag matches. Owner decision first; design together with PS-08. | Same-file and cross-file tests for each combination. |
| PS-10 | 0.7.0 | CR-008 | Portability: `/` and `\` in archive exclusion; installer module paths and admin check per OS; stage and verify before replacing an installed version. | CI on Windows + Linux. |
| PS-11 | 0.7.0 | CR-012 | Records carry structured options, resolved root, repo and commit SHA; the command line is display-only. | Record fields tested; no secrets. |
| PS-12 | 0.7.0 | CR-005 | Separate opt-in for telemetry events vs network context; no calls by default (non-compat). | Mocked telemetry not called by default. |
| PS-13 | 0.7.0 | review recommendations | CI acceptance matrix (GitHub Actions: Windows + Linux, full clone for tags, cold host without Pester 5). | Workflow green on `dev`. |
| PS-14 | 0.8.0 | #9 | pyst: Python companion with the same UX. | Per #9. |

Targets are proposals until the owner confirms them. GitHub issues are opened per version when that session starts.

## Code review 261204 triage

Source: GPT-6.2 static review of v0.6.1 (no tests executed). Drop file: `.temp/261204-GPT6-UNVERIFIED-Code-Review-Session.zip` (git-ignored).

| CR | Review priority | Triage |
|---|---|---|
| CR-001 zero tests | High | Fixed in 0.6.1 (#10). Pass % counts selected tests, skips included. |
| CR-002 selection completeness | High | PS-09; needs owner decision (PB-02). |
| CR-003 execution policy | Medium | PS-03. |
| CR-004 dependency bootstrap | Medium | Confirmed as a cold-start blocker by test. PS-01 and PS-02 done in 0.6.3: one explicit bootstrap script, also used by import. Deviation: import still installs when Pester is missing (pull-and-go pipelines need it); opt out with `PSST_NO_AUTOINSTALL=1` (PDD-05). |
| CR-005 telemetry boundary | Medium | PS-12. |
| CR-006 concurrent recording | Medium | PS-06. |
| CR-007 evidence failure | Medium | PS-06. |
| CR-008 portability | Medium | PS-10. |
| CR-009 coverage | Medium | PS-07 (#7). |
| CR-010 early failure contracts | Medium | PS-04. |
| CR-011 positional path validation | Low | PS-05. |
| CR-012 invocation fidelity | Low | PS-11. |
