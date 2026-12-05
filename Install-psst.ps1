#------------------------------------------------------------------------------
# SCRIPT: Install-psst.ps1
#------------------------------------------------------------------------------
#  PURPOSE: Install psst module to the PowerShell modules directory
# ABSTRACT: Copies psst into <Modules>\psst\<ModuleVersion> (version read from
#           psst.psd1), side by side with other installed versions, then
#           re-imports it into the current session so updates take effect.
#  CREATED: 2025-11-04 BY: Joe Negron <Joe@LogicWizards.NYC>
#  UPDATED: 2026-12-04 v0.6.3 installs Pester >= 5.7.0 first via tools\Install-PsstPrereqs.ps1 (#14)
# COMPANY: Logic Wizards <LogicWizards.NYC>
#  VERSION: 0.6.3
#  LICENSE: MIT 
#  USAGE: 
#     .\Install-psst.ps1                     # Install to user modules
#     .\Install-psst.ps1 -Scope AllUsers     # Install system-wide (requires admin)
#     .\Install-psst.ps1 -Force              # Overwrite the same version if present
#     .\Install-psst.ps1 -DestinationRoot D:\Modules   # Custom modules root
#     .\Install-psst.ps1 -SkipPrereqs        # Don't check/install Pester (offline hosts)
#  NOTES:
#     psst.psd1 requires Pester >= 5.7.0, so it is installed first if missing;
#     otherwise Import-Module psst fails on a cold host (Windows ships 3.4.0).
#     Versions install side by side (e.g. 0.5.0 from main, 0.6.0 from dev).
#     Import-Module psst loads the highest; pin with -RequiredVersion if needed.
#     Other open sessions keep the old copy until: Import-Module psst -Force
#------------------------------------------------------------------------------
[CmdletBinding()]
param(
    [ValidateSet('CurrentUser', 'AllUsers')]
    [string]$Scope = 'CurrentUser',

    [string]$DestinationRoot,

    [switch]$Force,

    [switch]$NoImport,

    [switch]$SkipPrereqs
)

$ErrorActionPreference = 'Stop'
$ModuleName = 'psst'
$SourcePath = $PSScriptRoot
$ModuleVersion = (Import-PowerShellDataFile (Join-Path $SourcePath "$ModuleName.psd1")).ModuleVersion

if (-not $SkipPrereqs) {
    & (Join-Path $SourcePath 'tools\Install-PsstPrereqs.ps1') -Scope $Scope
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Pester >= 5.7.0 is required (see message above). Use -SkipPrereqs to install anyway." -ErrorAction Continue
        exit 1
    }
}

if ($DestinationRoot) {
    $DestBase = $DestinationRoot
} elseif ($Scope -eq 'CurrentUser') {
    # MyDocuments honors OneDrive / folder redirection
    $DestBase = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell\Modules'
} else {
    $DestBase = "$env:ProgramFiles\PowerShell\Modules"
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) {
        Write-Error "Installing to AllUsers scope requires administrator privileges. Run PowerShell as Administrator or use -Scope CurrentUser." -ErrorAction Continue
        exit 1
    }
}

$DestPath = Join-Path $DestBase "$ModuleName\$ModuleVersion"

Write-Host "Installing $ModuleName v$ModuleVersion..." -ForegroundColor Cyan
Write-Host "  Source: $SourcePath" -ForegroundColor Gray
Write-Host "  Destination: $DestPath" -ForegroundColor Gray

if (Test-Path $DestPath) {
    if ($Force) {
        Write-Warning "Removing existing v$ModuleVersion installation..."
        Remove-Item $DestPath -Recurse -Force
    } else {
        Write-Error "v$ModuleVersion is already installed at $DestPath. Use -Force to overwrite." -ErrorAction Continue
        exit 1
    }
}

New-Item -ItemType Directory -Path $DestPath -Force | Out-Null

foreach ($file in @('psst.psm1', 'psst.psd1', 'README.md', 'CHANGELOG.md', 'tools\Install-PsstPrereqs.ps1')) {
    $src = Join-Path $SourcePath $file
    if (Test-Path $src) {
        $dst = Join-Path $DestPath $file
        New-Item (Split-Path $dst -Parent) -ItemType Directory -Force | Out-Null
        Copy-Item $src -Destination $dst -Force
        Write-Host "  ✓ Copied $file" -ForegroundColor Green
    } else {
        Write-Warning "  ⚠ $file not found, skipping"
    }
}

$others = Get-ChildItem (Join-Path $DestBase $ModuleName) -Directory -ErrorAction SilentlyContinue |
    Where-Object Name -ne $ModuleVersion | Select-Object -ExpandProperty Name
if ($others) {
    Write-Host "  Side-by-side versions kept: $($others -join ', ')" -ForegroundColor Gray
}

if ($NoImport) {
    Write-Host "`n✓ Installed v$ModuleVersion (not imported: -NoImport)" -ForegroundColor Green
    exit 0
}

# Re-import so an update takes effect in this session
try {
    Remove-Module $ModuleName -Force -ErrorAction SilentlyContinue
    $installedModule = Import-Module (Join-Path $DestPath "$ModuleName.psd1") -Force -Global -PassThru -ErrorAction Stop

    Write-Host "`n✓ Installation successful!" -ForegroundColor Green
    Write-Host "  Module: $($installedModule.Name)" -ForegroundColor White
    Write-Host "  Version: $($installedModule.Version)" -ForegroundColor White
    Write-Host "  Path: $($installedModule.ModuleBase)" -ForegroundColor White

    Write-Host "`nYou can now use 'psst' from any directory!" -ForegroundColor Cyan
    Write-Host "  Example: psst smoke" -ForegroundColor Gray
    Write-Host "  Example: psst -Record -Note 'what changed'" -ForegroundColor Gray

    Write-Host "`nOther open sessions: run 'Import-Module psst -Force' to pick up v$ModuleVersion." -ForegroundColor Yellow
    if ($others) {
        Write-Host "Pin an older version with: Import-Module psst -RequiredVersion <version>" -ForegroundColor Yellow
    }
    Write-Host "To auto-load on shell startup, add 'Import-Module psst' to `$PROFILE" -ForegroundColor Yellow
    exit 0
} catch {
    Write-Error "Installation verification failed: $_" -ErrorAction Continue
    exit 1
}
