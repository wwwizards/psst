#------------------------------------------------------------------------------
# SCRIPT: tools\Test-Psst.ps1
#------------------------------------------------------------------------------
#  PURPOSE: Run psst's own regression suite with the WORKING-COPY module
# ABSTRACT: Imports .\psst.psd1 from this checkout (not the installed psst) and
#           runs psst against the repo. Use -Record before every commit.
#  CREATED: 2026-12-04 BY: Joe Negron <Joe@LogicWizards.NYC>
#  VERSION: 0.6.0
#  USAGE:
#     pwsh -NoProfile -File tools\Test-Psst.ps1
#     pwsh -NoProfile -File tools\Test-Psst.ps1 -Record -Note 'what changed'
#------------------------------------------------------------------------------
[CmdletBinding()]
param(
    [string[]]$Patterns = @('ALL'),
    [ValidateSet('None','Minimal','Normal','Detailed','Diagnostic')]
    [string]$Output = 'Normal',
    [switch]$Record,
    [string]$Note
)

$repo = Split-Path $PSScriptRoot -Parent
Remove-Module psst -Force -ErrorAction SilentlyContinue
Import-Module (Join-Path $repo 'psst.psd1') -Force

$runArgs = @{ RootPath = $repo; Output = $Output }
if ($Record) { $runArgs.Record = $true }
if ($Note) { $runArgs.Note = $Note }

$code = psst @Patterns @runArgs
exit $code
