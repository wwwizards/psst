#------------------------------------------------------------------------------
# TESTS: psst.unit.Tests.ps1
#------------------------------------------------------------------------------
#  PURPOSE: Unit tests for psst private helpers (mode, summary, -Record)
# ABSTRACT: Loads psst.psm1 as an isolated dynamic module (nothing exported) so
#           running these tests via an installed psst never replaces the
#           module that is executing the run.
#  CREATED: 2026-12-04 BY: Joe Negron <Joe@LogicWizards.NYC>
#  VERSION: 0.6.0
#------------------------------------------------------------------------------

BeforeAll {
    $repo = Split-Path $PSScriptRoot -Parent
    $src = (Get-Content (Join-Path $repo 'psst.psm1') -Raw).
        Replace('$PSScriptRoot', "'$repo'").
        Replace('Export-ModuleMember -Function psst', '')
    $script:m = New-Module -Name psst.ut -ScriptBlock ([scriptblock]::Create($src)) -Function @()

    function New-FakeResult {
        param([int]$Passed = 1, [int]$Failed = 0, [int]$FailedBlocks = 0, [string]$Outcome = 'Passed', [int]$NotRun = 0)
        [pscustomobject]@{
            TotalCount            = $Passed + $Failed + $NotRun
            PassedCount           = $Passed
            FailedCount           = $Failed
            SkippedCount          = 0
            NotRunCount           = $NotRun
            FailedBlocksCount     = $FailedBlocks
            FailedContainersCount = 0
            Result                = $Outcome
            Duration              = [timespan]::FromSeconds(1.5)
            Failed                = @()
            FailedBlocks          = @()
            FailedContainers      = @()
        }
    }
}

Describe 'Get-PsstMode' -Tag 'Unit' {
    BeforeEach {
        $script:saved = @{ PSST_MODE = $env:PSST_MODE; PSST = $env:PSST }
        $env:PSST_MODE = $null; $env:PSST = $null
    }
    AfterEach {
        $env:PSST_MODE = $script:saved.PSST_MODE; $env:PSST = $script:saved.PSST
    }

    It 'defaults to ON' {
        & $m { Get-PsstMode } | Should -Be 'ON'
    }
    It 'honors PSST_MODE=OFF' {
        $env:PSST_MODE = 'off'
        & $m { Get-PsstMode } | Should -Be 'OFF'
    }
    It 'still honors the legacy PSST=OFF' {
        $env:PSST = 'OFF'
        & $m { Get-PsstMode } | Should -Be 'OFF'
    }
    It 'prefers PSST_MODE over the legacy name' {
        $env:PSST = 'OFF'; $env:PSST_MODE = 'ON'
        & $m { Get-PsstMode } | Should -Be 'ON'
    }
}

Describe 'Format-PsstCommand' -Tag 'Unit' {
    It 'rebuilds the command from patterns and bound switches/values, omitting RootPath and Note' {
        $cmd = & $m {
            Format-PsstCommand -Patterns @('smoke', 'unit') -Bound @{
                Patterns = @('smoke', 'unit'); RootPath = 'C:\x'; Note = 'n'
                Record = [switch]$true; Output = 'Minimal'
            }
        }
        $cmd | Should -Be "psst smoke unit -Output 'Minimal' -Record"
    }
    It 'is just psst for a bare full run' {
        & $m { Format-PsstCommand -Patterns @('ALL') -Bound @{} } | Should -Be 'psst'
    }
}

Describe 'New-PsstSummary' -Tag 'Unit' {
    It 'passes a clean run' {
        $r = New-FakeResult -Passed 3
        $s = & $m { param($r) New-PsstSummary -Result $r -Command 'psst' -Mode 'ON' -RootPath 'C:\x\repo' } $r
        $s.ExitCode | Should -Be 0
        $s.SuccessRate | Should -Be 100
        $s.Root | Should -Be 'repo'
    }
    It 'fails when a block fails even though no test failed' {
        $r = New-FakeResult -Passed 2 -FailedBlocks 1 -Outcome 'Failed'
        $s = & $m { param($r) New-PsstSummary -Result $r -Command 'psst' -Mode 'ON' -RootPath 'C:\x\repo' } $r
        $s.Failed | Should -Be 0
        $s.ExitCode | Should -Be 1
    }
    It 'fails as NO TESTS RAN when every test was filtered out' {
        $r = New-FakeResult -Passed 0 -NotRun 22
        $s = & $m { param($r) New-PsstSummary -Result $r -Command 'psst' -Mode 'ON' -RootPath 'C:\x\repo' } $r
        $s.NoTestsRan | Should -BeTrue
        $s.Total | Should -Be 0
        $s.ExitCode | Should -Be 1
    }
    It 'counts only executed tests in Total' {
        $r = New-FakeResult -Passed 3 -NotRun 5
        $s = & $m { param($r) New-PsstSummary -Result $r -Command 'psst' -Mode 'ON' -RootPath 'C:\x\repo' } $r
        $s.Total | Should -Be 3
        $s.SuccessRate | Should -Be 100
        $s.ExitCode | Should -Be 0
    }
    It 'keeps the v0.5.0 Total and exit rule with -Compat' {
        $r = New-FakeResult -Passed 0 -NotRun 22 -FailedBlocks 1 -Outcome 'Failed'
        $s = & $m { param($r) New-PsstSummary -Result $r -Command 'psst' -Mode 'ON' -RootPath 'C:\x\repo' -Compat } $r
        $s.Total | Should -Be 22
        $s.NoTestsRan | Should -BeFalse
        $s.ExitCode | Should -Be 0
    }
}

Describe 'Test-PsstCompat' -Tag 'Unit' {
    BeforeEach { $script:savedCompat = $env:PSST_COMPAT }
    AfterEach { $env:PSST_COMPAT = $script:savedCompat }

    It 'is off by default' {
        $env:PSST_COMPAT = $null
        & $m { Test-PsstCompat } | Should -BeFalse
    }
    It 'accepts 0.5 and 0.5.0' {
        $env:PSST_COMPAT = '0.5'
        & $m { Test-PsstCompat } | Should -BeTrue
        $env:PSST_COMPAT = '0.5.0'
        & $m { Test-PsstCompat } | Should -BeTrue
    }
}

Describe 'Resolve-PsstArguments' -Tag 'Unit' {
    It 'turns an existing folder argument into the root and keeps the other patterns' {
        $r = & $m { param($d) Resolve-PsstArguments -Patterns @($d, 'smoke', 'sanity') -RootPath '.' -RootPathBound $false } $TestDrive
        $r.RootPath | Should -Be $TestDrive
        $r.Patterns | Should -Be @('smoke', 'sanity')
    }
    It 'runs everything when the folder is the only argument' {
        $r = & $m { param($d) Resolve-PsstArguments -Patterns @($d) -RootPath '.' -RootPathBound $false } $TestDrive
        $r.Patterns | Should -Be @('ALL')
    }
    It 'keeps a bare word as a pattern even if a folder with that name exists' {
        New-Item (Join-Path $TestDrive 'tests') -ItemType Directory -Force | Out-Null
        Push-Location $TestDrive
        try { $r = & $m { Resolve-PsstArguments -Patterns @('tests') -RootPath '.' -RootPathBound $false } }
        finally { Pop-Location }
        $r.Patterns | Should -Be @('tests')
        $r.RootPath | Should -Be '.'
    }
    It 'lets an explicit -RootPath win' {
        $r = & $m { param($d) Resolve-PsstArguments -Patterns @($d, 'unit') -RootPath 'C:\explicit' -RootPathBound $true 3>$null } $TestDrive
        $r.RootPath | Should -Be 'C:\explicit'
        $r.Patterns | Should -Be @('unit')
    }
}

Describe 'ConvertTo-PsstRecord' -Tag 'Unit' {
    It 'renders status, note, totals and failed tests' {
        $entry = & $m {
            $s = [pscustomobject]@{
                Timestamp = '2026-12-04T10:00:00-05:00'; PsstVersion = '0.6.0'; PesterVersion = '6.2.0'
                PwshVersion = '7.4'; Mode = 'ON'; Command = 'psst -Record'; Root = 'repo'
                Total = 2; Passed = 1; Failed = 1; Skipped = 0; NotRun = 0; FailedBlocks = 0
                Duration = [timespan]::FromSeconds(2); SuccessRate = 50
                FailedTests = @('[a.Tests.ps1] A > breaks'); ExitCode = 1
            }
            ConvertTo-PsstRecord -Summary $s -Note 'expect one red'
        }
        $entry | Should -Match '^## 2026-12-04T10:00:00-05:00 · FAIL · 50% \(1/2\)'
        $entry | Should -Match '- note: expect one red'
        $entry | Should -Match 'Tests Passed: 1, Failed: 1, Skipped: 0, NotRun: 0'
        $entry | Should -Match '  - \[a\.Tests\.ps1\] A > breaks'
    }
}

Describe 'Add-PsstRecord' -Tag 'Unit' {
    It 'creates TESTING.md with a header, marker and entry' {
        $p = Join-Path $TestDrive 'new\TESTING.md'
        New-Item (Split-Path $p) -ItemType Directory -Force | Out-Null
        & $m { param($p) Add-PsstRecord -Path $p -Entry "## run-1`n" } $p
        $text = Get-Content $p -Raw
        $text | Should -Match '^# TESTING'
        $text.IndexOf('<!-- psst:runs -->') | Should -BeLessThan $text.IndexOf('## run-1')
    }
    It 'prepends the newest entry below the marker' {
        $p = Join-Path $TestDrive 'order.md'
        & $m { param($p) Add-PsstRecord -Path $p -Entry "## run-1`n"; Add-PsstRecord -Path $p -Entry "## run-2`n" } $p
        $text = Get-Content $p -Raw
        $text.IndexOf('## run-2') | Should -BeLessThan $text.IndexOf('## run-1')
        $text.IndexOf('# TESTING') | Should -BeLessThan $text.IndexOf('## run-2')
    }
    It 'keeps an existing H1 title on top when the file has no marker' {
        $p = Join-Path $TestDrive 'legacy.md'
        [IO.File]::WriteAllText($p, "# My Tests`r`n`r`nolder notes`r`n")
        & $m { param($p) Add-PsstRecord -Path $p -Entry "## run-1`n" } $p
        $text = [IO.File]::ReadAllText($p)
        $text | Should -Match '^# My Tests\r\n'
        $text.IndexOf('## run-1') | Should -BeLessThan $text.IndexOf('older notes')
        $text | Should -Not -Match '[^\r]\n'
    }
    It 'writes UTF-8 without a BOM' {
        $p = Join-Path $TestDrive 'bom.md'
        & $m { param($p) Add-PsstRecord -Path $p -Entry "## run · ✓`n" } $p
        $bytes = [IO.File]::ReadAllBytes($p)
        ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB) | Should -BeFalse
        [IO.File]::ReadAllText($p) | Should -Match '## run · ✓'
    }
}
