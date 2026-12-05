#------------------------------------------------------------------------------
# SCRIPT: tools\Install-PsstPrereqs.ps1
#------------------------------------------------------------------------------
#  PURPOSE: Make sure Pester >= 5.7.0 is available before psst is imported
# ABSTRACT: The single place psst installs Pester (PSGallery only). Windows ships
#           Pester 3.4.0, too old for psst. Called by Install-psst.ps1, by
#           tools\Test-Psst.ps1, and by psst.psm1 on import when Pester is missing,
#           so pipelines that git-pull and Import-Module directly need no extra step.
#           Shipped inside the installed module (tools\).
#  CREATED: 2026-12-04 BY: Joe Negron <Joe@LogicWizards.NYC>
#  UPDATED: 2026-12-04 v0.6.3 initial version (#14)
# COMPANY: Logic Wizards <LogicWizards.NYC>
#  VERSION: 0.6.3
#  LICENSE: MIT
#  USAGE:
#     pwsh -NoProfile -File tools\Install-PsstPrereqs.ps1             # install if missing
#     pwsh -NoProfile -File tools\Install-PsstPrereqs.ps1 -CheckOnly  # report only
#  EXIT CODES:
#     0 = Pester >= MinimumVersion available (already or after install)
#     1 = install failed (e.g. offline, no PSGallery access)
#     2 = missing and -CheckOnly given
#------------------------------------------------------------------------------
[CmdletBinding()]
param(
    [version]$MinimumVersion = '5.7.0',

    [ValidateSet('CurrentUser', 'AllUsers')]
    [string]$Scope = 'CurrentUser',

    [switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'

function Get-UsablePester {
    Get-Module Pester -ListAvailable |
        Where-Object { $_.Version -ge $MinimumVersion } |
        Sort-Object Version -Descending | Select-Object -First 1
}

$found = Get-UsablePester
if ($found) {
    Write-Host "[psst prereqs] Pester $($found.Version) OK ($($found.ModuleBase))" -ForegroundColor DarkGray
    exit 0
}

$present = (Get-Module Pester -ListAvailable | ForEach-Object { $_.Version.ToString() }) -join ', '
$why = if ($present) { "only Pester $present found" } else { 'no Pester found' }
Write-Host "[psst prereqs] Pester >= $MinimumVersion is required; $why." -ForegroundColor Yellow

if ($CheckOnly) {
    Write-Host "[psst prereqs] Run: pwsh -NoProfile -File tools\Install-PsstPrereqs.ps1" -ForegroundColor Yellow
    exit 2
}

try {
    if (Get-Command Install-PSResource -ErrorAction SilentlyContinue) {
        Install-PSResource -Name Pester -Version "[$MinimumVersion,)" -Repository PSGallery -Scope $Scope -TrustRepository -Quiet
    } else {
        # -SkipPublisherCheck is Pester's documented requirement when the inbox 3.4.0 (different signer) is present
        Install-Module -Name Pester -MinimumVersion $MinimumVersion -Repository PSGallery -Scope $Scope -Force -SkipPublisherCheck -AllowClobber
    }
} catch {
    Write-Host "[psst prereqs] Install failed: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "[psst prereqs] Offline? Copy a Pester >= $MinimumVersion folder into a path in `$env:PSModulePath." -ForegroundColor Red
    exit 1
}

$found = Get-UsablePester
if (-not $found) {
    Write-Host "[psst prereqs] Pester installed but not visible on `$env:PSModulePath." -ForegroundColor Red
    exit 1
}
Write-Host "[psst prereqs] Installed Pester $($found.Version) ($Scope)" -ForegroundColor Green
exit 0
