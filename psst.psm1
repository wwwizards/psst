#------------------------------------------------------------------------------
# MODULE: psst (PowerShell Script Tester)
#------------------------------------------------------------------------------
#  PURPOSE: Smart Pester test runner with fuzzy pattern matching
# ABSTRACT: Discovers *.Tests.ps1 files and provides fuzzy matching for easy
#           test execution. On import, installs Pester >= 5.7.0 if missing (via
#           tools\Install-PsstPrereqs.ps1) and loads it, so a cold host works.
#           Optionally prepends each run summary to TESTING.md (-Record).
# REQUIRES: Pester >= 5.7.0 (auto-installs if missing; PSST_NO_AUTOINSTALL=1 disables)
#  CREATED: 2025-11-04 BY: Joe Negron <Joe@LogicWizards.NYC>
#  UPDATED: 2026-12-04 v0.6.3 direct Import-Module bootstraps Pester on cold hosts (#14)
# COMPANY: Logic Wizards <LogicWizards.NYC>
#  VERSION: 0.6.3
#  LICENSE: MIT 
#  USAGE: 
#     Import-Module psst
#     psst foundation                        # Run foundation tests
#     psst 01 03 smoke                       # Run multiple test groups
#     psst D:\repo smoke sanity              # A folder argument becomes -RootPath
#     psst -Output Minimal                   # Run all with minimal output
#     psst -Record -Note 'what changed'      # Full regression + TESTING.md entry
#------------------------------------------------------------------------------

# Pester >= 5.7.0 bootstrap. psst.psd1 deliberately has no RequiredModules entry: on a cold host
# (Windows ships Pester 3.4.0) that entry fails Import-Module before this code can run, which
# breaks pipelines that clone and import directly. Installing is delegated to the one explicit
# script (tools\Install-PsstPrereqs.ps1, shipped with the module); PSST_NO_AUTOINSTALL=1 disables it.
$script:MinPester = [version]'5.7.0'
$script:PrereqScript = Join-Path $PSScriptRoot 'tools\Install-PsstPrereqs.ps1'
if (-not (Get-Module Pester -ListAvailable | Where-Object { $_.Version -ge $script:MinPester })) {
    $noAuto = $env:PSST_NO_AUTOINSTALL -and $env:PSST_NO_AUTOINSTALL.ToUpper() -in @('ON', '1', 'TRUE', 'YES')
    $hint = "psst needs Pester >= $($script:MinPester). Run: pwsh -NoProfile -File `"$($script:PrereqScript)`""
    if ($noAuto) { throw "$hint  (auto-install disabled by PSST_NO_AUTOINSTALL)" }
    if (-not (Test-Path -LiteralPath $script:PrereqScript)) { throw "$hint  (script not found; reinstall psst)" }
    & $script:PrereqScript -MinimumVersion $script:MinPester
    if ($LASTEXITCODE -ne 0) { throw "$hint  (bootstrap exit code $LASTEXITCODE)" }
}
# Make sure the session uses Pester 5.7+, not an older copy that is already loaded or found first
Get-Module Pester | Where-Object { $_.Version -lt $script:MinPester } | Remove-Module -Force
Import-Module Pester -MinimumVersion $script:MinPester -Global -ErrorAction Stop

$script:PsstVersion = try {
    (Import-PowerShellDataFile (Join-Path $PSScriptRoot 'psst.psd1')).ModuleVersion
} catch { '0.0.0' }

$script:RecordMarker = '<!-- psst:runs -->'

#region private helpers

function Get-PsstMode {
    # PSST_MODE is the documented name; PSST is the legacy (v0.5.0) name.
    $value = if ($env:PSST_MODE) { $env:PSST_MODE } else { $env:PSST }
    if ($value -and $value.ToUpper() -eq 'OFF') { 'OFF' } else { 'ON' }
}

function Test-PsstEnvOn {
    param([string]$Name)
    $value = [Environment]::GetEnvironmentVariable($Name)
    [bool]($value -and $value.ToUpper() -in @('ON', '1', 'TRUE', 'YES'))
}

function Test-PsstCompat {
    # PSST_COMPAT=0.5 reproduces the v0.5.0 output contract for consumers (Phoenix)
    # that parse the console or telemetry and can't change their code yet.
    [bool]($env:PSST_COMPAT -and $env:PSST_COMPAT.Trim() -like '0.5*')
}

function Get-PsstFailedTests {
    param($Result)
    $lines = @()
    $failed = @()
    try { if ($null -ne $Result.Failed) { $failed = @($Result.Failed) } } catch {}
    if (-not $failed -and $null -ne $Result.Tests) {
        try { $failed = @($Result.Tests | Where-Object { $_.Result -eq 'Failed' }) } catch {}
    }
    foreach ($t in $failed) {
        $file = $null
        try { if ($t.ScriptBlock.File) { $file = Split-Path $t.ScriptBlock.File -Leaf } } catch {}
        $name = if ($t.ExpandedPath) { $t.ExpandedPath } elseif ($t.Path) { ($t.Path -join ' > ') } else { $t.Name }
        $lines += if ($file) { "[$file] $name" } else { "$name" }
    }
    # Blocks/containers that fail (e.g. BeforeAll throws, file won't parse) have no failed tests
    foreach ($b in @($Result.FailedBlocks)) {
        if (-not $b) { continue }
        $file = $null
        try { if ($b.ScriptBlock.File) { $file = Split-Path $b.ScriptBlock.File -Leaf } } catch {}
        $lines += "[$file] (block) $($b.ExpandedPath)"
    }
    foreach ($c in @($Result.FailedContainers)) {
        if (-not $c) { continue }
        $item = try { Split-Path ([string]$c.Item) -Leaf } catch { [string]$c.Item }
        $lines += "[$item] (container failed to run)"
    }
    , $lines
}

function Format-PsstCommand {
    # Rebuilt from bound parameters so the record is the same whether psst was
    # typed, splatted from a script, or wrapped in exit (...)
    param([string[]]$Patterns, [hashtable]$Bound)
    $tokens = @('psst')
    if ($Patterns -and -not ($Patterns.Count -eq 1 -and $Patterns[0] -eq 'ALL')) { $tokens += $Patterns }
    foreach ($key in @($Bound.Keys | Sort-Object)) {
        if ($key -in @('Patterns', 'RootPath', 'Note')) { continue }
        $value = $Bound[$key]
        if ($value -is [System.Management.Automation.SwitchParameter]) {
            if ($value.IsPresent) { $tokens += "-$key" }
        } else {
            $tokens += "-$key '$value'"
        }
    }
    $tokens -join ' '
}

function Resolve-PsstArguments {
    # `psst D:\repo smoke` -> RootPath D:\repo, Patterns smoke. Only path-like tokens
    # (rooted, or containing a separator / leading dot) count, so `psst tests` stays a name pattern.
    param([string[]]$Patterns, [string]$RootPath, [bool]$RootPathBound)
    $keep = @()
    $root = $RootPath
    $taken = $RootPathBound
    foreach ($p in $Patterns) {
        $pathLike = $p -and ([IO.Path]::IsPathRooted($p) -or $p -match '[\\/]' -or $p -match '^\.\.?$')
        if ($pathLike -and (Test-Path -LiteralPath $p -PathType Container)) {
            if ($taken) {
                Write-Warning "[psst] Ignoring extra path '$p'; root is already '$root'"
            } else {
                $root = $p
                $taken = $true
            }
            continue
        }
        $keep += $p
    }
    if ($keep.Count -eq 0) { $keep = @('ALL') }
    [pscustomobject]@{ Patterns = $keep; RootPath = $root }
}

function New-PsstSummary {
    param(
        $Result,
        [string]$Command,
        [string]$Mode,
        [string]$RootPath,
        [switch]$Compat
    )
    $passed  = [int]$Result.PassedCount
    $failed  = [int]$Result.FailedCount
    $skipped = [int]$Result.SkippedCount
    $notRun  = try { [int]$Result.NotRunCount } catch { 0 }
    # Pester's TotalCount includes tests filtered out by tag (NotRun); count only what executed
    $total   = if ($Compat) { [int]$Result.TotalCount } else { [math]::Max(0, [int]$Result.TotalCount - $notRun) }
    $failedBlocks = try { [int]$Result.FailedBlocksCount + [int]$Result.FailedContainersCount } catch { 0 }
    $successRate = if ($total -gt 0) { [math]::Round(($passed / $total) * 100, 1) } else { 0 }
    $noTestsRan = -not $Compat -and ($passed + $failed) -eq 0 -and $failedBlocks -eq 0
    $isFailure = if ($Compat) { $failed -gt 0 }
                 else { $noTestsRan -or ($failed -gt 0) -or ($failedBlocks -gt 0) -or ($Result.Result -eq 'Failed') }
    $pester = Get-Module Pester | Sort-Object Version -Descending | Select-Object -First 1

    [pscustomobject]@{
        Timestamp     = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz')
        PsstVersion   = $script:PsstVersion
        PesterVersion = if ($pester) { $pester.Version.ToString() } else { '' }
        PwshVersion   = $PSVersionTable.PSVersion.ToString()
        Mode          = $Mode
        Compat        = [bool]$Compat
        Command       = $Command
        Root          = Split-Path $RootPath -Leaf
        RootPath      = $RootPath
        NoTestsRan    = $noTestsRan
        Total         = $total
        Passed        = $passed
        Failed        = $failed
        Skipped       = $skipped
        NotRun        = $notRun
        FailedBlocks  = $failedBlocks
        Duration      = $Result.Duration
        SuccessRate   = $successRate
        FailedTests   = if ($Compat) { Get-PsstFailedTestsV05 -Result $Result } else { Get-PsstFailedTests -Result $Result }
        ExitCode      = if ($isFailure) { 1 } else { 0 }
    }
}

function Get-PsstFailedTestsV05 {
    # Verbatim port of the v0.5.0 failed-test lookup and line format ("[file] | Describe | Context | Name")
    # so PSST_COMPAT=0.5 consumers see exactly what v0.5.0 printed.
    param($Result)
    $failedTests = @()
    try {
        if ($null -ne $Result.TestResult) {
            $failedTests = $Result.TestResult | Where-Object { $_.Result -eq 'Failed' -or $_.Outcome -eq 'Failed' }
        }
    } catch {}
    if (-not $failedTests -and $null -ne $Result.Tests) {
        try { $failedTests = $Result.Tests | Where-Object { $_.Result -eq 'Failed' -or $_.Outcome -eq 'Failed' } } catch {}
    }
    $lines = @()
    foreach ($ft in @($failedTests)) {
        $path = $null; $desc = $null; $ctx = $null; $name = $null
        try { $path = if ($ft.Path) { Split-Path $ft.Path -Leaf } } catch {}
        try { $desc = $ft.Describe } catch {}
        try { $ctx  = $ft.Context } catch {}
        try { $name = if ($ft.Name) { $ft.Name } elseif ($ft.Test) { $ft.Test } else { $null } } catch {}
        $parts = @()
        if ($path) { $parts += "[$path]" }
        if ($desc) { $parts += $desc }
        if ($ctx)  { $parts += $ctx }
        if ($name) { $parts += $name }
        $lines += ($parts -join ' | ')
    }
    , $lines
}

function Write-PsstSummaryV05 {
    # Exact v0.5.0 console shape (PSST_COMPAT=0.5)
    param($Summary, $Context)
    $line = "="*80
    if ($Summary.Mode -eq 'OFF') {
        Write-Host "`n$line" -ForegroundColor Cyan
        Write-Host "PESTER SUMMARY (psst mode: OFF)" -ForegroundColor Yellow
        Write-Host $line -ForegroundColor Cyan
        Write-Host "Total Tests:   $($Summary.Total)" -ForegroundColor White
        Write-Host "Passed:        $($Summary.Passed)" -ForegroundColor Green
        Write-Host "Failed:        $($Summary.Failed)" -ForegroundColor $(if ($Summary.Failed -gt 0) { 'Red' } else { 'Gray' })
        Write-Host "Skipped:       $($Summary.Skipped)" -ForegroundColor Yellow
        Write-Host "Duration:      $($Summary.Duration)" -ForegroundColor White
        Write-Host $line -ForegroundColor Cyan
        return
    }
    $rate = $Summary.SuccessRate
    $color = if ($rate -eq 100) { 'Green' } elseif ($rate -ge 80) { 'Yellow' } elseif ($rate -ge 50) { 'DarkYellow' } else { 'Red' }
    Write-Host ""
    Write-Host $line -ForegroundColor Cyan
    Write-Host ("TEST SUMMARY: {0}%" -f $rate) -ForegroundColor $color
    Write-Host $line -ForegroundColor Cyan
    Write-Host ("Command:       {0}" -f $Summary.Command) -ForegroundColor Gray
    Write-Host ("Total Tests:   {0}" -f $Summary.Total) -ForegroundColor White
    Write-Host ("Passed:        {0}" -f $Summary.Passed) -ForegroundColor Green
    Write-Host ("Failed:        {0}" -f $Summary.Failed) -ForegroundColor $(if ($Summary.Failed -gt 0) { 'Red' } else { 'Gray' })
    Write-Host ("Skipped:       {0}" -f $Summary.Skipped) -ForegroundColor Yellow
    Write-Host ("Duration:      {0}" -f $Summary.Duration) -ForegroundColor White
    if ($Summary.Failed -gt 0) {
        # v0.5.0 printed the heading whenever FailedCount > 0, even if the lookup found nothing
        Write-Host ""; Write-Host "Failed tests:" -ForegroundColor Red
        $Summary.FailedTests | Select-Object -First 15 | ForEach-Object { Write-Host " - $_" -ForegroundColor DarkRed }
        $remaining = $Summary.FailedTests.Count - 15
        if ($remaining -gt 0) { Write-Host ("   ... (+{0} more)" -f $remaining) -ForegroundColor DarkRed }
    }
    Write-Host $line -ForegroundColor Cyan
    Write-Host "  - cmd: $($Summary.Command)" -ForegroundColor Gray
    Write-Host "  - now: $((Get-Date).ToString('dd/MM/yyyy HH:mm:ss'))" -ForegroundColor Gray
    if ($Context -and $Context.hostIP) {
        Write-Host "  - ip:  $($Context.hostIP)" -ForegroundColor DarkCyan
        if ($Context.vpnDetected) { Write-Host "  - vpn: detected" -ForegroundColor Magenta }
        if ($Context.natDetected) { Write-Host "  - nat: yes" -ForegroundColor DarkYellow }
    }
}

function Write-PsstSummary {
    param($Summary, $Context)
    if ($Summary.Compat) { return Write-PsstSummaryV05 -Summary $Summary -Context $Context }
    $rate = $Summary.SuccessRate
    $color = if ($Summary.ExitCode -ne 0 -and $rate -eq 100) { 'Red' }
             elseif ($rate -eq 100) { 'Green' }
             elseif ($rate -ge 80) { 'Yellow' }
             elseif ($rate -ge 50) { 'DarkYellow' }
             else { 'Red' }
    $title = if ($Summary.NoTestsRan) { 'NO TESTS RAN' }
             elseif ($Summary.Mode -eq 'OFF') { 'PESTER SUMMARY (psst mode: OFF)' }
             else { "TEST SUMMARY: {0}%" -f $rate }
    if ($Summary.NoTestsRan) { $color = 'Red' }

    Write-Host ""
    Write-Host ("="*80) -ForegroundColor Cyan
    Write-Host $title -ForegroundColor $color
    Write-Host ("="*80) -ForegroundColor Cyan
    Write-Host ("Command:       {0}" -f $Summary.Command) -ForegroundColor Gray
    if ($Summary.RootPath) { Write-Host ("Root:          {0}" -f $Summary.RootPath) -ForegroundColor Gray }
    Write-Host ("Total Tests:   {0}" -f $Summary.Total) -ForegroundColor White
    Write-Host ("Passed:        {0}" -f $Summary.Passed) -ForegroundColor Green
    Write-Host ("Failed:        {0}" -f $Summary.Failed) -ForegroundColor $(if ($Summary.Failed -gt 0) { 'Red' } else { 'Gray' })
    Write-Host ("Skipped:       {0}" -f $Summary.Skipped) -ForegroundColor Yellow
    if ($Summary.NotRun -gt 0) {
        Write-Host ("Not run:       {0}  (filtered out by tag)" -f $Summary.NotRun) -ForegroundColor DarkGray
    }
    if ($Summary.FailedBlocks -gt 0) {
        Write-Host ("Failed blocks: {0}" -f $Summary.FailedBlocks) -ForegroundColor Red
    }
    Write-Host ("Duration:      {0}" -f $Summary.Duration) -ForegroundColor White

    if ($Summary.FailedTests.Count -gt 0) {
        Write-Host ""; Write-Host "Failed tests:" -ForegroundColor Red
        $maxList = 15
        $Summary.FailedTests | Select-Object -First $maxList | ForEach-Object {
            Write-Host " - $_" -ForegroundColor DarkRed
        }
        $remaining = $Summary.FailedTests.Count - $maxList
        if ($remaining -gt 0) {
            Write-Host ("   ... (+{0} more)" -f $remaining) -ForegroundColor DarkRed
        }
    }
    Write-Host ("="*80) -ForegroundColor Cyan
    Write-Host "  - cmd: $($Summary.Command)" -ForegroundColor Gray
    if ($Summary.NoTestsRan) {
        Write-Host "  - no tests ran: check the patterns/tags (psst unit|smoke|sanity|integration) and -RootPath" -ForegroundColor Red
    }
    Write-Host "  - now: $($Summary.Timestamp)" -ForegroundColor Gray
    if ($Context -and $Context.hostIP) {
        Write-Host "  - ip:  $($Context.hostIP)" -ForegroundColor DarkCyan
        if ($Context.vpnDetected) { Write-Host "  - vpn: detected" -ForegroundColor Magenta }
        if ($Context.natDetected) { Write-Host "  - nat: yes" -ForegroundColor DarkYellow }
    }
}

function ConvertTo-PsstRecord {
    param($Summary, [string]$Note)
    $seconds = try { '{0:N2}s' -f $Summary.Duration.TotalSeconds } catch { [string]$Summary.Duration }
    $status = if ($Summary.NoTestsRan) { 'FAIL · no tests ran' } elseif ($Summary.ExitCode -eq 0) { 'PASS' } else { 'FAIL' }
    $lines = @(
        "## $($Summary.Timestamp) · $status · $($Summary.SuccessRate)% ($($Summary.Passed)/$($Summary.Total))"
        "- cmd: ``$($Summary.Command)`` · root: ``$($Summary.Root)`` · mode: $($Summary.Mode)"
        "- psst $($Summary.PsstVersion) · Pester $($Summary.PesterVersion) · pwsh $($Summary.PwshVersion)"
    )
    if ($Note) { $lines += "- note: $Note" }
    $lines += "  > Tests Passed: $($Summary.Passed), Failed: $($Summary.Failed), Skipped: $($Summary.Skipped), NotRun: $($Summary.NotRun)"
    if ($Summary.FailedBlocks -gt 0) { $lines += "  > Failed blocks/containers: $($Summary.FailedBlocks)" }
    $lines += "  > Duration: $seconds"
    $lines += "  > TEST SUMMARY: $($Summary.SuccessRate)%"
    if ($Summary.FailedTests.Count -gt 0) {
        $lines += "- failed:"
        $lines += $Summary.FailedTests | ForEach-Object { "  - $_" }
    }
    ($lines -join "`n") + "`n"
}

function Add-PsstRecord {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Entry
    )
    $marker = $script:RecordMarker
    $utf8NoBom = New-Object System.Text.UTF8Encoding $false

    if (Test-Path -LiteralPath $Path) {
        $text = [IO.File]::ReadAllText($Path)
    } else {
        $dir = Split-Path $Path -Parent
        if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $text = @(
            '# TESTING'
            ''
            'Test-run log recorded by [psst](https://github.com/wwwizards/psst) `-Record`. Newest run first.'
            ''
            'Full regression: `psst -Record -Note ''<what changed / expected result>''`'
            ''
            $marker
            ''
        ) -join "`n"
    }
    $nl = if ($text -match "`r`n") { "`r`n" } else { "`n" }
    $Entry = ($Entry -replace "`r?`n", $nl)

    $idx = $text.IndexOf($marker)
    if ($idx -lt 0) {
        # Existing file without a marker: keep its H1 title on top, start the log right below it
        $h1 = [regex]::Match($text, '^# [^\r\n]*', 'Multiline')
        $at = if ($h1.Success) { $h1.Index + $h1.Length } else { 0 }
        $insert = if ($at -gt 0) { "$nl$nl$marker$nl" } else { "$marker$nl" }
        $text = $text.Insert($at, $insert)
        $idx = $text.IndexOf($marker)
    }
    $after = $idx + $marker.Length
    $text = $text.Insert($after, "$nl$nl$($Entry.TrimEnd())$nl")
    $text = [regex]::Replace($text, "($([regex]::Escape($nl))){3,}", "$nl$nl")
    [IO.File]::WriteAllText($Path, $text, $utf8NoBom)
}

function Get-PsstNetworkContext {
    $ctx = @{ hostIP = $null; vpnDetected = $false; natDetected = $false }
    try {
        if (Get-Command Get-NetworkContext -ErrorAction SilentlyContinue) {
            $netCtx = Get-NetworkContext -ErrorAction SilentlyContinue
            if ($netCtx) {
                $ctx.hostIP = $netCtx.PublicIp
                $ctx.vpnDetected = $netCtx.IsVpnDetected
                $ctx.natDetected = $netCtx.IsLikelyNATed
            }
        } else {
            $ip = (Invoke-RestMethod -Uri 'https://icanhazip.com' -TimeoutSec 2 -ErrorAction SilentlyContinue).Trim()
            if ($ip -match '^\d{1,3}(\.\d{1,3}){3}$') { $ctx.hostIP = $ip }
        }
    } catch {
        # Network context is optional
    }
    $ctx
}

function Complete-PsstRun {
    param(
        $Result,
        [string]$Command,
        [string]$Mode,
        [string]$RootPath,
        [string[]]$Phases,
        [switch]$Quiet,
        [switch]$PassThru,
        [switch]$NetworkContext,
        [switch]$Record,
        [string]$RecordPath,
        [string]$Note,
        [switch]$Compat
    )
    $summary = New-PsstSummary -Result $Result -Command $Command -Mode $Mode -RootPath $RootPath -Compat:$Compat

    $context = $null
    if ($Mode -eq 'ON' -and ($NetworkContext -or $Compat)) { $context = Get-PsstNetworkContext }

    if (-not $Quiet) { Write-PsstSummary -Summary $summary -Context $context }

    if ($Record) {
        $target = if ([IO.Path]::IsPathRooted($RecordPath)) { $RecordPath } else { Join-Path $RootPath $RecordPath }
        try {
            Add-PsstRecord -Path $target -Entry (ConvertTo-PsstRecord -Summary $summary -Note $Note)
            Write-Host "  - recorded: $target" -ForegroundColor DarkGreen
        } catch {
            Write-Warning "[psst] Could not record to ${target}: $_"
        }
    }

    if ($Mode -eq 'ON') {
        try {
            if (Get-Command Write-TelemetryEvent -ErrorAction SilentlyContinue) {
                $metadata = @{
                    script      = $Command
                    total       = $summary.Total
                    passed      = $summary.Passed
                    failed      = $summary.Failed
                    skipped     = $summary.Skipped
                    duration    = $Result.Duration.TotalSeconds
                    hostIP      = if ($context) { $context.hostIP } else { $null }
                    vpnDetected = if ($context) { $context.vpnDetected } else { $false }
                    natDetected = if ($context) { $context.natDetected } else { $false }
                }
                $tenant  = if ($env:PSST_TENANT) { $env:PSST_TENANT } elseif ($Compat) { 'Phoenix-CPAs' } else { 'local' }
                $project = if ($env:PSST_PROJECT) { $env:PSST_PROJECT } elseif ($Compat) { 'VDI-Manager' } else { $summary.Root }
                $phase   = if ($Compat) { 'smoke' }
                           elseif ($Phases -and $Phases.Count -gt 0) { ($Phases -join ',').ToLower() } else { 'all' }
                $outcome = if ($summary.ExitCode -eq 0) { 'Success' } else { 'Failed' }
                Write-TelemetryEvent -EventType 'Test' -Tenant $tenant -Project $project -Source 'Test' -Phase $phase `
                    -Result $outcome -Message "psst test run: $($summary.Passed)/$($summary.Total) passed" -Metadata $metadata
                if ($Compat) { Write-Host "[TELEMETRY DEBUG] Write-TelemetryEvent completed" -ForegroundColor Magenta }
                Write-Verbose "[psst] telemetry event written (tenant=$tenant project=$project phase=$phase)"
            } else {
                if ($Compat) { Write-Host "[TELEMETRY DEBUG] Write-TelemetryEvent command not found" -ForegroundColor Yellow }
                Write-Verbose "[psst] Write-TelemetryEvent not available; telemetry skipped"
            }
        } catch {
            if ($Compat) { Write-Host "[TELEMETRY ERROR] $_" -ForegroundColor Red }
            Write-Verbose "[psst] telemetry error: $_"
        }
    }

    $global:LASTEXITCODE = $summary.ExitCode
    if ($PassThru) { return $Result }
    return $summary.ExitCode
}

#endregion

function psst {
    <#
    .SYNOPSIS
    PowerShell Script Tester - Smart test runner with fuzzy pattern matching and category support.

    .DESCRIPTION
    Discovers all *.Tests.ps1 files in a directory tree and runs tests matching
    fuzzy patterns OR Pester tags. Supports category-based test execution for
    organizing tests by type (smoke, integration, unit, sanity, etc.).

    Returns 0 (pass) or 1 (fail) and sets $LASTEXITCODE to the same value.
    A run fails when any test, block (e.g. BeforeAll) or test file fails.
    For CI/hooks:  pwsh -NoProfile -Command "Import-Module psst; exit (psst -Quiet)"

    .PARAMETER RootPath
    Root directory to search for test files. Defaults to current directory.

    .PARAMETER Patterns
    Array of fuzzy match patterns OR category names. Defaults to 'ALL' (runs all tests).
    
    Patterns can match:
    - Folder names (e.g., '01', 'hostpool')
    - Test file names (e.g., 'foundation', 'smoke')
    - Categories mapped to tags: 'smoke', 'integration', 'unit', 'sanity', 'cost', 'azure'
    
    When a category is specified, psst filters by Pester tags. If no files match by name,
    psst queues all discovered files and lets the tag filter pick the tests.

    A path-like argument that is an existing folder (rooted, or containing \ or /)
    becomes -RootPath:  psst D:\repo smoke sanity  ==  psst smoke sanity -RootPath D:\repo
    If no test executes (e.g. nothing carries the requested tag), the run fails: NO TESTS RAN.

    .PARAMETER Output
    Pester output verbosity: None, Minimal, Normal, Detailed, Diagnostic

    .PARAMETER PassThru
    Return Pester result object instead of just exit code

    .PARAMETER ExcludePattern
    Glob pattern for paths to exclude (e.g., '*\archive\*')

    .PARAMETER Quiet
    Suppress custom summary output (only show Pester's built-in summary)

    .PARAMETER Record
    Prepend this run's summary to TESTING.md (see -RecordPath), newest entry first,
    directly below the '<!-- psst:runs -->' marker. Creates the file if missing.

    .PARAMETER RecordPath
    File to record into. Relative paths resolve against -RootPath. Default: TESTING.md

    .PARAMETER Note
    Free text added to the recorded entry (what changed / expected result).

    .PARAMETER NetworkContext
    Opt in to network context (public IP, VPN, NAT) in the summary footer and telemetry.
    Also enabled by $env:PSST_NETCTX='ON'. Off by default: psst makes no outbound calls.

    .EXAMPLE
    psst foundation
    # Run foundation tests by filename match
    
    .EXAMPLE
    psst smoke
    # Run all tests tagged 'Smoke' (or with 'smoke' in filename)
    
    .EXAMPLE
    psst integration
    # Run all tests tagged 'Integration' (cloud-dependent tests)

    .EXAMPLE
    psst 01 03 -Output Detailed
    # Run tests in phases 01 and 03 with detailed output

    .EXAMPLE
    $result = psst ALL -PassThru
    # Get full Pester result object for programmatic analysis

    .EXAMPLE
    psst -Record -Note 'v1.2 fixed the cache key; expect all green'
    # Full regression, then prepend the summary to TESTING.md (pre-commit gate)
    
    .NOTES
    Category → Tag Mapping (Generic):
    - smoke       → Smoke       (fast precommit checks)
    - integration → Integration (cloud-dependent tests)
    - unit        → Unit        (isolated unit tests)
    - sanity      → Sanity      (basic health checks)
    - cost        → Cost        (budget/SKU validation)
    - azure       → Azure       (cloud/vendor-specific)
    - other       → catch-all for tests outside standard QA tags (uses ExcludeTag)
    
    Extensibility Pattern:
    Users can define custom categories via:
    1. Filename patterns: psst phase07, psst 03, psst hostpool
    2. Pester tags in Describe blocks: Describe "My Tests" -Tag 'Phase07','CustomTag' { ... }
    3. Hybrid: psst smoke matches files with 'smoke' in name OR tests tagged 'Smoke'
    
    Environment:
    - PSST_MODE=OFF   pure Pester passthrough (legacy name: PSST)
    - PSST_NETCTX=ON  network context (same as -NetworkContext)
    - PSST_TENANT / PSST_PROJECT  telemetry labels (defaults: 'local' / RootPath leaf)
    - PSST_COMPAT=0.5 v0.5.0 output contract for legacy consumers: summary shape, exit rule
                      (failed tests only), Total incl. NotRun, always-on network context,
                      telemetry Phoenix-CPAs / VDI-Manager / smoke, no folder-argument root
    
    This keeps psst generic while allowing project-specific organization.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position=0, ValueFromRemainingArguments=$true)]
        [string[]]$Patterns = @('ALL'),
        
        [string]$RootPath = '.',
        
        [ValidateSet('None','Minimal','Normal','Detailed','Diagnostic')]
        [string]$Output = 'Detailed',
        
        [switch]$PassThru,
        
        [string]$ExcludePattern = '*\archive\*',
        
        [switch]$Quiet,

        [switch]$Record,

        [string]$RecordPath = 'TESTING.md',

        [string]$Note,

        [switch]$NetworkContext
    )

    $ErrorActionPreference = 'Stop'
    try {
        Set-ExecutionPolicy Bypass -Scope Process -Force | Out-Null
        Write-Host "[psst] Set-ExecutionPolicy Bypass -Scope Process (local dev)" -ForegroundColor DarkGray
    } catch {
        Write-Warning "[psst] Could not set execution policy: $_"
    }
    $compat = Test-PsstCompat
    if ($compat) {
        $RootPath = (Resolve-Path $RootPath).Path
    } else {
        $resolved = Resolve-PsstArguments -Patterns $Patterns -RootPath $RootPath -RootPathBound $PSBoundParameters.ContainsKey('RootPath')
        $Patterns = $resolved.Patterns
        $RootPath = (Resolve-Path $resolved.RootPath).Path
        if ($RootPath.Length -gt 3) { $RootPath = $RootPath.TrimEnd('\', '/') }
    }
    $useNetworkContext = $NetworkContext -or (Test-PsstEnvOn 'PSST_NETCTX')

    $invokedCommand = if ($compat -and $MyInvocation.Line) { $MyInvocation.Line.Trim() }
                      else { Format-PsstCommand -Patterns $Patterns -Bound $PSBoundParameters }
    $completeArgs = @{
        Command        = $invokedCommand
        RootPath       = $RootPath
        Quiet          = $Quiet
        PassThru       = $PassThru
        NetworkContext = $useNetworkContext
        Record         = $Record
        RecordPath     = $RecordPath
        Note           = $Note
        Compat         = $compat
    }

    $psstMode = Get-PsstMode
    
    if ($psstMode -eq 'OFF') {
        Write-Host "⚙️  TESTER = psst: " -NoNewline -ForegroundColor Yellow
        Write-Host "OFF" -ForegroundColor Red
        Write-Host "Falling through to default Pester functionality...`n" -ForegroundColor Gray
    } else {
        Write-Host "⚙️  TESTER = psst: " -NoNewline -ForegroundColor Cyan
        Write-Host "ON" -ForegroundColor Green
        Write-Host "Invoking Extended Test Intelligence...`n" -ForegroundColor Gray
    }

    # Discover all test files
    Write-Verbose "Scanning for test files in $RootPath..."
    $allTests = @(Get-ChildItem -Path $RootPath -Recurse -Filter "*.Tests.ps1" -File |
        Where-Object { $_.FullName -notlike $ExcludePattern } |
        Select-Object FullName, Name, @{N='Folder';E={Split-Path (Split-Path $_.FullName -Parent) -Leaf}})

    if ($allTests.Count -eq 0) {
        Write-Warning "No test files found matching pattern '*.Tests.ps1' in $RootPath"
        $global:LASTEXITCODE = 1
        return 1
    }

    Write-Verbose "Found $($allTests.Count) test files total"

    # If psst mode is OFF, skip all intelligence and just run Pester on all discovered tests
    if ($psstMode -eq 'OFF') {
        Write-Host "🧪 Running ALL discovered tests with default Pester behavior..." -ForegroundColor Yellow
        Write-Host "   (No fuzzy matching, no tag filtering, no telemetry)`n" -ForegroundColor DarkGray
        
        $pesterConfig = @{
            Run = @{
                Path = $allTests.FullName
                PassThru = $true
            }
            Output = @{
                Verbosity = $Output
            }
        }
        
        try {
            $result = Invoke-Pester -Configuration $pesterConfig
            return Complete-PsstRun -Result $result -Mode 'OFF' @completeArgs
        } catch {
            Write-Error "Test execution failed: $_" -ErrorAction Continue
            $global:LASTEXITCODE = 1
            return 1
        }
    }

    # Normal psst mode (ON): fuzzy matching, tags, telemetry
    # Category mapping (patterns -> Pester tags)
    # Note: Users can define custom categories via:
    #   1. Filename patterns (e.g., 'foundation', '03-hostpool')
    #   2. Describe -Tag annotations in test files (e.g., -Tag 'Smoke','MyCustomTag')
    #   3. Hybrid: filename match + tag filtering
    $categoryTagMap = @{
        'smoke'       = @('Smoke')
        'integration' = @('Integration')
        'unit'        = @('Unit')
        'sanity'      = @('Sanity')
        'cost'        = @('Cost')
        'azure'       = @('Azure')
    }

    # Determine if "other" (catch-all) was requested. If so, we will exclude
    # all known standard QA tags and include tests that have no tags or only
    # project-specific tags.
    $isOtherRequested = $false
    foreach ($p in $Patterns) {
        if ($p -and $p.ToLower() -eq 'other') { $isOtherRequested = $true }
        if ($p -and $p.ToLower() -eq 'untagged') { $isOtherRequested = $true }
    }

    $requestedTags = @()
    foreach ($p in $Patterns) {
        $k = $p.ToLower()
        if ($categoryTagMap.ContainsKey($k)) {
            $requestedTags += $categoryTagMap[$k]
        }
    }
    $requestedTags = @($requestedTags | Select-Object -Unique)

    # Build known standard tags list for ExcludeTag when using 'other'
    $knownTags = @()
    foreach ($v in $categoryTagMap.Values) { $knownTags += $v }
    $knownTags = $knownTags | Select-Object -Unique

    # Filter tests based on patterns (folders / filenames). If only category patterns are provided
    # and no file matches by name, we let Pester tag filter do the selection.
    if ($Patterns.Count -eq 1 -and $Patterns[0] -eq 'ALL') {
        $selectedTests = $allTests
        Write-Host "🧪 Running ALL tests ($($selectedTests.Count) files)..." -ForegroundColor Cyan
    } else {
        $selectedTests = @($allTests | Where-Object {
            $test = $_
            $matched = $false
            foreach ($pattern in $Patterns) {
                if ($test.Folder -like "*$pattern*" -or $test.Name -like "*$pattern*") {
                    $matched = $true
                    break
                }
            }
            $matched
        })
        
        if ($selectedTests.Count -eq 0) {
            if ($requestedTags.Count -gt 0) {
                # Fall back to all tests; Pester will filter by tags
                $selectedTests = $allTests
                $msg = if ($compat) { "🧪 No files matched by name. Falling back to TAG filter only: $($requestedTags -join ', ')" }
                       else { "🧪 No file names matched; queuing all $($allTests.Count) file(s) and letting the tag filter pick tests: $($requestedTags -join ', ')" }
                Write-Host $msg -ForegroundColor Yellow
            } else {
                Write-Warning "No tests matched patterns: $($Patterns -join ', ')"
                Write-Host "`nAvailable test files:" -ForegroundColor Yellow
                $allTests | Sort-Object Folder, Name | ForEach-Object {
                    Write-Host "  [$($_.Folder)] $($_.Name)" -ForegroundColor Gray
                }
                $global:LASTEXITCODE = 1
                return 1
            }
        }
        
        $scopeMsg = if ($isOtherRequested) {
            " (other: excluding tags: $($knownTags -join ', '))"
        } elseif ($requestedTags.Count -gt 0) {
            " (tags: $($requestedTags -join ', '))"
        } else { '' }
        $msg = if ($compat) { "🧪 Running $($selectedTests.Count) test(s) matching patterns: $($Patterns -join ', ')$scopeMsg" }
               else { "🧪 Queued $($selectedTests.Count) file(s) for patterns: $($Patterns -join ', ')$scopeMsg" }
        Write-Host $msg -ForegroundColor Cyan
    }

    # Display selected tests
    Write-Host "`n$(if ($compat) { 'Selected tests:' } else { 'Selected files:' })" -ForegroundColor Green
    $selectedTests | Sort-Object Folder, Name | ForEach-Object {
        Write-Host "  ✓ [$($_.Folder)] $($_.Name)" -ForegroundColor DarkGray
    }
    Write-Host ""

    # Run tests using Pester
    $pesterConfig = @{
        Run = @{
            Path = $selectedTests.FullName
            PassThru = $true
        }
        Output = @{
            Verbosity = $Output
        }
    }

    if ($isOtherRequested) {
        if ($requestedTags.Count -gt 0) {
            Write-Warning "'other' was requested; ignoring additional tag filters ($($requestedTags -join ', ')) and using ExcludeTag."
        }
        $pesterConfig['Filter'] = @{ ExcludeTag = $knownTags }
    } elseif ($requestedTags.Count -gt 0) {
        $pesterConfig['Filter'] = @{ Tag = $requestedTags }
    }

    $phases = if ($isOtherRequested) { @('other') } else { $requestedTags }

    try {
        $result = Invoke-Pester -Configuration $pesterConfig
        return Complete-PsstRun -Result $result -Mode 'ON' -Phases $phases @completeArgs
    } catch {
        Write-Error "Test execution failed: $_" -ErrorAction Continue
        $global:LASTEXITCODE = 1
        return 1
    }
}

# Export module members
Export-ModuleMember -Function psst
