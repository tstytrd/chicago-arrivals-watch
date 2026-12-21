# Builds the watch app for the Forerunner 970 (or $env:CIQ_DEVICE).
#   .\scripts\build.ps1            debug build  -> bin\CtaArrivals.prg
#   .\scripts\build.ps1 -Release   release build (no debug info)
param([switch]$Release)
. "$PSScriptRoot\common.ps1"

if (-not (Test-Path $DevKey)) { throw "Developer key not found at $DevKey. Run .\scripts\genkey.ps1 first." }
New-Item -ItemType Directory -Force (Split-Path $OutPrg) | Out-Null

$mcArgs = @('-f', (Join-Path $RepoRoot 'watch\monkey.jungle'),
          '-d', $Device,
          '-o', $OutPrg,
          '-y', $DevKey,
          '-w')
if ($Release) { $mcArgs += '-r' }

& (Join-Path $SdkBin 'monkeyc.bat') @mcArgs
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "Built $OutPrg for $Device"
