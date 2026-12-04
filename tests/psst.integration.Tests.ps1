#------------------------------------------------------------------------------
# TESTS: psst.integration.Tests.ps1
#------------------------------------------------------------------------------
#  PURPOSE: End-to-end tests: discovery, selection, exit code, -Record
# ABSTRACT: Runs psst in a child pwsh against throwaway fixture repos in
#           $TestDrive (nested Invoke-Pester in-process is not safe).
#  CREATED: 2026-12-04 BY: Joe Negron <Joe@LogicWizards.NYC>
#  VERSION: 0.6.0
#------------------------------------------------------------------------------

BeforeAll {
    $script:psd1 = Join-Path (Split-Path $PSScriptRoot -Parent) 'psst.psd1'
    $script:pwsh = (Get-Process -Id $PID).Path

    $script:Fixtures = @{
        'pass'   = "Describe 'pass' -Tag 'Unit' { It 'ok' { 1 | Should -Be 1 } }"
        'fail'   = "Describe 'fail' { It 'breaks' { 1 | Should -Be 2 } }"
        'broken' = "Describe 'broken' { BeforeAll { throw 'setup failed' }; It 'never runs' { 1 | Should -Be 1 } }"
    }

    function New-FixtureRepo {
        param([string]$Name, [hashtable]$Files)
        $root = Join-Path $TestDrive $Name
        foreach ($rel in $Files.Keys) {
            $path = Join-Path $root $rel
            New-Item (Split-Path $path) -ItemType Directory -Force | Out-Null
            Set-Content -Path $path -Value $script:Fixtures[$Files[$rel]] -Encoding utf8
        }
        $root
    }

    function Invoke-PsstChild {
        param([string]$Root, [string]$Arguments = '', [hashtable]$Environment = @{})
        $saved = @{}
        foreach ($k in $Environment.Keys) {
            $saved[$k] = [Environment]::GetEnvironmentVariable($k)
            [Environment]::SetEnvironmentVariable($k, $Environment[$k])
        }
        try {
            $cmd = "Import-Module '$($script:psd1)' -Force; exit (psst -RootPath '$Root' -Output None $Arguments)"
            $out = & $script:pwsh -NoProfile -NonInteractive -Command $cmd 2>&1 | Out-String
            [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = $out }
        } finally {
            foreach ($k in $saved.Keys) { [Environment]::SetEnvironmentVariable($k, $saved[$k]) }
        }
    }
}

Describe 'psst exit code' -Tag 'Integration' {
    It 'exits 0 when all tests pass' {
        $root = New-FixtureRepo 'green' @{ 'tests\a.Tests.ps1' = 'pass' }
        (Invoke-PsstChild $root).ExitCode | Should -Be 0
    }
    It 'exits 1 when a test fails' {
        $root = New-FixtureRepo 'red' @{ 'tests\a.Tests.ps1' = 'pass'; 'tests\b.Tests.ps1' = 'fail' }
        $r = Invoke-PsstChild $root
        $r.ExitCode | Should -Be 1
        $r.Output | Should -Match '\[b\.Tests\.ps1\] fail\.breaks'
    }
    It 'exits 1 when a block fails even though no test failed' {
        $root = New-FixtureRepo 'blockfail' @{ 'tests\a.Tests.ps1' = 'pass'; 'tests\c.Tests.ps1' = 'broken' }
        $r = Invoke-PsstChild $root
        $r.ExitCode | Should -Be 1
        $r.Output | Should -Match 'Failed blocks:'
    }
}

Describe 'psst discovery and selection' -Tag 'Integration' {
    It 'skips tests under archive folders' {
        $root = New-FixtureRepo 'archived' @{ 'tests\a.Tests.ps1' = 'pass'; 'archive\old.Tests.ps1' = 'fail' }
        (Invoke-PsstChild $root).ExitCode | Should -Be 0
    }
    It 'selects by category tag' {
        $root = New-FixtureRepo 'tagged' @{ 'tests\a.Tests.ps1' = 'pass'; 'tests\b.Tests.ps1' = 'fail' }
        $r = Invoke-PsstChild $root 'unit'
        $r.ExitCode | Should -Be 0
        $r.Output | Should -Match 'No file names matched; queuing all 2 file\(s\).*Unit'
    }
    It 'fails with NO TESTS RAN when no test carries the requested tag' {
        $root = New-FixtureRepo 'notag' @{ 'tests\a.Tests.ps1' = 'pass' }
        $r = Invoke-PsstChild $root 'smoke sanity'
        $r.ExitCode | Should -Be 1
        $r.Output | Should -Match 'NO TESTS RAN'
        $r.Output | Should -Match 'Not run:\s+1'
    }
    It 'treats a folder argument as the root' {
        $root = New-FixtureRepo 'patharg' @{ 'tests\a.Tests.ps1' = 'pass' }
        $cmd = "Set-Location '$TestDrive'; Import-Module '$($script:psd1)' -Force; exit (psst '$root' unit -Output None)"
        $out = & $script:pwsh -NoProfile -NonInteractive -Command $cmd 2>&1 | Out-String
        $LASTEXITCODE | Should -Be 0
        $out | Should -Match ([regex]::Escape("Root:          $root"))
        $out | Should -Match 'Total Tests:\s+1'
    }
    It 'runs plain Pester when PSST_MODE=OFF' {
        $root = New-FixtureRepo 'modeoff' @{ 'tests\a.Tests.ps1' = 'pass' }
        $r = Invoke-PsstChild $root -Environment @{ PSST_MODE = 'OFF' }
        $r.ExitCode | Should -Be 0
        $r.Output | Should -Match 'PESTER SUMMARY \(psst mode: OFF\)'
    }
    It 'shows no network context unless asked' {
        $root = New-FixtureRepo 'nonet' @{ 'tests\a.Tests.ps1' = 'pass' }
        $r = Invoke-PsstChild $root -Environment @{ PSST_NETCTX = $null }
        $r.Output | Should -Not -Match '  - ip:'
    }
}

Describe 'psst -Record' -Tag 'Integration' {
    It 'prepends each run to TESTING.md, newest first' {
        $root = New-FixtureRepo 'record' @{ 'tests\a.Tests.ps1' = 'pass' }
        (Invoke-PsstChild $root "-Record -Note 'first'").ExitCode | Should -Be 0
        Add-Content (Join-Path $root 'tests\b.Tests.ps1') $script:Fixtures['fail']
        (Invoke-PsstChild $root "-Record -Note 'second'").ExitCode | Should -Be 1

        $text = Get-Content (Join-Path $root 'TESTING.md') -Raw
        $text | Should -Match '^# TESTING'
        $text.IndexOf('note: second') | Should -BeLessThan $text.IndexOf('note: first')
        $text | Should -Match '· FAIL · 50% \(1/2\)'
        $text | Should -Match '· PASS · 100% \(1/1\)'
        $text | Should -Match '  - \[b\.Tests\.ps1\] fail\.breaks'
    }
    It 'records to a custom -RecordPath relative to -RootPath' {
        $root = New-FixtureRepo 'recpath' @{ 'tests\a.Tests.ps1' = 'pass' }
        (Invoke-PsstChild $root "-Record -RecordPath 'docs\RUNS.md'").ExitCode | Should -Be 0
        Join-Path $root 'docs\RUNS.md' | Should -Exist
    }
}
