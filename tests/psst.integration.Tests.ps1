#------------------------------------------------------------------------------
# TESTS: psst.integration.Tests.ps1
#------------------------------------------------------------------------------
#  PURPOSE: End-to-end tests: discovery, selection, exit code, -Record
# ABSTRACT: Runs psst in a child pwsh against throwaway fixture repos in
#           $TestDrive (nested Invoke-Pester in-process is not safe).
#  CREATED: 2026-12-04 BY: Joe Negron <Joe@LogicWizards.NYC>
#  UPDATED: 2026-12-04 v0.6.3 cold-start tests for the prereq and install scripts (#14)
#  VERSION: 0.6.3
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

Describe 'PSST_COMPAT=0.5 (v0.5.0 output contract)' -Tag 'Integration' {
    BeforeAll {
        # Stubs keep the test offline and capture what telemetry would receive
        $script:stubs = @(
            'function global:Get-NetworkContext { [pscustomobject]@{ PublicIp = ''203.0.113.7''; IsVpnDetected = $false; IsLikelyNATed = $false } }'
            'function global:Write-TelemetryEvent { param($EventType, $Tenant, $Project, $Source, $Phase, $Result, $Message, $Metadata) Write-Host "TEL:$Tenant|$Project|$Phase|$Result|total=$($Metadata.total)" }'
        ) -join '; '
        function Invoke-CompatChild([string]$Root, [string]$Arguments = '') {
            $saved = $env:PSST_COMPAT
            $env:PSST_COMPAT = '0.5'
            try {
                $cmd = "$script:stubs; Import-Module '$($script:psd1)' -Force; exit (psst $Arguments -RootPath '$Root' -Output None)"
                $out = & $script:pwsh -NoProfile -NonInteractive -Command $cmd 2>&1 | Out-String
                [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = $out }
            } finally { $env:PSST_COMPAT = $saved }
        }
    }

    It 'reproduces the v0.5.0 summary, wording, network line and Phoenix telemetry' {
        $root = New-FixtureRepo 'compat' @{ 'tests\a.Tests.ps1' = 'pass' }
        $r = Invoke-CompatChild $root 'smoke'
        $r.ExitCode | Should -Be 0
        $r.Output | Should -Match 'No files matched by name\. Falling back to TAG filter only: Smoke'
        $r.Output | Should -Match 'Selected tests:'
        $r.Output | Should -Match 'TEST SUMMARY: 0%'
        $r.Output | Should -Match 'Total Tests:\s+1'
        $r.Output | Should -Match '  - now: \d{2}/\d{2}/\d{4} \d{2}:\d{2}:\d{2}'
        $r.Output | Should -Match '  - ip:  203\.0\.113\.7'
        $r.Output | Should -Match 'TEL:Phoenix-CPAs\|VDI-Manager\|smoke\|Success\|total=1'
        $r.Output | Should -Match '\[TELEMETRY DEBUG\] Write-TelemetryEvent completed'
        $r.Output | Should -Not -Match 'NO TESTS RAN|Root:|Not run:'
    }
    It 'keeps the v0.5.0 exit rule: a test file that fails to load does not fail the run' {
        $root = New-FixtureRepo 'compatblock' @{ 'tests\a.Tests.ps1' = 'pass' }
        Set-Content (Join-Path $root 'tests\z.Tests.ps1') "Describe 'unparsable' {" -Encoding utf8
        $r = Invoke-CompatChild $root
        $r.ExitCode | Should -Be 0
        $r.Output | Should -Not -Match 'Failed blocks:'
    }
    It 'prints the same summary block as the released v0.5.0, including the Failed tests list' {
        $repo = Split-Path $PSScriptRoot -Parent
        $v050 = Join-Path $TestDrive 'v050\psst'
        New-Item $v050 -ItemType Directory -Force | Out-Null
        foreach ($f in 'psst.psm1', 'psst.psd1') {
            $src = git -C $repo show "v0.5.0:$f" 2>$null
            if ($LASTEXITCODE -ne 0) { Set-ItResult -Skipped -Because 'tag v0.5.0 not available'; return }
            Set-Content (Join-Path $v050 $f) $src -Encoding utf8
        }
        $root = New-FixtureRepo 'parity' @{ 'tests\a.Tests.ps1' = 'pass'; 'tests\b.Tests.ps1' = 'fail' }

        function Get-SummaryBlock([string]$Text) {
            $lines = $Text -split "\r?\n"
            $start = [array]::FindIndex($lines, [Predicate[string]] { param($l) $l -match '^TEST SUMMARY:' })
            $lines[$start..($lines.Count - 1)] |
                Where-Object { $_ -match '^(TEST SUMMARY|Total|Passed|Failed|Skipped|=+$| - |   \.\.\.|  - ip)' } |
                ForEach-Object { $_.TrimEnd() }
        }

        $saved = $env:PSST_COMPAT
        try {
            $env:PSST_COMPAT = $null
            $old = & $script:pwsh -NoProfile -NonInteractive -Command "$script:stubs; Import-Module '$v050\psst.psd1' -Force; psst -RootPath '$root' -Output None | Out-Null" 2>&1 | Out-String
        } finally { $env:PSST_COMPAT = $saved }
        $new = (Invoke-CompatChild $root).Output

        $oldBlock = Get-SummaryBlock $old
        $newBlock = Get-SummaryBlock $new
        $oldBlock | Should -Contain 'Failed tests:'
        ($newBlock -join "`n") | Should -BeExactly ($oldBlock -join "`n")
    }
}

Describe 'Cold start (tools\Install-PsstPrereqs.ps1, Install-psst.ps1)' -Tag 'Integration' {
    BeforeAll {
        $script:repo = Split-Path $script:psd1 -Parent
        $script:prereqs = Join-Path $script:repo 'tools\Install-PsstPrereqs.ps1'
    }

    It 'exits 0 when a usable Pester is already present' {
        & $script:pwsh -NoProfile -NonInteractive -File $script:prereqs -CheckOnly | Out-Null
        $LASTEXITCODE | Should -Be 0
    }

    It 'exits 2 with -CheckOnly when the required Pester is missing, without installing' {
        $out = & $script:pwsh -NoProfile -NonInteractive -File $script:prereqs -CheckOnly -MinimumVersion 99.0 2>&1 | Out-String
        $LASTEXITCODE | Should -Be 2
        $out | Should -Match 'Pester >= 99\.0 is required'
    }

    It 'Install-psst.ps1 checks prereqs, then installs side by side under -DestinationRoot' {
        $dest = Join-Path $TestDrive 'modules'
        $out = & $script:pwsh -NoProfile -NonInteractive -File (Join-Path $script:repo 'Install-psst.ps1') -DestinationRoot $dest -NoImport 2>&1 | Out-String
        $LASTEXITCODE | Should -Be 0
        $out | Should -Match '\[psst prereqs\] Pester .* OK'
        $version = (Import-PowerShellDataFile $script:psd1).ModuleVersion
        Join-Path $dest "psst\$version\psst.psd1" | Should -Exist
        Join-Path $dest "psst\$version\tools\Install-PsstPrereqs.ps1" | Should -Exist
    }
}

Describe 'Cold start: direct Import-Module psst' -Tag 'Integration' {
    BeforeAll {
        $script:repo = Split-Path $script:psd1 -Parent
        # Simulated cold host: only system module paths, so the newest visible Pester is the inbox 3.4.0 (or none)
        $script:coldPaths = (($env:PSModulePath -split [IO.Path]::PathSeparator) |
            Where-Object { $_ -and $_ -notlike "$HOME*" }) -join [IO.Path]::PathSeparator
        $script:coldHasPester = [bool](& $script:pwsh -NoProfile -NonInteractive -Command "`$env:PSModulePath = '$script:coldPaths'; Get-Module Pester -ListAvailable | Where-Object Version -ge '5.7.0'")
        function script:Invoke-ColdImport([string]$Psd1, [string]$NoAuto) {
            $cmd = "`$env:PSModulePath = '$script:coldPaths'; `$env:PSST_NO_AUTOINSTALL = '$NoAuto'; " +
                   "try { Import-Module '$Psd1' -ErrorAction Stop; 'IMPORTED' } catch { 'ERROR: ' + `$_.Exception.Message }"
            & $script:pwsh -NoProfile -NonInteractive -Command $cmd 2>&1 | Out-String
        }
    }

    It 'gives psst''s own clear error (not a RequiredModules error) when Pester is missing and auto-install is off' {
        if ($script:coldHasPester) { Set-ItResult -Skipped -Because 'Pester >= 5.7.0 is installed for all users here' }
        $out = Invoke-ColdImport -Psd1 $script:psd1 -NoAuto '1'
        $out | Should -Match 'ERROR: psst needs Pester >= 5\.7\.0\. Run: pwsh -NoProfile -File .*Install-PsstPrereqs\.ps1'
        $out | Should -Match 'auto-install disabled by PSST_NO_AUTOINSTALL'
        $out | Should -Not -Match 'required module'
    }

    It 'runs tools\Install-PsstPrereqs.ps1 on import when Pester is missing, and fails clearly if it does' {
        if ($script:coldHasPester) { Set-ItResult -Skipped -Because 'Pester >= 5.7.0 is installed for all users here' }
        $mod = Join-Path $TestDrive 'stubmod'
        New-Item (Join-Path $mod 'tools') -ItemType Directory -Force | Out-Null
        Copy-Item (Join-Path $script:repo 'psst.psm1'), $script:psd1 -Destination $mod
        $marker = Join-Path $TestDrive 'prereqs-called.txt'
        Set-Content (Join-Path $mod 'tools\Install-PsstPrereqs.ps1') "param([version]`$MinimumVersion) Set-Content '$marker' `$MinimumVersion; exit 1"
        $out = Invoke-ColdImport -Psd1 (Join-Path $mod 'psst.psd1') -NoAuto ''
        Get-Content $marker | Should -Be '5.7.0'
        $out | Should -Match 'ERROR: psst needs Pester >= 5\.7\.0.*bootstrap exit code 1'
    }

    It 'replaces an already-loaded older Pester with Pester >= 5.7.0' {
        $cmd = "Import-Module Pester -MaximumVersion 4.99 -ErrorAction SilentlyContinue; Import-Module '$script:psd1' -ErrorAction Stop; " +
               "(Get-Module Pester | ForEach-Object { `$_.Version.ToString() }) -join ','"
        $loaded = (& $script:pwsh -NoProfile -NonInteractive -Command $cmd 2>&1 | Select-Object -Last 1).ToString().Trim()
        $loaded | Should -Not -BeNullOrEmpty
        foreach ($v in $loaded -split ',') { [version]$v | Should -BeGreaterOrEqual ([version]'5.7.0') }
    }
}