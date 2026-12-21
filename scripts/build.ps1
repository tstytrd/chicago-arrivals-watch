# Builds the watch app for the Forerunner 970 (or $env:CIQ_DEVICE).
#   .\scripts\build.ps1            debug build  -> bin\CtaArrivals.prg
#   .\scripts\build.ps1 -Release   release build (no debug info, no fake GPS)
#   .\scripts\build.ps1 -Package   Connect IQ Store package -> bin\CtaArrivals.iq (always release)
#
# Default app settings come from watch\local.env (gitignored), then environment variables:
#   RELAY_URL   e.g. https://cta-garmin-relay.<subdomain>.workers.dev
#   APP_TOKEN   falls back to APP_TOKEN in relay\.dev.vars
#   DEBUG_LAT / DEBUG_LON   debug builds only: skip GPS and use this spot (for the simulator)
# Users can change the relay URL and token later in the Garmin Connect app.
param([switch]$Release, [switch]$Package)
if ($Package) { $Release = $true }
. "$PSScriptRoot\common.ps1"

if (-not (Test-Path $DevKey)) { throw "Developer key not found at $DevKey. Run .\scripts\genkey.ps1 first." }
New-Item -ItemType Directory -Force (Split-Path $OutPrg) | Out-Null

function Read-EnvFile([string]$path) {
    $vals = @{}
    if (Test-Path $path) {
        foreach ($line in Get-Content $path) {
            if ($line -match '^\s*([A-Z_]+)\s*=\s*(.*?)\s*$') { $vals[$Matches[1]] = $Matches[2] }
        }
    }
    return $vals
}
function Get-Setting([string]$name, [hashtable]$fileVals, [hashtable]$fallback) {
    $v = [Environment]::GetEnvironmentVariable($name)
    if ($v) { return $v }
    if ($fileVals.ContainsKey($name)) { return $fileVals[$name] }
    if ($fallback -and $fallback.ContainsKey($name)) { return $fallback[$name] }
    return ''
}
function ConvertTo-XmlText([string]$s) { return [System.Security.SecurityElement]::Escape($s) }

$local    = Read-EnvFile (Join-Path $RepoRoot 'watch\local.env')
$devVars  = Read-EnvFile (Join-Path $RepoRoot 'relay\.dev.vars')
$relayUrl = (Get-Setting 'RELAY_URL' $local $null).TrimEnd('/')
$appToken = Get-Setting 'APP_TOKEN' $local $devVars
$dbgLat   = Get-Setting 'DEBUG_LAT' $local $null
$dbgLon   = Get-Setting 'DEBUG_LON' $local $null

# Generated, gitignored resources: the app's settings defaults.
$genDir = Join-Path $RepoRoot 'watch\gen'
New-Item -ItemType Directory -Force $genDir | Out-Null
$props = @(
    '<properties>',
    "    <property id=`"RelayUrl`" type=`"string`">$(ConvertTo-XmlText $relayUrl)</property>",
    "    <property id=`"AppToken`" type=`"string`">$(ConvertTo-XmlText $appToken)</property>"
)
$useDebugPos = (-not $Release) -and $dbgLat -and $dbgLon
$props += "    <property id=`"DebugLat`" type=`"string`">$(if ($useDebugPos) { ConvertTo-XmlText $dbgLat })</property>"
$props += "    <property id=`"DebugLon`" type=`"string`">$(if ($useDebugPos) { ConvertTo-XmlText $dbgLon })</property>"
$props += '</properties>'
Set-Content -Path (Join-Path $genDir 'properties.xml') -Value $props -Encoding utf8

if (-not $relayUrl) { Write-Warning "RELAY_URL is not set: the app will ask for it in the Garmin Connect app settings." }
if ($useDebugPos)   { Write-Host "Debug build: using fixed position $dbgLat, $dbgLon instead of GPS." }

if ($Package) {
    # Store package: builds for every product in the manifest.
    $OutPrg = Join-Path $RepoRoot 'bin\CtaArrivals.iq'
    $mcArgs = @('-f', (Join-Path $RepoRoot 'watch\monkey.jungle'), '-e', '-o', $OutPrg, '-y', $DevKey, '-w', '-r')
} else {
    $mcArgs = @('-f', (Join-Path $RepoRoot 'watch\monkey.jungle'),
              '-d', $Device,
              '-o', $OutPrg,
              '-y', $DevKey,
              '-w')
    if ($Release) { $mcArgs += '-r' }
}

& (Join-Path $SdkBin 'monkeyc.bat') @mcArgs
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
if ($Package) { Write-Host "Built store package $OutPrg" }
else { Write-Host "Built $OutPrg for $Device$(if ($Release) { ' (release)' })" }
