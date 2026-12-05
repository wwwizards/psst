# TESTING

Test-run log recorded by [psst](https://github.com/wwwizards/psst) `-Record`. Newest run first.

Full regression: `psst -Record -Note '<what changed / expected result>'`

<!-- psst:runs -->

## 2026-12-04T22:18:39-05:00 · PASS · 100% (42/42)
- cmd: `psst -Output 'Minimal' -Record` · root: `psst` · mode: ON
- psst 0.6.3 · Pester 6.2.0 · pwsh 7.4.22
- note: v0.6.3 review intake and README infographic; full regression
  > Tests Passed: 42, Failed: 0, Skipped: 0, NotRun: 0
  > Duration: 55.79s
  > TEST SUMMARY: 100%

## 2026-12-04T12:17:56-05:00 · PASS · 100% (42/42)
- cmd: `psst -Output 'Minimal' -Record` · root: `psst` · mode: ON
- psst 0.6.3 · Pester 6.2.0 · pwsh 7.4.22
- note: v0.6.3: direct Import-Module psst self-bootstraps Pester on a cold host (RequiredModules removed) + 3 cold-import tests; expect all green
  > Tests Passed: 42, Failed: 0, Skipped: 0, NotRun: 0
  > Duration: 54.16s
  > TEST SUMMARY: 100%

## 2026-12-04T12:10:54-05:00 · PASS · 100% (39/39)
- cmd: `psst -Output 'Minimal' -Record` · root: `psst` · mode: ON
- psst 0.6.3 · Pester 6.2.0 · pwsh 7.4.22
- note: v0.6.3: cold start (tools/Install-PsstPrereqs.ps1 before import), .HANDOFF scaffold, review triage; expect all green
  > Tests Passed: 39, Failed: 0, Skipped: 0, NotRun: 0
  > Duration: 57.52s
  > TEST SUMMARY: 100%

## 2026-12-04T11:55:34-05:00 · PASS · 100% (36/36)
- cmd: `psst -Output 'Minimal' -Record` · root: `psst` · mode: ON
- psst 0.6.2 · Pester 6.2.0 · pwsh 7.4.22
- note: v0.6.2: PSST_COMPAT=0.5 Failed-tests list ported verbatim from v0.5.0 + golden parity test vs v0.5.0 tag; expect all green
  > Tests Passed: 36, Failed: 0, Skipped: 0, NotRun: 0
  > Duration: 50.14s
  > TEST SUMMARY: 100%

## 2026-12-04T11:50:25-05:00 · PASS · 100% (35/35)
- cmd: `psst -Output 'Minimal' -Record` · root: `psst` · mode: ON
- psst 0.6.2 · Pester 6.2.0 · pwsh 7.4.22
- note: v0.6.2: PSST_COMPAT=0.5 v0.5.0 output contract for Phoenix; promotion flow dev->qa->uat->main; expect all green
  > Tests Passed: 35, Failed: 0, Skipped: 0, NotRun: 0
  > Duration: 43.15s
  > TEST SUMMARY: 100%

## 2026-12-04T11:12:48-05:00 · PASS · 100% (30/30)
- cmd: `psst -Output 'Minimal' -Record` · root: `psst` · mode: ON
- psst 0.6.1 · Pester 6.2.0 · pwsh 7.4.22
- note: v0.6.1: folder arg = RootPath, NO TESTS RAN fails, Total excludes NotRun, ISO now; expect all green
  > Tests Passed: 30, Failed: 0, Skipped: 0, NotRun: 0
  > Duration: 35.15s
  > TEST SUMMARY: 100%

## 2026-12-04T09:57:22-05:00 · PASS · 100% (22/22)
- cmd: `psst -Output 'Minimal' -Record` · root: `psst` · mode: ON
- psst 0.6.0 · Pester 6.2.0 · pwsh 7.4.22
- note: v0.6.0: -Record TESTING.md log, LASTEXITCODE + block failures, opt-in network context, PSST_MODE, side-by-side installer, self-tests; expect all green
  > Tests Passed: 22, Failed: 0, Skipped: 0, NotRun: 0
  > Duration: 29.18s
  > TEST SUMMARY: 100%

