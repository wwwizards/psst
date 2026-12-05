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
| Consumer | Cold-start pipelines (owner's other pipelines) | Entry points are designed to install missing Pester ≥ 5.7.0 from PSGallery (PDD-05), but actual cold installation success is not yet verified (PS-17). Offline hosts: pre-stage Pester. |
| Consumer | Every repo's AGENTS.md (ltm-dash, A2M8-DevOps, BigIPReport fork, ...) | Agents are told to test PowerShell with psst and record to TESTING.md. |
| Convention source | repoMgr (`D:\PROJECTS\wwwizards\repoMgr`) | `<Subject>.<tier>.Tests.ps1` naming (#6); also the backup tool to use before destructive git operations. |
| Sibling | pyst (Python companion, #9) | Mirror UX; ltm-dash uses a `pyst.py` runner today. |
| Shared tooling | A2M8-Core | Git hooks and session tools. |

## Snapshot

- Remote: `https://github.com/wwwizards/psst` (public). Local clone: `D:\PROJECTS\wwwizards\psst`.
- Branches: `dev` has v0.6.3 and the review-intake follow-up. `qa` has the v0.6.3 core through `0e1297d`; the follow-up requires promotion. `uat` = `main` = tag `v0.5.0` (`ecb837f`), the rollback point.
- PR #13 (`qa` → `uat`) is open for the owner's reviewer bot and carries the v0.6.3 core. PR #12 (`dev` → `qa`) was merged; promote the follow-up through a new PR.
- Code review 261204 (GPT-6.2, static, against v0.6.1, no tests run) is triaged in [FEATURE.md](FEATURE.md#code-review-261204-triage). The review files stay in the git-ignored `.temp/`.
- A second static review of pasted v0.6.3 module code is triaged in [FEATURE.md](FEATURE.md#code-review-261204-v063-triage); the PDF is ignored local input. Compatibility exit and network behavior are intentional legacy contracts, not safe to change without approval.
- Cold-start tests simulated only inbox Pester and verified opt-out and a stubbed failure; real installation success was not tested. v0.6.3 removes the manifest blocker and includes the bootstrap script in the installed module. PS-17 tracks the missing success-path evidence.
- Tests: unit + integration, run by `tools/Test-Psst.ps1`. Latest result is the top entry in [TESTING.md](../TESTING.md).
- Owner workstation has psst 0.6.1 and 0.6.2 installed side by side in `Documents\PowerShell\Modules\psst\`; 0.6.3 is not installed there.

## Blockers

- PB-01: merging `uat` → `main` deploys to Phoenix. Owner must set `PSST_COMPAT=0.5` (Machine scope) on the Phoenix hosts first, and approve the merge.
- PB-02: CR-002 (selection semantics: union vs filename-first precedence) needs an owner decision before it changes; it changes which tests run. Decide together with #6.

## Next actions

1. Owner: reviewer bot on PR #13; decide whether to merge `qa` → `uat`.
2. Owner: PB-01, then PR `uat` → `main` and tag `v0.6.3`.
3. Next session (v0.6.4): review PS-03..PS-06 and proposed PS-15..PS-17; preserve PDD-02/PDD-06 until the owner approves any change.
4. Owner: decide PB-02 (CR-002 with #6) before v0.7.0.
5. v0.7.0: coverage (#7, CR-009), #6, portability (CR-008), structured records (CR-012), CI matrix.
