# Builds the app, starts the Connect IQ simulator if needed, and loads the app into it.
param([switch]$NoBuild)
. "$PSScriptRoot\common.ps1"

if (-not $NoBuild) {
    & "$PSScriptRoot\build.ps1"
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

if (-not (Get-Process -Name simulator -ErrorAction SilentlyContinue)) {
    Write-Host "Starting simulator..."
    Start-Process -FilePath (Join-Path $SdkBin 'connectiq.bat') -WindowStyle Hidden
    Start-Sleep -Seconds 5
}

& (Join-Path $SdkBin 'monkeydo.bat') $OutPrg $Device
