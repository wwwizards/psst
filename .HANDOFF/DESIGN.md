# Design: psst

```
# --------------------------------------------------------------------------
# NOTES: DESIGN.md
# --------------------------------------------------------------------------
# ABSTRACT: Recorded decisions. Change one only with the owner.
# CREATED: 261204 BY: Claude(opus-5.5)::Copilot-SDK.VSCode::psst
# UPDATED: 261204 BY: Claude(opus-5.5)::Copilot-SDK.VSCode::psst - decisions to date (v0.6.3, #14)
# ARCHITECT: JN (Joe Negron)
# TECHLEAD: JN (Joe Negron)
# VERSION: 0.6.3
# STAGE: ACTIVE
# --------------------------------------------------------------------------
```

| ID | Decision | Why |
|---|---|---|
| PDD-01 | Promotion flow `dev` → `qa` → `uat` → `main`, one PR per hop; releases tagged on `main`; one session = one version bump. | `main` is a deployment (Phoenix pulls it). Tags give a rollback point (`v0.5.0`). |
| PDD-02 | `PSST_COMPAT=0.5` reproduces v0.5.0's console lines, exit rule, Total, wording, network context and telemetry labels. New output goes only on the non-compat path. A golden parity test runs the `v0.5.0` tag against compat mode. | Phoenix parses the output and the owner won't change Phoenix code. |
| PDD-03 | Never `exit` inside the module; return 0/1 and set `$global:LASTEXITCODE`. Callers use `exit (psst ...)`. | `exit` closes the user's interactive shell. |
| PDD-04 | Unit tests load `psst.psm1` as an isolated dynamic module; integration tests run psst in a child pwsh against `$TestDrive` fixtures; never nest `Invoke-Pester` in-process. | The psst under test must not replace the psst running the tests. |
| PDD-05 | Pester is installed by one explicit bootstrap, `tools/Install-PsstPrereqs.ps1` (PSGallery only), shipped inside the installed module. The installer, the self-test and `psst.psm1` on import all call it. The manifest has no `RequiredModules`; the module loads Pester ≥ 5.7.0 itself. `PSST_NO_AUTOINSTALL=1` makes import fail with instructions instead of installing. | `RequiredModules` fails the import before any module code runs, so a pipeline that clones and runs `Import-Module psst` could never self-heal on a cold host (CR-004). One script keeps the install logic visible and testable. |
| PDD-06 | No outbound network calls unless opted in (`-NetworkContext` / `PSST_NETCTX=ON`); compat mode keeps v0.5.0's always-on behaviour. | Privacy and offline hosts; Phoenix contract. |
| PDD-07 | `-Record` prepends to TESTING.md, newest first, red runs included. The log is evidence, not a pass gate. | Owner's pre-commit evidence rule for every repo. |
| PDD-08 | Console summary and `-Record` share one summary object (`New-PsstSummary`). | One source of truth; reuse over duplication. |
| PDD-09 | Installs are side by side per version; `Import-Module psst` loads the highest. | Dev builds can coexist with the released version. |
