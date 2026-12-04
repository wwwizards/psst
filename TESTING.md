# TESTING

Test-run log recorded by [psst](https://github.com/wwwizards/psst) `-Record`. Newest run first.

Full regression: `psst -Record -Note '<what changed / expected result>'`

<!-- psst:runs -->

## 2026-12-04T09:57:22-05:00 · PASS · 100% (22/22)
- cmd: `psst -Output 'Minimal' -Record` · root: `psst` · mode: ON
- psst 0.6.0 · Pester 6.2.0 · pwsh 7.4.22
- note: v0.6.0: -Record TESTING.md log, LASTEXITCODE + block failures, opt-in network context, PSST_MODE, side-by-side installer, self-tests; expect all green
  > Tests Passed: 22, Failed: 0, Skipped: 0, NotRun: 0
  > Duration: 29.18s
  > TEST SUMMARY: 100%

