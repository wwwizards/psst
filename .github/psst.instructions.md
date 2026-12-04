---
description: psst module - PowerShell Script Tester with network telemetry
applyTo: '**/psst/**'
requires:
  - '.github/copilot-instructions.md'
version: 0.6.2
tags: [testing, pester, smoke, integration, telemetry]
status: active
lastModified: 2026-12-04
maintainer: Sol-02
---

## psst Module (PowerShell Script Tester)

### Purpose
Smart Pester test runner with fuzzy pattern matching, category tags, and network context telemetry.

### Quick Start
```powershell
# Use the working copy (dev) without installing
Import-Module ./psst.psd1 -Force

# Run tests
psst                    # All tests
psst smoke              # Fast precommit checks
psst integration        # Cloud-dependent tests
psst h                  # Fuzzy match (hostpool.Tests.ps1)
psst 07                 # Phase-based (dashboard tests)
psst -Record -Note 'x'  # Full regression + prepend summary to TESTING.md (before commit)

# psst's own suite (working copy)
pwsh -NoProfile -File tools/Test-Psst.ps1 -Record -Note 'what changed'
```

### Category Tags (v0.5.0)
- **Smoke**: Fast precommit validation (<5s per test)
- **Integration**: Cloud-dependent tests (opt-in with `$env:RUN_INTEGRATION_TESTS=1`)
- **Unit**: Isolated logic tests
- **Sanity**: Quick health checks
- **Cost**: Budget/SKU validation tests
- **Phase07**: Dashboard/telemetry tests
- **Phase08**: Post-deployment diagnostics

### Network Telemetry (opt-in since v0.6.0)
- **Off by default**: no outbound calls unless `-NetworkContext` or `$env:PSST_NETCTX = 'ON'`
- **Legacy consumers**: `$env:PSST_COMPAT = '0.5'` restores the v0.5.0 output contract (always-on network context, Phoenix telemetry labels, old summary/exit rule)
- **Public IP detection**: via `Get-NetworkContext` if loaded, else `icanhazip.com`
- **VPN detection / NAT status**: only via `Get-NetworkContext`
- **Telemetry events**: only if `Write-TelemetryEvent` (psstel) is loaded; labels from `PSST_TENANT` (default `local`) and `PSST_PROJECT` (default RootPath leaf)

### Mode Toggle
```powershell
# Disable psst intelligence (pure Pester passthrough for debugging)
$env:PSST_MODE = 'OFF'     # legacy name $env:PSST also honored
psst

# Re-enable
$env:PSST_MODE = 'ON'
```

### Exit Code
`psst` returns 0/1 and sets `$LASTEXITCODE`. Failing tests, blocks (`BeforeAll`) or test files all fail the run. Never `exit` inside the module; callers use `exit (psst)`.

### Dependencies
- **Pester >= 5.7.0**: Auto-installs if missing
- **PowerShell Core (pwsh)**: Required for cross-platform compatibility

### File Structure
```
psst/
  psst.psm1           # Main module logic (private helpers + exported psst)
  psst.psd1           # Manifest (version, dependencies)
  Install-psst.ps1    # Side-by-side install into <Modules>\psst\<version>, re-import
  README.md           # User-facing documentation
  CHANGELOG.md        # Version history
  AGENTS.md           # Rules for AI agents / contributors
  TESTING.md          # Run log, newest first (psst -Record)
  tests/
    psst.unit.Tests.ps1         # Helpers (isolated dynamic module)
    psst.integration.Tests.ps1  # End-to-end in a child pwsh against $TestDrive fixtures
  tools/
    Test-Psst.ps1     # Run the suite with the working-copy module
```

### Testing Conventions
```powershell
# Tag tests for psst discovery
Describe 'MyScript smoke' -Tag 'Smoke' {
  It 'file exists' { Test-Path $script:path | Should -BeTrue }
}

Describe 'MyScript integration' -Tag 'Integration' {
  BeforeAll { 
    if (-not $env:RUN_INTEGRATION_TESTS) { 
      Set-ItResult -Skipped -Because 'opt-in required' 
    }
  }
  It 'runs with exit code 0' {
    $p = Start-Process pwsh -ArgumentList '-File', $script:path -PassThru -Wait
    $p.ExitCode | Should -Be 0
  }
}
```

### Troubleshooting
- **"Pester module not found"**: Run `Install-Module Pester -MinimumVersion 5.7.0 -Force`
- **Fuzzy matching not working**: Check `$env:PSST_MODE` (should be empty or 'ON')
- **Network telemetry failing**: Opt-in only; check internet connectivity (psst fails gracefully if offline)
- **Tests not discovered**: Ensure `*.Tests.ps1` naming convention

### Known Issues
- Fuzzy matching may over-match (e.g., `psst a` finds `agile.Tests.ps1` AND `foundation.Tests.ps1`)
- Untagged tests are only selectable by filename or `other` until filename-tier inference lands (#6)

### Roadmap
Tracked as GitHub issues (version labels in issue titles): filename-tier categories (#6) and `-CodeCoverage` (#7) for v0.7.0; pyst parity (#9) for v0.8.0. Longer-range ideas live in ROADMAP.md.

### Related Documentation
- [Main README](../README.md) - User-facing documentation
- [CHANGELOG](../CHANGELOG.md) - Version history
- [Backlog Ticket - README Polish](../../../../../../DATA-TIER/APPS/Agile-Wizard/Idea-Map/NEW-251123-C2S02-STORY-psst-README-Marketing-Polish.md)
