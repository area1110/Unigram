<#
.SYNOPSIS
    Builds the unpackaged Release and overwrites the portable folder with it.

.EXAMPLE
    .\Deploy-Portable.ps1

.EXAMPLE
    .\Deploy-Portable.ps1 -BuildDir E:\Apps\Unigram

.EXAMPLE
    .\Deploy-Portable.ps1 -SkipBuild
#>
[CmdletBinding()]
param(
    # Where the portable app goes: a folder used only for it. Files that are not part of the new build are deleted from it.
    [Parameter(Position = 0)]
    [Alias('Destination')]
    [string] $BuildDir = 'D:\SYSTEMS\Unigram',

    # Only copies the most recent build again.
    [switch] $SkipBuild
)

$ErrorActionPreference = 'Stop'

$publish = Join-Path $PSScriptRoot 'Telegram\bin\winui-unpackaged\x64\Release\publish'
$BuildDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($BuildDir).TrimEnd('\')
$exe = Join-Path $BuildDir 'Telegram.exe'

# Mirroring deletes unknown files, so only an empty folder or one that already holds the app is accepted.
if ((Test-Path -LiteralPath $BuildDir) -and
    (Get-ChildItem -LiteralPath $BuildDir -Force | Select-Object -First 1) -and
    -not (Test-Path -LiteralPath $exe)) {
    throw "$BuildDir contains other data. Choose an empty folder."
}

if (-not $SkipBuild) {
    try {
        & (Join-Path $PSScriptRoot 'Build.WinUI.ps1') -Unpackaged
    }
    catch {
        # Debug symbols are collected after the app is fully published, and the portable copy has no
        # use for them. The build empties the publish folder first, so what is there now is new.
        if ($_.Exception.Message -notlike 'No PDB matching *') {
            throw
        }

        Write-Warning "$($_.Exception.Message) Continuing without the symbols package."
    }
}

if (-not (Test-Path -LiteralPath (Join-Path $publish 'Telegram.exe'))) {
    throw "Telegram.exe was not found in $publish. Build it first."
}

# The app is never killed: stopping it abruptly could corrupt data being written.
while (Get-Process -Name 'Telegram' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe }) {
    Read-Host 'Portable Unigram is running. Exit it completely (including the system tray icon), then press Enter' | Out-Null
}

New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null

robocopy $publish $BuildDir /MIR /XF *.pdb /R:3 /W:2 /NFL /NDL /NJH /NP

# Robocopy: exit codes below 8 mean success.
if ($LASTEXITCODE -ge 8) {
    throw "Copying failed with robocopy exit code $LASTEXITCODE."
}

Write-Host "Done: $exe" -ForegroundColor Green
$global:LASTEXITCODE = 0