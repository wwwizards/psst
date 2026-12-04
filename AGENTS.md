# AGENTS.md — psst

> **UPDATED:** 2026-12-04 (v0.6.2). Instructions for any AI agent or contributor (VS Code Copilot, Claude Code, GPT CLI, humans).

## What this repo is
`psst` is a PowerShell module that wraps Pester. It discovers `*.Tests.ps1` files recursively, selects them by fuzzy filename or category tag, prints one summary block, and can prepend that summary to `TESTING.md`. Other repos and scripts consume the **installed** module, so treat its behaviour as a public API.

## Branching and versions
- Promotion flow: `dev` → `qa` → `uat` → `main`, one PR per hop. Never commit straight to `qa`, `uat` or `main`.
- `main` is what consumers pull. **Phoenix installs psst from `main` automatically**, so merging to `main` is a deployment. Phoenix hosts need `PSST_COMPAT=0.5` set *before* a v0.6+ merge reaches `main`.
- Releases are tagged on `main` (`v0.5.0`, ...). To roll back: `git checkout v0.5.0` and run `Install-psst.ps1 -Force`, after removing the newer version folder (the highest installed version wins).
- **One session = one version bump** in `psst.psd1` (`ModuleVersion`), the `psst.psm1` / `Install-psst.ps1` headers, `CHANGELOG.md`, and the README version history.
- Every change maps to a GitHub issue: https://github.com/wwwizards/psst/issues. The target version is in the issue title. Reference it in the commit (`(#n)`).
- Don't install a `dev` build over the user's profile unless asked. Installs are side by side per version, and `Import-Module psst` picks the highest one. Test with the working copy instead (below).

## Testing (mandatory)
1. Run the full regression with the **working copy**, never the installed module, and never `Invoke-Pester` directly:
   ```powershell
   pwsh -NoProfile -File tools/Test-Psst.ps1
   ```
2. **Before every commit**, record the final full run at the top of `TESTING.md`:
   ```powershell
   pwsh -NoProfile -File tools/Test-Psst.ps1 -Record -Note '<what changed / expected result>'
   ```
   Red runs are recorded too. The log is evidence, not a pass gate. Never hand-edit or reorder past entries.
3. Tests live in `tests/` and are named `<Subject>.<tier>.Tests.ps1`, where tier is `unit`, `smoke`, `sanity` or `integration`. Each `Describe` is tagged with the matching tier (`-Tag 'Unit'`).
4. Unit tests load `psst.psm1` as an isolated dynamic module (see `tests/psst.unit.Tests.ps1`), so they never replace the psst that is running them. Integration tests run psst in a **child pwsh** against fixture repos in `$TestDrive`; never nest `Invoke-Pester` in-process.
5. Add tests only for behaviour you introduce or fix.

## Coding rules
- PowerShell 7+, Pester ≥ 5.7.0. Keep `psst` the only exported function; helpers stay private in `psst.psm1`.
- Never call `exit` inside the module: it closes the user's shell. Return 0/1 and set `$global:LASTEXITCODE`.
- **Output contract:** with `PSST_COMPAT=0.5`, psst must match v0.5.0's console lines, exit rule and telemetry (`Write-PsstSummaryV05`). Put new output behind the non-compat path, and keep the compat integration tests green.
- No outbound network calls unless the user opts in (`-NetworkContext` / `PSST_NETCTX=ON`).
- Write files as UTF-8 without BOM (`[IO.File]::WriteAllText(path, text, (New-Object Text.UTF8Encoding $false))`).
- Keep the A2M8 header block (PURPOSE / ABSTRACT / CREATED / UPDATED / VERSION) on scripts and update `UPDATED` and `VERSION`.
- Reuse before you write: extend the existing helpers rather than duplicating logic. Console summary and `-Record` share one summary object (`New-PsstSummary`).
- Keep `pyst` (Python companion, issue #9) in mind. UX changes here should be ones pyst can mirror.

## Handoff
At the end of a session: record the full run in `TESTING.md`, update `CHANGELOG.md`, comment on and close (or update) the issues you worked on, and commit on `dev`.
