@{
    RootModule = 'psst.psm1'
    ModuleVersion = '0.6.3'
    GUID = 'a1b2c3d4-5e6f-7890-abcd-ef1234567890'
    Author = 'Joe Negron'
    CompanyName = 'Logic Wizards'
    Copyright = '(c) 2025-2026 Logic Wizards. All rights reserved.'
    Description = 'psst - PowerShell Script Tester. Smart Pester test runner with fuzzy pattern matching, network context telemetry, and auto-discovery. Run tests as easy as: psst foundation, psst 01, psst smoke.'
    PowerShellVersion = '7.0'
    # No RequiredModules: Pester >= 5.7.0 is bootstrapped by psst.psm1 via tools\Install-PsstPrereqs.ps1,
    # because a RequiredModules entry fails the import on cold hosts before that code can run.
    FunctionsToExport = @('psst')
    CmdletsToExport = @()
    VariablesToExport = @()
    AliasesToExport = @()
    PrivateData = @{
        PSData = @{
            Tags = @('Testing', 'Pester', 'DevOps', 'CI/CD', 'Test-Runner', 'Automation', 'psst', 'Telemetry')
            LicenseUri = 'https://opensource.org/licenses/MIT'
            ProjectUri = 'https://github.com/wwwizards/psst'
            IconUri = ''
            ReleaseNotes = @'
## v0.6.3 (2026-12-04)
- Cold start: tools\Install-PsstPrereqs.ps1 installs Pester >= 5.7.0 (PSGallery only); Install-psst.ps1 and tools\Test-Psst.ps1 call it (#14)
- Direct Import-Module psst also works on a cold host: RequiredModules removed, the module runs the same script when Pester is missing and loads Pester >= 5.7.0 explicitly (PSST_NO_AUTOINSTALL=1 opts out)
- .HANDOFF\ (STATE, FEATURE, DESIGN, PROTOCOL, SESSIONS) and AGENTS.md cold-start section

## v0.6.2 (2026-12-04)
- PSST_COMPAT=0.5 reproduces the v0.5.0 output contract (summary, exit rule, Total, wording, network context, telemetry labels) for consumers that can't change yet

## v0.6.1 (2026-12-04)
- A folder argument becomes -RootPath (psst D:\repo smoke sanity)
- A run where no test executes fails with "NO TESTS RAN" (exit 1); Total excludes tag-filtered NotRun tests
- Clearer selection wording (files queued vs tests run); summary shows Root; ISO 8601 "now"

## v0.6.0 (2026-12-04)
- **-Record / -RecordPath / -Note**: prepend the run summary to TESTING.md, newest first (#1)
- **Exit code**: sets $LASTEXITCODE; block/container failures now fail the run (#8)
- **Telemetry**: no hard-coded tenant/project; network context is opt-in (-NetworkContext / PSST_NETCTX) (#3)
- **PSST_MODE** honored (legacy PSST still works); ProjectUri fixed (#4)
- **Install-psst.ps1**: version from manifest, side-by-side install, re-import on update (#5)
- Self-tests, TESTING.md and AGENTS.md (#2)

## v0.5.0 (2025-11-14)
- **Network context telemetry**: Captures public IP, VPN detection, NAT status via Get-NetworkContext
- **Enhanced summary**: Displays operator IP, VPN, NAT in test summary footer
- **Formal Pester dependency**: Requires Pester >= 5.7.0 (auto-installs if missing)
- **Invocation tracking**: Captures full command line for audit/telemetry
- **Timestamp metadata**: ISO8601 timestamps for all test runs
- Improved fallback: direct IP fetch if Get-NetworkContext unavailable

## v0.4.0 (2025-11-04)
- **BREAKING**: Rebranded from PesterTester to psst (PowerShell Script Tester)
- **BREAKING**: Function renamed from Invoke-SmartTest to psst
- **BREAKING**: Removed 'test' alias export (use 'psst' directly)
- Auto-installs Pester dependency if missing
- Configured for global user module path installation
- Cleaned summary output (table format with borders)
- Improved path resolution with Resolve-Path
- Ready for cross-project use

## Previous Versions (as PesterTester)
- v1.1.0: Simplified summary, added test alias
- v1.0.1: Added custom summary output
- v1.0.0: Initial release with fuzzy matching
'@
        }
    }
}
