# State: psst

```
# --------------------------------------------------------------------------
# NOTES: STATE.md
# --------------------------------------------------------------------------
# ABSTRACT: Current snapshot, relations, blockers and next steps.
# CREATED: 261204 BY: Claude(opus-5.5)::Copilot-SDK.VSCode::psst
# UPDATED: 261204 BY: Claude(opus-5.5)::Copilot-SDK.VSCode::psst - v0.6.3 cold start + handoff scaffold (#14)
# ARCHITECT: JN (Joe Negron)
# TECHLEAD: JN (Joe Negron)
# VERSION: 0.6.3
# STAGE: ACTIVE
# --------------------------------------------------------------------------
```

## Relations

| Relation | Repository / system | Notes |
|---|---|---|
| Consumer | Phoenix hosts | Install psst from GitHub `main` automatically and parse its console output. Need Machine env `PSST_COMPAT=0.5` before v0.6+ reaches `main` (PDD-02). |
| Consumer | Cold-start pipelines (owner's other pipelines) | Clone and run on fresh hosts. Any entry point works: `Install-psst.ps1`, `tools/Test-Psst.ps1`, or a direct `Import-Module psst` (installs Pester ≥ 5.7.0 from PSGallery if missing; PDD-05). Offline hosts: pre-stage Pester. |
| Consumer | Every repo's AGENTS.md (ltm-dash, A2M8-DevOps, BigIPReport fork, ...) | Agents are told to test PowerShell with psst and record to TESTING.md. |
| Convention source | repoMgr (`D:\PROJECTS\wwwizards\repoMgr`) | `<Subject>.<tier>.Tests.ps1` naming (#6); also the backup tool to use before destructive git operations. |
| Sibling | pyst (Python companion, #9) | Mirror UX; ltm-dash uses a `pyst.py` runner today. |
| Shared tooling | A2M8-Core | Git hooks and session tools. |

## Snapshot

- Remote: `https://github.com/wwwizards/psst` (public). Local clone: `D:\PROJECTS\wwwizards\psst`.
- Branches: `dev` has v0.6.3 (this session). `qa` is fast-forwarded to `dev`. `uat` = `main` = tag `v0.5.0` (`ecb837f`), the rollback point.
- PR #13 (`qa` → `uat`) is open for the owner's reviewer bot; it now carries v0.6.3. PR #12 (`dev` → `qa`) was merged.
- Code review 261204 (GPT-6.2, static, against v0.6.1, no tests run) is triaged in [FEATURE.md](FEATURE.md#code-review-261204-triage). The review files stay in the git-ignored `.temp/`.
- Cold start verified: with no Pester ≥ 5.7.0 on `$env:PSModulePath`, v0.6.2 `Import-Module psst` failed with "The required module 'Pester' is not loaded". v0.6.3 removes `RequiredModules`; import runs `tools/Install-PsstPrereqs.ps1` and loads Pester ≥ 5.7.0 (PS-01, PS-02). Tested offline by simulating a host with only the inbox Pester 3.4.0.
- Tests: unit + integration, run by `tools/Test-Psst.ps1`. Latest result is the top entry in [TESTING.md](../TESTING.md).
- Owner workstation has psst 0.6.1 and 0.6.2 installed side by side in `Documents\PowerShell\Modules\psst\`; 0.6.3 is not installed there.

## Blockers

- PB-01: merging `uat` → `main` deploys to Phoenix. Owner must set `PSST_COMPAT=0.5` (Machine scope) on the Phoenix hosts first, and approve the merge.
- PB-02: CR-002 (selection semantics: union vs filename-first precedence) needs an owner decision before it changes; it changes which tests run. Decide together with #6.

## Next actions

1. Owner: reviewer bot on PR #13; decide whether to merge `qa` → `uat`.
2. Owner: PB-01, then PR `uat` → `main` and tag `v0.6.3`.
3. Next session (v0.6.4): PS-03..PS-06 (behaviour-safe review fixes, see FEATURE).
4. Owner: decide PB-02 (CR-002 with #6) before v0.7.0.
5. v0.7.0: coverage (#7, CR-009), #6, portability (CR-008), structured records (CR-012), CI matrix.
